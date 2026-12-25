"""The Remington 870 Police Magnum (docs/design.md 5.6c): the Bruiser's shotgun, and what you hold after a Snatch.

Owner, 2026-12-25: "turn it into a police Remington 870. Badass as you can possibly make it, like from the mean streets
of 1993 LA". It took over from the Ithaca 37.

Measured, in millimetres, on photos of real police trade-ins (they stay out of the repository):
  - both sides of a Police Magnum with rifle sights and the corncob forend (a dealer's pictures, 3.62 px a mm),
  - a second one with the two-shot magazine extension and its clamp (1.68 px a mm of a 1920 px picture),
  - a 1980s police folding stock, folded and open, on a Police Magnum with a vented heat shield (a collector's
    pictures; brought to the same scale by the receiver's two pins).
x runs from the trigger towards the muzzle, v down from the bore: the numbers below are read straight off the photos.

What the photos say. The receiver is one block of steel 33 mm wide: a round roof, flat sides, a crisp line between
them, a roof that slopes away behind, blasted and parkerized. The bow and trigger plate are black-coated aluminium, the
action bars and bolt are bright. The forend is one piece of walnut: a rail along the barrel, a scoop under it, a round
belly with 28 sawn grooves. The folding stock is workshop engineering: a steel block behind the receiver, two flat
arms bolted to its sides, a bent tube welded into each, a ribbed butt plate riveted between two ears; folded, it lies
over the receiver with the plate on top of the barrel. The spring knob behind locks it. Departments painted rack
numbers on with a stencil.
Ours: an 18.5 inch barrel, four shots in the tube and two in the extension (the six the game gives you).

From the project root, through tools/blender.sh:
  build.py [--only fp|tp]           bake and export both: assets/weapons/snatched/remington870_fp.gltf (the player's) and
                                    assets/weapons/enemy/pump.gltf (an enemy's)
  build.py --maps <dir>             where the baked maps go (kept, so finish.py can run again on its own)
  build.py --preview <dir> [--detail high|low|tp] [--views side,left,eye,rear]     flat materials, no bake (seconds)
"""
import math
import os
import sys

import bpy
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "../../_lib"))
import gunkit as g
import hardsurface as hs
from gunkit import L, MM, X, Z

bpy.ops.wm.read_factory_settings(use_empty=True)


def option(name, default):
    return sys.argv[sys.argv.index(name) + 1] if name in sys.argv else default


g.frame(0, 0, 1)                    # one "pixel" is one millimetre
TP_SHIFT = (.036, 0, .0708)         # the enemy rig holds it by the top of the grip
SIDES = (-1, 1)
HALF = 16.4                         # the receiver's half width
TUBE = 32.3                         # the magazine tube's axis under the bore
low = lambda: not g.high() and not g.tp()

g.kinds({
    "Receiver": ((.055, .057, .058), .5, .8), "Barrel": ((.045, .046, .048), .4, 1), "Tube": ((.05, .05, .052), .45, .9),
    "Guard": ((.03, .03, .031), .45, .5), "Ring": ((.24, .235, .225), .4, 1), "Bar": ((.42, .42, .42), .28, 1),
    "Bolt": ((.5, .5, .5), .2, 1), "Steel": ((.3, .3, .3), .3, 1), "Shield": ((.022, .022, .023), .5, .3),
    "Stock": ((.018, .018, .019), .42, .2), "Screw": ((.09, .088, .085), .35, 1), "Butt": ((.02, .02, .02), .7, 0),
    "Wood": ((.13, .05, .02), .42, 0), "GripWood": ((.07, .026, .012), .4, 0), "Stamp": ((.02, .02, .02), .7, .5),
    "Stencil": ((.6, .59, .55), .6, 0), "Red": ((.4, .02, .012), .5, 0), "White": ((.6, .6, .56), .5, 0), "Dark": ((.004, .004, .004), .9, 0),
})


def cutbox(u0, v0, u1, v1, y0, y1, r=0.):
    return g.solid(g.corners(u0, v0, u1, v1, r) if r else [(u0, v0), (u1, v0), (u1, v1), (u0, v1)], y1 - y0, (y0 + y1) / 2)


