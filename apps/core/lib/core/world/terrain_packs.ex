defmodule Core.World.TerrainPacks do
  @moduledoc """
  Immutable, bounded coarse Earth elevation pack snapshot.

  Load and verify on a setup/loader process, not on a simulation tick. The
  caller decodes the manifest using its existing JSON library. Lookup is pure
  and returns a sub-binary of the verified pack, not a disk read. Share one
  snapshot per dataset revision; do not load a separate copy per pilot.
  """

  alias Core.World.PlanetaryTerrain

  @faces ~w(px nx py ny pz nz)
  @tile_bytes 33 * 33 * 4
  @budget 64 * 1024 * 1024
  @max_level 7

  defstruct [:revision, :datum, :max_level, :bytes, packs: %{}]

  def byte_budget, do: @budget

  @doc "Validate all manifest entries and pack contents before publishing a snapshot."
  def load(directory, manifest) when is_binary(directory) do
    with {:ok, level, revision, entries} <- manifest_entries(manifest),
         {:ok, packs} <- read_packs(directory, entries) do
      {:ok,
       %__MODULE__{
         revision: revision,
         datum: "EGM2008",
         max_level: level,
         bytes: total_bytes(level),
         packs: packs
       }}
    end
  end

  def load(_, _), do: {:error, :invalid_manifest}

  defp manifest_entries(%{
         "format" => 1,
         "body_id" => "earth",
         "revision" => revision,
         "datum" => "EGM2008",
         "side" => 33,
         "tile_bytes" => @tile_bytes,
         "encoding" => "int32-le-decimetres",
         "nodata" => -2_147_483_648,
         "max_level" => level,
         "packs" => entries
       })
       when is_binary(revision) and byte_size(revision) in 1..256 and
              is_integer(level) and level in 0..@max_level and is_list(entries) do
    cond do
      total_bytes(level) > @budget ->
        {:error, :terrain_budget_exceeded}

      length(entries) != 6 * (level + 1) ->
        {:error, :invalid_manifest}

      true ->
        with {:ok, indexed} <- index_entries(entries, level) do
          {:ok, level, revision, indexed}
        end
    end
  end

  defp manifest_entries(_), do: {:error, :invalid_manifest}

  defp total_bytes(level) do
    Enum.reduce(0..level, 0, fn n, acc -> acc + 6 * pack_bytes(n) end)
  end

  defp pack_bytes(level), do: Integer.pow(4, level) * @tile_bytes

  defp index_entries(entries, max_level) do
    Enum.reduce_while(entries, {:ok, %{}}, fn entry, {:ok, acc} ->
      case entry_key(entry, max_level) do
        {:ok, key} ->
          if Map.has_key?(acc, key),
            do: {:halt, {:error, :invalid_manifest}},
            else: {:cont, {:ok, Map.put(acc, key, entry)}}

        :error ->
          {:halt, {:error, :invalid_manifest}}
      end
    end)
  end

  defp entry_key(
         %{"level" => level, "face" => face, "file" => file, "bytes" => bytes,
           "sha256" => hash},
         max_level
       )
       when is_integer(level) and level >= 0 and level <= max_level and
              face in @faces and is_binary(hash) do
    name = "L" <> String.pad_leading(Integer.to_string(level), 2, "0") <> "_" <> face <> ".bin"

    if file == name and bytes == pack_bytes(level) and
         Regex.match?(~r/\A[0-9a-f]{64}\z/, hash),
      do: {:ok, {level, face}},
      else: :error
  end

  defp entry_key(_, _), do: :error

  defp read_packs(directory, entries) do
    Enum.reduce_while(entries, {:ok, %{}}, fn {key, entry}, {:ok, acc} ->
      case read_pack(directory, entry) do
        {:ok, data} -> {:cont, {:ok, Map.put(acc, key, data)}}
        {:error, reason} -> {:halt, {:error, {:invalid_pack, key, reason}}}
      end
    end)
  end

  defp read_pack(directory, %{"file" => file, "bytes" => bytes, "sha256" => hash}) do
    path = Path.join(directory, file)

    # Read at most the declared length plus one byte, even if the file is oversized.
    with {:ok, %{type: :regular, size: ^bytes}} <- File.stat(path),
         {:ok, data} <- File.open(path, [:read, :binary], &IO.binread(&1, bytes + 1)),
         true <- is_binary(data) and byte_size(data) == bytes,
         true <- Base.encode16(:crypto.hash(:sha256, data), case: :lower) == hash do
      {:ok, data}
    else
      {:error, reason} -> {:error, reason}
      _ -> {:error, :size_or_hash_mismatch}
    end
  end

  @doc "Get a tile descriptor compatible with PlanetaryTerrain.sample/5; no I/O."
  def lookup(%__MODULE__{} = store, {"earth", face, level, i, j} = key)
      when face in @faces and is_integer(level) and level >= 0 and
             is_integer(i) and i >= 0 and is_integer(j) and j >= 0 do
    if level <= store.max_level do
      size = Integer.pow(2, level)

      with true <- i < size and j < size,
           {:ok, data} <- Map.fetch(store.packs, {level, face}) do
        offset = (j * size + i) * @tile_bytes

        {:ok,
         %{
           key: key,
           revision: store.revision,
           datum: store.datum,
           samples: binary_part(data, offset, @tile_bytes)
         }}
      else
        _ -> {:error, :terrain_unavailable}
      end
    else
      {:error, :terrain_unavailable}
    end
  end

  def lookup(_, _), do: {:error, :terrain_unavailable}

  @doc "Sample one level without fallback; elevation remains relative to EGM2008."
  def sample(%__MODULE__{} = store, address, level) do
    PlanetaryTerrain.sample(address, level, store.revision, store.datum, &lookup(store, &1))
  end
end
