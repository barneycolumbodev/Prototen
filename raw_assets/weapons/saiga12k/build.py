"""Saiga-12K исп. 030, the Kalashnikov 12-gauge, traced from photos of the real gun (owner, 2026-12-04).

Owner brief: "meticulously make new 3D models for the saiga and the governor. using the same
methods that you did for the AUG and the SPAS 12, where you used an actual sample photo of the
firearm ... trace it out and make a super accurate detailed model." No gameplay change: the
shell types, the 1x optic for slugs and the tinted magazine tape stay (design §4.3).

Traced, not guessed: every outline is in pixels of "Saiga-12K 2013.jpg" (ARMS & Hunting 2013,
Wikimedia Commons, CC BY-SA 3.0; a right-side cutout of a real Saiga-12K исп. 030 beside its
factory card: 430 mm barrel, 970 mm overall), turned 0.7 degrees so the bore is level (row
231.75). Scale: 970 mm over 1828 px = 1.885 px/mm (the 430 mm barrel from the breech face lands
on the muzzle device's shoulder, which checks it). trace.py reads the silhouettes into
outline.json; the trigger guard, the receiver top and the barrel's underside, which display pegs
and a red-dot sight hide in that photo, come from a second photo of the same model
("Сайга 12К исп.030.jpg", Sinodov, CC BY-SA 3.0) registered onto the first. Small parts (the
safety lever, the rivets, the port, the charging handle, the rail, the handguard ribs, the
magazine's ovals) were read off gridded, contrast-stretched crops of the levelled photo.
`--overlay out.png --photo <levelled photo>` renders the model's right view at the photo's scale.

What it is: the stamped receiver (the safety lever on its boss, seven rivets, the stock latch
plate, the ejection port with the carrier and the charging handle, the magazine-well dimple),
the dust cover with its Picatinny rail, the rear sight block and leaf, the polymer lower
handguard with its ribs and the round gas-tube cover, the gas tube, the front sight with its
ears, the rail under the barrel, the 430 mm barrel and the slotted muzzle device, the polymer
pistol grip, the stamped trigger guard, trigger and magazine catch, the 8-shot polymer magazine
with its long ovals, and the side-folding solid polymer stock (the long recessed panel, the
sling slot, the perforated rubber butt pad, the front sling loop).

Kept for the game: the PSO-pattern 1x scope on its side bracket (slugs only, part `optic`), the
coloured tape band round the magazine and the top shell (tinted per shell type).

Moving parts (separate nodes, see src/player/viewmodel_rig.gd):
  slide     bolt carrier + charging handle (runs back 75 mm on each shot)
  magazine  drops on reload; children shell_hull and mag_tape are tinted per shell type
  stock     hidden while aiming
  optic     shown only while slugs are loaded

Axes: +X = muzzle, +Z = up, -Y = the gun's RIGHT side (the photographed side). Origin = bore
axis, 17 mm ahead of the top of the grip's front strap (photo x 716), where the old model had it,
so the muzzle (0.623 m) and the sights (46.5 mm over the bore) barely move. Units: metres.

Run:
  python3 raw_assets/weapons/saiga12k/trace.py --photo <...> --photo2 <...>   (writes outline.json)
  tools/blender.sh raw_assets/weapons/saiga12k/build.py --out assets/weapons/saiga12k/saiga12k.gltf --tex 4096 \
      --preview docs/previews/saiga12k.png
  Fast look at the procedural HIGH model (no bake): --preview /tmp/saiga.png [--only side,fp] [--fast]
  Photo match: --overlay /tmp/saiga_overlay.png --photo <levelled photo from trace.py --save-levelled>
"""
import argparse
import json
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
import hardsurface as hs  # noqa: E402
import sdf  # noqa: E402

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
ap = argparse.ArgumentParser()
ap.add_argument("--out", default="", help=".gltf path; enables bake + export")
ap.add_argument("--tex", type=int, default=4096)
ap.add_argument("--emission-size", type=int, default=512)
ap.add_argument("--preview", default="", help="preview stem; renders <stem>_<shot>.png")
ap.add_argument("--samples", type=int, default=96)
ap.add_argument("--res", default="1600x900")
ap.add_argument("--only", default="", help="comma list of preview shots to render")
ap.add_argument("--fast", action="store_true", help="coarse sculpts and few samples (look only)")
ap.add_argument("--no-optic", action="store_true", help="preview without the optic")
ap.add_argument("--overlay", default="", help="render the right view at the photo's scale to this png")
ap.add_argument("--photo", default="", help="levelled photo to composite the overlay on")
ap.add_argument("--tri-report", action="store_true", help="list the heaviest parts of each build")
ap.add_argument("--low-stock", type=int, default=2000)
ap.add_argument("--low-grip", type=int, default=1200)
ap.add_argument("--low-hg", type=int, default=1700)
ap.add_argument("--low-mag", type=int, default=1400)
args = ap.parse_args(argv)

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
V = Vector
mat = hs.material
PI = math.pi
F32 = np.float32

# ---------------------------------------------------------------- materials
# The real finish: a black-painted stamped receiver, blued/phosphated small steel parts, a dull
# black-grey polymer (stock, grip, handguards, magazine) and a rubber butt pad.
M_REC = mat("black_receiver", (0.022, 0.023, 0.025), 0.46, 0.6, wear=(0.36, 0.36, 0.38), wear_rough=0.26,
            bump_scale=1400, bump_strength=0.03)
M_STEEL = mat("blued_steel", (0.03, 0.031, 0.034), 0.34, 0.9, wear=(0.5, 0.5, 0.52), wear_rough=0.2,
              brushed=0.03, bump_scale=1200, bump_strength=0.02)
M_BARREL = mat("barrel_black", (0.025, 0.026, 0.029), 0.38, 0.9, wear=(0.42, 0.42, 0.44), wear_rough=0.22,
               brushed=0.02)
M_POLY = mat("black_polymer", (0.030, 0.032, 0.034), 0.6, 0.0, wear=(0.09, 0.095, 0.1), wear_rough=0.45,
             bump_scale=1600, bump_strength=0.12)
M_RUBBER = mat("rubber", (0.02, 0.02, 0.021), 0.85, 0.0, bump_scale=600, bump_strength=0.3)
M_BORE = mat("bore_dark", (0.006, 0.006, 0.007), 0.6, 0.6)
M_BRASS = mat("brass", (0.8, 0.6, 0.3), 0.24, 1.0, wear=(0.95, 0.8, 0.5), wear_rough=0.14)
M_ENAMEL = mat("optic_enamel", (0.016, 0.017, 0.018), 0.55, 0.2, wear=(0.3, 0.3, 0.31), wear_rough=0.3,
               bump_scale=2200, bump_strength=0.22)
M_LENS = mat("lens_coated", (0.006, 0.007, 0.012), 0.04, 0.0, emission=((0.32, 0.12, 0.55), 0.35))
M_AMBER = mat("readout_amber", (1.0, 0.45, 0.08), 0.4, 0.0, emission=((1.0, 0.42, 0.06), 6.0))
M_RED = mat("reticle_lamp", (0.8, 0.1, 0.05), 0.3, 0.0, emission=((1.0, 0.16, 0.06), 4.0))
M_MARK = mat("engraving", (0.3, 0.31, 0.32), 0.42, 1.0)
M_PAINT = mat("index_paint", (0.86, 0.84, 0.78), 0.6, 0.0)
M_STEEL_BRIGHT = mat("bright_steel", (0.46, 0.46, 0.47), 0.3, 1.0, brushed=0.04)
MATERIALS = [M_REC, M_STEEL, M_BARREL, M_POLY, M_RUBBER, M_BORE, M_BRASS, M_ENAMEL, M_LENS, M_AMBER, M_RED,
             M_MARK, M_PAINT, M_STEEL_BRIGHT]
# Tinted in game per shell type (not baked): the top shell's plastic hull and the tape band.
M_HULL = mat("shell_hull", (0.6, 0.05, 0.04), 0.45, 0.0)
M_TAPE = mat("mag_tape", (0.6, 0.05, 0.04), 0.7, 0.0)

# ---------------------------------------------------------------- the trace
PX_MM = 1.885          # photo pixels per millimetre (970 mm over 1828 px)
X0_PX = 716.0          # photo x of the weapon origin
BORE_PY = 231.75       # photo row of the bore axis (levelled copy)
with open(os.path.join(HERE, "outline.json")) as f:
    TRACE = json.load(f)


