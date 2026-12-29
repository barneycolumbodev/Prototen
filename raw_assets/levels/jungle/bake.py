"""Daylight bake and glTF export for Red Teak (map 3).

The hotel and Chinatown bake night scenes lit by lamps; this one is lit by the
sun and the sky. Run after build.py:
    tools/blender.sh raw_assets/levels/jungle/bake.py --size 2048 --samples 16

1. Opens _build/jungle.blend.
2. Lightmap UVs (UV2) for the props and a separate top-down terrain map.
3. The bake scene: a physical sky (Blender's multiple-scattering sky, sun at
   the layout's azimuth and elevation, no disc) normalised so open ground
   gets SKY_IRRADIANCE from the sky, plus a sun lamp. Every surface carries
   its layer's mean albedo × tint (the terrain: its four ground layers by
   weight) so bounce light has the right colour: red laterite, green leaves.
   Foliage cards cut out with the atlas alpha, so the canopy throws dappled
   shade; water and the far vista take no part.
4. Cycles bakes DIFFUSE (direct + indirect, no colour) into the lightmap,
   stored as sqrt(light / LM_MAX) like the other maps.
5. Foliage (cards) is baked to its vertices instead, both faces, and the
   light goes in the Data channel (the foliage shader reads it).
6. Exports assets/levels/jungle/jungle.gltf and re-cuts it into mobile cells.
"""
import json
import math
import os
import sys
import time

import bpy
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", "..", ".."))
OUT_DIR = os.path.join(ROOT, "assets", "levels", "jungle")
BLEND = os.path.join(HERE, "_build", "jungle.blend")
MATS = os.path.join(ROOT, "assets", "env", "jungle", "materials.json")
ALBEDO = os.path.join(ROOT, "assets", "env", "jungle", "jungle_albedo.webp")
LM_MAX = 8.0
SUN_IRRADIANCE = 3.8     # W/m² on a surface facing the sun (Cycles units)
SKY_IRRADIANCE = 1.35    # on open, level ground from the sky alone
TERRAIN_LAYERS = ("laterite", "grass", "litter", "mud")
# Cell size (m) per mesh kind for split_cells: outdoors the map is big, so cells are bigger
# than Chinatown's 12 m (fewer draw calls); the vista is cut into a few big sectors.
CELLS = {"main": 30.0, "detail": 30.0, "terrain": 45.0, "foliage": 32.0, "grass": 30.0, "water": 120.0, "far": 900.0}
FOLIAGE_LIGHT_SCALE = 0.25  # Data.x = light × this (the shader divides it back)

args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []


def arg(name, default):
    return type(default)(args[args.index(name) + 1]) if name in args else default


SIZE = arg("--size", 4096)
SAMPLES = arg("--samples", 64)
NOBAKE = "--nobake" in args
T0 = time.time()


def log(*a):
    print("[bake %6.1fs]" % (time.time() - T0), *a, flush=True)


def kind(o):
    return o.name.rsplit("_", 1)[1]


def objs(*kinds):
    return [o for o in bpy.data.objects if o.type == "MESH" and o.name.startswith("jg_") and kind(o) in kinds]


def unwrap(obs):
    names = [o.name for o in obs]
    for o in obs:
        o.data.materials.clear()
        o.data.materials.append(bpy.data.materials.new("src:" + o.name))
    bpy.ops.object.select_all(action="DESELECT")
    for o in obs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]
    bpy.ops.object.join()
    big = bpy.context.view_layer.objects.active
    big.data.uv_layers.active = big.data.uv_layers["UV2"]
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(55), island_margin=0.0, area_weight=0.0, correct_aspect=True, scale_to_bounds=False)
    bpy.ops.uv.pack_islands(margin=3.0 / SIZE, rotate=True, scale=True, shape_method="CONCAVE")
    bpy.ops.mesh.separate(type="MATERIAL")
    bpy.ops.object.mode_set(mode="OBJECT")
    out = []
    for o in list(bpy.context.selected_objects):
        src = o.data.materials[0].name[4:]
        o.name = src
        o.data.name = src
        o.data.materials.clear()
        o.data.uv_layers.active = o.data.uv_layers["UVMap"]
        out.append(o)
    assert sorted(x.name for x in out) == sorted(names), "chunk names changed in the unwrap"
    return out


