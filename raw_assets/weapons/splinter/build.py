"""K-40 "Splinter": a trials shard carbine cut down from a full-length rail rifle (docs/design.md 4.22).

Forty were made in Kunming and sent down the line unpainted, the numbers stamped by hand. It has the RC-6's bore,
grip and sight line, so the operative's rail-carbine hands fit it. Everything else is shorter and left open: four
stages instead of six with the windings bare between raked steel vertebrae, two capacitor cans where the stock was,
a muzzle of four ground tungsten prongs, and the magazine's forty slivers standing in the open along the top.

Axes: +X = muzzle, +Z = up, -Y = the gun's RIGHT side. Origin = bore axis above the grip. Metres; the shape
helpers take millimetres.

Parts: body, magazine, mag_rounds (the slivers, unbaked; UV.x = slot from the front), mag_follower, slide (the feed
dogs), vent (the dorsal blades), glow (lamps), lens.

Run:
  tools/blender.sh raw_assets/weapons/splinter/build.py --out assets/weapons/splinter/splinter.gltf --tex 4096
  A fast look at the HIGH model (no bake): --preview /tmp/splinter.png --samples 24 --only side,fp
"""
import argparse
import math
import os
import sys

import bpy  # first: the PyPI bpy module provides bmesh/mathutils
import bmesh
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "..", "_lib"))
import bakeutil  # noqa: E402
import hardsurface as hs  # noqa: E402

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
ap = argparse.ArgumentParser()
ap.add_argument("--out", default="", help=".gltf path; enables bake + export")
ap.add_argument("--tex", type=int, default=4096)
ap.add_argument("--maps", default="/tmp/splinter_maps", help="scratch maps for finish.py")
ap.add_argument("--preview", default="", help="preview stem; renders <stem>_<shot>.png")
ap.add_argument("--samples", type=int, default=64)
ap.add_argument("--res", default="1600x900")
ap.add_argument("--only", default="", help="comma list of preview shots")
args = ap.parse_args(argv)

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
V = Vector
mat = hs.material
MM = .001

# ---------------------------------------------------------------- materials (finish.py decides how each one looks)
M_STEEL = mat("steel", (.30, .30, .295), .36, 1, wear=(.6, .6, .6), brushed=.12)
M_SCALE = mat("scale", (.040, .042, .048), .46, .7, wear=(.42, .42, .42), bump_scale=900, bump_strength=.1)
M_TUNG = mat("tungsten", (.20, .195, .185), .27, 1, wear=(.7, .7, .68), wear_rough=.15, brushed=.1)
M_COPPER = mat("copper", (.55, .205, .085), .30, 1, wear=(.95, .7, .5))
M_CERAM = mat("ceramic", (.42, .39, .33), .5, 0)
M_CAN = mat("can", (.23, .235, .24), .42, .9, brushed=.05)
M_PHEN = mat("phenolic", (.085, .036, .016), .45, 0)
M_POLY = mat("polymer", (.019, .020, .021), .62, 0, bump_scale=1600, bump_strength=.25)
M_BRAID = mat("braid", (.017, .018, .019), .7, .1, bump_scale=900, bump_strength=.5)
M_RUBBER = mat("rubber", (.013, .014, .015), .85, 0)
M_VOID = mat("void", (.004, .004, .005), .8, 0)
M_STAMP = mat("stamp", (.012, .012, .013), .7, .2)
M_GLOW = mat("status", (.18, .3, .31), .3, 0, emission=((.55, .82, .85), 1.65))
MATERIALS = [M_STEEL, M_SCALE, M_TUNG, M_COPPER, M_CERAM, M_CAN, M_PHEN, M_POLY, M_BRAID, M_RUBBER, M_VOID,
             M_STAMP, M_GLOW]

PART_IDS = {"body": 0, "magazine": 1, "vent": 2, "glow": 3, "slide": 4, "mag_follower": 5}
CURRENT = ["body"]
PART_OF = {}
STAGES = [128 + 40 * i for i in range(4)]      # rail_lamps.gdshader counts the same 40 mm
SIGHT_Z = 88                                    # the RC-6's line, mm over the bore
RAKE = 15                                       # how far a vertebra leans forward over its height


def part(name):
    CURRENT[0] = name


def high():
    return hs.D["name"] == "high"


def put(ob, m, bevel=.0005, lb=True, **kw):
    """lb=False: the low mesh gets no bevel of its own here (the bake carries it)."""
    PART_OF[ob.name] = CURRENT[0]
    hs.finish(ob, m, bevel=bevel if lb or high() else 0, **kw)
    return ob


