"""Finishes for the shop's three machines.

A machine's own finish.py holds a table of names; this turns each name into a
Cycles material. Families, not tints of one metal: blackened steel, ground
steel, paint over metal, canvas, rubber, glass. Every one of them varies in
sheen before it varies in colour, and wear only goes where something rubs.

  black   oxide on steel: oil, handling, a breath of rust in the hollows
  ground  the bright bevel a wheel leaves, marks across the edge
  bare    plain worked steel, cast or turned
  paint   primer and paint on `under`; chips, streaks, dust, a skin of its own
  canvas  woven cloth, faded on the folds, dirty at the hem
  plain   rubber, holes
  light   anything that glows
"""

import bpy

from studio import Graph, rgb

LIGHTS = {}


class Look:
    def __init__(self, table, fields=None, mask=None, inks=()):
        self.table, self.fields, self.mask, self.inks = table, fields or {}, mask, inks
        self.made = {}

    def spec(self, key):
        return self.table[self.fields[key][0] if key in self.fields else key]

    def __call__(self, key):
        if key in self.made:
            return self.made[key]
        s = self.spec(key.removesuffix(" edge"))
        mat = self.made[key] = bpy.data.materials.new(key)
        mat.use_nodes = True
        bs = mat.node_tree.nodes["Principled BSDF"]
        s = {"metal": 0.0, "rough": 0.5, **s}
        for k, v in [("Base Color", rgb(s["color"])), ("Metallic", s["metal"]), ("Roughness", s["rough"])]:
            bs.inputs[k].default_value = v
        mat.diffuse_color = rgb(s["color"])
        mat.metallic, mat.roughness = s["metal"], s["rough"]
        kind = s["kind"]
        if kind == "light":
            bs.inputs["Emission Color"].default_value = rgb(s["color"])
            bs.inputs["Emission Strength"].default_value = s["glow"]
            LIGHTS[key] = s["glow"]
        elif kind != "plain":
            globals()["_" + kind](self, key, mat, bs, s, key.endswith(" edge"))
        else:
            _plain(self, key, mat, bs, s, False)
        return mat

    def worn(self, key):
        """What a broken edge of this shows, or None to leave it alone."""
        s = self.spec(key)
        if s["kind"] in ("light", "plain", "canvas", "ground") or key in self.fields:
            return None
        return self(s["edge"]) if "edge" in s else self(key + " edge")

    @property
    def brightest(self):
        return max([s["glow"] for s in self.table.values() if s["kind"] == "light"] or [1.0])


def _common(g):
    p = g.attr("Rest").outputs["Vector"]
    tone = g.split(g.attr("Tone").outputs["Vector"])
    return p, tone


def _scaled(g, p, k):
    n = g.node("Mapping", -14)
    g.put(n.inputs["Vector"], p)
    n.inputs["Scale"].default_value = k
    return n.outputs[0]


def _speckle(g, a, b, wa, wb):
    return g.op("ADD", -10, g.op("MULTIPLY", -11, a, wa), g.op("MULTIPLY", -11, b, wb))


def _scratches(g, p, scale=19, width=0.006, keep=(0.54, 0.66)):
    v = g.node("TexVoronoi", -12)
    v.feature = "DISTANCE_TO_EDGE"
    g.put(v.inputs[0], p)
    v.inputs["Scale"].default_value = scale
    line = g.ramp(-11, v.outputs["Distance"], 0.0003, width, 1, 0)
    return g.op("MULTIPLY", -10, line, g.ramp(-11, g.noise(p, 55, 3), *keep))


def _up(g):
    return g.split(g.node("NewGeometry", -16).outputs["Normal"])[2]


def _strikes(g, p, mid, share):
    """Where rounds have hit and not got through: a bright dish, a grey splash."""
    cell = g.node("TexVoronoi", -12)
    g.put(cell.inputs[0], p)
    cell.inputs["Scale"].default_value = 9.0
    lot = g.node("SeparateColor", -11)
    g.put(lot.inputs[0], cell.outputs["Color"])
    size = g.ramp(-10, lot.outputs[0], 1 - share, 1.0, 0.0, 0.062)
    far = g.op("ADD", -10, cell.outputs["Distance"], g.op("MULTIPLY", -11, g.op("SUBTRACT", -12, mid, 0.5), 0.045))
    live = g.op("GREATER_THAN", -9, size, 0.018)
    dent = g.op("MULTIPLY", -8, g.ramp(-9, g.op("SUBTRACT", -9.5, size, far), 0.0, 0.016), live)
    splash = g.op("MULTIPLY", -8, g.ramp(-9, g.op("SUBTRACT", -9.5, g.op("MULTIPLY", -10, size, 2.3), far), 0.0, 0.05), live)
    return dent, splash


