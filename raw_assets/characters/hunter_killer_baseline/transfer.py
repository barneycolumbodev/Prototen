"""HK-09: dense master to the skinned game mesh, or the kept bake graded again."""

import arms
import bake
import body
import bpy
import finish
import motion

NAME = "HK-09 Baseline"
BOOST = {"Scanner": 2.1, "Thorax": 1.1, "Claw": 1.05, "Blade": 0.8, "Spring": 0.85, "cloth": 0.62}
MARKED = {"unit": 1.5, "tally": 1.5, "shoulder": 1.3, "thigh": 1.2}


def run(sc, args):
    if args.bake:
        bake.make(sc, args, NAME, "hk09", body.body, finish.look, BOOST, MARKED)
    for ob in list(bpy.data.objects):
        bpy.data.objects.remove(ob, do_unlink=True)
    ob, joints, top = bake.fetch(args.maps)
    bake.dress(ob, args.maps, "hk09", args.out, top, "HK-09 • black oxide")
    rig = motion.install([ob], joints)
    bake.export(args.out / "hk09.glb", [ob, rig])


def weapons(sc, args, only=()):
    for stem, parts in (("rail_cannon", arms.GUN), ("folding_saw", arms.SAW), ("splinter_arm", arms.SPLINTER)):
        if not only or stem in only:
            # The pilot has the shard gun right in front of him
            bake.weapon(sc, args, stem, parts, finish.look, marked={"breech": 1.4, "struck": 1.3, "strucker": 1.3}, size=2048 if stem == "splinter_arm" else 1024)
    if not only or "splinter_arm" in only:
        # What the game shades itself: the blades left in the rack
        bake.export(args.out / "splinter_arm_blades.glb", [arms.blades()], False)
