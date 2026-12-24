"""HATI / SCAR-UH PDW. The Fenrir's short, suppressed close-quarters build (docs/design.md 4.20).

Owner, 2026-12-23: "a cranked tactical variant ... ultra short spec ops barrel, a foregrip, suppressor, and a truly
gnarly advanced red dot ... space white and tungsten". Owner, 2026-12-24, on the first model: "it looks like a toy gun
... make it look more lethal and worn ... the texture needs to look more real". So: no panels, slashes or two-tone
plates. The shapes are the real SCAR-SC's, looked up on FN's own photos, at real sizes (a 21 mm rail with 10 mm
pitch, a 41 mm receiver, half-millimetre edges). The finish is a dark hard-coated rifle that somebody sprayed white
and then used: raw_assets/_lib/fieldwear.py builds it from scanned chips, scratches and grime.

From the project root, through tools/blender.sh (bpy 5.2):
  build.py                          bake the maps, export assets/weapons/hati/hati.gltf, finish its textures
  build.py --maps <dir>             where the baked maps go (kept, so finish.py can be run again on its own)
  build.py --preview [--high]       quick studio renders in flat materials, no bake (seconds)
  build.py --render [--quick]       studio renders of the exported model
  --views a,b  --shots <dir>        which renders, and where they go (default /tmp)

The lower, grip and magazine keep the Fenrir's hand trace (raw_assets/weapons/fenrir/build.py), in the same frame:
u runs back from the muzzle, v down, 0.9 mm a unit, bore at v 155. So the magazine, the bolt's travel and the firing
hand fit both guns. What hangs on it is what close-quarters units hang on a short carbine: a 6.75 in barrel, a
.50 suppressor, a tall holographic sight, an IR laser box with a tape switch, a white light, a stubby foregrip.
"""
import math
import os
import random
import subprocess
import sys

import bpy
import bmesh
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
LIB = os.path.join(HERE, "../../_lib")
sys.path.insert(0, LIB)
import bakeutil as bake
import hardsurface as hs

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene


def option(name, default):
    return sys.argv[sys.argv.index(name) + 1] if name in sys.argv else default


OUT = os.path.abspath(option("--out", "assets/weapons/hati/hati.gltf"))
SHOTS = option("--shots", "/tmp")
MAPS = os.path.abspath(option("--maps", "/tmp/hati_maps"))
VIEWS = option("--views", "side,beauty,rear,sight").split(",")
P = 0.0009
X = lambda u: (780 - u) * P
Z = lambda v: (155 - v) * P
PI = math.pi
SIGHT_V = 34        # the sight line: 109 mm over the bore, a tall riser's height
MUZZLE_U = 268
TOP, LOW_HALF = 19.5, 23        # half widths of the upper: the narrow top, the wide lower half
parts = ["body", "stock", "slide", "magazine", "glow"]
SPREAD = .24        # the parts stand this far apart while they bake

traces = {
    "lower": [(592, 167), (892, 167), (899, 177), (896, 210), (862, 211), (851, 225),
              (807, 226), (798, 222), (734, 222), (726, 229), (726, 264), (614, 245),
              (617, 213), (616, 197), (609, 192), (594, 192)],
    "grip": [(803, 225), (852, 222), (856, 250), (914, 337), (912, 342), (853, 356),
             (845, 352), (846, 343), (820, 299), (815, 297), (818, 288), (806, 266)],
    "mag": [(625, 235), (715, 246), (716, 358), (624, 342)],
    "floor": [(618, 340), (722, 357), (721, 367), (617, 350)],
}

# What each part is made of. The colours here are only for --preview; fieldwear.py finishes by name.
KINDS = {
    "Receiver": (.42, .42, .40), "Optic": (.40, .40, .385), "Lower": (.070, .069, .067), "Rail": (.055, .054, .053),
    "Magazine": (.060, .060, .060), "Can": (.20, .19, .18), "Steel": (.16, .16, .155), "Fastener": (.045, .045, .046),
    "Polymer": (.026, .026, .027), "Checker": (.024, .024, .025), "Rubber": (.016, .016, .017), "Void": (.004, .004, .005),
    "Laser": (.10, .088, .070), "Tape": (.020, .020, .021), "Engrave": (.03, .03, .03), "Scribe": (.4, .39, .37),
    "Brass": (.55, .37, .15), "Glass": (.012, .010, .022), "Lamp": (.4, .05, .03), "Label": (.45, .43, .36),
}
METAL = {"Steel": 1, "Can": 1, "Brass": 1, "Scribe": 1, "Fastener": .8, "Rail": .5, "Lower": .5, "Magazine": .7}
M = {}
for kind, colour in KINDS.items():
    M[kind] = hs.material(kind, colour, .55 if kind != "Glass" else .06, METAL.get(kind, 0),
                          emission=((1, .10, .04), 2.5) if kind == "Lamp" else None)
mats = list(M.values())
FONT = bpy.data.fonts.load("/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf")


# ---------------------------------------------------------------- builders, in the trace's units
def finish(o, m, b):
    """`b` is the edge break in units. A machined part has under half a millimetre, a moulded one about one."""
    if not high and b < .9 and o.type == "MESH":
        # Small edges come from the bake. On the game mesh they stay sharp, two triangles instead of ten.
        o.data.shade_smooth()
        o.data.set_sharp_from_angle(angle=math.radians(35))
        return hs.finish(o, M[m], 0, smooth=False)
    return hs.finish(o, M[m], b * P, smooth=b > 0)


def side(points, w, y=0):
    pts = traces[points] if isinstance(points, str) else points
    return hs.side_profile("plate", [(X(u), Z(v)) for u, v in pts], w * P, y * P)


def profile(points, w, m, b=.5, y=0):
    return finish(side(points, w, y), m, b)