def block(name, x0, x1, w, bottom, top, m, corner=3, y=0, edge=.0006, lb=True, rake=0.):
    a, b = y - w / 2, y + w / 2
    r = min(corner, w * .45, (top - bottom) * .45)
    ring = [(a + r, bottom), (b - r, bottom), (b, bottom + r), (b, top - r), (b - r, top), (a + r, top), (a, top - r),
            (a, bottom + r)]
    ob = hs.section(name, [(u * MM, v * MM) for u, v in ring], x0 * MM, x1 * MM)
    for v in ob.data.vertices:
        v.co.x += v.co.z / .034 * rake * .5 * MM
    return put(ob, m, edge, lb)


def slab(name, loc, size, m, bevel=.00035, lb=False, rot=(0, 0, 0)):
    return put(hs.box(name, V(size) * MM, V(loc) * MM, rot), m, bevel, lb)


def plate(name, xz, width, y, m, bevel=.0008, holes=(), lb=True):
    """A flame-cut plate standing in the XZ plane, `holes` cut clean through it."""
    ob = hs.side_profile(name, [(x * MM, z * MM) for x, z in xz], width * MM, y * MM)
    for i, hole in enumerate(holes):
        hs.cut(ob, hs.side_profile(f"{name}_hole{i}", [(x * MM, z * MM) for x, z in hole], .06, y * MM))
    return put(ob, m, bevel, lb, angle=25)


def rod(name, r, x0, x1, y, z, m, verts=20, bevel=.0005, lb=True):
    return put(hs.cyl_x(name, r * MM, x0 * MM, x1 * MM, verts=verts, y=y * MM, z=z * MM), m, bevel, lb)


def bolt(x, y, z, r=3.1, m=None):
    side = 1 if y > 0 else -1
    put(hs.cyl_y("seat", r * MM, .0016, (x * MM, y * MM, z * MM), verts=20), m or M_TUNG, .0003, False)
    put(hs.cyl_y("socket", r * .55 * MM, .0005, (x * MM, (y + side * .85) * MM, z * MM), verts=6), M_VOID, 0)


def stamp(body, x, y, z, size, turn=0., lift=0., m=None):
    """One blow of the hammer a figure: no two sit straight. Read from outside on either flank."""
    if not high():
        return
    side = 1 if y > 0 else -1
    wander = [(.0, .0), (.35, -3.2), (-.25, 2.4), (.15, 1.2), (-.4, -2.1), (.3, 3.4), (-.1, -1.0), (.25, 2.0)]
    pen = 0.
    for i, ch in enumerate(body):
        dz, deg = wander[(i * 3 + int(abs(x))) % len(wander)]
        if ch != " ":
            ob = hs.text("stamp", ch, size * MM, ((x - side * pen) * MM, y * MM, (z + dz + lift) * MM),
                         (math.pi / 2, math.radians(deg + turn) * -side, math.pi if side > 0 else 0), m or M_STAMP)
            PART_OF[ob.name] = CURRENT[0]
        pen += size * (.34 if ch == " " else .98 if ord(ch) > 0x2e80 else .66)


