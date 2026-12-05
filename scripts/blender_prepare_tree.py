"""Optimize a single prebuilt Poly Haven tree specimen in Blender 4.1+.

Use a copy of the inspected LOD2 mesh, preserve UVs and foliage materials,
reduce image size, and export a selected static mesh. Never save source blend.
"""
import argparse
from pathlib import Path
import sys

import bpy


def triangles(obj):
    return sum(max(0, len(p.vertices)-2) for p in obj.data.polygons)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--object", required=True)
    parser.add_argument("--output", required=True, type=Path)
    parser.add_argument("--texture-size", type=int, choices=(512, 1024), default=1024)
    parser.add_argument("--target", type=int, default=14000)
    args = parser.parse_args(sys.argv[sys.argv.index("--")+1:])
    source = bpy.context.scene.objects.get(args.object)
    if source is None or source.type != "MESH" or not source.data.uv_layers:
        raise RuntimeError("Expected inspected textured tree: " + args.object)
    if source.modifiers or not 100 <= args.target <= 15000:
        raise RuntimeError("Expected static source and valid target")
    obj = source.copy()
    obj.data = source.data.copy()
    bpy.context.scene.collection.objects.link(obj)
    obj.hide_render = False
    obj.hide_viewport = False
    obj.hide_set(False)
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    # Material copies retain the provider's shader/UV setup. Export only
    # diffuse and normal textures in this initial budget; roughness is scalar.
    images = set()
    materials = {}
    for slot in obj.material_slots:
        original = slot.material
        if original is None:
            raise RuntimeError("Unexpected empty source material slot")
        if original not in materials:
            material = original.copy()
            materials[original] = material
            if not material.use_nodes:
                raise RuntimeError("Expected textured node material: " + original.name)
            for node in material.node_tree.nodes:
                if node.type == "BSDF_PRINCIPLED":
                    for key, value in (("Roughness", .85), ("Metallic", 0.0),
                                       ("Transmission Weight", 0.0), ("Coat Weight", 0.0),
                                       ("Sheen Weight", 0.0), ("Subsurface Weight", 0.0),
                                       ("Anisotropic IOR Level", 0.0)):
                        socket = node.inputs.get(key)
                        if socket:
                            for link in list(socket.links):
                                material.node_tree.links.remove(link)
                            socket.default_value = value
                if node.type == "TEX_IMAGE" and node.image:
                    images.add(node.image)
            if original.name.endswith("_twig"):
                material.blend_method = "CLIP"
                material.alpha_threshold = .45
                material.use_backface_culling = False
        slot.material = materials[original]
    if not images:
        raise RuntimeError("No source textures found")
    for image in sorted(images, key=lambda i: i.name):
        w, h = image.size
        if not w or not h:
            raise RuntimeError("Missing source image: " + image.name)
        scale = min(1.0, args.texture_size / max(w, h))
        if scale < 1.0:
            image.scale(max(1, round(w*scale)), max(1, round(h*scale)))
        # Pack the resized image in memory, never write over source textures.
        image.pack()
    before = triangles(obj)
    if before > args.target:
        modifier = obj.modifiers.new("SunRacer static tree decimation", "DECIMATE")
        modifier.decimate_type = "COLLAPSE"
        modifier.ratio = args.target / before
        bpy.ops.object.modifier_apply(modifier=modifier.name)
    after = triangles(obj)
    if not 0 < after <= 15000 or not obj.data.uv_layers:
        raise RuntimeError(f"Invalid optimized mesh: {after} triangles")
    print(f"{args.object}: {before:,} -> {after:,} triangles; textures <= {args.texture_size}px", flush=True)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=str(args.output), export_format="GLB",
        use_selection=True, export_texcoords=True, export_normals=True,
        export_materials="EXPORT", export_cameras=False, export_lights=False,
        export_animations=False, export_skins=False, export_morph=False,
        export_draco_mesh_compression_enable=False, export_keep_originals=False)
    if not args.output.is_file():
        raise RuntimeError("GLB export did not produce a file")


if __name__ == "__main__":
    main()
