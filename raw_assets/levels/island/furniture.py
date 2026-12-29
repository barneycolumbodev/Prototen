"""The island's furniture and party gear, modelled in Blender (bkit.py). Each function returns a Model at
the origin, facing south (-y); props.py sets them down and owns their colliders."""
import math

import numpy as np

import bkit as B
from bkit import Model, WHITE, box, cushion, lathe, loft, model, prism, raw, rot_x, rot_y, rot_z, sheet, spline, tube

GOLD, BLACK, STEEL = (0.62, 0.52, 0.30), (0.10, 0.10, 0.11), (0.42, 0.43, 0.45)
OAK = (0.5, 0.5, 0.5)
UNDER = lambda p, n: n[2] < -0.8  # noqa: E731
WOODS = {"darkwood": "z", "teakwood": "z", "rosewood": "z", "planks": "z"}

BACK = lambda p, n: n[1] > 0.4  # noqa: E731  what stands against a wall


def wood(m, size, at, mat="darkwood", tint=WHITE, b=0.006, seg=2, R=None, drop=None, **kw):
    """A piece of timber, its grain along its longest side."""
    g = "xyz"[int(np.argmax(size))]
    return m.add(box(size, b, seg), mat, tint, at, R, grain=g, drop=drop, **kw)


def leg(h, s0, s1, foot=0.0, b=0.006):
    """A tapered square leg, s1 at the top, s0 above the foot, the foot kicked out a little."""
    z = [0, 0.03, 0.09, h * 0.55, h]
    s = [s0 + foot, s0 + foot * 0.8, s0, (s0 + s1) / 2, s1]
    rings = [[(-q / 2, -q / 2, a), (q / 2, -q / 2, a), (q / 2, q / 2, a), (-q / 2, q / 2, a)] for a, q in zip(z, s)]
    return loft(rings, smooth=30).bevel(b, 1)


@model
def sofa(k, w, tint, back, accent=(0.18, 0.40, 0.42)):
    m = Model(k)
    wood(m, (w - 0.04, 0.84, 0.10), (0, 0, 0.17), tint=(0.34, 0.28, 0.25), b=0.012, drop=UNDER)
    for sx in (-1, 1):
        for y in (-0.36, 0.36):
            m.add(lathe([(0.018, 0), (0.026, 0.02), (0.034, 0.12)], 8, caps=False), "darkwood", (0.34, 0.28, 0.25), (sx * (w / 2 - 0.12), y, 0))
    a = 0.17
    for sx in (-1, 1):
        m.add(box((a, 0.9, 0.44), 0.055, 3), "canvas", tint, (sx * (w / 2 - a / 2), 0, 0.42), drop=UNDER)
    inner = w - 2 * a
    n = max(1, round(inner / 0.8))
    sw = inner / n
    for i in range(n):
        x = -inner / 2 + sw * (i + 0.5)
        m.add(cushion((sw - 0.008, 0.76, 0.2), 0.45, sag=0.16, seed=i), "canvas", tint, (x, -0.06, 0.345), drop=UNDER)
        if back:
            m.add(cushion((sw - 0.02, 0.48, 0.21), 0.6, seed=i + 7), "canvas", tint, (x, 0.235, 0.66), rot_x(78), drop=lambda p, q: q[1] > 0.75)
    if back:
        m.add(box((inner + 0.04, 0.16, 0.58), 0.05, 3), "canvas", tint, (0, 0.37, 0.49), rot_x(-5), drop=UNDER)
        if w > 1.3:
            for i, (x, t, r) in enumerate(((-inner / 2 + 0.2, accent, 14), (inner / 2 - 0.22, (0.62, 0.52, 0.34), -18))):
                m.add(cushion((0.42, 0.42, 0.15), 0.85, seed=20 + i), "canvas", t, (x, 0.09, 0.62), rot_z(r) @ rot_x(66), drop=lambda p, q: q[1] > 0.8)
    return m.done(0.6, 0.3)


@model
def table(k, w, d, h, mat, tint, leg_, top):
    m = Model(k)
    stone = mat.startswith("marble")
    if mat == "teak":
        mat = "teakwood"
    if stone:
        m.add(box((w, d, 0.035), 0.008, 2), mat, tint, (0, 0, h - 0.0175))
        m.add(box((w - 0.1, d - 0.1, 0.03), 0), "brass", GOLD, (0, 0, h - 0.05))
        lm, lt = "brass", GOLD
    else:
        if mat == "teakwood":
            n = max(3, round(d / 0.14))
            for i in range(n):
                wood(m, (w, d / n - 0.006, top * 0.8), (0, -d / 2 + d * (i + 0.5) / n, h - top * 0.4), mat, tuple(q * (0.93 + 0.14 * ((i * 7) % 5) / 4) for q in tint), b=0.004)
        else:
            wood(m, (w, d, top * 0.75), (0, 0, h - top * 0.375), mat, tint, b=0.012, seg=3)
        ap = min(0.10, h * 0.2)
        for s in (-1, 1):
            wood(m, (w - 0.14, 0.022, ap), (0, s * (d / 2 - 0.06), h - top - ap / 2), mat, tint, b=0.003, seg=1)
            wood(m, (0.022, d - 0.14, ap), (s * (w / 2 - 0.06), 0, h - top - ap / 2), mat, tint, b=0.003, seg=1)
        lm, lt = mat, tint
    q = min(leg_, 0.07)
    for sx in (-1, 1):
        for sy in (-1, 1):
            if stone:
                m.add(box((0.03, 0.03, h - 0.06), 0.003, 1), lm, lt, (sx * (w / 2 - 0.08), sy * (d / 2 - 0.08), (h - 0.06) / 2))
            else:
                m.add(leg(h - top * 0.7, q * 0.62, q, 0.014), lm, lt, (sx * (w / 2 - q * 0.8), sy * (d / 2 - q * 0.8), 0), grain="z")
    if h > 0.6 and not stone:
        for s in (-1, 1):
            wood(m, (0.024, d - 0.1, 0.03), (s * (w / 2 - q * 0.8), 0, 0.16), mat, tint, b=0.004, seg=1)
        wood(m, (w - 0.1, 0.024, 0.03), (0, 0, 0.16), mat, tint, b=0.004, seg=1)
    if stone:
        for s in (-1, 1):
            m.add(box((w - 0.16, 0.02, 0.02), 0), lm, lt, (0, s * (d / 2 - 0.08), 0.08))
    return m.done(0.55, 0.3)


@model
def chair(k, tint, seat):
    """An official's hat chair: a bowed crest rail that oversails its posts, a curved splat, a footrest."""
    m = Model(k)
    mat = "darkwood"
    for a in (((-0.23, -0.21), (0.23, -0.21)), ((-0.23, 0.21), (0.23, 0.21))):
        wood(m, (0.46, 0.05, 0.05), (0, a[0][1], 0.45), mat, tint, b=0.008, seg=1)
    for s in (-1, 1):
        wood(m, (0.05, 0.42, 0.05), (s * 0.21, 0, 0.45), mat, tint, b=0.008, seg=1)
    m.add(cushion((0.43, 0.41, 0.07), 0.6), "canvas", seat, (0, -0.005, 0.483), drop=UNDER)
    for s in (-1, 1):
        m.add(tube([(s * 0.215, -0.205, 0), (s * 0.21, -0.205, 0.45)], [0.021, 0.024], 6), mat, tint, grain=None)
        m.add(tube([(s * 0.215, 0.215, 0), (s * 0.21, 0.21, 0.45), (s * 0.205, 0.225, 0.72), (s * 0.20, 0.275, 1.05)], [0.021, 0.024, 0.021, 0.019], 6, smooth_path=2), mat, tint)
        m.add(tube([(s * 0.213, -0.2, 0.17), (s * 0.213, 0.21, 0.17)], 0.013, 5), mat, tint)
        wood(m, (0.40, 0.018, 0.045), (0, s * 0.205, 0.405), mat, tint, b=0.003, seg=1)
    m.add(box((0.42, 0.035, 0.022), 0.004, 1), mat, tint, (0, -0.21, 0.12))
    m.add(tube([(0.21, 0.212, 0.24), (-0.21, 0.212, 0.24)], 0.012, 5), mat, tint)
    m.add(tube([(-0.29, 0.262, 1.045), (-0.20, 0.277, 1.06), (-0.09, 0.30, 1.085), (0.09, 0.30, 1.085), (0.20, 0.277, 1.06), (0.29, 0.262, 1.045)], [0.017, 0.024, 0.027, 0.027, 0.024, 0.017], 6), mat, tint)
    z = np.linspace(0.47, 1.075, 6)
    y = 0.213 + 0.03 * np.sin((z - 0.47) / 0.6 * math.pi * 1.2) + 0.085 * ((z - 0.47) / 0.6) ** 2
    m.add(loft([[(-0.08, yy - 0.007, zz), (0.08, yy - 0.007, zz), (0.08, yy + 0.007, zz), (-0.08, yy + 0.007, zz)] for yy, zz in zip(y, z)]), mat, tint, grain="z")
    return m.done(0.5, 0.25)


@model
def stool(k, h, tint, seat):
    m = Model(k)
    if tint[0] > 0.45 and tint[2] > 0.33:  # timber: the beach bar's
        for i in range(4):
            a = math.pi / 4 + i * math.pi / 2
            c, s = math.cos(a), math.sin(a)
            m.add(tube([(c * 0.21, s * 0.21, 0), (c * 0.14, s * 0.14, h - 0.07)], [0.017, 0.02], 6), "teakwood", tint)
        for z, r in ((0.24, 0.187), (0.42, 0.168)):
            m.add(tube([(math.cos(a) * r, math.sin(a) * r, z) for a in np.linspace(0, 2 * math.pi, 5)[:-1] + math.pi / 4], 0.011, 5, closed=True), "teakwood", tint)
    else:
        m.add(lathe([(0.20, 0), (0.205, 0.008), (0.19, 0.018), (0.05, 0.034), (0.024, 0.06), (0.024, h - 0.1), (0.06, h - 0.085)], 16, caps=False), "brass", tint)
        m.add(tube([(math.cos(a) * 0.15, math.sin(a) * 0.15, 0.27) for a in np.linspace(0, 2 * math.pi, 15)[:-1]], 0.009, 5, closed=True), "brass", tint)
        for a in (0, 2.09, 4.19):
            m.add(tube([(0, 0, 0.27), (math.cos(a) * 0.15, math.sin(a) * 0.15, 0.27)], 0.007, 5), "brass", tint)
    m.add(lathe([(0.15, h - 0.085), (0.185, h - 0.075), (0.195, h - 0.045), (0.187, h - 0.014), (0.15, h - 0.001), (0.0, h - 0.006)], 16, 60, caps=False), "canvas", seat)
    return m.done(0.45, 0.25)


