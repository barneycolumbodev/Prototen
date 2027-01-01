"""K-40 "Splinter": a trials shard carbine cut down from a full-length rail rifle (docs/design.md 4.22).

Forty were made in a Kunming toolroom and sent down the line unpainted, the numbers stamped by hand. It has the RC-6's
bore, grip and sight line, so the operative's rail-carbine hands fit it. Everything else is shorter and left open.

Graphized 2027-01-01. What each part is copied from, so that every one has a job, a fixing and a seam:
  coil stages   transformer practice: stacks of .5 mm core laminations between end plates, pulled up by through bolts
                with washers; enamelled copper strip wound on edge, the last turns held down with amber polyimide film
  capacitors    screw-terminal electrolytics: an aluminium can with a rolled bead, a shrink sleeve with the value and
                the minus stripe printed on it, a phenolic lid with M5 terminals, held by worm-drive hose clamps
  supply        a lapped copper bus bar with two hex bolts, each with a stripe of torque paint; braid-sleeved leads in
                P-clips, ending in crimped lugs on a phenolic terminal block
  cooler        an ordinary extruded heat sink, black anodised, sawn to length (the cuts are bright) on four screws
  magazine      1.5 mm sheet folded to a tray: long witness slots, counting marks, spring-steel straps on rivets, a
                webbing pull. It wears the gun's own number, as a fitted magazine does
  muzzle        four ground prongs, blunt like a flash hider's: arc horns, where a rail gun's arc has to leave
  grips         moulded scales on a steel tang; a ribbed vertical foregrip
The GR-1 Anvil, the one coil gun on sale (arcflashlabs.com), was looked at for how such a thing goes together; nothing
was copied from it. Plates 5 mm, sheet 1.5 mm, screws M3 to M8, edges broken .3 to .8 mm.

Axes: +X = muzzle, +Z = up, -Y = the gun's RIGHT side. Origin = bore axis above the grip. Metres; the shape
helpers take millimetres.

Parts: body, magazine, mag_rounds (the slivers, unbaked; UV.x = slot from the front), mag_follower, slide (the feed
dogs), vent (the heat sink, which lifts clear), glow (lamps), lens.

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
import numpy as np
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "..", "_lib"))
import bakeutil  # noqa: E402
import gunkit  # noqa: E402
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
TABLE = {  # linear colour, roughness, metal: only the previews show these
    "steel": ((.30, .30, .295), .34, 1), "plate": ((.040, .042, .046), .46, .6), "lam": ((.13, .13, .13), .42, .9),
    "tungsten": ((.20, .195, .185), .30, 1), "copper": ((.26, .105, .055), .42, 1), "winding": ((.20, .062, .026), .32, .7),
    "film": ((.26, .105, .016), .24, 0), "ceramic": ((.42, .39, .33), .5, 0), "alu": ((.42, .42, .42), .40, 1),
    "sleeve": ((.014, .016, .022), .36, 0), "phenolic": ((.040, .018, .012), .38, 0), "laminate": ((.17, .050, .030), .5, 0),
    "polymer": ((.018, .0185, .019), .6, 0), "braid": ((.020, .020, .021), .7, 0), "webbing": ((.030, .031, .024), .85, 0),
    "rubber": ((.013, .014, .015), .85, 0), "sink": ((.018, .018, .020), .46, .5), "tag": ((.33, .33, .32), .42, 1),
    "void": ((.004, .004, .005), .8, 0), "stamp": ((.014, .012, .010), .7, .3), "print": ((.34, .335, .31), .5, 0),
    "torque": ((.42, .30, .07), .5, 0),
}
K = {n: mat(n, c, r, m) for n, (c, r, m) in TABLE.items()}
K["status"] = mat("status", (.18, .3, .31), .3, 0, emission=((.55, .82, .85), 1.65))
MATERIALS = list(K.values())

PART_IDS = {"body": 0, "magazine": 1, "vent": 2, "glow": 3, "slide": 4, "mag_follower": 5}
CURRENT = ["body"]
PART_OF = {}
STAGES = [128 + 40 * i for i in range(4)]      # rail_lamps.gdshader counts the same 40 mm
SIGHT_Z = 88                                    # the RC-6's line, mm over the bore
RAKE = 15                                       # how far a stage leans forward over its height


def part(name):
    CURRENT[0] = name


def high():
    return hs.D["name"] == "high"


def put(ob, m, edge=.4, lb=False, angle=35):
    """`edge`: the edge break in mm, on HIGH. `lb`: LOW gets it too (big parts, where it shows in the outline)."""
    PART_OF[ob.name] = CURRENT[0]
    if high():
        return hs.finish(ob, K[m], edge * MM, angle=angle)
    if lb and edge > 0:
        return hs.finish(ob, K[m], max(edge, .8) * MM, angle=50)
    ob.data.shade_smooth()
    ob.data.set_sharp_from_angle(angle=math.radians(50))
    return hs.finish(ob, K[m], 0, smooth=False)


def fillet(pts, r, n=0):
    """The polygon with its corners rounded to `r` mm (one value, or one for each corner)."""
    n = n or (7 if high() else 2)
    rs = [r] * len(pts) if np.isscalar(r) else r
    out = []
    for i, p in enumerate(pts):
        p, a, b = (np.array(q, float) for q in (p, pts[i - 1], pts[(i + 1) % len(pts)]))
        u, v = a - p, b - p
        lu, lv = np.linalg.norm(u), np.linalg.norm(v)
        u, v = u / lu, v / lv
        half = math.acos(max(-1, min(1, float(u @ v)))) / 2
        t = min(rs[i] / max(math.tan(half), 1e-3), lu * .48, lv * .48)
        if t < .15 or half > 1.5:
            out.append(tuple(p))
            continue
        rad = t * math.tan(half)
        mid = (u + v) / np.linalg.norm(u + v)
        c = p + mid * rad / math.sin(half)
        a0, a1 = p + u * t - c, p + v * t - c
        sweep = math.atan2(a0[0] * a1[1] - a0[1] * a1[0], float(a0 @ a1))
        for k in range(n + 1):
            q = sweep * k / n
            out.append((c[0] + a0[0] * math.cos(q) - a0[1] * math.sin(q), c[1] + a0[0] * math.sin(q) + a0[1] * math.cos(q)))
    return out


def rect(x0, z0, x1, z1):
    return [(x0, z0), (x1, z0), (x1, z1), (x0, z1)]


def plate(name, xz, w, y, m, r=2.5, edge=.5, holes=(), lb=True):
    """Cut from flat stock, standing in the XZ plane: corners rounded to `r`, `holes` (outline, radius) right through."""
    ob = hs.side_profile(name, [(x * MM, z * MM) for x, z in (fillet(xz, r) if r else xz)], w * MM, y * MM)
    for i, (hole, hr) in enumerate(holes):
        hs.cut(ob, hs.side_profile(f"{name}_hole{i}", [(x * MM, z * MM) for x, z in fillet(hole, hr)], .06, y * MM))
    return put(ob, m, edge, lb)


def pocket(ob, xz, r, y, depth, edge=0):
    """Milled into the face at `y` (its sign is the side)."""
    s = 1 if y > 0 else -1
    hs.cut(ob, hs.side_profile("pocket", [(x * MM, z * MM) for x, z in fillet(xz, r)], .02, y * MM + s * (.01 - depth * MM)))


def block(name, x0, x1, w, bottom, top, m, r=3., y=0., edge=.5, lb=True, rake=0.):
    """A bar along the bore, its long corners chamfered by `r`; `rake` leans it into the shot."""
    a, b = y - w / 2, y + w / 2
    r = min(r, w * .45, (top - bottom) * .45)
    ring = [(a + r, bottom), (b - r, bottom), (b, bottom + r), (b, top - r), (b - r, top), (a + r, top), (a, top - r),
            (a, bottom + r)]
    ob = hs.section(name, [(u * MM, v * MM) for u, v in ring], x0 * MM, x1 * MM)
    for v in ob.data.vertices:
        v.co.x += v.co.z / .034 * rake * .5 * MM
    return put(ob, m, edge, lb)


def slab(name, loc, size, m, edge=.3, lb=False, rot=(0, 0, 0)):
    ob = hs.box(name, V(size) * MM, (0, 0, 0), rot)
    ob.location = V(loc) * MM
    return put(ob, m, edge, lb)


def rod(name, r, x0, x1, y, z, m, verts=24, edge=.3, lb=False):
    return put(hs.cyl_x(name, r * MM, x0 * MM, x1 * MM, verts=verts, y=y * MM, z=z * MM), m, edge, lb)


def turned(name, prof, y, z, m, verts=36, edge=.2):
    """Lathe work about a line along the bore: [(x, radius), ...]."""
    ob = hs.lathe_x(name, [(x * MM, r * MM) for x, r in prof], verts)
    ob.data.transform(__import__("mathutils").Matrix.Translation((0, y * MM, z * MM)))
    return put(ob, m, edge)


def disc(name, x, y, z, r, tall, m, verts=20, edge=.3):
    """A round thing standing on the side face at `y`."""
    s = 1 if y > 0 else -1
    return put(hs.cyl_y(name, r * MM, (tall + .6) * MM, (x * MM, (y + s * (tall - .6) / 2) * MM, z * MM), verts=verts), m, edge)


TURN = [.3, 1.1, .0, .7, 1.5, .5, .9, .15]


def cap(x, y, z, r=3.6, m="steel", tall=2.):
    """A button-head socket screw."""
    s = 1 if y > 0 else -1
    disc("cap", x, y, z, r, tall, m, edge=min(.9, tall * .42))
    if high():
        ob = put(hs.cyl_y("socket", r * .52 * MM, .5 * MM, (x * MM, (y + s * tall) * MM, z * MM), verts=6), "void", 0)
        ob.data.transform(__import__("mathutils").Matrix.Rotation(0, 4, "Y"))


def hexbolt(x, y, z, r=4., m="steel", paint=True):
    """A hex head on a plain washer, with the fitter's stripe of torque paint across both."""
    s = 1 if y > 0 else -1
    k = int(abs(x * 3 + z)) % len(TURN)
    disc("washer", x, y, z, r * 1.42, .9, m, verts=22, edge=.2)
    head = hs.cyl_y("hex", r * MM, 3.6 * MM, (0, 0, 0), verts=6) if high() else hs.cyl_y("hex", r * MM, 3.6 * MM, (0, 0, 0), verts=12)
    head.data.transform(__import__("mathutils").Matrix.Rotation(TURN[k], 4, "Y"))
    head.data.transform(__import__("mathutils").Matrix.Translation(V((x, y + s * 2.2, z)) * MM))
    put(head, m, .35)
    if high() and paint:
        a = TURN[k] + .4
        slab("torque", (x + math.cos(a) * r * .55, y + s * 4.02, z - math.sin(a) * r * .55), (r * 1.1, .12, 1.1), "torque", 0, rot=(0, a, 0))
        slab("torque", (x + math.cos(a) * r * 1.18, y + s * .95, z - math.sin(a) * r * 1.18), (r * .5, .12, 1.2), "torque", 0, rot=(0, a, 0))


