#!/usr/bin/env python3
"""Extend the verified local near pack with middle meshes and impostors.

Original archives and near models remain untouched. No network downloads.
"""
import argparse
import base64
import hashlib
import json
from pathlib import Path
import shutil
import struct
import subprocess
import sys
import tempfile
import zipfile

from inspect_earth_tree_sources import unpack
from prepare_earth_tree_models import command, validate_tree, SPECIMENS
from setup_earth_tree_models import OUTPUT
from setup_earth_materials import atomic_write

MID_LIMIT = 2000
MID_BYTES = 3 * 1024 * 1024
PNG_BYTES = 2 * 1024 * 1024


def record(data, **extra):
    return {"base64": base64.b64encode(data).decode("ascii"),
            "sha256": hashlib.sha256(data).hexdigest(), **extra}


def mid_record(data):
    count = validate_tree(data)
    if count > MID_LIMIT or len(data) > MID_BYTES:
        raise ValueError(f"Mid model budget exceeded: {count} triangles / {len(data)} bytes")
    return record(data, triangles=count)


def impostor_record(data):
    if (not 33 <= len(data) <= PNG_BYTES or
            data[:8] != b"\x89PNG\r\n\x1a\n" or data[12:16] != b"IHDR"):
        raise ValueError("Invalid or oversized tree impostor PNG")
    if struct.unpack_from(">II", data, 16) != (512, 512) or data[24:26] != b"\x08\x06":
        raise ValueError("Expected a 512x512 8-bit RGBA impostor")
    return record(data, width=512, height=512)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--pine", type=Path, default=Path.home()/"Downloads"/"pine_tree_01_4k.blend.zip")
    parser.add_argument("--fir", type=Path, default=Path.home()/"Downloads"/"fir_tree_01_4k.blend.zip")
    parser.add_argument("--cache-dir", type=Path, default=Path.home()/".cache"/"sunracer"/"tree-sources")
    parser.add_argument("--blender", default="blender")
    args = parser.parse_args()
    try:
        blender = shutil.which(args.blender)
        if not blender:
            raise ValueError("Blender executable not found")
        cache = args.cache_dir.expanduser().resolve()
        models, middle, impostors = {}, {}, {}
        # Validate the complete existing near pack before doing expensive work.
        for name in SPECIMENS:
            near = cache/(name+"-near.glb")
            data = near.read_bytes()
            models[name] = record(data, triangles=validate_tree(data))
        with tempfile.TemporaryDirectory(dir=cache) as temp:
            for name, specimen in SPECIMENS.items():
                source = unpack(getattr(args, name).expanduser().resolve(), cache)
                mid = Path(temp)/(name+"-mid.glb")
                png = Path(temp)/(name+"-impostor.png")
                subprocess.run(command(blender, source, specimen, mid, 256,
                                       target=1900, impostor=png), check=True)
                middle[name] = mid_record(mid.read_bytes())
                impostors[name] = impostor_record(png.read_bytes())
                print(f"Verified {name} middle: {middle[name]['triangles']} triangles; impostor {png.stat().st_size} bytes", flush=True)
                shutil.copy2(mid, cache/mid.name)
                shutil.copy2(png, cache/png.name)
            pack = {"source": "Poly Haven / CC0", "models": models,
                    "middle": middle, "impostors": impostors}
            atomic_write(OUTPUT, ("// Generated locally; do not commit payload.\n"
                         "export const EARTH_TREE_MODELS = "
                         + json.dumps(pack, separators=(",", ":")) + "\n").encode("utf-8"))
        print("Full tree LOD pack ready. Rebuild native and SBS assets.")
    except (OSError, ValueError, KeyError, TypeError, IndexError, struct.error,
            zipfile.BadZipFile, subprocess.CalledProcessError) as error:
        print("Tree LOD preparation failed:", error, file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
