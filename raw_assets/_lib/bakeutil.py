"""Shared high->low baking helpers for asset generator scripts (CLAUDE.md §7).

Usage from a generator script (run through tools/blender.sh):
    sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "..", "_lib"))
    import bakeutil
    bakeutil.unwrap(low, boost={material: 2.0})
    tex = bakeutil.bake_textures(high, low, materials, 2048, tex_dir, "fp_arms")
    bakeutil.apply_baked_material(low, tex, "fp_arms", emission_strength=2.0)
    bakeutil.export_gltf(low, path)

Channels: base colour (with AO cavity grime), ORM (AO/roughness/metal),
tangent normal, emission. Bakes use Cycles on the CPU with selected-to-active.
"""
import os

import bpy
import numpy as np


def weld_for_reduction(ob, tolerance=2e-5):
    """Join glTF vertices split for UVs and normals before decimation.

    Blender stores the UVs on the face corners. These stay split, but the
    reducer can no longer pull the two sides of an edge apart.
    """
    import bmesh
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=tolerance)
    bm.to_mesh(ob.data)
    bm.free()
    if ob.data.has_custom_normals:
        with bpy.context.temp_override(object=ob, active_object=ob, selected_objects=[ob]):
            bpy.ops.mesh.customdata_custom_splitnormals_clear()


def discard_collapsed_fittings(ob):
    """Decimation can flatten a tiny screw or lamp into two coincident
    triangles. Drop only an isolated, double-sided triangle with no volume.
    This leaves the normals and UVs of every real surface alone.
    """
    import bmesh
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    collapsed = [v for v in bm.verts if len(v.link_faces) == 2
                 and len(v.link_faces[0].verts) == 3
                 and set(v.link_faces[0].verts) == set(v.link_faces[1].verts)
                 and all(len(u.link_faces) == 2 for u in v.link_faces[0].verts)]
    if collapsed:
        bmesh.ops.delete(bm, geom=collapsed, context="VERTS")
        bm.to_mesh(ob.data)
        ob.data.update()
    bm.free()


def unwrap(low, boost=None, angle_deg=60.0, margin=0.003, closeup=None):
    """Smart-UV-project `low`, scale islands of materials in `boost` (name -> factor), pack.
    `closeup(centre, normal, name)` gives a face its own factor on top: more for what sits against the eye."""
    import math
    bpy.ops.object.select_all(action="DESELECT")
    low.select_set(True)
    bpy.context.view_layer.objects.active = low
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(angle_deg), island_margin=margin)
    bpy.ops.object.mode_set(mode="OBJECT")
    if boost or closeup:
        names = [m.name if m else "" for m in low.data.materials]
        uv = low.data.uv_layers.active.data
        for poly in low.data.polygons:
            name = names[poly.material_index] if poly.material_index < len(names) else ""
            factor = (boost or {}).get(name, 1.0)
            if closeup:
                factor *= closeup(poly.center, poly.normal, name)
            if factor != 1.0:
                for li in poly.loop_indices:
                    uv[li].uv = uv[li].uv * factor
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.pack_islands(margin=margin, rotate=True)
    bpy.ops.object.mode_set(mode="OBJECT")


def _new_image(name, size, non_color):
    img = bpy.data.images.new(name, size, size, alpha=False)
    img.colorspace_settings.name = "Non-Color" if non_color else "sRGB"
    return img


def _set_target(materials, image):
    for mat in materials:
        nt = mat.node_tree
        node = nt.nodes.get("bake_target") or nt.nodes.new("ShaderNodeTexImage")
        node.name = "bake_target"
        node.image = image
        nt.nodes.active = node


