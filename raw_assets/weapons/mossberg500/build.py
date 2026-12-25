"""The tactical Mossberg 500 (docs/design.md 4.21): your pump gun, next to the SPAS-12.

Made as the Bruiser's, and the one you took off him; yours for good the same day (owner, 2026-12-25), with a shell to load.

Owner, 2026-12-25, of the Remington 870 that was here for an evening: "way too similar for the spa[s] ... go for more
something like a tactical Mossberg 500 with like a bead in the front as the sight and like a nice iron sight and like a
satisfying pump"; then "make it a pistol grip and no buttstock".

Measured, in millimetres, on photos of real ones (they stay out of the repository):
  - a 500 Cruiser's receiver, safety, guard and pistol grip from the right (a dealer's picture, 2.93 px a mm),
  - a 590A1 with the same receiver and a moulded forend, whole, from the right (a magazine's, 1.35 px a mm),
  - the muzzle, brass bead, barrel lug and nut of an 18.5 inch 500 (a blog's close-up, 9.5 px a mm),
  - the tang safety and a winged ghost ring from behind and above (a review of a 590A1).
x runs from the trigger towards the muzzle, v down from the bore: the numbers below are read straight off the photos.

What the photos say. The receiver is an aluminium casting 34 mm wide, black anodised: a round roof that falls away
behind, flat sides, no crisp lines. The safety is a ribbed slide on top of it, under the thumb, with a red dot that shows
when it's off. Behind it a hollow plastic pistol grip on one long bolt, its panels moulded in coarse diamonds. The
barrel is plain steel tube, a lug under it takes a knurled nut on the magazine. Two action bars, not one. The forend is
glass-filled nylon with a stop at each end for the hand. The bead is turned brass; ours stands on a steel ramp, up on
the line of the ghost ring.
Ours: an 18.5 inch barrel; the tube is a real one's length, though the game puts six in it.
The hands were made for a grip 6 mm lower than this one (fp_arms_spas12), so the whole gun hangs DROP lower.

From the project root, through tools/blender.sh:
  build.py                          bake and export assets/weapons/mossberg500/mossberg500.gltf
  build.py --maps <dir>             where the baked maps go (kept, so finish.py can run again on its own)
  build.py --preview <dir> [--detail high|low] [--views side,left,eye,rear]     flat materials, no bake (seconds)
"""
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "../../_lib"))
import gunkit as g
import hardsurface as hs
from gunkit import MM, X, Z

bpy.ops.wm.read_factory_settings(use_empty=True)


def option(name, default):
    return sys.argv[sys.argv.index(name) + 1] if name in sys.argv else default


DROP = 6                            # finish.py knows it too
g.frame(0, -DROP, 1)                # one "pixel" is one millimetre
SIDES = (-1, 1)
HALF = 17.                          # the receiver's half width
TUBE = 28.5                         # the magazine tube's axis under the bore
SIGHT = -26.                        # the ring's middle and the bead's: the line you aim along
low = lambda: not g.high() and not g.tp()

g.kinds({
    "Receiver": ((.04, .041, .043), .42, .6), "Barrel": ((.04, .041, .044), .34, 1), "Tube": ((.045, .046, .048), .4, .9),
    "Guard": ((.022, .022, .023), .5, 0), "Bar": ((.42, .42, .42), .28, 1), "Bolt": ((.3, .3, .3), .25, 1), "Steel": ((.12, .12, .12), .35, 1),
    "Safety": ((.03, .03, .03), .5, 0), "Sight": ((.03, .03, .032), .5, .6), "Grip": ((.02, .02, .021), .6, 0), "Fore": ((.02, .02, .021), .6, 0),
    "Brass": ((.6, .42, .16), .25, 1), "Rim": ((.6, .42, .16), .3, 1), "Hull": ((.4, .03, .025), .45, 0), "Red": ((.5, .02, .012), .5, 0), "Stamp": ((.09, .09, .09), .7, .5), "Dark": ((.004, .004, .004), .9, 0),
})


