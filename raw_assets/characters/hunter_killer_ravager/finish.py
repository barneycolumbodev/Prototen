"""Surfaces and inspection lighting for the HK Mk 50.

Four families: bare and blackened castings (as on the HK-09), ablative heat
tile, muscle wire, and glass. All of them read the attributes forge.py leaves
on the mesh, so a posed or joined body keeps its finish.
"""

from math import pi

import bpy
from mathutils import Vector as V

from markings import FIELDS, mask

PALETTE = {
    # sRGB, metalness, roughness
    "ablator": ("2b2d30", 0.12, 0.60),
    "silver": ("6c6f71", 0.18, 0.55),
    "slate": ("3b4044", 0.82, 0.38),
    "steel": ("868d94", 0.92, 0.33),
    "hoof": ("9a9c9b", 0.95, 0.30),
    "nickel": ("b5b8b6", 0.92, 0.27),
    "chrome": ("ccd2d0", 1.0, 0.17),
    "tooth": ("d2d2cb", 1.0, 0.19),
    "joint": ("212428", 0.70, 0.38),
    "rubber": ("17181a", 0.05, 0.60),
    "void": ("060607", 0.2, 0.66),
    "brass": ("b08147", 0.85, 0.32),
    "copper": ("96502b", 0.85, 0.34),
    "vermilion": ("7a2a13", 0.2, 0.42),
    "fibre": ("101113", 0.6, 0.35),
    "wear": ("4b4f52", 0.84, 0.38),
    "polish": ("a6aba9", 0.94, 0.27),
    "red": ("b31002", 0.45, 0.22),
    "amber": ("ffa32e", 0.3, 0.28),
    "ember": ("ff2707", 0.33, 0.22),
    "glass": ("3a0503", 0.25, 0.07),
    "lens": ("a41604", 0.42, 0.14),
    "core": ("ffbb72", 0.1, 0.17),
    "vent": ("ff5a14", 0.1, 0.5),
}
LIGHT = {"red": 2.4, "amber": 2.4, "ember": 7, "core": 24, "lens": 2.2, "glass": 0.7, "vent": 1.6}
BRIGHT = ("nickel", "chrome", "steel", "brass", "copper", "hoof", "tooth")
PLAIN = ("void", "joint", "rubber", "fibre", *LIGHT)
_made = {}


def rgb(code):
    return tuple((c / 255) ** 2.2 for c in bytes.fromhex(code)) + (1,)


def material(key):
    if key in _made:
        return _made[key]
    mat = _made[key] = bpy.data.materials.new(key)
    mat.use_nodes = True
    look = FIELDS[key][0] if key in FIELDS else key
    color, metal, rough = PALETTE[look]
    bs = mat.node_tree.nodes.get("Principled BSDF")
    mat.diffuse_color = rgb(color)
    mat.metallic = metal
    mat.roughness = rough
    for k, v in [("Base Color", rgb(color)), ("Metallic", metal), ("Roughness", rough)]:
        bs.inputs[k].default_value = v
    if key in LIGHT:
        bs.inputs["Emission Color"].default_value = rgb(color)
        bs.inputs["Emission Strength"].default_value = LIGHT[key]
    elif look == "fibre":
        wire(mat, bs)
    elif look in ("ablator", "silver"):
        tile(key, mat, color, rough, bs, look == "silver")
    else:
        casting(key, mat, color, rough, bs)
    return mat


def worn(key):
    if key in PLAIN or key in FIELDS or key in ("ablator", "silver"):
        return None
    return material("polish" if key in BRIGHT else "wear")


material.worn = worn


