"""FN Five-seveN, 5.7x28 mm, with a suppressor: traced from a photo of a real one.

Third version (owner, 2026-12-03: "meticulously make new 3D models for the Glock pistol
and the 5.7 pistol using the same methods that you did for the AUG and the SPAS-12 ...
an actual sample photo of the firearm ... trace it out and make a super accurate
detailed model"). The first two (2026-11-01) were a "Five-seveN-style" gun drawn from
round numbers; this one is the real pistol.

Traced, not guessed: every side outline is in pixels of a right-side photo of a real
Five-seveN (U.S. ATF, public domain; trace.py → outline.json, read off gridded crops),
turned into metres here by `P()`. Scale 5.31 px/mm (FN's 208 mm overall, and the 122 mm
barrel then ends at the ejection port's rear wall, where the breech face is).
`--overlay out.png --photo <the photo>` renders an orthographic right view at the photo's
scale and draws its outline over the photo (docs/previews/pistol_57_overlay.png). Widths,
which a side photo can't give, are FN's: 36 mm over the controls, a 25 mm slide.

As the photo shows it (the USG/IOM pattern sold by FNH USA): the tall slide with the
polymer cover over its top and sides, the raised cartouche of eleven slanted cocking
grooves at the back and the bar behind them, the long ejection port on the top right
with the barrel's chamber block in it ("5.7x28"), the seams where the cover meets the
bare steel nose, "cal. 5.7x28" on the right; the tall front blade below a compact green
reflex sight in the rear cut (owner, 2026-12-29) and the polymer frame
with the long dust cover, the steel insert in it and the four-slot rail, the pocketed
ambidextrous safety over the trigger, the pins, "FNH USA / FREDERICKSBURG, VA"; the
squared trigger guard with its serrated front, the curved trigger; the long grip with
its stippled panels, the smooth band between them with the FN medallion, the grey
ambidextrous magazine release; the magazine's floor plate under the whole grip, showing
at the front where the frame is cut back for the fingers.

Kept for the game: the olive frame (owner, 2026-11-01), the suppressor (design §4.1: the
gun is quiet), now a plain 28.6 mm can that the tall front sight clears, on a threaded
barrel; the Fire-Control Link readout and the palm contact pads (design §3.5). The grip
lies on the shared pistol hands' grip line (raw_assets/characters/fp_arms: GRIP_TOP,
AXIS), matched at the middle of the hand; the real grip is 6° more upright and 3 mm
deeper each side, which the hands hide.

Parts (per-face part id, split after the bake): body, slide (with the sights and the
chamber block), magazine (floor plate, body, the top round). The clear pane is a child
of the slide and carries the projected triangle in the game. Axes: +X = muzzle, +Z = up,
-Y = the gun's RIGHT side. Origin = the bore axis. Metres.

Run:
  tools/blender.sh raw_assets/weapons/pistol_57/build.py --out assets/weapons/pistol_57/pistol_57.gltf \\
      --tex 4096 --preview docs/previews/pistol_57.png
  Fast look at the HIGH model (no bake): --preview /tmp/fn57.png [--shots side,beauty] [--fast]
  Photo match: --overlay /tmp/fn57_overlay.png --photo "FN_Five_Seven.jpg"
  Numbers for data/weapons/pistol_57.tres: --print-data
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
import field2d as f2  # noqa: E402
import hardsurface as hs  # noqa: E402
import sdf  # noqa: E402

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
ap = argparse.ArgumentParser()
ap.add_argument("--out", default="", help=".gltf path; enables bake + export")
ap.add_argument("--tex", type=int, default=4096)
ap.add_argument("--maps", default="/tmp/pistol_57_maps", help="scratch maps for finish.py")
ap.add_argument("--preview", default="", help="preview stem; renders <stem>_<shot>.png")
ap.add_argument("--shots", default="side,left,beauty,detail,top,rear", help="which preview shots")
ap.add_argument("--samples", type=int, default=96)
ap.add_argument("--res", default="1600x900")
ap.add_argument("--overlay", default="", help="render the photo-scale right view to this png")
ap.add_argument("--photo", default="", help="the reference photo (outline drawn over it)")
ap.add_argument("--fast", action="store_true", help="coarse sculpts and few samples (shape checks)")
ap.add_argument("--print-data", action="store_true", help="print the WeaponData numbers and quit")
args = ap.parse_args(argv)

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
V = Vector
mat = hs.material
F32 = np.float32
PI = math.pi


# ---------------------------------------------------------------- materials
def stippled(name, base, rough, wear, scale=800.0):
    """Moulded stipple: a voronoi field of small cells pressed into the polymer."""
    m = mat(name, base, rough, 0.0, wear=wear, wear_rough=min(1.0, rough + 0.1))
    nt = m.node_tree
    N, L = nt.nodes, nt.links
    bsdf = N["Principled BSDF"]
    tc = N.new("ShaderNodeTexCoord")
    vor = N.new("ShaderNodeTexVoronoi")
    vor.distance = "CHEBYCHEV"
    vor.inputs["Scale"].default_value = scale
    vor.inputs["Randomness"].default_value = 0.15
    L.new(tc.outputs["Object"], vor.inputs["Vector"])
    noise = N.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = 2600.0
    bump = N.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 1.0
    bump.inputs["Distance"].default_value = 0.0009
    L.new(vor.outputs["Distance"], bump.inputs["Height"])
    bump2 = N.new("ShaderNodeBump")
    bump2.inputs["Strength"].default_value = 0.2
    bump2.inputs["Distance"].default_value = 0.0001
    L.new(noise.outputs["Fac"], bump2.inputs["Height"])
    L.new(bump2.outputs["Normal"], bump.inputs["Normal"])
    L.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    return m


OLIVE = (0.062, 0.066, 0.052)
OLIVE_WEAR = (0.15, 0.155, 0.128)
M_FRAME = mat("frame_polymer", OLIVE, 0.55, 0.0, wear=OLIVE_WEAR, wear_rough=0.62, bump_scale=1600,
              bump_strength=0.12)
M_GRIP = stippled("grip_stipple", OLIVE, 0.74, OLIVE_WEAR)
M_COVER = mat("slide_cover", (0.030, 0.031, 0.033), 0.6, 0.0, wear=(0.11, 0.11, 0.115), wear_rough=0.5,
              bump_scale=1500, bump_strength=0.08)
M_SLIDE = mat("slide_nitride", (0.035, 0.036, 0.039), 0.38, 0.85, wear=(0.42, 0.42, 0.43), wear_rough=0.24,
              brushed=0.05, bump_scale=900, bump_strength=0.035)
M_STEEL = mat("steel_dark", (0.05, 0.05, 0.054), 0.32, 1.0, wear=(0.46, 0.46, 0.48), wear_rough=0.22)
M_BARREL = mat("barrel_nitride", (0.06, 0.06, 0.063), 0.45, 1.0, wear=(0.42, 0.42, 0.43), wear_rough=0.26)
M_INSERT = mat("insert_steel", (0.42, 0.42, 0.43), 0.3, 1.0, brushed=0.08)
M_GREY = mat("control_grey", (0.30, 0.30, 0.31), 0.48, 0.15, wear=(0.5, 0.5, 0.5), wear_rough=0.4)
M_BORE = mat("bore_dark", (0.012, 0.012, 0.013), 0.45, 1.0)
M_CAN = mat("suppressor_cerakote", (0.045, 0.046, 0.048), 0.55, 0.3, wear=(0.36, 0.36, 0.37), wear_rough=0.3,
            bump_scale=900, bump_strength=0.05)
M_MARK = mat("engraving", (0.30, 0.30, 0.31), 0.55, 0.85)
M_MARK_FRAME = mat("engraving_frame", (0.035, 0.037, 0.03), 0.7, 0.0)
M_LOGO = mat("logo_polymer", (0.040, 0.043, 0.035), 0.45, 0.0)
M_MAG = mat("mag_polymer", (0.025, 0.025, 0.027), 0.55, 0.0, wear=(0.08, 0.08, 0.085), wear_rough=0.6,
            bump_scale=2400, bump_strength=0.06)
M_BRASS = mat("brass", (0.62, 0.42, 0.16), 0.25, 1.0)
M_TIP = mat("bullet_tip", (0.08, 0.20, 0.55), 0.4, 0.0)
M_GLASS = mat("readout_glass", (0.01, 0.012, 0.014), 0.08, 0.0)
M_AMBER = mat("readout_amber", (1.0, 0.45, 0.08), 0.4, 0.0, emission=((1.0, 0.42, 0.06), 6.0))
M_PAD = mat("contact_pad", (0.55, 0.32, 0.18), 0.3, 1.0)
MATERIALS = [M_FRAME, M_GRIP, M_COVER, M_SLIDE, M_STEEL, M_BARREL, M_INSERT, M_GREY, M_BORE, M_CAN, M_MARK,
             M_MARK_FRAME, M_LOGO, M_MAG, M_BRASS, M_TIP, M_GLASS, M_AMBER, M_PAD]

# ---------------------------------------------------------------- the trace
# outline.json: trace.py's outlines, in pixels of "FN Five Seven.jpg" (ATF, public domain),
# a right-side photo (muzzle right), 1920 x 960. X0_PX puts the grip on the shared hands'
# grip line: the photo's grip centre line at the middle of the hand (h = 46 mm down the
# line, z = -94 mm) lands on it.
TRACE = json.load(open(os.path.join(HERE, "outline.json")))
S = TRACE["px_per_mm"] * 1000.0      # px per metre
X0_PX = 968.9                        # gun x = 0
BORE_PY = 175.0                      # the bore: 8.9 mm under the slide top, where the barrel sits in the nose


def P(px, py):
    """Photo pixel -> (x, z) metres, weapon space (right-side photo: +x to the right)."""
    return ((px - X0_PX) / S, (BORE_PY - py) / S)


def PX(px):
    return (px - X0_PX) / S


def PZ(py):
    return (BORE_PY - py) / S


def traced(pts):
    return [P(*p) for p in pts]


# ---------------------------------------------------------------- dimensions
SHW = 0.0125                          # slide half width (25 mm)
FHW = 0.0116                          # frame under the slide
GHW = 0.0150                          # grip
RAIL_HW = 0.0106                      # Picatinny rail, 21.2 mm
GUARD_HW = 0.0046
Z_TOP = PZ(129.5)                     # slide top
Z_PART_R, Z_PART_F = PZ(239.5), PZ(232.0)
SLIDE_X0 = PX(424.0)
MUZZLE_X = PX(1514.0)
SIGHT_Z = .024                       # green triangle, above the back-up front blade
BARREL_R = 0.0062
CAN_R = 0.0143                        # a 1.125" can: the front blade clears it by 2.8 mm
CAN_X0, CAN_X1 = MUZZLE_X + 0.0018, MUZZLE_X + 0.0018 + 0.176
GRIP_TOP = V((-0.054, 0.0, -0.050))   # the hands' grip line (raw_assets/characters/fp_arms)
AXIS = V((-0.029, 0.0, -0.080)).normalized()
FWD = V((-AXIS.z, 0.0, AXIS.x))

# Regions and lines read off the photo (pixels).
GRIP_ZONE = [(395, 300), (812, 300), (812, 505), (770, 520), (760, 900), (395, 900)]
# Follow the middle of the traced bar. Following the inside of the opening
# lets the outside flare back out to the full width of the frame.
GUARD_LINE = [(824, 505), (900, 505), (960, 501), (1040, 494), (1067, 484),
              (1084, 458), (1090, 420), (1094, 387), (1090, 345)]
# The stippled panel's edge: round the top of the grip under the pins, down the thumb rest and
# along the rear of the smooth band; LINE_B is the front of the band.
LINE_A = [(433, 357), (435, 307), (447, 295), (470, 289), (518, 289), (531, 297), (547, 299), (568, 287), (589, 289),
          (618, 303), (639, 328), (650, 362), (643, 395), (627, 424), (602, 445), (581, 466), (566, 491), (556, 520),
          (550, 553), (541, 580), (525, 652), (503, 750), (481, 840)]
LINE_B = [(735, 489), (670, 489), (652, 497), (643, 515), (636, 540), (626, 570), (600, 650), (582, 740), (569, 834)]
STIPPLE_REAR = [(380, 357)] + LINE_A + [(380, 840)]
STIPPLE_FRONT = [(645, 530), (800, 530), (800, 800), (578, 800), (600, 650), (626, 560)]
SAFETY_POCKET = [(843, 243), (1025, 243), (1027, 306), (850, 308)]
INSERT = (1214, 283, 1392, 311)       # the bright steel insert in the dust cover (x0, y0, x1, y1)
RAIL_SLOTS = [1240, 1292, 1342, 1393]
PINS = [((443, 272), 8.5), ((543, 275), 8.5), ((848, 331), 9.0), ((1103, 318), 9.0)]
# Slide.
PANEL = [(479, 159), (668, 159), (702, 192), (712, 206), (709, 220), (700, 227), (482, 227)]
REAR_BAR = [(460, 144), (479, 144), (481, 231), (462, 231)]
GROOVES_X = [497.7, 515.9, 534.0, 552.0, 570.0, 590.0, 609.0, 628.6, 647.7, 668.0, 686.0]
SEAM_REAR = [(718, 131), (760, 197), (760, 238)]
SEAM_FRONT = [(1150, 124), (1192, 165), (1188, 233)]
NOSE = [(1150, 100), (1600, 100), (1600, 300), (1186, 300), (1188, 233), (1192, 165)]
PORT = (882, 1091, 188)               # ejection port: rear wall, front wall, bottom (pixels)

PART_IDS = {"body": 0, "slide": 1, "magazine": 2}
CURRENT = ["body"]
PART_OF = {}


def part(name):
    CURRENT[0] = name


def finish(ob, m, **kw):
    PART_OF[ob.name] = CURRENT[0]
    return hs.finish(ob, m, **kw)


def text(name, body, size, loc, rot, m, extrude=0.00008):
    ob = hs.text(name, body, size, loc, rot, m, extrude=extrude)
    if ob:
        PART_OF[ob.name] = CURRENT[0]
    return ob


def gp(h, u=0.0, v=0.0):
    """Point h down the hands' grip line, u toward the front strap, v to the LEFT (+Y)."""
    p = GRIP_TOP + AXIS * h + FWD * u
    return V((p.x, v, p.z))