def cutbox(u0, v0, u1, v1, y0, y1, r=0.):
    return g.solid(g.corners(u0, v0, u1, v1, r) if r else [(u0, v0), (u1, v0), (u1, v1), (u0, v1)], y1 - y0, (y0 + y1) / 2)


def mirrored(half):
    """A closed ring from its left half, (y, v) from the top centre down."""
    return half + [(-y, v) for y, v in half[::-1] if abs(y) > 1e-6]


smoothstep = lambda q: np.clip(q, 0, 1) ** 2 * (3 - 2 * np.clip(q, 0, 1))
roof = lambda u: float(g.curve(u, (-62, -50, -42, -30, -16, 0, 10, 20, 33, 60, 150), (11.4, 4.4, .3, -5., -9., -12.4, -14., -15.2, -15.9, -16.2, -16.3)))


# ---------------------------------------------------------------- receiver
def receiver():
    xs = [-60, -50, -42, -33, -24, -12, 0, 10, 20, 33, 56, 58, 117, 120, 146, 147]
    if g.high():
        xs = sorted(set(xs) | set(np.arange(-60, 40, 2.)) | {146.4, 146.8})
    elif g.tp():
        xs = [-60, -42, -24, 0, 20, 56, 58, 147]
    under = lambda u: float(np.interp(u, (56, 58, 117, 120), (41.6, 38, 37.6, 40.2)))
    n = 60 if g.high() else 7 if low() else 4
    rings = []
    for x in xs:
        t, end = roof(x), {146: 0, 146.4: .12, 146.8: .4, 147: .8}.get(x, 0) if g.high() else 0
        a = np.linspace(0, math.pi / 2, n + 1)
        half = [((HALF - end) * math.sin(q) ** .86, t + end + 9.6 * (1 - math.cos(q) ** .86)) for q in a]
        half += [(HALF - end, 35.2), (HALF - 1.1 - end, 38), (HALF - 3.6, under(x) - end), (0, under(x) - end)]
        rings.append([(X(x), y * MM, Z(v)) for y, v in mirrored(half)])

    def grooves(p, n_):         # the matted strip along the roof
        u, y = p[:, 0] / MM, p[:, 1] / MM
        on = (n_[:, 2] > .8) * (np.abs(y) < 5.1) * smoothstep((u - 57) / 3) * smoothstep((144 - u) / 2)
        return -.20 * MM * on * np.clip(1.5 * np.abs(np.sin(y * math.pi / 1.02)) - .3, 0, 1)
    ob = g.loft(rings, "Receiver", 0, grooves)
    hs.cut(ob, g.solid([(-80, -30), (-61, -30), (-51.2, 5), (-49.6, 16), (-42, 41), (-40.6, 60), (-80, 60)], 60))     # the slanted back
    port = [(127.6, 10.4), (127.6, -8.5), (124.2, -12)] + g.corners(58, -12, 100, 10.4, 7.5)[-(7 if g.high() else 3 if low() else 2):] \
        + g.corners(58, -12, 100, 10.4, 7.5)[-2 * (7 if g.high() else 3 if low() else 2):-(7 if g.high() else 3 if low() else 2)]
    hs.cut(ob, g.solid(sorted_ring(port), 38, -11))                                               # the ejection port, y -30 to 8
    hs.cut(ob, cutbox(60, 30, 115.5, 50, -11.4, 11.4, 5))                                       # where the shells go in
    hs.cut(ob, slot())
    if g.high():
        for s in SIDES:
            for u, v, r in ((-17.6, 25.6, 2.5), (72.4, 25.7, 2.5), (-6.6, 6.4, 2.9)):
                hs.cut(ob, hs.cyl_y("seat", r * MM, .9 * MM, (X(u), s * HALF * MM, Z(v)), 32))
                pin = g.pin(u, v, r - .28, s * (HALF - .42), .3, "Steel" if v > 10 else "Receiver", .2, 28)
                if v > 10 and u < 0:
                    hs.cut(pin, hs.cyl_y("hex", 1.2 * MM, 3 * MM, (X(u), s * HALF * MM, Z(v)), 6))
        marks()
    g.slab([(59, 36.6), (112, 36.6), (114, 33.4), (100, 32.6), (60, 33)], 20, "Bolt", .4)            # the shell lifter
    g.slab([(56, 7), (130, 7), (130, 9), (56, 9)], 12, "Dark", 0, 1)
    for u in (() if g.tp() else (66, 86)):                                                       # plugs in the holes for a rail
        cap = g.turned([(-1, 2.3), (.18, 2.3)], "Steel", (X(u), 0, Z(-16.2)), "z", .15, 20)
        if g.high():
            hs.cut(cap, hs.box("slot", (5 * MM, .8 * MM, .8 * MM), (X(u), 0, Z(-16.4)), (0, 0, .5)))


