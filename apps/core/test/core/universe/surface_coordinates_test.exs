defmodule Core.Universe.SurfaceCoordinatesTest do
  use ExUnit.Case, async: true
  alias Core.Universe.SurfaceCoordinates, as: Surface

  test "all six faces have a stable address at their centre" do
    for {face, vector} <- [
          {"px", {1, 0, 0}},
          {"nx", {-1, 0, 0}},
          {"py", {0, 1, 0}},
          {"ny", {0, -1, 0}},
          {"pz", {0, 0, 1}},
          {"nz", {0, 0, -1}}
        ] do
      assert {:ok, %{face: ^face, i: 8192, j: 8192} = address} =
               Surface.from_direction("earth", vector, 0)

      assert {:ok, %{x: x, y: y, z: z}} = Surface.cartesian(address)
      assert_in_delta :math.sqrt(x * x + y * y + z * z), 6_371_000, 0.0001
      assert {:ok, {"earth", ^face, 8192, 8192}} = Surface.chunk_key(address)
      assert {:ok, saved} = Surface.dump(address)
      assert {:ok, ^address} = Surface.load(saved)
    end
  end

  test "cube edges and corners roundtrip without falling off the world" do
    for {x, y, z} <- [
          {1, 1, 1},
          {-1, -1, -1},
          {1, -1, 0},
          {0, 1, -1},
          {-1, 0, 1},
          {0, -1, 1},
          {0.99, 1, 0.25}
        ] do
      assert {:ok, address} = Surface.from_direction("earth", {x, y, z}, 12.0)
      assert Surface.valid?(address)
      assert {:ok, %{x: cx, y: cy, z: cz}} = Surface.cartesian(address)
      length = :math.sqrt(x * x + y * y + z * z)
      assert_in_delta cx, x / length * 6_371_012, 0.0001
      assert_in_delta cy, y / length * 6_371_012, 0.0001
      assert_in_delta cz, z / length * 6_371_012, 0.0001
    end
  end

  test "geographic poles, antimeridian and metre-scale differences" do
    assert {:ok, %{face: "pz"}} = Surface.from_lat_lon("earth", 90, 0)
    assert {:ok, %{face: "nz"}} = Surface.from_lat_lon("earth", -90, 0)
    {:ok, east} = Surface.from_lat_lon("earth", 0, 180)
    {:ok, west} = Surface.from_lat_lon("earth", 0, -180)
    assert east == west
    {:ok, a} = Surface.cartesian(east)
    {:ok, b} = Surface.cartesian(west)
    assert_in_delta a.x, b.x, 0.00001
    assert_in_delta a.y, b.y, 0.00001

    {:ok, start} = Surface.from_lat_lon("earth", 0, 0)
    {:ok, moved} = Surface.from_lat_lon("earth", 0, 180 / (:math.pi() * 6_371_000))
    {:ok, p} = Surface.cartesian(start)
    {:ok, q} = Surface.cartesian(moved)
    assert_in_delta q.y - p.y, 1.0, 0.00001
    assert {:ok, offset} = Surface.local_offset(start, moved)
    assert_in_delta offset.east_m, 1.0, 0.00001
    assert_in_delta offset.north_m, 0.0, 0.00001
    assert {:ok, roundtrip} = Surface.from_cartesian("earth", q)
    assert {:ok, recovered} = Surface.cartesian(roundtrip)
    assert_in_delta recovered.y, q.y, 0.00001
  end

  test "invalid coordinates and bodies without solid surfaces are rejected" do
    for body <- ["jupiter", "saturn", "uranus", "neptune", "sun", nil] do
      assert {:error, :invalid_surface_coordinates} = Surface.from_lat_lon(body, 0, 0)
    end

    for {lat, lon} <- [{91, 0}, {0, 181}, {nil, 0}] do
      assert {:error, :invalid_surface_coordinates} = Surface.from_lat_lon("earth", lat, lon)
    end

    assert {:error, :invalid_surface_coordinates} =
             Surface.from_direction("earth", {0, 0, 0}, 0)

    {:ok, address} = Surface.from_lat_lon("earth", 0, 0)
    refute Surface.valid?(%{address | i: -1})
    refute Surface.valid?(%{address | j: Surface.cells_per_face()})
    refute Surface.valid?(%{address | s: 1.0})
    refute Surface.valid?(%{address | face: "bad"})
    assert {:error, :invalid_surface_coordinates} = Surface.load(%{})
  end
end
