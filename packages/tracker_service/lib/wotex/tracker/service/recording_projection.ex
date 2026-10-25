defmodule Wotex.Tracker.Service.RecordingProjection do
  @moduledoc false
  alias Wotex.Tracker.Service.{Codec, Projection}
  @radius_m 6_371_008.8

  def records(rows, service, access, request) do
    reports = Enum.map(rows, &report(&1, service, access, request.input))

    if request.input["direction"] == "backward", do: Enum.reverse(reports), else: reports
  end

  def route(records, input) do
    initial = %{segments: [], current: [], previous: nil, pending: [], breaks: []}
    result = Enum.reduce(records, initial, &advance(&1, &2, input)) |> flush()
    segments = result.segments |> Enum.reverse() |> Enum.map(&segment/1)
    rejected = Enum.filter(records, &(&1["eligibility"] == "rejected"))
    excluded = Enum.filter(records, &(&1["eligibility"] == "excluded"))
    points = Enum.reduce(segments, 0, &(&1["point_count"] + &2))
    partial = result.breaks != [] or rejected != [] or excluded != []

    %{
      "schema" => "wtr.recorded-route.v2",
      "algorithm" => "recorded-reports-gap-honest-v2",
      "status" =>
        if(points == 0, do: "empty", else: if(partial, do: "partial", else: "complete")),
      "reason" =>
        if(points == 0,
          do: "no_qualified_positions",
          else: if(partial, do: "gaps_or_rejections", else: "all_positions_qualified")
        ),
      "record_count" => length(records),
      "sample_count" => points + length(rejected),
      "point_count" => points,
      "segment_count" => length(segments),
      "segments" => segments,
      "break_count" => length(result.breaks),
      "breaks" => Enum.reverse(result.breaks),
      "rejected_count" => length(rejected),
      "rejected" => Enum.map(rejected, &rejection/1),
      "excluded_count" => length(excluded),
      "excluded" => Enum.map(excluded, &exclusion/1),
      "policy" => Map.take(input, ~w(event_time qualities max_gap_ms max_gap_m)),
      "window" => Map.take(input, ~w(from_at to_at))
    }
  end

  defp report(
         [epoch, observation, index, _generation, received, at, document],
         service,
         access,
         input
       ) do
    stored = Codec.decode!(document)
    record = stored["record"]
    positions = record["positions"]

    {eligibility, reason, basis} =
      if stored["redacted"] in ~w(history_deleted history_expired),
        do: {"excluded", stored["redacted"], exclusion_basis(record, received, input)},
        else: qualification(positions, record, received, input)

    position = if length(positions) == 1, do: hd(positions), else: %{}

    %{
      "schema" => "wtr.recorded-report.v2",
      "id" =>
        stored["public_id"] ||
          pseudonym(service, access, "recorded-report", observation <> ":" <> to_string(index)),
      "epoch_id" => pseudonym(service, access, "recording-epoch", epoch),
      "ordinal" => index,
      "received_at" => Projection.scalar(received),
      "device_at" => record["timestamp_ms"],
      "fix_at" => Map.get(position, "fix_at", Projection.scalar(nil)),
      "fix_clock" => Map.get(position, "fix_clock", "unknown"),
      "event_at" => Projection.scalar(at),
      "event_time_basis" => basis,
      "eligibility" => eligibility,
      "reason" => reason,
      "positions" => positions
    }
  end

  defp qualification([], record, received, input),
    do: {"excluded", "missing_position", exclusion_basis(record, received, input)}

  defp qualification([position], _record, received, input) do
    case clock(position, received, input["event_time"]) do
      {:error, reason} ->
        {"rejected", reason, "reception_for_rejection"}

      {:ok, basis} ->
        cond do
          position["availability"] != "available" ->
            {"rejected", "unavailable", basis}

          position["quality"] not in input["qualities"] ->
            {"rejected", "quality:" <> position["quality"], basis}

          true ->
            {"eligible", nil, basis}
        end
    end
  end

  defp qualification(_positions, record, received, input),
    do: {"excluded", "ambiguous_positions", exclusion_basis(record, received, input)}

  defp exclusion_basis(record, received, %{"event_time" => "reported_fix"}) do
    case record["timestamp_ms"]["value"] do
      at when is_integer(at) and at <= received -> "record_time"
      _ -> "receiver_for_exclusion"
    end
  end

  defp exclusion_basis(_, _, _), do: "receiver_for_exclusion"

  defp clock(%{"fix_at" => %{"value" => fix}}, received, _)
       when is_integer(fix) and fix > received,
       do: {:error, "fix_after_reception"}

  defp clock(%{"fix_at" => %{"value" => fix}}, _received, "reported_fix") when is_integer(fix),
    do: {:ok, "reported_fix"}

  defp clock(%{"fix_at" => %{"value" => fix}, "fix_clock" => "trusted"}, _received, _)
       when is_integer(fix),
       do: {:ok, "fix"}

  defp clock(%{"fix_at" => %{"value" => nil}}, _received, "trusted_fix_or_receiver"),
    do: {:ok, "receiver"}

  defp clock(%{"fix_at" => %{"value" => nil}}, _received, _), do: {:error, "missing_fix_time"}
  defp clock(_, _, _), do: {:error, "untrusted_fix_clock"}

  defp advance(%{"eligibility" => "eligible"} = record, state, input) do
    reason = break_reason(state, record, input)
    state = if reason, do: add_break(flush(state), record, reason), else: state
    %{state | current: [record | state.current], previous: record, pending: []}
  end

  defp advance(record, state, _input) do
    state = flush(state)
    %{state | pending: [record | state.pending]}
  end

  defp break_reason(%{previous: nil}, _record, _input), do: nil

  defp break_reason(state, record, input) do
    cond do
      state.pending != [] -> "unqualified_reports"
      state.previous["epoch_id"] != record["epoch_id"] -> "source_association_changed"
      time(record) - time(state.previous) > input["max_gap_ms"] -> "time_gap"
      distance(state.previous, record) > input["max_gap_m"] -> "distance_gap"
      true -> nil
    end
  end

  defp add_break(state, record, reason) do
    value = %{
      "schema" => "wtr.recorded-route-break.v2",
      "after_point_id" => state.previous["id"],
      "before_point_id" => record["id"],
      "after_event_at" => state.previous["event_at"],
      "before_event_at" => record["event_at"],
      "gap_ms" => Projection.scalar(time(record) - time(state.previous)),
      "center_distance_m" => Projection.scalar(distance(state.previous, record)),
      "reason" => reason,
      "excluded_ids" => for(r <- state.pending, r["eligibility"] == "excluded", do: r["id"]),
      "rejected_ids" => for(r <- state.pending, r["eligibility"] == "rejected", do: r["id"])
    }

    %{state | breaks: [value | state.breaks]}
  end

  defp flush(%{current: []} = state), do: state

  defp flush(state),
    do: %{state | segments: [Enum.reverse(state.current) | state.segments], current: []}

  defp segment(records),
    do: %{
      "schema" => "wtr.recorded-route-segment.v2",
      "point_count" => length(records),
      "points" => Enum.map(records, &point/1)
    }

  defp point(record) do
    [position] = record["positions"]

    Map.take(position, ~w(latitude longitude horizontal_accuracy_m accuracy_kind source quality))
    |> Map.merge(%{
      "schema" => "wtr.recorded-route-point.v2",
      "id" => record["id"],
      "event_at" => record["event_at"],
      "event_time_basis" => record["event_time_basis"],
      "received_at" => record["received_at"]
    })
  end

  defp rejection(r),
    do: %{
      "schema" => "wtr.recorded-route-rejection.v2",
      "id" => r["id"],
      "received_at" => r["received_at"],
      "reason" => r["reason"]
    }

  defp exclusion(r), do: Map.put(rejection(r), "schema", "wtr.recorded-route-exclusion.v2")
  defp time(r), do: r["event_at"]["value"]

  defp pseudonym(service, access, kind, id),
    do: Projection.pseudonym(service.credentials, access.scope, kind, id)

  defp distance(a, b) do
    [a] = a["positions"]
    [b] = b["positions"]
    rad = :math.pi() / 180
    lat_a = a["latitude"]["value"] * rad
    lat_b = b["latitude"]["value"] * rad
    delta = (b["longitude"]["value"] - a["longitude"]["value"]) * rad

    h =
      :math.pow(:math.sin((lat_b - lat_a) / 2), 2) +
        :math.cos(lat_a) * :math.cos(lat_b) * :math.pow(:math.sin(delta / 2), 2)

    @radius_m * 2 * :math.asin(:math.sqrt(min(1.0, max(0.0, h))))
  end
end