def sorted_ring(pts):
    c = np.mean(pts, axis=0)
    return sorted(pts, key=lambda p: math.atan2(p[1] - c[1], p[0] - c[0]))


# The safety lies on the slope of the roof: s runs forward along it, h stands off it.
_a, _b = Vector((X(-43), 0, Z(roof(-43)))), Vector((X(-16), 0, Z(roof(-16))))
_along = (_b - _a).normalized()
_up = Vector((-_along.z, 0, _along.x))
on_slope = lambda s, y, h: _a + _along * s * MM + Vector((0, y * MM, 0)) + _up * h * MM


def slot():
    n = 12 if g.high() else 3 if low() else 2
    ring = [(22.8 + 5.4 * math.cos(q), 5.4 * math.sin(q)) for q in np.linspace(-math.pi / 2, math.pi / 2, n + 1)]
    ring += [(5.6 - 5.4 * math.cos(q), -5.4 * math.sin(q)) for q in np.linspace(-math.pi / 2, math.pi / 2, n + 1)]
    return hs.prism("slot", [on_slope(s, y, -1.1) for s, y in ring], _up * 9 * MM)


def safety():
    """Pushed forward, off: the red dot shows behind it."""
    if g.high():
        top = [(10.6, .2)]
        for i in range(8):
            s = 11 + i * 2.02
            h = 1.0 + 1.9 * math.sin(math.pi * (i + .9) / 9) ** .7
            top += [(s, h - .55), (s + .35, h), (s + 1.35, h), (s + 1.7, h - .55)]
        top += [(27.4, .3)]
    else:
        top = [(10.6, .3), (12.6, 1.9), (16, 2.8), (21.5, 2.8), (25.5, 1.8), (27.4, .3)]
    face = [(10.6, -1.6)] + top + [(27.4, -1.6)]
    ob = g.fin(hs.prism("button", [on_slope(s, -4.7, h) for s, h in face], Vector((0, 9.4 * MM, 0))), "Safety", .35)
    if g.high():
        hole = hs.cyl_z("hole", 1.7 * MM, 5 * MM, (0, 0, 0), 24)
        hole.location, hole.rotation_euler = on_slope(19, 0, 3.4), (0, -math.atan2(_along.z, _along.x), 0)
        hs.cut(ob, hole)
    n = 20 if g.high() else 8
    g.fin(hs.prism("dot", [on_slope(6.2 + 2.1 * math.cos(q), 2.1 * math.sin(q), -1.2) for q in np.linspace(0, 2 * math.pi, n, endpoint=False)],
                   _up * .45 * MM), "Red", .1)


def marks():
    """The left side's marks, rolled in, small, as the maker has them."""
    def letters(body, u, v, size, shear=0., font="", spacing=1., width=1., y=HALF):
        before = len(hs.PARTS)
        g.lettering(body, u, v, size, y, "Stamp", spacing=spacing)
        c = hs.PARTS[before].data
        c.shear = shear
        if font:
            c.font = bpy.data.fonts.load(font)
        hs.PARTS[before].scale[0] *= width
    sans = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
    letters("MOSSBERG", 98, 4.5, 5.4, 0, sans, 1.12, .92)
    letters("MODEL 500", 111, 12.6, 2.7, spacing=1.2)
    letters("12 GA.", 74, 12.6, 2.7, spacing=1.2)
    letters("T448217", 24, 31, 2.9, spacing=1.25)
    letters("O.F. MOSSBERG & SONS, INC.", 20, 24.6, 1.8, spacing=1.15)


