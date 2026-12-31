"""Bake the full machine, wire by wire, on to the game mesh in Cycles."""

import math
import time

import bakeutil
import bpy
import numpy as np
from mathutils import Vector as V
from mathutils.bvhtree import BVHTree

import cable

from finish import LIGHT


HAND = ("Claw", "Index", "Middle", "Ring", "Little", "Thumb")
ARM = ("Biceps", "Forearm", *HAND)


def main_group(v):
    return max(v.groups, key=lambda g: g.weight).group


def lay_cable(ob, others):
    """UVs for everything made of wire, straight from how it was built, and how
    much sky each point of it sees, kept in the vertex colours."""
    me = ob.data
    n = len(me.vertices)
    plan, tone = np.empty(n * 2, "f"), np.empty(n * 2, "f")
    me.attributes["Plan"].data.foreach_get("vector", plan)
    me.attributes["Tone"].data.foreach_get("vector", tone)
    plan, tone = plan.reshape(-1, 2), tone.reshape(-1, 2)
    uv = me.uv_layers.new(name="UVMap").data
    for f in me.polygons:
        u = [plan[i][0] for i in f.vertices]
        turn = abs(tone[f.vertices[0]][1])
        if turn and max(u) - min(u) > turn / 2:
            mid = (max(u) + min(u)) / 2
            u = [q + turn if q < mid else q for q in u]
        for i, q, v in zip(f.loop_indices, u, f.vertices, strict=True):
            uv[i].uv = (q, plan[v][1])
    vs, fs = [], []
    for o in (ob, *others):
        k = len(vs)
        vs += [v.co.copy() for v in o.data.vertices]
        fs += [tuple(k + i for i in f.vertices) for f in o.data.polygons]
    tree = BVHTree.FromPolygons(vs, fs)
    golden = math.pi * (3 - 5**0.5)
    ball = [V((math.cos(golden * i) * (1 - z * z) ** 0.5, math.sin(golden * i) * (1 - z * z) ** 0.5, z)) for i in range(40) for z in [1 - (2 * i + 1) / 40]]
    paint = me.color_attributes.new("Color", "BYTE_COLOR", "POINT").data
    for v in me.vertices:
        p, seen, total = v.co + v.normal * 0.012, 0.0, 0.0
        for d in ball:
            c = d.dot(v.normal)
            if c > 0.05:
                total += c
                far = tree.ray_cast(p, d, 0.22)[3]
                seen += c * (1 if far is None else min(1, far / 0.22) ** 1.5)
        a = float(tone[v.index][0]) * (0.18 + 0.82 * min(1, seen / total * 1.15))
        paint[v.index].color = (a, a, a, 1)


def join(obs, name):
    bpy.ops.object.select_all(action="DESELECT")
    for ob in obs:
        ob.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]
    if len(obs) > 1:
        bpy.ops.object.join()
    obs[0].name = obs[0].data.name = name
    return obs[0]


def triangles(ob):
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.quads_convert_to_tris(quad_method="BEAUTY", ngon_method="BEAUTY")
    bpy.ops.object.mode_set(mode="OBJECT")
    return len(ob.data.polygons)


def prepare(low):
    ob = join(low, "HK-50")
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(
        angle_limit=math.radians(59), island_margin=0.0003, area_weight=0.12, margin_method="ADD"
    )
    bpy.ops.object.mode_set(mode="OBJECT")
    me = ob.data
    uv = me.uv_layers.active.data
    # More of the atlas for the face, the hands and the plates with paint on
    weights = {
        g.index: (2.3 if g.name in ("Scanner", "Jaw") else 1.35 if g.name.startswith(HAND) else 0.8 if g.name.startswith("Tail") else 1.0)
        for g in ob.vertex_groups
    }
    marked = {"unit", "insignia", "stripe", "shoulder", "vambrace", "thigh"}
    for f in me.polygons:
        scale = weights[main_group(me.vertices[f.vertices[0]])]
        if me.materials[f.material_index].name in marked:
            scale *= 1.7
        if scale != 1:
            for i in f.loop_indices:
                uv[i].uv *= scale
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.pack_islands(rotate=True, shape_method="AABB", margin_method="FRACTION", margin=0.0013)
    bpy.ops.mesh.quads_convert_to_tris(quad_method="BEAUTY", ngon_method="BEAUTY")
    bpy.ops.object.mode_set(mode="OBJECT")
    me.update()
    print(
        len(me.polygons),
        "triangles",
        len(me.vertices),
        "vertices",
        len(ob.vertex_groups),
        "parts",
        flush=True,
    )
    return ob


def merge_castings(high):
    """One evaluated mesh, so a shadow ray from one part finds its neighbours."""
    bpy.ops.object.select_all(action="DESELECT")
    for obj in high:
        obj.vertex_groups.clear()
        obj.select_set(True)
    bpy.context.view_layer.objects.active = high[0]
    bpy.ops.object.convert(target="MESH")
    bpy.ops.object.join()
    src = bpy.context.active_object
    print("Source", src.name, len(src.data.polygons), "faces", flush=True)
    return [src]


def split(ob):
    """Arms apart from the rest, on one material: a pilot looks out from inside
    the shell but should still see his own fists."""
    arms = {g.index for g in ob.vertex_groups if g.name.startswith(ARM)}
    me = ob.data
    for v in me.vertices:
        v.select = main_group(v) in arms
    for e in me.edges:
        e.select = all(me.vertices[i].select for i in e.vertices)
    for f in me.polygons:
        f.select = all(me.vertices[i].select for i in f.vertices)
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.separate(type="SELECTED")
    bpy.ops.object.mode_set(mode="OBJECT")
    other = next(o for o in bpy.context.selected_objects if o != ob)
    other.name = other.data.name = "HK-50 Arms"
    print(len(me.polygons), "shell", len(other.data.polygons), "arms")
    return [ob, other]


