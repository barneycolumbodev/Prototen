"""The bolter: the Primaris bolt rifle (Mk II "Cawl pattern"), as real hardware for the operative.

Owner (2026-12-05): "a realistic adaptation of a Belisarius Cawl pattern bolter, the standard one that
Primaris Marines currently use in the lore ... as stunningly, accurately as possible, recreate both the
full appearance and functionality ... do the method where you do the tracing like you did with the
SPAS 12 and the AUG." A novelty weapon for the prototype; its name and look are Games Workshop's and
change before any release (CREDITS.md, CLAUDE.md §13).

Status of the outline: DRAFT. Every side outline below is drawn in millimetres from Games Workshop's
own published pictures of the Intercessor's bolt rifle (the painted miniature and the Primaris art on
Warhammer Community, read as close to side-on as they come; none is a clean profile). The trace that
replaces it, as the AUG's and the SPAS-12's were made, waits on a clean side-profile picture: trace.py
reads one into outline.json (millimetres, the same part names), and this script uses outline.json
over the draft wherever it has a part. The reference pictures stay out of the repository (Games
Workshop's art); outline.json holds only the traced coordinates.

What it is (left to right on the right side): the butt pad and the angular stock with its recessed
panels; the receiver's raised rear block with the round end cap; the tube scope on two clamp rings,
its windage and elevation turrets; the long flat receiver and barrel housing, panel seams, the
ejection port with the bolt face in it, the cocking handle in its slot; the ribbed top rail ahead of
the scope; the winged-skull emblem on the housing's lower panel; the heavy pistol grip raked back,
the big square trigger guard and trigger; the curved ("sickle") magazine ahead of the guard in its
flared well; the lower handguard block with its grooves (the support hand); the stepped front with
the sight lip, the barrel on the bore line with its muzzle ring and vents, the small tube over it.

Real hardware where the art leaves room: a 19 mm (.75) bore, steel barrel and furniture, a composite
housing in dark gunmetal with worn edges, a rubber butt pad, stencilled markings, hex screws.

Moving parts (separate nodes, see src/player/viewmodel_rig.gd):
  slide           the bolt in the ejection port (runs back on each shot)
  charging_handle the cocking handle (back on the empty reload)
  magazine        the sickle magazine (drops on reload)
  stock           hidden while aiming through the scope

Axes: +X = muzzle, +Z = up, -Y = the gun's RIGHT side. Origin = the bore axis above the front of the
grip. Units: metres (the outline in millimetres).

Run:
  tools/blender.sh raw_assets/weapons/bolter/build.py --out assets/weapons/bolter/bolter.gltf --tex 4096 \
      --round-out assets/weapons/bolter/bolt_round.gltf --preview docs/previews/bolter.png
  Fast look at the procedural HIGH model (no bake): --preview /tmp/bolter.png [--only side,fp] [--fast]
  Outline over a reference picture (once traced): --overlay /tmp/bolter_overlay.png --photo <levelled png>
  Grip and support-hand frames for the arms: --print-data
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
from field2d import poly_sdf, rinter, ss  # noqa: E402

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
ap = argparse.ArgumentParser()
ap.add_argument("--out", default="", help=".gltf path; enables bake + export")
ap.add_argument("--round-out", default="", help=".gltf path for the bolt round (flight and the magazine's top round)")
ap.add_argument("--tex", type=int, default=4096)
ap.add_argument("--emission-size", type=int, default=256)
ap.add_argument("--preview", default="", help="preview stem; renders <stem>_<shot>.png")
ap.add_argument("--samples", type=int, default=96)
ap.add_argument("--res", default="1600x900")
ap.add_argument("--only", default="", help="comma list of preview shots to render")
ap.add_argument("--fast", action="store_true", help="coarse sculpts and few samples (look only)")
ap.add_argument("--overlay", default="", help="render the right view at the outline's scale to this png")
ap.add_argument("--photo", default="", help="levelled reference (from trace.py) to composite the overlay on")
ap.add_argument("--print-data", action="store_true", help="print the numbers the game and the arms need")
ap.add_argument("--tri-report", action="store_true")
args = ap.parse_args(argv)

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
V = Vector
mat = hs.material
PI = math.pi
F32 = np.float32

# ---------------------------------------------------------------- materials
# The housing: a dark gunmetal composite (ceramite-like), satin, its edges worn to the bare grey.
M_HOUSING = mat("housing", (0.024, 0.025, 0.028), 0.5, 0.25, wear=(0.36, 0.37, 0.39), wear_rough=0.26,
                bump_scale=900, bump_strength=0.05)
M_STEEL = mat("dark_steel", (0.055, 0.057, 0.061), 0.34, 0.95, wear=(0.52, 0.52, 0.54), wear_rough=0.2,
              brushed=0.03, bump_scale=1300, bump_strength=0.02)
M_BRIGHT = mat("bright_steel", (0.36, 0.365, 0.37), 0.3, 1.0, wear=(0.62, 0.62, 0.64), wear_rough=0.16, brushed=0.05)
M_BARREL = mat("barrel_steel", (0.30, 0.305, 0.31), 0.32, 1.0, wear=(0.62, 0.62, 0.64), wear_rough=0.18,
               brushed=0.05)
M_GRIP = mat("grip_polymer", (0.026, 0.027, 0.029), 0.66, 0.0, wear=(0.08, 0.085, 0.09), wear_rough=0.5,
             bump_scale=1900, bump_strength=0.16)
M_RUBBER = mat("rubber", (0.018, 0.018, 0.019), 0.86, 0.0, bump_scale=700, bump_strength=0.3)
M_GILT = mat("gilt", (0.80, 0.56, 0.20), 0.27, 1.0, wear=(0.95, 0.78, 0.45), wear_rough=0.14)
M_BORE = mat("bore_dark", (0.006, 0.006, 0.007), 0.6, 0.6)
M_LENS = mat("lens_coated", (0.006, 0.008, 0.012), 0.04, 0.0, emission=((0.18, 0.32, 0.55), 0.25))
M_STENCIL = mat("stencil", (0.70, 0.67, 0.56), 0.6, 0.0)
M_BRASS = mat("case_brass", (0.72, 0.52, 0.24), 0.26, 1.0, wear=(0.9, 0.75, 0.45), wear_rough=0.15)
M_TIP = mat("bolt_tip", (0.62, 0.66, 0.70), 0.12, 1.0)
MATERIALS = [M_HOUSING, M_STEEL, M_BRIGHT, M_BARREL, M_GRIP, M_RUBBER, M_GILT, M_BORE, M_LENS, M_STENCIL,
             M_BRASS, M_TIP]


# ---------------------------------------------------------------- the outline (millimetres)
def mm(v):
    return v / 1000.0


def P(x, z):
    return (mm(x), mm(z))


# Draft: drawn from the official pictures (see the docstring). trace.py writes outline.json with the
# same keys from a clean profile; any key it has wins.
DRAFT = {
    # The receiver and barrel housing, one slab: the raised rear block, the long flat top, the sight
    # lip and the stepped front, the chin, the underside past the magazine well and the grip.
    "receiver": [(-268, -48), (-268, 58), (-262, 66), (-256, 92), (-244, 100), (-160, 100), (-152, 94), (-145, 80),
                 (440, 80), (448, 81), (458, 96), (474, 99), (480, 93), (480, 32), (464, 32), (464, -18),
                 (452, -40), (306, -40), (299, -48), (14, -48), (8, -53), (-98, -53), (-112, -48), (-262, -48)],
    # The stock: angular, the top carried straight back from the rear block, the toe falling away.
    "stock": [(-267, 56), (-300, 55), (-446, 50), (-456, 52), (-460, 48), (-460, -112), (-452, -122), (-420, -120),
              (-300, -66), (-267, -50)],
    "stock_panel": [(-436, 36), (-312, 42), (-308, -24), (-416, -90), (-436, -88)],
    "butt_pad": [(-474, 52), (-460, 52), (-460, -122), (-474, -122), (-477, -104), (-477, 34)],
    # The lower handguard block under the housing: the support hand's grip.
    "handguard": [(152, -44), (296, -44), (290, -72), (280, -78), (166, -78), (156, -70)],
    # The flared magazine well.
    "well": [(10, -46), (142, -46), (136, -86), (128, -89), (24, -89), (16, -86)],
    # The pistol grip, heavy, raked back, a flared base.
    "grip": [(-80, -50), (-22, -50), (-25, -66), (-31, -98), (-27, -110), (-33, -118), (-35, -132), (-31, -144),
             (-37, -152), (-41, -166), (-39, -180), (-48, -188), (-100, -190), (-104, -180), (-92, -132),
             (-86, -86), (-82, -64)],
    # The trigger guard, a big square loop for a gloved finger.
    "guard": [(-30, -52), (20, -52), (20, -66), (14, -114), (6, -124), (-32, -124), (-38, -112)],
    "guard_hole": [(-22, -62), (12, -62), (8, -110), (2, -116), (-27, -116)],
    "trigger": [(-7, -54), (1, -54), (3, -68), (1, -86), (-4, -102), (-11, -102), (-8, -88), (-4, -70)],
    # The sickle magazine: a curve down and forward from the well (its centre line, top to bottom).
    "magazine_curve": [(76, -56), (80, -150), (142, -236)],
    # The scope: a lathe profile (x, radius) on its axis. Short and stout.
    "scope": [(-150, 0), (-150, 22), (-146, 25), (-122, 25.5), (-114, 19), (-106, 17), (40, 17), (50, 19), (64, 26.5),
              (94, 26.5), (99, 24), (99, 0)],
    # The barrel out of the front and the small tube over it: lathe profiles (x, radius).
    "barrel": [(430, 0), (430, 20), (464, 20), (464, 22.5), (500, 22.5), (503, 26.5), (528, 26.5), (532, 24),
               (532, 0)],
    "top_tube": [(474, 0), (474, 12.5), (498, 12.5), (501, 11), (501, 0)],
}
SCOPE_Z = 124.0          # scope axis over the bore, mm
TOP_TUBE_Z = 54.0
BORE_R = 9.6             # .75 calibre: 19.05 mm
HW = 29.0                # receiver half width, mm
TRACED = {}
_outline = os.path.join(HERE, "outline.json")
if os.path.exists(_outline):
    with open(_outline) as f:
        TRACED = json.load(f).get("parts", {})


def O(name):
    """Outline `name` in metres (the trace's if it has one, else the draft)."""
    return [P(*p) for p in TRACED.get(name, DRAFT[name])]


def OL(name):
    """Lathe profile `name` in metres (x, r)."""
    return [(mm(x), mm(r)) for x, r in TRACED.get(name, DRAFT[name])]


MUZZLE_X = mm(max(x for x, _ in DRAFT["barrel"]))
PART_IDS = {"body": 0, "slide": 1, "magazine": 2, "charging_handle": 3, "stock": 4}
CURRENT = ["body"]
PART_OF = {}


def part(name):
    CURRENT[0] = name


def hi():
    return hs.D["text"]


def finish(ob, m, **kw):
    PART_OF[ob.name] = CURRENT[0]
    return hs.finish(ob, m, **kw)


def text(name, body, size, loc, rot, m=M_STENCIL, extrude=0.00008):
    ob = hs.text(name, body, size, loc, rot, m, extrude=extrude)
    if ob:
        PART_OF[ob.name] = CURRENT[0]
    return ob


def chaikin(pts, n=1):
    p = np.asarray(pts, float)
    for _ in range(n):
        q = np.roll(p, -1, 0)
        p = np.stack([0.75 * p + 0.25 * q, 0.25 * p + 0.75 * q], 1).reshape(-1, 2)
    return [tuple(v) for v in p]


def profile(name, pts, width, y=0.0, smooth=0):
    xz = chaikin(pts, smooth) if smooth else pts
    return hs.side_profile(name, xz, width, y=y)


def bolt_head(name, x, z, side, r=4.2, m=None):
    """A hex screw head standing proud of the side (-1 = right side, +1 = left)."""
    ob = hs.cyl_y(name, mm(r), 0.0022, (mm(x), side * (mm(HW) + 0.0009), mm(z)), verts=6)
    finish(ob, m or M_STEEL, bevel=0.0003)
    if hi():
        sock = hs.cyl_y(name + "_sock", mm(r * 0.45), 0.004, (mm(x), side * (mm(HW) + 0.0021), mm(z)), verts=6)
        hs.cut(ob, sock)


# ---------------------------------------------------------------- SDF helpers
class FnPrim(sdf.Prim):
    def __init__(self, lo, hi_, f):
        self.lo, self.hi, self.f = np.asarray(lo, float), np.asarray(hi_, float), f

    def aabb(self):
        return self.lo, self.hi

    def __call__(self, x, y, z):
        return self.f(x, y, z)


def carve(f, band, depth):
    return np.maximum(f, np.minimum(-band, f + F32(depth)))


def seg_sdf(x, z, a, b, r):
    ax, az = a
    bx, bz = b
    ex, ez = F32(bx - ax), F32(bz - az)
    wx, wz = x - F32(ax), z - F32(az)
    h = np.clip((wx * ex + wz * ez) / F32(ex * ex + ez * ez + 1e-12), 0.0, 1.0)
    return np.sqrt((wx - ex * h) ** 2 + (wz - ez * h) ** 2) - F32(r)


def sculpt(name, lo, hi_, model, h, m):
    lo = tuple(v + h * k for v, k in zip(lo, (0.371, 0.413, 0.297)))
    grid = sdf.Grid(lo, hi_, h)
    print(f"bolter: sculpting {name} on {grid.shape} ({grid.size / 1e6:.1f} M cells)")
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
    return decimated(sculpt(name + "_low", lo, hi_, model, 0.0016, m), low_tris)


# ---------------------------------------------------------------- receiver and housing
def build_receiver():
    part("body")
    rec = profile("receiver", O("receiver"), 2 * mm(HW))
    # Panel seams down both sides: the rear block's front, the housing's rear, the scope base.
    for i, x in enumerate((-152, 142, 330)):
        hs.cut(rec, hs.box(f"seam{i}", (0.0013, 2 * mm(HW) + 0.004, 0.2), (mm(x), 0, 0.02)))
    # The housing's lower panel (where the emblem sits), recessed on both sides.
    for side in (1, -1):
        hs.cut(rec, hs.box(f"panel_low{side}", (mm(290), 0.004, mm(42)), (mm(296), side * mm(HW), mm(-12))))
        hs.cut(rec, hs.box(f"panel_rear{side}", (mm(96), 0.004, mm(62)), (mm(-206), side * mm(HW), mm(8))))
    # Ejection port on the right with the bolt behind it; the cocking handle's slot behind the port.
    hs.cut(rec, hs.box("eject_port", (mm(104), 0.024, mm(38)), (mm(10), -mm(HW), mm(36))))
    hs.cut(rec, hs.box("ch_slot", (mm(96), 0.010, mm(11)), (mm(-106), -mm(HW), mm(46))))
    finish(rec, M_HOUSING, bevel=0.0022, segments=3, angle=40)
    finish(hs.box("port_inside", (mm(104), 0.006, mm(38)), (mm(10), -mm(HW) + 0.014, mm(36))), M_BORE, bevel=0)
    finish(hs.box("ch_slot_inside", (mm(96), 0.004, mm(11)), (mm(-106), -mm(HW) + 0.004, mm(46))), M_BORE, bevel=0)
    # The rear block's round end cap, both sides, with its hex socket.
    for side in (1, -1):
        cap = hs.cyl_y(f"end_cap{side}", mm(16), 0.006, (mm(-206), side * (mm(HW) + 0.0015), mm(68)), verts=40)
        finish(cap, M_BRIGHT, bevel=0.0012, segments=3)
        if hi():
            ring = hs.cyl_y(f"end_cap_ring{side}", mm(11), 0.003, (mm(-206), side * (mm(HW) + 0.0044), mm(68)), verts=40)
            finish(ring, M_STEEL, bevel=0.0005)
            hs.cut(cap, hs.cyl_y(f"end_cap_hex{side}", mm(5), 0.02, (mm(-206), side * mm(HW), mm(68)), verts=6))
    # Screws on the panels.
    for side in (1, -1):
        for i, (x, z) in enumerate(((-248, -30), (-166, -30), (-248, 46), (132, 54), (132, -30), (452, 54),
                                    (448, -14), (306, 54))):
            bolt_head(f"screw{side}_{i}", x, z, side)
    # Fire selector (left side, over the grip): a disc and a lever pointing at SAFE / SEMI / AUTO.
    y = mm(HW) + 0.0016
    finish(hs.cyl_y("selector_disc", mm(10), 0.003, (mm(-70), y, mm(-24)), verts=32), M_STEEL, bevel=0.0006)
    sel = profile("selector_lever", [P(-74, -22), P(-66, -22), P(-46, -10), P(-50, -4)], 0.003, y=y + 0.002)
    finish(sel, M_STEEL, bevel=0.0005)
    if hi():
        for t, (dx, dz) in (("S", (-92, -12)), ("1", (-58, 0)), ("A", (-40, -14))):
            text(f"sel_{t}", t, 0.0045, (mm(dx), mm(HW) + 0.00006, mm(dz)), (PI / 2, 0, PI))
        text("mark_cal", "CAL .75   MASS-REACTIVE", 0.0038, (mm(-116), mm(HW) + 0.00006, mm(-42)), (PI / 2, 0, PI))
        text("mark_serial", "Mk.II  0475-117-A", 0.0034, (mm(-180), -mm(HW) - 0.00006, mm(-38)), (PI / 2, 0, 0))
        text("mark_load", "LOAD", 0.0042, (mm(36), -mm(HW) - 0.00006, mm(-38)), (PI / 2, 0, 0))
    # The sling loops: under the stock's toe end and the front of the housing.
    for i, (x, z) in enumerate(((-150, -50), (430, -42))):
        loop = hs.tube_path(f"sling_loop{i}", [V((mm(x - 12), 0, mm(z))), V((mm(x - 8), 0, mm(z - 9))),
                                                V((mm(x + 8), 0, mm(z - 9))), V((mm(x + 12), 0, mm(z)))],
                            0.0024, resolution=8)
        finish(loop, M_STEEL, bevel=0)


def build_top():
    """The scope base and rail over the rear, the ribbed rail along the front."""
    part("body")
    base = hs.box("scope_base", (mm(200), mm(44), mm(6)), (mm(-40), 0, mm(83)))
    finish(base, M_STEEL, bevel=0.0012)
    n = 8 if hi() else 0
    for i in range(n):
        hs.cut(base, hs.box(f"base_slot{i}", (mm(5), mm(48), mm(3)), (mm(-124 + i * 24), 0, mm(86))))
    # The front rail: a strip and its teeth (cooling ribs).
    finish(hs.box("front_rail", (mm(290), mm(40), mm(5)), (mm(290), 0, mm(82.5))), M_STEEL, bevel=0.0009)
    for i in range(13):
        x = 156 + i * 21.5
        tooth = hs.box(f"rail_tooth{i}", (mm(12), mm(36), mm(9)), (mm(x), 0, mm(89)))
        finish(tooth, M_STEEL, bevel=0.0012, segments=2)


def build_scope():
    part("body")
    z = mm(SCOPE_Z)
    tube = hs.lathe_x("scope_tube", OL("scope"), verts=48)
    tube.location = (0, 0, z)
    bpy.ops.object.select_all(action="DESELECT")
    tube.select_set(True)
    bpy.context.view_layer.objects.active = tube
    bpy.ops.object.transform_apply(location=True)
    finish(tube, M_BRIGHT, bevel=0.0006, angle=30)
    # Lenses, sunk a little into each end.
    for name, x, r in (("lens_eye", -0.1493, mm(19.5)), ("lens_obj", 0.0984, mm(23))):
        finish(hs.cyl_x(name, r, x - 0.0004, x + 0.0004, z=z, verts=40), M_LENS, bevel=0)
    # The two clamp rings and their bases on the receiver.
    for i, x in enumerate((-86, 18)):
        ring = hs.cyl_x(f"scope_ring{i}", mm(21.5), mm(x - 9), mm(x + 9), z=z, verts=40)
        finish(ring, M_STEEL, bevel=0.0010)
        finish(hs.box(f"scope_mount{i}", (mm(22), mm(30), mm(24)), (mm(x), 0, mm(98))), M_STEEL, bevel=0.0016)
        for side in (1, -1):
            finish(hs.cyl_y(f"ring_screw{i}{side}", mm(3.4), 0.004, (mm(x), side * mm(22), mm(SCOPE_Z - 10)), verts=6),
                   M_BRIGHT, bevel=0.0002)
    # Turrets: elevation on top, windage on the left; knurled caps.
    finish(hs.cyl_z("turret_saddle", mm(20), mm(14), (mm(-34), 0, z + mm(10)), verts=40), M_STEEL, bevel=0.0012)
    cap = hs.cyl_z("turret_elev", mm(14), mm(13), (mm(-34), 0, z + mm(22)), verts=40)
    finish(cap, M_BRIGHT, bevel=0.0010)
    side_cap = hs.cyl_y("turret_wind", mm(16), mm(24), (mm(-34), mm(24), z), verts=40)
    finish(side_cap, M_BRIGHT, bevel=0.0012)
    if hi():
        # Grip rings round the caps.
        for i, zz in enumerate((18.5, 22.0, 25.5)):
            hs.cut(cap, hs.cyl_z(f"cap_groove{i}", mm(15), mm(1.0), (mm(-34), 0, z + mm(zz)), verts=40))
        text("turret_mark", "UP", 0.0032, (mm(-40), -mm(3), z + mm(28.6)), (0, 0, 0))


def build_front():
    part("body")
    bar = hs.lathe_x("barrel", OL("barrel"), verts=56)
    # The bore, and the vents through the muzzle ring.
    hs.cut(bar, hs.cyl_x("bore", mm(BORE_R), mm(480), mm(540), verts=40))
    if hi():
        for i, x in enumerate((510, 520)):
            hs.cut(bar, hs.cyl_y(f"vent{i}", mm(4.6), 0.06, (mm(x), 0, 0), verts=24))
    finish(bar, M_BARREL, bevel=0.0007, angle=30)
    finish(hs.cyl_x("bore_back", mm(BORE_R), mm(480), mm(481), verts=32), M_BORE, bevel=0)
    # Rifling lands seen down the bore.
    if hi():
        for i in range(8):
            a = 2 * PI * i / 8
            land = hs.box(f"land{i}", (mm(50), mm(1.4), mm(1.2)), (mm(507), mm(8.9) * math.cos(a), mm(8.9) * math.sin(a)))
            land.rotation_euler = (a, 0, 0)
            finish(land, M_BARREL, bevel=0)
    tube = hs.lathe_x("top_tube", OL("top_tube"), verts=40)
    tube.location = (0, 0, mm(TOP_TUBE_Z))
    bpy.ops.object.select_all(action="DESELECT")
    tube.select_set(True)
    bpy.context.view_layer.objects.active = tube
    bpy.ops.object.transform_apply(location=True)
    hs.cut(tube, hs.cyl_x("top_tube_bore", mm(6), mm(488), mm(505), z=mm(TOP_TUBE_Z), verts=24))
    finish(tube, M_BRIGHT, bevel=0.0005)
    finish(hs.cyl_x("top_tube_back", mm(6), mm(488), mm(489), z=mm(TOP_TUBE_Z), verts=20), M_BORE, bevel=0)
    # The handguard block with its grooves, and the support hand's palm swell under it.
    hg = profile("handguard", O("handguard"), 2 * mm(HW) - 0.004)
    for side in (1, -1):
        for i, zz in enumerate((-54, -62, -70)):
            hs.cut(hg, hs.box(f"hg_groove{side}{i}", (mm(118), 0.004, mm(3.2)), (mm(225), side * (mm(HW) - 0.002), mm(zz))))
    finish(hg, M_STEEL, bevel=0.0018, segments=3)
    # The upper housing's armour plate on each side, three heat vents through it at the front.
    for side in (1, -1):
        plate = profile(f"housing_plate{side}", [P(150, 22), P(444, 22), P(444, 70), P(150, 70)], 0.003,
                        y=side * (mm(HW) + 0.0012))
        for i in range(3):
            hs.cut(plate, hs.box(f"vent{side}{i}", (mm(6), 0.01, mm(32)), (mm(396 + i * 16), side * mm(HW), mm(46))))
        finish(plate, M_HOUSING, bevel=0.0012, segments=2)
        for i in range(3):
            finish(hs.box(f"vent_dark{side}{i}", (mm(6), 0.002, mm(32)), (mm(396 + i * 16), side * (mm(HW) - 0.0004),
                                                                            mm(46))), M_BORE, bevel=0)
    # The winged skull on the housing's lower panel, both sides, in gilt.
    for side in (1, -1):
        build_emblem(side)


def build_emblem(side):
    """Two swept wings of six feathers each and a skull between them, standing out of the panel."""
    cx, cz = 296.0, -12.0
    y = side * (mm(HW) - 0.0020 + 0.0005)
    depth = 0.0030
    for wing in (-1, 1):
        # The leading edge out to the tip, then the feather tips back along the trailing edge, each
        # lower than the last, with the notches between them.
        pts = [(0, 4), (10, 10), (26, 14), (44, 15), (62, 13), (78, 9), (74, 0), (68, 5), (62, -4), (56, 1), (50, -8),
               (44, -2), (38, -11), (32, -5), (26, -13), (20, -7), (14, -14), (6, -8), (0, -6)]
        out = [P(cx + wing * (14 + x * 0.62), cz + zz * 0.62) for x, zz in pts]
        if wing < 0:
            out = out[::-1]
        finish(profile(f"wing{side}{wing}", out, depth, y=y), M_GILT, bevel=0.0004, angle=30)
    # The skull: a domed cranium, the jaw, dark eye sockets.
    skull = hs.cyl_y(f"skull{side}", mm(9.5), depth + 0.0008, (mm(cx), y, mm(cz + 2.5)), verts=28)
    finish(skull, M_GILT, bevel=0.0009, segments=3)
    jaw = hs.box(f"jaw{side}", (mm(11), depth + 0.0006, mm(7)), (mm(cx), y, mm(cz - 7.5)))
    finish(jaw, M_GILT, bevel=0.0007)
    if hi():
        for e in (-1, 1):
            finish(hs.cyl_y(f"eye{side}{e}", mm(2.6), 0.0006, (mm(cx + e * 3.6), y + side * (depth / 2 + 0.0004),
                                                              mm(cz + 2.0)), verts=12), M_BORE, bevel=0)


# ---------------------------------------------------------------- stock (sculpt) and butt pad
STOCK_LO = (mm(-464), -0.027, mm(-126))
STOCK_HI = (mm(-262), 0.027, mm(60))


def stock_model():
    out = O("stock")
    panel = O("stock_panel")
    m = sdf.Model()

    def hw(x):
        return F32(0.0230) + (F32(0.0255) - F32(0.0230)) * ss(mm(-330), mm(-280), x)

    def f(x, y, z):
        return rinter(poly_sdf(x, z, out), np.abs(y) - hw(x), F32(0.0045))
    m.add(FnPrim(STOCK_LO, STOCK_HI, f))

    def detail(fv, x, y, z):
        # The recessed panel on each side (rounded floor), and a ridge along the top.
        d = rinter(poly_sdf(x, z, panel), -(np.abs(y) - hw(x) + F32(0.0032)), F32(0.004))
        fv = np.maximum(fv, -d)
        return fv
    m.fn(STOCK_LO, STOCK_HI, detail)
    return m


def build_stock():
    part("stock")
    sculpted("stock", STOCK_LO, STOCK_HI, stock_model(), M_HOUSING, 0.0006, 2400)
    pad = profile("butt_pad", O("butt_pad"), 0.050, smooth=1)
    finish(pad, M_RUBBER, bevel=0.003, segments=3, angle=30)
    if hi():
        for i in range(9):
            hs.cut(pad, hs.box(f"pad_rib{i}", (0.004, 0.06, mm(3)), (mm(-476.5), 0, mm(34 - i * 17))))
    # The plate joining stock to receiver.
    finish(hs.box("stock_collar", (mm(8), 2 * mm(HW) + 0.001, mm(100)), (mm(-264), 0, mm(4))), M_STEEL, bevel=0.0012)
    part("body")


# ---------------------------------------------------------------- grip, guard, trigger
GRIP_LO = (mm(-108), -0.022, mm(-194))
GRIP_HI = (mm(-18), 0.022, mm(-46))


def grip_model():
    out = O("grip")
    m = sdf.Model()

    def hw(x, z):
        # 34 mm across, 38 at the flared base.
        return F32(0.0185) + F32(0.0020) * ss(mm(-172), mm(-186), z)

    def f(x, y, z):
        return rinter(poly_sdf(x, z, out), np.abs(y) - hw(x, z), F32(0.0060))
    m.add(FnPrim(GRIP_LO, GRIP_HI, f))

    def texture(fv, x, y, z):
        # Stippled panels: a grid of shallow dimples on both sides, between the strap edges.
        inside = poly_sdf(x, z, out)
        k = F32(0.0036)
        u = np.mod(x, k) - k / 2
        v = np.mod(z + F32(0.0018) * (np.floor(x / k) % 2), k) - k / 2
        dimple = np.sqrt(u * u + v * v) - F32(0.0011)
        band = np.maximum(inside + F32(0.009), np.maximum(z - F32(mm(-66)), F32(mm(-174)) - z))
        sel = np.maximum(band, dimple)
        return carve(fv, sel, 0.0005)
    if hi() and not args.fast:
        m.fn(GRIP_LO, GRIP_HI, texture)
    return m


def build_lower():
    part("body")
    sculpted("grip", GRIP_LO, GRIP_HI, grip_model(), M_GRIP, 0.0005, 1500)
    guard = profile("guard", O("guard"), 0.016)
    hs.cut(guard, profile("guard_hole", O("guard_hole"), 0.03))
    finish(guard, M_STEEL, bevel=0.0018, segments=3)
    finish(profile("trigger", O("trigger"), 0.009, smooth=1), M_BRIGHT, bevel=0.0012, segments=3)
    # The well and the magazine catch behind it.
    well = profile("well", O("well"), 2 * mm(HW) + 0.004)
    hs.cut(well, hs.box("well_mouth", (mm(90), mm(50), mm(20)), (mm(78), 0, mm(-91))))
    finish(well, M_STEEL, bevel=0.0022, segments=3)
    for side in (1, -1):
        finish(hs.box(f"mag_catch{side}", (mm(10), mm(4), mm(16)), (mm(18), side * (mm(HW) + 0.003), mm(-68))),
               M_BRIGHT, bevel=0.0008)


# ---------------------------------------------------------------- magazine (loft along the sickle curve)
def mag_curve(t):
    (x0, z0), (x1, z1), (x2, z2) = DRAFT["magazine_curve"] if "magazine_curve" not in TRACED \
        else TRACED["magazine_curve"]
    u = 1.0 - t
    x = u * u * x0 + 2 * u * t * x1 + t * t * x2
    z = u * u * z0 + 2 * u * t * z1 + t * t * z2
    dx = 2 * u * (x1 - x0) + 2 * t * (x2 - x1)
    dz = 2 * u * (z1 - z0) + 2 * t * (z2 - z1)
    n = math.hypot(dx, dz)
    return mm(x), mm(z), dx / n, dz / n


def mag_station(t, grow=0.0):
    x, z, tx, tz = mag_curve(t)
    across = (-tz, 0.0, tx)          # perpendicular to the curve in the side plane (toward the front)
    if across[0] < 0:
        across = (-across[0], 0.0, -across[2])
    half_depth = mm(39.0 + 5.0 * t) + grow
    return (x, 0.0, z), (0.0, 1.0, 0.0), across, mm(23.0) + grow, half_depth


def build_magazine():
    part("magazine")
    n = 24 if hi() else 10
    stations = [mag_station(i / n) for i in range(n + 1)]
    body = hs.loft("magazine", stations, n=hs.nverts(44), power=7.0)
    finish(body, M_STEEL, bevel=0, smooth=True)
    # Raised bands round it, the floor plate, a witness window strip on the right.
    for i, t in enumerate((0.42, 0.58, 0.74)):
        a, b = t - 0.012, t + 0.012
        band = hs.loft(f"mag_band{i}", [mag_station(a, 0.0012), mag_station(b, 0.0012)], n=hs.nverts(44), power=7.0)
        finish(band, M_STEEL, bevel=0)
    plate = hs.loft("mag_floor", [mag_station(0.985, 0.0028), mag_station(1.0, 0.0034)], n=hs.nverts(44), power=8.0)
    finish(plate, M_BRIGHT, bevel=0)
    # The top round showing in the feed lips: bolt and case (hidden in the well while seated).
    x, z, tx, tz = mag_curve(0.0)
    rnd = round_parts("mag_round", (x - 0.012, 0.0, z + 0.003), part_name="magazine")
    return rnd


# ---------------------------------------------------------------- moving parts in the receiver
def build_slide():
    part("slide")
    # The bolt face seen through the port: a polished cylinder with the extractor claw and the
    # firing pin bush.
    bolt = hs.cyl_x("bolt_body", mm(12), mm(-36), mm(58), z=mm(36), y=-mm(HW) + 0.018, verts=40)
    finish(bolt, M_BRIGHT, bevel=0.0008)
    finish(hs.box("bolt_lug", (mm(60), mm(6), mm(8)), (mm(8), -mm(HW) + 0.0075, mm(36))), M_STEEL, bevel=0.0006)
    finish(hs.box("extractor", (mm(22), mm(3), mm(5)), (mm(40), -mm(HW) + 0.006, mm(47))), M_STEEL, bevel=0.0004)
    part("body")


def build_charging_handle():
    part("charging_handle")
    knob = hs.cyl_y("ch_knob", mm(9.5), mm(16), (mm(-66), -mm(HW) - mm(8), mm(46)), verts=32)
    finish(knob, M_STEEL, bevel=0.0014, segments=3)
    finish(hs.cyl_y("ch_stem", mm(4.5), mm(14), (mm(-66), -mm(HW) + mm(3), mm(46)), verts=16), M_STEEL, bevel=0.0004)
    if hi():
        for i in range(16):
            a = 2 * PI * i / 16
            g = hs.box(f"ch_knurl{i}", (mm(1.2), mm(14), mm(1.2)),
                       (mm(-66) + mm(9.5) * math.cos(a), -mm(HW) - mm(8), mm(46) + mm(9.5) * math.sin(a)))
            g.rotation_euler = (0, -a, 0)
            finish(g, M_STEEL, bevel=0)
    part("body")


# ---------------------------------------------------------------- the round
ROUND = {
    # The bolt (projectile): x from its base, radius. A dark steel rocket body, a copper driving band,
    # the diamantine-tipped penetrator.
    "bolt": [(0.0, 0.0), (0.0, 7.4), (2.0, 9.5), (24.0, 9.5), (25.0, 9.9), (30.0, 9.9), (31.0, 9.4), (35.0, 9.2),
             (41.0, 7.2), (47.0, 3.2), (50.0, 0.0)],
    # The case: brass, rimless, the bolt seated in its mouth (72 mm overall with the bolt).
    "case": [(-22.0, 0.0), (-22.0, 11.4), (-19.5, 11.4), (-18.5, 10.2), (-16.5, 10.2), (-15.5, 11.2), (5.0, 11.0),
             (7.0, 10.0), (7.0, 0.0)],
}


def round_parts(name, at, part_name=None, with_case=True, scale=1.0):
    """The bolt (+X forward) with its case, at `at` (metres): returns the objects."""
    if part_name:
        part(part_name)
    obs = []
    bolt = hs.lathe_x(name + "_bolt", [(mm(x) * scale, mm(r) * scale) for x, r in ROUND["bolt"]], verts=32)
    obs.append(finish(bolt, M_STEEL, bevel=0.0002))
    band = hs.cyl_x(name + "_band", mm(9.95) * scale, mm(25) * scale, mm(30) * scale, verts=32)
    obs.append(finish(band, M_BRASS, bevel=0.0002))
    tip = hs.lathe_x(name + "_tip", [(mm(x) * scale, mm(r) * scale) for x, r in ((41.5, 0.0), (41.5, 7.0), (47.0, 3.3),
                                                                             (50.1, 0.0))], verts=32)
    obs.append(finish(tip, M_TIP, bevel=0))
    if with_case:
        case = hs.lathe_x(name + "_case", [(mm(x) * scale, mm(r) * scale) for x, r in ROUND["case"]], verts=32)
        obs.append(finish(case, M_BRASS, bevel=0.0002))
    for ob in obs:
        ob.location = at
        bpy.ops.object.select_all(action="DESELECT")
        ob.select_set(True)
        bpy.context.view_layer.objects.active = ob
        bpy.ops.object.transform_apply(location=True)
    if part_name:
        part("body")
    return obs


# ---------------------------------------------------------------- the build
def build(detail, name):
    hs.set_detail(detail)
    PART_OF.clear()
    part("body")
    build_receiver()
    build_top()
    build_scope()
    build_front()
    build_stock()
    build_lower()
    build_magazine()
    build_slide()
    build_charging_handle()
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
    print(f"bolter {detail['name']}: {bakeutil.tri_count(joined)} tris")
    return joined


EXPLODE = {"body": 0.0, "slide": 0.3, "magazine": -0.35, "charging_handle": 0.6, "stock": -0.7}


def explode(ob, sign):
    """Moves the parts apart along Y for the bake (they sit within millimetres of the body)."""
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
        print(f"bolter: part {pname}: {bakeutil.tri_count(ob)} tris")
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


def export_round(path):
    """The bolt in flight (its own small glTF, plain materials: it's a streak at 900 m/s)."""
    for ob in list(bpy.data.objects):
        bpy.data.objects.remove(ob)
    hs.set_detail(hs.HIGH)
    obs = round_parts("bolt_round", (0.0, 0.0, 0.0), with_case=False)
    # Centre it on its middle; the motor's nozzle at the back.
    nozzle = hs.lathe_x("bolt_nozzle", [(mm(-3.0), 0.0), (mm(-3.0), mm(6.0)), (mm(0.5), mm(7.4)), (mm(0.5), 0.0)],
                        verts=24)
    finish(nozzle, M_BORE, bevel=0)
    joined = hs.join_parts("bolt_round")
    joined.data.transform(__import__("mathutils").Matrix.Translation((-mm(25.0), 0.0, 0.0)))
    bpy.ops.object.select_all(action="DESELECT")
    joined.select_set(True)
    bpy.context.view_layer.objects.active = joined
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLTF_SEPARATE", use_selection=True, export_apply=True,
                              export_attributes=False)
    print(f"bolter: exported the round {path} ({bakeutil.tri_count(joined)} tris; {len(obs)} parts)")