def trigger_group():
    outer = [(-19, 36), (-19, 41.5), (-16.4, 44.5), (-13.8, 48), (-13, 53), (-12.8, 57), (-11, 61.6), (-7.2, 65.6), (-3, 68), (1, 68.8), (22, 68.3),
             (28, 66.5), (33, 62.4), (36, 57), (38, 51.4), (42, 46), (47, 42.2), (56, 39.6), (56, 36)]
    inner = [(24, 42.4), (29, 44), (32.6, 48.5), (33.3, 53.5), (31.2, 59), (27, 63.3), (21, 65.5), (1, 65.9), (-3.6, 64.2), (-7.2, 60.5), (-9.1, 56),
             (-9.1, 51.5), (-7.2, 47), (-3.5, 43.4), (6, 42.4)]
    ob = g.slab(outer, 11.2, "Guard", 1.3)
    hole = g.smooth(inner + inner[:1], 4)[:-1] if not g.tp() else inner[::2]
    hs.cut(ob, g.solid(hole, 40))
    g.slab([(-20, 34), (57, 34), (56, 41.8), (50, 43.4), (-19, 43.4)], 21, "Guard", .8)
    g.slab([(-5.6, 43), (-7.2, 49), (-6.7, 54), (-4.6, 59), (-.6, 63.2), (2, 64.4), (3.3, 63.2), (.6, 60.4), (-1.5, 56), (-1.9, 51.5), (.2, 46.6), (4.4, 43)],
           8, "Steel", .8)
    g.slab([(-19.4, 43), (-13.8, 43), (-12.6, 47.6), (-15, 50.6), (-18.6, 49)], 2.6, "Steel", .5, 7.6)          # the action release


def bolt():
    ob = g.lathe([(55.4, 9.8), (56.4, 10.7), (129.6, 10.7)], -.6, "Bolt", .3, 32)
    if g.high():
        hs.cut(ob, cutbox(106.5, -3.4, 135, .8, -14, -9.4))
        hs.cut(ob, hs.cyl_y("hole", 2.1 * MM, 6 * MM, (X(90.6), -10.6 * MM, Z(-5.6)), 24))
    g.slab([(108.6, -2.7), (130, -2.7), (130, .1), (108.6, .1)], 2.4, "Bar", .3, -9.5)              # the extractor
    if not g.tp():
        g.pin(90.6, -5.6, 1.7, -8.6, .7, "Steel", .2, 16)


# ---------------------------------------------------------------- barrel and magazine
def barrel():
    g.lathe([(140, 12.6), (158, 12.6), (158.7, 11.95), (176, 11.8), (300, 11.1), (593, 10.75), (595.2, 10.4), (596, 9.5), (574, 9.25)], 0, "Barrel", .25, 44)
    g.lathe([(568, 9.6), (575, 9.6)], 0, "Dark", 0, 16)
    if g.high():
        g.lettering("12 GA. 3 IN. CHAMBER  CYL. BORE", 206, -1.2, 2.2, 11.62, "Stamp", stand=.35, spacing=1.15)