def P(px, py):
    """Photo pixel -> (x, z) in metres, weapon space (the photo shows the right side, muzzle right)."""
    return ((px - X0_PX) / PX_MM / 1000.0, (BORE_PY - py) / PX_MM / 1000.0)


def PX(px):
    return (px - X0_PX) / PX_MM / 1000.0


def PZ(py):
    return (BORE_PY - py) / PX_MM / 1000.0


def MM(px):
    """A length in photo pixels, in metres."""
    return px / PX_MM / 1000.0


def T(name):
    return [tuple(p) for p in TRACE["parts"][name]]


def column(px):
    """(top row, bottom row) of the silhouette at photo column px (sampled every 4 px)."""
    c = TRACE["columns"]
    k = int(round((px - 56) / 4.0)) * 4 + 56
    return c[str(min(max(k, 56), 1892))]


def clip(pts, keep):
    """Sutherland-Hodgman: the polygon pts clipped by half-planes keep = [(axis, value, sign)], e.g.
    (1, 199, +1) keeps photo rows >= 199."""
    out = list(pts)
    for axis, val, sgn in keep:
        src, out = out, []
        for i in range(len(src)):
            a, b = src[i - 1], src[i]
            ia = (a[axis] - val) * sgn >= 0
            ib = (b[axis] - val) * sgn >= 0
            if ia != ib:
                t = (val - a[axis]) / (b[axis] - a[axis])
                out.append((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t))
            if ib:
                out.append(b)
    return out


REC_HW = 0.0160            # stamped receiver half width (32 mm, a 12-gauge AK)
DC_HW = 0.0166             # dust cover
DC_PY = 199.0              # the dust cover's lower edge (photo row)
SIGHT_Z = PZ(144.0)        # rear notch bottom = front post tip: 46.5 mm over the bore
OPTIC_Z = 0.074            # optic axis (unchanged: data/weapons/saiga12k.tres)
BARREL_R = 0.0108          # 21.6 mm at the muzzle (the photo's edge, plus the red fringe the cutout lost)
BORE_R = 0.0092
MUZZLE_X = PX(1890)
PORT = (868, 986, 203, 222)            # ejection port (px x0, x1, y0, y1)
CH_PX, CH_PY = 999.0, 209.0            # charging handle knob
CARRIER_TRAVEL = 0.075
MAG_TOP_PY = 297.0                     # receiver bottom at the magazine well
PART_IDS = {"body": 0, "slide": 1, "magazine": 2, "stock": 3, "optic": 4}
CURRENT = ["body"]
PART_OF = {}


def part(name):
    CURRENT[0] = name


def hi():
    return hs.D["text"]


def finish(ob, m, **kw):
    PART_OF[ob.name] = CURRENT[0]
    return hs.finish(ob, m, **kw)


def text(name, body, size, loc, rot, m=M_MARK, extrude=0.00010):
    ob = hs.text(name, body, size, loc, rot, m, extrude=extrude)
    if ob:
        PART_OF[ob.name] = CURRENT[0]
    return ob


def chaikin(pts, n=2, closed=True):
    p = np.asarray(pts, float)
    for _ in range(n):
        q = np.roll(p, -1, 0)
        p = np.stack([0.75 * p + 0.25 * q, 0.25 * p + 0.75 * q], 1).reshape(-1, 2)
    return p


def traced(pts):
    return [P(*p) for p in pts]


def lathe_step():
    """Silhouette sampling for the turned parts: every 4 px on HIGH, every 12 on the game mesh."""
    return 4 if hs.D is hs.HIGH else 12


def thin(pts):
    """Every other traced point on the game mesh (the bake carries the curve)."""
    return pts if hs.D is hs.HIGH else pts[::2]


def profile(name, pts_px, width, y=0.0, smooth=1):
    """Side outline (photo px) extruded across Y."""
    xz = chaikin(traced(pts_px), smooth) if smooth else traced(pts_px)
    return hs.side_profile(name, [tuple(p) for p in xz], width, y=y)


def disc_y(name, px, py, r_px, depth, y, m, bevel=0.0004, verts=20):
    x, z = P(px, py)
    return finish(hs.cyl_y(name, MM(r_px), depth, (x, y, z), verts=verts), m, bevel=bevel)


def rivet(name, px, py, r_px=5.5):
    """A domed rivet head on both sides."""
    x, z = P(px, py)
    for side in (1, -1):
        bpy.ops.mesh.primitive_uv_sphere_add(segments=hs.nverts(20), ring_count=8, radius=MM(r_px),
                                             location=(x, side * (REC_HW - MM(r_px) * 0.55), z))
        ob = bpy.context.active_object
        ob.name = f"{name}{side}"
        ob.scale = (1.0, 0.75, 1.0)
        bpy.ops.object.transform_apply(scale=True)
        finish(ob, M_STEEL, bevel=0)