def lead(name, path, r, m="braid"):
    ob = hs.tube_path(name, [V(p) * MM for p in path], r * MM, resolution=7 if high() else 2)
    return put(ob, m, 0)


def strip(name, path, thick, w, m, y=0., r=4., edge=.3):
    """Flat stock bent along `path` (x, z): `thick` in the side view, `w` across."""
    def open_fillet(pts):
        f = fillet(pts, [0] + [r] * (len(pts) - 2) + [0])
        return np.array(f)
    p = open_fillet(path)
    d = np.gradient(p, axis=0)
    d /= np.linalg.norm(d, axis=1)[:, None]
    n = np.stack((-d[:, 1], d[:, 0]), 1) * thick / 2
    return plate(name, [tuple(q) for q in np.concatenate((p + n, (p - n)[::-1]))], w, y, m, 0, edge, lb=False)


def stamp(body, x, y, z, size, m="stamp", wild=1., lift=0.):
    """One blow of the hammer a figure: no two sit straight. Read from outside on either flank."""
    if not high():
        return
    side = 1 if y > 0 else -1
    wander = [(.0, .0), (.35, -3.2), (-.25, 2.4), (.15, 1.2), (-.4, -2.1), (.3, 3.4), (-.1, -1.0), (.25, 2.0)]
    pen = 0.
    for i, ch in enumerate(body):
        dz, deg = wander[(i * 3 + int(abs(x))) % len(wander)]
        if ch != " ":
            ob = hs.text("stamp", ch, size * MM, ((x - side * pen) * MM, y * MM, (z + dz * wild + lift) * MM),
                         (math.pi / 2, math.radians(deg * wild) * -side, math.pi if side > 0 else 0), K[m])
            PART_OF[ob.name] = CURRENT[0]
        pen += size * (.34 if ch == " " else .98 if ord(ch) > 0x2e80 else .30 if ch in ".,:/-" else .64)


