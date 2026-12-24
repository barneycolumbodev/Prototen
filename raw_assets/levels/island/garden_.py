"""What stands in the garden: gilded cranes, stone lanterns, granite boulders, clipped hedges, the
lotus in the court's pool. Modelled in Blender (bkit.py)."""
import math

import numpy as np
from mathutils import Vector, noise

from bkit import Model, WHITE, box, lathe, loft, model, prism, raw, rock, rot_x, rot_y, rot_z, spline, tube
from furniture import GOLD, UNDER, wood

GRAN = (0.62, 0.60, 0.57)
GILT = (0.66, 0.54, 0.29)


@model
def crane(k):
    """A gilded crane on one leg, 2.3 m, looking south (-y)."""
    m = Model(k)
    g = GILT
    m.add(rock(11, 7, 0.3, 2, 110), "granite", GRAN, (0, 0, -0.05), scale=(0.34, 0.36, 0.20))
    # the standing leg, the folded one
    m.add(tube([(0, 0.0, 0.08), (0.0, 0.01, 0.50), (0, 0.0, 0.56), (0, 0.03, 0.98), (0, 0.08, 1.10)], [0.021, 0.018, 0.028, 0.024, 0.055], 7, smooth_path=1), "brass", g)
    m.add(tube([(0.05, 0.10, 1.06), (0.10, -0.20, 0.86), (0.11, -0.22, 0.83), (0.06, 0.10, 0.62), (0.05, 0.13, 0.56)], [0.05, 0.022, 0.026, 0.016, 0.012], 6, smooth_path=1), "brass", g)
    for a in (-0.55, 0, 0.55, math.pi):
        m.add(tube([(0, 0, 0.11), (math.sin(a) * 0.10, -math.cos(a) * 0.10, 0.12), (math.sin(a) * 0.17, -math.cos(a) * 0.17, 0.10)], [0.018, 0.013, 0.005], 6), "brass", g)
        m.add(tube([(0.05, 0.13, 0.56), (0.05 + math.sin(a) * 0.05, 0.13 + 0.03 * math.cos(a), 0.50), (0.05 + math.sin(a) * 0.05, 0.15, 0.44)], [0.010, 0.008, 0.004], 5), "brass", g)
    # the body, tipped forward, the neck in an S, the head
    ax = spline([(0, 0.62, 1.02), (0, 0.40, 1.12), (0, 0.10, 1.20), (0, -0.18, 1.32), (0, -0.34, 1.46)], 2)
    m.add(tube(ax, list(np.interp(np.linspace(0, 1, len(ax)), [0, 0.15, 0.4, 0.68, 0.88, 1], [0.02, 0.10, 0.185, 0.175, 0.105, 0.065])), 11, flat=1.12), "brass", g)
    neck = spline([(0, -0.28, 1.40), (0, -0.42, 1.52), (0, -0.50, 1.68), (0, -0.46, 1.86), (0, -0.36, 2.02), (0, -0.34, 2.14), (0, -0.40, 2.22), (0, -0.49, 2.235)], 2)
    m.add(tube(neck, list(np.interp(np.linspace(0, 1, len(neck)), [0, 0.2, 0.5, 0.8, 0.92, 1], [0.085, 0.056, 0.040, 0.036, 0.054, 0.030])), 8), "brass", g)
    for s in (0.011, -0.011):
        m.add(tube([(0, -0.47, 2.232 + s), (0, -0.62, 2.215 + s * 0.6), (0, -0.78, 2.185)], [0.017, 0.012, 0.003], 6), "brass", tuple(q * 0.55 for q in g))
    m.add(tube([(0, -0.44, 2.268), (0, -0.38, 2.285), (0, -0.32, 2.262)], [0.010, 0.022, 0.008], 7), "stucco", (0.40, 0.05, 0.035))
    for s in (-1, 1):
        m.add(lathe([(0.010, 0), (0.007, 0.006), (0, 0.008)], 6), "lacquer", (0.02, 0.02, 0.02), (s * 0.040, -0.445, 2.235), rot_y(90 * s))

    def feather(L, w, t=0.008):
        P = [(-w * 0.30, 0), (-w * 0.5, L * 0.35), (-w * 0.46, L * 0.75), (-w * 0.22, L * 0.95), (0, L), (w * 0.22, L * 0.95), (w * 0.46, L * 0.75), (w * 0.5, L * 0.35), (w * 0.30, 0)]
        V = [(x, y, 0) for x, y in P] + [(0, 0, t), (0, L * 0.92, t)]
        n = len(P)
        F = [list(range(n))[::-1], [0, 1, 2, 3, 4, n + 1, n], [n, n + 1, 4, 5, 6, 7, 8]]
        return raw(V, F, 25.0)
    for s in (-1, 1):  # folded wings: three courses of feathers
        for row, (c, L, w, z, x, y0, dy) in enumerate(((6, 0.62, 0.115, 1.10, 0.155, 0.02, 0.055), (6, 0.42, 0.105, 1.19, 0.180, -0.10, 0.062), (5, 0.26, 0.10, 1.27, 0.165, -0.20, 0.066))):
            for i in range(c):
                R = rot_z(-s * (6 - i * 1.5)) @ rot_x(-20 - i * 4.0 - row * 2) @ rot_y(s * (66 - i * 5))
                m.add(feather(L * (1 - 0.04 * i), w), "brass", tuple(q * (0.90 + 0.06 * ((i + row) % 3)) for q in g), (s * (x - i * 0.012), y0 + i * dy, z + 0.055 * (1 - i * 0.28)), R, lump="w%d%d" % (s, row))
    for i in range(-3, 4):  # the bustle
        m.add(feather(0.44 - abs(i) * 0.035, 0.10), "brass", tuple(q * (0.84 + 0.06 * (i % 3)) for q in g), (i * 0.026, 0.48, 1.12 - abs(i) * 0.014), rot_z(-i * 7) @ rot_x(-40 + abs(i) * 2) @ rot_y(i * 12), lump="tail")
    return m.done(0.6, 0.18)