def mirrored(half):
    """A closed ring from its left half, (y, v) from the top centre down."""
    return half + [(-y, v) for y, v in half[::-1] if abs(y) > 1e-6]


# ---------------------------------------------------------------- receiver
def receiver():
    xs = [-36, -28, -20, -10, 0, 10, 20, 32, 46, 147, 151, 164.8, 166]
    if g.high():
        xs = sorted(set(xs) | set(np.arange(-34, 46, 2.)))
    elif g.tp():
        xs = [-36, -20, 0, 20, 46, 147, 151, 166]
    top = lambda x: float(g.curve(x, (-36, -29, -20, -10, 0, 10, 20, 32, 46, 166), (4.2, 1.6, -1.4, -4.5, -7.1, -9.3, -10.8, -11.7, -12, -12)))
    brk = lambda x: float(g.curve(x, (-36, -29, -20, -10, 0, 10, 20, 32, 46, 166), (12.3, 10, 7, 4.1, 1.7, 0, -1.4, -2.6, -3, -3)))
    n = 14 if g.high() else 5 if low() else 3
    rings = []
    for x in xs:
        t, b = top(x), brk(x)
        w = HALF - (.5 if x == 166 else 0)
        h = b - t
        r = (w * w + h * h) / (2 * h)
        half = [(w * i / n, t + r - math.sqrt(r * r - (w * i / n) ** 2)) for i in range(n)]
        if g.high():        # a crisp corner with a real radius
            half += [(w - .30, b - .42), (w - .10, b - .10), (w, b + .25)]
        else:
            half += [(w, b)]
        if x < 149:
            half += [(w, 35.4), (w - .55, 38.6), (w - 2.1, 41.4), (w - 4.4, 43.4), (0, 43.4)]
        else:               # the collar the magazine tube screws into
            half += [(w, 35.4), (w - .9, 39.6), (w - 3.4, 43.6), (w - 8, 46.6), (0, 47.6)]
        rings.append([(X(x), y * MM, Z(v)) for y, v in mirrored(half)])
    ob = g.loft(rings, "Receiver", .3)
    hs.cut(ob, g.solid([(-60, -30), (-40.7, -30), (-18, 51.4), (-60, 51.4)], 60))          # the slanted back
    hs.cut(ob, cutbox(75.4, -7.6, 149.5, 15.4, -30, 9.5, 11.4))                               # the ejection port
    if g.high():
        for s in SIDES:
            for u, r in ((40, 2.8), (-10.5, 3.3)):
                hs.cut(ob, hs.cyl_y("seat", r * MM, 1.6 * MM, (X(u), s * HALF * MM, Z(30.5)), 32))
                pin = g.pin(u, 30.5, r - .75, s * (HALF - .45), .35, "Steel", .2, 28)
                hs.cut(pin, hs.cyl_y("dimple", (r - .75) * .5 * MM, 3 * MM, (X(u), s * HALF * MM, Z(30.5)), 20))
        marks()
    g.slab([(78, 42.8), (148, 42.8), (141, 46.4), (128, 45.4), (80, 45.2)], 13, "Barrel", .4)       # the shell lifter
    g.slab([(77, 5), (150, 5), (150, 8), (77, 8)], 8, "Dark", 0, 5.8)


def marks():
    """The left side's marks: the maker's roll mark, the department's, and the rack number in stencilled paint."""
    def letters(body, u, v, size, shear=0., font="", kind="Stamp", spacing=1., width=1.):
        before = len(hs.PARTS)
        g.lettering(body, u, v, size, HALF, kind, spacing=spacing)
        c = hs.PARTS[before].data
        c.shear = shear
        if font:
            c.font = bpy.data.fonts.load(font)
        hs.PARTS[before].scale[0] *= width
    serif = "/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf"
    letters("Remington", 138.5, 29.3, 4.3, .28, serif, width=.86, spacing=.94)
    letters("870 POLICE MAGNUM", 95, 29.2, 4.2, .22, spacing=1.12)
    letters("L.A.P.D.", 20, 13.5, 5.2, spacing=1.15)
    # 77-14, cut from card: every closed shape has its bridges.
    t, h = 2.5, 13.
    seven = [[(0, 0), (7.4, 0)], [(7.4, 1.6), (4.9, 7.0)], [(4.5, 8.0), (2.9, 13)]]
    glyphs = (seven, seven, [[(1, 6.6), (5, 6.6)]], [[(3.6, 0), (3.6, 13)], [(1.3, 2.2), (2.2, 1.4)]],
              [[(4.6, 0), (.6, 7.6)], [(0, 9.3), (4.2, 9.3)], [(5.9, 4.6), (5.9, 13)], [(7.4, 9.3), (8.6, 9.3)]])
    u = 128.
    for glyph, step in zip(glyphs, (11.2, 11.2, 8.4, 8.2, 11.)):
        for line in glyph:
            g.strip([(u - a, 3.6 + b * h / 13) for a, b in line], t, .05, "Stencil", 0, HALF + .025)
        u -= step


