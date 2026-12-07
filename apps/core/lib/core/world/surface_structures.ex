defmodule Core.World.SurfaceStructures do
  @moduledoc """
  Proposed arrival-local building descriptors and pure swept wall collision.

  No live movement hook or rendering is enabled here. Only flat, surveyed
  candidates are supported; no implied terrain grading or construction.
  Wall rectangles are the geometry contract for a future shared renderer.
  """

  alias Core.World.{EarthSettlementSurvey, EarthTerrain}

  @wall_m 0.4
  @door_half_m 3.0
  @pilot_radius_m 1.5

  @doc "Preview only; rejects unsuitable terrain rather than inventing a foundation."
  def preview do
    survey = EarthSettlementSurvey.report()

    Enum.reduce_while(survey.candidates, {:ok, []}, fn candidate, {:ok, acc} ->
      case descriptor(candidate) do
        {:ok, building} -> {:cont, {:ok, [building | acc]}}
        error -> {:halt, error}
      end
    end)
    |> case do
      {:ok, buildings} ->
        {:ok,
         %{
           status: :preview,
           terrain_data_id: EarthTerrain.data_id(),
           buildings: Enum.reverse(buildings)
         }}

      error ->
        error
    end
  end

  defp descriptor(%{facility_id: id, bounds: bounds, survey: {:ok, report}}) do
    if report.within_terrain_limits? and report.relief_m == 0.0 do
      {height, entrance_side} = design(id)
      {walls, entrance} = walls(bounds, entrance_side)

      {:ok,
       %{
         facility_id: id,
         bounds: bounds,
         foundation_m: report.max_height_m,
         height_m: height,
         wall_thickness_m: @wall_m,
         walls: walls,
         entrance: entrance
       }}
    else
      {:error, :unsuitable_foundation}
    end
  end

  defp descriptor(_), do: {:error, :terrain_unavailable}

  defp design(id) do
    cond do
      String.ends_with?(id, ":shuttle_terminal") -> {18.0, :east}
      String.ends_with?(id, ":freight_depot") -> {24.0, nil}
      String.ends_with?(id, ":freight_office") -> {16.0, :west}
    end
  end

  defp walls(%{min_x: x0, max_x: x1, min_z: z0, max_z: z1}, entrance_side) do
    middle = (z0 + z1) / 2
    low = middle - @door_half_m
    high = middle + @door_half_m

    north = rect(x0, x1, z0, z0 + @wall_m)
    south = rect(x0, x1, z1 - @wall_m, z1)
    west = side(x0, x0 + @wall_m, z0, z1, low, high, entrance_side == :west)
    east = side(x1 - @wall_m, x1, z0, z1, low, high, entrance_side == :east)

    entrance =
      case entrance_side do
        :west -> %{side: :west, x: x0, z: middle, width_m: 2 * @door_half_m}
        :east -> %{side: :east, x: x1, z: middle, width_m: 2 * @door_half_m}
        nil -> nil
      end

    {[north, south] ++ west ++ east, entrance}
  end

  defp side(x0, x1, z0, z1, low, high, true),
    do: [rect(x0, x1, z0, low), rect(x0, x1, high, z1)]

  defp side(x0, x1, z0, z1, _low, _high, false), do: [rect(x0, x1, z0, z1)]

  defp rect(x0, x1, z0, z1), do: %{min_x: x0, max_x: x1, min_z: z0, max_z: z1}

  @doc """
  Conservative swept pilot clearance against wall and optional obstacle rectangles.

  Expands each wall by the fixed pilot radius on both axes. Touching counts
  as blocked. This is a pure local geometry check, not movement authority.
  """
  def clear_segment?(buildings, {x0, z0}, {x1, z1})
      when is_list(buildings) and is_number(x0) and is_number(z0) and is_number(x1) and
             is_number(z1) do
    Enum.all?([x0, z0, x1, z1], &EarthTerrain.covered?(&1, 0)) and
      Enum.all?(buildings, fn building ->
        radius = if Map.has_key?(building, :collision_walls), do: 0.30, else: @pilot_radius_m
        walls = Map.get(building, :collision_walls, building.walls)

        Enum.all?(walls ++ Map.get(building, :obstacles, []), fn wall ->
          not intersects?(wall, x0, z0, x1, z1, radius)
        end)
      end)
  end

  def clear_segment?(_, _, _), do: false

  defp intersects?(wall, x0, z0, x1, z1, radius) do
    with {:ok, x_low, x_high} <-
           interval(x0, x1 - x0, wall.min_x - radius, wall.max_x + radius),
         {:ok, z_low, z_high} <-
           interval(z0, z1 - z0, wall.min_z - radius, wall.max_z + radius) do
      max(0.0, max(x_low, z_low)) <= min(1.0, min(x_high, z_high))
    else
      :miss -> false
    end
  end

  defp interval(origin, delta, low, high) do
    if delta == 0 do
      if origin >= low and origin <= high, do: {:ok, 0.0, 1.0}, else: :miss
    else
      a = (low - origin) / delta
      b = (high - origin) / delta
      {:ok, min(a, b), max(a, b)}
    end
  end
end
