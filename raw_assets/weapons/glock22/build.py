"""Glock 22 Gen 4: .40 S&W, with a dropped-in auto sear ("switch") and a 22-round magazine,
traced from a photo of a real Gen 4 Glock (owner, 2026-11-12; rebuilt 2026-12-03).

Third version. The owner (2026-12-03): "meticulously make new 3D models for the Glock pistol
and the 5.7 pistol using the same methods that you did for the AUG and the SPAS-12 ... an
actual sample photo of the firearm ... trace it out and make a super accurate detailed
model". The second version (2026-11-12) was built to Glock's published dimensions; its slide
came out 8 mm too tall and its grip, guard and sights were drawn by eye.

Traced, not guessed: every side outline is in pixels of a left-side photo of a real Gen 4
Glock 17 (UK MOD, OGL; the G22 is the same frame and, outside, the same 186.5 mm slide),
read off gridded crops by trace.py into outline.json and turned into metres here by `P()`.
Scale 7.53 px/mm (the slide); it gives Glock's 202 mm overall and 139 mm height.
The right side (the ejection port, the extractor, the frame's "MADE IN AUSTRIA" stamp) is
read from the MOD's right-side photo of the same model, scaled by the slide.
`--overlay out.png --photo <the photo>` renders an orthographic left view at the photo's
scale and draws its outline over the photo (docs/previews/glock22_overlay.png). Widths are
Glock's: a 25.5 mm slide, 32.5 mm over the slide stop.

As the photo shows it: the slide, 20.3 mm tall on its flat, with the Gen 4 bevels round the
nose and the top, seven V-grooves at the back, the rounded rear corner, the low U-notch rear
sight and the front post, the slide-stop notch with the stop's tip in it, the GLOCK box
logo, "22 Gen4", "AUSTRIA" and ".40" on the left, the port, the barrel hood and the
extractor on the right; the frame with the rounded nose of the dust cover and its rail
grooves and single cross slot, the squared trigger guard with the hooked front, the
trigger with its safety blade, the recessed slide lock with its ribbed tab, the slide stop
with its serrated tab, three pins, the Gen 4 magazine catch, the beavertail, the grip with
its three finger grooves, the backstrap's seam and hump, the RTF stipple, the GLOCK logo low
on the grip, the flared magazine well.

Kept for the game (design §4.5a): the switch (a machined back plate with the sear block and
a selector lever past the right side, in place of the slide's cover plate), the 22-round
magazine sticking out 40 mm below the grip, tritium night sights. The grip lies on the
shared pistol hands' grip line (raw_assets/characters/fp_arms; the photo's grip is raked
20.9 deg, the hands' 19.9), matched at the middle of the hand.

Moving parts (glTF nodes): body, slide (sights, extractor, the switch), magazine (with the
top round). Axes: +X = muzzle, +Z = up, -Y = the gun's RIGHT side. Origin = bore axis.

Run:
  tools/blender.sh raw_assets/weapons/glock22/build.py --out assets/weapons/glock22/glock22.gltf --tex 4096 \\
      --preview docs/previews/glock22.png
  Fast look at the HIGH model (no bake): --preview /tmp/g22.png [--shots side,beauty] [--fast]
  Photo match: --overlay /tmp/g22_overlay.png --photo "GLOCK_17_Gen_4_Pistol_MOD_45160305.jpg"
  Numbers for data/weapons/glock22.tres: --print-data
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
ap.add_argument("--emission-size", type=int, default=512)
ap.add_argument("--preview", default="", help="preview stem; renders <stem>_<shot>.png")
ap.add_argument("--shots", default="side,left,beauty,rear,detail,under", help="which preview shots")
ap.add_argument("--samples", type=int, default=96)
ap.add_argument("--res", default="1600x900")
ap.add_argument("--fast", action="store_true", help="coarse sculpts and few samples (shape checks)")
ap.add_argument("--overlay", default="", help="render the photo-scale left view to this png")
ap.add_argument("--photo", default="", help="the reference photo (outline drawn over it)")
ap.add_argument("--print-data", action="store_true", help="print the WeaponData numbers and quit")
args = ap.parse_args(argv)

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
V = Vector
mat = hs.material
F32 = np.float32
PI = math.pi


# ---------------------------------------------------------------- materials
def rtf_polymer(name, base, rough):
    """Gen 4 'rough textured frame': a field of small square pyramids. Chebychev voronoi in 2D
    (square, slightly irregular cells) projected three ways and blended by the surface normal,
    so the pattern is even on the sides, front strap and backstrap alike."""
    m = mat(name, base, rough, 0.0)  # no edge wear: the sculpted mesh is too fine for a pointiness mask
    nt = m.node_tree
    N, L = nt.nodes, nt.links
    bsdf = N["Principled BSDF"]
    tc = N.new("ShaderNodeTexCoord")
    sep = N.new("ShaderNodeSeparateXYZ")
    L.new(tc.outputs["Object"], sep.inputs["Vector"])
    geo = N.new("ShaderNodeNewGeometry")
    nsep = N.new("ShaderNodeSeparateXYZ")
    L.new(geo.outputs["Normal"], nsep.inputs["Vector"])

    def proj(a, b):
        comb = N.new("ShaderNodeCombineXYZ")
        L.new(sep.outputs[a], comb.inputs["X"])
        L.new(sep.outputs[b], comb.inputs["Y"])
        vor = N.new("ShaderNodeTexVoronoi")
        vor.voronoi_dimensions = "2D"
        vor.distance = "CHEBYCHEV"
        vor.inputs["Scale"].default_value = 900.0
        vor.inputs["Randomness"].default_value = 0.2
        L.new(comb.outputs["Vector"], vor.inputs["Vector"])
        return vor.outputs["Distance"]

    def weight(axis):
        p = N.new("ShaderNodeMath")
        p.operation = "POWER"
        ab = N.new("ShaderNodeMath")
        ab.operation = "ABSOLUTE"
        L.new(nsep.outputs[axis], ab.inputs[0])
        L.new(ab.outputs[0], p.inputs[0])
        p.inputs[1].default_value = 4.0
        return p.outputs[0]

    total = None
    wsum = None
    for axis, (a, b) in (("X", ("Y", "Z")), ("Y", ("X", "Z")), ("Z", ("X", "Y"))):
        w = weight(axis)
        mul = N.new("ShaderNodeMath")
        mul.operation = "MULTIPLY"
        L.new(proj(a, b), mul.inputs[0])
        L.new(w, mul.inputs[1])
        if total is None:
            total, wsum = mul.outputs[0], w
            continue
        add = N.new("ShaderNodeMath")
        add.operation = "ADD"
        L.new(total, add.inputs[0])
        L.new(mul.outputs[0], add.inputs[1])
        total = add.outputs[0]
        addw = N.new("ShaderNodeMath")
        addw.operation = "ADD"
        L.new(wsum, addw.inputs[0])
        L.new(w, addw.inputs[1])
        wsum = addw.outputs[0]
    div = N.new("ShaderNodeMath")
    div.operation = "DIVIDE"
    L.new(total, div.inputs[0])
    L.new(wsum, div.inputs[1])
    inv = N.new("ShaderNodeMath")
    inv.operation = "SUBTRACT"
    inv.inputs[0].default_value = 1.0
    L.new(div.outputs[0], inv.inputs[1])
    bump = N.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.45
    bump.inputs["Distance"].default_value = 0.00025
    L.new(inv.outputs[0], bump.inputs["Height"])
    noise = N.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = 3200.0
    bump2 = N.new("ShaderNodeBump")
    bump2.inputs["Strength"].default_value = 0.25
    bump2.inputs["Distance"].default_value = 0.0001
    L.new(noise.outputs["Fac"], bump2.inputs["Height"])
    L.new(bump2.outputs["Normal"], bump.inputs["Normal"])
    L.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    return m


POLY = (0.020, 0.020, 0.021)
POLY_WEAR = (0.06, 0.06, 0.062)
# Glock's nitrided slide: near-black, a faint metallic sheen, edges worn to grey steel.
M_SLIDE = mat("slide_nitride", (0.030, 0.030, 0.032), 0.42, 0.75, wear=(0.38, 0.38, 0.39), wear_rough=0.26,
              brushed=0.04, bump_scale=1100, bump_strength=0.035)
M_FRAME = mat("frame_polymer", POLY, 0.6, 0.0, bump_scale=2200, bump_strength=0.08)
M_GRIP = rtf_polymer("grip_rtf", POLY, 0.84)
M_STEEL = mat("steel_dark", (0.05, 0.05, 0.053), 0.34, 1.0, wear=(0.42, 0.42, 0.44), wear_rough=0.22)
M_BARREL = mat("barrel_nitride", (0.055, 0.055, 0.058), 0.5, 1.0, wear=(0.42, 0.42, 0.43), wear_rough=0.26)
M_BRIGHT = mat("crown_bright", (0.55, 0.55, 0.56), 0.18, 1.0)
M_BORE = mat("bore_dark", (0.012, 0.012, 0.013), 0.45, 1.0)
M_SWITCH = mat("switch_black", (0.032, 0.033, 0.037), 0.36, 0.9, wear=(0.62, 0.62, 0.64), wear_rough=0.2)
M_WHITE = mat("sight_white", (0.78, 0.78, 0.74), 0.5, 0.0)
M_TRITIUM = mat("tritium", (0.3, 1.0, 0.35), 0.4, 0.0, emission=((0.3, 1.0, 0.32), 6.0))
M_MARK = mat("engraving", (0.30, 0.30, 0.31), 0.55, 0.85)
M_LOGO = mat("logo_polymer", (0.05, 0.05, 0.052), 0.5, 0.0)
M_MAG = mat("mag_polymer", (0.022, 0.022, 0.023), 0.5, 0.0, wear=POLY_WEAR, wear_rough=0.55,
            bump_scale=2400, bump_strength=0.06)
M_BRASS = mat("brass", (0.62, 0.42, 0.16), 0.25, 1.0)
M_COPPER = mat("copper_jacket", (0.66, 0.33, 0.20), 0.3, 1.0)
MATERIALS = [M_SLIDE, M_FRAME, M_GRIP, M_STEEL, M_BARREL, M_BRIGHT, M_BORE, M_SWITCH, M_WHITE, M_TRITIUM,
             M_MARK, M_LOGO, M_MAG, M_BRASS, M_COPPER]

M_STOP = mat("stop_steel", (0.32, 0.32, 0.33), 0.3, 1.0, brushed=0.06)
MATERIALS.append(M_STOP)

# ---------------------------------------------------------------- the trace
# outline.json: trace.py's outlines, in pixels of "GLOCK 17 Gen 4 Pistol MOD 45160305.jpg"
# (UK MOD, OGL v1.0), a left-side photo (muzzle left), 1920 x 1522. X0_PX puts the grip on
# the shared hands' grip line: the photo's grip centre line at the middle of the hand
# (z = -94 mm) lands on it.
TRACE = json.load(open(os.path.join(HERE, "outline.json")))
S = TRACE["px_per_mm"] * 1000.0      # px per metre
X0_PX = 913.6                        # gun x = 0
BORE_PY = 368.5                      # the bore: 9.5 mm under the slide top (the barrel hood is the top of the port)


def P(px, py):
    """Photo pixel -> (x, z) metres, weapon space (left-side photo: +x to the left)."""
    return ((X0_PX - px) / S, (BORE_PY - py) / S)


def PX(px):
    return (X0_PX - px) / S


def PZ(py):
    return (BORE_PY - py) / S


def traced(pts):
    return [P(*p) for p in pts]


# ---------------------------------------------------------------- dimensions
SH = 0.01275                  # slide half width (25.5 mm)
FHW = 0.0119                  # frame under the slide
GHW = 0.0150                  # grip
GUARD_HW = 0.0050
X0, X1 = PX(1575.0), PX(171.0)            # slide rear / muzzle face (186.5 mm)
ZT, ZB = PZ(297.0), PZ(TRACE["parting"])  # slide top / bottom
SIGHT_Z = PZ(275.0)                       # front post top: the sight line
PORT_X0, PORT_X1 = X0 + 0.0573, X0 + 0.0838   # ejection port (right-side photo, scaled by the slide)
PORT_Z = ZT - 0.0095
GT = np.array((-0.054, 0.0, -0.050))          # the hands' grip line
_ax = np.array((-0.029, 0.0, -0.080))
AX = _ax / np.linalg.norm(_ax)                # down the grip
FW = np.array((-AX[2], 0.0, AX[0]))           # toward the front strap
GRIP_BOT = PZ(1243.0)                          # the frame's bottom (the magazine well's mouth)
MAG_DROP = 0.040                              # the 22-round magazine sticks out this far
LOW_SHARP_DEG = 35.0

# Regions and lines read off the photo (pixels).
GRIP_ZONE = [(1060, 600), (1560, 556), (1640, 500), (1720, 500), (1720, 1300), (1060, 1300)]
GUARD_LINE = [(1045, 786), (1000, 786), (900, 782), (800, 778), (742, 770), (729, 740), (729, 680), (735, 622)]
BACKSTRAP_SEAM = [(1433, 667), (1458, 765), (1500, 890), (1542, 1015), (1583, 1140), (1608, 1215)]
RTF = [(1150, 725), (1300, 700), (1440, 650), (1500, 650), (1720, 1185), (1190, 1185)]
LOCK_RECESS = [(790, 468), (870, 462), (892, 500), (880, 556), (800, 560), (778, 520)]
SERRATIONS = [1264, 1302, 1340, 1378, 1416, 1454, 1492]
SERR_TOP = 310.0
NOTCH = (798, 871)            # the slide-stop notch in the slide's lower left edge
PINS = [((969, 479), 0.0015), ((956, 537), 0.0019), ((1433, 661), 0.0015)]
MAG_CATCH = [(1128, 694), (1200, 666), (1212, 726), (1144, 747)]
GRIP_LOGO = (1480, 1052)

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
    """World point at distance h down the grip line, u toward the front strap, v to the LEFT (+Y)."""
    p = GT + AX * h + FW * u
    return V((float(p[0]), float(v), float(p[2])))


def joined_cutter(name, obs):
    """Joins helper solids into one boolean cutter (keeps one modifier per cut)."""
    bpy.ops.object.select_all(action="DESELECT")
    for ob in obs:
        ob.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    bpy.ops.object.join()
    ob = bpy.context.active_object
    ob.name = name
    return ob


def rounded_rect_yz(name, y0, y1, z0, z1, r, x0, x1, seg=6):
    """Rounded rectangle (rear view) extruded along X."""
    pts = []
    for cy, cz, a0 in ((y1 - r, z1 - r, 0), (y0 + r, z1 - r, 90), (y0 + r, z0 + r, 180), (y1 - r, z0 + r, 270)):
        for i in range(seg + 1):
            a = math.radians(a0 + 90 * i / seg)
            pts.append((cy + r * math.cos(a), cz + r * math.sin(a)))
    return hs.section(name, pts, x0, x1)


def profile(name, pts_px, width, y=0.0, smooth=1):
    xz = f2.chaikin(traced(pts_px), smooth) if smooth else traced(pts_px)
    # Fewer points on the game model (the bake carries the curve): 0.12 mm off the outline at most.
    xz = f2.simplify(xz, 0.00003 if hs.D["name"] == "high" else 0.00012)
    return hs.side_profile(name, [tuple(map(float, p)) for p in xz], width, y=y)


# ---------------------------------------------------------------- 2D fields (built once)
print("glock22: building the traced outline fields")
FRAME_F = f2.Field2D(traced(TRACE["parts"]["frame"]), holes=[traced(TRACE["guard_opening"])], res=0.0001)
SLIDE_F = f2.Field2D(traced(TRACE["parts"]["slide"]), res=0.0001)
GRIP_F = f2.Field2D(traced(GRIP_ZONE), res=0.0004, pad=0.012)
GUARD_F = f2.Field2D(traced(GUARD_LINE), res=0.0002, pad=0.008, kind="line")
SEAM_F = f2.Field2D(f2.chaikin(traced(BACKSTRAP_SEAM), 2, closed=False), res=0.0001, pad=0.002, kind="line")
LOCK_F = f2.Field2D(f2.chaikin(traced(LOCK_RECESS), 2), res=0.0001, pad=0.003)
RTF_P = np.asarray(traced(RTF))


class FnPrim(sdf.Prim):
    def __init__(self, lo, hi, f):
        self.lo, self.hi, self.f = np.asarray(lo, float), np.asarray(hi, float), f

    def aabb(self):
        return self.lo, self.hi

    def __call__(self, x, y, z):
        return self.f(x, y, z)


def groove_op(field, width, depth, surface_hw):
    """A fine groove along a traced line, pressed into both side faces."""
    def f(F, x, y, z):
        d = field.sample(x, z)
        hw = surface_hw(x, z)
        tube = np.sqrt(d * d + np.maximum(hw - F32(depth) - np.abs(y), 0) ** 2) - F32(width)
        cut = np.maximum(d - F32(width), hw - F32(depth) - np.abs(y))
        return np.maximum(F, -np.minimum(tube, cut))
    return f


# ---------------------------------------------------------------- frame: the traced outline, sculpted
def frame_hw(x, z):
    """Half width: 23.8 mm under the slide, a 30 mm grip, a 10 mm guard bar."""
    g = f2.ss(0.0040, -0.0040, GRIP_F.sample(x, z))
    hw = F32(FHW) + F32(GHW - FHW) * g
    # The magazine well flares 0.6 mm at its mouth.
    hw = hw + F32(0.0006) * f2.ss(GRIP_BOT + 0.008, GRIP_BOT, z) * g
    gu = f2.ss(0.0050, 0.0034, GUARD_F.sample(x, z)) * f2.ss(PZ(585), PZ(600), z) * (1 - g)
    return hw + (F32(GUARD_HW) - hw) * gu, g


def frame_f(x, y, z):
    d2 = FRAME_F.sample(x, z)
    hw, g = frame_hw(x, z)
    r = F32(0.0016) + F32(0.0026) * g
    return f2.rinter(d2, np.abs(y) - hw, r)


FRAME_LO = (PX(1700), -0.018, PZ(1250))
FRAME_HI = (PX(165), 0.018, PZ(445))


def mag_axis_frame():
    """The magazine's centre line: along the grip, through the photo's floor plate."""
    bp = np.asarray(TRACE["parts"]["baseplate"])
    cx, cz = P(float((bp[:, 0].min() + bp[:, 0].max()) / 2), float(bp[:, 1].min()))
    d = np.array((cx, 0.0, cz)) - GT
    return float(d @ AX), float(d @ FW)


MAG_H_MOUTH, MAG_U = mag_axis_frame()     # h of the well's mouth, u of the magazine's centre
MAG_U += 0.0055                           # the plate's region runs past its rear lip: the photo's plate centre
MAG_HD, MAG_HW = 0.0168, 0.0112           # body: 33.6 x 22.4 mm (.40 double stack)


def magwell_f(x, y, z):
    dx, dz = x - F32(GT[0]), z - F32(GT[2])
    h = dx * F32(AX[0]) + dz * F32(AX[2])
    u = dx * F32(FW[0]) + dz * F32(FW[2])
    fl = np.maximum(h - F32(MAG_H_MOUTH - 0.006), 0) * F32(0.6)
    # The flare opens forward and to the sides; the backstrap's heel stays whole.
    du = u - F32(MAG_U)
    q = f2.rinter(np.where(du > 0, du - fl, -du) - F32(MAG_HD + 0.0006), np.abs(y) - F32(MAG_HW + 0.0006) - fl,
                  F32(0.0030))
    q = np.maximum(q, F32(MAG_H_MOUTH - 0.062) - h)
    # Walls at least 2.2 mm thick (the finger grooves' valleys), open only at the mouth.
    wall = np.minimum(FRAME_F.sample(x, z) + F32(0.0022), z - F32(GRIP_BOT + 0.0010))
    return np.maximum(q, wall)


def frame_model():
    m = sdf.Model()
    m.add(FnPrim(FRAME_LO, FRAME_HI, frame_f))
    hw_only = (lambda x, z: frame_hw(x, z)[0])
    # The rail grooves along both sides of the dust cover.
    for s in (-1, 1):
        m.sub(sdf.RoundBox(((PX(202) + PX(576)) / 2 + 0.003, s * FHW, PZ(508.5)),
                           ((PX(202) - PX(576)) / 2 + 0.003, 0.0014, 0.0017), r=0.0004))
    # The slide lock sits in a shallow oval recess on both sides.
    m.fn((PX(900), -0.02, PZ(570)), (PX(770), 0.02, PZ(455)),
         lambda F, x, y, z: np.maximum(F, -f2.rinter(LOCK_F.sample(x, z), F32(FHW - 0.0009) - np.abs(y),
                                                    F32(0.0003))))
    # Trigger slot.
    tx, _ = P(1015, 0)
    m.sub(sdf.RoundBox((tx, 0.0, PZ(600)), (0.0060, 0.0036, 0.0030), r=0.0008))
    # The channel the slide runs in (keeps the parting line dark), the spring's channel at the nose.
    m.sub(sdf.RoundBox(((PX(176) + PX(1580)) / 2, 0.0, ZB + 0.0002), ((PX(176) - PX(1580)) / 2, FHW - 0.0016,
                                                                    0.0012), r=0.0004))
    m.sub(sdf.RoundBox((PX(171), 0.0, -0.0093), (0.012, 0.0034, 0.0034), r=0.0033))
    # The magazine well.
    m.sub(FnPrim((PX(1720), -0.02, PZ(1280)), (PX(1100), 0.02, PZ(760)), magwell_f), k=0.0007)
    if hs.D["text"]:
        m.fn((PX(1640), -0.02, PZ(1230)), (PX(1420), 0.02, PZ(650)), groove_op(SEAM_F, 0.00035, 0.0003, hw_only))
    return m


def frame_mesh(name, h):
    lo = tuple(v + h * f for v, f in zip(FRAME_LO, (0.371, 0.413, 0.297)))
    grid = sdf.Grid(lo, FRAME_HI, h)
    print(f"glock22: sculpting the frame on {grid.shape} ({grid.size / 1e6:.1f} M cells)")
    F = frame_model().evaluate(grid)
    me = sdf.to_mesh(name, F, grid)
    del F
    ob = hs.link(bpy.data.objects.new(name, me))
    # Materials: smooth polymer, RTF texture on the grip's sides, front strap and backstrap.
    me.materials.append(M_FRAME)
    me.materials.append(M_GRIP)
    cen = np.empty(len(me.polygons) * 3, np.float32)
    me.polygons.foreach_get("center", cen)
    cen = cen.reshape(-1, 3)
    x, y, z = cen[:, 0], cen[:, 1], cen[:, 2]
    hw, g = frame_hw(x, z)
    side = np.abs(y) > hw - 0.0012
    in_rtf = f2.poly_sdf(x, z, RTF_P) < 0
    straps = (~side) & (g > 0.6) & (z < PZ(700)) & (z > PZ(1185))
    lx, lz = P(*GRIP_LOGO)
    logo = (np.abs(x - lx) < 0.0062) & (np.abs(z - lz) < 0.0038)
    tex = ((side & in_rtf) | straps) & ~logo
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
def slide_f(x, y, z):
    d2 = SLIDE_F.sample(x, z)
    ay = np.abs(y)
    f = f2.rinter(d2, ay - F32(SH), F32(0.0007))
    # Gen 4's top bevel: 45 degrees, 2.6 mm, softly rounded.
    ch = (ay + z - F32(SH + ZT - 0.0026)) * F32(math.sqrt(0.5))
    return f2.rinter(f, ch, F32(0.0006))


SLIDE_LO = (X0 - 0.003, -0.016, ZB - 0.002)
SLIDE_HI = (X1 + 0.003, 0.016, ZT + 0.002)


def slide_model():
    m = sdf.Model()
    m.add(FnPrim(SLIDE_LO, SLIDE_HI, slide_f))
    # Seven V-grooves at the back, both sides, from 1.7 mm under the top bevel to the bottom edge.
    hwg, dep = 0.00155, 0.0011
    ln = math.hypot(hwg, dep)

    def serr(F, x, y, z):
        ay = np.abs(y)
        v = None
        for c in SERRATIONS:
            xc = PX(c)
            vv = (np.abs(x - F32(xc)) * F32(dep) - (ay - F32(SH - dep)) * F32(hwg)) / F32(ln)
            v = vv if v is None else np.minimum(v, vv)
        g = np.maximum(v, z - F32(PZ(SERR_TOP)))
        return np.maximum(F, -g)
    m.fn((PX(1510), -0.02, ZB - 0.002), (PX(1245), 0.02, ZT + 0.002), serr)
    # Ejection port, right side and top, back to the breech face.
    m.sub(sdf.RoundBox(((PORT_X0 + PORT_X1) / 2, -0.0082, (PORT_Z + ZT + 0.006) / 2),
                       ((PORT_X1 - PORT_X0) / 2, 0.0098, (ZT + 0.006 - PORT_Z) / 2), r=0.0012), k=0.0004)
    # Muzzle and the recoil spring's hole under it.
    m.sub(sdf.RoundBox((X1, 0.0, 0.0), (0.014, 0.0072, 0.0072), r=0.0071))
    m.sub(sdf.RoundBox((X1, 0.0, -0.0093), (0.012, 0.0034, 0.0034), r=0.0033))
    # Slide-stop notch (lower left edge) and the channel underneath.
    n0, n1 = PX(NOTCH[1]), PX(NOTCH[0])
    m.sub(sdf.RoundBox(((n0 + n1) / 2, SH, ZB), ((n1 - n0) / 2, 0.0030, 0.0017), r=0.0004))
    m.sub(sdf.RoundBox(((X0 + X1) / 2, 0.0, ZB), ((X1 - X0) / 2 - 0.004, SH - 0.0020, 0.0022), r=0.0006))
    return m


def slide_mesh(name, h):
    lo = tuple(v + h * f for v, f in zip(SLIDE_LO, (0.371, 0.413, 0.297)))
    grid = sdf.Grid(lo, SLIDE_HI, h)
    print(f"glock22: sculpting the slide on {grid.shape} ({grid.size / 1e6:.1f} M cells)")
    F = slide_model().evaluate(grid)
    me = sdf.to_mesh(name, F, grid)
    del F
    ob = hs.link(bpy.data.objects.new(name, me))
    me.materials.append(M_SLIDE)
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
def build_slide_parts():
    part("slide")
    # Rear sight (traced): steel night sight with the U notch and two tritium dots in white rings.
    rear = profile("rear_sight", TRACE["parts"]["rear_sight"], 0.0170)
    rtop = PZ(266.0)
    rx = PX(1503.0)
    hs.cut(rear, hs.box("rear_notch", (0.03, 0.0034, 0.0040), (rx, 0.0, rtop)))
    hs.cut(rear, hs.cyl_x("rear_notch_u", 0.0017, rx - 0.02, rx + 0.02, verts=24, z=rtop - 0.0020))
    finish(rear, M_STEEL, bevel=0.0003, angle=30)
    rface = PX(1468.0)    # the face toward the shooter... the photo's rear sight runs 1468..1536
    for s in (-1, 1):
        finish(hs.cyl_x(f"rear_ring{s}", 0.0015, PX(1538) - 0.0003, PX(1538) + 0.0003, verts=24, y=s * 0.0048,
                        z=rtop - 0.0018), M_WHITE, bevel=0.0001)
        finish(hs.cyl_x(f"rear_vial{s}", 0.00080, PX(1538) - 0.0006, PX(1538) - 0.0001, verts=16, y=s * 0.0048,
                        z=rtop - 0.0018), M_TRITIUM, bevel=0)
    del rface
    # Front post (traced) with its dot facing the shooter.
    front = profile("front_sight", TRACE["parts"]["front_sight"], 0.0034)
    finish(front, M_STEEL, bevel=0.00025, angle=30)
    fs = np.asarray(TRACE["parts"]["front_sight"])
    fr = PX(float(fs[fs[:, 1] < 290, 0].max()))   # the post's rear face (the region also holds the slide top)
    finish(hs.cyl_x("front_ring", 0.00125, fr - 0.0004, fr + 0.0002, verts=24, z=SIGHT_Z - 0.0014), M_WHITE,
           bevel=0.0001)
    finish(hs.cyl_x("front_vial", 0.0007, fr - 0.0006, fr - 0.0001, verts=16, z=SIGHT_Z - 0.0014), M_TRITIUM, bevel=0)
    # Extractor (right side, at the port's rear wall) with its loaded-chamber bump.
    finish(hs.box("extractor", (0.0240, 0.0006, 0.0050), (PORT_X0 - 0.0105, -SH - 0.00005, ZT - 0.0080)), M_SLIDE,
           bevel=0.00025)
    finish(hs.box("extractor_lci", (0.0040, 0.0006, 0.0018), (PORT_X0 - 0.0010, -SH - 0.0003, ZT - 0.0080)), M_SLIDE,
           bevel=0.00025)
    # The switch: a machined back plate in place of the slide cover plate, the sear block on it
    # and the selector lever reaching out past the right side of the slide.
    zc = (ZT + ZB) / 2
    plate = rounded_rect_yz("switch_plate", -0.0080, 0.0080, zc - 0.0090, zc + 0.0090, 0.0018, X0 - 0.0026,
                            X0 + 0.0002)
    finish(plate, M_SWITCH, bevel=0.0004)
    blk = rounded_rect_yz("switch_block", -0.0042, 0.0058, zc - 0.0062, zc + 0.0048, 0.0012, X0 - 0.0046,
                          X0 - 0.0020)
    finish(blk, M_SWITCH, bevel=0.0004)
    lz = zc + 0.0040
    arm = hs.prism("switch_lever", [(X0 - 0.0062, -0.0030, lz - 0.0022), (X0 - 0.0062, -0.0030, lz + 0.0022),
                                    (X0 - 0.0062, -0.0172, lz + 0.0034), (X0 - 0.0062, -0.0192, lz + 0.0016),
                                    (X0 - 0.0062, -0.0172, lz - 0.0004)], (0.0024, 0, 0))
    finish(arm, M_SWITCH, bevel=0.0004, angle=25)
    for i in range(3):
        finish(hs.box(f"lever_rib{i}", (0.0030, 0.0005, 0.0030), (X0 - 0.0050, -0.0160 - i * 0.0011, lz + 0.0016)),
               M_SWITCH, bevel=0.0001)
    finish(hs.cyl_x("switch_pivot", 0.0021, X0 - 0.0072, X0 - 0.0060, verts=24, y=-0.0040, z=lz), M_STEEL,
           bevel=0.0003)
    finish(hs.box("pivot_slot", (0.0002, 0.0030, 0.0005), (X0 - 0.00722, -0.0040, lz)), M_BORE, bevel=0)
    for (yy, zz) in ((0.0058, zc + 0.0066), (0.0058, zc - 0.0066), (-0.0060, zc - 0.0066)):
        finish(hs.cyl_x(f"plate_screw{yy}{zz}", 0.0010, X0 - 0.0030, X0 - 0.0024, verts=12, y=yy, z=zz), M_STEEL,
               bevel=0.0001)
    # Markings as on the photo (left): the GLOCK box, "22 Gen4", "AUSTRIA", ".40"; the serial on the right.
    if hs.D["text"]:
        yl = SH + 0.00005
        rot_l = (PI / 2, 0, PI)
        bx0, bx1 = PX(270), PX(350)
        bz0, bz1 = PZ(416), PZ(352)
        frame_pts = [(bx0, bz0), (bx1, bz0), (bx1, bz1), (bx0, bz1)]
        for i, ((ax, az), (cx, cz)) in enumerate(zip(frame_pts, frame_pts[1:] + frame_pts[:1])):
            L = math.hypot(cx - ax, cz - az)
            bar = hs.box(f"logo_box{i}", (L if ax != cx else 0.0005, 0.0001, L if az != cz else 0.0005),
                         ((ax + cx) / 2, yl, (az + cz) / 2))
            finish(bar, M_MARK, bevel=0)
        text("mark_glock", "GLOCK", 0.0036, (PX(281), yl, PZ(400)), rot_l, M_MARK)
        text("mark_model", "22", 0.0056, (PX(402), yl, PZ(403)), rot_l, M_MARK)
        text("mark_gen", "Gen4", 0.0034, (PX(441), yl, PZ(400)), rot_l, M_MARK)
        text("mark_austria", "AUSTRIA", 0.0034, (PX(552), yl, PZ(398)), rot_l, M_MARK)
        text("mark_cal", ".40", 0.0046, (PX(820), yl, PZ(401)), rot_l, M_MARK)
        text("mark_serial", "BXRM417", 0.0030, (PORT_X0 + 0.004, -SH - 0.00005, ZT - 0.0160), (PI / 2, 0, 0), M_MARK)
    part("body")


# ---------------------------------------------------------------- barrel and recoil spring
def build_barrel():
    part("slide")
    hood = hs.box("barrel_hood", (PORT_X1 - PORT_X0 + 0.006, 0.0128, ZT - 0.0003 - PORT_Z + 0.004),
                  ((PORT_X0 + PORT_X1) / 2 + 0.003, 0.0, (ZT - 0.0003 + PORT_Z - 0.004) / 2))
    finish(hood, M_BARREL, bevel=0.0004)
    part("body")
    tube = hs.lathe_x("barrel_tube", [(PORT_X1, 0.0069), (X1 - 0.0016, 0.0069), (X1 - 0.0010, 0.0066),
                                      (X1 - 0.0008, 0.0060)], verts=48)
    hs.cut(tube, hs.cyl_x("bore", 0.0051, X1 - 0.03, X1 + 0.01, verts=32))
    finish(tube, M_BARREL, bevel=0.0)
    crown = hs.cyl_x("crown", 0.0061, X1 - 0.0011, X1 - 0.0007, verts=48)
    hs.cut(crown, hs.cyl_x("crown_hole", 0.0052, X1 - 0.003, X1 + 0.003, verts=32))
    finish(crown, M_BRIGHT, bevel=0.0001)
    finish(hs.cyl_x("bore_dark", 0.0050, X1 - 0.03, X1 - 0.0040, verts=32), M_BORE, bevel=0)
    finish(hs.cyl_x("rod_cap", 0.0031, X1 - 0.0100, X1 - 0.0034, verts=32, z=-0.0093), M_STEEL, bevel=0.0003)
    finish(hs.cyl_x("rod_tip", 0.0018, X1 - 0.0040, X1 - 0.0012, verts=24, z=-0.0093), M_STEEL, bevel=0.0003)
    if hs.D["text"]:
        part("slide")
        text("mark_hood", ".40", 0.0030, (PORT_X0 + 0.002, -0.0040, ZT - 0.00025), (0, 0, 0), M_MARK)
        text("mark_hood_sn", "BXRM417", 0.0017, (PORT_X0 + 0.002, 0.0018, ZT - 0.00025), (0, 0, 0), M_MARK)
        part("body")


# ---------------------------------------------------------------- controls on the frame
def build_controls():
    # Trigger (traced) with the safety blade in its face.
    trig = profile("trigger", TRACE["parts"]["trigger"], 0.0068, smooth=2)
    t = np.asarray(traced(TRACE["parts"]["trigger"]))
    tx = float(t[:, 0].max())
    hs.cut(trig, hs.box("blade_slot", (0.0045, 0.0020, 0.024), (tx - 0.0010, 0.0, PZ(690))))
    finish(trig, M_FRAME, bevel=0.0008, angle=50)
    finish(profile("trigger_blade", [(990, 640), (1000, 642), (1000, 700), (995, 735), (985, 737), (986, 700)], 0.0016),
           M_FRAME, bevel=0.0003, angle=40)
    # Slide lock (takedown): the ribbed tab in its recess, both sides.
    for s in (-1, 1):
        y = s * (FHW - 0.0006)
        finish(profile(f"slide_lock{s}", [(811, 481), (843, 481), (843, 542), (811, 542)], 0.0018, y=y, smooth=2),
               M_STEEL, bevel=0.0003)
        for i in range(3):
            finish(hs.box(f"lock_rib{s}{i}", (PX(811) - PX(843) - 0.001, 0.0005, 0.0007),
                          ((PX(811) + PX(843)) / 2, y + s * 0.0011, PZ(490 + i * 9))), M_STEEL, bevel=0.0001)
    # Slide stop: the serrated tab over the front of the grip, its lever under it, its tip in the notch.
    yl = FHW + 0.0005
    finish(profile("stop_lever", [(1120, 505), (1233, 505), (1233, 537), (1120, 537)], 0.0012, y=yl, smooth=2),
           M_FRAME, bevel=0.0003)
    finish(profile("stop_tab", [(1130, 458), (1207, 458), (1207, 503), (1130, 503)], 0.0024, y=yl + 0.0006, smooth=2),
           M_STOP, bevel=0.0004)
    for i in range(4):
        finish(hs.box(f"stop_rib{i}", (PX(1132) - PX(1205), 0.0006, 0.0007), ((PX(1130) + PX(1207)) / 2,
                                                                             yl + 0.0019, PZ(466 + i * 10))),
               M_STOP, bevel=0.0001)
    finish(profile("stop_tip", [(800, 442), (869, 442), (871, 455), (798, 455)], 0.0030, y=SH - 0.0014, smooth=0),
           M_STOP, bevel=0.0003)
    # Pins: locking block, trigger and trigger-housing pins, flush on both sides.
    for i, ((px, py), r) in enumerate(PINS):
        x, z = P(px, py)
        yw = frame_surface_y(x, z)
        finish(hs.cyl_y(f"pin{i}", r, 2 * yw + 0.0002, (x, 0.0, z), verts=24), M_STEEL, bevel=0.0001)
    # Magazine catch (left), ribbed.
    cx, cz = P(1170, 707)
    yw = frame_surface_y(cx, cz)
    finish(profile("mag_catch", MAG_CATCH, 0.0026, y=yw + 0.0006, smooth=2), M_FRAME, bevel=0.0006, angle=40)
    ang = math.atan2(PZ(666) - PZ(694), PX(1200) - PX(1128))
    for i in range(4):
        rib = hs.box(f"catch_rib{i}", (0.0006, 0.0005, 0.0068), (0, 0, 0))
        k = 0.2 + 0.2 * i
        px = 1128 + (1200 - 1128) * k + (1144 - 1128) * 0.5
        py = 694 + (666 - 694) * k + (747 - 694) * 0.5
        rib.location = (PX(px), yw + 0.0020, PZ(py))
        rib.rotation_euler = (0, -ang, 0)
        finish(rib, M_FRAME, bevel=0.0001)
    # The GLOCK logo moulded low on both sides of the grip, in its rounded box.
    lx, lz = P(*GRIP_LOGO)
    for s in (-1, 1):
        yw = frame_surface_y(lx, lz)
        ring = rounded_rect_yz(f"grip_logo{s}", -0.0053, 0.0053, -0.0030, 0.0030, 0.0012, -0.0003, 0.0003)
        ring.rotation_euler = (0, 0, PI / 2)
        ring.location = (lx, s * (yw - 0.0001), lz)
        finish(ring, M_LOGO, bevel=0.0001)
        if hs.D["text"]:
            rot = (PI / 2, 0, PI) if s > 0 else (PI / 2, 0, 0)
            g = text(f"grip_logo_t{s}", "GLOCK", 0.0034, (lx, s * (yw + 0.0003), lz - 0.0012), rot, M_FRAME,
                     extrude=0.0001)
            if g:
                g.data.align_x = "CENTER"
    # "MADE IN AUSTRIA / GLOCK Ges.m.b.H." in its box on the right of the frame.
    if hs.D["text"]:
        yr = -FHW - 0.00005
        x0, x1 = X0 + 0.0081, X0 + 0.0449
        z0, z1 = ZT - 0.0311, ZT - 0.0246
        for i, (a, b) in enumerate((((x0, z0), (x1, z0)), ((x1, z0), (x1, z1)), ((x1, z1), (x0, z1)),
                                    ((x0, z1), (x0, z0)))):
            L = math.hypot(b[0] - a[0], b[1] - a[1])
            finish(hs.box(f"stamp_box{i}", (L if a[0] != b[0] else 0.0004, 0.0001, L if a[1] != b[1] else 0.0004),
                          ((a[0] + b[0]) / 2, yr, (a[1] + b[1]) / 2)), M_LOGO, bevel=0)
        text("mark_made", "MADE IN AUSTRIA", 0.0024, (x0 + 0.0012, yr, z1 - 0.0028), (PI / 2, 0, 0), M_LOGO)
        text("mark_gmbh", "G L O C K  Ges.m.b.H.", 0.0020, (x0 + 0.0030, yr, z0 + 0.0010), (PI / 2, 0, 0), M_LOGO)


# ---------------------------------------------------------------- magazine
def build_magazine():
    part("magazine")
    top, bot = MAG_H_MOUTH - 0.058, MAG_H_MOUTH + MAG_DROP
    u = MAG_U
    st = [(tuple(gp(hh, u)), tuple(V(FW)), (0, -1, 0), a, b)
          for hh, a, b in ((top, MAG_HD - 0.0015, MAG_HW - 0.0008), (top + 0.004, MAG_HD, MAG_HW),
                           (bot - 0.002, MAG_HD, MAG_HW), (bot, MAG_HD - 0.0003, MAG_HW - 0.0003))]
    body = hs.loft("mag_body", st, power=3.4)
    # Witness holes on the back of the extended part.
    holes = [hs.cyl_between(f"witness{i}", gp(hh, u - MAG_HD - 0.005), gp(hh, u - MAG_HD + 0.004), 0.0011, verts=16)
             for i, hh in enumerate((MAG_H_MOUTH + 0.006, MAG_H_MOUTH + 0.016, MAG_H_MOUTH + 0.026,
                                     MAG_H_MOUTH + 0.034))]
    hs.cut(body, joined_cutter("witness_holes", holes))
    finish(body, M_MAG, bevel=0.0005, angle=40)
    # Front rib down the extended body, as on Glock's own long magazines.
    rib0, rib1 = gp(MAG_H_MOUTH - 0.004, u + MAG_HD - 0.0018), gp(bot - 0.002, u + MAG_HD - 0.0018)
    finish(hs.cyl_between("mag_rib", rib0, rib1, 0.0018, verts=16), M_MAG, bevel=0)
    # Floor plate: the photo's plate (41 mm long, 8 mm deep), lips front and back.
    bp = np.asarray(TRACE["parts"]["baseplate"])
    plen = (bp[:, 0].max() - bp[:, 0].min()) / S
    fp = [(tuple(gp(hh, u - 0.0010)), tuple(V(FW)), (0, -1, 0), a, b)
          for hh, a, b in ((bot - 0.0006, MAG_HD + 0.0002, MAG_HW + 0.0003),
                           (bot + 0.0012, plen / 2, MAG_HW + 0.0012),
                           (bot + 0.0062, plen / 2, MAG_HW + 0.0012), (bot + 0.0076, plen / 2 - 0.0012,
                                                                       MAG_HW + 0.0002))]
    finish(hs.loft("mag_floor", fp, power=3.6), M_MAG, bevel=0.0004, angle=35)
    c = gp(bot + 0.0077, u - 0.002)
    finish(hs.cyl_between("floor_dimple", c - V(AX) * 0.0004, c + V(AX) * 0.0006, 0.0017, verts=16), M_BORE, bevel=0)
    # Feed lips and the top round (seen when the magazine comes out).
    lips = hs.box("feed_lips", (0.020, 2 * MAG_HW - 0.003, 0.0030), (0, 0, 0))
    lips.location = gp(top + 0.0010, u - 0.0045)
    lips.rotation_euler = (0, math.atan2(-AX[0], -AX[2]), 0)
    finish(lips, M_MAG, bevel=0.0006)
    rc = gp(top - 0.0040, u)
    finish(hs.cyl_x("round_case", 0.00537, rc.x - 0.0125, rc.x + 0.0090, verts=24, z=rc.z), M_BRASS, bevel=0.0002)
    bullet = hs.lathe_x("round_bullet", [(rc.x + 0.0088, 0.0051), (rc.x + 0.0135, 0.0050), (rc.x + 0.0158, 0.0040),
                                          (rc.x + 0.0170, 0.0022), (rc.x + 0.0173, 0.0006)], verts=24)
    bullet.location.z = rc.z
    finish(bullet, M_COPPER, bevel=0)
    part("body")


# ---------------------------------------------------------------- build
def build(detail, name):
    hs.set_detail(detail)
    PART_OF.clear()
    part("body")
    fast = args.fast
    if detail is hs.HIGH:
        frame = frame_mesh("frame_high", 0.0005 if fast else 0.00025)
        slide = slide_mesh("slide_high", 0.0005 if fast else 0.00022)
    else:
        frame = low_sculpt(frame_mesh, "frame_low", 0.0007, 6000)
        slide = low_sculpt(slide_mesh, "slide_low", 0.0006, 2300)
    hs.PARTS.extend([frame, slide])
    PART_OF[slide.name] = "slide"
    build_slide_parts()
    build_barrel()
    build_controls()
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
        # Flat shading over hard edges so the normal map only carries detail.
        bpy.ops.object.select_all(action="DESELECT")
        joined.select_set(True)
        bpy.context.view_layer.objects.active = joined
        bpy.ops.mesh.customdata_custom_splitnormals_clear()
        joined.data.shade_smooth()
        joined.data.set_sharp_from_angle(angle=math.radians(LOW_SHARP_DEG))
        wn = joined.modifiers.new("wnormal", "WEIGHTED_NORMAL")
        wn.mode = "FACE_AREA"
        wn.weight = 100
        wn.keep_sharp = True
        bpy.ops.object.convert(target="MESH")
    print(f"glock22 {detail['name']}: {bakeutil.tri_count(joined)} tris")
    return joined


EXPLODE = {"body": 0.0, "slide": 0.25, "magazine": -0.25}


def explode(ob, sign):
    """Moves the slide and magazine apart along Y (sign 1) or back (sign -1), so the bake never
    picks up a neighbouring part's surface (they sit a fraction of a millimetre apart)."""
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
    for name, i in PART_IDS.items():
        co[vpart == i, 1] += sign * EXPLODE[name]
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
        print(f"glock22: part {pname}: {bakeutil.tri_count(ob)} tris")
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
    floor.location = (0.0, 0, -0.185)
    floor.data.materials.append(mat("floor", (0.008, 0.0085, 0.009), 0.5, 0.0))

    def area(name, loc, energy, size, color=(1, 1, 1), aim=(0.0, 0, -0.04), sy=None):
        ld = bpy.data.lights.new(name, "AREA")
        ld.energy, ld.color = energy, color
        ld.shape = "RECTANGLE"
        ld.size = size
        ld.size_y = sy or size
        ob = hs.link(bpy.data.objects.new(name, ld))
        ob.location = loc
        ob.rotation_euler = (V(aim) - V(loc)).to_track_quat("-Z", "Y").to_euler()

    area("key", (-0.25, -0.6, 0.55), 12, 0.7, sy=0.35)
    area("strip", (0.05, -0.05, 0.6), 7, 1.0, sy=0.1)
    area("fill", (0.6, -0.55, -0.05), 2.2, 0.8, (0.75, 0.85, 1.0))
    area("rim", (0.3, 0.6, 0.35), 8, 0.5, (1.0, 0.82, 0.62))
    area("kick", (-0.6, 0.2, 0.1), 3, 0.6)
    area("left", (-0.1, 0.65, 0.2), 6, 0.8)
    cam_data = bpy.data.cameras.new("cam")
    cam = hs.link(bpy.data.objects.new("cam", cam_data))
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
    print(f"glock22: rendered {path}")