@model
def lantern(k, h):
    """A stone lantern (石燈籠): base, post, platform, fire box, a hipped cap turned up at its corners."""
    m = Model(k)
    s = h / 0.72
    g = GRAN

    def ngon(r, n=6, off=0.0):
        return [(math.cos(a + off) * r, math.sin(a + off) * r) for a in np.arange(n) / n * 2 * math.pi]
    m.add(prism(ngon(0.24), 0.0, 0.05 * s, 0), "granite", g, drop=UNDER)
    m.add(loft([[(x, y, z) for x, y in ngon(r)] for z, r in ((0.05 * s, 0.19), (0.08 * s, 0.185), (0.11 * s, 0.12))], smooth=20), "granite", g)
    m.add(lathe([(0.085, 0.10 * s), (0.072, 0.14 * s), (0.072, 0.26 * s), (0.092, 0.285 * s), (0.072, 0.31 * s), (0.09, 0.47 * s)], 7, 50), "granite", g)
    m.add(loft([[(x, y, z) for x, y in ngon(r)] for z, r in ((0.46 * s, 0.10), (0.50 * s, 0.17), (0.53 * s, 0.20), (0.57 * s, 0.20))], smooth=20), "granite", g)
    m.add(prism(ngon(0.105), 0.57 * s, 0.80 * s, 0), "emissive", (0.5, 0.40, 0.26), emit=0.8)
    for x, y in ngon(0.125):
        m.add(box((0.04, 0.04, 0.23 * s), 0), "granite", g, (x, y, 0.685 * s), rot_z(math.degrees(math.atan2(y, x))))
    for a in range(6):
        t = math.radians(a * 60 + 30)
        for z in (0.775,):
            m.add(box((0.02, 0.12, 0.05 * s), 0), "granite", g, (math.cos(t) * 0.108, math.sin(t) * 0.108, z * s), rot_z(a * 60 + 30))
    cap = []
    for z, r, lift in ((0.80, 0.25, 0.045), (0.835, 0.27, 0.05), (0.875, 0.18, 0.012), (0.965, 0.06, 0.0)):
        ring = []
        for i in range(6):
            a, b = i * math.pi / 3, (i + 1) * math.pi / 3
            for u in (0, 0.5):
                p = np.array([math.cos(a), math.sin(a)]) * (1 - u) + np.array([math.cos(b), math.sin(b)]) * u
                ring.append((p[0] * r, p[1] * r, z * s + lift * abs(2 * u - 1) ** 2.2))
        cap.append(ring)
    m.add(loft(cap, smooth=32), "granite", g)
    m.add(lathe([(0.055, 0.955 * s), (0.07, 0.985 * s), (0.048, 1.0 * s), (0.06, 1.05 * s), (0, 1.12 * s)], 7, 55), "granite", g)
    return m.done(0.6, 0.2)


@model
def stone(k, i, big):
    """A granite boulder of about unit radius; six of them, in two weights."""
    m = Model(k)
    m.add(rock([3, 14, 27, 31, 46, 58][i], 13, 0.13, 4 if big else 3, 230 if big else 110), "granite", WHITE)
    return m.done(0.35, 0.5)