def rounded(u, v, l, h, r, n=3):
    """A rectangle with round corners, as an end mill leaves it."""
    r = min(r, h * .499, l * .499)
    n = n if high else 1 if r < 3 else 2
    out = []
    for cx, cv, a0 in ((u + l / 2 - r, v - h / 2 + r, -90), (u + l / 2 - r, v + h / 2 - r, 0),
                       (u - l / 2 + r, v + h / 2 - r, 90), (u - l / 2 + r, v - h / 2 + r, 180)):
        for i in range(n + 1):
            a = math.radians(a0 + 90 * i / n)
            out.append((cx + r * math.cos(a), cv + r * math.sin(a)))
    return out


def panel(u, v, l, h, w, m, b=.5, y=0, r=0):
    if not r:
        return finish(hs.box("tile", (l * P, w * P, h * P), (X(u), y * P, Z(v))), M and m, b)
    return profile(rounded(u, v, l, h, r), w, m, b, y)


def carve(target, tool, m="Void"):
    tool.data.materials.clear()
    tool.data.materials.append(M[m])
    hs.cut(target, tool).material_mode = "TRANSFER"


def keep(target, tool):
    b = target.modifiers.new("trim", "BOOLEAN")
    b.object, b.operation, b.solver = hs.cutter(tool), "INTERSECT", "EXACT"


def across(yv, u0, u1):
    """A cross-section (y, v) run along the gun from u0 (front) to u1."""
    return hs.section("section", [(y * P, Z(v)) for y, v in yv], X(u1), X(u0))


def both(yv):
    """The left half of a cross-section, top to bottom, mirrored into a whole one."""
    return [(-y, v) for y, v in yv] + [(y, v) for y, v in reversed(yv)]


def tube(a, b, v, r, m, edge=.4, n=32, y=0):
    return finish(hs.cyl_x("tube", r * P, X(b), X(a), n, Z(v), y * P), m, edge)


def boss(u, v, y, r, w, m, b=.35, n=20):
    return finish(hs.cyl_y("boss", r * P, w * P, (X(u), y * P, Z(v)), n), m, b)


def screw(u, v, y, r=3.1, m="Fastener", torx=True):
    """A torx button head, 5 to 6 mm across, sitting in its counterbore."""
    s = 1 if y > 0 else -1
    if high:
        boss(u, v, y - .3 * s, r + .9, 1.0, "Void", 0, 24)
    boss(u, v, y, r, 2.0, m, .45, 14)
    if high:
        boss(u, v, y + .9 * s, r * .5, .5, "Void", 0, 6 if torx else 12)


def pin(u, v, y, r=2.2):
    """A cross pin, flush."""
    s = 1 if y > 0 else -1
    if high:
        boss(u, v, y, r + .55, .5, "Void", 0, 20)
        boss(u, v, y + .2 * s, r, .8, "Fastener", .3, 20)


def mark(u, v, y, msg, size, col="Engrave", spacing=1.05):
    """Laser engraving. On the left side it runs muzzle to butt, on the right butt to muzzle: both read."""
    rot = (PI / 2, 0, PI) if y > 0 else (PI / 2, 0, 0)
    t = hs.text("etch", msg, P * size, (X(u), P * y, Z(v)), rot, M[col], .00006)
    if t:
        t.data.font = FONT
        t.data.space_character = spacing
    return t


def groove(target, pts, y0, w=1.1, deep=1.6):
    """A milled line through `pts` on the flank at y0, in the bake only."""
    if not high:
        return
    for (ua, va), (ub, vb) in zip(pts[:-1], pts[1:]):
        d = Vector((ub - ua, vb - va)).normalized()
        n, e = Vector((-d.y, d.x)) * w / 2, d * w / 2
        carve(target, side([(ua - e.x + n.x, va - e.y + n.y), (ub + e.x + n.x, vb + e.y + n.y),
                            (ub + e.x - n.x, vb + e.y - n.y), (ua - e.x - n.x, va - e.y - n.y)], deep * 2, y0))


LUG, PITCH = 5.4, 11.12       # MIL-STD-1913: 21.2 mm wide, 5.2 mm slots, 10 mm apart


def lugs(u0, u1, v, up=1, m="Rail"):
    """The rail's teeth over the bore line's own plane; `up` -1 hangs them underneath."""
    w = 11.75
    tooth = across([(-w + 2.4, v + 3.4 * up), (-w, v + 1.0 * up), (-w, v - .2 * up), (-w + 2.6, v - 2.8 * up),
                    (w - 2.6, v - 2.8 * up), (w, v - .2 * up), (w, v + 1.0 * up), (w - 2.4, v + 3.4 * up)], u0, u0 + LUG)
    finish(tooth, m, .35)
    hs.linear_array(tooth, int((u1 - u0 - LUG) / PITCH) + 1, (-PITCH * P, 0, 0))


