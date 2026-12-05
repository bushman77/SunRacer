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
    # Draco is available in some Blender builds and must stay off.
    "export_draco_mesh_compression_enable": False,
    # AUTO keeps PNG sources as PNG, which embedded four 16-bit maps and
    # produced a 6 MiB prop. The prop is small on screen and sits in a bundle
    # that is already near 30 MiB, so its textures are JPEG.
    "export_image_format": "JPEG",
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


def build_parser():
    """The argument contract the preparation driver must satisfy."""
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--asset", required=True)
    parser.add_argument("--mode", required=True, choices=("material", "model"))
    parser.add_argument("--output-dir", required=True, type=Path)
    parser.add_argument("--resolution", required=True)
    parser.add_argument("--texture-size", required=True, type=int)
    parser.add_argument("--report", required=True, type=Path)
    parser.add_argument("--jpeg-quality", type=int, default=92,
                        help="quality for base colour maps")
    parser.add_argument("--data-quality", type=int, default=95,
                        help="quality for linear maps: normal, roughness, AO, metalness")
    return parser


def main(argv):
    import bpy

    args = build_parser().parse_args(argv)

    side = args.texture_size
    if not 64 <= side <= 4096:
        raise ValueError("Unsupported texture size: %d" % side)
    args.output_dir.mkdir(parents=True, exist_ok=True)
    scene = bpy.context.scene
    # Float EXR sources otherwise save as 16-bit, which is what turned a 1K
    # normal map into a 6 MiB file. Game maps are 8 bit per channel.
    try:
        scene.render.image_settings.color_depth = "8"
    except TypeError:
        print("Could not pin 8-bit output depth", flush=True)

    catalogue = [(image.name, image.filepath_from_user() or image.filepath or image.name,
                  image.size[0]) for image in bpy.data.images if image.size[0]]
    chosen, rejected = pick_roles(catalogue)
    # A model source is scaled so the GLB embeds game-sized textures, but its
    # maps are not written out separately: they ship inside the GLB.
    write_maps = args.mode == "material"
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
        record = {"source": Path(source).name, "source_width": width,
                  "colorspace": role_colorspace(role), "format": role_format(role)}
        if not write_maps:
            written[role] = record
            print("Scaled %-10s %s (embedded in the model)" % (role, name), flush=True)
            continue
        target = args.output_dir / output_name(args.asset, role, args.resolution)
        image.file_format = role_format(role).upper()
        scene.render.image_settings.quality = (
            args.jpeg_quality if role == "albedo" else args.data_quality)
        image.filepath_raw = str(target)
        image.save()
        record["file"] = target.name
        written[role] = record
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
        options = gltf_kwargs(available, target)
        for key in ("export_jpeg_quality", "export_image_quality"):
            if key in available:
                options[key] = args.jpeg_quality
        bpy.ops.export_scene.gltf(**options)
        model = {"file": target.name,
                 "objects": [obj.name for obj in meshes],
                 "triangles": sum(sum(max(0, len(p.vertices) - 2) for p in obj.data.polygons)
                                  for obj in meshes)}
        print("Exported model:", target, flush=True)

    report = {"asset": args.asset, "mode": args.mode, "resolution": args.resolution,
              "texture_size": side, "jpeg_quality": args.jpeg_quality,
              "data_quality": args.data_quality, "wrote_maps": write_maps,
              "blender": bpy.app.version_string, "maps": written,
              "model": model, "rejected": rejected}
    args.report.parent.mkdir(parents=True, exist_ok=True)
    args.report.write_text(json.dumps(report, indent=2), encoding="utf-8")
    print("Conversion report:", args.report, flush=True)
    return 0


if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    raise SystemExit(main(argv))
