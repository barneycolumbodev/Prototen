"""Cast metal, stencilled service panels and inspection lighting."""

from functools import lru_cache
from math import pi

import bpy
from mathutils import Vector as V

PALETTE = {
    # sRGB, metalness, roughness
    "armor": ("282b2c", 0.85, 0.335),
    "slate": ("424548", 0.90, 0.315),
    "steel": ("77797a", 0.95, 0.30),
    "nickel": ("adaba6", 0.93, 0.255),
    "chrome": ("dedfde", 0.91, 0.201),
    "joint": ("222325", 0.82, 0.38),
    "rubber": ("141516", 0.05, 0.51),
    "carbon": ("24272b", 0.61, 0.245),
    "void": ("090b0d", 0.47, 0.5),
    "vermilion": ("652815", 0.45, 0.39),
    "brass": ("84633d", 0.88, 0.37),
    "copper": ("71391e", 0.91, 0.35),
    "pcb": ("1f302b", 0.40, 0.43),
    "wear": ("343638", 0.9, 0.38),
    "polish": ("89898a", 0.94, 0.26),
    "red": ("a00603", 0.52, 0.18),
    "amber": ("e5681c", 0.48, 0.32),
    "ember": ("ff1003", 0.38, 0.21),
    "lens": ("7d0602", 0.47, 0.135),
    "core": ("ff7740", 0.16, 0.13),
    "glint": ("ffe7d4", 0.12, 0.12),
}
LIGHT = {"red": 1.05, "amber": 1.48, "ember": 3.8, "lens": 0.38, "core": 24, "glint": 4}


def rgb(code):
    return tuple((c / 255) ** 2.2 for c in bytes.fromhex(code)) + (1,)


@lru_cache(None)
def material(key):
    mat = bpy.data.materials.new(key)
    color, metal, rough = PALETTE.get(key, PALETTE["armor"])
    bs = mat.node_tree.nodes.get("Principled BSDF")
    mat.diffuse_color = rgb(color)
    mat.metallic = metal
    mat.roughness = rough
    for k, v in [("Base Color", rgb(color)), ("Metallic", metal), ("Roughness", rough)]:
        bs.inputs[k].default_value = v
    if key in LIGHT:
        bs.inputs["Emission Color"].default_value = rgb(color)
        bs.inputs["Emission Strength"].default_value = LIGHT[key]
    elif key == "chrome":
        # Polished mouths and exposed rods carry a finer grind than cast armour.
        bs.inputs["Coat Weight"].default_value = 0.24
        bs.inputs["Coat Roughness"].default_value = 0.17
    else:
        enamel(key, mat, color, rough, bs)
    return mat


def studio(sc):
    sc.view_settings.view_transform = "AgX"
    sc.view_settings.look = "AgX - Medium High Contrast"
    sc.world.node_tree.nodes["Background"].inputs[0].default_value = (0.19, 0.22, 0.25, 1)
    sc.world.node_tree.nodes["Background"].inputs[1].default_value = 0.40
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

    light("Key", (-2.7, -2.35, 4.5), (0, 0, 1.72), 390, (1, 0.91, 0.81), 1.22, 2.85)
    light("Cold strip", (1.85, 1.09, 3.41), (0, 0, 1.58), 612, (0.51, 0.73, 1), 0.47, 3.16)
    light("Return", (1.5, -2.5, 1.3), (0, 0, 1.67), 82, (0.7, 0.84, 1), 0.59, 3.48)
    light("Rim", (-1.94, 1.66, 2.26), (0, 0, 1.7), 326, (1, 0.61, 0.33), 0.28, 2.91)
    light("Top", (-0.28, 0.35, 4.8), (0, 0, 1.4), 264, (0.9, 0.94, 1), 2.11, 0.44)
    light("Iris", (0.052, -0.369, 2.50), (0.044, -0.279, 2.51), 0.20, (1, 0.01, 0.0015), 0.027, 0.027)
    light("Eye catch", (-0.51, -2, 2.35), (0, -0.15, 2.48), 18, (0.87, 0.91, 1), 0.10, 0.82)
    light("Floor bounce", (0.14, -1.0, 1.62), (0.03, -0.28, 2.44), 5, (0.83, 0.91, 1), 0.62, 0.19)
    eye = link("Inspection", bpy.data.cameras.new("Inspection"))
    sc.camera = eye
    sweep(sc, link)
    glow(sc)


