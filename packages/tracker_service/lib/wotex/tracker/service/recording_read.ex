defmodule Wotex.Tracker.Service.RecordingRead do
  @moduledoc false
  alias Wotex.Tracker.Service.{Authority, Codec, RecordingRequest, SQL, Transaction}

  def history(db, access, %RecordingRequest{} = request, generation, position, now, options) do
    snapshot(db, access, generation, now, options, fn snapshot ->
      column = RecordingRequest.column(request)

      {comparison, direction} =
        if request.input["direction"] == "backward", do: {"<", "DESC"}, else: {">", "ASC"}

      position = anchor(db, access, request, snapshot, position)
      {resume, resume_values} = resume(column, comparison, position)
      input = request.input

      rows =
        SQL.rows!(
          db,
          """
          SELECT a.id,r.observation_id,r.record_index,r.generation,r.received_at,r.#{column},r.document
          FROM route_associations a JOIN route_recordings r ON r.scope=a.scope AND r.source_key=a.source_key
          WHERE #{membership()} AND r.#{column}>=? AND r.#{column}<? #{resume}
          ORDER BY r.#{column} #{direction},r.generation #{direction},r.record_index #{direction} LIMIT ?
          """,
          [access.scope, input["thing_id"], snapshot, snapshot, input["from_at"], input["to_at"]] ++
            resume_values ++ [input["page_size"] + 1]
        )

      {shown, extra} = Enum.split(rows, input["page_size"])
      next = if extra != [], do: key(List.last(shown)), else: nil

      {:ok,
       %{
         generation: Integer.to_string(snapshot),
         rows: shown,
         next: next,
         coverage: coverage(db, access.scope, input["thing_id"], snapshot)
       }}
    end)
  end

  def days(db, access, %RecordingRequest{} = request, now, options) do
    snapshot(db, access, nil, now, options, fn snapshot ->
      column = RecordingRequest.column(request)
      input = request.input
      base = [access.scope, input["thing_id"], snapshot, snapshot]

      rows =
        SQL.rows!(
          db,
          """
          SELECT (r.#{column}/86400000)*86400000 AS day,count(*)
          FROM route_associations a JOIN route_recordings r ON r.scope=a.scope AND r.source_key=a.source_key
          WHERE #{membership()} AND r.#{column}>=? AND r.#{column}<?
          GROUP BY day ORDER BY day DESC LIMIT 32
          """,
          base ++ [input["from_at"], input["to_at"]]
        )

      [[latest]] =
        SQL.rows!(
          db,
          """
          SELECT max(r.#{column}) FROM route_associations a JOIN route_recordings r
          ON r.scope=a.scope AND r.source_key=a.source_key WHERE #{membership()}
          """,
          base
        )

      {:ok,
       %{
         generation: Integer.to_string(snapshot),
         days: rows,
         latest: latest,
         coverage: coverage(db, access.scope, input["thing_id"], snapshot)
       }}
    end)
  end

  defp snapshot(db, access, requested, now, options, read) do
    SQL.execute!(db, "BEGIN")

    try do
      Authority.check!(
        db,
        options.credentials,
        access,
        access.scope,
        "read",
        Authority.now(options, now)
      )

      current = Transaction.generation(db, access.scope)
      snapshot = requested || current

      if not is_integer(snapshot) or snapshot < 0 or snapshot > current,
        do: throw({:storage, :invalid_cursor})

      require_retained!(db, access.scope, snapshot)
      read.(snapshot)
    after
      SQL.rollback(db)
    end
  end

  defp require_retained!(db, scope, snapshot) do
    case SQL.rows!(db, "SELECT max(generation) FROM records WHERE scope=? AND kind='privacy'", [
           scope
         ]) do
      [[deleted]] when is_integer(deleted) and deleted > snapshot ->
        throw({:storage, :cursor_expired})

      _ ->
        :ok
    end
  end

  defp membership,
    do: """
    a.scope=? AND a.thing_id=? AND a.opened_generation<=? AND r.indexed_generation<=?
    AND (r.observation_id=a.initial_observation_id OR
      (r.generation>=a.opened_generation AND (a.closed_generation IS NULL OR r.generation<a.closed_generation)))
    """

  defp resume(_column, _comparison, nil), do: {"", []}

  defp resume(column, comparison, {:anchor, [at, generation, index]}),
    do:
      {"AND (r.#{column},r.generation,r.record_index) #{comparison}= (?,?,?)",
       [at, generation, index]}

  defp resume(column, comparison, [at, generation, index]),
    do:
      {"AND (r.#{column},r.generation,r.record_index) #{comparison} (?,?,?)",
       [at, generation, index]}

  defp key([_epoch, _observation, index, generation, _received, at, _document]),
    do: [at, generation, index]

  defp anchor(_db, _access, _request, _snapshot, [_at, _generation, _index] = position),
    do: position

  defp anchor(db, access, %{input: %{"anchor_report" => id}} = request, snapshot, nil)
       when is_binary(id) do
    column = RecordingRequest.column(request)

    rows =
      SQL.rows!(
        db,
        """
        SELECT r.#{column},r.generation,r.record_index FROM route_associations a
        JOIN route_recordings r ON r.scope=a.scope AND r.source_key=a.source_key
        WHERE #{membership()} AND json_extract(r.document,'$.public_id')=?
        AND r.#{column}>=? AND r.#{column}<? LIMIT 1
        """,
        [
          access.scope,
          request.input["thing_id"],
          snapshot,
          snapshot,
          id,
          request.input["from_at"],
          request.input["to_at"]
        ]
      )

    case rows do
      [key] -> {:anchor, key}
      [] -> throw({:storage, :not_found})
    end
  end

  defp anchor(_db, _access, _request, _snapshot, nil), do: nil

  defp coverage(db, scope, thing, snapshot) do
    case SQL.rows!(
           db,
           "SELECT 1 FROM route_associations WHERE scope=? AND thing_id=? AND opened_generation<=? LIMIT 1",
           [scope, thing, snapshot]
         ) do
      [[1]] -> "recorded"
      [] -> legacy_coverage(db, scope, thing, snapshot)
    end
  end

  defp legacy_coverage(db, scope, thing, snapshot) do
    case SQL.rows!(
           db,
           "SELECT document FROM records WHERE scope=? AND kind='enrollments' AND id=? AND generation<=? ORDER BY generation DESC LIMIT 1",
           [scope, thing, snapshot]
         ) do
      [["null"]] ->
        throw({:storage, :not_found})

      [[document]] ->
        Codec.decode!(document)
        "unattributable_legacy_data"

      [] ->
        throw({:storage, :not_found})
    end
  end
end