# ---------------------------------------------------------------- receiver and the open stock
def build_receiver():
    # One billet. Flame-cut cheek plates are bolted to it, and the supply bus runs past their windows.
    plate("billet", [(-150, 28), (40, 28), (112, 31), (112, -31), (40, -33), (-104, -33), (-150, -14)], 46, 0, M_STEEL,
          .0016)
    for s in (-1, 1):
        cheek = [(-146, 27), (26, 27), (38, 17), (38, -20), (27, -32), (-100, -32), (-146, -13)]
        windows = [[(x - 13, -2), (x + 9, -2), (x + 17, 19), (x - 5, 19)] for x in (-118, -84, -50)]
        plate("cheek", cheek, 6.5, s * 25.5, M_SCALE, .0011, windows)
        for x in (-118, -84, -50):
            slab("bus", (x + 2, s * 23.6, 8.5), (40, 3, 11), M_COPPER)
            slab("tie", (x + 2, s * 25.4, 8.5), (4, 1.6, 15), M_PHEN, rot=(0, .36, 0))
        for x, z in ((-137, 20), (-137, -9), (-94, -25), (18, -25), (31, 12)):
            bolt(x, s * 29.2, z)
        # Ground bright along the top, where the plate was dressed by hand.
        slab("dressed", (-60, s * 27.6, 25.2), (168, 2.6, 2.6), M_STEEL)
        # The trunnion block that takes the sight, the first stage and the shot.
        block("trunnion", 38, 112, 12, -30, 40, M_STEEL, 3.5, y=s * 28, edge=.0012)
        slab("terminal", (52, s * 35, 4), (15, 5, 24), M_PHEN, .0008, True)
        slab("strap", (74, s * 35.2, 9), (44, 3.4, 9), M_COPPER, .0005, True)
        bolt(52, s * 38, 10, 3.6)
        bolt(52, s * 38, -3, 3.6)
        bolt(92, s * 37.4, 9, 3.6)
        bolt(100, s * 34.2, -20, 3.4)
        bolt(68, s * 34.2, -20, 3.4)
        # Braided lead from the cans to the first stage, tied where it was hanging loose.
        path = [(-166, s * 26, -7), (-142, s * 32.5, -16), (-96, s * 33.5, -19), (-30, s * 33, -11), (30, s * 35, -16),
                (62, s * 37.5, -12), (94, s * 36.5, -13), (116, s * 33, -12)]
        PART_OF_ob = hs.tube_path("lead", [V(p) * MM for p in path], .0042, resolution=6 if high() else 2)
        put(PART_OF_ob, M_BRAID, 0)
        for x, y, z in ((-138, 32.7, -16.2), (24, 34.9, -15.6), (100, 36.2, -13)):
            rod("ferrule", 5.4, x - 5, x + 5, s * y, z, M_STEEL, 16, .0005, False)
    # Numbers stamped by hand, into the bare block where nobody could miss them, and again on the plates.
    stamp("17", 69, 34.1, 18, 16)
    stamp("试", 84, -34.1, 18, 15)
    stamp("昆明", -34, 29.0, -25, 10, m=M_STEEL)
    stamp("17/40", -84, 29.0, -24, 10, m=M_STEEL)
    stamp("K-40", -18, -29.0, -14, 13, m=M_STEEL)
    stamp("W 1.1 G", -20, -29.0, -26, 7, m=M_STEEL)


def build_stock():
    # What was left when they took the stock off: a strut, a plate and the two cans it used to hide.
    plate("strut", [(-96, -31), (-250, -84), (-262, -84), (-262, -66), (-176, -36), (-140, -16), (-104, -16)], 15, 0, M_SCALE,
          .0014, [[(-246, -75), (-236, -66), (-206, -56), (-196, -58)], [(-186, -52), (-178, -44), (-152, -31), (-140, -37)]])
    block("butt", -270, -261, 46, -88, 35, M_STEEL, 7, edge=.0016)
    block("pad", -278, -270, 44, -86, 33, M_RUBBER, 7, edge=.002)
    for z in (-76, -60, 14, 27):
        slab("pad_rib", (-278.4, 0, z), (1.6, 38, 4), M_RUBBER)
    for s in (-1, 1):
        rod("can", 16.2, -244, -158, s * 17.4, -3, M_CAN, 36, .0016)
        rod("cap_rear", 16.8, -250, -241, s * 17.4, -3, M_PHEN, 36, .0009)
        rod("cap_front", 16.8, -160, -150, s * 17.4, -3, M_PHEN, 36, .0009)
        for x in (-226, -182):
            rod("band", 17.6, x - 5, x + 5, s * 17.4, -3, M_STEEL, 36, .0006, False)
            slab("band_ear", (x, s * 35, -3), (9, 5, 9), M_STEEL)
            bolt(x, s * 37.6, -3, 2.9)
        rod("stud", 4, -256, -248, s * 17.4, -3, M_COPPER, 12, .0006, False)
        rod("rail_tube", 5, -264, -146, s * 15, 24, M_STEEL, 18, .0005)
        for x in (-204, -196, -212):
            rod("crimp", 16.5, x - 1.2, x + 1.2, s * 17.4, -3, M_SCALE, 32, 0)
    slab("link", (-254.5, 0, -3), (3, 46, 9), M_COPPER, .0005, True)
    slab("saddle", (-204, 0, 20), (18, 34, 8), M_SCALE, .001, True)