# ---------------------------------------------------------------- 2D fields (built once)
print("pistol_57: building the traced outline fields")
FRAME_F = f2.Field2D(traced(TRACE["parts"]["frame"]), holes=[traced(TRACE["guard_opening"])], res=0.0001)
SLIDE_F = f2.Field2D(traced(TRACE["parts"]["slide"]), res=0.0001)
GRIP_F = f2.Field2D(traced(GRIP_ZONE), res=0.0004, pad=0.012)
GUARD_F = f2.Field2D(traced(GUARD_LINE), res=0.0002, pad=0.008, kind="line")
PANEL_F = f2.Field2D(f2.chaikin(traced(PANEL), 2), res=0.0001, pad=0.003)
BAR_F = f2.Field2D(f2.chaikin(traced(REAR_BAR), 2), res=0.0001, pad=0.003)
LINE_A_F = f2.Field2D(f2.chaikin(traced(LINE_A), 2, closed=False), res=0.0001, pad=0.002, kind="line")
LINE_B_F = f2.Field2D(f2.chaikin(traced(LINE_B), 2, closed=False), res=0.0001, pad=0.002, kind="line")
SEAMS_F = [f2.Field2D(traced(s), res=0.0001, pad=0.002, kind="line") for s in (SEAM_REAR, SEAM_FRONT)]
POCKET_F = f2.Field2D(f2.chaikin(traced(SAFETY_POCKET), 2), res=0.0001, pad=0.003)
STIP_R = np.asarray(traced(STIPPLE_REAR))
STIP_F = np.asarray(traced(STIPPLE_FRONT))
NOSE_P = np.asarray(traced(NOSE))


