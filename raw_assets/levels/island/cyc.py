"""Deep Water in Cycles: the triangles of _build/soup.pkl as Blender meshes, the sun, the sky, the lamps.
bake.py lights the map with it; run on its own it renders the map's capture cameras with the real textures:
    tools/blender.sh raw_assets/levels/island/cyc.py cam_house cam_pool ... [--spp 32] [--w 960]"""
import json
import math
import os
import pickle
import sys
import time

import bpy
import numpy as np
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import ikit  # noqa: E402,F401  (the pickled Soup)
import plan  # noqa: E402

ROOT = os.path.normpath(os.path.join(HERE, "..", "..", ".."))
ENV = os.path.join(ROOT, "assets", "env", "island")
OUT = os.path.join(ROOT, "assets", "levels", "island")
BUILD = os.path.join(HERE, "_build")
SUN_RGB = np.array([1.0, 0.895, 0.745]) * 4.7   # irradiance on a face square to it; the lightmap holds irradiance over pi
SKY_IRR = 1.45                                  # on open level ground, from the sky alone
SKY_SAT = 0.72                                  # of the sky's own blue
LAMP = 0.095                                    # a layout light's energy to light at 1 m
GROUND = ("sand", "lawn", "litter", "gravel")
T0 = time.time()


def log(*a):
    print("[%6.1f s]" % (time.time() - T0), *a, flush=True)


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    c = sc.cycles
    c.device = "CPU"
    c.use_denoising = False
    c.max_bounces, c.diffuse_bounces, c.glossy_bounces, c.transmission_bounces, c.transparent_max_bounces = 5, 4, 0, 1, 12
    c.use_light_tree = True
    c.caustics_reflective = c.caustics_refractive = False
    c.sample_clamp_indirect = 4.0
    return sc


def load():
    return pickle.load(open(os.path.join(BUILD, "soup.pkl"), "rb"))


def layout():
    return json.load(open(os.path.join(OUT, "layout.json")))


def meta():
    return json.load(open(os.path.join(ENV, "materials.json")))


# ====================================================================== meshes

def mesh(name, v, nrm=None, uvs=None, cols=None, mats=(), mi=None):
    """Triangles (n, 3, 3) as an object; corners at one place share a vertex. uvs, cols: per corner."""
    n = len(v)
    _, first, inv = np.unique(np.round(v.reshape(-1, 3) * 4000).astype(np.int64), axis=0, return_index=True, return_inverse=True)
    me = bpy.data.meshes.new(name)
    me.vertices.add(len(first))
    me.vertices.foreach_set("co", v.reshape(-1, 3)[first].astype(np.float32).ravel())
    me.loops.add(n * 3)
    me.loops.foreach_set("vertex_index", inv.reshape(-1).astype(np.int32))
    me.polygons.add(n)
    me.polygons.foreach_set("loop_start", np.arange(0, n * 3, 3, dtype=np.int32))
    if mi is not None:
        me.polygons.foreach_set("material_index", mi.astype(np.int32))
    me.polygons.foreach_set("use_smooth", np.ones(n, bool))
    for k, u in (uvs or {}).items():
        l = me.uv_layers.new(name=k)
        l.data.foreach_set("uv", u.reshape(-1, 2).astype(np.float32).ravel())
    for k, c in (cols or {}).items():
        a = me.color_attributes.new(k, "FLOAT_COLOR", "CORNER")
        c = c.reshape(-1, c.shape[-1])
        if c.shape[1] == 3:
            c = np.concatenate([c, np.ones((len(c), 1))], 1)
        a.data.foreach_set("color", c.astype(np.float32).ravel())
    for m in mats:
        me.materials.append(m)
    me.update(calc_edges=True)
    if nrm is not None:
        me.normals_split_custom_set(nrm.reshape(-1, 3).astype(np.float32))
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def flat_normals(s, ids):
    """Shading normals that never turn their back on the face (a turned one bakes black)."""
    f = np.repeat(s.fn[ids][:, None], 3, 1)
    n = s.nrm[ids]
    n = n / np.maximum(np.linalg.norm(n, axis=-1, keepdims=True), 1e-9)
    return np.where((n * f).sum(-1, keepdims=True) > 0.25, n, f)


# ====================================================================== materials

