defmodule Core.World.EarthDem do
  @moduledoc """
  Build-time imported local elevation grid, shared byte-for-byte with the
  client. Signed little-endian decimetres relative to the arrival datum.
  The extra 50 m border supports seam-safe normals at the region boundary.
  """
  @step 50
  @half 8050
  @side 323
  @path Path.expand("../../../priv/terrain/earth_arrival.b64", __DIR__)
  @external_resource @path
  @encoded File.read!(@path) |> String.trim()
  @samples if @encoded == "none", do: nil, else: Base.decode64!(@encoded)
  if @samples != nil and byte_size(@samples) != @side * @side * 2 do
    raise "Invalid Earth DEM sample count; rerun scripts/import_earth_dem.py"
  end

  @id if @samples,
        do: Base.encode16(:crypto.hash(:sha256, @samples), case: :lower),
        else: "procedural-v2"

  def available?, do: @samples != nil
  def id, do: @id

  def sample(x, z), do: interpolate(@samples, x, z)

  @doc "Select the imported sample transform or lazy fallback for this build."
  if @samples do
    def map_sample(x, z, imported, _fallback), do: imported.(sample(x, z))
  else
    def map_sample(_x, _z, _imported, fallback), do: fallback.()
  end

  def interpolate(nil, _, _), do: nil

  def interpolate(samples, x, z) do
    gx = max(0.0, min(@side - 1.0, (x + @half) / @step))
    gz = max(0.0, min(@side - 1.0, (z + @half) / @step))
    i = min(@side - 2, floor(gx))
    j = min(@side - 2, floor(gz))
    u = gx - i
    v = gz - j
    a = value(samples, i, j)
    b = value(samples, i + 1, j)
    c = value(samples, i, j + 1)
    d = value(samples, i + 1, j + 1)

    if u + v <= 1.0,
      do: a + u * (b - a) + v * (c - a),
      else: d + (1.0 - u) * (c - d) + (1.0 - v) * (b - d)
  end

  defp value(samples, i, j) do
    <<n::little-signed-integer-size(16)>> =
      binary_part(samples, (j * @side + i) * 2, 2)

    n / 10.0
  end
end