TERRAIN_LM = 2048
TERRAIN_BREAKS = ((-150.0, 0.0), (-60.0, 0.1), (60.0, 0.9), (150.0, 1.0))


def terrain_uv(v):
    """Piecewise-linear top-down mapping: the inner 120 m get 80 % of the texture."""
    xs = [b[0] for b in TERRAIN_BREAKS]
    us = [b[1] for b in TERRAIN_BREAKS]
    return np.interp(v, xs, us)


def terrain_uv2(obs):
    for o in obs:
        me = o.data
        n = len(me.loops)
        vi = np.zeros(n, np.int32)
        me.loops.foreach_get("vertex_index", vi)
        co = np.zeros(len(me.vertices) * 3, np.float32)
        me.vertices.foreach_get("co", co)
        co = co.reshape(-1, 3)[vi]
        uv = np.stack([terrain_uv(co[:, 0]), terrain_uv(co[:, 1])], 1).astype(np.float32)
        me.uv_layers["UV2"].data.foreach_set("uv", uv.ravel())


def bake_attributes(obs, meta):
    layers = sorted(meta["layers"].values(), key=lambda l: l["index"])
    mean = np.array([l["mean_linear"] for l in layers], np.float32)
    tmean = np.array([meta["layers"][n]["mean_linear"] for n in TERRAIN_LAYERS], np.float32)
    emissive = [meta["layers"][n]["index"] for n in ("lantern", "emissive") if n in meta["layers"]]
    for o in obs:
        me = o.data
        n = len(me.loops)
        col = np.zeros(n * 4, np.float32)
        me.color_attributes["Col"].data.foreach_get("color", col)
        col = col.reshape(-1, 4)
        dat = np.zeros(n * 2, np.float32)
        me.uv_layers["Data"].data.foreach_get("uv", dat)
        dat = dat.reshape(-1, 2)
        if kind(o) == "terrain":
            w = np.clip(col[:, :3], 0, 1)
            w4 = np.concatenate([w, np.clip(1 - w.sum(1, keepdims=True), 0, 1)], 1)
            base = np.clip(w4 @ tmean, 0, 0.9)
        else:
            idx = np.clip(np.rint(col[:, 3] * 255).astype(int), 0, len(mean) - 1)
            base = np.clip(mean[idx] * np.clip(col[:, :3] * 2.0, 0, 4), 0, 0.9)
        emit = base * dat[:, 0:1] * 3.0
        shell = np.isin(np.clip(np.rint(col[:, 3] * 255).astype(int), 0, 255), emissive).astype(np.float32)
        for name, arr in (("BakeCol", base), ("BakeEmit", emit), ("BakeShell", np.repeat(shell[:, None], 3, 1))):
            if name in me.color_attributes:
                me.color_attributes.remove(me.color_attributes[name])
            a = me.color_attributes.new(name, "FLOAT_COLOR", "CORNER")
            a.data.foreach_set("color", np.concatenate([arr, np.ones((n, 1), np.float32)], 1).ravel())
        me.color_attributes.active_color = me.color_attributes["Col"]