# ---------------------------------------------------------------- SDF helpers (as the SPAS-12's)
def ss(e0, e1, t):
    t = np.clip((t - F32(e0)) / F32(e1 - e0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def rinter(a, b, r):
    a = a + F32(r)
    b = b + F32(r)
    return np.sqrt(np.maximum(a, 0) ** 2 + np.maximum(b, 0) ** 2) + np.minimum(np.maximum(a, b), 0) - F32(r)


def poly_sdf(x, z, V2):
    d = None
    s = None
    n = len(V2)
    for i in range(n):
        ax, az = V2[i]
        bx, bz = V2[i - 1]
        ex, ez = F32(bx - ax), F32(bz - az)
        wx, wz = x - F32(ax), z - F32(az)
        h = np.clip((wx * ex + wz * ez) / F32(ex * ex + ez * ez + 1e-12), 0.0, 1.0)
        dx, dz = wx - ex * h, wz - ez * h
        dd = dx * dx + dz * dz
        c1 = z >= F32(az)
        c2 = z < F32(bz)
        c3 = ex * wz > ez * wx
        flip = (c1 & c2 & c3) | (~c1 & ~c2 & ~c3)
        if d is None:
            d = dd
            s = np.where(flip, F32(-1), F32(1))
        else:
            d = np.minimum(d, dd)
            s = np.where(flip, -s, s)
    return s * np.sqrt(d)


def seg_sdf(x, z, a, b, r):
    """Distance to a capsule from a to b (metres, xz) of radius r."""
    ax, az = a
    bx, bz = b
    ex, ez = F32(bx - ax), F32(bz - az)
    wx, wz = x - F32(ax), z - F32(az)
    h = np.clip((wx * ex + wz * ez) / F32(ex * ex + ez * ez + 1e-12), 0.0, 1.0)
    return np.sqrt((wx - ex * h) ** 2 + (wz - ez * h) ** 2) - F32(r)


class FnPrim(sdf.Prim):
    def __init__(self, lo, hi_, f):
        self.lo, self.hi, self.f = np.asarray(lo, float), np.asarray(hi_, float), f

    def aabb(self):
        return self.lo, self.hi

    def __call__(self, x, y, z):
        return self.f(x, y, z)


def carve(f, band, depth):
    """Cuts a groove `depth` deep where band < 0 (band: signed distance to the groove's sides)."""
    return np.maximum(f, np.minimum(-band, f + F32(depth)))


def sculpt(name, lo, hi_, model, h, m):
    lo = tuple(v + h * k for v, k in zip(lo, (0.371, 0.413, 0.297)))
    grid = sdf.Grid(lo, hi_, h)
    print(f"saiga12k: sculpting {name} on {grid.shape} ({grid.size / 1e6:.1f} M cells)")
    F = model.evaluate(grid)
    me = sdf.to_mesh(name, F, grid)
    del F
    ob = hs.link(bpy.data.objects.new(name, me))
    me.materials.append(m)
    me.shade_smooth()
    PART_OF[ob.name] = CURRENT[0]
    hs.PARTS.append(ob)
    return ob


def decimated(ob, tris):
    dec = ob.modifiers.new("decimate", "DECIMATE")
    dec.ratio = min(1.0, tris / max(1, 2 * len(ob.data.polygons)))
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.convert(target="MESH")
    return ob


def sculpted(name, lo, hi_, model, m, h_high, low_tris):
    if hi():
        return sculpt(name + "_high", lo, hi_, model, 2.2 * h_high if args.fast else h_high, m)
    return decimated(sculpt(name + "_low", lo, hi_, model, 0.0011, m), low_tris)


# ---------------------------------------------------------------- stock and butt pad (sculpts)
STOCK_OUT = chaikin(traced(T("stock")), 1)
PAD_OUT = chaikin(traced(T("pad")), 1)
STOCK_SLOT = traced(TRACE["holes"]["stock"][0])
STOCK_LO = (PX(112), -0.0225, PZ(420))
STOCK_HI = (PX(556), 0.0225, PZ(220))
PANEL = (P(187, 320), P(368, 283), MM(9.5))     # the long recessed panel on each side
PAD_HOLES = [(74.0 + 12.0 * (i % 2), 254.0 + 6.4 * i) for i in range(22)]


def stock_hw(x):
    """40 mm across the butt, 34 at the wrist, 32 at the hinge block."""
    hw = F32(0.0200) + (F32(0.0170) - F32(0.0200)) * ss(PX(330), PX(470), x)
    return hw + (F32(0.0160) - F32(0.0170)) * ss(PX(520), PX(540), x)


def stock_model():
    m = sdf.Model()

    def f(x, y, z):
        return rinter(poly_sdf(x, z, STOCK_OUT), np.abs(y) - stock_hw(x), 0.0075)
    m.add(FnPrim(STOCK_LO, STOCK_HI, f))

    def detail(fv, x, y, z):
        fv = carve(fv, seg_sdf(x, z, PANEL[0], PANEL[1], PANEL[2]), 0.0024)
        fv = np.maximum(fv, -poly_sdf(x, z, STOCK_SLOT))       # the sling slot goes right through
        return fv
    m.fn(STOCK_LO, STOCK_HI, detail)
    return m


def pad_model():
    m = sdf.Model()
    lo, hi_ = (PX(58), -0.0225, PZ(424)), (PX(122), 0.0225, PZ(225))

    def f(x, y, z):
        return rinter(poly_sdf(x, z, PAD_OUT), np.abs(y) - F32(0.0205), 0.0060)
    m.add(FnPrim(lo, hi_, f))

    def holes(fv, x, y, z):
        for px, py in PAD_HOLES:
            hx, hz = P(px, py)
            fv = carve(fv, np.sqrt((x - F32(hx)) ** 2 + (z - F32(hz)) ** 2) - F32(MM(4.2)), 0.0035)
        return fv
    m.fn(lo, hi_, holes)
    return m, lo, hi_


def build_stock():
    part("stock")
    sculpted("stock", STOCK_LO, STOCK_HI, stock_model(), M_POLY, 0.00055, args.low_stock)
    pm, lo, hi_ = pad_model()
    sculpted("butt_pad", lo, hi_, pm, M_RUBBER, 0.0005, 640)
    # Hinge block and pin on the right, the front sling loop.
    hx0, hx1 = PX(540), PX(553)
    finish(hs.box("hinge_block", (hx1 - hx0, 0.031, PZ(232) - PZ(300)), ((hx0 + hx1) / 2, 0, (PZ(232) + PZ(300)) / 2)),
           M_STEEL, bevel=0.0012)
    finish(hs.cyl_z("hinge_knuckle", 0.0042, PZ(236) - PZ(300), (PX(552), -0.0150, (PZ(236) + PZ(300)) / 2), verts=24),
           M_STEEL, bevel=0.0006)
    loop = hs.tube_path("sling_loop", [V((PX(510), -0.0168, PZ(240))), V((PX(503), -0.0215, PZ(256))),
                                       V((PX(501), -0.0222, PZ(272))), V((PX(503), -0.0215, PZ(290))),
                                       V((PX(511), -0.0168, PZ(305)))], 0.0019, resolution=8)
    finish(loop, M_STEEL, bevel=0, smooth=True)
    part("body")


# ---------------------------------------------------------------- receiver, dust cover, rear sight
def build_receiver():
    rec_px = clip(T("receiver"), [(1, DC_PY, 1)])
    rec = profile("receiver", rec_px, 2 * REC_HW, smooth=0)
    # Ejection port and the charging handle's channel on the right.
    x0, x1, y0, y1 = PORT
    hs.cut(rec, hs.box("eject_port", (PX(x1) - PX(x0), 0.010, PZ(y0) - PZ(y1)),
                       ((PX(x0) + PX(x1)) / 2, -REC_HW, (PZ(y0) + PZ(y1)) / 2)))
    hs.cut(rec, hs.box("ch_channel", (PX(1006) - PX(850), 0.006, MM(9)), ((PX(850) + PX(1006)) / 2, -REC_HW, PZ(208))))
    finish(rec, M_REC, bevel=0.0007)
    finish(hs.box("rec_inside", (PX(x1) - PX(x0), 0.004, PZ(y0) - PZ(y1)),
                  ((PX(x0) + PX(x1)) / 2, -REC_HW + 0.0065, (PZ(y0) + PZ(y1)) / 2)), M_BORE, bevel=0)
    # The stamped dimple over the magazine well and the reinforcing rib at its front edge.
    finish(profile("well_dimple", [(921, 229), (1002, 229), (1002, 251), (921, 251)], 2 * REC_HW + 0.0010, smooth=0),
           M_REC, bevel=0.0006)
    finish(profile("well_rib", [(851, 224), (857, 224), (858, 284), (852, 284)], 2 * REC_HW + 0.0006, smooth=0),
           M_REC, bevel=0.0005)
    # The lower lip of the magazine well.
    finish(profile("well_lip", [(840, 285), (1000, 285), (1003, 289), (1000, 293), (840, 293)], 2 * REC_HW + 0.0010,
                   smooth=0), M_REC, bevel=0.0004)
    # Rivets and pins (photo positions; the same rivets pass through to the left side).
    for i, (px, py, r) in enumerate(((577, 237, 6), (588, 290, 5), (636, 264, 5), (712, 288, 5),
                                     (928, 262, 6), (1010, 262, 6.5), (1030, 262, 6.5))):
        rivet(f"rivet{i}", px, py, r)
    # Stock latch plate (right, at the rear trunnion) with its hole.
    plate = profile("latch_plate", [(560, 256), (595, 256), (598, 265), (595, 275), (560, 275), (557, 265)], 0.0024,
                    y=-REC_HW - 0.0008, smooth=1)
    hx, hz = P(585, 265)
    hs.cut(plate, hs.cyl_y("latch_hole", MM(4.2), 0.01, (hx, -REC_HW, hz), verts=16))
    finish(plate, M_STEEL, bevel=0.0005)
    # Safety lever (right): the boss on its pivot, the arm rising to the dust cover's edge and running
    # forward over the port's rear; the finger shelf under the bend.
    y = -REC_HW - 0.0010
    disc_y("safety_boss", 660, 262, 11.5, 0.0030, y - 0.0005, M_STEEL, bevel=0.0007, verts=32)
    disc_y("safety_pivot", 660, 262, 4.5, 0.0012, y - 0.0021, M_STEEL_BRIGHT, bevel=0.0003)
    arm = [(652, 252), (668, 245), (700, 233), (716, 223), (728, 213), (746, 206), (860, 201), (861, 212), (812, 214),
           (748, 216), (734, 224), (718, 238), (700, 250), (672, 271), (660, 274)]
    finish(profile("safety_lever", arm, 0.0019, y=y, smooth=1), M_STEEL, bevel=0.0005)
    finish(profile("safety_shelf", [(728, 216), (744, 216), (742, 230), (731, 232)], 0.0050, y=y - 0.0015, smooth=0),
           M_STEEL, bevel=0.0006)
    # Warsaw-pact side rail (left), where the optic bracket clamps.
    finish(hs.section("side_rail", [(0, -0.006), (0.0045, -0.004), (0.0045, 0.012), (0, 0.014)], PX(605), PX(820)),
           M_STEEL, bevel=0.0006)
    for ob in hs.PARTS[-1:]:
        ob.location = (0, REC_HW - 0.0005, PZ(232))
    # Markings: the left side's model line, the right side's serial.
    text("mark_left", "SAIGA-12K  ISP. 030   12/76", 0.0034, (PX(905), REC_HW + 0.00005, PZ(262)), (PI / 2, 0, PI))
    text("mark_maker", "KALASHNIKOV", 0.0028, (PX(905), REC_HW + 0.00005, PZ(272)), (PI / 2, 0, PI))
    text("mark_serial", "ZH049", 0.0026, (PX(873), -REC_HW - 0.00005, PZ(220)), (PI / 2, 0, 0))
    text("mark_safe", "S", 0.0034, (PX(864), -REC_HW - 0.00005, PZ(244)), (PI / 2, 0, 0))


def build_dust_cover():
    dc_px = clip(T("receiver"), [(1, DC_PY + 1.5, -1), (1, 157.5, 1), (0, 566, 1)])
    dc = profile("dust_cover", dc_px, 2 * DC_HW, smooth=0)
    finish(dc, M_REC, bevel=0.0032, segments=4, angle=50)
    # The cover's lower lip (the bright band in the photo) and its locking stud at the rear.
    finish(hs.box("dc_lip", (PX(990) - PX(625), 2 * DC_HW + 0.0006, MM(4)), ((PX(625) + PX(990)) / 2, 0, PZ(197))),
           M_REC, bevel=0.0005)
    # The rear trunnion's hump behind it, part of the receiver.
    hump = profile("rear_hump", clip(T("receiver"), [(1, DC_PY + 1.5, -1), (0, 568, -1)]), 2 * REC_HW, smooth=0)
    finish(hump, M_REC, bevel=0.0016, angle=40)
    # Picatinny rail on top: 10 mm slot pitch, as photographed (x 606 to 984).
    x0, x1 = PX(606), PX(984)
    rail = hs.section("top_rail", [(-0.0106, PZ(158)), (-0.0106, PZ(153)), (-0.0080, PZ(150.5)), (-0.0080, PZ(148)),
                                   (0.0080, PZ(148)), (0.0080, PZ(150.5)), (0.0106, PZ(153)), (0.0106, PZ(158))], x0, x1)
    n = int((x1 - x0) / 0.010)
    for i in range(n):
        xc = x0 + 0.005 + i * 0.010 + ((x1 - x0) - n * 0.010) / 2
        hs.cut(rail, hs.box(f"rail_slot{i}", (0.0052, 0.03, 0.0032), (xc, 0, PZ(148) - 0.0003)))
    finish(rail, M_STEEL, bevel=0.0004)


def build_rear_sight():
    rs = T("rear_sight")
    block = clip(rs, [(0, 1044, 1)])
    finish(profile("rs_block", block, 0.026, smooth=1), M_STEEL, bevel=0.0012)
    # The leaf over the dust cover's front with its notch; the slider; the block's pin.
    leaf = clip(rs, [(0, 1046, -1), (1, 169, -1)])
    finish(profile("rs_leaf", leaf, 0.0120, smooth=0), M_STEEL, bevel=0.0005)
    sx0, sx1 = PX(1012), PX(1030)
    finish(hs.box("rs_slider", (sx1 - sx0, 0.0150, MM(9)), ((sx0 + sx1) / 2, 0, PZ(160))), M_STEEL, bevel=0.0007)
    for side in (1, -1):
        finish(hs.box(f"rs_slider_btn{side}", (MM(6), 0.0025, MM(6)), ((sx0 + sx1) / 2, side * 0.0085, PZ(160))),
               M_STEEL_BRIGHT, bevel=0.0004)
    disc_y("rs_pin", 1022, 210, 4.0, 0.0272, 0.0, M_STEEL, verts=16)
    # Notch: the leaf top between the two shoulders, at the sight line.
    finish(hs.box("rs_notch_dark", (0.0008, 0.0030, 0.0018), (PX(996), 0, SIGHT_Z + 0.0009)), M_BORE, bevel=0)


# ---------------------------------------------------------------- handguards, gas tube, front sight, barrel
HG_OUT = chaikin(traced(T("lower_hg")), 1)
HG_LO = (PX(1042), -0.026, PZ(303))
HG_HI = (PX(1370), 0.026, PZ(200))
HG_GROOVES = [(213.3, 1050, 1277), (221.7, 1050, 1277), (230.0, 1050, 1277), (238.3, 1050, 1158),
              (246.7, 1050, 1158), (255.0, 1050, 1158), (263.3, 1050, 1158), (271.7, 1050, 1120)]
HG_RIBS = [1283, 1297, 1311, 1325]


def hg_model():
    m = sdf.Model()

    def f(x, y, z):
        d = rinter(poly_sdf(x, z, HG_OUT), np.abs(y) - F32(0.0235), 0.0105)
        barrel = np.sqrt(z * z + y * y) - F32(BARREL_R + 0.0008)
        return np.maximum(d, -barrel)
    m.add(FnPrim(HG_LO, HG_HI, f))

    def grooves(fv, x, y, z):
        for py, xa, xb in HG_GROOVES:
            band = np.abs(z - F32(PZ(py))) - F32(MM(1.35))
            band = np.where((x > F32(PX(xa))) & (x < F32(PX(xb))), band, np.maximum(band, F32(0.002)))
            fv = carve(fv, band, 0.0016)
        for px in HG_RIBS:
            band = np.maximum(np.abs(x - F32(PX(px))) - F32(MM(1.6)), np.abs(z - F32(PZ(226))) - F32(MM(12)))
            fv = carve(fv, band, 0.0014)
        return fv
    m.fn(HG_LO, HG_HI, grooves)
    return m


def build_front():
    sculpted("lower_handguard", HG_LO, HG_HI, hg_model(), M_POLY, 0.00045, args.low_hg)
    # Handguard retainer ring at the front.
    finish(hs.loft_x("hg_cap", [(PX(1346), PZ(205), PZ(271), 0.0226), (PX(1366), PZ(205), PZ(271), 0.0226)],
                     power=3.0), M_STEEL, bevel=0.0012)

    # Gas-tube cover (upper handguard): round, its radius read from the silhouette every 4 px.
    zc = PZ(177.0)
    prof = []
    for px in range(1128, 1346, lathe_step()):
        top = column(px)[0]
        prof.append((PX(px), max(0.004, PZ(top) - zc)))
    prof[0] = (prof[0][0], prof[0][1] - 0.0012)
    prof[-1] = (prof[-1][0], prof[-1][1] - 0.0012)
    uhg = hs.lathe_x("upper_handguard", prof, verts=48)
    uhg.location.z = zc
    finish(uhg, M_POLY, bevel=0.0010, angle=30)
    for px in (1130, 1336):
        r = PZ(column(px + 6)[0]) - zc
        ring = hs.lathe_x(f"uhg_ring{px}", [(PX(px), r - 0.0006), (PX(px) + 0.0010, r + 0.0004),
                                            (PX(px) + 0.0045, r + 0.0004), (PX(px) + 0.0055, r - 0.0006)], verts=48)
        ring.location.z = zc
        finish(ring, M_STEEL, bevel=0.0003)

    # Gas tube between the cover and the front sight (its two rings), the gas block under the sight.
    zg = PZ(185.0)
    gprof = [(PX(1346), 0.0118), (PX(1362), 0.0118), (PX(1364), 0.0113), (PX(1374), 0.0113), (PX(1376), 0.0118),
             (PX(1381), 0.0118), (PX(1383), PZ(163) - zg), (PX(1446), PZ(163) - zg)]
    gt = hs.lathe_x("gas_tube", gprof, verts=40)
    gt.location.z = zg
    finish(gt, M_STEEL, bevel=0.0005)
    gb = T("gas_block")
    base = clip(gb, [(0, 1440, 1), (1, 160, 1)])
    finish(profile("fs_base", base, 0.028, smooth=1), M_STEEL, bevel=0.0012)
    # The ears with the window between them (the traced hole), the post on its drum between the ears.
    ears = clip(gb, [(0, 1444, 1), (1, 166, -1)])
    for side in (1, -1):
        e = profile(f"fs_ear{side}", ears, 0.0034, y=side * 0.0082, smooth=1)
        finish(e, M_STEEL, bevel=0.0007)
    hole = traced(TRACE["holes"]["gas_block"][0])
    win = hs.side_profile("fs_window", [tuple(p) for p in chaikin(hole, 1)], 0.040)
    for ob in hs.PARTS[-3:]:
        if ob.name.startswith("fs_base"):
            hs.cut(ob, win)
    pcx = PX(1461)
    finish(hs.cyl_z("fs_drum", 0.0052, 0.009, (pcx, 0, PZ(166) + 0.0045), verts=24), M_STEEL, bevel=0.0005)
    finish(hs.box("fs_post", (0.0022, 0.0022, SIGHT_Z - PZ(166) - 0.009), (pcx, 0, (SIGHT_Z + PZ(166) + 0.009) / 2)),
           M_STEEL, bevel=0.0003)
    finish(hs.box("fs_post_tip", (0.0012, 0.0018, 0.0012), (pcx - 0.0005, 0, SIGHT_Z - 0.0006)), M_AMBER, bevel=0)

    # Barrel from the trunnion to the muzzle device; the rail clamp under it.
    finish(hs.cyl_x("barrel", BARREL_R, PX(1040), PX(1774), verts=40), M_BARREL, bevel=0.0004)
    finish(hs.cyl_x("barrel_sleeve", BARREL_R + 0.0018, PX(1366), PX(1484), verts=40), M_STEEL, bevel=0.0006)
    rail = profile("low_rail", T("rail_low"), 0.0156, smooth=0)
    x0, x1 = PX(1390), PX(1488)
    for i in range(int((x1 - x0) / 0.010)):
        hs.cut(rail, hs.box(f"lrail_slot{i}", (0.0052, 0.03, 0.0032), (x0 + 0.006 + i * 0.010, 0, PZ(266.5) + 0.0003)))
    finish(rail, M_STEEL, bevel=0.0004)

    # Slotted muzzle device: its radius from the silhouette, four long slots, the bore.
    zc = 0.0
    mprof = [(PX(1772), BARREL_R + 0.0004)]
    for px in range(1776, 1888, lathe_step()):
        t, b = column(px)
        mprof.append((PX(px), max(BARREL_R + 0.0008, MM((b - t) / 2.0 + 1.0))))
    mprof.append((MUZZLE_X, mprof[-1][1] - 0.0012))
    md = hs.lathe_x("muzzle_device", mprof, verts=48)
    for k in range(6):
        a = 2 * PI * k / 6 + PI / 6
        s = hs.box(f"md_slot{k}", (PX(1866) - PX(1792), 0.0042, 0.012),
                   ((PX(1792) + PX(1866)) / 2, math.cos(a) * 0.013, math.sin(a) * 0.013), (a - PI / 2, 0, 0))
        hs.cut(md, s)
    hs.cut(md, hs.cyl_x("md_bore", BORE_R, PX(1770), MUZZLE_X + 0.01, verts=32))
    finish(md, M_STEEL, bevel=0.0006)
    finish(hs.cyl_x("md_core", BORE_R + 0.0002, PX(1790), PX(1870), verts=32), M_BORE, bevel=0)


# ---------------------------------------------------------------- pistol grip, guard, trigger, catch
GRIP_OUT = chaikin(traced(T("grip")), 1)
GRIP_LO = (PX(525), -0.018, PZ(525))
GRIP_HI = (PX(690), 0.018, PZ(292))


def grip_model():
    m = sdf.Model()

    def f(x, y, z):
        hw = F32(0.0148) + F32(0.0008) * ss(PZ(330), PZ(420), z)
        return rinter(poly_sdf(x, z, GRIP_OUT), np.abs(y) - hw, 0.0068)
    m.add(FnPrim(GRIP_LO, GRIP_HI, f))
    return m


TRIGGER = [(706, 298), (721, 298), (723, 312), (729, 330), (738, 348), (737, 354), (731, 353), (722, 338), (712, 322),
           (705, 308)]
CATCH = [(835, 296), (846, 296), (846, 318), (843, 343), (836, 348), (833, 330)]


def build_lower():
    sculpted("grip", GRIP_LO, GRIP_HI, grip_model(), M_POLY, 0.00045, args.low_grip)
    finish(profile("grip_screw_head", [(590, 506), (606, 509), (606, 513), (590, 512)], 0.020, smooth=0), M_STEEL,
           bevel=0.0004)
    g = profile("trigger_guard", thin(T("guard")), 0.0100, smooth=1)
    hole = traced(thin(TRACE["holes"]["guard"][0]))
    hs.cut(g, hs.side_profile("guard_hole", [tuple(p) for p in chaikin(hole, 1)], 0.04))
    finish(g, M_STEEL, bevel=0.0008)
    finish(profile("trigger", TRIGGER, 0.0060, smooth=2), M_STEEL, bevel=0.0007)
    disc_y("trigger_pin", 712, 288, 3.0, 2 * REC_HW + 0.001, 0.0, M_STEEL_BRIGHT, verts=16)
    finish(profile("mag_catch", CATCH, 0.0130, smooth=1), M_STEEL, bevel=0.0008)


# ---------------------------------------------------------------- magazine (sculpt) and the tinted parts
MAG_PTS = np.asarray(T("magazine"), float)
_c = MAG_PTS.mean(0)
_u, _s, _vt = np.linalg.svd(MAG_PTS - _c)
MAG_AXIS = _vt[0] if _vt[0][1] > 0 else -_vt[0]   # down the magazine (photo px, +y down)
MAG_ACROSS = np.array((-MAG_AXIS[1], MAG_AXIS[0])) # toward the front (+x)
if MAG_ACROSS[0] < 0:
    MAG_ACROSS = -MAG_ACROSS


def mag_frame_px(u, v):
    """Photo point at u px down the magazine from its top centre, v px toward its front."""
    top = MAG_TOP_CENTRE
    return top + MAG_AXIS * u + MAG_ACROSS * v


_proj = (MAG_PTS - _c) @ MAG_AXIS
MAG_LEN_PX = float(_proj.max() - _proj.min())
_w = (MAG_PTS - _c) @ MAG_ACROSS
MAG_TOP_CENTRE = _c + MAG_AXIS * _proj.min() + MAG_ACROSS * (_w.max() + _w.min()) / 2
MAG_HALF_PX = float((_w.max() - _w.min()) / 2)
# The magazine continues 22 px up inside the well (the feed lips), so it has a top when it drops:
# the traced top edge's two corners carried up the magazine's axis.
_top = MAG_PTS[MAG_PTS[:, 1] < MAG_TOP_PY + 1.5]
_rear, _front = _top[np.argmin(_top[:, 0])], _top[np.argmax(_top[:, 0])]
_vr = float((_rear - MAG_TOP_CENTRE) @ MAG_ACROSS) + 3.0
_vf = float((_front - MAG_TOP_CENTRE) @ MAG_ACROSS) - 3.0
_top_ext = [tuple(_rear + MAG_ACROSS * 3.0 + MAG_AXIS * 6.0), tuple(_front - MAG_ACROSS * 3.0 + MAG_AXIS * 6.0),
            tuple(mag_frame_px(-22, _vf)), tuple(mag_frame_px(-22, _vr))]


MAG_OUT = chaikin(traced(T("magazine")), 1)
MAG_EXT = traced(_top_ext)
SHELL_PX = (852.0, 286.0)          # the top shell's head, in the feed lips (hidden while the magazine is in)
MAG_LO = (PX(820), -0.018, PZ(690))
MAG_HI = (PX(1150), 0.018, PZ(262))
MAG_HW = 0.0150
MAG_FLOOR = ((1025, 673), (1132, 601))                 # the floor plate, along the bottom edge
MAG_TAPE = ((926.5, 524.3), (1063.5, 469.1))            # the tint band, in the gap between the oval rows
# The long ovals, two staggered rows of three (photo px, top end to bottom end, read off the crop).
MAG_OVALS = [((898, 393), (937, 497)), ((950, 378), (996, 476)), ((990, 364), (1026, 459)),
             ((956, 533), (1021, 639)), ((1003, 515), (1062, 616)), ((1043, 503), (1095, 592))]


def mag_model():
    m = sdf.Model()

    def f(x, y, z):
        d2 = np.minimum(poly_sdf(x, z, MAG_OUT), poly_sdf(x, z, MAG_EXT))
        return rinter(d2, np.abs(y) - F32(MAG_HW), 0.0055)
    m.add(FnPrim(MAG_LO, MAG_HI, f))

    def detail(fv, x, y, z):
        for a, b in MAG_OVALS:
            fv = carve(fv, seg_sdf(x, z, P(*a), P(*b), MM(5.0)), 0.0011)
        # The seam where the thicker collar at the top meets the body (the bright line in the photo).
        fv = carve(fv, seg_sdf(x, z, P(848, 376), P(1018, 334), MM(0.9)), 0.0008)
        return fv
    m.fn(MAG_LO, MAG_HI, detail)
    return m


def build_magazine():
    part("magazine")
    sculpted("magazine", MAG_LO, MAG_HI, mag_model(), M_POLY, 0.00045, args.low_mag)
    # Floor plate at the bottom end.
    a, b = P(*MAG_FLOOR[0]), P(*MAG_FLOOR[1])
    ang = math.atan2(b[1] - a[1], b[0] - a[0])
    finish(hs.box("mag_floor", (math.hypot(b[0] - a[0], b[1] - a[1]), 2 * MAG_HW + 0.0010, 0.0040),
                  ((a[0] + b[0]) / 2, 0, (a[1] + b[1]) / 2), (0, -ang, 0)), M_POLY, bevel=0.0010)
    # The top shell's brass head, sitting in the feed lips (the hull is tinted, build_tinted_parts).
    hx, hz = P(*SHELL_PX)
    finish(hs.cyl_x("top_shell_head", 0.0108, hx, hx + 0.014, verts=32, z=hz), M_BRASS, bevel=0.0004)
    finish(hs.cyl_x("top_shell_rim", 0.0114, hx - 0.0012, hx + 0.0002, verts=32, z=hz), M_BRASS, bevel=0.0002)
    part("body")


def build_tinted_parts():
    """The top shell's plastic hull and the tape band round the magazine (tinted per shell type)."""
    hx, hz = P(*SHELL_PX)
    hull = hs.lathe_x("shell_hull", [(hx + 0.0138, 0.0101), (hx + 0.064, 0.0101), (hx + 0.066, 0.0094),
                                     (hx + 0.067, 0.0055), (hx + 0.0671, 0.0)], verts=24)
    hull.location.z = hz
    hull.data.materials.append(M_HULL)
    hull.data.shade_smooth()
    a, b = P(*MAG_TAPE[0]), P(*MAG_TAPE[1])
    ang = math.atan2(b[1] - a[1], b[0] - a[0])
    tape = hs.box("mag_tape", (math.hypot(b[0] - a[0], b[1] - a[1]), 2 * MAG_HW + 0.0016, 0.016),
                  ((a[0] + b[0]) / 2, 0, (a[1] + b[1]) / 2), (0, -ang, 0))
    bev = tape.modifiers.new("bevel", "BEVEL")
    bev.width, bev.segments = 0.0025, 3
    tape.data.materials.append(M_TAPE)
    tape.data.shade_smooth()
    out = []
    for ob in (hull, tape):
        bpy.ops.object.select_all(action="DESELECT")
        ob.select_set(True)
        bpy.context.view_layer.objects.active = ob
        bpy.ops.object.convert(target="MESH")
        out.append(ob)
    return out


# ---------------------------------------------------------------- bolt carrier and charging handle
def build_carrier():
    part("slide")
    x0, x1, y0, y1 = PORT
    finish(hs.box("carrier", (PX(x1 + 30) - PX(x0 - 60), 2 * REC_HW - 0.007, PZ(y0 - 4) - PZ(y1 + 2)),
                  ((PX(x0 - 60) + PX(x1 + 30)) / 2, 0, (PZ(y0 - 4) + PZ(y1 + 2)) / 2)), M_STEEL, bevel=0.0010)
    finish(hs.box("carrier_cut", (MM(40), 0.0010, MM(8)), (PX(940), -REC_HW + 0.0036, PZ(214))), M_BORE, bevel=0)
    finish(hs.cyl_x("bolt_head", 0.0090, PX(950), PX(985), verts=32, z=PZ(213), y=0.0), M_STEEL_BRIGHT, bevel=0.0005)
    hx, hz = P(CH_PX, CH_PY)
    finish(hs.box("ch_stem", (MM(12), 0.016, MM(9)), (hx - 0.001, -REC_HW - 0.004, hz)), M_STEEL, bevel=0.0008)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=hs.nverts(24), ring_count=12, radius=0.0062,
                                         location=(hx, -REC_HW - 0.0145, hz))
    ball = bpy.context.active_object
    ball.name = "ch_knob"
    ball.scale = (1.0, 0.85, 1.0)
    bpy.ops.object.transform_apply(scale=True)
    finish(ball, M_STEEL, bevel=0)
    part("body")


# ---------------------------------------------------------------- optic (kept: the slug scope)
def build_optic():
    """PSO-1-pattern scope (1x) on its side bracket, clamped on the left side rail."""
    part("optic")
    z = OPTIC_Z
    yl = REC_HW + 0.0040
    finish(hs.box("br_clamp", (0.112, 0.0105, 0.024), (-0.012, yl + 0.0052, PZ(232) + 0.004)), M_ENAMEL, bevel=0.0012)
    web = hs.prism("br_web", [(-0.062, yl + 0.0025, PZ(232) + 0.015), (0.043, yl + 0.0025, PZ(232) + 0.015),
                              (0.069, yl + 0.0025, z - 0.014), (-0.053, yl + 0.0025, z - 0.014)], (0, 0.007, 0))
    hs.cut(web, hs.box("br_web_window", (0.062, 0.03, 0.014), (-0.003, yl + 0.006, 0.040)))
    finish(web, M_ENAMEL, bevel=0.0012)
    finish(hs.box("br_saddle", (0.122, yl + 0.012, 0.007), (0.008, (yl + 0.0095) / 2 - 0.006, z - 0.0165)),
           M_ENAMEL, bevel=0.0012)
    for i, x in enumerate((-0.047, 0.061)):
        ring = hs.lathe_x(f"br_ring{i}", [(x - 0.007, 0.0130), (x - 0.0065, 0.0162), (x + 0.0065, 0.0162),
                                          (x + 0.007, 0.0130)], verts=48)
        ring.location = (0, 0, z)
        finish(ring, M_ENAMEL, bevel=0.0006)
        finish(hs.box(f"br_ring_foot{i}", (0.014, 0.020, 0.008), (x, 0, z - 0.0145)), M_ENAMEL, bevel=0.0008)
        finish(hs.cyl_z(f"br_ring_screw{i}", 0.0024, 0.003, (x, 0.0, z + 0.0170), verts=12), M_STEEL, bevel=0.0003)
    finish(hs.box("br_lever", (0.080, 0.003, 0.006), (-0.021, yl + 0.0122, PZ(232) + 0.004)), M_STEEL, bevel=0.0008)
    finish(hs.cyl_y("br_lever_knob", 0.0052, 0.008, (-0.061, yl + 0.0145, PZ(232) + 0.004), verts=24), M_STEEL,
           bevel=0.0012)
    finish(hs.cyl_y("br_tension", 0.0068, 0.006, (0.033, yl + 0.0135, PZ(232) + 0.004), verts=24), M_ENAMEL,
           bevel=0.0012)

    def scope_lathe(name, prof, m, verts=48, bevel=0.0006):
        ob = hs.lathe_x(name, prof, verts=verts)
        ob.location = (0, 0, z)
        return finish(ob, m, bevel=bevel)

    dx = 0.013
    cup = hs.lathe_x("eyecup", [(dx - 0.170, 0.0175), (dx - 0.169, 0.0205), (dx - 0.166, 0.0215), (dx - 0.152, 0.0208),
                                (dx - 0.142, 0.0192), (dx - 0.134, 0.0178)], verts=48)
    cup.location = (0, 0, z)
    hs.cut(cup, hs.cyl_x("eyecup_hole", 0.0148, dx - 0.175, dx - 0.137, verts=48, z=z))
    finish(cup, M_RUBBER, bevel=0.0008)
    for k in range(3):
        scope_lathe(f"eyecup_ridge{k}", [(dx - 0.1615 + k * 0.007, 0.0208), (dx - 0.1605 + k * 0.007, 0.0216),
                                         (dx - 0.1585 + k * 0.007, 0.0216), (dx - 0.1575 + k * 0.007, 0.0206)],
                    M_RUBBER, bevel=0)
    scope_lathe("ocular_lens", [(dx - 0.1385, 0.0), (dx - 0.1385, 0.0149), (dx - 0.1375, 0.0149), (dx - 0.1375, 0.0)],
                M_LENS, bevel=0)
    scope_lathe("ocular_bell", [(dx - 0.137, 0.0176), (dx - 0.133, 0.0182), (dx - 0.112, 0.0182), (dx - 0.106, 0.0160),
                                (dx - 0.098, 0.0134)], M_ENAMEL)
    for k in range(14):
        scope_lathe(f"focus_knurl{k}", [(dx - 0.131 + k * 0.0012, 0.0182), (dx - 0.1306 + k * 0.0012, 0.0186),
                                        (dx - 0.1302 + k * 0.0012, 0.0182)], M_ENAMEL, verts=48, bevel=0)
    finish(hs.cyl_x("tube", 0.0130, dx - 0.100, dx + 0.084, verts=48, z=z), M_ENAMEL, bevel=0.0004)
    scope_lathe("objective_bell", [(dx + 0.082, 0.0131), (dx + 0.090, 0.0140), (dx + 0.100, 0.0168),
                                   (dx + 0.106, 0.0174)], M_ENAMEL)
    shade = hs.lathe_x("sunshade", [(dx + 0.104, 0.0168), (dx + 0.105, 0.0176), (dx + 0.143, 0.0176),
                                    (dx + 0.144, 0.0168)], verts=48)
    shade.location = (0, 0, z)
    hs.cut(shade, hs.cyl_x("sunshade_bore", 0.0157, dx + 0.106, dx + 0.150, verts=48, z=z))
    finish(shade, M_ENAMEL, bevel=0.0005)
    scope_lathe("objective_lens", [(dx + 0.1065, 0.0), (dx + 0.1065, 0.0158), (dx + 0.1075, 0.0158),
                                   (dx + 0.1075, 0.0)], M_LENS, bevel=0)
    finish(hs.loft_x("turret_saddle", [(dx - 0.024, z + 0.0125, z - 0.0115, 0.0150),
                                       (dx - 0.020, z + 0.0158, z - 0.0128, 0.0162),
                                       (dx + 0.020, z + 0.0158, z - 0.0128, 0.0162),
                                       (dx + 0.024, z + 0.0125, z - 0.0115, 0.0150)], power=4.0), M_ENAMEL, bevel=0.0008)

    def drum(name, centre, axis, r, h):
        d = hs.cyl_z(name, r, h, centre, verts=48) if axis == "z" else hs.cyl_y(name, r, h, centre, verts=48)
        finish(d, M_ENAMEL, bevel=0.0010)
        for k in range(24):
            a = 2 * PI * k / 24
            if axis == "z":
                loc = (centre[0] + math.cos(a) * r, centre[1] + math.sin(a) * r, centre[2] - h * 0.12)
                ridge = hs.box(f"{name}_ridge{k}", (0.0014, 0.0014, h * 0.62), loc, (0, 0, a))
            else:
                loc = (centre[0] + math.cos(a) * r, centre[1] + h * 0.12, centre[2] + math.sin(a) * r)
                ridge = hs.box(f"{name}_ridge{k}", (0.0014, h * 0.62, 0.0014), loc, (0, -a, 0))
            finish(ridge, M_ENAMEL, bevel=0)

    drum("elev_drum", (dx, 0.0, z + 0.0158 + 0.009), "z", 0.0142, 0.018)
    finish(hs.cyl_z("elev_cap", 0.0108, 0.003, (dx, 0.0, z + 0.0158 + 0.0195), verts=40), M_ENAMEL, bevel=0.0008)
    finish(hs.box("elev_index", (0.003, 0.0008, 0.0006), (dx - 0.0158, 0.0, z + 0.0160)), M_PAINT, bevel=0)
    for k, a in enumerate((-60, -30, 0, 30, 60)):
        r = math.radians(180 + a)
        finish(hs.box(f"elev_mark{k}", (0.0006, 0.0006, 0.003 if a else 0.005),
                      (dx + math.cos(r) * 0.01435, math.sin(r) * 0.01435, z + 0.0158 + 0.0148), (0, 0, r)),
               M_PAINT, bevel=0)
    drum("wind_drum", (dx, 0.0162 + 0.0065, z), "y", 0.0102, 0.013)
    finish(hs.cyl_y("wind_cap", 0.0078, 0.003, (dx, 0.0162 + 0.0145, z), verts=40), M_ENAMEL, bevel=0.0008)
    finish(hs.box("wind_index", (0.0008, 0.004, 0.0012), (dx, 0.0175, z + 0.0108)), M_PAINT, bevel=0)
    finish(hs.cyl_y("lamp_housing", 0.0062, 0.010, (dx - 0.036, 0.0165, z - 0.004), verts=32), M_ENAMEL, bevel=0.0008)
    finish(hs.cyl_y("lamp_cap", 0.0068, 0.003, (dx - 0.036, 0.0225, z - 0.004), verts=32), M_ENAMEL, bevel=0.0008)
    finish(hs.box("lamp_switch", (0.0025, 0.004, 0.006), (dx - 0.036, 0.0170, z + 0.0035), (0.0, 0.3, 0.0)), M_STEEL,
           bevel=0.0005)
    finish(hs.cyl_y("lamp_window", 0.0022, 0.0010, (dx - 0.036, 0.0242, z - 0.004), verts=16), M_RED, bevel=0)
    text("optic_mark", "PSO-1X   1P-G", 0.0040, (dx + 0.074, 0.01325, z - 0.0020), (PI / 2, 0, PI), M_MARK)
    text("optic_serial", "No 7412", 0.0032, (dx - 0.050, 0.01325, z - 0.0030), (PI / 2, 0, PI), M_MARK)
    part("body")


# ---------------------------------------------------------------- build
def build(detail, name, optic=True):
    hs.set_detail(detail)
    PART_OF.clear()
    part("body")
    build_stock()
    build_receiver()
    build_dust_cover()
    build_rear_sight()
    build_front()
    build_lower()
    build_magazine()
    build_carrier()
    if optic:
        build_optic()
    bpy.ops.object.select_all(action="DESELECT")
    for ob in hs.PARTS:
        ob.select_set(True)
    bpy.context.view_layer.objects.active = hs.PARTS[0]
    bpy.ops.object.convert(target="MESH")
    for ob in list(hs.PARTS):
        pid = PART_IDS[PART_OF.get(ob.name, "body")]
        attr = ob.data.attributes.new("part_id", "INT", "FACE")
        attr.data.foreach_set("value", [pid] * len(ob.data.polygons))
    if args.tri_report:
        for ob in sorted(hs.PARTS, key=bakeutil.tri_count, reverse=True)[:30]:
            print(f"  {bakeutil.tri_count(ob):6d}  {ob.name}")
    joined = hs.join_parts(name)
    if detail is not hs.HIGH:
        bpy.ops.object.select_all(action="DESELECT")
        joined.select_set(True)
        bpy.context.view_layer.objects.active = joined
        bpy.ops.mesh.customdata_custom_splitnormals_clear()
        joined.data.shade_smooth()
        joined.data.set_sharp_from_angle(angle=math.radians(35))
        wn = joined.modifiers.new("wnormal", "WEIGHTED_NORMAL")
        wn.mode = "FACE_AREA"
        wn.weight = 100
        wn.keep_sharp = True
        bpy.ops.object.convert(target="MESH")
    print(f"saiga12k {detail['name']}: {bakeutil.tri_count(joined)} tris")
    return joined


EXPLODE = {"body": 0.0, "slide": 0.35, "magazine": -0.35, "stock": -0.7, "optic": 0.7}


def explode(ob, sign):
    """Moves the parts apart along Y for the bake (they sit within a millimetre of the body)."""
    me = ob.data
    pid = np.empty(len(me.polygons), np.int32)
    me.attributes["part_id"].data.foreach_get("value", pid)
    loop_start = np.empty(len(me.polygons), np.int32)
    me.polygons.foreach_get("loop_start", loop_start)
    loop_total = np.empty(len(me.polygons), np.int32)
    me.polygons.foreach_get("loop_total", loop_total)
    loop_vert = np.empty(len(me.loops), np.int32)
    me.loops.foreach_get("vertex_index", loop_vert)
    vpart = np.zeros(len(me.vertices), np.int32)
    vpart[loop_vert] = np.repeat(pid, loop_total)
    co = np.empty(len(me.vertices) * 3, np.float32)
    me.vertices.foreach_get("co", co)
    co = co.reshape(-1, 3)
    for pname, i in PART_IDS.items():
        co[vpart == i, 1] += sign * EXPLODE[pname]
    me.vertices.foreach_set("co", co.ravel())
    me.update()


def split_parts(low):
    """Separates LOW into one object per part id (shared material)."""
    objs = {}
    for pname, pid in PART_IDS.items():
        ob = low.copy()
        ob.data = low.data.copy()
        ob.name = pname
        ob.data.name = pname
        scene.collection.objects.link(ob)
        bm = bmesh.new()
        bm.from_mesh(ob.data)
        layer = bm.faces.layers.int.get("part_id")
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if f[layer] != pid], context="FACES")
        bm.to_mesh(ob.data)
        bm.free()
        ob.data.attributes.remove(ob.data.attributes["part_id"])
        objs[pname] = ob
        print(f"saiga12k: part {pname}: {bakeutil.tri_count(ob)} tris")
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
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    nt.links.new(tc.outputs["Generated"], sep.inputs["Vector"])
    nt.links.new(sep.outputs["Z"], ramp.inputs["Fac"])
    ramp.color_ramp.elements[0].position = 0.45
    ramp.color_ramp.elements[0].color = (0.006, 0.006, 0.007, 1)
    ramp.color_ramp.elements[1].position = 0.62
    ramp.color_ramp.elements[1].color = (0.13, 0.135, 0.145, 1)
    nt.links.new(ramp.outputs["Color"], bg.inputs["Color"])
    scene.world = world
    floor = hs.link(bpy.data.objects.new("floor", bpy.data.meshes.new("floor")))
    bm = bmesh.new()
    bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=4.0)
    bm.to_mesh(floor.data)
    bm.free()
    floor.location = (0, 0, -0.26)
    floor.data.materials.append(mat("floor", (0.008, 0.0085, 0.009), 0.55, 0.0))

    def area(name, loc, energy, size, color=(1, 1, 1), aim=(0.1, 0, -0.03), sy=None):
        ld = bpy.data.lights.new(name, "AREA")
        ld.energy, ld.color = energy, color
        ld.shape = "RECTANGLE"
        ld.size = size
        ld.size_y = sy or size
        ob = hs.link(bpy.data.objects.new(name, ld))
        ob.location = loc
        ob.rotation_euler = (V(aim) - V(loc)).to_track_quat("-Z", "Y").to_euler()

    area("key", (-0.3, -1.3, 1.2), 70, 1.8, sy=0.6)
    area("key_l", (0.0, 1.4, 1.0), 55, 1.8, sy=0.6)
    area("strip_top", (0.1, 0.0, 1.2), 40, 2.4, sy=0.2)
    area("fill", (0.6, 1.3, 0.3), 30, 1.4, (0.75, 0.85, 1.0))
    area("rim", (1.6, -0.4, 0.5), 50, 0.8, (1.0, 0.82, 0.62))
    area("kick", (-1.4, 0.3, 0.2), 28, 1.0, (0.9, 0.95, 1.0))
    cam = hs.link(bpy.data.objects.new("cam", bpy.data.cameras.new("cam")))
    scene.camera = cam
    return cam


