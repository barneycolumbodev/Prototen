"""Triad weapons (third person), traced from photos of the real things
(docs/design.md §5.6c): the Type 56 rifle, the Remington 870 pump gun, the Uzi,
the hatchet and the Chinese cleaver; the Grenadier's M32A1 and the Enforcer's
.44 Magnum are reduced from the player's models.

Outlines come from outlines/<weapon>.json, written by trace.py from the
reference photos: each part is the photo's own silhouette inside a region
round that part, extruded to the real part's width (which a side photo can't
show) with rounded edges, or turned (barrels, tubes) from its measured radius.
A few parts the photo hides (the bayonet's spike under the handguard, the
cleaning rod) or that stand off the side (the selector lever, the charging
handle) are drawn here in photo pixels with `P()`.

Each weapon is one mesh with one baked material (base colour, ORM, normal at
1024 px): one draw per man. HIGH (the traced parts with procedural wood, steel
and polymer) is baked onto LOW (HIGH decimated per part to the budget).

Frame (the enemy-gun convention the triad rig's clips were made for, common.py
GRIP_R / GRIP_L; these replace the block models of the old enemy_guns and
enemy_melee scripts, 2026-12-01): origin = top of the pistol grip, the right
hand's web; +X = muzzle, +Z = up, +Y = the gun's left side, metres; the left
hand's wrist sits at x 0.25. Blades: the handle on the pistol-grip line. The
muzzle points printed at the end go to data/enemies/*.tres.

Run:
  tools/blender.sh raw_assets/weapons/triad_arms/build.py --only type56 --out assets/weapons/enemy \
      --preview docs/previews/triad_arms
  Look only (no bake): --only type56 --preview /tmp/t56 --fast
  Photo match: --only type56 --overlay /tmp/t56_overlay.png   (then trace.py overlay ... draws it on the photo)
"""
import argparse
import json
import math
import os
import sys

import bpy  # first: the PyPI bpy module provides bmesh/mathutils
import bmesh
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "..", "_lib"))
import bakeutil  # noqa: E402
import numpy as np  # noqa: E402
import sdf  # noqa: E402
import hardsurface as hs  # noqa: E402

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
ap = argparse.ArgumentParser()
ap.add_argument("--only", default="", help="comma list of weapons")
ap.add_argument("--out", default="", help="output dir; enables bake + export")
ap.add_argument("--tex", type=int, default=1024)
ap.add_argument("--preview", default="", help="preview stem: <stem>_<weapon>.png")
ap.add_argument("--overlay", default="", help="orthographic side view at the photo's scale (one weapon)")
ap.add_argument("--samples", type=int, default=64)
ap.add_argument("--fast", action="store_true")
ap.add_argument("--fp", action="store_true", help="export player first-person models with moving parts")
args = ap.parse_args(argv)

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
V = Vector
PI = math.pi


# ---------------------------------------------------------------- materials
def wood(name, light, dark, rough=0.55, scale=150.0, ring=0.5, axis="X"):
    """Oiled wood: long grain bands along `axis` ('X' for stocks, 'Z' for vertical handles)."""
    m = bpy.data.materials.new(name)
    nt = m.node_tree
    N, L = nt.nodes, nt.links
    bsdf = N["Principled BSDF"]
    tc = N.new("ShaderNodeTexCoord")
    mp = N.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (1.0, 1.0, 0.08) if axis == "Z" else (0.08, 1.0, 1.0)
    L.new(tc.outputs["Object"], mp.inputs["Vector"])
    warp = N.new("ShaderNodeTexNoise")
    warp.inputs["Scale"].default_value = 18.0
    warp.inputs["Detail"].default_value = 3.0
    L.new(mp.outputs["Vector"], warp.inputs["Vector"])
    mixv = N.new("ShaderNodeMix")
    mixv.data_type = "VECTOR"
    mixv.inputs["Factor"].default_value = 0.06
    L.new(mp.outputs["Vector"], mixv.inputs["A"])
    L.new(warp.outputs["Color"], mixv.inputs["B"])
    wave = N.new("ShaderNodeTexWave")
    wave.wave_type = "BANDS"
    wave.bands_direction = "X" if axis == "Z" else "Z"
    wave.inputs["Scale"].default_value = scale
    wave.inputs["Distortion"].default_value = 4.0
    wave.inputs["Detail"].default_value = 2.0
    L.new(mixv.outputs["Result"], wave.inputs["Vector"])
    ramp = N.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = ring * 0.2
    ramp.color_ramp.elements[0].color = (*dark, 1)
    ramp.color_ramp.elements[1].position = 0.75
    ramp.color_ramp.elements[1].color = (*light, 1)
    L.new(wave.outputs["Fac"], ramp.inputs["Fac"])
    blot = N.new("ShaderNodeTexNoise")
    blot.inputs["Scale"].default_value = 9.0
    mixc = N.new("ShaderNodeMix")
    mixc.data_type = "RGBA"
    mixc.blend_type = "MULTIPLY"
    L.new(blot.outputs["Fac"], mixc.inputs["Factor"])
    L.new(ramp.outputs["Color"], mixc.inputs["A"])
    mixc.inputs["B"].default_value = (0.55, 0.45, 0.4, 1)
    L.new(mixc.outputs["Result"], bsdf.inputs["Base Color"])
    rr = N.new("ShaderNodeMapRange")
    rr.inputs["To Min"].default_value = rough - 0.08
    rr.inputs["To Max"].default_value = rough + 0.12
    L.new(wave.outputs["Fac"], rr.inputs["Value"])
    L.new(rr.outputs["Result"], bsdf.inputs["Roughness"])
    bump = N.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.08
    bump.inputs["Distance"].default_value = 0.0003
    L.new(wave.outputs["Fac"], bump.inputs["Height"])
    L.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    return m


mat = hs.material
M = {
    "blued": mat("t_blued", (0.030, 0.031, 0.034), 0.42, 0.85, wear=(0.30, 0.30, 0.31), wear_rough=0.3,
                 bump_scale=1500, bump_strength=0.04),
    "phosphate": mat("t_phosphate", (0.022, 0.023, 0.022), 0.48, 0.72, wear=(0.20, 0.20, 0.21), wear_rough=0.33,
                     bump_scale=2200, bump_strength=0.06),
    "bright": mat("t_bright", (0.56, 0.57, 0.59), 0.24, 1.0, brushed=0.05),
    "polymer": mat("t_polymer", (0.020, 0.021, 0.023), 0.58, 0.0, wear=(0.075, 0.075, 0.08), wear_rough=0.42,
                   bump_scale=2400, bump_strength=0.10),
    "rubber": mat("t_rubber", (0.016, 0.016, 0.018), 0.82, 0.0, bump_scale=3000, bump_strength=0.15),
    "bore": mat("t_bore", (0.008, 0.008, 0.009), 0.5, 1.0),
    "brass": mat("t_brass", (0.82, 0.58, 0.24), 0.26, 1.0),
    "red_hull": mat("t_red_hull", (0.42, 0.03, 0.025), 0.45, 0.0),
    "t56_wood": wood("t_t56_wood", (0.135, 0.048, 0.018), (0.055, 0.018, 0.007), rough=0.48),
    "birch": wood("t_birch", (0.42, 0.20, 0.08), (0.22, 0.09, 0.035), rough=0.5),
    "ash": wood("t_ash", (0.55, 0.40, 0.24), (0.36, 0.22, 0.11), rough=0.6, scale=40.0),
    "parkerized": mat("t_parkerized", (0.036, 0.039, 0.034), 0.56, 0.55, wear=(0.20, 0.20, 0.19), wear_rough=0.35,
                      bump_scale=2400, bump_strength=0.07),
    "forged": mat("t_forged", (0.055, 0.053, 0.052), 0.48, 0.90, wear=(0.40, 0.40, 0.42), wear_rough=0.28,
                  bump_scale=900, bump_strength=0.14),
    "fire_red": mat("t_fire_red", (0.36, 0.022, 0.016), 0.36, 0.12, wear=(0.38, 0.38, 0.40), wear_rough=0.28,
                    bump_scale=1100, bump_strength=0.09),
    "kurouchi": mat("t_kurouchi", (0.075, 0.072, 0.070), 0.54, 0.88, wear=(0.34, 0.34, 0.35), wear_rough=0.32,
                    bump_scale=520, bump_strength=0.18),
    "hickory": wood("t_hickory", (0.28, 0.16, 0.060), (0.12, 0.062, 0.022), rough=0.44, scale=110.0, axis="Z"),
    "pale_wood": wood("t_pale_wood", (0.52, 0.34, 0.17), (0.31, 0.18, 0.075), rough=0.52, scale=95.0, axis="Z"),
    "edge": mat("t_edge", (0.72, 0.73, 0.76), 0.16, 1.0, brushed=0.05),
    "carbon": mat("t_carbon_steel", (0.34, 0.34, 0.35), 0.36, 1.0, wear=(0.14, 0.12, 0.10), wear_rough=0.52,
                  bump_scale=600, bump_strength=0.10, brushed=0.06),
    "ferrule": mat("t_ferrule", (0.58, 0.59, 0.62), 0.26, 1.0),
}