def _folded(w, d, amp, n, seed, nx=11, ny=5):
    """A cloth hanging in folds from z = 0 to -d: points (nx+1, ny+1, 3)."""
    r = np.random.default_rng(seed)
    p = r.uniform(0, 6.28, 3)
    P = np.zeros((nx + 1, ny + 1, 3))
    for i in range(nx + 1):
        u = i / nx
        for j in range(ny + 1):
            v = j / ny
            a = amp * (0.45 + 0.55 * v)
            P[i, j] = ((u - 0.5) * w * (1 - 0.06 * v), a * math.sin(u * n * 6.283 + p[0] + 0.4 * math.sin(v * 2 + p[1])) + 0.3 * a * math.sin(u * n * 14 + p[2] + v), -v * d)
    return P


@model
def bed(k, tint, throw, w, canopy):
    m = Model(k)
    tk = (0.5, 0.44, 0.38)
    wood(m, (w + 0.14, 2.22, 0.12), (0, 0, 0.24), tint=tk, b=0.015)
    wood(m, (w + 0.02, 2.1, 0.12), (0, 0, 0.12), tint=(0.36, 0.32, 0.28), b=0, drop=UNDER)
    for sx in (-1, 1):
        for sy in (-1, 1):
            m.add(leg(0.2, 0.07, 0.09, 0.02), "darkwood", tk, (sx * (w / 2 - 0.02), sy * 1.02, 0), grain="z")
    # the headboard: a frame with an open fret in it
    H = 1.42
    for s in (-1, 1):
        wood(m, (0.07, 0.07, H), (s * (w / 2 + 0.10), 1.13, H / 2), tint=tk, b=0.01)
    for z, t in ((0.62, 0.06), (H - 0.03, 0.08)):
        wood(m, (w + 0.2, 0.055, t), (0, 1.13, z), tint=tk, b=0.012)
    m.add(box((w + 0.14, 0.016, 0.62), 0), "silk", (0.42, 0.36, 0.26), (0, 1.145, 1.0))
    for i in range(1, 8):
        x = (-0.5 + i / 8) * (w + 0.12)
        wood(m, (0.022, 0.03, 0.74), (x, 1.12, 1.01), tint=tk, b=0.003, seg=1)
    for z in (0.82, 1.2):
        wood(m, (w + 0.12, 0.028, 0.022), (0, 1.12, z), tint=tk, b=0.003, seg=1)
    m.add(box((w, 2.06, 0.26), 0.07, 3), "canvas", tint, (0, -0.02, 0.43), drop=UNDER)
    # the quilt was dropped on it, and somebody has pulled it half off
    mat_ = B.solid_of((w, 2.06, 0.26), (0, -0.02, 0.43), 0.07)
    base = B.solid_of((w + 0.14, 2.22, 0.12), (0, 0, 0.24))
    P = B.cloth(10, 9, w + 0.62, 1.42, lambda u, v: ((u - 0.5) * (w + 0.62), -1.12 + v * 1.42 + 0.10 * u, 0.64 + 0.02 * math.sin(u * 9) * math.sin(v * 7)), solids=[mat_, base], frames=34, bend=1.4, thick=0.014)
    m.add(sheet(P, 0.0), "canvas", tuple(q * 0.97 for q in tint))
    P = B.cloth(10, 3, w + 0.42, 0.62, lambda u, v: ((u - 0.5) * (w + 0.42), -0.95 + v * 0.62 - 0.12 * u, 0.70 + 0.02 * math.sin(u * 11)), solids=[B.solid_of((w + 0.05, 2.1, 0.30), (0, -0.02, 0.435), 0.08), base], frames=30, bend=0.6, thick=0.014)
    m.add(sheet(P, 0.0), "canvas", throw)
    for i, (x, y, z, r, t) in enumerate(((-w * 0.24, 0.80, 0.68, 8, tint), (w * 0.25, 0.78, 0.67, -5, tint), (-w * 0.2, 0.58, 0.70, -14, throw), (w * 0.17, 0.45, 0.63, 32, (0.62, 0.52, 0.34)))):
        s = (w * 0.40, 0.46, 0.18) if i < 2 else (0.42, 0.40, 0.15)
        m.add(cushion(s, 0.75, sag=0.12, seed=i + 3), "canvas", t, (x, y, z), rot_z(r) @ rot_x(24 if i < 2 else 34), drop=UNDER)
    if canopy:
        for sx in (-1, 1):
            for sy in (-1, 1):
                m.add(lathe([(0.042, 0.2), (0.042, 0.55), (0.03, 0.6), (0.045, 0.66), (0.028, 0.72), (0.026, 2.2)], 7, caps=False), "darkwood", tk, (sx * (w / 2 + 0.05), sy * 1.08, 0))
                P = _folded(0.5, 1.95, 0.05, 2.2, int(sx * 3 + sy + 9), 8, 3)
                P[..., 0] *= np.linspace(1, 0.55, 4)[None] + 0.35 * np.abs(np.linspace(-1, 1, 4))[None] ** 3
                m.add(sheet(P, 0.012), "canvas", (0.92, 0.90, 0.84), (sx * (w / 2 - 0.16), sy * 1.08, 2.19))
            wood(m, (0.05, 2.2, 0.055), (sx * (w / 2 + 0.05), 0, 2.22), tint=tk, b=0.006)
        for sy in (-1, 1):
            wood(m, (w + 0.1, 0.05, 0.055), (0, sy * 1.08, 2.22), tint=tk, b=0.006)
        n, q = 4, 6
        P = np.array([[((i / n - 0.5) * (w + 0.1), (j / q - 0.5) * 2.16, 2.245 - 0.10 * math.sin(i / n * math.pi) * abs(math.sin(j / q * 3 * math.pi)) - 0.02) for j in range(q + 1)] for i in range(n + 1)])
        m.add(sheet(P, 0.01), "canvas", (0.92, 0.90, 0.84))
    return m.done(0.55, 0.3)


@model
def bottle(k, kind, plain=False):
    """champagne, whisky, clear spirits, beer; plain: one of a shelf of them"""
    m = Model(k)
    prof = [[(0.0, 0.003), (0.034, 0), (0.042, 0.012), (0.043, 0.13), (0.036, 0.19), (0.018, 0.245), (0.0145, 0.30), (0.017, 0.305), (0.017, 0.318), (0.0, 0.32)],
            [(0.0, 0.003), (0.036, 0), (0.04, 0.008), (0.04, 0.15), (0.034, 0.175), (0.0145, 0.198), (0.0145, 0.225), (0.019, 0.228), (0.019, 0.255), (0.0, 0.257)],
            [(0.0, 0.003), (0.032, 0), (0.036, 0.008), (0.036, 0.185), (0.03, 0.21), (0.0145, 0.235), (0.0145, 0.275), (0.017, 0.278), (0.017, 0.298), (0.0, 0.30)],
            [(0.0, 0.003), (0.028, 0), (0.0305, 0.008), (0.0305, 0.12), (0.024, 0.15), (0.0135, 0.18), (0.0125, 0.222), (0.014, 0.224), (0.014, 0.232), (0.0, 0.234)]][kind]
    glass = [(0.05, 0.13, 0.07), (0.42, 0.21, 0.05), (0.62, 0.66, 0.64), (0.22, 0.08, 0.03)][kind]
    cap = [GOLD, BLACK, (0.5, 0.09, 0.07), GOLD][kind]
    if plain:
        m.add(lathe([prof[1], prof[-7], prof[-6], prof[-5]], 6, 65, caps=False), "plastic", glass, lump="b", drop=BACK)
        m.add(lathe([prof[-5], (prof[-2][0], prof[-2][1])], 5, 65), "plastic", cap, lump="b", drop=lambda p, q: q[2] < -0.5 or q[1] > 0.4)
        m.add(lathe([(prof[2][0] + 0.002, 0.035), (prof[2][0] + 0.002, 0.10)], 6, 65, caps=False), "canvas", [(0.95, 0.9, 0.74), (0.12, 0.12, 0.13), (0.9, 0.9, 0.9), (0.85, 0.75, 0.4)][kind], lump="b", drop=BACK)
        return m.done(0.0)
    m.add(lathe(prof[:-3], 9, 50, caps=False), "plastic", glass)
    m.add(lathe(prof[-4:], 8, 40, caps=False), "brass" if cap == GOLD else "plastic", cap)
    r, z0, z1 = prof[2][0] + 0.0012, 0.035, 0.10
    m.add(lathe([(r, z0), (r, z1)], 9, caps=False), "canvas", [(0.95, 0.9, 0.74), (0.12, 0.12, 0.13), (0.9, 0.9, 0.9), (0.85, 0.75, 0.4)][kind])
    return m.done(0.0)


@model
def glassware(k, kind):
    m = Model(k)
    if kind == 0:  # tumbler
        m.add(lathe([(0.0, 0.004), (0.036, 0), (0.04, 0.085), (0.037, 0.085), (0.033, 0.016), (0.0, 0.016)], 9, caps=False), "glass", (0.9, 1.1, 1.2))
    elif kind == 1:  # flute
        m.add(lathe([(0.03, 0), (0.006, 0.008), (0.004, 0.08), (0.02, 0.11), (0.024, 0.16), (0.02, 0.205), (0.017, 0.205), (0.0, 0.11)], 8, caps=False), "glass", (0.9, 1.1, 1.2))
    else:  # ashtray with butts in it
        m.add(lathe([(0.0, 0.003), (0.06, 0), (0.07, 0.03), (0.062, 0.031), (0.05, 0.008), (0.0, 0.008)], 12, caps=False), "marble_dark", WHITE)
        for a, l in ((0.4, 0.04), (2.2, 0.034), (4.0, 0.045)):
            m.add(tube([(math.cos(a) * 0.01, math.sin(a) * 0.01, 0.014), (math.cos(a) * l, math.sin(a) * l, 0.02)], 0.004, 5), "canvas", (0.9, 0.86, 0.76))
    return m.done(0.0)