def trigger_group():
    outer = [(-29, 48), (-22, 46), (-20, 43), (76, 43), (78.5, 46), (77, 48.8), (72, 50.2), (62, 52), (54, 56), (45, 61.4), (36, 66.4),
             (27, 70.4), (17, 73.8), (8, 75.3), (-2, 75), (-9, 73.4), (-14.5, 69.6), (-18.4, 64.5), (-20.2, 59), (-21, 55), (-24, 51.4)]
    inner = [(-2.5, 48.4), (23, 47.8), (28, 50.6), (30.6, 56.5), (29.4, 62), (25, 66.6), (17.6, 70), (8, 71.7), (-2, 71.4), (-8.6, 69.6),
             (-12.3, 65), (-12.4, 60), (-10.4, 54.6), (-7, 50.8)]
    ob = g.slab(outer, 10.6, "Guard", 1.3)
    hole = g.smooth(inner + inner[:1], 4)[:-1] if not g.tp() else inner[::2]
    hs.cut(ob, g.solid(hole, 40))
    g.slab([(-23, 42), (77, 42), (78, 46.6), (-25, 46.6)], 21, "Guard", .8)
    g.slab([(-1.5, 45), (4, 46), (-1, 52), (-3, 57), (-3.2, 61), (-2, 66), (.8, 70), (-1.6, 70.6), (-5.4, 66), (-7, 60), (-6.4, 54), (-4.6, 48)],
           7.2, "Steel", .8)
    # The safety: pushed through, its red band shows on this side. Ready to fire.
    g.pin(-15.4, 50.6, 4.4, 5.3, .9, "Guard", .4, 24)
    g.pin(-15.4, 50.6, 3.1, 5.3, 2.4, "Red", .1, 20)
    g.pin(-15.4, 50.6, 3.05, 7.7, .9, "Steel", .3, 20)
    g.pin(-15.4, 50.6, 4.4, -5.3, .9, "Guard", .4, 20)
    g.slab([(41.5, 46), (56.5, 46), (59.8, 51), (56, 54.6), (52.4, 56), (47, 52.6)], 2.6, "Steel", .6, 6.4)     # the action release


def bolt():
    ob = g.lathe([(83, 9.8), (84, 10.4), (149.6, 10.4)], 1.2, "Bolt", .3, 32)
    if g.high():
        hs.cut(ob, cutbox(138, -2.4, 160, 1.4, -14, -9.2))
    g.slab([(141, -1.6), (150, -1.6), (150, .8), (141, .8)], 2.2, "Steel", .3, -9.6)       # the extractor


# ---------------------------------------------------------------- barrel, shield, magazine
def barrel():
    g.lathe([(160, 11.7), (240, 11.4), (470, 10.9), (633, 10.7), (635.2, 10.3), (636, 9.4), (620, 9.2)], 0, "Barrel", .25, 40)
    g.lathe([(616, 9.4), (621, 9.4)], 0, "Dark", 0, 16)
    # The ramp, its blade in a dovetail, a bead somebody painted white.
    g.slab([(547, -9.5), (549, -11), (571, -14.6), (587, -17.7), (591, -20.6), (613, -20.6), (616.5, -16), (620, -11), (621, -9.5)], 9.4, "Barrel", .5)
    g.slab([(591, -19), (593.6, -27.6), (611, -27.6), (612.4, -19)], 2.8, "Barrel", .3)
    g.slab([(598, -18.6), (608, -18.6), (606.6, -21.2), (599.4, -21.2)], 10, "Steel", .2)
    g.turned([(-.8, 1.7), (.1, 1.7), (.5, 1.1)], "White", (X(593.4), 0, Z(-26)), "x", .1, 16)
    clamp()


