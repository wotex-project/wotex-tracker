defmodule Wotex.Tracker.Service.LiveTracking do
  @moduledoc false

  alias Wotex.Tracker.Service.{
    Authority,
    Codec,
    RecordingStore,
    RuleEvaluation,
    SQL,
    Store,
    SuspiciousOrchestration,
    Transaction,
    Update
  }

  # This lookup uses the configured routing identity, never a Thing ID supplied
  # by the device. The writer's generation check closes the read/write race.
  def binding(db, access, source, expected, now, options) do
    SQL.execute!(db, "BEGIN")

    try do
      Authority.check!(
        db,
        options.credentials,
        access,
        access.scope,
        "ingest",
        Authority.now(options, now)
      )

      generation = Transaction.generation(db, access.scope)
      if Integer.to_string(generation) != expected, do: throw({:storage, :conflict})

      case SQL.rows!(
             db,
             "SELECT thing_id FROM route_associations WHERE scope=? AND source_key=? AND closed_generation IS NULL",
             [access.scope, source]
           ) do
        [[thing]] -> provisioned(db, access.scope, thing)
        [] -> {:ok, nil}
      end
    after
      SQL.rollback(db)
    end
  end

  def attach(service, access, imported, update) do
    with {:ok, source} <- RecordingStore.source(imported.observation),
         true <- not is_nil(imported.decoded),
         {:ok, binding} <-
           Store.live_binding(
             service.store,
             access,
             source,
             update.expected_generation,
             update.now
           ) do
      advance(service, access, imported, update, binding)
    else
      :unavailable -> {:ok, update}
      false -> {:ok, update}
      error -> error
    end
  end

  defp provisioned(db, scope, thing) do
    rows =
      SQL.rows!(
        db,
        """
        SELECT r.kind,r.document FROM records r
        WHERE r.scope=? AND r.id=? AND r.kind IN ('things','state','enrollments')
          AND r.generation=(SELECT max(v.generation) FROM records v WHERE v.scope=r.scope AND v.kind=r.kind AND v.id=r.id)
        """,
        [scope, thing]
      )

    values = Map.new(rows, fn [kind, document] -> {kind, Codec.decode!(document)} end)
    state = get_in(values, ["state", "public"])
    anchor = get_in(values, ["enrollments", "public", "observation_id"])

    if is_map(values["things"]) and is_map(state) and is_binary(anchor) and
         Map.get(state, "binding_observation_id", state["observation_id"]) == anchor do
      {:ok, %{thing: thing, state: state, anchor: anchor}}
    else
      {:ok, nil}
    end
  end

  defp advance(_service, _access, _imported, update, nil), do: {:ok, update}

  defp advance(service, access, imported, update, binding) do
    if imported.observation.observed_at < binding.state["observed_at"]["value"] do
      {:ok, update}
    else
      project(service, access, imported, update, binding)
    end
  end

  defp project(service, access, imported, update, binding) do
    state = Enum.find(update.records, &(&1.kind == "state"))
    evidence = Enum.find(update.records, &(&1.kind == "evidence"))

    public =
      state.value["public"]
      |> Map.put("id", binding.thing)
      |> Map.put("binding_observation_id", binding.anchor)

    claims = evidence.value["claims"]

    records = [
      %{kind: "state", id: binding.thing, value: %{"public" => public}},
      %{
        kind: "evidence",
        id: binding.thing,
        value: %{
          "claims" => claims,
          "public" => %{"id" => binding.thing, "claim_count" => length(claims)}
        }
      }
    ]

    with {:ok, definitions} <-
           RuleEvaluation.definitions(
             service,
             access,
             "ingest",
             binding.thing,
             update.expected_generation,
             update.now
           ),
         {:ok, rules} <-
           RuleEvaluation.transitions(
             service,
             access.scope,
             definitions,
             imported.observation,
             imported.decoded.bundle,
             update.now
           ),
         {:ok, staged} <-
           Update.new(%{
             Map.from_struct(update)
             | records: update.records ++ records,
               rules: rules,
               events:
                 update.events ++
                   [%{"type" => "thing.changed", "data" => %{"id" => binding.thing}}]
           }) do
      SuspiciousOrchestration.attach(service, access, "ingest", binding.thing, staged)
    end
  end
end
