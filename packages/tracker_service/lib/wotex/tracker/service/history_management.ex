defmodule Wotex.Tracker.Service.HistoryManagement do
  @moduledoc false
  alias Wotex.Tracker.Service.{Codec, Identifier, Snapshot, SQL, Transaction, Update}
  @day 86_400_000

  def require_legacy_safe!(db, scope, thing, generation) do
    case SQL.rows!(
           db,
           "SELECT 1 FROM records WHERE scope=? AND kind='privacy' AND id=? AND coalesce(json_extract(document,'$.removed'),json_extract(document,'$.cause') IN ('history_deleted','history_expired'))=1 LIMIT 1",
           [scope, "route-history:" <> thing]
         ) do
      [] -> :ok
      _ -> throw({:storage, if(is_nil(generation), do: :unsupported, else: :cursor_expired)})
    end
  end

  def admit_save(request), do: admit(:save, request)
  def admit_delete(request), do: admit(:delete, request)

  def prepare_save(service, access, operation, request, now),
    do: prepare(service, access, operation, request, :save, now)

  def prepare_delete(service, access, operation, request, now),
    do: prepare(service, access, operation, request, :delete, now)

  def admit(
        :save,
        %{"thing_id" => thing, "retention_days" => days, "expected_generation" => generation} =
          request
      )
      when map_size(request) == 3 do
    if thing?(thing) and (is_nil(days) or (is_integer(days) and days in 1..3650)) and
         match?({:ok, _}, Codec.generation(generation)),
       do: :ok,
       else: {:error, :invalid_request}
  end

  def admit(
        :delete,
        %{
          "thing_id" => thing,
          "from_at" => from,
          "to_at" => to,
          "confirmation" => "delete route recordings",
          "expected_generation" => generation
        } = request
      )
      when map_size(request) == 5 do
    if thing?(thing) and Codec.time?(from) and Codec.time?(to) and from < to and
         to - from <= 366 * @day and match?({:ok, _}, Codec.generation(generation)),
       do: :ok,
       else: {:error, :invalid_request}
  end

  def admit(_, _), do: {:error, :invalid_request}

  def prepare(service, access, operation, request, action, now) do
    thing = request["thing_id"]

    with {:ok, _} <-
           Snapshot.fetch(
             service,
             access,
             "enrollments",
             thing,
             request["expected_generation"],
             "admin",
             now
           ) do
      kind = if action == :save, do: "history_policies", else: "history_deletions"

      public =
        Map.drop(request, ~w(expected_generation confirmation))
        |> Map.put("schema", "wtr.history-management.v1")
        |> Map.put("updated_at", now)

      Update.new(%{
        principal: access.principal,
        scope: access.scope,
        authority: access,
        operation_id: operation,
        expected_generation: request["expected_generation"],
        now: now,
        request: %{"operation" => "#{action}_history", "body" => request},
        observation: nil,
        publication: nil,
        response: %{
          "thing_id" => thing,
          "action" => if(action == :save, do: "retention_saved", else: "recordings_deleted"),
          "deletion_scope" => "route_recordings_only"
        },
        records: [%{kind: kind, id: thing, value: %{"public" => public}}],
        events: [%{"type" => "history.changed", "data" => %{"id" => thing}}]
      })
    end
  end

  def stage(db, update, generation, options) do
    Enum.each(update.records, fn
      %{kind: "history_policies", id: thing} ->
        revision(db, update.scope, thing, generation, "retention_changed", options)

      %{kind: "history_deletions", id: thing, value: %{"public" => p}} ->
        redact(
          db,
          update.scope,
          thing,
          p["from_at"],
          p["to_at"],
          "history_deleted",
          generation,
          options
        )

      _ ->
        :ok
    end)

    expire(db, update.scope, update.now, generation, options)
  end

  # Called on authorized reads and by the existing retention timer. Only route
  # copies are scrubbed; operational source evidence has its separate privacy policy.
  def enforce(db, scope, now, options) do
    SQL.execute!(db, "BEGIN IMMEDIATE")

    try do
      generation = Transaction.generation(db, scope)

      if expire(db, scope, now, generation + 1, options) > 0 do
        SQL.rows!(db, "UPDATE scopes SET generation=? WHERE scope=?", [generation + 1, scope])

        case options.fault.(:retention_before_commit) do
          :ok -> :ok
          _ -> throw({:storage, :injected_failure})
        end
      end

      SQL.execute!(db, "COMMIT")
      :ok
    after
      SQL.rollback(db)
    end
  end

  defp expire(db, scope, now, generation, options) do
    SQL.rows!(
      db,
      """
      SELECT r.id,r.document FROM records r WHERE r.scope=? AND r.kind='history_policies'
      AND r.generation=(SELECT max(v.generation) FROM records v WHERE v.scope=r.scope AND v.kind=r.kind AND v.id=r.id)
      """,
      [scope]
    )
    |> Enum.reduce(0, fn [thing, document], count ->
      case Codec.decode!(document)["public"]["retention_days"] do
        days when is_integer(days) ->
          count +
            redact(
              db,
              scope,
              thing,
              0,
              max(0, now - days * @day),
              "history_expired",
              generation,
              options
            )

        _ ->
          count
      end
    end)
  end

  defp redact(db, scope, thing, from, to, reason, generation, options) do
    # Keep a minimal break marker with clocks and public identity. No coordinates
    # survive here, and a replay/export cannot join across the removed reports.
    SQL.rows!(
      db,
      """
      UPDATE route_recordings AS r SET document=json_set(document,'$.record.positions',json('[]'),'$.redacted',?)
      WHERE r.scope=? AND r.received_at>=? AND r.received_at<? AND json_extract(r.document,'$.redacted') IS NULL
      AND EXISTS (SELECT 1 FROM route_associations a WHERE a.scope=r.scope AND a.source_key=r.source_key AND a.thing_id=?
        AND (r.observation_id=a.initial_observation_id OR (r.generation>=a.opened_generation AND (a.closed_generation IS NULL OR r.generation<a.closed_generation))))
      """,
      [reason, scope, from, to, thing]
    )

    [[changed]] = SQL.rows!(db, "SELECT changes()")

    if changed > 0 do
      revision(db, scope, thing, generation, reason, options)
    end

    changed
  end

  # One current privacy revision per Thing. Audit history lives in the policy,
  # deletion-intent and event versions; periodic expiry cannot grow this index.
  defp revision(db, scope, thing, generation, cause, options) do
    id = "route-history:" <> thing

    previous =
      SQL.rows!(
        db,
        "SELECT document FROM records WHERE scope=? AND kind='privacy' AND id=? ORDER BY generation DESC LIMIT 1",
        [scope, id]
      )

    removed = cause in ~w(history_deleted history_expired) or previously_removed?(previous)
    SQL.rows!(db, "DELETE FROM records WHERE scope=? AND kind='privacy' AND id=?", [scope, id])
    [[count]] = SQL.rows!(db, "SELECT count(*) FROM records")
    if count >= options.max_rows, do: throw({:storage, :capacity_exceeded})

    SQL.rows!(db, "INSERT INTO records VALUES(?,'privacy',?,?,?)", [
      scope,
      id,
      generation,
      Codec.encode!(%{
        "cause" => cause,
        "removed" => removed,
        "deletion_scope" => "route_recordings_only"
      })
    ])
  end

  defp previously_removed?([[document]]) do
    value = Codec.decode!(document)
    value["removed"] == true or value["cause"] in ~w(history_deleted history_expired)
  end

  defp previously_removed?([]), do: false

  defp thing?("urn:uuid:" <> id), do: Identifier.operation?(id)
  defp thing?(_), do: false
end
