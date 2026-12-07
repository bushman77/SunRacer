defmodule Core.World.Ai3dGatewayMovementTest do
  use ExUnit.Case, async: false

  alias Core.World.{EarthArrival, StationInterior, SurfaceStructureLayout}

  test "commissioned AI3D walking is 3.6 m/s, including normalized diagonal movement" do
    previous = Application.get_env(:core, :earth_ai3d_layout)
    path = Path.join(System.tmp_dir!(), "ai3d-walk-#{System.unique_integer([:positive])}.tsv")

    on_exit(fn ->
      if previous == nil do
        Application.delete_env(:core, :earth_ai3d_layout)
      else
        Application.put_env(:core, :earth_ai3d_layout, previous)
      end

      SurfaceStructureLayout.configure(false)
      File.rm(path)
    end)

    File.write!(
      path,
      """
      ai3d_gateway_v1\t0123456789abcdef
      terminal\t-24.0\t-24.0\t-12.0\t-12.0
      freight\t8.0\t-24.0\t24.0\t-12.0
      inspection\t-24.0\t12.0\t-12.0\t24.0
      power\t8.0\t12.0\t24.0\t24.0
      habitation\t-24.0\t-54.0\t-12.0\t-36.0
      research\t8.0\t-58.0\t24.0\t-36.0
      """
    )

    Application.put_env(:core, :earth_ai3d_layout, path)
    assert :ok = SurfaceStructureLayout.configure(true)
    assert SurfaceStructureLayout.human_scale?()

    origin = EarthArrival.arrival()
    input = %{forward: 1.0, strafe: 0.0, turn: 0.0}

    walk = fn pose, axes, location ->
      Enum.reduce(1..10, pose, fn _, current ->
        StationInterior.step(current, axes, 0.1, location)
      end)
    end

    moved = walk.(origin, input, EarthArrival.region_id())
    assert_in_delta origin.z - moved.z, 3.6, 0.0001

    diagonal = walk.(origin, %{input | strafe: 1.0}, EarthArrival.region_id())

    assert_in_delta :math.sqrt(
                      :math.pow(diagonal.x - origin.x, 2) +
                        :math.pow(diagonal.z - origin.z, 2)
                    ),
                    3.6,
                    0.0001

    station = StationInterior.initial()
    orbital = walk.(station, input, "sol:base:earth")
    assert_in_delta station.z - orbital.z, 14.0, 0.0001

    assert :ok = SurfaceStructureLayout.configure(false)
    refute SurfaceStructureLayout.human_scale?()
    legacy = walk.(origin, input, EarthArrival.region_id())
    assert_in_delta origin.z - legacy.z, 14.0, 0.0001
  end
end
