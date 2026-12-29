"""SL-9 "Slagger": a plasma pistol, the first energy weapon (owner, 2026-11-18). Built again 2026-12-24, "graphized".

Owner brief: "a small pistol, it needs an almost makeshift or industrial look, a hybrid of a pistol frame and some kind
of industrial welder. It requires charge before firing ... angry orange almost stellar looking red orange plasma at the
tip, barely contained by a magnetic field."

How it's made, all of it by one person who could weld, out of a portable plasma cutter (looked at: hand torches with
their cups, copper shields and amber swirl rings, crimped lugs, ribbed strain reliefs, louvred welder cases, painted
site generators; none of the pictures are in the repository):
  frame     the lower half of a polymer pistol, friction tape wound up its grip
  tray      3 mm steel plate the rest is bolted to; a hose clamp holds it on the frame
  lid       the cutter's own case, cut down: 1.2 mm sheet folded over the electronics, ochre paint, pressed louvres and
            punched vents, screwed to the tray. Its back is an aluminium panel with the meter, a switch and the cable
  heat sink an extrusion out of the same machine, with the terminal strip the coils are wired to
  flange    4 mm plate cut with the cutter itself, gusseted to the tray. Three M3 rods go through it, and everything
            in front hangs on them with nuts: three coils on amber formers round a quartz tube, a steel ring at the end
  torch     brass body, grey composite cup, copper shield
  cable     the welding cable goes round the outside from the back panel to a lug on the gusset, as there was no room

Parts: body; magazine (the power cell); glow (what the charge lights: louvres, vents, the quartz tube, the ring. The
game sets its colour and brightness, so it has no texture of its own); needle (the meter's; the game swings it).
Fixed, because the hands, the sights and data/weapons/slagger.tres depend on them: the grip, the trigger, the sight
line (45 mm over the bore), the plasma's place 165 mm out, the cell and its path.

Axes: +X muzzle, +Z up, +Y the gun's LEFT. Origin: the bore above the grip. In here everything is millimetres, and
g.* takes (u, v) = (along the bore, DOWN).

  tools/blender.sh raw_assets/weapons/slagger/build.py [--maps <dir>]                        # bake, finish, export
  tools/blender.sh raw_assets/weapons/slagger/build.py --preview <dir> [--detail high|low] [--views side,left,eye,rear]
"""
import math
import os
import sys

import bpy  # first: the PyPI bpy module provides bmesh/mathutils
import bmesh
import numpy as np
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "..", "_lib"))
import gunkit as g  # noqa: E402
import hardsurface as hs  # noqa: E402

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
option = lambda name, default: argv[argv.index(name) + 1] if name in argv else default
bpy.ops.wm.read_factory_settings(use_empty=True)
g.frame(0, 0, 1.)
MM, V = g.MM, Vector

g.kinds({
    "Polymer": ((.026, .026, .027), .58, 0), "Tape": ((.02, .02, .019), .9, 0), "Paint": ((.24, .145, .028), .5, 0),
    "Steel": ((.2, .198, .195), .42, 1), "Flange": ((.10, .09, .085), .5, 1), "Ring": ((.12, .10, .09), .45, 1),
    "Aluminium": ((.42, .42, .42), .42, 1), "Panel": ((.36, .36, .36), .4, 1), "Plate": ((.4, .4, .4), .35, 1),
    "Copper": ((.62, .28, .16), .3, 1), "Shield": ((.6, .28, .17), .32, 1), "Brass": ((.5, .36, .15), .32, 1),
    "Former": ((.105, .036, .010), .4, 0), "Composite": ((.23, .24, .245), .75, 0), "Black": ((.018, .018, .019), .45, 0),
    "Rubber": ((.018, .018, .018), .7, 0), "Wire": ((.02, .02, .021), .5, 0), "Shrink": ((.10, .013, .010), .5, 0),
    "Sleeve": ((.02, .026, .045), .4, 0), "Dial": ((.6, .57, .48), .15, 0), "Print": ((.02, .02, .02), .6, 0),
    "Needle": ((.35, .03, .02), .5, 0), "Weld": ((.16, .15, .145), .4, 1),
    "Dark": ((.006, .006, .006), .8, 0), "Glow": ((1., .3, .06), .3, 0)})

GRIP_TOP = V((-.054, 0, -.050))
AXIS = V((-.029, 0, -.080)).normalized()
FWD, RIGHT = V((-AXIS.z, 0, AXIS.x)), V((0, -1, 0))
GRIP_HD, GRIP_HW = .0255, .0155
ROD_R = 20.5                                         # the three rods stand this far off the bore
ROD_AT = [math.pi / 2 + k * 2 * math.pi / 3 for k in range(3)]
COILS = [(86., 18.5), (104., 17.3), (122., 16.1)]    # centre, radius over the wire


# ---------------------------------------------------------------- small helpers, all in mm
def box(x0, x1, y0, y1, z0, z1, kind, b=.3):
    return g.fin(hs.box("box", ((x1 - x0) * MM, (y1 - y0) * MM, (z1 - z0) * MM),
                        ((x0 + x1) / 2 * MM, (y0 + y1) / 2 * MM, (z0 + z1) / 2 * MM)), kind, b)