def _black(look, key, mat, bs, s, edge):
    g = Graph(mat)
    p, tone = _common(g)
    cloud, hand, mid = g.noise(p, 5.5, 4), g.noise(p, 13, 3), g.noise(p, 60, 4)
    fine, grain = g.noise(p, 460, 2), g.noise(p, 1700, 1.5)
    col = g.mix(-8, 1, rgb(s["color"]), g.ramp(-9, cloud, 0.3, 0.7, 0.66, 1.42), "MULTIPLY")
    col = g.mix(-7.5, 1, col, g.ramp(-8, tone[0], 0, 1, 0.80, 1.22), "MULTIPLY")
    col = g.mix(-7, 1, col, g.ramp(-8, fine, 0.28, 0.72, 0.80, 1.22), "MULTIPLY")
    bloom = g.op("MULTIPLY", -8, g.ramp(-9, mid, 0.50, 0.66), g.ramp(-9, cloud, 0.52, 0.66))
    col = g.mix(-6, g.op("MULTIPLY", -7, bloom, s.get("rust", 0.30)), col, rgb("4a3022"))
    mark = _scratches(g, p, 17, 0.005, (0.56, 0.66))
    if edge:
        rub = g.ramp(-9, _speckle(g, hand, fine, 0.62, 0.38), 0.44, 0.60)
        mark = g.op("MAXIMUM", -8, mark, g.op("MULTIPLY", -8.5, rub, s.get("rub", 0.75)))
    col = g.mix(-4, g.op("MULTIPLY", -5, mark, 0.85), col, rgb("85888a"))
    dent = 0.0
    if s.get("hits", 0) and not edge:
        dent, splash = _strikes(g, p, mid, s["hits"])
        col = g.mix(-3.6, g.op("MULTIPLY", -4, splash, 0.55), col, rgb("55585a"))
        col = g.mix(-3.4, g.op("MULTIPLY", -4, dent, 0.75), col, rgb("a3a5a3"))
    g.put(bs.inputs["Base Color"], col)
    g.put(bs.inputs["Metallic"], g.op("MULTIPLY", -4, s["metal"], g.op("SUBTRACT", -5, 1.0, g.op("MULTIPLY", -6, bloom, 0.7))))
    r = g.op("ADD", -6, g.ramp(-7, hand, 0.32, 0.68, s["rough"] - 0.13, s["rough"] + 0.13), g.ramp(-7, fine, 0.28, 0.72, -0.07, 0.07))
    r = g.op("ADD", -5, r, g.op("MULTIPLY", -6, bloom, 0.22))
    g.put(bs.inputs["Roughness"], g.op("SUBTRACT", -4, r, g.op("MULTIPLY", -5, mark, 0.12)))
    height = g.op("SUBTRACT", -5, g.op("ADD", -6, grain, g.op("MULTIPLY", -7, g.noise(p, 27, 3), s.get("beat", 0.0) * 9)), g.op("MULTIPLY", -6, mark, 1.2))
    if s.get("hits", 0) and not edge:
        height = g.op("SUBTRACT", -4.5, height, g.op("MULTIPLY", -5, dent, 9))
    g.bump(height, 0.26, 0.0003, bs)


def _ground(look, key, mat, bs, s, edge):
    g = Graph(mat)
    p, tone = _common(g)
    cloud = g.noise(p, 9, 3)
    lines = g.noise(_scaled(g, p, (14, 14, 1.0)), 900, 2)
    along = g.noise(_scaled(g, p, (1, 1, 26)), 60, 3)
    col = g.mix(-6, 1, rgb(s["color"]), g.ramp(-7, along, 0.3, 0.7, 0.66, 1.20), "MULTIPLY")
    col = g.mix(-5, 1, col, g.ramp(-6, cloud, 0.3, 0.7, 0.70, 1.15), "MULTIPLY")
    stain = g.ramp(-7, g.noise(p, 31, 4), 0.55, 0.68)
    col = g.mix(-4, g.op("MULTIPLY", -5, stain, 0.45), col, rgb("3b3632"))
    # Never dressed twice the same: old oxide left in the low places
    left = g.ramp(-6, _speckle(g, g.noise(p, 21, 4), g.noise(p, 140, 4), 0.6, 0.4), 0.50, 0.58)
    col = g.mix(-3.6, g.op("MULTIPLY", -5, left, s.get("left", 0.75)), col, rgb("232527"))
    g.put(bs.inputs["Base Color"], col)
    r = g.op("ADD", -5, g.ramp(-6, along, 0.3, 0.7, s["rough"] + 0.10, s["rough"] - 0.07), g.op("MULTIPLY", -6, stain, 0.16))
    g.put(bs.inputs["Roughness"], r)
    g.bump(g.op("ADD", -5, along, g.op("MULTIPLY", -6, lines, 0.4)), 0.16, 0.0003, bs)


