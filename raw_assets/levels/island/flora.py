"""Deep Water's plants: coconut palms with folded fronds, frangipani, bougainvillea over the walls,
sea grape, bananas, agave, ferns in the groves and grass at the edges of the sand. All alpha-cut
cards lit at their corners by the bake; palm trunks are solid."""
import math

import numpy as np

from plan import CABANAS, H, HELI, HELI_Z, PATHS, covered, gz, headland, path_info, shore

GREEN = (0.50, 0.52, 0.46)


def _v(a):
    return np.asarray(a, float)


def frond(k, root, az, lift, L, width, tint, rng, droop=1.15):
    """One coconut frond: a folded strip that climbs, arches and hangs. The painted midrib is the fold."""
    n = 5
    u0, v0, u1, v1 = k.rect("foliage_a", "palm")
    d = np.array([math.cos(az), math.sin(az), 0.0])
    side = np.array([-d[1], d[0], 0.0])
    ts = np.linspace(0, 1, n + 1)
    ang = lift - droop * ts ** 1.25 * 1.55
    P = [root]
    for i in range(n):
        a = (ang[i] + ang[i + 1]) / 2
        P.append(P[-1] + (d * math.cos(a) + np.array([0, 0, math.sin(a)])) * L / n)
    P = np.array(P)
    roll = rng.uniform(-0.35, 0.35)
    rib = (150 - 62 * np.sin(ts * 2.2) + 96 * ts * ts) / 352.0
    V, W, U = [], [], []
    for i, t in enumerate(ts):
        a = ang[i]
        up = np.array([0, 0, 1.0]) * math.cos(a) - d * math.sin(a)
        fold = 0.55 - 0.9 * t * 0.5
        s1 = side * math.cos(roll) + up * math.sin(roll)
        n1 = up * math.cos(roll) - side * math.sin(roll)
        a1 = (s1 * math.cos(fold) - n1 * math.sin(fold) * 0.9)
        a2 = (-s1 * math.cos(fold) - n1 * math.sin(fold) * 0.9)
        V += [P[i] + a1 * width * rib[i], P[i], P[i] + a2 * width * (1 - rib[i]) * 0.9]
        W += [(0.25 + 1.1 * t, 0)] * 3
        u = u0 + (u1 - u0) * t
        U += [(u, 1 - v0), (u, 1 - (v0 + (v1 - v0) * rib[i])), (u, 1 - v1)]
    ph = float(np.dot(root[:2], (0.37, 0.61)) % 6.283) + az * 0.4
    W = np.array([(w[0], ph) for w in W], np.float32)
    faces, uvs = [], []
    for i in range(n):
        for j in (0, 1):
            f = [i * 3 + j, (i + 1) * 3 + j, (i + 1) * 3 + j + 1, i * 3 + j + 1]
            faces.append(f)
            uvs.append(np.array([U[q] for q in f]))
    g = np.linspace(0.92, 1.12, n + 1).repeat(3)[:, None]
    k.raw(np.array(V), faces, uvs, "foliage_a", vtint=np.asarray(tint, np.float32) * g, vwind=W, tint=tint, smooth=True)