# ---------------------------------------------------------------- outline parts
def load_outlines(name):
    with open(os.path.join(HERE, "outlines", f"{name}.json")) as f:
        return json.load(f)


def sdf2d(polys, X, Z):
    """Signed distance (negative inside, even-odd over every ring) from grid points to the outline."""
    inside = np.zeros(X.shape, bool)
    d2 = np.full(X.shape, 1e9, np.float32)
    for group in polys:
        for ring in group:
            P = np.asarray(ring, np.float64)
            A, B = P, np.roll(P, -1, axis=0)
            for (ax, az), (bx, bz) in zip(A, B):
                if az != bz:
                    cond = (az > Z) != (bz > Z)
                    xc = ax + (Z - az) * (bx - ax) / (bz - az)
                    inside ^= cond & (X < xc)
                ex, ez = bx - ax, bz - az
                l2 = ex * ex + ez * ez
                if l2 < 1e-14:
                    continue
                t = np.clip(((X - ax) * ex + (Z - az) * ez) / l2, 0.0, 1.0)
                dx, dz = X - (ax + t * ex), Z - (az + t * ez)
                np.minimum(d2, np.sqrt(dx * dx + dz * dz), out=d2)
    return np.where(inside, -d2, d2).astype(np.float32)


def polyline_dist(lines, X, Z):
    d = np.full(X.shape, 1e9, np.float32)
    for line in lines:
        for (ax, az), (bx, bz) in zip(line[:-1], line[1:]):
            ex, ez = bx - ax, bz - az
            l2 = max(ex * ex + ez * ez, 1e-14)
            t = np.clip(((X - ax) * ex + (Z - az) * ez) / l2, 0.0, 1.0)
            dx, dz = X - (ax + t * ex), Z - (az + t * ez)
            np.minimum(d, np.sqrt(dx * dx + dz * dz), out=d)
    return d


def chaikin(ring, n=2, closed=True):
    """Corner-cutting subdivision: rounds a hand-traced outline's corners."""
    pts = [tuple(p) for p in ring]
    for _ in range(n):
        out = []
        m = len(pts) if closed else len(pts) - 1
        for i in range(m):
            a, b = pts[i], pts[(i + 1) % len(pts)]
            out += [(0.75 * a[0] + 0.25 * b[0], 0.75 * a[1] + 0.25 * b[1]),
                    (0.25 * a[0] + 0.75 * b[0], 0.25 * a[1] + 0.75 * b[1])]
        if not closed:
            out = [pts[0]] + out + [pts[-1]]
        pts = out
    return pts


def extrude(name, polys, width, bevel, material, y=0.0, widths=None, res=3, h=None, stroke=0.0, cuts=(),
            smooth=0):
    """The traced outline(s) (with holes) as a solid `width` thick across Y with
    its edges rounded by `bevel` (radius), as a signed-distance field meshed by
    surface nets: the silhouette stays exactly where the photo put it, however
    ragged the outline. widths: [(x, w), ...] in metres along the gun, to taper it."""
    if smooth:
        polys = [[chaikin(r, smooth, closed=not stroke) for r in g] for g in polys]
    pts = np.asarray([p for g in polys for r in g for p in r], float)
    lo2, hi2 = pts.min(axis=0) - stroke, pts.max(axis=0) + stroke
    size = max(hi2[0] - lo2[0], hi2[1] - lo2[1])
    if h is None:
        h = min(max(size / 360.0, 0.00035), 0.0009)
    if args.fast:
        h *= 1.8
    wmax = max([width] + ([w for _, w in widths] if widths and not callable(widths) else []))
    pad = 2 * h
    grid = sdf.Grid((lo2[0] - pad, y - wmax / 2 - pad, lo2[1] - pad), (hi2[0] + pad, y + wmax / 2 + pad, hi2[1] + pad), h)
    gx, gy, gz = grid.axes
    X, Z = np.meshgrid(gx.astype(np.float64), gz.astype(np.float64), indexing="ij")
    if stroke:  # polys are centre lines: a bar `stroke` wide along them
        d2 = polyline_dist([r for g in polys for r in g], X, Z) - np.float32(stroke / 2)
    else:
        d2 = sdf2d(polys, X, Z)                 # (nx, nz)
    if callable(widths):  # widths(X, Z) over the side view: full width per point
        hw = (np.asarray(widths(X, Z), np.float32) / 2)[:, None, :]
    elif widths:
        hw = (np.interp(gx, [w[0] for w in widths], [w[1] for w in widths]).astype(np.float32) / 2)[:, None, None]
    else:
        hw = np.full((len(gx), 1, 1), width / 2, np.float32)
    r = np.minimum(np.float32(bevel), hw * 0.98)
    qx = d2[:, None, :] + r
    qy = np.abs(gy - np.float32(y))[None, :, None] - hw + r
    F = (np.minimum(np.maximum(qx, qy), 0) + np.sqrt(np.maximum(qx, 0) ** 2 + np.maximum(qy, 0) ** 2) - r)
    if cuts:
        cx, cy, cz = grid.coords()
        for c in cuts:  # sdf.Prim subtracted (recesses, slots, ports)
            F = np.maximum(F, -c(cx, cy, cz))
    me = sdf.to_mesh(name, F.astype(np.float32), grid)
    ob = hs.link(bpy.data.objects.new(name, me))
    return hs.finish(ob, material, bevel=0.0)


def lathe(name, profile, axis_z, material, verts=20, y=0.0):
    """Turned part around a line parallel to X at height axis_z: profile [(x, r), ...]."""
    prof = [(x, r) for x, r in profile]
    ob = hs.lathe_x(name, prof, verts=verts if not args.fast else 12)
    ob.data.transform(Matrix.Translation((0, y, axis_z)))
    return hs.finish(ob, material, bevel=0.0)


class Frame:
    """Photo pixels -> metres for hand-drawn parts (same frame as the trace)."""

    def __init__(self, fr):
        self.s = fr["px_per_mm"] * 1000.0
        self.ox, self.oy = fr["origin_px"]

    def P(self, px, py):
        return ((px - self.ox) / self.s, -(py - self.oy) / self.s)

    def X(self, px):
        return (px - self.ox) / self.s

    def Z(self, py):
        return -(py - self.oy) / self.s

    def L(self, px):
        return px / self.s


def build_traced(name, parts, extra=None):
    """parts: {part: (material, width m, bevel m, dict(y=, widths=))} for each traced part."""
    data = load_outlines(name)
    obs = []
    for pname, p in data["parts"].items():
        if pname not in parts:
            print(f"{name}: traced part {pname} not built")
            continue
        material, width, bevel, kw = (list(parts[pname]) + [{}])[:4]
        kw = dict(kw)
        if isinstance(kw.get("cuts"), str):
            kw["cuts"] = globals()[kw["cuts"]](Frame(data["frames"]["main"]))
        if p["kind"] == "extrude":
            obs.append(extrude(f"{name}_{pname}", p["polys"], width, bevel, M[material], **kw))
        else:
            obs.append(lathe(f"{name}_{pname}", p["profile"], p["axis_z"], M[material], **kw))
    if extra:
        obs += extra(Frame(data["frames"]["main"]), data) or []
    return obs


