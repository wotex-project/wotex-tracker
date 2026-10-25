defmodule Wotex.Tracker.UI.MapProjection do
  @moduledoc """
  Web Mercator coordinates on a uniformly scaled 1440 by 900 map plane.

  View bounds preserve projected aspect ratio so distance and circular overlays
  are not stretched independently along latitude and longitude axes.
  """
  @latitude_limit 85.05112878
  @degrees 180 / :math.pi()

  @doc "Whether a latitude can be represented by Web Mercator."
  def supported?(latitude), do: is_number(latitude) and abs(latitude) <= @latitude_limit

  @doc "Projects geographic coordinates into the workspace plane."
  def point(latitude, longitude, frame) do
    longitude = unwrap(longitude, (frame.west + frame.east) / 2)

    {Float.round((longitude - frame.west) / (frame.east - frame.west) * 1440, 3),
     Float.round(
       (northing(frame.north) - northing(latitude)) /
         (northing(frame.north) - northing(frame.south)) * 900,
       3
     )}
  end

  @doc "Fits geographic coordinates while preserving one scale in projected space."
  def frame(points, options \\ []) do
    {latitude, longitude} = hd(points)
    longitudes = Enum.map(points, fn {_, lon} -> unwrap(lon, longitude) end)
    northings = Enum.map(points, fn {lat, _} -> northing(lat) end)
    {west, east} = Enum.min_max(longitudes)
    {south, north} = Enum.min_max(northings)
    padding = Keyword.get(options, :padding, 1.4)

    minimum =
      Keyword.get(options, :minimum_height_m, 1400) /
        (111_320 * max(0.01, :math.cos(latitude / @degrees)))

    height = max(max((north - south) * padding, (east - west) * padding * 900 / 1440), minimum)
    height = max(height, 0.00001)
    width = height * 1440 / 900
    x = (west + east) / 2
    y = (north + south) / 2

    %{
      west: x - width / 2,
      east: x + width / 2,
      south: latitude(y - height / 2),
      north: latitude(y + height / 2)
    }
  end

  @doc "Returns a latitude's projected northing in angular Mercator units."
  def northing(latitude) do
    :math.log(:math.tan(:math.pi() / 4 + latitude / @degrees / 2)) * @degrees
  end

  defp latitude(y), do: (2 * :math.atan(:math.exp(y / @degrees)) - :math.pi() / 2) * @degrees
  defp unwrap(value, reference), do: value + 360 * Float.round((reference - value) / 360)
end
