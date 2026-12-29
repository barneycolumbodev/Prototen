"""The island's boats, aircraft, vehicles and plant, modelled in Blender (bkit.py), at the origin with
the bow or nose to +y. props.py sets them down and owns their colliders."""
import math

import numpy as np

from bkit import Model, WHITE, box, cushion, lathe, loft, model, prism, raw, rot_x, rot_y, rot_z, spline, tube
from furniture import BLACK, GOLD, STEEL, UNDER, wood

GEL = (0.55, 0.56, 0.57)        # gelcoat
NAVY = (0.09, 0.16, 0.28)
LINEN = (0.86, 0.83, 0.76)
TIRE = (0.07, 0.07, 0.072)


def quads(m, Q, mat, tint, two=0.0, **kw):
    """Loose panels from corner lists."""
    V = [v for q in Q for v in q]
    F, b = [], 0
    for q in Q:
        F.append(list(range(b, b + len(q))))
        b += len(q)
    p = raw(V, F, 25.0, weld=1e-4)
    if two:
        p.solidify(two, 0.0)
    return m.add(p, mat, tint, **kw)


def mirror(P):
    return [(-x, y, z) for x, y, z in P]


def _sections(sec, n):
    return spline(np.asarray(sec, float), n)


@model
def speedboat(k):
    """The 10.6 m go-fast: a stepped vee hull, a teak cockpit, a wraparound screen, twin outboards, an arch."""
    m = Model(k)
    # (y, half width at the rail, half width at the chine, keel z, chine z, rail z), stern to bow
    S = _sections([(-5.0, 1.42, 1.18, -0.62, -0.12, 0.92), (-3.0, 1.52, 1.24, -0.62, -0.1, 0.94), (0.0, 1.5, 1.12, -0.58, 0.0, 1.0), (2.2, 1.24, 0.74, -0.42, 0.22, 1.1),
                   (4.0, 0.74, 0.32, -0.08, 0.52, 1.2), (5.2, 0.24, 0.06, 0.5, 0.86, 1.27), (5.6, 0.03, 0.02, 1.0, 1.12, 1.3)], 3)

    def half(s):
        y, w, c, kz, cz, rz = s
        g = lambda a, b, t: a + (b - a) * t  # noqa: E731
        return [(0.0, y, kz), (c * 0.52, y, g(kz, cz, 0.50)), (c * 0.55, y, g(kz, cz, 0.43)), (c * 0.98, y, g(kz, cz, 0.94)), (c * 1.045, y, cz),
                (c * 1.03, y, cz + 0.05), (g(c, w, 0.42), y, g(cz, rz, 0.38)), (g(c, w, 0.76), y, g(cz, rz, 0.70)), (w, y, rz - 0.055)]
    def zcut(P, a, b):
        return [q[a:b] for q in P]
    H = [half(s) for s in S]
    top = {"b": (0, 7), "s": (6, 8), "u": (7, 9)}
    for q, (a, b) in top.items():
        t = GEL if q != "s" else (0.52, 0.09, 0.08)
        for sd in (1, -1):
            rows = [[(sd * x, y, z) for x, y, z in r[a:b]] for r in H]
            V = [v for r in rows for v in r]
            n = b - a
            F = [[i * n + j, i * n + j + 1, (i + 1) * n + j + 1, (i + 1) * n + j] for i in range(len(rows) - 1) for j in range(n - 1)]
            F = F if sd < 0 else [f[::-1] for f in F]
            m.add(raw(V, F, 28.0), "stucco", t, group=1 if q == "s" else 0)
    m.add(raw([v for sd in (1, -1) for v in ([(sd * x, y, z) for x, y, z in H[0]] if sd > 0 else [(sd * x, y, z) for x, y, z in H[0]][::-1])], [list(range(18))[::-1]]), "stucco", GEL)
    # the rubbing strake and the rolled gunwale
    rail = [(s[1] + 0.012, s[0], s[5] - 0.055) for s in S]
    for P in (rail, mirror(rail)):
        m.add(tube(P, 0.032, 6), "plastic", BLACK)
        m.add(tube([(x * 0.965, y, z + 0.055) for x, y, z in P], 0.05, 7, flat=1.0), "stucco", GEL)
    # cockpit: teak sole laid in planks, liner up to the coaming
    z = 0.55
    inn = lambda s: 0.93 * (s[2] + (s[1] - s[2]) * min(1, max(0, (z - s[4]) / (s[5] - s[4]))))  # noqa: E731
    C = [s for s in S if s[0] < 1.25]
    np_ = 9
    for j in range(np_):
        u0, u1 = -1 + 2 * j / np_, -1 + 2 * (j + 0.93) / np_
        V = [(inn(s) * u, s[0], z) for s in C for u in (u0, u1)]
        m.add(raw(V, [[i * 2, i * 2 + 1, i * 2 + 3, i * 2 + 2] for i in range(len(C) - 1)]), "darkwood", (0.62, 0.86, 0.80), grain="y", lump="sole")
    quads(m, [[(-inn(C[0]), C[0][0], z - 0.012), (inn(C[0]), C[0][0], z - 0.012), (inn(C[-1]), C[-1][0], z - 0.012), (-inn(C[-1]), C[-1][0], z - 0.012)]], "plastic", BLACK)
    for sd in (1, -1):
        V = [v for s in C for v in ((sd * inn(s), s[0], z), (sd * s[1] * 0.94, s[0], s[5] + 0.01))]
        F = [[i * 2, i * 2 + 1, i * 2 + 3, i * 2 + 2] for i in range(len(C) - 1)]
        m.add(raw(V, F if sd > 0 else [f[::-1] for f in F], 30.0), "stucco", (0.5, 0.5, 0.52))
        for i in (1, 4):  # stowage nets
            a, b = C[i], C[i + 1]
            m.add(tube([(sd * (inn(a) + 0.02) * 0.985, a[0], 0.72), (sd * (inn(b) + 0.02) * 0.985, b[0], 0.72)], 0.012, 5), "galv", STEEL)
    # the foredeck, crowned, with a hatch and two stripes
    B = [s for s in S if s[0] > 0.7]
    nx = 8
    V = [(s[1] * 0.965 * (j / nx * 2 - 1), s[0], s[5] + 0.03 + 0.11 * (1 - (j / nx * 2 - 1) ** 2) * min(1, s[1])) for s in B for j in range(nx + 1)]
    w = nx + 1
    F = [[i * w + j, i * w + j + 1, (i + 1) * w + j + 1, (i + 1) * w + j] for i in range(len(B) - 1) for j in range(nx)]
    red = [f for q, f in enumerate(F) if q % nx in (2, 5)]
    m.add(raw(V, [f for q, f in enumerate(F) if q % nx not in (2, 5)], 40.0), "stucco", GEL)
    m.add(raw(V, red, 40.0), "stucco", (0.52, 0.09, 0.08), group=1)
    b0 = B[0]
    front = [(b0[1] * 0.965 * (j / nx * 2 - 1), b0[0], b0[5] + 0.03 + 0.11 * (1 - (j / nx * 2 - 1) ** 2)) for j in range(nx + 1)]
    quads(m, [[(-inn(b0), b0[0], z), (inn(b0), b0[0], z)] + front[::-1]], "stucco", (0.5, 0.5, 0.52))
    m.add(box((0.62, 0.62, 0.05), 0.02, 2), "glass", (1.0, 1.3, 1.5), (0, 3.15, 1.33), rot_x(2.5))
    # dash, wheel, throttles, screens
    m.add(prism([(-0.95, -0.10), (0.95, -0.10), (0.95, 0.42), (-0.95, 0.42)], 0, 0.52, 0.05, 2), "stucco", (0.46, 0.46, 0.48), (0, 0.52, 0.72))
    m.add(box((1.5, 0.02, 0.26), 0.01, 1), "plastic", BLACK, (0, 0.40, 1.08), rot_x(-24))
    for x, w_ in ((0.40, 0.42), (0.88 - 0.2, 0.0), (-0.42, 0.42)):
        if w_:
            m.add(box((w_, 0.012, 0.19), 0.004, 1), "emissive", (0.05, 0.16, 0.22), (x, 0.385, 1.085), rot_x(-24), emit=0.9)
    m.add(tube([(0.62 - 0.0 + math.cos(a) * 0.17, 0.27 + math.sin(a) * 0.17 * 0.42, 0.98 + math.sin(a) * 0.17 * 0.9) for a in np.linspace(0, 2 * math.pi, 15)[:-1]], 0.014, 6, closed=True), "plastic", BLACK)
    for a in (0.5, 2.6, 4.71):
        m.add(tube([(0.62, 0.30, 0.975), (0.62 + math.cos(a) * 0.17, 0.27 + math.sin(a) * 0.071, 0.98 + math.sin(a) * 0.153)], 0.009, 5), "galv", STEEL)
    for x in (0.96, 1.02):
        m.add(tube([(x, 0.30, 0.98), (x, 0.26, 1.12)], 0.011, 5), "galv", STEEL)
        m.add(cushion((0.03, 0.05, 0.05), 0.8), "plastic", (0.5, 0.08, 0.06), (x, 0.255, 1.13))
    # the screen: curved glass in a steel frame
    A = [(-1.34, 0.10, 1.05), (-1.24, 0.78, 1.10), (-0.86, 1.28, 1.17), (0, 1.46, 1.20), (0.86, 1.28, 1.17), (1.24, 0.78, 1.10), (1.34, 0.10, 1.05)]
    T = [(-1.24, -0.12, 1.42), (-1.14, 0.46, 1.60), (-0.76, 0.86, 1.70), (0, 1.0, 1.74), (0.76, 0.86, 1.70), (1.14, 0.46, 1.60), (1.24, -0.12, 1.42)]
    A2, T2 = spline(A, 2), spline(T, 2)
    V = [v for a, b in zip(A2, T2) for v in (a, b)]
    m.add(raw(V, [[i * 2, i * 2 + 2, i * 2 + 3, i * 2 + 1] for i in range(len(A2) - 1)], 60.0).solidify(0.012, 0.0), "glass", (0.9, 1.1, 1.3))
    m.add(tube(T2, 0.017, 6), "galv", STEEL)
    m.add(tube(A2, 0.02, 6), "plastic", BLACK)
    for i in (1, 2, 4, 5):
        m.add(tube([A[i], T[i]], 0.013, 5), "galv", STEEL)
    # bolster seats, the stern bench, sun pad over the bilge hatch
    for x in (-0.62, 0.62):
        m.add(lathe([(0.17, 0), (0.17, 0.015), (0.06, 0.04), (0.05, 0.24)], 12, caps=False), "galv", STEEL, (x, -0.42, z))
        m.add(cushion((0.58, 0.56, 0.17), 0.4), "canvas", LINEN, (x, -0.38, 0.88))
        m.add(cushion((0.56, 0.72, 0.17), 0.4, seed=2), "canvas", LINEN, (x, -0.70, 1.22), rot_x(80))
        for q in (-1, 1):
            m.add(cushion((0.10, 0.44, 0.24), 0.45, seed=q + 3), "canvas", (0.3, 0.3, 0.32), (x + q * 0.31, -0.42, 0.99))
        m.add(box((0.52, 0.10, 0.60), 0.03, 2), "plastic", (0.16, 0.16, 0.17), (x, -0.79, 1.16), rot_x(-10))
    m.add(box((2.42, 0.62, 0.30), 0.03, 2), "stucco", GEL, (0, -3.0, 0.68), drop=UNDER)
    for i in range(3):
        m.add(cushion((0.79, 0.62, 0.16), 0.4, seed=i), "canvas", LINEN, (-0.8 + i * 0.8, -2.98, 0.90), drop=UNDER)
        m.add(cushion((0.79, 0.44, 0.15), 0.45, seed=i + 5), "canvas", LINEN, (-0.8 + i * 0.8, -3.30, 1.15), rot_x(82))
    m.add(box((2.5, 1.42, 0.34), 0.05, 2), "stucco", GEL, (0, -4.16, 0.72), drop=UNDER)
    for i in range(2):
        m.add(cushion((1.16, 1.24, 0.10), 0.3, seed=i + 8), "canvas", (0.80, 0.78, 0.72), (-0.6 + i * 1.2, -4.13, 0.93), drop=UNDER)
    m.add(box((1.5, 0.5, 0.05), 0.015, 2), "teakwood", (0.52, 0.48, 0.44), (0, -5.16, 0.30), grain="x")
    # twin outboards: cowl, midsection, clamp, gearcase, prop
    for x in (-0.60, 0.60):
        R = [(0.24, 0.20, 0.30), (0.26, 0.24, 0.36), (0.27, 0.26, 0.38), (0.24, 0.25, 0.37), (0.17, 0.18, 0.30), (0.05, 0.05, 0.10)]
        zz = [0.62, 0.70, 0.95, 1.18, 1.30, 1.34]
        rr = [[(x + math.copysign(abs(math.cos(a)) ** 0.7, math.cos(a)) * r[1], -5.46 + math.copysign(abs(math.sin(a)) ** 0.7, math.sin(a)) * r[2] - 0.05 * (h - 0.62), h) for a in np.arange(14) / 14 * 2 * math.pi] for r, h in zip(R, zz)]
        m.add(loft(rr, smooth=45), "plastic", (0.12, 0.12, 0.13))
        m.add(tube([(x + 0.245, -5.75, 0.80), (x + 0.262, -5.45, 0.80), (x + 0.24, -5.15, 0.80)], 0.012, 4), "stucco", (0.52, 0.09, 0.08), group=1)
        m.add(tube([(x - 0.245, -5.75, 0.80), (x - 0.262, -5.45, 0.80), (x - 0.24, -5.15, 0.80)], 0.012, 4), "stucco", (0.52, 0.09, 0.08), group=1)
        m.add(loft([[(x - 0.08, -5.72, h), (x, -5.80, h), (x + 0.08, -5.72, h), (x + 0.10, -5.40, h), (x, -5.26, h), (x - 0.10, -5.40, h)][::1] for h in (-0.45, 0.0, 0.64)]), "plastic", (0.12, 0.12, 0.13))
        m.add(box((0.30, 0.30, 0.42), 0.03, 2), "galv", (0.2, 0.2, 0.21), (x, -5.14, 0.62))
        m.add(tube([(x, -5.05, -0.50), (x, -5.45, -0.50), (x, -5.82, -0.50)], [0.03, 0.085, 0.05], 9, smooth_path=2), "plastic", (0.12, 0.12, 0.13))
    # arch with its light bar and dome, cleats, bow rail, fenders, the anchor
    for y0, y1 in ((-3.36, -2.96), (-3.02, -2.66)):
        P = spline([(-1.40, y0, 0.98), (-1.30, (y0 + y1) / 2, 1.72), (-0.98, y1, 2.10), (0, y1 + 0.02, 2.18), (0.98, y1, 2.10), (1.30, (y0 + y1) / 2, 1.72), (1.40, y0, 0.98)], 2)
        m.add(tube(P, 0.036, 8), "galv", STEEL)
    for x in (-0.7, 0, 0.7):
        m.add(tube([(x, -2.94, 2.155), (x, -2.64, 2.155)], 0.022, 6), "galv", STEEL)
    m.add(lathe([(0.20, 0), (0.21, 0.03), (0.19, 0.12), (0.10, 0.17), (0, 0.18)], 14, 40), "stucco", GEL, (0, -2.79, 2.19))
    m.add(tube([(0.42, -2.79, 2.17), (0.42, -2.85, 3.5)], [0.010, 0.004], 5), "stucco", GEL)
    P = [(s[1] * 0.90, s[0], s[5] + 0.40) for s in S if s[0] > 1.9]
    P = [(P[0][0], P[0][1] - 0.35, P[0][2] - 0.36)] + P[:-1] + [(0, 5.5, 1.70)]
    m.add(tube(P + mirror(P[:-1])[::-1], 0.015, 6), "galv", STEEL)
    for q in (2, 5, 8):
        if q < len(P) - 1:
            for sd in (-1, 1):
                x, y, h = P[q]
                m.add(tube([(sd * x, y, h), (sd * x * 1.02, y, h - 0.38)], 0.012, 5), "galv", STEEL)
    for x, y, h in ((1.36, -4.7, 1.02), (1.40, -1.6, 1.05), (0.98, 3.0, 1.22)):
        for sd in (-1, 1):
            m.add(tube([(sd * x, y - 0.11, h + 0.035), (sd * x, y - 0.05, h + 0.045), (sd * x, y + 0.05, h + 0.045), (sd * x, y + 0.11, h + 0.035)], [0.008, 0.014, 0.014, 0.008], 6), "galv", STEEL)
            m.add(box((0.03, 0.07, 0.04), 0.005, 1), "galv", STEEL, (sd * x, y, h + 0.015))
    for y in (-3.8, -0.6, 1.6):
        x = float(np.interp(y, S[:, 0], S[:, 1]))
        m.add(lathe([(0.02, -0.36), (0.075, -0.30), (0.09, -0.24), (0.09, 0.20), (0.075, 0.26), (0.02, 0.32)], 10, 50), "stucco", (0.13, 0.2, 0.34), (-x - 0.10, y, 0.56))
        m.add(tube([(-x - 0.10, y, 0.86), (-x + 0.04, y, 1.0)], 0.008, 4), "canvas", (0.6, 0.58, 0.5))
    # the name down each side of the stern, on the skin between the chine and the stripe
    HH = np.array(H)
    for sd in (1, -1):
        nu, V, U = 8, [], []
        for i in range(nu + 1):
            y = -4.62 + 2.1 * i / nu
            lo = np.array([np.interp(y, S[:, 0], HH[:, 5, a]) for a in (0, 1, 2)])
            hi = np.array([np.interp(y, S[:, 0], HH[:, 6, a]) for a in (0, 1, 2)])
            for t in (0.12, 0.94):
                q = lo + (hi - lo) * t
                V.append((sd * (q[0] + 0.012), q[1], q[2]))
                U.append((i / nu, t))
        F = [[i * 2, (i + 1) * 2, (i + 1) * 2 + 1, i * 2 + 1] for i in range(nu)]
        p = raw(V, F if sd > 0 else [f[::-1] for f in F], 60.0)
        X, UU = np.array(V), np.array(U)
        UU[:, 1] = (UU[:, 1] - 0.12) / 0.82
        if sd < 0:
            UU[:, 0] = 1 - UU[:, 0]
        p.uv01 = lambda Q, X=X, UU=UU: UU[np.argmin(((Q[:, None] - X[None]) ** 2).sum(-1), 1)]
        m.add(p, "atlas", WHITE, rect="boat_name")
    return m.done(0.5, 0.4)


