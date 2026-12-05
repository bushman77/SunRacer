defmodule Core.Universe.SurfaceSettlementsTest do
  use ExUnit.Case, async: true

  alias Core.Universe.{SurfaceCoordinates, SurfaceRegions, SurfaceSettlements, SurfaceTransit}
  alias Core.World.{EarthArrival, StationAttendants}

  @gateway "sol:surface:earth:continental_gateway"
  @arrival "sol:surface:earth:arrival_site"

  test "settlement reuses the existing region anchor and faction identity" do
    assert SurfaceSettlements.ids() == [@gateway]
    assert SurfaceSettlements.ids_in_region(@arrival) == [@gateway]
    assert {:ok, settlement} = SurfaceSettlements.fetch(@gateway)
    assert {:ok, region} = SurfaceRegions.fetch(@arrival)
    assert settlement.anchor == region.anchor
    assert SurfaceCoordinates.valid?(settlement.anchor)
    assert settlement.body_id == region.body_id
    assert settlement.status == :proposed
    assert Core.Factions.exists?(settlement.jurisdiction_id)
  end

  test "initial facilities have stable unique IDs and no authorized placements" do
    assert {:ok, settlement} = SurfaceSettlements.fetch(@gateway)
    assert length(settlement.facility_ids) == 3
    assert Enum.uniq(settlement.facility_ids) == settlement.facility_ids

    for id <- settlement.facility_ids do
      assert {:ok, facility} = SurfaceSettlements.fetch_facility(id)
      assert facility.id == id
      assert facility.settlement_id == @gateway
      assert facility.status == :proposed
      assert facility.placement == nil
    end
  end

  test "the existing shuttle and attendant are preserved, proposed contacts are not spawned" do
    assert {:ok, settlement} = SurfaceSettlements.fetch(@gateway)
    assert {:ok, route} = SurfaceTransit.boarding_route(settlement.orbital_station_id)
    assert route.id == settlement.transit_route_id
    assert route.destination_id == @arrival
    assert route.status == :development
    assert EarthArrival.region_id() == @arrival

    assert {:ok, terminal} =
             SurfaceSettlements.fetch_facility(@gateway <> ":shuttle_terminal")

    assert [%{id: contact_id, name: "Earth Shuttle Attendant"}] =
             StationAttendants.public(@arrival)

    assert terminal.existing_contact_id == contact_id

    assert {:ok, office} = SurfaceSettlements.fetch_facility(@gateway <> ":freight_office")
    refute Enum.any?(StationAttendants.public(@arrival), &(&1.id == office.proposed_contact_id))
    assert {:error, :unknown_surface_region} = SurfaceRegions.fetch(@gateway)
    assert {:error, :surface_route_unavailable} = SurfaceTransit.boarding_route(@gateway)
  end

  test "unknown or malformed IDs fail without inventing settlements or facilities" do
    for id <- [nil, 42, "earth", "sol:surface:mars:unknown", %{}] do
      assert {:error, :unknown_surface_settlement} = SurfaceSettlements.fetch(id)
      assert {:error, :unknown_surface_facility} = SurfaceSettlements.fetch_facility(id)
      assert SurfaceSettlements.ids_in_region(id) == []
    end
  end
end