@model
def shelf(k, w, h, rows, what, d, tint, seed):
    m = Model(k)
    r = np.random.default_rng(seed)
    wood(m, (w, 0.02, h), (0, d / 2, h / 2), tint=(0.30, 0.25, 0.22), b=0)
    for s in (-1, 1):
        wood(m, (0.035, d, h), (s * (w / 2 - 0.0175), 0, h / 2), tint=tint, b=0.004, seg=1)
    step = (h - 0.12) / rows
    for i in range(rows + 1):
        wood(m, (w - 0.05, d - 0.01, 0.028), (0, 0, 0.07 + step * i), tint=tint, b=0.003, seg=1)
    wood(m, (w + 0.05, d + 0.04, 0.05), (0, 0, h), tint=tint, b=0.012)
    wood(m, (w - 0.04, 0.02, 0.06), (0, -d / 2 + 0.03, 0.03), tint=tint, b=0)
    for i in range(rows):
        z = 0.084 + step * i
        x = -w / 2 + 0.05
        if what == "books":
            while x < w / 2 - 0.09:
                if r.random() < 0.10:  # a gap, or a thing standing in it
                    g = r.uniform(0.1, 0.22)
                    if g > 0.14 and x + g < w / 2 - 0.05:
                        m.add(lathe([(0.03, 0), (0.05, 0.03), (0.055, 0.08), (0.025, 0.13), (0.03, 0.16)], 8, caps=False), "lacquer" if r.random() < 0.4 else "marble", [(0.4, 0.4, 0.4), (0.15, 0.3, 0.42)][r.integers(2)], (x + g / 2, 0, z))
                    x += g
                    continue
                t = r.uniform(0.022, 0.052)
                bh, bd = min(step * 0.86, r.uniform(0.19, 0.30)), r.uniform(0.15, 0.22)
                c = [(0.34, 0.08, 0.07), (0.08, 0.15, 0.24), (0.48, 0.38, 0.2), (0.11, 0.2, 0.13), (0.62, 0.58, 0.5), (0.2, 0.12, 0.09), (0.08, 0.08, 0.09)][r.integers(7)]
                lean = r.random() < 0.06
                m.add(box((t * 0.94, bd, bh), 0), "canvas", tuple(q * r.uniform(0.8, 1.15) for q in c), (x + t / 2 + (0.03 if lean else 0), -0.02, z + bh / 2), rot_y(12) if lean else None, drop=lambda p, q: q[1] > 0.5 or q[2] < -0.5, lump="r%d" % i)
                if bh > 0.27:
                    m.add(box((t * 0.95, 0.003, 0.02), 0), "brass", GOLD, (x + t / 2 + (0.03 if lean else 0), -0.02 - bd / 2, z + bh * 0.78), drop=lambda p, q: q[1] > -0.5, lump="r%d" % i)
                x += t + (0.05 if lean else 0)
        else:
            m.add(raw([(-w / 2 + 0.04, d / 2 - 0.02, z), (w / 2 - 0.04, d / 2 - 0.02, z), (w / 2 - 0.04, d / 2 - 0.02, z + step - 0.04), (-w / 2 + 0.04, d / 2 - 0.02, z + step - 0.04)], [[0, 1, 2, 3]]), "glass", (1.2, 1.3, 1.4))
            while x < w / 2 - 0.1:
                kd = int(r.integers(4))
                if r.random() > 0.12:
                    b = bottle(k, kd, True)
                    for p in b.parts:
                        m.parts.append(_part(p, (x + 0.045, -0.03 + r.uniform(-0.03, 0.03), z), min(1.0, (step - 0.05) / 0.32), lump="r%d" % i))
                x += r.uniform(0.085, 0.13)
    return m.done(0.6, 0.22)


def _part(p, at, s=1.0, R=None, lump=None):
    """A finished part put back into a model under construction."""
    F = p["F"]
    li = np.array([i for f in F for i in f], np.int64)
    ct = np.array([len(f) for f in F])
    st = np.concatenate([[0], np.cumsum(ct)[:-1]])
    R = np.eye(3) if R is None else R
    V = (p["V"] * s) @ R.T + np.asarray(at, float)
    N = p["N"][li] @ R.T
    return dict(V=V, li=li, st=st, ct=ct, N=N, uv=np.concatenate(p["U"]), fn=np.zeros((len(F), 3)), keep=np.ones(len(F), bool), mat=p["mat"], tint=p["tint"], emit=p["emit"], lm=p["lm"], atlas=p["atlas"], group=p["group"], lump=lump)


@model
def desk(k, w):
    m = Model(k)
    t, d = (0.55, 0.55, 0.55), (0.42, 0.42, 0.42)
    wood(m, (w, 0.95, 0.045), (0, 0, 0.7625), "rosewood", t, b=0.014, seg=3)
    m.add(box((w - 0.22, 0.73, 0.004), 0), "canvas", (0.07, 0.16, 0.12), (0, 0, 0.7865))
    wood(m, (w - 0.06, 0.87, 0.03), (0, 0, 0.727), "rosewood", d, b=0.006)
    for s in (-1, 1):
        x = s * (w / 2 - 0.30)
        wood(m, (0.5, 0.82, 0.64), (x, 0, 0.39), "rosewood", d, b=0.006)
        wood(m, (0.54, 0.86, 0.07), (x, 0, 0.035), "rosewood", d, b=0.012)
        for i, (z, h) in enumerate(((0.61, 0.14), (0.44, 0.16), (0.21, 0.26))):
            for f in (-1, 1):
                wood(m, (0.43, 0.018, h), (x, f * 0.412, z), "rosewood", t, b=0.007)
                m.add(tube([(x - 0.05, f * 0.424, z + 0.012), (x - 0.045, f * 0.445, z - 0.008), (x + 0.045, f * 0.445, z - 0.008), (x + 0.05, f * 0.424, z + 0.012)], 0.0045, 5), "brass", GOLD)
    wood(m, (w - 1.05, 0.03, 0.44), (0, 0.38, 0.49), "rosewood", d, b=0.004)
    return m.done(0.55, 0.3)


@model
def lamp(k, h, emit):
    m = Model(k)
    m.add(lathe([(0.15, 0), (0.155, 0.012), (0.14, 0.022), (0.04, 0.036), (0.012, 0.06), (0.012, h * 0.5), (0.022, h * 0.5 + 0.012), (0.022, h * 0.5 + 0.03), (0.011, h * 0.5 + 0.045), (0.011, h - 0.06)], 12, caps=False), "brass", GOLD)
    r = [(0.215, h - 0.32), (0.20, h - 0.27), (0.145, h - 0.02), (0.14, h)]
    m.add(lathe([r[0], r[1], r[2]], 24, 30, flutes=12, depth=0.05, caps=False), "emissive", (0.52, 0.43, 0.30), emit=emit)
    for a, b in (r[0], r[-1]):
        m.add(lathe([(a * 1.01, b - 0.008), (a * 1.01, b + 0.008)], 16, caps=False), "brass", GOLD)
    m.add(tube([(0.05, 0, h - 0.34), (0.05, 0, h - 0.52)], 0.003, 4), "brass", GOLD)
    m.add(lathe([(0.0, 0), (0.008, 0.006), (0.0, 0.018)], 6, caps=False), "brass", GOLD, (0.05, 0, h - 0.535))
    return m.done(0.0)


@model
def pendant(k, r, h, tint, emit, red):
    m = Model(k)
    if red:  # a silk lantern on wire ribs, tassel under it
        z = np.linspace(0.06, 0.94, 6)
        prof = [(r * (0.26 + 0.74 * math.sin(q * math.pi) ** 0.62), h * q) for q in z]
        m.add(lathe(prof, 24, 24, flutes=12, depth=0.07, caps=False), "emissive", tint, emit=emit)
        for q in (0.06, 0.94):
            a = r * (0.26 + 0.74 * math.sin(q * math.pi) ** 0.62)
            m.add(lathe([(a * 0.7, h * q - 0.02), (a * 1.06, h * q - 0.014), (a * 1.06, h * q + 0.014), (a * 0.7, h * q + 0.02)], 16), "brass", GOLD)
        m.add(lathe([(0.004, -0.20), (0.022, -0.19), (0.016, -0.02), (0.024, 0.0), (0.012, 0.02), (0.012, h * 0.1)], 7, caps=False), "canvas", (0.55, 0.10, 0.07))
        m.add(lathe([(0.03, h * 0.9), (0.02, h), (0.02, h + 0.03)], 8, caps=False), "brass", GOLD)
    else:  # a pleated drum with a bowl of light in it
        prof = [(r * 0.97, h * 0.08), (r, h * 0.16), (r * 0.94, h * 0.62), (r * 0.80, h * 0.86)]
        m.add(lathe([prof[0], prof[1], prof[3]], 28, 24, flutes=14, depth=0.05, caps=False), "emissive", tint, emit=emit)
        m.add(lathe([(0.0, h * 0.02), (r * 0.55, h * 0.03), (r * 0.9, h * 0.10)], 18, 60, caps=False), "emissive", tuple(min(1.0, q * 1.12) for q in tint), emit=emit * 1.15, R=None)
        m.parts[-1]["N"] *= -1
        p = m.parts[-1]
        for s, c in zip(p["st"], p["ct"]):  # it faces down
            p["li"][s:s + c] = p["li"][s:s + c][::-1]
            p["uv"][s:s + c] = p["uv"][s:s + c][::-1]
            p["N"][s:s + c] = p["N"][s:s + c][::-1]
        for q, z in ((r * 1.005, h * 0.10), (r * 0.815, h * 0.86)):
            m.add(lathe([(q * 0.985, z - 0.012), (q * 1.012, z - 0.009), (q * 1.012, z + 0.009), (q * 0.985, z + 0.012)], 24, caps=False), "brass", GOLD)
        for a in (0.3, 2.4, 4.5):
            m.add(tube([(math.cos(a) * r * 0.80, math.sin(a) * r * 0.80, h * 0.86), (0, 0, h)], 0.005, 4), "brass", GOLD)
        m.add(lathe([(0.0, h * 0.86), (r * 0.79, h * 0.865)], 18, caps=False), "emissive", tuple(q * 0.6 for q in tint), emit=emit * 0.4)
    m.add(lathe([(0.03, h - 0.01), (0.022, h + 0.02), (0.012, h + 0.05)], 8, caps=False), "brass", GOLD)
    return m.done(0.0)