@model
def dinghy(k):
    m = Model(k)
    g = (0.24, 0.25, 0.26)
    P = [(0.78, -2.35, 0.30), (0.80, -1.9, 0.30), (0.83, 0.0, 0.30), (0.80, 0.9, 0.32), (0.66, 1.6, 0.40), (0.36, 2.12, 0.50), (0, 2.30, 0.54)]
    R = [0.10, 0.24, 0.255, 0.255, 0.25, 0.24, 0.235]
    m.add(tube(P + mirror(P[:-1])[::-1], R + R[:-1][::-1], 12, smooth_path=3), "canvas", g)
    for sd in (-1, 1):
        m.add(tube([(sd * (x + 0.245 if i < 5 else x + 0.2), y, z + 0.02) for i, (x, y, z) in enumerate(P[:-1])], 0.035, 6, smooth_path=2), "canvas", (0.10, 0.10, 0.11))
        rope = spline([(sd * (P[i][0] + 0.16), P[i][1] + d, P[i][2] + (0.20 if e else 0.10)) for i, d, e in ((1, 0, 1), (1, 0.45, 0), (2, -0.9, 1), (2, -0.45, 0), (2, 0, 1), (2, 0.45, 0), (3, 0, 1), (4, 0, 1))], 3)
        m.add(tube(rope, 0.011, 5), "canvas", (0.74, 0.70, 0.58))
        m.add(tube([(sd * 0.58, -1.3, 0.50), (sd * 0.60, 0.75, 0.52)], 0.018, 6), "teakwood", WHITE)   # an oar
        m.add(box((0.15, 0.46, 0.025), 0.01, 1), "teakwood", WHITE, (sd * 0.60, 0.98, 0.525), grain="y")
    for i in range(8):
        wood(m, (0.135, 3.7 - abs(i - 3.5) * 0.10, 0.022), (-0.50 + i * 0.143, -0.25, 0.19), "teakwood", (0.46, 0.42, 0.40), b=0.003, seg=1)
    wood(m, (1.12, 0.055, 0.52), (0, -1.93, 0.42), "teakwood", b=0.012)
    for y in (-0.9, 0.45):
        wood(m, (1.24, 0.26, 0.032), (0, y, 0.45), "teakwood", b=0.008)
    b = [[(math.copysign(abs(math.cos(a)) ** 0.7, math.cos(a)) * w, -2.22 + math.copysign(abs(math.sin(a)) ** 0.7, math.sin(a)) * d, h) for a in np.arange(12) / 12 * 2 * math.pi] for w, d, h in ((0.13, 0.18, 0.55), (0.16, 0.22, 0.62), (0.17, 0.23, 0.78), (0.14, 0.20, 0.92), (0.05, 0.08, 0.97))]
    m.add(loft(b, smooth=45), "plastic", BLACK)
    m.add(box((0.11, 0.20, 0.76), 0.03, 2), "plastic", BLACK, (0, -2.25, 0.20))
    m.add(tube([(0, -2.05, 0.72), (0.05, -1.45, 0.86)], [0.014, 0.02], 7), "plastic", BLACK)
    m.add(box((0.34, 0.24, 0.24), 0.03, 2), "plastic", (0.5, 0.07, 0.05), (0.30, -1.55, 0.33))
    return m.done(0.55, 0.35)


