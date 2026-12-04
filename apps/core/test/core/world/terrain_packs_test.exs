defmodule Core.World.TerrainPacksTest do
  use ExUnit.Case, async: true

  alias Core.Universe.SurfaceCoordinates, as: Surface
  alias Core.World.TerrainPacks

  @moduletag :tmp_dir
  @faces ~w(px nx py ny pz nz)
  @tile_bytes 4356

  defp fixture(directory) do
    entries =
      for level <- 0..1, face <- @faces do
        size = Integer.pow(2, level)

        data =
          for j <- 0..(size - 1), i <- 0..(size - 1), into: <<>> do
            :binary.copy(<<-100 + 10 * i + 20 * j::little-signed-integer-size(32)>>, 1089)
          end

        name = "L0#{level}_#{face}.bin"
        File.write!(Path.join(directory, name), data)

        %{
          "level" => level,
          "face" => face,
          "file" => name,
          "bytes" => byte_size(data),
          "sha256" => Base.encode16(:crypto.hash(:sha256, data), case: :lower)
        }
      end

    %{
      "format" => 1,
      "body_id" => "earth",
      "revision" => "fixture-v1",
      "datum" => "EGM2008",
      "side" => 33,
      "tile_bytes" => @tile_bytes,
      "encoding" => "int32-le-decimetres",
      "nodata" => -2_147_483_648,
      "max_level" => 1,
      "packs" => entries
    }
  end

  test "verified packs resolve row-major offsets and sample without touching disk", %{
    tmp_dir: dir
  } do
    manifest = fixture(dir)
    assert {:ok, store} = TerrainPacks.load(dir, manifest)
    assert store.bytes == 30 * @tile_bytes
    assert store.max_level == 1
    File.rm!(Path.join(dir, "L01_px.bin"))

    key = {"earth", "px", 1, 1, 1}
    assert {:ok, %{key: ^key, samples: samples}} = TerrainPacks.lookup(store, key)
    assert byte_size(samples) == @tile_bytes
    assert <<-70::little-signed-integer-size(32), _::binary>> = samples

    assert {:ok, point} = Surface.from_lat_lon("earth", 0, 0)

    assert {:ok, %{elevation_m: -7.0, material: :unclassified}} =
             TerrainPacks.sample(store, point, 1)

    for invalid <- [
          {"earth", "px", 2, 0, 0},
          {"earth", "px", 1, 2, 0},
          {"mars", "px", 1, 0, 0},
          {"earth", "px", 1, -1, 0}
        ] do
      assert {:error, :terrain_unavailable} = TerrainPacks.lookup(store, invalid)
    end
  end

  test "rejects corrupt and missing packs before publishing", %{tmp_dir: dir} do
    manifest = fixture(dir)
    path = Path.join(dir, "L00_px.bin")
    File.write!(path, :binary.copy(<<0>>, @tile_bytes))

    assert {:error, {:invalid_pack, {0, "px"}, :size_or_hash_mismatch}} =
             TerrainPacks.load(dir, manifest)

    File.rm!(path)
    assert {:error, {:invalid_pack, {0, "px"}, :enoent}} = TerrainPacks.load(dir, manifest)
  end

  test "rejects malformed, duplicate, traversal and over-budget manifests", %{tmp_dir: dir} do
    manifest = fixture(dir)
    [first, second | rest] = manifest["packs"]

    for invalid <- [
          Map.put(manifest, "datum", "wrong"),
          Map.put(manifest, "packs", [first, first | rest]),
          Map.put(manifest, "packs", [Map.put(first, "file", "../escape"), second | rest]),
          Map.put(manifest, "packs", rest)
        ] do
      assert {:error, :invalid_manifest} = TerrainPacks.load(dir, invalid)
    end

    assert {:error, :terrain_budget_exceeded} =
             TerrainPacks.load(dir, Map.put(manifest, "max_level", 6))
  end
end