def words(body, x, y, z, size, m="print"):
    """Printed or etched lettering, straight. Starts at `x` and reads from outside."""
    if not high():
        return
    side = 1 if y > 0 else -1
    ob = hs.text("print", body, size * MM, (x * MM, y * MM, z * MM), (math.pi / 2, 0, math.pi if side > 0 else 0), K[m], .00005)
    PART_OF[ob.name] = CURRENT[0]


# ---------------------------------------------------------------- receiver and the open stock
CAN_Y, CAN_Z = 17.4, -3


def build_receiver():
    # One billet. Two cheek plates are screwed to it; the supply bus runs along it behind an opening in each.
    plate("billet", [(-150, 28), (40, 28), (112, 31), (112, -31), (40, -33), (-104, -33), (-150, -14)], 46, 0, "steel", 2, .8)
    for s in (-1, 1):
        cheek = [(-146, 27), (30, 27), (37, 20), (37, -24), (29, -32), (-100, -32), (-146, -13)]
        plate("cheek", cheek, 6, s * 25.4, "plate", 3.5, .6, [(rect(-130, -4, -42, 16), 6)])
        face = s * 28.4
        # Two lengths of bar lapped and bolted where they meet, film over the rest
        slab("bus", (-94, s * 23.9, 6), (74, 2.6, 12), "copper", .4)
        slab("bus", (-61, s * 25.6, 6), (40, 2.4, 12), "copper", .4, True)
        slab("film", (-112, s * 24.1, 6), (26, 3, 12.8), "film", .3)
        slab("film", (-47, s * 25.8, 6), (11, 2.8, 12.8), "film", .3)
        hexbolt(-75, s * 26.8, 6, 3.3)
        hexbolt(-61, s * 26.8, 6, 3.3)
        for x, z in ((-139, 20), (-139, -7), (-66, -27), (4, -27), (31.5, 9)):
            cap(x, face, z, 3.2)
        # The slot the feed dogs run in
        slab("slideway", (-24, face, 21), (122, .5, 7.6), "void", 0)
        # The trunnion block takes the sight, the first stage and the shot.
        trunnion = plate("trunnion", rect(38, -30, 112, 40), 12, s * 28, "steel", 2.5, .7)
        pocket(trunnion, rect(44, 11, 82, 34), 4, s * 34, 1.2)
        slab("terminal", (56, s * 36, -7), (19, 4.4, 24), "phenolic", .8, True)
        slab("strap", (76, s * 38.6, -2), (50, 2.2, 8), "copper", .35, True)
        slab("standoff", (94, s * 36, -2), (12, 4, 12), "ceramic", .5)
        hexbolt(56, s * 39.6, -2, 3.3)
        hexbolt(95, s * 39.6, -2, 3.3)
        for x, z in ((48, -24), (103, -24), (103, 31)):
            cap(x, s * 34, z, 3.4)
        for x in (90, 64):      # dowels, ground flush
            disc("dowel", x, s * 34, 31 if x == 90 else -24, 2, .15, "tungsten", 16, .05)
        # Braid-sleeved lead off the capacitor, in two clips, to a lug on the block
        lead("lead", [(-151, s * 25, -6), (-143, s * 30, -13), (-118, s * 32.2, -17), (-60, s * 32.4, -18), (0, s * 32.4, -18.5),
                      (24, s * 33.4, -18), (34, s * 37, -14.5), (42, s * 39.4, -13.2)], 3.7)
        rod("crimp", 4, 39, 49, s * 39.3, -13, "alu", 14, .5)
        plate("lug", rect(48, -17.2, 61, -8.8), 1.5, s * 38.9, "alu", 4, .25, lb=False)
        hexbolt(56.4, s * 39.5, -13, 2.9)
        for x in (-112, 14):
            rod("clip", 4.8, x - 4, x + 4, s * 32.2, -17.3 if x < 0 else -18.9, "alu", 16, .2)
            slab("clip_tab", (x, s * 29, -11), (8, 1.2, 9), "alu", .2)
            cap(x, s * 29.4, -9.5, 2.5, tall=1.6)
    # The plate they riveted on, its blanks filled in with a hammer; and the number again where nobody could miss it
    slab("tag", (-3, 28.8, 3.5), (52, .8, 18), "tag", .2)
    for x, z in ((-26.8, 10.3), (20.8, 10.3), (-26.8, -3.3), (20.8, -3.3)):
        disc("rivet", x, 29.1, z, 1.2, .5, "alu", 10, .25)
    words("K-40", 18.5, 29.24, 5.6, 6.2, "stamp")
    words("试 制", 1.5, 29.24, 5.8, 5.2, "stamp")
    words("昆明  18 kV", 18.5, 29.24, .6, 3.6, "stamp")
    words("No.", 18.5, 29.24, -3.9, 3.2, "stamp")
    stamp("17/40", 11.5, 29.24, -4.1, 4.6)
    if high():
        for x0, x1, z in ((-25, 19, 4.5), (-25, 19, -.4)):
            slab("rule", ((x0 + x1) / 2, 29.22, z), (x1 - x0, .1, .3), "stamp", 0)
    stamp("17", 73, 32.85, 17, 13)
    stamp("K-40", -29, -28.45, 1, 11)
    stamp("试", 54, -32.85, 17, 13)