def _route(materials, channel):
    for mat in materials:
        nt = mat.node_tree
        bsdf = nt.nodes["Principled BSDF"]
        emit = nt.nodes.new("ShaderNodeEmission")
        emit.name = "bake_emit"
        if channel == "Emission":
            strength = bsdf.inputs["Emission Strength"].default_value
            emit.inputs["Color"].default_value = bsdf.inputs["Emission Color"].default_value if strength > 0 else (0, 0, 0, 1)
        else:
            src = bsdf.inputs[channel]
            if src.is_linked:
                nt.links.new(src.links[0].from_socket, emit.inputs["Color"])
            else:
                v = src.default_value
                emit.inputs["Color"].default_value = tuple(v) if hasattr(v, "__len__") else (v, v, v, 1)
        nt.links.new(emit.outputs["Emission"], nt.nodes["Material Output"].inputs["Surface"])


def _restore(materials):
    for mat in materials:
        nt = mat.node_tree
        nt.links.new(nt.nodes["Principled BSDF"].outputs["BSDF"], nt.nodes["Material Output"].inputs["Surface"])
        emit = nt.nodes.get("bake_emit")
        if emit:
            nt.nodes.remove(emit)


def _pixels(img):
    a = np.empty(img.size[0] * img.size[1] * 4, dtype=np.float32)
    img.pixels.foreach_get(a)
    return a.reshape(-1, 4)


def bake_textures(high, low, materials, size, tex_dir, prefix, cage=0.0012, ray=0.004, ao_distance=0.02,
                  grime=0.45, log=print):
    """Bakes HIGH -> LOW. Both must use materials from `materials`. Returns {key: image}."""
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    if scene.world is None:
        scene.world = bpy.data.worlds.new("bake_world")
    bpy.ops.object.select_all(action="DESELECT")
    high.select_set(True)
    low.select_set(True)
    bpy.context.view_layer.objects.active = low

    def bake(kind, image, samples):
        _set_target(materials, image)
        scene.cycles.samples = samples
        bpy.ops.object.bake(type=kind, use_selected_to_active=True, cage_extrusion=cage,
                            max_ray_distance=ray, margin=12, use_clear=True)

    imgs = {}
    for key, channel, non_color in (("base", "Base Color", False), ("rough", "Roughness", True),
                                    ("metal", "Metallic", True), ("emit", "Emission", False)):
        imgs[key] = _new_image(f"{prefix}_{key}", size, non_color)
        _route(materials, channel)
        bake("EMIT", imgs[key], 1)
        _restore(materials)
        log(f"{prefix}: baked {key}")
    imgs["ao"] = _new_image(f"{prefix}_ao", size, True)
    scene.world.light_settings.distance = ao_distance
    bake("AO", imgs["ao"], 48)
    log(f"{prefix}: baked ao")
    imgs["normal"] = _new_image(f"{prefix}_normal", size, True)
    bake("NORMAL", imgs["normal"], 8)
    log(f"{prefix}: baked normal")

    ao = _pixels(imgs["ao"])[:, 0]
    base = _pixels(imgs["base"])
    base[:, :3] *= ((1.0 - grime) + grime * ao)[:, None]
    out_base = _new_image(f"{prefix}_basecolor", size, False)
    out_base.pixels.foreach_set(base.ravel())
    orm = np.ones((size * size, 4), dtype=np.float32)
    orm[:, 0] = ao
    orm[:, 1] = _pixels(imgs["rough"])[:, 0]
    orm[:, 2] = _pixels(imgs["metal"])[:, 0]
    out_orm = _new_image(f"{prefix}_orm", size, True)
    out_orm.pixels.foreach_set(orm.ravel())

    os.makedirs(tex_dir, exist_ok=True)
    final = {"basecolor": out_base, "orm": out_orm, "normal": imgs["normal"], "emission": imgs["emit"]}
    for key, img in final.items():
        img.filepath_raw = os.path.join(tex_dir, f"{prefix}_{key}.png")
        img.file_format = "PNG"
        img.save()
        img.filepath = img.filepath_raw
    return final


