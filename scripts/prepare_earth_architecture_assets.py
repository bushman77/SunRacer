#!/usr/bin/env python3
"""Build the Earth architectural asset pack from the owner's local archives.

Reproducible and offline after the first run: the extracted sources are cached
by archive SHA-256, the processed maps and model are written beside them, and a
manifest records provenance, licensing, checksums, dimensions, output sizes and
the exact conversion settings used.

  python3 scripts/prepare_earth_architecture_assets.py
  python3 scripts/prepare_earth_architecture_assets.py --check

The original archives are read only. Nothing outside the four supported
archive names is read, extracted, modified or deleted.
"""
import argparse
import hashlib
import json
from pathlib import Path
import shutil
import struct
import subprocess
import sys
import zipfile

from earth_architecture_assets import (ASSETS, LICENSE, LICENSE_URL, MAX_MODEL_TRIANGLES,
                                       RESOLUTIONS, SOURCE, SURFACE_TILE_M,
                                       DEFAULT_RESOLUTION, image_dimensions, image_format,
                                       manifest_problems, missing_required, role_format,
                                       summarize)
from inspect_earth_architecture_sources import DEFAULT_CACHE, extract, selected
from inspect_earth_tree_sources import digest
from setup_earth_tree_models import inspect_glb

ROOT = Path(__file__).resolve().parents[1]
CONVERTER = ROOT / "scripts/blender_prepare_architecture.py"
MANIFEST_NAME = "manifest.json"


def sha256(data):
    return hashlib.sha256(data).hexdigest()


def processed_dir(cache, resolution):
    return cache / "processed" / resolution


def map_record(path, role, declared):
    """Describe one processed map, verifying the bytes Blender actually wrote."""
    data = path.read_bytes()
    width, height = image_dimensions(data)
    if width != height:
        raise ValueError("%s is not square: %dx%d" % (path.name, width, height))
    return {
        "file": path.name,
        "sha256": sha256(data),
        "bytes": len(data),
        "dimensions": [width, height],
        "format": image_format(data),
        "colorspace": declared.get("colorspace"),
        "source": declared.get("source"),
        "source_width": declared.get("source_width"),
    }


def model_record(path):
    """Describe the processed GLB, reusing the shared client-compatibility rules."""
    data = path.read_bytes()
    triangles = inspect_glb(data)
    if triangles > MAX_MODEL_TRIANGLES:
        raise ValueError("Utility box is %d triangles, over the %d budget for site props"
                         % (triangles, MAX_MODEL_TRIANGLES))
    return {"file": path.name, "sha256": sha256(data), "bytes": len(data),
            "format": "glb", "triangles": triangles}


def convert(blender, blend, asset, mode, output, resolution, side, report, quality,
            data_quality):
    return [blender, "--background", "--factory-startup", "--disable-autoexec",
            str(blend), "--python-exit-code", "1", "--python", str(CONVERTER), "--",
            "--asset", asset, "--mode", mode, "--output-dir", str(output),
            "--resolution", resolution, "--texture-size", str(side),
            "--report", str(report), "--jpeg-quality", str(quality),
            "--data-quality", str(data_quality)]