class Graph:
    def __init__(self, mat):
        self.nt = mat.node_tree
        self.stack = {}

    def node(self, name, x):
        n = self.nt.nodes.new("ShaderNode" + name)
        n.location = (x * 213, self.stack.get(x, 320))
        self.stack[x] = n.location.y - 260
        return n

    def put(self, socket, value):
        if isinstance(value, bpy.types.NodeSocket):
            self.nt.links.new(value, socket)
        else:
            socket.default_value = value

    def op(self, op, x, a, b=0.0):
        n = self.node("Math", x)
        n.operation = op
        self.put(n.inputs[0], a)
        self.put(n.inputs[1], b)
        return n.outputs[0]

    def mix(self, x, fac, a, b, mode="MIX"):
        n = self.node("MixRGB", x)
        n.blend_type = mode
        for i, v in enumerate([fac, a, b]):
            self.put(n.inputs[i], v)
        return n.outputs[0]

    def ramp(self, x, v, a, b, c=0.0, d=1.0):
        n = self.node("MapRange", x)
        for i, q in enumerate([v, a, b, c, d]):
            self.put(n.inputs[i], q)
        return n.outputs[0]

    def attr(self, name, x=-16):
        n = self.node("Attribute", x)
        n.attribute_name = name
        return n

    def split(self, vector, x=-15):
        n = self.node("SeparateXYZ", x)
        self.put(n.inputs[0], vector)
        return n.outputs

    def noise(self, p, freq, detail=4, rough=0.67):
        n = self.node("TexNoise", -13)
        self.put(n.inputs["Vector"], p)
        n.inputs["Scale"].default_value = freq
        n.inputs["Roughness"].default_value = rough
        n.inputs["Detail"].default_value = detail
        return n.outputs[0]

    def bump(self, height, strength, distance, bs, under=None):
        n = self.node("Bump", -3)
        n.inputs["Strength"].default_value = strength
        n.inputs["Distance"].default_value = distance
        self.put(n.inputs["Height"], height)
        if under:
            self.put(n.inputs["Normal"], under)
        self.put(bs.inputs["Normal"], n.outputs[0])
        return n.outputs[0]


def casting(key, mat, color, rough, bs):
    """The HK-09's metal: patina, pits, interrupted scratches, chipped paint."""
    g = Graph(mat)
    p = g.attr("Rest").outputs["Vector"]
    patina, sand = g.noise(p, 7), g.noise(p, 141, 3)
    pits, grain = g.noise(p, 570, 2), g.noise(p, 1620, 1.5)
    plain = key in ("rubber", "void")
    edge = key in ("wear", "polish")
    streak = g.node("TexVoronoi", -12)
    streak.feature = "DISTANCE_TO_EDGE"
    g.put(streak.inputs[0], p)
    streak.inputs["Scale"].default_value = 21
    line = g.ramp(-11, streak.outputs["Distance"], 0.0004, 0.007, 1, 0)
    score = g.op("MULTIPLY", -10, line, g.ramp(-11, sand, 0.53, 0.66))
    dirt = g.op("ADD", -11, g.op("MULTIPLY", -12, patina, 0.56), g.op("MULTIPLY", -12, sand, 0.44))
    flecks = g.op("ADD", -10, g.op("MULTIPLY", -11, dirt, 0.55), g.op("MULTIPLY", -11, pits, 0.45))
    chips = g.ramp(-9, flecks, 0.502 if edge else 0.623, 0.606 if edge else 0.672)
    wear = g.op("MAXIMUM", -8, score, chips)
    grime = g.ramp(-6, dirt, 0.30, 0.68, 0.38, 1.46)
    albedo = g.mix(-5, 1, rgb(color), grime, "MULTIPLY")
    albedo = g.mix(-4, 1, albedo, g.ramp(-5, pits, 0.29, 0.72, 0.61, 1.39), "MULTIPLY")
    if not plain:
        albedo = g.mix(-3, wear, albedo, rgb("aba99e" if edge else "8e8d85"))
    g.put(bs.inputs["Base Color"], albedo)
    rough0 = g.ramp(-7, dirt, 0.31, 0.69, rough + 0.17, rough - 0.12)
    g.put(bs.inputs["Roughness"], g.op("ADD", -5, rough0, g.ramp(-6, pits, 0.26, 0.74, -0.095, 0.095)))
    height = g.op("SUBTRACT", -6, grain, g.op("MULTIPLY", -7, wear, 1.8))
    g.bump(height, 0.30, 0.0004, bs)


