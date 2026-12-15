defmodule Wotex.Tracker.UI.RecordingJourneyTest do
  use ExUnit.Case, async: false
  import Phoenix.ConnTest
  import Phoenix.LiveViewTest
  alias Wotex.Tracker.Service
  alias Wotex.Tracker.Service.{Identifier, RecordingFixtures}
  alias Wotex.Tracker.UI.{Presenter, RecordingPage, Sessions, TestClient, TestEndpoint}
  @endpoint TestEndpoint
  @from 1_792_800_000_000

  setup do
    c = RecordingFixtures.service(now: @from)

    {:ok, capture} =
      RecordingFixtures.submit(c, "A", "0", [
        %{at: @from},
        %{at: @from + 30_000, longitude: 18.0600}
      ])

    {:ok, enrollment} = RecordingFixtures.enroll(c, capture["data"]["observation_id"], "1")
    thing = enrollment["data"]["thing_id"]

    {:ok, _} =
      Service.materialize(
        c.service,
        c.admin,
        c.scope,
        Identifier.uuid(),
        %{"thing_id" => thing, "expected_generation" => "2"},
        c.now
      )

    {:ok, _} =
      RecordingFixtures.submit(c, "B", "3", [%{at: @from + 120_000, missing: true}],
        received: @from + 120_000
      )

    {:ok, _} =
      RecordingFixtures.submit(c, "C", "4", [%{at: @from + 180_000, longitude: 18.0615}],
        received: @from + 181_000
      )

    faults = start_supervised!({Agent, fn -> %{} end})

    sessions =
      start_supervised!(
        {Sessions,
         client: {TestClient, {fn -> {:ok, c.service} end, faults}}, clock: fn -> c.now end}
      )

    start_supervised!({Phoenix.PubSub, name: Wotex.Tracker.UI.TestPubSub})

    start_supervised!(
      {TestEndpoint,
       secret_key_base: String.duplicate("s", 64),
       live_view: [signing_salt: "recording-journey"],
       pubsub_server: Wotex.Tracker.UI.TestPubSub,
       url: [host: "www.example.com", scheme: "https", port: 443],
       check_origin: ["https://www.example.com"],
       render_errors: [formats: [html: Wotex.Tracker.UI.ErrorHTML], layout: false],
       server: false,
       tracker_ui: [sessions: sessions, map_pack: nil]}
    )

    {:ok, %{"id" => session}} = Sessions.login(sessions, c.admin, c.scope)
    conn = build_conn() |> init_test_session(%{"browser_session" => session})

    Map.merge(c, %{
      thing: thing,
      faults: faults,
      conn: conn,
      path: Presenter.path(:asset, thing) <> "/route"
    })
  end

  test "complete export and guided retention/deletion use the service boundary", c do
    {:ok, view, _} = live(c.conn, c.path)
    view |> element("button[phx-click='history:export-all']") |> render_click()
    assert_push_event(view, "download-route-page", %{"content" => exported})
    document = Jason.decode!(exported)
    assert document["schema"] == "wtr.recorded-route-export.v1"
    assert document["route"]["point_count"] == 3
    view |> element("summary[phx-click='history:manage']") |> render_click()

    view
    |> form("form[phx-submit='history:retention']", %{"history" => %{"days" => "30"}})
    |> render_submit()

    assert render(view) =~ "Retention saved"

    assert {:ok, %{"value" => %{"retention_days" => 30}}} =
             Service.get(c.service, c.reader, c.scope, "history_policies", c.thing, c.now)

    view |> element("button[phx-click='history:delete-review']") |> render_click()
    assert render(view) =~ "This cannot be undone"
    view |> element("button[phx-click='history:delete-confirm']") |> render_click()
    assert render(view) =~ "Route recordings for this day were deleted"
    assert scene(view)["route"] == []
  end

  test "incoming uploads refresh the live home map and preserve an open replay snapshot", c do
    {:ok, home, _} = live(c.conn, "/")
    before = scene(home)
    send(home.pid, :workspace_live_refresh)
    assert scene(home) == before
    Agent.update(c.faults, &Map.put(&1, :events, :unavailable))
    send(home.pid, :workspace_live_refresh)
    assert scene(home) == before

    {:ok, _} =
      RecordingFixtures.submit(c, "live-D", "5", [%{at: @from + 240_000, longitude: 18.08}],
        received: @from + 241_000
      )

    send(home.pid, :workspace_live_refresh)
    assert scene(home)["markers"] != before["markers"]
    assert hd(scene(home)["markers"])["longitude"] == 18.08
    {:ok, replay, _} = live(c.conn, c.path)
    review = scene(replay)["review"]

    {:ok, _} =
      RecordingFixtures.submit(c, "live-E", "6", [%{at: @from + 250_000, longitude: 18.09}],
        received: @from + 251_000
      )

    send(replay.pid, :workspace_live_refresh)
    assert scene(replay)["review"] == review
  end

  test "an interrupted retention save preserves its operation and checks the committed receipt",
       c do
    {:ok, view, _} = live(c.conn, c.path)
    render_click(view, "history:manage", %{})
    Agent.update(c.faults, &Map.put(&1, :save_history_retention, :lost_reply))
    render_submit(view, "history:retention", %{"history" => %{"days" => "30"}})
    assert has_element?(view, "button[disabled]", "Save retention")
    assert render(view) =~ "The save outcome is unknown"
    render_submit(view, "history:retention", %{"history" => %{"days" => "90"}})

    assert {:ok, %{"value" => %{"retention_days" => 30}}} =
             Service.get(c.service, c.reader, c.scope, "history_policies", c.thing, c.now)

    Agent.update(c.faults, &Map.put(&1, :operation, :unavailable))
    render_click(view, "history:management-result", %{})
    assert has_element?(view, "button[disabled]", "Save retention")
    Agent.update(c.faults, &Map.put(&1, :operation, {:reply, {:ok, %{"outcome" => "unknown"}}}))
    render_click(view, "history:management-result", %{})
    render_click(view, "history:management-result", %{})
    refute has_element?(view, "button[disabled]", "Save retention")
    assert render(view) =~ "Retention saved"
    render_click(view, "history:manage", %{})
    assert has_element?(view, "#history-retention-control[data-value='30']")

    assert {:ok, _} =
             Service.save_history_retention(
               c.service,
               c.admin,
               c.scope,
               Identifier.uuid(),
               %{"thing_id" => c.thing, "retention_days" => 299, "expected_generation" => "6"},
               c.now
             )

    render_click(view, "history:manage", %{})
    assert has_element?(view, "#history-retention-control[data-value='299']")
    render_submit(view, "history:retention", %{"history" => %{"days" => "forever"}})

    assert {:ok, %{"value" => %{"retention_days" => nil}}} =
             Service.get(c.service, c.reader, c.scope, "history_policies", c.thing, c.now)

    for days <- ~w(0 3651 invalid),
        do: render_submit(view, "history:retention", %{"history" => %{"days" => days}})

    render_click(view, "history:delete-review", %{})
    render_click(view, "history:delete-cancel", %{})
    refute render(view) =~ "This cannot be undone"
  end

  test "export and management failures preserve an inspectable history snapshot", c do
    {:ok, view, _} = live(c.conn, c.path)
    before = scene(view)["review"]["identity"]

    for fault <- [:unavailable, {:reply, {:ok, %{}}}] do
      Agent.update(c.faults, &Map.put(&1, :export_recordings, fault))
      render_click(view, "history:export-all", %{})
      assert scene(view)["review"]["identity"] == before
    end

    Agent.update(c.faults, &Map.put(&1, :save_history_retention, :unavailable))
    render_submit(view, "history:retention", %{"history" => %{"days" => "30"}})
    assert scene(view)["review"]["identity"] == before
    Agent.update(c.faults, &Map.put(&1, :save_history_retention, {:reply, {:ok, %{}}}))
    render_submit(view, "history:retention", %{"history" => %{"days" => "30"}})
    assert scene(view)["review"]["identity"] == before
  end

  test "day, segment, report, replay command and export use the real archive", c do
    {:ok, view, html} = live(c.conn, c.path)
    assert html =~ "History"
    assert html =~ "Device time · unverified"
    assert has_element?(view, "[phx-click='history:segment']", "Movement segment 1")
    assert has_element?(view, ".history-gap", "Position unavailable")
    refute has_element?(view, "select")
    scene = scene(view)
    assert scene["schema"] == "wtr.workspace-map.v4"
    assert scene["markers"] == []
    assert Enum.map(scene["route"], &length(&1["points"])) == [2, 1]

    view |> element("button[aria-label='Replay segment 1']") |> render_click()
    assert scene(view)["review"]["command"]["type"] == "play"

    view
    |> element("button[phx-click='history:report']", "Inspect exact report")
    |> render_click()

    assert_patch(view)
    assert has_element?(view, ".tracker-steps [aria-current=step]", "Inspect reports")
    assert has_element?(view, "#history-report-title", "Report at 00:00:00")
    assert render(view) =~ "59.3193"
    view |> element("button[phx-click='history:back']") |> render_click()
    assert_patch(view)
    assert has_element?(view, ".history-timeline")
    assert has_element?(view, ".tracker-steps [aria-current=step]", "Review movement")
    view |> element("button[phx-click='history:export']") |> render_click()
    assert_push_event(view, "download-route-page", %{"content" => content})
    assert Jason.decode!(content)["schema"] == "wtr.recorded-route-page-export.v2"
    refute Map.has_key?(Jason.decode!(content), "cursor")
    refute content =~ "identity_digest"
  end

  test "date navigation exposes empty days and never substitutes the latest tracker marker", c do
    {:ok, view, _} = live(c.conn, c.path)
    view |> element("button[aria-label='Next day']") |> render_click()
    assert_patch(view)
    assert has_element?(view, ".history-empty", "No reports for this day")
    assert scene(view)["route"] == []
    assert scene(view)["markers"] == []
    view |> element("button[aria-label='Previous day']") |> render_click()
    assert_patch(view)
    assert length(scene(view)["route"]) == 2
  end

  test "a trusted clock policy exposes untrusted reports and retains the selected UTC date", c do
    {:ok, view, _} = live(c.conn, c.path)
    view |> form("#history-policy", history: %{basis: "trusted_fix"}) |> render_change()
    assert_patch(view)
    assert render(view) =~ "No positions qualify under this time policy"
    assert has_element?(view, ".history-gap", "Device clock is unverified")
    assert scene(view)["route"] == []
    assert scene(view)["review"]["command"]["type"] == "pause"
  end

  test "temporary failure preserves a paused page and denial clears geographic history", c do
    {:ok, view, _} = live(c.conn, c.path)
    identity = scene(view)["review"]["identity"]
    Agent.update(c.faults, &Map.put(&1, :route_history, :unavailable))
    view |> element("button[phx-click='history:refresh']") |> render_click()
    assert scene(view)["review"]["identity"] == identity
    assert scene(view)["review"]["command"]["type"] == "pause"
    assert length(scene(view)["route"]) == 2
    Agent.update(c.faults, &Map.put(&1, :route_history, {:deny, "forbidden"}))
    view |> element("button[phx-click='history:refresh']") |> render_click()
    assert scene(view)["route"] == []
    assert scene(view)["markers"] == []
  end

  test "the closed projection rejects forged coordinates, unknown fields and inconsistent segments",
       c do
    input = request(c)
    {:ok, page} = Service.route_history(c.service, c.reader, c.scope, input, c.now)
    assert {:ok, ^page} = RecordingPage.validate(page, input)

    for invalid <- [
          Map.put(page, "token", "private"),
          put_in(page, ["route", "point_count"], 100),
          Map.put(page, "records", [nil]),
          update_in(page, ["route", "segments"], fn _ -> [nil] end)
        ] do
      assert {:error, _} = RecordingPage.validate(invalid, input)
    end
  end

  test "a long day supports pinned forward/back pages and a deep link beyond the first page", c do
    for index <- 0..3 do
      points = Enum.map(0..29, &%{at: @from + (10 + index * 30 + &1) * 1000})

      assert {:ok, _} =
               RecordingFixtures.submit(c, "many-#{index}", to_string(5 + index), points,
                 received: @from + 300_000
               )
    end

    {:ok, view, _} = live(c.conn, c.path)
    assert has_element?(view, "button", "Next reports")
    before = scene(view)["review"]["identity"]
    Agent.update(c.faults, &Map.put(&1, :route_history, :unavailable))
    view |> element("button[phx-click='history:next']") |> render_click()
    assert scene(view)["review"]["identity"] == before
    assert scene(view)["review"]["command"]["type"] == "pause"
    view |> element("button[phx-click='history:next']") |> render_click()
    assert_patch(view)
    assert has_element?(view, "button", "Previous reports")

    last_id =
      scene(view)["route"]
      |> List.last()
      |> Map.fetch!("points")
      |> List.last()
      |> Map.fetch!("id")

    view |> element("button[phx-click='history:previous']") |> render_click()
    assert_patch(view)
    assert has_element?(view, "button", "Next reports")

    query =
      URI.encode_query(%{
        "day" => "2026-10-24",
        "basis" => "reported_fix",
        "report" => last_id,
        "view" => "report"
      })

    {:ok, deep, _} = live(c.conn, c.path <> "?" <> query)
    assert has_element?(deep, "#history-report-title")
    assert scene(deep)["review"]["selected"] == last_id
    assert has_element?(deep, "button", "Start of day")
    deep |> element("button[phx-click='history:start']") |> render_click()
    assert_patch(deep)
    refute has_element?(deep, "#history-report-title")
    assert has_element?(deep, "button", "Next reports")
  end

  test "calendar navigation, missing-report inspection and map selection preserve readable context",
       c do
    {:ok, view, _} = live(c.conn, c.path)
    view |> element("button[aria-label='Previous month']") |> render_click()
    assert render(view) =~ "September 2026"
    view |> element("button[aria-label='Next month']") |> render_click()
    assert render(view) =~ "October 2026"
    view |> element("button.history-calendar-day[phx-value-date='2026-10-25']") |> render_click()
    assert_patch(view)
    assert has_element?(view, ".history-empty")
    view |> element("button.history-calendar-day[phx-value-date='2026-10-24']") |> render_click()
    assert_patch(view)
    view |> element("button[phx-click='history:report']", "Inspect report") |> render_click()
    assert_patch(view)
    assert render(view) =~ "This report has no position"
    view |> element("button[phx-click='history:back']") |> render_click()
    assert_patch(view)
    id = scene(view)["route"] |> List.last() |> Map.fetch!("points") |> hd() |> Map.fetch!("id")
    render_click(view, "history:map-report", %{"id" => id, "cause" => "selection"})
    assert_patch(view)
    assert has_element?(view, ".tracker-history[data-map-selection='1']")
    assert scene(view)["review"]["selected"] == id
  end

  test "unavailable discovery, malformed calendar and invalid selections cannot start playback",
       c do
    Agent.update(c.faults, &Map.put(&1, :route_days, {:persistent, :unavailable}))
    {:ok, unavailable, _} = live(c.conn, c.path)
    assert scene(unavailable)["route"] == []
    assert scene(unavailable)["review"]["command"]["type"] == "pause"
    Agent.update(c.faults, &Map.delete(&1, :route_days))
    {:ok, view, _} = live(c.conn, c.path <> "?day=2026-10-24")
    selected = scene(view)["review"]["selected"]

    for {event, args} <- [
          {"day", %{"date" => "impossible"}},
          {"report", %{"id" => "missing"}},
          {"play", %{"id" => "missing"}},
          {"map-report", %{"id" => "missing", "cause" => "selection"}},
          {"unknown", %{}}
        ] do
      render_click(view, "history:" <> event, args)
      assert scene(view)["review"]["selected"] == selected
      assert scene(view)["review"]["command"]["type"] == "pause"
    end

    Agent.update(
      c.faults,
      &Map.put(
        &1,
        :route_days,
        {:reply,
         {:ok,
          %{"schema" => "wtr.route-days.v2", "days" => [%{"from_at" => 0, "report_count" => -1}]}}}
      )
    )

    render_click(view, "history:month", %{"offset" => "1"})
    assert scene(view)["review"]["command"]["type"] == "pause"
    assert length(scene(view)["route"]) == 2
    render_click(view, "history:map-report", %{"id" => selected, "cause" => "playback"})
    render_click(view, "history:map-report", %{"id" => selected, "cause" => "pause"})
    assert_patch(view)
    render_click(view, "history:today", %{})
    assert_patch(view)
  end

  test "closed route validation rejects widened gap and rejection documents", c do
    input = request(c)
    {:ok, page} = Service.route_history(c.service, c.reader, c.scope, input, c.now)

    for invalid <- [
          put_in(page, ["route", "private"], true),
          put_in(page, ["route", "breaks"], [nil]),
          put_in(page, ["route", "excluded_count"], 9),
          put_in(page, ["route", "window", "from_at"], 0),
          put_in(page, ["route", "excluded"], [%{"private" => true}])
        ] do
      assert {:error, _} = RecordingPage.validate(invalid, input)
    end
  end

  test "malformed day discovery and calendar replies keep the archive unavailable", c do
    Agent.update(
      c.faults,
      &Map.put(
        &1,
        :route_days,
        {:persistent,
         {:reply, {:ok, %{"schema" => "wtr.route-days.v2", "latest_at" => "yesterday"}}}}
      )
    )

    {:ok, invalid, _} = live(c.conn, c.path)
    assert scene(invalid)["route"] == []
    Agent.update(c.faults, &Map.delete(&1, :route_days))
    {:ok, view, _} = live(c.conn, c.path <> "?day=2026-10-24")
    Agent.update(c.faults, &Map.put(&1, :route_days, {:reply, {:ok, %{}}}))
    render_click(view, "history:month", %{"offset" => "1"})
    assert scene(view)["review"]["command"]["type"] == "pause"
    assert length(scene(view)["route"]) == 2
    {:ok, bad_day, _} = live(c.conn, c.path <> "?day=not-a-date")
    assert scene(bad_day)["route"] == []
  end

  test "an alert opens its authorized UTC day as paused context, and date navigation leaves that context",
       c do
    alert = %{
      "thing_id" => c.thing,
      "created_at" => @from + 30_000,
      "event" => %{"kind" => "suspicious_movement"}
    }

    Agent.update(
      c.faults,
      &Map.put(&1, :get, {:alert_page, {:ok, %{"value" => alert}}})
    )

    {:ok, view, _} = live(c.conn, c.path <> "?alert=recorded-alert")
    assert has_element?(view, "[aria-label='Alert context']", "suspicious movement")
    assert render(view) =~ "2026-10-24 00:00:30 UTC"
    assert scene(view)["review"]["command"]["type"] == "pause"
    view |> element("button[aria-label='Next day']") |> render_click()
    assert_patch(view)
    refute has_element?(view, "[aria-label='Alert context']")
  end

  test "an alert from another Thing cannot label this tracker history", c do
    alert = %{"thing_id" => Identifier.uuid(), "created_at" => @from}

    Agent.update(
      c.faults,
      &Map.put(&1, :get, {:alert_page, {:ok, %{"value" => alert}}})
    )

    {:ok, view, _} = live(c.conn, c.path <> "?alert=unrelated-alert")
    refute has_element?(view, "[aria-label='Alert context']")
    assert scene(view)["route"] == []
  end

  test "source replacement and future fixes remain explicit gaps in the guided history", c do
    source = String.duplicate("b", 64)

    {:ok, capture} =
      RecordingFixtures.submit(
        c,
        "replacement",
        "5",
        [%{at: @from + 3_600_000}, %{at: @from + 3_660_000}],
        source: source,
        received: @from + 3_660_001
      )

    {:ok, _} = RecordingFixtures.associate(c, c.thing, capture["data"]["observation_id"], "6")

    {:ok, _} =
      RecordingFixtures.submit(c, "future", "7", [%{at: @from + 4_000_000}],
        source: source,
        received: @from + 3_800_000
      )

    {:ok, view, _} = live(c.conn, c.path)
    assert has_element?(view, ".history-gap", "Tracker source changed")
    assert has_element?(view, ".history-gap", "Fix time is after reception")
    assert render(view) =~ "2 reports · 1 min"
    view |> element(".history-gap button", "Inspect report · 01:03:20") |> render_click()
    assert_patch(view)
    assert has_element?(view, ".history-report .notice", "Fix time is after reception")
    assert scene(view)["review"]["command"]["type"] == "pause"
  end

  test "export reauthorization failure pauses and retains only the already displayed page", c do
    {:ok, view, _} = live(c.conn, c.path)
    identity = scene(view)["review"]["identity"]
    Agent.update(c.faults, &Map.put(&1, :route_history, :unavailable))
    view |> element("button[phx-click='history:export']") |> render_click()
    assert scene(view)["review"]["identity"] == identity
    assert scene(view)["review"]["command"]["type"] == "pause"
    refute_push_event(view, "download-route-page", %{})
  end

  test "denied alert context cannot open an archive and malformed pages never enter an island",
       c do
    Agent.update(c.faults, &Map.put(&1, :get, {:alert_page, {:error, %{"code" => "forbidden"}}}))
    {:ok, view, _} = live(c.conn, c.path <> "?alert=denied-alert")
    assert scene(view)["route"] == []
    assert {:error, _} = RecordingPage.validate(nil, request(c))
  end

  defp request(c),
    do: %{
      "schema" => "wtr.route-history-request.v2",
      "thing_id" => c.thing,
      "from_at" => @from,
      "to_at" => @from + 86_400_000,
      "event_time" => "reported_fix",
      "qualities" => ["valid"],
      "max_gap_ms" => 1_800_000,
      "max_gap_m" => 10_000,
      "page_size" => 100,
      "direction" => "forward",
      "cursor" => nil
    }

  defp scene(view) do
    html = render(view)

    [{"div", attrs, _}] =
      html
      |> LazyHTML.from_fragment()
      |> LazyHTML.query("#workspace-map-island")
      |> LazyHTML.to_tree()

    attrs |> Map.new() |> Map.fetch!("data-scene") |> Jason.decode!()
  end
end