class FnPrim(sdf.Prim):
    def __init__(self, lo, hi, f):
        self.lo, self.hi, self.f = np.asarray(lo, float), np.asarray(hi, float), f

    def aabb(self):
        return self.lo, self.hi

    def __call__(self, x, y, z):
        return self.f(x, y, z)


# ---------------------------------------------------------------- frame: the traced outline, sculpted
def frame_hw(x, z):
    """Half width: 23 mm under the slide, a 30 mm grip, the 21.2 mm rail, a 9 mm guard bar."""
    g = f2.ss(0.0035, -0.0035, GRIP_F.sample(x, z))
    hw = F32(FHW) + F32(GHW - FHW) * g
    rail = f2.ss(PX(1180), PX(1192), x) * f2.ss(PZ(306), PZ(314), z)
    hw = hw + (F32(RAIL_HW) - hw) * rail
    gu = f2.ss(0.0055, 0.0038, GUARD_F.sample(x, z)) * f2.ss(PZ(350), PZ(362), z) * (1 - g)
    return hw + (F32(GUARD_HW) - hw) * gu, g


def frame_f(x, y, z):
    d2 = FRAME_F.sample(x, z)
    hw, g = frame_hw(x, z)
    r = F32(0.0018) + F32(0.0022) * g
    return f2.rinter(d2, np.abs(y) - hw, r)


FRAME_LO = (PX(400), -0.018, PZ(860))
FRAME_HI = (PX(1516), 0.018, PZ(228))


def groove_op(field, width, depth, surface_hw):
    """A fine groove along a traced line, pressed into both side faces."""
    def f(F, x, y, z):
        d = field.sample(x, z)
        hw = surface_hw(x, z)
        tube = np.sqrt(d * d + np.maximum(hw - F32(depth) - np.abs(y), 0) ** 2) - F32(width)
        cut = np.maximum(d - F32(width), hw - F32(depth) - np.abs(y))
        return np.maximum(F, -np.minimum(tube, cut))
    return f


def frame_model():
    m = sdf.Model()
    m.add(FnPrim(FRAME_LO, FRAME_HI, frame_f))
    hw_only = (lambda x, z: frame_hw(x, z)[0])
    # The pocket the safety sits in (0.8 mm), the recess for the steel insert, the rail's side grooves.
    m.fn((PX(835), -0.02, PZ(315)), (PX(1035), 0.02, PZ(236)),
         lambda F, x, y, z: np.maximum(F, -f2.rinter(POCKET_F.sample(x, z), F32(FHW - 0.0008) - np.abs(y),
                                                    F32(0.0003))))
    x0, y0, x1, y1 = INSERT
    m.sub(sdf.RoundBox(((PX(x0) + PX(x1)) / 2, FHW, (PZ(y0) + PZ(y1)) / 2),
                       ((PX(x1) - PX(x0)) / 2, 0.0008, (PZ(y0) - PZ(y1)) / 2), r=0.0003))
    m.sub(sdf.RoundBox(((PX(x0) + PX(x1)) / 2, -FHW, (PZ(y0) + PZ(y1)) / 2),
                       ((PX(x1) - PX(x0)) / 2, 0.0008, (PZ(y0) - PZ(y1)) / 2), r=0.0003))
    for s in (-1, 1):
        m.sub(sdf.RoundBox(((PX(1188) + PX(1440)) / 2, s * RAIL_HW, PZ(320)), ((PX(1440) - PX(1188)) / 2, 0.0013,
                                                                                0.0012), r=0.0003))
    # The rail's cross slots run through (the outline has their notches; here their full depth).
    for c in RAIL_SLOTS:
        m.sub(sdf.RoundBox((PX(c), 0.0, PZ(330)), (0.0019, 0.02, 0.0030), r=0.0002))
    # Under the slide: the frame's rails run in a channel (keeps the parting line dark).
    m.sub(sdf.RoundBox(((PX(430) + PX(1500)) / 2, 0.0, Z_PART_R + 0.0002), ((PX(1500) - PX(430)) / 2, FHW - 0.0016,
                                                                           0.0013), r=0.0004))
    # Magazine well, open at the bottom of the grip under the floor plate.
    m.sub(FnPrim((PX(420), -0.02, PZ(900)), (PX(820), 0.02, PZ(370)), mag_body_f), k=0.0006)
    if hs.D["text"]:
        m.fn((PX(425), -0.02, PZ(845)), (PX(660), 0.02, PZ(280)), groove_op(LINE_A_F, 0.00032, 0.0003, hw_only))
        m.fn((PX(560), -0.02, PZ(840)), (PX(740), 0.02, PZ(480)), groove_op(LINE_B_F, 0.00032, 0.0003, hw_only))
        # Serrations across the front of the trigger guard.
        for i in range(7):
            py = 375 + i * 8.5
            m.sub(sdf.RoundBox((PX(1106), 0.0, PZ(py)), (0.0011, 0.006, 0.00045), r=0.0002))
        # Small slot under the markings.
        m.sub(sdf.RoundBox((PX(659), -FHW - 0.0004, PZ(321)), (0.0017, 0.0010, 0.0006), r=0.0002))
    return m


