defmodule Wotex.Tracker.Service.RecordedHistory do
  @moduledoc false
  alias Wotex.Tracker.Service.{
    Codec,
    Credentials,
    Cursor,
    RecordingProjection,
    RecordingRequest,
    Store
  }

  def run(service, access, input, now) do
    with {:ok, request} <- RecordingRequest.new(input),
         {:ok, generation, position} <- resume(service, access, request, now),
         {:ok, page} <-
           Store.recorded_history(service.store, access, request, generation, position, now),
         :ok <- budget(page.rows),
         records = RecordingProjection.records(page.rows, service, access, request),
         route = RecordingProjection.route(records, input),
         {:ok, cursor} <- continuation(service, access, request, page, now) do
      value = %{
        "schema" => "wtr.route-history-page.v2",
        "thing_id" => input["thing_id"],
        "generation" => page.generation,
        "window" => Map.take(input, ~w(from_at to_at)),
        "policy" => route["policy"],
        "direction" => input["direction"],
        "records" => records,
        "route" => route,
        "coverage" => coverage(page, input),
        "continuity" => "page_local_only"
      }

      bounded(
        value
        |> Map.put("identity", "wtr-recorded-route-v2:sha256:" <> Codec.digest(value))
        |> Map.put("cursor", cursor)
      )
    end
  rescue
    _ -> {:error, :storage_unavailable}
  end

  def days(service, access, %{"schema" => "wtr.route-days-request.v2"} = input, now) do
    fields = ~w(schema thing_id from_at to_at event_time qualities max_gap_ms max_gap_m)

    with true <- Enum.sort(Map.keys(input)) == Enum.sort(fields),
         {:ok, request} <-
           RecordingRequest.new(
             Map.merge(input, %{
               "schema" => "wtr.route-history-request.v2",
               "page_size" => 100,
               "direction" => "forward",
               "cursor" => nil
             })
           ),
         {:ok, page} <- Store.recorded_days(service.store, access, request, now) do
      {:ok,
       %{
         "schema" => "wtr.route-days.v2",
         "thing_id" => input["thing_id"],
         "generation" => page.generation,
         "window" => Map.take(input, ~w(from_at to_at)),
         "event_time" => input["event_time"],
         "latest_at" => page.latest,
         "days" =>
           Enum.map(page.days, fn [day, count] -> %{"from_at" => day, "report_count" => count} end),
         "coverage" => page.coverage
       }}
    else
      false -> {:error, :invalid_request}
      error -> error
    end
  end

  def days(_, _, _, _), do: {:error, :invalid_request}

  defp budget(rows) do
    bytes = Enum.reduce(rows, 0, fn row, n -> n + byte_size(List.last(row)) end)

    if bytes > 1_000_000 do
      {:error, :response_too_large}
    else
      claims =
        Enum.reduce(rows, 0, fn row, n ->
          record = row |> List.last() |> Codec.decode!() |> Map.fetch!("record")
          n + length(Map.fetch!(record, "positions"))
        end)

      if claims <= 1000, do: :ok, else: {:error, :response_too_large}
    end
  end

  defp bounded(value) do
    case Codec.encode(value, 1_000_000) do
      {:ok, _} -> {:ok, value}
      _ -> {:error, :response_too_large}
    end
  end

  defp resume(_service, _access, %{input: %{"cursor" => nil}}, _now), do: {:ok, nil, nil}

  defp resume(service, access, request, now) do
    with {:ok, data} <-
           Cursor.open(key(service), binding(service, access), request.input["cursor"], now),
         true <-
           data["request_identity"] == request.identity and
             data["thing_id"] == request.input["thing_id"],
         {:ok, generation} <- Codec.generation(data["generation"]) do
      {:ok, generation, data["after"]}
    else
      false -> {:error, :invalid_cursor}
      error -> error
    end
  end

  defp continuation(_service, _access, _request, %{next: nil}, _now), do: {:ok, nil}

  defp continuation(service, access, request, page, now),
    do:
      Cursor.issue(
        key(service),
        binding(service, access),
        %{
          "kind" => "recorded_route",
          "thing_id" => request.input["thing_id"],
          "generation" => page.generation,
          "after" => page.next,
          "request_identity" => request.identity,
          "page_size" => request.input["page_size"]
        },
        now
      )

  defp coverage(%{coverage: "recorded"} = page, input) do
    cond do
      page.next != nil -> "more_pages"
      input["cursor"] != nil -> "page_only"
      input["anchor_report"] != nil -> "page_only"
      page.rows == [] -> "no_reports"
      true -> "complete_for_window"
    end
  end

  defp coverage(page, _input), do: page.coverage
  defp key(service), do: Credentials.derive_key(service.credentials, :cursor)

  defp binding(service, access),
    do: %{
      instance: service.credentials.instance_id,
      principal: access.principal,
      scope: access.scope,
      purpose: "recorded_route"
    }
end
