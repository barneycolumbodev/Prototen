"""HK-09F. Run with Blender 5.2, see README.md."""

import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE), str(HERE.parent / "hunter_killer_shop"), str(HERE.parents[1] / "_lib")]
import bpy

import finish  # First, these two: the ground machine's body.py puts its own folder in front
import transfer
import airframe as body
import drive
import frame as arms

args = drive.options(__doc__, HERE)
args.out.mkdir(parents=True, exist_ok=True)
sc = drive.scene()


def make():
    if args.only:
        body.s.on(1)
        for name in args.only:
            part, _, side = name.partition(":")
            if hasattr(arms, part):
                getattr(arms, part)()
                continue
            getattr(body, part)(*([int(side)] if side else []))
    else:
        body.body()
        if '--bare' not in sys.argv:
            arms.lift()


if args.load:
    bpy.ops.import_scene.gltf(filepath=str(args.load))
    drive.shoot(sc, args.view, args.out, args.size, args.samples, args.mood)
elif args.bake or args.finish:
    if args.weapons is None:
        transfer.run(sc, args)
    else:
        transfer.weapons(sc, args, args.weapons)
else:
    obs, joints = drive.generate(sc, "HK-09F", make, finish.look, not args.low)
    drive.log("built", drive.triangles(obs), "triangles")
    drive.shoot(sc, args.view, args.out, args.size, args.samples, args.mood)
