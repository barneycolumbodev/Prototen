"""The Governor: a big-bore lever action, traced from a photo of a real Henry Big Boy (owner, 2026-12-04).

Owner brief (2026-12-04): "for the governor, use a photo of a Henry big boy tactical, and I need you
to ensure it ACTUALLY has a lever". The first Governor (2026-11-18) was a Marlin-style "tactical
lever" with a pistol grip, and its lever was only a small loop round the trigger. This one is the
Henry: a straight wrist and a large-loop lever you can put a gloved hand through.

Traced, not guessed: every outline is in pixels of "Henry-Big-Boy-Steel-Carbine.jpg" (Picanox,
Wikimedia Commons, CC BY-SA 4.0; the right side of a real Henry Big Boy Steel Carbine with the
large-loop lever), turned 0.55 degrees so the bore is level (row 59.0). Scale: 902 px from butt to
muzzle over the carbine's 34 in (863.6 mm) = 1.0445 px/mm. trace.py cuts the gun out of the wooden
floor (GrabCut) and reads the silhouettes into outline.json; the barrel's taper, the fore-end's top
edge, the ejection port, the screws, the bolt, the trigger and the lever's bow were read off
gridded crops of the levelled photo. `--overlay out.png --photo <levelled photo> --mask <silhouette>`
renders the model's right view at the photo's scale over the photo.

Finished as Henry's tactical Big Boy, the X Model: black synthetic stock and fore-end with stippled
panels and M-LOK slots, a Picatinny section under the fore-end, a thick rubber pad, sling studs, a
threaded muzzle with its thread cap, fibre-optic sights (red front, green rear dots), a side loading
gate on the right as well as the tube, and a blued receiver, lever and barrel. The game keeps it a
.45-70 (design §4.9).

The lever is a real lever: the large loop behind (the fingers go through it), the bow round the
trigger, the arm along the receiver's underside to the pivot screw, one smooth steel part (an SDF
sculpt) that swings about the pivot.

Parts (per-face part id, split after the bake):
  body       everything that doesn't move
  lever      the lever: swings down and forward about the pivot screw on every cycle (lever_hinge)
  bolt       the bolt in the ejection port: runs back with the lever (bolt_travel)
  hammer     the hammer, modelled cocked: falls 34 degrees on the shot (hammer_hinge)
  stock      the butt behind BUTT_SPLIT (hidden while aiming)
  load_round a .45-70 at the loading gate, shown going in during reloads

Axes: +X = muzzle, +Z = up, -Y = the gun's RIGHT side (the photographed side). Origin = the bore
axis above the trigger (photo x 389), so the firing hand on the wrist sits where the lever hand-bend
expects it (src/body/suit_paint.gdshader: bend_ramp). Units: metres.

Run:
  python3 raw_assets/weapons/governor/trace.py --photo <Henry-Big-Boy-Steel-Carbine.jpg>   (writes outline.json)
  tools/blender.sh raw_assets/weapons/governor/build.py --out assets/weapons/governor/governor.gltf --tex 4096 \\
      --preview docs/previews/governor.png
  Fast look at the procedural HIGH model (no bake): --preview /tmp/governor.png [--only side,fp] [--fast]
  Lever check: --preview /tmp/governor.png --lever 52 (the lever open, the bolt back)
  Photo match: --overlay /tmp/governor_overlay.png --photo <levelled photo> --mask <silhouette>
      (both from trace.py --save-levelled / --save-mask)
"""
import argparse
import json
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
ap.add_argument("--maps", default="/tmp/governor_maps", help="scratch maps for finish.py")
ap.add_argument("--preview", default="", help="preview stem; renders <stem>_<shot>.png")
ap.add_argument("--samples", type=int, default=96)
ap.add_argument("--res", default="1600x900")
ap.add_argument("--only", default="", help="comma list of preview shots to render")
ap.add_argument("--fast", action="store_true", help="coarse sculpts and few samples (look only)")
ap.add_argument("--lever", type=float, default=0.0, help="preview with the lever open this many degrees")
ap.add_argument("--from-gltf", default="", help="render --preview shots from an exported glTF (no bake); --lever throws the lever")
ap.add_argument("--overlay", default="", help="render the right view at the photo's scale to this png")
ap.add_argument("--photo", default="", help="levelled photo to composite the overlay on")
ap.add_argument("--mask", default="", help="the photo's gun silhouette (trace.py --save-mask) for the overlay")
ap.add_argument("--tri-report", action="store_true", help="list the heaviest parts of the game mesh")
ap.add_argument("--low-stock", type=int, default=2850)
ap.add_argument("--low-fore", type=int, default=1500)
ap.add_argument("--low-lever", type=int, default=1800)
args = ap.parse_args(argv)

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
V = Vector
mat = hs.material
PI = math.pi
F32 = np.float32

# ---------------------------------------------------------------- materials
# The X Model's finish: deep-blued steel (receiver, lever, hammer, barrel), a matte black synthetic
# stock and fore-end with stippled panels, a black rubber pad, bright steel in the bolt.
M_BLUED = mat("blued_steel", (0.022, 0.024, 0.03), 0.3, 1.0, wear=(0.42, 0.43, 0.46), wear_rough=0.2,
              brushed=0.015, bump_scale=1200, bump_strength=0.02)
M_BARREL = mat("barrel_blued", (0.02, 0.022, 0.027), 0.28, 1.0, wear=(0.4, 0.41, 0.44), wear_rough=0.2,
               brushed=0.03)