def shield():
    """A stamped half shell standing clear of the barrel, with four rows of vents."""
    n = 56 if g.high() else 14 if low() else 8
    reach = math.radians(97)
    arc = lambda r: [(r * math.sin(a), -r * math.cos(a)) for a in np.linspace(-reach, reach, n + 1)]
    ob = g.across(arc(13.7) + arc(12.5)[::-1], 163.4, 470, "Shield", .25)
    if not g.tp():
        holes = []
        for a, lead in ((-68, 0), (-26, .5), (26, .5), (68, 0)):
            for i in range(18):
                c = hs.cyl_z("vent", 3.05 * MM, 12 * MM, (0, 0, 14 * MM), 24 if g.high() else 16)
                c.data.transform(c.matrix_world)
                c.location = (0, 0, 0)
                c.rotation_euler = (math.radians(a), 0, 0)
                c.location.x = X(177.5 + (i + lead) * 15.7)
                holes.append(c)
        bpy.ops.object.select_all(action="DESELECT")
        for c in holes:
            c.select_set(True)
        bpy.context.view_layer.objects.active = holes[0]
        bpy.ops.object.join()
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
        hs.cut(ob, holes[0])


def magazine():
    g.lathe([(160, 12.5), (450, 12.5)], TUBE, "Tube", .3, 32)
    # The barrel's ring, left in the white, with its lug; the extension's nut; two more shots.
    g.lathe([(448.4, 14.6), (449.6, 15.6), (468.6, 15.6), (469.8, 14.8)], TUBE, "Ring", .3, 36)
    g.slab([(447.6, 4), (466.7, 4), (466.7, 19), (447.6, 19)], 10.5, "Ring", .6)
    flutes = lambda x, t, r: -.55 * np.abs(np.sin(t * 34)) ** 2.5 * (.8 < x < 17.4)
    g.turned([(0, 14.8), (.8, 16.1), (17.4, 16.1), (18.6, 14.6)], "Tube", (X(470), 0, Z(TUBE)), "x", .3, 36, flutes)
    g.lathe([(486, 12.4), (612, 12.4), (613.4, 11.7), (629.6, 11.7), (632, 10.2)], TUBE, "Tube", .4, 32)


def clamp():
    n1, n2 = (30, 30) if g.high() else (6, 5) if low() else (4, 3)
    half = [(12.9 * math.sin(a), -12.9 * math.cos(a)) for a in np.radians(np.linspace(0, 128, n1))]
    half += [(8.6, 9.6), (8.6, 20.4)]
    half += [(14.4 * math.sin(a), TUBE - 14.4 * math.cos(a)) for a in np.radians(np.linspace(37, 150, n2))]
    half += [(6.6, 45.8), (6.6, 51.8), (0, 51.8)]
    g.across(mirrored(half), 570.4, 590.6, "Guard", .7)
    for s in SIDES:
        ob = g.pin(580.6, 15.6, 3.3, s * 8.6, 2, "Screw", .4, 20)
        if g.high() and s > 0:
            slot = hs.box("slot", (9 * MM, 1.4 * MM, .9 * MM), (0, 0, 0))
            slot.location, slot.rotation_euler = (X(580.6), s * 10.6 * MM, Z(15.6)), (0, .5, 0)
            hs.cut(ob, slot)
    g.turned([(0, 4.4), (2, 4.4), (2.4, 3), (6, 3), (7, 3.6), (10, 3.2)], "Screw", (X(580.6), 0, Z(61.6)), "z", .3, 16)     # sling stud