# The magazine body (in the grip): its front follows the front strap 1.5 mm in, 44 mm deep.
MAG_TOP_PY, MAG_BOT_PY = 395.0, 818.0
MAG_SLOPE = -0.222                    # photo dx/dy of the front strap (the grip's 12.5 deg rake)
MAG_HW = 0.0105
MAG_DEPTH = 0.044


def mag_front_px(py):
    return 762.0 + MAG_SLOPE * (py - 570.0)


def mag_poly(inset=0.0):
    pts = []
    for py in (MAG_TOP_PY, MAG_BOT_PY + 12):
        pts.append((mag_front_px(py) - inset * S, py))
    for py in (MAG_BOT_PY + 12, MAG_TOP_PY):
        pts.append((mag_front_px(py) - (MAG_DEPTH - inset) * S, py))
    return traced(pts)


MAG_F = f2.Field2D(mag_poly(), res=0.0002, pad=0.003)


def mag_body_f(x, y, z):
    return f2.rinter(MAG_F.sample(x, z), np.abs(y) - F32(MAG_HW + 0.0003), F32(0.0018))


def frame_mesh(name, h):
    lo = tuple(v + h * f for v, f in zip(FRAME_LO, (0.371, 0.413, 0.297)))
    grid = sdf.Grid(lo, FRAME_HI, h)
    print(f"pistol_57: sculpting the frame on {grid.shape} ({grid.size / 1e6:.1f} M cells)")
    F = frame_model().evaluate(grid)
    me = sdf.to_mesh(name, F, grid)
    del F
    ob = hs.link(bpy.data.objects.new(name, me))
    me.materials.append(M_FRAME)
    me.materials.append(M_GRIP)
    cen = np.empty(len(me.polygons) * 3, np.float32)
    me.polygons.foreach_get("center", cen)
    cen = cen.reshape(-1, 3)
    x, y, z = cen[:, 0], cen[:, 1], cen[:, 2]
    hw, g = frame_hw(x, z)
    side = np.abs(y) > hw - 0.0012
    in_r = f2.poly_sdf(x, z, STIP_R) < 0
    in_f = f2.poly_sdf(x, z, STIP_F) < 0
    straps = (~side) & (g > 0.6) & (z < PZ(520)) & (z > PZ(828))
    tex = (side & (in_r | in_f)) | straps
    me.polygons.foreach_set("material_index", tex.astype(np.int32))
    me.shade_smooth()
    PART_OF[ob.name] = "body"
    return ob


_SURF = {}


def frame_surface_y(x, z, side=1):
    """|y| of the frame surface at (x, z) (for pins and buttons that sit on it)."""
    key = (round(x, 5), round(z, 5))
    if key not in _SURF:
        m = frame_model()
        ys = np.linspace(0.02, 0.0, 801)   # from outside in (the grip is hollow: the magazine well)
        pts = np.stack([np.full_like(ys, x), ys * side, np.full_like(ys, z)], 1)
        f = m.evaluate_points(pts)
        _SURF[key] = float(ys[max(0, int(np.argmax(f <= 0)) - 1)])
    return _SURF[key]


# ---------------------------------------------------------------- slide: the traced outline, sculpted
GROOVE_SEGS = []
for gx in GROOVES_X:
    lean = math.tan(math.radians(6.0))
    a = P(gx - (165 - 193) * lean, 165)
    b = P(gx - (222 - 193) * lean, 222)
    GROOVE_SEGS.append((a, b))


def slide_f(x, y, z):
    d2 = SLIDE_F.sample(x, z)
    ay = np.abs(y)
    f = f2.rinter(d2, ay - F32(SHW), F32(0.0011))
    # The cover's top edges: a broad 45-degree chamfer, rounded.
    ch = (ay + z - F32(SHW + Z_TOP - 0.0030)) * F32(math.sqrt(0.5))
    return f2.rinter(f, ch, F32(0.0012))


SLIDE_LO = (PX(420), -0.016, PZ(262))
SLIDE_HI = (PX(1518), 0.016, PZ(120))


def seg_dist(x, z, segs):
    d = None
    for (ax, az), (bx, bz) in segs:
        ex, ez = F32(bx - ax), F32(bz - az)
        wx, wz = x - F32(ax), z - F32(az)
        h = np.clip((wx * ex + wz * ez) / F32(ex * ex + ez * ez), 0.0, 1.0)
        dd = (wx - ex * h) ** 2 + (wz - ez * h) ** 2
        d = dd if d is None else np.minimum(d, dd)
    return np.sqrt(d)


def slide_model():
    m = sdf.Model()
    m.add(FnPrim(SLIDE_LO, SLIDE_HI, slide_f))
    # The cocking cartouche and the bar behind it stand 0.6 mm proud of the cover.
    for fld, k in ((PANEL_F, 0.0004), (BAR_F, 0.0004)):
        m.add(FnPrim((PX(455), -0.016, PZ(236)), (PX(718), 0.016, PZ(140)),
                     lambda x, y, z, fld=fld: f2.rinter(fld.sample(x, z), np.abs(y) - F32(SHW + 0.0006),
                                                        F32(0.0005))), k=k)

    def grooves(F, x, y, z):
        d = seg_dist(x, z, GROOVE_SEGS)
        inside = PANEL_F.sample(x, z) < F32(-0.0006)
        cut = np.maximum(d - F32(0.00062), F32(SHW - 0.0002) - np.abs(y))
        return np.where(inside, np.maximum(F, -cut), F)
    m.fn((PX(480), -0.016, PZ(232)), (PX(700), 0.016, PZ(155)), grooves)
    # Ejection port: the right side and the top, back to the breech face.
    p0, p1, pb = PORT
    m.sub(sdf.RoundBox(((PX(p0) + PX(p1)) / 2, -0.0080, (PZ(pb) + Z_TOP + 0.006) / 2),
                       ((PX(p1) - PX(p0)) / 2, 0.0098, (Z_TOP + 0.006 - PZ(pb)) / 2), r=0.0012), k=0.0004)
    # The muzzle and the recoil spring's hole under it.
    m.sub(sdf.RoundBox((MUZZLE_X, 0.0, 0.0), (0.012, BARREL_R + 0.0004, BARREL_R + 0.0004), r=BARREL_R))
    m.sub(sdf.RoundBox((MUZZLE_X, 0.0, -0.0098), (0.010, 0.0036, 0.0036), r=0.0035))
    # Underneath: the channel the frame's rails and the barrel run in.
    m.sub(sdf.RoundBox(((SLIDE_X0 + MUZZLE_X) / 2 - 0.004, 0.0, PZ(236)), ((MUZZLE_X - SLIDE_X0) / 2 - 0.006,
                                                                          SHW - 0.0022, 0.0020), r=0.0006))
    if hs.D["text"]:
        hw_s = (lambda x, z: F32(SHW))
        for fld in SEAMS_F:
            m.fn((PX(700), -0.02, PZ(240)), (PX(1200), 0.02, PZ(118)), groove_op(fld, 0.0003, 0.00035, hw_s))
    return m