def ngon(c, axis, r, h, n, kind, b=.2, turn=0.):
    """A nut or a bolt head: an n-gon at `c`, `h` thick along `axis` (h < 0 goes the other way)."""
    a, e = {"x": ((0, 1, 0), (0, 0, 1)), "y": ((1, 0, 0), (0, 0, 1)), "z": ((1, 0, 0), (0, 1, 0))}[axis]
    a, e, c = np.array(a, float), np.array(e, float), np.array(c, float)
    pts = [tuple((c + r * (a * math.cos(turn + t) + e * math.sin(turn + t))) * MM) for t in np.linspace(0, 2 * math.pi, n, endpoint=False)]
    d = {"x": (h, 0, 0), "y": (0, h, 0), "z": (0, 0, h)}[axis]
    return g.fin(hs.prism("ngon", pts, V(d) * MM), kind, b)


def screw(c, axis, r, h, kind="Steel", turn=.5, cross=True):
    """A pan head standing `h` out of the face at `c` (the sign of h is the way it faces)."""
    s = 1 if h > 0 else -1
    k = [(-.6, 0), (-.6, r), (abs(h) * .55, r), (abs(h), r * .62), (abs(h), 0)]
    ob = g.turned([(s * a, q) for a, q in (k if s > 0 else k[::-1])], kind, tuple(np.array(c) * MM), axis, .12, 14)
    if g.high():
        for t in ((0, math.pi / 2) if cross else (0,)):
            size = {"x": (.9, r * 1.25, r * .3), "y": (r * 1.25, .9, r * .3), "z": (r * 1.25, r * .3, .9)}[axis]
            i = "xyz".index(axis)
            at = list(c)
            at[i] += h
            rot = [0, 0, 0]
            rot[i] = turn + t
            hs.cut(ob, hs.box("slot", tuple(q * MM for q in size), tuple(q * MM for q in at), rot))
    return ob


def text(body, size, at, right, up, kind="Print", stand=.05, spacing=1.):
    """Letters centred on `at`, `size` mm high. Only HIGH has them; the bake prints them on."""
    if not g.high():
        return
    r, u = V(right).normalized(), V(up).normalized()
    ob = hs.text("text", body, size * MM / .7, V(at) * MM, Matrix((r, u, r.cross(u))).transposed().to_euler(), g.M[kind], stand * MM)
    ob.data.align_x, ob.data.align_y, ob.data.space_character = "CENTER", "CENTER", spacing


def tube(x0, x1, r0, r1, kind, n=24, inward=False):
    """An open sleeve on the bore; from r0 at x0 to r1 at x1."""
    n = n * 2 if g.high() else n
    bm = bmesh.new()
    a, b = ([bm.verts.new((x * MM, r * MM * math.cos(t), r * MM * math.sin(t))) for t in np.linspace(0, 2 * math.pi, n, endpoint=False)]
            for x, r in ((x0, r0), (x1, r1)))
    for i in range(n):
        j = (i + 1) % n
        q = (a[i], a[j], b[j], b[i])
        bm.faces.new(q if inward else q[::-1])
    return g.fin(hs.mesh_object("tube", bm), kind, 0)


def punched(ob, centres, r, z0, z1, n):
    """Round holes through the top, cut in one go."""
    bm = bmesh.new()
    for x, y in centres:
        lo, hi = ([bm.verts.new((x * MM + r * MM * math.cos(t), y * MM + r * MM * math.sin(t), z * MM))
                   for t in np.linspace(0, 2 * math.pi, n, endpoint=False)] for z in (z0, z1))
        bm.faces.new(lo[::-1])
        bm.faces.new(hi)
        for i in range(n):
            j = (i + 1) % n
            bm.faces.new((lo[i], lo[j], hi[j], hi[i]))
    hs.cut(ob, hs.mesh_object("holes", bm))


def lobed(r, lobe):
    """A round plate with an ear for each rod: points (y, z)."""
    half = math.acos((r * r + ROD_R ** 2 - lobe ** 2) / (2 * r * ROD_R))        # where the ear leaves the round
    n_ear, n_round = (16, 40) if g.high() else (4, 5)
    pts = []
    for a in ROD_AT:
        tip = math.atan2(r * math.sin(half), r * math.cos(half) - ROD_R)
        pts += [(ROD_R * math.cos(a) + lobe * math.cos(a + t), ROD_R * math.sin(a) + lobe * math.sin(a + t))
                for t in np.linspace(-tip, tip, n_ear)]
        pts += [(r * math.cos(a + t), r * math.sin(a + t)) for t in np.linspace(half, 2 * math.pi / 3 - half, n_round + 2)[1:-1]]
    return pts


def plate(x0, x1, pts, kind, b=.3):
    return g.fin(hs.section("plate", [(y * MM, z * MM) for y, z in pts], x0 * MM, x1 * MM), kind, b)


def run(pts, r, kind, step=4., sides=0):
    """Cable along a bent path (mm)."""
    return g.wire(np.array(g.smooth(pts, step)) * MM, r, kind, sides=sides)


def bead(p0, p1, r, up=(0, 0, 1)):
    """A fillet weld from p0 to p1: overlapping puddles, laid by hand."""
    p0, p1 = np.array(p0, float), np.array(p1, float)
    n = max(3, int(np.linalg.norm(p1 - p0) / (r * .62)))
    if not g.high():
        return g.wire(np.array([p0, (p0 + p1) / 2, p1]) * MM, r * .95, "Weld", sides=5)
    rng = np.random.default_rng(int(abs(p0 @ (3, 5, 7)) * 10) % 9999)
    for i in range(n + 1):
        c = p0 + (p1 - p0) * i / n + rng.normal(0, .05 * r, 3)
        bpy.ops.mesh.primitive_uv_sphere_add(segments=20, ring_count=10, radius=1, location=tuple(c * MM))
        ob = bpy.context.active_object
        d = V(p1 - p0).normalized()
        k = r * (1 + rng.normal(0, .06))
        ob.scale = tuple(k * MM * (1 - .25 * abs(q)) for q in d)
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
        g.fin(ob, "Weld", 0)


