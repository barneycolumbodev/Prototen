#!/usr/bin/env python3
"""Does a rebuilt gun still fit the hands, the sights and the moving parts?

  python3 tools/gun_parts.py slagger                 the working copy against the last commit
  python3 tools/gun_parts.py slagger --ref <commit>  against another commit
  python3 tools/gun_parts.py slagger --new <file.gltf>

Lists every part's box in both (millimetres, glTF axes: +X muzzle, +Y up, +Z the gun's right) and flags what the
game would notice: a part gone or renamed, a pivot or a box edge moved by more than --slack (2 mm), a new material.
A moved edge can be right (that was the point of a rebuild), but then the hands, `ads_eye`, `muzzle_point`, the
part travel in WeaponData and the arms' poses have to be checked against it."""
import argparse
import json
import subprocess
import sys

ap = argparse.ArgumentParser()
ap.add_argument("gun", help="a folder in assets/weapons, or a path to a .gltf")
ap.add_argument("--ref", default="HEAD")
ap.add_argument("--new", default="")
ap.add_argument("--slack", type=float, default=2.0)
args = ap.parse_args()
path = args.gun if args.gun.endswith(".gltf") else f"assets/weapons/{args.gun}/{args.gun}.gltf"


def parts(doc):
    out = {}
    for node in doc["nodes"]:
        if "mesh" not in node:
            continue
        lo, hi, tris = [1e9] * 3, [-1e9] * 3, 0
        for prim in doc["meshes"][node["mesh"]]["primitives"]:
            acc = doc["accessors"][prim["attributes"]["POSITION"]]
            lo = [min(a, b) for a, b in zip(lo, acc["min"])]
            hi = [max(a, b) for a, b in zip(hi, acc["max"])]
            tris += doc["accessors"][prim["indices"]]["count"] // 3
        out[node["name"]] = (node.get("translation", [0, 0, 0]), lo, hi, tris)
    return out


old_doc = json.loads(subprocess.run(["git", "show", f"{args.ref}:{path}"], check=True, capture_output=True).stdout)
with open(args.new or path) as f:
    new_doc = json.load(f)
old, new = parts(old_doc), parts(new_doc)
flags = []
for name in sorted(old.keys() | new.keys()):
    if name not in new or name not in old:
        flags.append(f"{name}: {'gone' if name not in new else 'new'}")
        continue
    (p0, a0, b0, t0), (p1, a1, b1, t1) = old[name], new[name]
    moved = [f"{label} {axis} {1000 * (v - u):+.1f} mm" for label, us, vs in (("pivot", p0, p1), ("min", a0, a1), ("max", b0, b1))
             for axis, u, v in zip("XYZ", us, vs) if abs(v - u) * 1000 > args.slack]
    print(f"{name:16} " + " ".join(f"{1000 * a:7.1f}..{1000 * b:<7.1f}" for a, b in zip(a1, b1)) + f" {t0} -> {t1} tris")
    if moved:
        flags.append(f"{name}: " + ", ".join(moved))
m0, m1 = ([m["name"] for m in d.get("materials", [])] for d in (old_doc, new_doc))
if m0 != m1:
    flags.append(f"materials {m0} -> {m1} (equipment_finish.gd finds guns by this name)")
print(f"total {sum(p[3] for p in old.values())} -> {sum(p[3] for p in new.values())} tris")
print("\n".join(["CHECK:"] + ["  " + f for f in flags]) if flags else "fits: same parts, pivots and boxes")
sys.exit(1 if flags else 0)