def _bare(look, key, mat, bs, s, edge):
    g = Graph(mat)
    p, tone = _common(g)
    cloud, mid = g.noise(p, 8, 4), g.noise(p, 75, 4)
    fine, grain = g.noise(p, 520, 2), g.noise(p, 1600, 1.5)
    col = g.mix(-7, 1, rgb(s["color"]), g.ramp(-8, cloud, 0.3, 0.7, 0.60, 1.30), "MULTIPLY")
    col = g.mix(-6, 1, col, g.ramp(-7, fine, 0.28, 0.72, 0.74, 1.24), "MULTIPLY")
    col = g.mix(-5.5, 1, col, g.ramp(-7, tone[0], 0, 1, 0.84, 1.16), "MULTIPLY")
    grime = g.op("MULTIPLY", -7, g.ramp(-8, mid, 0.48, 0.66), g.ramp(-8, cloud, 0.42, 0.62))
    col = g.mix(-5, g.op("MULTIPLY", -6, grime, s.get("grime", 0.55)), col, rgb(s.get("dirt", "2a2320")))
    if edge:
        col = g.mix(-4, g.op("MULTIPLY", -5, g.ramp(-6, _speckle(g, mid, fine, 0.6, 0.4), 0.42, 0.56), s.get("shine", 0.8)), col, rgb(s.get("bright", "a9aaa8")))
    if key in look.fields:
        col = _print(look, g, key, col, mid, fine)  # struck into it
    g.put(bs.inputs["Base Color"], col)
    r = g.op("ADD", -5, g.ramp(-6, cloud, 0.3, 0.7, s["rough"] + 0.13, s["rough"] - 0.10), g.ramp(-6, fine, 0.27, 0.73, -0.08, 0.08))
    g.put(bs.inputs["Roughness"], g.op("ADD", -4, r, g.op("MULTIPLY", -5, grime, 0.22)))
    g.put(bs.inputs["Metallic"], g.op("MULTIPLY", -4, s["metal"], g.op("SUBTRACT", -5, 1.0, g.op("MULTIPLY", -6, grime, 0.55))))
    g.bump(g.op("ADD", -5, grain, g.op("MULTIPLY", -6, mid, s.get("lump", 0.5))), 0.26, 0.0004, bs)