# ---------------------------------------------------------------- Type 56
def type56_extra(F, data):
    obs = []
    bore = F.Z(170)

    def poly(name, pts, width, bevel, material, **kw):
        obs.append(extrude(f"type56_{name}", [[[F.P(*p) for p in pts]]], width, bevel, M[material], **kw))

    def side_box(px0, py0, px1, py1, y, depth, r=0.0008):
        return sdf.RoundBox((F.X((px0 + px1) / 2), y, F.Z((py0 + py1) / 2)),
                            (F.L(px1 - px0) / 2, depth, F.L(py1 - py0) / 2), r=r)

    # Trigger guard (a 4 px strip, 8 mm wide), trigger, magazine catch: from the 6x crop.
    obs.append(extrude("type56_guard", [[[F.P(*p) for p in [(671, 236), (671, 272), (674, 290), (684, 296), (765, 293),
                                                            (776, 288), (781, 277), (782, 232)]]]],
                       0.0085, 0.0009, M["blued"], stroke=F.L(4.0)))
    poly("trigger", [(718, 229), (705, 235), (703, 250), (708, 263), (728, 278), (723, 279), (710, 273), (700, 262),
                     (697, 250), (690, 240), (680, 237), (678, 229)], 0.006, 0.0012, "blued")
    poly("catch", [(782, 231), (823, 231), (824, 270), (812, 280), (806, 302), (800, 303), (802, 282), (784, 280)],
         0.014, 0.0015, "blued")
    # Front sight: the turned sleeve on the barrel, the tower with its window, the
    # bayonet lug under it, the bayonet's pivot block behind (5x crop).
    obs.append(lathe("type56_sight_sleeve", [(F.X(1699), F.L(19.5)), (F.X(1701), F.L(21.0)), (F.X(1762), F.L(21.0)),
                                             (F.X(1763), F.L(20.3)), (F.X(1825), F.L(20.3))], F.Z(168), M["blued"],
                     verts=20))
    tower = [F.P(*p) for p in [(1752, 150), (1777, 66), (1781, 59), (1790, 57), (1812, 57), (1822, 61), (1825, 70),
                               (1824, 152)]]
    window = [F.P(*p) for p in [(1771, 118), (1816, 118), (1816, 143), (1771, 143)]]
    hood = [F.P(1783 + 5 * math.cos(a), 72 + 10 * math.sin(a)) for a in np.linspace(0, 2 * PI, 14, endpoint=False)]
    obs.append(extrude("type56_sight_tower", [[tower, window, hood]], 0.019, 0.0016, M["blued"]))
    drum = lathe("type56_sight_drum", [(-0.0105, F.L(10.0)), (0.0105, F.L(10.0))], 0.0, M["blued"], verts=16)
    drum.data.transform(Matrix.Rotation(PI / 2, 4, "Z"))
    drum.data.transform(Matrix.Translation((F.X(1806), 0.0, F.Z(101))))
    obs.append(drum)
    poly("lug", [(1798, 186), (1822, 186), (1822, 205), (1832, 206), (1832, 220), (1800, 221)], 0.014, 0.0015, "blued")
    poly("pivot", [(1698, 186), (1728, 186), (1734, 200), (1728, 226), (1712, 230), (1700, 215)], 0.016, 0.002, "blued")
    obs.append(lathe("type56_muzzle_nut", [(F.X(1824), F.L(14.0)), (F.X(1826), F.L(15.5)), (F.X(1836), F.L(15.5)),
                                           (F.X(1838), F.L(14.0)), (F.X(1842), F.L(14.0)), (F.X(1844), F.L(15.8)),
                                           (F.X(1854), F.L(15.8)), (F.X(1856), F.L(14.5))], bore, M["blued"], verts=18))
    # Spike bayonet folded under the barrel (polished), hinge at x 1700, point at x 1135.
    obs.append(lathe("type56_spike", [(F.X(1135), F.L(1.0)), (F.X(1150), F.L(2.6)), (F.X(1600), F.L(4.6)),
                                      (F.X(1690), F.L(5.6)), (F.X(1702), F.L(5.6))], F.Z(216), M["bright"], verts=10))
    # Cleaning rod in its groove under the barrel.
    obs.append(lathe("type56_rod", [(F.X(1395), F.L(3.0)), (F.X(1752), F.L(3.0))], F.Z(193), M["blued"], verts=8))
    # Bore: a dark plug in the muzzle so it reads as a hole.
    obs.append(lathe("type56_bore", [(F.X(1846), F.L(7.5)), (F.X(1856.5), F.L(7.5))], bore, M["bore"], verts=12))
    # Selector lever on the right side (pivot at x 645), the big stamped plate.
    sel = [F.P(*p) for p in [(650, 158), (668, 150), (800, 131), (852, 127), (862, 140), (856, 147), (800, 150),
                             (712, 166), (668, 187), (652, 184)]]
    obs.append(extrude("type56_selector", [[sel]], 0.0026, 0.0007, M["blued"], y=-0.0152))
    boss = lathe("type56_selector_boss", [(-0.0035, F.L(10)), (0.0035, F.L(10))], 0.0, M["blued"], verts=14)
    boss.data.transform(Matrix.Rotation(PI / 2, 4, "Z"))
    boss.data.transform(Matrix.Translation((F.X(644), -0.0155, F.Z(171))))
    obs.append(boss)
    # Bolt carrier behind the open ejection port, and its charging handle out on the right.
    carrier = hs.box("type56_carrier", (F.L(160), 0.003, F.L(34)), (F.X(955), -0.0108, F.Z(121)))
    obs.append(hs.finish(carrier, M["bright"], bevel=0.0005))
    knob = lathe("type56_charging", [(0.0, F.L(5.0)), (0.012, F.L(6.0)), (0.017, F.L(5.0))], 0.0, M["blued"], verts=12)
    knob.data.transform(Matrix.Rotation(-PI / 2, 4, "Z"))
    knob.data.transform(Matrix.Translation((F.X(1012), -0.010, F.Z(126))))
    obs.append(knob)
    # The magazine's stamped ribs, both sides (cutaway pixels, along its curve).
    C = Frame(data["frames"]["second"])
    for i, rib in enumerate([[(848, 332), (890, 420), (950, 500), (1030, 568)],
                             [(876, 322), (916, 410), (976, 482), (1056, 548)]]):
        for side in (-1, 1):
            obs.append(extrude(f"type56_magrib{i}{side}", [[[C.P(*p) for p in rib]]], 0.0016, 0.0006, M["phosphate"],
                               y=side * 0.0133, stroke=C.L(5.0)))
    # Rivets on the receiver's right side (the photo's four, and the trunnion's).
    for px, py in [(694, 213), (735, 211), (778, 201), (810, 208), (1030, 180), (1040, 205)]:
        r = lathe(f"type56_rivet_{px}", [(0.0, 0.0028), (0.0012, 0.0024), (0.0018, 0.0)], 0.0, M["blued"], verts=8)
        r.data.transform(Matrix.Rotation(-PI / 2, 4, "Z"))
        r.data.transform(Matrix.Translation((F.X(px), -0.0139, F.Z(py))))
        obs.append(r)
    return obs


def type56_receiver_cuts(F):
    def side_box(px0, py0, px1, py1, y, depth, r=0.0008):
        return sdf.RoundBox((F.X((px0 + px1) / 2), y, F.Z((py0 + py1) / 2)),
                            (F.L(px1 - px0) / 2, depth, F.L(py1 - py0) / 2), r=r)
    # The milled receiver's long recess above the magazine well (both sides) and
    # the ejection port on the right with the bolt carrier behind it.
    return [side_box(885, 176, 1062, 222, -0.014, 0.0016), side_box(885, 176, 1062, 222, 0.014, 0.0016),
            side_box(872, 102, 1036, 141, -0.014, 0.0045, r=0.0012)]


