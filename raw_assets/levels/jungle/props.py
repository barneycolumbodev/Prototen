"""Red Teak: the camp, the log yard, the mine and the paddies' set dressing (see build.py).

Every structure is built at real size from the jungle texture array; colliders
carry a ballistic surface (wood, sheet_metal, earth...). `keepout` rects are
handed on to flora.py so no tree grows through a roof.
"""
import math

import numpy as np

from envkit import rot_x, rot_y, rot_z  # noqa: F401
import fittings
from fittings import RUBBER, wheel
from jkit import frame

K = None
C = None
WOOD = (0.5, 0.5, 0.5)
DARK = (0.36, 0.33, 0.3)
POST = (0.44, 0.4, 0.36)


def setup(ctx):
    global K, C
    K = fittings.K = ctx["k"]
    C = ctx
    ctx.setdefault("keepout", [])


def keep(x0, y0, x1, y1):
    C["keepout"].append((min(x0, x1), min(y0, y1), max(x0, x1), max(y0, y1)))


def col_box(c, size, yaw=0.0, surface="wood", rx=0.0, ry=0.0):
    d = {"c": [round(float(v), 3) for v in c], "s": [round(float(v), 3) for v in size], "yaw": round(float(yaw), 2), "surface": surface}
    if rx:
        d["rx"] = round(float(rx), 2)
    if ry:
        d["ry"] = round(float(ry), 2)
    K.colliders.append(d)


def post(p0, p1, r=0.08, mat="boards", tint=POST, col=True, sides=8):
    K.cyl(p0, p1, r, mat, tint, sides=sides)
    if col and r >= 0.06:
        C["cyl_col"](p0, p1, r, "wood")


def log(p0, p1, r, end=0, col=True, bark_tint=(0.5, 0.46, 0.42), surface="wood"):
    """A felled teak log: bark sides, sawn ends from the camp atlas (end < 0: no end texture)."""
    p0 = np.asarray(p0, np.float64)
    p1 = np.asarray(p1, np.float64)
    K.cyl(p0, p1, r, "bark", bark_tint, sides=10, caps=False)
    d = (p1 - p0) / np.linalg.norm(p1 - p0)
    from envkit import basis_from_dir
    R = basis_from_dir(d)
    n = 10
    a = np.linspace(0, 2 * math.pi, n, endpoint=False)
    ring = np.stack([np.cos(a) * r, np.sin(a) * r, np.zeros(n)], 1)
    for p, rev, e in ((p0, True, end), (p1, False, (end + 1) % 4)):
        verts = ring @ R.T + p
        f = list(range(n))[::-1] if rev else list(range(n))
        if e >= 0:
            u0, v0, u1, v1 = K.rect("camp_atlas", "log_end_%d" % e)
            cu, cv = (u0 + u1) / 2, 1 - (v0 + v1) / 2
            hu, hv = (u1 - u0) / 2 * 0.96, (v1 - v0) / 2 * 0.96
            uv = np.stack([cu + np.cos(a) * hu, cv + np.sin(a) * hv], 1)[f]
            K._add(verts, [f], [uv], K.L("camp_atlas"), (0.5, 0.5, 0.5), 0.0)
        else:
            K._add(verts, [f], [verts[f][:, :2]], K.L("sawdust"), (0.6, 0.45, 0.32), 0.0)
    if col:
        C["cyl_col"](p0, p1, r, surface)


def plank_quad_double(p0, p1, p2, p3, mat, tint=None, tint_back=None):
    K.quad(p0, p1, p2, p3, mat, tint)
    K.quad(p3, p2, p1, p0, mat, tint_back or tint)


def stool(p, color, h=0.45):
    """A plastic stool, the camp's furniture."""
    q = np.asarray(p, np.float64)
    K.box(q + (0, 0, h - 0.02), (0.32, 0.32, 0.04), "plastic", color, chamfer=0.014)
    K.box(q + (0, 0, h - 0.055), (0.29, 0.29, 0.04), "plastic", tuple(c * 0.85 for c in color), faces=["-x", "+x", "-y", "+y"])
    for sx in (-1, 1):
        for sy in (-1, 1):
            K.cyl(q + (sx * 0.165, sy * 0.165, 0.0), q + (sx * 0.125, sy * 0.125, h - 0.05), 0.018, "plastic", color, sides=5, caps=False, r1=0.026)


def chair(p, yaw, color):
    """A monobloc plastic chair: slatted back, arms, splayed legs."""
    R, L = frame(p, yaw)
    K.box(L((0, -0.01, 0.43)), (0.45, 0.43, 0.03), "plastic", color, R=R, chamfer=0.012)
    K.box(L((0, -0.22, 0.405)), (0.44, 0.02, 0.05), "plastic", color, R=R)
    Rb = R @ rot_x(-12)
    for i in range(5):
        K.box(L((-0.15 + i * 0.075, 0.235, 0.645)), (0.05, 0.014, 0.4), "plastic", color, R=Rb)
    K.tube([L((-0.2, 0.19, 0.44)), L((-0.215, 0.27, 0.8)), L((-0.12, 0.29, 0.885)), L((0.12, 0.29, 0.885)), L((0.215, 0.27, 0.8)), L((0.2, 0.19, 0.44))], 0.018, "plastic", color, sides=6)
    for sx in (-1, 1):
        K.tube([L((sx * 0.215, 0.24, 0.66)), L((sx * 0.25, 0.0, 0.655)), L((sx * 0.245, -0.18, 0.63)), L((sx * 0.22, -0.2, 0.44))], 0.019, "plastic", color, sides=6)
        for sy in (-1, 1):
            K.cyl(L((sx * 0.235, sy * 0.225, 0.0)), L((sx * 0.19, sy * 0.18, 0.42)), 0.017, "plastic", color, sides=6, caps=False, r1=0.03)


def table(p, yaw, w, d, h=0.75, mat="boards", tint=WOOD, col=True):
    R, L = frame(p, yaw)
    K.box(L((0, 0, h - 0.025)), (w, d, 0.05), mat, tint, R=R)
    for sx in (-1, 1):
        for sy in (-1, 1):
            K.box(L((sx * (w / 2 - 0.06), sy * (d / 2 - 0.06), (h - 0.05) / 2)), (0.06, 0.06, h - 0.05), mat, tint, R=R)
    if col:
        col_box(L((0, 0, h - 0.025)), (w, d, 0.05), yaw, "wood")


def drum(p, color, lying=False, yaw=0.0):
    x, y, z = p
    if lying:
        d = np.array([math.cos(math.radians(yaw)), math.sin(math.radians(yaw)), 0.0]) * 0.44
        c = np.array([x, y, z + 0.29])
        K.cyl(c - d, c + d, 0.29, "paint_metal", color, sides=12)
        C["cyl_col"](c - d, c + d, 0.29, "sheet_metal")
    else:
        q = np.asarray(p, np.float64)
        K.lathe(q, [(0.285, 0.0), (0.285, 0.27), (0.3, 0.285), (0.3, 0.305), (0.285, 0.32), (0.285, 0.57), (0.3, 0.585), (0.3, 0.605), (0.285, 0.62), (0.285, 0.86)], "paint_metal", color, sides=16,
                cap_bottom=False, cap_top=False)
        K.turned(q, [(0.297, 0.85), (0.297, 0.885), (0.275, 0.885), (0.272, 0.865), (0.0, 0.868)], "rust", (0.5, 0.45, 0.4), sides=16)
        K.cyl(q + (0.17, 0.05, 0.866), q + (0.17, 0.05, 0.89), 0.035, "galv", (0.4, 0.4, 0.4), sides=8)
        C["cyl_col"]((x, y, z), (x, y, z + 0.88), 0.29, "sheet_metal")


def jerrycan(p, yaw, color):
    R, L = frame(p, yaw)
    K.cushion(L((0, 0, 0.215)), (0.34, 0.17, 0.43), "plastic", color, R=R, r=0.035)
    for s in (-1, 1):   # the pressed cross on each face
        for r in (-52, 52):
            K.box(L((0, s * 0.086, 0.21)), (0.36, 0.006, 0.02), "plastic", tuple(c * 0.8 for c in color), R=R @ rot_y(r))
    K.tube([L((-0.13, 0, 0.42)), L((-0.12, 0, 0.485)), L((0.03, 0, 0.485)), L((0.04, 0, 0.42))], 0.014, "plastic", color, sides=6)
    K.cyl(L((0.11, 0, 0.42)), L((0.135, 0, 0.475)), 0.028, "plastic", (0.12, 0.12, 0.12), sides=8)


def sack(p, yaw, tint=(0.5, 0.5, 0.5), rice=True):
    """A full woven sack, slumped, its ends pinched."""
    R, L = frame(p, yaw)
    if rice:
        K.cushion(L((0, 0, 0.14)), (0.62, 0.4, 0.27), "canvas", (0.82, 0.8, 0.72), R=R, r=0.1, puff=0.02, uv_scale=2.0)
        for s in (-1, 1):
            n = R @ np.array([0, float(s), 0])
            c, x = L((0, s * 0.222, 0.14)), R @ np.array([-float(s), 0, 0])
            up = np.array([0, 0, 1.0])
            K.quad(c - x * 0.22 - up * 0.085, c + x * 0.22 - up * 0.085, c + x * 0.22 + up * 0.085 - n * 0.004, c - x * 0.22 + up * 0.085 - n * 0.004, "camp_atlas", tint, rect="rice_sack")
    else:
        K.cushion(L((0, 0, 0.155)), (0.55, 0.42, 0.3), "canvas", tint, R=R, r=0.11, puff=0.02, uv_scale=2.0)


def crate_beer(p, yaw, n=1):
    R, L = frame(p, yaw)
    for i in range(n):
        with K.atlas("camp_atlas", "crate"):
            K.box(L((0, 0, 0.15 + i * 0.3)), (0.48, 0.34, 0.29), "camp_atlas", None, R=R, faces=["-y", "+y", "-x", "+x"])
        K.box(L((0, 0, 0.29 + i * 0.3)), (0.46, 0.32, 0.01), "plastic", (0.12, 0.3, 0.16), R=R, faces=["+z"])
        for bx in range(4):
            for by in range(3):
                K.cyl(L((-0.17 + bx * 0.113, -0.1 + by * 0.1, 0.29 + i * 0.3)), L((-0.17 + bx * 0.113, -0.1 + by * 0.1, 0.4 + i * 0.3)),
                      0.03, "glass", (0.35, 0.22, 0.08), sides=5, caps=True)


