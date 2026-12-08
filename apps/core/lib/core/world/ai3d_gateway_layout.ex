defmodule Core.World.Ai3dGatewayLayout do
  @moduledoc """
  Local development exterior-only AI3D settlement geometry.
  A checked local footprint file is required; no assets or JSON dependencies.
  """
  alias Core.World.{EarthTerrain, SurfaceStructures}

  @ids ~w(terminal freight inspection power habitation research)

  def load(path) do
    with {:ok, text} <- File.read(path),
         {:ok, buildings} <- parse(text) do
      {:ok, buildings}
    end
  end

  def parse(text) do
    case String.split(text, "\n", trim: true) do
      ["ai3d_gateway_v3\t" <> digest | rows] ->
        {door_rows, rest} = Enum.split_with(rows, &String.starts_with?(&1, "door\t"))

        with true <- length(door_rows) == 6,
             {:ok, buildings} <- parse(Enum.join(["ai3d_gateway_v2\t" <> digest | rest], "\n")),
             {:ok, doors} <- parse_doors(door_rows, buildings) do
          {:ok,
           Enum.map(buildings, fn building ->
             building
             |> Map.put(:facility_id, "sol:surface:earth:ai3dauto_#{digest}:#{building.id}")
             |> Map.put(:door, Map.fetch!(doors, building.id))
           end)}
        else
          _ -> {:error, :invalid_ai3d_layout}
        end

      ["ai3d_gateway_v2\t" <> digest | rows] ->
        if Regex.match?(~r/^[0-9a-f]{16}$/, digest) and length(rows) <= 9_006 do
          {footprints, walls} = Enum.split_with(rows, &(not String.starts_with?(&1, "wall\t")))

          with {:ok, buildings} <- parse_rows(footprints, digest),
               {:ok, collision} <- parse_walls(walls, buildings) do
            walkable =
              Enum.map(buildings, fn building ->
                %{building |
                  facility_id: "sol:surface:earth:ai3dwalk_#{digest}:#{building.id}",
                  entrance: %{mode: :held_open}}
                |> Map.put(:collision_walls, Map.fetch!(collision, building.id))
              end)

            if SurfaceStructures.clear_segment?(walkable, {0.0, 0.0}, {0.0, 8.0}),
              do: {:ok, walkable},
              else: {:error, :invalid_ai3d_layout}
          end
        else
          {:error, :invalid_ai3d_layout}
        end

      ["ai3d_gateway_v1\t" <> digest | rows] ->
        if Regex.match?(~r/^[0-9a-f]{16}$/, digest) and length(rows) == 6 do
          parse_rows(rows, digest)
        else
          {:error, :invalid_ai3d_layout}
        end

      _ ->
        {:error, :invalid_ai3d_layout}
    end
  end

  defp parse_rows(rows, digest) do
    parsed = Enum.map(rows, &parse_row(&1, digest))

    if Enum.all?(parsed, &match?({:ok, _}, &1)) do
      buildings = Enum.map(parsed, fn {:ok, building} -> building end)
      ids = Enum.map(buildings, & &1.id)
      bounds = Enum.map(buildings, & &1.bounds)

      if Enum.sort(ids) == Enum.sort(@ids) and disjoint?(bounds) and
           SurfaceStructures.clear_segment?(buildings, {0.0, 0.0}, {0.0, 8.0}) do
        {:ok, buildings}
      else
        {:error, :invalid_ai3d_layout}
      end
    else
      {:error, :invalid_ai3d_layout}
    end
  end

  defp parse_row(row, digest) do
    with [id, a, b, c, d] <- String.split(row, "\t"),
         true <- id in @ids,
         {x0, ""} <- Float.parse(a),
         {z0, ""} <- Float.parse(b),
         {x1, ""} <- Float.parse(c),
         {z1, ""} <- Float.parse(d),
         true <- -70 <= x0 and x0 < x1 and x1 <= 70,
         true <- -70 <= z0 and z0 < z1 and z1 <= 70,
         true <- Enum.all?([{x0, z0}, {x0, z1}, {x1, z0}, {x1, z1}], fn {x, z} ->
           EarthTerrain.height(x, z) == 0.0
         end) do
      bounds = %{min_x: x0, max_x: x1, min_z: z0, max_z: z1}

      {:ok,
       %{
         id: id,
         facility_id: "sol:surface:earth:ai3d_#{digest}:#{id}",
         bounds: bounds,
         human_scale?: true,
         foundation_m: 0.0,
         height_m: 5.0,
         wall_thickness_m: 0.4,
         walls: [bounds],
         entrance: nil
       }}
    else
      _ -> {:error, :invalid_ai3d_layout}
    end
  end

  defp parse_walls(rows, buildings) do
    bounds = Map.new(buildings, &{&1.id, &1.bounds})

    result =
      Enum.reduce_while(rows, {:ok, %{}}, fn row, {:ok, acc} ->
        with ["wall", id, a, b, c, d] <- String.split(row, "\t"),
             {:ok, box} <- Map.fetch(bounds, id),
             {x0, ""} <- Float.parse(a),
             {z0, ""} <- Float.parse(b),
             {x1, ""} <- Float.parse(c),
             {z1, ""} <- Float.parse(d),
             true <- x0 < x1 and z0 < z1,
             true <- x0 >= box.min_x - 0.16 and x1 <= box.max_x + 0.16,
             true <- z0 >= box.min_z - 0.16 and z1 <= box.max_z + 0.16 do
          rect = %{min_x: x0, max_x: x1, min_z: z0, max_z: z1}
          {:cont, {:ok, Map.update(acc, id, [rect], &[rect | &1])}}
        else
          _ -> {:halt, {:error, :invalid_ai3d_layout}}
        end
      end)

    with {:ok, collision} <- result,
         true <- Enum.sort(Map.keys(collision)) == Enum.sort(@ids),
         true <- Enum.all?(collision, fn {_id, rects} -> length(rects) <= 1500 end) do
      {:ok, collision}
    else
      _ -> {:error, :invalid_ai3d_layout}
    end
  end

  defp parse_doors(rows, buildings) do
    bounds = Map.new(buildings, &{&1.id, &1.bounds})

    Enum.reduce_while(rows, {:ok, %{}}, fn row, {:ok, acc} ->
      with ["door", id, a, b, c, d, duration] <- String.split(row, "\t"),
           {:ok, box} <- Map.fetch(bounds, id),
           false <- Map.has_key?(acc, id),
           {x0, ""} <- Float.parse(a),
           {z0, ""} <- Float.parse(b),
           {x1, ""} <- Float.parse(c),
           {z1, ""} <- Float.parse(d),
           {seconds, ""} <- Float.parse(duration),
           true <- x0 < x1 and z0 < z1 and seconds >= 0.1 and seconds <= 10.0,
           true <- x0 >= box.min_x - 0.2 and x1 <= box.max_x + 0.2,
           true <- z0 >= box.min_z - 0.2 and z1 <= box.max_z + 0.2 do
        door = %{id: id, seconds: seconds,
                 bounds: %{min_x: x0, max_x: x1, min_z: z0, max_z: z1}}
        {:cont, {:ok, Map.put(acc, id, door)}}
      else
        _ -> {:halt, {:error, :invalid_ai3d_layout}}
      end
    end)
  end

  defp disjoint?([]), do: true

  defp disjoint?([a | rest]) do
    Enum.all?(rest, fn b ->
      a.max_x <= b.min_x or b.max_x <= a.min_x or
        a.max_z <= b.min_z or b.max_z <= a.min_z
    end) and disjoint?(rest)
  end
end