# ---------------------------------------------------------------- the gun
def receiver():
    """The upper: one long extrusion, narrow on top, stepping out over the bolt, as FN's is."""
    shell = across(both([(12, 97.5), (TOP - 2.5, 99), (TOP, 102), (TOP, 127.5), (LOW_HALF, 131.5), (LOW_HALF, 164),
                         (LOW_HALF - 2, 169), (LOW_HALF - 6, 172)]), 436, 905)
    # The nose: the lower half runs on under the gas block.
    keep(shell, side([(474, 90), (906, 90), (906, 180), (438, 180), (436, 176), (436, 134), (438, 131.6), (474, 131.6)], 90))
    carve(shell, hs.cyl_x("bore", 16.4 * P, X(520), X(426), 40, Z(155)))
    for s in (-1, 1):
        # The charging handle runs in a slot in both flanks, with its takedown notch.
        carve(shell, side(rounded(642, 118.5, 206, 11.5, 3), 9, TOP * s))
        carve(shell, hs.cyl_y("notch", 7.6 * P, 9 * P, (X(722), TOP * s * P, Z(118.5)), 24))
        # Extrusion lines, full length.
        groove(shell, [(470, 107.6), (906, 107.6)], TOP * s, 1.5, 1.1)
        groove(shell, [(604, 138.2), (906, 138.2)], LOW_HALF * s, 1.5, 1.0)
    # Ejection port, right side.
    carve(shell, side(rounded(690, 146, 104, 23, 2.4), 9, -LOW_HALF))
    finish(shell, "Receiver", 1.1)
    panel(684, 146, 92, 19, 1.6, "Steel", .4, -18.6, 2)
    if high:
        panel(660, 141, 20, 5, 1.2, "Void", .1, -19.2, 1)            # extractor
        boss(664, 141, -19.8, 1.6, 1.2, "Steel", .2, 16)
    profile([(744, 133), (757, 137), (757, 155), (744, 159)], 6, "Lower", .8, -24)      # deflector
    # Gas block and regulator, standing on the nose.
    panel(463, 118, 24, 24, 21, "Fastener", .8, 0, 3)
    gas = hs.lathe_x("gas", [(X(u), r * P) for u, r in [(470, 7.6), (452, 7.6), (451, 9), (445, 9), (444, 7), (440, 7), (439, 5.8)]], 26)
    gas.location.z = Z(113)
    finish(gas, "Steel", .3)
    boss(448, 105, 0, 2.6, 13, "Steel", .4, 12)
    # Top rail, bolted: 38 teeth.
    panel(688, 96.3, 430, 5, 15.5, "Rail", .3)
    lugs(475, 903, 92.6)
    if high:
        for u in range(505, 900, 56):
            finish(hs.cyl_z("bolt", 2.6 * P, 1 * P, (X(u), 0, Z(90.3)), 16), "Fastener", .3)
    # Barrel extension bolts under a pill-shaped cover, both sides.
    for s in (-1, 1):
        panel(585, 154, 66, 15, 3.6, "Lower", .9, (LOW_HALF + .8) * s, 7.4)
        for u in (564, 585, 606):
            screw(u, 154, (LOW_HALF + 2.8) * s, 3.4)
        for u, v in [(877, 151), (893, 151), (846, 155)]:
            screw(u, v, LOW_HALF * s, 2.6)
        for u in (640, 742, 800):
            pin(u, 168, (LOW_HALF - 1) * s, 1.8)
    # Left flank: the side rail is off, its three holes left open, room for the thumb.
    if high:
        for u in (462, 494, 526):
            boss(u, 152, LOW_HALF, 3.0, 2.4, "Void", 0, 24)
            boss(u, 152, LOW_HALF - .4, 2.3, 1.2, "Fastener", .3, 20)
    # Right flank: side rail, for the light.
    panel(494, 152, 104, 13, 4, "Rail", .4, -LOW_HALF - 1.4)
    tooth = finish(hs.box("tooth", (LUG * P, 3.6 * P, 23.5 * P), (X(447), (-LOW_HALF - 5) * P, Z(152))), "Rail", .6)
    hs.linear_array(tooth, 9, (-PITCH * P, 0, 0))
    # Bottom rail.
    panel(515, 174.5, 154, 6, 15.5, "Rail", .3)
    lugs(440, 592, 179, -1)
    if high:
        engraving()


def engraving():
    s = LOW_HALF + .02
    mark(862, 162.5, s, "SCAR-UH", 8)
    mark(818, 162.5, s, "CAL .50 BW", 5.6)
    mark(690, 162.5, s, "UH 0002417", 5.6)
    uid(729, 158.5, s)
    mark(836, 162.5, -s, "CAL .50 BEOWULF", 5.6)
    # Somebody has kept count, with the point of a knife.
    rnd = random.Random(11)
    u = 770.
    for k in range(13):
        five = k % 5 == 4
        a = Vector((u - (21 if five else 0) + rnd.uniform(-.6, .6), 142.2 + rnd.uniform(-.9, .9)))
        b = Vector((u - (1 if five else 0) + rnd.uniform(-1.3, 1.3), 153.6 + rnd.uniform(-1.2, 1.2)))
        d = (b - a).normalized()
        n = Vector((-d.y, d.x)) * rnd.uniform(.42, .62)
        profile([(a.x, a.y), (a.x + n.x + d.x * 2, a.y + n.y + d.y * 2), (b.x + n.x * .8, b.y + n.y * .8), (b.x + d.x, b.y + d.y),
                 (b.x - n.x * .8, b.y - n.y * .8), (a.x - n.x + d.x * 2, a.y - n.y + d.y * 2)], .24, "Scribe", 0, s)
        u += 8 if five else 5


def uid(u, v, y, n=10, cell=.78):
    """The square data-matrix mark every issued receiver carries."""
    rnd = random.Random(417)
    for i in range(n):
        for j in range(n):
            if i == 0 or j == n - 1 or (i == n - 1 and j % 2) or (j == 0 and i % 2 == 0) or (0 < i < n - 1 and rnd.random() < .5):
                panel(u + (i - n / 2) * cell, v + (j - n / 2) * cell, cell, cell, .2, "Engrave", 0, y)