TYPE56 = {
    "buttplate": ("blued", 0.042, 0.004, {"widths": [(-0.27, 0.042), (-0.25, 0.040)]}),
    "stock": ("t56_wood", 0.042, 0.010, {"widths": [(-0.27, 0.042), (-0.05, 0.026)]}),
    "receiver": ("blued", 0.028, 0.0015, {"cuts": "type56_receiver_cuts"}),
    "grip": ("t56_wood", 0.030, 0.009),
    "handguard_low": ("t56_wood", 0.046, 0.013, {"widths": [(0.23, 0.044), (0.38, 0.040)]}),
    "handguard_up": ("t56_wood", 0.036, 0.012),
    "gas_tube": ("blued", 0, 0, {"verts": 16}),
    "gas_block": ("blued", 0.022, 0.0025),
    "barrel": ("blued", 0, 0, {"verts": 16}),
    "bayonet_hinge": ("blued", 0.018, 0.002, {"y": -0.004}),
    "magazine": ("phosphate", 0.028, 0.0035, {"widths": [(0.10, 0.028), (0.18, 0.026)]}),
}


# ---------------------------------------------------------------- Uzi
def uzi_cuts(F):
    def side_box(px0, py0, px1, py1, y, depth, r=0.0006):
        return sdf.RoundBox((F.X((px0 + px1) / 2), y, F.Z((py0 + py1) / 2)),
                            (F.L(px1 - px0) / 2, depth, F.L(py1 - py0) / 2), r=r)
    hw = 0.0235
    cuts = [side_box(400, 153, 530, 221, -hw, 0.004, r=0.0012)]   # ejection port (right)
    for y in (-hw, hw):  # the stamped grooves along both sides
        cuts += [side_box(172, 190, 340, 204, y, 0.0009), side_box(172, 214, 340, 228, y, 0.0009),
                 side_box(546, 192, 632, 204, y, 0.0009), side_box(546, 213, 632, 225, y, 0.0009),
                 side_box(410, 257, 566, 275, y, 0.0009)]
    return cuts


def uzi_extra(F, data):
    obs = []
    bore = F.Z(224)
    # Barrel nut trunnion bridge (closes any gap behind the barrel nut) + short SMG barrel + bore.
    obs.append(lathe("uzi_trunnion", [(F.X(935), F.L(22.0)), (F.X(995), F.L(22.0))], bore, M["phosphate"], verts=20))
    obs.append(lathe("uzi_barrel", [(F.X(990), F.L(18.0)), (F.X(1092), F.L(18.0)), (F.X(1094), F.L(16.5))], bore,
                     M["phosphate"], verts=20))
    obs.append(lathe("uzi_bore", [(F.X(1086), F.L(10.0)), (F.X(1094.5), F.L(10.0))], bore, M["bore"], verts=14))
    # Bolt face visible inside the right ejection port (moves with the cocking knob in --fp).
    bolt = hs.box("uzi_bolt", (F.L(122), 0.012, F.L(62)), (F.X(466), -0.0175, F.Z(187)))
    obs.append(hs.finish(bolt, M["bright"], bevel=0.0005))
    # The knurled cocking knob on top (a vertical cylinder) + its sliding base shoe.
    shoe = hs.box("uzi_knob_shoe", (F.L(62), 0.016, F.L(14)), (F.X(720), 0.0, F.Z(143)))
    obs.append(hs.finish(shoe, M["phosphate"], bevel=0.0008))
    knob = lathe("uzi_knob", [(0.0, F.L(10.0)), (F.L(4), F.L(11.5))] +
                 [(F.L(6 + 3 * i), F.L(11.5 if i % 2 else 10.8)) for i in range(10)] + [(F.L(38), F.L(9.0))],
                 0.0, M["phosphate"], verts=18)
    knob.data.transform(Matrix.Rotation(PI / 2, 4, "Y"))
    knob.data.transform(Matrix.Rotation(PI, 4, "X"))
    knob.data.transform(Matrix.Translation((F.X(720), 0.0, F.Z(137))))
    obs.append(knob)
    # Protected front sight post between the sight ears.
    post = hs.box("uzi_front_post", (0.003, 0.0025, 0.014), (F.X(902), 0.0, F.Z(114)))
    obs.append(hs.finish(post, M["blued"], bevel=0.0004))
    # Screws on the side (the photo's): grip, handguard, lower frame.
    for px, py in [(402, 401), (404, 467), (700, 272), (893, 272), (366, 272), (535, 268), (608, 268)]:
        r = lathe(f"uzi_screw_{px}", [(0.0, F.L(8.0)), (0.0010, F.L(6.5)), (0.0014, 0.0)], 0.0, M["phosphate"], verts=10)
        r.data.transform(Matrix.Rotation(-PI / 2, 4, "Z"))
        side = 0.0175 if px < 500 and py > 300 else (0.026 if 640 < px < 950 else 0.0235)
        r.data.transform(Matrix.Translation((F.X(px), -side, F.Z(py))))
        obs.append(r)
    return obs


def uzi_handguard_cuts(F):
    cuts = []
    for i in range(37):  # the vertical grooves moulded along both sides
        x = 659 + i * 7.5
        for y in (-0.026, 0.026):
            cuts.append(sdf.RoundBox((F.X(x), y, F.Z(246)), (F.L(1.6), 0.0013, F.L(43)), r=0.0005))
    return cuts


UZI = {
    "receiver": ("phosphate", 0.047, 0.0025, {"cuts": "uzi_cuts"}),
    "rear_sight": ("phosphate", 0.030, 0.003),
    "front_sight": ("phosphate", 0.036, 0.003),
    "handguard": ("polymer", 0.052, 0.008, {"cuts": "uzi_handguard_cuts"}),
    "nut": ("phosphate", 0, 0, {"verts": 22}),
    "stock": ("phosphate", 0.058, 0.004),
    "grip": ("polymer", 0.035, 0.009),
    "magazine": ("phosphate", 0.024, 0.0025),
    "guard": ("phosphate", 0.008, 0.001),
}


# ---------------------------------------------------------------- Ithaca 37 (the pump gun)
# "Ithaca 37.jpg" (Rooster, Wikimedia Commons, public domain), 1920 x 1154
# thumbnail: an Ithaca 37 riot gun in olive with the pistol-grip adapter and the
# ribbed "ringtail" forend, lying side-on on a carpet. Traced by hand from 2x
# crops (the carpet is too close to the gun's colour to segment). Scale 2.35
# px/mm: it gives the 18.5" riot barrel (20 mm at the muzzle, the chamber end
# 29 mm), a 1" magazine tube and a 7.3" receiver. Origin: the grip's centre line
# at its top (243, 520); the grip is raked 23-24 degrees like the triad rig's.
ITHACA_FRAME = {"px_per_mm": 2.35, "origin_px": (243, 520), "size": (1920, 1154)}