def tile(key, mat, color, rough, bs, pale):
    """Heat tile: no two fired alike, chalky where it has burnt back, with the
    odd round crater where something hit it and didn't get through."""
    g = Graph(mat)
    p = g.attr("Rest").outputs["Vector"]
    tone = g.split(g.attr("Tone").outputs["Vector"])
    cloud, sand = g.noise(p, 9, 5), g.noise(p, 120, 4)
    pits, weave = g.noise(p, 520, 3), g.noise(p, 1500, 1)
    # Tile to tile
    value = g.ramp(-9, tone[0], 0, 1, 0.68 if pale else 0.62, 1.22 if pale else 1.5)
    albedo = g.mix(-8, 1, rgb(color), value, "MULTIPLY")
    warm = g.op("GREATER_THAN", -9, g.op("FRACT", -10, g.op("MULTIPLY", -11, tone[0], 7.3)), 0.70)
    albedo = g.mix(-7, g.op("MULTIPLY", -8, warm, 0.34), albedo, rgb("6d6258" if pale else "392f29"))
    if key in FIELDS:
        _, cx, cy, w = FIELDS[key]
        plan = g.split(g.attr("Plan").outputs["Vector"])
        uv = g.node("CombineXYZ", -12)
        for i, ctr in enumerate((cx, cy)):
            g.put(uv.inputs[i], g.op("ADD", -13, g.op("MULTIPLY", -14, plan[i], 1 / w), 0.5 - ctr / w))
        tex = g.node("TexImage", -11)
        tex.image = mask(key)
        tex.extension = "CLIP"
        g.put(tex.inputs[0], uv.outputs[0])
        sep = g.node("SeparateColor", -10)
        g.put(sep.inputs[0], tex.outputs[0])
        flaked = g.ramp(-9, g.op("ADD", -10, g.op("MULTIPLY", -11, sand, 0.6), g.op("MULTIPLY", -11, pits, 0.4)), 0.47, 0.56, 1, 0)
        for i, c in enumerate(["862c17", "c9c4b2", "101317"]):
            albedo = g.mix(-6 + i * 0.1, g.op("MULTIPLY", -7, sep.outputs[i], flaked), albedo, rgb(c))
    # Soot in the clouds, ash on broken edges
    albedo = g.mix(-5, 1, albedo, g.ramp(-6, cloud, 0.28, 0.72, 0.50, 1.40), "MULTIPLY")
    albedo = g.mix(-4.9, 1, albedo, g.ramp(-6, pits, 0.27, 0.74, 0.76, 1.24), "MULTIPLY")
    ash = g.op("MULTIPLY", -6, tone[1], g.ramp(-7, g.op("ADD", -8, g.op("MULTIPLY", -9, cloud, 0.5), g.op("MULTIPLY", -9, sand, 0.5)), 0.44, 0.62))
    albedo = g.mix(-4, g.op("MULTIPLY", -5, ash, 0.85), albedo, rgb("a3a19a" if pale else "77756f"))
    # Craters
    cell = g.node("TexVoronoi", -12)
    g.put(cell.inputs[0], p)
    cell.inputs["Scale"].default_value = 10.5
    lot = g.node("SeparateColor", -11)
    g.put(lot.inputs[0], cell.outputs["Color"])
    size = g.ramp(-10, lot.outputs[0], 0.62, 1.0, 0.0, 0.085)
    ragged = g.op("ADD", -10, cell.outputs["Distance"], g.op("MULTIPLY", -11, g.op("SUBTRACT", -12, sand, 0.5), 0.05))
    hole = g.op("MULTIPLY", -8, g.ramp(-9, g.op("SUBTRACT", -9.5, size, ragged), 0.0, 0.03), g.op("GREATER_THAN", -9, size, 0.012))
    albedo = g.mix(-3, g.op("MULTIPLY", -4, hole, 0.62), albedo, rgb("8f8b84" if pale else "6b6862"))
    g.put(bs.inputs["Base Color"], albedo)
    r = g.op("ADD", -6, g.ramp(-7, cloud, 0.3, 0.7, rough + 0.12, rough - 0.12), g.ramp(-7, pits, 0.26, 0.74, -0.08, 0.10))
    g.put(bs.inputs["Roughness"], r)
    height = g.op("ADD", -6, g.op("MULTIPLY", -7, weave, 0.5), g.op("MULTIPLY", -7, sand, 1.2))
    height = g.op("SUBTRACT", -5, height, g.op("MULTIPLY", -6, hole, 6.0))
    g.bump(height, 0.36, 0.0005, bs)