# ---------------------------------------------------------------- the forend and its bars
def forend():
    u = np.array([255.6, 256.2, 258, 262, 268, 274, 280, 430, 438, 443, 446.5, 449, 450.2])
    size = np.array([.93, .97, .995, 1, 1, 1, 1, 1, .992, .966, .925, .87, .80])
    scoop = np.array([0, 0, 0, .06, .45, .85, 1, 1, 1, 1, 1, 1, 1.])
    key = np.array([(0, 3.4), (10, 3.4), (16.4, 3.9), (18.4, 6.2), (18.8, 10.5), (18.2, 14), (16.7, 17.6), (18.0, 20.8), (20.4, 23.4), (22.1, 28), (22.7, 33.5),
                    (21.8, 40), (18.6, 46.6), (13, 51.8), (6.5, 54.9), (0, 55.7)])
    full = np.array([(0, 3.4), (10, 3.4), (17.0, 3.9), (19.4, 6.2), (20.4, 10.5), (20.9, 14), (21.3, 17.6), (21.6, 20.8), (21.9, 23.4), (22.4, 28), (22.7, 33.5),
                     (21.8, 40), (18.6, 46.6), (13, 51.8), (6.5, 54.9), (0, 55.7)])
    i = np.arange(len(key), dtype=float)
    if g.high():
        xs, t = np.unique(np.concatenate((np.arange(255.6, 450.2, .32), u))), np.linspace(0, len(key) - 1, 110)
    elif low():
        xs, t = u[[0, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12]], i[[0, 2, 3, 5, 6, 7, 8, 10, 11, 12, 13, 14, 15]]
    else:
        xs, t = u[[0, 2, 4, 6, 7, 9, 12]], i[[0, 2, 4, 6, 8, 10, 12, 14, 15]]
    # Where a groove starts follows the scoop's edge; the last ones stop short of the front.
    rings = []
    for x in xs:
        s, k = float(np.interp(x, u, size)), float(g.curve(x, u, scoop + np.arange(len(u)) * 1e-6))
        p = full + (key - full) * k
        half = [(float(g.curve(a, i, p[:, 0])) * s, 30 + (float(g.curve(a, i, p[:, 1])) - 30) * (s if a > 7 else .5 + .5 * s)) for a in t]
        half[0], half[-1] = (0., half[0][1]), (0., half[-1][1])
        lean = [(-.045 * max(v - 20, 0) if x < 262 else 0) for _, v in half]
        ring = [(X(x + d), y * MM, Z(v)) for (y, v), d in zip(half, lean)]
        rings.append(ring + [(a, -b, c) for a, b, c in ring[::-1][1:-1]])

    def sawn(p, n):
        x, v = p[:, 0] / MM, -p[:, 2] / MM
        q = (x - 283.5) / 5.02
        d = np.abs(q - np.round(q)) * 5.02
        on = (np.round(q) >= 0) & (np.round(q) <= 27)
        top_ = 21 + 2.8 * np.clip((x - 283) / 60, 0, 1)
        ends = np.clip((v - top_) / 1.6, 0, 1) * np.clip((51 - v) / 2.2, 0, 1)
        return -1.05 * MM * np.clip(1 - (d / 1.02) ** 2, 0, 1) ** .7 * np.sqrt(ends) * on * (np.abs(n[:, 1]) > .15)
    g.loft(rings, "Wood", 0, sawn)
    for s in SIDES:
        g.slab([(158, 14.5), (262, 14.5), (262, 21.5), (158, 21.5)], 2.1, "Bar", .3, s * 14.1)


# ---------------------------------------------------------------- the folding stock and the grip
def stock_block():
    ob = g.slab([(-80, -3), (-60, -3), (-33.4, .8), (-30.6, 9), (-20.2, 46), (-80, 46), (-83.4, 37), (-86.4, 27), (-88.4, 18), (-90, 9), (-89.6, 4),
                 (-85.6, -1.4)], HALF * 2 - .4, "Stock", 1.0)
    if g.high():
        hs.cut(ob, hs.cyl_z("hole", 2.9 * MM, 14 * MM, (X(-52), 0, Z(0)), 28))
        hs.cut(ob, hs.cyl_z("sink", 4.1 * MM, 2.6 * MM, (X(-52), 0, Z(-1.9)), 28))
    g.lathe([(-95, 6.2), (-86, 6.2)], 22, "Screw", .3, 24)
    k = g.knurl(1.15, .32)
    g.turned([(0, 6.4), (.5, 7.6), (1.4, 9.2), (9.6, 9.2), (10.4, 8.4)], "Screw", (X(-104.5), 0, Z(22)), "x", .25, 32,
             lambda x, t, r: k(x, t, r) if 1.6 < x < 9.4 else 0)
    g.slab([(-74.6, 45), (-75, 51), (-70, 53.4), (-37, 53.4), (-33, 50.6), (-35, 45)], 23, "Stock", .7)      # the tang the grip hangs on