def ithaca():
    F = Frame(ITHACA_FRAME)
    obs = []

    def poly(name, pts, width, bevel, material, holes=(), **kw):
        rings = [[F.P(*p) for p in pts]] + [[F.P(*p) for p in h] for h in holes]
        obs.append(extrude(f"ithaca_{name}", [rings], width, bevel, M[material], **kw))

    def turned(name, prof_px, axis_py, material, verts=20):
        obs.append(lathe(f"ithaca_{name}", [(F.X(x), F.L(r)) for x, r in prof_px], F.Z(axis_py), M[material],
                         verts=verts))

    bore = 353.5
    # Receiver: the sloped top at the back, bottom-ejection trigger plate step, subtle top sighting groove.
    rcv_cuts = [
        sdf.RoundBox((F.X(510), 0.0, F.Z(323)), (F.L(170), 0.004, 0.0022), r=0.0005),
        sdf.RoundBox((F.X(545), 0.0, F.Z(455)), (F.L(92), 0.010, 0.006), r=0.0012),
    ]
    poly("receiver", [(282, 341), (330, 329), (712, 321), (712, 466), (668, 466), (662, 452), (297, 452)],
         0.032, 0.0024, "parkerized", cuts=rcv_cuts)
    # Internal bolt block (moves with pump in --fp).
    bolt = hs.box("ithaca_bolt", (F.L(120), 0.016, F.L(30)), (F.X(560), 0.0, F.Z(380)))
    obs.append(hs.finish(bolt, M["bright"], bevel=0.0008))
    # Pistol grip and its adapter, one moulding (black polymer).
    poly("grip", [(282, 341), (245, 348), (200, 370), (135, 400), (117, 415), (109, 432), (112, 450), (127, 465),
                  (165, 477), (180, 492), (182, 515), (162, 560), (140, 605), (118, 650), (97, 690), (90, 705),
                  (94, 713), (220, 711), (232, 703), (238, 690), (245, 650), (258, 610), (275, 570), (300, 535),
                  (325, 527), (315, 510), (295, 485), (290, 470), (297, 452)], 0.032, 0.008, "polymer", smooth=2,
         widths=[(F.X(110), 0.028), (F.X(200), 0.032), (F.X(282), 0.030)])
    # Trigger guard (a strip), trigger.
    obs.append(extrude("ithaca_guard", [[[F.P(*p) for p in [(303, 452), (316, 492), (338, 528), (380, 534),
                                                              (428, 532), (445, 508), (455, 470), (458, 452)]]]],
                       0.009, 0.001, M["parkerized"], stroke=F.L(9.0), smooth=2))
    poly("trigger", [(352, 452), (366, 452), (358, 470), (348, 490), (342, 515), (338, 522), (336, 514), (340, 492),
                     (344, 472)], 0.006, 0.0012, "parkerized")
    # Sling loop on the adapter.
    loop = [F.P(243 + 12 * math.cos(a), 331 + 12 * math.sin(a)) for a in np.linspace(0, 2 * PI, 17)]
    obs.append(extrude("ithaca_swivel", [[loop]], 0.004, 0.0012, M["parkerized"], stroke=F.L(4.0)))
    # Barrel: the thick chamber end to the forend, then 20 mm to the muzzle; gleaming brass front bead.
    turned("barrel", [(706, 34), (960, 34), (962, 31), (968, 23.5), (1822, 23.5)], bore, "parkerized", 24)
    turned("bore", [(1815, 19), (1823, 19)], bore, "bore", 14)
    turned("bead", [(1797, 0.5), (1800, 3.6), (1803, 0.5)], 327, "brass", 10)
    # Magazine tube, the ringtail forend (14 clean grooves), the magazine cap and the
    # barrel band with its sling swivel.
    turned("mag_tube", [(706, 30), (1360, 30)], 435, "parkerized", 20)
    prof = [(970, 30), (974, 46), (982, 52.5)]
    for i in range(12):
        x0 = 992 + i * 29.0
        prof += [(x0, 52.5), (x0 + 5.0, 46.8), (x0 + 11.0, 52.5)]
    prof += [(1346, 52.5), (1354, 46), (1358, 30)]
    turned("forend", prof, 427.5, "polymer", 16)
    turned("mag_cap", [(1356, 33), (1360, 38), (1376, 38), (1378, 35), (1381, 38), (1396, 38), (1398, 35),
                       (1401, 40), (1440, 40), (1445, 36), (1448, 28)], 425, "parkerized", 20)
    poly("band", [(1365, 372), (1395, 372), (1395, 392), (1365, 392)], 0.016, 0.002, "parkerized")
    poly("band_front", [(1440, 370), (1495, 370), (1488, 384), (1462, 392), (1447, 402), (1440, 402)], 0.012, 0.002,
         "parkerized")
    sw = [F.P(1457 + 10 * math.cos(a), 462 + 14 * math.sin(a)) for a in np.linspace(0, 2 * PI, 17)]
    obs.append(extrude("ithaca_swivel_front", [[sw]], 0.004, 0.0012, M["parkerized"], stroke=F.L(4.0)))
    # Slide action bars along the magazine tube, behind the forend.
    obs.append(hs.finish(hs.box("ithaca_bar_r", (F.L(260), 0.0024, F.L(9)), (F.X(840), -0.014, F.Z(402))),
                         M["bright"], bevel=0.0004))
    obs.append(hs.finish(hs.box("ithaca_bar_l", (F.L(260), 0.0024, F.L(9)), (F.X(840), 0.014, F.Z(402))),
                         M["bright"], bevel=0.0004))
    # Takedown screw and pins on the receiver's side (the photo's three dots).
    for px, py, rr in [(330, 365, 7.0), (330, 420, 5.0), (520, 440, 4.0)]:
        for side in (-1, 1):
            r = lathe(f"ithaca_pin_{px}{side}", [(0.0, F.L(rr)), (0.0012, F.L(rr) * 0.8), (0.0016, 0.0)], 0.0,
                      M["blued"], verts=10)
            r.data.transform(Matrix.Rotation(side * PI / 2, 4, "Z"))
            r.data.transform(Matrix.Translation((F.X(px), side * 0.0158, F.Z(py))))
            obs.append(r)
    return obs


# ---------------------------------------------------------------- the blades
# Held like the old block blades: the handle on the
# pistol-grip line through the fist, 23 degrees forward of vertical, the head
# above the thumb with the edge forward. Each photo lies with the handle along
# +x toward the pommel and the edge down, so photo (x, y, z) -> local
# (edge = -z, side = -y, handle toward the head = -x), then onto the gun frame.
MELEE_TILT = math.atan2(0.045, 0.105)
MELEE_GRIP_MID = V((-0.018, 0.0, -0.052))
PHOTO_TO_HAND = Matrix(((0, 0, -1, 0), (0, -1, 0, 0), (-1, 0, 0, 0), (0, 0, 0, 1)))


def to_hand(obs):
    m = Matrix.Translation(MELEE_GRIP_MID) @ Matrix.Rotation(MELEE_TILT, 4, "Y") @ PHOTO_TO_HAND
    for ob in obs:
        ob.data.transform(m)
    return obs


# "Bunnyman Hatchet.JPG" (KeeferC, Wikimedia Commons, CC BY-SA 4.0), 1280 x 960:
# a Plumb half-hatchet (hammer poll, nail notch, hickory handle) lying flat on a
# plaque, turned 22.7 degrees so the handle runs level. 3.24 px/mm: the handle
# end to the head's flat side is 13.5" (344 mm), the head 156 mm from poll to
# edge. Origin: the middle of the fist, 60 mm in from the butt.
HATCHET_FRAME = {"px_per_mm": 3.24, "origin_px": (1058, 541), "size": (1280, 960), "rotate": 22.714}