@model
def counter(k, w, d, h, top, body, tint):
    m = Model(k)
    if top == "teak":
        n = max(2, round((d + 0.08) / 0.16))
        for i in range(n):
            wood(m, (w + 0.08, (d + 0.08) / n - 0.004, 0.05), (0, -(d + 0.08) / 2 + (d + 0.08) * (i + 0.5) / n, h - 0.025), "teakwood", (0.5, 0.46, 0.42), b=0.006)
    else:
        m.add(box((w + 0.08, d + 0.08, 0.045), 0.012, 3), top, WHITE, (0, 0, h - 0.0225))
    bh = h - 0.05
    if body in ("stonewall", "stucco"):
        m.add(box((w, d, bh), 0.012, 2), body, tint, (0, 0, bh / 2), drop=UNDER)
        m.add(box((w + 0.03, d + 0.03, 0.09), 0.01, 1), "travertine" if body == "stonewall" else "marble_dark", WHITE, (0, 0, 0.045), drop=UNDER)
    else:
        mt = {"teak": "teakwood"}.get(body, body)
        inner = tuple(q * 0.78 for q in tint)
        wood(m, (w - 0.02, d - 0.02, bh), (0, 0, bh / 2), mt, inner, b=0, drop=UNDER)
        n = max(1, round(w / 0.62))
        for f in (-1, 1):
            y = f * d / 2
            for z, t in ((0.06, 0.12), (bh - 0.05, 0.10)):
                wood(m, (w, 0.03, t), (0, y - f * 0.012, z), mt, tint, b=0.005, seg=1)
            for i in range(n + 1):
                x = -w / 2 + 0.035 + (w - 0.07) * i / n
                wood(m, (0.07, 0.03, bh), (x, y - f * 0.013, bh / 2), mt, tint, b=0.005, seg=1)
            for i in range(n):
                x = -w / 2 + 0.035 + (w - 0.07) * (i + 0.5) / n
                wood(m, ((w - 0.07) / n - 0.16, 0.022, bh - 0.32), (x, y - f * 0.008, bh / 2 - 0.0), mt, tint, b=0.01, seg=1)
        for s in (-1, 1):
            wood(m, (0.03, d, bh), (s * (w / 2 - 0.012), 0, bh / 2), mt, tint, b=0.005, seg=1)
    if h > 1.0:
        m.add(tube([(-w / 2 + 0.05, -d / 2 - 0.09, 0.17), (w / 2 - 0.05, -d / 2 - 0.09, 0.17)], 0.02, 8), "brass", GOLD)
        for i in range(max(2, round(w / 1.1))):
            x = -w / 2 + 0.2 + (w - 0.4) * i / max(1, max(2, round(w / 1.1)) - 1)
            m.add(tube([(x, -d / 2, 0.21), (x, -d / 2 - 0.09, 0.17)], 0.012, 6), "brass", GOLD)
    return m.done(0.6, 0.3)


@model
def piano(k):
    m = Model(k)
    blk = (0.03, 0.025, 0.03)
    out = [(-0.76, -0.92), (-0.74, -0.95), (0.74, -0.95), (0.76, -0.92), (0.76, -0.2), (0.70, 0.12), (0.55, 0.40), (0.34, 0.62), (0.20, 0.86), (0.06, 1.08), (-0.18, 1.20), (-0.44, 1.18), (-0.66, 1.06), (-0.76, 0.86)]
    m.add(prism(out, 0.62, 0.975, 0.008), "lacquer", blk)
    inner = [(x * 0.95, y * 0.95 + 0.02) for x, y in out]
    m.add(prism(inner, 0.976, 0.98), "brass", (0.5, 0.40, 0.22))
    for i in range(7):
        a, b = (-0.6 + i * 0.17, -0.7), (-0.62 + i * 0.10, 0.98 - i * 0.12)
        m.add(tube([(*a, 0.992), (*b, 0.992)], 0.009, 4), "brass", GOLD)
    wood(m, (1.4, 0.05, 0.02), (0, -0.62, 0.995), "lacquer", (0.10, 0.03, 0.03), b=0.004)
    m.add(box((1.50, 0.30, 0.10), 0.012, 2), "lacquer", blk, (0, -1.02, 0.72))
    for s in (-1, 1):
        m.add(box((0.10, 0.28, 0.13), 0.02, 2), "lacquer", blk, (s * 0.70, -1.03, 0.81))
    m.add(raw([(-0.64, -1.15, 0.803), (0.64, -1.15, 0.803), (0.64, -0.98, 0.803), (-0.64, -0.98, 0.803)], [[0, 1, 2, 3]]), "atlas", WHITE, rect="keys")
    for i in range(36):
        if i % 7 not in (2, 6):
            m.add(box((0.012, 0.095, 0.012), 0), "lacquer", blk, (-0.64 + (i + 1) * 0.03555, -1.03, 0.808), drop=UNDER)
    m.add(box((1.30, 0.018, 0.12), 0.004, 1), "lacquer", blk, (0, -0.955, 0.86), rot_x(-14))
    # music desk, a sheet left on it
    m.add(box((0.72, 0.014, 0.26), 0.005, 1), "lacquer", blk, (0, -0.60, 1.10), rot_x(-18))
    m.add(box((0.44, 0.004, 0.22), 0), "atlas", WHITE, (0.02, -0.612, 1.11), rot_x(-18), rect="ledger")
    # the lid on its prop
    lid = prism([(x + 0.76, y) for x, y in out if y > -0.6] + [], 0.0, 0.02, 0.004)
    m.add(lid, "lacquer", blk, (-0.76, 0, 0.985), rot_y(-34))
    m.add(tube([(0.66, 0.05, 0.98), (0.40, 0.05, 1.74)], 0.011, 6), "brass", GOLD)
    for x, y in ((-0.62, -0.78), (0.62, -0.78), (-0.28, 0.86)):
        m.add(lathe([(0.03, 0.05), (0.036, 0.08), (0.03, 0.10), (0.048, 0.30), (0.062, 0.52), (0.045, 0.56), (0.075, 0.60), (0.075, 0.63)], 10, caps=False), "lacquer", blk, (x, y, 0))
        m.add(lathe([(0.0, 0), (0.024, 0.006), (0.028, 0.026), (0.022, 0.05), (0.0, 0.055)], 8, caps=False), "brass", GOLD, (x, y, 0))
    for s in (-1, 1):
        m.add(tube([(s * 0.05, -0.72, 0.62), (s * 0.075, -0.72, 0.35), (s * 0.04, -0.72, 0.12)], 0.011, 6, smooth_path=2), "lacquer", blk)
    m.add(box((0.26, 0.12, 0.05), 0.01, 1), "lacquer", blk, (0, -0.73, 0.10))
    for x in (-0.07, 0, 0.07):
        m.add(box((0.022, 0.12, 0.01), 0.004, 1), "brass", GOLD, (x, -0.83, 0.075))
    m.add(cushion((0.92, 0.36, 0.11), 0.5), "canvas", BLACK, (0, -1.62, 0.475))
    m.add(box((0.90, 0.34, 0.06), 0.008, 1), "lacquer", blk, (0, -1.62, 0.41))
    for sx in (-1, 1):
        for sy in (-1, 1):
            m.add(leg(0.39, 0.03, 0.045), "lacquer", blk, (sx * 0.41, -1.62 + sy * 0.13, 0))
    return m.done(0.55, 0.35)


# ====================================================================== the party

@model
def lounger(k, up, towel, linen):
    m = Model(k)
    tk = (0.5, 0.46, 0.42)
    mt = "teakwood"
    for s in (-1, 1):
        wood(m, (0.045, 1.95, 0.07), (s * 0.325, 0.02, 0.255), mt, tk, b=0.01, seg=1)
        for y in (-0.82, 0.72):
            m.add(leg(0.23, 0.045, 0.06, 0.008), mt, tk, (s * 0.325, y, 0), grain="z")
        m.add(lathe([(0.0, -0.02), (0.078, -0.016), (0.078, 0.016), (0.0, 0.02)], 7, caps=False), mt, tk, (s * 0.372, 0.72, 0.08), rot_y(90))
    for i in range(3):
        wood(m, (0.62, 0.075, 0.02), (0, -0.90 + i * 0.095, 0.292), mt, tk, b=0)
    m.add(box((0.61, 1.0, 0.012), 0), mt, tuple(q * 0.6 for q in tk), (0, -0.15, 0.283))
    R = rot_x(up)
    c, s = math.cos(math.radians(up)), math.sin(math.radians(up))
    hy, hz = 0.24, 0.285
    P = lambda a, b: (0, hy + a * c - b * s, hz + a * s + b * c)  # noqa: E731
    for q in (-1, 1):
        v = P(0.37, 0)
        wood(m, (0.04, 0.76, 0.04), (q * 0.28, v[1], v[2]), mt, tk, b=0, R=R)
        m.add(tube([(q * 0.28, P(0.5, 0)[1], P(0.5, 0)[2]), (q * 0.28, 0.86, 0.25)], 0.012, 5), mt, tk)
    for i in range(3):
        v = P(0.52 + i * 0.095, 0.022)
        wood(m, (0.62, 0.075, 0.02), (0, v[1], v[2]), mt, tk, b=0, R=R)
    m.add(cushion((0.61, 0.62, 0.085), 0.42, seed=1), "canvas", linen, (0, -0.60, 0.335), drop=UNDER)
    m.add(cushion((0.61, 0.52, 0.085), 0.42, seed=2), "canvas", linen, (0, -0.02, 0.335), drop=UNDER)
    v = P(0.35, 0.045)
    m.add(cushion((0.61, 0.68, 0.085), 0.42, seed=3), "canvas", linen, (0, v[1], v[2]), R, drop=lambda p, n: n @ R[:, 2] < -0.7)
    v = P(0.60, 0.12)
    m.add(tube([(-0.26, v[1], v[2]), (-0.23, v[1], v[2]), (0.23, v[1], v[2]), (0.26, v[1], v[2])], [0.03, 0.06, 0.06, 0.03], 9), "canvas", (0.18, 0.40, 0.42), grain=None)
    if towel:
        sol = B.solid_of((0.61, 1.16, 0.09), (0, -0.31, 0.335), 0.03), B.solid_of((0.70, 1.95, 0.07), (0, 0.02, 0.255), 0.01)
        P2 = B.cloth(7, 8, 0.86, 1.0, lambda u, w: ((u - 0.5) * 0.86 + 0.10 + 0.05 * w, -0.92 + w * 1.0, 0.41 + 0.012 * math.sin(u * 8 + w * 5)), solids=sol, frames=26, bend=0.4, thick=0.01)
        m.add(sheet(P2, 0.0), "atlas", WHITE, rect="towel")
    return m.done(0.55, 0.25)


