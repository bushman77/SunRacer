defmodule Core.World.SurfaceStructureLayoutTest do
  use ExUnit.Case, async: true

  alias Core.World.{EarthArrival, SurfaceStructureLayout, SurfaceStructures}

  test "render boxes derive from every collision wall and three overhead roofs" do
    assert {:ok, %{buildings: buildings}} = SurfaceStructures.preview()
    layout = SurfaceStructureLayout.build(buildings)
    assert Enum.count(layout.boxes, &(&1.kind == :wall)) == 14
    assert Enum.count(layout.boxes, &(&1.kind == :roof)) == 3

    for building <- buildings, wall <- building.walls do
      assert Enum.any?(layout.boxes, fn box ->
               box.kind == :wall and box.x == (wall.min_x + wall.max_x) / 2 and
                 box.z == (wall.min_z + wall.max_z) / 2 and
                 box.width_m == wall.max_x - wall.min_x and
                 box.depth_m == wall.max_z - wall.min_z and
                 box.base_m == building.foundation_m and box.height_m == building.height_m
             end)
    end
  end

  test "live geometry permits public entrance and blocks wall sweep and depot occupancy" do
    assert {:ok, %{buildings: buildings}} = SurfaceStructures.preview()
    layout = SurfaceStructureLayout.build(buildings)

    assert SurfaceStructureLayout.clear_step?(layout, {-45, 0}, {-60, 0})
    refute SurfaceStructureLayout.clear_step?(layout, {-45, 5}, {-60, 5})
    refute SurfaceStructureLayout.clear_step?(layout, {60, -40}, {61, -40})
    assert SurfaceStructureLayout.clear_step?(layout, {0, 8}, {0, -42})
  end

  test "legacy surface checkpoints recover from walls or closed buildings only" do
    assert {:ok, %{buildings: buildings}} = SurfaceStructures.preview()
    layout = SurfaceStructureLayout.build(buildings)
    arrival = EarthArrival.arrival()
    depot = %{arrival | x: 60.0, z: -40.0}
    wall = %{arrival | x: -50.0, z: 5.0}
    office = %{arrival | x: 60.0, z: 35.0}

    assert SurfaceStructureLayout.recover(layout, depot) == arrival
    assert SurfaceStructureLayout.recover(layout, wall) == arrival
    assert SurfaceStructureLayout.recover(layout, office) == office

    assert SurfaceStructureLayout.recover(layout, EarthArrival.orbital_return()) ==
             EarthArrival.orbital_return()
  end
end