def wire(mat, bs):
    """Laid wire: black polymer-coated strand with bare grey steel run in."""
    g = Graph(mat)
    p = g.attr("Rest").outputs["Vector"]
    tone = g.split(g.attr("Tone").outputs["Vector"])[0]
    plan = g.split(g.attr("Plan").outputs["Vector"])
    steel = g.ramp(-9, tone, 0.52, 0.62)
    cloud, sand = g.noise(p, 16, 4), g.noise(p, 300, 3)
    dark = g.mix(-8, g.ramp(-9, tone, 0, 0.42), rgb("0b0c0e"), rgb("2a2c30"))
    bright = g.mix(-8, g.ramp(-9, tone, 0.7, 1.0), rgb("6c7277"), rgb("a4aaad"))
    albedo = g.mix(-7, steel, dark, bright)
    albedo = g.mix(-6, 1, albedo, g.ramp(-7, cloud, 0.3, 0.7, 0.55, 1.35), "MULTIPLY")
    # The lay: fine threads crossing the wire at a slant
    phase = g.op("ADD", -9, g.op("MULTIPLY", -10, plan[0], 0.06), g.op("MULTIPLY", -10, plan[1], 0.115))
    lay = g.op("PINGPONG", -8, phase, 0.5)
    albedo = g.mix(-5, 1, albedo, g.ramp(-6, lay, 0.0, 0.32, 0.38, 1.12), "MULTIPLY")
    g.put(bs.inputs["Base Color"], albedo)
    g.put(bs.inputs["Metallic"], g.ramp(-6, steel, 0, 1, 0.45, 1.0))
    r = g.op("ADD", -6, g.ramp(-7, steel, 0, 1, 0.36, 0.30), g.ramp(-7, sand, 0.3, 0.7, 0.09, -0.07))
    g.put(bs.inputs["Roughness"], r)
    g.bump(g.ramp(-6, lay, 0.0, 0.4), 0.5, 0.0009, bs)


def studio(sc, mood="shop"):
    sc.view_settings.view_transform = "AgX"
    sc.view_settings.look = "AgX - Medium High Contrast"
    sc.world.use_nodes = True
    bg = sc.world.node_tree.nodes["Background"]
    bg.inputs[0].default_value = (0.23, 0.28, 0.34, 1)
    bg.inputs[1].default_value = 0.52 if mood == "shop" else 0.16
    col = bpy.data.collections.new("Studio  |  excluded from export")
    sc.collection.children.link(col)

    def link(name, data):
        obj = bpy.data.objects.new(name, data)
        col.objects.link(obj)
        return obj

    def light(name, pos, target, watts, color, w, h):
        data = bpy.data.lights.new(name, "AREA")
        data.energy = watts
        data.shape = "RECTANGLE"
        data.size, data.size_y = w, h
        data.color = color
        ob = link(name, data)
        ob.location = pos
        ob.rotation_euler = (V(target) - V(pos)).to_track_quat("-Z", "Y").to_euler()

    if mood == "shop":
        light("Key", (-2.4, -2.9, 3.9), (0, 0, 1.3), 250, (1, 0.86, 0.70), 1.6, 1.9)
        light("Sky", (2.7, 0.95, 3.0), (0, 0, 1.3), 520, (0.57, 0.77, 1), 0.84, 3.25)
        light("Return", (1.9, -3.3, 1.2), (0, 0, 1.3), 80, (0.82, 0.89, 1), 1.4, 2.7)
        light("Rim", (-2.2, 2.3, 2.5), (0, 0, 1.4), 320, (1, 0.69, 0.39), 0.5, 2.61)
        light("Top", (0, 0.7, 4.1), (0, 0, 1.4), 170, (1, 0.94, 0.85), 1.82, 0.72)
    else:
        light("Key", (-2.9, -2.0, 3.4), (0, 0, 1.3), 170, (1, 0.80, 0.60), 0.9, 1.6)
        light("Sky", (2.8, 1.5, 2.6), (0, 0, 1.3), 620, (0.50, 0.72, 1), 0.6, 3.0)
        light("Rim", (-2.4, 2.5, 2.3), (0, 0, 1.4), 420, (1, 0.62, 0.32), 0.4, 2.6)
        light("Low", (1.4, -3.4, 0.4), (0, 0, 1.2), 16, (0.7, 0.8, 1), 1.6, 0.6)
    eye = link("Inspection", bpy.data.cameras.new("Inspection"))
    sc.camera = eye
    sweep(sc, link, 1.0 if mood == "shop" else 0.22)
    glow(sc)