@model
def jetski(k, tint):
    m = Model(k)
    dk = (0.10, 0.10, 0.11)
    S = _sections([(-1.35, 0.46, 0.38, 0.07, 0.18, 0.40), (-0.6, 0.54, 0.44, 0.03, 0.16, 0.44), (0.3, 0.53, 0.40, 0.03, 0.17, 0.50), (0.95, 0.38, 0.22, 0.12, 0.28, 0.60), (1.35, 0.17, 0.08, 0.30, 0.42, 0.67), (1.5, 0.05, 0.03, 0.42, 0.5, 0.68)], 2)
    rows = [[(-w, y, rz), (-(c + w) / 2, y, (cz + rz) / 2), (-c, y, cz), (0, y, kz), (c, y, cz), ((c + w) / 2, y, (cz + rz) / 2), (w, y, rz)] for y, w, c, kz, cz, rz in S]
    m.add(loft([r[::-1] for r in rows][::-1], closed=False, smooth=35), "plastic", dk)
    m.add(raw(rows[0], [list(range(7))]), "plastic", dk)
    # deck shell: footwells either side of a raised spine that runs up into the hood
    D = _sections([(-1.35, 0.46, 0.40, 0.20, 0.42), (-0.8, 0.53, 0.44, 0.20, 0.52), (0.0, 0.54, 0.47, 0.21, 0.58), (0.35, 0.53, 0.52, 0.28, 0.72), (0.75, 0.44, 0.62, 0.26, 0.86), (1.1, 0.29, 0.66, 0.17, 0.80), (1.5, 0.05, 0.685, 0.03, 0.70)], 3)
    dr = [[(-w, y, z), (-w * 0.98, y, z + 0.03), (-s - 0.03, y, max(z - 0.09, 0.32) if y < 0.4 else z + 0.02), (-s, y, z + (t - z) * 0.6), (-s * 0.6, y, t), (0, y, t + 0.02), (s * 0.6, y, t), (s, y, z + (t - z) * 0.6), (s + 0.03, y, max(z - 0.09, 0.32) if y < 0.4 else z + 0.02), (w * 0.98, y, z + 0.03), (w, y, z)] for y, w, z, s, t in D]
    m.add(loft([r for r in dr][::-1], closed=False, smooth=40), "stucco", tuple(min(1, q * 0.9) for q in tint), group=1)
    for i, (y, l, h) in enumerate(((-0.86, 0.62, 0.68), (-0.28, 0.66, 0.70))):
        m.add(cushion((0.38, l, 0.24), 0.45, seed=i), "canvas", dk, (0, y, h), rot_x(4), drop=UNDER)
    m.add(tube([(-0.40, 0.34, 1.06), (-0.22, 0.42, 1.04), (0, 0.50, 1.02), (0.22, 0.42, 1.04), (0.40, 0.34, 1.06)], 0.017, 7, smooth_path=2), "plastic", dk)
    for s in (-1, 1):
        m.add(tube([(s * 0.27, 0.40, 1.045), (s * 0.41, 0.335, 1.062)], 0.026, 8), "plastic", (0.05, 0.05, 0.05))
        m.add(cushion((0.13, 0.05, 0.10), 0.6), "plastic", dk, (s * 0.30, 0.72, 1.02))
        P = [(s * (q[1] + 0.012), q[0], q[5] - 0.01) for q in S]
        m.add(tube(P, 0.022, 6), "plastic", (0.45, 0.45, 0.46))
    m.add(box((0.22, 0.16, 0.10), 0.03, 2), "plastic", dk, (0, 0.52, 0.97), rot_x(-20))
    m.add(box((0.6, 0.34, 0.03), 0.01, 1), "plastic", dk, (0, -1.42, 0.30))
    return m.done(0.5, 0.3)