# ---------------------------------------------------------------- the accelerator
def build_accelerator():
    for s in (-1, 1):
        block("contact", 108, 300, 18, 8.5 * s - 4, 8.5 * s + 4, M_COPPER, 1)
        block("insulator", 108, 290, 26, 15.5 * s - 3, 15.5 * s + 3, M_CERAM, 1, lb=False)
    block("keel", 107, 222, 40, -40, -27, M_SCALE, 5)
    for i, x in enumerate(STAGES):
        # A vertebra leans into the shot. Between two of them, the winding.
        block("vertebra", x - 9, x + 9, 64, -33, 34, M_STEEL, 11, edge=.0013, rake=RAKE)
        block("crest", x - 9.5, x + 9.5, 42, 27, 36.5, M_SCALE, 3, rake=RAKE, lb=False)
        for s in (-1, 1):
            shoe = [(x - 11, -21), (x + 2, -21), (x + 10, 21), (x - 3, 21)]
            plate("shoe", shoe, 6, s * 33, M_SCALE, .0009)
            bolt(x - 4, s * 36.4, -14, 3.3)
            bolt(x + 3, s * 36.4, 14, 3.3)
            slab("bezel", (x, s * 36.2, 0), (11, 1.4, 7), M_VOID)
            part("glow")
            slab("lamp", (x, s * 37.1, 0), (8, 1, 3.2), M_GLOW, 0)
            part("body")
        if i < 3:
            wind(x + 20)
    wind(106, 7)
    # Each dorsal blade stands on two pins and lifts clear of the heat.
    for x in STAGES:
        for s in (-1, 1):
            put(hs.cyl_z("pin", .0024, .016, ((x + 2) * MM, s * .010, .034), verts=10), M_TUNG, 0)
        part("vent")
        fin = [(x - 17, 37.5), (x + 14, 37.5), (x + 21, 52), (x + 8, 52), (x - 11, 42.5)]
        for s in (-1, 1):
            plate("dorsal", fin, 3.2, s * 10, M_TUNG, .0009)
        slab("bridge", (x - 1, 0, 39.3), (22, 22, 3.6), M_SCALE, .0006)
        part("body")
    part("vent")
    for s in (-1, 1):
        slab("vent_tie", (188, s * 15.5, 38.6), (150, 4, 3), M_STEEL, .0006, True)
    part("body")


def wind(x, n=9):
    """One racetrack coil: bare copper strip on edge, nine turns, and the varnished former under it."""
    width = n * 2.35
    block("former", x - width / 2 - 1, x + width / 2 + 1, 45, -22.5, 23.5, M_PHEN, 8, rake=RAKE, lb=False)
    if high():
        for k in range(n):
            at = x + (k - (n - 1) / 2) * 2.35
            block("turn", at - .85, at + .85, 53, -26.5, 27.5, M_COPPER, 11, edge=.0004, rake=RAKE)
    else:
        block("turns", x - width / 2, x + width / 2, 53, -26.5, 27.5, M_COPPER, 11, rake=RAKE)


def build_muzzle():
    """Four ground prongs. The shard leaves between them with the field still on it."""
    block("collar", 262, 283, 66, -36, 37, M_SCALE, 12, edge=.0014, rake=RAKE)
    for s in (-1, 1):
        for z in (-23, 23):
            bolt(274 + z * .2, s * 33.6, z, 4.2)
        block("collar_bolt", 283, 289, 9, s * 27 - 4.5, s * 27 + 4.5, M_TUNG, 3, y=s * 13, lb=False)
        block("collar_bolt", 283, 289, 9, s * 27 - 4.5, s * 27 + 4.5, M_TUNG, 3, y=-s * 13, lb=False)

    def blade(name, stations, spin):
        """Flat on the bore, ground to a chisel edge outside. Stations: x, near and far from the bore, half widths."""
        rings = []
        for x, near, far, wide, top in stations:
            knee = near + (far - near) * .42
            ring = [(-wide, near), (wide, near), (wide, knee), (top, far), (-top, far), (-wide, knee)]
            c, s_ = round(math.cos(spin), 6), round(math.sin(spin), 6)
            rings.append([(x * MM, (y * c - o * s_) * MM, (y * s_ + o * c) * MM) for y, o in ring])
        bm = bmesh.new()
        vs = [[bm.verts.new(p) for p in ring] for ring in rings]
        for r0, r1 in zip(vs[:-1], vs[1:]):
            for i in range(6):
                bm.faces.new((r0[i], r0[(i + 1) % 6], r1[(i + 1) % 6], r1[i]))
        bm.faces.new(list(reversed(vs[0])))
        bm.faces.new(vs[-1])
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        put(hs.mesh_object(name, bm), M_TUNG, .0004, angle=12, smooth=False)
    blade("beak", [(274, 5, 28, 14, 9), (292, 5, 26, 14, 8), (316, 5, 18.5, 11.5, 5), (342, 5.4, 7.2, 3.2, 1.6)], 0)
    blade("chin", [(274, 5, 28, 14, 9), (290, 5, 25, 14, 8), (309, 5, 17.5, 11.5, 5), (330, 5.4, 7.2, 3.2, 1.6)], math.pi)
    for s in (-1, 1):
        blade("fang", [(274, 17, 31, 9, 5), (288, 17, 29, 9, 4.5), (304, 17.4, 24, 6.5, 3), (318, 18, 19.6, 2, 1)],
              -s * math.pi / 2)
        slab("gap_shoe", (283, s * 15, 0), (18, 4, 8), M_CERAM)


