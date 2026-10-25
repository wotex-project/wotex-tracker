defmodule Wotex.Tracker.Service.LiveTrackingTest do
  use ExUnit.Case, async: true
  alias Wotex.Tracker.Service
  alias Wotex.Tracker.Service.{Fixtures, Identifier, RecordingFixtures, Store}

  defp provision(c) do
    {:ok, first} =
      RecordingFixtures.submit(c, "first", "0", [%{at: c.now}], received: c.now + 1000)

    {:ok, enrollment} = RecordingFixtures.enroll(c, first["data"]["observation_id"], "1")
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

    {thing, first["data"]["observation_id"]}
  end

  defp state(c, thing) do
    {:ok, result} = Service.get(c.service, c.reader, c.scope, "state", thing, c.now)
    result["value"]
  end

  test "an upload advances the provisioned Thing without enrollment or materialization" do
    c = RecordingFixtures.service()
    {thing, anchor} = provision(c)

    {:ok, later} =
      RecordingFixtures.submit(c, "later", "3", [%{at: c.now + 2000, longitude: 18.0625}],
        received: c.now + 3000
      )

    current = state(c, thing)
    assert current["observation_id"] == later["data"]["observation_id"]
    assert current["binding_observation_id"] == anchor
    assert current["observed_at"]["value"] == c.now + 3000
    assert hd(current["positions"])["longitude"]["value"] == 18.0625
    assert hd(current["positions"])["fix_clock"] == "untrusted"

    assert {:ok, %{"items" => [_]}} =
             Store.history(c.store, %{
               scope: c.scope,
               kind: "things",
               id: thing,
               after: "0",
               limit: 100,
               generation: nil
             })
  end

  test "a final no-fix report clears the current position and older reception cannot regress it" do
    c = RecordingFixtures.service()
    {thing, _} = provision(c)

    {:ok, _} =
      RecordingFixtures.submit(
        c,
        "no-fix",
        "3",
        [%{at: c.now + 2000}, %{at: c.now + 2500, missing: true}],
        received: c.now + 3000
      )

    current = state(c, thing)
    assert current["positions"] == []

    {:ok, _} =
      RecordingFixtures.submit(c, "late", "4", [%{at: c.now + 500}], received: c.now + 1500)

    assert state(c, thing) == current
    assert {:ok, %{"generation" => "5"}} = Store.snapshot(c.store, Fixtures.query())
  end

  test "a replaced source and an association awaiting provisioning cannot update current state" do
    c = RecordingFixtures.service()
    {thing, _} = provision(c)
    current = state(c, thing)

    {:ok, other} =
      RecordingFixtures.submit(c, "new-source", "3", [%{at: c.now + 2000}],
        source: String.duplicate("b", 64)
      )

    {:ok, _} = RecordingFixtures.associate(c, thing, other["data"]["observation_id"], "4")
    {:ok, _} = RecordingFixtures.submit(c, "old-source", "5", [%{at: c.now + 3000}])

    {:ok, _} =
      RecordingFixtures.submit(c, "awaiting", "6", [%{at: c.now + 4000}],
        source: String.duplicate("b", 64)
      )

    assert state(c, thing) == current
  end

  test "failure before commit rolls back the archive and current projection together" do
    fault = :atomics.new(1, [])

    c =
      RecordingFixtures.service(
        fault: fn phase ->
          if :atomics.get(fault, 1) == 1 and phase == :before_commit, do: :abort, else: :ok
        end
      )

    {thing, _} = provision(c)
    current = state(c, thing)
    :atomics.put(fault, 1, 1)
    assert {:error, _} = RecordingFixtures.submit(c, "failed", "3", [%{at: c.now + 2000}])
    assert state(c, thing) == current
    assert {:ok, %{"generation" => "3"}} = Store.snapshot(c.store, Fixtures.query())
  end

  test "ingest-only authority advances battery and heartbeat protection without editing policies" do
    alias Wotex.Tracker.Service.Credentials
    c = RecordingFixtures.service()
    {thing, _} = provision(c)

    request = %{
      "id" => "silence",
      "kind" => "heartbeat",
      "thing_id" => thing,
      "parameters" => %{"maximum_silence_ms" => 600_000, "future_skew_ms" => 1000},
      "expected_generation" => "3"
    }

    {:ok, _} =
      Service.save_policy(c.service, c.admin, c.scope, Identifier.uuid(), request, c.now + 1000)

    battery = %{
      "id" => "battery",
      "kind" => "battery",
      "thing_id" => thing,
      "parameters" => %{
        "measurement_kind" => "batteryVoltage",
        "unit" => "V",
        "low_threshold" => 2.5,
        "clear_threshold" => 2.8,
        "maximum_age_ms" => 3_600_000,
        "future_skew_ms" => 1000,
        "accept_suspect" => false
      },
      "expected_generation" => "4"
    }

    {:ok, _} =
      Service.save_policy(c.service, c.admin, c.scope, Identifier.uuid(), battery, c.now + 1000)

    GenServer.stop(c.store.pid)

    entries =
      Enum.map(c.credentials.entries, fn entry ->
        if entry.id == "reader", do: %{entry | grants: %{c.scope => ["ingest"]}}, else: entry
      end)

    {:ok, credentials} = Credentials.new(%{Map.from_struct(c.credentials) | entries: entries})
    {store, _} = Fixtures.store(directory: c.directory, credentials: credentials)
    {:ok, service} = Service.new(%{c.configuration | store: store, credentials: credentials})
    c = %{c | store: store, service: service}

    assert {:ok, _} =
             RecordingFixtures.submit(
               c,
               "battery-report",
               "5",
               [%{at: c.now + 500, battery_mv: 2200}],
               received: c.now + 2000,
               now: c.now + 2000,
               token: c.reader
             )

    {:ok, current} = Service.get(c.service, c.admin, c.scope, "state", thing, c.now + 1000)

    assert Enum.find(current["value"]["measurements"], &(&1["kind"] == "batteryVoltage"))["value"][
             "value"
           ] == 2.2

    assert {:ok, %{"generation" => "6"}} =
             Store.rule_state(c.store, c.scope, "heartbeat", "silence")

    assert {:ok, %{"generation" => "6"}} =
             Store.rule_state(c.store, c.scope, "battery", "battery")

    assert {:error, %{"code" => "forbidden"}} =
             Service.save_policy(
               c.service,
               c.reader,
               c.scope,
               Identifier.uuid(),
               %{request | "expected_generation" => "6"},
               c.now + 1000
             )
  end
end
