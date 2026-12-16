"""Render the archived heavy beside a candidate baseline at native scale."""

import argparse
import sys
from pathlib import Path

import bpy
from mathutils import Vector as V

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import finish

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("baseline", type=Path)
parser.add_argument("output", type=Path)
parser.add_argument("--size", type=int, default=1290)
parser.add_argument("--samples", type=int, default=9)
args = parser.parse_args()
if args.output.suffix.lower() != ".png":
    parser.error("Choose a PNG output path.")
args.output.parent.mkdir(exist_ok=True, parents=True)

bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
sc.render.engine = "CYCLES"
sc.cycles.device = "CPU"
sc.render.threads_mode = "FIXED"
sc.render.threads = 4
sc.world = bpy.data.worlds.new("Studio")

heavy = HERE.parent / "hunter_killer" / "HK-09.blend"
for path, x in ((heavy, -0.80), (args.baseline.resolve(), 1.09)):
    with bpy.data.libraries.load(str(path), link=True) as (src, dest):
        dest.collections = [c for c in src.collections if "Master" in c]
    if len(dest.collections) != 1:
        raise ValueError(f"Expected a single Master collection in {path}")
    inst = bpy.data.objects.new(path.stem, None)
    inst.instance_type = "COLLECTION"
    inst.instance_collection = dest.collections[0]
    sc.collection.objects.link(inst)
    inst.location.x = x

finish.studio(sc)
finish.camera(sc, "front", args.size, args.samples)
eye = sc.camera
eye.location = (0, -19, 1.346)
eye.rotation_euler = (V((0, 0, 1.346)) - eye.location).to_track_quat("-Z", "Y").to_euler()
eye.data.lens = eye.data.sensor_height * 19 / 3.07
sc.render.resolution_x = round(args.size * 1.27)
for ob in sc.objects:
    if ob.type != "LIGHT":
        continue
    if ob.name == "Iris":
        ob.hide_render = True
    if ob.name == "Cold strip":
        ob.location.x += 0.88
    if ob.name == "Rim":
        ob.location.x -= 0.99
    if ob.name in ("Key", "Return", "Top"):
        ob.data.size *= 1.44
        ob.data.energy *= 1.18
sc.render.filepath = str(args.output.resolve())
bpy.ops.render.render(write_still=True)
