"""HK-12. Run with Blender 5.2, see README.md."""

import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE), str(HERE.parent / "hunter_killer_shop"), str(HERE.parents[1] / "_lib")]
import bpy

import arms
import body
import drive
import finish

# Position, target, vertical span in metres, aspect. Unscaled, feet at the origin
VIEWS = {
    "hero": ((3.1, -6.6, 0.85), (0.04, 0.0, 1.36), 3.0, 0.86),
    "off": ((-3.3, -6.4, 1.15), (0, 0.0, 1.36), 3.0, 0.86),
    "low": ((1.2, -4.6, 0.25), (0.02, 0.0, 1.42), 3.1, 0.80),
    "front": ((0, -12, 1.30), (0, 0, 1.36), 2.95, 0.86),
    "side": ((12, -0.4, 1.30), (0, 0.0, 1.30), 2.85, 0.70),
    "rear": ((-4.4, 8, 2.5), (0, 0.05, 1.30), 2.95, 0.86),
    "back": ((0, 12, 1.6), (0, 0, 1.30), 2.85, 0.86),
    "face": ((0.75, -3.2, 2.36), (0.0, -0.18, 2.34), 0.80, 1.15),
    "mug": ((-0.35, -3.4, 2.20), (0.0, -0.18, 2.32), 0.72, 1.15),
    "bust": ((1.5, -4.4, 2.05), (0.04, 0, 2.10), 1.30, 1.25),
    "torso": ((-1.3, -4.4, 1.75), (0, 0, 1.90), 1.20, 1.15),
    "waist": ((1.3, -4.2, 1.35), (0, 0, 1.38), 0.95, 1.1),
    "arm": ((4.0, -2.4, 1.9), (0.62, 0, 1.78), 1.40, 0.75),
    "armr": ((-4.0, -2.4, 1.9), (-0.62, 0, 1.78), 1.40, 0.75),
    "hand": ((0.2, -3.2, 1.7), (0.60, -0.25, 1.12), 0.70, 1.0),
    "leg": ((2.8, -4.2, 0.95), (0.25, 0, 0.68), 1.40, 0.75),
    "legr": ((-2.8, -4.2, 0.95), (-0.25, -0.05, 0.68), 1.40, 0.75),
    "foot": ((1.9, -2.8, 0.85), (0.33, 0.05, 0.22), 0.75, 1.1),
    "calf": ((1.9, 4.0, 1.0), (0.25, 0.05, 0.60), 1.30, 0.85),
    "backside": ((-1.9, 4.6, 2.7), (0, 0, 1.95), 1.35, 1.1),
    "pole": ((3.4, -4.6, 1.7), (0, 0, 1.0), 2.05, 0.6),
    "head": ((1.7, -2.4, 2.1), (0, 0, 1.70), 0.86, 1.2),
    "headoff": ((-1.9, 2.0, 2.1), (0, 0, 1.70), 0.86, 1.2),
    "gun": ((2.2, -2.4, 1.7), (0, -0.33, 1.17), 0.86, 1.5),
    "gunoff": ((-2.6, -1.0, 1.7), (0, -0.33, 1.17), 0.86, 1.5),
    "gunback": ((1.8, 2.2, 1.9), (0, -0.25, 1.17), 0.90, 1.4),
}


def make():
    if args.only:
        body.s.on(1)
        for name in args.only:
            part, _, side = name.partition(":")
            fn = getattr(arms, part, None) or getattr(body, part)
            fn(*([1 if side == "L" else -1, "." + side] if side else []))
    else:
        body.body()


args = drive.options(__doc__, HERE)
args.out.mkdir(parents=True, exist_ok=True)
sc = drive.scene()
if args.load:
    bpy.ops.import_scene.gltf(filepath=str(args.load))
    drive.shoot(sc, args.view, args.out, args.size, args.samples, args.mood, VIEWS)
elif args.bake or args.finish:
    import transfer

    if args.weapons is None:
        transfer.run(sc, args)
    else:
        transfer.weapons(sc, args, args.weapons)
else:
    obs, joints = drive.generate(sc, "HK-12", make, finish.look, not args.low)
    drive.log("built", drive.triangles(obs), "triangles")
    drive.shoot(sc, args.view, args.out, args.size, args.samples, args.mood, VIEWS)