@model
def helicopter(k):
    """A light five-seater on skids: +y is the nose."""
    m = Model(k)
    gl, pt = (1.0, 1.3, 1.5), NAVY
    key = [(-1.75, 0.20, 0.24, 1.74), (-1.3, 0.50, 0.52, 1.62), (-0.6, 0.76, 0.76, 1.47), (0.3, 0.83, 0.83, 1.41), (1.1, 0.79, 0.77, 1.36), (1.75, 0.60, 0.56, 1.27), (2.2, 0.30, 0.28, 1.15), (2.38, 0.06, 0.06, 1.11)]
    Kk = np.array(key)
    dense = spline(Kk, 12)
    ys = [-1.75, -1.5, -1.2, -0.9, -0.80, -0.45, -0.12, -0.02, 0.06, 0.45, 0.84, 0.94, 1.02, 1.3, 1.6, 1.85, 2.05, 2.22, 2.33, 2.38]
    n = 32

    def ring(y, off=0.0):
        w, h, z = [np.interp(y, dense[:, 0], dense[:, i]) for i in (1, 2, 3)]
        return [(math.copysign(abs(math.cos(a)) ** 0.82, math.cos(a)) * (w + off), y, z + math.copysign(abs(math.sin(a)) ** 0.82, math.sin(a)) * (h + off)) for a in np.arange(n) / n * 2 * math.pi]
    rings = [ring(y) for y in ys]
    V = [v for r in rings for v in r]
    G, Pn, blackout = [], [], []
    for i in range(len(ys) - 1):
        for j in range(n):
            f = [i * n + j, (i + 1) * n + j, (i + 1) * n + (j + 1) % n, i * n + (j + 1) % n]
            y, a = (ys[i] + ys[i + 1]) / 2, (j + 0.5) / n * 360
            side = min(abs(a - 0), abs(a - 180), abs(a - 360))
            up = a < 180
            door = (-0.80 < y < -0.12 or 0.06 < y < 0.84) and up and 8 < side < 50
            nose = y > 1.02 and (up and side > 4 or (not up and y > 1.6 and side < 40)) and not (up and abs(a - 90) < 6)
            top = 0.06 < y < 0.84 and up and 62 < side < 84
            (G if door or nose or top else Pn).append(f[::-1])
    m.add(raw(V, Pn, 60.0), "stucco", tuple(q * 0.62 for q in pt))
    m.add(raw([tuple(np.array(v) * [0.988, 1, 1] - [0, 0, 0.0]) for v in V], G, 60.0), "glass", gl)
    m.add(raw(rings[0], [list(range(n))]), "stucco", tuple(q * 0.62 for q in pt))
    # door outlines, handles, a white cheat line with the registration in it
    for sd in (-1, 1):
        for y0, y1 in ((-0.86, -0.06), (0.0, 0.90)):
            R = [ring(y, 0.004) for y in (y0, y1)]
            js = list(range(0, 11)) if sd > 0 else list(range(16, 5, -1))
            lo = (n - 3) if sd > 0 else 19
            path = [R[0][lo % n]] + [R[0][j % n] for j in js[:9]] + [R[1][j % n] for j in js[:9][::-1]] + [R[1][lo % n]]
            m.add(tube(path, 0.007, 4, closed=True), "plastic", BLACK, lm=0.6)
            h = np.array(ring(y0 + 0.12, 0.012)[(n - 1) if sd > 0 else 17])
            m.add(box((0.02, 0.13, 0.03), 0.008, 1), "galv", STEEL, h)
        nu, V, U = 6, [], []
        for i in range(nu + 1):
            r = ring(-0.98 + 1.36 * i / nu, 0.016)
            for q, t in ((n - 1, 0.0), (0, 1.0)) if sd > 0 else ((17, 0.0), (16, 1.0)):
                V.append(tuple(np.array(r[q]) - [0, 0, 0.03]))
                U.append((i / nu if sd > 0 else 1 - i / nu, t))
        F = [[i * 2, (i + 1) * 2, (i + 1) * 2 + 1, i * 2 + 1] for i in range(nu)]
        p = raw(V, F if sd > 0 else [f[::-1] for f in F], 60.0)
        p.uv01 = lambda Q, X=np.array(V), UU=np.array(U): UU[np.argmin(((Q[:, None] - X[None]) ** 2).sum(-1), 1)]
        m.add(p, "atlas", WHITE, rect="heli_reg")
    # engine cowl, intakes, exhaust, boom, fin, stabiliser
    cw = [[(math.copysign(abs(math.cos(a)) ** 0.7, math.cos(a)) * w, y, z + math.copysign(abs(math.sin(a)) ** 0.7, math.sin(a)) * h) for a in np.arange(16) / 16 * 2 * math.pi] for y, w, h, z in ((0.62, 0.10, 0.05, 2.18), (0.45, 0.30, 0.16, 2.20), (0.0, 0.40, 0.25, 2.24), (-0.8, 0.40, 0.27, 2.20), (-1.5, 0.28, 0.22, 2.04), (-1.95, 0.16, 0.15, 1.92))]
    m.add(loft(cw, smooth=45), "stucco", tuple(q * 0.62 for q in pt))
    for sd in (-1, 1):
        m.add(box((0.03, 0.34, 0.16), 0.02, 2), "plastic", BLACK, (sd * 0.39, 0.02, 2.27))
        for q in range(4):
            m.add(box((0.02, 0.30, 0.012), 0), "galv", STEEL, (sd * 0.408, 0.02, 2.215 + q * 0.037), lump="lv%d" % sd)
        m.add(tube([(sd * 0.16, -1.3, 2.20), (sd * 0.20, -1.65, 2.30), (sd * 0.24, -1.92, 2.36)], [0.085, 0.085, 0.095], 10, smooth_path=2), "galv", (0.22, 0.19, 0.17))
    m.add(tube([(0, -1.55, 1.82), (0, -2.6, 1.90), (0, -4.2, 2.02), (0, -5.75, 2.14)], [0.27, 0.215, 0.15, 0.095], 14, smooth_path=1), "stucco", tuple(q * 0.62 for q in pt))
    for y in (-2.3, -3.3, -4.3):
        r = float(np.interp(-y, [1.55, 2.6, 4.2, 5.75], [0.27, 0.215, 0.15, 0.095])) + 0.004
        z = float(np.interp(-y, [1.55, 2.6, 4.2, 5.75], [1.82, 1.90, 2.02, 2.14]))
        m.add(lathe([(r, -0.05), (r, 0.05)], 14, caps=False), "stucco", (0.52, 0.44, 0.2), (0, y, z), rot_x(86))
    def foil(c, t):
        return [(-t * 0.7, -c * 0.18), (0, -c * 0.5), (t * 0.7, -c * 0.18), (t, c * 0.15), (t * 0.5, c * 0.42), (0, c * 0.5), (-t * 0.5, c * 0.42), (-t, c * 0.15)]
    fin = [[(x, -5.42 - (z - 1.9) * 0.42 + y, z) for x, y in foil(c, 0.035)] for z, c in ((1.62, 0.34), (1.9, 0.52), (2.2, 0.62), (2.75, 0.50), (3.12, 0.34), (3.16, 0.30))]
    m.add(loft(fin, smooth=50), "stucco", (0.52, 0.44, 0.2))
    st = [[(x, -4.85 + y, 2.05 + z) for z, y in foil(c, 0.022)] for x, c in ((-0.86, 0.26), (-0.8, 0.34), (0.8, 0.34), (0.86, 0.26))]
    m.add(loft(st, smooth=50), "stucco", tuple(q * 0.62 for q in pt))
    for sd in (-1, 1):
        m.add(box((0.018, 0.40, 0.30), 0.006, 1), "stucco", (0.52, 0.44, 0.2), (sd * 0.86, -4.88, 2.07))
    # tail rotor
    m.add(tube([(0.04, -5.68, 2.18), (0.24, -5.68, 2.18)], [0.05, 0.035], 9), "galv", STEEL)
    for q in (25, 205):
        m.add(box((0.018, 0.82, 0.10), 0.006, 1), "plastic", BLACK, (0.20, -5.68 + math.cos(math.radians(q)) * 0.45, 2.18 + math.sin(math.radians(q)) * 0.45), rot_x(q))
        m.add(box((0.02, 0.10, 0.102), 0.004, 1), "stucco", (0.52, 0.10, 0.06), (0.20, -5.68 + math.cos(math.radians(q)) * 0.82, 2.18 + math.sin(math.radians(q)) * 0.82), rot_x(q))
    # mast, swashplate, head, blades that droop
    m.add(lathe([(0.16, 2.40), (0.13, 2.52), (0.055, 2.55), (0.055, 2.62), (0.15, 2.63), (0.15, 2.66), (0.055, 2.67), (0.05, 2.84), (0.12, 2.86), (0.13, 2.92), (0.06, 2.97), (0, 2.98)], 14, 35), "galv", STEEL, (0, -0.2, 0))
    for q in (24, 144, 264):
        R = rot_z(q)
        P = []
        for t in np.linspace(0, 1, 6):
            x = 0.32 + 4.62 * t
            zc = 2.90 + 0.02 * t - 0.26 * t * t
            c = 0.21 if t > 0.03 else 0.12
            P.append([tuple(R @ np.array([x, y, zc + z]) + [0, -0.2, 0]) for y, z in ((-c / 2, 0), (-c * 0.25, 0.014), (c * 0.2, 0.012), (c / 2, 0), (c * 0.2, -0.010), (-c * 0.25, -0.012))])
        m.add(loft(P, smooth=50), "plastic", (0.16, 0.16, 0.17))
        e = P[-1]
        m.add(tube([tuple(R @ np.array([0.08, 0, 2.90]) + [0, -0.2, 0]), tuple(R @ np.array([0.42, 0, 2.90]) + [0, -0.2, 0])], [0.05, 0.032], 8), "galv", STEEL)
        a = R @ np.array([0.0, 0.09, 0]) + [0, -0.2, 0]
        b = R @ np.array([0.22, 0.12, 0]) + [0, -0.2, 0]
        m.add(tube([(a[0], a[1], 2.65), (b[0], b[1], 2.88)], 0.010, 5), "galv", STEEL)
        del e
    # skids
    for s in (-1, 1):
        m.add(tube([(s * 0.98, 2.28, 0.36), (s * 0.98, 2.05, 0.16), (s * 0.98, 1.75, 0.055), (s * 0.98, 0.5, 0.045), (s * 0.98, -1.55, 0.045)], 0.042, 8, smooth_path=2), "galv", STEEL)
        m.add(box((0.17, 0.62, 0.02), 0.006, 1), "plastic", BLACK, (s * 0.98, 0.45, 0.50))
        for y in (0.76, 0.14):
            m.add(tube([(s * 0.98, y, 0.05), (s * 0.98, y, 0.50)], 0.012, 5), "galv", STEEL)
    for y in (0.98, -0.78):
        m.add(tube([(-0.98, y, 0.05), (-0.90, y, 0.36), (-0.62, y, 0.66), (0, y, 0.72), (0.62, y, 0.66), (0.90, y, 0.36), (0.98, y, 0.05)], 0.036, 7, smooth_path=2), "galv", STEEL)
    m.add(tube([(0.12, 1.95, 0.92), (0.12, 2.35, 0.86), (0.12, 2.62, 0.90)], 0.012, 5), "galv", STEEL)
    m.add(lathe([(0.05, 0), (0.07, 0.03), (0.05, 0.08), (0, 0.10)], 9), "emissive", (0.6, 0.06, 0.04), (0, -0.9, 2.47))
    # what shows through the glass: seats and a binnacle
    for x, y in ((-0.34, 0.45), (0.34, 0.45), (-0.34, -0.5), (0.34, -0.5)):
        pass
    return m.done(0.5, 0.4)


