defmodule Core.World.SurfaceStructureLayout do
  @moduledoc """
  Development-only structure layout commissioned once at Core startup.

  Collision and public rendering boxes derive from surveyed walls and solid furniture.
  Disabled by default. Restart Core and rebuild both clients for changes.
  No per-tick terrain survey, database state or production activation.
  """

  alias Core.World.{EarthArrival, SurfaceStructures}

  @key {__MODULE__, :layout}
  @office_id "sol:surface:earth:continental_gateway:freight_office"

  def configure(false) do
    :persistent_term.erase(@key)
    :ok
  end

  def configure(true) do
    source =
      case Application.get_env(:core, :earth_ai3d_layout) do
        nil ->
          with {:ok, %{buildings: buildings}} <- SurfaceStructures.preview(), do: {:ok, buildings}

        path ->
          Core.World.Ai3dGatewayLayout.load(path)
      end

    with {:ok, buildings} <- source do
      :persistent_term.put(@key, build(buildings))
      :ok
    end
  end

  @doc "Build the immutable geometry from the surveyed structure descriptors."
  def build(buildings) do
    buildings = Enum.map(buildings, &furnish/1)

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

        furniture =
          Enum.map(building.furniture, fn piece ->
            box(
              piece.bounds,
              building.foundation_m,
              piece.height_m,
              piece.kind,
              building.facility_id
            )
          end)

        walls ++ [roof] ++ furniture
      end)

    human_scale? =
      buildings != [] and Enum.all?(buildings, &(Map.get(&1, :human_scale?) == true))

    %{buildings: buildings, boxes: boxes, human_scale?: human_scale?}
  end

  # The verified office is 20 by 30 units. Keep the central Z=35 aisle
  # and the six-unit west entrance clear. The staff side remains reachable.
  defp furnish(%{facility_id: @office_id, bounds: b} = building)
       when b.max_x - b.min_x == 20 and b.max_z - b.min_z == 30 do
    furniture = [
      furniture(:counter, b.min_x + 10, b.min_x + 13, b.min_z + 4, b.min_z + 11, 4.5),
      furniture(:workstation, b.min_x + 10, b.min_x + 14, b.min_z + 20, b.min_z + 24, 4.0)
    ]

    building
    |> Map.put(:furniture, furniture)
    |> Map.put(:obstacles, Enum.map(furniture, & &1.bounds))
  end

  defp furnish(building), do: Map.merge(building, %{furniture: [], obstacles: []})

  defp furniture(kind, x0, x1, z0, z1, height) do
    %{
      kind: kind,
      bounds: %{min_x: x0, max_x: x1, min_z: z0, max_z: z1},
      height_m: height
    }
  end

  def current, do: :persistent_term.get(@key, %{buildings: [], boxes: []})
  def public, do: current().boxes

  @doc "Whether the commissioned surface layout uses human-scale metres."
  def human_scale?, do: Map.get(current(), :human_scale?, false)

  def clear_step?(from, to), do: clear_step?(current(), from, to)

  def clear_step?(%{buildings: buildings}, from, to) do
    clear_pose?(buildings, from) and clear_pose?(buildings, to) and
      SurfaceStructures.clear_segment?(buildings, from, to)
  end

  @doc "Recover a legacy surface checkpoint inside new geometry or a closed depot."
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
