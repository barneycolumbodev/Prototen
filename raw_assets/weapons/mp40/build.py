"""MP40 submachine gun, 9x19 mm, stock folded (owner, 2026-11-29).

Owner brief: "another gun ... in the submachine gun category ... an MP40 ... the
same procedure you used with the other guns where you traced the outline of it,
of a real picture ... real sounds ... a little bit of a slower firing, but more
damaging submachine gun that rewards aiming down the sights and good shot
placement ... pretty close to how an actual MP40 would perform."

Traced, not guessed: the outlines are in pixels of a left-side photo of a real
MP40 (Erma, 1943, stock folded; see "the trace" below and CREDITS.md), turned
into millimetres of the real gun by `P()`, and checked with `--overlay`, which
renders an orthographic left view at the photo's scale and draws its outline
over the photo (docs/previews/mp40_overlay.png). Widths, which a side photo
can't give, are the MP40's (a round receiver tube; the magazine 22 mm across).

What it is (as the photo shows it): the round receiver tube with its two
magazine-housing bands, the cocking slot on the left with the safety notch
and its "S", the cocking handle's knob (it rides the bolt: the MP40 fires from
an open bolt, so the knob sits back and runs forward with every shot), the
rear sight (the fixed 100 m leaf standing, the 200 m leaf folded), the barrel
nut with its wrench flats, the barrel with the resting bar under it, the front
sight in its ring hood, the knurled thread protector, the stamped magazine
housing with its four ribs and the knurled release button, the 32-round
magazine with its two pressed ribs, the red-brown phenolic lower housing with
its ribbed front and the step along its side, the trigger guard and trigger,
the black ribbed grip, the rear cap with the sling slot and the stock hinge
with its knurled lock, and the stock folded under the gun (two struts along
the sides of the lower housing, the butt plate curled under the front).

Parts (per-face part id, split after the bake). The game moves them
(ViewmodelRig: `slide`, `magazine`):
  body      everything that doesn't move
  slide     the bolt and its cocking handle, built back on the sear (cocked;
            WeaponData slide_travel is negative: it runs FORWARD to fire)
  magazine  the 32-round magazine with the top round in its lips

Axes: +X = muzzle, +Z = up, -Y = the gun's RIGHT side. Origin on the bore, x
placed so the grip's top sits where the hands close (raw_assets/characters/
fp_arms_mp40). Units: metres.

Finish study. On the straightened Erma photograph the 39 mm round tube
holds a long line of light. The darker resin step carries two slotted
fasteners, with a duller lower half under the stock bars. At the back the
ring meets a curved sling bridge. Give the 30 mm bridge a shallow crown
across the back and seat the small maker and year dies against the curve.
The folded struts polish the hinge, and a sling rubs the mouth of the slot.

Run:
  tools/blender.sh raw_assets/weapons/mp40/build.py --out assets/weapons/mp40/mp40.gltf --tex 4096 \\
      --maps /tmp/mp40_maps --preview /tmp/mp40.png
  Fast look at the procedural HIGH model (no bake): --preview /tmp/mp40.png [--only side,fp] [--fast]
  Photo match: --overlay /tmp/mp40_overlay.png --photo <the straightened photo>
     (python3 raw_assets/weapons/mp40/straighten_photo.py <the 1920 px Commons copy> <out.png>)
  Numbers the game needs: --print-data
"""
import argparse
import math
import os
import sys

import bpy  # first: the PyPI bpy module provides bmesh/mathutils
import bmesh
import numpy as np
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "..", "_lib"))
import bakeutil  # noqa: E402
import hardsurface as hs  # noqa: E402
import sdf  # noqa: E402

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
ap = argparse.ArgumentParser()
ap.add_argument("--out", default="", help=".gltf path; enables bake + export")
ap.add_argument("--tex", type=int, default=4096)
ap.add_argument("--maps", default="/tmp/mp40_maps", help="scratch maps for finish.py")
ap.add_argument("--preview", default="", help="preview stem; renders <stem>_<shot>.png")
ap.add_argument("--only", default="", help="comma list of preview shots to render")
ap.add_argument("--samples", type=int, default=96)
ap.add_argument("--res", default="1600x900")
ap.add_argument("--overlay", default="", help="render the photo-scale side view to this png")
ap.add_argument("--photo", default="", help="the straightened reference photo (outline drawn over it)")
ap.add_argument("--fast", action="store_true", help="coarser sculpts, fewer samples")
ap.add_argument("--print-data", action="store_true", help="print the WeaponData numbers and quit")
ap.add_argument("--from-gltf", default="", help="skip building: import this exported .gltf and render --preview")
args = ap.parse_args(argv)

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
V = Vector
mat = hs.material
PI = math.pi
F32 = np.float32

# ---------------------------------------------------------------- the trace
# Reference: "MP 40 AYF 3.JPG" (Quickload, Wikimedia Commons, CC BY-SA 3.0), a
# left-side studio photo of a real MP40 (Erma, 1943) with the stock folded, read
# off its 1920 px copy with gridded crops and edge profiles. The camera bent it
# a little: the receiver's top edge, dead straight on the gun, sags 15 px toward
# the back (less further down: the folded stock's strut sags half as much) and
# the magazine leans 1.4 deg off square. straighten_photo.py undoes that with a
# smooth warp (receiver, lower housing edge and strut parallel to the bore, the
# magazine square to it: 0.3 px rms after); every pixel below is in that
# straightened copy.
# Scale 2.90 px/mm: it puts the 251 mm barrel's breech face at the magazine's
# front wall (where the MP40's is) and gives a 33.6 mm deep magazine; the gun is
# then 613 mm from the muzzle to the heel of the grip (sources give 630 mm
# folded; a second photo, Stefan Kuehn's, gives 608 mm from its 833 mm extended).
PX_MM = 2.90
X0_PX = 760.0         # gun x = 0: the breech face (the magazine's front wall)
BORE_PY = 170.5       # the bore axis (the receiver tube's and the barrel's centre)


def P(px, py):
    """Photo pixel -> gun mm (x forward from the breech face, z up from the bore)."""
    return ((X0_PX - px) / PX_MM, (BORE_PY - py) / PX_MM)


def PT(pts):
    return [P(px, py) for px, py in pts]


def PXm(px):
    return (X0_PX - px) / PX_MM


def PZm(py):
    return (BORE_PY - py) / PX_MM


def PR(r_px):
    return r_px / PX_MM


# ---------------------------------------------------------------- the gun's own frame (mm)
MUZZLE_X = PXm(38.0)                  # 249.0: the thread protector's face
NUT_R = PR(27.0)                      # thread protector, 9.3 mm
BBL_R_FRONT, BBL_R_REAR = PR(23.0), PR(26.7)
TUBE_R = PR(56.3)                     # receiver tube, 19.4 mm (top edge 113.8, bottom 226.5)
BAND_R = PR(62.5)                     # the two magazine-housing bands
RING_R = PR(64.0)                     # the rear ring in front of the end cap
BARREL_NUT_R = PR(54.5)
TUBE_X0, TUBE_X1 = PXm(632.0), PXm(1700.0)
# The sight line: the German "gestrichen Korn" picture puts the front post's tip level with the rear
# leaf's top edge (the photo's 86 px), the post filling the V cut 3.2 mm into it.
SIGHT_Z = PZm(86.0)                   # 29.1: the rear leaf's shoulders and the front post's tip
NOTCH_DEPTH = 3.2
HOOD_Z = PZm(96.0)                    # the front sight hood's axis
HOOD_R, HOOD_RI = PR(34.0), PR(27.5)
LOWER_HW, PANEL_HW = 16.0, 19.2       # lower housing: half widths below / at the upper panel
HOUSING_HW = 15.6                     # magazine housing
MAG_HW = 11.0                         # magazine (22 mm across)
STRUT_Y = 22.6                        # the stock's struts, either side of the lower housing
STRUT_R = PR(12.5)
BUTT_HW = 23.0
BOLT_R = 16.8
COCKED_MM = (1440.0 - 1015.0) / PX_MM  # the knob in the photo is forward (bolt home); cocked it sits 146.6 mm back