def _wheel(m, at, r, w, side):
    m.add(lathe([(r * 0.52, -w / 2), (r * 0.86, -w / 2), (r * 0.98, -w * 0.36), (r, -w * 0.15), (r, w * 0.15), (r * 0.98, w * 0.36), (r * 0.86, w / 2), (r * 0.52, w / 2)], 18, 35, caps=False), "plastic", TIRE, at, rot_y(90))
    m.add(lathe([(r * 0.54, 0.0), (r * 0.52, w * 0.44), (r * 0.42, w * 0.30), (r * 0.22, w * 0.42), (r * 0.12, w * 0.52), (0, w * 0.54)], 14, 30, caps=False), "galv", (0.55, 0.55, 0.56), at, rot_y(90 * side))


@model
def golf_cart(k):
    m = Model(k)
    c = (0.56, 0.56, 0.54)
    body = _sections([(-1.14, 0.50, 0.40, 0.58), (-1.06, 0.57, 0.32, 0.66), (-0.4, 0.58, 0.30, 0.64), (-0.32, 0.58, 0.30, 0.40), (0.42, 0.58, 0.28, 0.40), (0.55, 0.57, 0.28, 0.86), (0.85, 0.54, 0.30, 0.92), (1.08, 0.46, 0.34, 0.76), (1.16, 0.36, 0.40, 0.62)], 2)
    rings = [[(-w, y, a), (w, y, a), (w * 1.02, y, a + (b - a) * 0.6), (w * 0.9, y, b), (-w * 0.9, y, b), (-w * 1.02, y, a + (b - a) * 0.6)] for y, w, a, b in body]
    m.add(loft([r[::-1] for r in rings], smooth=38), "stucco", c)
    m.add(box((1.0, 0.78, 0.012), 0), "plastic", BLACK, (0, 0.05, 0.405))
    for i, y in enumerate((-0.12, -0.86)):
        m.add(box((1.0, 0.46, 0.22), 0.02, 1), "stucco", c, (0, y, 0.56))
        m.add(cushion((1.02, 0.48, 0.15), 0.35, seed=i), "canvas", (0.52, 0.42, 0.32), (0, y + 0.02, 0.73), drop=UNDER)
        m.add(cushion((1.02, 0.44, 0.13), 0.35, seed=i + 3), "canvas", (0.52, 0.42, 0.32), (0, y - 0.25, 1.0), rot_x(80))
        for s in (-1, 1):
            m.add(tube([(s * 0.52, y + 0.18, 0.62), (s * 0.54, y + 0.18, 0.94), (s * 0.53, y - 0.24, 0.98)], 0.014, 6, smooth_path=2), "galv", STEEL)
    for s in (-1, 1):
        for a, b in (((s * 0.52, 0.60, 0.86), (s * 0.50, 0.30, 1.90)), ((s * 0.53, -1.04, 0.64), (s * 0.50, -0.96, 1.90))):
            m.add(tube([a, b], 0.019, 7), "galv", STEEL)
        for y in (0.76, -0.76):
            _wheel(m, (s * 0.50, y, 0.235), 0.235, 0.17, s)
            m.add(tube([(s * 0.585, y + math.cos(a) * 0.29, 0.235 + math.sin(a) * 0.29) for a in np.linspace(0.05, math.pi - 0.05, 8)], 0.022, 5), "plastic", BLACK)
        m.add(lathe([(0.075, 0), (0.07, 0.03), (0, 0.045)], 12, 45), "emissive", (0.7, 0.68, 0.6), (s * 0.34, 1.085, 0.70), rot_x(-78))
    m.add(box((1.24, 2.02, 0.055), 0.026, 3), "canvas", (0.11, 0.34, 0.36), (0, -0.33, 1.925))
    for i in range(12):
        m.add(raw([(-0.62, -1.33 + i * 0.167, 1.91), (-0.62, -1.33 + (i + 0.94) * 0.167, 1.91), (-0.63, -1.33 + (i + 0.5) * 0.167, 1.80)], [[0, 1, 2], [2, 1, 0]]), "canvas", (0.85, 0.82, 0.74), lump="fr0")
        m.add(raw([(0.62, -1.33 + i * 0.167, 1.91), (0.62, -1.33 + (i + 0.94) * 0.167, 1.91), (0.63, -1.33 + (i + 0.5) * 0.167, 1.80)], [[0, 1, 2], [2, 1, 0]]), "canvas", (0.85, 0.82, 0.74), lump="fr1")
    quads(m, [[(-0.49, 0.585, 0.92), (0.49, 0.585, 0.92), (0.475, 0.34, 1.80), (-0.475, 0.34, 1.80)][::-1]], "glass", (0.9, 1.1, 1.3), two=0.008)
    m.add(tube([(-0.24 + math.cos(a) * 0.16, 0.30 + math.sin(a) * 0.09, 0.98 + math.sin(a) * 0.13) for a in np.linspace(0, 2 * math.pi, 15)[:-1]], 0.012, 6, closed=True), "plastic", BLACK)
    m.add(tube([(-0.24, 0.30, 0.98), (-0.24, 0.55, 0.72)], 0.018, 6), "plastic", BLACK)
    m.add(box((1.12, 0.05, 0.10), 0.02, 2), "plastic", BLACK, (0, 1.19, 0.44))
    # somebody's clubs
    m.add(tube([(0.18, -1.22, 0.55), (0.18, -1.30, 1.25)], [0.10, 0.12], 10), "canvas", (0.36, 0.09, 0.07))
    for i, (x, y) in enumerate(((0.13, -1.28), (0.20, -1.34), (0.23, -1.28))):
        m.add(tube([(x, y, 1.2), (x + 0.01, y - 0.03, 1.46)], 0.007, 5), "galv", STEEL)
        m.add(cushion((0.08, 0.11, 0.07), 0.8, seed=i), "galv" if i else "plastic", STEEL if i else BLACK, (x + 0.01, y - 0.05, 1.48))
    return m.done(0.5, 0.35)