@model
def parasol(k, r, h, tint, tint2):
    m = Model(k)
    tk = (0.5, 0.46, 0.42)
    m.add(tube([(0, 0, 0.08), (0, 0, h + 0.02)], 0.026, 9), "teakwood", tk)
    m.add(lathe([(0.27, 0), (0.275, 0.05), (0.25, 0.075), (0.07, 0.09), (0.05, 0.24), (0.034, 0.26)], 16, caps=False), "granite", (0.55, 0.54, 0.52))
    m.add(lathe([(0.03, h - 0.02), (0.034, h + 0.02), (0.018, h + 0.05), (0.03, h + 0.085), (0.0, h + 0.13)], 9, caps=False), "brass", GOLD)
    m.add(lathe([(0.04, h * 0.62), (0.046, h * 0.63), (0.046, h * 0.66), (0.034, h * 0.68)], 9), "brass", GOLD)
    n, sub, rad = 8, 2, 2
    ze = h - 0.50
    crown = lambda t: h - 0.02 - 0.48 * t ** 1.35  # noqa: E731
    for q in range(n):
        a0, a1 = q / n * 2 * math.pi, (q + 1) / n * 2 * math.pi
        V = []
        for i in range(rad + 1):
            t = 0.03 + 0.97 * i / rad
            for j in range(sub + 1):
                u = j / sub
                p0, p1 = np.array([math.cos(a0), math.sin(a0)]) * r * t, np.array([math.cos(a1), math.sin(a1)]) * r * t
                s = 4 * u * (1 - u)
                p = p0 + (p1 - p0) * u
                p = p * (1 - 0.035 * s * t)           # the hem pulls in between the ribs
                V.append((p[0], p[1], crown(t) - 0.055 * s * t))
        w = sub + 1
        for j in range(sub + 1):  # the valance, scalloped
            u = j / sub
            e = V[rad * w + j]
            V.append((e[0] * 1.004, e[1] * 1.004, e[2] - 0.15 - 0.05 * math.sin(u * math.pi)))
        F = [[i * w + j, (i + 1) * w + j, (i + 1) * w + j + 1, i * w + j + 1] for i in range(rad + 1) for j in range(sub)]
        p = raw(V, F, 40.0).solidify(0.008, 0.0)
        m.add(p, "canvas", tint if q % 2 else tint2)
        V = [(math.cos(a0) * r * t, math.sin(a0) * r * t, crown(t) - 0.022) for t in np.linspace(0.05, 1.0, 4)]
        m.add(tube(V, 0.009, 4), "teakwood", tk)
        m.add(tube([(math.cos(a0) * 0.04, math.sin(a0) * 0.04, h * 0.65), (math.cos(a0) * r * 0.55, math.sin(a0) * r * 0.55, crown(0.55) - 0.035)], 0.008, 4), "teakwood", tk)
    return m.done(0.45, 0.4)


@model
def speaker(k, h):
    m = Model(k)
    m.add(box((0.58, 0.52, h), 0.022, 2), "plastic", (0.075, 0.075, 0.08), (0, 0.01, h / 2 + 0.01), drop=UNDER)
    m.add(box((0.52, 0.02, h - 0.08), 0.008, 1), "plastic", (0.055, 0.055, 0.06), (0, -0.255, h / 2 + 0.01))
    for z, r in ((h * 0.27, 0.225), (h * 0.62, 0.205)):
        V = [(r * 1.08, 0), (r * 1.08, 0.016), (r * 0.98, 0.02), (r * 0.93, 0.012), (r * 0.86, 0.02), (r * 0.80, 0.008), (r * 0.36, -0.045), (r * 0.30, -0.02), (0.0, -0.004)]
        m.add(lathe(V, 22, 28, caps=False), "plastic", (0.15, 0.15, 0.16), (0, -0.265, z), rot_x(90))
        for q in range(6):
            a = q * math.pi / 3 + 0.3
            m.add(lathe([(0.011, 0), (0.011, 0.006), (0.0, 0.007)], 6, caps=False), "galv", STEEL, (math.cos(a) * r * 1.03, -0.281, z + math.sin(a) * r * 1.03), rot_x(90))
    m.add(loft([[(-0.20, -0.266, h * 0.80), (0.20, -0.266, h * 0.80), (0.20, -0.266, h * 0.93), (-0.20, -0.266, h * 0.93)], [(-0.07, -0.19, h * 0.845), (0.07, -0.19, h * 0.845), (0.07, -0.19, h * 0.885), (-0.07, -0.19, h * 0.885)]][::-1], cap0=True, cap1=False), "plastic", (0.14, 0.14, 0.15))
    for s in (-1, 1):
        m.add(tube([(s * 0.29, -0.08, h * 0.55), (s * 0.325, -0.06, h * 0.55), (s * 0.325, 0.08, h * 0.55), (s * 0.29, 0.10, h * 0.55)], 0.011, 6), "galv", STEEL)
    return m.done(0.5, 0.25)


@model
def dj(k):
    m = Model(k)
    m.add(box((2.4, 0.78, 0.06), 0.012, 2), "lacquer", (0.05, 0.05, 0.06), (0, 0, 0.99))
    m.add(box((2.3, 0.70, 0.96), 0.01, 1), "lacquer", (0.04, 0.04, 0.05), (0, 0.02, 0.48), drop=UNDER)
    for i in range(12):
        x = -1.05 + i * 0.191
        hgt = [0.62, 0.44, 0.74, 0.30, 0.56, 0.80, 0.70, 0.40, 0.66, 0.34, 0.58, 0.48][i]
        for j in range(int(hgt / 0.095)):
            m.add(box((0.15, 0.012, 0.07), 0), "emissive", (0.62, 0.08, 0.34) if j > 4 else (0.08, 0.34, 0.52), (x, -0.336, 0.13 + j * 0.095), emit=1.6, drop=lambda p, n: n[1] > -0.5)
    for s in (-1, 1):
        x = s * 0.62
        m.add(box((0.44, 0.36, 0.055), 0.008, 2), "plastic", BLACK, (x, 0.0, 1.048))
        m.add(lathe([(0.0, 0.018), (0.02, 0.018), (0.145, 0.014), (0.15, 0.006), (0.15, 0.0)], 24, 25, caps=False), "plastic", (0.05, 0.05, 0.055), (x - 0.03, 0.0, 1.077))
        m.add(lathe([(0.045, 0.0191), (0.0, 0.0191)], 14, caps=False), "emissive", (0.6, 0.14, 0.3), (x - 0.03, 0, 1.077), emit=0.8)
        m.add(tube([(x + 0.17, 0.12, 1.10), (x + 0.16, 0.0, 1.105), (x + 0.10, -0.075, 1.10)], 0.006, 5), "galv", STEEL)
        m.add(lathe([(0.02, 0), (0.02, 0.03), (0.0, 0.032)], 8, caps=False), "galv", STEEL, (x + 0.17, 0.12, 1.076))
        for q in range(3):
            m.add(box((0.025, 0.03, 0.008), 0.002, 1), "emissive", [(0.1, 0.5, 0.2), (0.5, 0.3, 0.06), (0.1, 0.3, 0.55)][q], (x + 0.13 + 0.03 * q - 0.03, -0.14, 1.079), emit=1.2)
    m.add(box((0.36, 0.38, 0.07), 0.008, 2), "plastic", (0.13, 0.13, 0.14), (0, 0.0, 1.055))
    for i in range(5):
        for j in range(3):
            m.add(lathe([(0.011, 0), (0.009, 0.018), (0.0, 0.019)], 7, caps=False), "galv", STEEL if j else (0.5, 0.12, 0.1), (-0.13 + i * 0.065, 0.02 + j * 0.055, 1.09))
        m.add(box((0.006, 0.10, 0.003), 0), "plastic", (0.02, 0.02, 0.02), (-0.13 + i * 0.065, -0.10, 1.0915))
        m.add(box((0.03, 0.018, 0.016), 0.004, 1), "plastic", (0.62, 0.62, 0.64), (-0.13 + i * 0.065, -0.13 + (i * 13 % 7) * 0.01, 1.098))
    # headphones, hung on the edge; a laptop
    m.add(tube([(1.02, 0.03, 1.03), (1.03, 0.10, 1.12), (1.03, 0.0, 1.165), (1.03, -0.10, 1.12), (1.02, -0.03 - 0.06, 1.03)], 0.009, 6, smooth_path=3), "plastic", BLACK)
    m.add(box((0.34, 0.23, 0.014), 0.004, 1), "galv", STEEL, (0, 0.30, 1.16), rot_x(8))
    m.add(box((0.34, 0.01, 0.22), 0.004, 1), "galv", STEEL, (0, 0.44, 1.27), rot_x(-14))
    m.add(raw([(0.155, 0.42, 1.175), (-0.155, 0.42, 1.175), (-0.155, 0.466, 1.365), (0.155, 0.466, 1.365)][::-1], [[0, 1, 2, 3]]), "atlas", WHITE, rect="laptop", emit=1.2)
    m.add(tube([(0, 0.36, 1.03), (0, 0.33, 1.15)], 0.015, 6), "galv", STEEL)
    return m.done(0.5, 0.3)