# ---------------------------------------------------------------- the pistol's half
def frame():
    # Flat sides and a moulded radius underneath, as the donor had; a slab of it cut off square at the front.
    n = 72 if g.high() else 16
    st = [(-100, -21.5, 13.2, 4), (-96, -26.5, 14.2, 4.5), (-88, -30.5, 14.9, 4.5), (0, -30.5, 14.9, 4.5), (46, -29, 14.9, 4), (60.5, -27.6, 14.6, 4)]
    g.loft([g.ring("x", x * MM, z * MM, -9.5 * MM, w * MM, rb * MM, .8 * MM, n) for x, z, w, rb in g.between(st, 3 * MM * 1000)], "Polymer", 0)
    for s in (1, -1):                       # the moulding's own relief: a thumb shelf and the line it was split on
        g.fin(hs.side_profile("shelf", [(g.X(u), g.Z(v)) for u, v in g.corners(-46, 12.6, 6, 17.4, 2.2)], 1.6 * MM, s * 14.6 * MM), "Polymer", .5)
    box(12, 30, 14.4, 15.15, -20.2, -15.4, "Plate", .1)
    text("DO NOT SEPARATE", 1.0, (21, 15.15, -17.0), (-1, 0, 0), (0, 0, 1))
    text("77031", 1.6, (21, 15.15, -18.8), (-1, 0, 0), (0, 0, 1))
    st = [(GRIP_TOP + AXIS * h, FWD, RIGHT, GRIP_HD * d, GRIP_HW * w) for h, d, w in
          ((-.032, .92, .94), (-.012, .97, .97), (.030, 1., 1.), (.060, 1., 1.), (.082, 1.02, 1.03), (.104, 1.02, 1.03))]
    grip = hs.loft("grip", st, power=2.3)
    hs.cut(grip, hs.box("floor", (.12, .06, .04), (-.085, 0, -.1572)))
    g.fin(grip, "Polymer", 1.)
    rings = []                              # the beavertail, rounded off over the web of the hand
    for t in np.linspace(0, 1, 26 if g.high() else 8):
        e = 1 - math.cos(math.pi / 2 * t)
        rings.append(g.ring("x", (-80 - 32.5 * math.sin(math.pi / 2 * t)) * MM, (-37 + 16 * e ** .8) * MM, (-9.8 - 6.5 * e) * MM, (14.6 - 8.5 * e) * MM,
                            (7 - 4.5 * e) * MM, (1.2 + 1.2 * e) * MM, n))
    g.loft(rings, "Polymer", 0)
    g.strip(g.smooth([(-26, 49), (-20, 56), (-12, 59), (12, 59.6), (33, 58.6), (41, 54), (43.6, 44), (42.6, 27)], 6), 2.7, 9.2, "Polymer", .5)
    g.slab(g.smooth([(18, 28), (16.6, 36), (18.6, 45), (21, 51)], 4) + [(20, 53), (17.4, 53.4)] + g.smooth([(15.5, 52), (11.2, 45), (8.4, 37), (9.5, 28)], 4),
           5.6, "Steel", .6)
    for s in (1, -1):                       # the pins that held the slide's rails, reused
        g.pin(-66, 17.6, 2.4, s * 14.9, .5, "Steel")
        g.pin(-4, 20.5, 2., s * 14.9, .4, "Steel")


def tape():
    """One length of friction tape wound up the grip: each turn laps over the last."""
    n, turns = (170, 200) if g.high() else (18, 9)
    top, long, pitch = .008, .074, 12.5
    rings = []
    for i, h in enumerate(np.concatenate(([top - .0006], np.linspace(top, top + long, turns), [top + long + .0006]))):
        c = GRIP_TOP + AXIS * float(h)
        ring = []
        for t in np.linspace(0, 2 * math.pi, n, endpoint=False):
            cs, sn = math.cos(t), math.sin(t)
            a, b = math.copysign(abs(cs) ** (2 / 2.3), cs), math.copysign(abs(sn) ** (2 / 2.3), sn)
            k = (h * 1000 + 2.6 * math.cos(t) + pitch * t / (2 * math.pi)) / pitch % 1       # 0 where a turn ends
            stand = 1.05 + (.42 * min(1, k / .06) * (1 - .45 * k) if g.high() else .2)
            stand += .10 * math.sin(9 * t + 40 * h) * (g.high())
            if i in (0, turns + 1):         # pressed down at both ends
                stand = -.1
            ring.append(c + FWD * (a * (GRIP_HD + stand * MM)) + RIGHT * (b * (GRIP_HW + stand * MM)))
        rings.append(ring)
    g.loft(rings, "Tape", 0)


