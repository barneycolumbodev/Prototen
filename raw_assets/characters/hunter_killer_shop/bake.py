"""Dense master to game mesh: one atlas, four maps, one skinned GLB.

The raw maps and the unwrapped mesh are kept in a scratch folder (--maps), so
grading them and exporting again (--finish) takes seconds, not a new bake.
"""

import json
import math
from pathlib import Path

import bakeutil
import bpy
import numpy as np
from mathutils import Vector as V

import drive
import surfaces

CLOTH = ("shroud", "lining")
CHANNELS = ("basecolor", "orm", "emission", "normal")
# Where a ray found the master at all; the rest is filled from beside it
HIT = "hit"


def join(obs, name):
    bpy.ops.object.select_all(action="DESELECT")
    for ob in obs:
        ob.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]
    if len(obs) > 1:
        bpy.ops.object.join()
    obs[0].name = obs[0].data.name = name
    return obs[0]


def main_group(v):
    return max(v.groups, key=lambda g: g.weight).group


def area(points):
    a, b, c = points[0], points[1], points[2]
    n = (b - a).cross(c - a)
    if len(points) == 4:
        n = n + (c - a).cross(points[3] - a)
    return n.length / 2


def unwrap(ob, boost, marked, island=0.0003):
    """Metal by its flats, cloth by the pattern it was cut from."""
    me = ob.data
    names = [m.name for m in me.materials]
    cloth = [names[p.material_index] in CLOTH for p in me.polygons]
    for v in me.vertices:
        v.select = False
    for e in me.edges:
        e.select = False
    for p, c in zip(me.polygons, cloth):
        p.select = not c
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_mode(type="FACE")
    bpy.ops.uv.smart_project(angle_limit=math.radians(59), island_margin=island, area_weight=0.12, margin_method="ADD")
    bpy.ops.object.mode_set(mode="OBJECT")
    uv = me.uv_layers.active.data
    at = [v.co for v in me.vertices]
    flat = lambda p: [V((*uv[i].uv, 0)) for i in p.loop_indices[:4]]
    solid = [p for p, c in zip(me.polygons, cloth) if not c]
    density = math.sqrt(sum(area(flat(p)) for p in solid) / sum(area([at[i] for i in p.vertices[:4]]) for p in solid))
    group = {g.index: next((k for key, k in boost.items() if g.name.startswith(key)), 1.0) for g in ob.vertex_groups}
    plan = me.attributes["Plan"].data
    shift = 0.0
    for p, c in zip(me.polygons, cloth):
        if c:
            k = density * 0.001 * boost.get("cloth", 0.7)
            shift = 0 if names[p.material_index] == CLOTH[0] else 7
            for i, v in zip(p.loop_indices, p.vertices):
                q = plan[v].vector
                uv[i].uv = (q[0] * k + shift, q[1] * k)
            continue
        k = group[main_group(me.vertices[p.vertices[0]])] * marked.get(names[p.material_index], 1.0)
        if k != 1:
            for i in p.loop_indices:
                uv[i].uv *= k
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.pack_islands(rotate=True, shape_method="CONCAVE", margin_method="FRACTION", margin=0.0013)
    bpy.ops.mesh.quads_convert_to_tris(quad_method="BEAUTY", ngon_method="BEAUTY")
    bpy.ops.object.mode_set(mode="OBJECT")
    me.update()
    uv = me.uv_layers.active.data  # Edit mode moved it
    used = sum(area([V((*uv[i].uv, 0)) for i in p.loop_indices]) for p in me.polygons)
    drive.log(len(me.polygons), "triangles", len(me.vertices), "vertices,", round(used * 100), "% of the atlas,", round(density), "of its width a metre before packing")


