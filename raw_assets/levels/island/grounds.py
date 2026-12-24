"""Deep Water outside the House: the Pavilion on its headland, pool terrace, pier and boathouse,
cabanas, service yard, the trap door, helipad, cove, garden, rocks and footpaths."""
import math

import numpy as np

import props as pr
from house import GLAZE, RIDGE, Z as HZ, casing, ceiling, column, door, floor, run, steps, window
from ikit import rot_z
from plan import (BOAT_Z, CABANAS, CAB_Z, DRIVE_Z, H, HATCH_Z, HELI, HELI_Z, PATHS, PAV, PAV_Z, PIT, POOL, POOL_Z, SUNDIAL, YARD_Z, gz, shore)
from props import AQUA, At, BLACK, CREAM, DARK, GOLD, LINEN, NAVY, RED, STEEL, TEAK, WHITE

S = "stucco"


def ribbon(k, pts, w, mat, tint=WHITE, lift=0.045):
    """Paving laid along a graded way, following the ground."""
    pts = [np.asarray(p, float) for p in pts]
    P, acc = [], [0.0]
    for a, b in zip(pts[:-1], pts[1:]):
        n = max(1, int(np.linalg.norm((b - a)[:2]) / 1.0))
        for i in range(n):
            P.append(a + (b - a) * i / n)
    P.append(pts[-1])
    P = np.array(P)
    for _ in range(3):  # ease the corners
        P[1:-1] = P[1:-1] * 0.5 + (P[:-2] + P[2:]) * 0.25
    d = np.gradient(P[:, :2], axis=0)
    d /= np.linalg.norm(d, axis=1, keepdims=True)
    s = np.stack([-d[:, 1], d[:, 0]], 1)
    for i in range(1, len(P)):
        acc.append(acc[-1] + np.linalg.norm(P[i, :2] - P[i - 1, :2]))
    off = np.array([-0.5, -0.17, 0.17, 0.5]) * w
    V, faces, uvs = [], [], []
    for i in range(len(P)):
        for o in off:
            x, y = P[i, 0] + s[i, 0] * o, P[i, 1] + s[i, 1] * o
            V.append((x, y, max(gz(x, y), gz(x + 0.35, y), gz(x - 0.35, y), gz(x, y + 0.35), gz(x, y - 0.35)) + lift))
    t = k.tile(mat)
    for i in range(len(P) - 1):
        for j in range(3):
            f = [i * 4 + j, (i + 1) * 4 + j, (i + 1) * 4 + j + 1, i * 4 + j + 1]
            faces.append(f)
            uvs.append(np.array([(off[q % 4] / t, acc[q // 4] / t) for q in f]))
    keep = (k.kind, k.lm)
    k.kind, k.lm = "main", 0.55
    k.raw(V, faces, uvs, mat, tint=tint, smooth=True)
    V = np.array(V)
    for j in (0, 3):  # kerbs
        e = V[j::4]
        for a, b in zip(e[:-1], e[1:]):
            q = (a - [0, 0, 0.16], b - [0, 0, 0.16], b, a)
            k.quad(*(q if j == 0 else (q[1], q[0], q[3], q[2])), mat, tuple(0.8 * v for v in tint))
    k.kind, k.lm = keep


def disc(k, x, y, z, r0, r1, mat, tint=WHITE, n=40, thick=0.0):
    a = np.linspace(0, 2 * math.pi, n + 1)
    V = [(x + math.cos(q) * r, y + math.sin(q) * r, z) for q in a for r in ((r0, r1) if r0 > 0 else (0.0, r1))]
    t = k.tile(mat)
    faces = [[i * 2, i * 2 + 1, i * 2 + 3, i * 2 + 2] if r0 > 0 else [i * 2, i * 2 + 1, i * 2 + 3] for i in range(n)]
    k.raw(V, faces, [np.array([(V[q][0] / t, V[q][1] / t) for q in f]) for f in faces], mat, tint=tint, smooth=False)
    if thick:
        for i in range(n):
            p, q = V[i * 2 + 1], V[i * 2 + 3]
            k.quad((p[0], p[1], z - thick), (q[0], q[1], z - thick), q, p, mat, tint)


# ====================================================================== the Pavilion

def pavilion(c):
    k, light = c.k, c.light
    X, Y = PAV
    z = PAV_Z
    # the terrace: the labyrinth, 5 x 5 panels, a border, a parapet with gaps
    r = 11.0
    for i in range(5):
        for j in range(5):
            x0, y0 = X - 10 + 4 * i, Y - 10 + 4 * j
            f = [(x0, y0, z), (x0 + 4, y0, z), (x0 + 4, y0 + 4, z), (x0, y0 + 4, z)]
            if i == 2 and j == 2:
                continue
            k.raw(f, [[0, 1, 2, 3]], [np.array([(0, 0), (1, 0), (1, 1), (0, 1.0)])], "labyrinth", tint=WHITE, smooth=False)
    for a in ((X - r, Y - r, X + r, Y - 10), (X - r, Y + 10, X + r, Y + r), (X - r, Y - 10, X - 10, Y + 10), (X + 10, Y - 10, X + r, Y + 10)):
        floor(k, *a, "travertine", WHITE, z)
    k.col((X, Y, z - 0.5), (2 * r, 2 * r, 1.0), "concrete")
    k.slab(X - r, Y - r, X + r, Y + r, z - 1.4, z, "stonewall", WHITE, faces=["-x", "+x", "-y", "+y"])
    def para(x0, y0, x1, y1):  # noqa: E306
        k.slab(x0, y0, x1, y1, z, z + 0.82, S, WHITE, surface="concrete")
        k.slab(x0 - 0.05, y0 - 0.05, x1 + 0.05, y1 + 0.05, z + 0.82, z + 0.9, "travertine", WHITE)
    e = r - 0.3
    para(X - e, Y - r, X + 1.2, Y - e)
    para(X + 4.6, Y - r, X + e, Y - e)       # the gap: down to the cliff path
    para(X - r, Y - e, X - e, Y - 3.0)
    para(X - r, Y + 3.0, X - e, Y + e)
    para(X + e, Y - e, X + r, Y + 1.0)
    para(X + e, Y + 5.2, X + r, Y + e)       # the garden comes in here
    para(X - e, Y + e, X - 4.2, Y + r)
    para(X - 0.6, Y + e, X + e, Y + r)       # and the west path here
    with At(k, (X - r + 0.15, Y, z), 90) as a:
        for h in (0.45, 0.85):
            a.t([(-3, 0, h), (3, 0, h)], 0.03, "brass", GOLD, sides=6)
    k.col((X - r + 0.15, Y, z + 0.45), (0.1, 6.0, 0.9), "steel_post", clip=True)
    for sx in (-1, 1):
        for sy in (-1, 1):
            px, py = X + sx * 8.6, Y + sy * 8.6
            k.bevel((px, py, z + 0.5), (1.1, 1.1, 1.0), S, WHITE, b=0.04, surface="concrete")
            k.bevel((px, py, z + 1.04), (1.26, 1.26, 0.1), "travertine", WHITE, b=0.02)
            pr.crane(k, (px, py, z + 1.09), {(-1, -1): 45, (1, -1): 135, (1, 1): 225, (-1, 1): -45}[(sx, sy)] + 180, 1.05)
    # the box: six blue and six white courses, 10 m square
    w, h = 5.0, 7.2
    F = z + 0.0
    st, inn = ("stripe", WHITE), (S, (0.40, 0.10, 0.09))
    kw = dict(bld="pavilion", z=F, top=F + h)
    tall = lambda v: ("win", v, 0.75, 1.15, 3.7)  # noqa: E731
    T = 0.34
    run(c, (X - w + T / 2, Y - w), (X - w + T / 2, Y + w), [tall(Y - 2.6), tall(Y + 2.6)], st, inn, "concrete", T, **kw)
    run(c, (X - w, Y + w - T / 2), (X + w, Y + w - T / 2), [tall(X - 3.1), ("door", X, 1.6, 2.6, "bolted", dict(into=(X, Y + 3, F))), tall(X + 3.1)], st, inn, "concrete", T, **kw)
    run(c, (X + w - T / 2, Y + w), (X + w - T / 2, Y - w), [tall(Y + 3.2), ("door", Y, 2.4, 3.0, "grand", dict(double=True, into=(X + 3, Y, F))), tall(Y - 3.2)], st, inn, "concrete", T, **kw)
    run(c, (X + w, Y - w + T / 2), (X - w, Y - w + T / 2), [], st, inn, "concrete", T, **kw)
    with At(k, (X, Y - w, F), 0, detail=False) as a:  # the door that isn't, facing the sea
        a.pic((0, -0.01, 1.9), 1.9, 3.8, "false_door", frame=0)
    floor(k, X - w + T, Y - w + T, X + w - T, Y + w - T, "marble_dark", WHITE, F + 0.015)
    pr.rug(k, X, Y, F + 0.02, 3.6, 7.0, 0, "rug")
    k.lm = 0.6
    top = F + h
    k.quad((X - w + T, Y + w - T, top - 0.4), (X + w - T, Y + w - T, top - 0.4), (X + w - T, Y - w + T, top - 0.4), (X - w + T, Y - w + T, top - 0.4), "silk", (0.55, 0.45, 0.28))
    k.lm = 1.0
    k.slab(X - w - 0.16, Y - w - 0.16, X + w + 0.16, Y + w + 0.16, top - 0.02, top + 0.26, "travertine", WHITE, surface="concrete", faces="all")
    for a in ((X - w, Y - w, X + w, Y - w + 0.25), (X - w, Y + w - 0.25, X + w, Y + w), (X - w, Y - w + 0.25, X - w + 0.25, Y + w - 0.25), (X + w - 0.25, Y - w + 0.25, X + w, Y + w - 0.25)):
        k.slab(*a, top + 0.26, top + 0.72, S, WHITE, surface="concrete")
    # merlons at the corners, the drum and the gold dome
    for sx in (-1, 1):
        for sy in (-1, 1):
            k.lathe((X + sx * 4.6, Y + sy * 4.6, top + 0.72), [(0.3, 0), (0.3, 0.12), (0.18, 0.2), (0.3, 0.46), (0.2, 0.72), (0.03, 0.98)], "brass", (0.62, 0.52, 0.28), sides=12)
    k.lathe((X, Y, top + 0.26), [(2.95, 0), (2.95, 0.24), (2.62, 0.3), (2.62, 1.0), (2.8, 1.08), (2.8, 1.2), (2.5, 1.24)], S, WHITE, sides=28, cap_top=False)
    dome = [(2.5 * math.cos(t) ** 0.92, 2.55 * math.sin(t)) for t in np.linspace(0, math.pi / 2 * 0.985, 10)]
    k.lathe((X, Y, top + 1.48), dome, "brass", (0.66, 0.56, 0.30), sides=28, cap_bottom=False)
    k.lathe((X, Y, top + 3.98), [(0.3, 0), (0.12, 0.12), (0.09, 0.3), (0.24, 0.46), (0.24, 0.62), (0.07, 0.76), (0.03, 1.4), (0.0, 1.5)], "brass", (0.66, 0.56, 0.30), sides=12)
    k.col((X, Y, top + 1.9), (5.0, 5.0, 3.4), "sheet_metal", shape="cyl")
    # inside: four columns, a ring of chairs facing in, nobody in them
    for sx in (-1, 1):
        for sy in (-1, 1):
            column(k, X + sx * 2.7, Y + sy * 2.7, F, top - 0.4, 0.26, (0.40, 0.10, 0.09))
    for i in range(7):
        q = math.radians(-90 + i * 30 + 0)
        pr.chair(k, (X - 0.6 + math.cos(q) * 1.9 * -1, Y + math.sin(q) * 1.9, F + 0.02), math.degrees(q) + 270, DARK, (0.40, 0.08, 0.07), fallen=(i == 4))
    with At(k, (X - 4.2, Y, F), 90) as a:
        a.b((0, 0, 0.5), (2.6, 0.7, 1.0), "rosewood", WHITE, e=0.03)
        a.l((0, 0, 1.0), [(0.34, 0), (0.34, 0.06), (0.1, 0.14), (0.42, 0.42), (0.52, 0.78), (0.4, 1.05), (0.46, 1.1)], "brass", GOLD, sides=16)
        a.col((0, 0, 0.5), (2.6, 0.7, 1.0), "wood")
        a.pic((0, 0.42, 3.4), 1.7, 1.7, "seal", frame=0.1, fmat="brass", ftint=GOLD)
    pr.crate(k, (X + 3.6, Y - 3.9, F), 12)
    pr.crate(k, (X + 2.6, Y - 4.0, F), -4, (0.8, 0.8, 0.6))
    pr.pendant(k, (X, Y, F + 4.4), top - 0.4, 0.75, (0.6, 0.44, 0.22), light, 150, h=0.7)
    for sy in (-1, 1):
        light((X - 3.6, Y + sy * 3.2, F + 2.6), (1.0, 0.68, 0.4), 30, rng=6)
    k.marker("room", (X, Y, F + 2.0), size=[2 * w - 0.6, 2 * w - 0.6, 4.4], building="pavilion")
    for sx, sy in ((1, 2.4), (1, -2.4)):
        pr.lantern(k, (X + 6.6 * sx, Y + sy, z), 0.9)


# ====================================================================== pool terrace

def pool(c):
    k, light, rng = c.k, c.light, c.rng
    z = POOL_Z
    x0, y0, x1, y1 = POOL
    X0, Y0, X1, Y1 = -17.5, -18.5, 17.5, -5.0
    tv = (0.53, 0.51, 0.47)
    for a in ((X0, Y0, X1, y0), (X0, y1, X1, Y1 + 1.7), (X0, y0, x0, y1), (x1, y0, X1, y1)):
        k.slab(*a, z - 1.0, z, "travertine", tv, surface="concrete", faces=["+z"])
    k.slab(X0, Y0, X1, Y1, z - 1.6, z, "stonewall", WHITE, faces=["-x", "+x", "-y"])
    k.col((0, (y0 + y1) / 2, 1.55), (x1 - x0 + 0.4, y1 - y0 + 0.4, 0.7), "concrete")
    k.ramp_col((x0 + 3.0, -12, 1.9), (x0 - 0.1, -12, z), y1 - y0, "concrete")
    for a in ((x0 - 0.4, y0 - 0.4, x1 + 0.4, y0), (x0 - 0.4, y1, x1 + 0.4, y1 + 0.4), (x0 - 0.4, y0, x0, y1), (x1, y0, x1 + 0.4, y1)):
        k.slab(*a, z - 0.02, z + 0.035, "marble", (0.5, 0.5, 0.48), faces="all")
    for a, b in (((x0, y1), (x1, y1)), ((x1, y1), (x1, y0)), ((x1, y0), (x0, y0)), ((x0, y0), (x0, y1))):
        k.quad((*a, 1.9), (*b, 1.9), (*b, z), (*a, z), "pooltile", WHITE)
    k.kind = "pool"
    n = 8
    for i in range(n):
        for j in range(4):
            a, b = x0 + (x1 - x0) * i / n, x0 + (x1 - x0) * (i + 1) / n
            e, f = y0 + (y1 - y0) * j / 4, y0 + (y1 - y0) * (j + 1) / 4
            k.quad((a, e, z - 0.13), (b, e, z - 0.13), (b, f, z - 0.13), (a, f, z - 0.13), "pooltile", (0.5, 0.5, 0.5))
    k.kind = "main"
    # what's left of the party
    for x in (-15.6, -13.2, -10.8, 10.6, 13.0):
        pr.lounger(k, (x, -16.9 if x < 0 else -9.0, z), 180 if x < 0 else 90 + 90)
    for x, y, t in ((-14.4, -17.2, AQUA), (-10.0, -17.2, RED), (11.8, -8.4, AQUA), (14.8, -16.4, RED)):
        pr.parasol(k, (x, y, z), 1.75, 2.65, LINEN, t, lean=0 if x > -12 else 3)
    pr.dj(k, (0, -17.4, z), 180)
    for s in (-1, 1):
        k.slab(s * 9.3 - 1.0, -18.35, s * 9.3 + 1.0, -17.9, z, z + 0.75, S, WHITE, surface="concrete")
    # the pool bar
    pr.counter(k, (13.6, -12.4, z), 90, 4.4, 0.75, 1.12, "teak", "stonewall", WHITE, "concrete")
    pr.counter(k, (16.2, -12.4, z), -90, 3.6, 0.5, 1.0, "teak", "teak", TEAK)
    pr.shelf(k, (16.9, -12.4, z), -90, 3.2, 2.2, 4, "bottles", 0.3)
    for y in (-13.9, -12.9, -11.9, -10.9):
        pr.stool(k, (12.7, y, z), 0.76)
    for x in (13.0, 17.1):
        for y in (-15.0, -9.8):
            k.cyl((x, y, z), (x, y, z + 2.75), 0.09, "darkwood", TEAK, sides=8)
            k.col((x, y, z + 1.37), (0.18, 0.18, 2.75), "wood", shape="cyl")
    thatch(k, (15.05, -12.4, z + 2.55), 6.8, 6.2, 1.9)
    pr.bottles(k, (13.6, -12.4, z + 1.12), 90, 9, 1.9, rng)
    pr.pendant(k, (14.9, -12.4, z + 2.2), z + 3.8, 0.28, (0.52, 0.41, 0.27), light, 30)
    pr.balloons(k, (-6.0, -6.8, z), rng, 6)
    pr.balloons(k, (5.0, -16.8, z), rng, 5)
    pr.table(k, (-11.9, -7.2, z), 0, 1.6, 0.9, 0.74, "teak", TEAK)
    pr.bottles(k, (-11.9, -7.2, z + 0.74), 0, 7, 0.6, rng)
    pr.chair(k, (-12.8, -6.5, z), 200, TEAK, LINEN)
    pr.chair(k, (-10.9, -8.1, z), 30, TEAK, LINEN, fallen=True)
    for x, y in ((-16.8, -6.4), (16.8, -6.4), (-16.8, -18.0), (16.8, -18.0), (-9.2, -7.7), (9.2, -7.7)):
        pr.planter(k, (x, y, z), 0.48, 0.74, WHITE if abs(x) > 10 else AQUA)
        c.plants.append(((x, y, z + 0.7), "fan", 1.1))
    # stairs to the beach
    for s in (-1, 1):
        x = s * 12.0
        steps(k, (x, -21.6, gz(x, -21.8) + 0.02), (x, -18.5, z), 3.0, "travertine", tv)
        for d in (-1.7, 1.7):
            k.slab(x + d - 0.17, -21.4, x + d + 0.17, -18.5, 1.0, z + 0.4, "stonewall", WHITE, surface="concrete")
            k.slab(x + d - 0.2, -21.45, x + d + 0.2, -18.45, z + 0.4, z + 0.47, "travertine", WHITE)


def thatch(k, p, w, d, rise, eave=0.0):
    """A palm-thatch hip roof on posts."""
    x, y, z = p
    a = [(x - w / 2, y - d / 2, z), (x + w / 2, y - d / 2, z), (x + w / 2, y + d / 2, z), (x - w / 2, y + d / 2, z)]
    g = max(0.0, (w - d) / 2 + 0.3)
    r0, r1 = (x - g, y, z + rise), (x + g, y, z + rise)
    keep, k.lm = k.lm, 0.7
    for e0, e1, q1, q0 in ((a[0], a[1], r1, r0), (a[1], a[2], r1, r1), (a[2], a[3], r0, r1), (a[3], a[0], r0, r0)):
        k.slope(e0, e1, q1, q0, WHITE, sag=0.12, mat="thatch", steps=2, under=("thatch", (0.34, 0.31, 0.27)), eave=(0.24, 0.19, 0.13))
    k.lm = keep
    k.col((x, y, z + rise * 0.35), (w * 0.8, d * 0.8, 0.5), "cardboard")


# ====================================================================== pier, boathouse, boat

def dock(c):
    k, light = c.k, c.light
    z = 0.95
    x = -30.0
    pk = (0.56, 0.52, 0.47)
    for a in ((x - 1.35, 42.6, x + 1.35, 58.4), (x - 6.2, 58.4, x + 5.6, 61.4)):
        k.slab(*a, z - 0.14, z, "planks", pk, surface="wood", faces="all")
        k.slab(a[0] + 0.1, a[1], a[0] + 0.3, a[3], z - 0.42, z - 0.14, "darkwood", TEAK, faces=["-x", "+x", "-z"])
        k.slab(a[2] - 0.3, a[1], a[2] - 0.1, a[3], z - 0.42, z - 0.14, "darkwood", TEAK, faces=["-x", "+x", "-z"])
    for y in np.arange(44.5, 58.5, 3.4):
        for s in (-1, 1):
            pile(k, x + s * 1.45, y, z + 0.5)
    for px in (-36.0, -32.6, -27.6, -24.6):
        for y in (58.5, 61.3):
            pile(k, px, y, z + 0.62)
    for y in (46.0, 52.0):
        lamp_post(k, x - 1.2, y, z, light)
    lamp_post(k, -35.8, 58.9, z, light)
    # the board at the root of the pier, and the one that means it
    with At(k, (-32.7, 42.2, gz(-32.7, 42.2)), 180, detail=False) as a:
        for s in (-1, 1):
            a.b((s * 1.5, 0.06, 1.1), (0.14, 0.14, 2.3), "darkwood", TEAK, e=0.01)
        a.pic((0, 0, 1.6), 3.0, 0.75, "sign_name", frame=0.05)
        a.pic((0, 0, 0.86), 1.3, 0.6, "sign_nolanding", frame=0.03)
        a.col((0, 0.05, 1.2), (3.2, 0.12, 1.6), "wood")
    pr.crate(k, (-34.4, 60.6, z), 10)
    pr.crate(k, (-33.3, 60.7, z), -6, (0.8, 0.8, 0.7))
    pr.crate(k, (-34.0, 60.5, z + 0.8), 25, (0.7, 0.7, 0.6))
    pr.drum(k, (-26.0, 60.8, z), (0.42, 0.10, 0.07))
    pr.drum(k, (-25.3, 60.9, z))
    with At(k, (-31.0, 57.6, z), 0) as a:
        a.l((0, 0, 0), [(0.32, 0), (0.36, 0.06), (0.32, 0.12), (0.34, 0.16), (0.28, 0.2), (0.05, 0.2)], "canvas", (0.55, 0.48, 0.36), sides=12)
    # the speedboat, and the plank they came ashore by
    b = (-26.75, 52.0, -0.03)
    pr.speedboat(k, b, 0)
    k.slab(-28.75, 49.6, -27.7, 50.8, z - 0.02, z + 0.03, "planks", pk, faces="all")
    k.ramp_col((-28.8, 50.2, z), (-26.9, 50.2, 0.53), 1.35, "wood", 0.08)
    k.kind, k.lm = "detail", 0.3
    for y0, y1 in ((47.6, 47.9), (55.2, 54.4)):
        k.tube([(-28.55, y1, z + 0.35), (-28.35, (y0 + y1) / 2, 0.62), (-28.12, y0, 0.98)], 0.022, "canvas", (0.55, 0.5, 0.4), sides=5)
    k.kind, k.lm = "main", 1.0


def pile(k, x, y, top):
    keep = (k.kind, k.lm)
    k.kind, k.lm = "main", 0.5
    k.cyl((x, y, -2.2), (x, y, top), 0.15, "palm_bark", (0.36, 0.33, 0.3), sides=8)
    k.kind, k.lm = keep
    k.col((x, y, top / 2 - 0.6), (0.3, 0.3, top + 1.2), "wood", shape="cyl")


def lamp_post(k, x, y, z, light, h=2.9):
    with At(k, (x, y, z), 0) as a:
        a.l((0, 0, 0), [(0.11, 0), (0.11, 0.2), (0.045, 0.3), (0.04, h - 0.3)], "paint_metal", (0.14, 0.2, 0.2), sides=8)
        a.l((0, 0, h - 0.3), [(0.05, 0), (0.15, 0.1), (0.17, 0.36), (0.02, 0.5)], "emissive", (0.5, 0.45, 0.36), sides=8, emit=0.7)
        a.col((0, 0, h / 2), (0.14, 0.14, h), "steel_post")


def boathouse(c):
    k, light, rng = c.k, c.light, c.rng
    x0, y0, x1, y1, z = -48.0, 32.6, -38.0, 41.4, BOAT_Z
    W, I = ("planks", (0.62, 0.66, 0.64)), ("planks", (0.46, 0.42, 0.37))
    top = z + 3.3
    t = 0.1
    kw = dict(bld="boathouse", z=z, top=top, ends=(True, True))
    v = t / 2
    run(c, (x0, y0 + v), (x0, y1 - v), [("win", 37.0, 1.7, 1.0, 2.2, "louvre", (0.16, 0.42, 0.42))], W, I, "wood", t, **kw)
    run(c, (x0 - v, y1), (x1 + v, y1), [("arch", -43.0, 5.4, 2.8)], W, I, "wood", t, **kw)
    run(c, (x1, y1 - v), (x1, y0 + v), [("win", 39.4, 1.4, 1.0, 2.2, "louvre", (0.16, 0.42, 0.42)), ("door", 35.6, 1.6, 2.4, "plank", dict(into=(-42, 35.6, z)))], W, I, "wood", t, **kw)
    run(c, (x1 + v, y0), (x0 - v, y0), [("door", -44.4, 1.6, 2.4, "plank", dict(into=(-44.4, 36, z))), ("win", -40.4, 1.6, 1.0, 2.2, "louvre", (0.16, 0.42, 0.42))], W, I, "wood", t, **kw)
    floor(k, x0, y0, x1, y1, "planks", (0.5, 0.47, 0.42), z)
    k.col(((x0 + x1) / 2, (y0 + y1) / 2, z - 0.25), (x1 - x0, y1 - y0, 0.5), "wood")
    k.slab(x0 - 0.05, y0 - 0.05, x1 + 0.05, y1 + 0.05, z - 1.8, z, "stonewall", WHITE, faces=["-x", "+x", "-y", "+y"])
    k.slab(-46.0, y1, -40.0, 47.0, -0.6, -0.1, "concrete", WHITE, faces=["+z"])
    P, Q = (-43.0, 48.0, -0.9), (-43.0, y1 - 0.1, z)
    k.ramp_col(P, Q, 5.4, "concrete")
    k.quad((-40.3, 48.0, -0.9), (-45.7, 48.0, -0.9), (-45.7, y1, z), (-40.3, y1, z), "concrete", (0.48, 0.48, 0.46))
    # roof: a gable along y, open rafters
    ov, rz = 0.9, top + 2.2
    k.lm = 0.7
    k.slope((x0 - ov, y1 + ov, top - 0.1), (x0 - ov, y0 - ov, top - 0.1), (-43, y0 - ov, rz), (-43, y1 + ov, rz), GLAZE, sag=0.1, lift=(0.3, 0.3))
    k.slope((x1 + ov, y0 - ov, top - 0.1), (x1 + ov, y1 + ov, top - 0.1), (-43, y1 + ov, rz), (-43, y0 - ov, rz), GLAZE, sag=0.1, lift=(0.3, 0.3))
    for f in (((x0 - ov, y1 + ov, top - 0.1), (x0 - ov, y0 - ov, top - 0.1), (-43, y0 - ov, rz), (-43, y1 + ov, rz)), ((x1 + ov, y0 - ov, top - 0.1), (x1 + ov, y1 + ov, top - 0.1), (-43, y1 + ov, rz), (-43, y0 - ov, rz))):
        k.roof_col(*f, "wood", 0.1)
    k.ridge((-43, y0 - ov, rz), (-43, y1 + ov, rz), RIDGE)
    for y, s in ((y0, 1), (y1, -1)):
        g = [(x0, y, top), (x1, y, top), (-43, y, rz - 0.15)]
        for q, m in ((g if s > 0 else g[::-1], W), (g[::-1] if s > 0 else g, I)):
            k.mesh(np.array(q) + [0, 0.0 if m is W else s * 0.06, 0], [[0, 1, 2]], np.eye(3), np.zeros(3), *m, uv_origin=np.zeros(3))
    k.lm = 1.0
    k.kind, k.lm = "detail", 0.4
    for y in np.linspace(y0 + 0.6, y1 - 0.6, 5):
        k.box((-43, y, top - 0.08), (10, 0.12, 0.18), "darkwood", TEAK, faces=["-z", "-y", "+y"])
    k.kind, k.lm = "main", 1.0
    pr.jetski(k, (-45.8, 38.6, z), 8)
    pr.jetski(k, (-40.6, 38.2, z), -10, (0.5, 0.12, 0.08))
    pr.drum(k, (-47.3, 33.4, z), (0.42, 0.32, 0.06))
    pr.drum(k, (-46.6, 33.3, z), (0.42, 0.32, 0.06))
    with At(k, (-41.8, 32.72, z + 1.75), 180) as a:
        a.pic((0, 0, 0), 1.0, 0.25, "sign_fuel", frame=0.0)
    pr.counter(k, (-47.4, 36.6, z), 90, 2.6, 0.7, 0.95, "teak", "planks", (0.44, 0.4, 0.36))
    pr.crate(k, (-39.0, 40.6, z), 4)
    pr.crate(k, (-39.0, 33.4, z), 0, (1.0, 0.9, 0.9))
    k.kind, k.lm = "detail", 0.5
    for i, t_ in enumerate(((0.5, 0.4, 0.1), (0.1, 0.38, 0.42), (0.5, 0.12, 0.09))):  # boards on the wall
        k.lathe((-47.82, 39.0 + i * 0.62, z + 0.05), [(0.05, 0), (0.24, 0.6), (0.27, 1.3), (0.2, 2.0), (0.02, 2.35)], "plastic", t_, sides=8, R=np.diag([0.18, 1.0, 1.0]))
    k.kind, k.lm = "main", 1.0
    pr.pendant(k, (-43, 36.6, z + 2.5), top - 0.1, 0.3, (0.2, 0.46, 0.46), light, 60)
    k.marker("room", (-43, 37, z + 1.7), size=[10, 8.8, 3.4], building="boathouse")


# ====================================================================== cabanas

def cabana(c, i, x, y, yaw):
    """Eight-sided, coral stone, a turquoise cone of a roof with a sky-blue ceiling."""
    k, light, rng = c.k, c.light, c.rng
    z, R, h = CAB_Z, 3.9, 2.75
    b = "cabana%d" % (i + 1)
    n = 8
    ang = [math.radians(yaw + 22.5 + 45 * q) for q in range(n + 1)]
    P = [(x + math.cos(a) * R, y + math.sin(a) * R) for a in ang]
    out, inn = ("stonewall", WHITE), (S, [(0.50, 0.46, 0.39), (0.36, 0.46, 0.45), (0.50, 0.40, 0.36)][i])
    for q in range(n):
        p1, p0 = np.array(P[q]), np.array(P[(q + 1) % n])  # clockwise: out is left
        L = float(np.linalg.norm(p1 - p0))
        m = (p0 + p1) / 2
        yw = math.degrees(math.atan2(p1[1] - p0[1], p1[0] - p0[0]))
        # side 6 of 8 faces south (the path) at yaw 0, side 2 the beach
        side = q
        ops, what = [], None
        if side == 5:
            ops, what = [dict(s=L / 2, w=1.6, z0=0, z1=2.35)], "door"
        elif side == 1:
            ops, what = [dict(s=L / 2, w=1.6, z0=0, z1=2.35)], "back"
        elif side in (3, 7):
            ops, what = [dict(s=L / 2, w=1.5, z0=0.85, z1=2.2)], "win"
        elif side in (0, 4):
            ops, what = [dict(s=L / 2, w=1.1, z0=0.95, z1=2.1)], "shut"
        k.wall(p0, p1, z, z + h, 0.3, out, inn, "concrete", ops, reveal=(S, CREAM), ends=(False, False))
        if what in ("door", "back"):
            door(c, m[0], m[1], z, 1.6, 2.35, yw % 180, "plank", b, (x, y, z), t=0.3, hinge=1 if side == 5 else -1)
        elif what == "win":
            window(c, m[0], m[1], z, 1.5, 0.85, 2.2, yw % 180, "glass", 0.3)
        elif what == "shut":
            window(c, m[0], m[1], z, 1.1, 0.95, 2.1, yw % 180, "louvre", 0.3, tint=(0.16, 0.42, 0.42))
    for px, py in P:  # a pier at each corner
        k.lathe((px, py, z - 0.1), [(0.27, 0), (0.27, 0.14), (0.2, 0.2), (0.2, h - 0.1), (0.27, h), (0.27, h + 0.1)], S, WHITE, sides=9, cap_top=False, cap_bottom=False)
    # floor, plinth, roof
    f = np.array([(px, py) for px, py in P])
    k.prism(f, z - 0.02, z, "teak", (0.52, 0.47, 0.41))
    k.col((x, y, z - 0.25), (2 * R * 0.96, 2 * R * 0.96, 0.5), "wood", shape="cyl")
    pf = np.array([(x + math.cos(a) * (R + 0.55), y + math.sin(a) * (R + 0.55)) for a in ang[:-1]])
    k.prism(pf, z - 1.0, z - 0.04, "travertine", WHITE)
    k.col((x, y, z - 0.3), (2 * R + 0.9, 2 * R + 0.9, 0.5), "concrete", shape="cyl")
    k.lm = 0.7
    ro, rz = R + 0.95, z + h + 2.45
    for q in range(n):
        a0, a1 = ang[q], ang[q + 1]
        e0, e1 = (x + math.cos(a0) * ro, y + math.sin(a0) * ro, z + h - 0.28), (x + math.cos(a1) * ro, y + math.sin(a1) * ro, z + h - 0.28)
        t0, t1 = (x + math.cos(a0) * 0.25, y + math.sin(a0) * 0.25, rz), (x + math.cos(a1) * 0.25, y + math.sin(a1) * 0.25, rz)
        k.slope(e0, e1, t1, t0, GLAZE, sag=0.22, steps=3, under=(S, (0.16, 0.44, 0.50)))
        for s0, s1 in ((0.0, 0.5), (0.5, 1.0)):
            u = lambda s: np.array(e0) + (np.array(t0) - e0) * s - [0, 0, 0.22 * 4 * s * (1 - s) * (1 - 0.35 * s) - 0.04]  # noqa: E731
            k.ridge(u(s0), u(s1), RIDGE, r=0.07)
    k.lathe((x, y, rz - 0.15), [(0.34, 0), (0.3, 0.2), (0.14, 0.3), (0.2, 0.5), (0.02, 0.9)], "brass", GOLD, sides=10)
    k.col((x, y, z + h + 0.55), (2 * R + 0.6, 2 * R + 0.6, 0.5), "wood", shape="cyl")
    k.lm = 1.0
    # inside
    o = rot_z(yaw)
    w = lambda lx, ly, lz=0.0: np.array([x, y, z + lz]) + o @ np.array([lx, ly, 0.0])  # noqa: E731
    pr.bed(k, w(-1.75, 0.2), yaw + 90, LINEN, [(0.10, 0.36, 0.42), (0.42, 0.12, 0.08), (0.14, 0.2, 0.34)][i], 1.8, canopy=(i == 1))
    pr.rug(k, *w(0.7, 0.0), 1.6, 2.6, yaw, "rug")
    pr.armchair(k, w(2.0, 1.2), yaw - 60)
    pr.table(k, w(2.3, -1.0), yaw + 90, 0.9, 0.45, 0.76)
    pr.bottles(k, w(2.3, -1.0, 0.76), yaw + 90, 3, 0.3, rng)
    pr.pendant(k, w(0.2, 0, 2.35), z + h + 1.0, 0.36, (0.52, 0.41, 0.27), light, 60)
    # a camera over the bed that has no business there
    with At(k, w(0.0, 0.0, 2.72), yaw) as a:
        a.b((-3.1, 0.9, -0.35), (0.09, 0.14, 0.08), "plastic", BLACK, e=0.01, bottom=True)
    k.marker("room", (x, y, z + 1.5), size=[6.6, 6.6, 3.0], building=b)
    pr.lantern(k, w(1.7, -5.0), 0.85)
    pr.lounger(k, w(-1.5, 5.6, gz(*w(-1.5, 5.6)[:2]) - z), yaw + 180)
    c.plants.append((w(-3.2, -4.5, gz(*w(-3.2, -4.5)[:2]) - z), "fan", 1.2))


# ====================================================================== service yard, trap door

def garden_wall(k, a, b, z0, z1, t=0.32, surface="concrete"):
    a, b = np.array(a, float), np.array(b, float)
    d = b - a
    L = float(np.linalg.norm(d))
    yaw = math.degrees(math.atan2(d[1], d[0]))
    m = (a + b) / 2
    k.box((m[0], m[1], (z0 + z1) / 2), (L, t, z1 - z0), "stonewall", WHITE, yaw=yaw, faces=["-y", "+y", "-x", "+x"])
    k.box((m[0], m[1], z1 + 0.04), (L + 0.08, t + 0.1, 0.08), "travertine", WHITE, yaw=yaw)
    k.col((m[0], m[1], (z0 + z1) / 2 + 0.04), (L, t, z1 - z0 + 0.08), surface, yaw)


def yard(c):
    k, light, rng = c.k, c.light, c.rng
    z = YARD_Z
    h = z + 2.3
    lo = z - 0.8
    for a, b in (((22.6, 3.6), (22.6, 12.2)), ((22.6, 15.8), (22.6, 27.4)), ((22.6, 27.4), (34.2, 27.4)), ((37.8, 27.4), (46.0, 27.4)),
                 ((46.0, 27.4), (46.0, 17.6)), ((46.0, 13.4), (46.0, 3.6)), ((46.0, 3.6), (36.2, 3.6)), ((31.8, 3.6), (22.6, 3.6))):
        garden_wall(k, a, b, lo, h)
    garden_wall(k, (46.0, 17.6), (46.0, 13.4), lo, z + 0.85)
    for x, y in ((22.6, 12.2), (22.6, 15.8), (34.2, 27.4), (37.8, 27.4), (31.8, 3.6), (36.2, 3.6)):
        k.bevel((x, y, (lo + h + 0.3) / 2), (0.6, 0.6, h + 0.3 - lo), S, WHITE, b=0.04, surface="concrete")
        k.lathe((x, y, h + 0.3), [(0.3, 0), (0.3, 0.06), (0.12, 0.12), (0.2, 0.34), (0.02, 0.5)], S, WHITE, sides=10)
    with At(k, (22.42, 17.4, z + 1.5), -90) as a:
        a.pic((0, 0, 0), 1.1, 0.28, "sign_staff", frame=0.02)
    # staff quarters: block and plaster, thin enough to shoot through
    x0, y0, x1, y1 = 24.0, 19.2, 34.0, 26.6
    W, I = (S, (0.52, 0.47, 0.38)), (S, (0.44, 0.48, 0.44))
    top = z + 3.0
    t = 0.18
    kw = dict(bld="quarters", z=z, top=top, ends=(True, True))
    v = t / 2
    run(c, (x0, y0 + v), (x0, y1 - v), [("win", 23.0, 1.5, 1.0, 2.1)], W, I, "drywall", t, **kw)
    run(c, (x0 - v, y1), (x1 + v, y1), [("win", 26.6, 1.4, 1.2, 2.1, "louvre", (0.42, 0.40, 0.34)), ("win", 31.4, 1.4, 1.2, 2.1, "louvre", (0.42, 0.40, 0.34))], W, I, "drywall", t, **kw)
    run(c, (x1, y1 - v), (x1, y0 + v), [("door", 23.4, 1.6, 2.3, "steel", dict(into=(31, 23, z)))], W, I, "drywall", t, **kw)
    run(c, (x1 + v, y0), (x0 - v, y0), [("win", 31.6, 1.5, 1.0, 2.1), ("door", 26.4, 1.6, 2.3, "plank", dict(into=(26, 22, z)))], W, I, "drywall", t, **kw)
    run(c, (29.2, y0), (29.2, y1), [("door", 21.2, 1.6, 2.3, "plank", dict(into=(31, 21, z)))], I, I, "drywall", 0.14, **kw)
    floor(k, x0, y0, x1, y1, "concrete", (0.44, 0.43, 0.40), z + 0.01)
    k.col(((x0 + x1) / 2, (y0 + y1) / 2, z - 0.2), (x1 - x0, y1 - y0, 0.42), "concrete")
    ceiling(k, x0, y0, x1, y1, S, CREAM, top - 0.05)
    k.slab(x0 - 0.5, y0 - 0.9, x1 + 0.5, y1 + 0.4, top, top + 0.16, "paint_metal", (0.36, 0.30, 0.26), surface="sheet_metal", faces="all")
    for y in (20.3, 22.3, 24.3):
        with At(k, (24.75 + 0.35, y + 0.9, z), 90) as a:  # steel bunks, stripped
            for lz in (0.42, 1.42):
                a.b((0, 0, lz), (0.85, 1.95, 0.05), "paint_metal", (0.2, 0.24, 0.26), e=0, bottom=True)
                a.b((0, 0, lz + 0.09), (0.8, 1.9, 0.13), "canvas", (0.44, 0.42, 0.38), e=0.03)
            for sx in (-1, 1):
                for sy in (-1, 1):
                    a.b((sx * 0.41, sy * 0.95, 0.85), (0.04, 0.04, 1.7), "paint_metal", (0.2, 0.24, 0.26), e=0)
            a.col((0, 0, 0.3), (0.85, 1.95, 0.6), "cardboard")
            a.col((0, 0, 1.45), (0.85, 1.95, 0.2), "cardboard")
    for i in range(5):
        with At(k, (29.65, 23.1 + i * 0.62, z), -90) as a:
            a.b((0, 0, 0.95), (0.58, 0.5, 1.9), "paint_metal", (0.24, 0.32, 0.34), e=0.01)
            a.b((0.18, -0.26, 1.0), (0.03, 0.03, 0.14), "galv", STEEL, e=0)
            if i == 0:
                a.col((0, 0, 0.95), (0.58, 0.5, 1.9), "sheet_metal")
            elif i == 2:
                a.col((0.0, 0, 0.95), (2.5, 0.5, 1.9), "sheet_metal")
    pr.table(k, (32.0, 25.4, z), 0, 2.0, 0.8, 0.76, "teak", TEAK)
    with At(k, (32.0, 25.4, z + 0.76), 0) as a:
        a.flat((-0.4, 0, 0.012), 0.8, 0.6, "passports")
        a.flat((0.45, 0.05, 0.012), 0.6, 0.45, "ledger")
    pr.chair(k, (32.2, 24.6, z), 20, TEAK, (0.3, 0.3, 0.28), fallen=True)
    for x in (30.6, 32.0, 33.2):
        with At(k, (x, 19.75, z), 180) as a:
            a.b((0, 0, 0.45), (0.7, 0.68, 0.9), "stucco", (0.55, 0.55, 0.56), e=0.03)
            a.k.cyl(a.w((0, -0.34, 0.45)), a.w((0, -0.37, 0.45)), 0.21, "glass", (1.2, 1.4, 1.5), sides=14)
    k.col((31.9, 19.75, z + 0.45), (3.4, 0.68, 0.9), "sheet_metal")
    pr.pendant(k, (26.6, 23.0, z + 2.4), top - 0.05, 0.22, (0.5, 0.48, 0.42), light, 40)
    pr.pendant(k, (31.8, 22.6, z + 2.4), top - 0.05, 0.22, (0.5, 0.48, 0.42), light, 40)
    k.marker("room", (29, 22.9, z + 1.5), size=[10, 7.4, 3.0], building="quarters")
    # generator house: three walls and a roof
    gx0, gy0, gx1, gy1 = 38.4, 4.2, 44.4, 9.4
    for a, b, d in (((gx1, gy0), (gx1, gy1), 0), ((gx1, gy0), (gx0, gy0), 0), ((gx0, gy0), (gx0, gy1), 0)):
        p0, p1 = (a, b)
        k.wall(p0, p1, z, z + 2.9, 0.24, ("concrete", WHITE), ("concrete", WHITE), "concrete", cap=True)
    k.slab(gx0 - 0.4, gy0 - 0.4, gx1 + 0.4, gy1 + 0.7, z + 2.9, z + 3.1, "concrete", WHITE, surface="concrete", faces="all")
    pr.generator(k, (41.2, 6.4, z), 0)
    pr.drum(k, (39.1, 5.0, z), (0.42, 0.32, 0.06))
    pr.drum(k, (39.1, 5.7, z), (0.42, 0.32, 0.06))
    with At(k, (38.27, 7.6, z + 1.7), -90) as a:
        a.pic((0, 0, 0), 1.0, 0.25, "sign_fuel", frame=0.02)
    k.kind = "detail"
    k.tube([(41.5, 5.0, z + 2.4), (41.5, 4.3, z + 2.8), (41.5, 4.0, z + 3.4), (41.5, 4.0, z + 4.4)], 0.09, "rust", WHITE, sides=8)
    k.kind = "main"
    # containers: one open at both ends to run through, a stack to climb
    pr.container(k, (41.2, 23.6, z), 90, (0.10, 0.30, 0.34), open_ends=True)
    pr.container(k, (42.9, 13.0, z), 0, (0.46, 0.17, 0.09))
    pr.container(k, (42.6, 19.4, z), 90, (0.40, 0.38, 0.33))
    pr.tank(k, (25.0, 6.0, z), 1.55, 3.0)
    pr.tank(k, (28.6, 5.8, z), 1.55, 3.0)
    pr.golf_cart(k, (29.0, 16.6, z), 80)
    pr.golf_cart(k, (32.0, 9.0, z), 15)
    for p, r in (((36.6, 20.6), 5), ((36.9, 21.6), 30), ((36.4, 13.2), 0), ((35.4, 13.4), 12), ((25.0, 10.4), 0)):
        pr.crate(k, (*p, z), r)
    pr.crate(k, (36.0, 13.2, z + 0.8), 20, (0.8, 0.8, 0.7))
    k.slab(33.4, 12.9, 35.0, 13.9, z, z + 1.15, "canvas", (0.13, 0.22, 0.20), surface="sandbag")
    # washing on the line
    k.kind, k.lm = "detail", 0.6
    for y in (10.8, ):
        for x in (24.6, 30.6):
            k.cyl((x, y, z), (x, y, z + 2.3), 0.05, "galv", STEEL, sides=6)
        k.tube([(24.6, y, z + 2.25), (27.6, y, z + 2.12), (30.6, y, z + 2.25)], 0.012, "canvas", LINEN, sides=4)
        for x, w in ((25.4, 1.3), (27.0, 1.5), (28.9, 1.5)):
            q = [(x, y + 0.02, z + 0.75), (x + w, y - 0.02, z + 0.7), (x + w, y, z + 2.14), (x, y, z + 2.17)]
            k.quad(*q, "canvas", LINEN, double=True)
    k.kind, k.lm = "main", 1.0
    for x, y in ((35.0, 26.2), (24.0, 13.0)):
        lamp_post(k, x, y, z, light, 3.2)


def trapdoor(c):
    """The other way onto the island: steel leaves over a ramp down to a tunnel in the rock."""
    k, light = c.k, c.light
    z = HATCH_Z
    x0, _, x1, _ = PIT
    fy, ey, cov = 30.2, 40.2, 35.2
    cc = ("concrete", (0.5, 0.5, 0.48))
    for a in ((x0 - 0.95, fy - 1.0, x1 + 0.95, fy), (x0 - 0.95, fy, x0, cov), (x1, fy, x1 + 0.95, cov), (x0 - 0.95, cov, x1 + 0.95, ey + 0.6)):
        k.slab(*a, z - 0.35, z, *cc, surface="concrete", faces="all")
    for a in ((x0 - 0.3, fy, x0, ey), (x1, fy, x1 + 0.3, ey), (x0 - 0.3, ey, x1 + 0.3, ey + 0.3), (x0, fy - 0.3, x1, fy)):
        k.slab(*a, -1.2, z - 0.35, *cc, surface="concrete", faces=["-x", "+x", "-y", "+y"])
    steps(k, (36, 36.1, -0.35), (36, fy + 0.05, z - 0.02), 2.0, "concrete", (0.46, 0.46, 0.45), n=16)
    k.slab(x0, 35.9, x1, ey, -0.8, -0.35, "concrete", (0.36, 0.36, 0.36), surface="concrete", faces=["+z"])
    k.quad((x1, ey - 0.01, -0.35), (x0, ey - 0.01, -0.35), (x0, ey - 0.01, 2.3), (x1, ey - 0.01, 2.3), "paint_metal", (0.05, 0.05, 0.05))
    k.kind, k.lm = "detail", 0.5
    for y in (36.4, 38.4):
        k.box((35.08, y, 1.9), (0.08, 0.3, 0.12), "emissive", (0.55, 0.2, 0.08), emit=2.4)
    k.kind, k.lm = "main", 1.0
    light((36, 37.4, 1.7), (1.0, 0.5, 0.25), 24, rng=6)
    for a in ((x0 - 0.12, fy - 0.1, x0, cov + 0.1), (x1, fy - 0.1, x1 + 0.12, cov + 0.1), (x0, fy - 0.12, x1, fy), (x0, cov, x1, cov + 0.12)):
        k.slab(*a, z - 0.01, z + 0.06, "paint_metal", (0.44, 0.34, 0.06), faces="all")
    k.marker("hatch", (36, (fy + cov) / 2, z + 0.05), width=2.0, length=cov - fy, depth=[36, 39.0, -0.3])
    pr.lantern(k, (33.6, 31.2, gz(33.6, 31.2)), 0.8)


def helipad(c):
    k, light = c.k, c.light
    x, y = HELI
    z = HELI_Z
    disc(k, x, y, z, 0, 8.3, "concrete", (0.44, 0.44, 0.43), 44, 0.6)
    k.col((x, y, z - 0.25), (16.6, 16.6, 0.5), "concrete", shape="cyl")
    disc(k, x, y, z + 0.012, 7.2, 7.6, S, (0.55, 0.42, 0.10), 44)
    disc(k, x, y, z + 0.012, 5.3, 5.6, S, WHITE, 40)
    for a in ((-1.5, -2.2, -0.95, 2.2), (0.95, -2.2, 1.5, 2.2), (-0.95, -0.28, 0.95, 0.28)):
        k.quad((x + a[0], y + a[1], z + 0.014), (x + a[2], y + a[1], z + 0.014), (x + a[2], y + a[3], z + 0.014), (x + a[0], y + a[3], z + 0.014), S, WHITE)
    for i in range(12):
        q = i / 12 * 2 * math.pi
        with At(k, (x + math.cos(q) * 7.95, y + math.sin(q) * 7.95, z), 0) as a:
            a.l((0, 0, 0), [(0.09, 0), (0.09, 0.05), (0.06, 0.12), (0.01, 0.13)], "emissive", (0.2, 0.55, 0.3), sides=7, emit=0.8)
    pr.helicopter(k, (x + 0.4, y - 0.2, z), 118)
    with At(k, (44.2, -5.6, gz(44.2, -5.6)), 0) as a:  # windsock
        a.c((0, 0, 0), (0, 0, 4.6), 0.045, "galv", STEEL, sides=7)
        a.c((0, 0, 4.4), (-1.5, 0.5, 4.15), 0.2, "canvas", (0.55, 0.2, 0.06), sides=9, r1=0.1, caps=False)
        a.col((0, 0, 1.5), (0.12, 0.12, 3.0), "steel_post")
    pr.drum(k, (29.0, -6.6, gz(29.0, -6.6)), (0.42, 0.10, 0.07))
    pr.drum(k, (29.7, -6.4, gz(29.7, -6.4)), (0.42, 0.10, 0.07))
    pr.crate(k, (30.6, -6.2, gz(30.6, -6.2)), 15)
    garden_wall(k, (27.4, -21.6), (32.2, -22.4), 2.0, HELI_Z + 0.95)
    garden_wall(k, (37.0, -22.2), (43.6, -19.4), 1.2, HELI_Z + 0.95)


# ====================================================================== cove, garden, rocks

def cove(c):
    k, light, rng = c.k, c.light, c.rng
    # the beach bar
    z = 1.27
    x, y = -11.2, -31.4
    k.slab(x - 2.8, y - 2.3, x + 2.8, y + 2.3, z - 0.3, z + 0.1, "planks", (0.56, 0.52, 0.47), surface="wood")
    for sx in (-1, 1):
        for sy in (-1, 1):
            k.cyl((x + sx * 2.6, y + sy * 2.1, z), (x + sx * 2.6, y + sy * 2.1, z + 2.7), 0.09, "palm_bark", (0.44, 0.38, 0.31), sides=7)
            k.col((x + sx * 2.6, y + sy * 2.1, z + 1.35), (0.2, 0.2, 2.7), "wood", shape="cyl")
    thatch(k, (x, y, z + 2.5), 7.0, 6.0, 2.0)
    pr.counter(k, (x, y - 1.6, z + 0.1), 0, 4.4, 0.6, 1.1, "teak", "planks", (0.5, 0.46, 0.4))
    pr.counter(k, (x - 2.1, y + 0.2, z + 0.1), 90, 2.9, 0.55, 1.1, "teak", "planks", (0.5, 0.46, 0.4))
    pr.shelf(k, (x + 0.6, y + 1.95, z + 0.1), 0, 3.0, 2.1, 4, "bottles", 0.3)
    for i in range(4):
        pr.stool(k, (x - 1.5 + i, y - 2.7, gz(x - 1.5 + i, y - 2.7)), 0.8, TEAK, RED)
    pr.bottles(k, (x, y - 1.6, z + 1.2), 0, 7, 1.8, rng)
    for px, py, r, t in ((-2.5, -34.5, 200, RED), (0.6, -35.2, 172, AQUA), (6.8, -36.2, 190, RED), (-19.5, -37.8, 160, AQUA)):
        pr.lounger(k, (px, py, gz(px, py)), r)
        pr.parasol(k, (px + 1.1, py + 0.3, gz(px + 1.1, py + 0.3)), 1.6, 2.5, LINEN, t, lean=rng.uniform(-5, 5))
    pr.dinghy(k, (19.5, -41.2, gz(19.5, -41.2)), 200)
    # the burn pit: what they were in a hurry to be rid of
    p = np.array([5.4, -30.6, gz(5.4, -30.6)])
    for i in range(11):
        q = i / 11 * 2 * math.pi
        pr.boulder(k, p + [math.cos(q) * 1.25, math.sin(q) * 1.25, 0], 0.27, rng, 0.8, 0.25, surface=None, segs=(7, 4))
    k.lathe(p, [(1.2, 0.02), (0.5, 0.12), (0.0, 0.16)], "litter", (0.16, 0.15, 0.15), sides=12, cap_bottom=False)
    with At(k, p, 15) as a:
        a.flat((0.1, 0.15, 0.17), 1.0, 0.8, "ledger", (0.2, 0.17, 0.15))
        a.flat((-0.45, -0.2, 0.15), 0.6, 0.5, "passports", (0.26, 0.24, 0.23))
        for r in (0, 50, 115):
            a.c((math.cos(r) * -0.7, math.sin(r) * -0.7, 0.1), (math.cos(r) * 0.6, math.sin(r) * 0.6, 0.34), 0.06, "palm_bark", (0.07, 0.06, 0.06), sides=6)
    k.col(p + [0, 0, 0.15], (2.4, 2.4, 0.4), "concrete", shape="cyl")
    k.marker("smoke", p + [0, 0, 0.3], scale=0.8)
    for q, r in ((40, 2.6), (170, 2.7), (285, 2.6)):
        a_ = math.radians(q)
        e = p[:2] + np.array([math.cos(a_), math.sin(a_)]) * r
        g = gz(*e)
        t = np.array([-math.sin(a_), math.cos(a_)]) * 1.0
        k.cyl((*(e - t), g + 0.2), (*(e + t), g + 0.2), 0.22, "palm_bark", (0.48, 0.42, 0.35), sides=9)
        k.col((*e, g + 0.2), (2.0, 0.4, 0.42), "wood", math.degrees(math.atan2(t[1], t[0])))


def garden(c):
    k, light = c.k, c.light
    x, y = SUNDIAL
    z = DRIVE_Z
    disc(k, x, y, z, 2.6, 6.6, "travertine", (0.52, 0.49, 0.45), 40, 0.4)
    k.col((x, y, z - 0.15), (13.2, 13.2, 0.3), "concrete", shape="cyl")
    k.lathe((x, y, z - 0.1), [(2.75, 0), (2.75, 0.55), (2.6, 0.6), (2.4, 0.6), (2.35, 0.5)], "stonewall", WHITE, sides=30, cap_top=False)
    k.lathe((x, y, z + 0.38), [(2.4, 0), (1.5, 0.1)], "hedge", (0.6, 0.62, 0.5), sides=24, cap_bottom=False)
    k.col((x, y, z + 0.2), (5.4, 5.4, 0.6), "concrete", shape="cyl")
    # the dial: twelve hours, a gilt blade, nobody to read it
    k.lathe((x, y, z + 0.3), [(1.5, 0), (1.5, 0.7), (1.62, 0.76), (1.62, 0.86), (1.55, 0.9)], S, WHITE, sides=28)
    keep = k.lm
    k.lm = 1.6
    n = 28
    u0, v0, u1, v1 = k.rect("atlas", "dial")
    ring = [(x + math.cos(i / n * 2 * math.pi) * 1.52, y + math.sin(i / n * 2 * math.pi) * 1.52, z + 1.206) for i in range(n)]
    uv = np.array([((u0 + u1) / 2 + math.cos(i / n * 2 * math.pi) * (u1 - u0) / 2 * 0.985, 1 - ((v0 + v1) / 2 - math.sin(i / n * 2 * math.pi) * (v1 - v0) / 2 * 0.985)) for i in range(n)])
    k.raw(ring, [list(range(n))], [uv], "atlas", tint=WHITE, smooth=False)
    k.lm = keep
    b = [(x, y - 0.9, z + 1.2), (x, y + 0.75, z + 1.2), (x, y + 0.75, z + 2.1)]
    for s in (0.03, -0.03):
        q = [(p[0] + s, p[1], p[2]) for p in b]
        k.mesh(np.array(q if s > 0 else q[::-1]), [[0, 1, 2]], np.eye(3), np.zeros(3), "brass", GOLD, uv_origin=np.zeros(3))
    k.quad((x - 0.03, y - 0.9, z + 1.2), (x + 0.03, y - 0.9, z + 1.2), (x + 0.03, y + 0.75, z + 2.1), (x - 0.03, y + 0.75, z + 2.1), "brass", GOLD)
    k.col((x, y, z + 0.75), (3.2, 3.2, 0.95), "concrete", shape="cyl")
    # hedges: the way from the House to the Pavilion is all corners
    for a in ((-24.6, -0.6, -19.6, 0.5), (-24.6, 3.6, -23.5, 7.2), (-21.0, 3.0, -19.9, 7.4), (-34.4, -1.6, -29.6, -0.5), (-34.4, -0.5, -33.3, 5.4),
              (-31.0, 3.4, -29.9, 7.2), (-25.4, -13.4, -24.3, -7.6), (-24.3, -13.4, -19.8, -12.3), (-33.0, -10.6, -31.0, -9.5), (-32.1, -9.5, -31.0, -5.0),
              (-25.6, -18.6, -24.5, -15.4), (-23.0, -17.6, -19.8, -16.5), (-37.4, -8.0, -36.3, -2.4)):
        zz = min(gz(a[0], a[1]), gz(a[2], a[3]), gz((a[0] + a[2]) / 2, (a[1] + a[3]) / 2))
        pr.hedge(k, *a, zz, 1.45)
    for p in ((-28.9, 6.2), (-24.4, -3.2), (-30.4, -7.4), (-26.6, -13.9), (-31.8, -17.4), (-20.6, 9.6), (-20.6, 19.6), (-32.6, 28.0), (-24.4, 28.6), (-33.2, 34.2)):
        pr.lantern(k, (*p, gz(*p)), 0.85, light)
    # garden walls with bougainvillea over them
    for a, b_ in (((-19.6, 23.6), (-19.6, 30.6)), ((-18.6, -20.4), (-18.6, -25.6)), ((19.8, -4.0), (19.8, 3.4)), ((-36.0, 22.8), (-41.6, 16.8)), ((20.4, 20.6), (20.4, 31.2)), ((-8.2, 33.0), (-2.6, 33.0)), ((5.4, 33.2), (12.4, 33.2))):
        m = ((a[0] + b_[0]) / 2, (a[1] + b_[1]) / 2)
        g = min(gz(*a), gz(*b_), gz(*m))
        garden_wall(k, a, b_, g - 0.5, max(gz(*a), gz(*b_), gz(*m)) + 1.35)
        d = np.array(b_) - a
        c.boug.append(((*m, max(gz(*a), gz(*b_)) + 1.25), (abs(d[0]) * 0.4 + 0.3, abs(d[1]) * 0.4 + 0.3), 15))
    for name in ("drive", "door", "garden", "lawn", "north", "back", "yard", "heli", "pool_e", "gate_n"):
        pts, w, mat = PATHS[name]
        ribbon(k, pts, w * 0.86, mat, (0.50, 0.475, 0.435) if mat == "travertine" else (0.44, 0.44, 0.43))
    # flagpole on the lawn, no flag
    with At(k, (-20.6, 24.6 - 3.2, gz(-20.6, 21.4)), 0) as a:
        a.c((0, 0, 0), (0, 0, 9.0), 0.06, "galv", (0.55, 0.55, 0.56), sides=8, r1=0.035)
        a.l((0, 0, 9.0), [(0.02, 0), (0.1, 0.1), (0.02, 0.2)], "brass", GOLD, sides=8)
        a.col((0, 0, 2.0), (0.14, 0.14, 4.0), "steel_post")


def rocks(c):
    k, rng = c.k, c.rng
    def B(x, y, r, sq=0.75, sink=0.3, **kw):
        z = min(float(H(x + math.cos(a) * r * 0.75, y + math.sin(a) * r * 0.75)) for a in np.arange(0, 6.28, 0.785))
        pr.boulder(k, (x, y, min(z + 0.12 * r, gz(x, y))), r, rng, sq, sink, **kw)

    # over and round the tunnel: the trap door comes up between boulders
    for x, y, r in ((32.4, 36.4, 1.9), (39.7, 37.2, 2.1), (33.0, 39.6, 1.7), (39.0, 41.0, 1.8), (36.2, 41.6, 1.5), (40.2, 33.4, 1.5), (31.3, 33.9, 1.1)):
        B(x, y, r, 0.85, 0.22)
    pr.boulder(k, (35.0, 38.6, HATCH_Z), 1.35, rng, 0.75, 0.2)
    pr.boulder(k, (37.3, 38.0, HATCH_Z), 1.1, rng, 0.8, 0.22)
    # the headland's foot, the east bluff, the ends of the cove, stones out in the water
    th = lambda a, d: ((_c(a) - d) * math.cos(math.radians(a)), (_c(a) - d) * math.sin(math.radians(a)))  # noqa: E731
    from plan import coast
    def _c(a):  # noqa: E306
        return float(coast(math.radians(a)))
    for a in np.arange(186, 238, 4.3):
        x, y = th(a + rng.uniform(-1, 1), rng.uniform(-2.2, 0.4))
        B(x, y, rng.uniform(1.2, 2.5), 0.8, 0.28, lm=0.5)
    for a in np.arange(190, 234, 7.0):
        x, y = th(a, rng.uniform(4.6, 5.6))
        B(x, y, rng.uniform(0.9, 1.5), 0.9, 0.3, lm=0.5)
    for a in np.arange(189, 236, 3.9):  # breaking out of the cliff itself
        x, y = th(a + rng.uniform(-1.2, 1.2), rng.uniform(4.6, 6.6))
        r = rng.uniform(0.7, 1.7)
        pr.boulder(k, (x, y, gz(x, y) - 0.15 * r), r, rng, 0.95, 0.42, lm=0.5)
    for a in list(np.arange(-34, 46, 6.2)):
        x, y = th(a + rng.uniform(-1.5, 1.5), rng.uniform(-2.0, 0.2))
        B(x, y, rng.uniform(1.0, 2.2), 0.75, 0.28, lm=0.5)
    for a in (-24, -9, 4, 17, 30):
        x, y = th(a, rng.uniform(6.2, 8.2))
        B(x, y, rng.uniform(0.9, 1.4), 0.9, 0.25, lm=0.5)
    for x, y, r in ((-24.8, -46.4, 1.6), (-27.6, -45.0, 1.2), (25.4, -39.8, 1.5), (28.6, -38.0, 1.1), (23.8, -34.0, 0.9), (-52.0, 24.0, 1.4), (-56.4, 9.4, 1.6), (-49.8, 20.4, 0.9),
                    (24.4, 40.6, 1.2), (-22.8, 45.8, 1.0), (-7.0, 48.0, 0.8), (-1.6, -41.6, 0.7), (-38.6, 24.4, 0.8), (-46.6, 6.0, 1.3), (-48.6, 3.4, 0.9), (48.8, -12.6, 1.2)):
        B(x, y, r)
    for a, d, r in ((203, -8, 2.6), (214, -11, 3.4), (222, -7, 2.0), (236, -9, 1.8), (355, -9, 2.4), (24, -7, 2.2), (48, -9, 2.8), (150, -9, 1.6), (268, -12, 1.5), (296, -8, 1.8)):
        x, y = th(a, d)
        pr.boulder(k, (x, y, -0.9), r, rng, 0.8, 0.25, lm=0.4)


def build(c):
    k = c.k
    k.kind, k.lm = "main", 1.0
    pavilion(c)
    pool(c)
    dock(c)
    boathouse(c)
    for i, ((x, y), yaw) in enumerate(zip(CABANAS, (0, 0, 0))):
        cabana(c, i, x, y, yaw)
    yard(c)
    trapdoor(c)
    helipad(c)
    cove(c)
    garden(c)
    rocks(c)