def build_stock():
    # What was left when they took the stock off: a bent tube, a plate, and the two capacitors it used to hide.
    lead("strut", [(-108, 0, -26), (-136, 0, -32), (-172, 0, -46), (-236, 0, -74), (-262, 0, -80)], 6.5, "plate")
    plate("gusset", [(-102, -28), (-150, -12), (-170, -44), (-134, -33)], 5, 0, "plate", 2, .4)
    turned("weld", [(-262, 9.6), (-260.6, 9.2), (-258.8, 7.6), (-257.6, 6.3)], 0, -79, "steel", 28)
    block("butt", -270, -261, 46, -88, 35, "steel", 7, edge=.9)
    block("pad", -279, -270, 44, -86, 33, "rubber", 8, edge=1.6)
    for s in (-1, 1):
        y = s * CAN_Y
        turned("can", [(-247, .1), (-247, 12.6), (-244.6, 15.6), (-169, 15.6), (-167.4, 14), (-165.2, 14), (-163.6, 15.6), (-157, 15.6),
                       (-156, 14.8), (-156, 13.6), (-157.4, 13.5), (-157.4, .1)], y, CAN_Z, "alu", 40, .15)
        turned("sleeve", [(-245.4, 13.4), (-246.2, 13.9), (-244.4, 16.1), (-243, 16.35), (-172, 16.35), (-170.4, 16.1), (-169.6, 15.4)], y, CAN_Z,
               "sleeve", 40, .1)
        rod("lid", 13.6, -158, -155.6, y, CAN_Z, "phenolic", 32, .4)
        for dy in (-6, 6):
            rod("post", 4.4, -156, -152.5, y + dy, CAN_Z, "alu", 16, .3)
            rod("post_bolt", 3.3, -153, -149, y + dy, CAN_Z, "steel", 6, .3)
        rod("stud", 4, -262, -246, y, CAN_Z, "steel", 12, 0)
        rod("nut", 6.4, -261, -256, y, CAN_Z, "steel", 6, .4)
        for x in (-237, -179):
            # Worm-drive hose clamps
            turned("band", [(x - 4.5, 16.3), (x - 4.5, 17.05), (x + 4.5, 17.05), (x + 4.5, 16.3)], y, CAN_Z, "steel", 40, .1)
            slab("worm", (x, y + s * 14.6, CAN_Z + 10.4), (10, 7.2, 11), "steel", .9, True, rot=(s * .62, 0, 0))
            head = hs.cyl_z("worm_head", .0036, .005, (0, 0, 0), verts=12)
            head.rotation_euler = (s * .62, 0, 0)
            head.location = V((x, y + s * (14.6 - math.sin(.62) * 7.4), CAN_Z + 10.4 + math.cos(.62) * 7.4)) * MM
            put(head, "steel", .4)
        rod("rail_tube", 5, -264, -146, s * 15, 24, "steel", 20, 0)
        words("2200 µF  450 V", -186.5 if s > 0 else -229.5, s * 33.85, CAN_Z - 2, 5.4)
        words("105 °C   昆明 W7", -186.5 if s > 0 else -229.5, s * 33.6, CAN_Z - 6.8, 3.4)
    plate("saddle", [(-218, 14), (-200, 14), (-198, 26), (-220, 26)], 24, 0, "plate", 2, .5)


