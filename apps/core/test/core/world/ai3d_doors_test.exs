defmodule Core.World.Ai3dDoorsTest do
  use ExUnit.Case, async: true
  alias Core.World.Ai3dDoors

  test "opens on approach, blocks until open, stays open for another pilot and closes after clearance" do
    bounds = %{min_x: -1.0, max_x: 1.0, min_z: 0.0, max_z: 0.3}
    buildings = [%{facility_id: "sol:surface:earth:ai3dauto_0123456789abcdef:terminal",
                   door: %{id: "terminal", bounds: bounds, seconds: 1.0}}]
    assert Ai3dDoors.gates(buildings, %{}) == [bounds]
    near = %{x: 0.0, z: 3.0}
    opening = Ai3dDoors.advance(buildings, %{}, [near], 0.5)
    assert opening["terminal"].fraction == 0.5
    refute Ai3dDoors.clear_segment?(Ai3dDoors.gates(buildings, opening), {0, 1}, {0, -1})
    opened = Ai3dDoors.advance(buildings, opening, [near], 0.5)
    assert opened["terminal"].fraction == 1.0
    assert Ai3dDoors.clear_segment?(Ai3dDoors.gates(buildings, opened), {0, 1}, {0, -1})
    held = Ai3dDoors.advance(buildings, opened, [%{x: 0.0, z: -0.1}], 10.0)
    assert held["terminal"].fraction == 1.0
    delayed = Ai3dDoors.advance(buildings, held, [], 0.5)
    assert delayed["terminal"].fraction == 1.0
    closed = Ai3dDoors.advance(buildings, delayed, [], 1.0)
    assert closed["terminal"].fraction == 0.0
    assert [%{door_fraction: 0.0}] = Ai3dDoors.public(buildings, closed)
  end
end
