defmodule Core.Universe.SurfaceSettlements do
  @moduledoc """
  Authored planetary civilization catalogue, independent of render tiles,
  pilot progression and passenger route authorization.

  Proposed settlements and facilities are planning records only. They do not
  create geometry, grant access, spawn NPCs or authorize interactions.
  Geographic anchors reuse canonical surface region addresses; individual
  facility placements remain unset until terrain and collision are surveyed.
  """

  alias Core.Universe.SurfaceRegions

  @gateway "sol:surface:earth:continental_gateway"
  @arrival "sol:surface:earth:arrival_site"

  @settlements %{
    @gateway => %{
      id: @gateway,
      name: "Continental Gateway",
      system_id: "sol",
      body_id: "earth",
      geographic_region: "North America",
      jurisdiction_id: "earth",
      surface_region_id: @arrival,
      status: :proposed,
      functions: [:passenger_transport, :freight_distribution, :freight_inspection],
      dependencies: [:water, :food, :power, :maintenance, :transport],
      orbital_station_id: "sol:base:earth",
      transit_route_id: "sol.earth.surface_taxi",
      facility_ids: [
        @gateway <> ":shuttle_terminal",
        @gateway <> ":freight_depot",
        @gateway <> ":freight_office"
      ]
    }
  }

  @facilities %{
    (@gateway <> ":shuttle_terminal") => %{
      id: @gateway <> ":shuttle_terminal",
      settlement_id: @gateway,
      name: "Shuttle Terminal",
      function: :passenger_transport,
      intended_access: :public,
      existing_contact_id: "return_shuttle"
    },
    (@gateway <> ":freight_depot") => %{
      id: @gateway <> ":freight_depot",
      settlement_id: @gateway,
      name: "Freight Depot",
      function: :freight_distribution,
      intended_access: :restricted
    },
    (@gateway <> ":freight_office") => %{
      id: @gateway <> ":freight_office",
      settlement_id: @gateway,
      name: "Freight Inspection Office",
      function: :freight_inspection,
      intended_access: :public,
      proposed_contact_id: @gateway <> ":npc:elias_mercer"
    }
  }

  @doc "Stable authored settlement IDs; does not enumerate terrain cells."
  def ids, do: @settlements |> Map.keys() |> Enum.sort()

  @doc "Resolve a proposed settlement and its canonical region anchor."
  def fetch(id) do
    with {:ok, settlement} <- Map.fetch(@settlements, id),
         {:ok, %{body_id: body, anchor: anchor}} <-
           SurfaceRegions.fetch(settlement.surface_region_id),
         true <- body == settlement.body_id do
      {:ok, Map.put(settlement, :anchor, anchor)}
    else
      :error -> {:error, :unknown_surface_settlement}
      _ -> {:error, :surface_region_unavailable}
    end
  end

  @doc "Find authored settlement IDs within an existing surface region."
  def ids_in_region(region_id) do
    Enum.filter(ids(), fn id ->
      Map.fetch!(@settlements, id).surface_region_id == region_id
    end)
  end

  @doc "Resolve a proposed facility; no surveyed placement or service authority."
  def fetch_facility(id) do
    case Map.fetch(@facilities, id) do
      {:ok, facility} ->
        {:ok, Map.merge(facility, %{status: :proposed, placement: nil})}

      :error ->
        {:error, :unknown_surface_facility}
    end
  end
end