def clean_low(ob, tolerance=2.e-7):
    """Remove collapsed bevels and lock triangulation before projecting normals.

    Never weld the whole object. Two parts can touch and still need to
    move apart. Dissolving *edges* only merges already connected points.
    """
    import bmesh
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bmesh.ops.dissolve_degenerate(bm, edges=list(bm.edges), dist=tolerance)
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 3])
    bmesh.ops.dissolve_degenerate(bm, edges=list(bm.edges), dist=tolerance)
    bm.to_mesh(ob.data)
    bm.free()
    ob.data.update()


def separate_for_bake(ob, offsets, sign=1.0):
    """Slide disconnected moving parts into their own lanes for projection.

    offsets is indexed by the face attribute part_id. Pass those same
    distances to bake_maps as spread to keep scan coordinates assembled.
    """
    me = ob.data
    ids = np.empty(len(me.polygons), np.int32)
    counts = np.empty_like(ids)
    vertices = np.empty(len(me.loops), np.int32)
    me.attributes["part_id"].data.foreach_get("value", ids)
    me.polygons.foreach_get("loop_total", counts)
    me.loops.foreach_get("vertex_index", vertices)
    shifts = np.zeros(len(me.vertices), np.float32)
    shifts[vertices] = np.repeat(np.asarray(offsets, np.float32)[ids], counts)
    co = np.empty(3 * len(shifts), np.float32)
    me.vertices.foreach_get("co", co)
    co[1::3] += sign * shifts
    me.vertices.foreach_set("co", co)
    me.update()