# Outlines (photo px).
FRONT_LUG = [(126, 196), (150, 203), (175, 212), (200, 225), (218, 238), (230, 249), (240, 253), (247, 248),
             (248, 222), (252, 205), (240, 197)]
RESTING_BAR = [(240, 202), (525, 203), (539, 209), (530, 217), (505, 225), (240, 226)]
SIGHT_WEB = [(82, 176), (82, 112), (146, 112), (146, 124), (152, 140), (247, 147.5), (247, 176)]
HOUSING = [(712, 196), (962, 196), (962, 262), (958, 283), (948, 294), (930, 297), (885, 298), (874, 304),
           (868, 318), (867, 350), (869, 378), (871, 392), (728, 392), (733, 380), (744, 362), (748, 330),
           (746, 262), (742, 240), (726, 231), (712, 222)]
HOUSING_RIBS = [(233, 243, 773, 845), (268, 278, 772, 845), (300, 312, 770, 848), (333, 345, 762, 855)]
MAG_X0, MAG_X1 = 754.0, 851.0
MAG_TOP, MAG_BOT = 300.0, 893.0
LOWER = [(980, 183), (1662, 183), (1688, 228), (1694, 262), (1695, 300), (1693, 347), (1597, 347),
         (1400, 346), (1290, 342), (1252, 349), (1232, 361), (1185, 368), (1110, 369), (1050, 366),
         (1012, 358), (989, 341), (977, 316), (971, 290), (970, 240), (973, 196)]
UPPER_PANEL = [(980, 183), (1662, 183), (1688, 228), (1693, 262), (1200, 262), (1170, 255), (1150, 245),
               (1130, 238), (980, 238)]
FRONT_RIBS = (985.0, 1130.0, [255, 264, 273, 282, 291, 300])
REAR_RIBS = (1180.0, 1290.0, [309, 317, 325])
GUARD = [(1398, 334), (1412, 345), (1420, 362), (1424, 400), (1438, 430), (1468, 447), (1520, 452),
         (1568, 449), (1590, 445), (1605, 440), (1600, 400), (1596, 346)]
GUARD_HOLE = [(1450, 352), (1500, 345), (1556, 349), (1578, 370), (1584, 405), (1570, 430), (1520, 438),
              (1462, 431), (1446, 410), (1442, 378)]
TRIGGER = [(1518, 340), (1546, 340), (1546, 378), (1538, 408), (1520, 428), (1506, 433), (1507, 426),
           (1522, 404), (1528, 380)]
GRIP = [(1597, 340), (1603, 380), (1615, 420), (1635, 470), (1660, 530), (1683, 588), (1690, 625),
        (1697, 652), (1720, 655), (1760, 645), (1795, 632), (1813, 616), (1818, 595), (1812, 568),
        (1792, 533), (1762, 492), (1732, 447), (1707, 406), (1694, 376), (1692, 340)]
GRIP_PANEL = [(1622, 380), (1688, 378), (1700, 405), (1726, 446), (1755, 490), (1786, 535), (1802, 566),
              (1805, 595), (1795, 620), (1765, 632), (1718, 641), (1702, 630), (1696, 595), (1675, 545),
              (1650, 485), (1630, 430)]
GRIP_SCREW = (1688, 495)
CAP_PLATE = [(1690, 108), (1712, 108), (1735, 114), (1762, 135), (1783, 168), (1796, 205), (1801, 240), (1801, 280),
             (1795, 322), (1778, 348), (1752, 360), (1718, 358), (1692, 345), (1690, 300)]
SLING_SLOT = ((1744, 160), (1783, 219), 8.5)   # stadium: end centres, half width (px)
HINGE = (1738, 297, 48.0)                      # the stock hinge disc: centre, radius (px)
LATCH = (1748, 296)                            # knurled lock button, 25 x 18 mm
BUTT_PLATE = [(873, 306), (900, 303), (960, 304), (1020, 307), (1080, 313), (1130, 323), (1175, 338),
              (1210, 354), (1232, 366), (1228, 374), (1205, 366), (1170, 350), (1125, 336), (1075, 327),
              (1015, 322), (955, 320), (898, 319), (876, 316)]
STRUT_BAR = [(1052, 275), (1060, 265), (1075, 263), (1200, 274), (1216, 278), (1216, 297), (1200, 300),
             (1075, 308), (1060, 306), (1052, 296)]
REAR_SIGHT_BASE = [(1213, 114), (1218, 100), (1288, 100), (1293, 114)]
SLOT = (995.0, 1590.0, 163.0, 181.0)          # cocking slot x0, x1, top, bottom (px)
NOTCH = [(1418, 165), (1418, 132), (1424, 127), (1458, 127), (1462, 132), (1462, 152), (1590, 152),
         (1590, 181), (1418, 181)]
KNOB = (1015.0, 165.0, 22.5)                   # the cocking handle's knob in the photo (bolt home)
PORT = (PXm(762.0), PXm(880.0), -2.0, 15.5)    # ejection port (right side): x0, x1, z0, z1 (mm)

# Weapon-space placement: the grip's top centre at the hands' grip frame top.
GRIP_TOP_PX = (1648.0, 352.0)
ARMS_GRIP_TOP_X = -0.054
ORIGIN_X = ARMS_GRIP_TOP_X - PXm(GRIP_TOP_PX[0]) / 1000.0
ORIGIN_Z = 0.0


def M(x, z):
    """Gun mm (x, z) -> weapon-space metres (x, z)."""
    return (x / 1000.0 + ORIGIN_X, z / 1000.0 + ORIGIN_Z)


def MX(x):
    return x / 1000.0 + ORIGIN_X


def MZ(z):
    return z / 1000.0 + ORIGIN_Z


def MM(v):
    return v / 1000.0


def W(x, y, z):
    """Gun mm (x, y, z) -> weapon-space metres (Blender: +Y left)."""
    return (MX(x), y / 1000.0, MZ(z))


def WP(px, py, y=0.0):
    x, z = P(px, py)
    return W(x, y, z)


# ---------------------------------------------------------------- materials
# Blued steel worn silver on the edges, as the photo's: a dark slate blue-grey.
M_BLUE = mat("blued", (0.042, 0.047, 0.056), 0.42, 1.0, wear=(0.3, 0.31, 0.33), wear_rough=0.26, brushed=0.05,
             bump_scale=220.0, bump_strength=0.025)
M_TUBE = mat("blued_tube", (0.038, 0.043, 0.052), 0.36, 1.0, wear=(0.3, 0.31, 0.33), wear_rough=0.24, brushed=0.07)
M_MAGS = mat("mag_steel", (0.04, 0.046, 0.058), 0.33, 1.0, wear=(0.3, 0.31, 0.33), wear_rough=0.22, brushed=0.04)
M_PHOS = mat("phosphate", (0.07, 0.072, 0.075), 0.55, 0.8, wear=(0.3, 0.3, 0.31), wear_rough=0.3)
M_BARE = mat("bare_steel", (0.42, 0.43, 0.44), 0.28, 1.0, brushed=0.08)   # the bolt's machined body
M_DARK = mat("dark_steel", (0.022, 0.023, 0.026), 0.45, 0.9)
M_BORE = mat("bore", (0.006, 0.006, 0.007), 0.6, 0.6)
M_CAP = mat("sling_bridge", (0.045, 0.048, 0.051), 0.37, 0.95)
M_RED = mat("bakelite_red", (0.025, 0.009, 0.006), 0.37, 0.0, coat=0.14)
M_BLACK = mat("bakelite_black", (0.018, 0.015, 0.014), 0.42, 0.0, coat=0.1)
M_BRASS = mat("brass", (0.80, 0.57, 0.25), 0.25, 1.0, wear=(0.9, 0.75, 0.45), wear_rough=0.15)
M_JACKET = mat("jacket", (0.72, 0.46, 0.3), 0.3, 1.0)
M_MARK = mat("engraving", (0.1, 0.105, 0.11), 0.5, 1.0)
MATERIALS = [M_BLUE, M_TUBE, M_MAGS, M_PHOS, M_BARE, M_DARK, M_BORE, M_RED, M_BLACK, M_BRASS, M_JACKET, M_MARK, M_CAP]

