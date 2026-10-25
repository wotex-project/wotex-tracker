defmodule Wotex.Tracker.Service.RecordingStoreTest do
  use ExUnit.Case, async: true
  alias Exqlite.Sqlite3
  alias Wotex.Tracker.Service
  alias Wotex.Tracker.Service.{Codec, Fixtures, Identifier, RecordingFixtures, SQL, Store}

  test "every record and later capture commit without materialising a Thing, including no-fix" do
    c = RecordingFixtures.service()

    assert {:ok, first} =
             RecordingFixtures.submit(c, "first", "0", [
               %{at: c.now},
               %{at: c.now + 1000, missing: true}
             ])

    assert {:ok, enrolled} = RecordingFixtures.enroll(c, first["data"]["observation_id"], "1")
    thing = enrolled["data"]["thing_id"]
    assert {:ok, _} = RecordingFixtures.submit(c, "later", "2", [%{at: c.now + 2000}])
    assert {:ok, %{"items" => []}} = Store.snapshot(c.store, Fixtures.query(%{kind: "things"}))

    rows =
      read(
        c,
        "SELECT record_index,generation,document FROM route_recordings ORDER BY generation,record_index"
      )

    assert [[0, 1, a], [1, 1, b], [0, 3, _]] = rows
    assert length(Codec.decode!(a)["record"]["positions"]) == 1
    assert Codec.decode!(b)["record"]["positions"] == []

    assert [[^thing, 2, nil, "first"]] =
             read(
               c,
               "SELECT thing_id,opened_generation,closed_generation,initial_observation_id FROM route_associations"
             )
  end

  test "a repeated operation and duplicate observation add no recording rows" do
    c = RecordingFixtures.service()
    operation = Identifier.uuid()
    points = [%{at: c.now}, %{at: c.now + 1000}]
    assert {:ok, first} = RecordingFixtures.submit(c, "same", "0", points, operation: operation)
    assert {:ok, ^first} = RecordingFixtures.submit(c, "same", "0", points, operation: operation)

    assert {:ok, %{"disposition" => "duplicate"}} =
             RecordingFixtures.submit(c, "same", "1", points)

    assert [[2]] = read(c, "SELECT count(*) FROM route_recordings")
  end

  test "an active source cannot be enrolled twice and a failed binding leaves no enrollment" do
    c = RecordingFixtures.service()
    {:ok, capture} = RecordingFixtures.submit(c, "capture", "0", [%{at: c.now}])
    {:ok, _} = RecordingFixtures.enroll(c, capture["data"]["observation_id"], "1")

    assert {:error, %{"code" => "conflict"}} =
             RecordingFixtures.enroll(c, capture["data"]["observation_id"], "2")

    assert [[1]] = read(c, "SELECT count(*) FROM route_associations")

    assert {:ok, %{"generation" => "2", "items" => [_]}} =
             Store.snapshot(c.store, Fixtures.query(%{kind: "enrollments"}))
  end

  test "replacement closes the old epoch and same-source reassociation does not reattribute its initial capture" do
    c = RecordingFixtures.service()
    {:ok, first} = RecordingFixtures.submit(c, "first", "0", [%{at: c.now}])
    {:ok, enrolled} = RecordingFixtures.enroll(c, first["data"]["observation_id"], "1")
    thing = enrolled["data"]["thing_id"]
    {:ok, _} = RecordingFixtures.associate(c, thing, first["data"]["observation_id"], "2")

    {:ok, second} =
      RecordingFixtures.submit(c, "second", "3", [%{at: c.now + 1000}],
        source: String.duplicate("b", 64)
      )

    assert {:ok, _} = RecordingFixtures.associate(c, thing, second["data"]["observation_id"], "4")

    assert [[2, 3, "first"], [3, 5, nil], [5, nil, "second"]] =
             read(
               c,
               "SELECT opened_generation,closed_generation,initial_observation_id FROM route_associations ORDER BY opened_generation"
             )
  end

  test "unenrollment releases a source but its old capture cannot be reassigned to a new Thing" do
    c = RecordingFixtures.service()
    {:ok, first} = RecordingFixtures.submit(c, "first", "0", [%{at: c.now}])
    {:ok, enrolled} = RecordingFixtures.enroll(c, first["data"]["observation_id"], "1")

    assert {:ok, _} =
             Service.unenroll(
               c.service,
               c.admin,
               c.scope,
               Identifier.uuid(),
               %{"thing_id" => enrolled["data"]["thing_id"], "expected_generation" => "2"},
               c.now
             )

    assert {:error, %{"code" => "conflict"}} =
             RecordingFixtures.enroll(c, first["data"]["observation_id"], "3")

    {:ok, later} = RecordingFixtures.submit(c, "later", "3", [%{at: c.now + 2000}])
    assert {:ok, _} = RecordingFixtures.enroll(c, later["data"]["observation_id"], "4")

    assert [["first"], ["later"]] =
             read(
               c,
               "SELECT initial_observation_id FROM route_associations ORDER BY opened_generation"
             )
  end

  test "recording rolls back before commit and survives a lost acknowledgement and store restart" do
    fault = :atomics.new(1, [])

    c =
      RecordingFixtures.service(
        fault: fn phase ->
          case {:atomics.get(fault, 1), phase} do
            {1, :before_commit} -> :abort
            {2, :after_commit} -> :abort
            _ -> :ok
          end
        end
      )

    :atomics.put(fault, 1, 1)
    assert {:error, _} = RecordingFixtures.submit(c, "failed", "0", [%{at: c.now}])
    assert [[0]] = read(c, "SELECT count(*) FROM route_recordings")
    :atomics.put(fault, 1, 2)
    operation = Identifier.uuid()

    assert {:ok, %{"outcome" => "unknown"}} =
             RecordingFixtures.submit(c, "durable", "0", [%{at: c.now}], operation: operation)

    :atomics.put(fault, 1, 0)
    GenServer.stop(c.store.pid)
    {store, _} = Fixtures.store(directory: c.directory, credentials: c.credentials)
    {:ok, service} = Service.new(%{c.configuration | store: store})
    restarted = %{c | store: store, service: service}
    assert [[1]] = read(restarted, "SELECT count(*) FROM route_recordings")

    assert {:ok, %{"outcome" => "committed"}} =
             RecordingFixtures.submit(restarted, "durable", "0", [%{at: c.now}],
               operation: operation
             )

    assert [[1]] = read(restarted, "SELECT count(*) FROM route_recordings")
  end

  test "scope data deletion removes recording indexes and association epochs" do
    c = RecordingFixtures.service()
    {:ok, first} = RecordingFixtures.submit(c, "first", "0", [%{at: c.now}])
    {:ok, _} = RecordingFixtures.enroll(c, first["data"]["observation_id"], "1")

    assert {:ok, _} =
             Service.delete_domain_data(
               c.service,
               c.admin,
               c.scope,
               Identifier.uuid(),
               %{"expected_generation" => "2", "confirmation" => "delete retained domain data"},
               c.now
             )

    assert [[0]] = read(c, "SELECT count(*) FROM route_recordings")
    assert [[0]] = read(c, "SELECT count(*) FROM route_associations")
  end

  test "migration restores only an explicitly confirmed legacy capture from saved record boundaries" do
    c = RecordingFixtures.service()
    {:ok, first} = RecordingFixtures.submit(c, "legacy", "0", [%{at: c.now}, %{at: c.now + 1000}])
    {:ok, enrolled} = RecordingFixtures.enroll(c, first["data"]["observation_id"], "1")
    {:ok, _} = RecordingFixtures.submit(c, "unconfirmed", "2", [%{at: c.now + 2000}])
    c = migrate_legacy(c)
    assert [[0]] = read(c, "SELECT count(*) FROM route_recordings")

    assert {:ok, _} =
             RecordingFixtures.associate(
               c,
               enrolled["data"]["thing_id"],
               first["data"]["observation_id"],
               "3"
             )

    assert [["legacy", 1, 4, 0], ["legacy", 1, 4, 1]] =
             read(
               c,
               "SELECT observation_id,generation,indexed_generation,record_index FROM route_recordings ORDER BY record_index"
             )

    assert {:ok, _} =
             RecordingFixtures.associate(
               c,
               enrolled["data"]["thing_id"],
               first["data"]["observation_id"],
               "4"
             )

    assert [[2]] = read(c, "SELECT count(*) FROM route_recordings")
  end

  test "migration does not let a competing Thing claim an old active source" do
    c = RecordingFixtures.service()
    {:ok, first} = RecordingFixtures.submit(c, "legacy", "0", [%{at: c.now}])
    {:ok, _} = RecordingFixtures.enroll(c, first["data"]["observation_id"], "1")
    c = migrate_legacy(c)

    assert {:error, %{"code" => "conflict"}} =
             RecordingFixtures.enroll(c, first["data"]["observation_id"], "2")

    assert [[0]] = read(c, "SELECT count(*) FROM route_recordings")
    assert [[0]] = read(c, "SELECT count(*) FROM route_associations")
  end

  defp migrate_legacy(c) do
    GenServer.stop(c.store.pid)
    {:ok, db} = Sqlite3.open(Path.join(c.directory, "tracker.db"))
    SQL.execute!(db, "DROP TABLE route_recordings")
    SQL.execute!(db, "DROP TABLE route_associations")
    SQL.execute!(db, "PRAGMA user_version=9")
    Sqlite3.close(db)
    {store, _} = Fixtures.store(directory: c.directory, credentials: c.credentials)
    {:ok, service} = Service.new(%{c.configuration | store: store})
    %{c | store: store, service: service}
  end

  defp read(c, sql) do
    {:ok, db} = Sqlite3.open(Path.join(c.directory, "tracker.db"))

    try do
      SQL.rows!(db, sql)
    after
      Sqlite3.close(db)
    end
  end
end
