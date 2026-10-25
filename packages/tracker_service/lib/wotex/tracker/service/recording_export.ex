defmodule Wotex.Tracker.Service.RecordingExport do
  @moduledoc false
  alias Wotex.Tracker.Service.{Codec, RecordedHistory, RecordingProjection, RecordingRequest}
  @maximum_reports 2000
  @maximum_bytes 3_000_000

  def run(service, access, input, now) do
    with true <-
           is_map(input) and input["cursor"] == nil and not Map.has_key?(input, "anchor_report"),
         {:ok, _} <- RecordingRequest.new(input),
         {:ok, pages} <-
           collect(
             service,
             access,
             Map.merge(input, %{"page_size" => 100, "direction" => "forward"}),
             now,
             [],
             0,
             0
           ) do
      records = pages |> Enum.reverse() |> Enum.flat_map(& &1["records"])
      first = List.last(pages)
      route = RecordingProjection.route(records, input)

      value = %{
        "schema" => "wtr.recorded-route-export.v1",
        "thing_id" => input["thing_id"],
        "generation" => first["generation"],
        "window" => first["window"],
        "policy" => route["policy"],
        "coverage" => "complete_for_window",
        "continuity" => "complete_window",
        "records" => records,
        "route" => route
      }

      case encode(value) do
        {:ok, bytes} ->
          publish(value, bytes)

        _ ->
          {:error, :export_limit}
      end
    else
      false -> {:error, :invalid_request}
      error -> error
    end
  end

  defp publish(value, bytes) do
    identity = :crypto.hash(:sha256, bytes) |> Base.encode16(case: :lower)
    result = Map.put(value, "identity", "wtr-recorded-export-v1:sha256:" <> identity)

    case encode(result) do
      {:ok, _} -> {:ok, result}
      _ -> {:error, :export_limit}
    end
  end

  @doc false
  def encode(value, maximum \\ @maximum_bytes) do
    Wotex.JSON.encode(value,
      max_bytes: maximum,
      max_depth: 64,
      max_nodes: 1_000_000,
      max_string_bytes: 262_144,
      max_collection_size: 4096
    )
  end

  defp collect(service, access, input, now, pages, count, bytes) do
    with {:ok, page} <- RecordedHistory.run(service, access, input, now) do
      count = count + length(page["records"])
      bytes = bytes + byte_size(Codec.encode!(page))

      cond do
        page["coverage"] == "unattributable_legacy_data" ->
          {:error, :unsupported}

        count > @maximum_reports or bytes > @maximum_bytes ->
          {:error, :export_limit}

        is_nil(page["cursor"]) ->
          {:ok, [page | pages]}

        true ->
          collect(
            service,
            access,
            Map.put(input, "cursor", page["cursor"]),
            now,
            [page | pages],
            count,
            bytes
          )
      end
    end
  end
end