def hedge(k, cx, cy, sx, sy, z0, h, tint, seed=0):
    """A clipped hedge whose face is leaves and hollows: returns (points, faces, normals ready for raw)."""
    step = 0.36
    nx, ny, nz = max(2, round(sx / step)), max(2, round(sy / step)), max(3, round(h / step))
    V, idx, F = [], {}, []

    def vid(i, j, q):
        if (i, j, q) not in idx:
            idx[i, j, q] = len(V)
            V.append((i / nx - 0.5, j / ny - 0.5, q / nz))
        return idx[i, j, q]
    for i in range(nx):
        for j in range(ny):
            F.append([vid(i, j, nz), vid(i + 1, j, nz), vid(i + 1, j + 1, nz), vid(i, j + 1, nz)])
    for q in range(nz):
        for i in range(nx):
            F.append([vid(i, 0, q), vid(i + 1, 0, q), vid(i + 1, 0, q + 1), vid(i, 0, q + 1)])
            F.append([vid(i + 1, ny, q), vid(i, ny, q), vid(i, ny, q + 1), vid(i + 1, ny, q + 1)])
        for j in range(ny):
            F.append([vid(nx, j, q), vid(nx, j + 1, q), vid(nx, j + 1, q + 1), vid(nx, j, q + 1)])
            F.append([vid(0, j + 1, q), vid(0, j, q), vid(0, j, q + 1), vid(0, j + 1, q + 1)])
    P = np.array(V) * [sx, sy, h]
    r = 0.14  # shoulders
    half = np.array([sx / 2, sy / 2])
    T = np.full((len(P), 3), 1.0)
    for i, p in enumerate(P):
        o = np.zeros(3)
        for a in (0, 1):
            d = half[a] - abs(p[a])
            if d < 1e-6:
                o[a] = np.sign(p[a])
        if h - p[2] < 1e-6:
            o[2] = 1
        n_ = np.linalg.norm(o)
        if n_ > 1.2:  # an edge or corner: rounded over
            p -= o * r * (1 - 1 / n_) * 1.1
        o = o / max(n_, 1e-9)
        w = Vector((p[0] + cx, p[1] + cy, p[2] + z0))
        d = noise.noise(w * 1.3) * 0.05 + noise.noise(w * 4.1 + Vector((9, 2, 5))) * 0.05
        P[i] = p + o * d
        T[i] = 0.78 + 0.9 * max(-0.25, min(0.35, d * 4.2)) + 0.10 * p[2] / h
    return P + [cx, cy, z0], F, np.asarray(tint) * T


@model
def lily_pad(k):
    """A lotus leaf lying on the water, radius 1: notched, dished, its rim turned up."""
    m = Model(k)
    n = 11
    a = np.radians(np.linspace(9, 351, n))
    V = [(0, 0, 0.0)] + [(math.cos(q) * 0.72, math.sin(q) * 0.72, 0.012) for q in a] + [(math.cos(q) * (1 + 0.03 * math.sin(5 * q)), math.sin(q) * (1 + 0.03 * math.sin(5 * q)), 0.05 + 0.03 * math.sin(3 * q)) for q in a]
    F = [[0, 1 + i, 2 + i] for i in range(n - 1)] + [[1 + i, 1 + n + i, 2 + n + i, 2 + i] for i in range(n - 1)]
    m.add(raw(V, F, 80), "canvas", (0.10, 0.24, 0.07), lump=1)
    return m.done(0)


@model
def lotus(k):
    """An open flower: two whorls of pointed petals round a yellow heart."""
    m = Model(k)
    for w, (n, r, h, t, c) in enumerate(((7, 0.115, 0.07, 55, (0.80, 0.46, 0.58)), (6, 0.075, 0.105, 25, (0.86, 0.60, 0.68)))):
        for i in range(n):
            q = (i + 0.5 * w) / n * 2 * math.pi
            d, s = np.array([math.cos(q), math.sin(q), 0]), np.array([-math.sin(q), math.cos(q), 0])
            P = [d * 0.012, d * r * 0.6 + s * 0.030 + [0, 0, h * 0.35], d * r + [0, 0, h], d * r * 0.6 - s * 0.030 + [0, 0, h * 0.35]]
            m.add(raw([np.asarray(p, float) for p in P] + [np.asarray(p, float) - d * 0.004 for p in P], [[0, 1, 2, 3][::-1], [4, 5, 6, 7]], 60), "canvas", c, lump=1)
    m.add(lathe([(0.018, 0.0), (0.024, 0.035), (0.0, 0.04)], 7, caps=False), "canvas", (0.75, 0.58, 0.12), lump=1)
    return m.done(0.3, 0.06)
