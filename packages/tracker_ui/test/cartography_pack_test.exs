defmodule Wotex.Tracker.UI.CartographyPackTest do
  use ExUnit.Case, async: true

  alias Wotex.Tracker.UI.{CartographyPack, MapContext, MapPack, RouteChart, WorkspaceMap}

  test "preserves polygon holes, separate paths and plain geographic names" do
    assert {:ok, pack} = MapPack.new(document())
    assert [%{kind: "area", paths: [outer, hole]}, %{kind: "line"}] = pack.features
    assert hd(outer) == List.last(outer)
    assert length(hole) == 4
    scene = WorkspaceMap.project([], pack, 1)
    assert scene.coverage == "available"
    assert hd(scene.lines).path =~ " Z M "
    assert hd(scene.labels).text == "Mariatorget"
    assert scene.attribution == "© OpenStreetMap contributors · ODbL"

    chart =
      RouteChart.project(%{
        "segments" => [
          %{
            "points" => [
              %{
                "id" => "a",
                "latitude" => %{"value" => 59.32},
                "longitude" => %{"value" => 18.06},
                "event_at" => %{"value" => 1_700_000_000_000},
                "source" => "gnss",
                "quality" => "valid"
              }
            ]
          }
        ]
      })

    assert %{lines: [%{class: "road"}]} = MapContext.project(pack, chart)
  end

  test "rejects malformed geometry, metadata, names and executable extensions" do
    valid = document()
    area = hd(valid["features"])
    label = hd(valid["labels"])

    invalid = [
      %{},
      Map.put(valid, "url", "https://example.com"),
      Map.put(valid, "id", "bad id"),
      Map.put(valid, "coverage", nil),
      put_in(valid, ["coverage", "north"], 91),
      Map.put(valid, "features", nil),
      Map.put(valid, "features", []),
      Map.put(valid, "features", [Map.put(area, "fill", "red")]),
      Map.put(valid, "features", [%{area | "class" => "script"}]),
      Map.put(valid, "features", [%{area | "paths" => []}]),
      Map.put(valid, "features", [%{area | "paths" => [[[59.31, 18.05], [59.32, 18.06]]]}]),
      Map.put(valid, "features", [
        %{area | "paths" => [[[59.31, 18.05], [59.32, 18.06], [59.33, 18.05], [59.34, 18.05]]]}
      ]),
      Map.put(valid, "features", [%{"class" => "road", "paths" => [[nil, [59.32, 18.06]]]}]),
      Map.put(valid, "features", [%{"class" => "road", "paths" => [[[59.31, 18.05], [60, 18]]]}]),
      Map.put(valid, "labels", nil),
      Map.put(valid, "labels", [Map.put(label, "url", "x")]),
      Map.put(valid, "labels", [%{label | "class" => "html"}]),
      Map.put(valid, "labels", [%{label | "angle" => 91}]),
      Map.put(valid, "labels", [%{label | "latitude" => 90}]),
      Map.put(valid, "labels", [%{label | "text" => "line\nbreak"}]),
      Map.put(valid, "labels", [%{label | "text" => ""}]),
      Map.put(valid, "labels", [%{label | "text" => <<255>>}])
    ]

    for input <- invalid, do: assert({:error, :invalid_map_pack} == MapPack.new(input))
    assert {:error, :invalid_map_pack} = CartographyPack.new(:invalid)
  end

  test "enforces independent feature, path, vertex and label budgets" do
    valid = document()
    road = List.last(valid["features"])
    path = hd(road["paths"])

    for input <- [
          Map.put(valid, "features", List.duplicate(road, 1025)),
          Map.put(valid, "features", [%{road | "paths" => List.duplicate(path, 17)}]),
          Map.put(valid, "features", [%{road | "paths" => [List.duplicate(hd(path), 513)]}]),
          Map.put(
            valid,
            "features",
            List.duplicate(
              %{road | "paths" => List.duplicate(List.duplicate(hd(path), 512), 16)},
              3
            )
          ),
          Map.put(valid, "labels", List.duplicate(hd(valid["labels"]), 129))
        ],
        do: assert({:error, :invalid_map_pack} == MapPack.new(input))
  end

  test "bundled cartography admits as attributed geographic data within the browser budget" do
    source = Application.app_dir(:wotex_tracker_ui, "priv/maps/stockholm-sodermalm.json")
    assert {:ok, pack} = source |> File.read!() |> Jason.decode!() |> MapPack.new()
    assert length(pack.features) == 927
    assert length(pack.labels) == 44
    assert MapPack.covers?(pack, 59.3193, 18.0595)
    scene = WorkspaceMap.project([], pack, "cartography")
    assert byte_size(Jason.encode!(scene)) < 524_288
    assert Enum.any?(scene.lines, &(&1.class == "water_area"))
    assert Enum.any?(scene.labels, &(&1.text == "Mariatorget"))
  end

  defp document do
    %{
      "schema" => "wtr.map-pack.v2",
      "id" => "stockholm",
      "revision" => "2026-10",
      "attribution" => "© OpenStreetMap contributors · ODbL",
      "coverage" => %{"south" => 59.30, "north" => 59.34, "west" => 18.04, "east" => 18.09},
      "features" => [
        %{
          "class" => "building",
          "paths" => [
            [[59.31, 18.05], [59.33, 18.05], [59.33, 18.08], [59.31, 18.05]],
            [[59.32, 18.06], [59.325, 18.06], [59.325, 18.07], [59.32, 18.06]]
          ]
        },
        %{"class" => "road", "paths" => [[[59.31, 18.05], [59.33, 18.08]]]}
      ],
      "labels" => [
        %{
          "class" => "park",
          "text" => "Mariatorget",
          "latitude" => 59.32,
          "longitude" => 18.06,
          "angle" => 0
        }
      ]
    }
  end
end