def build(args):
    source = args.source_dir.expanduser().resolve()
    cache = args.cache_dir.expanduser().resolve()
    side = RESOLUTIONS[args.resolution]
    output = processed_dir(cache, args.resolution)
    manifest_path = output / MANIFEST_NAME

    if args.check:
        return check(manifest_path, output)

    blender = shutil.which(args.blender)
    if not blender:
        raise ValueError("Blender executable not found: " + args.blender)
    output.mkdir(parents=True, exist_ok=True)
    names = selected(args.assets)
    manifest = {
        "generated_by": "scripts/prepare_earth_architecture_assets.py",
        "source": SOURCE,
        "license": LICENSE,
        "license_url": LICENSE_URL,
        "resolution": args.resolution,
        "texture_size": side,
        "surface_tile_m": SURFACE_TILE_M,
        "conversion": {"jpeg_quality": args.jpeg_quality,
                       "data_quality": args.data_quality,
                       "normal_format": role_format("normal"),
                       "normals": "OpenGL (nor_gl); DirectX normals are rejected",
                       "displacement": "not packaged"},
        "assets": {},
    }
    # Preserve any asset processed by an earlier partial run at this resolution.
    if manifest_path.is_file():
        previous = json.loads(manifest_path.read_text(encoding="utf-8"))
        if previous.get("resolution") == args.resolution:
            manifest["assets"] = {k: v for k, v in previous.get("assets", {}).items()
                                  if k not in names}

    for name in names:
        spec = ASSETS[name]
        archive = source / spec["archive"]
        print("\n=== %s ===" % name.upper(), flush=True)
        blend, contents = extract(archive, cache)
        report_path = output / (name + "-conversion.json")
        report_path.unlink(missing_ok=True)
        subprocess.run(convert(blender, blend, name, spec["kind"], output, args.resolution,
                               side, report_path, args.jpeg_quality, args.data_quality),
                       check=True)
        report = json.loads(report_path.read_text(encoding="utf-8"))
        record = {
            "kind": spec["kind"],
            "surface": spec["surface"],
            "page": spec["page"],
            "archive": spec["archive"],
            "archive_sha256": digest(archive),
            "archive_bytes": archive.stat().st_size,
            "blend": Path(blend).name,
            "source_textures": {role: [Path(f["file"]).name for f in files]
                                for role, files in sorted(contents["textures"].items())},
            "rejected": report.get("rejected", {}),
            "blender": report.get("blender"),
        }
        if spec["kind"] == "material":
            maps = {}
            for role, declared in sorted(report.get("maps", {}).items()):
                maps[role] = map_record(output / declared["file"], role, declared)
            absent = missing_required(maps)
            if absent:
                raise ValueError("%s produced no %s map" % (name, ", ".join(absent)))
            record["maps"] = maps
        else:
            declared = report.get("model")
            if not declared:
                raise ValueError(name + " produced no model")
            record["model"] = model_record(output / declared["file"])
            record["model"]["objects"] = declared.get("objects", [])
        manifest["assets"][name] = record

    problems = manifest_problems(manifest)
    if problems:
        raise ValueError("Manifest rejected:\n  " + "\n  ".join(problems))
    manifest_path.write_text(json.dumps(manifest, indent=2, sort_keys=True), encoding="utf-8")
    print("\nProcessed assets:", output)
    for line in summarize(manifest):
        print("  " + line)
    print("Manifest:", manifest_path)
    print("Original 4K archives retained unchanged in", source)
    print("Next: python3 scripts/setup_earth_architecture_materials.py --resolution",
          args.resolution)
    return 0


def check(manifest_path, output):
    """Offline verification: no Blender, no archives, no downloads."""
    if not manifest_path.is_file():
        print("No manifest at", manifest_path, file=sys.stderr)
        print("Run the preparation step on a machine with Blender and the archives.",
              file=sys.stderr)
        return 1
    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    problems = manifest_problems(manifest)
    for name, record in sorted(manifest.get("assets", {}).items()):
        entries = list(record.get("maps", {}).items())
        model = record.get("model")
        if model:
            entries.append(("model", model))
        for role, entry in entries:
            path = output / entry.get("file", "")
            if not path.is_file():
                problems.append("%s %s is missing: %s" % (name, role, path))
                continue
            data = path.read_bytes()
            if sha256(data) != entry.get("sha256"):
                problems.append("%s %s checksum does not match the manifest" % (name, role))
            if len(data) != entry.get("bytes"):
                problems.append("%s %s size does not match the manifest" % (name, role))
    if problems:
        print("Architecture pack check failed:", file=sys.stderr)
        for problem in problems:
            print("  " + problem, file=sys.stderr)
        return 1
    print("Architecture pack verified offline:", manifest_path)
    for line in summarize(manifest):
        print("  " + line)
    return 0


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source-dir", type=Path, default=Path.home() / "Downloads")
    parser.add_argument("--asset", action="append", dest="assets", default=[],
                        choices=sorted(ASSETS))
    parser.add_argument("--blender", default="blender")
    parser.add_argument("--cache-dir", type=Path, default=DEFAULT_CACHE)
    parser.add_argument("--resolution", default=DEFAULT_RESOLUTION, choices=sorted(RESOLUTIONS))
    parser.add_argument("--jpeg-quality", type=int, default=92,
                        help="quality for base colour maps")
    parser.add_argument("--data-quality", type=int, default=95,
                        help="quality for normal, roughness, AO and metalness maps")
    parser.add_argument("--check", action="store_true",
                        help="verify the processed pack offline without Blender")
    args = parser.parse_args()
    try:
        return build(args)
    except (OSError, ValueError, KeyError, TypeError, IndexError, struct.error,
            json.JSONDecodeError, zipfile.BadZipFile, subprocess.CalledProcessError) as error:
        print("Architecture asset preparation failed:", error, file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