# ---------------------------------------------------------------- the accelerator
def build_accelerator():
    for s in (-1, 1):
        block("contact", 108, 300, 18, 8.5 * s - 4, 8.5 * s + 4, "copper", 1, edge=.4)
        block("insulator", 108, 290, 26, 15.5 * s - 3, 15.5 * s + 3, "ceramic", 1, lb=False)
    block("keel", 107, 224, 40, -40, -27, "plate", 4, edge=.6)
    for i, x in enumerate(STAGES):
        # A stack of core laminations leans into the shot, two bolts through its end plates.
        block("stack", x - 9, x + 9, 64, -33, 34, "lam", 11, edge=.35, rake=RAKE)
        slab("seat", (x + 7, 0, 35.6), (17, 32, 4), "plate", .4)
        for s in (-1, 1):
            shoe = [(x - 11.5, -23), (x + .5, -23), (x + 11, 23), (x - 1, 23)]
            plate("shoe", shoe, 4, s * 33.4, "plate", 2.2, .5)
            hexbolt(x - 3.6, s * 35.4, -14, 3.3, paint=(i + s) % 3 != 0)
            hexbolt(x + 3.4, s * 35.4, 14, 3.3, paint=(i + s) % 3 != 1)
            disc("bezel", x, s * 35.4, 0, 3.5, 1.3, "steel", 18, .4)
            part("glow")
            put(hs.cyl_y("lamp", .0021, .0012, (x * MM, s * .0371, 0), verts=16), "status", 0)
            part("body")
        if i < 3:
            wind(x + 20, film=(-6.5, 6.8, -5.4)[i], wide=(5, 4, 6.4)[i])
    wind(106, 7)
    # The heat sink stands on four pins and lifts clear when the rails are too hot.
    for x in (114, 264):
        for y in (-9, 9):
            put(hs.cyl_z("pin", .0021, .016, (x * MM, y * MM, .034), verts=10), "steel", 0)
    part("vent")
    for a, b in ((110, 187), (190, 268)):
        slab("sink", ((a + b) / 2, 0, 39), (b - a, 37, 2.8), "sink", .25)
        for k in range(7):
            slab("fin", ((a + b) / 2, (k - 3) * 5.7, 46), (b - a - 15, 1.5, 12), "sink", .2)
        for x in (a + 4, b - 4):
            for y in (-9, 9):
                put(hs.cyl_z("sink_screw", .0027, .0026, (x * MM, y * MM, .0414), verts=14), "steel", .6)
    part("body")


def wind(x, n=9, film=None, wide=5):
    """One racetrack coil: enamelled copper strip on edge, and the varnished former under it."""
    width = n * 2.35
    block("former", x - width / 2 - 1, x + width / 2 + 1, 45, -22.5, 23.5, "laminate", 8, rake=RAKE, lb=False)
    if high():
        for k in range(n):
            at = x + (k - (n - 1) / 2) * 2.35
            slip = .35 * math.sin(k * 2.3 + x)      # wound by hand
            block("turn", at - .95, at + .95, 53 + slip, -26.5 - slip / 2, 27.5 + slip / 2, "winding", 11, edge=.42, rake=RAKE)
    else:
        block("turns", x - width / 2, x + width / 2, 53, -26.5, 27.5, "winding", 11, lb=False, rake=RAKE)
    if film and high():
        block("tape", x + film - wide / 2, x + film + wide / 2, 54.1, -27.1, 28.1, "film", 11.2, edge=.1, rake=RAKE)


def build_muzzle():
    """Four ground prongs. The shard leaves between them with the field still on it, and the arc dies on their ends."""
    block("collar", 262, 283, 66, -36, 37, "steel", 12, edge=.8, rake=RAKE)
    for s in (-1, 1):
        for z in (-21, 21):
            cap(273 + z * .22, s * 33, z, 4)
        for z in (-27, 27):
            x = 283 + z * .22
            rod("collar_bolt", 4.4, x - 4, x + 3.4, s * 20, z * .8, "steel", 16, .6)
            if high():
                rod("collar_hex", 2.4, x, x + 3.5, s * 20, z * .8, "void", 6, 0)

    def blade(name, stations, spin):
        """Flat on the bore, ground to a ridge outside. Stations: x, near and far from the bore, half widths."""
        rings = []
        for x, near, far, wide, top in stations:
            knee = near + (far - near) * .45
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
        put(hs.mesh_object(name, bm), "tungsten", .45, angle=14)
    blade("beak", [(274, 5, 28, 14, 9), (294, 5, 27, 13.5, 8), (322, 5.2, 20, 10, 5.5), (342, 5.6, 13, 7, 3.8)], 0)
    blade("chin", [(274, 5, 28, 14, 9), (292, 5, 26, 13.5, 8), (314, 5.2, 19.5, 10, 5.5), (331, 5.6, 13, 7, 3.8)], math.pi)
    for s in (-1, 1):
        blade("horn", [(274, 17, 31, 9, 5), (290, 17, 29.5, 8.6, 4.8), (308, 17.2, 26, 7, 4), (319, 17.6, 23, 5.4, 3)], -s * math.pi / 2)
        slab("gap_shoe", (283, s * 15, 0), (18, 4, 8), "ceramic")


