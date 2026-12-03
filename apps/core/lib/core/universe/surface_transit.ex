defmodule Core.Universe.SurfaceTransit do
  @moduledoc """
  Initial SOL passenger-route catalog. A physical surface, a dockable
  orbital station and a commissioned route are independent capabilities.
  No route is commissioned until the persistent passenger lifecycle and
  both playable endpoints exist. This module never moves a pilot or ship.
  """

  alias Core.Universe.{Sol, Stations, SurfaceRegions}

  @solid_bodies ~w(mercury venus earth mars pluto)
  @earth_route %{
    id: "sol.earth.surface_taxi",
    revision: 1,
    body_id: "earth",
    station_id: "sol:base:earth",
    destination_id: "sol:surface:earth:arrival_site",
    status: :uncommissioned
  }

  @doc "Whether a registered SOL body has a solid surface, not landing permission."
  def surface_capable?(body_id),
    do: Sol.destination?(body_id) and body_id in @solid_bodies

  @doc "Read the planned route from its canonical orbital station."
  def route_from(station_id) do
    with {:ok, body_id} <- Stations.dockable_body(station_id),
         true <- surface_capable?(body_id),
         true <- station_id == @earth_route.station_id,
         {:ok, %{body_id: ^body_id}} <- SurfaceRegions.fetch(@earth_route.destination_id) do
      {:ok, @earth_route}
    else
      _ -> {:error, :surface_route_unavailable}
    end
  end

  @doc "No passenger trip may start through the initial uncommissioned catalog."
  def boarding_route(station_id) do
    with {:ok, _route} <- route_from(station_id) do
      {:error, :surface_service_uncommissioned}
    end
  end
end