def suppressor():
    """A .50 can: locking ring, a fluted tube with its weld beads, a wrench-cut front cap."""
    tube(424, 442, 155, 12, "Steel", .4, 24)                      # the barrel's shoulder in the nose
    body = hs.lathe_x("can", [(X(u), r * P) for u, r in [
        (434, 17.5), (433, 19.6), (419, 19.6), (418, 18.4), (414, 18.4), (413, 21.8), (300, 21.8), (299, 21.0), (297.6, 21.0),
        (296.6, 22.2), (274, 22.2), (MUZZLE_U, 18.6)]], 44 if high else 56)
    carve(body, hs.cyl_x("crown", 10 * P, X(282), X(260), 28, Z(155)))
    for k in range(6):
        a = k * PI / 3
        notch = hs.box("wrench", (7 * P, 7 * P, 7 * P), (0, 0, 0))
        notch.rotation_euler = (a, 0, 0)
        notch.location = (X(269), 19.6 * P * -math.sin(a), Z(155) + 19.6 * P * math.cos(a))
        carve(body, notch, "Can")
    if high:
        for k in range(10):
            a = (k + .5) * PI / 5
            flute = hs.loft("flute", [((X(u), 24.6 * P * -math.sin(a), Z(155) + 24.6 * P * math.cos(a)), (0, 1, 0), (0, 0, 1), r * P, r * P)
                                      for u, r in ((398, .4), (392, 3.6), (326, 3.6), (320, .4))], 20, 2)
            carve(body, flute, "Can")
    finish(body, "Can", .5)
    if high:
        # Ratchet teeth, the ring's knurl, the weld beads.
        tooth = hs.box("ratchet", (3 * P, 1.7 * P, 1.6 * P), (X(415.8), 0, Z(155) + 18.8 * P))
        finish(tooth, "Can", .25)
        hs.radial_array(tooth, 30, X(415.8), (0, Z(155)))
        grip_ = hs.box("knurl", (11 * P, 1.1 * P, 1.3 * P), (X(426), 0, Z(155) + 19.7 * P))
        finish(grip_, "Can", .25)
        hs.radial_array(grip_, 48, X(426), (0, Z(155)))
        for u in (411, 303):
            bead = hs.box("bead", (2.6 * P, 1.9 * P, 1.1 * P), (X(u), 0, Z(155) + 21.8 * P))
            finish(bead, "Can", .5)
            hs.radial_array(bead, 74, X(u), (0, Z(155)))
        for msg, u in (("CAL .50 / 12.7", 312), ("SN 0417", 404)):
            for i, ch in enumerate(msg):
                if ch == " ":
                    continue
                a = math.radians(62 - i * 6.4)
                t = mark(u, 155, 0, ch, 5)
                t.rotation_euler = (PI / 2 + a - PI / 2 + PI / 2, 0, PI)
                t.location = (X(u), 21.75 * P * math.cos(a - PI / 2 + PI / 2), Z(155) + 21.75 * P * math.sin(a))
    tube(276, 283, 155, 9.9, "Void", 0, 24)


def foregrip():
    """A stubby vertical grip clamped on the bottom rail, ribbed, taped at the root."""
    panel(527.5, 184, 40, 9, 26, "Polymer", .9, 0, 3)
    for s in (-1, 1):
        panel(527.5, 180.5, 36, 9, 4, "Polymer", .9, 12.6 * s, 2.5)
    boss(516, 184.5, 13.6, 3.4, 3, "Fastener", .5, 14)
    boss(539, 184.5, -13.6, 3.4, 3, "Fastener", .5, 14)
    at = lambda v: X(527.5) - .0065 * (Z(188) - Z(v)) / .067
    stem = [((at(v), 0, Z(v)), (1, 0, 0), (0, 1, 0), a * P, b * P) for v, a, b in
            [(187, 18.4, 13.6), (194, 17.6, 13.8), (214, 16.8, 13.6), (240, 17.4, 14.2), (249, 19, 15.2), (256, 19, 15.2), (258.5, 17.6, 14)]]
    finish(hs.loft("stem", stem, 36 if high else 14, 2.6), "Checker", .5 if high else 0)
    if high:
        for i in range(10):
            v = 199 + i * 4.6
            ring = [((at(vv), 0, Z(vv)), (1, 0, 0), (0, 1, 0), r * P * 1.22, r * P) for vv, r in ((v - .9, 14.0), (v - .5, 14.7), (v + .5, 14.7), (v + .9, 14.0))]
            finish(hs.loft("rib", ring, 40, 2.6), "Polymer", 0)
        finish(hs.cyl_z("cap", 8 * P, 2 * P, (at(259), 0, Z(259)), 28), "Fastener", .5)


def lower():
    """The Fenrir's lower at its real width: a flared mouth, fenced controls, a guard a glove fits in."""
    well = side("lower", 37)
    for s in (-1, 1):
        # The magazine well's side is milled back a millimetre inside its rim.
        carve(well, side([(624, 201), (629, 197), (697, 197), (702, 202), (702, 226), (698, 230), (690, 230), (624, 220)], 2.4, 18.5 * s), "Lower")
        carve(well, side(rounded(842, 188, 78, 19, 5), 1.8, 18.5 * s), "Lower")
        groove(well, [(594, 173.5), (897, 173.5)], 18.5 * s, 1.1, .9)
    finish(well, "Lower", 1.2)
    profile([(609, 235), (730, 253), (731, 263), (610, 245)], 42, "Lower", 1.0)       # the mouth's rim
    profile("grip", 30, "Polymer", 2.8)
    if high:
        for s in (-1, 1):
            profile([(824, 262), (846, 256), (854, 264), (899, 331), (866, 340), (854, 328)], 1.4, "Checker", .6, 15.0 * s)
    profile([(849, 354), (912, 340), (916, 346), (915, 349), (853, 361), (847, 358)], 31, "Polymer", .8)
    # Trigger guard: a thin bow, one pin at each end. The trigger is flat faced, polished by use.
    profile([(722, 214), (734, 218), (729, 227), (729, 258), (736, 263.5), (799, 264.5), (806, 256), (810, 264), (804, 269.5), (726, 268.5)],
            14, "Lower", .8)
    profile([(766, 219), (781, 218), (783, 229), (778, 246), (774.5, 256), (770.5, 255), (771.5, 240)], 7.5, "Steel", .7)
    for s in (-1, 1):
        for u, v, r in [(604, 179, 3.2), (886, 181, 3.2)]:
            boss(u, v, 18.6 * s, r + 1.2, 1.6, "Fastener", .4, 18)
        for u, v in [(752, 187), (776, 183), (826, 206), (612, 206)]:
            pin(u, v, 18.5 * s)
        # Selector: a drum and a short lever.
        boss(804, 194, 19.6 * s, 8, 3.4, "Fastener", .5, 20)
        profile([(800, 189.5), (806, 188.5), (825, 190.5), (828, 194), (825, 197.5), (806, 199.5), (800, 198.5)], 4, "Fastener", .9, 22.4 * s)
        # Magazine release, in its fence.
        fence = side(rounded(722, 206, 26, 27, 5), 5.4, 19.6 * s)
        carve(fence, side(rounded(722, 206, 19.6, 20.6, 3), 12, 19.6 * s), "Lower")
        finish(fence, "Lower", .8)
        panel(722, 206, 17, 18, 5, "Fastener", .7, 20.2 * s, 3)
        if high:
            for i in range(5):
                panel(722, 199.4 + i * 3.3, 13, 1.2, 1, "Void", .1, 22.6 * s)
        # Bolt catch: a ribbed paddle on its pin.
        profile([(640, 180), (650, 176.5), (690, 176.5), (693, 180), (693, 187), (688, 190), (664, 190), (656, 186), (642, 186)], 3.6, "Fastener", .8, 20 * s)
        if high:
            for i in range(6):
                panel(669 + 3.7 * i, 183.2, 1.3, 9, .9, "Void", .1, 21.8 * s)
    if high:
        for s in (-1, 1):
            for msg, u, v in (("S", 830, 202.5), ("1", 805, 184.5), ("A", 787, 191)):
                mark(u, v, 18.55 * s, msg, 6, "Label")
        mark(676, 212, 17.35, "HATI", 9.5, "Label")
        mark(676, 218.6, 17.35, "SCAR-UH PDW", 4.2, "Label")
        moon(646, 208.6, 17.35)
        mark(640, 212, -17.35, "HATI", 9.5, "Label")