# ---------------------------------------------------------------- top feed: forty slivers in the open
ROUNDS, FIRST, PITCH = 40, -27., 3.95


def build_magazine():
    part("magazine")
    block("tray", -206, 36, 43, 30, 41, "steel", 1.5, edge=.5)
    for s in (-1, 1):
        # Sheet, folded in over the blades; two slots to see what's left, and where ten, twenty, thirty and forty are
        plate("wall", rect(-198, 34, -12, 55.4), 1.6, s * 22.3, "plate", 1, .25, [(rect(-189, 42.6, -113, 50), 3.7), (rect(-103, 42.6, -27, 50), 3.7)], lb=False)
        slab("lip", (-105, s * 20, 55.2), (186, 5.6, 1.5), "plate", .6, True)
        for n in (10, 20, 30, 40):
            x = FIRST - (n - 1) * PITCH - 4
            if high():
                slab("tick", (x, s * 23.12, 40.2), (.7, .12, 3.2), "print", 0)
                words(str(n), x - s * 1.4, s * 23.1, 36.4, 4.2)
        for x in (-164, -88, -21):
            disc("spot", x, s * 23.1, 38.2, 2.1, .12, "steel", 14, .1)      # spot welds to the tray
    feed = plate("feed", [(-15, 38), (36, 38), (36, 66.5), (8, 66.5), (-15, 60.5)], 46, 0, "steel", [.8, 1, 2.5, 7, 2.5], .7)
    hs.cut(feed, hs.box("relief", (.021, .027, .0024), (.0205, 0, .0666)))
    for s in (-1, 1):
        cap(-6, s * 23, 45, 2.8)
        cap(29, s * 23, 45, 2.8)
    # The catch: turn and lift
    disc("catch", 13, 23, 53, 6.4, 3.4, "steel", 28, .5)
    disc("catch_pin", 13, 26.4, 53, 2.2, .6, "tungsten", 12, .2)
    plate("heel", [(-213, 31), (-190, 31), (-190, 62), (-203, 62), (-213, 53)], 46, 0, "steel", [1.5, 1, 3, 7, 5], .7)
    for s in (-1, 1):
        cap(-201, s * 23, 39, 2.8)
        cap(-201, s * 23, 54, 2.8)
    strip("pull", [(-210, 50), (-218, 50.6), (-221.4, 46), (-218, 41), (-210, 40.6)], 1.7, 19, "webbing", 0, 3.6, .5)
    slab("pull_plate", (-213.4, 0, 45.4), (1.2, 24, 15), "plate", .3)
    for x in (-141, -73):
        slab("strap", (x, 0, 62.6), (6.5, 42, 1.1), "steel", .3)
        for s in (-1, 1):
            slab("strap_leg", (x, s * 23.5, 55.6), (6.5, 1.1, 15), "steel", .3)
            slab("strap_turn", (x, s * 22.2, 62.1), (6.5, 3.4, 1.1), "steel", .3, rot=(-s * .5, 0, 0))
            disc("strap_rivet", x, s * 24, 51.2, 1.7, .7, "alu", 12, .4)
    slab("floor", (-104, 0, 41.5), (170, 34, 1), "void", 0)
    if high():
        for ch, dx, deg in (("1", 0, -3), ("7", 8.6, 4)):
            ob = hs.text("stamp", ch, .012, (-.2005, (4.5 - dx) * MM - .001, .06206), (0, 0, math.radians(-90 + deg)), K["stamp"])
            PART_OF[ob.name] = "magazine"
    part("mag_follower")
    block("follower", -190, -184, 31, 41, 55, "laminate", 2, lb=False)
    slab("follower_tab", (-187, 0, 57), (4, 12, 6), "laminate", .6)
    if high():      # the end of the flat spring that drives it, riveted on: with four rounds left it's all you see
        slab("spring_end", (-190.1, 0, 46.5), (.9, 15, 7), "steel", .2)
        for y in (-4.6, 4.6):
            turned("spring_rivet", [(-191.3, 0), (-191.25, .9), (-190.9, 1.55), (-190.2, 1.7)], y, 46.5, "copper", 24, .05)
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
        ground = {vs[1], vs[3], vs[4], vs[5]}       # V: 1 along the cutting edges, 0 on the ridge between them (Godot reads it the other way up)
        for k in range(4):
            n = (k + 1) % 4
            for tri, shade in (((vs[k], vs[n], vs[4]), .25), ((vs[n], vs[k], vs[5]), .75)):
                f = bm.faces.new(tri)
                f.smooth = False
                for loop in f.loops:
                    loop[uv].uv = (i + shade, 1. if loop.vert in ground else 0.)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    ob = hs.mesh_object("mag_rounds", bm)
    ob.data.materials.append(K["tungsten"])
    return ob


