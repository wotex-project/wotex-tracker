defmodule Wotex.Tracker.Service.RecordedHistoryTest do
  use ExUnit.Case, async: true
  alias Exqlite.Sqlite3
  alias Wotex.Tracker.Service
  alias Wotex.Tracker.Service.{Codec, Fixtures, Identifier, RecordingFixtures, SQL}

  @from 1_792_800_000_000

  test "the specified multi-record, missing, equal-time, future and late fixture has exact segments" do
    c = known_sequence()
    assert {:ok, before} = history(c)
    assert before["generation"] == "7"
    assert before["coverage"] == "complete_for_window"
    assert before["route"]["record_count"] == 7
    assert before["route"]["point_count"] == 5
    assert Enum.map(before["route"]["segments"], & &1["point_count"]) == [2, 1, 2]

    assert Enum.map(before["route"]["breaks"], & &1["reason"]) == [
             "unqualified_reports",
             "time_gap"
           ]

    assert [%{"reason" => "fix_after_reception"}] = before["route"]["rejected"]
    assert [%{"reason" => "missing_position"}] = before["route"]["excluded"]
    assert Enum.all?(before["records"], &(&1["fix_clock"] in ["untrusted", "unknown"]))

    assert Enum.all?(
             List.flatten(Enum.map(before["route"]["segments"], & &1["points"])),
             &(&1["event_time_basis"] == "reported_fix")
           )

    {:ok, _} =
      RecordingFixtures.submit(c, "G", "7", [%{at: @from + 30_000, longitude: 18.0600}],
        received: @from + 36 * 60_000
      )

    {:ok, _} =
      RecordingFixtures.submit(c, "H", "8", [%{at: @from + 60 * 60_000, longitude: 18.0655}],
        received: @from + 61 * 60_000
      )

    assert {:ok, after_late} = history(c)
    assert after_late["route"]["record_count"] == 8
    assert after_late["route"]["point_count"] == 6
    assert Enum.map(after_late["route"]["segments"], & &1["point_count"]) == [3, 1, 2]
    [first | _] = after_late["route"]["segments"]
    assert Enum.map(first["points"], & &1["longitude"]["value"]) == [18.0595, 18.0600, 18.0605]

    assert Enum.map(first["points"], & &1["event_at"]["value"]) == [
             @from,
             @from + 30_000,
             @from + 60_000
           ]

    assert {:ok, trusted} = history(c, %{"event_time" => "trusted_fix"})
    assert trusted["route"]["point_count"] == 0
    assert trusted["route"]["rejected_count"] == 7
    assert trusted["route"]["excluded_count"] == 1
    assert Enum.any?(trusted["route"]["rejected"], &(&1["reason"] == "untrusted_fix_clock"))

    encoded = Codec.encode!(after_late)

    for private <- [
          "identity_digest",
          "source_key",
          "observation_id",
          String.duplicate("a", 64),
          "transport_evidence_id",
          "decoder"
        ] do
      refute encoded =~ private
    end
  end

  test "cursor traversal is snapshot pinned, exact-policy bound and caller bound in both directions" do
    c = known_sequence()
    assert {:ok, first} = history(c, %{"page_size" => 2})
    assert is_binary(first["cursor"])
    assert first["coverage"] == "more_pages"

    {:ok, _} =
      RecordingFixtures.submit(c, "G", "7", [%{at: @from + 30_000}],
        received: @from + 36 * 60_000
      )

    assert {:ok, second} = history(c, %{"page_size" => 2, "cursor" => first["cursor"]})
    assert second["generation"] == "7"

    assert Enum.map(second["records"], & &1["event_at"]["value"]) == [
             @from + 120_000,
             @from + 180_000
           ]

    for changes <- [
          %{"page_size" => 1},
          %{"direction" => "backward"},
          %{"max_gap_ms" => 60_000},
          %{"event_time" => "trusted_fix"}
        ] do
      assert {:error, %{"code" => "invalid_cursor"}} =
               history(c, Map.merge(%{"page_size" => 2, "cursor" => first["cursor"]}, changes))
    end

    assert {:error, %{"code" => "invalid_cursor"}} =
             Service.route_history(
               c.service,
               c.admin,
               c.scope,
               request(c, %{"page_size" => 2, "cursor" => first["cursor"]}),
               c.now
             )

    assert {:error, %{"code" => "cursor_expired"}} =
             Service.route_history(
               c.service,
               c.reader,
               c.scope,
               request(c, %{"page_size" => 2, "cursor" => first["cursor"]}),
               c.now + 604_800_000
             )

    assert {:ok, backward} = history(c, %{"page_size" => 2, "direction" => "backward"})
    times = Enum.map(backward["records"], & &1["event_at"]["value"])
    assert times == Enum.sort(times)
    assert List.last(times) == @from + 35 * 60_000
  end

  test "date availability is indexed and empty windows do not synthesize points" do
    c = known_sequence()

    input =
      request(c)
      |> Map.drop(~w(page_size direction cursor))
      |> Map.put("schema", "wtr.route-days-request.v2")

    assert {:ok, days} = Service.route_days(c.service, c.reader, c.scope, input, c.now)
    assert days["latest_at"] == @from + 35 * 60_000
    assert [%{"from_at" => @from, "report_count" => 7}] = days["days"]
    assert {:ok, empty} = history(c, %{"from_at" => @from - 86_400_000, "to_at" => @from})
    assert empty["records"] == []
    assert empty["route"]["segments"] == []
    assert empty["coverage"] == "no_reports"

    assert {:error, %{"code" => "invalid_request"}} =
             Service.route_days(
               c.service,
               c.reader,
               c.scope,
               Map.put(input, "extra", true),
               c.now
             )

    assert {:error, %{"code" => "invalid_request"}} =
             Service.route_days(c.service, c.reader, c.scope, %{}, c.now)

    {:ok, db} = Sqlite3.open(Path.join(c.directory, "tracker.db"))

    plan =
      SQL.rows!(
        db,
        "EXPLAIN QUERY PLAN SELECT record_index FROM route_recordings WHERE scope=? AND source_key=? AND reported_at>=? AND reported_at<? ORDER BY reported_at,generation,record_index LIMIT 101",
        [c.scope, "source", @from, @from + 86_400_000]
      )

    Sqlite3.close(db)
    assert inspect(plan) =~ "route_reported"
  end

  test "replacement creates a segment boundary and other sources cannot enter a Thing history" do
    c = RecordingFixtures.service(now: @from)
    {:ok, a} = RecordingFixtures.submit(c, "A", "0", [%{at: @from}])
    {:ok, enrolled} = RecordingFixtures.enroll(c, a["data"]["observation_id"], "1")
    c = Map.put(c, :thing, enrolled["data"]["thing_id"])

    {:ok, b} =
      RecordingFixtures.submit(c, "B", "2", [%{at: @from + 1000}],
        source: String.duplicate("b", 64)
      )

    assert {:ok, one} = history(c)
    assert one["route"]["point_count"] == 1
    {:ok, _} = RecordingFixtures.associate(c, c.thing, b["data"]["observation_id"], "3")
    {:ok, _} = RecordingFixtures.submit(c, "late-old-source", "4", [%{at: @from + 2000}])
    assert {:ok, replaced} = history(c)
    assert replaced["route"]["point_count"] == 2
    assert replaced["route"]["segment_count"] == 2
    assert [%{"reason" => "source_association_changed"}] = replaced["route"]["breaks"]
  end

  test "unknown Things, deleted snapshots and invalid request bounds fail explicitly" do
    c = known_sequence()

    assert {:error, %{"code" => "not_found"}} =
             history(c, %{"thing_id" => "urn:uuid:" <> Identifier.uuid()})

    for changes <- [
          %{"page_size" => 0},
          %{"page_size" => 101},
          %{"direction" => "all"},
          %{"event_time" => "guess"},
          %{"qualities" => ["valid", "valid"]},
          %{"qualities" => ["unknown"]},
          %{"qualities" => nil},
          %{"max_gap_m" => 0},
          %{"max_gap_ms" => 0},
          %{"to_at" => @from + 32 * 86_400_000},
          %{"from_at" => @from + 60 * 60_000},
          %{"cursor" => 1},
          %{"schema" => "wtr.route-history-request.v9"},
          %{"extra" => true}
        ] do
      assert {:error, %{"code" => "invalid_request"}} = history(c, changes)
    end

    assert {:ok, page} = history(c, %{"page_size" => 1})

    assert {:ok, _} =
             Service.delete_domain_data(
               c.service,
               c.admin,
               c.scope,
               Identifier.uuid(),
               %{"confirmation" => "delete retained domain data", "expected_generation" => "7"},
               c.now
             )

    assert {:error, %{"code" => "cursor_expired"}} =
             history(c, %{"page_size" => 1, "cursor" => page["cursor"]})
  end

  test "legacy enrollments disclose attribution limits without inventing association history" do
    c = Fixtures.service()
    {thing, _td} = Fixtures.materialized(c)
    assert {:ok, page} = history(Map.put(c, :thing, thing))
    assert page["coverage"] == "unattributable_legacy_data"
    assert page["records"] == []
  end

  test "an indexed public report anchor opens an exact page without scanning earlier pages" do
    c = known_sequence()
    {:ok, page} = history(c)
    id = Enum.at(page["records"], 4)["id"]
    assert {:ok, anchored} = history(c, %{"anchor_report" => id, "page_size" => 2})

    assert Enum.map(anchored["records"], & &1["event_at"]["value"]) == [
             @from + 34 * 60_000,
             @from + 34 * 60_000
           ]

    assert hd(anchored["records"])["id"] == id

    assert {:ok, continuation} =
             history(c, %{"anchor_report" => id, "page_size" => 2, "cursor" => anchored["cursor"]})

    assert continuation["coverage"] == "page_only"
    assert length(continuation["records"]) == 1

    assert {:error, %{"code" => "invalid_cursor"}} =
             history(c, %{"page_size" => 2, "cursor" => anchored["cursor"]})

    assert {:ok, previous} =
             history(c, %{"anchor_report" => id, "page_size" => 2, "direction" => "backward"})

    assert List.last(previous["records"])["id"] == id

    assert {:error, %{"code" => "not_found"}} =
             history(c, %{"anchor_report" => id, "to_at" => @from + 60_000})

    assert {:error, %{"code" => "not_found"}} =
             history(c, %{"anchor_report" => "wtr1_" <> String.duplicate("x", 43)})

    assert {:error, %{"code" => "invalid_request"}} =
             history(c, %{"anchor_report" => "private-id"})
  end

  test "damaged or oversized retained index documents fail as typed errors without crashing a reader" do
    c = known_sequence()
    {:ok, db} = Sqlite3.open(Path.join(c.directory, "tracker.db"))

    [[json]] =
      SQL.rows!(
        db,
        "SELECT document FROM route_recordings WHERE observation_id='A' AND record_index=0"
      )

    document = Codec.decode!(json)
    [position] = document["record"]["positions"]
    large = put_in(document, ["record", "positions"], List.duplicate(position, 1001))

    SQL.rows!(
      db,
      "UPDATE route_recordings SET document=? WHERE observation_id='A' AND record_index=0",
      [Codec.encode!(large)]
    )

    assert {:error, %{"code" => "response_too_large"}} = history(c)

    SQL.rows!(
      db,
      "UPDATE route_recordings SET document=? WHERE observation_id='A' AND record_index=0",
      [Codec.encode!(Map.delete(document, "record"))]
    )

    assert {:error, %{"code" => "storage_unavailable"}} = history(c)
    Sqlite3.close(db)
    assert Process.alive?(c.store.pid)
  end

  defp known_sequence do
    c = RecordingFixtures.service(now: @from)

    {:ok, first} =
      RecordingFixtures.submit(
        c,
        "A",
        "0",
        [%{at: @from, longitude: 18.0595}, %{at: @from + 60_000, longitude: 18.0605}],
        received: @from + 61_000
      )

    {:ok, enrolled} = RecordingFixtures.enroll(c, first["data"]["observation_id"], "1")

    for {id, generation, point, received} <- [
          {"B", "2", %{at: @from + 120_000, missing: true}, @from + 120_000},
          {"C", "3", %{at: @from + 180_000, longitude: 18.0615}, @from + 181_000},
          {"D", "4", %{at: @from + 34 * 60_000, longitude: 18.0625}, @from + 34 * 60_000 + 1000},
          {"E", "5", %{at: @from + 34 * 60_000, longitude: 18.0635}, @from + 34 * 60_000 + 2000},
          {"F", "6", %{at: @from + 62 * 60_000, longitude: 18.0645}, @from + 35 * 60_000}
        ] do
      {:ok, _} = RecordingFixtures.submit(c, id, generation, [point], received: received)
    end

    Map.put(c, :thing, enrolled["data"]["thing_id"])
  end

  defp request(c, changes \\ %{}),
    do:
      Map.merge(
        %{
          "schema" => "wtr.route-history-request.v2",
          "thing_id" => c.thing,
          "from_at" => @from,
          "to_at" => @from + 60 * 60_000,
          "event_time" => "reported_fix",
          "qualities" => ["valid"],
          "max_gap_ms" => 30 * 60_000,
          "max_gap_m" => 10_000,
          "page_size" => 100,
          "direction" => "forward",
          "cursor" => nil
        },
        changes
      )

  defp history(c, changes \\ %{}),
    do: Service.route_history(c.service, c.reader, c.scope, request(c, changes), c.now)
end