# ---------------------------------------------------------------- numbers for the game and the arms
def print_data():
    gx = [p[0] for p in DRAFT["grip"]]
    top = (mm(-51), mm(-50))
    rake = math.degrees(math.atan2(24.0, 139.0))
    print(f"muzzle_point = Vector3({MUZZLE_X:.3f}, 0.0, 0.0)")
    print(f"scope axis {mm(SCOPE_Z):.4f} m over the bore; eyepiece at x {mm(-160):.3f}")
    print(f"grip top centre {top}, raked {rake:.1f} deg back, x {mm(min(gx)):.3f}..{mm(max(gx)):.3f}")
    print(f"support hand: handguard x {mm(152):.3f}..{mm(296):.3f}, z {mm(-44):.3f}..{mm(-78):.3f}")
    print(f"ejection port centre ({mm(10):.3f}, {-mm(HW):.4f}, {mm(36):.3f})")
    print(f"magazine top {mag_curve(0.0)[:2]}, bottom {mag_curve(1.0)[:2]}")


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
    floor.location = (0, 0, -0.30)
    floor.data.materials.append(mat("floor", (0.008, 0.0085, 0.009), 0.55, 0.0))

    def area(name, loc, energy, size, color=(1, 1, 1), aim=(0.05, 0, -0.02), sy=None):
        ld = bpy.data.lights.new(name, "AREA")
        ld.energy, ld.color = energy, color
        ld.shape = "RECTANGLE"
        ld.size = size
        ld.size_y = sy or size
        ob = hs.link(bpy.data.objects.new(name, ld))
        ob.location = loc
        ob.rotation_euler = (V(aim) - V(loc)).to_track_quat("-Z", "Y").to_euler()

    area("key", (-0.3, -1.5, 1.3), 95, 2.0, sy=0.7)
    area("key_l", (0.0, 1.6, 1.1), 75, 2.0, sy=0.7)
    area("strip_top", (0.05, 0.0, 1.3), 55, 2.8, sy=0.2)
    area("fill", (0.7, 1.4, 0.3), 36, 1.5, (0.75, 0.85, 1.0))
    area("rim", (1.8, -0.4, 0.6), 60, 0.9, (1.0, 0.82, 0.62))
    area("kick", (-1.6, 0.3, 0.2), 34, 1.0, (0.9, 0.95, 1.0))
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
    print(f"bolter: rendered {path}")


