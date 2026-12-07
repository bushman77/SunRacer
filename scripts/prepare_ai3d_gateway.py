#!/usr/bin/env python3
"""Write only the local authoritative exterior footprint contract; no art copying."""
import argparse
import hashlib
import json
import math
from pathlib import Path
import re

KINDS = {"terminal": "shuttle_terminal", "freight": "freight_depot",
         "inspection": "inspection_office", "power": "power_station",
         "habitation": "habitation_module", "research": "research_facility"}


def prepare(pack, output):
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
    output.parent.mkdir(parents=True, exist_ok=True)
    temp = output.with_suffix(".tmp")
    temp.write_text("\n".join(lines)+"\n")
    temp.replace(output)
    return digest


if __name__ == "__main__":
    p = argparse.ArgumentParser()
    p.add_argument("pack", type=Path)
    p.add_argument("--output", type=Path, default=Path("tmp/ai3d_gateway.tsv"))
    args = p.parse_args()
    print("AI3D exterior layout:", prepare(args.pack, args.output), args.output)