def moon(u, v, y, r=5):
    """The wolf Hati runs down the moon: a crescent the size of a proof mark."""
    k = 26
    pts = [(u + r * math.cos(t), v + r * math.sin(t)) for t in [PI * (.30 + 1.4 * i / k) for i in range(k + 1)]]
    q = Vector((u + r * .62, v))
    a0, a1 = [math.atan2(p[1] - q.y, p[0] - q.x) % (2 * PI) for p in (pts[-1], pts[0])]
    r2 = (Vector(pts[0]) - q).length
    pts += [(q.x + r2 * math.cos(a0 + (a1 - a0) * i / k), q.y + r2 * math.sin(a0 + (a1 - a0) * i / k)) for i in range(1, k)]
    profile(pts, .13, "Label", 0, y)


BUTT = -74       # the stock run in on its rods, one notch out


def stock():
    """FN's own SC stock: a round-shouldered cap behind the receiver, two flat bars, a ribbed polymer butt."""
    cap = [(X(u), Z(t), Z(b), w * P) for u, t, b, w in [(906, 99, 163, 21), (925, 99, 163, 21), (952, 102, 162, 20.6), (974, 107, 159, 19.4),
                                                        (990, 112, 157, 17.6), (999, 117, 154, 15), (1004, 122, 150, 12), (1006, 127, 146, 8)]]
    finish(hs.loft_x("cap", cap, 48 if high else 20, 3.4), "Receiver", 0)
    panel(909, 138, 9, 74, 45, "Lower", .9, 0, 4)
    for s in (-1, 1):
        # Hinge knuckle, bar housing, the bar and its index notches.
        panel(922, 170, 38, 14, 11, "Lower", .9, 16.6 * s, 3)
        panel(1010, 170, 150, 9, 5.4, "Steel", .7, 17 * s, 1.5)
        if high:
            panel(1010, 170, 134, 2.6, .8, "Void", .2, 19.7 * s, 1)
            for i in range(6):
                panel(964 + i * 16, 175, 4.4, 2.4, 7, "Void", .2, 17 * s)
        for v in (112, 164):
            screw(909, v, 22.6 * s, 2.8)
        boss(913, 151, 22.4 * s, 4.4, 3, "Fastener", .5, 16)
    profile([(934, 176), (944, 176), (950, 203), (946, 210), (939, 208)], 7, "Fastener", 1.0)       # release paddle
    at = lambda pts: [(u + BUTT, v) for u, v in pts]
    butt = side(at([(1106, 124), (1113, 113), (1124, 108), (1170, 107), (1177, 113), (1181, 246), (1174, 256), (1120, 252), (1107, 240)]), 34)
    ribs = [[(1119, v + 12), (1167, v - 5), (1167, v + 11), (1119, v + 28)] for v in (126, 153, 180, 207)]
    for s in (-1, 1):
        for rib in ribs:
            carve(butt, side(at(rib), 14, 17 * s), "Polymer")
        carve(butt, hs.box("bar", (60 * P, 7 * P, 11 * P), (X(1108 + BUTT), 17 * s * P, Z(170))))
        screw(1113 + BUTT, 151, 17 * s, 2.8)
        screw(1113 + BUTT, 189, 17 * s, 2.8)
    finish(butt, "Polymer", 1.6)
    finish(side(at([(1175, 106), (1187, 109), (1192, 118), (1195, 244), (1188, 257), (1173, 259)]), 36), "Rubber", 2.0)
    if high:
        for j in range(17):
            panel(1193 + BUTT, 117 + j * 7.6, 5, 3.4, 34, "Rubber", .7)
    # Quick-detach sling loop on the hinge block.
    boss(928, 187, 15, 5.6, 7, "Steel", .5, 18)
    loop = [(X(u), y * P, Z(v)) for u, v, y in [(923, 188, 19.5), (919, 199, 21), (924, 208, 21.5), (932, 208, 21.5), (937, 199, 21), (933, 188, 19.5)]]
    finish(hs.tube_path("loop", loop, 1.35 * P), "Steel", 0)


def magazine():
    profile("mag", 31, "Magazine", 1.6)
    for s in (-1, 1):
        for i in range(3):
            # Pressed ribs, as in stamped steel.
            c = 641 + i * 28
            pts = [(c - 4, 264 + i * 3.6), (c + 4, 265 + i * 3.6), (c + 5, 333 + i * 4.4), (c - 3, 332 + i * 4.4)]
            profile(pts, 2.6, "Magazine", 1.1, 15.2 * s)
        if high:
            for i in range(5):
                boss(629, 268 + i * 12.5, 15.6 * s, 1.7, .8, "Void", 0, 14)
                boss(629, 268 + i * 12.5, 15.4 * s, 1.5, .9, "Brass", 0, 14)
    if high:
        # A turn of cloth tape with a number on it.
        profile([(623, 312), (717, 325), (717, 340), (623, 327)], 32.6, "Tape", .3)
        t = mark(658, 330, 16.4, "3", 13, "Label")
        t.rotation_euler = (PI / 2, math.radians(8), PI)
    profile("floor", 35, "Polymer", 1.0)
    # A pull loop on the floorplate.
    profile([(648, 356), (693, 363), (688, 380), (680, 385), (662, 382), (653, 375)], 8, "Rubber", 1.6)