# ---------------------------------------------------------------- top feed: forty slivers in the open
ROUNDS, FIRST, PITCH = 40, -27., 3.95


def build_magazine():
    part("magazine")
    block("tray", -206, 36, 46, 30, 41, M_SCALE, 2)
    for s in (-1, 1):
        wall = [(-206, 40), (36, 40), (36, 60), (-14, 60), (-22, 54), (-190, 54), (-206, 62)]
        plate("wall", wall, 3.6, s * 20.5, M_STEEL, .0009,
              [[(x - 11, 44), (x + 8, 44), (x + 12, 50.5), (x - 7, 50.5)] for x in range(-172, -26, 29)])
        slab("lip", (-106, s * 17.5, 54.2), (168, 5, 2.2), M_STEEL, .0006, True)
    block("nose", -15, 36, 47, 40, 64, M_STEEL, 4, edge=.0011)
    plate("nose_rake", [(-15, 62), (36, 62), (36, 68), (4, 68)], 30, 0, M_SCALE, .001)
    for x in (-6, 2, 10, 18, 26):
        for s in (-1, 1):
            slab("serration", (x, s * 23.4, 51), (3.4, 2.4, 19), M_SCALE, rot=(0, .30, 0))
    block("heel", -214, -190, 49, 31, 64, M_SCALE, 5, edge=.0013)
    slab("pull", (-218, 0, 47), (9, 30, 5), M_STEEL, .0012, True)
    for s in (-1, 1):
        slab("pull_arm", (-209, s * 17, 47), (20, 5, 5), M_STEEL, .001, True)
        bolt(-202, s * 24.7, 47, 3)
    # Three straps keep them in. Nothing else covers them.
    for x in (-154, -99, -44):
        slab("strap", (x, 0, 62.2), (5, 40, 1.8), M_STEEL, .0005, True)
        for s in (-1, 1):
            slab("strap_leg", (x, s * 20.6, 58), (5, 3.4, 9.5), M_STEEL, .0005, True)
    slab("floor", (-104, 0, 41.5), (170, 34, 1), M_VOID, 0)
    if high():
        ob = hs.text("count", "40", .013, (-.2085, -.0085, .0641), (0, 0, 0), M_STAMP)
        PART_OF[ob.name] = "magazine"
    part("mag_follower")
    block("follower", -190, -184, 31, 41, 55, M_PHEN, 2, lb=False)
    slab("follower_tab", (-187, 0, 57), (4, 12, 6), M_STEEL, .0006)
    part("body")


def slivers():
    """One unbaked mesh: two staggered files of blades, points up and forward. UV.x is the slot from the front."""
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    lean = math.radians(27)
    along, up = V((math.cos(lean), 0, math.sin(lean))), V((-math.sin(lean), 0, math.cos(lean)))
    for i in range(ROUNDS):
        y = (7.4 if i % 2 else -7.4) + (.5 if i % 3 == 0 else -.2)
        root = V((FIRST - i * PITCH - 4, y, 43.5))
        mid = root + along * 9
        ring = [mid + up * .95, mid + V((0, 6.3, 0)), mid - up * .95, mid - V((0, 6.3, 0))]
        tip, tail = root + along * 27, root
        vs = [bm.verts.new(p * MM) for p in (*ring, tip, tail)]
        for k in range(4):
            n = (k + 1) % 4
            for tri, shade in (((vs[k], vs[n], vs[4]), .25), ((vs[n], vs[k], vs[5]), .75)):
                f = bm.faces.new(tri)
                f.smooth = False
                for loop in f.loops:
                    loop[uv].uv = (i + shade, .5)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    ob = hs.mesh_object("mag_rounds", bm)
    ob.data.materials.append(M_TUNG)
    return ob


