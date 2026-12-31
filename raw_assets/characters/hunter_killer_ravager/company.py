"""The game's other people and machines, stood next to it for the pictures."""

from math import radians
from pathlib import Path

import bpy
from mathutils import Matrix
from mathutils import Vector as V

ASSETS = Path(__file__).resolve().parents[3] / "assets" / "characters"
MACHINES = {"hk09": "hk09/hk09.glb", "hk12": "hk12/hk12.glb"}


def load(path):
    before, acts = set(bpy.data.objects), set(bpy.data.actions)
    bpy.ops.import_scene.gltf(filepath=str(ASSETS / path))
    new = [o for o in bpy.data.objects if o not in before]
    for o in [o for o in new if o.name.startswith("Icosphere")]:
        new.remove(o)
        bpy.data.objects.remove(o, do_unlink=True)
    return new, {a.name.split(".")[0]: a for a in bpy.data.actions if a not in acts}


def dress(who, meshes):
    """Godot gives the men their textures by name; Blender has to be told."""
    mat = bpy.data.materials.new(who)
    mat.use_nodes = True
    nt = mat.node_tree
    bs = nt.nodes["Principled BSDF"]
    maps = {}
    for name in ("basecolor", "normal", "orm"):
        maps[name] = nt.nodes.new("ShaderNodeTexImage")
        maps[name].image = bpy.data.images.load(str(ASSETS / "triad_tripo" / who / f"{who}_{name}.png"))
        if name != "basecolor":
            maps[name].image.colorspace_settings.name = "Non-Color"
    nt.links.new(maps["basecolor"].outputs[0], bs.inputs["Base Color"])
    split = nt.nodes.new("ShaderNodeSeparateColor")
    nt.links.new(maps["orm"].outputs[0], split.inputs[0])
    nt.links.new(split.outputs[1], bs.inputs["Roughness"])
    bump = nt.nodes.new("ShaderNodeNormalMap")
    nt.links.new(maps["normal"].outputs[0], bump.inputs["Color"])
    nt.links.new(bump.outputs[0], bs.inputs["Normal"])
    for o in meshes:
        o.data.materials.clear()
        o.data.materials.append(mat)


def stand(spec):
    """`gun_bomber:choked@0.4:0,-1,0,180`: who, clip and second, where and facing."""
    who, clip, place = (spec.split(":") + ["", ""])[:3]
    if who in MACHINES:
        new, clips = load(MACHINES[who])
    else:
        # The clips live on the bare triad rig, on the same bones
        bare, clips = load("triad/triad.gltf")
        new, _ = load(f"triad_tripo/{who}/{who}.gltf")
        for o in bare:
            bpy.data.objects.remove(o, do_unlink=True)
        for o in [o for o in new if "__" in o.name]:  # Pieces for dismemberment
            new.remove(o)
            bpy.data.objects.remove(o, do_unlink=True)
        dress(who, [o for o in new if o.type == "MESH"])
    rig = next(o for o in new if o.type == "ARMATURE")
    name, _, at = clip.partition("@")
    rig.animation_data_create()
    rig.animation_data.action = clips.get(name)
    if clips.get(name):
        rig.animation_data.action_slot = clips[name].slots[0]
        f = float(at or 0) * bpy.context.scene.render.fps / bpy.context.scene.render.fps_base
        poses = [(b, b.matrix_basis.copy()) for b in rig.pose.bones]
        bpy.context.scene.frame_set(int(f))
        bpy.context.view_layer.update()
        poses = [(b, b.matrix_basis.copy()) for b in rig.pose.bones]
        rig.animation_data.action = None
        for b, m in poses:
            b.matrix_basis = m
    x, y, z, yaw = ([float(q) for q in place.split(",")] + [0, 0, 0, 0])[:4]
    top = rig
    while top.parent:
        top = top.parent
    top.matrix_world = Matrix.Translation(V((x, y, z))) @ Matrix.Rotation(radians(yaw), 4, "Z") @ top.matrix_world
    bpy.context.view_layer.update()
    return rig


def dangle(rig, kick=1.0):
    """Off the floor: legs swinging, toes down, hands at the wrist that has him."""
    X = V((1, 0, 0))
    for name, a in [("thigh.L", -38), ("shin.L", 62), ("foot.L", 34), ("thigh.R", 10), ("shin.R", 34), ("foot.R", 38), ("head", -14)]:
        b = rig.pose.bones[name]
        axis = (rig.matrix_world @ b.matrix).to_3x3().inverted() @ (rig.matrix_world.to_3x3() @ X)
        b.matrix_basis = b.matrix_basis @ Matrix.Rotation(radians(a * kick), 4, axis.normalized())
        bpy.context.view_layer.update()
