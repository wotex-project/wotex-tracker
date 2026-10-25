defmodule Wotex.Tracker.UI.ProtectionPreviewTest do
  use ExUnit.Case, async: true
  alias Wotex.Tracker.UI.ProtectionPreview

  test "circle geometry retains exact coordinates and an explicit receipt state" do
    shape = %{
      "kind" => "circle",
      "latitude" => 59.3193,
      "longitude" => 18.0595,
      "radius_m" => 250
    }

    for state <- ~w(draft review saved unknown) do
      assert %{kind: "circle", latitude: 59.3193, longitude: 18.0595, radius: 250, state: ^state} =
               ProtectionPreview.project(shape, state)
    end

    assert ProtectionPreview.project(shape, "active") == nil

    for invalid <- [
          Map.put(shape, "radius_m", 0),
          Map.put(shape, "radius_m", 1_000_001),
          Map.put(shape, "radius_m", "250"),
          Map.put(shape, "latitude", 90),
          Map.put(shape, "longitude", 181),
          Map.put(shape, "latitude", 85.05),
          Map.put(shape, "url", "https://example.com"),
          nil
        ],
        do: assert(ProtectionPreview.project(invalid, "draft") == nil)
  end

  test "polygon geometry is bounded, closed and never interpreted as a circle" do
    vertices = [
      %{"latitude" => 59.3, "longitude" => 179.9},
      %{"latitude" => 59.4, "longitude" => -179.9},
      %{"latitude" => 59.3, "longitude" => -179.8}
    ]

    shape = %{"kind" => "polygon", "vertices" => vertices}

    assert %{kind: "polygon", state: "review", vertices: projected} =
             ProtectionPreview.project(shape, "review")

    assert Enum.map(projected, & &1.longitude) == [179.9, -179.9, -179.8]

    for invalid <- [
          [],
          List.duplicate(hd(vertices), 65),
          [nil | vertices],
          [Map.put(hd(vertices), "latitude", 90) | vertices],
          [Map.put(hd(vertices), "url", "x") | vertices]
        ] do
      assert ProtectionPreview.project(%{shape | "vertices" => invalid}, "draft") == nil
    end
  end
end