# ---------------------------------------------------------------- the sight
def build_sight():
    """Two ears and a pane. Nothing over the top, so a man crossing it is never hidden."""
    for s in (-1, 1):
        ear = plate("ear", [(44, 36), (109, 36), (106, 100), (101, 108), (87, 108), (79, 101), (63, 65), (44, 58)], 6, s * 31, "steel",
                    [1, 2, 5, 5, 6, 8, 10, 4], .7)
        pocket(ear, [(72, 54), (98, 54), (96.5, 92), (89, 92)], 4.5, s * 34, 1.4)
        cap(53, s * 34, 46, 3.4)
        cap(100, s * 34, 46, 3.4)
        # The blacked inner cheek, all the eye sees of it, grooved to kill the glare
        face = [(20, 72), (28.1, 72), (28.1, 104.5), (26.4, 106.5), (25.4, 103), (22.6, 78)]
        put(hs.section("cheek_in", [(s * y * MM, z * MM) for y, z in face], .070, .096), "sink", .25)
    block("bridge", 42, 108, 56, 34, 66, "steel", 3, edge=.6)
    block("hood", 46, 106, 40, 64, 72, "plate", 2, edge=.5)
    slab("emitter_recess", (65, 0, 72.1), (19, 17, .6), "void", 0)
    slab("emitter", (67, 0, 72.5), (7, 7, .8), "sink", .2)
    for y in (-13, 13):
        put(hs.cyl_z("hood_screw", .0024, .0016, (.096, y * MM, .0724), verts=14), "steel", .4)
        put(hs.cyl_z("button", .0032, .002, (.050, y * MM, .0726), verts=16), "rubber", .5)
    block("charge_bezel", 41.2, 47, 35, 66, 71.8, "void", .8, lb=False)
    part("glow")
    for i in range(4):
        slab("charge", (41.0, 12.9 - 8.6 * i, 69), (.7, 5.8, 2), "status", 0)
    part("body")


def open_glass(body):
    outline = [(-19, 72), (19, 72), (22.8, 78), (25.5, 102), (22.7, 106), (-22.7, 106), (-25.5, 102), (-22.8, 78)]
    return hs.reflex_lens(body, [(y * MM, z * MM) for y, z in outline], .077, .208, (.03, .095, .155))


# ---------------------------------------------------------------- what moves with each shot
def build_dogs():
    """The feed dogs: a bright bar down each flank that snatches the next sliver, four hundred times a minute."""
    part("slide")
    for s in (-1, 1):
        slab("dog", (-20, s * 30.6, 21), (82, 3.6, 5.6), "tungsten", .5, True)
        plate("dog_lug", [(17, 17.6), (33, 17.6), (33, 37), (22, 37)], 4.4, s * 31, "tungsten", 2, .5)
        if high():
            for k in range(6):
                slab("dog_cut", (-56 + k * 3, s * 32.44, 21), (1., .2, 5), "void", 0)
    part("body")


# ---------------------------------------------------------------- the hands' end of it (the RC-6's grips: the arms fit)
FORE_TOP = V((.168, 0, -.036))
FORE_AXIS = V((.022, 0, -.094)).normalized()
GRIP_FRONT = [(-32, -22), (-54, -27), (-134, -56), (-138.5, -61)]      # z, x
GRIP_BACK = [(-32, -95), (-46, -81), (-132, -107), (-138.5, -103)]