def slide_mesh(name, h):
    lo = tuple(v + h * f for v, f in zip(SLIDE_LO, (0.371, 0.413, 0.297)))
    grid = sdf.Grid(lo, SLIDE_HI, h)
    print(f"pistol_57: sculpting the slide on {grid.shape} ({grid.size / 1e6:.1f} M cells)")
    F = slide_model().evaluate(grid)
    me = sdf.to_mesh(name, F, grid)
    del F
    ob = hs.link(bpy.data.objects.new(name, me))
    me.materials.append(M_COVER)
    me.materials.append(M_SLIDE)
    cen = np.empty(len(me.polygons) * 3, np.float32)
    me.polygons.foreach_get("center", cen)
    cen = cen.reshape(-1, 3)
    nose = f2.poly_sdf(cen[:, 0], cen[:, 2], NOSE_P) < 0
    me.polygons.foreach_set("material_index", nose.astype(np.int32))
    me.shade_smooth()
    PART_OF[ob.name] = "slide"
    return ob


def low_sculpt(builder, name, h, tris):
    ob = builder(name, h)
    dec = ob.modifiers.new("decimate", "DECIMATE")
    dec.ratio = min(1.0, tris / max(1, 2 * len(ob.data.polygons)))
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.convert(target="MESH")
    return ob


# ---------------------------------------------------------------- slide parts
def profile(name, pts_px, width, y=0.0, smooth=1):
    xz = f2.chaikin(traced(pts_px), smooth) if smooth else traced(pts_px)
    # Fewer points on the game model (the bake carries the curve): 0.12 mm off the outline at most.
    xz = f2.simplify(xz, 0.00003 if hs.D["name"] == "high" else 0.00012)
    return hs.side_profile(name, [tuple(map(float, p)) for p in xz], width, y=y)


# A shallow arch between two raised impact corners. Coordinates across and
# above the slide in mm. The inner outline is shared with the clear pane.
WINDOW = [(-9.45, 16), (9.45, 16), (10.85, 17.65), (11.05, 29.3), (9.42, 31.12),
          (5.8, 31.86), (0, 32.1), (-5.8, 31.86), (-9.42, 31.12), (-11.05, 29.3), (-10.85, 17.65)]


def micro_sight():
    """A 26 mm open emitter sight that moves with the slide."""
    # Low foot, inclined battery door and gasket against the slide cut.
    foot = [(-.097, .0083), (-.097, .0117), (-.094, .0147), (-.073, .0147),
            (-.066, .0193), (-.056, .0193), (-.056, .0083)]
    finish(hs.side_profile("micro_base", foot, .0244), M_STEEL, bevel=.00063)
    finish(hs.box("seal", (.039, .0248, .00085), (-.0765, 0, .00922)), M_BORE, bevel=.00016)
    # Break the front and rear edges of the protective hood. The two ears
    # stand proud of the centre to protect the glass if the gun is dropped.
    shell = [(-12.2, 12), (12.2, 12), (13.05, 31.8), (12.05, 34.7), (8.7, 34.25),
             (5.4, 33.94), (0, 33.78), (-5.4, 33.94), (-8.7, 34.25), (-12.05, 34.7), (-13.05, 31.8)]
    def panel(name, section, back, front):
        return hs.section(name, [(u * .001, v * .001) for u, v in section], back, front)
    hood = panel("micro_hood", shell, -.066, -.0555)
    hs.cut(hood, panel("clear_aperture", WINDOW, -.069, -.052))
    finish(hood, M_STEEL, bevel=.00052, angle=31)
    # Recessed emitter, elevation drum, retained fasteners and two controls.
    finish(hs.box("emitter", (.0061, .0079, .0017), (-.084, 0, .01502)), M_BORE, bevel=.00033)
    finish(hs.box("port", (.0012, .0042, .001), (-.0812, 0, .01507)), M_GLASS, bevel=0)
    for side in (-1, 1):
        y = side * .00762
        finish(hs.cyl_z("micro_seat", .00242, .00045, (-.0812, y, .01473), verts=20), M_BORE, bevel=0)
        cap = hs.cyl_z("micro_cap", .00202, .00078, (-.0812, y, .01488), verts=24)
        hs.cut(cap, hs.box("slot", (.0049, .0006, .00088), (-.0812, y, .01534), (0, 0, side * .5)))
        finish(cap, M_SLIDE, bevel=.0001)
    for i in range(2):
        x = -.0902 + .006 * i
        finish(hs.cyl_y("brightness", .00213, .00093, (x, .01224, .01208), verts=20), M_COVER, bevel=.00027)
        if hs.D["text"]:
            finish(hs.box("minus", (.00244, .00023, .0004), (x, .01273, .01208)), M_GREY, bevel=0)
            if i:
                finish(hs.box("plus", (.0004, .00023, .00244), (x, .01273, .01208)), M_GREY, bevel=0)
    adjust = hs.cyl_y("adjust", .00245, .00128, (-.0752, -.01221, .012), verts=24)
    hs.cut(adjust, hs.box("adjust_slot", (.0008, .001, .0042), (-.0752, -.01291, .012), (0, .41, 0)))
    finish(adjust, M_SLIDE, bevel=.00015)


def build_slide_parts():
    part("slide")
    micro_sight()
    # Front blade (traced) on its base.
    fs = TRACE["parts"]["front_sight"]
    finish(profile("front_blade", fs, 0.0033), M_STEEL, bevel=0.0003, angle=30)
    finish(hs.box("front_base", (PX(1472) - PX(1405), 0.0068, 0.0016), ((PX(1405) + PX(1472)) / 2, 0.0, PZ(128.5))),
           M_STEEL, bevel=0.0004)
    # Chamber block in the port (the barrel's hood), with the extractor behind it.
    p0, p1, pb = PORT
    hood = hs.box("barrel_hood", (PX(p1) - PX(p0) + 0.004, 0.0124, Z_TOP - 0.0012 - PZ(pb) + 0.004),
                  ((PX(p0) + PX(p1)) / 2 + 0.002, 0.0, (Z_TOP - 0.0012 + PZ(pb) - 0.004) / 2))
    finish(hood, M_BARREL, bevel=0.0004)
    finish(hs.box("hood_flat", (PX(p1) - PX(p0) - 0.006, 0.0002, 0.0026), ((PX(p0) + PX(p1)) / 2, -0.0063,
                                                                          Z_TOP - 0.0030)), M_BORE, bevel=0)
    finish(hs.box("extractor", (0.0105, 0.0007, 0.0030), (PX(p0) - 0.0062, -SHW - 0.00025, PZ(156))), M_SLIDE,
           bevel=0.00025)
    # The barrel's crown in the nose, and its threaded end the suppressor screws onto.
    crown = hs.lathe_x("crown", [(MUZZLE_X - 0.004, BARREL_R), (MUZZLE_X + 0.0008, BARREL_R),
                                 (MUZZLE_X + 0.0016, BARREL_R - 0.0008)], verts=48)
    hs.cut(crown, hs.cyl_x("crown_bore", 0.0029, MUZZLE_X - 0.01, MUZZLE_X + 0.01, verts=24))
    finish(crown, M_BARREL, bevel=0.0)
    finish(hs.cyl_x("guide_rod", 0.0026, MUZZLE_X - 0.008, MUZZLE_X - 0.0012, verts=24, z=-0.0098), M_STEEL,
           bevel=0.0002)
    # Markings: "cal. 5.7x28" on the right of the cover (as on the photo), FN's on the left.
    if hs.D["text"]:
        text("mark_cal", "cal. 5.7x28", 0.0025, (PX(1052), -SHW - 0.00005, PZ(226)), (PI / 2, 0, 0), M_MARK)
        text("mark_57", "Five-seveN", 0.0030, (PX(1160), SHW + 0.00005, PZ(226)), (PI / 2, 0, PI), M_MARK)
        text("mark_fn", "FN HERSTAL - BELGIUM", 0.0020, (PX(1000), SHW + 0.00005, PZ(208)), (PI / 2, 0, PI),
             M_MARK)
        text("mark_hood", "5.7x28", 0.0022, (PX(904), -0.0063, PZ(186)), (PI / 2, 0, 0), M_MARK)
    part("body")