def magazine():
    g.lathe([(140, 11.25), (486.6, 11.25), (487, 10.95), (488.6, 10.95), (489, 11.25), (498, 11.25)] if g.high() else [(140, 11.25), (498, 11.25)],
            TUBE, "Tube", .3, 32)
    # The lug brazed under the barrel, its ring, and the nut that holds the two together.
    g.slab([(494.8, 8), (513, 8), (513, 11.4), (510.9, 13.4), (510.9, 24), (497, 24), (497, 13.4), (494.8, 11.4)], 11, "Barrel", .9)
    g.lathe([(496.4, 12.4), (497.2, 13.1), (510.6, 13.1), (511.4, 12.4)], TUBE, "Barrel", .3, 36)
    teeth = lambda x, t, r: -.62 * np.clip(1.9 * np.abs(np.sin(t * 23)) - .75, 0, 1) * (1.2 < x < 8.6)
    g.turned([(0, 12.2), (.9, 13.9), (8.9, 13.9), (10.2, 12.2)], "Steel", (X(511.6), 0, Z(TUBE)), "x", .3, 36, teeth)
    stud = g.lathe([(521.4, 7.2), (522.4, 6.4), (528, 6.4), (530.6, 5.2), (531.6, 3)], TUBE, "Steel", .3, 20)
    if g.high():
        hs.cut(stud, hs.cyl_y("hole", 1.9 * MM, 30 * MM, (X(526), 0, Z(TUBE)), 24))


# ---------------------------------------------------------------- the sights
def front_sight():
    """A steel ramp, serrated against glare, and the bead."""
    if g.high():
        slope = [(551, -12.2)]
        for i in range(9):
            u, v = 552.4 + i * 1.62, -12.9 - i * .74
            slope += [(u, v), (u + .1, v - .74)]
    else:
        slope = [(551, -12.2), (567, -19.6)]
    g.slab([(548.5, -9)] + slope + [(568, -19.8), (583.4, -19.8), (585.4, -17.6), (586.6, -9)], 8.4, "Sight", .4)
    r, c = 3.9, -19.8 - SIGHT          # the ball's middle stands on the line
    n = 14 if g.high() else 6 if low() else 3
    q = np.linspace(math.radians(152), math.radians(4), n)
    ball = [(c + r * math.cos(a), r * math.sin(a)) for a in q]
    g.turned([(-1, 2.9), (1.2, 2.9), (1.5, 1.9), ball[0]] + ball[1:], "Brass", (X(576), 0, Z(-19.8)), "z", .12, 28 if g.high() else 12)


def rear_sight():
    """A ghost ring between two wings, screwed to the roof's own holes."""
    g.slab([(1.5, -11), (1.5, -18.2), (3, -19.4), (30, -19.4), (34, -18.6), (47, -18.4), (49.4, -17), (50, -13)], 15.2, "Sight", .5)
    wing = [(1, -17), (.2, -32.6), (1.6, -35.4), (4.6, -36.4), (8.6, -36.2), (12, -34.2), (31, -20.4), (33.6, -17)]
    for s in SIDES:
        ob = g.slab(wing, 2.5, "Sight", .45, s * 11.6)
        g.slab([(1.4, -16.9), (33, -16.9), (33, -19.2), (1.4, -19.2)], 5, "Sight", .3, s * 9.2)
        if g.high():
            for i in range(5):              # a scale for the windage, scratched in the wing's back edge
                hs.cut(ob, cutbox(-2, -24.2 - i * 1.7, .95, -23.9 - i * 1.7, s * 11.6 - .9, s * 11.6 + .9))
        screw = g.pin(14.5, -23.4, 3.1, s * 12.8, 1.5 if s > 0 else 2.6, "Steel", .3, 18)
        if g.high():
            hs.cut(screw, cutbox(8, -23.9, 21, -22.9, s * 13.8 - .8, s * 13.8 + .8))
    n = 40 if g.high() else 18 if low() else 8
    circle = lambda r: [(r * math.sin(a), SIGHT - r * math.cos(a)) for a in np.linspace(0, 2 * math.pi, n, endpoint=False)]
    ring = g.across(circle(8.7), 7.6, 10.6, "Sight", .5)
    hs.cut(ring, hs.section("hole", [(y * MM, Z(v)) for y, v in circle(6.7)], X(0), X(20)))
    g.slab([(6.4, -16), (6.4, -19.2), (11.6, -19.2), (13, -16)], 8, "Sight", .3)
    for u in (() if g.tp() else (24, 41)):
        cap = g.turned([(-1, 3.1), (.5, 3.1), (.9, 2.6)], "Steel", (X(u), 0, Z(-19.3 if u < 30 else -18.4)), "z", .2, 20)
        if g.high():
            hs.cut(cap, hs.cyl_z("hex", 1.4 * MM, 3 * MM, (X(u), 0, Z(-20)), 6))