def palm(k, x, y, h, rng, lean=None, n=15, z=None, scale=1.0):
    z = gz(x, y) if z is None else z
    az, ln = lean if lean else (rng.uniform(0, 6.28), rng.uniform(0.04, 0.2) * h)
    pts, seg = [], 7
    for i in range(seg + 1):
        t = i / seg
        o = ln * (t ** 1.7)
        pts.append(np.array([x + math.cos(az) * o, y + math.sin(az) * o, z - 0.35 + (h + 0.35) * t]))
    r = [0.27, 0.19, 0.155, 0.14, 0.13, 0.125, 0.12, 0.125]
    keep = (k.kind, k.lm)
    k.kind, k.lm = "main", 0.5
    a = np.linspace(0, 2 * math.pi, 9)
    V, F, U = [], [], []
    for i, p in enumerate(pts):
        for q in a:
            V.append(p + np.array([math.cos(q), math.sin(q), 0]) * r[i] * scale)
    for i in range(seg):
        for j in range(8):
            f = [i * 9 + j, i * 9 + j + 1, (i + 1) * 9 + j + 1, (i + 1) * 9 + j]
            F.append(f)
            U.append(np.array([(0.5 + (q % 9) / 8 * 0.42, (q // 9) * h / seg / 2.5) for q in f]))  # the clean half of the bark, its rings level
    k.raw(np.array(V), F, U, "palm_bark", tint=(0.50, 0.45, 0.385), smooth=True)
    k.kind, k.lm = "detail", 0.4
    top = pts[-1]
    if h > 3:
        for i in range(rng.integers(3, 7)):
            q = rng.uniform(0, 6.28)
            c = top + [math.cos(q) * 0.22, math.sin(q) * 0.22, -0.22 - rng.uniform(0, 0.14)]
            k.lathe(c - [0, 0, 0.13], [(0.02, 0), (0.1, 0.05), (0.13, 0.14), (0.09, 0.24), (0.01, 0.28)], "plastic", (0.34, 0.40, 0.12) if rng.random() < 0.7 else (0.36, 0.24, 0.12), sides=7)
    k.kind, k.lm = keep
    # trunk colliders: two cylinders follow the lean
    for p, q in ((pts[0], pts[3]), (pts[3], pts[6])):
        d = q - p
        L = float(np.linalg.norm(d))
        yaw = math.degrees(math.atan2(d[1], d[0])) - 90
        k.col((p + q) / 2, (0.32, 0.32, L), "wood", yaw, rx=-math.degrees(math.atan2(math.hypot(d[0], d[1]), d[2])), shape="cyl")
    kk = k.kind
    k.kind = "foliage"
    L0 = rng.uniform(2.9, 3.5) * scale
    for i in range(n):
        q = i * 2.39996 + rng.uniform(-0.15, 0.15)
        t = i / (n - 1)
        lift = 1.25 - 1.55 * t + rng.uniform(-0.1, 0.1)
        dry = i >= n - 2 and rng.random() < 0.6
        tint = np.array((0.60, 0.50, 0.30) if dry else GREEN) * rng.uniform(0.9, 1.12)
        frond(k, top + [math.cos(q) * 0.08, math.sin(q) * 0.08, 0.05], q, lift, L0 * (1.05 - 0.2 * abs(t - 0.55)), 1.25 * scale, tint, rng, droop=0.72 + 0.35 * t)
    k.kind = kk


def spray(k, p, r, n, rect, w, h, rng, atlas="foliage_a", tint=GREEN, wind=0.25, up=0.6, spread=1.0):
    """Cards bursting out of a point: bushes, flower masses, tree crowns."""
    p = _v(p)
    for i in range(n):
        q = i * 2.39996 + rng.uniform(-0.4, 0.4)
        e = rng.uniform(-0.25, 1.1) * up
        d = np.array([math.cos(q) * math.cos(e), math.sin(q) * math.cos(e), math.sin(e)])
        b = p + d * r * rng.uniform(0.15, 0.6) * spread
        s = rng.uniform(0.8, 1.2)
        u = d * 0.75 + np.array([0, 0, 0.6])
        rt = np.cross(d, [0, 0, 1.0]) + rng.uniform(-0.3, 0.3, 3)
        t = np.asarray(tint) * rng.uniform(0.86, 1.14)
        k.card(b - u * h * 0.2, rt, u, w * s, h * s, atlas, rect, tint=tuple(t), wind=(wind * 0.3, wind), flip=rng.random() < 0.5, kind="foliage")


def fan(k, p, s, rng):
    """A potted fan palm / areca: short arching fronds."""
    p = _v(p)
    n = 9
    k.kind = "foliage"
    for i in range(n):
        q = i * 2.39996
        frond(k, p + [0, 0, 0.02], q, 1.42 - 0.09 * i, 1.25 * s * rng.uniform(0.85, 1.1), 0.62 * s, np.array(GREEN) * rng.uniform(0.9, 1.15), rng, droop=0.95)
    k.kind = "main"


def frangipani(k, p, s, rng):
    p = _v(p)
    keep = (k.kind, k.lm)
    tips = [(p, 0.0)]

    def grow(a, d, L, r, lvl):
        b = a + d * L
        k.kind, k.lm = "main", 0.45
        k.cyl(a, b, r, "palm_bark", (0.50, 0.46, 0.42), sides=6, caps=False, r1=r * 0.72)
        if lvl == 0:
            tips.append((b, 1.0))
            return
        for i in range(3 if lvl == 2 else 2):
            q = rng.uniform(0, 6.28) if lvl < 2 else i * 2.1 + 0.4
            s2 = np.array([math.cos(q), math.sin(q), 0]) * 0.75
            e = d * 0.65 + s2 * 0.75 + [0, 0, 0.28]
            grow(b, e / np.linalg.norm(e), L * 0.72, r * 0.7, lvl - 1)
    grow(p, np.array([0.05, 0.02, 1.0]), 1.05 * s, 0.13 * s, 2)
    k.kind, k.lm = keep
    for b, w in tips[1:]:
        spray(k, b, 0.5 * s, 7, "broad", 1.25 * s, 0.95 * s, rng, tint=(0.52, 0.56, 0.48), wind=0.35, up=0.8)


def bougainvillea(k, p, half, n, rng):
    """Masses of magenta spilling over a wall top: half = spread along x and y."""
    p = _v(p)
    for i in range(n):
        b = p + [rng.uniform(-half[0], half[0]), rng.uniform(-half[1], half[1]), rng.uniform(-0.15, 0.2)]
        q = rng.uniform(0, 6.28)
        d = np.array([math.cos(q), math.sin(q), 0])
        hang = rng.random() < 0.45
        up = d * 0.75 + np.array([0, 0, -0.55 if hang else 0.8])
        t = np.array((0.52, 0.50, 0.52)) * rng.uniform(0.88, 1.14)
        s = rng.uniform(0.85, 1.35)
        k.card(b, np.cross(d, [0, 0, 1.0]) + rng.uniform(-0.25, 0.25, 3), up, 1.25 * s, 0.95 * s, "foliage_a", "bougain", tint=tuple(t), wind=(0.02, 0.22), flip=rng.random() < 0.5, kind="foliage")
        if i % 3 == 0:
            k.card(b - [0, 0, 0.1], np.cross(d, [0, 0, 1.0]), up, 1.0 * s, 0.75 * s, "foliage_a", "broad", tint=(0.44, 0.48, 0.40), wind=(0.02, 0.2), kind="foliage")


def banana(k, x, y, rng, s=1.0):
    z = gz(x, y)
    for j in range(rng.integers(2, 4)):
        a = rng.uniform(0, 6.28)
        px, py = x + math.cos(a) * 0.35 * j, y + math.sin(a) * 0.35 * j
        h = rng.uniform(1.3, 2.2) * s
        k.kind, k.lm = "main", 0.4
        k.cyl((px, py, z - 0.2), (px, py, z + h), 0.11 * s, "palm_bark", (0.38, 0.42, 0.24), sides=7, caps=False, r1=0.06 * s)
        k.kind, k.lm = "main", 1.0
        for i in range(7):
            q = i * 2.39996 + rng.uniform(-0.3, 0.3)
            lift = 1.3 - 0.17 * i
            root = np.array([px, py, z + h - 0.05])
            d = np.array([math.cos(q), math.sin(q), 0])
            u0, v0, u1, v1 = k.rect("foliage_a", "banana")
            L, n = rng.uniform(1.5, 2.1) * s, 3
            V, U, W, P, ang = [], [], [], root, lift
            sd = np.array([-d[1], d[0], 0])
            for t in np.linspace(0, 1, n + 1):
                V += [P + sd * 0.3 * s, P - sd * 0.3 * s]
                U += [(u0 + (u1 - u0) * t, 1 - v0), (u0 + (u1 - u0) * t, 1 - v1)]
                W += [(0.15 + 0.7 * t, q)] * 2
                ang = lift - 1.5 * t
                P = P + (d * math.cos(ang) + np.array([0, 0, math.sin(ang)])) * L / n
            k.kind = "foliage"
            f = [[i_ * 2, i_ * 2 + 2, i_ * 2 + 3, i_ * 2 + 1] for i_ in range(n)]
            t_ = np.array(GREEN) * rng.uniform(0.88, 1.15)
            k.raw(np.array(V), f, [np.array([U[q_] for q_ in g]) for g in f], "foliage_a", vtint=t_.astype(np.float32), vwind=np.array(W, np.float32), tint=tuple(t_), smooth=True)
            k.kind = "main"
        k.kind = "main"


def clear_of_ways(x, y, pad=0.7):
    for pts, w, _ in PATHS.values():
        d, _z = path_info(np.array(x), np.array(y), pts)
        if float(d) < w / 2 + pad:
            return False
    return True


def build(c):
    k, rng = c.k, np.random.default_rng(88)
    # what the buildings asked for
    for kind, p, s in c.trees:
        frangipani(k, p, s, rng)
    for p, kind, s in c.plants:
        fan(k, p, s, rng)
    for p, half, n in c.boug:
        bougainvillea(k, p, half, n, rng)
    # the drive: an avenue, leaning in a little
    ways = np.array(PATHS["drive"][0])
    for i, t in enumerate(np.linspace(0.12, 0.92, 6)):
        q = t * (len(ways) - 1)
        a = ways[int(q)] + (ways[min(int(q) + 1, len(ways) - 1)] - ways[int(q)]) * (q % 1)
        d = ways[min(int(q) + 1, len(ways) - 1)] - ways[int(q)]
        s = np.array([-d[1], d[0]]) / np.hypot(d[0], d[1])
        for sd in (-1, 1):
            p = a[:2] + s * sd * 3.6
            palm(k, p[0], p[1], rng.uniform(7.6, 8.8), rng, lean=(math.atan2(-s[1] * sd, -s[0] * sd), rng.uniform(0.3, 0.8)))
    spots = [(-18.6, -3.4, 7.5), (18.9, -2.6, 8.0), (-19.0, -16.6, 8.6), (19.2, -17.4, 7.6), (-9.0, -22.6, 8.2), (8.6, -22.2, 7.0), (0.6, -23.4, 9.0), (-16.0, -27.0, 6.4),
             (-5.6, -27.6, 7.4), (3.0, -38.6, 6.2), (11.0, -40.4, 7.2), (-14.6, -38.0, 7.8), (17.4, -28.6, 8.4), (26.4, -31.0, 6.6), (-22.0, -34.6, 7.2), (-20.8, -28.2, 8.0),
             (-20.4, 38.8, 7.6), (-6.0, 45.2, 6.8), (9.4, 44.6, 8.0), (-4.6, 38.8, 6.4), (24.2, 37.8, 7.4), (10.6, 36.0, 8.4), (24.6, 30.2, 8.8), (17.8, 25.6, 7.8), (19.4, 9.6, 8.2),
             (20.0, 33.0, 6.8), (47.8, 1.0, 7.0), (45.8, -3.6, 6.2), (26.0, -4.6, 7.8), (24.4, -19.8, 7.0), (45.4, -20.6, 5.8), (-37.6, 9.0, 7.0), (-40.0, 18.0, 8.2), (-35.6, 28.6, 7.4),
             (-44.8, 9.6, 6.6), (-19.4, 33.0, 8.0), (-28.8, -13.2, 7.4), (-22.6, -5.0, 6.8), (-34.8, -7.0, 8.0), (-34.0, 3.6, 7.2), (-41.8, -5.6, 6.0), (49.6, 17.0, 6.0)]
    for x, y, h in spots:
        if covered(x, y) or not clear_of_ways(x, y, 0.35):
            continue
        d = float(shore(x, y))
        # palms on the sand lean for the sea
        ln = (math.atan2(y, x) + rng.uniform(-0.5, 0.5), rng.uniform(0.18, 0.34) * h) if d < 13 else None
        palm(k, x, y, h, rng, lean=ln)
    for x, y in ((-20.2, -22.0), (28.2, 31.6), (-39.6, 1.6), (17.8, 21.4), (-18.9, 1.0)):
        frangipani(k, (x, y, gz(x, y) - 0.1), rng.uniform(1.2, 1.5), rng)
        k.col((x, y, gz(x, y) + 0.6), (0.3, 0.3, 1.6), "wood", shape="cyl")
    for x, y in ((21.2, 24.4), (18.4, 29.0), (25.6, 33.0), (29.8, 30.6), (-21.4, 31.0), (-36.6, 13.4), (47.6, 22.0), (20.8, -7.8), (-38.6, 26.6), (47.0, 9.0), (-19.4, -26.6), (26.2, -24.6), (-41.0, 13.0)):
        if clear_of_ways(x, y, 0.4):
            banana(k, x, y, rng)
    # sea grape banked along the bluffs and behind the beaches
    n = 0
    for _ in range(900):
        a, d = rng.uniform(0, 2 * math.pi), rng.uniform(8.0, 15.5)
        from plan import coast
        r = float(coast(a)) - d
        x, y = r * math.cos(a), r * math.sin(a)
        if covered(x, y) or not clear_of_ways(x, y, 1.1) or n >= 74:
            continue
        if any(math.hypot(x - cx, y - cy) < 6.4 for cx, cy in CABANAS) or math.hypot(x - HELI[0], y - HELI[1]) < 9.4 or (-50 < x < -36 and 30 < y < 44) or (22 < x < 47 and 3 < y < 28) \
                or (-56 < x < -31 and -38 < y < -13) or (-15 < x < -7 and -35 < y < -27) or (33 < x < 39 and 28 < y < 42) or abs(y + 31) < 7 and -7 < x < 13:
            continue
        s = rng.uniform(0.9, 1.6)
        z = gz(x, y)
        spray(k, (x, y, z + 0.35 * s), 0.95 * s, 9, "broad", 1.35 * s, 1.1 * s, rng, tint=(0.46, 0.50, 0.42), wind=0.16)
        n += 1
    # ferns, elephant ears and agave under the trees and against the walls
    beds = [((17.0, 17.8), (18.6, 31.0), 16), ((-18.2, -16.8), (17.0, 31.0), 16), ((-14.0, 14.0), (31.6, 33.0), 18), ((23.0, 33.0), (28.4, 33.0), 18), ((-36.0, -31.0), (-6.0, 4.0), 10),
            ((-24.0, -19.0), (-24.0, -19.0), 10), ((19.4, 22.0), (-4.0, 12.0), 12), ((-42.0, -34.0), (6.0, 24.0), 18), ((-18.2, -17.7), (-17.0, -6.0), 10), ((17.8, 19.0), (-19.0, -14.0), 6)]
    for (x0, x1), (y0, y1), m in beds:
        for _ in range(m):
            x, y = rng.uniform(x0, x1), rng.uniform(y0, y1)
            if covered(x, y) or not clear_of_ways(x, y, 0.5):
                continue
            z = gz(x, y)
            q = rng.random()
            if q < 0.42:
                spray(k, (x, y, z + 0.12), 0.3, 6, "fern", 0.62, 0.95, rng, "foliage_b", (0.5, 0.52, 0.46), 0.1, 0.7)
            elif q < 0.72:
                spray(k, (x, y, z + 0.1), 0.3, 6, "alocasia", 0.62, 0.8, rng, "foliage_b", (0.48, 0.52, 0.46), 0.12, 1.0)
            else:
                for r in (0, 1.05, 2.1):
                    k.card((x, y, z - 0.06), (math.cos(r), math.sin(r), 0), (0, 0, 1), 1.05, 0.85, "foliage_a", "agave", tint=(0.52, 0.55, 0.53), kind="foliage")
    # grass: rough at the edge of the sand, tufts in the lawn, dry on the headland
    k.kind = "grass"
    m = 0
    for _ in range(9000):
        if m >= 1050:
            break
        x, y = rng.uniform(-58, 56), rng.uniform(-46, 48)
        d = float(shore(x, y))
        if d < 7.5 or covered(x, y) or not clear_of_ways(x, y, 0.25):
            continue
        if (22 < x < 47 and 3 < y < 28) or (-49 < x < -37 and 31 < y < 42) or math.hypot(x - HELI[0], y - HELI[1]) < 8.6 or math.hypot(x + 25.5, y - 14.5) < 6.9 or (33.5 < x < 38.5 and 28 < y < 42):
            continue
        if any(math.hypot(x - cx, y - cy) < 4.8 for cx, cy in CABANAS):
            continue
        edge = math.exp(-((d - 12.5) / 3.0) ** 2)
        if rng.random() > 0.22 + 0.75 * edge:
            continue
        z = gz(x, y)
        dry = float(headland(x, y)) > 0.4 or edge > 0.6 and rng.random() < 0.4
        t = (0.66, 0.58, 0.40) if dry else (0.54, 0.56, 0.42)
        s = rng.uniform(0.7, 1.15) * (1.15 if edge > 0.5 else 0.72)
        r = rng.uniform(0, 3.14)
        for q in (r, r + 1.57):
            k.card((x, y, z - 0.04), (math.cos(q), math.sin(q), 0), (0, 0, 1), 1.0 * s, 0.5 * s, "foliage_b", "grass", tint=tuple(np.array(t) * rng.uniform(0.88, 1.12)), wind=(0.0, 0.28), kind="grass")
        m += 1
    k.kind = "main"
