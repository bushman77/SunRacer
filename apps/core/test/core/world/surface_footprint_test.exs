defmodule Core.World.SurfaceFootprintTest do
  use ExUnit.Case, async: true

  alias Core.Universe.SurfaceSettlements
  alias Core.World.{EarthSettlementSurvey, EarthTerrain, SurfaceFootprint}

  @bounds %{min_x: 0, max_x: 20, min_z: 0, max_z: 20}

  test "flat ground has zero relief and grade with nine shared vertices" do
    assert {:ok, report} = SurfaceFootprint.survey(@bounds, fn _, _ -> {:ok, 12.0} end)
    assert report.min_height_m == 12.0
    assert report.max_height_m == 12.0
    assert report.relief_m == 0.0
    assert report.max_grade == 0.0
    assert report.sampled_vertices == 9
    assert report.within_terrain_limits?
  end

  test "maximum grade uses both axes and both triangles, not just edge slopes" do
    sampler = fn x, z ->
      if x == 10 and z == 10, do: {:ok, 1.0}, else: {:ok, 0.0}
    end

    assert {:ok, report} = SurfaceFootprint.survey(@bounds, sampler)
    assert report.relief_m == 1.0
    assert_in_delta report.max_grade, :math.sqrt(2.0) / 10.0, 1.0e-10
    refute report.within_terrain_limits?
  end

  test "gentle terrain can exceed the relief limit independently of grade" do
    sampler = fn x, _z -> {:ok, x * 0.075} end
    assert {:ok, report} = SurfaceFootprint.survey(@bounds, sampler)
    assert_in_delta report.max_grade, 0.075, 1.0e-10
    assert report.relief_m == 1.5
    refute report.within_terrain_limits?
  end

  test "invalid, oversized and missing terrain fails closed" do
    assert {:error, :invalid_footprint} =
             SurfaceFootprint.survey(%{@bounds | max_x: 0})

    assert {:error, :unaligned_footprint} =
             SurfaceFootprint.survey(%{@bounds | max_x: 21})

    assert {:error, :terrain_unavailable} =
             SurfaceFootprint.survey(%{@bounds | max_x: 8010})

    assert {:error, :footprint_too_large} =
             SurfaceFootprint.survey(%{@bounds | max_x: 300, max_z: 300})

    assert {:error, :terrain_unavailable} =
             SurfaceFootprint.survey(@bounds, fn _, _ -> {:error, :missing} end)
  end

  test "real arrival surveys preserve proposed catalogue and remain unapproved" do
    report = EarthSettlementSurvey.report()
    assert report.terrain_data_id == EarthTerrain.data_id()
    assert report.terrain_source in [:imported_dem, :procedural]
    assert report.placement_status == :unapproved
    assert length(report.candidates) == 3

    for candidate <- report.candidates do
      assert {:ok, facility} = SurfaceSettlements.fetch_facility(candidate.facility_id)
      assert facility.placement == nil
      assert {:ok, survey} = candidate.survey
      assert survey.within_terrain_limits?
      assert survey.relief_m == 0.0

      bounds = candidate.bounds
      assert bounds.max_x <= -20 or bounds.min_x >= 20
    end
  end
end