def foliage_alpha_images(meta):
    """The two foliage atlases' coverage as Blender images (for cut-out shadows)."""
    from PIL import Image
    S, cols = meta["size"], meta["cols"]
    im = Image.open(ALBEDO).convert("RGBA")
    out = {}
    for name in ("foliage_a", "foliage_b"):
        i = meta["layers"][name]["index"]
        y, x = (i // cols) * S, (i % cols) * S
        a = np.asarray(im.crop((x, y, x + S, y + S)), np.float32) / 255.0
        img = bpy.data.images.new(name, S, S, alpha=True)
        img.colorspace_settings.name = "Non-Color"
        img.pixels.foreach_set(np.ascontiguousarray(a[::-1]).ravel())
        out[name] = (img, i)
    return out


def bake_material(target_img, cutout=None, vertex_mode=False):
    """Diffuse = BakeCol, emission = BakeEmit; with `cutout`, foliage alpha makes holes. In
    vertex_mode the holes only let shadow rays through: a card's corners (where its vertices,
    the bake points, are) are transparent, and would bake black otherwise."""
    m = bpy.data.materials.new("bake_cut" if cutout else "bake")
    nt = m.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    a = nt.nodes.new("ShaderNodeAttribute")
    a.attribute_name = "BakeCol"
    e = nt.nodes.new("ShaderNodeAttribute")
    e.attribute_name = "BakeEmit"
    nt.links.new(a.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(e.outputs["Color"], bsdf.inputs["Emission Color"])
    bsdf.inputs["Emission Strength"].default_value = 1.0
    bsdf.inputs["Roughness"].default_value = 0.85
    bsdf.inputs["Specular IOR Level"].default_value = 0.15
    out = nt.nodes["Material Output"]
    if cutout:
        # which atlas: Col.alpha × 255 is the layer index
        col = nt.nodes.new("ShaderNodeAttribute")
        col.attribute_name = "Col"
        mul = nt.nodes.new("ShaderNodeMath")
        mul.operation = "MULTIPLY"
        mul.inputs[1].default_value = 255.0
        nt.links.new(col.outputs["Alpha"], mul.inputs[0])
        cmp = nt.nodes.new("ShaderNodeMath")
        cmp.operation = "COMPARE"
        cmp.inputs[1].default_value = float(cutout["foliage_b"][1])
        cmp.inputs[2].default_value = 0.5
        nt.links.new(mul.outputs[0], cmp.inputs[0])
        uv = nt.nodes.new("ShaderNodeUVMap")
        uv.uv_map = "UVMap"
        ta = nt.nodes.new("ShaderNodeTexImage")
        ta.image = cutout["foliage_a"][0]
        tb = nt.nodes.new("ShaderNodeTexImage")
        tb.image = cutout["foliage_b"][0]
        for t in (ta, tb):
            nt.links.new(uv.outputs["UV"], t.inputs["Vector"])
        mixa = nt.nodes.new("ShaderNodeMix")
        mixa.data_type = "FLOAT"
        nt.links.new(cmp.outputs[0], mixa.inputs["Factor"])
        nt.links.new(ta.outputs["Alpha"], mixa.inputs["A"])
        nt.links.new(tb.outputs["Alpha"], mixa.inputs["B"])
        thr = nt.nodes.new("ShaderNodeMath")
        thr.operation = "GREATER_THAN"
        thr.inputs[1].default_value = 0.5
        nt.links.new(mixa.outputs["Result"], thr.inputs[0])
        fac = thr
        if vertex_mode:
            lp = nt.nodes.new("ShaderNodeLightPath")
            inv = nt.nodes.new("ShaderNodeMath")
            inv.operation = "SUBTRACT"
            inv.inputs[0].default_value = 1.0
            nt.links.new(lp.outputs["Is Shadow Ray"], inv.inputs[1])
            fac = nt.nodes.new("ShaderNodeMath")
            fac.operation = "MAXIMUM"
            nt.links.new(thr.outputs[0], fac.inputs[0])
            nt.links.new(inv.outputs[0], fac.inputs[1])
        tr = nt.nodes.new("ShaderNodeBsdfTransparent")
        mix = nt.nodes.new("ShaderNodeMixShader")
        nt.links.new(fac.outputs[0], mix.inputs["Fac"])
        nt.links.new(tr.outputs["BSDF"], mix.inputs[1])
        nt.links.new(bsdf.outputs["BSDF"], mix.inputs[2])
        nt.links.new(mix.outputs["Shader"], out.inputs["Surface"])
        bsdf.inputs["Transmission Weight"].default_value = 0.25
    else:
        sh = nt.nodes.new("ShaderNodeAttribute")
        sh.attribute_name = "BakeShell"
        lp = nt.nodes.new("ShaderNodeLightPath")
        mul = nt.nodes.new("ShaderNodeMath")
        mul.operation = "MULTIPLY"
        nt.links.new(sh.outputs["Fac"], mul.inputs[0])
        nt.links.new(lp.outputs["Is Shadow Ray"], mul.inputs[1])
        tr = nt.nodes.new("ShaderNodeBsdfTransparent")
        mix = nt.nodes.new("ShaderNodeMixShader")
        nt.links.new(mul.outputs[0], mix.inputs["Fac"])
        nt.links.new(bsdf.outputs["BSDF"], mix.inputs[1])
        nt.links.new(tr.outputs["BSDF"], mix.inputs[2])
        nt.links.new(mix.outputs["Shader"], out.inputs["Surface"])
    if target_img is not None:
        t = nt.nodes.new("ShaderNodeTexImage")
        t.image = target_img
        nt.nodes.active = t
    return m


def make_sky(layout, strength):
    sun = layout["sun"]
    w = bpy.data.worlds.new("day")
    nt = w.node_tree
    bg = nt.nodes["Background"]
    sky = nt.nodes.new("ShaderNodeTexSky")
    sky.sky_type = "MULTIPLE_SCATTERING"
    sky.sun_disc = False
    sky.sun_elevation = math.radians(sun["el"])
    # Blender's sky rotation is the compass bearing: 0 puts the sun to the north (+Y), 90° east (+X).
    sky.sun_rotation = math.radians(sun["az"])
    sky.air_density = 1.2
    sky.aerosol_density = 3.0
    nt.links.new(sky.outputs["Color"], bg.inputs["Color"])
    bg.inputs["Strength"].default_value = strength
    bpy.context.scene.world = w
    return w, sky


def make_sun(layout):
    d = np.array(layout["sun"]["dir"])
    ld = bpy.data.lights.new("Sun", "SUN")
    ld.energy = SUN_IRRADIANCE
    ld.angle = math.radians(1.8)
    ld.color = (1.0, 0.91, 0.76)
    ob = bpy.data.objects.new("Sun", ld)
    from mathutils import Vector
    ob.rotation_euler = Vector((-d[0], -d[1], -d[2])).to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.collection.objects.link(ob)
    return ob


def calibrate_sky(layout):
    """Sky irradiance on a level, open plane at strength 1 (a tiny bake on its own)."""
    sc = bpy.context.scene
    hidden = [o for o in bpy.data.objects if not o.hide_render]
    for o in hidden:
        o.hide_render = True
    me = bpy.data.meshes.new("cal")
    me.from_pydata([(-1, -1, 0), (1, -1, 0), (1, 1, 0), (-1, 1, 0)], [], [[0, 1, 2, 3]])
    me.uv_layers.new(name="UV")
    ob = bpy.data.objects.new("cal", me)
    sc.collection.objects.link(ob)
    img = bpy.data.images.new("cal", 16, 16, float_buffer=True)
    m = bpy.data.materials.new("cal")
    bs = m.node_tree.nodes["Principled BSDF"]
    bs.inputs["Base Color"].default_value = (0.5, 0.5, 0.5, 1)
    t = m.node_tree.nodes.new("ShaderNodeTexImage")
    t.image = img
    m.node_tree.nodes.active = t
    me.materials.append(m)
    make_sky(layout, 1.0)
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = 256
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.bake(type="DIFFUSE", pass_filter={"DIRECT", "INDIRECT"}, margin=0, use_clear=True)
    px = np.array(img.pixels[:], np.float32).reshape(-1, 4)[:, :3]
    irr = float(px.mean())
    bpy.data.objects.remove(ob)
    for o in hidden:
        o.hide_render = False
    log("sky irradiance at strength 1: %.4f" % irr)
    return irr


def denoise(px, cover, sigma):
    from scipy import ndimage
    m = cover.astype(np.float32)
    w = ndimage.gaussian_filter(m, sigma)
    out = px.copy()
    for c in range(3):
        out[..., c] = np.where(m > 0, ndimage.gaussian_filter(px[..., c] * m, sigma) / np.maximum(w, 1e-4), 0)
    return out


def dilate(rgb, cover, n=8):
    from scipy import ndimage
    rgb = rgb.copy()
    m = cover.astype(np.float32)
    for _ in range(n):
        s = ndimage.uniform_filter(rgb * m[..., None], size=(3, 3, 1))
        w = ndimage.uniform_filter(m, size=3)
        grow = (m == 0) & (w > 0)
        rgb[grow] = s[grow] / w[grow][:, None]
        m = np.maximum(m, grow.astype(np.float32))
    return rgb


def flip_normals(obs):
    for o in obs:
        bpy.context.view_layer.objects.active = o
        o.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.flip_normals()
    bpy.ops.object.mode_set(mode="OBJECT")


def bake_foliage(fol, samples):
    """Light at each card corner, both faces: Data.x = light × FOLIAGE_LIGHT_SCALE."""
    res = {}
    for o in fol:
        me = o.data
        if "BakeLight" in me.color_attributes:
            me.color_attributes.remove(me.color_attributes["BakeLight"])
        me.color_attributes.new("BakeLight", "FLOAT_COLOR", "CORNER")
        me.color_attributes.active_color = me.color_attributes["BakeLight"]
    sc = bpy.context.scene
    sc.cycles.samples = samples
    passes = []
    for side in range(2):
        bpy.ops.object.select_all(action="DESELECT")
        for o in fol:
            o.select_set(True)
        bpy.context.view_layer.objects.active = fol[0]
        bpy.ops.object.bake(type="DIFFUSE", pass_filter={"DIRECT", "INDIRECT"}, target="VERTEX_COLORS", use_clear=True)
        got = {}
        for o in fol:
            n = len(o.data.loops)
            a = np.zeros(n * 4, np.float32)
            o.data.color_attributes["BakeLight"].data.foreach_get("color", a)
            got[o.name] = a.reshape(-1, 4)[:, :3].mean(1)
        passes.append(got)
        log("foliage side %d baked" % side)
        bpy.ops.object.select_all(action="DESELECT")
        flip_normals(fol)
    for o in fol:
        a, b = passes[0][o.name], passes[1][o.name]
        light = 0.65 * np.maximum(a, b) + 0.35 * np.minimum(a, b)
        me = o.data
        dat = np.zeros(len(me.loops) * 2, np.float32)
        me.uv_layers["Data"].data.foreach_get("uv", dat)
        dat = dat.reshape(-1, 2)
        dat[:, 0] = np.clip(light * FOLIAGE_LIGHT_SCALE, 0, 1)
        me.uv_layers["Data"].data.foreach_set("uv", dat.ravel())
        me.color_attributes.remove(me.color_attributes["BakeLight"])
        me.color_attributes.active_color = me.color_attributes["Col"]
        res[o.name] = float(light.mean())
    log("foliage light mean %.3f" % float(np.mean(list(res.values()))))


def export(path):
    bpy.ops.object.select_all(action="DESELECT")
    for o in bpy.data.objects:
        if o.type == "MESH" and o.name.startswith("jg_"):
            o.select_set(True)
            o.data.materials.clear()
            for name in ("BakeCol", "BakeEmit", "BakeShell"):
                if name in o.data.color_attributes:
                    o.data.color_attributes.remove(o.data.color_attributes[name])
            o.data.color_attributes.active_color = o.data.color_attributes["Col"]
            tri = o.modifiers.new("tri", "TRIANGULATE")
            tri.min_vertices = 4
    bpy.ops.export_scene.gltf(filepath=path, use_selection=True, export_format="GLTF_SEPARATE", export_materials="NONE",
                              export_tangents=True, export_vertex_color="ACTIVE", export_all_vertex_colors=False,
                              export_yup=True, export_apply=True, export_texcoords=True, export_normals=True)


def main():
    bpy.ops.wm.open_mainfile(filepath=BLEND)
    meta = json.load(open(MATS))
    layout = json.load(open(os.path.join(OUT_DIR, "layout.json")))
    lit = objs("main", "detail")
    ter = objs("terrain")
    log("lit objects:", len(lit), "faces:", sum(len(o.data.polygons) for o in lit), "terrain:", len(ter))
    lit = unwrap(lit)
    terrain_uv2(ter)
    log("unwrapped")
    if not NOBAKE:
        sys.path.insert(0, os.path.join(HERE, "..", "..", "_lib"))
        sys.path.insert(0, HERE)
        import ground_bake
        from PIL import Image
        sc = bpy.context.scene
        irr = calibrate_sky(layout)
        allm = objs("main", "detail", "terrain", "foliage", "grass", "water", "far")
        bake_attributes(allm, meta)
        img = bpy.data.images.new("lightmap", SIZE, SIZE, float_buffer=True, alpha=True)
        img.generated_color = (0, 0, 0, 0)
        timg = bpy.data.images.new("terrain_lm", TERRAIN_LM, TERRAIN_LM, float_buffer=True, alpha=True)
        timg.generated_color = (0, 0, 0, 0)
        mat = bake_material(img)
        tmat = bake_material(timg)
        fimgs = foliage_alpha_images(meta)
        cut = bake_material(None, fimgs)
        cutv = bake_material(None, fimgs, vertex_mode=True)
        for o in allm:
            o.data.materials.clear()
            k = kind(o)
            o.data.materials.append(cut if k in ("foliage", "grass") else (tmat if k == "terrain" else mat))
            if k in ("water", "far"):
                o.hide_render = True
        make_sky(layout, SKY_IRRADIANCE / max(irr, 1e-4))
        make_sun(layout)
        sc.render.engine = "CYCLES"
        sc.cycles.device = "CPU"
        sc.cycles.samples = SAMPLES
        sc.cycles.use_denoising = False
        sc.cycles.max_bounces = 4
        sc.cycles.diffuse_bounces = 2
        sc.cycles.glossy_bounces = 0
        sc.cycles.transmission_bounces = 1
        sc.cycles.transparent_max_bounces = 12
        sc.cycles.use_light_tree = True
        sc.render.bake.margin = 6
        bpy.ops.object.select_all(action="DESELECT")
        for o in lit + ter:
            o.select_set(True)
        bpy.context.view_layer.objects.active = lit[0]
        log("baking lightmap %d² at %d spp ..." % (SIZE, SAMPLES))
        bpy.ops.object.bake(type="DIFFUSE", pass_filter={"DIRECT", "INDIRECT"}, uv_layer="UV2", margin=6, use_clear=True)
        log("baked")
        for im, name, sz in ((img, "lightmap.png", SIZE), (timg, "terrain_lightmap.png", TERRAIN_LM)):
            raw = np.array(im.pixels[:], np.float32).reshape(sz, sz, 4)
            cover = raw[..., 3] > 0.5
            px = denoise(raw, cover, 1.1 * sz / 4096)
            rgb = dilate(px[..., :3], cover | (px[..., :3].sum(-1) > 0))
            enc = np.sqrt(np.clip(rgb / LM_MAX, 0, 1))
            pixels = (enc[::-1] * 255 + 0.5).astype(np.uint8)
            if im == timg:
                pixels = ground_bake.finish(pixels, lit, layout, TERRAIN_BREAKS)
            Image.fromarray(pixels).save(os.path.join(OUT_DIR, name), optimize=True)
            log("%s written, mean %.3f, p50 %.3f, p99 %.3f" % (name, float(rgb[cover].mean()), float(np.percentile(rgb[cover], 50)),
                                                              float(np.percentile(rgb[cover], 99))))
        fol = objs("foliage", "grass")
        for o in fol:
            o.data.materials.clear()
            o.data.materials.append(cutv)
        bake_foliage(fol, max(16, SAMPLES // 2))
    export(os.path.join(OUT_DIR, "jungle.gltf"))
    log("exported")
    sys.path.insert(0, os.path.join(HERE, "..", "chinatown"))
    import split_cells
    split_cells.split(os.path.join(OUT_DIR, "jungle.gltf"), cells=CELLS)
    sys.path.insert(0, HERE)
    import optimize_cells
    optimize_cells.optimize(os.path.join(OUT_DIR, "jungle.gltf"))
    log("split and optimized cells")


if __name__ == "__main__":
    main()
