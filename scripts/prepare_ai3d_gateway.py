#!/usr/bin/env python3
"""Write only the local authoritative exterior footprint contract; no art copying."""
import argparse
import hashlib
import json
import math
from pathlib import Path
import subprocess
import tempfile

KINDS = {"terminal": "shuttle_terminal", "freight": "freight_depot",
         "inspection": "inspection_office", "power": "power_station",
         "habitation": "habitation_module", "research": "research_facility"}


def prepare(pack, output, *, interiors=False, automatic_doors=False, blender="blender"):
    raw = (Path(pack) / "pack.json").read_bytes()
    doc = json.loads(raw)
    if doc.get("schema") != "ai3d.settlement.game_pack.v1":
        raise ValueError("Unsupported AI3D pack")
    digest = hashlib.sha256(raw).hexdigest()[:16]
    lines = [f"ai3d_gateway_v1\t{digest}"]
    seen = set()
    for b in doc["buildings"]:
        ident = b["id"]
        if KINDS.get(ident) != b["building"] or ident in seen:
            raise ValueError(f"Unexpected building: {ident}")
        seen.add(ident)
        x0,y0,x1,y1 = b["bounds_xy"]
        if not all(type(v) in (int,float) and math.isfinite(v) for v in (x0,y0,x1,y1)):
            raise ValueError("Invalid footprint")
        if not (-70 <= x0 < x1 <= 70 and -70 <= y0 < y1 <= 70):
            raise ValueError(f"{ident} exceeds the existing graded terrain")
        # Blender XY maps to game X,-Z. Bound the entire closed visual asset.
        lines.append("\t".join([ident, str(float(x0)), str(float(-y1)),
                                str(float(x1)), str(float(-y0))]))
    if seen != set(KINDS):
        raise ValueError("Expected all six Continental Gateway buildings")
    output = Path(output)
    if interiors or automatic_doors:
        with tempfile.TemporaryDirectory() as work:
            result = Path(work)/"collision.json"
            script = Path(__file__).with_name("ai3d_walk_collision_blender.py").resolve()
            subprocess.run([blender,"--background","--factory-startup","--disable-autoexec",
                            "--python-exit-code","1","--python",str(script),"--",
                            str(Path(pack).resolve()),str(result)],check=True)
            walls = json.loads(result.read_text())
        if set(walls) != set(KINDS):
            raise ValueError("Missing collision building")
        lines[0] = f"ai3d_gateway_v2\t{digest}"
        for ident, rects in walls.items():
            for rect in rects:
                if len(rect)!=4 or not all(math.isfinite(v) for v in rect):
                    raise ValueError("Invalid collision rectangle")
                lines.append("\t".join(["wall",ident,*[f"{v:.6f}" for v in rect]]))
    if automatic_doors:
        lines[0] = f"ai3d_gateway_v3\t{digest}"
        root = Path(pack).resolve()
        for b in doc["buildings"]:
            asset = doc["assets"][b["building"]]
            path = (root / asset["interactions"]).resolve()
            if not path.is_relative_to(root):
                raise ValueError("Invalid interaction path")
            metadata = json.loads(path.read_text())
            doors = metadata["doors"]
            groups = {d["group"] for d in doors}
            if len(groups) != 1 or not doors:
                raise ValueError("Expected one entrance group: "+b["id"])
            candidates = {c["id"]: c for c in metadata["collision_candidates"]}
            angle = math.radians(b["yaw_deg"])
            c, s = math.cos(angle), math.sin(angle)
            px, py, _ = b["position"]
            corners = []
            for d in doors:
                leaf = candidates[d["id"]]
                if leaf["shape"] != "box" or leaf["door_group"] != d["group"]:
                    raise ValueError("Invalid door leaf")
                x,y,_ = leaf["position_xyz"]
                w,h,_ = leaf["size_xyz"]
                tx,ty,_ = d["travel_xyz"]
                yaw = math.radians(leaf["yaw_deg"])
                for fraction in (0,1):
                    for u in (-w/2,w/2):
                        for v in (-h/2,h/2):
                            xx=x+tx*fraction+math.cos(yaw)*u-math.sin(yaw)*v
                            yy=y+ty*fraction+math.sin(yaw)*u+math.cos(yaw)*v
                            corners.append((px+c*xx-s*yy,-(py+s*xx+c*yy)))
            xs,zs=zip(*corners)
            seconds=max(d["seconds"] for d in doors)
            values=[min(xs),min(zs),max(xs),max(zs),seconds]
            if not all(math.isfinite(v) for v in values):
                raise ValueError("Invalid door bounds")
            lines.append("\t".join(["door",b["id"],*[f"{v:.6f}" for v in values]]))
    output.parent.mkdir(parents=True, exist_ok=True)
    temp = output.with_suffix(".tmp")
    temp.write_text("\n".join(lines)+"\n")
    temp.replace(output)
    return digest


if __name__ == "__main__":
    p = argparse.ArgumentParser()
    p.add_argument("pack", type=Path)
    p.add_argument("--output", type=Path, default=Path("tmp/ai3d_gateway.tsv"))
    p.add_argument("--interiors", action="store_true", help="Bake open-door walking collision from near GLBs")
    p.add_argument("--automatic-doors", action="store_true", help="Bake interiors and enable server door groups")
    p.add_argument("--blender", default="blender")
    args = p.parse_args()
    print("AI3D exterior layout:", prepare(args.pack, args.output, interiors=args.interiors, automatic_doors=args.automatic_doors, blender=args.blender), args.output)
