defmodule Wotex.Tracker.UI.CartographyPack do
  @moduledoc """
  Admits attributed offline street cartography with polygon holes and labels.

  Version two adds bounded geographic areas, road hierarchy and plain-text names
  to the line-only map-pack contract. It admits no executable styling or URLs.
  """
  alias Wotex.Tracker.UI.MapPack

  @areas ~w(water_area park building)
  @lines ~w(road major_road path rail)
  @classes @areas ++ @lines
  @maximum_points 24_000

  @doc "Admits a closed version-two cartography document."
  def new(
        %{
          "schema" => "wtr.map-pack.v2",
          "coverage" => coverage,
          "features" => features,
          "labels" => labels
        } = document
      )
      when map_size(document) == 7 do
    with {:ok, pack} <- base(document, coverage),
         {:ok, features} <- features(features, pack),
         {:ok, labels} <- labels(labels, pack) do
      {:ok, %{pack | features: features, labels: labels}}
    else
      _ -> {:error, :invalid_map_pack}
    end
  end

  def new(_), do: {:error, :invalid_map_pack}

  defp base(document, %{"south" => south, "west" => west, "north" => north, "east" => east}) do
    document
    |> Map.drop(["labels"])
    |> Map.put("schema", "wtr.map-pack.v1")
    |> Map.put("features", [%{"class" => "road", "points" => [[south, west], [north, east]]}])
    |> MapPack.new()
  end

  defp base(_, _), do: :error

  defp features(features, pack) when is_list(features) and length(features) in 1..1024 do
    Enum.reduce_while(features, {:ok, [], 0}, fn input, {:ok, admitted, count} ->
      with {:ok, feature, size} <- feature(input, pack),
           true <- count + size <= @maximum_points do
        {:cont, {:ok, [feature | admitted], count + size}}
      else
        _ -> {:halt, :error}
      end
    end)
    |> case do
      {:ok, values, _} -> {:ok, Enum.reverse(values)}
      _ -> :error
    end
  end

  defp features(_, _), do: :error

  defp feature(%{"class" => class, "paths" => paths} = input, pack)
       when map_size(input) == 2 and class in @classes and
              is_list(paths) and length(paths) in 1..16 do
    kind = if class in @areas, do: "area", else: "line"

    Enum.reduce_while(paths, {:ok, [], 0}, fn points, {:ok, admitted, count} ->
      case path(points, pack, kind) do
        {:ok, path} -> {:cont, {:ok, [path | admitted], count + length(path)}}
        _ -> {:halt, :error}
      end
    end)
    |> case do
      {:ok, paths, count} ->
        {:ok, %{class: class, kind: kind, paths: Enum.reverse(paths)}, count}

      _ ->
        :error
    end
  end

  defp feature(_, _), do: :error

  defp path(points, pack, kind) when is_list(points) and length(points) in 2..512 do
    with true <- kind == "line" or (length(points) >= 4 and hd(points) == List.last(points)),
         true <- Enum.all?(points, &coordinate?(&1, pack)) do
      {:ok, Enum.map(points, fn [latitude, longitude] -> {latitude * 1.0, longitude * 1.0} end)}
    else
      _ -> :error
    end
  end

  defp path(_, _, _), do: :error

  defp coordinate?([latitude, longitude], pack), do: MapPack.covers?(pack, latitude, longitude)
  defp coordinate?(_, _), do: false

  defp labels(labels, pack) when is_list(labels) and length(labels) <= 128 do
    Enum.reduce_while(labels, {:ok, []}, fn input, {:ok, admitted} ->
      case label(input, pack) do
        {:ok, label} -> {:cont, {:ok, [label | admitted]}}
        _ -> {:halt, :error}
      end
    end)
    |> case do
      {:ok, values} -> {:ok, Enum.reverse(values)}
      _ -> :error
    end
  end

  defp labels(_, _), do: :error

  defp label(
         %{
           "class" => class,
           "text" => text,
           "latitude" => lat,
           "longitude" => lon,
           "angle" => angle
         } = input,
         pack
       )
       when map_size(input) == 5 and class in ~w(street water park place) and
              is_number(angle) and angle >= -90 and angle <= 90 do
    if text?(text) and MapPack.covers?(pack, lat, lon),
      do: {:ok, %{class: class, text: text, latitude: lat, longitude: lon, angle: angle}},
      else: :error
  end

  defp label(_, _), do: :error

  defp text?(text) when is_binary(text) and byte_size(text) in 1..128,
    do: String.valid?(text) and not Regex.match?(~r/[\x00-\x1F\x7F]/u, text)

  defp text?(_), do: false
end