def slide():
    """The charging handle: a bar in the slot, a stem, a knurled knob canted back."""
    for s in (1, -1):
        panel(592, 118.5, 100, 9.6, 3, "Steel", .4, 17.6 * s, 2)
    boss(551, 118.5, 25, 4.6, 14, "Fastener", .5, 16)
    knob = hs.lathe_x("knob", [(x * P, r * P) for x, r in [(0, 5.6), (2, 7.4), (20, 8.0), (23, 6.6), (24, 4)]], 24)
    knob.rotation_euler = (0, 0, PI / 2 + .20)
    knob.location = (X(551), 31 * P, Z(118.5))
    finish(knob, "Fastener", .5)
    if high:
        for i in range(6):
            ring = hs.lathe_x("ring", [((4 + i * 2.8) * P, 7.7 * P), ((4.5 + i * 2.8) * P, 8.35 * P), ((5.5 + i * 2.8) * P, 8.35 * P), ((6 + i * 2.8) * P, 7.7 * P)], 40)
            ring.rotation_euler, ring.location = knob.rotation_euler, knob.location
            finish(ring, "Fastener", .1)


def riser():
    """A machined aluminium riser, two throw levers. 109 mm over the bore: head up, night vision down."""
    truss = side([(694, 91.5), (800, 91.5), (800, 87), (794, 71), (700, 71), (694, 86)], 25)
    for u in (717, 747, 777):
        carve(truss, side(rounded(u, 80, 21, 9.5, 3), 80), "Lower")
    finish(truss, "Lower", .8)
    for s in (-1, 1):
        panel(747, 93.4, 106, 7, 4, "Lower", .7, 13.8 * s, 2)
    for u in (714, 780):
        boss(u, 92.5, 17.6, 5.2, 5, "Fastener", .6, 18)
        profile([(u - 4, 89.5), (u + 16, 90.4), (u + 21, 92.5), (u + 16, 95), (u - 4, 95.5)], 2.8, "Fastener", .7, 20)
        boss(u, 92.5, -16.8, 4.4, 3, "Fastener", .5, 6)


WIN = (23, 15, 17)          # the window: half width, above and below the sight line


def hood_ring(k, u0, u1):
    """The window with its corners cut, `k` units outside the glass."""
    w, t, b, c = WIN[0] + k, SIGHT_V - WIN[1] - k, SIGHT_V + WIN[2] + k, 5.5 + k * .5
    return across([(-w, t + c), (-w + c, t), (w - c, t), (w, t + c), (w, b), (-w, b)], u0, u1)


def sight():
    """A holographic sight with a fire-control core: window, armoured hood, and the sensor pod that counts for it."""
    riser()
    finish(across(both([(24, 56), (28, 59.5), (28, 69), (25.5, 72)]), 688, 800), "Optic", 1.0)
    groove_y = 28
    if high:
        for s in (-1, 1):
            panel(744, 64.4, 108, 1.1, .8, "Void", 0, groove_y * s)
            for u in (696, 744, 792):
                screw(u, 68.6, groove_y * s, 1.9)
    # Battery, across the front, its cap on a lanyard.
    boss(684, 64.5, 0, 8.4, 47, "Optic", .7, 22)
    boss(684, 64.5, 26, 9.4, 7, "Fastener", .6, 22)
    if high:
        for k in range(20):
            a = k * PI / 10
            boss(684 + 9.4 * math.cos(a), 64.5 + 9.4 * math.sin(a), 26, .8, 6, "Void", 0, 6)
        panel(684, 64.5, 11, 1.9, 1, "Void", 0, 29.4)
    # Hood: bent plate, three millimetres, its front edge raked.
    hood = hood_ring(3.6, 664, 748)
    keep(hood, side([(690, 0), (692, 15), (704, 56), (748, 56), (748, 0)], 120))
    carve(hood, hood_ring(.4, 640, 770), "Lower")
    finish(hood, "Optic", .8)
    for s in (-1, 1):
        # The ears that bolt it down, and a rib pressed along each cheek.
        panel(728, 55, 34, 13, 3, "Optic", .8, 28 * s, 4)
        screw(719, 56, 29.6 * s, 3.0)
        screw(737, 56, 29.6 * s, 3.0)
        panel(725, 34, 32, 3, 1.4, "Optic", .5, 26.8 * s, 1.4)
    # The glass block in its frame, matt behind: nothing bright between the eye and the target.
    frame = hood_ring(.6, 740, 747)
    carve(frame, hood_ring(-1.0, 730, 760), "Void")
    finish(frame, "Rubber", .4)
    front = hood_ring(.6, 708, 713)
    carve(front, hood_ring(-1.0, 700, 720), "Void")
    finish(front, "Fastener", .3)
    # Sensor pod on the right cheek: range finder and thermal eye, cabled to the base.
    panel(716, 44, 42, 22, 12, "Optic", 1.0, -33, 3)
    for v, r in ((38.6, 4.6), (50, 3.4)):
        tube(691.5, 697, v, r, "Fastener", .4, 20, -33.5)
        tube(691, 692, v, r * .74, "Glass", 0, 18, -33.5)
    for u in (701, 731):
        screw(u, 36.5, -38.8, 1.9)
    wire = [(X(u), y * P, Z(v)) for u, v, y in [(737, 47, -34), (745, 48, -34.5), (750, 55, -32), (751, 63, -28.4)]]
    finish(hs.tube_path("lead", wire, 1.5 * P), "Rubber", 0)
    # Rear deck: two brightness keys, a guarded mode key, the lamp's window.
    panel(774, 55.6, 44, 3, 40, "Lower", .7, 0, 1)
    for y in (-12, 12):
        panel(783, 53.6, 11, 2.4, 12, "Rubber", .8, y, 1)
        if high:
            panel(783, 52.3, 1.2, .4, 6, "Label", 0, y)
            if y > 0:
                panel(783, 52.3, 6, .4, 1.2, "Label", 0, y)
    panel(800.4, 64, 1.6, 6.4, 33, "Void", .2)
    if high:
        mark(772, 62.2, groove_y + .02, "HLS-9 FCS", 4.6, "Label")
        panel(716, 47, 19, 10, .3, "Label", 0, -39.1)
        for i, w in enumerate((15, 12, 14)):
            panel(716, 44 + i * 2.7, w, 1, .3, "Void", 0, -39.3)