# No pointiness wear on the sculpted parts (the sculpt's fine facets read as speckled wear).
M_SYNTH = mat("black_synthetic", (0.017, 0.018, 0.02), 0.62, 0.0, bump_scale=1700, bump_strength=0.08)
M_STIPPLE = mat("synthetic_stipple", (0.014, 0.015, 0.016), 0.82, 0.0, bump_scale=520, bump_strength=0.55)
M_RUBBER = mat("rubber", (0.012, 0.012, 0.013), 0.88, 0.0, bump_scale=600, bump_strength=0.25)
M_STEEL = mat("bright_steel", (0.56, 0.56, 0.57), 0.24, 1.0, wear=(0.7, 0.7, 0.72), wear_rough=0.16, brushed=0.05)
M_SCREW = mat("screw_blued", (0.03, 0.032, 0.04), 0.32, 1.0, wear=(0.5, 0.5, 0.52), wear_rough=0.22)
M_DARK = mat("port_dark", (0.004, 0.004, 0.005), 0.8, 0.0)
M_BRASS = mat("brass", (0.8, 0.58, 0.25), 0.25, 1.0, wear=(0.95, 0.8, 0.5), wear_rough=0.14)
M_LEAD = mat("lead", (0.32, 0.32, 0.34), 0.5, 0.6)
M_MARK = mat("engraving", (0.34, 0.35, 0.37), 0.42, 1.0)
M_FIBER_R = mat("fiber_red", (1.0, 0.12, 0.05), 0.3, 0.0, emission=((1.0, 0.12, 0.04), 7.0))
M_FIBER_G = mat("fiber_green", (0.3, 1.0, 0.15), 0.3, 0.0, emission=((0.3, 1.0, 0.12), 5.0))
MATERIALS = [M_BLUED, M_BARREL, M_SYNTH, M_STIPPLE, M_RUBBER, M_STEEL, M_SCREW, M_DARK, M_BRASS, M_LEAD, M_MARK,
             M_FIBER_R, M_FIBER_G]

# ---------------------------------------------------------------- the trace
PX_MM = 1.0445         # photo pixels per millimetre (863.6 mm over 902 px)
X0_PX = 389.0          # photo x of the weapon origin (over the trigger)
BORE_PY = 59.0         # photo row of the bore axis (levelled copy)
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


_COLS = sorted((int(k), v) for k, v in TRACE["columns"].items())
_CX = np.array([c[0] for c in _COLS], float)
_CB = np.array([c[1][1] for c in _COLS], float)


def col_bottom(px):
    """Bottom row of the silhouette at photo column px."""
    return float(np.interp(px, _CX, _CB))


REC_HW = 0.0152            # receiver half width (30.5 mm)
REC_FRONT_PX = 501.0       # the receiver's front face (the barrel and fore-end start here)
MUZZLE_X = PX(922.5)
BUTT_SPLIT = PX(232)       # stock part behind here (hidden while aiming)
LEVER_PIVOT = (433.7, 99.5)            # the lever's pivot screw (photo px)
HAMMER_PIVOT = (381.0, 84.0)           # the hammer screw (photo px)
HAMMER_COCK_DEG = 34.0                 # modelled cocked: the photo shows it down
PORT = (429.5, 478.0, 46.8, 61.0)      # ejection port (px x0, x1, y0, y1)
BOLT_Z = PZ(55.1)                      # bolt axis (it shows 51.8 to 58.5 in the port)
BOLT_R = 0.0068
BOLT_X0, BOLT_X1 = PX(424), PX(480)    # rear (inside; clear of the cocked hammer when back) and face
BOLT_TRAVEL = 0.052
GATE = [(452, 72), (493, 72), (497, 79), (493, 87), (452, 87), (449, 79.5)]
TUBE_Z = PZ(76.0)                      # magazine tube axis: 16 mm under the bore
TUBE_R = MM(8.9)
TUBE_X0, TUBE_X1 = PX(500), PX(887)
FORE_X0, FORE_X1 = PX(501.5), PX(688)
CAP_X1 = PX(706.5)                     # the fore-end cap and barrel band
SIGHT_Z = 0.0182                       # sight line: front fibre centre = rear green dots = ADS eye
PART_IDS = {"body": 0, "lever": 1, "bolt": 2, "hammer": 3, "stock": 4, "load_round": 5}
CURRENT = ["body"]
PART_OF = {}


def barrel_r(x):
    """The barrel's radius (m) at weapon x: 22.4 mm across at the receiver, 15.2 at the muzzle (the
    photo's top edge over the bore; the semi-buckhorn sight's leaf spring left out)."""
    return float(np.interp(x, [PX(497), PX(560), PX(620), PX(700), PX(905)],
                           [0.0112, 0.0104, 0.0093, 0.0084, 0.0076]))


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


def clip(pts, keep):
    """Sutherland-Hodgman: the polygon pts clipped by half-planes keep = [(axis, value, sign)], e.g.
    (0, 501, -1) keeps photo columns <= 501."""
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


def chaikin(pts, n=2):
    p = np.asarray(pts, float)
    for _ in range(n):
        q = np.roll(p, -1, 0)
        p = np.stack([0.75 * p + 0.25 * q, 0.25 * p + 0.75 * q], 1).reshape(-1, 2)
    return p


def traced(pts):
    return [P(*p) for p in pts]


def profile(name, pts_px, width, y=0.0, smooth=1):
    """Side outline (photo px) extruded across Y."""
    xz = chaikin(traced(pts_px), smooth) if smooth else traced(pts_px)
    return hs.side_profile(name, [tuple(p) for p in xz], width, y=y)


def screw(name, px, py, r_px, y_out, slot_deg=30.0, m=M_SCREW, sides=(-1, 1)):
    """A slotted screw head on the receiver's flat (both sides unless told)."""
    x, z = P(px, py)
    for s in sides:
        head = hs.cyl_y(f"{name}{s}", MM(r_px), 0.0014, (x, s * (y_out + 0.0004), z), verts=24)
        a = math.radians(slot_deg)
        hs.cut(head, hs.box(f"{name}{s}_slot", (MM(2 * r_px) + 0.002, 0.0012, 0.00075),
                            (x, s * (y_out + 0.0011), z), (0, a, 0)))
        finish(head, m, bevel=0.00016)


def rot_px(pts, pivot, deg):
    """Photo points turned `deg` about `pivot` (positive: the top goes back, as Godot's +Z)."""
    a = math.radians(deg)
    c, s = math.cos(a), math.sin(a)
    out = []
    for px, py in pts:
        dx, dz = px - pivot[0], -(py - pivot[1])
        out.append((pivot[0] + dx * c - dz * s, pivot[1] - (dx * s + dz * c)))
    return out


