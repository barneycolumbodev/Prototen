"""The clips on their own, without the body: assets/characters/hk50/moves.glb.

    python moves.py <out.glb> [Clip ...]

Godot imports it as an AnimationLibrary for the same skeleton. Trying a move
takes seconds, not a bake.
"""
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE), str(HERE.parents[1] / "_lib")]
import bpy
import clips
import motion
import sketch


def main():
    out, names = sys.argv[1], sys.argv[2:] or list(clips.LIBRARY)
    joints = sketch.joints()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.fps = motion.FPS
    # A skin makes the joints a Skeleton3D; one speck of a triangle a bone
    mesh = bpy.data.meshes.new("Speck")
    vs = [p + motion.V(d) for p, _ in joints.values() for d in ((0, 0, 0), (1e-4, 0, 0), (0, 1e-4, 0))]
    mesh.from_pydata(vs, [], [(i, i + 1, i + 2) for i in range(0, len(vs), 3)])
    speck = bpy.data.objects.new("Speck", mesh)
    sc.collection.objects.link(speck)
    for i, name in enumerate(joints):
        speck.vertex_groups.new(name=name).add([3 * i, 3 * i + 1, 3 * i + 2], 1, "REPLACE")
    ob = motion.rig([speck], joints)
    ob.animation_data_create()
    rest = motion.Rest(joints)
    for name in names:
        clip = clips.LIBRARY[name]
        action = bpy.data.actions.new(name)
        action.use_fake_user = True
        ob.animation_data.action = action
        for b in ob.pose.bones:
            b.location, b.rotation_quaternion = (0, 0, 0), (1, 0, 0, 0)
        frames = max(1, round(clip.length * motion.FPS))
        tracks = [motion.solve(rest, clip.pose(i / frames)) for i in range(frames + 1)]
        motion.record(ob, tracks)
        print(f"{name:14s} {frames / motion.FPS:.3f} s  " + "  ".join(f"{k} {v:.3f}" for k, v in clip.marks.items()), flush=True)
    sc.frame_start = 0
    sc.frame_set(0)
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(
        filepath=out, export_format="GLB", use_selection=True, export_animation_mode="ACTIONS", export_influence_nb=1,
        export_frame_range=False, export_optimize_animation_size=True, export_force_sampling=False, export_materials="NONE",
    )  # fmt: skip


if __name__ == "__main__":
    main()