def nodes(name):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    return m, nt, nt.nodes["Principled BSDF"], nt.nodes["Material Output"], nt.nodes.new, nt.links.new


def layer_image(M, name, arr=None):
    from PIL import Image
    Image.MAX_IMAGE_PIXELS = None
    if not hasattr(layer_image, "sheet"):
        layer_image.sheet = np.asarray(Image.open(os.path.join(ENV, "island_albedo.webp")).convert("RGBA"))
    S, C = M["size"], M["cols"]
    i = M["layers"][name]["index"]
    y, x = (i // C) * S, (i % C) * S
    a = layer_image.sheet[y:y + S, x:x + S][::-1].astype(np.float32) / 255
    img = bpy.data.images.new(name, S, S, alpha=True)
    img.alpha_mode = "CHANNEL_PACKED"
    img.pixels.foreach_set(np.ascontiguousarray(a).ravel())
    return img


def plain(name, target=None, shell=False):
    """What a surface is to the bounce light: its mean colour (Base), what it gives off (Glow). shell: the
    globe round a lamp, which doesn't stop the lamp's light."""
    m, nt, b, o, N, L = nodes(name)
    a, e = N("ShaderNodeVertexColor"), N("ShaderNodeVertexColor")
    a.layer_name, e.layer_name = "Base", "Glow"
    L(a.outputs[0], b.inputs["Base Color"])
    L(e.outputs[0], b.inputs["Emission Color"])
    b.inputs["Emission Strength"].default_value = 1.0
    b.inputs["Roughness"].default_value = 1.0
    b.inputs["Specular IOR Level"].default_value = 0.0
    if shell:
        lp, tr, mx = N("ShaderNodeLightPath"), N("ShaderNodeBsdfTransparent"), N("ShaderNodeMixShader")
        L(lp.outputs["Is Shadow Ray"], mx.inputs[0])
        L(b.outputs[0], mx.inputs[1])
        L(tr.outputs[0], mx.inputs[2])
        L(mx.outputs[0], o.inputs[0])
    if target is not None:
        t = N("ShaderNodeTexImage")
        t.image = target
        nt.nodes.active = t
    return m


def leaf(name, img, vertex_mode=False):
    """A card cut out by its atlas. vertex_mode: whole for the bake's own corners (which lie in the clear
    part of the picture), cut out for every shadow and bounce."""
    m, nt, b, o, N, L = nodes(name)
    a = N("ShaderNodeVertexColor")
    a.layer_name = "Base"
    L(a.outputs[0], b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = 1.0
    b.inputs["Specular IOR Level"].default_value = 0.0
    tl, add = N("ShaderNodeBsdfTranslucent"), N("ShaderNodeMixShader")
    L(a.outputs[0], tl.inputs[0])
    add.inputs[0].default_value = 0.30
    L(b.outputs[0], add.inputs[1])
    L(tl.outputs[0], add.inputs[2])
    u, t, gt = N("ShaderNodeUVMap"), N("ShaderNodeTexImage"), N("ShaderNodeMath")
    u.uv_map, t.image = "UV", img
    L(u.outputs[0], t.inputs[0])
    gt.operation = "GREATER_THAN"
    gt.inputs[1].default_value = 0.45
    L(t.outputs["Alpha"], gt.inputs[0])
    fac = gt.outputs[0]
    if vertex_mode:
        lp, inv, mx = N("ShaderNodeLightPath"), N("ShaderNodeMath"), N("ShaderNodeMath")
        inv.operation = "GREATER_THAN"
        inv.inputs[1].default_value = 0.5
        s = N("ShaderNodeMath")
        s.operation = "ADD"
        L(lp.outputs["Is Shadow Ray"], s.inputs[0])
        L(lp.outputs["Is Diffuse Ray"], s.inputs[1])
        L(s.outputs[0], inv.inputs[0])
        q = N("ShaderNodeMath")
        q.operation = "SUBTRACT"
        q.inputs[0].default_value = 1.0
        L(inv.outputs[0], q.inputs[1])
        mx.operation = "MAXIMUM"
        L(gt.outputs[0], mx.inputs[0])
        L(q.outputs[0], mx.inputs[1])
        fac = mx.outputs[0]
    tr, ms = N("ShaderNodeBsdfTransparent"), N("ShaderNodeMixShader")
    L(fac, ms.inputs[0])
    L(tr.outputs[0], ms.inputs[1])
    L(add.outputs[0], ms.inputs[2])
    L(ms.outputs[0], o.inputs[0])
    return m


def albedos(s, M):
    """Mean colour and glow of every triangle, per corner."""
    by = sorted(M["layers"].items(), key=lambda q: q[1]["index"])
    names = [n for n, _ in by]
    mean = np.array([l["mean_linear"] for _, l in by], np.float32)
    base = mean[s.layer][:, None] * s.tint * 2
    g = np.array([M["layers"][n]["mean_linear"] for n in GROUND], np.float32)
    w = np.concatenate([s.tint, np.clip(1 - s.tint.sum(-1, keepdims=True), 0, 1)], -1)
    base = np.where(s.is_kind("terrain")[:, None, None], w @ g, base)
    glow = base * s.emit[:, None, None] * np.where(s.layer == names.index("atlas"), 0.55, 1.0)[:, None, None]
    return np.clip(base, 0, 0.86), glow, names


# ====================================================================== light

def probe(setup, n=(0, 0, 1.0), spp=512):
    """The light on a white card at the origin with only `setup`'s lights on: its irradiance over pi."""
    sc = bpy.context.scene
    hid = [o for o in bpy.data.objects if not o.hide_render]
    for o in hid:
        o.hide_render = True
    was = sc.world
    ob = mesh("card", np.array([[(-0.01, -0.01, 0), (0.01, -0.01, 0), (0.0, 0.01, 0)]]), uvs={"UV2": np.array([[(0, 0), (1, 0), (0.5, 1)]])})
    img = bpy.data.images.new("card", 8, 8, float_buffer=True)
    m, nt, b, o_, N, L = nodes("card")
    b.inputs["Base Color"].default_value = (0.5, 0.5, 0.5, 1)
    b.inputs["Specular IOR Level"].default_value = 0
    t = N("ShaderNodeTexImage")
    t.image = img
    nt.nodes.active = t
    ob.data.materials.append(m)
    made = setup()
    keep = sc.cycles.samples
    sc.cycles.samples = spp
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.bake(type="DIFFUSE", pass_filter={"DIRECT", "INDIRECT"}, margin=0, use_clear=True)
    px = np.array(img.pixels[:], np.float32).reshape(8, 8, 4)
    r = px[2, 4, :3].copy()
    sc.cycles.samples = keep
    for q in [ob] + [q for q in made if q]:
        bpy.data.objects.remove(q)
    sc.world = was
    for o in hid:
        o.hide_render = False
    return r


def sun_lamp(rgb, soft=0.9):
    e = float(max(rgb))
    ld = bpy.data.lights.new("sun", "SUN")
    ld.energy, ld.angle, ld.color = e, math.radians(soft), tuple(float(c) / e for c in rgb)
    ob = bpy.data.objects.new("sun", ld)
    ob.rotation_euler = Vector([-float(v) for v in plan.TO_SUN]).to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.collection.objects.link(ob)
    return ob


def sky_world(strength):
    w = bpy.data.worlds.new("day")
    w.use_nodes = True
    nt = w.node_tree
    bg = nt.nodes["Background"]
    sky, hs = nt.nodes.new("ShaderNodeTexSky"), nt.nodes.new("ShaderNodeHueSaturation")
    sky.sky_type = "MULTIPLE_SCATTERING"
    sky.sun_disc = False
    sky.sun_elevation, sky.sun_rotation = math.radians(plan.SUN_EL), math.radians(plan.SUN_AZ)
    sky.air_density, sky.aerosol_density = 1.1, 1.6
    hs.inputs["Saturation"].default_value = SKY_SAT
    nt.links.new(sky.outputs[0], hs.inputs["Color"])
    # below the horizon: the sea's own light, not the sky model's black
    geo, sep, gt, mix = nt.nodes.new("ShaderNodeTexCoord"), nt.nodes.new("ShaderNodeSeparateXYZ"), nt.nodes.new("ShaderNodeMath"), nt.nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    nt.links.new(geo.outputs["Generated"], sep.inputs[0])
    gt.operation = "GREATER_THAN"
    gt.inputs[1].default_value = 0.0
    nt.links.new(sep.outputs["Z"], gt.inputs[0])
    nt.links.new(gt.outputs[0], mix.inputs["Factor"])
    s = [q for q in mix.inputs if q.type == "RGBA"]
    k = 0.42 / math.pi / max(strength, 1e-6) if strength != 1.0 else 0.0
    s[0].default_value = (0.13 * k, 0.29 * k, 0.33 * k, 1)
    nt.links.new(hs.outputs[0], s[1])
    nt.links.new([q for q in mix.outputs if q.type == "RGBA"][0], bg.inputs["Color"])
    bg.inputs["Strength"].default_value = strength
    bpy.context.scene.world = w


def lamp(p, color, power, radius):
    ld = bpy.data.lights.new("lamp", "POINT")
    ld.energy, ld.shadow_soft_size, ld.color = power, radius, color
    ob = bpy.data.objects.new("lamp", ld)
    ob.location = p
    bpy.context.scene.collection.objects.link(ob)
    return ob


def daylight(lay):
    """Sun, sky and lamps, each scaled by what a white card reads under it."""
    dark = lambda: setattr(bpy.context.scene, "world", bpy.data.worlds.new("dark"))  # noqa: E731

    def only(f):
        def go():
            dark()
            w = bpy.context.scene.world
            w.use_nodes = True
            w.node_tree.nodes["Background"].inputs[1].default_value = 0.0
            return [f()]
        return go

    def just_sky():
        sky_world(1.0)
        return []
    c = float(plan.TO_SUN[2])
    s1 = probe(only(lambda: sun_lamp((1.0, 1.0, 1.0)))).mean() / c
    k1 = probe(just_sky).mean()
    l1 = probe(only(lambda: lamp((0, 0, 1.0), (1, 1, 1), 1.0, 0.05))).mean()
    log("a white card reads: sun of 1 %.4f, sky at 1 %.4f, lamp of 1 W at 1 m %.5f" % (s1, k1, l1))
    sun_lamp(SUN_RGB / math.pi / s1)
    sky_world(SKY_IRR / math.pi / k1)
    n = 0
    for m in lay["markers"]:
        if m["kind"] == "light":
            p = m["p"]
            lamp(p, m["color"], m["energy"] * LAMP / math.pi / l1, m.get("radius", 0.06))
            n += 1
    log("lamps", n)


# ====================================================================== pictures

def textured(M, lib, name, emit):
    if (name, emit) in lib:
        return lib[name, emit]
    m, nt, b, o, N, L = nodes(name)
    t, c, mu, sc = N("ShaderNodeTexImage"), N("ShaderNodeVertexColor"), N("ShaderNodeVectorMath"), N("ShaderNodeVectorMath")
    if ("img", name) not in lib:
        lib["img", name] = layer_image(M, name)
    t.image = lib["img", name]
    u = N("ShaderNodeUVMap")
    u.uv_map = "UV"
    L(u.outputs[0], t.inputs[0])
    c.layer_name = "Tint"
    mu.operation, sc.operation = "MULTIPLY", "SCALE"
    sc.inputs["Scale"].default_value = 2.0
    L(t.outputs[0], mu.inputs[0])
    L(c.outputs[0], mu.inputs[1])
    L(mu.outputs[0], sc.inputs[0])
    L(sc.outputs[0], b.inputs["Base Color"])
    g = M["layers"][name]["gloss"]
    b.inputs["Roughness"].default_value = 1 - 0.8 * g
    b.inputs["Specular IOR Level"].default_value = min(0.5, g)
    if name == "brass":
        b.inputs["Metallic"].default_value = 1.0
    if emit:
        L(sc.outputs[0], b.inputs["Emission Color"])
        b.inputs["Emission Strength"].default_value = emit
    if M["layers"][name].get("alpha"):
        tr, ms, gt = N("ShaderNodeBsdfTransparent"), N("ShaderNodeMixShader"), N("ShaderNodeMath")
        gt.operation = "GREATER_THAN"
        gt.inputs[1].default_value = 0.45
        L(t.outputs["Alpha"], gt.inputs[0])
        L(gt.outputs[0], ms.inputs[0])
        L(tr.outputs[0], ms.inputs[1])
        L(b.outputs[0], ms.inputs[2])
        L(ms.outputs[0], o.inputs[0])
    lib[name, emit] = m
    return m


def ground_material(M, lib):
    m, nt, b, o, N, L = nodes("ground")
    c, sp = N("ShaderNodeVertexColor"), N("ShaderNodeSeparateColor")
    c.layer_name = "Tint"
    L(c.outputs[0], sp.inputs[0])
    last = None
    for i, n in enumerate(("gravel", "sand", "lawn", "litter")):
        t, u, mp = N("ShaderNodeTexImage"), N("ShaderNodeUVMap"), N("ShaderNodeVectorMath")
        t.image, u.uv_map = layer_image(M, n), "UV"
        mp.operation = "SCALE"
        mp.inputs["Scale"].default_value = 1 / M["layers"][n]["tile_m"]
        L(u.outputs[0], mp.inputs[0])
        L(mp.outputs[0], t.inputs[0])
        if last is None:
            last = t.outputs[0]
            continue
        mx = N("ShaderNodeMix")
        mx.data_type = "RGBA"
        L(sp.outputs[i - 1], mx.inputs["Factor"])
        q = [k for k in mx.inputs if k.type == "RGBA"]
        L(last, q[0])
        L(t.outputs[0], q[1])
        last = [k for k in mx.outputs if k.type == "RGBA"][0]
    L(last, b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = 1.0
    return m


def picture(cams, spp, w):
    sc = reset()
    s, M, lay = load(), meta(), layout()
    lib = {}
    names = [n for n, _ in sorted(M["layers"].items(), key=lambda q: q[1]["index"])]
    ids = np.nonzero(s.is_kind("main", "detail", "fine", "foliage", "grass", "pool"))[0]
    em = np.round(s.emit[ids], 1)
    key = s.layer[ids] * 1000 + (em * 10).astype(int)
    ks, mi = np.unique(key, return_inverse=True)
    mats = [textured(M, lib, names[k // 1000], (k % 1000) / 10) for k in ks]
    uv = s.uv[ids].copy()
    uv[..., 1] = 1 - uv[..., 1]
    mesh("world", s.v[ids], flat_normals(s, ids), {"UV": uv}, {"Tint": s.tint[ids]}, mats, mi)
    ids = np.nonzero(s.is_kind("terrain"))[0]
    uv = s.v[ids][..., :2]
    mesh("ground", s.v[ids], flat_normals(s, ids), {"UV": uv}, {"Tint": s.tint[ids]}, [ground_material(M, lib)])
    ids = np.nonzero(s.is_kind("sea"))[0]
    m, nt, b, *_ = nodes("sea")
    b.inputs["Base Color"].default_value = (0.05, 0.36, 0.40, 1)
    b.inputs["Roughness"].default_value = 0.2
    mesh("sea", s.v[ids], None, mats=[m])
    log("scene", s.n)
    sc.cycles.samples = 64
    daylight(lay)
    sc.cycles.samples = spp
    sc.cycles.use_denoising = True
    sc.cycles.glossy_bounces = 2
    sc.view_settings.view_transform = "AgX"
    sc.view_settings.look = "AgX - Medium High Contrast"
    sc.view_settings.exposure = -0.6
    sc.render.resolution_x, sc.render.resolution_y = w, w * 9 // 16
    sc.render.image_settings.file_format = "JPEG"
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    sc.collection.objects.link(cam)
    sc.camera = cam
    cam.data.sensor_fit = "VERTICAL"
    cam.data.angle = math.radians(60)
    marks = {m["name"]: m for m in lay["markers"] if m["kind"] == "camera"}
    for n in cams:
        p, t = (Vector(marks[n]["p"]), Vector(marks[n]["target"])) if n in marks else [Vector([float(q) for q in e.split(",")]) for e in n.split(":")[1:]]
        cam.location = p
        cam.rotation_euler = (t - p).to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = os.path.join(BUILD, "cyc_%s.jpg" % n.split(":")[0])
        bpy.ops.render.render(write_still=True)
        log(n)


if __name__ == "__main__":
    a = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    opt = {"--spp": 24, "--w": 960}
    for k in opt:
        if k in a:
            i = a.index(k)
            opt[k] = int(a[i + 1])
            del a[i:i + 2]
    picture(a, opt["--spp"], opt["--w"])