@model
def balloon(k, kind):
    m = Model(k)
    t = [(0.62, 0.5, 0.2), (0.6, 0.58, 0.55), (0.55, 0.14, 0.32), (0.10, 0.36, 0.44)][kind]
    prof = [(0.0, 0.0), (0.16, -0.06 + 0.10), (0.46, 0.26), (0.86, 0.72), (1.0, 1.18), (0.9, 1.62), (0.6, 1.96), (0.25, 2.1), (0.0, 2.13)]
    mat = "brass" if kind == 0 else "emissive"
    m.add(lathe(prof, 12, 80, caps=False), mat, t)
    m.add(lathe([(0.12, -0.12), (0.03, -0.01), (0.04, 0.03)], 6, caps=False), mat, t)
    return m.done(0.0)


@model
def planter(k, r, h, tint, mat):
    m = Model(k)
    prof = [(r * 0.62, 0), (r * 0.62, h * 0.06), (r * 0.78, h * 0.20), (r * 0.96, h * 0.44), (r, h * 0.64), (r * 0.82, h * 0.89), (r * 0.95, h * 0.95), (r * 0.93, h), (r * 0.77, h * 0.99), (r * 0.73, h * 0.87)]
    m.add(lathe(prof, 20, 32, caps=False), "marble" if mat == "stucco" and tint != WHITE else mat, tint if tint == WHITE else tuple(q * 0.62 for q in tint))
    m.add(lathe([(r * 0.74, h * 0.885), (r * 0.4, h * 0.915), (0.0, h * 0.905)], 14, caps=False), "litter", WHITE)
    return m.done(0.55, 0.3)


@model
def bucket(k):
    m = Model(k)
    m.add(lathe([(0.085, 0), (0.095, 0.006), (0.122, 0.20), (0.134, 0.212), (0.134, 0.224), (0.124, 0.224), (0.112, 0.19)], 16, 32, caps=False), "galv", (0.66, 0.66, 0.68))
    for s in (-1, 1):
        m.add(tube([(s * 0.118, -0.03, 0.17), (s * 0.15, -0.028, 0.18), (s * 0.15, 0.028, 0.18), (s * 0.118, 0.03, 0.17)], 0.006, 5), "brass", GOLD)
    r = np.random.default_rng(4)
    for _ in range(9):
        a, q = r.uniform(0, 6.28), r.uniform(0.0, 0.08)
        m.add(box((0.035, 0.035, 0.03), 0.004, 1), "marble", (0.6, 0.66, 0.7), (math.cos(a) * q, math.sin(a) * q, 0.192 + r.uniform(0, 0.012)), rot_z(r.uniform(0, 90)) @ rot_x(r.uniform(-30, 30)))
    for p in bottle(k, 0).parts:
        m.parts.append(_part(p, (0.0, 0.0, 0.03), 1.0, rot_y(20)))
    return m.done(0.4, 0.15)


@model
def cabinet(k, w, d, h):
    """A two-door wardrobe, brass moon plate on the join."""
    m = Model(k)
    tk = (0.5, 0.44, 0.38)
    wood(m, (w, d, h - 0.12), (0, 0, h / 2), tint=tuple(q * 0.86 for q in tk), b=0.006, drop=UNDER)
    wood(m, (w + 0.06, d + 0.05, 0.06), (0, 0, h - 0.03), tint=tk, b=0.014, seg=3)
    wood(m, (w + 0.03, d + 0.03, 0.09), (0, 0, 0.045), tint=tk, b=0.01)
    for s in (-1, 1):
        x = s * w / 4
        dw = w / 2 - 0.012
        for z, t in ((0.15, 0.09), (h - 0.12, 0.09), (h * 0.62, 0.06)):
            wood(m, (dw, 0.03, t), (x, -d / 2 - 0.012, z), tint=tk, b=0.005, seg=1)
        for q in (-1, 1):
            wood(m, (0.075, 0.03, h - 0.18), (x + q * (dw / 2 - 0.037), -d / 2 - 0.013, h / 2 + 0.015), tint=tk, b=0.005, seg=1)
        for z0, z1 in ((0.195, h * 0.59), (h * 0.65, h - 0.165)):
            wood(m, (dw - 0.19, 0.02, z1 - z0 - 0.05), (x, -d / 2 - 0.006, (z0 + z1) / 2), tint=tk, b=0.009, seg=1)
        m.add(tube([(s * 0.03, -d / 2 - 0.03, h * 0.50), (s * 0.034, -d / 2 - 0.055, h * 0.47), (s * 0.03, -d / 2 - 0.03, h * 0.44)], 0.006, 5, smooth_path=2), "brass", GOLD)
    m.add(lathe([(0.085, 0), (0.085, 0.005), (0.0, 0.007)], 20, caps=False), "brass", GOLD, (0, -d / 2 - 0.028, h * 0.47), rot_x(90))
    return m.done(0.55, 0.25)


@model
def mahjong(k):
    m = Model(k)
    t = (0.55, 0.55, 0.55)
    for s in (-1, 1):
        wood(m, (1.0, 0.07, 0.055), (0, s * 0.465, 0.765), "rosewood", t, b=0.012)
        wood(m, (0.07, 0.86, 0.055), (s * 0.465, 0, 0.765), "rosewood", t, b=0.012)
        wood(m, (0.84, 0.02, 0.08), (0, s * 0.42, 0.70), "rosewood", t, b=0.003, seg=1)
        wood(m, (0.02, 0.84, 0.08), (s * 0.42, 0, 0.70), "rosewood", t, b=0.003, seg=1)
        for q in (-1, 1):
            m.add(leg(0.74, 0.045, 0.065, 0.016), "rosewood", t, (s * 0.44, q * 0.44, 0), grain="z")
    m.add(box((0.88, 0.88, 0.02), 0), "canvas", (0.07, 0.26, 0.15), (0, 0, 0.766), drop=UNDER)
    r = np.random.default_rng(8)
    iv, gr = (0.92, 0.90, 0.82), (0.10, 0.40, 0.22)

    def tile(x, y, z, yaw, up=False):
        if up:
            m.add(box((0.026, 0.010, 0.036), 0), "plastic", iv, (x, y, z + 0.018), rot_z(yaw), drop=UNDER, lump="t")
            v = rot_z(yaw) @ np.array([0, 0.0085, 0])
            m.add(box((0.026, 0.007, 0.036), 0), "plastic", gr, (x + v[0], y + v[1], z + 0.018), rot_z(yaw), drop=UNDER, lump="t")
        else:
            m.add(box((0.026, 0.036, 0.017), 0), "plastic", iv if r.random() < 0.6 else gr, (x, y, z + 0.0085), rot_z(yaw), drop=UNDER, lump="t")
    for side in range(4):
        R = rot_z(90 * side)
        for i in range(12):
            if r.random() < 0.18 + 0.2 * (side == 2):
                continue
            p = R @ np.array([-0.16 + i * 0.0285, -0.36 + r.uniform(-0.004, 0.004), 0])
            tile(p[0], p[1], 0.776, 90 * side + r.uniform(-4, 4), side != 1)
        for i in range(9):
            p = R @ np.array([-0.13 + i * 0.0285, -0.24, 0])
            if r.random() > 0.3:
                tile(p[0], p[1], 0.776, 90 * side)
                tile(p[0], p[1], 0.793, 90 * side + r.uniform(-3, 3))
    for _ in range(26):
        tile(r.uniform(-0.17, 0.17), r.uniform(-0.17, 0.17), 0.776, r.uniform(0, 360))
    return m.done(0.45, 0.2)


@model
def tripod(k):
    m = Model(k)
    for q in range(3):
        a = q * 2.094 + 0.5
        d = np.array([math.cos(a), math.sin(a), 0])
        m.add(tube([d * 0.30, d * 0.14 + [0, 0, 0.72]], 0.011, 6), "plastic", BLACK)
        m.add(tube([d * 0.145 + [0, 0, 0.68], d * 0.03 + [0, 0, 1.32]], 0.014, 6), "plastic", (0.16, 0.16, 0.17))
    m.add(tube([(0, 0, 0.95), (0, 0, 1.40)], 0.015, 7), "galv", STEEL)
    m.add(box((0.075, 0.07, 0.05), 0.01, 1), "plastic", BLACK, (0, 0, 1.36))
    m.add(tube([(0, 0.03, 1.37), (0.04, 0.24, 1.28)], [0.007, 0.012], 6), "plastic", BLACK)
    m.add(box((0.115, 0.13, 0.095), 0.018, 2), "plastic", (0.08, 0.08, 0.085), (0, 0.0, 1.455))
    m.add(box((0.05, 0.05, 0.03), 0.008, 1), "plastic", (0.08, 0.08, 0.085), (0, 0.0, 1.515))
    m.add(lathe([(0.038, 0), (0.042, 0.01), (0.042, 0.07), (0.047, 0.08), (0.047, 0.15), (0.043, 0.155), (0.036, 0.15), (0.0, 0.13)], 14, 30, caps=False), "plastic", BLACK, (0, -0.06, 1.455), rot_x(90))
    return m.done(0.4, 0.2)