def build_grips():
    # Moulded, with the same outline and finger grooves the hand was posed on; round where it was a slab
    def line(z, pts):
        return np.interp(-z, [-p[0] for p in pts], [p[1] for p in pts])
    zs = np.linspace(-32, -138.5, 110) if high() else np.array([-32, -46, -54, -68, -71, -74.5, -78, -82, -87.5, -91, -94.2, -97.5, -101, -107, -110.5, -114, -117,
                                                               -121, -132, -138.5])
    n = 64 if high() else 14
    rings = []
    for z in zs:
        front, back = line(z, GRIP_FRONT), line(z, GRIP_BACK)
        for k in range(3):
            cx, cz = -30 - 7.1 * k, -74.5 - 19.7 * k
            if abs(z - cz) < 6.8:
                front = min(front, cx - math.sqrt(6.8 ** 2 - (z - cz) ** 2))
        end = 1 - .5 * max(0, (-z - 135) / 3.5) ** 2 * .3
        mid, a, b = (front + back) / 2, (front - back) / 2, 15 * end
        ring = []
        for i in range(n):
            t = 2 * math.pi * (i + .5) / n
            c, q = math.cos(t), math.sin(t)
            ring.append((mid + a * math.copysign(abs(c) ** (2 / 3.1), c), b * math.copysign(abs(q) ** (2 / 3.1), q), z))
        rings.append([V(p) * MM for p in ring])
    bm = bmesh.new()
    vs = [[bm.verts.new(p) for p in r] for r in rings]
    for p, q in zip(vs[:-1], vs[1:]):
        for i in range(n):
            j = (i + 1) % n
            bm.faces.new((p[i], p[j], q[j], q[i]))
    bm.faces.new(vs[0][::-1])
    bm.faces.new(vs[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    put(hs.mesh_object("grip", bm), "polymer", 0)
    for s in (-1, 1):
        disc("grip_screw", -63, s * 14.6, -66, 3.8, .7, "steel", 18, .3)
        if high():
            slab("grip_slot", (-63, s * 15.32, -66), (7, .3, 1.1), "void", 0, rot=(0, .5, 0))
    # The frame's tang down the back of it, and the plate across the heel
    plate("tang", [(-84, -32), (-98, -32), (-85.5, -46), (-110.5, -131), (-109, -142.5), (-60, -142.5), (-60, -138.3), (-104, -138.3), (-106, -131), (-80.5, -46)], 10, 0,
          "plate", [1, 1, 3, 3, 3, 1, .5, 1, 1, 1], .5)
    plate("trigger", [(11, -32), (18, -32), (16.6, -39), (17.6, -46), (21.6, -52.6), (18.6, -54.4), (12.6, -47), (11, -39)], 6, 0, "steel", [0, 0, 5, 6, 1.5, 1.5, 6, 5], .6,
          lb=False)
    strip("guard", [(47, -32), (43.4, -61), (-20, -61), (-27, -52)], 3.2, 12, "plate", 0, 7, .5)
    for s in (-1, 1):
        disc("selector", -12, s * 28.4, -23, 5, 3, "steel", 24, .5)
        slab("selector_lever", (-5.4, s * 32, -21.4), (15, 2.2, 3.4), "steel", .6, rot=(0, -.24, 0))
    fwd, right = V((-FORE_AXIS.z, 0, FORE_AXIS.x)), V((0, -1, 0))
    shape = np.array([(-.012, .0175, .0165), (.006, .0163, .0153), (.03, .0168, .0158), (.06, .0170, .0160), (.086, .0172, .0162), (.0935, .0172, .0162), (.096, .0160, .0150)])
    hh = np.linspace(-.012, .096, 150) if high() else shape[:, 0]
    st = []
    for h in hh:
        hd, hw = np.interp(h, shape[:, 0], shape[:, 1]), np.interp(h, shape[:, 0], shape[:, 2])
        if high() and .010 < h < .082:      # shallow rings, as they're moulded for a wet glove
            g = .00055 * max(0., math.cos((h - .010) / .0072 * 2 * math.pi)) ** 3
            hd, hw = hd - g, hw - g
        st.append((FORE_TOP + FORE_AXIS * h, fwd, right, hd, hw))
    put(hs.loft("foregrip", st, n=64 if high() else 14, power=2.4), "polymer", 0)
    cap_at = [(FORE_TOP + FORE_AXIS * h, fwd, right, d, d * .94) for h, d in ((.0955, .0150), (.0995, .0150), (.1005, .0140))]
    put(hs.loft("fore_cap", cap_at, n=40 if high() else 12, power=2.2), "steel", 0)
    slab("fore_mount", (172, 0, -41), (52, 27, 9), "plate", .8, True)
    for s in (-1, 1):
        cap(154, s * 13.5, -41, 2.6)
        cap(190, s * 13.5, -41, 2.6)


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
    """More texture for what faces the eye: the rear of the sight, the top of the magazine, the capacitors' near side."""
    if name == "lam" and abs(normal.x) > .8 or name == "steel" and abs(normal.y) > .9 and abs(abs(p.y) - .023) < 2e-4 and p.z < .036:
        return .35      # the stacks' ends behind the coils, the billet behind its cheeks
    if -.191 < p.x < -.183 and abs(p.y) < .016 and .041 < p.z < .061:
        return 1.9 if normal.x < -.48 else 1.2
    if .037 < p.x < .11 and p.z > .061:
        return 1.8 if normal.x < -.48 else 1.3
    if -.225 < p.x < .037 and p.z > .05:
        return 1.35
    if p.y > .012 and p.z > -.03 and p.x < .11:
        return 1.2
    if p.z < -.05 or p.y < -.02:
        return .8
    return 1.


if args.out:
    high_ob = build(hs.HIGH, "splinter_high")
    low = build(hs.LOW, "splinter_low")
    gunkit.cull(low)
    bakeutil.clean_low(low, tolerance=1.e-6)
    bakeutil.unwrap(low, boost={"steel": 1.1, "winding": 1.1, "polymer": .8, "rubber": .6, "void": .45, "ceramic": .6, "sink": .85},
                    margin=.0015, closeup=closeup)
    tex_dir = os.path.join(os.path.dirname(os.path.abspath(args.out)), "textures")
    lanes = (0., .25, -.25, .50, .75, -.50)
    for ob in (high_ob, low):
        bakeutil.separate_for_bake(ob, lanes)
    tex = bakeutil.bake_finished(high_ob, low, MATERIALS, args.tex, tex_dir, "splinter", os.path.join(HERE, "finish.py"),
                                 args.maps, spread=lanes, cage=.0012, ray=.004, shape_py=os.path.abspath(__file__))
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
