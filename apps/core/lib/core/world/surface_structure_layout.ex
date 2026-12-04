defmodule Core.World.SurfaceStructureLayout do
  @moduledoc """
  Development-only structure layout commissioned once at Core startup.

  Collision and public rendering boxes derive from the same surveyed walls.
  Disabled by default. Restart Core and rebuild both clients for changes.
  No per-tick terrain survey, database state or production activation.
  """

  alias Core.World.{EarthArrival, SurfaceStructures}

  @key {__MODULE__, :layout}

  def configure(false) do
    :persistent_term.erase(@key)
    :ok
  end

  def configure(true) do
    with {:ok, %{buildings: buildings}} <- SurfaceStructures.preview() do
      :persistent_term.put(@key, build(buildings))
      :ok
    end
  end

  @doc "Build the immutable geometry from the surveyed structure descriptors."
  def build(buildings) do
    boxes =
      Enum.flat_map(buildings, fn building ->
        walls =
          Enum.map(building.walls, fn wall ->
            box(wall, building.foundation_m, building.height_m, :wall, building.facility_id)
          end)

        roof =
          box(
            building.bounds,
            building.foundation_m + building.height_m,
            0.3,
            :roof,
            building.facility_id
          )

        walls ++ [roof]
      end)

    %{buildings: buildings, boxes: boxes}
  end

  def current, do: :persistent_term.get(@key, %{buildings: [], boxes: []})
  def public, do: current().boxes

  def clear_step?(from, to), do: clear_step?(current(), from, to)

  def clear_step?(%{buildings: buildings}, from, to) do
    clear_pose?(buildings, from) and clear_pose?(buildings, to) and
      SurfaceStructures.clear_segment?(buildings, from, to)
  end

  @doc "Recover a legacy surface checkpoint inside a new wall or closed depot."
  def recover(pose), do: recover(current(), pose)

  def recover(%{buildings: buildings}, %{room_id: "earth_surface", x: x, z: z} = pose) do
    if clear_pose?(buildings, {x, z}), do: pose, else: EarthArrival.arrival()
  end

  def recover(_layout, pose), do: pose

  defp clear_pose?(buildings, {x, z} = point) do
    SurfaceStructures.clear_segment?(buildings, point, point) and
      Enum.all?(buildings, fn building ->
        b = building.bounds

        not (is_nil(building.entrance) and x >= b.min_x and x <= b.max_x and
               z >= b.min_z and z <= b.max_z)
      end)
  end

  defp box(bounds, base, height, kind, facility_id) do
    %{
      kind: kind,
      facility_id: facility_id,
      x: (bounds.min_x + bounds.max_x) / 2,
      z: (bounds.min_z + bounds.max_z) / 2,
      base_m: base,
      width_m: bounds.max_x - bounds.min_x,
      depth_m: bounds.max_z - bounds.min_z,
      height_m: height
    }
  end
end