def _paint(look, key, mat, bs, s, edge):
    """`chips` 0..1 how much is gone, `skin` cast | grit | sheet, `streak`,
    `dust`, `primer`, `under` the metal's colour."""
    g = Graph(mat)
    p, tone = _common(g)
    chips, kind = s.get("chips", 0.3), s.get("skin", "sheet")
    cloud, blot, mid = g.noise(p, 3.6, 4), g.noise(p, 14, 5, 0.6), g.noise(p, 90, 4)
    fine, grain = g.noise(p, 480, 2), g.noise(p, 1500, 1.5)
    run = g.noise(_scaled(g, p, (1, 1, 0.045)), 46, 4)
    up = _up(g)
    col = g.mix(-9, 1, rgb(s["color"]), g.ramp(-10, cloud, 0.3, 0.7, 0.80, 1.20), "MULTIPLY")
    col = g.mix(-8.8, 1, col, g.ramp(-10, tone[0], 0, 1, 1 - s.get("vary", 0.10), 1 + s.get("vary", 0.10)), "MULTIPLY")
    fade = g.ramp(-10, blot, 0.46, 0.66)
    col = g.mix(-8.6, g.op("MULTIPLY", -9, fade, s.get("fade", 0.35)), col, rgb(s.get("faded", s["color"])))
    if key.removesuffix(" edge") in look.fields:
        col = _print(look, g, key, col, mid, fine)
    # Rain and oil run down the upright faces
    level = g.op("ABSOLUTE", -9, up)
    wall = g.ramp(-8, level, 0.30, 0.75, 1, 0)
    streak = g.op("MULTIPLY", -7, g.ramp(-8, run, 0.50, 0.70), wall)
    col = g.mix(-7, g.op("MULTIPLY", -6.5, streak, s.get("streak", 0.4)), col, rgb(s.get("grime", "1c1a17")))
    dusty = g.op("MULTIPLY", -7, g.ramp(-8, up, 0.35, 0.95), g.ramp(-8, blot, 0.34, 0.62))
    col = g.mix(-6, g.op("MULTIPLY", -6.5, dusty, s.get("dust", 0.3)), col, rgb(s.get("soil", "6a5f50")))
    col = g.mix(-5.5, 1, col, g.ramp(-6.5, fine, 0.28, 0.72, 0.86, 1.14), "MULTIPLY")
    # Chips: at a broken edge first, then where something has dragged past
    field = _speckle(g, blot, g.op("ADD", -12, g.op("MULTIPLY", -13, mid, 0.62), g.op("MULTIPLY", -13, fine, 0.38)), 0.5, 0.5)
    near = s.get("near", 0.14) if edge else 0.0
    field = g.op("ADD", -9.5, field, g.op("ADD", -10, near, g.op("MULTIPLY", -11, tone[1], 0.13)))
    drag = g.op("MULTIPLY", -9, _scratches(g, p, 13, 0.005, (0.60, 0.68)), min(1.0, chips * 2.2))
    lo = 0.72 - 0.13 * chips
    prime = g.op("MAXIMUM", -8, g.ramp(-9, field, lo - 0.012, lo + 0.004), g.op("MULTIPLY", -8.5, drag, 0.7))
    metal = g.op("MAXIMUM", -8, g.ramp(-9, field, lo + 0.022, lo + 0.036), g.op("MULTIPLY", -8.5, drag, 0.5))
    col = g.mix(-4.5, prime, col, rgb(s.get("primer", "5b2f22")))
    steel = g.mix(-6, g.ramp(-7, mid, 0.42, 0.62), rgb(s.get("under", "74777a")), rgb(s.get("tarnish", "46403a")))
    col = g.mix(-4, metal, col, steel)
    if s.get("cavity", 0):
        # What a rag never reaches: oil and rust round every bolt and under every lip
        ao = g.node("AmbientOcclusion", -8)
        ao.samples = 6
        ao.inputs["Distance"].default_value = s.get("reach", 0.045)
        shut = g.op("ADD", -7, ao.outputs["AO"], g.op("MULTIPLY", -8, g.op("SUBTRACT", -9, _speckle(g, blot, mid, 0.6, 0.4), 0.5), 0.9))
        col = g.mix(-3.96, g.op("MULTIPLY", -5, g.ramp(-6, shut, 0.62, 0.98, 1, 0), s["cavity"] * 0.75), col, rgb(s.get("rust", "3a2013")))
        col = g.mix(-3.94, g.op("MULTIPLY", -5, g.ramp(-6, shut, 0.34, 0.78, 1, 0), s["cavity"]), col, rgb(s.get("grime", "1c1a17")))
    dent = 0.0
    if s.get("hits", 0) and not edge:
        # Bounced: a bright dish through the paint and a burnt ring round it
        dent, splash = _strikes(g, _scaled(g, p, (1 / s.get("bore", 1.0),) * 3), mid, s["hits"])
        col = g.mix(-3.9, g.op("MULTIPLY", -4, splash, 0.72), col, rgb("17130f"))
        col = g.mix(-3.8, g.op("MULTIPLY", -4, dent, 0.85), col, rgb(s.get("struck", "8d8f8e")))
    wet = 0.0
    if s.get("mud", 0):
        # splashed up from the ground, thick at the feet, in spatters above
        z = g.split(p)[2]
        high = g.ramp(-9, z, s.get("mud_top", 1.1), 0.05)
        wet = g.ramp(-7, g.op("ADD", -8, g.op("MULTIPLY", -8.5, high, 0.62), g.op("MULTIPLY", -8.5, _speckle(g, blot, mid, 0.66, 0.34), 0.62)), 0.50, 0.60, 0, s["mud"])
        col = g.mix(-3.7, wet, col, g.mix(-5, g.ramp(-6, fine, 0.3, 0.7), rgb(s.get("mire", "3b3024")), rgb(s.get("dried", "5d4f3d"))))
    g.put(bs.inputs["Base Color"], col)
    g.put(bs.inputs["Metallic"], g.op("MAXIMUM", -4, s["metal"], g.op("MULTIPLY", -5, g.op("MULTIPLY", -6, metal, g.op("SUBTRACT", -7, 1.0, wet)), 0.88)))
    r = g.op("ADD", -6, g.ramp(-7, blot, 0.3, 0.7, s["rough"] - 0.09, s["rough"] + 0.10), g.ramp(-7, fine, 0.28, 0.72, -0.06, 0.06))
    r = g.op("ADD", -5, r, g.op("SUBTRACT", -6, g.op("MULTIPLY", -7, dusty, 0.2), g.op("MULTIPLY", -7, streak, 0.10)))
    r = g.op("MAXIMUM", -4.5, r, g.op("MULTIPLY", -5, wet, 0.86))
    g.put(bs.inputs["Roughness"], g.op("SUBTRACT", -4, r, g.op("MULTIPLY", -5, metal, 0.18)))
    depth = {"cast": 0.0016, "grit": 0.0009, "sheet": 0.0004}[kind]
    skin = {
        "cast": lambda: _speckle(g, g.noise(p, 34, 3), mid, 0.7, 0.5),
        "grit": lambda: _speckle(g, g.noise(p, 760, 2), grain, 0.9, 0.5),
        "sheet": lambda: _speckle(g, g.noise(p, 230, 2), grain, 0.35, 0.2),
    }[kind]()
    relief = g.op("SUBTRACT", -5, skin, g.op("MULTIPLY", -6, prime, 0.55 if kind == "sheet" else 0.22))
    if s.get("hits", 0) and not edge:
        relief = g.op("SUBTRACT", -4.6, relief, g.op("MULTIPLY", -5, dent, s.get("dish", 2.4)))
    if s.get("mud", 0):
        relief = g.op("ADD", -4.5, relief, g.op("MULTIPLY", -5, wet, g.op("ADD", -6, 0.5, fine)))
    g.bump(relief, 0.42, depth, bs)