# ---------------------------------------------------------------- the forend and its two bars
BANDS = [269 + 24.1 * i for i in range(7)]


def forend():
    side = np.array([(0, 2), (10.4, 2), (12.4, -1.4), (15.6, -2), (18.4, -.2), (20.1, 4), (21.2, 11), (21.7, 19), (21.6, 23.6), (22.6, 25.4),
                     (22.5, 31), (20.8, 38), (16.6, 44.5), (10.8, 48.6), (4.6, 50.4), (0, 50.7)], float)
    i = np.arange(len(side), dtype=float)
    ends = np.array([245.2, 245.8, 247, 250.4, 252.6, 256, 262, 424, 430, 434, 438.6, 441.4, 442.4, 442.8])
    if g.high():
        xs, t = np.unique(np.concatenate((np.arange(245.2, 442.8, .4), ends))), np.linspace(0, len(side) - 1, 150)
    elif low():
        xs, t = ends[[0, 2, 3, 5, 6, 7, 8, 9, 10, 12, 13]], i
    else:
        xs, t = ends[[0, 3, 5, 7, 9, 11, 13]], i[[0, 1, 3, 5, 8, 10, 12, 13, 15]]
    lip = lambda u: float(np.interp(u, (245.2, 246, 250.4, 256, 428, 436, 441.4, 442.8), (.20, .27, .27, 0, 0, .34, .34, .24)))
    brow = lambda u: float(np.interp(u, (245.2, 257, 425, 439), (13, -2, -2, 9)))
    body = lambda u: float(np.interp(u, (245.2, 246, 247.4, 440.6, 442, 442.8), (.955, .985, 1, 1, .985, .955)))
    rings = []
    for x in xs:
        half, f, k = [], lip(x), body(x)
        for a in t:
            y, v = (float(g.curve(a, i, side[:, c] + i * 1e-7)) if g.high() else float(side[int(a), c]) for c in (0, 1))
            if y > 11.6 or a > 8:
                v = max(v, brow(x))
            if v > 25:
                y, v = y * (1 + .22 * f), 25 + (v - 25) * (1 + f)
            half.append((y * k, 25 + (v - 25) * k))
        half[0], half[-1] = (0., half[0][1]), (0., half[-1][1])
        ring = [(X(x), y * MM, Z(v)) for y, v in half]
        rings.append(ring + [(a, -b, c) for a, b, c in ring[::-1][1:-1]])

    def moulded(p, n):
        """Bands round the belly for the hand; a shallow groove between them."""
        u, v = p[:, 0] / MM, -p[:, 2] / MM - DROP
        d = np.min(np.abs(u[:, None] - np.array(BANDS)[None]), axis=1)
        inside = smoothstep((v - 26.4) / 1.2) * smoothstep((u - 257) / 2) * smoothstep((429 - u) / 2)
        out = -1.15 * smoothstep((3.0 - d) / 1.2) * inside
        fine = (np.abs(d - 7.4) < 2.6) * np.clip(1.6 * np.abs(np.sin((d - 4.8) * math.pi / 2.6)) - .5, 0, 1)        # two low ribs on every band
        return (out + .35 * fine * inside) * MM
    ob = g.loft(rings, "Fore", 0, moulded)
    for a, b in () if g.tp() else ((311, 341), (349, 379), (387, 417)):
        for s in SIDES:
            hs.cut(ob, g.pocket(g.corners(a, 7.4, b, 14.4, 3.4), s * 21.1, 4.2, .5))
    for s in SIDES:
        g.slab([(140, 10.8), (256, 10.8), (256, 18.8), (140, 18.8)], 2.4, "Bar", .3, s * 13.2)