@model
def rack(k):
    """A server rack, still running."""
    m = Model(k)
    for sx in (-1, 1):
        for sy in (-1, 1):
            m.add(box((0.05, 0.05, 2.08), 0.004, 1), "plastic", BLACK, (sx * 0.375, sy * 0.375, 1.05))
    m.add(box((0.78, 0.74, 2.0), 0), "plastic", (0.06, 0.06, 0.065), (0, 0.03, 1.05), drop=UNDER)
    m.add(box((0.8, 0.8, 0.04), 0.006, 1), "plastic", BLACK, (0, 0, 2.09))
    m.add(raw([(-0.34, -0.345, 0.08), (0.34, -0.345, 0.08), (0.34, -0.345, 2.05), (-0.34, -0.345, 2.05)], [[0, 1, 2, 3]]), "atlas", WHITE, rect="rack", emit=2.2)
    for i in range(8):
        z = 0.20 + i * 0.246
        for s in (-1, 1):
            m.add(tube([(s * 0.30, -0.345, z - 0.02), (s * 0.30, -0.375, z - 0.018), (s * 0.30, -0.375, z + 0.018), (s * 0.30, -0.345, z + 0.02)], 0.0045, 4), "galv", STEEL)
    for i, (z0, z1, x) in enumerate(((0.5, 1.3, 0.24), (0.8, 1.7, 0.25), (0.3, 0.95, 0.22), (1.2, 1.9, 0.26))):
        m.add(tube([(x, -0.35, z0), (x + 0.03, -0.40, z0 - 0.03), (x + 0.05, -0.39, (z0 + z1) / 2), (x + 0.03, -0.40, z1 - 0.04), (x, -0.35, z1)], 0.006, 4, smooth_path=2), "plastic", [(0.08, 0.3, 0.5), (0.6, 0.5, 0.08), (0.08, 0.3, 0.5), (0.5, 0.1, 0.08)][i])
    return m.done(0.5, 0.2)


@model
def bunk(k):
    m = Model(k)
    st = (0.2, 0.24, 0.26)
    for sx in (-1, 1):
        for sy in (-1, 1):
            m.add(tube([(sx * 0.41, sy * 0.95, 0), (sx * 0.41, sy * 0.95, 1.78)], 0.02, 7), "paint_metal", st)
        for lz in (0.42, 1.42):
            m.add(tube([(sx * 0.41, -0.95, lz), (sx * 0.41, 0.95, lz)], 0.018, 6), "paint_metal", st)
    for sy in (-1, 1):
        for z in (0.42, 0.75, 1.42, 1.72):
            m.add(tube([(-0.41, sy * 0.95, z), (0.41, sy * 0.95, z)], 0.014, 6), "paint_metal", st)
        for x in (-0.2, 0, 0.2):
            m.add(tube([(x, sy * 0.95, 1.42), (x, sy * 0.95, 1.72)], 0.009, 5), "paint_metal", st)
    for z in (0.62, 0.92, 1.2):
        m.add(tube([(0.41, -0.95, z), (0.41, -0.58, z)], 0.012, 5), "paint_metal", st)
    m.add(tube([(0.41, -0.58, 0.42), (0.41, -0.58, 1.42)], 0.014, 6), "paint_metal", st)
    for i, lz in enumerate((0.42, 1.42)):
        m.add(box((0.80, 1.88, 0.012), 0), "galv", STEEL, (0, 0, lz))
        m.add(cushion((0.80, 1.88, 0.15), 0.3, sag=0.2, seed=i), "canvas", (0.44, 0.42, 0.36), (0, 0, lz + 0.08))
        m.add(cushion((0.5, 0.34, 0.12), 0.7, sag=0.2, seed=i + 4), "canvas", (0.62, 0.6, 0.54), (0.06, 0.72, lz + 0.19), rot_z(9 - 20 * i))
    P = B.cloth(8, 8, 1.0, 1.0, lambda u, v: ((u - 0.5) * 1.0 + 0.24, -0.8 + v * 0.95, 0.62 + 0.03 * math.sin(u * 9 + v * 4)), solids=[B.solid_of((0.8, 1.88, 0.15), (0, 0, 0.5), 0.04)], frames=26, bend=0.8)
    m.add(sheet(P, 0.012), "canvas", (0.16, 0.22, 0.20))
    return m.done(0.55, 0.25)


@model
def locker(k):
    m = Model(k)
    c = (0.24, 0.32, 0.34)
    m.add(box((0.58, 0.48, 1.86), 0.008, 1), "paint_metal", c, (0, 0.01, 0.98), drop=UNDER)
    m.add(box((0.58, 0.44, 0.06), 0), "paint_metal", (0.1, 0.12, 0.12), (0, 0.02, 0.03))
    for s in (-1, 1):
        m.add(box((0.265, 0.018, 1.76), 0.006, 1), "paint_metal", tuple(q * 1.1 for q in c), (s * 0.14, -0.236, 0.98))
        for z in (1.68, 1.72, 1.76, 0.24, 0.28):
            m.add(box((0.15, 0.012, 0.012), 0.003, 1), "paint_metal", (0.10, 0.13, 0.14), (s * 0.14, -0.246, z), rot_x(30))
        m.add(box((0.022, 0.022, 0.12), 0.005, 1), "galv", STEEL, (s * 0.045, -0.254, 1.02))
    return m.done(0.45, 0.2)


@model
def washer(k):
    m = Model(k)
    m.add(box((0.68, 0.64, 0.87), 0.025, 3), "stucco", (0.60, 0.61, 0.63), (0, 0.01, 0.455), drop=UNDER)
    m.add(box((0.66, 0.02, 0.12), 0.008, 1), "plastic", (0.5, 0.51, 0.53), (0, -0.315, 0.80))
    m.add(lathe([(0.23, 0), (0.235, 0.02), (0.20, 0.035), (0.165, 0.02), (0.16, 0.0)], 22, 34, caps=False), "galv", (0.62, 0.62, 0.64), (0, -0.312, 0.42), rot_x(90))
    m.add(lathe([(0.165, 0.012), (0.13, 0.035), (0.07, 0.05), (0.0, 0.054)], 18, 70, caps=False), "glass", (1.2, 1.4, 1.5), (0, -0.312, 0.42), rot_x(90))
    m.add(lathe([(0.035, 0), (0.032, 0.025), (0.0, 0.026)], 12, caps=False), "galv", STEEL, (0.2, -0.325, 0.80), rot_x(90))
    m.add(box((0.16, 0.006, 0.05), 0), "emissive", (0.08, 0.2, 0.24), (-0.05, -0.327, 0.80), emit=0.4)
    m.add(box((0.17, 0.012, 0.09), 0.006, 1), "stucco", (0.58, 0.59, 0.6), (-0.23, -0.322, 0.80))
    return m.done(0.4, 0.2)


@model
def fridge(k):
    m = Model(k)
    s = (0.62, 0.62, 0.64)
    m.add(box((0.9, 0.48, 1.94), 0.012, 2), "galv", tuple(q * 0.8 for q in s), (0, 0.01, 1.0), drop=UNDER)
    for x in (-1, 1):
        m.add(box((0.44, 0.03, 1.80), 0.012, 2), "galv", s, (x * 0.224, -0.245, 1.05))
        m.add(tube([(x * 0.05, -0.262, 0.75), (x * 0.05, -0.30, 0.78), (x * 0.05, -0.30, 1.42), (x * 0.05, -0.262, 1.45)], 0.011, 7), "galv", (0.8, 0.8, 0.82))
    for z in np.linspace(0.035, 0.12, 4):
        m.add(box((0.84, 0.012, 0.012), 0), "plastic", BLACK, (0, -0.24, z))
    return m.done(0.4, 0.2)


@model
def safe(k):
    m = Model(k)
    c = (0.13, 0.15, 0.15)
    m.add(box((0.8, 0.56, 1.04), 0.02, 2), "paint_metal", c, (0, 0.02, 0.57), drop=UNDER)
    m.add(box((0.68, 0.05, 0.92), 0.014, 2), "paint_metal", tuple(q * 1.3 for q in c), (0, -0.265, 0.57))
    m.add(box((0.56, 0.012, 0.80), 0.005, 1), "paint_metal", c, (0, -0.292, 0.57))
    m.add(lathe([(0.075, 0), (0.075, 0.012), (0.05, 0.02), (0.05, 0.04), (0.0, 0.044)], 24, 25, caps=False, flutes=24, depth=0.03), "brass", GOLD, (-0.12, -0.297, 0.70), rot_x(90))
    for a in range(5):
        r = a * 2 * math.pi / 5
        m.add(tube([(0.13, -0.33, 0.62), (0.13 + math.cos(r) * 0.105, -0.335, 0.62 + math.sin(r) * 0.105)], [0.008, 0.011], 6), "brass", GOLD)
    m.add(lathe([(0.03, 0), (0.028, 0.045), (0.0, 0.05)], 12, caps=False), "brass", GOLD, (0.13, -0.297, 0.62), rot_x(90))
    for z in (0.24, 0.9):
        m.add(tube([(0.36, -0.285, z - 0.05), (0.36, -0.285, z + 0.05)], 0.018, 8), "galv", STEEL)
    for sx in (-1, 1):
        for sy in (-1, 1):
            m.add(lathe([(0.05, 0), (0.05, 0.04), (0.04, 0.05)], 8, caps=False), "plastic", BLACK, (sx * 0.32, 0.02 + sy * 0.2, 0))
    return m.done(0.45, 0.2)


@model
def desklamp(k):
    """A banker's lamp."""
    m = Model(k)
    m.add(lathe([(0.085, 0), (0.09, 0.008), (0.07, 0.022), (0.016, 0.03), (0.012, 0.05), (0.018, 0.12), (0.010, 0.16), (0.010, 0.27)], 14, caps=False), "brass", GOLD)
    a = np.linspace(-0.2, math.pi + 0.2, 9)
    ring = [[(x, -math.cos(q) * 0.075 * s, 0.27 + math.sin(q) * 0.07 * s) for q in a] for x, s in ((-0.13, 0.86), (-0.12, 1.0), (0.12, 1.0), (0.13, 0.86))]
    m.add(loft(ring, closed=False, smooth=50).solidify(0.004), "lacquer", (0.03, 1.0, 1.0))
    m.parts[-1]["mat"], m.parts[-1]["tint"] = "marble", np.array([0.02, 0.17, 0.08])
    m.add(tube([(-0.09, 0, 0.29), (0.09, 0, 0.29)], 0.014, 7), "emissive", (0.55, 0.46, 0.3), emit=2.0)
    return m.done(0.3, 0.15)


