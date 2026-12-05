defmodule Core.World.SurfaceStructureLayoutTest do
  use ExUnit.Case, async: false

  alias Core.World.{EarthArrival, StationInterior, SurfaceStructureLayout, SurfaceStructures}

  test "render boxes derive from every collision wall and three overhead roofs" do
    assert {:ok, %{buildings: buildings}} = SurfaceStructures.preview()
    layout = SurfaceStructureLayout.build(buildings)
    assert Enum.count(layout.boxes, &(&1.kind == :wall)) == 14
    assert Enum.count(layout.boxes, &(&1.kind == :roof)) == 3

    for building <- buildings, wall <- building.walls do
      assert Enum.any?(layout.boxes, fn box ->
               box.kind == :wall and box.facility_id == building.facility_id and
                 box.x == (wall.min_x + wall.max_x) / 2 and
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

  test "commissioned walking blocks solid walls but allows public doors" do
    assert :ok = SurfaceStructureLayout.configure(true)
    on_exit(fn -> SurfaceStructureLayout.configure(false) end)

    assert length(SurfaceStructureLayout.public()) == 19
    region = EarthArrival.location(EarthArrival.station_id(), EarthArrival.arrival())
    assert region == EarthArrival.region_id()

    left = %{forward: 0.0, strafe: -1.0, turn: 0.0}
    right = %{left | strafe: 1.0}

    walk = fn x, z, input ->
      pose = %{EarthArrival.arrival() | x: x, z: z}

      Enum.reduce(1..20, pose, fn _, p ->
        StationInterior.step(p, input, 0.1, region)
      end)
    end

    wall = walk.(-45.0, 5.0, left)
    assert wall.x < -45.0 and wall.x > -48.5

    terminal = walk.(-45.0, 0.0, left)
    assert terminal.x < -60.0 and terminal.x > -68.1

    depot = walk.(45.0, -40.0, right)
    assert depot.x > 45.0 and depot.x < 48.5

    office = walk.(45.0, 35.0, right)
    assert office.x > 60.0 and office.x < 68.1

    assert SurfaceStructureLayout.recover(%{EarthArrival.arrival() | x: -50.0, z: 5.0}) ==
             EarthArrival.arrival()
  end

  test "commissioned office furniture shares collision and keeps public and staff routes open" do
    assert :ok = SurfaceStructureLayout.configure(true)
    on_exit(fn -> SurfaceStructureLayout.configure(false) end)

    boxes = SurfaceStructureLayout.public()
    assert Enum.count(boxes, &(&1.kind == :counter)) == 1
    assert Enum.count(boxes, &(&1.kind == :workstation)) == 1

    assert SurfaceStructureLayout.clear_step?({45, 35}, {66, 35})
    assert SurfaceStructureLayout.clear_step?({66, 35}, {66, 28})
    assert SurfaceStructureLayout.clear_step?({55, 35}, {55, 28})
    refute SurfaceStructureLayout.clear_step?({55, 28}, {66, 28})
    refute SurfaceStructureLayout.clear_step?({55, 42}, {66, 42})

    pose = %{EarthArrival.arrival() | x: 55.0, z: 28.0}
    right = %{forward: 0.0, strafe: 1.0, turn: 0.0}

    stopped =
      Enum.reduce(1..20, pose, fn _, p ->
        StationInterior.step(p, right, 0.1, EarthArrival.region_id())
      end)

    assert stopped.x > 55.0 and stopped.x < 58.5
    assert SurfaceStructureLayout.recover(%{pose | x: 61.0}) == EarthArrival.arrival()
  end

  test "structure heights and entry width fit the existing station avatar scale" do
    assert {:ok, %{buildings: [terminal, depot, office]}} = SurfaceStructures.preview()
    assert [terminal.height_m, depot.height_m, office.height_m] == [18.0, 24.0, 16.0]
    assert terminal.entrance.width_m == 6.0
    assert office.entrance.width_m == 6.0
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