# ---------------------------------------------------------------- SDF helpers (as the SPAS-12's)
def ss(e0, e1, t):
    t = np.clip((t - F32(e0)) / F32(e1 - e0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def rinter(a, b, r):
    a = a + F32(r)
    b = b + F32(r)
    return np.sqrt(np.maximum(a, 0) ** 2 + np.maximum(b, 0) ** 2) + np.minimum(np.maximum(a, b), 0) - F32(r)


def smin(a, b, k):
    h = np.clip(0.5 + 0.5 * (b - a) / F32(k), 0.0, 1.0)
    return b + (a - b) * h - F32(k) * h * (1.0 - h)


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
    print(f"governor: sculpting {name} on {grid.shape} ({grid.size / 1e6:.1f} M cells)")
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
    if ob.name == "fore_end_low":
        dec.use_collapse_triangulate = True
    dec.ratio = min(1.0, tris / max(1, 2 * len(ob.data.polygons)))
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.convert(target="MESH")
    return ob


def sculpted(name, lo, hi_, model, m, h_high, low_tris):
    if hi():
        return sculpt(name + "_high", lo, hi_, model, 2.2 * h_high if args.fast else h_high, m)
    # Resolve both walls around the barrel channel before reducing the fore-end.
    step = 0.00073 if name == "fore_end" else 0.0011
    return decimated(sculpt(name + "_low", lo, hi_, model, step, m), low_tris)


def panel_model(body, panel, lo, hi_):
    """A stippled panel: the part's surface lifted 0.25 mm inside a side outline (baked as M_STIPPLE)."""
    m = sdf.Model()

    def f(x, y, z):
        return np.maximum(body(x, y, z) - F32(0.00025), poly_sdf(x, z, panel) + F32(0.0004))
    m.add(FnPrim(lo, hi_, f))
    return m


# ---------------------------------------------------------------- stock and butt pad (sculpts)
def smooth_ring(pts, window=7, n=2, step=2.0):
    """A traced outline without its pixel staircase: resampled every `step` px, a circular moving
    average over `window` samples, then Chaikin."""
    p = np.asarray(pts, float)
    seg = np.linalg.norm(np.roll(p, -1, 0) - p, axis=1)
    t = np.r_[0.0, np.cumsum(seg)]
    q = np.vstack([p, p[:1]])
    u = np.arange(0.0, t[-1], step)
    p = np.stack([np.interp(u, t, q[:, 0]), np.interp(u, t, q[:, 1])], 1)
    k = np.ones(window) / window
    w = window // 2
    p = np.stack([np.convolve(np.r_[p[-w:, i], p[:, i], p[:w, i]], k, "valid") for i in (0, 1)], 1)
    return [tuple(r) for r in chaikin(p, n)]


STOCK_OUT = traced(smooth_ring(T("stock"), 5, 1))
PAD_OUT = traced(smooth_ring(T("pad"), 3, 1))
STOCK_LO = (PX(46), -0.0225, PZ(218))
STOCK_HI = (PX(377), 0.0225, PZ(55))
# The stippled panel on each side of the wrist (where the photo's walnut is chequered).
WRIST_PANEL = chaikin(traced([(366, 68), (368, 97), (330, 112), (290, 127), (246, 146), (262, 128), (300, 101),
                              (336, 84)]), 2)
WRIST_LO, WRIST_HI = (PX(240), -0.0225, PZ(150)), (PX(372), 0.0225, PZ(62))


def stock_hw(x):
    """42 mm across the butt, 35 at the comb's nose, 31.5 at the wrist (the receiver is 30.5)."""
    hw = F32(0.0210) + (F32(0.0176) - F32(0.0210)) * ss(PX(130), PX(260), x)
    return hw + (F32(0.0158) - F32(0.0176)) * ss(PX(260), PX(330), x)


def stock_body(x, y, z):
    r = F32(0.0068) + F32(0.0050) * ss(PX(250), PX(340), x)     # the wrist is rounder
    return rinter(poly_sdf(x, z, STOCK_OUT), np.abs(y) - stock_hw(x), r)


def stock_model():
    m = sdf.Model()
    m.add(FnPrim(STOCK_LO, STOCK_HI, stock_body))

    def detail(fv, x, y, z):
        # A shallow border groove round the wrist panel (the panel itself is the stipple shell).
        return carve(fv, np.abs(poly_sdf(x, z, WRIST_PANEL)) - F32(0.0006), 0.0005)
    # The groove is narrower than the low sculpt's voxel spacing. Project
    # it from the high surface instead of splitting the wrist along it.
    if hi():
        m.fn(WRIST_LO, WRIST_HI, detail)
    return m


def split_x(ob, x):
    """Cuts a mesh at the plane X = x into the piece behind (returned) and the piece ahead (ob), from
    one mesh, so the two halves meet vertex for vertex."""
    back = ob.copy()
    back.data = ob.data.copy()
    back.name = ob.name + "_butt"
    hs.link(back)
    for o, clear_inner in ((ob, True), (back, False)):
        bm = bmesh.new()
        bm.from_mesh(o.data)
        geom = list(bm.verts) + list(bm.edges) + list(bm.faces)
        cut = bmesh.ops.bisect_plane(bm, geom=geom, plane_co=(x, 0, 0), plane_no=(1, 0, 0),
                                     clear_inner=clear_inner, clear_outer=not clear_inner)
        # The game hides the back half in aim. Cap the wrist as well as
        # the stock so pulling the stock away cannot expose the interior.
        rim = [e for e in cut["geom_cut"] if isinstance(e, bmesh.types.BMEdge) and e.is_boundary]
        bmesh.ops.holes_fill(bm, edges=rim)
        bm.to_mesh(o.data)
        bm.free()
    hs.PARTS.append(back)
    return back


def pad_model():
    m = sdf.Model()
    lo, hi_ = (PX(17), -0.0225, PZ(225)), (PX(54), 0.0225, PZ(89))

    def f(x, y, z):
        return rinter(poly_sdf(x, z, PAD_OUT), np.abs(y) - F32(0.0212), 0.0062)
    m.add(FnPrim(lo, hi_, f))

    def detail(fv, x, y, z):
        # The seam to the stock and a moulded line round the pad's face.
        k = (PX(51.4) - PX(48.5)) / (PZ(222) - PZ(93))
        xf = F32(PX(48.5)) + (z - F32(PZ(93))) * F32(k)
        fv = carve(fv, np.abs(x - xf) - F32(0.0005), 0.0008)
        xb = F32(PX(27.5)) + (z - F32(PZ(93))) * F32(k)
        return carve(fv, np.abs(x - xb) - F32(0.0004), 0.0004)
    m.fn(lo, hi_, detail)
    return m, lo, hi_


def build_stock():
    whole = sculpted("stock", STOCK_LO, STOCK_HI, stock_model(), M_SYNTH, 0.0005, args.low_stock)
    PART_OF[split_x(whole, BUTT_SPLIT).name] = "stock"
    if hi():
        part("body")
        sculpt("wrist_stipple", WRIST_LO, WRIST_HI, panel_model(stock_body, WRIST_PANEL, WRIST_LO, WRIST_HI),
               0.0005 * (2.2 if args.fast else 1.0), M_STIPPLE)
    part("stock")
    pm, lo, hi_ = pad_model()
    sculpted("butt_pad", lo, hi_, pm, M_RUBBER, 0.0005, 700)
    # Sling stud under the butt (photo 116, 200).
    x, z = P(116, 199.5)
    stud = hs.cyl_between("butt_stud", V((x - 0.0012, 0, z + 0.004)), V((x + 0.0012, 0, z - 0.0042)), 0.0034, verts=16)
    finish(stud, M_SCREW, bevel=0.0004)
    part("body")


# ---------------------------------------------------------------- receiver
def build_receiver():
    rec = profile("receiver", clip(T("receiver"), [(0, REC_FRONT_PX, -1)]), 2 * REC_HW, smooth=1)
    # Ejection port on the right: a rounded slot through the wall.
    x0, x1, y0, y1 = PORT
    port = [(x0 + 3, y0), (x1 - 3, y0), (x1, y0 + 3), (x1, y1 - 3), (x1 - 3, y1), (x0 + 3, y1), (x0, y1 - 3),
            (x0, y0 + 3)]
    hs.cut(rec, profile("port_cut", port, 0.024, y=-REC_HW, smooth=1))
    # The hammer's slot in the top of the tang.
    hs.cut(rec, hs.box("hammer_slot", (PX(392) - PX(358), 0.0088, 0.016), ((PX(358) + PX(392)) / 2, 0, PZ(46))))
    # The side loading gate's recess (the gate plate sits in it).
    hs.cut(rec, profile("gate_recess", GATE, 0.0016, y=-REC_HW, smooth=1))
    finish(rec, M_BLUED, bevel=0.0024, segments=4, angle=40)
    # The pivot lug under the front (the lever's head turns inside it).
    lx, lz = P(*LEVER_PIVOT)
    finish(hs.cyl_y("pivot_lug", MM(7.2), 2 * REC_HW, (lx, 0, lz), verts=32), M_BLUED, bevel=0.0012)
    # Inside the receiver behind the port (seen when the bolt is back).
    finish(hs.box("rec_inside", (PX(x1) - PX(x0) + 0.002, 0.004, PZ(y0) - PZ(y1) + 0.002),
                  ((PX(x0) + PX(x1)) / 2, -0.0015, (PZ(y0) + PZ(y1)) / 2)), M_DARK, bevel=0)
    finish(hs.cyl_x("chamber_mouth", 0.0067, PX(478), PX(481), verts=24, z=0.0), M_DARK, bevel=0)
    # Loading gate (X Model): a spring door with its screw; a cartridge's width of slot at the front.
    gate = profile("loading_gate", GATE, 0.0010, y=-REC_HW + 0.0004, smooth=1)
    gx, gz = P(486, 79.5)
    hs.cut(gate, hs.box("gate_slot", (0.012, 0.004, 0.0108), (gx, -REC_HW, gz)))
    finish(gate, M_BLUED, bevel=0.0004)
    screw("gate_screw", 458, 79.5, 2.6, REC_HW - 0.0003, sides=(-1,))
    # Screws: the tang screw, the hammer screw, the lever's pivot screw.
    screw("tang_screw", 390, 67.8, 3.0, REC_HW, 20)
    screw("hammer_screw", *HAMMER_PIVOT, 3.0, REC_HW, 65)
    screw("lever_screw", *LEVER_PIVOT, 3.4, REC_HW, 10)
    # The top slopes one photo pixel between the rear and front pairs.
    # Seat the slotted plugs against it, visible just beyond the hammer.
    for i, (px, deg) in enumerate(((404, 23), (425, 67), (462, 38), (481, -7))):
        x, z = PX(px), PZ(41 + (px - 384.75) / 99.35)
        seat = hs.cyl_z(f"plug_seat{i}", .00278, .00061, (x, 0, z - .0002), verts=32)
        finish(seat, M_DARK, bevel=0)
        plug = hs.cyl_z(f"top_plug{i}", .00234, .001, (x, 0, z + .00009), verts=32)
        hs.cut(plug, hs.box(f"top_slot{i}", (.0057, .00081, .00079),
                            (x, 0, z + .00056), (0, 0, math.radians(deg))))
        finish(plug, M_SCREW, bevel=.00013)
    # Markings: calibre on the left of the receiver, a serial on the right under the port.
    text("mark_cal", "45-70 GOVT", 0.0033, (PX(450), REC_HW + 0.00005, PZ(86)), (PI / 2, 0, PI))
    text("mark_serial", "GV0417X", 0.0024, (PX(432), -REC_HW - 0.00005, PZ(70)), (PI / 2, 0, 0))


def build_bolt():
    part("bolt")
    finish(hs.cyl_x("bolt", BOLT_R, BOLT_X0, BOLT_X1, verts=32, z=BOLT_Z), M_STEEL, bevel=0.0008)
    # The extractor on the right and the bolt's long relief cut (the dark line in the port).
    finish(hs.box("extractor", (0.016, 0.0016, 0.0034), (BOLT_X1 - 0.009, -BOLT_R + 0.0002, BOLT_Z + 0.0005)),
           M_STEEL, bevel=0.0003)
    finish(hs.box("bolt_relief", (BOLT_X1 - BOLT_X0 - 0.016, 0.0012, 0.0018),
                  ((BOLT_X0 + BOLT_X1) / 2 - 0.006, -BOLT_R + 0.0004, BOLT_Z - 0.0021)), M_DARK, bevel=0)
    part("body")


# The hammer as the photo shows it (down), turned back HAMMER_COCK_DEG to cocked.
HAMMER_DOWN = [(362.8, 42.6), (366.0, 41.4), (370.5, 41.4), (375.0, 43.0), (380.0, 45.5), (385.5, 51.0),
               (387.5, 62.0), (387.5, 76.0), (386.0, 86.0), (381.0, 90.5), (376.0, 88.0), (374.5, 78.0),
               (374.0, 62.0), (372.0, 53.0), (368.0, 47.0), (363.0, 44.8)]


def build_hammer():
    part("hammer")
    pts = rot_px(HAMMER_DOWN, HAMMER_PIVOT, HAMMER_COCK_DEG)
    finish(profile("hammer", pts, 0.0076, smooth=1), M_BLUED, bevel=0.0010)
    # The wider spur with its chequering.
    spur = rot_px([(362.6, 42.4), (370.5, 41.1), (376.0, 43.2), (375.0, 47.0), (368.5, 46.0), (362.9, 45.0)],
                  HAMMER_PIVOT, HAMMER_COCK_DEG)
    sp = profile("hammer_spur", spur, 0.0108, smooth=1)
    # Follow the curved crown of the spur so all five cuts meet the surface.
    for i, py in enumerate((42.26, 41.9, 41.56, 41.38, 41.86)):
        x, z = P(*rot_px([(364.5 + 2.2 * i, py)], HAMMER_PIVOT, HAMMER_COCK_DEG)[0])
        ang = math.radians(-HAMMER_COCK_DEG + (8 if i > 2 else -8))
        hs.cut(sp, hs.box(f"spur_groove{i}", (0.00087, 0.016, 0.00175), (x, 0, z), (0, ang, 0)))
    finish(sp, M_SCREW, bevel=0.0002)
    part("body")


def build_trigger():
    trig = [(390.5, 98.0), (395.5, 98.0), (396.2, 105.0), (397.8, 112.0), (400.0, 119.0), (401.0, 125.0),
            (399.5, 128.2), (396.8, 127.6), (393.5, 121.0), (391.2, 113.5), (390.0, 105.5)]
    finish(profile("trigger", trig, 0.0058, smooth=2), M_BLUED, bevel=0.0008)


# ---------------------------------------------------------------- the lever (one sculpt)
LOOP_HOLE = smooth_ring(TRACE["holes"]["lever"][0], 5, 2, 1.5)
LOOP_T = 6.0                              # the bar's width in the photo (px)
# The bow's opening round the trigger (read off the crop), closed along the arm's underside.
BOW_HOLE = [(388.6, 104.6), (389.4, 115.5), (392.6, 124.6), (399.6, 130.8), (410.0, 133.6), (420.5, 132.4),
            (427.8, 126.8), (431.3, 118.0), (431.4, 107.5), (428.0, 103.6), (414.0, 102.2), (400.0, 103.0)]
BOW_T = 5.4
LEVER_HW = 0.0038
LEVER_LO = (PX(274), -0.006, PZ(188))
LEVER_HI = (PX(446), 0.006, PZ(88))


def lever_model():
    m = sdf.Model()
    loop = [P(*p) for p in LOOP_HOLE]
    bow = [P(*p) for p in chaikin(BOW_HOLE, 3)]
    tl, tb = MM(LOOP_T), MM(BOW_T)
    piv = P(*LEVER_PIVOT)
    bridge = (P(376.5, 105.5), P(392.0, 102.2))
    junction = (P(371.5, 121.5), P(379.5, 107.5), P(388.0, 105.5))
    # The receiver's underside line: the lever's arm stays under it.
    t0, t1 = P(440, 90.0), P(374, 104.0)
    nx, nz = -(t1[1] - t0[1]), t1[0] - t0[0]
    k = math.hypot(nx, nz)
    nx, nz = nx / k, nz / k
    if nz < 0:
        nx, nz = -nx, -nz

    def f(x, y, z):
        d_loop = np.abs(poly_sdf(x, z, loop) - F32(tl / 2)) - F32(tl / 2)
        d_bow = np.abs(poly_sdf(x, z, bow) - F32(tb / 2)) - F32(tb / 2)
        d = smin(d_loop, d_bow, 0.0015)
        d = smin(d, seg_sdf(x, z, bridge[0], bridge[1], MM(2.9)), 0.0015)
        # The junction where the loop's front strap, its top bar and the bow's rear meet.
        d = smin(d, seg_sdf(x, z, junction[0], junction[1], MM(4.0)), 0.002)
        d = smin(d, seg_sdf(x, z, junction[1], junction[2], MM(3.2)), 0.002)
        d = smin(d, seg_sdf(x, z, P(420.0, 100.6), piv, MM(4.6)), 0.002)       # the head up to the pivot
        d = smin(d, np.sqrt((x - F32(piv[0])) ** 2 + (z - F32(piv[1])) ** 2) - F32(MM(6.4)), 0.0015)
        above = (x - F32(t0[0])) * F32(nx) + (z - F32(t0[1])) * F32(nz)        # > 0 above the line
        d = np.maximum(d, np.where(x > F32(PX(380)), above + F32(0.0004), F32(-1.0)))
        return rinter(d, np.abs(y) - F32(LEVER_HW), 0.0016)
    m.add(FnPrim(LEVER_LO, LEVER_HI, f))
    return m


def build_lever():
    part("lever")
    sculpted("lever", LEVER_LO, LEVER_HI, lever_model(), M_BLUED, 0.00035, args.low_lever)
    part("body")


# ---------------------------------------------------------------- fore-end, barrel, tube, sights
FORE_TOP_PX = [(505, 50.5), (512, 51.0), (540, 53.0), (580, 55.0), (620, 55.2), (660, 56.0), (688, 56.2)]
FORE_PANEL = chaikin(traced([(512, 60), (556, 60), (560, 66), (560, 86), (556, 91), (512, 91)]), 2)
MLOK_X = (582.0, 624.0, 666.0)        # three M-LOK slots a side, 32 x 7 mm, on the tube's line


def fore_top(x):
    return float(np.interp(x, [PX(p) for p, _ in FORE_TOP_PX], [PZ(r) for _, r in FORE_TOP_PX]))


_FX = np.linspace(FORE_X0, FORE_X1, 48)
_FT = np.array([fore_top(x) for x in _FX], np.float32)
_FB = np.array([PZ(col_bottom(X0_PX + x * PX_MM * 1000.0)) for x in _FX], np.float32)
FORE_LO = (FORE_X0 - 0.001, -0.019, PZ(99))
FORE_HI = (FORE_X1 + 0.001, 0.019, PZ(48))


def fore_body(x, y, z):
    zt = np.interp(x, _FX, _FT).astype(np.float32)
    zb = np.interp(x, _FX, _FB).astype(np.float32) + F32(0.0004)
    hw = F32(0.0170) - F32(0.0012) * ss(PX(560), PX(688), x)
    d = rinter(np.abs(y) - hw, np.maximum(z - zt, zb - z), 0.0085)
    d = rinter(d, np.maximum(F32(FORE_X0) - x, x - F32(FORE_X1)), 0.0016)
    # The barrel channel: the fore-end hugs the barrel's lower half.
    rb = np.interp(x, [PX(497), PX(560), PX(620), PX(700)], [0.0112, 0.0104, 0.0093, 0.0084]).astype(np.float32)
    # Keep the lip on the high sculpt. A vertical opening on the low avoids
    # pinching the thin edge into a second shell when the barrel tapers.
    height = z if hi() else np.minimum(z, 0)
    return np.maximum(d, -(np.sqrt(y * y + height * height) - rb - F32(0.0003)))


def fore_model():
    m = sdf.Model()
    m.add(FnPrim(FORE_LO, FORE_HI, fore_body))

    def detail(fv, x, y, z):
        for px in MLOK_X:
            fv = carve(fv, seg_sdf(x, z, P(px - 12.5, 76.0), P(px + 12.5, 76.0), 0.0035), 0.0026)
        if hi():
            return carve(fv, np.abs(poly_sdf(x, z, FORE_PANEL)) - F32(0.0006), 0.0005)
        return fv
    m.fn(FORE_LO, FORE_HI, detail)
    return m


def build_front():
    sculpted("fore_end", FORE_LO, FORE_HI, fore_model(), M_SYNTH, 0.00045, args.low_fore)
    if hi():
        sculpt("fore_stipple", FORE_LO, FORE_HI, panel_model(fore_body, FORE_PANEL, FORE_LO, FORE_HI),
               0.00045 * (2.2 if args.fast else 1.0), M_STIPPLE)
    # The slots' dark floors.
    for px in MLOK_X:
        a, b = P(px - 12.5, 76.0), P(px + 12.5, 76.0)
        for s in (-1, 1):
            back = hs.box(f"mlok_back{int(px)}{s}", (b[0] - a[0] + 0.007, 0.001, 0.0070),
                          ((a[0] + b[0]) / 2, s * 0.0138, a[1]))
            finish(back, M_DARK, bevel=0)
    # Picatinny section under the fore-end's front (a light or a bipod).
    x0, x1 = PX(628), PX(684)
    zb = PZ(col_bottom(656)) + 0.0006
    rail = hs.section("pic_rail", [(-0.0106, zb + 0.0010), (-0.0106, zb - 0.0020), (-0.0080, zb - 0.0045),
                                   (-0.0080, zb - 0.0070), (0.0080, zb - 0.0070), (0.0080, zb - 0.0045),
                                   (0.0106, zb - 0.0020), (0.0106, zb + 0.0010)], x0, x1)
    n = int((x1 - x0) / 0.010)
    for i in range(n):
        xc = x0 + 0.005 + i * 0.010 + ((x1 - x0) - n * 0.010) / 2
        hs.cut(rail, hs.box(f"pic_slot{i}", (0.0052, 0.03, 0.0032), (xc, 0, zb - 0.0070 - 0.0003)))
    finish(rail, M_SCREW, bevel=0.0004)

    # Fore-end cap and barrel band (the photo's metal band, 688 to 706), the front sling stud under it.
    zt, zb2 = PZ(50.0) + 0.0002, PZ(col_bottom(694)) - 0.0002
    finish(hs.loft_x("fore_cap", [(FORE_X1 - 0.0004, zt, zb2, 0.0158), (CAP_X1, zt, zb2, 0.0158)], power=2.6),
           M_BLUED, bevel=0.0010)
    x, z = P(697, col_bottom(697))
    finish(hs.cyl_z("fore_stud", 0.0030, 0.0060, (x, 0, z - 0.0026), verts=16), M_SCREW, bevel=0.0004)
    finish(hs.cyl_y("fore_stud_eye", 0.0013, 0.0066, (x, 0, z - 0.0040), verts=12), M_DARK, bevel=0)

    # Barrel: tapered, the thread cap over the threads at the muzzle (X Model).
    step = 6 if hi() else 18
    prof = [(PX(px), barrel_r(PX(px))) for px in range(497, 910, step)] + [(PX(910.5), barrel_r(PX(910.5)))]
    finish(hs.lathe_x("barrel", prof, verts=40), M_BARREL, bevel=0)
    cap = hs.cyl_x("thread_cap", 0.0081, PX(910.5), MUZZLE_X, verts=40)
    if hi():
        for i in range(24):
            a = 2 * PI * i / 24
            hs.cut(cap, hs.box(f"knurl{i}", (PX(919) - PX(912.5), 0.0012, 0.0012),
                               ((PX(912.5) + PX(919)) / 2, math.cos(a) * 0.0082, math.sin(a) * 0.0082), (a, 0, 0)))
    finish(cap, M_BLUED, bevel=0.0006)
    finish(hs.cyl_x("cap_face", 0.0058, MUZZLE_X - 0.0003, MUZZLE_X + 0.0002, verts=24), M_DARK, bevel=0)
    text("mark_barrel", ".45-70 GOVT", 0.0026, (PX(790), barrel_r(PX(760)) - 0.0001, -0.0013), (PI / 2, 0, PI))

    # Magazine tube under the barrel, its knurled loading-tube cap at the front.
    finish(hs.cyl_x("mag_tube", TUBE_R, TUBE_X0, PX(860), verts=36, z=TUBE_Z), M_BARREL, bevel=0)
    tcap = hs.cyl_x("tube_cap", TUBE_R + 0.0004, PX(860), TUBE_X1, verts=36, z=TUBE_Z)
    if hi():
        for i in range(20):
            a = 2 * PI * i / 20
            hs.cut(tcap, hs.box(f"tknurl{i}", (PX(882) - PX(866), 0.0011, 0.0011),
                                ((PX(866) + PX(882)) / 2, math.cos(a) * (TUBE_R + 0.0004),
                                 TUBE_Z + math.sin(a) * (TUBE_R + 0.0004)), (a, 0, 0)))
    finish(tcap, M_BLUED, bevel=0.0008)
    finish(hs.cyl_x("tube_pin", 0.0021, TUBE_X1 - 0.0004, TUBE_X1 + 0.0010, verts=16, z=TUBE_Z), M_STEEL, bevel=0.0003)
    # The barrel-to-tube hanger at the tube's end.
    hx0, hx1 = PX(852), PX(860)
    finish(hs.loft_x("tube_hanger", [(hx0, barrel_r(hx0) * 0.6, TUBE_Z - TUBE_R * 0.6, 0.0058),
                                     (hx1, barrel_r(hx1) * 0.6, TUBE_Z - TUBE_R * 0.6, 0.0058)], power=2.2),
           M_BLUED, bevel=0.0006)

    # Front sight (X Model fibre optic): a dovetail base, the ramped blade, the red pipe along its top.
    bx0, bx1 = PX(893.0), PX(910.6)
    rb = barrel_r((bx0 + bx1) / 2)
    finish(hs.loft_x("fs_base", [(bx0, rb + 0.0030, rb - 0.0030, 0.0046), (bx1, rb + 0.0030, rb - 0.0030, 0.0046)],
                     power=3.0), M_BLUED, bevel=0.0006)
    blade = [(894.0, 46.5), (898.0, 41.0), (902.5, 39.0), (910.0, 39.2), (910.5, 46.5)]
    finish(profile("fs_blade", blade, 0.0034, smooth=0), M_BLUED, bevel=0.0004)
    finish(hs.cyl_x("fs_fiber", 0.0011, PX(900.0), PX(909.5), verts=16, z=SIGHT_Z), M_FIBER_R, bevel=0)

    # Rear sight (X Model adjustable fibre optic): base on the barrel, the blade with its U notch and
    # two green dots either side of it; the elevation screw.
    rx0, rx1 = PX(526.0), PX(560.0)
    rr = barrel_r((rx0 + rx1) / 2)
    finish(hs.loft_x("rs_base", [(rx0, rr + 0.0028, rr - 0.0030, 0.0062), (rx1, rr + 0.0022, rr - 0.0030, 0.0062)],
                     power=3.0), M_BLUED, bevel=0.0007)
    bz0, bz1 = rr + 0.0020, PZ(32.5)
    blade = hs.box("rs_blade", (PX(537.5) - PX(528.0), 0.0150, bz1 - bz0),
                   ((PX(528.0) + PX(537.5)) / 2, 0, (bz0 + bz1) / 2))
    notch_b = SIGHT_Z - 0.0014
    hs.cut(blade, hs.box("rs_notch", (0.03, 0.0040, bz1 - notch_b + 0.002), (PX(532), 0, (notch_b + bz1) / 2 + 0.001)))
    hs.cut(blade, hs.cyl_x("rs_notch_round", 0.0020, PX(520), PX(545), verts=16, z=notch_b + 0.0006))
    finish(blade, M_BLUED, bevel=0.0005)
    for s in (-1, 1):
        finish(hs.cyl_x(f"rs_dot{s}", 0.0010, PX(528.0) - 0.0003, PX(537.5) - 0.002, verts=12, y=s * 0.0042,
                        z=SIGHT_Z), M_FIBER_G, bevel=0)
    finish(hs.cyl_z("rs_screw", 0.0022, 0.0012, (PX(551), 0, rr + 0.0028), verts=16), M_SCREW, bevel=0.0002)


def build_round():
    """A .45-70 Government at the loading gate (the rig moves it in during a reload; hidden at rest)."""
    part("load_round")
    y, z = -0.0105, PZ(79.5)
    x0 = PX(452)
    finish(hs.cyl_x("rim", 0.0077, x0, x0 + 0.0018, verts=24, y=y, z=z), M_BRASS, bevel=0.0002)
    finish(hs.cyl_x("case", 0.0064, x0 + 0.0018, x0 + 0.0535, verts=24, y=y, z=z, radius2=0.0061), M_BRASS,
           bevel=0, smooth=True)
    nose = hs.lathe_x("bullet", [(x0 + 0.0530, 0.0058), (x0 + 0.0590, 0.0057), (x0 + 0.0630, 0.0045),
                                 (x0 + 0.0648, 0.0034), (x0 + 0.0649, 0.0)], verts=24)
    nose.location = (0, y, z)
    finish(nose, M_LEAD, bevel=0)
    part("body")


# ---------------------------------------------------------------- build
def build(detail, name, round_=True):
    hs.set_detail(detail)
    PART_OF.clear()
    part("body")
    build_stock()
    build_receiver()
    build_bolt()
    build_hammer()
    build_trigger()
    build_lever()
    build_front()
    if round_:
        build_round()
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
    print(f"governor {detail['name']}: {bakeutil.tri_count(joined)} tris")
    return joined


EXPLODE = {"body": 0.0, "lever": 0.3, "bolt": 0.45, "hammer": -0.3, "stock": -0.55, "load_round": 0.65}


def vertex_parts(me):
    pid = np.empty(len(me.polygons), np.int32)
    me.attributes["part_id"].data.foreach_get("value", pid)
    loop_total = np.empty(len(me.polygons), np.int32)
    me.polygons.foreach_get("loop_total", loop_total)
    loop_vert = np.empty(len(me.loops), np.int32)
    me.loops.foreach_get("vertex_index", loop_vert)
    vpart = np.zeros(len(me.vertices), np.int32)
    vpart[loop_vert] = np.repeat(pid, loop_total)
    return vpart


def _move(ob, fn):
    me = ob.data
    vpart = vertex_parts(me)
    co = np.empty(len(me.vertices) * 3, np.float32)
    me.vertices.foreach_get("co", co)
    co = co.reshape(-1, 3)
    fn(co, vpart)
    me.vertices.foreach_set("co", co.ravel())
    me.update()


def explode(ob, sign):
    """Moves the parts apart along Y for the bake (they sit within a millimetre of each other)."""
    def fn(co, vpart):
        for pname, i in PART_IDS.items():
            co[vpart == i, 1] += sign * EXPLODE[pname]
    _move(ob, fn)


def pose_parts(ob, lever_deg):
    """Preview only: the lever open `lever_deg`, the bolt back with it (as the game drives them)."""
    def fn(co, vpart):
        a = math.radians(lever_deg)
        c, s = math.cos(a), math.sin(a)
        px, pz = P(*LEVER_PIVOT)
        sel = vpart == PART_IDS["lever"]
        dx, dz = co[sel, 0] - px, co[sel, 2] - pz
        co[sel, 0] = px + dx * c - dz * s
        co[sel, 2] = pz + dx * s + dz * c
        co[vpart == PART_IDS["bolt"], 0] -= BOLT_TRAVEL * lever_deg / 52.0
    _move(ob, fn)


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
        print(f"governor: part {pname}: {bakeutil.tri_count(ob)} tris")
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
    floor.location = (0, 0, -0.24)
    floor.data.materials.append(mat("floor", (0.008, 0.0085, 0.009), 0.55, 0.0))

    def area(name, loc, energy, size, color=(1, 1, 1), aim=(0.05, 0, -0.03), sy=None):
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
    print(f"governor: rendered {path}")


def render_previews(stem):
    cam = setup_render(args.samples, args.res)
    shots = {
        "side": ((0.07, -1.7, -0.03), (0.07, 0, -0.04), 60, 0.0),
        "left": ((0.07, 1.7, -0.03), (0.07, 0, -0.04), 60, 0.0),
        "beauty": ((0.62, -0.9, 0.36), (0.06, 0, -0.04), 45, 8.0),
        "receiver": ((0.10, -0.36, 0.10), (0.02, 0.0, -0.03), 50, 4.0),
        "lever": ((-0.02, -0.34, -0.16), (0.0, 0.0, -0.06), 50, 4.0),
        "front": ((0.62, -0.36, 0.08), (0.46, 0.0, 0.0), 50, 4.0),
        "sights": ((-0.30, 0.0, SIGHT_Z), (0.6, 0.0, SIGHT_Z), 0, 0.0),
        # Roughly the player's hip view (data/player/viewmodel_governor.tres).
        "fp": ((-0.42, 0.13, 0.12), (0.6, -0.03, -0.04), 0, 0.0),
    }
    only = [s for s in args.only.split(",") if s]
    for key, (loc, target, lens, fstop) in shots.items():
        if only and key not in only:
            continue
        if key in ("fp", "sights"):
            shoot(cam, f"{stem}_{key}.png", loc, target, fov_deg=60 if key == "fp" else 20)
        else:
            shoot(cam, f"{stem}_{key}.png", loc, target, lens=lens, fstop=fstop)


def render_overlay(path):
    """Orthographic right view at the photo's scale; with --photo and --mask, the model's silhouette over
    the levelled photo: green = model edge, red where the photo has gun and the model doesn't, blue
    where the model has gun and the photo doesn't."""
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
    print(f"governor: overlay render {path}")
    if args.photo and args.mask:
        def load(fp):
            im = bpy.data.images.load(fp)
            w, h = im.size
            px = np.empty(w * h * 4, np.float32)
            im.pixels.foreach_get(px)
            return px.reshape(h, w, 4)[::-1]          # top row first, like the photo
        model = load(path)[:, :, 3] > 0.5
        ph = load(args.photo)[:, :, :3] * 255.0
        photo = load(args.mask)[:, :, 0] > 0.5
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
        print(f"governor: overlay {path}: model {model.sum()} px, photo {photo.sum()} px, "
              f"photo-only {(photo & ~model).sum()}, model-only {(model & ~photo).sum()}")


def closeup(p, normal, name):
    if name == "screw_blued" and -.06 < p.x < .105:
        return 2.05
    if name == "blued_steel" and -.047 < p.x < .12 and p.z > -.04:
        return 1.52
    if name in ("black_synthetic", "synthetic_stipple") and -.143 < p.x < -.031:
        return 1.42
    return 1.


# ---------------------------------------------------------------- run
if args.fast:
    args.samples = min(args.samples, 24)
def preview_gltf(path, preview, lever_deg):
    """Renders the previews from the exported game model; lever_deg throws the lever (and runs the bolt
    back) the way the game does: about lever_hinge, Godot +Z (Blender -Y), positive = open."""
    group = bpy.data.node_groups.get("glTF Material Output")
    if group is not None:
        bpy.data.node_groups.remove(group)
    bpy.ops.import_scene.gltf(filepath=path)
    rnd = scene.objects.get("load_round")
    if rnd is not None:
        rnd.hide_render = True          # the game shows it only during a reload
    if lever_deg:
        px, pz = P(*LEVER_PIVOT)
        k = lever_deg / 52.0
        lev, bolt = scene.objects.get("lever"), scene.objects.get("bolt")
        rot = (Matrix.Translation((px, 0.0, pz)) @ Matrix.Rotation(math.radians(-lever_deg), 4, "Y")
               @ Matrix.Translation((-px, 0.0, -pz)))
        if lev is not None:
            lev.matrix_world = rot @ lev.matrix_world
        if bolt is not None:
            bolt.matrix_world = Matrix.Translation((-BOLT_TRAVEL * min(k, 1.0), 0.0, 0.0)) @ bolt.matrix_world
    render_previews(preview.rsplit(".", 1)[0])


if args.from_gltf:
    preview_gltf(args.from_gltf, args.preview, args.lever)
elif args.out:
    high = build(hs.HIGH, "governor_high")
    low = build(hs.LOW, "governor_low")
    bakeutil.clean_low(low, tolerance=1.e-6)
    bakeutil.unwrap(low, boost={M_BLUED.name: 1.3, M_BARREL.name: 1.0, M_SYNTH.name: 0.95, M_STIPPLE.name: 1.0,
                                M_RUBBER.name: 0.8, M_STEEL.name: 1.3, M_SCREW.name: 1.4, M_DARK.name: 0.4,
                                M_BRASS.name: 1.2, M_LEAD.name: 1.0, M_MARK.name: 1.6, M_FIBER_R.name: 1.0,
                                M_FIBER_G.name: 1.0},
                    angle_deg=35.0, margin=.00165, closeup=closeup)
    tex_dir = os.path.join(os.path.dirname(os.path.abspath(args.out)), "textures")
    explode(high, 1)
    explode(low, 1)
    tex = bakeutil.bake_finished(high, low, MATERIALS, args.tex, tex_dir, "governor",
                                 os.path.join(HERE, "finish.py"), args.maps, spread=EXPLODE.values(),
                                 cage=0.0015, ray=0.005)
    bpy.data.objects.remove(high)
    explode(low, -1)
    bakeutil.apply_baked_material(low, tex, "governor", emission_strength=4.0)
    objs = split_parts(low)
    export(list(objs.values()), args.out)
    print(f"governor: exported {args.out}")
    if args.preview:
        for ob in list(scene.objects):
            bpy.data.objects.remove(ob)
        hs.PARTS.clear()
        group = bpy.data.node_groups.get("glTF Material Output")
        if group is not None:
            bpy.data.node_groups.remove(group)
        preview_gltf(args.out, args.preview, 0.0)
elif args.overlay:
    build(hs.HIGH, "governor_high")
    render_overlay(args.overlay)
elif args.tri_report:
    build(hs.LOW, "governor_low")
elif args.preview:
    model = build(hs.HIGH, "governor_high", round_=False)
    if args.lever:
        pose_parts(model, args.lever)
    render_previews(args.preview.rsplit(".", 1)[0])