def clamp():
    """A worm-drive hose clamp round the frame and the tray."""
    pts = g.corners(-16.1, 6.4, 16.1, 29.9, 4.5)
    g.across(pts, 46.5, 55.5, "Steel", .15)
    if g.high():
        for i in range(9):                  # the slots the worm runs in
            box(47.6, 54.4, 15.9, 16.3, -26.4 + i * 1.5 - .3, -26.4 + i * 1.5 + .3, "Dark", 0)
    box(45.6, 56.4, 15.8, 17.6, -24., -10.5, "Steel", .3)
    g.turned([(-19.8, 0), (-19.8, 2.9), (-10.8, 2.9), (-10.8, 0)], "Steel", (51 * MM, 18.6 * MM, 0), "z", .3, 16)
    ngon((51, 18.6, -10.8), "z", 3.7, 3.4, 6, "Steel", .25)


# ---------------------------------------------------------------- the cutter's case
def tray():
    box(-105, 61, -16, 16, -9.6, -6.4, "Steel", .3)


VENTS = [(-73.5 + 5.2 * i, -10.4 + 5.2 * j + (2.6 if i % 2 else 0)) for i in range(7) for j in range(4 if i % 2 else 5)]


def lid():
    r = 3.
    n = 8 if g.high() else 3
    pts = [(-16.8, 6.2)] + [(-16.8 + r - r * math.cos(t), -34 + r - r * math.sin(t)) for t in np.linspace(0, math.pi / 2, n)]
    pts += [(-y, v) for y, v in pts[::-1]]
    ob = g.across(pts, -104, 0, "Paint", .25)
    hs.cut(ob, hs.box("back", (4 * MM, 31.2 * MM, 41 * MM), (-104 * MM, 0, (32.6 - 20.5) * MM)))
    hs.cut(ob, hs.box("front", (9 * MM, 31.2 * MM, 41 * MM), (0, 0, (32.6 - 20.5) * MM)))
    punched(ob, VENTS, 1.6, 32.7, 36, 24 if g.high() else 6)
    for s in (1, -1):
        for x in (-95.5, -50, -7.5):
            if s > 0 and x == -50:
                continue                    # the cable's clip went on this one
            screw((x, s * 16.8, 2.6), "y", 2.7, s * 1.7, turn=x * .7)


def louvres():
    for s in (1, -1):
        for x in LOUVRES:
            rings = []
            for z in np.linspace(8.4, 27.6, 40 if g.high() else 5):
                k = max(0., 1 - abs((z - 18) / 9.6) ** 3.2) ** .5
                out = 2.1 * k
                arc = [(x + 5. * t, 16.6 + (out + .2) * (1 - t ** 1.7) ** .8) for t in np.linspace(0, 1, 14 if g.high() else 4)]
                rings.append([(a * MM, s * b * MM, z * MM) for a, b in [(x, 16.0)] + arc + [(x + 5., 16.0)]])
            g.loft(rings, "Paint", 0)


LOUVRES = [-79.5, -72.8, -66.2, -59.3]


def louvre_light():
    for s in (1, -1):
        for x in LOUVRES:
            arc = [(16.8 + max(0., 2.1 * max(0., 1 - abs((z - 18) / 9.6) ** 3.2) ** .5 - 1.05), z) for z in np.linspace(9.8, 26.2, 7)]
            pts = [(x - .06, s * y, z) for y, z in [(16.8, 9.8)] + arc[1:-1] + [(16.8, 26.2)]]
            bm = bmesh.new()
            f = bm.faces.new([bm.verts.new(V(p) * MM) for p in pts])
            f.normal_update()
            if f.normal.x > 0:
                f.normal_flip()
            g.fin(hs.mesh_object("slit", bm), "Glow", 0)


def vent_light():
    bm = bmesh.new()
    bm.faces.new([bm.verts.new((x * MM, y * MM, 32.75 * MM)) for x, y in ((-76, -13), (-40, -13), (-40, 13), (-76, 13))])
    g.fin(hs.mesh_object("vents", bm), "Glow", 0)


BACK = -103.0