def hatchet():
    F = Frame(HATCHET_FRAME)
    obs = []
    head = [(110 + x, 260 + y) for x, y in [
        (28, 22), (95, 18), (128, 26), (132, 40), (125, 118), (140, 128), (165, 140), (185, 165), (192, 210),
        (188, 262), (178, 288), (160, 302), (172, 318), (205, 345), (232, 368), (244, 382), (226, 392), (222, 398),
        (246, 402), (252, 410), (270, 440), (292, 480), (306, 512), (300, 522), (240, 520), (150, 508), (70, 490),
        (38, 478), (28, 460), (42, 420), (42, 380), (30, 365), (30, 300), (40, 240), (38, 170), (30, 120),
        (28, 60)]]
    z_poll, z_eye0, z_eye1, z_edge = F.Z(380), F.Z(400), F.Z(570), F.Z(785)

    def head_w(X, Z):  # poll 25 mm, eye 30 mm, the bit tapering to a 1 mm edge
        w = np.where(Z > z_poll, 0.025, 0.030)
        t = np.clip((Z - z_edge) / (z_eye1 - z_edge), 0.0, 1.0)
        bit = 0.0012 + (0.026 - 0.0012) * t ** 0.8
        return np.where(Z < z_eye1, bit, w)
    head_ob = extrude("hatchet_head", [[[F.P(*p) for p in head]]], 0.030, 0.0025, M["fire_red"], widths=head_w,
                      smooth=1)
    # Multi-material finish on the axe head: fire-engine red enamel cheeks,
    # dark forged steel poll face, and razor-bright satin cutting bevel!
    head_ob.data.materials.append(M["forged"])
    head_ob.data.materials.append(M["edge"])
    z_bevel_top = z_edge + 0.022
    z_poll_face = F.Z(355)
    for poly in head_ob.data.polygons:
        c = poly.center
        if c.z < z_bevel_top:
            poly.material_index = 2  # razor-ground bright steel bevel
        elif c.z > z_poll_face or (c.z > z_eye1 - 0.008 and abs(c.y) < 0.011):
            poly.material_index = 1  # forged steel hammer poll & eye face
        else:
            poly.material_index = 0  # classic crimson Plumb / fire-hatchet enamel cheeks
    obs.append(head_ob)
    handle = [(300, 435), (355, 437), (430, 455), (505, 464), (580, 467), (680, 470), (780, 472), (860, 475),
              (960, 480), (1110, 485), (1235, 489), (1247, 492), (1255, 505), (1255, 595), (1240, 612), (1110, 605),
              (960, 595), (860, 587), (780, 581), (730, 579), (630, 572), (530, 565), (455, 557), (380, 556),
              (300, 560), (270, 545), (262, 450)]
    h_ob = extrude("hatchet_handle", [[[F.P(*p) for p in handle]]], 0.025, 0.0115, M["hickory"], smooth=2,
                   widths=[(F.X(300), 0.027), (F.X(700), 0.023), (F.X(1250), 0.026)])
    # Black friction-tape wrap near the grip butt for close-up player detail.
    h_ob.data.materials.append(M["rubber"])
    x_wrap0, x_wrap1 = F.X(935), F.X(1165)
    for poly in h_ob.data.polygons:
        if x_wrap0 <= poly.center.x <= x_wrap1:
            poly.material_index = 1
    obs.append(h_ob)
    # Visible steel locking wedge seated inside the wooden eye on top of the head.
    wedge = hs.box("hatchet_wedge", (0.004, 0.010, 0.026), (F.X(148), 0.0, F.Z(505)))
    obs.append(hs.finish(wedge, M["bright"], bevel=0.0006))
    return to_hand(obs)


# "Chinese and old North American cleavers noBG.jpg" (David R. Ingham, Wikimedia
# Commons, CC BY-SA 4.0), 1280 x 736: the top one, a Chinese cleaver "made in
# China" with a turned wooden handle and a steel ferrule. 3.30 px/mm: a 230 mm
# blade 74 mm deep, 347 mm overall. Origin: the middle of the fist on the handle.
CLEAVER_FRAME = {"px_per_mm": 3.30, "origin_px": (1040, 103), "size": (1280, 736)}


def cleaver():
    F = Frame(CLEAVER_FRAME)
    obs = []
    blade = [(75, 70), (300, 67), (560, 64), (805, 61), (812, 64), (812, 140), (808, 333), (600, 330), (300, 322),
             (60, 306), (53, 298), (55, 250), (64, 150), (72, 80)]
    # Authentic circular butcher's hanging hole near the top-front corner of the blade.
    hole = [(130 + 16.0 * math.cos(a), 118 + 16.0 * math.sin(a)) for a in np.linspace(0, 2 * PI, 18, endpoint=False)]
    edge_z = lambda X: F.Z(300) + (F.Z(333) - F.Z(300)) * np.clip((X - F.X(55)) / (F.X(808) - F.X(55)), 0, 1)

    def blade_w(X, Z):  # 3.4 mm at the heavy spine, ground to a 0.6 mm edge over the lower 22 mm
        t = np.clip((Z - edge_z(X)) / 0.022, 0.0, 1.0)
        return 0.0006 + (0.0034 - 0.0006) * t ** 0.72
    blade_ob = extrude("cleaver_blade", [[[F.P(*p) for p in blade], [F.P(*p) for p in hole]]], 0.0034, 0.0006,
                       M["kurouchi"], widths=blade_w, smooth=1)
    # Dark hammered kurouchi upper spine, satin carbon mid-flat, mirror-bright lower bevel edge.
    blade_ob.data.materials.append(M["carbon"])
    blade_ob.data.materials.append(M["edge"])
    for poly in blade_ob.data.polygons:
        c = poly.center
        ez = float(edge_z(c.x))
        above_edge = c.z - ez
        if above_edge < 0.014:
            poly.material_index = 2  # razor-bright ground cutting bevel
        elif above_edge < 0.036:
            poly.material_index = 1  # satin carbon steel transition
        else:
            poly.material_index = 0  # dark forged hammered upper flat
    obs.append(blade_ob)
    obs.append(lathe("cleaver_ferrule", [(F.X(806), F.L(30)), (F.X(812), F.L(39)), (F.X(850), F.L(38)),
                                         (F.X(860), F.L(36))], F.Z(101), M["ferrule"], verts=20))
    prof = [(858, 40), (866, 50), (900, 52), (904, 49.5), (908, 52), (1020, 51.5), (1024, 49), (1028, 51.5),
            (1140, 50.5), (1144, 48), (1148, 50.5), (1180, 49), (1192, 44), (1198, 34), (1200, 12)]
    obs.append(lathe("cleaver_handle", [(F.X(x), F.L(r)) for x, r in prof], F.Z(103), M["pale_wood"], verts=20))
    obs.append(lathe("cleaver_washer", [(F.X(1196), F.L(16)), (F.X(1200), F.L(16))], F.Z(103), M["brass"], verts=14))
    obs.append(lathe("cleaver_pin", [(F.X(1199), F.L(9)), (F.X(1204), F.L(7))], F.Z(103), M["ferrule"], verts=12))
    return to_hand(obs)


WEAPONS = {
    "type56": {
        "parts": TYPE56, "extra": type56_extra, "tris": 3600, "fp_tris": 9500, "muzzle_px": (1856, 170),
        "fp_shift": (-0.054, 0.0, -0.0472),
        "fp_groups": {
            "slide": ("type56_carrier", "type56_charging"),
            "magazine": ("type56_magazine", "type56_magrib0-1", "type56_magrib01", "type56_magrib1-1", "type56_magrib11"),
            "stock": ("type56_stock", "type56_buttplate"),
        },
    },
    "smg": {
        "parts": UZI, "extra": uzi_extra, "outlines": "uzi", "tris": 3200, "fp_tris": 9000, "muzzle_px": (1094, 224),
        "fp_shift": (-0.054, 0.0, -0.045),
        "fp_groups": {
            "slide": ("uzi_knob", "uzi_knob_shoe", "uzi_bolt"),
            "magazine": ("uzi_magazine",),
        },
    },
    # The player's models, reduced: same UVs and maps (at 1024), moved so the grip's top is the origin.
    "m32": {"reduce": "assets/weapons/m32/m32.gltf", "offset": (0.06, 0.0, 0.05), "drop": ("lens", "reticle"),
            "tris": 4500, "muzzle": (0.486 + 0.06, 0.05)},
    "magnum44": {"reduce": "assets/weapons/magnum44/magnum44.gltf", "offset": (0.074, 0.0, 0.045),
                 "drop": ("speedloader",), "tris": 3200, "muzzle": (0.1769 + 0.074, 0.0014 + 0.045)},
    # The jet troopers (docs/design.md §8.8f, 2026-12-04): the Kite's suppressed M14 is the operative's
    # M14/P; the Hornet's two switched Glocks are the operative's Glock 22 (it already has the switch).
    "m14": {"reduce": "assets/weapons/m14p/m14p.gltf", "offset": (0.08, 0.0, 0.055), "tris": 4200,
            "muzzle": (0.865 + 0.08, 0.055)},
    "glock": {"reduce": "assets/weapons/glock22/glock22.gltf", "offset": (0.072, 0.0, 0.036), "tris": 3200,
              "muzzle": (0.099 + 0.072, 0.036)},
    "hatchet": {"build": hatchet, "frame": HATCHET_FRAME, "tris": 2200, "melee": True},
    "cleaver": {"build": cleaver, "frame": CLEAVER_FRAME, "tris": 2000, "melee": True},
    "pump": {
        "build": ithaca, "frame": ITHACA_FRAME, "tris": 3200, "fp_tris": 9500, "muzzle_px": (1822, 353.5),
        "fp_shift": (-0.036, 0.0, -0.0708),
        "fp_groups": {
            "pump": ("ithaca_forend", "ithaca_bar_r", "ithaca_bar_l"),
            "bolt": ("ithaca_bolt",),
        },
    },
}


