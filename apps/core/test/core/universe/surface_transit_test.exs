defmodule Core.Universe.SurfaceTransitTest do
  use ExUnit.Case, async: true

  alias Core.Universe.SurfaceTransit

  test "solid-body capability does not imply access" do
    for body <- ~w(mercury venus earth mars pluto) do
      assert SurfaceTransit.surface_capable?(body)
    end

    for body <- ["jupiter", "saturn", "uranus", "neptune", "sun", "unknown", nil] do
      refute SurfaceTransit.surface_capable?(body)
    end
  end

  test "only Earth has a registered development route" do
    assert {:ok,
            %{
              body_id: "earth",
              station_id: "sol:base:earth",
              destination_id: "sol:surface:earth:arrival_site",
              status: :development
            }} =
             SurfaceTransit.route_from("sol:base:earth")

    assert {:ok, %{status: :development}} =
             SurfaceTransit.boarding_route("sol:base:earth")

    for station <- [
          "sol:base:mercury",
          "sol:base:venus",
          "sol:base:uranus",
          "sol:starbase:green",
          "earth",
          nil
        ] do
      assert {:error, :surface_route_unavailable} = SurfaceTransit.route_from(station)
      assert {:error, :surface_route_unavailable} = SurfaceTransit.boarding_route(station)
    end
  end
end
