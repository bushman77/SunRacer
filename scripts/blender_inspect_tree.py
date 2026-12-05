"""Read-only scene inventory, executed by Blender's bundled Python."""
import json
from pathlib import Path
import sys

import bpy
from mathutils import Vector


def rounded(vector):
    return [round(float(v), 4) for v in vector]


def inspect():
    meshes = []
    for obj in sorted(bpy.context.scene.objects, key=lambda item: item.name):
        if obj.type != "MESH":
            continue
        corners = [obj.matrix_world @ Vector(corner) for corner in obj.bound_box]
        meshes.append({
            "name": obj.name,
            "parent": obj.parent.name if obj.parent else None,
            "collections": sorted(c.name for c in obj.users_collection),
            "triangles": sum(max(0, len(p.vertices)-2) for p in obj.data.polygons),
            "bounds_min": rounded(min(c[i] for c in corners) for i in range(3)),
            "bounds_max": rounded(max(c[i] for c in corners) for i in range(3)),
            "materials": [slot.material.name if slot.material else None
                          for slot in obj.material_slots],
            "uv_layers": len(obj.data.uv_layers),
            "modifiers": [m.type for m in obj.modifiers],
            "hidden_render": obj.hide_render,
        })
    return {"blender": bpy.app.version_string, "meshes": meshes,
            "images": [{"name": i.name, "size": list(i.size), "packed": bool(i.packed_file),
                        "filepath": i.filepath}
                       for i in sorted(bpy.data.images, key=lambda item: item.name)]}


if __name__ == "__main__":
    output = Path(sys.argv[sys.argv.index("--")+1])
    data = inspect()
    if not data["meshes"]:
        raise RuntimeError("No meshes in active scene")
    output.write_text(json.dumps(data, indent=2) + "\n", encoding="utf-8")
