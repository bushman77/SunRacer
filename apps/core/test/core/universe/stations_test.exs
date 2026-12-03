defmodule Core.Universe.StationsTest do
  use ExUnit.Case, async: true

  alias Core.Universe.{GreenStarbase, Stations}

  test "canonical identifiers name the starbase and the planetary bases" do
    assert Stations.green_id() == "sol:starbase:green"
    assert Stations.green_id() == GreenStarbase.id()
    assert Stations.forward_base_id("mercury") == "sol:base:mercury"
    assert Stations.forward_base_id("pluto") == "sol:base:pluto"
  end

  test "forward base identifiers only resolve for registered planets" do
    assert Stations.forward_base_body("sol:base:mercury") == {:ok, "mercury"}
    assert Stations.forward_base_body("sol:base:pluto") == {:ok, "pluto"}
    assert Stations.forward_base_body("sol:base:ceres") == :error
    assert Stations.forward_base_body("sol:base:") == :error
    assert Stations.forward_base_body("sol:starbase:green") == :error
    assert Stations.forward_base_body("mercury") == :error
    assert Stations.forward_base_body(nil) == :error
    assert Stations.forward_base_body(:"sol:base:mercury") == :error
  end

  test "Mercury and Earth are the only dockable forward bases in this milestone" do
    assert Stations.dockable_forward_base?("mercury")
    assert Stations.dockable_body("sol:base:mercury") == {:ok, "mercury"}

    assert Stations.dockable_forward_base?("earth")
    assert Stations.dockable_body("sol:base:earth") == {:ok, "earth"}

    for body <- ~w(venus mars jupiter saturn uranus neptune pluto) do
      refute Stations.dockable_forward_base?(body)
      refute Stations.dockable?(Stations.forward_base_id(body))
      assert Stations.dockable_body(Stations.forward_base_id(body)) == :error
    end
  end

  test "an undockable forward base is still a recognized station" do
    assert Stations.kind("sol:base:mars") == :forward_base
    assert Stations.name("sol:base:mars") == "Mars Forward Base"
    assert Stations.forward_base_body("sol:base:mars") == {:ok, "mars"}
  end

  test "dockable stations are the starbase, Mercury and Earth" do
    assert Stations.dockable?("sol:starbase:green")
    assert Stations.dockable?("sol:base:mercury")
    refute Stations.dockable?("sol:base:ceres")
    refute Stations.dockable?("sol:refinery:mercury")
    refute Stations.dockable?("")
    refute Stations.dockable?(nil)
    assert Stations.dockable?("sol:base:earth")
    assert Stations.dockable_ids() == ["sol:starbase:green", "sol:base:mercury", "sol:base:earth"]
  end

  test "station classes and pilot-facing names" do
    assert Stations.kind("sol:starbase:green") == :starbase
    assert Stations.kind("sol:base:mercury") == :forward_base
    assert Stations.kind("sol:refinery:mercury") == nil

    assert Stations.name("sol:starbase:green") == "Green Starbase"
    assert Stations.name("sol:base:mercury") == "Mercurial Forward Base"
    assert Stations.name("sol:base:ceres") == nil
    assert Stations.name(nil) == nil
  end

  test "only Green Starbase hosts attendants and kiosk services" do
    assert Stations.attendant_services?("sol:starbase:green")
    refute Stations.attendant_services?("sol:base:mercury")
    refute Stations.attendant_services?("sol:base:earth")
    refute Stations.attendant_services?(nil)
  end
end