def face_out(obs, high):
    """The game draws one side of a face, and shade falls on one side of it. A
    closed part knows its outside; an open sheet doesn't, so ask which side of
    it has the more room."""
    import bmesh
    from mathutils.bvhtree import BVHTree

    vs, fs, n = [], [], 0
    for h in high:
        me = h.data
        co = np.empty(len(me.vertices) * 3, "f")
        me.vertices.foreach_get("co", co)
        vs.append(co.reshape(-1, 3))
        fs.extend([tuple(n + i for i in p.vertices) for p in me.polygons])
        n += len(me.vertices)
    tree = BVHTree.FromPolygons(np.vstack(vs).tolist(), fs)
    sheets = turned = 0
    for ob in obs:
        bm = bmesh.new()
        bm.from_mesh(ob.data)
        # Only what hangs together with an open edge needs asking
        left = {q for e in bm.edges if len(e.link_faces) != 2 for q in e.link_faces}
        seen = set()
        changed = False
        while left:
            first = left.pop()
            if first in seen:
                continue
            part, todo = [], [first]
            seen.add(first)
            while todo:
                q = todo.pop()
                part.append(q)
                for e in q.edges:
                    for o in e.link_faces:
                        if o not in seen:
                            seen.add(o)
                            todo.append(o)
            sheets += 1
            vote = 0.0
            for q in part[:: max(1, len(part) // 60)]:
                c = q.calc_center_median()
                room = []
                for k in (1, -1):
                    # Past its own skin, then as far as the next thing
                    d = tree.ray_cast(c + q.normal * 0.004 * k, q.normal * k, 0.5)[3]
                    room.append(0.5 if d is None else d)
                vote += q.calc_area() * (room[0] - room[1])
            if vote < 0:
                turned += 1
                changed = True
                for q in part:
                    q.normal_flip()
        if changed:
            bm.to_mesh(ob.data)
            ob.data.update()
        bm.free()
    drive.log(sheets, "open sheets,", turned, "turned the right way out")


def merge(high):
    """One mesh, so a shadow ray from one part finds its neighbours."""
    for ob in high:
        ob.vertex_groups.clear()
    bpy.ops.object.select_all(action="DESELECT")
    for ob in high:
        ob.select_set(True)
    bpy.context.view_layer.objects.active = high[0]
    bpy.ops.object.convert(target="MESH")
    if len(high) > 1:
        bpy.ops.object.join()
    return bpy.context.active_object


def _emit(mat, name, top, reach):
    nt = mat.node_tree
    bs = nt.nodes["Principled BSDF"]
    emit = nt.nodes.new("ShaderNodeEmission")
    emit.name = "bake_emit"

    def carry(src, dst):
        if src.is_linked:
            nt.links.new(src.links[0].from_socket, dst)
        elif hasattr(dst.default_value, "__len__") and not hasattr(src.default_value, "__len__"):
            dst.default_value = (*[src.default_value] * 3, 1)
        else:
            dst.default_value = src.default_value

    if name == HIT:
        emit.inputs[0].default_value = (1, 1, 1, 1)
    elif name == "basecolor":
        carry(bs.inputs["Base Color"], emit.inputs[0])
    elif name == "emission":
        k = bs.inputs["Emission Strength"].default_value / top
        emit.inputs[0].default_value = (*[c * k for c in bs.inputs["Emission Color"].default_value[:3]], 1)
    else:
        combine = nt.nodes.new("ShaderNodeCombineColor")
        combine.name = "bake_combine"
        ao = nt.nodes.new("ShaderNodeAmbientOcclusion")
        ao.name = "bake_ao"
        ao.samples = 16
        ao.inputs["Distance"].default_value = reach
        # Close shade from the fittings, wide shade from a hood or a skirt
        wide = nt.nodes.new("ShaderNodeAmbientOcclusion")
        wide.name = "bake_wide"
        wide.samples = 16
        wide.inputs["Distance"].default_value = reach * 4.5
        both = nt.nodes.new("ShaderNodeMath")
        both.name = "bake_both"
        both.operation = "MULTIPLY"
        nt.links.new(ao.outputs["AO"], both.inputs[0])
        nt.links.new(wide.outputs["AO"], both.inputs[1])
        nt.links.new(both.outputs[0], combine.inputs[0])
        carry(bs.inputs["Roughness"], combine.inputs[1])
        carry(bs.inputs["Metallic"], combine.inputs[2])
        nt.links.new(combine.outputs[0], emit.inputs[0])
    nt.links.new(emit.outputs[0], nt.nodes["Material Output"].inputs[0])


def project(sc, high, ob, size, maps, cage, ray, reach):
    mats = {m for m in high.data.materials}
    top = max([1.0, *surfaces.LIGHTS.values()])
    dst = bpy.data.materials.new("Projection")
    ob.data.materials.clear()
    ob.data.materials.append(dst)
    bpy.ops.object.select_all(action="DESELECT")
    high.select_set(True)
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    for name in (*CHANNELS, HIT):
        sc.cycles.samples = 4 if name == "orm" else 1
        image = bakeutil._new_image("raw_" + name, size, name in ("normal", "orm"))
        bakeutil._set_target([dst], image)
        if name != "normal":
            for mat in mats:
                _emit(mat, name, top, reach)
        bpy.ops.object.bake(
            type="NORMAL" if name == "normal" else "EMIT", use_selected_to_active=True, cage_extrusion=cage,
            max_ray_distance=ray, margin=max(3, int(0.0014 * size)), margin_type="EXTEND", use_clear=True,
        )
        if name != "normal":
            bakeutil._restore(list(mats))
        px = np.empty(size * size * 4, "f")
        image.pixels.foreach_get(px)
        np.save(maps / (name + ".npy"), px.reshape(size, size, 4)[:, :, :3].astype("f2"))
        drive.log("baked", name)
    return top


def grade(base, orm):
    """What the phone needs that Cycles didn't: the shade of the plates laid
    into the colour, grime where it can't be wiped, and bare metal darker than
    the master's, because the game fills shade on its people with flat light."""
    ao, rough, metal = orm[..., 0:1], orm[..., 1:2], orm[..., 2:3]
    lum = base.mean(2, keepdims=True)
    bright = np.clip((metal - 0.55) / 0.35, 0, 1) * np.clip((lum - 0.18) / 0.3, 0, 1)
    base = base * (1 - 0.48 * bright)
    deep = np.clip((0.70 - ao) / 0.6, 0, 1)
    base = base * (1 - 0.6 * deep)
    rough = np.clip(rough + 0.22 * deep, 0, 1)
    return np.clip(base, 0, 1), np.concatenate([np.clip(ao * 1.25, 0, 1), rough, metal], 2)


def image(name, px, out, data):
    h = px.shape[0]
    im = bpy.data.images.new(name, h, h, alpha=False, float_buffer=False, is_data=data)
    im.pixels.foreach_set(np.concatenate([px, np.ones((h, h, 1))], 2).astype("f").ravel())
    im.filepath_raw = str(out / (name + ".png"))
    im.file_format = "PNG"
    im.save()
    return im


def half(px):
    return (px[::2, ::2] + px[1::2, ::2] + px[::2, 1::2] + px[1::2, 1::2]) / 4


def srgb(x):
    return np.where(x <= 0.0031308, x * 12.92, 1.055 * np.maximum(x, 1e-9) ** (1 / 2.4) - 0.055)


def textures(maps, stem, out, tune=grade):
    px = {k: np.load(maps / (k + ".npy")).astype("f") for k in CHANNELS}
    if (maps / (HIT + ".npy")).exists():
        from scipy.ndimage import distance_transform_edt

        missed = np.load(maps / (HIT + ".npy"))[..., 0] < 0.5
        near = distance_transform_edt(missed, return_distances=False, return_indices=True)
        px = {k: v[near[0], near[1]] for k, v in px.items()}
    # Colour comes off the float image the way it was stored: sRGB images hold
    # display values in `pixels`, so grade in linear light and go back.
    lin = lambda c: np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)
    base, orm = tune(lin(px["basecolor"]), px["orm"])
    return {
        "basecolor": image(stem + "_basecolor", srgb(base), out, False),
        "orm": image(stem + "_orm", half(orm), out, True),
        "emission": image(stem + "_emission", half(px["emission"]), out, False),
        "normal": image(stem + "_normal", px["normal"], out, True),
    }


def white(ob):
    me = ob.data
    for name in ("Rest", "Plan", "Tone"):
        if name in me.attributes:
            me.attributes.remove(me.attributes[name])
    if "Color" not in me.color_attributes:
        me.color_attributes.new("Color", "BYTE_COLOR", "POINT").data.foreach_set("color", np.ones(len(me.vertices) * 4, "f"))
    me.color_attributes.active_color = me.color_attributes["Color"]


def export(path, obs, skinned=True):
    bpy.ops.object.select_all(action="DESELECT")
    for ob in obs:
        ob.select_set(True)
    kw = dict(export_animation_mode="ACTIONS", export_frame_range=False, export_influence_nb=4) if skinned else dict(export_animations=False)
    bpy.ops.export_scene.gltf(
        filepath=str(path), export_format="GLB", use_selection=True, export_apply=True, export_tangents=True,
        export_image_format="AUTO", export_vertex_color="ACTIVE", **kw,
    )
    drive.log("exported", path)


def make(sc, args, title, stem, build, look, boost, marked, scale=1.0, cage=0.010, ray=0.022, reach=0.09):
    """Both meshes, the unwrap and the raw maps, all into args.maps."""
    maps = args.maps
    maps.mkdir(parents=True, exist_ok=True)
    high, joints = drive.generate(sc, "High", build, look, True, scale)
    drive.log("master", drive.triangles(high))
    low, joints = drive.generate(sc, "Low", build, look, False, scale)
    drive.log("game mesh", drive.triangles(low))
    ob = join(low, title)
    face_out([ob], high)
    face_out(high, high)
    unwrap(ob, boost, marked)
    top = project(sc, merge(high), ob, args.bake, maps, cage, ray, reach)
    white(ob)
    bpy.data.libraries.write(str(maps / "low.blend"), {ob}, fake_user=True)
    (maps / "low.json").write_text(json.dumps({"name": title, "top": top, "joints": {k: [list(p), q] for k, (p, q) in joints.items()}}))


def fetch(maps):
    note = json.loads((Path(maps) / "low.json").read_text())
    with bpy.data.libraries.load(str(Path(maps) / "low.blend")) as (src, dst):
        dst.objects = list(src.objects)
    ob = dst.objects[0]
    bpy.context.scene.collection.objects.link(ob)
    for me in list(bpy.data.meshes):
        if not me.users:
            bpy.data.meshes.remove(me)
    if "name" in note:
        ob.name = ob.data.name = note["name"]
    return ob, {k: (V(p), q) for k, (p, q) in note["joints"].items()}, note["top"]


def dress(ob, maps, stem, out, top, title, tune=grade):
    tex = textures(Path(maps), stem, out, tune)
    bakeutil.apply_baked_material(ob, tex, title, emission_strength=top)
    return tex


# ------------------------------------------------------------------ weapons


def _shove(obs, away, sign=1):
    """Moving parts apart for the bake, so a ray can't land on its neighbour."""
    for ob in obs:
        if not ob.vertex_groups:
            continue
        names = {g.index: g.name for g in ob.vertex_groups}
        for v in ob.data.vertices:
            v.co += V((0, 0, sign * away[names[main_group(v)]]))


def _build(sc, parts, look, high):
    def go():
        for name, part in parts.items():
            drive.shop.s_part = name
            drive.shop.f.hold(name)
            part["make"]()

    obs, _ = drive.generate(sc, "High" if high else "Low", go, look, high)
    return obs


def weapon(sc, args, stem, parts, look, boost=None, marked=None, size=1024, cage=0.006, ray=0.014, reach=0.05, tune=grade):
    """parts: {name: dict(make=fn, pivot=(x, y, z) mm, parent=name or None)}.
    One GLB of rigid parts on one atlas, each with its own origin."""
    for ob in list(bpy.data.objects):
        bpy.data.objects.remove(ob, do_unlink=True)
    maps = args.maps / stem
    maps.mkdir(parents=True, exist_ok=True)
    away = {k: i * 1.5 for i, k in enumerate(parts)}
    if args.bake:
        surfaces.LIGHTS.clear()
        high = _build(sc, parts, look, True)
        low = _build(sc, parts, look, False)
        drive.log(stem, "master", drive.triangles(high), "game", drive.triangles(low))
        ob = join(low, stem)
        face_out([ob], high)
        face_out(high, high)
        unwrap(ob, boost or {}, marked or {}, 0.0006)
        _shove([*high, ob], away)
        keep, args.bake = args.bake, size
        top = project(sc, merge(high), ob, size, maps, cage, ray, reach)
        args.bake = keep
        _shove([ob], away, -1)
        white(ob)
        bpy.data.libraries.write(str(maps / "low.blend"), {ob}, fake_user=True)
        (maps / "low.json").write_text(json.dumps({"top": top, "joints": {}}))
        for o in list(bpy.data.objects):
            bpy.data.objects.remove(o, do_unlink=True)
    ob, _, top = fetch(maps)
    dress(ob, maps, stem, args.out, top, stem + " • finish", tune)
    made = {}
    for name, part in parts.items():
        o = ob.copy()
        o.data = ob.data.copy()
        bpy.context.scene.collection.objects.link(o)
        g = o.vertex_groups[name].index
        mine = {v.index for v in o.data.vertices if main_group(v) == g}
        import bmesh

        bm = bmesh.new()
        bm.from_mesh(o.data)
        bm.verts.ensure_lookup_table()
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.index not in mine], context="VERTS")
        bm.to_mesh(o.data)
        bm.free()
        o.vertex_groups.clear()
        pivot = V(part.get("pivot", (0, 0, 0))) * 0.001
        for v in o.data.vertices:
            v.co -= pivot
        o.name = o.data.name = name
        o.location = pivot
        up = part.get("parent")
        if up:
            o.parent = made[up]
            o.location = pivot - V(parts[up].get("pivot", (0, 0, 0))) * 0.001
        made[name] = o
        drive.log(name, len(o.data.polygons), "triangles")
    bpy.data.objects.remove(ob, do_unlink=True)
    export(args.out / (stem + ".glb"), list(made.values()), False)
    return made