# ---------------------------------------------------------------- the sight
def build_sight():
    """Two blades and a pane. Nothing over the top, so a man crossing it is never hidden."""
    for s in (-1, 1):
        wing = [(42, 36), (106, 36), (108, 56), (103, 88), (97, 108), (84, 108), (64, 78), (50, 60), (42, 52)]
        plate("wing", wing, 6.2, s * 31, M_STEEL, .0014,
              [[(79, 48), (98, 48), (96, 66), (91, 84), (85, 84), (71, 62)]], lb=True)
        plate("wing_skin", [(46, 39), (73, 39), (67, 62), (82, 87), (92, 87), (92, 103), (86, 103), (67, 76), (53, 58), (46, 50)], 1.6, s * 34.6, M_SCALE,
              .0005)
        slab("wing_bus", (87, s * 31, 62), (3.4, 4.4, 40), M_COPPER, rot=(0, -.27, 0))
        bolt(57, s * 35.2, 47, 3.3)
        # The dark inner cheek, all the eye sees of the blade.
        face = [(20, 72), (28.2, 72), (28.2, 104), (26.6, 107), (25.6, 103), (22.6, 78)]
        put(hs.section("gasket", [(s * y * MM, z * MM) for y, z in face], .074, .090), M_RUBBER, .0003)
        # Two filed lines and a dab of white: where the eye goes before the dot is up.
        slab("witness", (72.5, s * 30.6, 80), (1.2, 2.0, 15), M_CERAM, 0, rot=(0, .52, 0))
    block("bridge", 42, 108, 58, 34, 66, M_SCALE, 4, edge=.0012)
    block("hood", 46, 106, 40, 64, 72, M_STEEL, 3, edge=.0009)
    block("emitter_recess", 56, 74, 18, 71.2, 73.4, M_VOID, 1.2, lb=False)
    block("charge_bezel", 41.4, 47, 36, 65.8, 72.6, M_VOID, 1.2, lb=False)
    part("glow")
    for i in range(4):
        slab("charge", (41.1, 12.9 - 8.6 * i, 69.2), (.8, 6.4, 2.7), M_GLOW, 0)
    part("body")


def open_glass(body):
    outline = [(-19, 72), (19, 72), (22.8, 78), (25.5, 102), (22.7, 106), (-22.7, 106), (-25.5, 102), (-22.8, 78)]
    return hs.reflex_lens(body, [(y * MM, z * MM) for y, z in outline], .077, .208, (.03, .095, .155))


# ---------------------------------------------------------------- what moves with each shot
def build_dogs():
    """The feed dogs: a bright bar down each flank that snatches the next sliver, four hundred times a minute."""
    part("slide")
    for s in (-1, 1):
        slab("dog", (-16, s * 31.8, 21), (92, 4, 7), M_TUNG, .0009, True)
        plate("dog_claw", [(18, 17), (34, 17), (34, 36), (26, 40), (18, 30)], 4, s * 31.8, M_TUNG, .0008)
        for k in range(5):
            slab("dog_rib", (-54 + k * 5, s * 34.2, 21), (2.2, 2.2, 6.4), M_TUNG, .0003)
    part("body")


# ---------------------------------------------------------------- the hands' end of it (the RC-6's grips: the arms fit)
REC_Z0 = -.032
FORE_TOP = V((.168, 0, -.036))
FORE_AXIS = V((.022, 0, -.094)).normalized()


def build_grips():
    grip = hs.side_profile("grip", [
        (-.022, REC_Z0), (-.027, -.054), (-.056, -.134), (-.061, -.138), (-.103, -.138), (-.107, -.132), (-.081, -.046),
        (-.095, REC_Z0)], .030)
    groove = hs.cyl_y("finger_groove", .0068, .06, (-.0300, 0, -.0745), verts=32)
    hs.linear_array(groove, 3, (-.0071, 0, -.0197))
    hs.cut(grip, groove)
    put(grip, M_POLY, .0016)
    # Bare frame showing through behind the hand, and out past the heel.
    plate("backstrap", [(-88, -33), (-98, -33), (-86, -46), (-111, -131), (-106, -146), (-54, -146), (-58, -138), (-102, -138),
                        (-79, -47)], 11, 0, M_STEEL, .0008)
    plate("trigger", [(12, -33), (18, -33), (16, -41), (21, -51), (15, -53), (8, -41)], 5.5, 0, M_STEEL, .0005)
    guard = [(44, -32), (50, -32), (45, -58), (38, -64), (-22, -64), (-28, -57), (-20, -58), (36, -58.5), (40, -54)]
    plate("guard", guard, 13, 0, M_SCALE, .0009)
    for s in (-1, 1):
        put(hs.cyl_y("selector", .0055, .004, (-.012, s * .030, -.021), verts=24), M_STEEL, .0008)
        slab("selector_lever", (-5, s * 32.4, -19), (13, 2.4, 3.6), M_STEEL, .0006, rot=(0, -.35, 0))
    fwd, right = V((-FORE_AXIS.z, 0, FORE_AXIS.x)), V((0, -1, 0))
    st = [(FORE_TOP + FORE_AXIS * h, fwd, right, hd, hw) for h, hd, hw in (
        (-.012, .0175, .0165), (.006, .0163, .0153), (.03, .0168, .0158), (.06, .0170, .0160), (.086, .0172, .0162),
        (.096, .0166, .0156))]
    put(hs.loft("foregrip", st, power=2.4), M_POLY, .0015, angle=40)
    # A flame-cut blade down the front of it, and a toe for when the magazine's out.
    at = lambda h, f: ((FORE_TOP + FORE_AXIS * h + fwd * f) / MM)
    blade = [at(-.004, .012), at(-.004, .026), at(.020, .0215), at(.084, .0205), at(.118, .030), at(.108, .008), at(.098, -.019),
             at(.092, -.019), at(.092, .012)]
    plate("toe", [(p.x, p.z) for p in blade], 9, 0, M_STEEL, .0011)
    slab("fore_mount", (172, 0, -41), (52, 27, 9), M_SCALE, .0012, True)
    for s in (-1, 1):
        bolt(156, s * 13.8, -41, 2.6)
        bolt(190, s * 13.8, -41, 2.6)


