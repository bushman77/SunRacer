defmodule Core.World.PlanetaryTerrainTest do
  use ExUnit.Case, async: true

  alias Core.Universe.SurfaceCoordinates, as: Surface
  alias Core.World.PlanetaryTerrain, as: Terrain

  @revision "fixture-v1"
  @datum "fixture-datum"

  defp address(i, j, s, t) do
    %{body_id: "earth", face: "px", i: i, j: j, s: s, t: t, height_m: 0.0}
  end

  defp tile(key, fun) do
    samples =
      for j <- 0..32, i <- 0..32, into: <<>> do
        <<fun.(i, j)::little-signed-integer-size(32)>>
      end

    %{key: key, revision: @revision, datum: @datum, samples: samples}
  end

  test "tile addressing uses the existing quadtree keys and normalized fractions" do
    point = address(8192, 4096, 0.5, 0.25)

    assert {:ok, %{key: {"earth", "px", 14, 8192, 4096}, u: 0.5, v: 0.25}} =
             Surface.tile_position(point, 14)

    assert {:ok, %{key: {"earth", "px", 1, 1, 0}, u: u, v: v}} =
             Surface.tile_position(point, 1)

    assert_in_delta u, 0.5 / 8192, 1.0e-12
    assert_in_delta v, 4096.25 / 8192, 1.0e-12

    assert {:ok, %{key: {"earth", "px", 14, 16383, 16383}, u: 1.0, v: 1.0}} =
             Surface.tile_position(address(16383, 16383, 1.0, 1.0), 14)

    assert {:error, :invalid_tile_query} = Surface.tile_position(point, 15)
  end

  test "samples signed elevation and both triangle interiors without trusting pilot height" do
    lookup = fn key -> {:ok, tile(key, fn i, j -> i * 10 + j * 20 - 100 end)} end

    for {s, t} <- [{0.1, 0.2}, {0.99, 0.99}, {0.0, 0.0}] do
      point = %{address(0, 0, s, t) | height_m: 999.0}

      assert {:ok, %{elevation_m: h, material: :unclassified, datum: @datum}} =
               Terrain.sample(point, 14, @revision, @datum, lookup)

      assert_in_delta h, 32 * s + 64 * t - 10, 1.0e-9
    end

    assert Terrain.payload_bytes() == 4356
  end

  test "missing, incompatible and no-data tiles fail closed" do
    point = address(0, 0, 0.5, 0.5)

    assert {:error, :terrain_unavailable} =
             Terrain.sample(point, 14, @revision, @datum, fn _ ->
               {:error, :terrain_unavailable}
             end)

    for change <- [
          %{revision: "old"},
          %{datum: "different"},
          %{key: {"mars", "px", 14, 0, 0}},
          %{samples: <<0>>}
        ] do
      assert {:error, :invalid_tile} =
               Terrain.sample(point, 14, @revision, @datum, fn key ->
                 {:ok, Map.merge(tile(key, fn _, _ -> 0 end), change)}
               end)
    end

    assert {:error, :terrain_unavailable} =
             Terrain.sample(point, 14, @revision, @datum, fn key ->
               {:ok, tile(key, fn _, _ -> Terrain.nodata() end)}
             end)
  end

  test "lookup follows distinct cube faces and adjacent tiles" do
    lookup = fn key ->
      send(self(), {:lookup, key})
      {:ok, tile(key, fn _, _ -> -250 end)}
    end

    for {lat, lon} <- [{0, 44.999}, {0, 45.001}, {89.99, 0}, {0, 179.99}, {0, -179.99}] do
      assert {:ok, point} = Surface.from_lat_lon("earth", lat, lon)

      assert {:ok, %{key: key, elevation_m: -25.0}} =
               Terrain.sample(point, 14, @revision, @datum, lookup)

      assert_receive {:lookup, ^key}
      assert {:ok, {body, face, i, j}} = Surface.chunk_key(point)
      assert key == {body, face, 14, i, j}
    end
  end
end