# ---------------------------------------------------------------- frame parts
def build_frame_parts():
    # Trigger (traced), steel.
    trig = f2.smooth_closed(TRACE["parts"]["trigger"], 2.5)     # the photo's pixel steps out of its edge
    finish(profile("trigger", trig, 0.0064, smooth=0), M_STEEL, bevel=0.0006, angle=50)
    # The steel insert in the dust cover, both sides.
    x0, y0, x1, y1 = INSERT
    for s in (-1, 1):
        finish(hs.box(f"insert{s}", (PX(x1) - PX(x0) - 0.0012, 0.0012, PZ(y0) - PZ(y1) - 0.0012),
                      ((PX(x0) + PX(x1)) / 2, s * (FHW - 0.0003), (PZ(y0) + PZ(y1)) / 2)), M_INSERT, bevel=0.0003)
    # Ambidextrous safety: the grey disc and its lever, in the pocket on both sides.
    sc = P(898, 277)
    for s in (-1, 1):
        y = s * (FHW - 0.0008)
        disc = hs.cyl_y(f"safety_disc{s}", 0.0038, 0.0016, (sc[0], y + s * 0.0006, sc[1]), verts=40)
        finish(disc, M_GREY, bevel=0.0004)
        lv = hs.side_profile(f"safety_lever{s}", [tuple(map(float, p)) for p in f2.chaikin(traced(
            [(890, 266), (962, 241), (980, 247), (982, 258), (968, 266), (905, 292)]), 2)], 0.0016,
            y=y + s * 0.0009)
        finish(lv, M_GREY, bevel=0.0004, angle=30)
        for i in range(6):
            rib = hs.box(f"safety_rib{s}{i}", (0.0005, 0.0004, 0.0028), (0, 0, 0))
            px = 930 + i * 7
            rib.location = (PX(px), y + s * 0.00185, PZ(256 + i * 0.5))
            rib.rotation_euler = (0, math.radians(-19), 0)
            finish(rib, M_GREY, bevel=0.0001)
        finish(hs.cyl_y(f"safety_pin{s}", 0.0017, 0.0010, (PX(974), y + s * 0.0004, PZ(301)), verts=20), M_STEEL,
               bevel=0.0002)
    # Pins (flush steel heads, both sides).
    for (px, py), r in PINS:
        x, z = P(px, py)
        yw = frame_surface_y(x, z)
        finish(hs.cyl_y(f"pin{px}", r / S * 0.8, 2 * yw + 0.0003, (x, 0.0, z), verts=24), M_STEEL, bevel=0.0002)
    # Magazine release, grey, both sides behind the trigger guard.
    rel = [(742, 462), (800, 469), (812, 494), (806, 510), (742, 500)]
    for s in (-1, 1):
        xm, zm = P(776, 486)
        yw = frame_surface_y(xm, zm)
        finish(hs.side_profile(f"mag_release{s}", [tuple(map(float, p)) for p in f2.chaikin(traced(rel), 2)], 0.0024,
                               y=s * (yw + 0.0006)), M_GREY, bevel=0.0005, angle=30)
    # Slide stop (left side only, above the trigger), as on the gun.
    finish(hs.side_profile("slide_stop", [tuple(map(float, p)) for p in f2.chaikin(traced(
        [(780, 244), (850, 244), (858, 252), (852, 262), (790, 262), (776, 256)]), 2)], 0.0016,
        y=FHW + 0.0007), M_STEEL, bevel=0.0004, angle=30)
    # FN medallion in the smooth band, both sides.
    lx, lz = P(574.5, 607)
    for s in (-1, 1):
        yw = frame_surface_y(lx, lz)
        ring = hs.cyl_y(f"logo{s}", 1.0, 0.0006, (0.0, 0.0, 0.0), verts=48)
        ring.scale = (0.0066, 1.0, 0.0039)
        ring.location = (lx, s * (yw - 0.0001), lz)
        bpy.ops.object.select_all(action="DESELECT")
        ring.select_set(True)
        bpy.context.view_layer.objects.active = ring
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
        finish(ring, M_LOGO, bevel=0.0002)
        if hs.D["text"]:
            rot = (PI / 2, 0, 0) if s < 0 else (PI / 2, 0, PI)
            t = text(f"logo_fn{s}", "FN", 0.0052, (lx, s * (yw + 0.0003), lz - 0.0018), rot, M_MARK_FRAME,
                     extrude=0.0001)
            if t:
                t.data.align_x = "CENTER"
    if hs.D["text"]:
        text("mark_fnh", "FNH USA", 0.0029, (PX(624), -FHW - 0.00005, PZ(281)), (PI / 2, 0, 0), M_MARK_FRAME)
        text("mark_city", "FREDERICKSBURG, VA", 0.0020, (PX(607), -FHW - 0.00005, PZ(298)), (PI / 2, 0, 0),
             M_MARK_FRAME)
    # Fire-Control Link readout (right, behind the safety pocket) and the palm contact pads.
    finish(hs.box("fcl_readout", (PX(832) - PX(745), 0.0010, 0.0034), ((PX(745) + PX(832)) / 2, -FHW - 0.0003,
                                                                       PZ(263))), M_GLASS, bevel=0.0002)
    for i, w in enumerate((0.0030, 0.0050, 0.0020, 0.0040)):
        x = PX(748) + 0.0008 + i * 0.0040 + w / 2
        finish(hs.box(f"fcl_seg{i}", (w, 0.0003, 0.0009), (x, -FHW - 0.0009, PZ(259.5))), M_AMBER, bevel=0)
    finish(hs.box("fcl_bar", (0.011, 0.0003, 0.0005), (PX(752) + 0.0055, -FHW - 0.0009, PZ(267))), M_AMBER, bevel=0)
    for i, py in enumerate((540, 610, 680)):
        z = PZ(py)
        xs = np.linspace(PX(400), PX(560), 1601)
        xb = float(xs[int(np.argmax(FRAME_F.sample(xs, np.full_like(xs, z)) < 0))])
        pad = hs.box(f"palm_pad{i}", (0.0012, 0.0085, 0.0062), (0, 0, 0))
        pad.location = (xb + 0.0004, 0.0, z)
        pad.rotation_euler = (0, math.radians(-12.5), 0)
        finish(pad, M_PAD, bevel=0.0003)


