defmodule Core.World.EarthTerrainTest do
  use ExUnit.Case, async: true
  alias Core.World.{EarthDem, EarthTerrain, StationInterior}

  test "local elevation contract agrees with client fixtures, including triangle interiors" do
    for {x, z, expected} <- [
          {0, 0, 0.0},
          {42, -42, 0.0},
          {251.5, -377.2, 48.650436399357865},
          {0, -930, 259.9132646676189},
          {499.9, -950.2, 183.1343757291532},
          {-125.7, -831.4, 263.9729213398179},
          {7999, 7999, 41.21494583637462}
        ] do
      assert_in_delta EarthTerrain.height(x, z, &EarthTerrain.procedural_vertex/2),
                      expected,
                      0.000001
    end

    assert EarthTerrain.height(0, 0) == 0.0
    assert EarthTerrain.height(0, -930, &EarthTerrain.procedural_vertex/2) > 200.0
  end

  test "terrain grades constrain ground movement but not level pad movement" do
    assert EarthTerrain.walkable_step?(0, 0, 0, 1)
    # This steep slope is specific to the original fictional dataset.
    unless EarthDem.available?() do
      refute EarthTerrain.walkable_step?(-1500, -710, -1500, -709.65)
      origin = %{room_id: "earth_surface", x: -1500.0, z: -710.0, yaw: 0.0}

      walked =
        StationInterior.step(
          origin,
          %{forward: -1.0, strafe: 0.0, turn: 0.0},
          0.1,
          "sol:surface:earth:arrival_site"
        )

      assert walked.z == origin.z
      assert walked.x == origin.x
    end

    for {x, z} <- [{0, 0}, {70, 70}, {-70, -70}] do
      assert EarthTerrain.height(x, z) == 0.0
    end
  end

  test "authoritative terrain sampling rejects unsupported coordinates" do
    half = EarthTerrain.coverage_half_m()

    for {x, z} <- [{0, 0}, {half, half}, {-half, -half}] do
      assert {:ok, height} = EarthTerrain.sample(x, z)
      assert height == EarthTerrain.height(x, z)
    end

    for {x, z} <- [{half + 0.1, 0}, {0, -half - 0.1}, {nil, 0}] do
      assert {:error, :terrain_unavailable} = EarthTerrain.sample(x, z)
      refute EarthTerrain.walkable_step?(0, 0, x, z)
    end

    refute EarthTerrain.walkable_step?(half + 1, 0, half + 1, 0)
    assert EarthTerrain.walkable_step?(half, 0, half, 0)
  end

  test "build-specific sample selection evaluates only the active terrain source" do
    expected = if EarthDem.available?(), do: :imported, else: :procedural

    selected =
      EarthDem.map_sample(
        0,
        0,
        fn elevation ->
          assert is_float(elevation)
          send(self(), :imported)
          :imported
        end,
        fn ->
          send(self(), :procedural)
          :procedural
        end
      )

    assert selected == expected
    assert_received ^expected
    refute_received :imported
    refute_received :procedural
  end

  test "signed DEM grid uses the same triangular interpolation, including its boundaries" do
    samples =
      for j <- 0..322, i <- 0..322, into: <<>> do
        <<i + 2 * j - 483::little-signed-integer-size(16)>>
      end

    assert_in_delta EarthDem.interpolate(samples, 0, 0), 0.0, 1.0e-9
    assert_in_delta EarthDem.interpolate(samples, 20, -15), -0.02, 1.0e-9
    assert_in_delta EarthDem.interpolate(samples, -9000, -9000), -48.3, 1.0e-9
    assert_in_delta EarthDem.interpolate(samples, 9000, 9000), 48.3, 1.0e-9
    assert is_binary(EarthDem.id())
  end
end
