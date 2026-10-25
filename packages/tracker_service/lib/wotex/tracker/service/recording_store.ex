defmodule Wotex.Tracker.Service.RecordingStore do
  @moduledoc false

  alias Wotex.Tracker.Observation
  alias Wotex.Tracker.Service.{Codec, Projection, SQL}

  # Called only by the existing writer, inside its admitted mutation transaction.
  # Index entries describe validated decoder record boundaries, not Thing state.
  def stage(db, update, generation, options) do
    capture(db, update, generation, options, generation)

    update.records
    |> Enum.filter(&(&1.kind == "enrollments"))
    |> Enum.each(&association(db, update.scope, &1, generation, options))
  end

  defp capture(
         db,
         %{observation: %Observation{} = observation} = update,
         generation,
         options,
         indexed
       ) do
    with {:ok, source} <- source(observation),
         %{value: %{"public" => %{"records" => reports}}} <-
           Enum.find(update.records, &(&1.kind == "state")),
         true <- is_list(reports) and length(reports) in 1..100 do
      capacity!(db, "route_recordings", length(reports), options.max_rows)

      boundaries =
        boundaries(update.records)
        |> Map.new(fn {index, boundary} ->
          id =
            Projection.pseudonym(
              options.credentials,
              update.scope,
              "recorded-report",
              observation.id <> ":" <> to_string(index)
            )

          {index, Map.put(boundary, "public_id", id)}
        end)

      Enum.each(
        reports,
        &write_report(db, update.scope, source, observation, generation, indexed, &1, boundaries)
      )
    else
      _ -> :ok
    end
  end

  defp capture(_db, _update, _generation, _options, _indexed), do: :ok

  @doc false
  def source(%Observation{ingress: "cellular"} = observation) do
    digest = observation.addressing["identity_digest"]

    if observation.source["adapter"] == "teltonika-tcp" and
         observation.provenance["identity_assurance"] == "configured-routing-identifier" and
         is_binary(digest) and byte_size(digest) == 64 and
         match?({:ok, _}, Base.decode16(digest, case: :lower)) do
      {:ok, Codec.digest(%{"ingress" => "teltonika-tcp", "identity" => digest})}
    else
      :unavailable
    end
  end

  def source(_), do: :unavailable

  defp boundaries(records) do
    %{value: %{"claims" => claims}} = Enum.find(records, &(&1.kind == "evidence"))

    claims
    |> Enum.filter(
      &(&1["kind"] == "transport" and &1["claim"]["schema"] == "wtr.teltonika-avl-record.v1")
    )
    |> Map.new(&{&1["claim"]["index"], Map.take(&1, ~w(id profile decoder))})
  end

  defp write_report(db, scope, source, observation, generation, indexed, report, boundaries) do
    received = observation.observed_at
    device_at = report["timestamp_ms"]["value"]
    positions = report["positions"]
    [reported, trusted, fallback] = times(positions, device_at, received)

    document = %{
      "schema" => "wtr.recording-index.v1",
      "record" => Map.take(report, ~w(index timestamp_ms positions)),
      "boundary" => Map.fetch!(boundaries, report["index"]["value"]) |> Map.delete("public_id"),
      "public_id" => Map.fetch!(boundaries, report["index"]["value"])["public_id"]
    }

    SQL.rows!(db, "INSERT INTO route_recordings VALUES(?,?,?,?,?,?,?,?,?,?,?)", [
      scope,
      source,
      observation.id,
      report["index"]["value"],
      generation,
      received,
      reported,
      trusted,
      fallback,
      indexed,
      Codec.encode!(document)
    ])
  end

  defp times([position], _device_at, received) do
    fix = position["fix_at"]["value"]
    declared = if is_integer(fix) and fix <= received, do: fix, else: received
    trusted = if position["fix_clock"] == "trusted", do: declared, else: received
    [declared, trusted, trusted]
  end

  defp times(_, device_at, received) do
    reported = if is_integer(device_at) and device_at <= received, do: device_at, else: received
    [reported, received, received]
  end

  defp association(db, scope, %{id: thing, value: nil}, generation, _options),
    do: close_epoch(db, scope, thing, generation)

  defp association(db, scope, %{id: thing, value: value}, generation, options) do
    close_epoch(db, scope, thing, generation)

    if capture_source(db, scope, value["observation_id"]) == :unavailable,
      do: restore_confirmed_capture(db, scope, value, generation, options)

    case capture_source(db, scope, value["observation_id"]) do
      {:ok, source, capture_generation} ->
        open_epoch(db, scope, thing, value, source, capture_generation, generation, options)

      :unavailable ->
        :ok
    end
  end

  defp capture_source(db, scope, observation) do
    case SQL.rows!(
           db,
           "SELECT source_key,generation FROM route_recordings WHERE scope=? AND observation_id=? LIMIT 1",
           [scope, observation]
         ) do
      [[source, generation]] -> {:ok, source, generation}
      [] -> :unavailable
    end
  end

  defp close_epoch(db, scope, thing, generation),
    do:
      SQL.rows!(
        db,
        "UPDATE route_associations SET closed_generation=? WHERE scope=? AND thing_id=? AND closed_generation IS NULL",
        [generation, scope, thing]
      )

  defp open_epoch(db, scope, thing, value, source, captured, generation, options) do
    require_legacy_ownership!(db, scope, thing, value["observation_id"], captured)

    active =
      SQL.rows!(
        db,
        "SELECT 1 FROM route_associations WHERE scope=? AND source_key=? AND closed_generation IS NULL",
        [scope, source]
      )

    if active != [], do: throw({:storage, :conflict})

    previous = previous_owners(db, scope, source, value["observation_id"], captured)
    if Enum.any?(previous, fn [owner] -> owner != thing end), do: throw({:storage, :conflict})
    initial = if previous == [], do: value["observation_id"], else: nil
    capacity!(db, "route_associations", 1, options.max_rows)

    SQL.rows!(db, "INSERT INTO route_associations VALUES(?,?,?,?,?,?,?)", [
      scope,
      value["association_id"],
      thing,
      source,
      generation,
      nil,
      initial
    ])
  end

  defp previous_owners(db, scope, source, observation, generation),
    do:
      SQL.rows!(
        db,
        """
        SELECT thing_id FROM route_associations WHERE scope=? AND source_key=?
        AND (initial_observation_id=? OR
          (opened_generation<=? AND (closed_generation IS NULL OR closed_generation>?)))
        """,
        [scope, source, observation, generation, generation]
      )

  defp capacity!(db, table, added, maximum) do
    [[count]] = SQL.rows!(db, "SELECT count(*) FROM #{table}")
    if count + added > maximum, do: throw({:storage, :capacity_exceeded})
  end

  # Explicit association can index its selected legacy capture from immutable
  # saved decoder output. No unknown historical source interval is invented.
  defp restore_confirmed_capture(db, scope, enrollment, indexed, options) do
    with [[document, generation]] <-
           SQL.rows!(db, "SELECT document,generation FROM observations WHERE scope=? AND id=?", [
             scope,
             enrollment["observation_id"]
           ]),
         {:ok, observation} <- document |> Codec.decode!() |> Observation.from_map(),
         {:ok, _source} <- source(observation),
         {:ok, records} <-
           saved_output(db, scope, enrollment["public"]["observation_id"], generation) do
      capture(
        db,
        %{scope: scope, observation: observation, records: records},
        generation,
        options,
        indexed
      )
    else
      _ -> :ok
    end
  end

  defp saved_output(db, scope, id, generation) do
    rows =
      SQL.rows!(
        db,
        """
        SELECT kind,document FROM records WHERE scope=? AND id=? AND generation=? AND kind IN ('state','evidence')
        """,
        [scope, id, generation]
      )

    if length(rows) == 2,
      do:
        {:ok,
         Enum.map(rows, fn [kind, document] -> %{kind: kind, value: Codec.decode!(document)} end)},
      else: :unavailable
  end

  defp require_legacy_ownership!(db, scope, thing, observation, captured) do
    rows =
      SQL.rows!(
        db,
        """
        WITH versions AS (
          SELECT id,generation,document,lead(generation) OVER (PARTITION BY id ORDER BY generation) AS closed
          FROM records WHERE scope=? AND kind='enrollments' AND id!=?
        ) SELECT 1 FROM versions v
        JOIN observations old ON old.scope=? AND old.id=json_extract(v.document,'$.observation_id')
        JOIN observations chosen ON chosen.scope=old.scope AND chosen.id=?
        WHERE json_extract(old.document,'$.ingress')='cellular'
          AND json_extract(old.document,'$.source.adapter')='teltonika-tcp'
          AND json_extract(old.document,'$.addressing.identity_digest')=json_extract(chosen.document,'$.addressing.identity_digest')
          AND (v.closed IS NULL OR old.id=chosen.id OR (v.generation<=? AND v.closed>?)) LIMIT 1
        """,
        [scope, thing, scope, observation, captured, captured]
      )

    if rows != [], do: throw({:storage, :conflict})
  end
end
