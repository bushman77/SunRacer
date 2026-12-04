defmodule Core.World.SurfaceStructuresTest do
  use ExUnit.Case, async: true

  alias Core.Universe.SurfaceSettlements
  alias Core.World.{EarthTerrain, SurfaceStructures}

  test "preview descriptors have flat foundations outside the entire shuttle pad" do
    assert {:ok, preview} = SurfaceStructures.preview()
    assert preview.status == :preview
    assert preview.terrain_data_id == EarthTerrain.data_id()
    assert length(preview.buildings) == 3

    for building <- preview.buildings do
      assert {:ok, facility} = SurfaceSettlements.fetch_facility(building.facility_id)
      assert facility.placement == nil
      assert building.foundation_m == 0.0
      assert building.height_m > 0
      assert building.bounds.max_x <= -50 or building.bounds.min_x >= 50
    end
  end

  test "terminal and office have real entrance gaps and solid surrounding walls" do
    assert {:ok, %{buildings: [terminal, _depot, office] = buildings}} =
             SurfaceStructures.preview()

    assert terminal.entrance.side == :east
    assert office.entrance.side == :west
    assert SurfaceStructures.clear_segment?(buildings, {-45, 0}, {-60, 0})
    assert SurfaceStructures.clear_segment?(buildings, {45, 35}, {60, 35})
    refute SurfaceStructures.clear_segment?(buildings, {-45, 5}, {-60, 5})
    refute SurfaceStructures.clear_segment?(buildings, {45, 30}, {60, 30})
  end

  test "swept collision blocks thin walls even when both endpoints are clear" do
    assert {:ok, %{buildings: buildings}} = SurfaceStructures.preview()
    refute SurfaceStructures.clear_segment?(buildings, {45, -40}, {75, -40})
    refute SurfaceStructures.clear_segment?(buildings, {-75, 0}, {-60, 0})
    refute SurfaceStructures.clear_segment?(buildings, {-50, 5}, {-50, 5})
    refute SurfaceStructures.clear_segment?(buildings, {-45, 1.9}, {-60, 1.9})
  end

  test "central shuttle area and exterior approaches are unobstructed by preview walls" do
    assert {:ok, %{buildings: buildings}} = SurfaceStructures.preview()
    assert SurfaceStructures.clear_segment?(buildings, {0, 8}, {0, -42})
    assert SurfaceStructures.clear_segment?(buildings, {0, 8}, {-45, 8})
    assert SurfaceStructures.clear_segment?(buildings, {-45, 8}, {-45, 0})
    assert SurfaceStructures.clear_segment?(buildings, {0, 8}, {0, 35})
    assert SurfaceStructures.clear_segment?(buildings, {0, 35}, {45, 35})
    refute SurfaceStructures.clear_segment?(buildings, {0, 0}, {9000, 0})
  end
end