# ---------------------------------------------------------------- build
def build(detail, name):
    hs.set_detail(detail)
    PART_OF.clear()
    part("body")
    for step in (build_receiver, build_stock, build_accelerator, build_muzzle, build_magazine, build_sight, build_dogs,
                 build_grips):
        step()
    bpy.ops.object.select_all(action="DESELECT")
    for ob in hs.PARTS:
        ob.select_set(True)
    bpy.context.view_layer.objects.active = hs.PARTS[0]
    bpy.ops.object.convert(target="MESH")
    for ob in list(hs.PARTS):
        pid = PART_IDS[PART_OF.get(ob.name, "body")]
        attr = ob.data.attributes.new("part_id", "INT", "FACE")
        attr.data.foreach_set("value", [pid] * len(ob.data.polygons))
    joined = hs.join_parts(name)
    print(f"splinter {detail['name']}: {bakeutil.tri_count(joined)} tris")
    return joined


def split_parts(low):
    objs = {}
    for pname, pid in PART_IDS.items():
        ob = low.copy()
        ob.data = low.data.copy()
        ob.name = ob.data.name = pname
        bpy.context.scene.collection.objects.link(ob)
        bm = bmesh.new()
        bm.from_mesh(ob.data)
        layer = bm.faces.layers.int.get("part_id")
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if f[layer] != pid], context="FACES")
        bm.to_mesh(ob.data)
        bm.free()
        ob.data.attributes.remove(ob.data.attributes["part_id"])
        objs[pname] = ob
        print(f"splinter: part {pname}: {bakeutil.tri_count(ob)} tris")
    bpy.data.objects.remove(low)
    return objs


def export(objs, path):
    bpy.ops.object.select_all(action="DESELECT")
    for ob in objs:
        ob.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLTF_SEPARATE", export_texture_dir="textures",
                              use_selection=True, export_apply=True, export_tangents=True,
                              export_image_format="AUTO", export_attributes=False)


# ---------------------------------------------------------------- preview
def setup_render(samples, res):
    w, h = (int(x) for x in res.split("x"))
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = samples
    scene.cycles.use_denoising = True
    scene.render.resolution_x, scene.render.resolution_y = w, h
    scene.view_settings.view_transform = "AgX"
    scene.view_settings.look = "AgX - Medium High Contrast"
    world = bpy.data.worlds.new("studio")
    nt = world.node_tree
    bg = nt.nodes["Background"]
    tc = nt.nodes.new("ShaderNodeTexCoord")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    grade = nt.nodes.new("ShaderNodeValToRGB")
    nt.links.new(tc.outputs["Generated"], sep.inputs["Vector"])
    nt.links.new(sep.outputs["Z"], grade.inputs["Fac"])
    grade.color_ramp.elements[0].position, grade.color_ramp.elements[0].color = .42, (.012, .012, .015, 1)
    grade.color_ramp.elements[1].position, grade.color_ramp.elements[1].color = .7, (.22, .24, .28, 1)
    nt.links.new(grade.outputs["Color"], bg.inputs["Color"])
    scene.world = world

    def area(loc, energy, size, color=(1, 1, 1), sy=None):
        ld = bpy.data.lights.new("area", "AREA")
        ld.energy, ld.color, ld.shape, ld.size, ld.size_y = energy, color, "RECTANGLE", size, sy or size
        ob = hs.link(bpy.data.objects.new("area", ld))
        ob.location = loc
        ob.rotation_euler = (V((0, 0, -.02)) - V(loc)).to_track_quat("-Z", "Y").to_euler()
    area((-.4, -1.2, 1.1), 40, 1.6, sy=.5)
    area((0, 0, 1.1), 26, 2.0, sy=.18)
    area((.4, 1.3, .5), 34, 1.4, (.8, .9, 1))
    area((1.3, -.4, .5), 40, .8, (1, .85, .7))
    area((-1.3, .3, .3), 22, 1.0, (.8, .9, 1))
    cam = hs.link(bpy.data.objects.new("cam", bpy.data.cameras.new("cam")))
    scene.camera = cam
    return cam