@model
def container(k, tint, open_ends, L):
    m = Model(k)
    W, H = 2.44, 2.6
    dk = tuple(t * 0.82 for t in tint)
    # corrugation, pressed: 36 mm deep on a 278 mm pitch
    n = int((L - 0.3) / 0.278)
    y0 = -n * 0.278 / 2
    prof = [(-L / 2 + 0.1, 0.0)]
    for i in range(n):
        y = y0 + i * 0.278
        prof += [(y + 0.0, 0.0), (y + 0.072, 0.0), (y + 0.14, 0.036), (y + 0.21, 0.036)]
    prof += [(y0 + n * 0.278, 0.0), (L / 2 - 0.1, 0.0)]

    def panel(P, z0, z1, place, flip):
        V = [place(y, d, z) for y, d in P for z in (z0, z1)]
        F = [[i * 2, i * 2 + 2, i * 2 + 3, i * 2 + 1] for i in range(len(P) - 1)]
        return raw(V, [f[::-1] for f in F] if flip else F, 20.0)
    for s in (-1, 1):
        m.add(panel(prof, 0.16, H - 0.10, lambda y, d, z: (s * (W / 2 - 0.02 - d), y, z), s < 0), "paint_metal", tint)
        if open_ends:
            m.add(panel(prof, 0.12, H - 0.08, lambda y, d, z: (s * (W / 2 - 0.045 - d), y, z), s > 0), "paint_metal", tint)
        for z, h in ((0.09, 0.16), (H - 0.06, 0.10)):
            m.add(box((0.07, L - 0.1, h), 0.008, 1), "paint_metal", dk, (s * (W / 2 - 0.035), 0, z))
    roof = [(y, d) for y, d in prof]
    V = [(x, y, H - 0.02 - d * 0.55) for y, d in roof for x in (-W / 2 + 0.05, W / 2 - 0.05)]
    m.add(raw(V, [[i * 2, i * 2 + 1, i * 2 + 3, i * 2 + 2] for i in range(len(roof) - 1)], 20.0), "paint_metal", tint)
    if open_ends:
        quads(m, [[(-W / 2 + 0.05, -L / 2 + 0.05, H - 0.08), (-W / 2 + 0.05, L / 2 - 0.05, H - 0.08), (W / 2 - 0.05, L / 2 - 0.05, H - 0.08), (W / 2 - 0.05, -L / 2 + 0.05, H - 0.08)]], "paint_metal", dk)
        q = 10
        for i in range(q):
            x = -W / 2 + 0.06 + (W - 0.12) * (i + 0.5) / q
            m.add(box(((W - 0.12) / q - 0.006, L - 0.06, 0.03), 0), "planks", (0.4, 0.38, 0.35), (x, 0, 0.105), grain="y", drop=lambda p, nn: nn[2] < 0.5)
    m.add(box((W - 0.02, L - 0.04, 0.09), 0), "paint_metal", dk, (0, 0, 0.045), drop=lambda p, nn: nn[2] > 0.5)
    for sx in (-1, 1):
        for sy in (-1, 1):
            m.add(box((0.13, 0.13, H - 0.2), 0.01, 1), "paint_metal", dk, (sx * (W / 2 - 0.065), sy * (L / 2 - 0.065), H / 2))
            for z in (0.06, H - 0.055):
                m.add(box((0.17, 0.18, 0.12), 0.012, 1), "paint_metal", tuple(t * 0.7 for t in tint), (sx * (W / 2 - 0.082), sy * (L / 2 - 0.086), z))
                m.add(box((0.004, 0.06, 0.04), 0), "plastic", (0.02, 0.02, 0.02), (sx * (W / 2 + 0.0045), sy * (L / 2 - 0.086), z))
    for sy in (-1, 1):
        for z, h in ((0.09, 0.16), (H - 0.06, 0.11)):
            m.add(box((W - 0.2, 0.08, h), 0.008, 1), "paint_metal", dk, (0, sy * (L / 2 - 0.045), z))

        def leaf(sx, R, at):
            """One door: a pressed panel, two locking bars with cams, brackets and handles, four hinges."""
            w = W / 2 - 0.10
            q = Model(k)
            q.add(box((w, 0.05, H - 0.32), 0.008, 1), "paint_metal", tint)
            for z in (-0.72, 0.0, 0.72):
                for f in (-1, 1):
                    q.add(box((w - 0.18, 0.02, 0.52), 0), "paint_metal", dk, (0, f * 0.022, z))
            for x in (-w * 0.27, w * 0.27):
                q.add(tube([(x, -0.062, -H / 2 + 0.12), (x, -0.062, H / 2 - 0.12)], 0.018, 7), "galv", STEEL)
                for z in (-0.95, -0.35, 0.35, 0.95):
                    q.add(box((0.09, 0.03, 0.05), 0), "galv", STEEL, (x, -0.045, z))
                q.add(tube([(x, -0.075, -0.18), (x + 0.24, -0.085, -0.20)], 0.012, 5), "galv", STEEL)
                q.add(box((0.05, 0.03, 0.08), 0), "galv", STEEL, (x + 0.22, -0.055, -0.2))
            for z in (-0.95, -0.35, 0.35, 0.95):
                q.add(box((0.10, 0.03, 0.12), 0), "paint_metal", dk, (sx * (w / 2 - 0.02), -0.035, z))
            for p in q.parts:
                p["V"] = p["V"] @ R.T + at
                p["N"], p["fn"] = p["N"] @ R.T, p["fn"] @ R.T
                m.parts.append(p)
        for sx in (-1, 1):
            if open_ends:
                a = -28 * sx * sy + (180 if sy > 0 else 0)
                leaf(sx if sy < 0 else -sx, rot_z(a), np.array([sx * (W / 2 + 0.48), sy * (L / 2 + 0.28), H / 2]))
            else:
                leaf(sx if sy < 0 else -sx, rot_z(180 if sy > 0 else 0), np.array([sx * (W / 4 - 0.045), sy * (L / 2 - 0.035), H / 2]))
    return m.done(0.5, 0.35)