def back_panel():
    """What the shooter looks at: the meter, the switch, and where the cable goes in."""
    box(BACK, -101.6, -15.4, 15.4, -6.0, 32.4, "Panel", .25)
    for y, z in ((-12.8, 29.8), (12.8, 29.8), (-12.8, -3.4)):
        screw((BACK, y, z), "x", 1.9, -1.2, turn=y + z)
    text("60 A", 1.7, (BACK - .03, -11.6, 6.2), (0, -1, 0), (0, 0, 1))
    # A panel meter: a black bezel, the dial under its glass, the movement's cover over the bottom third.
    at = (BACK * MM, 0, 19.4 * MM)
    g.turned([(-2.0, 0), (-2.0, 9.2), (-3.5, 9.7), (-3.5, 11.0), (-2.9, 11.6), (.4, 11.6), (.4, 0)], "Black", at, "x", .15, 40)
    f = BACK - 2.0
    g.turned([(-2.12, 0), (-2.12, 9.1), (-1.9, 9.1), (-1.9, 0)], "Dial", at, "x", 0, 40)
    if g.high():
        z0 = 19.4 - 5.4
        for i in range(21):
            a = math.radians(-46 + 92 * i / 20)
            long, wide = (2.0, .30) if i % 5 == 0 else (1.1, .16)
            kind = "Needle" if i >= 17 else "Print"
            c = 12.3 - long / 2
            hs.finish(hs.box("tick", (.1 * MM, wide * MM, long * MM), ((f - .12) * MM, -c * math.sin(a) * MM, (z0 + c * math.cos(a)) * MM), (a, 0, 0)), g.M[kind], 0)
        for i, t in ((0, "0"), (10, "50"), (20, "100")):
            a = math.radians(-46 + 92 * i / 20)
            text(t, 1.45, (f - .12, -8.9 * math.sin(a), z0 + 8.9 * math.cos(a)), (0, -1, 0), (0, 0, 1))
        text("% CHARGE", 1.0, (f - .12, 0, z0 + 5.7), (0, -1, 0), (0, 0, 1))
        cover = hs.cyl_x("cover", 9.1 * MM, (f - .7) * MM, (f + .1) * MM, 64, z=19.4 * MM)
        hs.cut(cover, hs.box("half", (4 * MM, 20 * MM, 20 * MM), (f * MM, 0, (z0 + 1.6 + 10) * MM)))
        g.fin(cover, "Black", .2)
        g.turned([(-.9, 0), (-.9, .5), (-.5, 1.1), (0, 1.1), (0, 0)], "Steel", ((f - .2) * MM, 0, (z0 - 1.6) * MM), "x", 0, 16)
    # A toggle switch on its nut.
    ngon((BACK + .1, -7.6, .6), "x", 4.4, -1.9, 6, "Steel", .25, .3)
    g.turned([(-4.6, 0), (-4.6, 2.5), (.2, 2.8), (.2, 0)], "Steel", (BACK * MM, -7.6 * MM, .6 * MM), "x", .2, 16)
    g.wire(np.array([(BACK - 4, -7.6, .6), (BACK - 8, -7.8, 2.4), (BACK - 12.5, -8.0, 4.4)]) * MM, 1.25, "Steel", sides=8)
    # The cable's gland and its ribbed sleeve.
    ngon((BACK + .1, 6.6, .6), "x", 7.6, -3.6, 6, "Black", .5, .1)
    ribs = [(.2, 0), (.2, 5.9)]
    x = -3.6
    while x > -13.5:
        r = 5.9 + (x + 3.6) * .09
        ribs = ribs + [(x + .2, r), (x - 1.3, r), (x - 1.35, r - .75), (x - 1.95, r - .75)]
        x -= 2.0
    ribs += [(-13.6, 4.2), (-13.6, 0)]
    if not g.high():
        ribs = [(.2, 0), (.2, 5.7), (-3.6, 5.7), (-13.4, 4.9), (-13.6, 4.1), (-13.6, 0)]
    g.turned(ribs[::-1], "Rubber", (BACK * MM, 6.6 * MM, .6 * MM), "x", .15, 24)


def rear_sight():
    """An offcut of angle, notched with a file."""
    box(-96.8, -83, -9, 9, 34, 35.6, "Flange", .2)
    n = [(-9, 34.2), (-9, 45.4), (-7.4, 47), (-1.9, 47), (-1.9, 41.8), (1.9, 41.8), (1.9, 47), (7.4, 47), (9, 45.4), (9, 34.2)]
    plate(-97, -95.2, n, "Flange", .15)
    for y in (-5.6, 5.6):
        screw((-88, y, 35.6), "z", 2.3, 1.5, turn=y)


def data_plate():
    box(-33, -14, -12, 12, 33.9, 34.45, "Plate", .1)
    for x in (-31.2, -15.8):
        for y in (-10.2, 10.2):
            g.turned([(0, 0), (0, 1.), (.35, .8), (.5, 0)], "Aluminium", (x * MM, y * MM, 34.4 * MM), "z", 0, 10)
    up, r = (1, 0, 0), (0, -1, 0)
    text("PLASMA CUTTER", 1.9, (-18.4, 0, 34.45), r, up)
    text("INPUT 48 V    OUTPUT 60 A", 1.0, (-21.8, 0, 34.45), r, up)
    text("SER. NO. 77031", 1.0, (-24.4, 0, 34.45), r, up)
    text("CAPACITORS HOLD CHARGE", 1.0, (-28.0, 0, 34.45), r, up)


def capacitor():
    """Bigger than anything that fits under the lid, so it's strapped to the outside."""
    y, z = -24.9, 18.6
    at = (0, y * MM, z * MM)
    g.turned([(-85, 0), (-85, 8.0), (-84.6, 8.4), (-26, 8.4), (-25.2, 7.8), (-25.2, 0)], "Sleeve", at, "x", .3, 28)
    g.turned([(-85.5, 0), (-85.5, 5.6), (-85.9, 6.0), (-85.9, 6.6), (-84.8, 6.9), (-84.8, 0)], "Aluminium", at, "x", .12, 28)      # the can's bare end
    g.turned([(-26, 0), (-26, 7.0), (-24.4, 7.0), (-24.4, 0)], "Black", at, "x", .2, 24)
    for dz in (-3.3, 3.3):
        g.turned([(-24.6, 0), (-24.6, 1.8), (-22.8, 1.8), (-22.8, 0)], "Aluminium", (0, y * MM, (z + dz) * MM), "x", .15, 12)
        screw((-22.8, y, z + dz), "x", 1.9, 1.4, "Brass", dz)
    for x in (-76, -37.5):
        g.turned([(x, 0), (x, 9.0), (x + 7, 9.0), (x + 7, 0)], "Steel", at, "x", .15, 28)
        box(x, x + 7, -18.4, -16.8, 7.4, 30, "Steel", .2)
        screw((x + 3.5, -18.4, 9.2), "y", 1.9, -1.3, turn=x)
    run([(-22.6, y, z + 3.3), (-16, y + .4, z + 3.6), (-8, y + 4.5, z + 1), (2, y + 9.5, z - 6), (10, y + 11, z - 8)], 1.5, "Wire", 5)
    run([(-22.6, y, z - 3.3), (-15, y + .2, z - 4.2), (-6, y + 5, z - 8), (4, y + 9.8, z - 12), (12, y + 11, z - 13)], 1.5, "Wire", 5)