PART_IDS = {"body": 0, "slide": 1, "magazine": 2}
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


def profile(name, pts_px, width_mm, y_mm=0.0, smooth=1):
    """Side outline (photo px) extruded across Y."""
    pts = chaikin(PT(pts_px), smooth) if smooth else np.asarray(PT(pts_px), float)
    return hs.side_profile(name, [M(x, z) for x, z in pts], MM(width_mm), y=MM(y_mm))


def cyl_x(name, r_mm, x0, x1, verts=48, z_mm=0.0, y_mm=0.0, r2_mm=None, fixed=False):
    return hs.cyl_x(name, MM(r_mm), MX(x0), MX(x1), verts=verts, z=MZ(z_mm), y=MM(y_mm),
                    radius2=None if r2_mm is None else MM(r2_mm), fixed=fixed)


def lathe(name, prof_mm, z_mm=0.0, y_mm=0.0, verts=48):
    ob = hs.lathe_x(name, [(MX(x), MM(r)) for x, r in prof_mm], verts=verts)
    ob.data.transform(Matrix.Translation((0, MM(y_mm), MZ(z_mm))))
    return ob


def cyl_y(name, r_mm, depth_mm, loc_mm, verts=32):
    return hs.cyl_y(name, MM(r_mm), MM(depth_mm), W(*loc_mm), verts=verts)


def box(name, size_mm, loc_mm, rot=(0, 0, 0)):
    return hs.box(name, tuple(MM(s) for s in size_mm), W(*loc_mm), rot)


def capsule_x(name, x0, x1, z, y, r, m, bevel=0.0):
    """A raised rib with round ends along X (mm). LOW: a bevelled bar (the bake carries the round ends)."""
    if not hi():
        finish(box(name, (x1 - x0, 2 * r, 2 * r), ((x0 + x1) / 2, y, z)), m, bevel=MM(r * 0.6), segments=1)
        return
    ob = cyl_x(name, r, x0 + r, x1 - r, verts=16, z_mm=z, y_mm=y)
    finish(ob, m, bevel=bevel)
    for k, x in (("a", x0 + r), ("b", x1 - r)):
        bpy.ops.mesh.primitive_uv_sphere_add(segments=hs.nverts(16), ring_count=8, radius=MM(r), location=W(x, y, z))
        s = bpy.context.active_object
        s.name = f"{name}_{k}"
        finish(s, m, bevel=0)


# ---------------------------------------------------------------- SDF helpers (moulded parts)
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


class FnPrim(sdf.Prim):
    def __init__(self, lo, hi_, f):
        self.lo, self.hi, self.f = np.asarray(lo, float), np.asarray(hi_, float), f

    def aabb(self):
        return self.lo, self.hi

    def __call__(self, x, y, z):
        return self.f(x, y, z)


def sculpt(name, lo, hi_, f, h, m):
    model = sdf.Model()
    model.add(FnPrim(lo, hi_, f))
    lo = tuple(v + h * k for v, k in zip(lo, (0.371, 0.413, 0.297)))
    grid = sdf.Grid(lo, hi_, h)
    print(f"mp40: sculpting {name} on {grid.shape} ({grid.size / 1e6:.1f} M cells)")
    F = model.evaluate(grid)
    me = sdf.to_mesh(name, F, grid)
    del F
    ob = hs.link(bpy.data.objects.new(name, me))
    me.materials.append(m)
    me.shade_smooth()
    PART_OF[ob.name] = CURRENT[0]
    return ob


def decimated(ob, tris):
    dec = ob.modifiers.new("decimate", "DECIMATE")
    dec.ratio = min(1.0, tris / max(1, 2 * len(ob.data.polygons)))
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.convert(target="MESH")
    return ob


def mpoly(pts_px, smooth=2):
    """Photo outline -> weapon-space (x, z) metres for the SDFs."""
    return chaikin([M(*P(px, py)) for px, py in pts_px], smooth) if smooth else [M(*P(px, py)) for px, py in pts_px]


def bounds(pts_px, pad_mm=2.0, hw_mm=25.0):
    xs = [MX(PXm(p[0])) for p in pts_px]
    zs = [MZ(PZm(p[1])) for p in pts_px]
    pad = MM(pad_mm)
    return (min(xs) - pad, -MM(hw_mm), min(zs) - pad), (max(xs) + pad, MM(hw_mm), max(zs) + pad)


def sculpt_h(fine):
    return (0.0009 if args.fast else fine) if hi() else 0.0011


def place(name, ob, tris):
    if not hi():
        decimated(ob, tris)
    hs.PARTS.append(ob)
    return ob


# ---------------------------------------------------------------- muzzle, front sight, barrel
def build_front():
    part("body")
    # The thread protector: two knurled rings either side of a plain band.
    x0, x1 = MUZZLE_X, PXm(80.0)
    nut = lathe("thread_protector", [(x1, NUT_R), (PXm(57.0), NUT_R), (PXm(56.0), NUT_R - 0.5),
                                     (PXm(53.0), NUT_R - 0.5), (PXm(52.0), NUT_R - 0.7), (x0 + 0.6, NUT_R - 0.7),
                                     (x0, NUT_R - 1.4), (x0, 4.9)], verts=64)
    finish(nut, M_BLUE, bevel=MM(0.3))
    finish(cyl_x("muzzle_bore", 4.6, x0 - 0.5, x0 + 0.4, verts=24), M_BORE, bevel=0)
    if hi():
        for i in range(40):
            a = 2 * PI * i / 40
            for (xa, xb, r) in ((PXm(80.0), PXm(57.5), NUT_R), (PXm(52.0), x0 + 0.8, NUT_R - 0.7)):
                k = box(f"knurl{i}_{xa:.0f}", (abs(xa - xb), 0.55, 0.9), ((xa + xb) / 2, r * math.sin(a), r * math.cos(a)),
                        rot=(-a, 0, 0))
                finish(k, M_DARK, bevel=0)
    # Front sight: a sleeve round the barrel, the web up to the ring hood, the post inside it.
    sleeve = lathe("sight_sleeve", [(PXm(247.0), PR(23.0)), (PXm(150.0), PR(28.5)), (PXm(82.0), PR(28.5))], verts=48)
    finish(sleeve, M_BLUE, bevel=MM(0.4))
    web = profile("sight_web", SIGHT_WEB, 13.0, smooth=1)
    finish(web, M_BLUE, bevel=MM(0.8))
    # A tube along the bore with a well rounded front lip (the photo's arch) and a smaller one behind.
    hprof = [(PXm(145.0), HOOD_R - 1.6)] + [(PXm(145.0) + 2.2 * (1 - math.cos(t)), HOOD_R - 2.2 * (1 - math.sin(t)))
                                            for t in np.linspace(0.15, PI / 2, 5)]
    hprof += [(PXm(82.0) - 6.0 * (1 - math.cos(t)), HOOD_R - 6.0 * (1 - math.sin(t))) for t in np.linspace(PI / 2, 0.1, 7)]
    hood = lathe("sight_hood", hprof, z_mm=HOOD_Z, verts=56)
    hs.cut(hood, cyl_x("hood_in", HOOD_RI, PXm(150.0), PXm(76.0), verts=56, z_mm=HOOD_Z))
    finish(hood, M_BLUE, bevel=MM(0.5))
    post_x = PXm(112.0)
    post = hs.side_profile("front_post", [M(post_x - 3.5, HOOD_Z - HOOD_RI - 0.5), M(post_x + 3.5, HOOD_Z - HOOD_RI - 0.5),
                                          M(post_x + 1.0, SIGHT_Z - 0.6), M(post_x, SIGHT_Z), M(post_x - 1.0, SIGHT_Z - 0.6)],
                           MM(1.9))
    finish(post, M_DARK, bevel=MM(0.15))
    # The hood's pin and the post's adjusting hole (left side).
    hx, hz = P(108, 120)
    finish(cyl_y("hood_hole", 2.9, 1.0, (hx, 6.6, hz), verts=20), M_BORE, bevel=0)
    px_, pz_ = P(115, 136)
    finish(cyl_y("sight_pin", 1.8, 14.0, (px_, 0.0, pz_), verts=16), M_BARE, bevel=MM(0.2))
    # The resting bar: the lug hanging under the front sight and the bar back along the barrel.
    lug = profile("rest_lug", FRONT_LUG, 6.5, smooth=1)
    finish(lug, M_BLUE, bevel=MM(0.6))
    lx, lz = P(230, 229)
    finish(cyl_y("lug_hole", 1.9, 7.5, (lx, 0.0, lz), verts=16), M_BORE, bevel=0)
    bar = profile("rest_bar", RESTING_BAR, 8.5, smooth=1)
    finish(bar, M_BLUE, bevel=MM(0.9))
    # The barrel, thickening toward the receiver, its collar and the cone up to the barrel nut.
    bbl = lathe("barrel", [(PXm(533.0), BBL_R_REAR), (PXm(247.0), BBL_R_FRONT)], verts=56)
    finish(bbl, M_BLUE, bevel=0)
    cone = lathe("barrel_cone", [(PXm(568.0), BARREL_NUT_R - 0.3), (PXm(546.0), PR(30.0)), (PXm(533.5), PR(30.0)),
                                 (PXm(533.0), BBL_R_REAR)], verts=64)
    finish(cone, M_BLUE, bevel=MM(0.3))
    nut2 = lathe("barrel_nut", [(PXm(628.0), BARREL_NUT_R), (PXm(568.0), BARREL_NUT_R)], verts=72)
    for s in (1, -1):
        flat = box(f"nut_flat{s}", (PXm(563.0) - PXm(600.0), 12.0, 2 * PR(28.5)),
                   ((PXm(563.0) + PXm(600.0)) / 2, s * (PR(46.5) + 6.0), 0.0))
        hs.cut(nut2, flat)
    finish(nut2, M_BLUE, bevel=MM(0.45))
    finish(lathe("nut_groove", [(PXm(632.0), BARREL_NUT_R - 1.3), (PXm(627.5), BARREL_NUT_R - 1.3)], verts=64),
           M_DARK, bevel=0)
    if hi():
        text("bbl_serial", "4271", MM(3.2), W(PXm(470.0), BBL_R_REAR - 0.4, 2.0), (PI / 2, 0, PI), M_MARK)
        text("bbl_proof", "bnz", MM(2.6), W(PXm(360.0), -1.0, -BBL_R_FRONT - 0.95), (0, 0, 0), M_MARK)