def bake_maps(high, low, materials, size, out_dir, spread=0.0, cage=0.0009, ray=0.0032, log=print):
    """Bakes what a finish needs to know about HIGH, as arrays for fieldwear.py: where each texel is on the gun,
    which way it faces, what it's made of, how sharp an edge or deep a corner it sits in, and the tangent normal.
    `spread` is how far apart (along Y) the parts stand for the bake, or a list of where each part stands
    (EXPLODE.values()); positions come out with it taken off."""
    import json
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    if scene.world is None:
        scene.world = bpy.data.worlds.new("bake_world")
    os.makedirs(out_dir, exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    high.select_set(True)
    low.select_set(True)
    bpy.context.view_layer.objects.active = low

    def shade(kind):
        """Swaps every material for an emitter that shows `kind`."""
        for i, mat in enumerate(materials):
            N, L = mat.node_tree.nodes, mat.node_tree.links
            for n in [n for n in N if n.name.startswith("map_")]:
                N.remove(n)

            def node(t, name):
                n = N.new(t)
                n.name = "map_" + name
                return n
            emit = node("ShaderNodeEmission", "emit")
            if kind == "id":
                emit.inputs["Color"].default_value = ((i + 1) / 64., 0, 0, 1)
            elif kind in ("pos", "nor"):
                geo, add = node("ShaderNodeNewGeometry", "geo"), node("ShaderNodeVectorMath", "add")
                add.inputs[1].default_value = (4, 4, 4)       # an emitter can't be negative
                L.new(geo.outputs["Position" if kind == "pos" else "Normal"], add.inputs[0])
                L.new(add.outputs[0], emit.inputs["Color"])
            else:
                comb = node("ShaderNodeCombineColor", "comb")
                for socket, inside, dist in (("Red", False, .007), ("Green", True, .0011), ("Blue", True, .0032)):
                    ao = node("ShaderNodeAmbientOcclusion", socket)
                    ao.inside, ao.samples = inside, 8
                    ao.inputs["Distance"].default_value = dist
                    L.new(ao.outputs["AO"], comb.inputs[socket])
                L.new(comb.outputs[0], emit.inputs["Color"])
            L.new(emit.outputs[0], N["Material Output"].inputs["Surface"])

    for kind, px, samples in (("pos", size, 1), ("nor", size, 1), ("id", size, 1), ("cav", size // 2, 6), ("tan", size, 3)):
        img = bpy.data.images.new("map_" + kind, px, px, alpha=False, float_buffer=True)
        img.colorspace_settings.name = "Non-Color"
        if kind != "tan":
            shade(kind)
        else:
            _restore(materials)
        _set_target(materials, img)
        scene.cycles.samples = samples
        # Even Blender's EXTEND mixes neighbouring values. For positions and
        # material ids this invents parts in the gutters. Let Surface._pad
        # extend the finished colours and normals by nearest neighbour. Only
        # the half-resolution AO needs a border before sampling it.
        bpy.ops.object.bake(type="NORMAL" if kind == "tan" else "EMIT", use_selected_to_active=True, cage_extrusion=cage,
                            max_ray_distance=ray, margin=4 if kind == "cav" else 0, margin_type="EXTEND", use_clear=True)
        a = _pixels(img).reshape(px, px, 4)[:, :, :3]
        if kind == "pos":
            seen = a[:, :, 0] > 0
            a = a - 4
            if not np.isscalar(spread):
                stands = np.sort(np.asarray(list(spread) + [0.0], np.float32))
                a[:, :, 1] -= stands[np.searchsorted((stands[1:] + stands[:-1]) / 2, a[:, :, 1])]
            elif spread:
                a[:, :, 1] -= np.round(a[:, :, 1] / spread) * spread
            np.save(os.path.join(out_dir, "seen.npy"), seen)
        elif kind == "nor":
            a = a - 4
        elif kind == "id":
            a = np.round(a[:, :, 0] * 64).astype(np.uint8)
        np.save(os.path.join(out_dir, kind + ".npy"), a if kind == "id" else a.astype(np.float32 if kind == "pos" else np.float16))
        bpy.data.images.remove(img)
        log("baked map", kind, flush=True)
    with open(os.path.join(out_dir, "kinds.json"), "w") as f:
        json.dump([m.name for m in materials], f)


def bake_finished(high, low, materials, size, tex_dir, prefix, finish_py, maps, spread=0.0, cage=0.0012, ray=0.004,
                  log=print, emission=True, shape_py=""):
    """In place of bake_textures() for a gun with its own finish.py: bakes the maps into `maps`, runs the finish over
    them with the system Python (NumPy, SciPy, Pillow) and returns the same {key: image}. The maps stay, so the
    finish can be changed and run again on its own in about a minute (.claude/skills/graphize). With `shape_py`, the
    build script, maps it already baked at this size are used again for as long as the script is unchanged."""
    import hashlib
    import subprocess
    key, stamp = "", os.path.join(maps, "baked_from.txt")
    if shape_py:
        with open(shape_py, "rb") as f:
            key = f"{hashlib.sha256(f.read()).hexdigest()} {size}"
    if key and os.path.exists(stamp) and open(stamp).read() == key:
        log("maps: the shape hasn't changed, using", maps)
    else:
        if os.path.exists(stamp):
            os.remove(stamp)
        bake_maps(high, low, materials, size, maps, spread, cage, ray, log)
        if key:
            with open(stamp, "w") as f:
                f.write(key)
    subprocess.run(["python3", finish_py, "--maps", maps, "--out", tex_dir], check=True)
    channels = ["basecolor", "orm", "normal"]
    if emission:
        channels.append("emission")
    tex = {k: bpy.data.images.load(os.path.join(tex_dir, f"{prefix}_{k}.png")) for k in channels}
    for k in ("orm", "normal"):
        tex[k].colorspace_settings.name = "Non-Color"
    return tex


def _gltf_output_group():
    g = bpy.data.node_groups.get("glTF Material Output")
    if g is None:
        g = bpy.data.node_groups.new("glTF Material Output", "ShaderNodeTree")
        g.interface.new_socket("Occlusion", in_out="INPUT", socket_type="NodeSocketFloat")
    return g


def apply_baked_material(low, tex, name, emission_strength=1.0):
    """Replaces LOW's materials with one material using the baked textures."""
    mat = bpy.data.materials.new(name)
    nt = mat.node_tree
    N, L = nt.nodes, nt.links
    bsdf = N["Principled BSDF"]

    def img(i):
        n = N.new("ShaderNodeTexImage")
        n.image = i
        return n

    L.new(img(tex["basecolor"]).outputs["Color"], bsdf.inputs["Base Color"])
    sep = N.new("ShaderNodeSeparateColor")
    L.new(img(tex["orm"]).outputs["Color"], sep.inputs["Color"])
    L.new(sep.outputs["Green"], bsdf.inputs["Roughness"])
    L.new(sep.outputs["Blue"], bsdf.inputs["Metallic"])
    occl = N.new("ShaderNodeGroup")
    occl.node_tree = _gltf_output_group()
    L.new(sep.outputs["Red"], occl.inputs["Occlusion"])
    nmap = N.new("ShaderNodeNormalMap")
    L.new(img(tex["normal"]).outputs["Color"], nmap.inputs["Color"])
    L.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])
    if "emission" in tex:
        L.new(img(tex["emission"]).outputs["Color"], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    mat.use_backface_culling = True
    low.data.materials.clear()
    low.data.materials.append(mat)
    for poly in low.data.polygons:
        poly.material_index = 0
    return mat


def export_gltf(ob, path):
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLTF_SEPARATE", export_texture_dir="textures",
                              use_selection=True, export_apply=True, export_tangents=True,
                              export_image_format="AUTO")


def tri_count(ob):
    ob.data.calc_loop_triangles()
    return len(ob.data.loop_triangles)


# ---------------------------------------------------------------- the support arm (docs/design.md §5.7c)
# The Clinch takes the left hand off the gun to grab a collar: the game hides
# the gun arms' left hand and arm (a `support_arm` node) so there's never a
# second left hand on screen. Each arms build tags its pieces before joining
# them (part_id 1 = the support arm), then splits the baked LOW mesh in two.

def tag_support(meshes, is_support):
    """Tags every face of each mesh object with part_id 1 (support arm) or 0 (firing arm)."""
    for ob in meshes:
        attr = ob.data.attributes.get("part_id") or ob.data.attributes.new("part_id", "INT", "FACE")
        attr.data.foreach_set("value", [1 if is_support(ob) else 0] * len(ob.data.polygons))


def split_support(low, name="support_arm", log=print):
    """Moves the support arm's faces (part_id 1) into their own object `name`; returns it."""
    import bmesh
    sup = low.copy()
    sup.data = low.data.copy()
    sup.name = sup.data.name = name
    for c in low.users_collection:
        c.objects.link(sup)
    for ob, keep in ((low, 0), (sup, 1)):
        bm = bmesh.new()
        bm.from_mesh(ob.data)
        layer = bm.faces.layers.int.get("part_id")
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if f[layer] != keep], context="FACES")
        bm.to_mesh(ob.data)
        bm.free()
        ob.data.attributes.remove(ob.data.attributes["part_id"])
        log(f"{ob.name}: {tri_count(ob)} tris")
    return sup


def export_gltf_many(obs, path):
    bpy.ops.object.select_all(action="DESELECT")
    for ob in obs:
        ob.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLTF_SEPARATE", export_texture_dir="textures",
                              use_selection=True, export_apply=True, export_tangents=True,
                              export_image_format="AUTO")


def write_vertex_tags(low, path):
    """Writes every LOW vertex (glTF axes: x, z, -y) with its part_id, for tools/split_support_arm.py
    to split an already-baked export without baking again."""
    import json
    me = low.data
    layer = me.attributes["part_id"].data
    tag = [0] * len(me.vertices)
    for poly in me.polygons:
        if layer[poly.index].value:
            for vi in poly.vertices:
                tag[vi] = 1
    mw = low.matrix_world
    out = []
    for v in me.vertices:
        p = mw @ v.co
        out.append([round(p.x, 6), round(p.z, 6), round(-p.y, 6), tag[v.index]])
    with open(path, "w") as f:
        json.dump(out, f)
    print(f"{low.name}: {len(out)} vertices tagged, {sum(t[3] for t in out)} in the support arm -> {path}")