@model
def tank(k, r, h, tint):
    m = Model(k)
    m.add(lathe([(r, 0.10), (r, h * 0.5), (r, h), (r * 0.97, h + 0.03), (r * 0.6, h + 0.25), (0.22, h + 0.33)], 28, 30, caps=False), "paint_metal", tint)
    m.add(lathe([(r + 0.12, 0), (r + 0.12, 0.10), (r, 0.12)], 24, 30, caps=False), "concrete", (0.62, 0.61, 0.58))
    for z in (0.16, h * 0.36, h * 0.68, h - 0.02):
        m.add(lathe([(r - 0.002, -0.035), (r + 0.02, -0.03), (r + 0.02, 0.03), (r - 0.002, 0.035)], 28, 30, caps=False), "paint_metal", tuple(q * 0.86 for q in tint), (0, 0, z))
    m.add(lathe([(0.24, h + 0.32), (0.24, h + 0.42), (0.27, h + 0.43), (0.27, h + 0.46), (0, h + 0.48)], 14, 30, caps=False), "galv", STEEL)
    for x in (-0.21, 0.21):
        m.add(tube([(x, -r - 0.14, 0.05), (x, -r - 0.14, h + 0.95), (x, -r + 0.10, h + 1.05), (x, -r + 0.42, h + 0.72), (x, -r + 0.42, h + 0.16)], 0.02, 7, smooth_path=1), "galv", STEEL)
        for z in (0.5, h * 0.5, h - 0.25):
            m.add(tube([(x, -r - 0.14, z), (x, -r + 0.02, z)], 0.014, 5), "galv", STEEL)
    for i in range(int((h + 0.2) / 0.28)):
        m.add(tube([(-0.21, -r - 0.14, 0.32 + i * 0.28), (0.21, -r - 0.14, 0.32 + i * 0.28)], 0.012, 5), "galv", STEEL)
    m.add(tube([(r * 0.7, -r * 0.7, 0.42), (r * 0.7 + 0.24, -r * 0.7 - 0.24, 0.42), (r * 0.7 + 0.24, -r * 0.7 - 0.24, 0.08)], 0.05, 9, smooth_path=2), "paint_metal", tint)
    m.add(tube([(r * 0.7 + 0.13 + math.cos(a) * 0.085, -r * 0.7 - 0.13 + math.sin(a) * 0.085, 0.60) for a in np.linspace(0, 2 * math.pi, 11)[:-1]], 0.009, 5, closed=True), "paint_metal", (0.5, 0.08, 0.05))
    m.add(tube([(r * 0.7 + 0.13, -r * 0.7 - 0.13, 0.42), (r * 0.7 + 0.13, -r * 0.7 - 0.13, 0.60)], 0.014, 6), "galv", STEEL)
    return m.done(0.4, 0.3)