# ---------------------------------------------------------------- receiver
def sling_bridge():
    """Crown the rear face by 1.4 mm across the 30 mm bridge. The centre
    section follows the trace. The front, under the collar, stays square."""
    profile = chaikin(PT(CAP_PLATE), 2)
    crown = 1.4 * np.clip((PXm(1712) - profile[:, 0]) / 12.0, 0, 1)
    bm = bmesh.new()
    last = None
    for y in np.linspace(-15, 15, 13 if hi() else 5):
        row = [bm.verts.new(W(x + amount * (y / 15)**2, y, z)) for (x, z), amount in zip(profile, crown)]
        if last:
            for i in range(len(row)):
                bm.faces.new([last[i-1], last[i], row[i], row[i-1]])
        if abs(y) == 15:
            bm.faces.new(row)
        last = row
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    if hi():
        # Same small marks as the original. Wrap them down the curve so the
        # outside of the die doesn't disappear through the sides of the crown.
        back = profile[profile[:, 0] < PXm(1730)]
        back = back[back[:, 1].argsort()]
        for name, mark, size, level in (("model", "M.P.40", 4.6, 8.0), ("maker", "ayf  43", 4.15, 3.4)):
            stamp = text(name, mark, MM(size), (0, 0, 0), (0, 0, 0), M_MARK, extrude=MM(.065))
            stamp.data.align_x = 'CENTER'
            stamp.data.align_y = 'CENTER'
            bpy.ops.object.select_all(action="DESELECT")
            stamp.select_set(True)
            bpy.context.view_layer.objects.active = stamp
            bpy.ops.object.convert(target="MESH")
            for v in stamp.data.vertices:
                u, h, d = v.co * 1000
                z = level + .84 * h
                x = np.interp(z, back[:, 1], back[:, 0]) + 1.4 * (u / 15)**2
                v.co = W(x - .04 - d, -u, z)
    return hs.mesh_object("cap_plate", bm)