# ---------------------------------------------------------------- the grip
#         back (u, v)      front (u, v)   half, corner behind, corner in front
GRIP = [(-50.4, 4.5, -41.4, 40.4, 16.95, 8.7, 4.0), (-56.0, 7.8, -39.6, 43.5, 16.9, 9.4, 5.0), (-64.0, 12.5, -37.6, 49.0, 16.7, 11.0, 6.0),
        (-70.4, 16.4, -35.5, 54.0, 16.3, 12.2, 7.0), (-74.2, 20.4, -33.0, 58.4, 15.8, 12.5, 7.0), (-75.0, 25.0, -29.0, 61.4, 15.4, 12.0, 7.0),
        (-73.8, 29.6, -25.0, 63.0, 15.0, 12.0, 7.0), (-70.6, 35.2, -21.6, 64.4, 14.5, 12.0, 7.5), (-67.2, 41.0, -21.0, 66.0, 14.0, 12.0, 8.0),
        (-65.0, 48.0, -21.8, 68.0, 13.7, 12.0, 9.0), (-64.6, 55.0, -23.4, 70.5, 13.5, 12.0, 9.5), (-65.6, 61.5, -25.2, 73.6, 13.6, 12.0, 10.0),
        (-69.0, 69.0, -26.8, 78.0, 14.0, 12.0, 10.5), (-73.6, 77.0, -27.4, 83.0, 14.5, 12.5, 11.0), (-78.2, 85.0, -25.4, 88.6, 15.0, 13.0, 11.0),
        (-81.8, 90.6, -28.4, 92.2, 15.3, 13.0, 11.0), (-86.0, 97.2, -31.2, 98.0, 15.6, 13.5, 11.5), (-89.6, 104.0, -29.8, 104.0, 15.9, 13.5, 11.5),
        (-91.2, 108.6, -31.4, 108.4, 16.1, 13.5, 11.5), (-92.0, 113.4, -35.0, 113.0, 16.3, 13.5, 12.0), (-91.6, 119.0, -35.8, 118.6, 16.4, 13.5, 12.0),
        (-89.8, 123.8, -38.0, 123.6, 16.1, 13.5, 12.0), (-86.0, 127.6, -43.0, 127.8, 14.7, 12.5, 11.0), (-79.0, 130.2, -50.0, 130.4, 11.8, 9.5, 9.0),
        (-72.0, 131.2, -57.0, 131.4, 7.0, 5.0, 5.0)]
PANEL = [(-56.5, 66), (-43.5, 67), (-41.6, 72.5), (-47, 88), (-51, 103), (-57, 119), (-79, 121), (-83.5, 116), (-83.5, 108), (-70, 85)]


def inside_panel(u, v):
    """How far inside the grip's moulded panel a point is, mm."""
    d = np.full(len(u), 1e9)
    for (a, b), (c, e) in zip(PANEL, PANEL[1:] + PANEL[:1]):
        n = np.array((-(e - b), c - a)) / math.hypot(c - a, e - b)
        d = np.minimum(d, (u - a) * n[0] + (v - b) * n[1])
    return d


