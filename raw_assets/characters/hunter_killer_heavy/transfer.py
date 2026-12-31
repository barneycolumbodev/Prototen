"""HK-12: dense master to the skinned game mesh, or the kept bake graded again."""

import arms
import bake
import body
import bpy
import finish
import motion

NAME = "HK-12"
# Atlas space by what the player looks at. A pilot has the arms in his face
BOOST = {"Scanner": 1.75, "Thorax": 1.05, "Forearm": 1.12, "Claw": 1.12, "Spring": 0.85, "Toe": 0.92, "Shin": 0.95}
MARKED = {"hull": 1.45, "breech": 1.15}
ARMS = ("Biceps", "Forearm", "Claw")


def split(ob):
    """The arms on their own: from the seat, only they are drawn."""
    me = ob.data
    names = {g.index: g.name.startswith(ARMS) for g in ob.vertex_groups}
    mine = [names[bake.main_group(v)] for v in me.vertices]
    for v in me.vertices:
        v.select = mine[v.index]
    for e in me.edges:
        e.select = all(mine[i] for i in e.vertices)
    for p in me.polygons:
        p.select = all(mine[i] for i in p.vertices)
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_mode(type="FACE")
    bpy.ops.mesh.separate(type="SELECTED")
    bpy.ops.object.mode_set(mode="OBJECT")
    other = next(o for o in bpy.context.selected_objects if o != ob)
    other.name = other.data.name = NAME + " Arms"
    bake.drive.log(len(ob.data.polygons), "shell", len(other.data.polygons), "arms")
    return [ob, other]


def run(sc, args):
    if args.bake:
        bake.make(sc, args, NAME, "hk12", body.body, finish.look, BOOST, MARKED)
    for ob in list(bpy.data.objects):
        bpy.data.objects.remove(ob, do_unlink=True)
    ob, joints, top = bake.fetch(args.maps)
    bake.dress(ob, args.maps, "hk12", args.out, top, "HK-12 • worn olive")
    meshes = split(ob)
    if not body.frames:
        body.rest()
    rig = motion.install(meshes, joints, body.frames, body.HAFT)
    bake.export(args.out / "hk12.glb", [*meshes, rig])


def weapons(sc, args, only=()):
    for stem, parts in (("impact_hammer", arms.HAMMER), ("autocannon", arms.CANNON)):
        if not only or stem in only:
            bake.weapon(sc, args, stem, parts, finish.look)
