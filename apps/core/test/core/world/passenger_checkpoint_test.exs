defmodule Core.World.PassengerCheckpointTest do
  use ExUnit.Case, async: true
  alias Core.Universe.{SurfaceCoordinates, SurfaceRegions, SurfaceTransit}
  alias Core.World.PassengerCheckpoint

  defp checkpoint do
    %{
      "version" => 1,
      "player_id" => 42,
      "ship_id" => 9,
      "voyage_number" => 0,
      "trip_id" => "server-trip-1",
      "route_id" => "sol.earth.surface_taxi",
      "route_revision" => 1,
      "station_id" => "sol:base:earth",
      "region_id" => "sol:surface:earth:arrival_site",
      "phase" => "outbound_transit",
      "surface_address" => nil
    }
  end

  test "passenger checkpoint pins the orbital berth separately from ground location" do
    trip = checkpoint()
    assert {:ok, ^trip} = PassengerCheckpoint.load(trip)
    assert {:ok, region} = SurfaceRegions.fetch(trip["region_id"])
    assert {:ok, saved} = SurfaceCoordinates.dump(region.anchor)
    surface = %{trip | "phase" => "surface", "surface_address" => saved}
    assert {:ok, ^surface} = PassengerCheckpoint.load(surface)
    returning = %{surface | "phase" => "return_transit"}
    assert {:ok, ^returning} = PassengerCheckpoint.load(returning)

    assert {:ok, %{status: :development}} =
             SurfaceTransit.boarding_route(trip["station_id"])
  end

  test "invalid identity, route, phase and surface body fail closed" do
    for patch <- [
          %{"ship_id" => 0},
          %{"player_id" => nil},
          %{"route_revision" => 2},
          %{"station_id" => "sol:base:mercury"},
          %{"region_id" => "fake"},
          %{"phase" => "surface"},
          %{"phase" => "unknown"},
          %{"version" => 2},
          %{"surface_address" => %{}}
        ] do
      assert {:error, :invalid_passenger_checkpoint} =
               PassengerCheckpoint.load(Map.merge(checkpoint(), patch))
    end

    {:ok, address} = SurfaceCoordinates.from_lat_lon("mars", 0, 0)
    {:ok, saved} = SurfaceCoordinates.dump(address)

    assert {:error, :invalid_passenger_checkpoint} =
             PassengerCheckpoint.load(%{
               checkpoint()
               | "phase" => "surface",
                 "surface_address" => saved
             })
  end
end
