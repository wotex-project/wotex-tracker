defmodule Wotex.Tracker.UI.ProtectionPreview do
  @moduledoc """
  Projects boundary geometry and its explicit draft, review or receipt state.

  A saved preview describes a verified service definition, never device contact
  or an evaluated position. Invalid or unprojectable geometry has no overlay.
  """
  alias Wotex.Tracker.UI.MapProjection

  @states ~w(draft review saved unknown)

  defguardp longitude?(value) when is_number(value) and value >= -180 and value <= 180
  defguardp radius?(value) when is_number(value) and value > 0 and value <= 1_000_000

  @doc "Returns bounded map geometry without changing the rule's stored coordinates."
  def project(
        %{"kind" => "circle", "latitude" => lat, "longitude" => lon, "radius_m" => radius} =
          shape,
        state
      )
      when map_size(shape) == 4 and state in @states and is_number(lat) and
             longitude?(lon) and radius?(radius) do
    margin = radius / 111_195

    if MapProjection.supported?(lat - margin) and MapProjection.supported?(lat + margin),
      do: %{kind: "circle", latitude: lat, longitude: lon, radius: radius, state: state}
  end

  def project(%{"kind" => "polygon", "vertices" => vertices} = shape, state)
      when map_size(shape) == 2 and state in @states and is_list(vertices) and
             length(vertices) in 3..64 do
    if Enum.all?(vertices, &vertex?/1),
      do: %{
        kind: "polygon",
        vertices: Enum.map(vertices, &%{latitude: &1["latitude"], longitude: &1["longitude"]}),
        state: state
      }
  end

  def project(_, _), do: nil

  defp vertex?(%{"latitude" => lat, "longitude" => lon} = vertex),
    do: map_size(vertex) == 2 and MapProjection.supported?(lat) and longitude?(lon)

  defp vertex?(_), do: false
end