def shoot(cam, path, loc, target, lens=50, fov_deg=None, fstop=0.0):
    d = cam.data
    d.type = "PERSP"
    if fov_deg:
        d.sensor_fit = "VERTICAL"
        d.angle = math.radians(fov_deg)
    else:
        d.sensor_fit = "AUTO"
        d.lens = lens
    d.dof.use_dof = fstop > 0
    if fstop:
        d.dof.aperture_fstop = fstop
        d.dof.focus_distance = (V(target) - V(loc)).length
    d.clip_start = 0.01
    cam.location = loc
    cam.rotation_euler = (V(target) - V(loc)).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    print(f"saiga12k: rendered {path}")


def render_previews(stem):
    cam = setup_render(args.samples, args.res)
    shots = {
        "side": ((0.10, -2.4, -0.02), (0.10, 0, -0.05), 60, 0.0),
        "left": ((0.10, 2.4, -0.02), (0.10, 0, -0.05), 60, 0.0),
        "beauty": ((0.70, -0.95, 0.40), (0.10, 0, -0.04), 45, 8.0),
        "receiver": ((0.16, -0.40, 0.16), (0.10, 0.0, -0.005), 50, 4.0),
        "stock": ((-0.32, -0.55, 0.12), (-0.32, 0.0, -0.06), 45, 4.0),
        "front": ((0.62, -0.42, 0.10), (0.42, 0.0, 0.0), 50, 4.0),
        "optic": ((-0.05, 0.32, 0.18), (0.0, 0.0, 0.05), 50, 4.0),
        # Roughly the player's hip view: eye behind and left of the receiver, gun to the lower right.
        "fp": ((-0.34, 0.11, 0.13), (0.6, -0.03, -0.04), 0, 0.0),
    }
    only = [s for s in args.only.split(",") if s]
    for key, (loc, target, lens, fstop) in shots.items():
        if only and key not in only:
            continue
        if key == "fp":
            shoot(cam, f"{stem}_{key}.png", loc, target, fov_deg=60)
        else:
            shoot(cam, f"{stem}_{key}.png", loc, target, lens=lens, fstop=fstop)