def camera(sc, view, size, samples):
    eye = sc.camera
    # position, target, vertical span, aspect ratio
    views = {
        "hero": ((2.61, -5.64, 0.89), (0, -0.04, 1.388), 3.075, 0.639),
        "front": ((0, -10, 1.4), (0, 0, 1.365), 3.04, 0.62),
        "side": ((10, -0.56, 1.41), (0, 0, 1.365), 3.04, 0.62),
        "rear": ((-3.57, 6.6, 2.1), (0, 0, 1.35), 3.1, 0.63),
        "face": ((1.07, -2.19, 2.22), (0, -0.10, 2.42), 0.734, 1.09),
        "study": ((-0.26, -2.1, 2.34), (0, -0.138, 2.523), 0.465, 1),
        "hand": ((-0.97, -1.31, 1.05), (-0.49, -0.1, 1.13), 0.69, 0.85),
        "foot": ((2.11, -0.83, 0.43), (0.24, 0.069, 0.285), 0.665, 1.19),
        "profile": ((-2.55, -0.5, 0.35), (-0.20, -0.08, 0.34), 0.774, 1.18),
    }
    pos, target, span, ratio = views[view]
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
    sc.cycles.adaptive_threshold = 0.048
    sc.cycles.adaptive_min_samples = 5
    sc.cycles.use_denoising = True
    sc.cycles.max_bounces = 4
    sc.cycles.sample_clamp_indirect = 4


class Graph:
    def __init__(self, mat):
        self.nt = mat.node_tree
        self.stack = {}

    def node(self, name, x):
        n = self.nt.nodes.new("ShaderNode" + name)
        n.location = (x * 213, self.stack.get(x, 320))
        self.stack[x] = n.location.y - (480 if name in ("TexImage", "TexNoise", "TexVoronoi") else 250)
        return n

    def put(self, input, value):
        if isinstance(value, bpy.types.NodeSocket):
            self.nt.links.new(value, input)
        else:
            input.default_value = value

    def op(self, op, x, a, b):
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

    def ramp(self, x, v, a, b, c=0, d=1):
        n = self.node("MapRange", x)
        for i, q in enumerate([v, a, b, c, d]):
            self.put(n.inputs[i], q)
        return n.outputs[0]

    def noise(self, p, freq, detail=4):
        n = self.node("TexNoise", -13)
        self.put(n.inputs["Vector"], p)
        n.inputs["Scale"].default_value = freq
        n.inputs["Roughness"].default_value = 0.67
        n.inputs["Detail"].default_value = detail
        return n.outputs[0]


def enamel(key, mat, color, rough, bs):
    from markings import FIELDS, mask

    g = Graph(mat)
    p = g.node("TexCoord", -16).outputs["Object"]
    # Long oil tracks over finer brushed metal.
    stretch = g.node("VectorMath", -14)
    stretch.operation = "MULTIPLY"
    g.put(stretch.inputs[0], p)
    g.put(stretch.inputs[1], (2.45, 2.1, 0.27))
    smear = g.noise(stretch.outputs[0], 21, 4)
    patina = g.noise(p, 6)
    sand = g.noise(p, 141, 3)
    pits = g.noise(p, 570, 2)
    grain = g.noise(p, 1620, 1.5)
    plain = key in ("rubber", "void", "pcb")
    edge = key in ("wear", "polish")
    # Interrupted scratches and casting pits. The same factors drive specular
    # break-up and relief, so flaked paint exposes brighter metal.
    streak = g.node("TexVoronoi", -12)
    streak.feature = "DISTANCE_TO_EDGE"
    g.put(streak.inputs[0], p)
    streak.inputs["Scale"].default_value = 19
    line = g.ramp(-11, streak.outputs["Distance"], 0.0004, 0.008, 1, 0)
    score = g.op("MULTIPLY", -10, line, g.ramp(-11, sand, 0.515, 0.64))
    dirt = g.op("ADD", -11, g.op("MULTIPLY", -12, patina, 0.56), g.op("MULTIPLY", -12, sand, 0.44))
    flecks = g.op("ADD", -10, g.op("MULTIPLY", -11, dirt, 0.55), g.op("MULTIPLY", -11, pits, 0.45))
    chips = g.ramp(-9, flecks, 0.528 if edge else 0.637, 0.636 if edge else 0.705)
    wear = g.op("MAXIMUM", -8, score, chips)
    tint = rgb(color)
    if key in FIELDS:
        cx, cz, w, plane = FIELDS[key]
        split = g.node("SeparateXYZ", -15)
        g.put(split.inputs[0], p)
        uv = g.node("CombineXYZ", -12)
        for i, (ax, ctr) in enumerate(zip(plane, (cx, cz), strict=True)):
            scale = g.op("MULTIPLY", -14, split.outputs[ax], 1000 / w)
            g.put(uv.inputs[i], g.op("ADD", -13, scale, 0.5 - ctr / w))
        tex = g.node("TexImage", -11)
        tex.image = mask(key)
        tex.extension = "CLIP"
        g.put(tex.inputs[0], uv.outputs[0])
        sep = g.node("SeparateColor", -10)
        g.put(sep.inputs[0], tex.outputs[0])
        for i, c in enumerate(["8a361c", "85857c", "141518"]):
            tint = g.mix(-9 + i, sep.outputs[i], tint, rgb(c))
        # Flake stencils first
        tint = g.mix(-6, g.ramp(-7, flecks, 0.547, 0.603), tint, rgb(color))
    grime = g.ramp(-6, dirt, 0.30, 0.68, 0.38, 1.46)
    albedo = g.mix(-5, 1, tint, grime, "MULTIPLY")
    albedo = g.mix(-4, 1, albedo, g.ramp(-5, pits, 0.29, 0.72, 0.61, 1.39), "MULTIPLY")
    if not plain:
        albedo = g.mix(-3, wear, albedo, rgb("89887f" if edge else "76766f"))
    oxide = g.ramp(-5, smear, 0.26, 0.65, 0.50, 1.08)
    albedo = g.mix(-2, 0.84, albedo, oxide, "MULTIPLY")
    g.put(bs.inputs["Base Color"], albedo)
    rough0 = g.ramp(-7, dirt, 0.31, 0.69, rough + 0.17, rough - 0.13)
    rough1 = g.op("ADD", -5, rough0, g.ramp(-6, pits, 0.26, 0.74, -0.095, 0.095))
    streak_rough = g.op("ADD", -4, rough1, g.ramp(-6, smear, 0.27, 0.66, 0.14, -0.064))
    g.put(bs.inputs["Roughness"], g.ramp(-2, streak_rough, 0.115, 0.79, 0.115, 0.79))
    height = g.op("SUBTRACT", -6, grain, g.op("MULTIPLY", -7, wear, 1.8))
    bump = g.node("Bump", -3)
    bump.inputs["Strength"].default_value = 0.25
    bump.inputs["Distance"].default_value = 0.00032
    g.put(bump.inputs["Height"], height)
    g.put(bs.inputs["Normal"], bump.outputs[0])
    bs.location = (0, 300)
    g.nt.nodes["Material Output"].location = (330, 300)