SHOTS = {
    # name: (camera, target, lens, f-stop)
    "side": ((-0.006, -0.85, -0.045), (-0.006, 0, -0.045), 75, 0.0),
    "left": ((-0.006, 0.85, -0.045), (-0.006, 0, -0.045), 75, 0.0),
    "beauty": ((0.26, -0.36, 0.14), (-0.02, 0, -0.05), 50, 5.6),
    "rear": ((-0.30, -0.075, 0.075), (0.05, 0.0, -0.005), 40, 11.0),
    "detail": ((-0.27, 0.20, 0.10), (-0.07, 0, -0.01), 90, 5.6),
    "under": ((0.16, -0.30, -0.15), (-0.03, 0, -0.07), 55, 8.0),
}


def render_previews(stem):
    cam = setup_render(args.samples, args.res)
    for name in args.shots.split(","):
        loc, target, lens, fstop = SHOTS[name]
        shoot(cam, f"{stem}_{name}.png", loc, target, lens=lens, fstop=fstop)


def render_overlay(path):
    """Orthographic left view at the photo's scale; with --photo, its outline drawn over the photo."""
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
    cam.location = (cx, 1.0, cz)
    cam.rotation_euler = (V((cx, 0, cz)) - V((cx, 1.0, cz))).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    print(f"glock22: overlay render {path}")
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
    print(f"glock22: overlay over the photo {path}")


