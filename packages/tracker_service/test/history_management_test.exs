defmodule Wotex.Tracker.Service.HistoryManagementTest do
  use ExUnit.Case, async: true
  alias Exqlite.Sqlite3
  alias Wotex.Tracker.Service
  alias Wotex.Tracker.Service.{Fixtures, Identifier, RecordingFixtures, SQL, Store}

  defp setup_history do
    c = RecordingFixtures.service()

    {:ok, first} =
      RecordingFixtures.submit(c, "first", "0", [%{at: c.now}], received: c.now + 1000)

    {:ok, enrollment} = RecordingFixtures.enroll(c, first["data"]["observation_id"], "1")

    {:ok, _} =
      RecordingFixtures.submit(c, "middle", "2", [%{at: c.now + 2000}], received: c.now + 3000)

    {:ok, _} =
      RecordingFixtures.submit(c, "last", "3", [%{at: c.now + 4000}], received: c.now + 5000)

    thing = enrollment["data"]["thing_id"]

    input = %{
      "schema" => "wtr.route-history-request.v2",
      "thing_id" => thing,
      "from_at" => c.now,
      "to_at" => c.now + 86_400_000,
      "event_time" => "reported_fix",
      "qualities" => ["valid"],
      "max_gap_ms" => 1_800_000,
      "max_gap_m" => 10_000,
      "page_size" => 1,
      "direction" => "forward",
      "cursor" => nil
    }

    {c, thing, input}
  end

  test "whole-window export reconstructs continuity across pages and has no cursor" do
    {c, _thing, input} = setup_history()

    Enum.reduce(1..7, 4, fn batch, generation ->
      points = Enum.map(1..30, fn index -> %{at: c.now + 5000 + (batch * 30 + index) * 1000} end)

      {:ok, _} =
        RecordingFixtures.submit(c, "batch-#{batch}", Integer.to_string(generation), points,
          received: c.now + 300_000
        )

      generation + 1
    end)

    assert {:ok, result} = Service.export_recordings(c.service, c.reader, c.scope, input, c.now)
    assert result["coverage"] == "complete_for_window"
    assert result["route"]["point_count"] == 213
    assert result["route"]["segment_count"] == 1
    assert length(result["records"]) == 213
    refute Map.has_key?(result, "cursor")
  end

  test "selective deletion erases positions, invalidates old cursors and leaves a replay gap" do
    {c, thing, input} = setup_history()
    {:ok, page} = Service.route_history(c.service, c.reader, c.scope, input, c.now)

    request = %{
      "thing_id" => thing,
      "from_at" => c.now + 3000,
      "to_at" => c.now + 3001,
      "confirmation" => "delete route recordings",
      "expected_generation" => "4"
    }

    operation = Identifier.uuid()

    assert {:error, %{"code" => "forbidden"}} =
             Service.delete_recordings(c.service, c.reader, c.scope, operation, request, c.now)

    assert {:ok, receipt} =
             Service.delete_recordings(c.service, c.admin, c.scope, operation, request, c.now)

    assert {:ok, ^receipt} =
             Service.delete_recordings(c.service, c.admin, c.scope, operation, request, c.now)

    assert {:error, %{"code" => "cursor_expired"}} =
             Service.route_history(
               c.service,
               c.reader,
               c.scope,
               %{input | "cursor" => page["cursor"]},
               c.now
             )

    assert {:ok, result} = Service.export_recordings(c.service, c.reader, c.scope, input, c.now)
    assert result["route"]["point_count"] == 2
    assert result["route"]["segment_count"] == 2
    assert Enum.at(result["records"], 1)["positions"] == []
    assert Enum.at(result["records"], 1)["reason"] == "history_deleted"

    legacy =
      input
      |> Map.delete("direction")
      |> Map.put("schema", "wtr.route-page-request.v1")
      |> Map.put("event_time", "trusted_fix")

    assert {:error, %{"code" => "unsupported"}} =
             Service.route_history(c.service, c.reader, c.scope, legacy, c.now)
  end

  @tag timeout: 120_000
  test "an oversized full route fails explicitly without returning a partial document" do
    {c, _thing, input} = setup_history()

    Enum.reduce(1..70, 4, fn batch, generation ->
      points = Enum.map(1..30, fn index -> %{at: c.now + 5000 + (batch * 30 + index) * 1000} end)

      {:ok, _} =
        RecordingFixtures.submit(c, "large-#{batch}", Integer.to_string(generation), points,
          received: c.now + 4_000_000
        )

      generation + 1
    end)

    assert {:error, %{"code" => "export_limit"}} =
             Service.export_recordings(c.service, c.reader, c.scope, input, c.now)
  end

  test "unattributable legacy storage cannot be advertised as a complete recorded export" do
    c = Fixtures.service()
    {thing, _} = Fixtures.materialized(c)

    input = %{
      "schema" => "wtr.route-history-request.v2",
      "thing_id" => thing,
      "from_at" => c.now,
      "to_at" => c.now + 86_400_000,
      "event_time" => "reported_fix",
      "qualities" => ["valid"],
      "max_gap_ms" => 1_800_000,
      "max_gap_m" => 10_000,
      "page_size" => 100,
      "direction" => "forward",
      "cursor" => nil
    }

    assert {:error, %{"code" => "unsupported"}} =
             Service.export_recordings(c.service, c.reader, c.scope, input, c.now)
  end

  test "rolling retention expires route copies without pretending to delete operational evidence" do
    {c, thing, input} = setup_history()
    request = %{"thing_id" => thing, "retention_days" => 1, "expected_generation" => "4"}

    assert {:ok, _} =
             Service.save_history_retention(
               c.service,
               c.admin,
               c.scope,
               Identifier.uuid(),
               request,
               c.now
             )

    assert {:ok, result} =
             Service.export_recordings(c.service, c.reader, c.scope, input, c.now + 86_410_000)

    assert result["route"]["point_count"] == 0

    assert Enum.all?(
             result["records"],
             &(&1["reason"] == "history_expired" and &1["positions"] == [])
           )

    assert {:ok, _} =
             RecordingFixtures.submit(c, "late-expired", "6", [%{at: c.now + 6000}],
               received: c.now + 7000,
               now: c.now + 86_420_000
             )

    {:ok, db} = Sqlite3.open(Path.join(c.directory, "tracker.db"))

    assert [[1]] =
             SQL.rows!(db, "SELECT count(*) FROM records WHERE kind='privacy' AND id=?", [
               "route-history:" <> thing
             ])

    Sqlite3.close(db)

    assert {:error, %{"code" => "invalid_request"}} =
             Service.save_history_retention(
               c.service,
               c.admin,
               c.scope,
               Identifier.uuid(),
               %{request | "retention_days" => -1},
               c.now
             )
  end

  test "a privacy-index capacity failure rolls back the policy and preserves its recordings" do
    c = RecordingFixtures.service(max_rows: 5)
    {:ok, first} = RecordingFixtures.submit(c, "first", "0", [%{at: c.now}])
    {:ok, enrollment} = RecordingFixtures.enroll(c, first["data"]["observation_id"], "1")
    thing = enrollment["data"]["thing_id"]

    assert {:error, %{"code" => "capacity_exceeded"}} =
             Service.save_history_retention(
               c.service,
               c.admin,
               c.scope,
               Identifier.uuid(),
               %{"thing_id" => thing, "retention_days" => 1, "expected_generation" => "2"},
               c.now + 2 * 86_400_000
             )

    assert {:ok, %{"generation" => "2", "items" => []}} =
             Store.snapshot(c.store, Fixtures.query(%{kind: "history_policies"}))

    input = %{
      "schema" => "wtr.route-history-request.v2",
      "thing_id" => thing,
      "from_at" => c.now,
      "to_at" => c.now + 86_400_000,
      "event_time" => "reported_fix",
      "qualities" => ["valid"],
      "max_gap_ms" => 1_800_000,
      "max_gap_m" => 10_000,
      "page_size" => 100,
      "direction" => "forward",
      "cursor" => nil
    }

    assert {:ok, %{"route" => %{"point_count" => 1}}} =
             Service.route_history(c.service, c.reader, c.scope, input, c.now + 2 * 86_400_000)
  end
end
