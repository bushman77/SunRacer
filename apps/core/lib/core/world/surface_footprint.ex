defmodule Core.World.SurfaceFootprint do
  @moduledoc """
  Bounded survey of axis-aligned rectangles on the Earth arrival terrain.

  Grid-aligned bounds allow exact extrema and maximum triangle grade for
  the existing piecewise planar surface. This is not placement authority:
  water, obstacles, clearance, paths and foundations require separate checks.
  No terrain modification or movement authorization occurs here.
  """

  alias Core.World.EarthTerrain

  @max_cells 400
  @max_grade 0.1
  @max_relief_m 1.0

  @doc """
  Survey local metre bounds using the authoritative arrival sample function.

  The optional sampler supports deterministic tests. It must represent the
  same grid-vertex surface and return {:ok, height} or an error.
  """
  def survey(bounds, sampler \\ &EarthTerrain.sample/2)

  def survey(%{min_x: x0, max_x: x1, min_z: z0, max_z: z1}, sampler)
      when is_integer(x0) and is_integer(x1) and is_integer(z0) and is_integer(z1) and
             is_function(sampler, 2) do
    step = EarthTerrain.grid_step()

    cond do
      x0 >= x1 or z0 >= z1 ->
        {:error, :invalid_footprint}

      not Enum.all?([x0, x1, z0, z1], &(rem(&1, step) == 0)) ->
        {:error, :unaligned_footprint}

      not EarthTerrain.covered?(x0, z0) or not EarthTerrain.covered?(x1, z1) ->
        {:error, :terrain_unavailable}

      div(x1 - x0, step) * div(z1 - z0, step) > @max_cells ->
        {:error, :footprint_too_large}

      true ->
        xs = Enum.to_list(x0..x1//step)
        zs = Enum.to_list(z0..z1//step)

        with {:ok, vertices} <- sample_vertices(xs, zs, sampler) do
          {:ok, report(xs, zs, vertices, step)}
        end
    end
  end

  def survey(_, _), do: {:error, :invalid_footprint}

  defp sample_vertices(xs, zs, sampler) do
    points = for x <- xs, z <- zs, do: {x, z}

    Enum.reduce_while(points, {:ok, %{}}, fn {x, z} = point, {:ok, acc} ->
      case sampler.(x, z) do
        {:ok, height} when is_number(height) and abs(height) <= 100_000 ->
          {:cont, {:ok, Map.put(acc, point, height)}}

        _ ->
          {:halt, {:error, :terrain_unavailable}}
      end
    end)
  end

  defp report(xs, zs, vertices, step) do
    {low, high} = vertices |> Map.values() |> Enum.min_max()

    grades =
      for x <- Enum.drop(xs, -1), z <- Enum.drop(zs, -1) do
        a = Map.fetch!(vertices, {x, z})
        b = Map.fetch!(vertices, {x + step, z})
        c = Map.fetch!(vertices, {x, z + step})
        d = Map.fetch!(vertices, {x + step, z + step})

        max(grade(b - a, c - a, step), grade(d - c, d - b, step))
      end

    max_grade = Enum.max(grades)
    relief = high - low

    %{
      min_height_m: low,
      max_height_m: high,
      relief_m: relief,
      max_grade: max_grade,
      sampled_vertices: map_size(vertices),
      grade_limit: @max_grade,
      relief_limit_m: @max_relief_m,
      within_terrain_limits?: max_grade <= @max_grade and relief <= @max_relief_m
    }
  end

  defp grade(dx, dz, step), do: :math.sqrt(dx * dx + dz * dz) / step
end