@model
def laptop(k):
    m = Model(k)
    m.add(box((0.34, 0.24, 0.016), 0.005, 1), "galv", STEEL, (0, 0, 0.008))
    m.add(box((0.29, 0.11, 0.002), 0), "plastic", BLACK, (0, 0.035, 0.0165))
    m.add(box((0.34, 0.010, 0.225), 0.004, 1), "galv", STEEL, (0, 0.145, 0.118), rot_x(-14))
    m.add(raw([(-0.155, 0.113, 0.022), (0.155, 0.113, 0.022), (0.155, 0.162, 0.216), (-0.155, 0.162, 0.216)], [[0, 1, 2, 3]]), "atlas", WHITE, rect="laptop", emit=1.4)
    return m.done(0.3, 0.15)


@model
def papers(k):
    m = Model(k)
    r = np.random.default_rng(3)
    for i in range(5):
        x, y, a = r.uniform(-0.18, 0.18), r.uniform(-0.12, 0.12), r.uniform(-28, 28)
        m.add(box((0.21, 0.297, 0.004), 0), "atlas", (0.5, 0.5, 0.5), (x, y, 0.003 + i * 0.0045), rot_z(a), rect="ledger", drop=UNDER, lump="p")
    m.add(box((0.25, 0.32, 0.035), 0.006, 1), "canvas", (0.10, 0.06, 0.05), (0.02, 0.16, 0.036), rot_z(8), drop=UNDER)
    m.add(tube([(-0.05, -0.1, 0.034), (0.07, -0.06, 0.036)], 0.005, 5), "brass", GOLD)
    return m.done(0.4, 0.1)


@model
def cash(k):
    m = Model(k)
    r = np.random.default_rng(6)
    for i in range(3):
        for j in range(4):
            for q in range(2 if (i + j) % 3 else 1):
                m.add(box((0.155, 0.066, 0.022), 0), "atlas", WHITE, (-0.17 + i * 0.17 + r.uniform(-0.01, 0.01), -0.11 + j * 0.074, 0.011 + q * 0.0225), rot_z(r.uniform(-7, 7)), rect="cash", drop=UNDER, lump="c")
    return m.done(0.4, 0.1)


@model
def rug(k, w, d, rect):
    m = Model(k)
    m.add(box((w, d, 0.012), 0.004, 1), "atlas", WHITE, (0, 0, 0.006), rect=rect, drop=UNDER)
    if rect == "rug":
        for s in (-1, 1):  # the fringe
            n = int(w / 0.045)
            V, F = [], []
            for i in range(n):
                x = -w / 2 + w * (i + 0.5) / n
                j = 0.012 * math.sin(i * 2.7)
                b = len(V)
                V += [(x - 0.012, s * d / 2, 0.006), (x + 0.012, s * d / 2, 0.006), (x + 0.008 + j, s * (d / 2 + 0.07), 0.003), (x - 0.008 + j, s * (d / 2 + 0.07), 0.003)]
                F.append([b, b + 1, b + 2, b + 3] if s < 0 else [b + 1, b, b + 3, b + 2])
            F = [f[::-1] if s < 0 else f[::-1] for f in F]
            m.add(raw(V, F), "canvas", (0.72, 0.64, 0.46), lump="f")
    return m.done(0.0)


@model
def rose(k):
    """Where a pendant hangs from: a small brass cup, upside down."""
    m = Model(k)
    m.add(lathe([(0.012, -0.05), (0.05, -0.035), (0.06, 0.0)], 10, 40, caps=False), "brass", GOLD)
    return m.done(0.0)


@model
def phone_tray(k):
    """Where the guests' phones went: a grey tub with a lid beside it, full."""
    m = Model(k)
    c = (0.30, 0.32, 0.34)
    for s in (-1, 1):
        m.add(box((1.0, 0.018, 0.18), 0.005, 1), "plastic", c, (0, s * 0.221, 0.09), rot_x(-3 * s))
        m.add(box((0.018, 0.44, 0.18), 0.005, 1), "plastic", c, (s * 0.491, 0, 0.09))
    m.add(box((1.02, 0.03, 0.014), 0), "plastic", c, (0, -0.236, 0.176))
    m.add(box((1.02, 0.03, 0.014), 0), "plastic", c, (0, 0.236, 0.176))
    m.add(raw([(-0.48, -0.21, 0.118), (0.48, -0.21, 0.118), (0.48, 0.21, 0.118), (-0.48, 0.21, 0.118)], [[0, 1, 2, 3]]), "atlas", WHITE, rect="phones")
    r = np.random.default_rng(5)
    for i in range(16):
        x, y = -0.42 + 0.12 * (i % 8) + r.uniform(-0.015, 0.015), -0.10 + 0.2 * (i // 8) + r.uniform(-0.03, 0.03)
        t = [(0.08, 0.08, 0.09), (0.08, 0.08, 0.09), (0.6, 0.58, 0.55), (0.5, 0.36, 0.22), (0.12, 0.22, 0.36)][r.integers(5)]
        m.add(box((0.072, 0.148, 0.009), 0.003, 1), "plastic", t, (x, y, 0.13 + 0.008 * (i % 3)), rot_z(r.uniform(-40, 40)) @ rot_x(r.uniform(-7, 7)) @ rot_y(r.uniform(-7, 7)), lump=1)
    return m.done(0.5, 0.15)


@model
def keyboard(k):
    m = Model(k)
    m.add(box((0.46, 0.15, 0.018), 0.005, 1), "plastic", (0.09, 0.09, 0.10), (0, 0, 0.012), rot_x(3), drop=UNDER, lump=1)
    m.add(B.boxes([((-0.205 + i * 0.0342, -0.052 + j * 0.026, 0.024 + 0.0014 * j), (0.029, 0.021, 0.006)) for i in range(13) for j in range(5) if not (j == 0 and 3 < i < 8)] + [((-0.017, -0.052, 0.024), (0.128, 0.021, 0.006))]), "plastic", (0.17, 0.17, 0.18), drop=lambda p, n: n[2] < 0.5, lump=1)
    m.add(box((0.065, 0.105, 0.032), 0.012, 2), "plastic", (0.09, 0.09, 0.10), (0.31, 0, 0.016), drop=UNDER, lump=1)
    return m.done(0.3, 0.05)


@model
def bulkhead(k):
    """A caged red bulkhead lamp on a wall behind it."""
    m = Model(k)
    c = (0.16, 0.17, 0.17)
    m.add(box((0.24, 0.035, 0.15), 0.012, 1), "paint_metal", c, (0, -0.018, 0))
    m.add(loft([[(math.cos(a) * 0.09 * s, -0.035 - y, math.sin(a) * 0.05 * s) for a in np.arange(10) / 10 * -2 * math.pi] for s, y in ((1, 0), (0.98, 0.03), (0.7, 0.055), (0.02, 0.062))], cap0=False, smooth=70), "emissive", (0.55, 0.16, 0.07), emit=2.0)
    for x in (-0.045, 0.0, 0.045):
        m.add(tube([(x, -0.03, 0.062), (x, -0.075, 0.05), (x, -0.10, 0), (x, -0.075, -0.05), (x, -0.03, -0.062)], 0.005, 4, caps=False), "paint_metal", c, lump=1)
    m.add(tube([(-0.10, -0.03, 0), (-0.09, -0.075, 0), (0, -0.103, 0), (0.09, -0.075, 0), (0.10, -0.03, 0)], 0.005, 4, caps=False), "paint_metal", c, lump=1)
    return m.done(0.3, 0.1)


@model
def rail(k, w, h):
    """An iron railing between two walls: handrail, foot rail, balusters with a ring in the middle ones."""
    m = Model(k)
    c = (0.12, 0.13, 0.13)
    m.add(tube([(-w / 2, 0, h), (w / 2, 0, h)], 0.026, 8, caps=False), "paint_metal", c)
    for z in (0.12, h - 0.16):
        m.add(box((w, 0.028, 0.02), 0), "paint_metal", c, (0, 0, z), lump=1)
    n = max(4, round(w / 0.135))
    m.add(B.boxes([((-w / 2 + w * (i + 0.5) / n, 0, h / 2 + 0.04), (0.016, 0.016, h - 0.08)) for i in range(n)]), "paint_metal", c, drop=lambda p, q: abs(q[2]) > 0.8, lump=1)
    return m.done(0.3, 0.1)


@model
def bulb(k):
    """One festoon bulb hanging from its cord."""
    m = Model(k)
    m.add(tube([(0, 0, 0.012), (0, 0, -0.035)], 0.014, 5), "plastic", BLACK, lump=1)
    m.add(lathe([(0.016, -0.035), (0.036, -0.065), (0.034, -0.088), (0.0, -0.108)], 6, 70, caps=False), "emissive", (0.55, 0.45, 0.30), emit=2.2, lump=1)
    return m.done(0)


@model
def spycam(k):
    """A small camera on a swivel, looking along -y from the wall behind it."""
    m = Model(k)
    m.add(lathe([(0.045, 0), (0.045, 0.012), (0.018, 0.02), (0.016, 0.06)], 10, caps=False), "plastic", BLACK, (0, 0.10, 0), rot_x(90), lump=1)
    m.add(box((0.075, 0.13, 0.07), 0.01, 1), "plastic", BLACK, (0, -0.01, -0.02), rot_x(16), lump=1)
    m.add(lathe([(0.026, 0), (0.026, 0.02), (0.018, 0.02), (0.0, 0.012)], 10, caps=False), "glass", (1.0, 1.0, 1.0), (0, -0.072, -0.038), rot_x(106), lump=1)
    m.add(box((0.01, 0.006, 0.01), 0), "emissive", (0.7, 0.05, 0.03), (0.026, -0.075, -0.01), emit=2.5, lump=2)
    return m.done(0.3, 0.08)
