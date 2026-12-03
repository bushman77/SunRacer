defmodule Core.Universe.SurfaceRegions do
  @moduledoc """
  Authored surface destinations. The initial Earth spaceport is a planned
  endpoint on the full planet, not a replacement for the planet or a live
  simulation map. All addresses use body-fixed metres.
  """
  alias Core.Universe.SurfaceCoordinates

  @earth_arrival "sol:surface:earth:arrival_site"

  @doc "A proposed port anchor; initial development endpoint; not a production terrain world."
  def fetch(@earth_arrival) do
    # Provisional inland location, pending authored geography and terrain.
    # This does not claim an accurate real-world elevation or settlement.
    with {:ok, anchor} <- SurfaceCoordinates.from_lat_lon("earth", 45.0, -110.0) do
      {:ok, %{id: @earth_arrival, body_id: "earth", anchor: anchor,
        status: :development_ready, terrain_revision: 1,
        initial_content_radius_m: 8_000}}
    end
  end

  def fetch(_), do: {:error, :unknown_surface_region}
end