def button(u, v, r, y, stand):
    """A button-head screw with a hex socket."""
    s = 1 if y > 0 else -1
    prof = [(0, r), (stand * .35, r), (stand * .75, r * .84), (stand, r * .52)]
    ob = g.turned([(-.6, r)] + prof if s > 0 else [(-a, b) for a, b in prof[::-1]] + [(.6, r)], "Screw", (X(u), y * MM, Z(v)), "y", .15, 24)
    if g.high():
        hs.cut(ob, hs.cyl_y("hex", r * .44 * MM, stand * 1.4 * MM, (X(u), (y + s * stand) * MM, Z(v)), 6))
    return ob


def struts():
    plate = [(-73.6, 8), (-72, 1.4), (-67.5, -3), (-62, -4.4), (-44, -5.6), (-22, -8.2), (-8, -6.5), (5, -5.6), (5.4, -3.4), (0, 1.4), (-14, 6.8), (-30, 13),
             (-50, 20.4), (-62, 22.8), (-68.6, 20), (-72.4, 14.6)]
    rod = [(-26, -4.4), (-20, -5.6), (0, -9.7), (20, -12.8), (40, -14.6), (80, -15.7), (120, -16.6), (160, -17.5), (200, -18.4)]
    for s in SIDES:
        y = s * 17.9
        g.slab(plate, 3.2, "Stock", .4, y)
        path = g.smooth(rod, 9) if not g.tp() else rod[::2]
        g.wire([(X(u), y * MM, Z(v)) for u, v in path], 4.2, "Stock", sides=10 if low() else 0)
        if g.high():                # the weld along the tube
            g.wire([(X(u), (y + s * 2.4) * MM, Z(v + 3.6 + .25 * math.sin(u * 2.9))) for u, v in g.smooth(rod[1:3], 3)], 1.1, "Stock")
        g.slab([(195, -22), (204, -22.6), (231, -23), (236.6, -18.6), (231, -14.2), (204, -14.4), (195, -15)], 3, "Stock", .4, s * 16.8)
        ear = g.slab([(213, -29), (244.5, -31.4), (244.8, -9), (243, -5.4), (239, -3.2), (234, -2.7), (222, -3), (217, -5), (214, -9)], 2.4, "Stock", .4,
                     s * 20.2)
        if g.high():
            for u, v in ((228.5, -8.4), (219, -19.4)):
                hs.cut(ear, hs.cyl_y("hole", 1.7 * MM, 10 * MM, (X(u), s * 20 * MM, Z(v)), 24))
        g.pin(228.6, -18.4, 3.5, s * 21.4, 1.1, "Screw", .5, 20)
        button(-61, 8.4, 5.7, s * 19.5, 4.2)
        button(-80.6, 30, 4.4, s * (HALF - .2), 3.2)


def butt_plate():
    """Ribbed hard rubber on a steel plate, lying face up over the barrel."""
    from mathutils import Vector
    a, b = Vector((X(150), 0, Z(-22.6))), Vector((X(266), 0, Z(-30.7)))
    along = (b - a).normalized()
    up = Vector((-along.z, 0, along.x))
    n = 26 if g.high() else 8 if low() else 4
    w, length = 21.6, (b - a).length / MM
    r = 19.
    outline = []
    for cu, sgn in ((length - r, 1), (r, -1)):
        for i in range(n + 1):
            t = -math.pi / 2 + math.pi * i / n
            outline.append((cu + sgn * r * math.cos(t), sgn * w * math.sin(t)))
    at = lambda s, y, h: a + along * s * MM + Vector((0, y * MM, 0)) + up * h * MM
    g.fin(hs.prism("plate", [at(s, y, 0) for s, y in outline], up * 1.8 * MM), "Stock", .3)
    g.fin(hs.prism("pad", [at(s, y, 1.8) for s, y in outline], up * 3.9 * MM), "Butt", .9)
    if g.high():
        reach = lambda s: w * math.sqrt(max(0., 1 - (max(abs(s - length / 2) - (length / 2 - r), 0) / r) ** 2)) - 3.8
        for i in range(19):
            s = length / 2 + (i - 9) * 5.75
            y = reach(s)
            if y < 2:
                continue
            g.wire([at(s, q, 5.7 - .8) for q in np.linspace(-y, y, 9)], 1.6, "Butt")
            for q in (-y, y):
                bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=10, radius=2.1 * MM, location=at(s, q, 5.7 - 1.25))
                g.fin(bpy.context.active_object, "Butt", 0)