# ---------------------------------------------------------------- outside the case
def heat_sink():
    # A web with six fins a side, sawn to length.
    half = [(6.2, -6.3), (14.6, -6.3)]
    for z in (-4.3, 1.0, 6.3, 11.6):
        half += [(14.6, z), (6.4, z + .25), (6.4, z + 3.05), (14.6, z + 3.3)]
    half += [(14.6, 16.9), (6.4, 17.1), (6.4, 19.2), (14.6, 19.4), (14.6, 21.5)]
    plate(-3.4, 57.5, half + [(-y, z) for y, z in half[::-1]], "Aluminium", .12)
    for x in (4.5, 50.5):                   # bolted down through the web
        screw((x, 9.6, 21.5), "z", 2.3, 1.6, turn=x)
        screw((x, -9.6, 21.5), "z", 2.3, 1.6, turn=x + 1)
    # The barrier strip the coils are wired to.
    box(12, 46, -7.2, 7.2, 21.3, 24.6, "Black", .3)
    for x in (12.7, 23.6, 34.4, 45.3):
        box(x - .7, x + .7, -7.2, 7.2, 24.4, 28.8, "Black", .25)
    for x in TERMINALS:
        for y in (-3.7, 3.7):
            box(x - 3.2, x + 3.2, y - 3., y + 3., 24.4, 25.3, "Brass", .15)
            screw((x, y, 25.6), "z", 2.4, 1.5, turn=x + y)


TERMINALS = [18.1, 29.0, 39.8]


def leads():
    """Coil to terminal, each on a crimped fork."""
    rng = np.random.default_rng(4)
    for s in (1, -1):
        for x, (cx, r) in zip(TERMINALS, COILS[::-1]):
            i = TERMINALS.index(x)
            a, b, c = rng.normal(0, .8, 3)
            y0 = s * 3.7
            g.turned([(0, 0), (0, 1.7), (4.2, 1.7), (4.2, 0)], "Aluminium", ((x + 2.6) * MM, y0 * MM, 26.4 * MM), "x", .15, 10)
            y1, z1 = s * (6.4 + 2.7 * i), 26.2 - 1.8 * i
            run([(x + 5, y0, 26.4), (x + 11, y0 + s * (1.4 + a * .5), 30.2 + b), (55, y1, z1 + 2.6 + c * .6), (66, y1 + s, z1 + .8),
                 (cx - 12, s * 9.6, r + 6.2 - 1.2 * i), (cx - 5.4, s * 8.6, math.sqrt(max(r ** 2 - 74, 1)) + 1.2)], 1.25, "Wire", 5)


def cable():
    """35 mm2 welding cable, round the outside."""
    z = -4.2
    run([(-112, 6.6, .6), (-117.5, 7.0, .6), (-122.3, 10.2, .1), (-123.2, 15.6, -1.2), (-119, 20.2, -2.8), (-111, 21.9, z), (-95, 21.6, z),
         (-60, 21.3, z + .3), (-32, 21.4, z), (-10, 21.2, z - .5), (8, 21.0, z + .3), (20, 20.8, z + .8)], 4.1, "Rubber", 5, 0 if g.high() else 10)
    run([(9.5, 21., z + .35), (15, 20.9, z + .6), (22, 20.8, z + .8)], 4.6, "Shrink", 5, 0 if g.high() else 9)
    # The lug: a tinned copper tube crimped on, its end beaten flat and bolted to the gusset.
    y, z = 20.6, z + .9
    rings = []
    for x, hz, hy, c in ((20, 3.7, 3.7, 0), (28, 3.7, 3.7, 0), (30.5, 3.9, 3.0, -.4), (34, 5.6, 1.1, -1.4), (37, 6.4, 1.0, -1.5), (45, 6.4, 1.0, -1.5), (48.6, 4.6, 1.0, -1.5), (49.8, 1.6, 1., -1.5)):
        n = 40 if g.high() else 10
        p = 2. if hy > 2.5 else 6.
        rings.append([(x * MM, (y + c + hy * math.copysign(abs(math.sin(t)) ** (2 / p), math.sin(t))) * MM,
                       (z + hz * math.copysign(abs(math.cos(t)) ** (2 / p), math.cos(t))) * MM) for t in np.linspace(0, 2 * math.pi, n, endpoint=False)])
    ob = g.loft(rings, "Aluminium", .2)
    if g.high():
        for x in (22.6, 26.):               # the crimping tool's bites
            hs.cut(ob, hs.box("bite", (2.2 * MM, 3 * MM, 9 * MM), (x * MM, (y + 4.6) * MM, z * MM)))
    g.turned([(0, 0), (0, 4.8), (.9, 4.8), (.9, 0)], "Steel", (41.5 * MM, (y - .6) * MM, z * MM), "y", .15, 20)
    ngon((41.5, y + .2, z), "y", 4.5, 3.4, 6, "Steel", .3, .4)
    # A rubber-lined clip under one of the lid's screws.
    arc = [(21.35 + 5.0 * math.cos(t), -4.2 + 5.0 * math.sin(t)) for t in np.linspace(math.radians(128), math.radians(-165), 26 if g.high() else 8)]
    band = [(17.4, 7.4), (17.4, 1.2)] + arc
    band = np.array(band)
    d = np.gradient(band, axis=0)
    d /= np.linalg.norm(d, axis=1)[:, None]
    q = np.stack((-d[:, 1], d[:, 0]), 1) * .45
    plate(-54.5, -45.5, [tuple(p) for p in np.concatenate((band + q, (band - q)[::-1]))], "Steel", .12)
    plate(-55.3, -44.7, [(21.35 + 4.6 * math.cos(t), -4.2 + 4.6 * math.sin(t)) for t in np.linspace(0, 2 * math.pi, 30 if g.high() else 10, endpoint=False)], "Rubber", .2)
    ngon((-50, 17.6, 3.4), "y", 3.9, 2.8, 6, "Steel", .3, .2)