# ---------------------------------------------------------------- suppressor
def build_suppressor():
    finish(hs.cyl_x("thread", 0.0058, MUZZLE_X, CAN_X0 + 0.004, verts=32), M_BARREL, bevel=0.0001)
    # One continuous shell. Turn both joints and the two chamfers into
    # the low mesh too, so the cap edges catch the light in silhouette.
    prof = [(CAN_X0 + x * .001, CAN_R - inset * .001) for x, inset in (
        (0, 1.6), (1.2, 0), (17.9, 0), (18.45, .58), (19.2, .58), (19.75, 0),
        (159.2, 0), (159.65, .5), (160.3, .5), (160.75, 0), (174.4, 0), (176, 1.8))]
    tube = hs.lathe_x("can", prof, verts=64)
    hs.cut(tube, hs.cyl_x("can_bore", 0.0033, CAN_X1 - 0.02, CAN_X1 + 0.01, verts=24))
    finish(tube, M_CAN, bevel=0.0)
    # Fine grooves in the rear collar project onto the uninterrupted low ring.
    for i in range(10 if hs.D["text"] else 0):
        x = CAN_X0 + 0.0045 + i * 0.0012
        finish(hs.lathe_x(f"knurl{i}", [(x, CAN_R - 0.0001), (x + 0.0004, CAN_R + 0.00035), (x + 0.0008, CAN_R - 0.0001)],
                          verts=64), M_CAN, bevel=0)
    finish(hs.cyl_x("can_bore_dark", 0.0032, CAN_X1 - 0.02, CAN_X1 - 0.001, verts=24), M_BORE, bevel=0)
    if hs.D["text"]:
        text("mark_can", "5.7x28  //  SR-57S", 0.0026, (CAN_X0 + 0.030, -CAN_R - 0.00003, -0.0012), (PI / 2, 0, 0),
             M_MARK)


# ---------------------------------------------------------------- magazine
def build_magazine():
    part("magazine")
    base = profile("mag_base", TRACE["parts"]["baseplate"], 0.0270, smooth=1)
    finish(base, M_MAG, bevel=0.0016, segments=3, angle=30)
    body = hs.side_profile("mag_body", [tuple(map(float, p)) for p in mag_poly(0.0012)], 2 * MAG_HW - 0.0006)
    finish(body, M_MAG, bevel=0.0010, angle=30)
    # The top round: 5.7x28 (bottlenecked, the blue-tipped SS197), lying along the bore.
    fx, tz = P(mag_front_px(MAG_TOP_PY) - 2.0, MAG_TOP_PY)
    x0 = fx - 0.0412
    case = hs.lathe_x("round_case", [(x0, 0.0039), (x0 + 0.0215, 0.0039), (x0 + 0.0235, 0.0032), (x0 + 0.0288, 0.0029)],
                      verts=24)
    case.location.z = tz - 0.0042
    finish(case, M_BRASS, bevel=0.0001)
    bullet = hs.lathe_x("round_bullet", [(x0 + 0.0285, 0.0028), (x0 + 0.0340, 0.0027), (x0 + 0.0385, 0.0016),
                                          (x0 + 0.0405, 0.0004)], verts=24)
    bullet.location.z = tz - 0.0042
    finish(bullet, M_TIP, bevel=0)
    part("body")


# ---------------------------------------------------------------- build / split / export
def build(detail, name):
    hs.set_detail(detail)
    PART_OF.clear()
    part("body")
    fast = args.fast
    if detail is hs.HIGH:
        frame = frame_mesh("frame_high", 0.0005 if fast else 0.00025)
        slide = slide_mesh("slide_high", 0.0005 if fast else 0.00022)
    else:
        frame = low_sculpt(frame_mesh, "frame_low", 0.0007, 4800)
        slide = low_sculpt(slide_mesh, "slide_low", 0.0006, 2300)
    hs.PARTS.extend([frame, slide])
    PART_OF[slide.name] = "slide"
    build_slide_parts()
    build_frame_parts()
    build_suppressor()
    build_magazine()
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
    if detail is not hs.HIGH:
        bpy.ops.object.select_all(action="DESELECT")
        joined.select_set(True)
        bpy.context.view_layer.objects.active = joined
        bpy.ops.mesh.customdata_custom_splitnormals_clear()
        joined.data.shade_smooth()
        joined.data.set_sharp_from_angle(angle=math.radians(35.0))
        wn = joined.modifiers.new("wnormal", "WEIGHTED_NORMAL")
        wn.mode = "FACE_AREA"
        wn.weight = 100
        wn.keep_sharp = True
        bpy.ops.object.convert(target="MESH")
    print(f"pistol_57 {detail['name']}: {bakeutil.tri_count(joined)} tris")
    return joined


EXPLODE = {"body": 0.0, "slide": 0.25, "magazine": -0.25}


def explode(ob, sign):
    """Moves the slide and magazine apart along Y (and back), so the bake never picks up a
    neighbouring part's surface."""
    me = ob.data
    pid = np.empty(len(me.polygons), np.int32)
    me.attributes["part_id"].data.foreach_get("value", pid)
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
    objs = []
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
        objs.append(ob)
        print(f"pistol_57: part {pname}: {bakeutil.tri_count(ob)} tris")
    bpy.data.objects.remove(low)
    glass = [(u * .001035, SIGHT_Z + (v - 24) * .00104) for u, v in WINDOW]
    objs.append(hs.reflex_lens(objs[PART_IDS["slide"]], glass, -.0628, .135, (.024, .166, .115)))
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
    tc = nt.nodes.new("ShaderNodeTexCoord")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    nt.links.new(tc.outputs["Generated"], sep.inputs["Vector"])
    nt.links.new(sep.outputs["Z"], ramp.inputs["Fac"])
    ramp.color_ramp.elements[0].position = 0.45
    ramp.color_ramp.elements[0].color = (0.006, 0.006, 0.007, 1)
    ramp.color_ramp.elements[1].position = 0.62
    ramp.color_ramp.elements[1].color = (0.12, 0.125, 0.135, 1)
    nt.links.new(ramp.outputs["Color"], nt.nodes["Background"].inputs["Color"])
    scene.world = world
    floor = hs.link(bpy.data.objects.new("floor", bpy.data.meshes.new("floor")))
    bm = bmesh.new()
    bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=2.0)
    bm.to_mesh(floor.data)
    bm.free()
    floor.location = (0.05, 0, -0.14)
    floor.data.materials.append(mat("floor", (0.008, 0.0085, 0.009), 0.5, 0.0))

    def area(name, loc, energy, size, color=(1, 1, 1), aim=(0.04, 0, -0.04), sy=None):
        ld = bpy.data.lights.new(name, "AREA")
        ld.energy, ld.color = energy, color
        ld.shape = "RECTANGLE"
        ld.size = size
        ld.size_y = sy or size
        ob = hs.link(bpy.data.objects.new(name, ld))
        ob.location = loc
        ob.rotation_euler = (V(aim) - V(loc)).to_track_quat("-Z", "Y").to_euler()

    area("key", (-0.25, -0.6, 0.55), 12, 0.7, sy=0.35)
    area("strip", (0.08, -0.05, 0.6), 7, 1.0, sy=0.1)
    area("fill", (0.6, -0.55, -0.05), 2.2, 0.8, (0.75, 0.85, 1.0))
    area("rim", (0.3, 0.6, 0.35), 8, 0.5, (1.0, 0.82, 0.62))
    area("kick", (-0.6, 0.2, 0.1), 3, 0.6)
    area("left", (-0.1, 0.65, 0.2), 6, 0.8)
    cam = hs.link(bpy.data.objects.new("cam", bpy.data.cameras.new("cam")))
    scene.camera = cam
    return cam