# ---------------------------------------------------------------- build, bake, export
def build_weapon(name):
    w = WEAPONS[name]
    if "build" in w:
        return w["build"]()
    return build_traced(w.get("outlines", name), w["parts"], w.get("extra"))


def tri(ob):
    ob.data.calc_loop_triangles()
    return len(ob.data.loop_triangles)


def apply_mods(ob):
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    for m in list(ob.modifiers):
        bpy.ops.object.modifier_apply(modifier=m.name)


def fix_normals(ob):
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(ob.data)
    bm.free()


def join(obs, name):
    bpy.ops.object.select_all(action="DESELECT")
    for ob in obs:
        ob.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]
    bpy.ops.object.join()
    ob = bpy.context.active_object
    ob.name = ob.data.name = name
    return ob


def make_low(parts, target):
    """Decimates a copy of every part to share `target` triangles without crushing forends or complex SDF silhouettes."""
    counts = [tri(p) for p in parts]
    is_fp = target > 5000
    small_cap = 520 if is_fp else 110
    small_budget = 0
    big_weights = []
    small_keep = []
    for p, n in zip(parts, counts):
        if "forend" in p.name and n <= 2800:
            keep = n if is_fp else min(n, 1450)
            small_keep.append(keep)
            small_budget += keep
            big_weights.append(0.0)
        elif n <= 1600:
            keep = min(n, small_cap)
            small_keep.append(keep)
            small_budget += keep
            big_weights.append(0.0)
        else:
            small_keep.append(0)
            # Sublinear weighting keeps high-frequency SDF groove meshes (e.g. Uzi handguard)
            # from starving curved/holed silhouettes like the folded stock.
            w = math.sqrt(max(n, 1)) * (1.35 if "stock" in p.name else 1.0)
            big_weights.append(w)
    big_budget = max(target - small_budget, int(target * 0.42))
    w_sum = max(sum(big_weights), 1e-6)
    lows = []
    for p, n, sk, bw in zip(parts, counts, small_keep, big_weights):
        lo = p.copy()
        lo.data = p.data.copy()
        lo.name = p.name + "_low"
        hs.col().objects.link(lo)
        if sk > 0:
            r = sk / max(n, 1)
        else:
            alloc = big_budget * (bw / w_sum)
            floor = 320.0 if is_fp else (480.0 if "stock" in p.name else (220.0 if n > 25000 else 110.0))
            r = min(1.0, max(alloc, floor) / max(n, 1))
        if r < 0.995:
            d = lo.modifiers.new("decimate", "DECIMATE")
            d.ratio = r
        apply_mods(lo)
        lows.append(lo)
    return lows


def explode(obs, sign):
    for i, ob in enumerate(obs):
        ob.data.transform(Matrix.Translation((0, 0, sign * (i + 1) * 1.0)))


def _fp_part_id(ob_name, groups):
    for idx, (_gname, members) in enumerate(groups, start=1):
        if ob_name in members:
            return idx
    return 0


def _split_by_part_id(low, group_names):
    """Splits a baked mesh into named objects by its integer face attribute `part_id` (0 = body)."""
    low.name = low.name + "_src"
    low.data.name = low.data.name + "_src"
    out = []
    for pid, gname in enumerate(["body"] + group_names):
        sub = low.copy()
        sub.data = low.data.copy()
        sub.name = sub.data.name = gname
        hs.col().objects.link(sub)
        bm = bmesh.new()
        bm.from_mesh(sub.data)
        layer = bm.faces.layers.int.get("part_id")
        if layer is not None:
            bmesh.ops.delete(bm, geom=[f for f in bm.faces if f[layer] != pid], context="FACES")
        if len(bm.faces) == 0:
            bm.free()
            bpy.data.objects.remove(sub)
            continue
        bm.to_mesh(sub.data)
        bm.free()
        if "part_id" in sub.data.attributes:
            sub.data.attributes.remove(sub.data.attributes["part_id"])
        sub.data.shade_smooth()
        sub.modifiers.new("tri", "TRIANGULATE")
        apply_mods(sub)
        out.append(sub)
    bpy.data.objects.remove(low)
    return out


def bake_and_export(name, parts, out_dir, fp=False):
    w = WEAPONS[name]
    fp_shift = w.get("fp_shift", (0.0, 0.0, 0.0)) if fp else (0.0, 0.0, 0.0)
    groups = list(w.get("fp_groups", {}).items()) if fp else []
    for p in parts:
        apply_mods(p)
        if fp:
            p.data.transform(Matrix.Translation(fp_shift))
    target = w.get("fp_tris", w["tris"]) if fp else w["tris"]
    lows = make_low(parts, target)
    if fp and groups:
        for p, lo in zip(parts, lows):
            pid = _fp_part_id(p.name, groups)
            attr = lo.data.attributes.get("part_id") or lo.data.attributes.new("part_id", "INT", "FACE")
            attr.data.foreach_set("value", [pid] * len(lo.data.polygons))
    explode(parts, 1)
    explode(lows, 1)
    high = join(parts, f"{name}_high")
    low = join(lows, name)
    # Un-explode after the bake: every vertex knows its part from its height.
    bakeutil.unwrap(low, angle_deg=50.0, margin=0.004)
    tex_dir = os.path.join(out_dir, "textures")
    mats = [m for m in M.values()]
    stem = f"{name}_fp" if fp else name
    # Parts are exploded 1.0 m apart during bake, so a generous cage/ray completely avoids ray-miss black spots.
    tex = bakeutil.bake_textures(high, low, mats, args.tex, tex_dir, stem, cage=0.0055, ray=0.022,
                                 ao_distance=0.022, grime=0.32, log=print)
    bpy.data.objects.remove(high)
    for v in low.data.vertices:
        v.co.z -= round(v.co.z)
    em = tex.pop("emission")
    bpy.data.images.remove(em)
    try:
        os.remove(os.path.join(tex_dir, f"{stem}_emission.png"))
    except OSError:
        pass
    m = bakeutil.apply_baked_material(low, {**tex, "emission": bpy.data.images.new("black", 4, 4)}, stem,
                                      emission_strength=0.0)
    # No emission: drop the node so the exporter writes none.
    for n in list(m.node_tree.nodes):
        if n.type == "TEX_IMAGE" and n.image and n.image.name == "black":
            m.node_tree.nodes.remove(n)
    out_name = {"pump": "ithaca37_fp", "smg": "uzi_fp", "type56": "type56_fp"}.get(name, f"{name}_fp") if fp else name
    path = os.path.join(out_dir, f"{out_name}.gltf")
    if fp and groups:
        split_obs = _split_by_part_id(low, [g[0] for g in groups])
        bakeutil.export_gltf_many(split_obs, path)
        print(f"{out_name}: FP {sum(tri(o) for o in split_obs)} tris ({[o.name for o in split_obs]}) -> {path}")
        return split_obs
    low.data.shade_smooth()
    low.modifiers.new("tri", "TRIANGULATE")
    apply_mods(low)
    bakeutil.export_gltf(low, path)
    print(f"{name}: LOW {tri(low)} tris -> {path}")
    return [low]