def sweep(sc, link):
    # A curved, horizon-free studio cove, with room to orbit to the rear
    from math import cos, sin

    mesh = bpy.data.meshes.new("Cove")
    arc = (
        [(1, 0), (3, 0)]
        + [(3 + 1.55 * sin(i * pi / 36), 1.55 * (1 - cos(i * pi / 36))) for i in range(1, 19)]
        + [(4.55, 11)]
    )
    n = 96
    verts = [(r * cos(i * pi * 2 / n), r * sin(i * pi * 2 / n), z - 0.0001) for r, z in arc for i in range(n)]
    faces = [tuple(range(n))] + [
        (k * n + i, k * n + (i + 1) % n, (k + 1) * n + (i + 1) % n, (k + 1) * n + i)
        for k in range(len(arc) - 1)
        for i in range(n)
    ]
    mesh.from_pydata(verts, [], [faces[0]] + [tuple(reversed(f)) for f in faces[1:]])
    for f in mesh.polygons:
        f.use_smooth = True
    ob = link("Sweep", mesh)
    ob.hide_set(True)
    ob.visible_shadow = False
    ob.visible_diffuse = False
    ob.visible_glossy = False
    # The camera lies outside the cove. Hide backfaces.
    mat = bpy.data.materials.new("Cove / graduated")
    g = Graph(mat)
    bs = mat.node_tree.nodes["Principled BSDF"]
    bs.inputs["Base Color"].default_value = (0.011, 0.014, 0.017, 1)
    bs.inputs["Roughness"].default_value = 0.75
    geo = g.node("NewGeometry", -8)
    split = g.node("SeparateXYZ", -7)
    g.put(split.inputs[0], geo.outputs["Position"])
    ramp = g.node("ValToRGB", -5)
    g.put(ramp.inputs[0], g.ramp(-6, split.outputs["Z"], 0, 5))
    ramp.color_ramp.interpolation = "B_SPLINE"
    for i, (p, c) in enumerate(
        [
            (0, (0.003, 0.004, 0.006, 1)),
            (1, (0.008, 0.012, 0.019, 1)),
            (0.12, (0.061, 0.078, 0.094, 1)),
            (0.33, (0.149, 0.187, 0.20, 1)),
            (0.65, (0.031, 0.042, 0.052, 1)),
        ]
    ):
        e = ramp.color_ramp.elements[i] if i < 2 else ramp.color_ramp.elements.new(p)
        e.position = p
        e.color = c
    g.put(bs.inputs["Emission Color"], ramp.outputs[0])
    bs.inputs["Emission Strength"].default_value = 1.0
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
    rl.location = (-420, 0)
    out = t.nodes.new("NodeGroupOutput")
    out.location = (270, 0)
    g = t.nodes.new("CompositorNodeGlare")
    g.inputs["Type"].default_value = "Fog Glow"
    g.inputs["Quality"].default_value = "High"
    for k, v in [("Threshold", 2.35), ("Size", 0.35), ("Strength", 1.41), ("Saturation", 1.1)]:
        g.inputs[k].default_value = v
    t.links.new(rl.outputs["Image"], g.inputs["Image"])
    t.links.new(g.outputs["Image"], out.inputs[0])
    sc.compositing_node_group = t