def build_receiver():
    part("body")
    tube = lathe("receiver", [(TUBE_X1, TUBE_R), (TUBE_X0, TUBE_R)], verts=128)   # seen close when aimed
    # A 1.4 mm wall. A second solid cylinder here used to hide the
    # travelling steel behind both openings, even with the bolt back.
    hs.cut(tube, cyl_x("inside", TUBE_R - 1.4, TUBE_X1 - .65, TUBE_X0 + .65, verts=64))
    # Cocking slot (left) with the safety notch, ejection port (right).
    x0, x1, t, b = SLOT
    slot = hs.section("cock_slot", [(MM(TUBE_R - 6.0), MZ(PZm(t))), (MM(TUBE_R + 6.0), MZ(PZm(t))),
                                    (MM(TUBE_R + 6.0), MZ(PZm(b))), (MM(TUBE_R - 6.0), MZ(PZm(b)))],
                      MX(PXm(x1)), MX(PXm(x0)))
    hs.cut(tube, slot)
    notch = hs.side_profile("safety_notch", [M(*P(px, py)) for px, py in NOTCH], MM(23.0), y=MM(TUBE_R))
    hs.cut(tube, notch)
    px0, px1, pz0, pz1 = PORT
    port = box("eject_port", (px0 - px1, 23.0, pz1 - pz0), ((px0 + px1) / 2, -TUBE_R, (pz0 + pz1) / 2))
    hs.cut(tube, port)
    finish(tube, M_TUBE, bevel=MM(0.5))
    # The telescoping recoil spring's tube (it collapses as the bolt comes back; shown at its cocked length).
    finish(cyl_x("spring_tube", 9.0, PXm(1700.0), PXm(1683.0) - 1.0, verts=32), M_PHOS, bevel=MM(0.3))
    # The flat rib along the left of the tube (a lighter strip in the photo) and the right.
    for s in (1, -1):
        rib = box(f"tube_rib{s}", (PXm(645.0) - PXm(995.0), 1.4, PR(17.0)),
                  ((PXm(645.0) + PXm(995.0)) / 2, s * (TUBE_R - 0.05), PZm(157.0)))
        finish(rib, M_TUBE, bevel=MM(0.3))
    # Bands: the magazine housing's front and rear collars, the ring before the end cap.
    for name, a, b_, r in (("band_front", 707.0, 740.0, BAND_R), ("band_rear", 925.0, 950.0, BAND_R),
                           ("ring_rear", 1575.0, 1682.0, RING_R)):
        ring = lathe(name, [(PXm(b_), r - 0.6), (PXm(b_) + 0.6, r), (PXm(a) - 0.6, r), (PXm(a), r - 0.6)], verts=80)
        finish(ring, M_BLUE, bevel=MM(0.3))
    # The ring's window on the left (the photo's lighter rectangle) is the hinge spring's cover: a plate.
    # Wrap the spring cover around the collar, so both ends sit on metal.
    arc = np.linspace(.077, 1.045, 18 if hi() else 7)
    yz = [(MM(r * math.cos(a)), MM(r * math.sin(a))) for r, angles in
          ((RING_R + .43, arc), (RING_R - .4, arc[::-1])) for a in angles]
    finish(hs.section("ring_plate", yz, MX(PXm(1642)), MX(PXm(1614))), M_PHOS, bevel=MM(.23))
    # The housing's saddle under the tube between the bands.
    sad = lathe("saddle", [(PXm(925.0), TUBE_R + 1.1), (PXm(740.0), TUBE_R + 1.1)], verts=72)
    hs.cut(sad, box("saddle_top", (PXm(740.0) - PXm(925.0) + 4.0, 60.0, 40.0),
                    ((PXm(740.0) + PXm(925.0)) / 2, 0.0, PZm(207.0) + 20.0)))
    finish(sad, M_BLUE, bevel=MM(0.4))
    # Rear sight: the base, the 100 m leaf standing, the 200 m leaf folded back, the pivot.
    finish(profile("rs_base", REAR_SIGHT_BASE, 14.0, smooth=0), M_BLUE, bevel=MM(0.6))
    lx = PXm(1250.0)
    leaf = hs.side_profile("rs_leaf", [M(lx - 1.0, PZm(100.5)), M(lx + 1.0, PZm(100.5)), M(lx + 1.0, SIGHT_Z),
                                       M(lx - 1.0, SIGHT_Z)], MM(13.0))
    nb = SIGHT_Z - NOTCH_DEPTH
    hs.cut(leaf, hs.section("rs_notch", [(MM(-0.4), MZ(nb)), (MM(0.4), MZ(nb)), (MM(4.2), MZ(SIGHT_Z + 1.0)),
                                         (MM(-4.2), MZ(SIGHT_Z + 1.0))], MX(lx - 3.0), MX(lx + 3.0)))
    finish(leaf, M_BLUE, bevel=MM(0.2))
    finish(hs.side_profile("rs_leaf200", [M(*P(1260, 100.5)), M(*P(1290, 100.5)), M(*P(1290, 97)), M(*P(1262, 95))],
                           MM(12.0)), M_BLUE, bevel=MM(0.2))
    finish(cyl_y("rs_pivot", PR(5.0), 15.5, (PXm(1262.0), 0.0, PZm(97.0)), verts=20), M_BLUE, bevel=MM(0.2))
    # The rear cap: the curved end of the tube and the plate with the sling slot and the stock hinge.
    cap = lathe("end_cap", [(PXm(1730.0), 4.0), (PXm(1728.0), PR(30.0)), (PXm(1716.0), PR(52.0)),
                            (PXm(1700.0), PR(60.0)), (PXm(1682.0), PR(63.0))], verts=64)
    finish(cap, M_BLUE, bevel=MM(0.4))
    plate = sling_bridge()
    (ax, ay), (bx, by), hw_ = SLING_SLOT
    a3, b3 = V((PXm(ax), 0, PZm(ay))), V((PXm(bx), 0, PZm(by)))
    d = (b3 - a3)
    n = V((-d.z, 0, d.x)).normalized() * PR(hw_)
    slot_pts = []
    for k in range(9):
        ang = PI / 2 + PI * k / 8
        dd = d.normalized()
        slot_pts.append(a3 + (dd * math.cos(ang) + n.normalized() * math.sin(ang)) * PR(hw_))
    for k in range(9):
        ang = -PI / 2 + PI * k / 8
        dd = d.normalized()
        slot_pts.append(b3 + (dd * math.cos(ang) + n.normalized() * math.sin(ang)) * PR(hw_))
    sl = hs.side_profile("sling_slot", [M(p.x, p.z) for p in slot_pts], MM(40.0))
    hs.cut(plate, sl)
    finish(plate, M_CAP, bevel=MM(1.1))
    hx, hz = P(HINGE[0], HINGE[1])
    for s in (1, -1):
        finish(cyl_y(f"hinge_disc{s}", PR(HINGE[2]), 3.6, (hx, s * 16.4, hz), verts=56), M_BLUE, bevel=MM(0.5))
        finish(cyl_y(f"hinge_pin{s}", 3.0, 2.0, (hx, s * 18.4, hz + 13.0), verts=16), M_BARE, bevel=MM(0.3))
        finish(cyl_y(f"hinge_pin_b{s}", 3.0, 2.0, (hx, s * 18.4, hz - 13.0), verts=16), M_BARE, bevel=MM(0.3))
    lx_, lz_ = P(*LATCH)
    latch = box("stock_latch", (25.0, 4.2, 18.0), (lx_, 19.6, lz_))
    finish(latch, M_BLUE, bevel=MM(2.2), segments=3)
    if hi():
        for i in range(-11, 12):
            for j in (0, 1):
                k = box(f"latch_knurl{i}{j}", (0.45, 0.6, 26.0), (lx_ + i * 1.05, 21.7, lz_),
                        rot=(0, math.radians(45 if j else -45), 0))
                hs.cut(k, box(f"latch_knurl_trim{i}{j}", (40.0, 4.0, 40.0), (lx_, 21.7, lz_ + 29.0)))
                hs.cut(k, box(f"latch_knurl_trim2{i}{j}", (40.0, 4.0, 40.0), (lx_, 21.7, lz_ - 29.0)))
                hs.cut(k, box(f"latch_knurl_trim3{i}{j}", (40.0, 4.0, 40.0), (lx_ + 32.0, 21.7, lz_)))
                hs.cut(k, box(f"latch_knurl_trim4{i}{j}", (40.0, 4.0, 40.0), (lx_ - 32.0, 21.7, lz_)))
                finish(k, M_DARK, bevel=0)
    if hi():
        # "S" for the safety notch, and the serial on the tube.
        for label, mark, px, py, size in (("safe_s", "S", 1380, 138, 6.5),
                                          ("tube_serial", "4271", 670, 128, 3.2)):
            x, z = P(px, py)
            a = math.asin(z / TUBE_R)
            stamp = text(label, mark, MM(size), W(x, TUBE_R * math.cos(a) + .045, z),
                         (PI / 2 - a, 0, PI), M_MARK)
            stamp.data.align_x = 'CENTER'
            stamp.data.align_y = 'CENTER'


# ---------------------------------------------------------------- magazine housing
def housing_f(x, y, z):
    return rinter(poly_sdf(x, z, HOUSING_OUT), np.abs(y) - F32(MM(HOUSING_HW)), F32(0.0024))


HOUSING_OUT = mpoly(HOUSING, 1)


def build_housing():
    part("body")
    lo, hi_ = bounds(HOUSING, 2.0, HOUSING_HW + 2.0)
    ob = sculpt("mag_housing", lo, hi_, housing_f, sculpt_h(0.00045), M_BLUE)
    place("mag_housing", ob, 2460)
    for i, (t, b, a, c) in enumerate(HOUSING_RIBS):
        r = PR((b - t) / 2)
        for s in (1, -1):
            capsule_x(f"h_rib{i}{s}", PXm(c), PXm(a), PZm((t + b) / 2), s * (HOUSING_HW - r * 0.35), r, M_BLUE)
    # The flared bottom collar.
    col = profile("h_collar", [(726, 392), (873, 392), (870, 378), (733, 378)], 2 * HOUSING_HW + 1.6, smooth=0)
    finish(col, M_BLUE, bevel=MM(0.7))
    # Release button (left), knurled, with its centre pin; the pins.
    bx, bz = P(912, 262)
    finish(cyl_y("mag_release", PR(23.0), 3.2, (bx, HOUSING_HW + 1.5, bz), verts=56), M_BLUE, bevel=MM(0.5))
    finish(cyl_y("mag_release_pin", 1.6, 1.0, (bx, HOUSING_HW + 3.2, bz), verts=16), M_BARE, bevel=MM(0.2))
    finish(cyl_y("mag_release_r", PR(18.0), 1.4, (bx, -(HOUSING_HW + 0.5), bz), verts=40), M_BLUE, bevel=MM(0.3))
    if hi():
        for i in range(-9, 10):
            for j in (0, 1):
                k = box(f"rel_knurl{i}{j}", (0.4, 0.5, 2 * PR(21.0)), (bx + i * 0.85, HOUSING_HW + 3.05, bz),
                        rot=(0, math.radians(45 if j else -45), 0))
                hs.cut(k, cyl_y(f"rel_trim{i}{j}", PR(21.0), 4.0, (bx, HOUSING_HW + 3.05, bz), verts=32),
                       operation="INTERSECT")
                finish(k, M_DARK, bevel=0)
    for (px, py, r) in ((728, 213, 2.4), (880, 283, 2.0)):
        x, z = P(px, py)
        finish(cyl_y(f"h_pin{px}", r, 2 * HOUSING_HW + 1.2, (x, 0.0, z), verts=16), M_BARE, bevel=MM(0.2))


