"""Look at models before they go on the island: a contact sheet of furniture.py's and others' models,
rendered in Cycles with their real textures.
  tools/blender.sh raw_assets/levels/island/preview.py out.png module "expr" "expr" ..."""
import importlib
import json
import math
import os
import sys

import bpy
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import bkit  # noqa: E402
from ikit import Kit  # noqa: E402

ENV = os.path.join(HERE, "..", "..", "..", "assets", "env", "island")


def materials(meta):
    from PIL import Image
    Image.MAX_IMAGE_PIXELS = None
    im = np.asarray(Image.open(os.path.join(ENV, "island_albedo.webp")).convert("RGBA"))
    S, C = meta["size"], meta["cols"]
    out = {}

    def get(name, emit=0.0):
        key = (name, emit)
        if key in out:
            return out[key]
        L = meta["layers"][name]
        y, x = (L["index"] // C) * S, (L["index"] % C) * S
        a = im[y:y + S, x:x + S][::-1].astype(np.float32) / 255
        img = bpy.data.images.new(name, S, S, alpha=True)
        img.pixels.foreach_set(a.ravel())
        img.alpha_mode = "CHANNEL_PACKED"
        m = bpy.data.materials.new(name)
        m.use_nodes = True
        nt = m.node_tree
        nt.nodes.clear()
        N = nt.nodes.new
        t = N("ShaderNodeTexImage")
        t.image = img
        c = N("ShaderNodeVertexColor")
        c.layer_name = "Col"
        mx = N("ShaderNodeVectorMath")
        mx.operation = "MULTIPLY"
        s2 = N("ShaderNodeVectorMath")
        s2.operation = "SCALE"
        s2.inputs["Scale"].default_value = 2.0
        b = N("ShaderNodeBsdfPrincipled")
        b.inputs["Roughness"].default_value = 1 - 0.75 * L["gloss"]
        b.inputs["Specular IOR Level"].default_value = 0.5 * min(1, L["gloss"] * 2)
        if name == "brass":
            b.inputs["Metallic"].default_value = 1
        o = N("ShaderNodeOutputMaterial")
        k = nt.links.new
        k(t.outputs["Color"], mx.inputs[0])
        k(c.outputs["Color"], mx.inputs[1])
        k(mx.outputs[0], s2.inputs[0])
        k(s2.outputs[0], b.inputs["Base Color"])
        if emit:
            k(s2.outputs[0], b.inputs["Emission Color"])
            b.inputs["Emission Strength"].default_value = emit
        last = b.outputs[0]
        if L.get("alpha"):
            tr, ms = N("ShaderNodeBsdfTransparent"), N("ShaderNodeMixShader")
            gt = N("ShaderNodeMath")
            gt.operation = "GREATER_THAN"
            gt.inputs[1].default_value = 0.4
            k(t.outputs["Alpha"], gt.inputs[0])
            k(gt.outputs[0], ms.inputs[0])
            k(tr.outputs[0], ms.inputs[1])
            k(b.outputs[0], ms.inputs[2])
            last = ms.outputs[0]
        k(last, o.inputs[0])
        out[key] = m
        return m
    return get


def to_mesh(parts, get):
    V, F, U, T, NN, M, mats, base = [], [], [], [], [], [], [], 0
    for p in parts:
        m = get(p["mat"], round(float(p["emit"]), 2))
        if m not in mats:
            mats.append(m)
        V.append(p["V"])
        F += [[q + base for q in f] for f in p["F"]]
        U += [u for f in p["U"] for u in f]
        T += [np.append(p["tint"] * p["occ"][q], 1) for f in p["F"] for q in f]
        NN += [p["N"][q] for f in p["F"] for q in f]
        M += [mats.index(m)] * len(p["F"])
        base += len(p["V"])
    me = bpy.data.meshes.new("m")
    me.from_pydata([tuple(map(float, v)) for v in np.concatenate(V)], [], F)
    uv = me.uv_layers.new(name="UV")
    uv.data.foreach_set("uv", np.asarray(U, np.float32).ravel())
    c = me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
    c.data.foreach_set("color", np.asarray(T, np.float32).ravel())
    for m in mats:
        me.materials.append(m)
    me.polygons.foreach_set("material_index", np.asarray(M, np.int32))
    me.polygons.foreach_set("use_smooth", np.ones(len(F), bool))
    me.normals_split_custom_set([tuple(n) for n in NN])
    ob = bpy.data.objects.new("m", me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def main():
    args = sys.argv[sys.argv.index("--") + 1:]
    out, mod, exprs = args[0], args[1], args[2:]
    bkit.new_scene()
    meta = json.load(open(os.path.join(ENV, "materials.json")))
    k = Kit(os.path.join(ENV, "materials.json"), (-200, -200, 200, 200))
    ns = {}
    for q in mod.split(","):
        ns.update(vars(importlib.import_module(q)))
    get = materials(meta)
    x = row = 0.0
    n = len(exprs)
    cols = int(os.environ.get("COLS", math.ceil(math.sqrt(n * 1.7))))
    boxes = []
    for e in exprs:
        m = eval(e, dict(ns, k=k))
        V = np.concatenate([p["V"][np.unique(np.concatenate([f for f in p["F"]]))] for p in m.parts if p["F"]])
        boxes.append((m, V.min(0), V.max(0)))
        print("%-60s %6d tris  %s .. %s" % (e, m.tris(), np.round(V.min(0), 2), np.round(V.max(0), 2)), flush=True)
    cw = max(float((b - a)[:2].max()) for _, a, b in boxes) * 1.18 + 0.1
    for i, (m, a, b) in enumerate(boxes):
        ob = to_mesh(m.parts, get)
        c = (a + b) / 2
        s = min(3.0, (cw * 0.86) / max((b - a).max(), 0.05))
        ob.scale = (s, s, s)
        ob.location = ((i % cols) * cw - c[0] * s, -(i // cols) * cw * 1.45 - c[1] * s, -a[2] * s)
    rows = math.ceil(n / cols)
    sc = bpy.context.scene
    me = bpy.data.meshes.new("g")
    g = cw * (max(cols, rows) + 2)
    me.from_pydata([(-g, -g, 0), (g * 2, -g, 0), (g * 2, g * 2, 0), (-g, g * 2, 0)], [], [[0, 1, 2, 3]])
    o = bpy.data.objects.new("g", me)
    mt = bpy.data.materials.new("g")
    mt.use_nodes = True
    mt.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.36, 0.34, 0.31, 1)
    me.materials.append(mt)
    sc.collection.objects.link(o)
    l = bpy.data.lights.new("s", "SUN")
    l.energy, l.angle, l.color = 3.6, 0.02, (1, 0.92, 0.8)
    s = bpy.data.objects.new("s", l)
    s.rotation_euler = (math.radians(48), 0, math.radians(35))
    sc.collection.objects.link(s)
    w = bpy.data.worlds.new("w")
    sc.world = w
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.5, 0.66, 0.9, 1)
    w.node_tree.nodes["Background"].inputs[1].default_value = 0.9
    cam = bpy.data.objects.new("c", bpy.data.cameras.new("c"))
    sc.collection.objects.link(cam)
    sc.camera = cam
    cam.data.type = "ORTHO"
    W, H = cols * cw, (rows - 1) * cw * 1.45 + cw
    tilt = math.radians(float(os.environ.get("TILT", 58)))
    cx, cy = (cols - 1) * cw / 2, -(rows - 1) * cw * 1.45 / 2
    hh = H * math.cos(tilt) + cw * 0.95
    yaw = math.radians(float(os.environ.get("YAW", 0)))
    cam.data.ortho_scale = max(W, hh * 1.0)
    d = np.array([-math.sin(tilt) * math.sin(-yaw), -math.sin(tilt) * math.cos(yaw), math.cos(tilt)]) * 60
    cam.location = (cx + d[0], cy + d[1], d[2] + cw * 0.36)
    cam.rotation_euler = (tilt, 0, yaw)
    sc.render.engine = "CYCLES"
    sc.cycles.samples = int(os.environ.get("SPP", 24))
    sc.cycles.use_denoising = True
    sc.view_settings.view_transform = "AgX"
    sc.view_settings.exposure = 0.3
    R = 1800
    sc.render.resolution_x = R
    sc.render.resolution_y = int(R * hh / W)
    cam.data.sensor_fit = "HORIZONTAL"
    cam.data.ortho_scale = W
    sc.render.filepath = os.path.abspath(out)
    sc.render.image_settings.file_format = "JPEG" if out.endswith("jpg") else "PNG"
    bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    main()
