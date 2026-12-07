defmodule Core.World.Ai3dGatewayWalkableTest do
  use ExUnit.Case, async: true

  alias Core.World.{Ai3dGatewayLayout, SurfaceStructureLayout}

  test "walkable footprint uses baked wall gaps instead of solid building bounds" do
    ids = ~w(terminal freight inspection power habitation research)
    rows = Enum.with_index(ids) |> Enum.map(fn {id, i} ->
      x = -30.0 + i * 10.0
      "#{id}\t#{x}\t-30.0\t#{x + 8.0}\t-22.0"
    end)
    walls = Enum.with_index(ids) |> Enum.flat_map(fn {id, i} ->
      x = -30.0 + i * 10.0
      [
        "wall\t#{id}\t#{x}\t-30.0\t#{x + 8.0}\t-29.7",
        "wall\t#{id}\t#{x}\t-22.3\t#{x + 3.0}\t-22.0",
        "wall\t#{id}\t#{x + 5.0}\t-22.3\t#{x + 8.0}\t-22.0"
      ]
    end)
    text = Enum.join(["ai3d_gateway_v2\t0123456789abcdef" | rows ++ walls], "\n")
    assert {:ok, buildings} = Ai3dGatewayLayout.parse(text)
    layout = SurfaceStructureLayout.build(buildings)
    assert layout.human_scale?
    assert length(layout.boxes) == 12
    assert SurfaceStructureLayout.clear_step?(layout, {-26.0, -20.0}, {-26.0, -25.0})
    refute SurfaceStructureLayout.clear_step?(layout, {-29.0, -20.0}, {-29.0, -25.0})
    refute SurfaceStructureLayout.clear_step?(layout, {-26.0, -25.0}, {-26.0, -31.0})
    assert {:error, :invalid_ai3d_layout} = Ai3dGatewayLayout.parse(
      Enum.join(["ai3d_gateway_v2\t0123456789abcdef" | rows], "\n"))
  end
end