# ---------------------------------------------------------------- in front of the flange, everything hangs on three rods
def flange():
    plate(61, 65, lobed(19.6, 5.4), "Flange", .4)
    # Gussets, welded to it and to the tray; the lug is bolted to the left one.
    for s in (1, -1):
        a, b = sorted((s * 17.0, s * 19.0))
        ob = g.fin(hs.prism("gusset", [(x * MM, a * MM, z * MM) for x, z in ((36, -9.4), (61.2, -9.4), (61.2, 7.5), (57, 7.5), (46, 1.2), (36, 1.2))], (0, 2. * MM, 0)), "Steel", .3)
        bead((60.3, s * 19.3, -7.6), (60.3, s * 19.3, 6.6), 1.5)
        box(36, 61, *sorted((s * 15.4, s * 17.2)), -9.5, -6.5, "Steel", .2)
    for x in (57.2, 65.2):
        for a in ROD_AT:
            ngon((x, ROD_R * math.cos(a), ROD_R * math.sin(a)), "x", 3.2, 2.5 if x > 60 else 2.4, 6, "Steel", .2, a * 2)


def rods():
    thread = lambda x, t, r: -.32 * np.abs(2 * ((x / .5 - t / (2 * math.pi)) % 1) - 1)
    for a in ROD_AT:
        y, z = ROD_R * math.cos(a), ROD_R * math.sin(a)
        g.turned([(55.5, 0), (55.5, 1.5), (148, 1.5), (148, 0)], "Steel", (0, y * MM, z * MM), "x", 0, 12)
        for (x0, _), (x1, _) in zip(COILS[:-1], COILS[1:]):
            g.turned([(x0 + 6.8, 0), (x0 + 6.8, 2.6), (x1 - 6.8, 2.6), (x1 - 6.8, 0)], "Aluminium", (0, y * MM, z * MM), "x", .1, 14)
        for x in (76.6, 128.9, 143.4):
            ngon((x, y, z), "x", 3.2, 2.5, 6, "Steel", .2, a * 3 + x)


def coils():
    for i, (x, r) in enumerate(COILS):
        for s in (-1, 1):
            plate(*sorted((x + s * 5.3, x + s * 6.8)), lobed(r + 1.5, 4.2), "Former", .2)
        n = 7
        prof = [(x - 5.4, r - 3.)]
        if g.high():
            for k in range(n):
                c = x - 5.4 + 10.8 * (k + .5) / n
                prof += [(c + .77 * math.cos(t), r - .77 + .77 * math.sin(t)) for t in np.linspace(math.pi * .97, math.pi * .03, 9)]
        else:
            prof += [(x - 5.4, r - .2), (x + 5.4, r - .2)]
        prof += [(x + 5.4, r - 3.)]
        g.turned(prof, "Copper", b=0, verts=56)


def torch():
    ngon((65, 0, 0), "x", 12.6, 6.2, 6, "Brass", .5, .2)
    g.turned([(71.2, 0), (71.2, 11.4), (74, 11.4), (74, 0)], "Brass", b=.3, verts=32)
    # The grey composite cup, stepped like the ones in the shops, and the copper shield screwed into it.
    g.turned([(130.4, 0), (130.4, 14.6), (133.6, 14.6), (134.4, 13.4), (138.4, 12.6), (139.2, 11.4), (142.6, 10.6), (143.2, 9.6), (143.2, 0)], "Composite", b=.4, verts=40)
    knurl = lambda x, t, r: -.22 * np.abs(2 * ((t * 60 / (2 * math.pi)) % 1) - 1) * (143.2 < x < 146)
    ob = g.turned([(143., 0), (143., 9.4), (146.2, 9.4), (147., 8.7), (151.6, 5.0), (152.2, 3.9), (153.4, 3.6), (153.6, 1.5), (151.8, 1.3), (151.8, 0)], "Shield", b=.2, verts=36, relief=knurl)
    if g.high():
        for k in range(8):
            a = k * math.pi / 4
            hs.cut(ob, hs.cyl_between("port", V((149.2, 7 * math.cos(a), 7 * math.sin(a))) * MM, V((151.2, 2.8 * math.cos(a), 2.8 * math.sin(a))) * MM, .5 * MM, 12))


def ring_guard():
    """A slice of heavy tube: the drag guard. Its slots let the gas out."""
    n = 40
    ob = hs.cyl_x("ring", 23.5 * MM, 145.8 * MM, 155.5 * MM, n)
    hs.cut(ob, hs.cyl_x("bore", 18.5 * MM, 140 * MM, 162 * MM, n, fixed=not g.high()))
    for k in range(3):
        a = math.pi / 6 + k * math.pi / 3
        hs.cut(ob, hs.box("gas", (4.4 * MM, 60 * MM, 5.6 * MM), (155.4 * MM, 0, 0), (a, 0, 0)))
    g.fin(ob, "Ring", .4)


