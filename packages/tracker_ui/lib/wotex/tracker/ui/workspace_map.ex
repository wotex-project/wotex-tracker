defmodule Wotex.Tracker.UI.WorkspaceMap do
  @moduledoc """
  Produces the bounded public geographic scene for the persistent workspace.

  Coordinates remain reported claims. Map context never selects a canonical
  claim or supplies missing tracking evidence, including on an empty map.
  """
  alias Wotex.Tracker.UI.{LocationMap, MapPack, MapProjection, Presenter}

  @doc "Projects public asset entries and an optional admitted map pack."
  def project(
        entries,
        pack,
        revision,
        route \\ nil,
        mode \\ "inspect",
        boundary \\ nil,
        review \\ nil
      ) do
    markers = markers(entries, review)
    segments = if is_map(route), do: Map.get(route, :segments, []), else: []

    route_markers =
      for segment <- segments,
          point <- segment.points,
          do: %{
            position: %{
              "latitude" => %{"value" => point.latitude},
              "longitude" => %{"value" => point.displayed_longitude}
            }
          }

    all = frame_sources(markers ++ route_markers, boundary)
    coverage = if projectable?(all, pack), do: coverage(all, pack), else: "projection_unavailable"
    frame = frame(all, pack, coverage)
    markers = if coverage == "projection_unavailable", do: [], else: markers
    segments = if coverage == "projection_unavailable", do: [], else: segments

    %{
      schema: "wtr.workspace-map.v4",
      revision: to_string(revision),
      coverage: coverage,
      mode: mode,
      review: review,
      boundary: if(coverage != "projection_unavailable", do: boundary),
      bounds: frame,
      attribution: if(coverage == "available", do: pack.attribution),
      markers: Enum.map(markers, &marker(&1, frame)),
      lines: lines(pack, frame, coverage),
      labels: labels(pack, frame, coverage),
      route:
        Enum.with_index(segments, fn segment, index ->
          %{
            id: to_string(index),
            points:
              Enum.map(segment.points, fn p ->
                {x, y} = point(p.latitude, p.displayed_longitude, frame)

                %{
                  id: p.id,
                  x: x,
                  y: y,
                  latitude: p.latitude,
                  longitude: p.displayed_longitude,
                  at: Presenter.timestamp(p.event_at),
                  at_ms: p.event_at["value"],
                  source: p.source,
                  quality: p.quality
                }
              end)
          }
        end)
    }
  end

  defp markers(entries, nil) do
    case LocationMap.project(entries) do
      nil -> []
      map -> map.markers
    end
  end

  defp markers(_entries, _review), do: []

  defp frame_sources([], %{kind: "circle", latitude: lat, longitude: lon}),
    do: [frame_source(lat, lon)]

  defp frame_sources([], %{kind: "polygon", vertices: vertices}),
    do: Enum.map(vertices, &frame_source(&1.latitude, &1.longitude))

  defp frame_sources(reports, _), do: reports

  defp frame_source(lat, lon),
    do: %{position: %{"latitude" => %{"value" => lat}, "longitude" => %{"value" => lon}}}

  defp projectable?([], %MapPack{coverage: c}),
    do: MapProjection.supported?(c.south) and MapProjection.supported?(c.north)

  defp projectable?(markers, _),
    do: Enum.all?(markers, &MapProjection.supported?(&1.position["latitude"]["value"]))

  defp coverage(_, nil), do: "unconfigured"

  defp coverage(markers, %MapPack{} = pack) do
    if Enum.all?(markers, fn marker ->
         MapPack.covers?(
           pack,
           marker.position["latitude"]["value"],
           marker.position["longitude"]["value"]
         )
       end),
       do: "available",
       else: "outside_coverage"
  end

  defp frame([], %MapPack{coverage: c}, "available"),
    do:
      MapProjection.frame([{c.south, c.west}, {c.north, east(c.east, c.west)}],
        padding: 1.0,
        minimum_height_m: 0
      )

  defp frame(markers, _, coverage) when markers == [] or coverage == "projection_unavailable",
    do: %{west: -180.0, east: 180.0, south: -74.019543, north: 74.019543}

  defp frame(markers, _, _),
    do:
      MapProjection.frame(
        Enum.map(markers, &{&1.position["latitude"]["value"], &1.position["longitude"]["value"]})
      )

  defp marker(marker, frame) do
    latitude = marker.position["latitude"]["value"]
    longitude = marker.position["longitude"]["value"]
    {x, y} = point(latitude, longitude, frame)

    %{
      id: marker.marker_id,
      asset: marker.asset_id,
      title: marker.title,
      x: x,
      y: y,
      latitude: latitude,
      longitude: longitude,
      source: marker.position["source"],
      quality: marker.position["quality"],
      reported: Presenter.timestamp(marker.observed_at)
    }
  end

  defp lines(%MapPack{features: features}, frame, "available") do
    Enum.map(features, fn feature ->
      paths = Map.get(feature, :paths, [Map.get(feature, :points)])
      kind = Map.get(feature, :kind, "line")
      suffix = if kind == "area", do: " Z", else: ""

      data =
        Enum.map_join(paths, " ", fn points ->
          positions = Enum.map_join(points, " L ", &path_coordinate(&1, frame))

          "M " <> positions <> suffix
        end)

      %{class: feature.class, kind: kind, path: data}
    end)
  end

  defp lines(_, _, _), do: []

  defp path_coordinate({lat, lon}, frame) do
    {x, y} = point(lat, lon, frame)
    "#{x} #{y}"
  end

  defp labels(%MapPack{labels: labels}, frame, "available") do
    Enum.map(labels, fn label ->
      {x, y} = point(label.latitude, label.longitude, frame)
      %{text: label.text, class: label.class, angle: label.angle, x: x, y: y}
    end)
  end

  defp labels(_, _, _), do: []
  defp point(latitude, longitude, frame), do: MapProjection.point(latitude, longitude, frame)

  defp east(value, west) when value < west, do: value + 360
  defp east(value, _), do: value
end
