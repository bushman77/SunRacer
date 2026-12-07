"""Extract conservative walking-height occupied cells from actual near GLBs.

Run only in Blender background mode. No source assets are changed.
"""
import hashlib
import json
import math
from pathlib import Path
import sys

import bpy
from mathutils import Matrix, Vector

STEP = 0.15
LOW = 0.23  # Above the 0.2 m foundation, below normal furniture.
HIGH = 1.85


def clip(poly, axis, bound, keep_high):
    result = []
    for a, b in zip(poly, poly[1:] + poly[:1]):
        inside_a = a[axis] >= bound if keep_high else a[axis] <= bound
        inside_b = b[axis] >= bound if keep_high else b[axis] <= bound
        if inside_a:
            result.append(a)
        if inside_a != inside_b:
            t = (bound - a[axis]) / (b[axis] - a[axis])
            result.append(tuple(x + t * (y - x) for x, y in zip(a, b)))
    return result


def raster(poly, occupied):
    poly = clip(clip(poly, 2, LOW, True), 2, HIGH, False)
    if not poly:
        return
    # Clip into individual grid columns then rows. Works for vertical wall
    # triangles whose horizontal projection is a line, including grid seams.
    eps = 1e-7
    lo = math.floor((min(v[0] for v in poly)-eps)/STEP)
    hi = math.floor((max(v[0] for v in poly)+eps)/STEP)
    for i in range(lo, hi+1):
        column = clip(clip(poly, 0, i*STEP-eps, True), 0, (i+1)*STEP+eps, False)
        if not column:
            continue
        a = math.floor((min(v[1] for v in column)-eps)/STEP)
        b = math.floor((max(v[1] for v in column)+eps)/STEP)
        for j in range(a, b+1):
            if clip(clip(column, 1, j*STEP-eps, True), 1, (j+1)*STEP+eps, False):
                occupied.add((i,j))


def rectangles(cells):
    # Merge contiguous horizontal runs vertically when their spans match.
    rows = {}
    for x,z in cells:
        rows.setdefault(z, []).append(x)
    active, out = {}, []
    for z in range(min(rows,default=0), max(rows,default=-1)+1):
        runs = []
        for x in sorted(rows.get(z,[])):
            if runs and x == runs[-1][1]:
                runs[-1] = (runs[-1][0],x+1)
            else:
                runs.append((x,x+1))
        current = {}
        for run in runs:
            current[run] = active.pop(run,z)
        for (x0,x1),z0 in active.items():
            out.append([x0*STEP,z0*STEP,x1*STEP,z*STEP])
        active=current
    end = max(rows,default=-1)+1
    for (x0,x1),z0 in active.items():
        out.append([x0*STEP,z0*STEP,x1*STEP,end*STEP])
    return out


def checked_file(root, rel, sha=None):
    path = (root/rel).resolve()
    if not path.is_relative_to(root) or not path.is_file():
        raise ValueError("Invalid pack path: "+str(rel))
    if sha and hashlib.sha256(path.read_bytes()).hexdigest()!=sha:
        raise ValueError("Asset checksum mismatch: "+str(rel))
    return path


def build(root):
    doc = json.loads((root/"pack.json").read_text())
    result = {}
    for b in doc["buildings"]:
        asset = doc["assets"][b["building"]]
        glb = checked_file(root,asset["near"],asset["near_stats"]["sha256"])
        interactions = json.loads(checked_file(root,asset["interactions"]).read_text())
        doors = {d["node"]: d for d in interactions["doors"]}
        if not doors:
            raise ValueError("No animated entrance for "+b["id"])
        bpy.ops.wm.read_factory_settings(use_empty=True)
        bpy.ops.import_scene.gltf(filepath=str(glb))
        # Import may enable an action/NLA strip. Explicitly set each leaf's
        # authored final building-local translation, rather than relying on
        # the imported animation timing or Blender's frame-rate defaults.
        found = set()
        for obj in bpy.context.scene.objects:
            if obj.name in doors:
                door=doors[obj.name]
                if obj.type!="MESH":
                    raise ValueError("Door node is not a mesh: "+obj.name)
                obj.animation_data_clear()
                matrix=obj.matrix_world.copy()
                matrix.translation=Vector(door["closed_xyz"])+Vector(door["travel_xyz"])
                obj.matrix_world=matrix
                found.add(obj.name)
        if found!=set(doors):
            raise ValueError("Door nodes not found in "+b["id"]+": "+str(set(doors)-found))
        bpy.context.view_layer.update()
        x,y,z=b["position"]
        if abs(z)>1e-6:
            raise ValueError("Raised buildings not yet supported")
        place=Matrix.Translation((x,y,z)) @ Matrix.Rotation(math.radians(b["yaw_deg"]),4,"Z")
        cells=set()
        for obj in bpy.context.scene.objects:
            if obj.type!="MESH":
                continue
            mesh=obj.data
            mesh.calc_loop_triangles()
            matrix=place @ obj.matrix_world
            vertices=[matrix @ v.co for v in mesh.vertices]
            for tri in mesh.loop_triangles:
                poly=[(vertices[i].x,-vertices[i].y,vertices[i].z) for i in tri.vertices]
                raster(poly,cells)
        rects=rectangles(cells)
        if not rects or len(rects)>1500:
            raise ValueError("Unexpected collision rectangle count for "+b["id"])
        result[b["id"]]=rects
        print(f'{b["id"]}: {len(cells)} cells, {len(rects)} rectangles, {len(doors)} open leaves')
    return result


if __name__=="__main__":
    pack,output=map(Path,sys.argv[sys.argv.index("--")+1:])
    output.write_text(json.dumps(build(pack.resolve())))