SHOTS = {
    "side": ((.03, -1.5, 0), (.03, 0, -.02), 60, None),
    "left": ((.03, 1.5, 0), (.03, 0, -.02), 60, None),
    "beauty": ((.60, -.72, .30), (.05, 0, -.02), 46, None),
    "rear": ((-.52, .55, .34), (.0, 0, -.01), 44, None),
    "detail": ((.50, .24, .17), (.22, 0, .0), 52, None),
    "fp": ((-.485, .225, .215), (.78, .041, .016), 0, 60),
    "ads": ((-.24, 0, .088), (1, 0, .088), 0, 38),
}


def render_previews(stem):
    cam = setup_render(args.samples, args.res)
    only = [s for s in args.only.split(",") if s]
    for key, (loc, target, lens, fov) in SHOTS.items():
        if only and key not in only:
            continue
        d = cam.data
        d.clip_start = .01
        if fov:
            d.sensor_fit, d.angle = "VERTICAL", math.radians(fov)
        else:
            d.sensor_fit, d.lens = "AUTO", lens
        cam.location = loc
        cam.rotation_euler = (V(target) - V(loc)).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = f"{stem}_{key}.png"
        bpy.ops.render.render(write_still=True)
        print("splinter: rendered", scene.render.filepath)


def closeup(p, normal, name):
    if .037 < p.x < .11 and p.z > .061:
        return 1.9 if normal.x < -.48 else 1.3
    if -.22 < p.x < .036 and p.z > .05:
        return 1.3
    return 1.


if args.out:
    high_ob = build(hs.HIGH, "splinter_high")
    low = build(hs.LOW, "splinter_low")
    bakeutil.clean_low(low, tolerance=1.e-6)
    bakeutil.unwrap(low, boost={M_STEEL.name: 1.1, M_POLY.name: .7, M_TUNG.name: 1.2, M_COPPER.name: 1.2, M_RUBBER.name: .7,
                                M_VOID.name: .5}, margin=.0017, closeup=closeup)
    tex_dir = os.path.join(os.path.dirname(os.path.abspath(args.out)), "textures")
    lanes = (0., .25, -.25, .50, .75, -.50)
    for ob in (high_ob, low):
        bakeutil.separate_for_bake(ob, lanes)
    tex = bakeutil.bake_finished(high_ob, low, MATERIALS, args.tex, tex_dir, "splinter", os.path.join(HERE, "finish.py"),
                                 args.maps, spread=lanes, cage=.0012, ray=.004)
    bakeutil.separate_for_bake(low, lanes, -1)
    bpy.data.objects.remove(high_ob)
    bakeutil.apply_baked_material(low, tex, "splinter", emission_strength=1.6)
    parts = split_parts(low)
    rounds = slivers()
    rounds.parent = parts["magazine"]
    parts["mag_follower"].parent = parts["magazine"]
    glass = open_glass(parts["body"])
    export([*parts.values(), rounds, glass], args.out)
    print("splinter: exported", args.out)
    if args.preview:
        for ob in list(bpy.data.objects):
            bpy.data.objects.remove(ob)
        g = bpy.data.node_groups.get("glTF Material Output")
        if g:
            bpy.data.node_groups.remove(g)
        bpy.ops.import_scene.gltf(filepath=args.out)
        render_previews(args.preview.rsplit(".", 1)[0])
elif args.preview:
    build(hs.LOW, "splinter_low")
    bpy.data.objects.remove(bpy.context.active_object)
    build(hs.HIGH, "splinter_high")
    slivers()
    render_previews(args.preview.rsplit(".", 1)[0])