@model
def drum(k, tint):
    m = Model(k)
    p = [(0.275, 0.012), (0.29, 0.0), (0.297, 0.012), (0.287, 0.03), (0.287, 0.27)]
    for z in (0.295, 0.585):
        p += [(0.289, z - 0.012), (0.302, z), (0.302, z + 0.012), (0.289, z + 0.024)]
    p += [(0.287, 0.85), (0.297, 0.868), (0.29, 0.882), (0.275, 0.872), (0.272, 0.852), (0.0, 0.852)]
    m.add(lathe(p, 20, 35, caps=False), "paint_metal", tint)
    m.add(lathe([(0.036, 0), (0.036, 0.016), (0.0, 0.018)], 9, 40, caps=False), "galv", STEEL, (0.17, 0.05, 0.853))
    m.add(lathe([(0.02, 0), (0.02, 0.012), (0.0, 0.013)], 8, 40, caps=False), "galv", STEEL, (-0.18, -0.05, 0.853))
    return m.done(0.4, 0.15)


@model
def crate(k, s):
    """Slatted sides on corner posts, 易碎 stencilled on two of them."""
    m = Model(k)
    x, y, z = s
    m.add(box((x - 0.05, y - 0.05, z - 0.04), 0), "atlas", WHITE, (0, 0, z / 2), rect="crate", drop=UNDER)
    n = max(2, round(z / 0.2))
    t = (0.58, 0.52, 0.46)
    for i in range(n):
        h = z / n - 0.014
        zz = z * (i + 0.5) / n
        if i == n // 2 and n > 2:
            continue
        for f in (-1, 1):
            wood(m, (x, 0.02, h), (0, f * (y / 2 - 0.012), zz), "teakwood", tuple(q * (0.92 + 0.05 * ((i * 3 + f) % 4)) for q in t), b=0.003, seg=1)
            wood(m, (0.02, y, h), (f * (x / 2 - 0.012), 0, zz), "teakwood", tuple(q * (0.92 + 0.05 * ((i * 5 + f) % 4)) for q in t), b=0.003, seg=1)
    for sx in (-1, 1):
        for sy in (-1, 1):
            wood(m, (0.075, 0.024, z), (sx * (x / 2 - 0.037), sy * (y / 2 + 0.006), z / 2), "teakwood", t, b=0.003, seg=1)
            wood(m, (0.024, 0.075, z), (sx * (x / 2 + 0.006), sy * (y / 2 - 0.037), z / 2), "teakwood", t, b=0.003, seg=1)
    q = max(3, round(y / 0.16))
    for i in range(q):
        wood(m, (x + 0.02, y / q - 0.008, 0.022), (0, -y / 2 + y * (i + 0.5) / q, z - 0.008), "teakwood", tuple(e * (0.92 + 0.04 * (i * 7 % 5)) for e in t), b=0.003, seg=1)
    return m.done(0.45, 0.15)


@model
def generator(k):
    m = Model(k)
    c = (0.50, 0.41, 0.12)
    m.add(box((1.3, 2.8, 1.22), 0.05, 3), "paint_metal", c, (0, 0, 0.78), drop=UNDER)
    m.add(box((1.5, 3.0, 0.16), 0.012, 1), "paint_metal", (0.13, 0.13, 0.14), (0, 0, 0.10))
    for s in (-1, 1):
        m.add(box((0.16, 0.5, 0.10), 0.01, 1), "plastic", (0.03, 0.03, 0.03), (s * 0.68, 0, 0.10))
        for y in (-0.88, 0.02, 0.92):
            m.add(box((0.022, 0.82, 1.02), 0.01, 1), "paint_metal", tuple(q * 1.08 for q in c), (s * 0.652, y, 0.78))
            for i in range(8):
                m.add(box((0.045, 0.62, 0.012), 0), "paint_metal", tuple(q * 0.8 for q in c), (s * 0.664, y, 0.50 + i * 0.075), rot_y(s * 38), lump="l%d%d" % (s, int(y * 9)))
            m.add(box((0.02, 0.03, 0.12), 0.005, 1), "plastic", BLACK, (s * 0.672, y + 0.34, 1.16))
            for z in (0.42, 1.14):
                m.add(tube([(s * 0.668, y - 0.41, z - 0.05), (s * 0.668, y - 0.41, z + 0.05)], 0.012, 6), "galv", STEEL)
    m.add(box((0.62, 0.02, 0.42), 0.01, 1), "plastic", BLACK, (0, -1.41, 0.98))
    for i in range(3):
        m.add(lathe([(0.045, 0), (0.045, 0.01), (0, 0.012)], 12, 40, caps=False), "emissive", (0.6, 0.6, 0.56), (-0.18 + i * 0.18, -1.422, 1.06), rot_x(90), emit=0.3)
    m.add(lathe([(0.03, 0), (0.028, 0.03), (0, 0.032)], 10, 40, caps=False), "emissive", (0.6, 0.05, 0.03), (0.2, -1.422, 0.88), rot_x(90))
    m.add(tube([(0.3, 0.9, 1.36), (0.3, 0.9, 1.5)], 0.11, 12), "galv", (0.3, 0.27, 0.25))
    m.add(tube([(0.3, 0.55, 1.62), (0.3, 1.25, 1.62)], 0.15, 14), "rust", WHITE)
    m.add(tube([(0.3, 1.25, 1.62), (0.3, 1.5, 1.64), (0.3, 1.58, 1.9), (0.3, 1.58, 2.35), (0.3, 1.68, 2.52)], 0.06, 9, smooth_path=2), "rust", WHITE)
    for y in (-0.8, 0.4):
        m.add(tube([(-0.05, y - 0.05, 1.39), (-0.05, y - 0.03, 1.46), (-0.05, y + 0.03, 1.46), (-0.05, y + 0.05, 1.39)], 0.012, 5), "galv", STEEL)
    return m.done(0.45, 0.3)