def grade(base, orm):
    """The game fills the shade on its people with flat light, which turns
    polished steel to chalk. Bare metal goes in darker than the master's."""
    n = len(base.pixels)
    c, m = np.empty(n, "f"), np.empty(n, "f")
    base.pixels.foreach_get(c)
    orm.pixels.foreach_get(m)
    c, metal = c.reshape(-1, 4), m.reshape(-1, 4)[:, 2:3]
    k = np.clip((metal - 0.55) / 0.35, 0, 1) * np.clip((c[:, :3].mean(1, keepdims=True) - 0.22) / 0.3, 0, 1)
    c[:, :3] *= 1 - 0.36 * k
    base.pixels.foreach_set(c.ravel())
    base.save()


def bake(sc, high, low, out, size, joints):
    t = time.monotonic()

    def log(s):
        print(round(time.monotonic() - t, 1), s, flush=True)

    high = merge_castings(high)
    wires = join([o for o in low if o.data.materials[0].name == "fibre"], "Wires")
    plates = [o for o in low if o != wires]
    lay_cable(wires, plates)
    print(triangles(wires), "triangles of wire")
    log("cable laid")
    ob = prepare(plates)
    log("UVs packed")
    mats = {m for obj in high for m in obj.data.materials}
    dst = bpy.data.materials.new("Projection")
    ob.data.materials.clear()
    ob.data.materials.append(dst)
    for obj in high:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = ob
    # One-step emission transfers. AO rays trace the assembled high-detail body.
    textures = {}
    for name in ("basecolor", "orm", "emission", "normal"):
        image = bakeutil._new_image("hk50_" + name, size, name in ("normal", "orm"))
        bakeutil._set_target([dst], image)
        for mat in mats:
            nt = mat.node_tree
            bs = nt.nodes["Principled BSDF"]
            if name == "normal":
                continue
            emit = nt.nodes.new("ShaderNodeEmission")
            emit.name = "bake_emit"
            if name == "basecolor":
                src = bs.inputs["Base Color"]
                if src.is_linked:
                    nt.links.new(src.links[0].from_socket, emit.inputs[0])
                else:
                    emit.inputs[0].default_value = src.default_value
            if name == "emission":
                strength = bs.inputs["Emission Strength"].default_value
                v = bs.inputs["Emission Color"].default_value
                emit.inputs[0].default_value = (*[c * strength / max(LIGHT.values()) for c in v[:3]], 1)
            if name == "orm":
                combine = nt.nodes.new("ShaderNodeCombineColor")
                ao = nt.nodes.new("ShaderNodeAmbientOcclusion")
                ao.samples = 16
                ao.inputs["Distance"].default_value = 0.08
                nt.links.new(ao.outputs["AO"], combine.inputs[0])
                for i, key in [(1, "Roughness"), (2, "Metallic")]:
                    src = bs.inputs[key]
                    if src.is_linked:
                        nt.links.new(src.links[0].from_socket, combine.inputs[i])
                    else:
                        combine.inputs[i].default_value = src.default_value
                nt.links.new(combine.outputs[0], emit.inputs[0])
            nt.links.new(emit.outputs[0], nt.nodes["Material Output"].inputs[0])
        sc.cycles.samples = 1
        bpy.ops.object.bake(
            type="NORMAL" if name == "normal" else "EMIT",
            use_selected_to_active=True,
            cage_extrusion=0.017,
            max_ray_distance=0.034,
            margin=max(3, int(0.0014 * size)),
            margin_type="EXTEND",
            use_clear=True,
        )
        for mat in mats:
            bakeutil._restore([mat])
        image.filepath_raw = str(out / (image.name + ".png"))
        image.file_format = "PNG"
        image.save()
        textures[name] = image
        log(name)
    grade(textures["basecolor"], textures["orm"])
    # Roughness, metal and light read well enough at half the size
    for name in ("orm", "emission"):
        textures[name].scale(size // 2, size // 2)
        textures[name].save()
    bakeutil.apply_baked_material(ob, textures, "HK-50 • ablator and wire", emission_strength=max(LIGHT.values()))
    for source in high:
        bpy.data.objects.remove(source, do_unlink=True)
    ob.data.color_attributes.new("Color", "BYTE_COLOR", "POINT").data.foreach_set("color", np.ones(len(ob.data.vertices) * 4, "f"))
    wires.data.materials.clear()
    wires.data.materials.append(cable.material(cable.images(out)))
    ob = join([ob, wires], "HK-50")
    ob.data.uv_layers.active = ob.data.uv_layers["UVMap"]
    for name in ("Rest", "Plan", "Tone"):
        ob.data.attributes.remove(ob.data.attributes[name])
    ob.data.color_attributes.active_color = ob.data.color_attributes["Color"]

    import motion

    meshes = split(ob)
    rig = motion.install(meshes, joints)
    bpy.ops.object.select_all(action="DESELECT")
    for part in [*meshes, rig]:
        part.select_set(True)
    bpy.ops.export_scene.gltf(
        filepath=str(out / "hk50.glb"),
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_tangents=True,
        export_image_format="AUTO",
        export_animation_mode="ACTIONS",
        export_influence_nb=4,
        export_vertex_color="ACTIVE",
        export_frame_range=False,
    )
    log("exported")
