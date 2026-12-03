defmodule Core.World.PlanetaryTerrain do
  @moduledoc """
  Sparse, versioned elevation sampling from canonical cube-sphere tile addresses.

  The caller supplies a synchronous lookup of already available immutable tiles.
  Do not perform network or disk I/O in a simulation tick. This module does not
  load datasets, authorize movement, infer land/water, or convert vertical datums.
  Elevation is expressed relative to the named dataset datum, not implicitly
  the body's reference sphere.
  """

  alias Core.Universe.SurfaceCoordinates

  @side 33
  @intervals @side - 1
  @bytes @side * @side * 4
  @nodata -2_147_483_648
  @max_decimetres 1_000_000

  def side, do: @side
  def payload_bytes, do: @bytes
  def nodata, do: @nodata

  @doc """
  Sample one requested LOD without fallback. Lookup receives
  {body_id, face, level, i, j} and returns {:ok, tile} or {:error, reason}.
  Tiles contain key, revision, datum and samples (row-major signed little-endian
  int32 decimetres, including both boundaries). A missing or invalid corner
  makes the sample unavailable. Surface classification is explicitly unknown.
  """
  def sample(address, level, revision, datum, lookup)
      when is_binary(revision) and byte_size(revision) > 0 and
             is_binary(datum) and byte_size(datum) > 0 and is_function(lookup, 1) do
    with {:ok, %{key: key, u: u, v: v}} <- SurfaceCoordinates.tile_position(address, level),
         {:ok, tile} <- lookup.(key),
         :ok <- validate(tile, key, revision, datum),
         {:ok, elevation} <- interpolate(tile.samples, u, v) do
      {:ok,
       %{
         key: key,
         revision: revision,
         datum: datum,
         elevation_m: elevation,
         material: :unclassified
       }}
    else
      {:error, _} = error -> error
      _ -> {:error, :invalid_tile}
    end
  end

  def sample(_, _, _, _, _), do: {:error, :invalid_terrain_query}

  defp validate(
         %{key: key, revision: revision, datum: datum, samples: samples},
         key,
         revision,
         datum
       )
       when is_binary(samples) and byte_size(samples) == @bytes,
       do: :ok

  defp validate(_, _, _, _), do: {:error, :invalid_tile}

  defp interpolate(samples, u, v) do
    x = u * @intervals
    y = v * @intervals
    i = min(@intervals - 1, floor(x))
    j = min(@intervals - 1, floor(y))
    s = x - i
    t = y - j

    with {:ok, a} <- vertex(samples, i, j),
         {:ok, b} <- vertex(samples, i + 1, j),
         {:ok, c} <- vertex(samples, i, j + 1),
         {:ok, d} <- vertex(samples, i + 1, j + 1) do
      elevation =
        if s + t <= 1.0,
          do: a + s * (b - a) + t * (c - a),
          else: d + (1.0 - s) * (c - d) + (1.0 - t) * (b - d)

      {:ok, elevation}
    end
  end

  defp vertex(samples, i, j) do
    <<value::little-signed-integer-size(32)>> =
      binary_part(samples, (j * @side + i) * 4, 4)

    if value == @nodata or abs(value) > @max_decimetres,
      do: {:error, :terrain_unavailable},
      else: {:ok, value / 10.0}
  end
end