def render_overlay(path):
    """Orthographic right view at the photo's scale, then (with --photo) the model's silhouette drawn
    over the levelled photo: green = model edge, red where the photo has gun and the model doesn't,
    blue where the model has gun and the photo doesn't."""
    W, H = TRACE["size"]
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 8
    scene.render.film_transparent = True
    scene.render.resolution_x, scene.render.resolution_y = W, H
    scene.view_settings.view_transform = "Standard"
    world = bpy.data.worlds.new("flat")
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.6, 0.6, 0.6, 1)
    scene.world = world
    sun = bpy.data.lights.new("sun", "SUN")
    sun.energy = 3.0
    so = hs.link(bpy.data.objects.new("sun", sun))
    so.rotation_euler = (math.radians(60), 0, 0)
    cam = hs.link(bpy.data.objects.new("cam", bpy.data.cameras.new("cam")))
    scene.camera = cam
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = W / PX_MM / 1000.0
    cx, cz = P(W / 2, H / 2)
    cam.location = (cx, -1.0, cz)
    cam.rotation_euler = (V((cx, 0, cz)) - V((cx, -1.0, cz))).to_track_quat("-Z", "Z").to_euler()
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    print(f"saiga12k: overlay render {path}")
    if args.photo:
        def load(fp):
            im = bpy.data.images.load(fp)
            w, h = im.size
            px = np.empty(w * h * 4, np.float32)
            im.pixels.foreach_get(px)
            return px.reshape(h, w, 4)[::-1]          # top row first, like the photo
        model = load(path)[:, :, 3] > 0.5
        ph = load(args.photo)[:, :, :3] * 255.0
        photo = (ph[..., 0] - np.maximum(ph[..., 1], ph[..., 2])) < 45
        out = ph * 0.55
        out[photo & ~model] = out[photo & ~model] * 0.4 + np.array((255, 40, 40)) * 0.6
        out[model & ~photo] = out[model & ~photo] * 0.4 + np.array((40, 90, 255)) * 0.6
        edge = model ^ np.roll(model, 1, 0) | model ^ np.roll(model, 1, 1)
        out[edge] = (60, 255, 90)
        img = bpy.data.images.new("overlay", W, H, alpha=True)
        rgba = np.concatenate([out / 255.0, np.ones((H, W, 1))], 2)[::-1].astype(np.float32)
        img.pixels.foreach_set(rgba.ravel())
        img.filepath_raw = path
        img.file_format = "PNG"
        img.save()
        print(f"saiga12k: overlay {path}: model {model.sum()} px, photo {photo.sum()} px, "
              f"photo-only {(photo & ~model).sum()}, model-only {(model & ~photo).sum()}")