# ---------------------------------------------------------------- magazine (part)
def build_magazine():
    part("magazine")
    x0, x1 = PXm(MAG_X1), PXm(MAG_X0)
    zt, zb = PZm(MAG_TOP), PZm(MAG_BOT)
    body = hs.loft_x("mag_body", [(MX(x0), MZ(zt), MZ(zb), MM(MAG_HW)), (MX(x1), MZ(zt), MZ(zb), MM(MAG_HW))],
                     power=8.0)
    finish(body, M_MAGS, bevel=MM(0.5))
    # Floor plate and its tab.
    fp = box("mag_floor", (PR(104.0), 2 * MAG_HW + 1.4, PR(10.0)), ((PXm(752.0) + PXm(856.0)) / 2, 0.0, PZm(898.0)))
    finish(fp, M_MAGS, bevel=MM(0.8))
    finish(box("mag_tab", (PR(11.0), 2 * MAG_HW - 2.0, PR(8.0)), (PXm(856.5), 0.0, PZm(899.0))), M_MAGS, bevel=MM(0.5))
    # The two pressed ribs down each side.
    for s in (1, -1):
        for px in (797.0, 818.0):
            rib = hs.cyl_z(f"mag_rib{px:.0f}{s}", MM(0.85), MM(PR(395.0)), W(PXm(px), s * MAG_HW, PZm(602.5)), verts=12)
            finish(rib, M_MAGS, bevel=0)
    # The top round in the lips (seen through the port with the bolt back): a 9 mm FMJ.
    rz = -10.6
    case_x0 = PXm(846.0)
    finish(cyl_x("top_case", 4.95, case_x0, case_x0 + 19.15, verts=24, z_mm=rz), M_BRASS, bevel=MM(0.2))
    finish(cyl_x("top_rim", 4.95, case_x0 - 0.1, case_x0 + 1.0, verts=24, z_mm=rz), M_BRASS, bevel=0)
    bullet = lathe("top_bullet", [(case_x0 + 19.0, 4.5), (case_x0 + 23.0, 4.45), (case_x0 + 26.5, 3.4),
                                  (case_x0 + 28.6, 1.9), (case_x0 + 29.4, 0.4)], z_mm=rz, verts=24)
    finish(bullet, M_JACKET, bevel=0)
    if hi():
        text("mag_mark", "MP38u40", MM(4.4), W(PXm(782.0), MAG_HW + 0.05, PZm(858.0)), (PI / 2, 0, PI), M_MARK)


# ---------------------------------------------------------------- lower housing (bakelite)
LOWER_OUT = mpoly(LOWER, 2)
PANEL_OUT = mpoly(UPPER_PANEL, 1)


def lower_f(x, y, z):
    inside_panel = -poly_sdf(x, z, PANEL_OUT)            # > 0 inside the upper panel
    k = ss(-0.0006, 0.0006, inside_panel)
    hw = F32(MM(LOWER_HW)) + k * F32(MM(PANEL_HW - LOWER_HW))
    # Ribs across the front and rear of the lower part: flat-topped ribs between grooves,
    # 3.1 mm apart (the photo's), the grooves 0.9 mm deep.
    for (xa, xb, rows) in (FRONT_RIBS, REAR_RIBS):
        xa_m, xb_m = MX(PXm(xb)), MX(PXm(xa))
        inx = ss(xa_m, xa_m + 0.0015, x) * (1.0 - ss(xb_m - 0.004, xb_m, x))
        z_top, z_bot = MZ(PZm(rows[0] - 4.5)), MZ(PZm(rows[-1] + 4.5))
        inz = ss(z_bot, z_bot + 0.0008, z) * (1.0 - ss(z_top - 0.0008, z_top, z))
        ph = (z - F32(MZ(PZm(rows[0])))) / F32(PR(9.0) / 1000.0)
        frac = ph - np.floor(ph)
        groove = ss(0.12, 0.3, frac) * (1.0 - ss(0.62, 0.8, frac))
        hw = hw - F32(0.0009) * inx * inz * groove
    return rinter(poly_sdf(x, z, LOWER_OUT), np.abs(y) - hw, F32(0.0028))


def build_lower():
    part("body")
    lo, hi_ = bounds(LOWER, 2.0, PANEL_HW + 2.0)
    ob = sculpt("lower_housing", lo, hi_, lower_f, sculpt_h(0.0005), M_RED)
    place("lower_housing", ob, 3820)
    # Screws: the front one under the step, the rear one on the panel (both sides).
    for (px, py, hw) in ((1045, 262, LOWER_HW), (1607, 252, PANEL_HW)):
        x, z = P(px, py)
        for s in (1, -1):
            finish(cyl_y(f"lh_screw{px}{s}", PR(9.0), 1.6, (x, s * (hw + 0.2), z), verts=24), M_BLUE, bevel=MM(0.4))
            if hi():
                finish(box(f"lh_slot{px}{s}", (PR(17.0), 1.0, 0.7), (x, s * (hw + 1.0), z),
                           rot=(0, math.radians(-20.0 if px < 1300 else 15.0), 0)), M_DARK, bevel=0)
    # Trigger guard (steel) and trigger.
    tg = profile("trigger_guard", GUARD, 9.0, smooth=2)
    hs.cut(tg, profile("guard_hole", GUARD_HOLE, 16.0, smooth=2))
    finish(tg, M_BLUE, bevel=MM(1.6), segments=3)
    finish(profile("trigger", TRIGGER, 6.4, smooth=2), M_BLUE, bevel=MM(1.2), segments=3)


# ---------------------------------------------------------------- grip
GRIP_OUT = mpoly(GRIP, 2)
GPANEL_OUT = mpoly(GRIP_PANEL, 2)
_ga, _gb = V((MX(PXm(1650.0)), 0, MZ(PZm(360.0)))), V((MX(PXm(1752.0)), 0, MZ(PZm(640.0))))
GRIP_AXIS = (_gb - _ga).normalized()


def grip_f(x, y, z):
    inside = -poly_sdf(x, z, GPANEL_OUT)
    k = ss(-0.0005, 0.0008, inside)
    hw = F32(0.0118) + k * F32(0.0032)
    # Grooves across the grip (perpendicular to its rake), 4.6 mm apart, on the black panels.
    s = (x - F32(_ga.x)) * F32(GRIP_AXIS.x) + (z - F32(_ga.z)) * F32(GRIP_AXIS.z)
    groove = F32(0.5) + F32(0.5) * np.cos(s * F32(2 * PI / 0.0046))
    hw = hw - k * F32(0.00062) * groove ** 3
    return rinter(poly_sdf(x, z, GRIP_OUT), np.abs(y) - hw, F32(0.0035))


def grip_panels(ob):
    """Faces on the sides inside the panel get the black bakelite; the frame round it stays blued."""
    me = ob.data
    me.materials.append(M_BLACK)
    poly = [tuple(p) for p in GPANEL_OUT]

    def inside(px, pz):
        c = False
        for i in range(len(poly)):
            (ax, az), (bx, bz) = poly[i], poly[i - 1]
            if (az > pz) != (bz > pz) and px < (bx - ax) * (pz - az) / (bz - az) + ax:
                c = not c
        return c
    idx = []
    for f in me.polygons:
        idx.append(1 if (abs(f.normal.y) > 0.4 and inside(f.center.x, f.center.z)) else f.material_index)
    me.polygons.foreach_set("material_index", idx)


def build_grip():
    part("body")
    lo, hi_ = bounds(GRIP, 2.0, 17.0)
    ob = sculpt("grip", lo, hi_, grip_f, sculpt_h(0.00042), M_BLUE)
    grip_panels(ob)
    place("grip", ob, 2760)
    gx, gz = P(*GRIP_SCREW)
    for s in (1, -1):
        finish(cyl_y(f"grip_washer{s}", PR(12.0), 1.0, (gx, s * 15.0, gz), verts=28), M_BARE, bevel=MM(0.3))
        finish(cyl_y(f"grip_screw{s}", PR(8.5), 1.0, (gx, s * 15.6, gz), verts=24), M_BLUE, bevel=MM(0.3))
        if hi():
            finish(box(f"grip_slot{s}", (0.7, 1.0, PR(15.0)), (gx, s * 16.1, gz)), M_DARK, bevel=0)