def render_previews(stem):
    cam = setup_render(args.samples, args.res)
    shots = {
        "side": ((0.04, -2.9, 0.0), (0.04, 0, -0.03), 60, 0.0),
        "left": ((0.04, 2.9, 0.0), (0.04, 0, -0.03), 60, 0.0),
        "beauty": ((0.85, -1.15, 0.48), (0.05, 0, -0.02), 45, 8.0),
        "receiver": ((0.00, -0.55, 0.20), (-0.02, 0.0, 0.03), 50, 4.0),
        "front": ((0.82, -0.48, 0.14), (0.42, 0.0, 0.0), 50, 4.0),
        "emblem": ((0.30, 0.42, 0.02), (0.30, 0.0, -0.008), 60, 5.0),
        "scope": ((-0.10, 0.42, 0.26), (-0.02, 0.0, 0.11), 50, 4.0),
        # Roughly the player's hip view: eye behind and left of the receiver, gun to the lower right.
        "fp": ((-0.52, 0.15, 0.17), (0.7, -0.03, -0.04), 0, 0.0),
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
    """Orthographic right view, 1 px per 0.5 mm; with --photo, the model's outline drawn over the
    levelled reference (green = model edge, red = picture only, blue = model only)."""
    px_mm = 2.0
    lo_x, hi_x, lo_z, hi_z = -490.0, 570.0, -270.0, 160.0
    W, H = int((hi_x - lo_x) * px_mm), int((hi_z - lo_z) * px_mm)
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
    cam.data.ortho_scale = mm(hi_x - lo_x)
    cx, cz = mm((lo_x + hi_x) / 2), mm((lo_z + hi_z) / 2)
    cam.location = (cx, -1.0, cz)
    cam.rotation_euler = (V((cx, 0, cz)) - V((cx, -1.0, cz))).to_track_quat("-Z", "Z").to_euler()
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    print(f"bolter: overlay render {path} ({W}x{H}, {px_mm} px/mm, x {lo_x}..{hi_x} mm, z {lo_z}..{hi_z} mm)")
    if args.photo:
        def load(fp):
            im = bpy.data.images.load(fp)
            w, h = im.size
            px = np.empty(w * h * 4, np.float32)
            im.pixels.foreach_get(px)
            return px.reshape(h, w, 4)[::-1]
        model = load(path)[:, :, 3] > 0.5
        ph = load(args.photo)
        photo = ph[:, :, 3] > 0.5 if ph.shape[2] == 4 else np.ones(model.shape, bool)
        out = ph[:, :, :3] * 255.0 * 0.55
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
        print(f"bolter: overlay {path}: model {model.sum()} px, reference {photo.sum()} px, "
              f"reference-only {(photo & ~model).sum()}, model-only {(model & ~photo).sum()}")


# ---------------------------------------------------------------- run
if args.fast:
    args.samples = min(args.samples, 24)
if args.print_data:
    print_data()
elif args.out:
    high = build(hs.HIGH, "bolter_high")
    low = build(hs.LOW, "bolter_low")
    bakeutil.unwrap(low, boost={M_HOUSING.name: 1.2, M_STEEL.name: 1.2, M_BRIGHT.name: 1.2, M_BARREL.name: 1.1,
                                M_GRIP.name: 1.1, M_RUBBER.name: 0.8, M_GILT.name: 1.8, M_BORE.name: 0.4,
                                M_LENS.name: 0.8, M_STENCIL.name: 1.5, M_BRASS.name: 1.2, M_TIP.name: 1.0},
                    angle_deg=35.0)
    tex_dir = os.path.join(os.path.dirname(os.path.abspath(args.out)), "textures")
    explode(high, 1)
    explode(low, 1)
    tex = bakeutil.bake_textures(high, low, MATERIALS, args.tex, tex_dir, "bolter", cage=0.0015, ray=0.005,
                                 ao_distance=0.03, grime=0.35, log=print)
    bpy.data.objects.remove(high)
    explode(low, -1)
    em = tex["emission"]
    em.scale(args.emission_size, args.emission_size)
    em.save()
    bakeutil.apply_baked_material(low, tex, "bolter", emission_strength=2.0)
    objs = split_parts(low)
    export(list(objs.values()), args.out)
    print(f"bolter: exported {args.out}")
    if args.round_out:
        export_round(args.round_out)
    if args.preview:
        for ob in list(bpy.data.objects):
            bpy.data.objects.remove(ob)
        g = bpy.data.node_groups.get("glTF Material Output")
        if g:
            bpy.data.node_groups.remove(g)
        bpy.ops.import_scene.gltf(filepath=args.out)
        render_previews(args.preview.rsplit(".", 1)[0])
elif args.round_out:
    export_round(args.round_out)
elif args.overlay:
    build(hs.HIGH, "bolter_high")
    render_overlay(args.overlay)
elif args.tri_report:
    build(hs.LOW, "bolter_low")
elif args.preview:
    build(hs.HIGH, "bolter_high")
    render_previews(args.preview.rsplit(".", 1)[0])