# ---------------------------------------------------------------- run
if args.fast:
    args.samples = min(args.samples, 24)
if args.out:
    high = build(hs.HIGH, "saiga_high")
    low = build(hs.LOW, "saiga_low")
    bakeutil.unwrap(low, boost={M_REC.name: 1.3, M_STEEL.name: 1.2, M_BARREL.name: 1.0, M_ENAMEL.name: 1.1,
                                M_BRASS.name: 1.3, M_MARK.name: 1.6, M_PAINT.name: 1.4, M_POLY.name: 0.95,
                                M_RUBBER.name: 0.8, M_BORE.name: 0.4, M_STEEL_BRIGHT.name: 1.2},
                    angle_deg=35.0)
    tex_dir = os.path.join(os.path.dirname(os.path.abspath(args.out)), "textures")
    explode(high, 1)
    explode(low, 1)
    tex = bakeutil.bake_textures(high, low, MATERIALS, args.tex, tex_dir, "saiga12k", cage=0.0015, ray=0.005,
                                 ao_distance=0.025, grime=0.35, log=print)
    bpy.data.objects.remove(high)
    explode(low, -1)
    em = tex["emission"]
    em.scale(args.emission_size, args.emission_size)
    em.save()
    bakeutil.apply_baked_material(low, tex, "saiga12k", emission_strength=4.0)
    objs = split_parts(low)
    for ob in build_tinted_parts():
        ob.parent = objs["magazine"]
        objs[ob.name] = ob
    export(list(objs.values()), args.out)
    print(f"saiga12k: exported {args.out}")
    if args.preview:
        for ob in list(bpy.data.objects):
            bpy.data.objects.remove(ob)
        g = bpy.data.node_groups.get("glTF Material Output")
        if g:
            bpy.data.node_groups.remove(g)
        bpy.ops.import_scene.gltf(filepath=args.out)
        render_previews(args.preview.rsplit(".", 1)[0])
elif args.overlay:
    build(hs.HIGH, "saiga_high", optic=False)
    render_overlay(args.overlay)
elif args.tri_report:
    build(hs.LOW, "saiga_low")
elif args.preview:
    build(hs.HIGH, "saiga_high", optic=not args.no_optic)
    build_tinted_parts()
    render_previews(args.preview.rsplit(".", 1)[0])