VIEWS = {
    "stance": ((2.5, -6.0, 1.00), (0.05, -0.12, 0.88), 2.35, 1.10),
    "banner": ((1.60, -6.40, 1.00), (-0.85, -0.50, 0.94), 2.42, 1.90),
    "snarl": ((1.05, -4.1, 1.30), (0.06, -0.92, 1.50), 0.78, 1.25),
    "knuckles": ((2.2, -2.9, 0.62), (0.56, -0.70, 0.36), 0.86, 1.2),
    "spine": ((2.6, 3.8, 2.9), (0.05, 0.0, 1.10), 1.9, 1.2),
    "charge": ((1.5, -6.2, 0.62), (0.0, -0.30, 0.92), 2.10, 1.0),
    "flank": ((12, -0.6, 1.2), (0, 0.10, 1.02), 2.50, 1.60),
    "punch": ((3.6, -5.6, 0.7), (0.05, -0.25, 1.32), 2.75, 1.25),
    "held": ((-3.4, -5.2, 0.8), (0.05, -0.40, 1.28), 2.75, 1.0),
    "lineup": ((1.2, -13, 1.35), (0.0, 0, 1.32), 3.05, 2.15),
    "roar": ((1.7, -6.0, 0.65), (0, 0, 1.16), 2.75, 1.2),
    # position, target, vertical span, aspect ratio
    "hero": ((2.7, -5.8, 1.05), (0, 0.02, 1.24), 2.75, 0.80),
    "front": ((0, -12, 1.28), (0, 0, 1.24), 2.72, 0.80),
    "side": ((12, -0.4, 1.35), (0, 0.45, 1.24), 2.72, 1.05),
    "rear": ((-4.4, 8, 2.5), (0, 0.15, 1.24), 2.80, 0.86),
    "back": ((0, 12, 1.6), (0, 0, 1.24), 2.75, 0.80),
    "wires": ((0.62, -2.6, 1.42), (0.13, -1.02, 1.50), 0.34, 1.25),
    "face": ((0.95, -3.0, 2.22), (0.0, -0.30, 2.24), 0.62, 1.05),
    "mug": ((0.0, -3.4, 2.24), (0.0, -0.30, 2.24), 0.58, 1.0),
    "profile": ((3.2, -0.65, 2.26), (0.0, -0.22, 2.25), 0.66, 1.1),
    "torso": ((1.5, -4.2, 1.85), (0, 0, 1.75), 1.35, 1.1),
    "arm": ((3.4, -2.8, 1.5), (0.52, 0, 1.30), 1.60, 0.7),
    "hand": ((2.5, -2.3, 0.85), (0.64, -0.08, 0.54), 0.56, 0.9),
    "palm": ((1.2, 2.6, 0.85), (0.64, -0.08, 0.54), 0.56, 0.9),
    "foot": ((1.6, -2.4, 0.75), (0.27, -0.03, 0.16), 0.62, 1.1),
    "leg": ((2.4, -3.8, 1.0), (0.2, 0, 0.56), 1.25, 0.8),
    "tail": ((3.2, 1.6, 1.4), (0, 1.1, 0.80), 1.6, 1.2),
}


