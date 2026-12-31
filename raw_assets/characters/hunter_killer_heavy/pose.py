"""The exported HK-12 with both weapons on it, stopped anywhere in a clip.

    pose.py --from DIR --out DIR --view hero --at Walk 0.3 Slam 0.95
"""

import argparse
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE), str(HERE.parent / "hunter_killer_shop"), str(HERE.parents[1] / "_lib")]
import bpy
from mathutils import Matrix
from mathutils import Vector as V

import drive

# armament.gd: the slew ring from the Thorax joint, here in Blender's axes
MOUNT = V((0.430, 0.1605, 0.785))
VIEWS = {
    "hero": ((3.4, -7.2, 0.95), (0.0, -0.15, 1.42), 3.5, 1.0),
    "off": ((-3.6, -7.0, 1.2), (0, -0.15, 1.42), 3.5, 1.0),
    "front": ((0, -12, 1.4), (0, 0, 1.42), 3.4, 1.0),
    "side": ((12, -0.4, 1.4), (0, -0.2, 1.42), 3.4, 1.0),
    "rear": ((-4.6, 8, 2.6), (0, 0, 1.42), 3.5, 1.0),
    "belly": ((0.9, -4.8, 1.6), (0, -0.2, 1.35), 1.8, 1.1),
    "eye": ((0.25, -4.2, 1.62), (0.0, 0.0, 2.05), 1.9, 1.2),
}


def hang(sc, rig, path, bone, at):
    """A weapon GLB on a bone, the way armament.gd does it: level at rest."""
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=str(path))
    new = [o for o in bpy.data.objects if o not in before]
    pb = rig.pose.bones[bone]
    rest = rig.matrix_world @ rig.data.bones[bone].matrix_local
    now = rig.matrix_world @ pb.matrix
    for o in new:
        if o.parent is None:
            o.rotation_mode = "QUATERNION"
            o.matrix_world = now @ rest.inverted() @ Matrix.Translation(rest.translation + at) @ o.matrix_world
        if o.name.startswith("Core"):
            m = bpy.data.materials.new("Core lit")
            m.use_nodes = True
            b = m.node_tree.nodes["Principled BSDF"]
            b.inputs["Emission Color"].default_value = (0.03, 0.55, 0.85, 1)
            b.inputs["Emission Strength"].default_value = 3.0
            o.data = o.data.copy()
            o.data.materials.clear()
            o.data.materials.append(m)
    return new


ap = argparse.ArgumentParser(description=__doc__)
ap.add_argument("--from", dest="src", type=Path, default=HERE.parents[2] / "assets/characters/hk12")
ap.add_argument("--out", type=Path, default=HERE / "previews")
ap.add_argument("--view", nargs="+", default=["hero"], choices=VIEWS)
ap.add_argument("--at", nargs="+", default=["Walk", "0.3"], help="clip seconds, in pairs")
ap.add_argument("--size", type=int, default=900)
ap.add_argument("--samples", type=int, default=8)
args = ap.parse_args()
args.out.mkdir(parents=True, exist_ok=True)
sc = drive.scene()
sc.render.fps = 60
bpy.ops.import_scene.gltf(filepath=str(args.src / "hk12.glb"))
rig = next(o for o in bpy.data.objects if o.type == "ARMATURE")
for track in rig.animation_data.nla_tracks if rig.animation_data else []:
    track.mute = True
held = []
for clip, sec in zip(args.at[::2], args.at[1::2]):
    for o in held:
        bpy.data.objects.remove(o, do_unlink=True)
    action = next(a for a in bpy.data.actions if a.name.split("_")[0] == clip)
    rig.animation_data.action = action
    if hasattr(rig.animation_data, "action_slot") and action.slots:
        rig.animation_data.action_slot = action.slots[0]
    sc.frame_set(round(float(sec) * 60))
    bpy.context.view_layer.update()
    held = hang(sc, rig, args.src / "autocannon.glb", "Thorax", MOUNT)
    held += hang(sc, rig, args.src / "impact_hammer.glb", "Hammer", V((0, 0, 0)))
    bpy.context.view_layer.update()
    table = {"%s_%s_%s" % (v, clip, sec): VIEWS[v] for v in args.view}
    drive.shoot(sc, list(table), args.out, args.size, args.samples, "shop", table)