def laser_box():
    """An IR pointer and illuminator on the top rail, low enough to stay out of the glass; its lead runs to a tape switch."""
    finish(across(both([(20, 77), (23, 79.5), (23, 87.5), (20, 90)]), 480, 552), "Laser", 1.2)
    finish(across(both([(16, 74.2), (17.5, 76), (17.5, 78)]), 492, 548), "Laser", .8)
    panel(538, 73.6, 11, 2.6, 13, "Rubber", .9, 3, 2)                 # fire button
    for y, r in ((-12.5, 6.4), (1.5, 4.6), (13, 5.4)):
        tube(474.5, 481, 83, r, "Fastener", .5, 20, y)
        tube(474, 475, 83, r * .74, "Glass", 0, 18, y)
    tube(551, 556, 83.5, 6, "Fastener", .5, 18, -12)                  # battery cap
    for s in (-1, 1):
        boss(498, 84, 23.6 * s, 3.6, 3, "Fastener", .5, 12)
        panel(516, 91.6, 34, 6, 5, "Fastener", .6, 13.8 * s, 2)
    if high:
        for u in (506, 530):
            boss(u, 84, 23, 1.6, 1.4, "Fastener", .2, 14)
        # The warning label every one of them carries.
        panel(516, 73.95, 22, .3, 20, "Label", 0, -3)
        for i, w in enumerate((16, 13, 17, 11)):
            panel(509 + i * 4.4, 73.75, 1.3, .3, w, "Void", 0, -3)
    # The lead: out of the back, down behind the shoulder, taped to the flank, to the pad under the thumb.
    pts = [(X(u), y * P, Z(v)) for u, v, y in [(552, 86, 11), (561, 88, 15), (568, 95, 20), (567, 103, 21.2), (556, 109, 21.4), (532, 111, 21.6)]]
    finish(hs.tube_path("lead", pts, 1.45 * P), "Rubber", 0)
    panel(500, 114, 58, 11, 4, "Rubber", 1.2, TOP + 1.6, 3)
    if high:
        for i in range(9):
            panel(480 + i * 5, 114, 1.3, 7, 1, "Void", .1, TOP + 3.6)
    for u in (476, 545):
        profile([(u - 5.5, 98.6), (u + 5.5, 98.6), (u + 5.5, 126), (u - 5.5, 126)], 5.6 if u < 500 else 4.8, "Tape", .5, TOP + 1.2)


def light():
    """A white light on the right rail: head, body, tail cap."""
    lamp = hs.lathe_x("torch", [(X(u), r * P) for u, r in [
        (546, 8.6), (531, 9), (530, 9.8), (520, 9.8), (519, 9), (478, 9), (468, 12.6), (446, 13.6), (445, 12.4), (443, 12.4), (442, 13.6), (436, 13.6)]], 30)
    lamp.location = (0, -42 * P, Z(149))
    carve(lamp, hs.cyl_x("cup", 11 * P, X(441), X(430), 24, Z(149), -42 * P))
    finish(lamp, "Fastener", .5)
    tube(439.6, 441, 149, 10.8, "Glass", 0, 20, -42)
    panel(500, 151, 34, 13, 8, "Fastener", .7, -32, 2)
    if high:
        for i in range(12):
            tube(483 + i * 2.6, 484.2 + i * 2.6, 149, 9.5, "Fastener", .2, 36, -42)


def lamp():
    """Four pips on the sight's back plate: the magazine's state, lit by the game."""
    for y in (-11.5, -3.9, 3.9, 11.5):
        panel(801.4, 64, .8, 2.6, 5, "Lamp", .1, y)


GROUPS = ((receiver, suppressor, foregrip, lower, sight, laser_box, light), (stock,), (slide,), (magazine,), (lamp,))


def build(detail):
    global high
    high = detail == hs.HIGH
    hs.set_detail(detail)
    objects = []
    for i, builders in enumerate(GROUPS):
        for builder in builders:
            n = len(hs.PARTS)
            builder()
            if "--count" in sys.argv:
                dg = bpy.context.evaluated_depsgraph_get()
                tris = sum(len(f.vertices) - 2 for o in hs.PARTS[n:] if o.type == "MESH" for f in o.evaluated_get(dg).to_mesh().polygons)
                print("  ", builder.__name__, tris)
        ob = hs.join_parts("piece")
        tag = ob.data.attributes.new("part_id", "INT", "FACE")
        tag.data.foreach_set("value", [i] * len(ob.data.polygons))
        ob.location.y += i * SPREAD
        objects.append(ob)
        print("Hati", detail["name"], parts[i], bake.tri_count(ob), "tris", flush=True)
    hs.PARTS.extend(objects)
    ob = hs.join_parts(detail["name"])
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    print("Hati", detail["name"], bake.tri_count(ob), "tris", flush=True)
    return ob