def _print(look, g, key, col, mid, fine):
    """Stencils, in the plate's own millimetres."""
    key = key.removesuffix(" edge")
    _, cx, cy, w = look.fields[key]
    plan = g.split(g.attr("Plan").outputs["Vector"])
    uv = g.node("CombineXYZ", -12)
    for i, ctr in enumerate((cx, cy)):
        g.put(uv.inputs[i], g.op("ADD", -13, g.op("MULTIPLY", -14, plan[i], 1 / w), 0.5 - ctr / w))
    tex = g.node("TexImage", -11)
    tex.image = look.mask(key)
    tex.extension = "CLIP"
    g.put(tex.inputs[0], uv.outputs[0])
    sep = g.node("SeparateColor", -10)
    g.put(sep.inputs[0], tex.outputs[0])
    keep = g.ramp(-9, _speckle(g, mid, fine, 0.6, 0.4), 0.50, 0.60, 1, 0)
    for i, c in enumerate(look.inks):
        col = g.mix(-8.4 + i * 0.1, g.op("MULTIPLY", -9, sep.outputs[i], keep), col, rgb(c))
    return col


def _canvas(look, key, mat, bs, s, edge):
    """Plan runs with the cloth in mm, so the weave follows the folds."""
    g = Graph(mat)
    p, tone = _common(g)
    plan = g.split(g.attr("Plan").outputs["Vector"])
    cloud, blot, mid = g.noise(p, 4, 4), g.noise(p, 15, 5), g.noise(p, 90, 4)
    fine = g.noise(p, 620, 2)
    warp = g.op("PINGPONG", -9, g.op("MULTIPLY", -10, plan[0], 1 / s.get("thread", 2.6)), 0.5)
    weft = g.op("PINGPONG", -9, g.op("MULTIPLY", -10, plan[1], 1 / s.get("thread", 2.6)), 0.5)
    weave = g.op("MULTIPLY", -8, warp, weft)
    col = g.mix(-8, 1, rgb(s["color"]), g.ramp(-9, cloud, 0.3, 0.7, 0.72, 1.28), "MULTIPLY")
    # Sun and handling take the colour out along the folds, never in a line
    ridge = g.op("MULTIPLY", -8.5, g.ramp(-9, tone[0], 0.54, 0.95), g.ramp(-9, mid, 0.30, 0.62, 0.25, 1.0))
    col = g.mix(-7, g.op("MULTIPLY", -8, ridge, s.get("fade", 0.6)), col, rgb(s["faded"]))
    hollow = g.ramp(-9, tone[0], 0.08, 0.50, 1, 0)
    col = g.mix(-6.8, g.op("MULTIPLY", -8, hollow, 0.85), col, rgb("060605"))
    col = g.mix(-6.5, 1, col, g.ramp(-7, weave, 0.0, 0.2, 0.74, 1.12), "MULTIPLY")
    col = g.mix(-6, 1, col, g.ramp(-7, fine, 0.27, 0.73, 0.82, 1.18), "MULTIPLY")
    # Splashed from below, rubbed through at the hem
    z = g.split(p)[2]
    mud = g.op("MULTIPLY", -7, g.ramp(-8, z, s.get("mud_top", 1.15), 0.45), g.ramp(-8, blot, 0.36, 0.62))
    col = g.mix(-5, g.op("MULTIPLY", -6, mud, s.get("mud", 0.6)), col, rgb(s.get("soil", "4d4336")))
    fray = g.op("MULTIPLY", -6, tone[1], g.ramp(-7, mid, 0.40, 0.58))
    col = g.mix(-4, g.op("MULTIPLY", -5, fray, 0.7), col, rgb(s["faded"]))
    stain = g.op("MULTIPLY", -6, g.ramp(-7, blot, 0.58, 0.66), g.ramp(-7, cloud, 0.5, 0.6))
    col = g.mix(-3.5, g.op("MULTIPLY", -5, stain, 0.55), col, rgb("14110f"))
    g.put(bs.inputs["Base Color"], col)
    g.put(bs.inputs["Roughness"], g.op("SUBTRACT", -4, g.ramp(-5, blot, 0.3, 0.7, s["rough"] - 0.05, s["rough"] + 0.07), g.op("MULTIPLY", -5, stain, 0.22)))
    g.bump(g.op("ADD", -5, weave, g.op("MULTIPLY", -6, fine, 0.25)), 0.45, 0.0009, bs)


