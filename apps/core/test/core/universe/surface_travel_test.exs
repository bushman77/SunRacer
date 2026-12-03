defmodule Core.Universe.SurfaceTravelTest do
  use ExUnit.Case, async: true
  alias Core.Universe.SurfaceCoordinates, as: Surface

  test "movement crosses cube faces and the antimeridian without a local boundary" do
    {:ok, start} = Surface.from_lat_lon("earth", 0, 44.99)
    assert {:ok, %{face: "py"} = next} = Surface.advance(start, 3000, 0)
    assert start.face == "px"
    assert {:ok, distance} = Surface.distance_m(start, next)
    assert_in_delta distance, 3000, 0.0001

    {:ok, west} = Surface.from_lat_lon("earth", 0, 179.99)
    assert {:ok, east} = Surface.advance(west, 3000, 0)
    assert {:ok, %{y: y}} = Surface.cartesian(east)
    assert y < 0
    assert {:ok, distance} = Surface.distance_m(west, east)
    assert_in_delta distance, 3000, 0.0001
  end

  test "a great-circle step passes over a geographic pole" do
    {:ok, start} = Surface.from_lat_lon("earth", 89.99, 0)
    assert {:ok, %{face: "pz"} = next} = Surface.advance(start, 0, 3000)
    assert {:ok, %{x: x, z: z}} = Surface.cartesian(next)
    assert x < 0 and z > 0
    assert {:ok, distance} = Surface.distance_m(start, next)
    assert_in_delta distance, 3000, 0.0001
    assert {:ok, ^start} = Surface.advance(start, 0, 0)
  end

  test "radius query includes neighboring faces and all sampled points in the cap" do
    {:ok, start} = Surface.from_lat_lon("earth", 0, 45)
    assert {:ok, tiles} = Surface.tiles_within(start, 2500, 14)
    keys = MapSet.new(tiles)
    assert Enum.any?(tiles, fn {_, face, _, _, _} -> face == "px" end)
    assert Enum.any?(tiles, fn {_, face, _, _, _} -> face == "py" end)
    assert length(tiles) == MapSet.size(keys)

    for east <- [-1700, 0, 1700], north <- [-1700, 0, 1700] do
      {:ok, point} = Surface.advance(start, east, north)
      {:ok, {body, face, i, j}} = Surface.chunk_key(point)
      assert MapSet.member?(keys, {body, face, 14, i, j})
    end
  end

  test "radius query supports coarser distant tiles and fails closed on budget" do
    {:ok, start} = Surface.from_lat_lon("earth", 45, -110)
    assert {:ok, tiles} = Surface.tiles_within(start, 50_000, 9, 512)
    assert length(tiles) > 0
    assert length(tiles) <= 512
    assert Enum.all?(tiles, fn {_, _, level, _, _} -> level == 9 end)
    assert {:error, :tile_budget_exceeded} = Surface.tiles_within(start, 50_000, 14, 1)
    assert {:error, :invalid_tile_query} = Surface.tiles_within(start, -1, 14)
    assert {:error, :invalid_tile_query} = Surface.tiles_within(start, 1, 15)
    assert {:error, :invalid_surface_coordinates} = Surface.advance(start, "east", 0)
    {:ok, mars} = Surface.from_lat_lon("mars", 45, -110)
    assert {:error, :invalid_surface_coordinates} = Surface.distance_m(start, mars)
  end
end
