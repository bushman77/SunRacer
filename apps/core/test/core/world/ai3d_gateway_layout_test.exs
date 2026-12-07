defmodule Core.World.Ai3dGatewayLayoutTest do
  use ExUnit.Case, async: true

  alias Core.World.{Ai3dGatewayLayout, SurfaceStructureLayout}

  test "six solid footprints preserve the shuttle approach and block exterior movement" do
    text =
      "ai3d_gateway_v1\t0123456789abcdef\n" <>
        "terminal\t-24.0\t-24.0\t-12.0\t-12.0\n" <>
        "freight\t8.0\t-24.0\t24.0\t-12.0\n" <>
        "inspection\t-24.0\t12.0\t-12.0\t24.0\n" <>
        "power\t8.0\t12.0\t24.0\t24.0\n" <>
        "habitation\t-24.0\t-54.0\t-12.0\t-36.0\n" <>
        "research\t8.0\t-58.0\t24.0\t-36.0\n"

    assert {:ok, buildings} = Ai3dGatewayLayout.parse(text)
    layout = SurfaceStructureLayout.build(buildings)
    assert length(layout.boxes) == 12
    assert SurfaceStructureLayout.clear_step?(layout, {0.0, 0.0}, {0.0, 8.0})
    refute SurfaceStructureLayout.clear_step?(layout, {0.0, -18.0}, {-18.0, -18.0})
    refute SurfaceStructureLayout.clear_step?(layout, {-18.0, -18.0}, {-17.0, -18.0})
    assert {:error, :invalid_ai3d_layout} = Ai3dGatewayLayout.parse(
      String.replace(text, "terminal", "invalid"))
  end
end