def reduce_player_model(name, out_dir):
    """The player's glTF, joined, decimated to the budget, moved to the enemy-gun frame, maps at 1024."""
    w = WEAPONS[name]
    root = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
    bpy.ops.import_scene.gltf(filepath=os.path.join(root, w["reduce"]))
    obs = [o for o in bpy.data.objects if o.type == "MESH"]
    for o in list(obs):
        if o.name.split(".")[0] in w.get("drop", ()):
            bpy.data.objects.remove(o)
            obs.remove(o)
    for o in obs:  # bake parent transforms into the meshes
        o.data = o.data.copy()
        mw = o.matrix_world.copy()
        o.parent = None
        o.matrix_world = Matrix.Identity(4)
        o.data.transform(mw)
    for o in [o for o in bpy.data.objects if o.type != "MESH"]:
        bpy.data.objects.remove(o)
    low = join(obs, name)
    n = tri(low)
    d = low.modifiers.new("decimate", "DECIMATE")
    d.ratio = min(1.0, w["tris"] / max(n, 1))
    apply_mods(low)
    low.data.transform(Matrix.Translation(w["offset"]))
    low.modifiers.new("tri", "TRIANGULATE")
    apply_mods(low)
    os.makedirs(os.path.join(out_dir, "textures"), exist_ok=True)
    for m in low.data.materials:
        m.node_tree.nodes["Principled BSDF"].inputs["Emission Strength"].default_value = 0.0
        for nd in list(m.node_tree.nodes):
            if nd.type != "TEX_IMAGE" or nd.image is None:
                continue
            if "emission" in nd.image.name:
                m.node_tree.nodes.remove(nd)
                continue
            img = nd.image
            key = img.name.rsplit("_", 1)[-1].split(".")[0]
            img.scale(min(img.size[0], args.tex), min(img.size[1], args.tex))
            img.filepath_raw = os.path.join(out_dir, "textures", f"{name}_tp_{key}.png")
            img.file_format = "PNG"
            img.save()
            img.name = f"{name}_tp_{key}"
            # bpy's Image.scale doesn't always stick on images loaded from a glTF: make sure on disk.
            from PIL import Image as PImage
            pim = PImage.open(img.filepath_raw)
            if max(pim.size) > args.tex:
                pim.resize((args.tex, args.tex), PImage.LANCZOS).save(img.filepath_raw, optimize=True)
    path = os.path.join(out_dir, f"{name}.gltf")
    bakeutil.export_gltf(low, path)
    # The exporter writes the images again from memory at their loaded size: downscale on disk last.
    from PIL import Image as PImage
    for key in ("basecolor", "normal", "orm"):
        fp = os.path.join(out_dir, "textures", f"{name}_tp_{key}.png")
        if os.path.exists(fp):
            pim = PImage.open(fp)
            if max(pim.size) > args.tex:
                pim.resize((args.tex, args.tex), PImage.LANCZOS).save(fp, optimize=True)
    print(f"{name}: reduced {n} -> {tri(low)} tris -> {path}")
    return low


def setup_render(samples, res=(960, 420)):
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = samples
    scene.render.resolution_x, scene.render.resolution_y = res
    scene.render.film_transparent = False
    scene.view_settings.view_transform = "AgX"
    world = bpy.data.worlds.new("w")
    world.color = (0.035, 0.037, 0.04)
    scene.world = world

    def area(nm, loc, energy, size, color=(1, 1, 1), aim=(0.15, 0, -0.05)):
        ld = bpy.data.lights.new(nm, "AREA")
        ld.energy, ld.color, ld.size = energy, color, size
        ob = hs.link(bpy.data.objects.new(nm, ld))
        ob.location = loc
        ob.rotation_euler = (V(aim) - V(loc)).to_track_quat("-Z", "Y").to_euler()

    area("key", (-0.2, -1.2, 1.0), 90, 1.6)
    area("top", (0.2, 0.0, 1.2), 50, 1.8)
    area("fill", (0.6, 1.2, 0.3), 45, 1.4, (0.75, 0.85, 1.0))
    area("rim", (1.4, -0.4, 0.4), 50, 0.8, (1.0, 0.85, 0.65))
    cam = hs.link(bpy.data.objects.new("cam", bpy.data.cameras.new("cam")))
    scene.camera = cam
    return cam


def shoot(cam, path, loc, target, lens=50, ortho=0.0):
    cam.data.type = "ORTHO" if ortho else "PERSP"
    if ortho:
        cam.data.ortho_scale = ortho
    cam.data.lens = lens
    cam.data.clip_start = 0.005
    cam.location = loc
    cam.rotation_euler = (V(target) - V(loc)).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    print("rendered", path)


def bbox(obs):
    pts = [o.matrix_world @ V(c) for o in obs for c in o.bound_box]
    lo = V((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    hi = V((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    return lo, hi


def render_previews(name, obs, stem):
    lo, hi = bbox(obs)
    tall = (hi.z - lo.z) > (hi.x - lo.x)
    cam = setup_render(args.samples if not args.fast else 16, (720, 920) if tall else (960, 420))
    c = (lo + hi) / 2
    span = max(hi.x - lo.x, hi.z - lo.z) * 1.12
    shoot(cam, f"{stem}_{name}_right.png", (c.x, -2.0, c.z), (c.x, 0, c.z), ortho=span)
    shoot(cam, f"{stem}_{name}_left.png", (c.x, 2.0, c.z), (c.x, 0, c.z), ortho=span)
    d = (hi - lo).length
    shoot(cam, f"{stem}_{name}_beauty.png", (c.x + 0.55 * d, -0.75 * d, c.z + 0.35 * d), c, lens=55)


def render_overlay(name, obs, path):
    """Right-side orthographic view at the photo's scale and frame (the photo shows the right side)."""
    fr = WEAPONS[name].get("frame") or load_outlines(WEAPONS[name].get("outlines", name))["frames"]["main"]
    s = fr["px_per_mm"] * 1000.0
    ox, oy = fr["origin_px"]
    W, H = fr["size"]
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 1
    scene.cycles.use_denoising = False
    scene.render.film_transparent = True
    scene.render.resolution_x, scene.render.resolution_y = W, H
    cam = hs.link(bpy.data.objects.new("cam", bpy.data.cameras.new("cam")))
    scene.camera = cam
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = W / s
    sx = -1.0 if fr.get("flip") else 1.0
    cx = sx * (W / 2 - ox) / s
    cz = -(H / 2 - oy) / s
    side = -1.0 if not fr.get("left_side") else 1.0
    cam.location = (cx, side * 2.0, cz)
    cam.rotation_euler = (V((cx, 0, cz)) - V(cam.location)).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    print("overlay render", path)


names = [n for n in (args.only.split(",") if args.only else WEAPONS.keys()) if n]
for name in names:
    for ob in list(bpy.data.objects):
        bpy.data.objects.remove(ob)
    hs.set_detail(hs.HIGH)
    hs.PARTS.clear()
    if "reduce" in WEAPONS[name]:
        if args.out:
            obs = [reduce_player_model(name, os.path.abspath(args.out))]
            mx = WEAPONS[name]["muzzle"]
            print(f"{name}: muzzle = Vector3({mx[0]:.3f}, {mx[1]:.3f}, 0)")
            if args.preview:
                render_previews(name, obs, args.preview)
        continue
    obs = build_weapon(name)
    print(f"{name}: {len(obs)} parts, HIGH {sum(tri(o) for o in obs)} tris (before modifiers)")
    if args.overlay:
        render_overlay(name, obs, args.overlay)
        continue
    if args.out:
        obs = bake_and_export(name, obs, os.path.abspath(args.out), fp=args.fp)
        mx = WEAPONS[name].get("muzzle")
        if mx is None and "muzzle_px" in WEAPONS[name]:
            F = Frame(WEAPONS[name].get("frame") or load_outlines(WEAPONS[name].get("outlines", name))["frames"]["main"])
            mx = F.P(*WEAPONS[name]["muzzle_px"])
        if mx is not None:
            sx, _sy, sz = WEAPONS[name].get("fp_shift", (0.0, 0.0, 0.0)) if args.fp else (0.0, 0.0, 0.0)
            print(f"{name}: muzzle = Vector3({mx[0] + sx:.4f}, {mx[1] + sz:.4f}, 0)")
    if args.preview:
        render_previews(name, obs, args.preview)