def grip():
    table = np.array(GRIP, float)
    i = np.arange(len(table), dtype=float)
    ts = np.concatenate(([0, .035, .05], np.linspace(.1, len(table) - 1, 420))) if g.high() else i if low() else i[[0, 2, 4, 6, 9, 12, 14, 16, 19, 21, 24]]
    k0, k1 = (90, 40) if g.high() else (6, 4) if low() else (3, 2)
    rings = []
    for t in ts:
        a, b, c, d, half, r0, r1 = (float(g.curve(t, i, table[:, k] + i * 1e-7)) for k in range(7))
        A, B = np.array((a, b)), np.array((c, d))
        span = float(np.linalg.norm(B - A))
        slim = .45 * (t < .04) if g.high() else 0         # the joint with the receiver: a hairline
        q0, q1 = np.linspace(0, math.pi / 2, k0 + 1), np.linspace(math.pi / 2, 0, k1 + 1)
        along = np.concatenate((slim + r0 * (1 - np.cos(q0) ** .86), np.linspace(r0, span - r1, 62)[1:-1] if g.high() else [], span - r1 * (1 - np.cos(q1) ** .86)))
        wide = np.concatenate((np.sin(q0) ** .86, np.ones(60) if g.high() else [], np.sin(q1) ** .86)) * (half - slim)
        along, wide = np.concatenate((along, along[-2:0:-1])), np.concatenate((wide, -wide[-2:0:-1]))
        q = A[None] + (B - A)[None] * (along / span)[:, None]
        rings.append(np.stack((X(q[:, 0]), wide * MM, Z(q[:, 1])), 1))

    def diamonds(p, n_):
        u, v = p[:, 0] / MM, -p[:, 2] / MM - DROP
        d = inside_panel(u, v)
        on = smoothstep((d - .2) / .9) * (np.abs(n_[:, 1]) > .3)
        lean = math.radians(24)                                 # they run with the grip
        a, b = (u + 60) * math.cos(lean) + (v - 95) * math.sin(lean), (v - 95) * math.cos(lean) - (u + 60) * math.sin(lean)
        k = 1 - np.maximum(np.abs(((a / 3.9 + b / 6.0) % 1) * 2 - 1), np.abs(((a / 3.9 - b / 6.0) % 1) * 2 - 1))      # 1 on each point
        return (-.95 + 1.2 * np.clip(k * 1.35, 0, 1)) * on * MM
    g.loft(rings, "Grip", 0, diamonds)
    # The web under the receiver, up against the guard.
    g.slab([(-46, 38), (-15.4, 41.4), (-14.8, 47), (-14.8, 62.4), (-20, 64.4), (-26, 67), (-48, 60)], 22.6, "Grip", 1.4)


# ---------------------------------------------------------------- a shell on its way into the tube
SHELL = 74.                         # its rim, when it's home; the game slides it here from the hand


def shell():
    u = SHELL
    g.lathe([(u, .01), (u + .1, 10.6), (u + 1.2, 11.1), (u + 2, 11.1), (u + 2.2, 10.2), (u + 16, 10.2), (u + 16.3, 9.9), (u + 16.4, .01)], TUBE, "Rim", .12, 32)
    g.lathe([(u - .06, 2.7), (u - .03, 2.8), (u - .01, .01)], TUBE, "Steel", 0, 14)


def hull():
    """The plastic, in the colour of the load: the game tints it."""
    u = SHELL
    g.lathe([(u + 15.8, .01), (u + 15.9, 10.05), (u + 62, 10.05), (u + 64.2, 9.2), (u + 64.7, 7.4), (u + 63.4, 5.8), (u + 63.2, .01)], TUBE, "Hull", .12, 32)


BODY = [receiver, safety, trigger_group, barrel, magazine, front_sight, rear_sight, grip]
GROUPS = [("body", BODY), ("pump", [forend]), ("bolt", [bolt]), ("load_round", [shell]), ("shell_hull", [hull])]


def closeup(c, n, name):
    """More texture on what faces the player: the sights, the safety, the receiver's roof and left side."""
    u = c.x / MM
    f = 1.3 if u < 60 else 1.1 if u < 150 else .9 if u < 450 else .8
    if name in ("Sight", "Safety", "Brass", "Red"):
        f = 1.5
    if n.y < -.5:
        f *= .62
    if n.z < -.6:
        f *= .5
    if name == "Dark":
        f *= .3
    if name in ("Rim", "Hull"):
        f *= .5
    if name == "Grip" and c.z < Z(60):
        f *= .7                     # under the hand
    return f


if "--preview" in sys.argv:
    d = {"high": hs.HIGH, "low": hs.LOW}[option("--detail", "low")]
    ob = g.assemble(GROUPS, d)
    g.settle(ob)
    g.snapshots([ob], option("--preview", "/tmp"), option("--views", "side,left,eye,rear").split(","), d["name"])
else:
    g.produce(GROUPS, hs.LOW, "mossberg500", "assets/weapons/mossberg500/mossberg500.gltf", os.path.join(HERE, "finish.py"),
              os.path.abspath(option("--maps", "/tmp/mossberg500_maps")), 2048, 2048, closeup=closeup, parents={"shell_hull": "load_round"})
