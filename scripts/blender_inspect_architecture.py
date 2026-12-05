"""Inspect one Poly Haven architectural .blend inside Blender 4.1+.

Reports the materials, image datablocks, texture references, colour spaces,
mesh geometry and UV maps actually present, so the pipeline can select maps
and objects from observed contents rather than an assumed archive layout.
Never saves or modifies the source blend.
"""
import argparse
import json
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
from earth_architecture_assets import classify


def role_index(filepaths):
    """Group observed texture filenames by the role their name denotes."""
    index = {}
    for path in sorted(set(filepaths)):
        role = classify(path)
        if role is None:
            index.setdefault("unclassified", []).append(path)
        else:
            index.setdefault(role, []).append(path)
    return index


def build_parser():
    """The argument contract the inspection driver must satisfy."""
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", required=True, type=Path)
    return parser


def colorspace(image):
    """Read an image's colour space without tripping Blender's enum warning.

    Internal datablocks such as Render Result and Viewer Node carry no valid
    colour space, and reading the enum directly logs a bpy.rna warning.
    """
    try:
        if not getattr(image, "has_data", True) and not image.filepath:
            return ""
        return image.colorspace_settings.name or ""
    except (AttributeError, TypeError):
        return ""


def main(argv):
    import bpy

    args = build_parser().parse_args(argv)

    images = []
    for image in bpy.data.images:
        source = image.filepath_from_user() or image.filepath or image.name
        images.append({
            "name": image.name,
            "file": Path(source).name,
            "size": list(image.size),
            "channels": image.channels,
            "colorspace": colorspace(image),
            "is_float": bool(image.is_float),
            "packed": bool(image.packed_file),
            "role": classify(source) or classify(image.name),
        })

    materials = []
    for material in bpy.data.materials:
        nodes = []
        if material.use_nodes and material.node_tree:
            for node in material.node_tree.nodes:
                if node.type != "TEX_IMAGE" or node.image is None:
                    continue
                nodes.append({
                    "image": node.image.name,
                    "colorspace": colorspace(node.image),
                    "role": classify(node.image.filepath_from_user() or node.image.name),
                })
        materials.append({"name": material.name, "textures": nodes})

    meshes = []
    for obj in bpy.data.objects:
        if obj.type != "MESH" or obj.data is None:
            continue
        triangles = sum(max(0, len(p.vertices) - 2) for p in obj.data.polygons)
        meshes.append({
            "name": obj.name,
            "triangles": triangles,
            "vertices": len(obj.data.vertices),
            "materials": [m.name for m in obj.data.materials if m],
            "uv_maps": [uv.name for uv in obj.data.uv_layers],
            "modifiers": [m.type for m in obj.modifiers],
            "dimensions": [round(v, 4) for v in obj.dimensions],
        })

    report = {
        "blend": Path(bpy.data.filepath).name,
        "blender": bpy.app.version_string,
        "images": images,
        "materials": materials,
        "meshes": sorted(meshes, key=lambda m: (-m["triangles"], m["name"])),
        "roles": role_index([i["file"] for i in images]),
        "missing_textures": sorted(({
            "file": name, "role": classify(name),
            "note": "preview scene asset, not a material map" if classify(name) is None
                    else "material map is absent from the archive",
        } for name in {
            Path(i.filepath_from_user() or i.filepath or i.name).name
            for i in bpy.data.images
            if not i.packed_file and i.filepath and not Path(i.filepath_from_user()).is_file()
        }), key=lambda entry: entry["file"]),
    }
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(report, indent=2), encoding="utf-8")
    print("Wrote architectural inspection:", args.output)
    return 0


if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    raise SystemExit(main(argv))