def shoot(cam, path, loc, target, lens=50, fstop=0.0):
    d = cam.data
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
    print(f"pistol_57: rendered {path}")


SHOTS = {
    "side": ((0.085, -1.15, -0.04), (0.085, 0, -0.04), 85, 0.0),
    "left": ((0.085, 1.15, -0.04), (0.085, 0, -0.04), 85, 0.0),
    "beauty": ((0.36, -0.42, 0.16), (0.03, 0, -0.04), 50, 5.6),
    "detail": ((-0.22, -0.24, 0.10), (-0.03, 0, -0.02), 80, 5.6),
    "top": ((-0.30, 0.09, 0.13), (0.06, 0, 0.0), 40, 8.0),
    "rear": ((-0.32, -0.06, 0.04), (0.10, 0.0, 0.012), 45, 11.0),
    "grip": ((-0.06, -0.30, -0.10), (-0.07, 0, -0.08), 70, 5.6),
}


def render_previews(stem):
    cam = setup_render(args.samples, args.res)
    for name in args.shots.split(","):
        loc, target, lens, fstop = SHOTS[name]
        shoot(cam, f"{stem}_{name}.png", loc, target, lens=lens, fstop=fstop)


def render_overlay(path):
    """Orthographic right view at the photo's scale; with --photo, its outline drawn over the photo."""
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 2
    scene.cycles.use_denoising = False
    scene.render.film_transparent = True
    Wd, Hd = TRACE["image"]
    scene.render.resolution_x, scene.render.resolution_y = Wd, Hd
    scene.view_settings.view_transform = "Standard"
    cam = hs.link(bpy.data.objects.new("cam", bpy.data.cameras.new("cam")))
    scene.camera = cam
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = Wd / S
    cx, cz = P(Wd / 2, Hd / 2)
    cam.location = (cx, -1.0, cz)
    cam.rotation_euler = (V((cx, 0, cz)) - V((cx, -1.0, cz))).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    print(f"pistol_57: overlay render {path}")
    if not args.photo:
        return
    img = bpy.data.images.load(path)
    a = np.array(img.pixels[:], dtype=np.float32).reshape(Hd, Wd, 4)[::-1, :, 3]
    photo = bpy.data.images.load(os.path.abspath(args.photo))
    pw, ph = photo.size
    pp = np.array(photo.pixels[:], dtype=np.float32).reshape(ph, pw, photo.channels)[::-1, :, :3]
    pp = pp[:Hd, :Wd]
    m = a > 0.5
    edge = m & ~(np.roll(m, 1, 0) & np.roll(m, -1, 0) & np.roll(m, 1, 1) & np.roll(m, -1, 1))
    out = pp.copy()
    out[m] = out[m] * 0.75 + np.array([0.0, 0.25, 0.35]) * 0.25
    out[edge] = (1.0, 0.0, 0.0)
    res = bpy.data.images.new("overlay", Wd, Hd, alpha=True)
    rgba = np.concatenate([out, np.ones((Hd, Wd, 1), np.float32)], axis=2)[::-1]
    res.pixels = rgba.ravel().tolist()
    res.filepath_raw = path
    res.file_format = "PNG"
    res.save()
    print(f"pistol_57: overlay over the photo {path}")


def print_data():
    print(f"sight line z (reflex centre): {SIGHT_Z:.4f}")
    print(f"slide top z: {Z_TOP:.4f}, slide {SLIDE_X0:.4f} .. {MUZZLE_X:.4f}")
    print(f"suppressor muzzle x: {CAN_X1:.4f}")
    print(f"ejection port: x {PX(PORT[0]):.4f} .. {PX(PORT[1]):.4f}, bottom z {PZ(PORT[2]):.4f}")
    print(f"grip bottom z: {PZ(878):.4f}")


# ---------------------------------------------------------------- run
if args.fast:
    args.samples = min(args.samples, 24)
if args.print_data:
    print_data()
elif args.out:
    high = build(hs.HIGH, "pistol_57_high")
    low = build(hs.LOW, "pistol_57_low")
    bakeutil.clean_low(low, tolerance=1.e-6)
    # The slide and sights get the most texels (always in view), then the grip.
    bakeutil.unwrap(low, boost={M_COVER.name: 1.7, M_SLIDE.name: 1.7, M_STEEL.name: 1.5, M_MARK.name: 1.6,
                                M_GRIP.name: 1.2, M_FRAME.name: 1.1, M_AMBER.name: 1.2, M_GREY.name: 1.3,
                                M_MARK_FRAME.name: 1.4, M_CAN.name: 1.04, M_MAG.name: 0.6, M_BRASS.name: 0.6},
                    angle_deg=35.0, margin=.0018,
                    closeup=lambda p, n, m: 1.75 if p.x < -.054 and p.z > .010 else 1.)
    tex_dir = os.path.join(os.path.dirname(os.path.abspath(args.out)), "textures")
    explode(high, 1)
    explode(low, 1)
    tex = bakeutil.bake_finished(high, low, MATERIALS, args.tex, tex_dir, "pistol_57",
                                 os.path.join(HERE, "finish.py"), args.maps, spread=EXPLODE.values(),
                                 cage=0.0010, ray=0.004)
    bpy.data.objects.remove(high)
    explode(low, -1)
    bakeutil.apply_baked_material(low, tex, "pistol_57", emission_strength=4.0)
    export(split_parts(low), args.out)
    # The Fire-Control Link rear plate samples the finished atlas.
    sys.path.insert(0, HERE)
    import sight_kit
    sight_kit.fit(args.out)
    print(f"pistol_57: exported {args.out}")
    if args.preview:
        for ob in list(bpy.data.objects):
            bpy.data.objects.remove(ob)
        g = bpy.data.node_groups.get("glTF Material Output")
        if g:
            bpy.data.node_groups.remove(g)
        bpy.ops.import_scene.gltf(filepath=args.out)
        render_previews(args.preview.rsplit(".", 1)[0])
elif args.preview or args.overlay:
    build(hs.HIGH, "pistol_57_high")
    if args.overlay:
        render_overlay(args.overlay)
    else:
        render_previews(args.preview.rsplit(".", 1)[0])
