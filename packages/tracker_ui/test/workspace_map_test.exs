defmodule Wotex.Tracker.UI.WorkspaceMapTest do
  use ExUnit.Case, async: true
  alias Wotex.Tracker.UI.WorkspaceMap

  test "empty geography supplies neither position nor connecting route" do
    scene = WorkspaceMap.project([], nil, 1)
    assert scene.markers == []
    assert scene.lines == []
    assert scene.route == []
    assert scene.coverage == "unconfigured"
  end

  test "route evidence retains separate segments across the antimeridian" do
    point = fn id, lon ->
      %{
        id: id,
        latitude: 10.0,
        displayed_longitude: lon,
        event_at: %{"value" => 1_700_000_000_000},
        source: "gnss",
        quality: "valid"
      }
    end

    route = %{
      segments: [
        %{points: [point.("a", 179.9), point.("b", -179.9)]},
        %{points: [point.("c", 179.95)]}
      ]
    }

    scene = WorkspaceMap.project([], nil, 2, route, "review")
    assert length(scene.route) == 2
    assert scene.bounds.east - scene.bounds.west < 1
    assert Enum.map(hd(scene.route).points, & &1.longitude) == [179.9, -179.9]

    assert Enum.all?(scene.route, fn segment ->
             Enum.all?(segment.points, &(is_number(&1.x) && is_number(&1.y)))
           end)

    assert scene.markers == []
  end

  test "polar evidence remains available to the panel without a displaced map marker" do
    entry = %{
      id: "polar",
      title: "Tracker",
      href: nil,
      observed_at: %{"value" => 1_700_000_000_000},
      positions: [
        %{
          "availability" => "available",
          "latitude" => %{"value" => 90},
          "longitude" => %{"value" => 18},
          "source" => "gnss",
          "quality" => "valid"
        }
      ]
    }

    scene = WorkspaceMap.project([entry], nil, 3)
    assert scene.coverage == "projection_unavailable"
    assert scene.markers == []
    assert scene.route == []
    assert entry.positions |> hd() |> get_in(["latitude", "value"]) == 90
  end
end
