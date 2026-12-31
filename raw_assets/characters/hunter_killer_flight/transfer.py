"""HK-09F: dense master to the skinned game mesh, or the kept bake graded again."""

import finish  # First, see build.py
import airframe
import bake
import bpy
import frame
import motion

NAME = "HK-09F"
BOOST = {"Scanner": 1.9, "Thorax": 1.1, "Claw": 1.0, "Blade": 0.8, "Spring": 0.85}
MARKED = {"hatch": 1.7, "danger": 1.7, "stencil": 1.6, "door": 1.3, "number": 1.3}


def run(sc, args):
    if args.bake:
        bake.make(sc, args, NAME, "hk09f", airframe.body, finish.look, BOOST, MARKED)
    for ob in list(bpy.data.objects):
        bpy.data.objects.remove(ob, do_unlink=True)
    ob, joints, top = bake.fetch(args.maps)
    bake.dress(ob, args.maps, "hk09f", args.out, top, "HK-09F • low-visibility grey")
    rig = motion.install([ob], joints)
    bake.export(args.out / "hk09f.glb", [ob, rig])


def weapons(sc, args, only=()):
    bake.weapon(sc, args, "lift_frame", frame.KIT, finish.look, marked={"fin": 1.4, "wing_": 1.2}, size=1024, cage=0.009, ray=0.020, reach=0.09)
