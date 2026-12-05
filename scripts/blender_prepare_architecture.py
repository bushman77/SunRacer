"""Convert one Poly Haven architectural source into game-ready maps or a GLB.

Runs inside Blender 4.1+ in background mode. Material sources are reduced to
square game textures at the requested resolution; the utility box source is
exported as a self-contained static GLB. Source archives and blends are read
only: nothing is ever saved back over them.
"""
import argparse
import json
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
from earth_architecture_assets import (ROLES, classify, output_name, role_colorspace,
                                       role_format)

# Blender's glTF operator has gained and renamed keywords across releases, so
# requested options are filtered against the operator actually present.
GLTF_OPTIONS = {
    "export_format": "GLB",
    "use_selection": True,
    "export_apply": True,
    "export_yup": True,
    "export_animations": False,
    "export_skins": False,
    "export_morph": False,
    "export_cameras": False,
    "export_lights": False,
    "export_extras": False,
    # A decoder-dependent extension would break the existing GLTFLoader path.
    "export_draco_mesh_compression_enable": False,
    "export_image_format": "AUTO",
}


def pick_roles(images):
    """Choose one source image per packaged role.

    `images` is a sequence of (name, source_path, pixel_width). The largest
    image wins a contested role, which is what selects the 4K map when an
    archive also ships a preview. Roles the client cannot consume, including
    displacement and DirectX normals, are reported rather than packaged.
    """
    chosen, rejected = {}, {}
    for name, source, width in images:
        role = classify(source) or classify(name)
        if role is None:
            rejected.setdefault("unclassified", []).append(name)
            continue
        if role not in ROLES:
            rejected.setdefault(role, []).append(name)
            continue
        current = chosen.get(role)
        if current is None or width > current[2]:
            chosen[role] = (name, source, width)
    return chosen, rejected


def gltf_kwargs(available, filepath):
    """Keep only the glTF options this Blender build actually exposes."""
    options = {"filepath": str(filepath)}
    for key, value in GLTF_OPTIONS.items():
        if key in available:
            options[key] = value
    return options


def model_objects(objects, minimum_triangles=4):
    """Select the real prop meshes, ignoring empties and stray helper geometry."""
    return [obj for obj in objects
            if obj.type == "MESH" and obj.data is not None
            and sum(max(0, len(p.vertices) - 2) for p in obj.data.polygons) >= minimum_triangles]


def main(argv):
    import bpy

    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--asset", required=True)
    parser.add_argument("--mode", required=True, choices=("material", "model"))
    parser.add_argument("--output-dir", required=True, type=Path)
    parser.add_argument("--resolution", required=True)
    parser.add_argument("--texture-size", required=True, type=int)
    parser.add_argument("--report", required=True, type=Path)
    parser.add_argument("--jpeg-quality", type=int, default=92)
    args = parser.parse_args(argv)

    side = args.texture_size
    if not 64 <= side <= 4096:
        raise ValueError("Unsupported texture size: %d" % side)
    args.output_dir.mkdir(parents=True, exist_ok=True)
    scene = bpy.context.scene
    scene.render.image_settings.quality = args.jpeg_quality

    catalogue = [(image.name, image.filepath_from_user() or image.filepath or image.name,
                  image.size[0]) for image in bpy.data.images if image.size[0]]
    chosen, rejected = pick_roles(catalogue)
    written = {}
    for role, (name, source, width) in sorted(chosen.items()):
        image = bpy.data.images[name]
        # Declare the colour space before writing so linear data is not
        # pushed through an sRGB transform on the way out.
        try:
            image.colorspace_settings.name = role_colorspace(role)
        except TypeError:
            print("Could not set colour space for", name, flush=True)
        if image.size[0] != side or image.size[1] != side:
            image.scale(side, side)
        target = args.output_dir / output_name(args.asset, role, args.resolution)
        image.file_format = role_format(role).upper()
        image.filepath_raw = str(target)
        image.save()
        written[role] = {"file": target.name, "source": Path(source).name,
                         "source_width": width,
                         "colorspace": role_colorspace(role),
                         "format": role_format(role)}
        print("Wrote %-10s %s" % (role, target), flush=True)

    model = None
    if args.mode == "model":
        meshes = model_objects(bpy.data.objects)
        if not meshes:
            raise ValueError("No mesh geometry found in " + args.asset)
        bpy.ops.object.select_all(action="DESELECT")
        for obj in meshes:
            obj.select_set(True)
        bpy.context.view_layer.objects.active = meshes[0]
        target = args.output_dir / (args.asset + ".glb")
        available = set(bpy.ops.export_scene.gltf.get_rna_type().properties.keys())
        bpy.ops.export_scene.gltf(**gltf_kwargs(available, target))
        model = {"file": target.name,
                 "objects": [obj.name for obj in meshes],
                 "triangles": sum(sum(max(0, len(p.vertices) - 2) for p in obj.data.polygons)
                                  for obj in meshes)}
        print("Exported model:", target, flush=True)

    report = {"asset": args.asset, "mode": args.mode, "resolution": args.resolution,
              "texture_size": side, "jpeg_quality": args.jpeg_quality,
              "blender": bpy.app.version_string, "maps": written,
              "model": model, "rejected": rejected}
    args.report.parent.mkdir(parents=True, exist_ok=True)
    args.report.write_text(json.dumps(report, indent=2), encoding="utf-8")
    print("Conversion report:", args.report, flush=True)
    return 0


if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    raise SystemExit(main(argv))