# ---------------------------------------------------------------- the folded stock
def build_stock():
    part("body")
    hx, hz = P(HINGE[0], HINGE[1])
    for s in (1, -1):
        rod = cyl_x(f"strut{s}", STRUT_R, PXm(1712.0), PXm(1212.0), verts=28, z_mm=PZm(287.5), y_mm=s * STRUT_Y)
        finish(rod, M_BLUE, bevel=0)
        finish(hs.cyl_between(f"strut_end{s}", W(PXm(1712.0), s * STRUT_Y, PZm(287.5)), W(hx, s * 19.0, hz),
                              MM(STRUT_R), verts=24), M_BLUE, bevel=0)
        bar = profile(f"strut_bar{s}", STRUT_BAR, 4.6, y_mm=s * STRUT_Y, smooth=1)
        finish(bar, M_BLUE, bevel=MM(0.9))
        kx, kz = P(1080, 287)
        finish(cyl_y(f"strut_rivet{s}", PR(7.0), 1.2, (kx, s * (STRUT_Y + 2.6), kz), verts=20), M_BARE, bevel=MM(0.3))
        finish(cyl_y(f"strut_rivet_hole{s}", PR(3.0), 1.0, (kx, s * (STRUT_Y + 3.1), kz), verts=12), M_BORE, bevel=0)
    # The butt plate, curled under the front of the gun, and its hinge to the struts.
    bp = profile("butt_plate", BUTT_PLATE, 2 * BUTT_HW, smooth=2)
    finish(bp, M_BLUE, bevel=MM(1.6), segments=3)
    kx, kz = P(1066, 300)
    finish(cyl_y("butt_hinge", PR(10.0), 2 * STRUT_Y + 3.0, (kx, 0.0, kz), verts=24), M_BLUE, bevel=MM(0.5))
    finish(profile("butt_lug", [(1060, 300), (1090, 300), (1095, 318), (1055, 316)], 2 * STRUT_Y - 4.6, smooth=0),
           M_BLUE, bevel=MM(0.6))
    # The knurled lock under the plate.
    bx, bz = P(1080, 352)
    finish(profile("butt_lock_web", [(1068, 326), (1092, 328), (1090, 345), (1070, 345)], 10.0, smooth=0), M_BLUE,
           bevel=MM(0.5))
    finish(cyl_x("butt_lock", PR(9.0), PXm(1104.0), PXm(1056.0), verts=32, z_mm=bz), M_BLUE, bevel=MM(0.5))
    if hi():
        for i in range(36):
            a = 2 * PI * i / 36
            r = PR(9.0)
            k = box(f"lock_knurl{i}", (PXm(1056.0) - PXm(1104.0) - 2.0, 0.5, 0.7),
                    ((PXm(1056.0) + PXm(1104.0)) / 2, r * math.sin(a), bz + r * math.cos(a)), rot=(-a, 0, 0))
            finish(k, M_DARK, bevel=0)
        text("strut_mark", "112", MM(3.4), W(PXm(1135.0), STRUT_Y + 2.35, PZm(296.0)), (PI / 2, 0, PI), M_MARK)


# ---------------------------------------------------------------- bolt and cocking handle (part "slide")
def build_slide():
    """Built where the photo shows it (bolt home); moved back to the sear (cocked) unless --overlay."""
    part("slide")
    face = 0.0
    bolt = lathe("bolt", [(PXm(1257.0), BOLT_R - 0.6), (PXm(1256.0), BOLT_R), (face - 1.0, BOLT_R),
                          (face, BOLT_R - 0.8)], verts=48)
    finish(bolt, M_BARE, bevel=0)
    finish(cyl_x("bolt_face", 5.2, face - 0.3, face + 0.2, verts=24), M_DARK, bevel=0)
    finish(cyl_x("firing_pin", 1.0, face, face + 1.2, verts=12), M_BARE, bevel=0)
    # Extractor groove on the right, seen through the port.
    finish(box("extractor", (18.0, 1.0, 3.0), (-9.0, -(BOLT_R - 0.2), 5.0)), M_DARK, bevel=0)
    # The handle: a stem out of the slot and the round knob, flat faced.
    kx, kz = P(KNOB[0], KNOB[1])
    kr = PR(KNOB[2])
    stem = hs.cyl_between("handle_stem", W(kx, BOLT_R - 2.0, PZm(172.0)), W(kx, TUBE_R + 6.0, kz), MM(3.6), verts=20)
    PART_OF[stem.name] = "slide"
    finish(stem, M_BLUE, bevel=0)
    knob = hs.lathe_x("handle_knob", [(MM(-4.4), MM(kr - 1.5)), (MM(-3.8), MM(kr)), (MM(1.6), MM(kr)),
                                      (MM(3.0), MM(kr - 1.2)), (MM(3.4), MM(kr * 0.55)), (MM(3.5), 0.0001)], verts=48)
    knob.data.transform(Matrix.Rotation(PI / 2, 4, "Z"))   # axis along +Y (out of the left side)
    knob.location = W(kx, TUBE_R + 8.4, kz)
    finish(knob, M_BLUE, bevel=0)


def slide_offset():
    return 0.0 if args.overlay else -COCKED_MM


# ---------------------------------------------------------------- build
def build(detail, name):
    hs.set_detail(detail)
    PART_OF.clear()
    build_front()
    build_receiver()
    build_housing()
    build_magazine()
    build_lower()
    build_grip()
    build_stock()
    build_slide()
    bpy.ops.object.select_all(action="DESELECT")
    for ob in hs.PARTS:
        ob.select_set(True)
    bpy.context.view_layer.objects.active = hs.PARTS[0]
    bpy.ops.object.convert(target="MESH")
    off = MM(slide_offset())
    for ob in list(hs.PARTS):
        pname = PART_OF.get(ob.name, "body")
        pid = PART_IDS[pname]
        attr = ob.data.attributes.new("part_id", "INT", "FACE")
        attr.data.foreach_set("value", [pid] * len(ob.data.polygons))
        if pname == "slide" and off:
            ob.data.transform(Matrix.Translation((off, 0, 0)))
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
    print(f"mp40 {detail['name']}: {bakeutil.tri_count(joined)} tris")
    return joined


# Moved apart for the bake (the parts nest inside each other).
EXPLODE = {"body": 0.0, "slide": 0.4, "magazine": -0.4}


def explode(ob, sign):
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
        print(f"mp40: part {pname}: {bakeutil.tri_count(ob)} tris")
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