def print_data():
    print(f"sight line z (front post top): {SIGHT_Z:.4f}; rear sight top {PZ(266.0):.4f}")
    print(f"slide {X0:.4f} .. {X1:.4f}, top {ZT:.4f}, bottom {ZB:.4f}")
    print(f"ejection port x {PORT_X0:.4f} .. {PORT_X1:.4f}, bottom z {PORT_Z:.4f}")
    print(f"magazine: mouth h {MAG_H_MOUTH:.4f}, u {MAG_U:.4f}; grip bottom z {GRIP_BOT:.4f}")


# ---------------------------------------------------------------- run
if args.fast:
    args.samples = min(args.samples, 24)
if args.print_data:
    print_data()
elif args.out:
    high = build(hs.HIGH, "glock22_high")
    low = build(hs.LOW, "glock22_low")
    # The slide and sights get the most texels (always in view), then the grip.
    bakeutil.unwrap(low, boost={M_SLIDE.name: 1.8, M_STEEL.name: 1.5, M_SWITCH.name: 1.6, M_MARK.name: 1.6,
                                M_TRITIUM.name: 1.2, M_WHITE.name: 1.4, M_GRIP.name: 1.15, M_BARREL.name: 1.3,
                                M_STOP.name: 1.4, M_MAG.name: 0.8},
                    angle_deg=LOW_SHARP_DEG)
    tex_dir = os.path.join(os.path.dirname(os.path.abspath(args.out)), "textures")
    explode(high, 1)
    explode(low, 1)
    tex = bakeutil.bake_textures(high, low, MATERIALS, args.tex, tex_dir, "glock22", cage=0.0012, ray=0.004,
                                 ao_distance=0.012, grime=0.3, log=print)
    bpy.data.objects.remove(high)
    explode(low, -1)
    em = tex["emission"]
    em.scale(args.emission_size, args.emission_size)
    em.save()
    bakeutil.apply_baked_material(low, tex, "glock22", emission_strength=4.0)
    export(split_parts(low), args.out)
    print(f"glock22: exported {args.out}")
    if args.preview:
        for ob in list(bpy.data.objects):
            bpy.data.objects.remove(ob)
        g = bpy.data.node_groups.get("glTF Material Output")
        if g:
            bpy.data.node_groups.remove(g)
        bpy.ops.import_scene.gltf(filepath=args.out)
        render_previews(args.preview.rsplit(".", 1)[0])
elif args.preview or args.overlay:
    build(hs.HIGH, "glock22_high")
    if args.overlay:
        render_overlay(args.overlay)
    else:
        render_previews(args.preview.rsplit(".", 1)[0])