def aim(sc, pos, target, span, ratio, size, samples):
    eye = sc.camera
    eye.location = pos
    direction = V(target) - V(pos)
    eye.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    eye.data.sensor_fit = "VERTICAL"
    eye.data.lens = eye.data.sensor_height * direction.length / span
    sc.render.resolution_x = round(size * ratio)
    sc.render.resolution_y = size
    sc.render.resolution_percentage = 100
    sc.render.image_settings.file_format = "PNG"
    sc.cycles.samples = samples
    sc.cycles.use_adaptive_sampling = True
    sc.cycles.adaptive_threshold = 0.04
    sc.cycles.adaptive_min_samples = 5
    sc.cycles.use_denoising = True
    sc.cycles.max_bounces = 4
    sc.cycles.sample_clamp_indirect = 4


def camera(sc, view, size, samples):
    aim(sc, *VIEWS[view], size, samples)


def sweep(sc, link, strength):
    # The HK-09's studio cove
    from math import cos, sin

    mesh = bpy.data.meshes.new("Cove")
    arc = [(1, 0), (4, 0)]
    arc += [(4 + 1.55 * sin(i * pi / 36), 1.55 * (1 - cos(i * pi / 36))) for i in range(1, 19)] + [(5.55, 11)]
    n = 96
    verts = [(r * cos(i * pi * 2 / n), r * sin(i * pi * 2 / n), z - 0.0001) for r, z in arc for i in range(n)]
    faces = [tuple(range(n))] + [
        tuple(reversed((k * n + i, k * n + (i + 1) % n, (k + 1) * n + (i + 1) % n, (k + 1) * n + i)))
        for k in range(len(arc) - 1)
        for i in range(n)
    ]
    mesh.from_pydata(verts, [], faces)
    for f in mesh.polygons:
        f.use_smooth = True
    ob = link("Sweep", mesh)
    ob.visible_shadow = ob.visible_diffuse = ob.visible_glossy = False
    mat = bpy.data.materials.new("Cove / graduated")
    mat.use_nodes = True
    g = Graph(mat)
    bs = mat.node_tree.nodes["Principled BSDF"]
    bs.inputs["Base Color"].default_value = (0.018, 0.022, 0.028, 1)
    bs.inputs["Roughness"].default_value = 0.67
    geo = g.node("NewGeometry", -8)
    up = g.split(geo.outputs["Position"], -7)
    ramp = g.node("ValToRGB", -5)
    g.put(ramp.inputs[0], g.ramp(-6, up[2], 0, 5))
    ramp.color_ramp.interpolation = "B_SPLINE"
    stops = [(0, (0.003, 0.004, 0.006, 1)), (1, (0.008, 0.012, 0.019, 1)), (0.12, (0.082, 0.107, 0.134, 1)), (0.33, (0.177, 0.22, 0.26, 1)), (0.65, (0.038, 0.048, 0.063, 1))]
    for i, (p, c) in enumerate(stops):
        e = ramp.color_ramp.elements[i] if i < 2 else ramp.color_ramp.elements.new(p)
        e.position = p
        e.color = c
    g.put(bs.inputs["Emission Color"], ramp.outputs[0])
    bs.inputs["Emission Strength"].default_value = strength
    mix = g.node("MixShader", 3)
    g.put(mix.inputs[0], geo.outputs["Backfacing"])
    g.put(mix.inputs[1], bs.outputs[0])
    g.put(mix.inputs[2], g.node("BsdfTransparent", 1).outputs[0])
    g.put(mat.node_tree.nodes["Material Output"].inputs[0], mix.outputs[0])
    mesh.materials.append(mat)


def glow(sc):
    t = bpy.data.node_groups.new("Hot optics", "CompositorNodeTree")
    t.interface.new_socket(name="Image", in_out="OUTPUT", socket_type="NodeSocketColor")
    rl = t.nodes.new("CompositorNodeRLayers")
    out = t.nodes.new("NodeGroupOutput")
    g = t.nodes.new("CompositorNodeGlare")
    g.inputs["Type"].default_value = "Fog Glow"
    g.inputs["Quality"].default_value = "High"
    for k, v in [("Threshold", 1.95), ("Size", 0.30), ("Strength", 1.7), ("Saturation", 1.1)]:
        g.inputs[k].default_value = v
    t.links.new(rl.outputs["Image"], g.inputs["Image"])
    t.links.new(g.outputs["Image"], out.inputs[0])
    sc.compositing_node_group = t