def boulder(c, half, R, tint, seed, detail):
    """A rock of `half` extents: a sphere cut by random planes, so it has faces and worn edges. Mossy on top."""
    rng = np.random.default_rng(900 + seed)
    f = (1 + math.sqrt(5)) / 2
    v = [np.array(q, np.float64) / math.hypot(1, f) for q in ((-1, f, 0), (1, f, 0), (-1, -f, 0), (1, -f, 0), (0, -1, f), (0, 1, f), (0, -1, -f), (0, 1, -f), (f, 0, -1), (f, 0, 1), (-f, 0, -1), (-f, 0, 1))]
    t = [(0, 11, 5), (0, 5, 1), (0, 1, 7), (0, 7, 10), (0, 10, 11), (1, 5, 9), (5, 11, 4), (11, 10, 2), (10, 7, 6), (7, 1, 8), (3, 9, 4), (3, 4, 2), (3, 2, 6), (3, 6, 8), (3, 8, 9), (4, 9, 5), (2, 4, 11),
         (6, 2, 10), (8, 6, 7), (9, 8, 1)]
    for _ in range(detail):
        mid, out = {}, []

        def m(a, b):
            key = (min(a, b), max(a, b))
            if key not in mid:
                q = v[a] + v[b]
                mid[key] = len(v)
                v.append(q / np.linalg.norm(q))
            return mid[key]
        for a, b, d in t:
            ab, bd, da = m(a, b), m(b, d), m(d, a)
            out += [(a, ab, da), (b, bd, ab), (d, da, bd), (ab, bd, da)]
        t = out
    pts = np.array(v)
    for _ in range(11):
        n = rng.normal(size=3)
        n /= np.linalg.norm(n)
        cut_at = rng.uniform(0.66, 0.9)
        over = np.maximum(pts @ n - cut_at, 0.0)
        pts = pts - over[:, None] * n * 0.92
    pts = pts / np.abs(pts).max(0) * (1 + 0.02 * rng.normal(size=(len(pts), 1)))
    world = (pts * half) @ R.T + c
    nz = (pts @ R.T)[:, 2]
    moss = np.clip((nz - 0.35) * 1.6 + 0.35 * np.sin(world[:, 0] * 4 + world[:, 1] * 3), 0, 1)[:, None]
    vt = np.array(tint) * (1 - moss) + np.array((0.24, 0.32, 0.12)) * moss
    faces = [list(q) for q in t]
    uvs = []
    for q in faces:
        nrm = np.cross(world[q[1]] - world[q[0]], world[q[2]] - world[q[0]])
        uvs.append(K._proj_uv(world[q], nrm, K.tile("limestone") * 0.7))
    K.raw(world, faces, uvs, "limestone", vtint=vt.astype(np.float32), tint=tint)


def rock(p, s, tint=(0.5, 0.5, 0.5), yaw=0.0, col=True, squash=0.7, seed=0):
    """A limestone boulder: a squashed lump of flat breaks, with a random twist."""
    rng = np.random.default_rng(seed)
    R = rot_z(yaw) @ rot_x(rng.uniform(-12, 12)) @ rot_y(rng.uniform(-12, 12))
    size = (s * rng.uniform(0.8, 1.2), s * rng.uniform(0.7, 1.1), s * squash)
    boulder(np.array((p[0], p[1], p[2] + size[2] * 0.35)), np.array(size) / 2 * 1.04, R, tint, seed, 2 if s > 0.9 else 1)
    if col and s > 0.6:
        col_box((p[0], p[1], p[2] + size[2] * 0.3), (size[0] * 0.85, size[1] * 0.85, size[2] * 0.75), yaw, "concrete")


# ====================================================================== the longhouse

HOUSE = dict(x0=-13.0, x1=1.0, y0=4.5, yv=6.5, y1=11.5, zf=0.85)


