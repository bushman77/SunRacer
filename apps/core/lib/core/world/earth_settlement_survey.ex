defmodule Core.World.EarthSettlementSurvey do
  @moduledoc """
  Proposed Continental Gateway survey rectangles in arrival-local metres.

  These candidates avoid the central shuttle approach and use existing
  graded terrain. A survey report is diagnostic only, not a committed
  facility location, construction permit or collision descriptor.
  """

  alias Core.World.{EarthDem, EarthTerrain, SurfaceFootprint}

  @gateway "sol:surface:earth:continental_gateway"

  @candidates [
    %{
      facility_id: @gateway <> ":shuttle_terminal",
      bounds: %{min_x: -60, max_x: -20, min_z: -50, max_z: -20}
    },
    %{
      facility_id: @gateway <> ":freight_depot",
      bounds: %{min_x: 20, max_x: 60, min_z: -50, max_z: -10}
    },
    %{
      facility_id: @gateway <> ":freight_office",
      bounds: %{min_x: 20, max_x: 50, min_z: 20, max_z: 50}
    }
  ]

  def candidates, do: @candidates

  @doc "Report the current build's local terrain provenance and candidate surveys."
  def report do
    %{
      terrain_data_id: EarthTerrain.data_id(),
      terrain_source: if(EarthDem.available?(), do: :imported_dem, else: :procedural),
      placement_status: :unapproved,
      candidates:
        Enum.map(@candidates, fn candidate ->
          Map.put(candidate, :survey, SurfaceFootprint.survey(candidate.bounds))
        end)
    }
  end
end