def grip():
    v = np.array([51, 54, 58, 62, 66, 70, 73, 76, 80, 85, 90, 100, 110, 120, 126, 132, 137, 141, 143.6])
    a = np.array([-73.5, -70.6, -66.8, -65.7, -65.8, -65.9, -66.4, -67.2, -69, -72, -75.4, -82, -88, -92.8, -95, -96, -94.4, -87, -74])
    b = np.array([-33, -27.4, -24.6, -23.4, -20.2, -15, -14, -16.8, -21.4, -24.2, -25.4, -27.6, -30.2, -31.8, -31.2, -29.7, -30.6, -36.5, -47])
    w = np.array([14, 14, 13.8, 13.6, 13.4, 13.2, 13.2, 13.4, 13.8, 14.4, 14.8, 15.3, 15.8, 16.5, 16.9, 16.9, 16, 13, 8])
    vs = np.arange(51, 143.7, .8) if g.high() else v if low() else v[[0, 2, 5, 6, 8, 10, 12, 15, 17, 18]]
    at = lambda q, k: float(g.curve(q, v, k))
    rings = []
    for q in vs:
        half = at(q, w)
        beak = math.exp(-((q - 72) / 4.5) ** 2)     # the lip under the bow narrows to a point
        r = g.ring("z", Z(q), X(at(q, a)), X(at(q, b)), half * MM, half * .92 * MM, half * .80 * MM, 80 if g.high() else 20 if low() else 10)
        front = np.clip((r[:, 0] - X(-30)) / (X(-14) - X(-30)), 0, 1)
        r[:, 1] *= 1 - .45 * beak * front
        rings.append(r)
    g.loft(rings, "GripWood", .4)


BODY = [receiver, trigger_group, barrel, shield, magazine, stock_block, struts, butt_plate, grip]
GROUPS = [("body", BODY), ("pump", [forend]), ("bolt", [bolt])]


def closeup(c, n, name):
    """More texture on what faces the player: the folded stock, the receiver's left side and roof."""
    u = c.x / MM
    f = 1.2 if u < 170 else 1. if u < 470 else .75
    if n.y < -.5:
        f *= .62
    if n.z < -.6:
        f *= .55
    if name == "Butt" and n.z > .5:
        f *= 1.25
    if u < -70 and n.x < -.35:
        f *= 1.4
    if name == "Dark":
        f *= .3
    if name == "GripWood":
        f *= .75
    return f


if "--preview" in sys.argv:
    d = {"high": hs.HIGH, "low": hs.LOW, "tp": g.TP}[option("--detail", "low")]
    ob = g.assemble(GROUPS, d)
    g.settle(ob)
    g.snapshots([ob], option("--preview", "/tmp"), option("--views", "side,left,eye,rear").split(","), d["name"])
else:
    maps, only = os.path.abspath(option("--maps", "/tmp/rem870_maps")), option("--only", "fp,tp").split(",")
    fin_py = os.path.join(HERE, "finish.py")
    if "fp" in only:
        g.produce(GROUPS, hs.LOW, "pump_fp", "assets/weapons/snatched/remington870_fp.gltf", fin_py, maps + "/fp", 2048, 2048, closeup=closeup)
    if "tp" in only:
        g.produce(GROUPS, g.TP, "pump", "assets/weapons/enemy/pump.gltf", fin_py, maps + "/tp", 1024, 1024, TP_SHIFT, one_mesh="pump",
                  cage=.0025, ray=.006, margin=.003)
