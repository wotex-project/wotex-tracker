defmodule Wotex.Tracker.UI.RecordingPage do
  @moduledoc "Validates recorded-history projections before they enter a browser island."
  @page ~w(schema thing_id generation window policy direction records route coverage continuity identity cursor)
  @record ~w(schema id epoch_id ordinal received_at device_at fix_at fix_clock event_at event_time_basis eligibility reason positions)
  @position ~w(schema latitude longitude altitude_m speed_m_s horizontal_accuracy_m accuracy_kind source fix_at received_at fix_clock availability quality)
  @coverage ~w(complete_for_window more_pages page_only no_reports unattributable_legacy_data)
  @route ~w(schema algorithm status reason record_count sample_count point_count segment_count segments break_count breaks rejected_count rejected excluded_count excluded policy window)
  @break ~w(schema after_point_id before_point_id after_event_at before_event_at gap_ms center_distance_m reason excluded_ids rejected_ids)

  @doc "Checks the closed page, exact request binding, report order and segment membership."
  def validate(page, request) when is_map(page) and is_map(request) do
    with true <- keys?(Map.delete(page, "_offline"), @page),
         true <- page["schema"] == "wtr.route-history-page.v2",
         true <- page["thing_id"] == request["thing_id"],
         true <- page["window"] == Map.take(request, ~w(from_at to_at)),
         true <-
           page["policy"] == Map.take(request, ~w(event_time qualities max_gap_ms max_gap_m)),
         true <- page["direction"] == request["direction"],
         true <- page["continuity"] == "page_local_only" and page["coverage"] in @coverage,
         true <- text?(page["generation"], 19) and text?(page["identity"], 128),
         true <- is_nil(page["cursor"]) or text?(page["cursor"], 4096),
         true <- records?(page["records"], request),
         true <- route?(page["route"], page["records"]),
         true <-
           page["route"]["window"] == page["window"] and page["route"]["policy"] == page["policy"],
         {:ok, _} <- Jason.encode(page) do
      {:ok, page}
    else
      _ -> {:error, %{"code" => "storage_unavailable"}}
    end
  end

  def validate(_, _), do: {:error, %{"code" => "storage_unavailable"}}

  @doc "Returns the selected report, retaining missing-position reports as explicit records."
  def selected(page, id) when is_map(page), do: Enum.find(page["records"], &(&1["id"] == id))
  def selected(_, _), do: nil

  @doc "Builds chronological segment and gap rows without inventing trips or stops."
  def rows(nil), do: []

  def rows(page) do
    starts =
      page["route"]["segments"]
      |> Enum.with_index()
      |> Map.new(fn {segment, index} ->
        first = hd(segment["points"])

        {first["id"],
         %{
           kind: :segment,
           index: index,
           id: first["id"],
           first: first,
           last: List.last(segment["points"]),
           count: segment["point_count"],
           ids: Enum.map(segment["points"], & &1["id"])
         }}
      end)

    breaks = Map.new(page["route"]["breaks"], &{&1["before_point_id"], &1})

    Enum.flat_map(page["records"], &row(&1, starts, breaks))
  end

  defp row(record, starts, breaks) do
    cond do
      record["eligibility"] != "eligible" ->
        [%{kind: :gap, id: record["id"], record: record, reason: record["reason"]}]

      Map.has_key?(starts, record["id"]) ->
        gap_row(record["id"], breaks) ++ [starts[record["id"]]]

      true ->
        []
    end
  end

  defp gap_row(id, breaks) do
    gap = breaks[id]

    if gap && gap["reason"] != "unqualified_reports",
      do: [%{kind: :break, id: id <> "-gap", gap: gap, reason: gap["reason"]}],
      else: []
  end

  defp records?(records, request) when is_list(records) do
    with true <- length(records) <= request["page_size"],
         true <- Enum.all?(records, &record?/1) do
      times = Enum.map(records, &get_in(&1, ["event_at", "value"]))

      unique?(Enum.map(records, & &1["id"])) and times == Enum.sort(times) and
        Enum.all?(times, &(&1 >= request["from_at"] and &1 < request["to_at"]))
    else
      _ -> false
    end
  end

  defp records?(_, _), do: false

  defp record?(r) do
    with true <- keys?(r, @record),
         true <- r["schema"] == "wtr.recorded-report.v2",
         true <- text?(r["id"], 256) and text?(r["epoch_id"], 256),
         true <- is_integer(r["ordinal"]) and r["ordinal"] in 0..99,
         true <- Enum.all?(~w(received_at device_at event_at), &time?(r[&1])),
         true <- scalar?(r["fix_at"]),
         true <- r["fix_clock"] in ~w(trusted untrusted unknown),
         true <-
           r["event_time_basis"] in ~w(reported_fix fix receiver record_time receiver_for_exclusion reception_for_rejection),
         true <- r["eligibility"] in ~w(eligible rejected excluded),
         true <- is_nil(r["reason"]) or text?(r["reason"], 128),
         true <- is_list(r["positions"]) and length(r["positions"]) <= 1000,
         true <- Enum.all?(r["positions"], &position?/1),
         true <- r["eligibility"] != "eligible" or length(r["positions"]) == 1 do
      true
    else
      _ -> false
    end
  end

  defp position?(p) do
    with true <- keys?(p, @position),
         true <- p["schema"] == "wtr.position-public.v1",
         true <- position_coordinates?(p),
         true <-
           Enum.all?(
             ~w(altitude_m speed_m_s horizontal_accuracy_m fix_at received_at),
             &scalar?(p[&1])
           ),
         true <- p["fix_clock"] in ~w(trusted untrusted unknown),
         true <- text?(p["source"], 128),
         true <- p["quality"] in ~w(valid suspect invalid unavailable),
         true <- p["availability"] in ~w(available unavailable),
         true <- p["accuracy_kind"] in ~w(unknown bound estimate) do
      true
    else
      _ -> false
    end
  end

  defp position_coordinates?(%{
         "availability" => "unavailable",
         "latitude" => %{"value" => nil},
         "longitude" => %{"value" => nil}
       }),
       do: true

  defp position_coordinates?(p),
    do: coordinate?(p["latitude"], 90) and coordinate?(p["longitude"], 180)

  defp route?(%{"schema" => "wtr.recorded-route.v2", "segments" => segments} = route, records)
       when is_list(segments) do
    with true <- keys?(route, @route),
         true <- route["algorithm"] == "recorded-reports-gap-honest-v2",
         true <- route["status"] in ~w(empty partial complete),
         true <-
           route["reason"] in ~w(no_qualified_positions gaps_or_rejections all_positions_qualified),
         true <- Enum.all?(segments, &segment?/1),
         true <-
           Enum.all?(
             ~w(breaks rejected excluded),
             &(is_list(route[&1]) and length(route[&1]) <= 100)
           ),
         true <- Enum.all?(route["breaks"], &break?/1),
         true <- entries?(route, records, "rejected", "rejected"),
         true <- entries?(route, records, "excluded", "excluded") do
      eligible = Enum.filter(records, &(&1["eligibility"] == "eligible"))
      points = Enum.flat_map(segments, & &1["points"])

      route["record_count"] == length(records) and route["point_count"] == length(eligible) and
        route["segment_count"] == length(segments) and points == Enum.map(eligible, &point/1) and
        route["break_count"] == length(route["breaks"]) and
        route["sample_count"] == length(eligible) + route["rejected_count"]
    else
      _ -> false
    end
  end

  defp route?(_, _), do: false

  defp segment?(
         %{
           "schema" => "wtr.recorded-route-segment.v2",
           "points" => points,
           "point_count" => count
         } = segment
       )
       when is_list(points),
       do: map_size(segment) == 3 and points != [] and count == length(points)

  defp segment?(_), do: false

  defp entries?(route, records, key, eligibility) do
    schema =
      if key == "rejected",
        do: "wtr.recorded-route-rejection.v2",
        else: "wtr.recorded-route-exclusion.v2"

    expected =
      records
      |> Enum.filter(&(&1["eligibility"] == eligibility))
      |> Enum.map(fn r ->
        %{
          "schema" => schema,
          "id" => r["id"],
          "received_at" => r["received_at"],
          "reason" => r["reason"]
        }
      end)

    route[key] == expected and route[key <> "_count"] == length(expected)
  end

  defp break?(b) do
    keys?(b, @break) and b["schema"] == "wtr.recorded-route-break.v2" and
      Enum.all?(~w(after_point_id before_point_id reason), &text?(b[&1], 256)) and
      Enum.all?(~w(after_event_at before_event_at), &time?(b[&1])) and
      Enum.all?(~w(gap_ms center_distance_m), &scalar?(b[&1])) and
      Enum.all?(~w(excluded_ids rejected_ids), fn key ->
        is_list(b[key]) and length(b[key]) <= 100 and Enum.all?(b[key], &text?(&1, 256))
      end)
  end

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

  defp keys?(map, fields), do: is_map(map) and Enum.sort(Map.keys(map)) == Enum.sort(fields)
  defp text?(x, limit), do: is_binary(x) and byte_size(x) in 1..limit
  defp unique?(list), do: Enum.uniq(list) == list

  defp time?(%{"type" => "integer", "value" => n} = s),
    do: map_size(s) == 2 and is_integer(n) and n in 0..9_007_199_254_740_991

  defp time?(_), do: false
  defp scalar?(%{"type" => "null", "value" => nil} = s), do: map_size(s) == 2

  defp scalar?(%{"type" => type, "value" => n} = s),
    do: map_size(s) == 2 and type in ~w(number integer) and is_number(n)

  defp scalar?(_), do: false

  defp coordinate?(%{"value" => n} = s, limit),
    do: scalar?(s) and is_number(n) and abs(n) <= limit

  defp coordinate?(_, _), do: false
end
