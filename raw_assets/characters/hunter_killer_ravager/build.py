"""HK Mk 50 Ravager. Run with Blender 5.2, see README.md."""

import argparse
import sys
import time
from pathlib import Path

import bpy  # Provides bmesh and mathutils when using the standalone bpy wheel.

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
sys.path.insert(0, str(HERE.parents[1] / "_lib"))
import anatomy
import finish
import forge

ap = argparse.ArgumentParser(description=__doc__)
ap.add_argument("--out", type=Path, default=HERE)
ap.add_argument("--view", nargs="+", default=[], help="Names from finish.VIEWS")
ap.add_argument("--low", action="store_true", help="Look at the game mesh, unbaked")
ap.add_argument("--pose", default="", help="A stance from motion.py for the pictures")
ap.add_argument("--film", type=int, default=0, metavar="FRAMES", help="A whole loop from motion.py, --pose names it")
ap.add_argument("--part", default="0/1", help="This share of the film's frames, to run several at once")
ap.add_argument("--with", dest="company", nargs="+", default=[], metavar="WHO:CLIP@SECOND:X,Y,Z,YAW")
ap.add_argument("--mood", default="shop")
ap.add_argument("--size", type=int, default=1080)
ap.add_argument("--samples", type=int, default=12)
ap.add_argument("--bake", type=int, default=0, metavar="PIXELS")
ap.add_argument("--load", type=Path, help="Inspect an exported GLB with --view")
args = ap.parse_args(sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else sys.argv[1:])

out = args.out.resolve()
out.mkdir(exist_ok=True, parents=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
sc.render.engine = "CYCLES"
sc.cycles.device = "CPU"
sc.world = bpy.data.worlds.new("Studio")
bpy.context.preferences.filepaths.save_version = 0
clock = time.monotonic()


def log(*a):
    print(round(time.monotonic() - clock, 1), *a, flush=True)


def generate(high):
    forge.begin(high)
    anatomy.body()
    return forge.assemble("HK-50  |  " + ("Master" if high else "Game mesh"), sc, finish.material), dict(forge.joints)


def run():
    if args.load:
        bpy.ops.import_scene.gltf(filepath=str(args.load))
        bpy.data.objects.remove(bpy.data.objects["Icosphere"], do_unlink=True)
        rig = bpy.data.objects["Chassis"]
        clip, _, at = args.pose.partition("@")
        rig.animation_data.action = bpy.data.actions.get(clip.capitalize())
        if rig.animation_data.action:
            rig.animation_data.action_slot = rig.animation_data.action.slots[0]
            sc.frame_set(round(float(at or 0) * rig.animation_data.action.frame_range[1]))
        else:
            for b in rig.pose.bones:
                b.matrix_basis.identity()
    elif args.bake:
        import transfer

        obs, joints = generate(True)
        low, _ = generate(False)
        log("built")
        transfer.bake(sc, obs, low, out, args.bake, joints)
        return
    else:
        obs, joints = generate(not args.low)
        log("built")
        if args.low:
            print(sum(len(p.vertices) - 2 for o in obs for p in o.data.polygons), "triangles")
        if args.pose:
            import motion

            rig = motion.strike(obs, joints, args.pose)
            log("posed")
    for spec in args.company:
        import company

        rig = company.stand(spec)
        if args.pose == "hold" and "choked" in spec:
            company.dangle(rig)
    finish.studio(sc, args.mood)
    if args.film:
        k, n = map(int, args.part.split("/"))
        rest = motion.Rest(joints)
        finish.camera(sc, args.view[0], args.size, args.samples)
        for i in range(k, args.film, n):
            motion.apply(rig, motion.solve(rest, motion.pose(f"{args.pose}@{i / args.film}")))
            sc.render.filepath = str(out / f"{args.pose}_{i:03d}.png")
            bpy.ops.render.render(write_still=True)
        log("filmed")
        return
    for view in args.view:
        finish.camera(sc, view, args.size, args.samples)
        sc.render.filepath = str(out / (view + ".png"))
        bpy.ops.render.render(write_still=True)
        log(view)


if __name__ == "__main__":
    run()
