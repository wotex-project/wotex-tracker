defmodule Wotex.Tracker.UI.MapProjectionTest do
  use ExUnit.Case, async: true
  alias Wotex.Tracker.UI.MapProjection

  test "metres use one scale in both axes at Stockholm and high latitudes" do
    for latitude <- [0.0, 59.3193, 85.0] do
      frame = MapProjection.frame([{latitude, 18.0595}])
      {x, y} = MapProjection.point(latitude, 18.0595, frame)

      {east, _} =
        MapProjection.point(
          latitude,
          18.0595 + 100 / (111_320 * :math.cos(latitude * :math.pi() / 180)),
          frame
        )

      {_, north} = MapProjection.point(latitude + 100 / 111_320, 18.0595, frame)
      assert_in_delta east - x, y - north, 0.02
      assert_in_delta x, 720, 0.001
    end
  end

  test "fits crossing reports without stretching or changing their longitudes" do
    points = [{10.0, 179.9}, {10.1, -179.9}]
    frame = MapProjection.frame(points)
    assert frame.east - frame.west < 1
    assert {_, _} = MapProjection.point(10.1, -179.9, frame)
    assert MapProjection.supported?(85)
    refute MapProjection.supported?(86)
    refute MapProjection.supported?(:invalid)
  end
end