def longhouse():
    x0, x1, y0, yv, y1, zf = HOUSE["x0"], HOUSE["x1"], HOUSE["y0"], HOUSE["yv"], HOUSE["y1"], HOUSE["zf"]
    keep(x0 - 1.5, y0 - 3.5, x1 + 1.5, y1 + 1.5)
    cx = (x0 + x1) / 2
    cy = (y0 + y1) / 2
    W, D = x1 - x0, y1 - y0
    # stilts on stones, floor joists, the deck
    for x in np.arange(x0 + 0.15, x1, 2.0):
        for y in (y0 + 0.15, yv, (yv + y1) / 2, y1 - 0.15):
            g = C["gz"](x, y)
            K.box((x, y, g + 0.06), (0.36, 0.36, 0.14), "limestone", (0.5, 0.5, 0.5), chamfer=0.05)
            post((x, y, g + 0.1), (x, y, zf - 0.12), 0.1, tint=DARK)
    for y in (y0 + 0.15, yv, (yv + y1) / 2, y1 - 0.15):
        K.box((cx, y, zf - 0.17), (W, 0.12, 0.16), "boards", DARK)
    K.box((cx, cy, zf - 0.04), (W, D, 0.08), "planks", (0.52, 0.48, 0.44))
    K.box((cx, cy, zf - 0.09), (W, D, 0.02), "boards", (0.3, 0.27, 0.24), faces=["-z"])
    col_box((cx, cy, zf - 0.1), (W, D, 0.2), 0, "wood")
    # front ramp to the verandah (rising north to the deck) and a back ramp off the west end
    rl = 3.0
    ang = math.degrees(math.atan2(zf, rl))
    R = rot_x(ang)
    c = (-6.0, y0 - rl / 2, zf / 2 - 0.04)
    K.box(c, (2.4, math.hypot(rl, zf), 0.08), "planks", (0.55, 0.5, 0.45), R=R)
    col_box(c, (2.4, math.hypot(rl, zf), 0.12), 0, "wood", rx=ang)
    # west ramp (down toward the generator): rising east
    R = rot_z(-90) @ rot_x(ang)
    c = (x0 - rl / 2, 9.0, zf / 2 - 0.04)
    K.box(c, (2.0, math.hypot(rl, zf), 0.08), "planks", (0.55, 0.5, 0.45), R=R)
    col_box(c, (2.0, math.hypot(rl, zf), 0.12), -90, "wood", rx=ang)
    # corner and wall posts up to the wall plate
    top = zf + 2.35
    for x in np.arange(x0, x1 + 0.01, 2.0):
        for y in (y0, yv, y1):
            post((x, y, zf), (x, y, top), 0.075, tint=DARK)
    # wall plate beams
    for y in (y0, yv, y1):
        K.box((cx, y, top), (W + 0.2, 0.14, 0.14), "boards", DARK)
    for x in (x0, x1):
        K.box((x, cy, top), (0.14, D + 0.2, 0.14), "boards", DARK)
    # ---- walls. South wall of the rooms (y = yv): woven bamboo to 1.0 m, open above, two doorways.
    doors_s = [(-10.4, -9.2), (-2.9, -1.7)]
    xs = [x0] + [v for d in doors_s for v in d] + [x1]
    for a, b in zip(xs[0::2], xs[1::2]):
        if b - a < 0.05:
            continue
        K.box(((a + b) / 2, yv, zf + 0.5), (b - a, 0.06, 1.0), "bamboo", (0.55, 0.5, 0.42))
        col_box(((a + b) / 2, yv, zf + 0.5), (b - a, 0.08, 1.0), 0, "wood")
        K.box(((a + b) / 2, yv, zf + 1.02), (b - a, 0.12, 0.05), "boards", DARK)
    # lintels over the doors (sight lines stay open above the half wall)
    for a, b in doors_s:
        K.box(((a + b) / 2, yv, zf + 2.1), (b - a + 0.2, 0.1, 0.1), "boards", DARK)
    # north wall (y = y1): boards full height, two window openings
    wins = [(-11.0, -9.6), (-6.5, -5.1), (-1.8, -0.6)]
    xs = [x0] + [v for w in wins for v in w] + [x1]
    for a, b in zip(xs[0::2], xs[1::2]):
        K.box(((a + b) / 2, y1, zf + 1.175), (b - a, 0.05, 2.35), "boards", (0.46, 0.42, 0.38))
        col_box(((a + b) / 2, y1, zf + 1.175), (b - a, 0.08, 2.35), 0, "wood")
    for a, b in wins:
        K.box(((a + b) / 2, y1, zf + 0.5), (b - a, 0.05, 1.0), "boards", (0.46, 0.42, 0.38))
        col_box(((a + b) / 2, y1, zf + 0.5), (b - a, 0.08, 1.0), 0, "wood")
        K.box(((a + b) / 2, y1, zf + 2.0), (b - a, 0.05, 0.7), "boards", (0.46, 0.42, 0.38))
    # end walls: boards with a doorway each; the gable triangles above
    for x in (x0, x1):
        dy0, dy1 = 8.4, 9.6
        for a, b in ((yv, dy0), (dy1, y1)):
            K.box((x, (a + b) / 2, zf + 1.175), (0.05, b - a, 2.35), "boards", (0.46, 0.42, 0.38))
            col_box((x, (a + b) / 2, zf + 1.175), (0.08, b - a, 2.35), 0, "wood")
        K.box((x, (dy0 + dy1) / 2, zf + 2.2), (0.05, dy1 - dy0, 0.3), "boards", (0.46, 0.42, 0.38))
    # inner partition at x = -4 with an opening
    for a, b in ((yv, 8.0), (9.2, y1)):
        K.box((-4.0, (a + b) / 2, zf + 1.175), (0.05, b - a, 2.35), "bamboo", (0.5, 0.46, 0.4))
        col_box((-4.0, (a + b) / 2, zf + 1.175), (0.08, b - a, 2.35), 0, "wood")
    # verandah rail (y = y0) with the ramp gap
    for a, b in ((x0, -7.2), (-4.8, x1)):
        K.box(((a + b) / 2, y0, zf + 0.9), (b - a, 0.08, 0.06), "boards", DARK)
        K.box(((a + b) / 2, y0, zf + 0.45), (b - a, 0.05, 0.05), "boards", DARK)
        col_box(((a + b) / 2, y0, zf + 0.5), (b - a, 0.08, 0.9), 0, "wood")
    # ---- roof: gable along x, tin on rafters, overhangs
    rz = zf + 3.75
    ez = zf + 2.25
    ov = 0.9
    ry = cy
    for side in (-1, 1):
        ye = (y0 - ov) if side < 0 else (y1 + ov)
        p0 = (x0 - ov, ye, ez - 0.25)
        p1 = (x1 + ov, ye, ez - 0.25)
        p2 = (x1 + ov, ry, rz)
        p3 = (x0 - ov, ry, rz)
        if side < 0:
            K.quad(p0, p1, p2, p3, "tin", (0.5, 0.5, 0.5))
            K.quad(p3, p2, p1, p0, "tin", (0.34, 0.32, 0.3))
        else:
            K.quad(p1, p0, p3, p2, "tin", (0.5, 0.5, 0.5))
            K.quad(p2, p3, p0, p1, "tin", (0.34, 0.32, 0.3))
        mid = np.mean([p0, p1, p2, p3], 0)
        run = abs(ry - ye)
        slope = math.degrees(math.atan2(rz - (ez - 0.25), run))
        col_box(mid, (x1 - x0 + 2 * ov, math.hypot(run, rz - ez + 0.25), 0.06), 0, "thin_metal", rx=-slope * side)
        for x in np.arange(x0, x1 + 0.01, 1.0):
            K.box((x, (ry + ye) / 2, (rz + ez - 0.25) / 2 - 0.09), (0.07, math.hypot(run, rz - ez), 0.1), "boards", DARK,
                  R=rot_x(-slope * side))
    K.box((cx, ry, rz - 0.05), (W + 2 * ov, 0.16, 0.14), "boards", DARK)
    for x in (x0, x1):
        K.quad((x, y0 - 0.0, top), (x, y1, top), (x, cy + 0.01, rz - 0.1), (x, cy - 0.01, rz - 0.1), "boards", (0.42, 0.38, 0.34), double=True)
    # ---- inside: the main room (west of the partition)
    z = zf
    table((-10.5, 9.5, z), 0, 1.8, 0.9, 0.72)
    with K.atlas("camp_atlas", "mahjong"):
        K.box((-10.5, 9.5, z + 0.735), (0.9, 0.6, 0.01), "camp_atlas", None, faces=["+z"])
    for dx, dy, c in ((-1.2, 0, (0.7, 0.12, 0.1)), (1.2, 0, (0.15, 0.3, 0.7)), (0, -0.85, (0.7, 0.12, 0.1)), (0, 0.85, (0.15, 0.55, 0.2))):
        stool((-10.5 + dx, 9.5 + dy, z), c)
    # the count table: bricks of product, bundles of cash, a scale
    table((-6.2, 10.5, z), 0, 2.2, 0.9, 0.78)
    for i in range(6):
        with K.atlas("camp_atlas", "bricks"):
            K.box((-7.0 + (i % 3) * 0.28, 10.4 + (i // 3) * 0.2, z + 0.84), (0.25, 0.17, 0.08), "camp_atlas", None, faces=["+z", "-y", "+y", "-x", "+x"])
    for i in range(5):
        with K.atlas("camp_atlas", "cash"):
            K.box((-5.8 + (i % 3) * 0.2, 10.3 + (i // 3) * 0.16, z + 0.83 + (i % 2) * 0.05), (0.17, 0.08, 0.05), "camp_atlas", None)
    K.box((-5.3, 10.6, z + 0.83), (0.28, 0.24, 0.07), "paint_metal", (0.55, 0.55, 0.58))
    for x in (-7.3, -5.4):
        chair((x, 9.7, z), 180, (0.85, 0.85, 0.82))
    # TV on a crate, mats, a calendar, the altar shelf, a rack of rifles
    K.box((-12.2, 8.3, z + 0.25), (0.6, 0.5, 0.5), "boards", WOOD)
    col_box((-12.2, 8.3, z + 0.25), (0.6, 0.5, 0.5), 0, "wood")
    K.box((-12.2, 8.3, z + 0.72), (0.52, 0.45, 0.44), "paint_metal", (0.16, 0.16, 0.17))
    K.quad((-11.93, 8.12, z + 0.56), (-11.93, 8.48, z + 0.56), (-11.93, 8.48, z + 0.86), (-11.93, 8.12, z + 0.86), "glass", (0.2, 0.25, 0.25))
    for i, y in enumerate((7.2, 8.0)):
        with K.atlas("camp_atlas", "mat"):
            K.box((-8.0 - i * 0.2, y, z + 0.01), (1.9, 0.8, 0.02), "camp_atlas", None, faces=["+z"])
    with K.atlas("camp_atlas", "calendar"):
        K.quad((-8.6, y1 - 0.04, z + 1.2), (-9.2, y1 - 0.04, z + 1.2), (-9.2, y1 - 0.04, z + 1.85), (-8.6, y1 - 0.04, z + 1.85), "camp_atlas", None, uv=K.rect("camp_atlas", "calendar"))
    with K.atlas("camp_atlas", "shrine"):
        K.box((-12.6, 10.6, z + 1.4), (0.5, 0.6, 0.04), "camp_atlas", None, faces=["+z", "-z", "-x", "+x", "-y", "+y"])
    K.cyl((-12.6, 10.6, z + 1.42), (-12.6, 10.6, z + 1.52), 0.05, "lacquer", (0.7, 0.1, 0.08), sides=8)
    for i in range(4):
        K.box((-12.88, 7.0 + i * 0.22, z + 1.0), (0.05, 0.05, 1.0), "darkwood", (0.3, 0.3, 0.3),
              R=rot_y(-8))
    # crates of beer, sacks of rice along the walls
    crate_beer((-12.4, 11.0, z), 0, 2)
    crate_beer((-11.9, 11.0, z), 0, 1)
    for i in range(4):
        sack((-4.8 - (i % 2) * 0.65, 11.05, z + (i // 2) * 0.28), 0)
    # hammocks between the verandah posts
    for xa, xb in ((-13.0, -11.0), (-1.0, 1.0)):
        pts = [(xa + (xb - xa) * t, y0 + 0.1, z + 1.6 - 0.55 * math.sin(math.pi * t)) for t in np.linspace(0, 1, 9)]
        K.tube(pts, 0.16, "canvas", (0.5, 0.18, 0.12), sides=6)
    # the bunk room (east of the partition): two beds with nets
    for y in (7.4, 10.5):
        K.box((-1.5, y, z + 0.25), (1.9, 0.9, 0.5), "boards", WOOD)
        col_box((-1.5, y, z + 0.25), (1.9, 0.9, 0.5), 0, "wood")
        K.box((-1.5, y, z + 0.52), (1.85, 0.85, 0.06), "canvas", (0.7, 0.66, 0.6))
        K.box((-1.5, y, z + 1.45), (1.9, 0.95, 1.3), "canvas", (0.78, 0.78, 0.74), faces=["+z", "-x", "+x", "-y", "+y"])
    # chairs on the verandah, a cooler, bottles
    chair((-11.8, 5.2, z), 200, (0.15, 0.35, 0.7))
    chair((-0.5, 5.4, z), 160, (0.75, 0.15, 0.1))
    K.box((-1.4, 5.0, z + 0.2), (0.6, 0.4, 0.4), "plastic", (0.85, 0.85, 0.85), chamfer=0.03)
    K.box((-1.4, 5.0, z + 0.41), (0.62, 0.42, 0.04), "plastic", (0.7, 0.12, 0.1), chamfer=0.01)
    # the camp sign over the ramp
    K.sign((-6.0, y0 - 0.06, zf + 2.55), 2.4, 0.6, 0, "camp_atlas", "sign_camp", depth=0.04, back_mat="boards", back_tint=DARK)
    C["light"]((-8.0, 9.0, zf + 2.2), (1.0, 0.82, 0.6), 3.0, dyn=True, rng=6.0)


# ====================================================================== camp

def water_tower(x, y):
    keep(x - 1.8, y - 1.8, x + 1.8, y + 1.8)
    g = C["gz"](x, y)
    h = 3.2
    for sx in (-1, 1):
        for sy in (-1, 1):
            post((x + sx * 0.8, y + sy * 0.8, g), (x + sx * 0.75, y + sy * 0.75, g + h), 0.09, tint=DARK)
    for zz in (1.2, 2.4):
        for sy in (-1, 1):
            K.box((x, y + sy * 0.78, g + zz), (1.6, 0.07, 0.07), "boards", DARK)
    K.box((x, y, g + h + 0.05), (1.8, 1.8, 0.1), "boards", WOOD)
    col_box((x, y, g + h + 0.05), (1.8, 1.8, 0.1), 0, "wood")
    K.cyl((x, y, g + h + 0.1), (x, y, g + h + 1.6), 0.75, "plastic", (0.12, 0.28, 0.62), sides=16)
    K.cyl((x, y, g + h + 1.6), (x, y, g + h + 1.7), 0.3, "plastic", (0.1, 0.24, 0.55), sides=12)
    C["cyl_col"]((x, y, g + h + 0.1), (x, y, g + h + 1.6), 0.75, "thin_metal")
    K.tube([(x + 0.6, y - 0.3, g + h + 0.3), (x + 0.9, y - 0.4, g + h), (x + 1.0, y - 0.4, g + 0.3), (x + 3.0, y - 1.5, g + 0.05)], 0.03, "plastic", (0.2, 0.2, 0.2))


def generator(x, y):
    keep(x - 2.5, y - 2.0, x + 2.5, y + 2.0)
    g = C["gz"](x, y)
    # tin lean-to
    for px, py, h in ((-1.8, -1.4, 2.2), (1.8, -1.4, 2.2), (-1.8, 1.4, 2.6), (1.8, 1.4, 2.6)):
        post((x + px, y + py, g), (x + px, y + py, g + h), 0.07, tint=DARK)
    K.quad((x - 2.1, y - 1.7, g + 2.15), (x + 2.1, y - 1.7, g + 2.15), (x + 2.1, y + 1.7, g + 2.65), (x - 2.1, y + 1.7, g + 2.65), "tin", (0.5, 0.5, 0.5), double=True)
    K.box((x, y, g + 0.08), (3.6, 2.8, 0.16), "concrete", (0.45, 0.42, 0.38))
    col_box((x, y, g + 0.08), (3.6, 2.8, 0.16), 0, "concrete")
    K.box((x - 0.3, y + 0.2, g + 0.6), (1.36, 0.76, 0.7), "paint_metal", (0.75, 0.58, 0.08), chamfer=0.04)
    for s in (-1, 1):   # skid, lifting frame, hinges
        K.box((x - 0.3, y + 0.2 + s * 0.34, g + 0.2), (1.5, 0.08, 0.09), "rust", (0.4, 0.36, 0.32))
        K.tube([(x - 0.3 + s * 0.66, y - 0.12, g + 0.24), (x - 0.3 + s * 0.66, y - 0.12, g + 1.02), (x - 0.3 + s * 0.66, y + 0.52, g + 1.02), (x - 0.3 + s * 0.66, y + 0.52, g + 0.24)], 0.02, "paint_metal",
               (0.2, 0.2, 0.2), sides=6)
    for i in range(6):  # radiator end
        K.box((x + 0.382, y + 0.2, g + 0.36 + i * 0.09), (0.014, 0.56, 0.03), "plastic", (0.12, 0.12, 0.12))
    K.box((x + 0.1, y - 0.19, g + 0.62), (0.36, 0.02, 0.34), "plastic", (0.12, 0.12, 0.12), chamfer=0.008)      # panel
    for i in range(3):
        K.cyl((x - 0.02 + i * 0.11, y - 0.2, g + 0.7), (x - 0.02 + i * 0.11, y - 0.212, g + 0.7), 0.035, "glass", (0.6, 0.6, 0.55), sides=10)
        K.cyl((x - 0.02 + i * 0.11, y - 0.2, g + 0.54), (x - 0.02 + i * 0.11, y - 0.218, g + 0.54), 0.016, "lacquer", ((0.6, 0.08, 0.05), (0.1, 0.4, 0.15), (0.6, 0.5, 0.1))[i], sides=8)
    K.cyl((x - 0.75, y + 0.2, g + 0.95), (x - 0.75, y + 0.2, g + 0.99), 0.06, "galv", None, sides=10)
    K.quad((x - 0.9, y - 0.184, g + 0.42), (x - 0.18, y - 0.184, g + 0.42), (x - 0.18, y - 0.184, g + 0.82), (x - 0.9, y - 0.184, g + 0.82), "camp_atlas", None, rect="plate")
    K.cyl((x + 0.3, y + 0.4, g + 0.95), (x + 0.3, y + 0.4, g + 1.6), 0.05, "rust", (0.4, 0.36, 0.32), sides=6)
    col_box((x - 0.3, y + 0.2, g + 0.55), (1.4, 0.8, 0.8), 0, "sheet_metal")
    drum((x + 1.2, y + 0.6, g + 0.16), (0.12, 0.25, 0.55))
    drum((x + 1.2, y - 0.4, g + 0.16), (0.55, 0.12, 0.1))
    drum((x + 2.6, y - 1.6, g), (0.15, 0.3, 0.12), lying=True, yaw=20)
    for i in range(3):
        jerrycan((x - 1.4 + i * 0.4, y - 1.0, g + 0.16), 5 * i, [(0.7, 0.1, 0.08), (0.75, 0.6, 0.1), (0.2, 0.35, 0.15)][i])
    # power cable: generator -> longhouse corner -> along the eaves to the cook tarp
    hx0, hy0 = HOUSE["x0"], HOUSE["y0"]
    K.tube([(x - 0.9, y + 0.5, g + 0.6), (x - 1.6, y + 1.5, g + 0.05), (hx0 + 0.5, hy0 + 0.6, 0.05), (hx0, hy0, 2.8), (HOUSE["x1"], hy0, 2.8),
            (6.0, 1.2, 2.7), (8.0, -1.0, 2.5)], 0.015, "plastic", (0.08, 0.08, 0.08), sides=4)
    for t in np.linspace(0.1, 0.9, 7):
        bx = hx0 + (HOUSE["x1"] - hx0) * t
        K.cyl((bx, hy0, 2.78), (bx, hy0, 2.62), 0.035, "lantern", (0.9, 0.85, 0.7), sides=6)


def cook_shelter(x, y):
    keep(x - 3.8, y - 3.0, x + 3.8, y + 3.0)
    g = C["gz"](x, y)
    W, D = 6.4, 4.8
    pts = [(-W / 2, -D / 2, 2.15), (W / 2, -D / 2, 2.15), (W / 2, D / 2, 2.85), (-W / 2, D / 2, 2.85)]
    for px, py, h in pts:
        post((x + px, y + py, g), (x + px, y + py, g + h), 0.06, mat="bamboo", tint=(0.55, 0.52, 0.36))
    post((x, y + D / 2, g), (x, y + D / 2, g + 2.85), 0.06, mat="bamboo", tint=(0.55, 0.52, 0.36))
    # the blue tarp, sagging between the poles
    n = 6
    grid = []
    for j in range(n + 1):
        for i in range(n + 1):
            u, v = i / n, j / n
            px = -W / 2 - 0.25 + (W + 0.5) * u
            py = -D / 2 - 0.25 + (D + 0.5) * v
            pz = 2.15 + 0.7 * v - 0.22 * math.sin(math.pi * u) * math.sin(math.pi * v) - 0.05
            grid.append((x + px, y + py, g + pz))
    grid = np.array(grid)
    for j in range(n):
        for i in range(n):
            a = j * (n + 1) + i
            q = [a, a + 1, a + n + 2, a + n + 1]
            K.quad(*grid[q], "canvas", (0.12, 0.3, 0.62))
            K.quad(*grid[q[::-1]], "canvas", (0.1, 0.24, 0.5))
    # tables, stools, the kitchen
    table((x - 1.0, y + 0.2, g), 0, 2.4, 0.8, 0.74)
    table((x + 1.8, y - 0.6, g), 90, 1.6, 0.7, 0.74)
    for i in range(6):
        cc = [(0.75, 0.12, 0.1), (0.12, 0.3, 0.7), (0.1, 0.5, 0.2)][i % 3]
        stool((x - 2.0 + (i % 3) * 1.0, y + 0.2 + (1 if i < 3 else -1) * 0.75, g), cc)
    # gas ring, wok, rice pot, gas bottle
    K.box((x + 1.8, y + 1.6, g + 0.35), (1.6, 0.6, 0.7), "boards", WOOD)
    col_box((x + 1.8, y + 1.6, g + 0.35), (1.6, 0.6, 0.7), 0, "wood")
    K.lathe(np.array([x + 1.4, y + 1.6, g + 0.72]), [(0.02, 0), (0.22, 0.06), (0.3, 0.12)], "rust", (0.25, 0.22, 0.2), sides=12, cap_bottom=False, cap_top=False)
    K.cyl((x + 2.2, y + 1.6, g + 0.7), (x + 2.2, y + 1.6, g + 1.0), 0.18, "galv", (0.55, 0.55, 0.55), sides=12)
    K.cyl((x + 2.9, y + 1.9, g), (x + 2.9, y + 1.9, g + 0.55), 0.14, "paint_metal", (0.7, 0.1, 0.08), sides=10)
    for i in range(5):
        sack((x - 2.6 + (i % 3) * 0.66, y + 1.95, g + (i // 3) * 0.28), 0)
    crate_beer((x + 0.2, y + 2.0, g), 0, 3)
    crate_beer((x + 0.7, y + 2.0, g), 0, 2)
    # food on the table: rice bowls, a pot of soup, a plate of fish
    for i in range(5):
        K.lathe(np.array([x - 1.8 + i * 0.4, y + 0.2 + (0.15 if i % 2 else -0.15), g + 0.74]), [(0.03, 0), (0.07, 0.05), (0.075, 0.06)],
                "plastic", (0.82, 0.82, 0.78), sides=8, cap_top=True)
    K.cyl((x - 0.2, y + 0.2, g + 0.74), (x - 0.2, y + 0.2, g + 0.92), 0.16, "galv", (0.5, 0.5, 0.5), sides=12)
    # dried fish on a string
    with K.atlas("camp_atlas", "fish"):
        K.quad((x - 2.6, y - D / 2 + 0.2, g + 1.4), (x - 0.6, y - D / 2 + 0.2, g + 1.4), (x - 0.6, y - D / 2 + 0.2, g + 2.0), (x - 2.6, y - D / 2 + 0.2, g + 2.0),
               "camp_atlas", None, uv=K.rect("camp_atlas", "fish"), double=True)
    # bananas hanging from the back pole
    for i in range(14):
        a = i * 0.9
        p = (x + math.cos(a) * 0.12, y + D / 2 - 0.15 + math.sin(a) * 0.12, g + 1.6 - i * 0.03)
        K.cyl(p, (p[0] + math.cos(a) * 0.12, p[1] + math.sin(a) * 0.12, p[2] - 0.12), 0.025, "plastic", (0.55, 0.6, 0.12), sides=5)


def campfire(x, y):
    keep(x - 3.0, y - 3.0, x + 3.0, y + 3.0)
    g = C["gz"](x, y)
    for i in range(10):
        a = i / 10 * 2 * math.pi
        rock((x + math.cos(a) * 0.75, y + math.sin(a) * 0.75, g - 0.05), 0.32, (0.42, 0.4, 0.36), yaw=math.degrees(a), col=False, seed=40 + i, squash=0.55)
    with K.atlas("camp_atlas", "embers"):
        K.box((x, y, g + 0.03), (1.1, 1.1, 0.06), "camp_atlas", None, emit=1.6, faces=["+z"])
    for i in range(5):
        a = i * 1.3
        p0 = (x + math.cos(a) * 0.5, y + math.sin(a) * 0.5, g + 0.06)
        p1 = (x - math.cos(a) * 0.1, y - math.sin(a) * 0.1, g + 0.3)
        K.cyl(p0, p1, 0.06, "bark", (0.18, 0.16, 0.15), sides=6)
    # the tripod and the pot
    for i in range(3):
        a = i / 3 * 2 * math.pi + 0.4
        K.cyl((x + math.cos(a) * 0.9, y + math.sin(a) * 0.9, g), (x, y, g + 1.55), 0.03, "bamboo", (0.45, 0.4, 0.3), sides=5)
    K.tube([(x, y, g + 1.5), (x, y, g + 0.95)], 0.006, "galv", (0.3, 0.3, 0.3), sides=3)
    K.lathe(np.array([x, y, g + 0.6]), [(0.0, 0), (0.2, 0.03), (0.27, 0.15), (0.27, 0.36)], "rust", (0.12, 0.1, 0.1), sides=12, cap_top=True)
    # log benches round it
    for a, yaw in ((-0.4, 0), (1.9, 0), (3.6, 0)):
        c = np.array([x + math.cos(a) * 2.3, y + math.sin(a) * 2.3, g + 0.22])
        t = np.array([-math.sin(a), math.cos(a), 0]) * 1.0
        log(c - t, c + t, 0.22, end=2)
    chair((x + 1.8, y - 1.6, g), 230, (0.85, 0.85, 0.82))
    chair((x - 2.2, y - 1.2, g), 120, (0.12, 0.3, 0.7))
    crate_beer((x + 2.6, y + 0.8, g), 30, 1)
    for i in range(6):
        a = i * 1.1
        K.cyl((x + 2.2 + math.cos(a) * 0.4, y - 0.6 + math.sin(a) * 0.5, g), (x + 2.2 + math.cos(a) * 0.4 + 0.2, y - 0.6 + math.sin(a) * 0.5, g + 0.06),
              0.032, "glass", (0.3, 0.18, 0.06), sides=5)
    C["light"]((x, y, g + 0.6), (1.0, 0.55, 0.22), 3.5, dyn=True, rng=7.0)
    K.marker("smoke", (x, y, g + 0.6))


def spirit_house(x, y):
    keep(x - 0.8, y - 0.8, x + 0.8, y + 0.8)
    g = C["gz"](x, y)
    K.box((x, y, g + 0.1), (0.7, 0.7, 0.2), "concrete", (0.55, 0.52, 0.48))
    K.cyl((x, y, g + 0.2), (x, y, g + 1.25), 0.07, "lacquer", (0.7, 0.1, 0.08), sides=8)
    C["cyl_col"]((x, y, g), (x, y, g + 1.25), 0.08, "concrete")
    with K.atlas("camp_atlas", "shrine"):
        K.box((x, y, g + 1.5), (0.55, 0.45, 0.45), "camp_atlas", None)
    K.quad((x - 0.35, y - 0.32, g + 1.72), (x + 0.35, y - 0.32, g + 1.72), (x + 0.35, y, g + 2.0), (x - 0.35, y, g + 2.0), "lacquer", (0.75, 0.55, 0.12))
    K.quad((x + 0.35, y + 0.32, g + 1.72), (x - 0.35, y + 0.32, g + 1.72), (x - 0.35, y, g + 2.0), (x + 0.35, y, g + 2.0), "lacquer", (0.75, 0.55, 0.12))
    K.box((x, y - 0.3, g + 1.28), (0.6, 0.18, 0.03), "lacquer", (0.75, 0.55, 0.12))
    K.cyl((x - 0.15, y - 0.3, g + 1.3), (x - 0.15, y - 0.3, g + 1.42), 0.035, "plastic", (0.8, 0.2, 0.15), sides=6)
    K.cyl((x + 0.12, y - 0.3, g + 1.3), (x + 0.12, y - 0.3, g + 1.5), 0.03, "glass", (0.3, 0.42, 0.2), sides=6)


def motorbike(x, y, yaw, color):
    """A Honda-Win-ish workhorse: spoked wheels, a fork, a tank, a rack."""
    R, L = frame((x, y, C["gz"](x, y)), yaw)
    dark = (0.13, 0.13, 0.13)
    for fx in (-0.62, 0.62):
        pts = [L((fx + math.cos(a) * 0.255, 0, 0.3 + math.sin(a) * 0.255)) for a in np.linspace(0, math.tau, 17)[:-1]]
        K.tube(pts, 0.042, "plastic", RUBBER, sides=6, closed=True)
        for s in (-1, 1):
            K.turned(L((fx, s * 0.012, 0.3)), [(0.075, 0.0), (0.07, 0.03), (0.02, 0.05)], "galv", None, sides=10, R=R @ rot_x(-90 * s), cap_top=True)
        for i in range(8):
            a = i / 8 * math.tau
            K.cyl(L((fx, 0.02 * (-1) ** i, 0.3)), L((fx + math.cos(a) * 0.235, 0, 0.3 + math.sin(a) * 0.235)), 0.004, "galv", None, sides=3, caps=False)
        K.tube([L((fx - 0.27, 0, 0.44)), L((fx - 0.13, 0, 0.6)), L((fx + 0.1, 0, 0.61)), L((fx + 0.26, 0, 0.47))], 0.05, "paint_metal", color, sides=6)
    for s in (-1, 1):
        K.cyl(L((0.62, s * 0.075, 0.3)), L((0.42, s * 0.075, 0.95)), 0.022, "galv", None, sides=7)
        K.tube([L((-0.62, s * 0.09, 0.3)), L((-0.1, s * 0.08, 0.34)), L((0.28, s * 0.05, 0.75)), L((-0.35, s * 0.09, 0.72)), L((-0.62, s * 0.09, 0.3))], 0.016, "paint_metal", dark, sides=5)
        K.cyl(L((-0.6, s * 0.11, 0.34)), L((-0.42, s * 0.11, 0.7)), 0.022, "galv", None, sides=7)
        K.tube([L((0.42, 0.0, 0.98)), L((0.4, s * 0.2, 1.04)), L((0.28, s * 0.34, 1.0))], 0.013, "galv", None, sides=5)
        K.cyl(L((0.31, s * 0.31, 1.01)), L((0.25, s * 0.38, 0.99)), 0.018, "plastic", dark, sides=6)
        K.cyl(L((0.38, s * 0.22, 1.05)), L((0.36, s * 0.26, 1.17)), 0.005, "galv", None, sides=3)
        K.cyl(L((0.365, s * 0.27, 1.18)), L((0.35, s * 0.27, 1.18)), 0.045, "galv", None, sides=10)
    K.cushion(L((0.1, 0, 0.8)), (0.46, 0.24, 0.2), "paint_metal", color, R=R @ rot_y(6), r=0.08)                       # tank
    K.cushion(L((-0.33, 0, 0.8)), (0.62, 0.24, 0.1), "plastic", dark, R=R, r=0.04)                                      # seat
    K.box(L((0.02, 0, 0.42)), (0.32, 0.22, 0.24), "galv", (0.35, 0.35, 0.35), R=R, chamfer=0.04)                         # engine
    for i in range(5):
        K.box(L((0.12, 0, 0.55 + i * 0.03)), (0.16, 0.18, 0.014), "galv", (0.3, 0.3, 0.3), R=R)                          # fins
    K.cyl(L((0.03, -0.11, 0.4)), L((0.03, -0.14, 0.4)), 0.08, "galv", None, sides=12)
    K.tube([L((0.18, -0.08, 0.52)), L((0.24, -0.12, 0.3)), L((-0.05, -0.14, 0.24))], 0.02, "galv", None, sides=6)
    K.cyl(L((-0.05, -0.14, 0.24)), L((-0.68, -0.15, 0.32)), 0.034, "galv", None, sides=8, r1=0.042)                       # exhaust
    K.cyl(L((0.5, 0, 0.86)), L((0.44, 0, 0.86)), 0.09, "galv", None, sides=12)
    K.cyl(L((0.507, 0, 0.86)), L((0.5, 0, 0.86)), 0.075, "glass", (0.6, 0.6, 0.55), sides=12)                            # lamp
    K.box(L((-0.68, 0, 0.8)), (0.03, 0.1, 0.06), "lacquer", (0.7, 0.12, 0.08), R=R)
    for s in (-1, 0, 1):
        K.box(L((-0.68, s * 0.07, 0.85)), (0.34, 0.012, 0.012), "galv", None, R=R)
    K.tube([L((0.0, 0.08, 0.3)), L((-0.05, 0.22, 0.02))], 0.012, "galv", None, sides=5)                                  # stand
    col_box(L((0, 0, 0.5)), (1.6, 0.4, 0.8), yaw, "sheet_metal")


def camp():
    longhouse()
    water_tower(-17.0, 12.5)
    generator(-16.0, 0.5)
    cook_shelter(9.0, 3.0)
    campfire(1.5, -6.0)
    spirit_house(-16.0, 6.0)
    motorbike(1.8, 1.2, 70, (0.62, 0.08, 0.06))
    motorbike(3.4, 1.6, 80, (0.12, 0.2, 0.45))
    # sandbags at the corner of the yard (the camp is guarded)
    for i in range(7):
        a = i / 6
        K.cushion((5.0 + a * 3.2, -12.0 + a * 1.2, 0.14), (0.62, 0.36, 0.26), "canvas", (0.48, 0.44, 0.34), yaw=20, r=0.09, puff=0.015, uv_scale=2.0)
        K.cushion((5.2 + a * 3.0, -11.95 + a * 1.2, 0.4), (0.62, 0.36, 0.26), "canvas", (0.46, 0.42, 0.33), yaw=18, r=0.09, puff=0.015, uv_scale=2.0)
    col_box((6.6, -11.4, 0.27), (3.6, 0.5, 0.54), 20, "sandbag")
    keep(4.0, -13.0, 9.5, -10.0)
    # a clothesline with laundry
    pts = [(-14.0, 14.5, 2.0), (-8.0, 15.5, 2.0)]
    post((-14.0, 14.5, C["gz"](-14, 14.5)), (-14.0, 14.5, 2.1), 0.05, mat="bamboo", tint=(0.5, 0.48, 0.34))
    post((-8.0, 15.5, C["gz"](-8, 15.5)), (-8.0, 15.5, 2.1), 0.05, mat="bamboo", tint=(0.5, 0.48, 0.34))
    K.tube(pts, 0.008, "plastic", (0.2, 0.2, 0.2), sides=3)
    for i, c in enumerate(((0.7, 0.68, 0.6), (0.2, 0.25, 0.35), (0.55, 0.12, 0.1), (0.3, 0.4, 0.25))):
        t = 0.15 + i * 0.22
        px, py = -14.0 + 6.0 * t, 14.5 + 1.0 * t
        K.quad((px - 0.3, py - 0.05, 1.3), (px + 0.3, py + 0.05, 1.3), (px + 0.3, py + 0.05, 1.98), (px - 0.3, py - 0.05, 1.98), "canvas", c, double=True)


# ====================================================================== log yard

def log_stack(cx, cy, axis_deg, length, rows, r, seed):
    rng = np.random.default_rng(seed)
    d = np.array([math.cos(math.radians(axis_deg)), math.sin(math.radians(axis_deg)), 0.0])
    side = np.array([-d[1], d[0], 0.0])
    g = C["gz"](cx, cy)
    half = length / 2
    ext = (rows[0] * r * 2 + 1.0) / 2
    pts = [np.array([cx, cy]) + d[:2] * s1 * (half + 0.8) + side[:2] * s2 * ext for s1 in (-1, 1) for s2 in (-1, 1)]
    xs = [p[0] for p in pts]
    ys = [p[1] for p in pts]
    keep(min(xs), min(ys), max(xs), max(ys))
    # sleepers under the bottom row
    for s in (-0.3, 0.3):
        c = np.array([cx, cy, g + 0.1]) + d * s * length
        K.box(c, (0.25, rows[0] * r * 2 + 0.4, 0.2) if abs(d[0]) > 0.5 else (rows[0] * r * 2 + 0.4, 0.25, 0.2), "boards", DARK)
    z = g + 0.2 + r
    for ri, n in enumerate(rows):
        for i in range(n):
            off = (i - (n - 1) / 2) * r * 2.02
            jitter = rng.uniform(-0.35, 0.35)
            c = np.array([cx, cy, z]) + side * off + d * jitter
            rr_ = r * rng.uniform(0.88, 1.06)
            log(c - d * half, c + d * half, rr_, end=int(rng.integers(0, 4)))
        z += r * 1.72
    # wedges against rolling
    for s in (-1, 1):
        c = np.array([cx, cy, g + 0.28]) + side * s * (rows[0] * r + 0.1)
        K.box(c, (0.3, 0.3, 0.3), "boards", DARK, yaw=axis_deg + 45)


def sawmill(x, y):
    keep(x - 5.5, y - 4.0, x + 5.5, y + 4.0)
    g = C["gz"](x, y)
    W, D = 10.0, 6.4
    for px in (-W / 2, -W / 6, W / 6, W / 2):
        for py, h in ((-D / 2, 3.4), (D / 2, 4.2)):
            post((x + px, y + py, g), (x + px, y + py, g + h), 0.1, tint=DARK)
    K.quad((x - W / 2 - 0.6, y - D / 2 - 0.8, g + 3.3), (x + W / 2 + 0.6, y - D / 2 - 0.8, g + 3.3),
           (x + W / 2 + 0.6, y + D / 2 + 0.6, g + 4.3), (x - W / 2 - 0.6, y + D / 2 + 0.6, g + 4.3), "tin", (0.5, 0.48, 0.46), double=True)
    slope = math.degrees(math.atan2(1.0, D + 1.4))
    col_box((x, y, g + 3.8), (W + 1.2, D + 1.4, 0.06), 0, "thin_metal", rx=slope)
    K.box((x, y, g + 0.06), (W, D, 0.12), "concrete", (0.42, 0.38, 0.33))
    # the bandsaw: frame, two wheels, the blade, a motor
    bx, by = x - 1.0, y + 0.8
    K.box((bx, by, g + 1.0), (0.5, 1.2, 2.0), "paint_metal", (0.2, 0.32, 0.22), chamfer=0.03)
    col_box((bx, by, g + 1.0), (0.5, 1.2, 2.0), 0, "sheet_metal")
    for wz in (0.55, 2.35):
        K.cyl((bx + 0.3, by, g + wz), (bx + 0.42, by, g + wz), 0.62, "paint_metal", (0.25, 0.4, 0.28), sides=16)
    K.box((bx + 0.45, by - 0.62, g + 1.45), (0.03, 0.02, 1.8), "galv", (0.7, 0.7, 0.7))
    K.box((bx - 0.6, by + 0.5, g + 0.4), (0.6, 0.5, 0.5), "paint_metal", (0.25, 0.3, 0.6), chamfer=0.03)
    # the carriage rails and a log on them
    for ry in (-0.45, 0.45):
        K.box((x + 0.5, y - 0.2 + ry, g + 0.2), (W - 1.0, 0.08, 0.08), "rust", (0.4, 0.36, 0.32))
    K.box((x + 2.0, y - 0.2, g + 0.32), (2.2, 1.2, 0.16), "paint_metal", (0.3, 0.3, 0.3))
    log((x - 0.6, y - 0.2, g + 0.78), (x + 4.4, y - 0.2, g + 0.78), 0.4, end=0)
    # stacks of sawn boards (teak, with the seal on the ends)
    for i, (sx, sy) in enumerate(((x - 3.5, y - 2.0), (x + 3.5, y + 2.2))):
        for j in range(6):
            with K.atlas("camp_atlas", "teak_board"):
                K.box((sx, sy, g + 0.2 + j * 0.13), (3.0, 1.1, 0.12), "camp_atlas", None, faces=["-y", "+y", "-x", "+x"])
            K.box((sx, sy, g + 0.2 + j * 0.13), (3.0, 1.1, 0.12), "boards", (0.55, 0.4, 0.28), faces=["+z"])
            if j % 2 == 1:
                for t in (-1.2, 0, 1.2):
                    K.box((sx + t, sy, g + 0.2 + j * 0.13 + 0.07), (0.06, 1.1, 0.03), "boards", DARK)
        col_box((sx, sy, g + 0.55), (3.0, 1.1, 0.9), 0, "wood")
    # the sawdust heap
    K.lathe(np.array([x + 3.8, y - 2.2, g - 0.05]), [(1.9, 0), (1.4, 0.35), (0.8, 0.7), (0.2, 0.85)], "sawdust", (0.55, 0.5, 0.45), sides=14)
    # chainsaws on a bench, fuel
    table((x - 3.6, y + 2.3, g), 0, 1.8, 0.6, 0.8)
    for i in range(2):
        K.box((x - 4.0 + i * 0.7, y + 2.3, g + 0.9), (0.45, 0.22, 0.22), "plastic", (0.85, 0.4, 0.06), chamfer=0.03)
        K.box((x - 3.6 + i * 0.7, y + 2.3, g + 0.85), (0.6, 0.04, 0.06), "galv", (0.5, 0.5, 0.5))
    drum((x - 4.6, y - 0.8, g + 0.12), (0.55, 0.12, 0.1))
    drum((x - 4.4, y + 0.0, g + 0.12), (0.55, 0.12, 0.1))
    C["light"]((x, y, g + 3.0), (0.85, 0.95, 1.0), 2.0, dyn=False, rng=8.0)


def truck(x, y, yaw):
    """A rusting logging truck with a load of teak on its bunks."""
    R, L = frame((x, y, C["gz"](x, y)), yaw)
    keep(x - 5.5, y - 5.5, x + 5.5, y + 5.5)
    cab = (0.28, 0.38, 0.42)
    # chassis and wheels
    K.box(L((0.0, 0, 0.75)), (8.4, 1.0, 0.25), "rust", (0.32, 0.3, 0.28), R=R)
    for wx in (3.2, -1.2, -2.5):
        for wy in (-1.0, 1.0):
            wheel(K, L((wx, wy, 0.52)), R @ np.array([0, float(np.sign(wy)), 0]), 0.52, 0.34, sides=18)
    # cab: hood forward (+x), cab behind it
    K.box(L((3.45, 0, 1.25)), (1.5, 2.1, 0.9), "paint_metal", cab, R=R, chamfer=0.08)
    K.box(L((2.0, 0, 1.75)), (1.6, 2.3, 1.9), "paint_metal", cab, R=R, chamfer=0.06)
    K.quad(L((2.81, -1.05, 1.95)), L((2.81, 1.05, 1.95)), L((2.81, 1.05, 2.55)), L((2.81, -1.05, 2.55)), "glass", (0.16, 0.2, 0.2))
    for side in (-1, 1):
        K.quad(L((1.5, side * 1.16, 1.95)), L((2.6, side * 1.16, 1.95)), L((2.6, side * 1.16, 2.5)), L((1.5, side * 1.16, 2.5)), "glass", (0.16, 0.2, 0.2), double=True)
    K.box(L((4.22, 0, 0.8)), (0.1, 2.2, 0.22), "galv", (0.35, 0.34, 0.33), R=R, chamfer=0.03)
    K.box(L((4.205, 0, 1.32)), (0.02, 1.1, 0.58), "plastic", (0.1, 0.1, 0.1), R=R)
    for i in range(7):
        K.box(L((4.225, 0, 1.08 + i * 0.08)), (0.02, 1.06, 0.03), "galv", (0.4, 0.4, 0.4), R=R)
    for side in (-1, 1):
        K.cyl(L((4.2, side * 0.82, 1.3)), L((4.26, side * 0.82, 1.3)), 0.14, "galv", None, sides=14)
        K.cyl(L((4.26, side * 0.82, 1.3)), L((4.266, side * 0.82, 1.3)), 0.12, "glass", (0.7, 0.7, 0.62), sides=14)
        arch = [L((3.2 + math.cos(a) * 0.68, side * 1.0, 0.55 + math.sin(a) * 0.62)) for a in np.linspace(0.05, math.pi - 0.05, 9)]
        K.tube(arch, 0.12, "paint_metal", cab, sides=6)
        K.box(L((2.0, side * 1.17, 1.72)), (0.16, 0.03, 0.03), "galv", None, R=R)
        for x0_, z0_, z1_ in ((1.3, 0.95, 2.6), (2.72, 0.95, 2.6)):
            K.box(L((x0_, side * 1.153, (z0_ + z1_) / 2)), (0.014, 0.008, z1_ - z0_), "plastic", (0.12, 0.14, 0.15), R=R)
        K.tube([L((2.75, side * 1.15, 2.35)), L((2.85, side * 1.4, 2.4))], 0.014, "galv", None, sides=5)
        K.box(L((2.86, side * 1.45, 2.3)), (0.05, 0.2, 0.34), "plastic", (0.12, 0.12, 0.12), R=R, chamfer=0.015)
        K.box(L((2.1, side * 1.1, 0.62)), (0.7, 0.24, 0.05), "galv", (0.3, 0.3, 0.3), R=R)
        K.cyl(L((0.95, side * 0.75, 0.62)), L((0.05, side * 0.75, 0.62)), 0.24, "galv", (0.35, 0.34, 0.33), sides=12)
    K.cyl(L((1.05, -0.95, 0.9)), L((1.05, -0.95, 3.1)), 0.06, "rust", (0.42, 0.38, 0.34), sides=8)
    col_box(L((2.6, 0, 1.4)), (3.2, 2.3, 1.9), yaw, "sheet_metal")
    # the bed: bunks and logs
    K.box(L((-1.6, 0, 1.0)), (5.0, 2.3, 0.18), "boards", DARK, R=R)
    col_box(L((-1.6, 0, 1.0)), (5.0, 2.3, 0.3), yaw, "wood")
    for bx in (0.6, -1.6, -3.8):
        for side in (-1, 1):
            K.box(L((bx, side * 1.1, 1.75)), (0.14, 0.14, 1.5), "rust", (0.32, 0.28, 0.26), R=R)
    d = R @ np.array([1.0, 0, 0])
    for i, (oy, oz, r) in enumerate(((-0.62, 1.52, 0.42), (0.0, 1.5, 0.44), (0.62, 1.52, 0.41), (-0.31, 2.22, 0.4), (0.31, 2.22, 0.41))):
        c = L((-1.6, oy, oz))
        log(c - d * 3.4, c + d * 3.2, r, end=i % 4)


def log_yard():
    log_stack(22.0, 10.0, 0, 8.0, [4, 3, 2], 0.42, 3)
    log_stack(30.0, -3.0, 90, 7.0, [3, 2, 1], 0.45, 4)
    log_stack(36.5, 12.5, 5, 7.5, [3, 2], 0.4, 5)
    log_stack(14.5, 13.0, -20, 6.5, [2, 1], 0.38, 6)
    sawmill(20.0, -5.5)
    truck(40.5, 3.5, 172)
    # loose logs and a skid trail of churned mud toward the jungle
    for (a, b, r) in (((26, 17, 0), (33, 18.5, 0), 0.36), ((9.0, 15.5, 0), (13.5, 19.0, 0), 0.33), ((38, -8, 0), (43, -5.5, 0), 0.4)):
        g0 = C["gz"](a[0], a[1])
        g1 = C["gz"](b[0], b[1])
        log((a[0], a[1], g0 + r * 0.8), (b[0], b[1], g1 + r * 0.8), r, end=1)
        keep(min(a[0], b[0]) - 0.6, min(a[1], b[1]) - 0.6, max(a[0], b[0]) + 0.6, max(a[1], b[1]) + 0.6)
    drum((33.5, 6.0, C["gz"](33.5, 6)), (0.15, 0.25, 0.55))
    drum((34.2, 6.4, C["gz"](34.2, 6.4)), (0.15, 0.25, 0.55))
    drum((33.8, 5.2, C["gz"](33.8, 5.2)), (0.55, 0.12, 0.1), lying=True, yaw=60)
    K.sign((44.5, 9.0, 1.5), 1.2, 0.6, 90, "camp_atlas", "sign_danger", depth=0.03)
    post((44.5, 9.0, C["gz"](44.5, 9)), (44.5, 9.0, 1.2), 0.05, tint=DARK)


# ====================================================================== the mine

def excavator(x, y, yaw):
    R, L = frame((x, y, C["gz"](x, y)), yaw)
    keep(x - 4.5, y - 4.5, x + 4.5, y + 4.5)
    yel = (0.72, 0.52, 0.08)
    for side in (-1, 1):
        run = [(math.cos(a) * 0.42 + 1.36, math.sin(a) * 0.42 + 0.44) for a in np.linspace(-math.pi / 2, math.pi / 2, 7)]
        run += [(-math.cos(a) * 0.42 - 1.36, -math.sin(a) * 0.42 + 0.44) for a in np.linspace(-math.pi / 2, math.pi / 2, 7)]
        K.extrude([(-px_, pz_ - 0.44) for px_, pz_ in run], L((0, side * 0.85, 0.44)), L((0, side * 1.45, 0.44)), "rust", (0.24, 0.22, 0.2), up=(0, 0, 1))
        K.extrude([(-px_ * 0.93, (pz_ - 0.44) * 0.7) for px_, pz_ in run], L((0, side * 1.44, 0.44)), L((0, side * 1.47, 0.44)), "paint_metal", (0.3, 0.25, 0.12), up=(0, 0, 1))
        for i in range(-7, 8):      # grousers, top and bottom
            for zz in (0.87, 0.01):
                K.box(L((i * 0.19, side * 1.15, zz)), (0.045, 0.62, 0.04), "rust", (0.3, 0.27, 0.24), R=R)
        for i in range(5):
            K.cyl(L((-1.0 + i * 0.5, side * 1.46, 0.2)), L((-1.0 + i * 0.5, side * 1.5, 0.2)), 0.13, "rust", (0.32, 0.28, 0.25), sides=12)
        for i in (-1.36, 1.36):
            K.cyl(L((i, side * 1.46, 0.44)), L((i, side * 1.51, 0.44)), 0.26, "rust", (0.34, 0.3, 0.27), sides=14)
    col_box(L((0, 0, 0.45)), (3.6, 2.9, 0.9), yaw, "sheet_metal")
    K.box(L((-0.3, 0, 1.35)), (3.0, 2.4, 0.9), "paint_metal", yel, R=R, chamfer=0.08)
    K.box(L((0.5, 0.65, 2.25)), (1.2, 1.0, 1.3), "paint_metal", yel, R=R, chamfer=0.05)
    K.quad(L((1.11, 0.2, 1.95)), L((1.11, 1.1, 1.95)), L((1.11, 1.1, 2.75)), L((1.11, 0.2, 2.75)), "glass", (0.15, 0.18, 0.18))
    col_box(L((-0.3, 0, 1.6)), (3.0, 2.4, 1.6), yaw, "sheet_metal")
    dark = (0.14, 0.14, 0.14)
    for side in (0.144, 1.156):
        K.quad(*[L((px_, side, pz_)) for px_, pz_ in (((0.0, 2.0), (1.0, 2.0), (1.0, 2.75), (0.0, 2.75))[::-1 if side > 1 else 1])], "glass", (0.15, 0.18, 0.18))
        K.box(L((0.5, side, 1.98)), (1.06, 0.02, 0.03), "plastic", dark, R=R)
    for px_, py_ in ((1.11, 0.17), (1.11, 1.13), (-0.09, 0.17), (-0.09, 1.13)):
        K.box(L((px_, py_, 2.3)), (0.05, 0.05, 1.2), "paint_metal", dark, R=R)
    K.cushion(L((-1.55, 0, 1.38)), (0.6, 2.36, 0.86), "paint_metal", (0.62, 0.45, 0.07), R=R, r=0.16)                         # counterweight
    for i in range(7):
        K.box(L((-0.75 + i * 0.1, -1.206, 1.4)), (0.05, 0.014, 0.42), "plastic", dark, R=R)                                 # louvres
    K.cyl(L((-0.9, -0.6, 1.8)), L((-0.9, -0.6, 2.25)), 0.06, "rust", (0.4, 0.36, 0.32), sides=8)
    # boom up and out, the stick down into the pit, the bucket
    b0 = L((1.2, -0.4, 1.6))
    b1 = L((4.4, -0.4, 3.9))
    b2 = L((6.4, -0.4, -1.8))
    K.extrude([(-0.22, -0.3), (0.22, -0.3), (0.22, 0.3), (-0.22, 0.3)], b0, b1, "paint_metal", yel)
    K.extrude([(-0.16, -0.22), (0.16, -0.22), (0.16, 0.22), (-0.16, 0.22)], b1, b2, "paint_metal", yel)
    K.box(b2 + R @ np.array([0.2, 0, -0.2]), (0.9, 1.0, 0.7), "rust", (0.3, 0.27, 0.24), R=R @ rot_y(30), chamfer=0.05)
    fwd = R @ np.array([1.0, 0, 0])
    lat = R @ np.array([0, 1.0, 0])
    for side in (-1, 1):   # rams: barrel, then the bright rod
        p, q = L((1.25, -0.4 + side * 0.3, 1.35)), b0 + (b1 - b0) * 0.5 + lat * side * 0.27
        K.cyl(p, p + (q - p) * 0.6, 0.07, "paint_metal", yel, sides=10)
        K.cyl(p + (q - p) * 0.6, q, 0.04, "galv", (0.62, 0.62, 0.62), sides=8)
        K.cyl(b1 - lat * side * 0.24, b1 - lat * side * 0.3, 0.16, "rust", (0.34, 0.3, 0.27), sides=12)
    p, q = b0 + (b1 - b0) * 0.62 + np.array([0, 0, 0.38]), b1 + (b2 - b1) * -0.06 + np.array([0, 0, 0.2])
    K.cyl(p, p + (q - p) * 0.62, 0.07, "paint_metal", yel, sides=10)
    K.cyl(p + (q - p) * 0.62, q, 0.04, "galv", (0.62, 0.62, 0.62), sides=8)
    K.tube([b0 + (b1 - b0) * 0.1 + lat * 0.26, b0 + (b1 - b0) * 0.6 + lat * 0.28, b1 + lat * 0.24, b1 + (b2 - b1) * 0.4 + lat * 0.2], 0.025, "plastic", dark, sides=5)
    for i in range(5):
        K.box(b2 + fwd * 0.62 + lat * (-0.4 + i * 0.2) + np.array([0, 0, -0.52]), (0.22, 0.07, 0.05), "galv", (0.35, 0.33, 0.3), R=R @ rot_y(48))
    C["cyl_col"](b0, b1, 0.3, "sheet_metal")
    C["cyl_col"](b1, b2, 0.22, "sheet_metal")


def mine():
    px, py = C["PIT_C"]
    excavator(-37.5, -12.0, -60)
    # the sluice: a wooden trough on trestles down the pit wall into the pond
    a = np.array([-21.5, -28.0, C["gz"](-21.5, -28.0) + 0.9])
    b = np.array([-29.0, -27.5, C["PIT_FLOOR"] + 0.5])
    d = b - a
    L = float(np.linalg.norm(d))
    yaw = math.degrees(math.atan2(d[1], d[0]))
    pitch = math.degrees(math.atan2(-d[2], math.hypot(d[0], d[1])))
    R = rot_z(yaw) @ rot_y(pitch)
    c = (a + b) / 2
    K.box(c, (L, 0.6, 0.06), "boards", WOOD, R=R)
    for s in (-1, 1):
        K.box(c + R @ np.array([0, s * 0.3, 0.15]), (L, 0.05, 0.3), "boards", WOOD, R=R)
    for t in np.linspace(0.05, 0.95, 5):
        p = a + d * t
        gzz = C["gz"](p[0], p[1])
        for s in (-1, 1):
            q = p + np.array([0, s * 0.35, 0])
            K.cyl((q[0], q[1], gzz), (q[0], q[1], p[2] - 0.05), 0.05, "boards", DARK, sides=6)
    keep(min(a[0], b[0]) - 1, min(a[1], b[1]) - 1, max(a[0], b[0]) + 1, max(a[1], b[1]) + 1)
    # the pump at the rim, hoses into the pond and to the sluice head
    pxp, pyp = -24.0, -12.5
    g = C["gz"](pxp, pyp)
    red, iron = (0.55, 0.12, 0.08), (0.3, 0.3, 0.3)
    K.box((pxp - 0.12, pyp, g + 0.42), (0.56, 0.46, 0.5), "paint_metal", iron, chamfer=0.05)                                   # the diesel
    for i in range(6):
        K.box((pxp - 0.12, pyp, g + 0.66 + i * 0.022), (0.4, 0.4, 0.01), "galv", (0.3, 0.3, 0.3))
    K.cushion((pxp - 0.12, pyp, g + 0.83), (0.62, 0.5, 0.12), "paint_metal", red, r=0.045)                                       # tank
    K.cyl((pxp - 0.26, pyp, g + 0.88), (pxp - 0.26, pyp, g + 0.92), 0.05, "galv", None, sides=10)
    K.turned(np.array((pxp - 0.12, pyp - 0.235, g + 0.42)), [(0.25, 0.0), (0.25, 0.05), (0.21, 0.055), (0.2, 0.03), (0.06, 0.03), (0.055, 0.075), (0.0, 0.075)], "paint_metal", red, sides=18, R=rot_x(90))
    K.turned(np.array((pxp + 0.24, pyp, g + 0.4)), [(0.12, 0.0), (0.21, 0.03), (0.22, 0.1), (0.21, 0.17), (0.12, 0.2), (0.075, 0.2), (0.075, 0.33), (0.1, 0.33), (0.1, 0.36), (0.06, 0.36)], "paint_metal", red,
             sides=16, R=rot_y(90))                                                                                          # the pump's volute
    K.cyl((pxp + 0.36, pyp, g + 0.55), (pxp + 0.36, pyp, g + 0.8), 0.06, "paint_metal", red, sides=10)
    K.tube([(pxp - 0.36, pyp + 0.12, g + 0.6), (pxp - 0.5, pyp + 0.12, g + 0.62), (pxp - 0.52, pyp + 0.12, g + 1.15)], 0.03, "rust", (0.4, 0.36, 0.32), sides=7)
    for s in (-1, 1):
        K.box((pxp, pyp + s * 0.26, g + 0.14), (1.2, 0.07, 0.08), "rust", (0.4, 0.36, 0.32))
        K.tube([(pxp - 0.55, pyp + s * 0.3, g + 0.14), (pxp - 0.55, pyp + s * 0.3, g + 0.9), (pxp + 0.55, pyp + s * 0.3, g + 0.9), (pxp + 0.55, pyp + s * 0.3, g + 0.14)], 0.018, "paint_metal", (0.2, 0.2, 0.2), sides=6)
    K.box((pxp, pyp, g + 0.05), (1.5, 0.9, 0.1), "boards", DARK)
    col_box((pxp, pyp, g + 0.45), (1.2, 0.7, 0.8), 0, "sheet_metal")
    K.tube([(pxp - 0.6, pyp, g + 0.3), (pxp - 2.0, pyp - 2.0, g - 0.1), (-28.0, -19.5, C["PIT_FLOOR"] + 0.3), (-31.5, -23.0, C["PIT_FLOOR"] - 0.2)], 0.07, "plastic", (0.08, 0.08, 0.08), sides=6)
    K.tube([(pxp + 0.5, pyp - 0.2, g + 0.4), (pxp + 1.5, pyp - 4.0, g + 0.2), (-21.0, -26.0, C["gz"](-21, -26) + 0.2), (a[0], a[1], a[2] + 0.2)], 0.06, "plastic", (0.12, 0.28, 0.6), sides=6)
    keep(pxp - 1.2, pyp - 1.0, pxp + 1.2, pyp + 1.0)
    # a tarp shelter with ore sacks, pans and shovels on the floor of the pit
    sx, sy = -27.0, -18.5
    g = C["gz"](sx, sy)
    for ox, oy in ((-1.5, -1.2), (1.5, -1.2), (-1.5, 1.2), (1.5, 1.2)):
        post((sx + ox, sy + oy, C["gz"](sx + ox, sy + oy)), (sx + ox, sy + oy, g + 2.2), 0.05, mat="bamboo", tint=(0.5, 0.47, 0.33))
    K.quad((sx - 1.8, sy - 1.5, g + 2.0), (sx + 1.8, sy - 1.5, g + 2.0), (sx + 1.8, sy + 1.5, g + 2.3), (sx - 1.8, sy + 1.5, g + 2.3), "canvas", (0.62, 0.2, 0.12), double=True)
    for i in range(6):
        sack((sx - 1.0 + (i % 3) * 0.6, sy + 0.6, g + (i // 3) * 0.3), 10 * i, tint=(0.42, 0.36, 0.3), rice=False)
    col_box((sx - 0.4, sy + 0.6, g + 0.3), (2.0, 0.6, 0.6), 0, "sandbag")
    keep(sx - 2, sy - 1.8, sx + 2, sy + 1.8)
    for i in range(4):
        K.lathe(np.array([sx + 0.5 + i * 0.5, sy - 0.8, g + 0.02]), [(0.05, 0), (0.25, 0.08), (0.3, 0.1)], "galv", (0.4, 0.38, 0.35), sides=10, cap_top=False)
    for i in range(3):
        a0 = np.array([sx - 1.6 + i * 0.3, sy - 1.4, g])
        K.cyl(a0, a0 + np.array([0.2, 0.1, 1.1]), 0.02, "boards", WOOD, sides=4)
        K.box(a0 + np.array([0, 0, 0.12]), (0.22, 0.04, 0.28), "rust", (0.35, 0.32, 0.3))
    # rocks round the rim
    for i in range(10):
        a_ = i / 10 * 2 * math.pi
        r_ = 1.08 + 0.05 * math.sin(i * 2.3)
        x = px + math.cos(a_) * 12.5 * r_ * 0.98
        y = py + math.sin(a_) * 9.5 * r_ * 0.98
        rock((x, y, C["gz"](x, y) - 0.2), 0.7 + 0.5 * ((i * 7) % 3) / 2, (0.5, 0.45, 0.42), yaw=i * 37, seed=70 + i)


# ====================================================================== paddies

def field_hut(x, y):
    keep(x - 2.5, y - 2.5, x + 2.5, y + 2.5)
    g = C["gz"](x, y)
    zf = g + 1.1
    for sx in (-1, 1):
        for sy in (-1, 1):
            post((x + sx * 1.3, y + sy * 1.3, g - 0.4), (x + sx * 1.3, y + sy * 1.3, zf + 2.0), 0.08, tint=DARK)
    K.box((x, y, zf - 0.05), (2.8, 2.8, 0.1), "bamboo", (0.55, 0.5, 0.4))
    col_box((x, y, zf - 0.05), (2.8, 2.8, 0.12), 0, "wood")
    # a ladder-ramp up from the dike
    rl = 2.4
    ang = math.degrees(math.atan2(zf - g, rl))
    c = (x, y + 1.4 + rl / 2, g + (zf - g) / 2)
    K.box(c, (1.0, math.hypot(rl, zf - g), 0.06), "boards", WOOD, R=rot_z(180) @ rot_x(ang))
    col_box(c, (1.0, math.hypot(rl, zf - g), 0.1), 180, "wood", rx=ang)
    # low rail, thatch roof (hipped)
    for a, b in (((-1.4, -1.4), (1.4, -1.4)), ((-1.4, -1.4), (-1.4, 1.4)), ((1.4, -1.4), (1.4, 1.4))):
        K.box((x + (a[0] + b[0]) / 2, y + (a[1] + b[1]) / 2, zf + 0.5), (abs(b[0] - a[0]) + 0.05, abs(b[1] - a[1]) + 0.05, 0.05), "bamboo", (0.5, 0.46, 0.34))
    apex = (x, y, zf + 3.1)
    e = 2.1
    eave = [(x - e, y - e, zf + 1.85), (x + e, y - e, zf + 1.85), (x + e, y + e, zf + 1.85), (x - e, y + e, zf + 1.85)]
    for i in range(4):
        p0, p1 = eave[i], eave[(i + 1) % 4]
        # A triangular hip. Duplicating the apex in a quad gave the
        # underside a zero-length UV basis (NaNs in the exported thatch).
        for face, value in (([0, 1, 2], .5), ([2, 1, 0], .3)):
            K.mesh([p0, p1, apex], [face], np.eye(3), np.zeros(3), "thatch", (value,) * 3)
    with K.atlas("camp_atlas", "cloth"):
        K.quad((x - 1.2, y - 1.42, zf + 1.55), (x + 1.2, y - 1.42, zf + 1.55), (x + 1.2, y - 1.42, zf + 1.85), (x - 1.2, y - 1.42, zf + 1.85),
               "camp_atlas", None, uv=K.rect("camp_atlas", "cloth"), double=True)
    # conical hats, a basket, a sickle left on the floor
    for i, (hx, hy) in enumerate(((x - 0.6, y + 0.4), (x + 0.5, y - 0.3))):
        K.lathe(np.array([hx, hy, zf]), [(0.24, 0), (0.12, 0.08), (0.0, 0.16)], "thatch", (0.75, 0.68, 0.52), sides=10, cap_bottom=False)


def conical_hat(x, y, z, tilt=0):
    K.lathe(np.array([x, y, z]), [(0.24, 0), (0.12, 0.08), (0.0, 0.16)], "thatch", (0.75, 0.68, 0.52), sides=10, R=rot_x(tilt), cap_bottom=False)


def paddies():
    tc = C["terrace_coord"]
    T = C["TERRACES"]

    def ydike(x, i):
        return T[i][1] + 1.0 - 2.4 * math.sin(x / 11.0) - 1.3 * math.sin(x / 5.3 + 1.0)

    # the field hut on the dike between terraces 1 and 2
    hx = 26.0
    field_hut(hx, ydike(hx, 0) - 0.2)
    # hats floating, a bicycle on the dike, a bamboo fence on the drop
    conical_hat(8.0, ydike(8.0, 0) - 3.0, C["water_level"](1) + 0.01, tilt=8)
    conical_hat(-4.0, ydike(-4.0, 1) - 2.2, C["water_level"](2) + 0.01, tilt=-6)
    for x in np.arange(C["PADDY_X"][0] + 1, C["PADDY_X"][1] - 1, 2.2):
        yb = T[-1][1] + 0.4 - 2.4 * math.sin(x / 11.0) - 1.3 * math.sin(x / 5.3 + 1.0)
        g = C["gz"](x, yb)
        K.cyl((x, yb, g - 0.3), (x + 0.03, yb, g + 1.0), 0.04, "bamboo", (0.5, 0.46, 0.32), sides=5)
        x2 = x + 2.2
        yb2 = T[-1][1] + 0.4 - 2.4 * math.sin(x2 / 11.0) - 1.3 * math.sin(x2 / 5.3 + 1.0)
        for hz in (0.45, 0.85):
            K.cyl((x, yb, g + hz), (x2, yb2, C["gz"](x2, yb2) + hz), 0.025, "bamboo", (0.48, 0.44, 0.3), sides=4, caps=False)
    # irrigation: a bamboo pipe spilling from one terrace to the next
    for x in (5.0, 21.0, 36.0):
        for i in range(len(T) - 1):
            y0 = ydike(x, i)
            K.cyl((x, y0 + 0.6, C["water_level"](i) + 0.02), (x, y0 - 1.2, C["water_level"](i) - 0.1), 0.06, "bamboo", (0.5, 0.48, 0.3), sides=6)


# ====================================================================== entry point

def build(ctx):
    setup(ctx)
    camp()
    log_yard()
    mine()
    paddies()
    # boulders in the jungle (cover) and along the north slope
    rng = np.random.default_rng(88)
    spots = [(-30, 20), (-22, 33), (-36, 4), (-8, 27), (4, 36), (16, 24), (28, 30), (-40, -8), (-26, 10), (40, 22), (-12, 40), (36, 38)]
    for i, (x, y) in enumerate(spots):
        s = rng.uniform(1.0, 2.2)
        rock((x, y, C["gz"](x, y) - 0.25), s, (0.48, 0.47, 0.44), yaw=rng.uniform(0, 360), seed=200 + i)
        keep(x - s * 0.7, y - s * 0.7, x + s * 0.7, y + s * 0.7)
        if rng.random() < 0.6:
            s2 = s * 0.55
            rock((x + s * 0.8, y + rng.uniform(-1, 1), C["gz"](x + s * 0.8, y) - 0.15), s2, (0.5, 0.48, 0.45), yaw=rng.uniform(0, 360), seed=300 + i)