def _plain(look, key, mat, bs, s, edge):
    g = Graph(mat)
    p, tone = _common(g)
    blot, fine = g.noise(p, 17, 4), g.noise(p, 520, 2)
    col = g.mix(-6, 1, rgb(s["color"]), g.ramp(-7, blot, 0.3, 0.7, 0.72, 1.32), "MULTIPLY")
    if "dust" in s:
        col = g.mix(-5, g.op("MULTIPLY", -6, g.ramp(-7, blot, 0.46, 0.66), s["dust"]), col, rgb(s.get("soil", "5c5346")))
    g.put(bs.inputs["Base Color"], col)
    g.put(bs.inputs["Roughness"], g.op("ADD", -5, g.ramp(-6, blot, 0.3, 0.7, s["rough"] - 0.08, s["rough"] + 0.09), g.ramp(-6, fine, 0.3, 0.7, -0.05, 0.05)))
    if s.get("bump", 1):
        g.bump(fine, 0.25, 0.0004, bs)


# ------------------------------------------------------------------ the names everyone uses

COMMON = {
    "void": dict(kind="plain", color="070708", metal=0.2, rough=0.72, bump=0),
    "rubber": dict(kind="plain", color="1a1a1b", metal=0.0, rough=0.66),
    "joint": dict(kind="black", color="24272a", metal=0.80, rough=0.36, rub=0.55),
    "steel": dict(kind="bare", color="7b8186", metal=0.95, rough=0.32),
    "nickel": dict(kind="bare", color="9fa3a2", metal=0.95, rough=0.28, grime=0.4),
    "chrome": dict(kind="bare", color="c4cac9", metal=1.0, rough=0.14, grime=0.25, lump=0.0),
    "brass": dict(kind="bare", color="a37a43", metal=0.92, rough=0.32, grime=0.6),
    "copper": dict(kind="bare", color="6b3a22", metal=0.92, rough=0.34, grime=0.6),
    "weld": dict(kind="bare", color="5e5d5c", metal=0.88, rough=0.36, grime=0.7),
    "lens": dict(kind="light", color="5c0d04", metal=0.3, rough=0.12, glow=0.9),
    "ember": dict(kind="light", color="ff2707", metal=0.3, rough=0.22, glow=7),
    "core": dict(kind="light", color="ffbb72", metal=0.1, rough=0.17, glow=24),
    "amber": dict(kind="light", color="ffa32e", metal=0.3, rough=0.28, glow=2.4),
}