def field_light():
    tube(71, 131, 13.7, 13.7, "Glow")
    tube(147.4, 153.2, 18.35, 18.35, "Glow", 20, True)


def front_sight():
    """A bolt filed to a post, its tip built up with brazing rod so it shows."""
    ngon((63, 0, 25.4), "z", 3.9, 3.0, 6, "Steel", .25)
    g.turned([(28, 0), (28, 2.2), (39, 2.2), (39.8, 1.5), (42.4, 1.35), (42.4, 0)], "Steel", (63 * MM, 0, 0), "z", .1, 14)
    g.turned([(42.2, 0), (42.2, 1.4), (45.0, 1.15), (45.4, .8), (45.4, 0)], "Brass", (63 * MM, 0, 0), "z", 0, 12)


# ---------------------------------------------------------------- the power cell
def cell():
    st = [(GRIP_TOP + AXIS * h + V((0, 0, -.002)), FWD, RIGHT, GRIP_HD * .62 * k, GRIP_HW * .62 * k) for h, k in ((0., .9), (.10, .9), (.112, 1.))]
    g.fin(hs.loft("cell", st, power=4.), "Aluminium", .5)
    base = GRIP_TOP + AXIS * .112
    boot = [(.078, .90, .88), (.1035, .97, .95)] + ([(.1040, .94, .92), (.1052, .94, .92), (.1057, .97, .95), (.1072, .97, .95), (.1077, .94, .92), (.1089, .94, .92), (.1094, .97, .95)] if g.high() else []) + [(.1125, .98, .96)]
    g.fin(hs.loft("boot", [(GRIP_TOP + AXIS * h, FWD, RIGHT, GRIP_HD * d, GRIP_HW * w) for h, d, w in boot], power=2.6), "Black", .2 if g.high() else 0)
    g.fin(hs.loft("cap", [(base + AXIS * h, FWD, RIGHT, GRIP_HD * d, GRIP_HW * w) for h, d, w in ((0, 1.04, 1.06), (.0095, 1.04, 1.06), (.012, 1., 1.02))], power=3.), "Paint", .5)
    for s in (1, -1):
        c = base + AXIS * .0118 + FWD * (.0165 * s)
        g.fin(hs.cyl_between("screw", c, c + AXIS * .0014, .0026, 14), "Steel", .15)
    for s in (1, -1):                       # contacts
        c = GRIP_TOP + FWD * (.008 * s) + V((0, 0, .0002))
        g.fin(hs.box("contact", (.006, .007, .0026), c), "Copper", .3)


def cell_light():
    base = GRIP_TOP + AXIS * .112 + AXIS * .005
    box(*[q for i, h in ((0, 5.), (1, .8), (2, 1.5)) for q in ((base + V((0, -.0164, 0)))[i] * 1000 - h, (base + V((0, -.0164, 0)))[i] * 1000 + h)], "Glow", 0)


def needle():
    """At zero, a part of its own: the game swings it 92 degrees to 100 with the charge (`ViewmodelRig.set_meter`)."""
    a = math.radians(-46)
    hs.finish(hs.box("needle", (.16 * MM, .42 * MM, 9.2 * MM), (NEEDLE_AT[0], -7. * math.sin(a) * MM, NEEDLE_AT[2] + 7. * math.cos(a) * MM), (a, 0, 0)), g.M["Print"], 0)


NEEDLE_AT = ((BACK - 2.5) * MM, 0, 14. * MM)
GROUPS = [("body", [frame, tape, clamp, tray, lid, louvres, back_panel, rear_sight, data_plate, capacitor, heat_sink, leads, cable,
                    flange, rods, coils, torch, ring_guard, front_sight]),
          ("magazine", [cell]), ("glow", [louvre_light, vent_light, field_light, cell_light]),
          ("needle", [needle])]


def closeup(c, n, name):
    """More texture on what the shooter faces: the back, the top, the left."""
    x, z = c.x * 1000, c.z * 1000
    if name == "Glow":
        return .06                          # the game paints it
    f = 1.
    if x < -95 and n.x < -.35 and z > -8:
        f = 2.0 if name in ("Dial", "Panel") else 1.5
    elif x < 0 and n.z > .6 and z > 30:
        f = 1.35
    elif n.y > .5 and z > -10:
        f = 1.15
    if n.y < -.5:
        f *= .72
    if n.z < -.6:
        f *= .6
    if n.x > .6:
        f *= .75
    if name in ("Dark", "Tape", "Polymer"):
        f *= .8
    return f


if "--preview" in argv:
    d = {"high": hs.HIGH, "low": hs.LOW}[option("--detail", "low")]
    ob = g.assemble(GROUPS, d)
    g.settle(ob)
    g.snapshots([ob], option("--preview", "/tmp"), option("--views", "side,left,eye,rear").split(","), d["name"])
else:
    g.produce(GROUPS, hs.LOW, "slagger", "assets/weapons/slagger/slagger.gltf", os.path.join(HERE, "finish.py"),
              os.path.abspath(option("--maps", "/tmp/slagger_maps")), 2048, 2048, closeup=closeup, lamps=4., pivots={"needle": NEEDLE_AT})