def print_data():
    """WeaponData numbers in Godot's weapon space (x, y = up, z = right)."""
    def g(x, y, z):
        bx, by, bz = W(x, y, z)
        return f"Vector3({bx:.4f}, {bz:.4f}, {-by:.4f})"
    print("muzzle_point =", g(MUZZLE_X, 0.0, 0.0))
    print("ejection_point =", g((PORT[0] + PORT[1]) / 2 - 8.0, -TUBE_R + 2.0, 6.0))
    rx = PXm(1250.0)
    fx = PXm(112.0)
    print("rear leaf x (m) =", f"{MX(rx):.4f}", " front post x =", f"{MX(fx):.4f}", " sight z =", f"{MZ(SIGHT_Z):.4f}")
    for name, x in (("ads_eye_position", rx - 283.0), ("ads_look_target", 1000.0)):
        print(name, "=", f"Vector3({MX(x):.4f}, {MZ(SIGHT_Z):.4f}, 0)")
    print("grip_pivot =", g(*P(1660, 400), 0.0)[:0] or g(P(1660, 400)[0], 0.0, P(1660, 400)[1]))
    print("slide_travel =", f"{-COCKED_MM / 1000.0:.4f}")
    print("magazine centre =", g((PXm(MAG_X0) + PXm(MAG_X1)) / 2, 0.0, PZm((MAG_TOP + MAG_BOT) / 2)))
    print("grip top (arms) =", f"({MX(PXm(GRIP_TOP_PX[0])):.4f}, 0, {MZ(PZm(GRIP_TOP_PX[1])):.4f})",
          " axis =", f"({GRIP_AXIS.x:.4f}, 0, {GRIP_AXIS.z:.4f})")
    print("housing (support hand) front/rear x =", f"{MX(PXm(746.0)):.4f} / {MX(PXm(868.0)):.4f}",
          " top/bottom z =", f"{MZ(PZm(230.0)):.4f} / {MZ(PZm(392.0)):.4f}")
    print("trigger face (finger) =", g(*P(1526, 392)[:1], 0.0, P(1526, 392)[1]))
    print("overall length mm =", MUZZLE_X - PXm(1818.0), " barrel mm =", MUZZLE_X)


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
    ramp.color_ramp.elements[0].position = 0.0
    ramp.color_ramp.elements[0].color = (0.2, 0.205, 0.215, 1)
    hz = ramp.color_ramp.elements.new(0.3)
    hz.color = (0.1, 0.102, 0.11, 1)
    ramp.color_ramp.elements[2].position = 0.75
    ramp.color_ramp.elements[2].color = (0.62, 0.63, 0.66, 1)
    nt.links.new(ramp.outputs["Color"], bg.inputs["Color"])
    scene.world = world

    floor = hs.link(bpy.data.objects.new("floor", bpy.data.meshes.new("floor")))
    bm = bmesh.new()
    bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=3.0)
    bm.to_mesh(floor.data)
    bm.free()
    floor.location = (0, 0, MZ(-280.0))
    floor.data.materials.append(mat("floor", (0.008, 0.0085, 0.009), 0.55, 0.0))

    def area(name, loc, energy, size, color=(1, 1, 1), aim=(0.0, 0, -0.06), sy=None):
        ld = bpy.data.lights.new(name, "AREA")
        ld.energy, ld.color = energy, color
        ld.shape = "RECTANGLE"
        ld.size = size
        ld.size_y = sy or size
        ob = hs.link(bpy.data.objects.new(name, ld))
        ob.location = loc
        ob.rotation_euler = (V(aim) - V(loc)).to_track_quat("-Z", "Y").to_euler()

    area("key", (-0.3, 1.1, 0.9), 60, 1.8, sy=0.6)
    area("strip_top", (0.0, 0.0, 1.0), 40, 2.2, sy=0.2)
    area("fill", (0.4, -1.1, 0.3), 30, 1.4, (0.75, 0.85, 1.0))
    area("rim", (1.2, 0.3, 0.4), 35, 0.7, (1.0, 0.82, 0.62))
    area("kick", (-1.2, -0.3, 0.1), 25, 0.8, (0.9, 0.95, 1.0))
    cam = hs.link(bpy.data.objects.new("cam", bpy.data.cameras.new("cam")))
    scene.camera = cam
    return cam


def shoot(cam, path, loc, target, lens=50, fov_deg=None, fstop=0.0):
    d = cam.data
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
    d.clip_start = 0.005
    cam.location = loc
    cam.rotation_euler = (V(target) - V(loc)).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    print(f"mp40: rendered {path}")


def render_previews(stem):
    cam = setup_render(args.samples, args.res)
    c = V(W(-20.0, 0.0, -60.0))
    shots = {
        "left": ((c.x, 2.0, c.z), (c.x, 0, c.z), 60, None, 0.0),
        "side": ((c.x, -2.0, c.z), (c.x, 0, c.z), 60, None, 0.0),
        "beauty": ((c.x - 0.45, 0.75, c.z + 0.32), (c.x, 0, c.z), 50, None, 5.6),
        "beauty_right": ((c.x + 0.5, -0.75, c.z + 0.3), (c.x, 0, c.z), 50, None, 5.6),
        "receiver": ((MX(PXm(1300.0)) - 0.05, 0.26, MZ(40.0)), W(PXm(1150.0), 10.0, -30.0), 50, None, 4.0),
        "muzzle": ((MX(330.0), 0.16, MZ(40.0)), W(160.0, 0.0, 5.0), 50, None, 4.0),
        "top": ((c.x, 0.001, c.z + 1.6), (c.x, 0, c.z), 60, None, 0.0),
        # Roughly the player's hip view (viewmodel_mp40.tres eye, glTF -> Blender).
        "fp": ((-0.47, 0.19, 0.17), (0.75, 0.14, 0.09), None, 60, 0.0),
    }
    only = [s for s in args.only.split(",") if s]
    for key, (loc, target, lens, fov, fstop) in shots.items():
        if only and key not in only:
            continue
        shoot(cam, f"{stem}_{key}.png", loc, target, lens=lens or 50, fov_deg=fov, fstop=fstop)


# The photo's scale and where the gun's mm frame sits in it.
REF = {"px_mm": PX_MM, "x0_px": X0_PX, "bore_py": BORE_PY, "w": 1920, "h": 1005}


def render_overlay(path):
    """Orthographic left view at the photo's scale; with --photo, its outline drawn over the photo."""
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 2
    scene.cycles.use_denoising = False
    scene.render.film_transparent = True
    Wd, Hd = REF["w"], REF["h"]
    scene.render.resolution_x, scene.render.resolution_y = Wd, Hd
    scene.view_settings.view_transform = "Standard"
    cam = hs.link(bpy.data.objects.new("cam", bpy.data.cameras.new("cam")))
    scene.camera = cam
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = Wd / REF["px_mm"] / 1000.0
    cx_mm = (REF["x0_px"] - Wd / 2) / REF["px_mm"]
    cz_mm = (REF["bore_py"] - Hd / 2) / REF["px_mm"]
    cx, cz = MX(cx_mm), MZ(cz_mm)
    cam.location = (cx, 1.0, cz)
    cam.rotation_euler = (V((cx, 0, cz)) - V((cx, 1.0, cz))).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    print(f"mp40: overlay render {path}")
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
    edge = edge | np.roll(edge, 1, 0) | np.roll(edge, 1, 1)
    out = pp.copy()
    out[m] = out[m] * 0.75 + np.array([0.0, 0.25, 0.35]) * 0.25
    out[edge] = (1.0, 0.0, 0.0)
    res = bpy.data.images.new("overlay", Wd, Hd, alpha=True)
    rgba = np.concatenate([out, np.ones((Hd, Wd, 1), np.float32)], axis=2)[::-1]
    res.pixels = rgba.ravel().tolist()
    res.filepath_raw = path
    res.file_format = "PNG"
    res.save()
    print(f"mp40: overlay over the photo {path}")


# ---------------------------------------------------------------- run
if args.fast:
    args.samples = min(args.samples, 24)
if args.print_data:
    print_data()
elif args.from_gltf:
    bpy.ops.import_scene.gltf(filepath=args.from_gltf)
    render_previews(args.preview.rsplit(".", 1)[0])
elif args.out:
    high = build(hs.HIGH, "mp40_high")
    low = build(hs.LOW, "mp40_low")
    bakeutil.unwrap(low, boost={M_BLUE.name: 1.25, M_TUBE.name: 1.25, M_MAGS.name: 1.1, M_PHOS.name: 0.6,
                                M_BARE.name: 0.8, M_DARK.name: 0.8, M_BORE.name: 0.3, M_RED.name: 1.3,
                                M_BLACK.name: 1.3, M_BRASS.name: 0.6, M_JACKET.name: 0.5, M_MARK.name: 1.5,
                                M_CAP.name: 3.82}, angle_deg=35.0, margin=.00155)
    tex_dir = os.path.join(os.path.dirname(os.path.abspath(args.out)), "textures")
    explode(high, 1)
    explode(low, 1)
    tex = bakeutil.bake_finished(high, low, MATERIALS, args.tex, tex_dir, "mp40",
                                 os.path.join(HERE, "finish.py"), args.maps, spread=EXPLODE.values(),
                                 cage=0.0010, ray=0.004)
    bpy.data.objects.remove(high)
    explode(low, -1)
    bakeutil.apply_baked_material(low, tex, "mp40", emission_strength=1.0)
    objs = split_parts(low)
    export(objs, args.out)
    print(f"mp40: exported {args.out}")
    if args.preview:
        for ob in list(bpy.data.objects):
            bpy.data.objects.remove(ob)
        g = bpy.data.node_groups.get("glTF Material Output")
        if g:
            bpy.data.node_groups.remove(g)
        bpy.ops.import_scene.gltf(filepath=args.out)
        render_previews(args.preview.rsplit(".", 1)[0])
elif args.preview or args.overlay:
    high = build(hs.HIGH, "mp40_high")
    if args.overlay:
        render_overlay(args.overlay)
    else:
        render_previews(args.preview.rsplit(".", 1)[0])