def split(low):
    out = []
    for i, name in enumerate(parts):
        o = low.copy()
        o.data = low.data.copy()
        o.name = name
        hs.link(o)
        bm = bmesh.new()
        bm.from_mesh(o.data)
        layer = bm.faces.layers.int["part_id"]
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if f[layer] != i], context="FACES")
        bm.to_mesh(o.data)
        bm.free()
        o.data.attributes.remove(o.data.attributes["part_id"])
        o.location.y -= i * SPREAD
        out.append(o)
    bpy.data.objects.remove(low, do_unlink=True)
    # The glass and the hologram get their own shaders in game.
    for name, u, m in (("lens", 710, "Glass"), ("holo", 743, "Lamp")):
        ob = hood_ring(-.6, u, u + 1)
        ob.name = name
        ob.data.materials.append(M[m])
        out.append(ob)
    bpy.ops.object.select_all(action="DESELECT")
    for ob in out:
        ob.select_set(True)
    bpy.context.view_layer.objects.active = out[0]
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    return out


# ---------------------------------------------------------------- studio
def studio(quick):
    for ob in scene.objects:
        if ob.name in ("lens", "holo"):
            ob.hide_render = True
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 8 if quick else 48
    scene.cycles.use_denoising = True
    scene.view_settings.look = "AgX - Medium High Contrast"
    scene.world = bpy.data.worlds.new("studio")
    scene.world.node_tree.nodes["Background"].inputs["Color"].default_value = (.040, .043, .047, 1)
    aim = Vector((.05, 0, -.03))
    for p, power, size, sy, c in [((.4, 1, 1.1), 24, 1.6, .5, (.93, .96, 1)), ((0, -.6, .6), 34, 1.6, .23, (.7, .82, 1)),
                                  ((-.9, .4, .18), 7, .8, .25, (1, .84, .68)), ((1.1, .45, -.28), 7, .7, .3, (1, .87, .72)),
                                  ((-.1, 1, -.4), 4, 1.4, .1, (.7, .78, .9))]:
        ld = bpy.data.lights.new("strip", "AREA")
        ld.shape, ld.energy, ld.size, ld.size_y, ld.color = "RECTANGLE", power, size, sy, c
        light_ = hs.link(bpy.data.objects.new("strip", ld))
        light_.location = p
        light_.rotation_euler = (aim - Vector(p)).to_track_quat("-Z", "Y").to_euler()
    cam = hs.link(bpy.data.objects.new("studio", bpy.data.cameras.new("studio")))
    cam.data.clip_start = .01
    scene.camera = cam
    scene.render.resolution_percentage = 62 if quick else 100
    shots = {"side": ((.045, 2, -.036), (.045, 0, -.036), 0, 1000 * P, 1920, 800),
             "right": ((.045, -2, -.036), (.045, 0, -.036), 0, 1000 * P, 1920, 800),
             "beauty": ((1.02, 1.12, .40), (.055, 0, -.02), 66, 0, 1920, 960),
             "beauty_right": ((.95, -1.12, .30), (.055, 0, -.02), 66, 0, 1920, 960),
             "rear": ((-.52, .46, .30), (.10, 0, .01), 40, 0, 1920, 1080),
             "sight": ((-.24, .15, .20), (.06, 0, .085), 48, 0, 1600, 1000),
             "muzzle": ((.72, .34, .14), (.33, 0, 0), 55, 0, 1600, 900),
             "flank": ((.05, .46, .10), (.05, 0, .0), 40, 0, 1600, 900),
             "port": ((.02, -.46, .10), (.06, 0, .02), 45, 0, 1600, 900),
             "aim": ((-.205, 0, Z(SIGHT_V)), (1, 0, Z(SIGHT_V)), 38, 0, 1280, 720)}
    for key in VIEWS:
        pos, target, lens, ortho, w, h = shots[key]
        cam.data.type = "ORTHO" if ortho else "PERSP"
        if ortho:
            cam.data.ortho_scale = ortho
        else:
            cam.data.lens = lens
        cam.location = pos
        cam.rotation_euler = (Vector(target) - Vector(pos)).to_track_quat("-Z", "Y").to_euler()
        scene.render.resolution_x, scene.render.resolution_y = w, h
        scene.render.filepath = os.path.join(SHOTS, "hati_" + key + ".png")
        bpy.ops.render.render(write_still=True)


def closeup(centre, normal, name):
    """Texture goes to what the player sees: the back and top of the sight, with his eye 13 cm behind it, then the
    top and left of the gun. The right side and the underneath only show in a reload."""
    if centre.z > Z(94) and centre.x < X(560):
        if normal.x < -.3:
            return 2.3
        return 1.5 if normal.z > .3 or abs(centre.y) < 17 * .0009 else 1.
    if normal.y < -.6:
        return .74
    if normal.z < -.6:
        return .55
    return 1.25 if normal.z > .5 or normal.x < -.5 else 1.


if "--render" in sys.argv:
    bpy.ops.import_scene.gltf(filepath=OUT)
    studio("--quick" in sys.argv)
elif "--preview" in sys.argv:
    split(build(hs.HIGH if "--high" in sys.argv else hs.LOW))
    studio(True)
else:
    hi = build(hs.HIGH)
    lo = build(hs.LOW)
    bake.unwrap(lo, boost={"Receiver": 1.2, "Optic": 1.25, "Laser": 1.2, "Void": .4, "Steel": .9, "Polymer": .85, "Checker": .8},
                angle_deg=38, margin=.0014, closeup=closeup)
    bake.bake_maps(hi, lo, mats, int(option("--size", "4096")), MAPS, SPREAD, cage=.0009, ray=.0032)
    bpy.data.objects.remove(hi, do_unlink=True)
    tex_dir = os.path.join(os.path.dirname(OUT), "textures")
    subprocess.run(["python3", os.path.join(HERE, "finish.py"), "--maps", MAPS, "--out", tex_dir], check=True)
    tex = {k: bpy.data.images.load(os.path.join(tex_dir, "hati_%s.png" % k)) for k in ("basecolor", "orm", "normal", "emission")}
    for k in ("orm", "normal"):
        tex[k].colorspace_settings.name = "Non-Color"
    bake.apply_baked_material(lo, tex, "hati", emission_strength=2.5)
    meshes = split(lo)
    for mesh in meshes:
        mesh.modifiers.new("export_faces", "TRIANGULATE")
    bake.export_gltf_many(meshes, OUT)
