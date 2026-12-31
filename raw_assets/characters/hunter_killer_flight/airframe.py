"""HK-09F: the gunship.

An attack aircraft first, a body second. Every outside face is a flat, every
flat ends in a blade, and the only round things on it are the ones that breathe
fire or look at you. The head is a chined nose with no window in it: what sees
is the red ball slung under the beak. The chest is two raked intakes either
side of a prow. Doors and joints close on saw teeth. The legs are landing gear
that happens to walk.

Same joints, stance and clips as the HK-09 on the ground (hunter_killer_baseline).
Wings, engines and rockets are frame.py.
"""

import sys
from math import cos, pi, sin
from pathlib import Path

import numpy as np
from mathutils import Matrix

sys.path.append(str(Path(__file__).resolve().parent.parent / "hunter_killer_baseline"))
import body as ground
import shop as s
from body import SHOULDER, SKULL, align
from shop import (
    IDENTITY, V, X, Y, Z, Polygon, beam, bellows, bolt, box, clamp, cyl, disk, f, fasten, field, foil, hold, honed, hose, inside,
    joint, loft, nut, plate, ram, rot, shell, shift, skin, tube, turned,
)


# ------------------------------------------------------------------ flats


class Net:
    """A sheet of flats through rows of points, unrolled to millimetres.
    `rows` go up it, each row across it."""

    def __init__(self, rows):
        p = np.array([[tuple(q) for q in r] for r in rows], float)
        m = np.array(f.base)
        self.p = p @ m[:3, :3].T + m[:3, 3]
        across = np.linalg.norm(np.diff(self.p, axis=1), axis=2).mean(0)
        up = np.linalg.norm(np.diff(self.p, axis=0), axis=2).mean(1)
        self.u = np.concatenate([[0], np.cumsum(across)])
        self.v = np.concatenate([[0], np.cumsum(up)])
        self.w, self.h = self.u[-1], self.v[-1]

    def __call__(self, a, b):
        a, b = np.broadcast_arrays(np.asarray(a, float), np.asarray(b, float))
        i = np.clip(np.searchsorted(self.u, a, "right") - 1, 0, len(self.u) - 2)
        j = np.clip(np.searchsorted(self.v, b, "right") - 1, 0, len(self.v) - 2)
        s_ = ((a - self.u[i]) / (self.u[i + 1] - self.u[i]))[..., None]
        t = ((b - self.v[j]) / (self.v[j + 1] - self.v[j]))[..., None]
        p = self.p
        return (p[j, i] * (1 - s_) + p[j, i + 1] * s_) * (1 - t) + (p[j + 1, i] * (1 - s_) + p[j + 1, i + 1] * s_) * t

    def at(self, u, v):
        return (u * self.w, v * self.h)


def saw(p, q, n, d):
    """Teeth from p to q, `d` out to the right of the line. Radar's reason for
    them is that no edge faces it square. They also look like teeth."""
    p, q = np.array(p, float), np.array(q, float)
    r = q - p
    out = np.array([r[1], -r[0]]) / np.linalg.norm(r) * d
    pts = []
    for i in range(n):
        pts += [tuple(p + r * i / n), tuple(p + r * (i + 0.5) / n + out)]
    return [*pts, tuple(q)]


def flat(net, mat, away, u=(0, 1), v=(0, 1), points=None, thick=6, gap=2.2, rim=1.5, screws=26, seat=0.0, tooth=None, r=1.7):
    """Panels over a net. `u`, `v` are the cut lines, 0 to 1; `points` an
    outline in the same units; `tooth` the cuts in v that run zigzag."""
    pts = [net.at(*q) for q in points or [(u[0], v[0]), (u[-1], v[0]), (u[-1], v[-1]), (u[0], v[-1])]]
    whole = Polygon(pts)
    if not f.hi:
        sign = f.facing(net, np.array(whole.exterior.coords), away)
        f.panel(whole, net, sign, seat, seat + thick, 2.0, mat, None, 400, 130, 0.5)
        return whole
    x0, y0, x1, y1 = whole.bounds
    tiles = []
    for i in range(len(u) - 1):
        for j in range(len(v) - 1):
            a0, a1, b0, b1 = u[i] * net.w, u[i + 1] * net.w, v[j] * net.h, v[j + 1] * net.h
            low = [(a0, b0), (a1, b0)]
            top = [(a1, b1), (a0, b1)]
            if tooth and v[j] in tooth:
                low = saw((a0, b0), (a1, b0), max(1, round((a1 - a0) / 38)), -11)
            if tooth and v[j + 1] in tooth:
                top = saw((a0, b1), (a1, b1), max(1, round((a1 - a0) / 38)), -11)[::-1]
            if i == 0:
                low[0], top[-1] = (x0 - 50, low[0][1]), (x0 - 50, top[-1][1])
            if i == len(u) - 2:
                low[-1], top[0] = (x1 + 50, low[-1][1]), (x1 + 50, top[0][1])
            tiles.append(Polygon([*low, *top]).buffer(0))
    shell(list(whole.exterior.coords)[:-1], net, thick, mat, away, 0, rim, tile=lambda _: tiles, gap=gap, ragged=0.35, seat=seat)
    if screws:
        for q in tiles:
            g = q.intersection(whole).buffer(-7.5, join_style="mitre")
            if g.is_empty or g.geom_type != "Polygon" or g.area < 900:
                continue
            line = g.exterior
            n = max(4, round(line.length / screws))
            for k in range(n):
                c = line.interpolate(k / n, normalized=True)
                p, d = s.at(net, c.x, c.y, seat + thick, away)
                keep, f.base = f.base, IDENTITY
                turned(p - d * 0.6, d, [(0, r), (0.9, r), (1.1, r * 0.55)], "rivet", 0, 8)
                f.base = keep
    return whole


def ribbon(points, net, away, w=9, mat="leading", thick=4, seat=3.0):
    """The bright strip along an edge where the air has taken the paint."""
    line = s.LineString([net.at(*q) for q in points])
    q = line.buffer(w / 2, cap_style="flat", join_style="mitre")
    shell(list(q.exterior.coords)[:-1], net, thick, mat, away, 0, 1.0, seat=seat)


def fairing(rows, mat="skin", cuts=(0, 0.5, 1), lead=8.0, thick=6, tooth=(), flank=None, screws=26):
    """A supersonic section: knife in front, widest behind the middle, cut off
    at the back. rows: z, x, y of the edge, half width, depth, widest at."""
    rows = sorted(rows)
    core = [[(x, y + 7, z), (x + w - 6, y + d * k, z), (x + w * 0.60 - 5, y + d - 6, z), (x - w * 0.60 + 5, y + d - 6, z), (x - w + 6, y + d * k, z)] for z, x, y, w, d, k in rows]
    skin(core, "void", 0)
    mid = [inside((x, y + d * k, z)) for z, x, y, w, d, k in rows]
    away = tuple(np.mean(mid, 0))
    for j in (-1, 1):
        front = Net([[(x + j * 1.5, y, z), (x + j * w, y + d * k, z)] for z, x, y, w, d, k in rows])
        back = Net([[(x + j * w, y + d * k, z), (x + j * w * 0.60, y + d, z)] for z, x, y, w, d, k in rows])
        flat(front, (flank or {}).get(j, mat), away, (0, 1), cuts, thick=thick, tooth=tooth, screws=screws)
        flat(back, mat, away, (0, 1), cuts, thick=thick, tooth=tooth, screws=screws)
        if lead:
            ribbon([(lead / 2 / front.w, 0), (lead / 2 / front.w, 1)], front, away, lead)


# ------------------------------------------------------------------ fuselage

# z, then the keel, the chine, the back corner and the spine (x, y)
HULL = [
    (1752, (22, -64), (76, -8), (50, 64), (0, 76)),
    (1830, (32, -124), (124, -30), (84, 96), (0, 108)),
    (1930, (40, -184), (178, -56), (120, 136), (0, 148)),
    (2040, (46, -228), (232, -80), (152, 166), (0, 178)),
    (2150, (48, -244), (252, -86), (166, 174), (0, 184)),
    (2240, (46, -222), (244, -66), (158, 156), (0, 164)),
    (2300, (40, -168), (186, -28), (120, 120), (0, 126)),
    (2338, (34, -108), (116, -6), (84, 90), (0, 94)),
]


def trunk():
    s.on(1)
    joint("Thorax", (0, 0, 1855.5), "Lumbar")
    hold("Thorax")
    away = (0, -10, 2060)
    k = 0.955
    skin([[(kx * k, ky + 10, z), (cx * k, cy, z), (bx * k, by - 8, z), (-bx * k, by - 8, z), (-cx * k, cy, z), (-kx * k, ky + 10, z)] for z, (kx, ky), (cx, cy), (bx, by), _ in HULL], "void", 0)
    for sx in (1, -1):
        s.on(sx)
        row = lambda a, b: Net([[(*r[a], r[0]), (*r[b], r[0])] for r in HULL])
        glacis, flank, back_ = row(1, 2), row(2, 3), row(3, 4)
        flat(glacis, "skin", away, (0, 0.52, 1), (0, 0.17, 0.36, 0.56, 1), tooth=(0.36,))
        flat(flank, "skin", away, (0, 0.5, 1), (0, 0.2, 0.42, 0.62, 0.8, 1), tooth=(0.42,))
        flat(back_, "skin", away, (0, 1), (0, 0.2, 0.42, 0.62, 0.8, 1))
        ribbon([(0.03, 0), (0.03, 0.62)], flank, away, 7)
        intake(sx)
        shoulder_root(sx)
        ram((150, 74, 1948), (292, 50, 2192), 17, "gear")
        hose([(120, 92, 1880), (192, 114, 2000), (240, 96, 2130), (262, 58, 2218)], 11, "rubber", 26)
        hose([(108, 108, 1880), (166, 132, 2010), (214, 114, 2140), (250, 70, 2226)], 6, "cable")
        # A hatch you can read
        if sx > 0:
            q = Net([[(*HULL[i][1], HULL[i][0]), (*HULL[i][2], HULL[i][0])] for i in (1, 2)])
            shell([q.at(0.36, 0.12), q.at(0.88, 0.12), q.at(0.88, 0.80), q.at(0.36, 0.80)], q, 4, "hatch", away, 7, 1.0, seat=5)
    s.on(1)
    keel(away)
    back(away)


def shoulder_root(sx):
    """What carries the arm: a stub spar out of the chest, faired like a wing."""
    away = (250, 0, 2240)
    beam((150, 10, 2246), (306, -4, 2252), 96, 74, "joint", 3, 16, Y)
    top = Net([[(150, -64, 2318), (300, -76, 2318)], [(140, 92, 2322), (296, 96, 2318)]])
    flat(top, "skin", away, (0, 1), (0, 0.5, 1), tooth=(0.5,))
    front = Net([[(196, -96, 2268), (306, -88, 2276)], [(150, -64, 2318), (300, -76, 2318)]])
    flat(front, "skin", away)
    turned((286, -5, 2252), X, [(0, 66), (8, 74), (20, 74), (26, 64)], "joint", 1.6, 40)


def intake(sx):
    """A raked mouth either side of the prow, the upper lip hanging over the
    lower. Big enough to put an arm in, and nobody would."""
    it = [(80, -276, 2296), (84, -190, 2322), (90, -90, 2334)]
    ot = [(268, -214, 2268), (284, -92, 2292), (262, 40, 2282)]
    ob = [(216, -178, 2076), (246, -78, 2058), (224, 40, 2070)]
    ib = [(62, -252, 2044), (60, -196, 2016), (56, -120, 1996)]
    away = (165, -60, 2170)
    top, side_, low = Net([it, ot]), Net([ot, ob]), Net([ob, ib])
    flat(top, "skin", away, (0, 0.34, 1), (0, 0.5, 1), thick=5, tooth=(0.5,))
    # Turned round on the other flank, so the warning can be read from there
    mark = "danger" if sx > 0 else "danger_"
    flat(side_, "skin", away, (0, 0.34, 1), (0, 0.55, 1), thick=5, tooth=(0.55,))
    flat(low, "skin", away, (0, 0.40, 1), (0, 1), thick=5)
    flat(Net([ib, it]), "skin", away, thick=5)
    lid = Net([[side_p for side_p in (ob[0], ob[1])], [ot[0], ot[1]]])
    a, b = lid.at(0.12, 0.30), lid.at(0.95, 0.88)
    if sx > 0:
        shell([a, (b[0], a[1]), b, (a[0], b[1])], lid, 3, mark, away, 6, 0.8, seat=5)
    # The lip is one casting, ground sharp
    ring_ = [np.array(q[0], float) for q in (it, ot, ob, ib)]
    c = sum(ring_) / 4
    grow = lambda k, y: [tuple(c + (q - c) * k + np.array((0, y, 0))) for q in ring_]
    lip = [grow(1.045, 16), grow(1.005, -9), grow(0.95, 3), grow(0.93, 30)]
    s.add([p for q in lip for p in q], [(j * 4 + i, j * 4 + (i + 1) % 4, j * 4 + 4 + (i + 1) % 4, j * 4 + 4 + i) for j in range(3) for i in range(4)], "leading", 1.2, False)
    deep = [grow(0.935, 26), grow(0.90, 90), grow(0.80, 170)]
    for i in range(2):
        f_ = [tuple(reversed(q)) for q in ((0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7))]
        s.add([*deep[i], *deep[i + 1]], f_, "duct", 0, False)
    s.add(deep[2], [(3, 2, 1, 0)], "void", 0, False)
    # Guide vanes, edge on to you
    n = 5
    for i in range(n):
        t = (i + 0.7) / (n + 0.4)
        lo, hi_ = np.array(ib[0], float) * (1 - t) + np.array(ob[0], float) * t, np.array(it[0], float) * (1 - t) + np.array(ot[0], float) * t
        lo, hi_ = lo + (0, 62, 14), hi_ + (0, 62, -14)
        beam(tuple(lo), tuple(hi_), 34, 8, "joint", 1.4, 0, X)


def keel(away):
    """The prow between them, and the three cells let into it."""
    ks = [(1734, 6, -44, 0), (1830, 34, -126, 14), (1930, 42, -188, 20), (2040, 48, -234, 22), (2092, 50, -246, 0), (2180, 50, -248, 0), (2250, 48, -232, 16), (2338, 36, -128, 14)]
    for sx in (1, -1):
        s.on(sx)
        net = Net([[(0, y - r, z), (w, y + 6, z)] for z, w, y, r in ks])
        flat(net, "skin", away, (0, 1), (0, 0.33, 0.56, 0.72, 0.86, 1), thick=7, seat=-2)
        ribbon([(0.09, 0.02), (0.09, 0.54)], net, away, 6, seat=4)
        ribbon([(0.09, 0.74), (0.09, 0.98)], net, away, 6, seat=4)
    s.on(1)
    y = -258.0
    box((0, y + 6, 2135), (108, 26, 84), "joint", 3, IDENTITY, 14)
    for i in (-1, 0, 1):
        x = i * 32.1
        box((x, y - 5.6, 2135), (18, 3, 58), "void", 0.8, IDENTITY, 3)
        box((x, y - 7.2, 2135), (9.5, 4, 45), "amber", 1.0, IDENTITY, 2.5)
    if f.hi:
        for x in (-46, 46):
            for z in (-32, 32):
                bolt((x, y - 6, 2135 + z), -Y, 3.8)


def back(away):
    """Where the lift frame bolts on: four hardpoints on two frames."""
    for z in (2010, 2210):
        box((0, 178 if z > 2100 else 170, z), (232, 30, 34), "joint", 2.4, IDENTITY, 8)
        for sx in (-1, 1):
            cyl((sx * 88, 150, z), (sx * 88, 214, z), 21, "joint", 2, 28)
            nut((sx * 88, 214, z), Y, 14)
    for i in range(5):
        z = 1816 + i * 34
        box((0, 116 + i * 14, z), (58 - i * 2, 22, 12), "joint", 1.2)


# ------------------------------------------------------------------ waist, hips


def waist():
    """Everything that moves the guns: four big rams round a gaiter."""
    joint("Lumbar", (0, 0, 1580), "Pelvis")
    hold("Lumbar")
    bellows((0, 6, 1530), (0, 2, 1776), 62, 9)
    for z in (1534, 1762):
        turned((0, 6, z), Z, [(0, 74), (4, 80), (16, 80), (20, 74)], "joint", 1.4, 44)
    away = (0, 0, 1650)
    for sx in (1, -1):
        s.on(sx)
        ram((92, -44, 1520), (88, -66, 1830), 21, "gear")
        ram((78, 66, 1520), (74, 74, 1822), 21, "gear")
        hose([(96, 18, 1530), (116, 24, 1620), (108, 20, 1730), (92, 10, 1822)], 12, "rubber", 24)
        hose([(88, 38, 1530), (106, 52, 1620), (100, 52, 1730), (84, 40, 1822)], 7, "cable")
        # Belly plates, overlapped like a lobster's, honed on the low edge
        for i, z in enumerate((1560, 1622, 1684, 1746)):
            w = 58 + i * 7
            net = Net([[(0, -92 - i * 6, z - 30), (w, -52 - i * 4, z - 16)], [(0, -84 - i * 6, z + 44), (w, -48 - i * 4, z + 44)]])
            honed([net.at(0, 0), net.at(1, 0), net.at(1, 1), net.at(0, 1)], net, 6, 7, "skin", away, edge="leading", keen=lambda a, b, h=net.h: b < h * 0.2)
    s.on(1)


HIPS = [(1282, (0, -24), (12, 8), (8, 40)), (1350, (0, -92), (70, 0), (48, 84)), (1440, (0, -134), (112, -14), (84, 106)), (1512, (0, -118), (104, -16), (80, 96)), (1546, (0, -92), (84, -14), (66, 80))]


def hips():
    s.on(1)
    joint("Pelvis", (0, 0, 1430))
    hold("Pelvis")
    away = (0, 0, 1440)
    k = 0.92
    skin([[(0, a[1] + 8, z), (c[0] * k, c[1], z), (b[0] * k, b[1] - 7, z), (-b[0] * k, b[1] - 7, z), (-c[0] * k, c[1], z)] for z, a, c, b in HIPS], "void", 0)
    for sx in (1, -1):
        s.on(sx)
        row = lambda g: Net([[(*p, r[0]) for p in g(r)] for r in HIPS])
        prow = row(lambda r: (r[1], r[2]))
        flat(prow, "skin", away, (0, 1), (0, 0.42, 1), tooth=(0.42,))
        flat(row(lambda r: (r[2], r[3])), "skin", away, (0, 1), (0, 0.42, 1), tooth=(0.42,))
        flat(row(lambda r: (r[3], (0, r[3][1] + 6))), "skin", away, (0, 1), (0, 0.42, 1))
        ribbon([(0.05, 0.04), (0.05, 0.96)], prow, away, 7)
        cyl((60, 3, 1421), (110, 3, 1421), 80, "joint", 3, 40)
        turned((92, 3, 1421), X, [(0, 88), (6, 92), (18, 92), (22, 86)], "leading", 1.2, 44)
        ram((34, 84, 1402), (114, 76, 1330), 12, "gear")
    s.on(1)
    # Blade aerial under the belly, and the lamp nobody wants to see from below
    foil([((0, -34, 1310), (0, 84, 0), (1, 0, 0), 0.16), ((0, -4, 1250), (0, 66, 0), (1, 0, 0), 0.15), ((0, 34, 1198), (0, 34, 0), (1, 0, 0), 0.14)], "composite", 0, 14, camber=0)
    turned((0, 58, 1318), -Z, [(0, 22), (8, 22), (12, 17)], "joint", 1, 28)
    turned((0, 58, 1308), -Z, [(0, 14), (9, 13), (15, 6)], "beacon", 0.6, 24)


# ------------------------------------------------------------------ head

# y from the tail to the tip, then: chine (x, z), upper break (x, z), crown (x, z), belly break (x, z), keel z
CARRY = rot(-11, "X")

NOSE = [
    (158, (66, 44), (46, 84), (12, 92), (40, 14), 8),
    (92, (112, 46), (66, 102), (15, 116), (66, -8), -16),
    (10, (138, 34), (74, 98), (15, 118), (78, -20), -30),
    (-78, (130, 12), (66, 74), (13, 98), (72, -28), -38),
    (-164, (92, -18), (46, 32), (9, 56), (50, -40), -48),
    (-232, (46, -46), (23, -16), (4, 0), (25, -54), -60),
    (-272, (5, -66), (3, -62), (1, -60), (3, -67), -68),
]


def head():
    s.on(1)
    f.joints["Scanner"] = (SKULL @ V((0, 40, -111)) * 0.001 * f.SCALE, "Cervical")
    hold("Scanner", SKULL @ CARRY)
    k = 0.93
    skin([[(-c[0] * k, y, c[1]), (-u[0] * k, y, u[1] * k), (0, y, cr[1] - 7), (u[0] * k, y, u[1] * k), (c[0] * k, y, c[1]), (b[0] * k, y, b[1] + 5), (-b[0] * k, y, b[1] + 5)] for y, c, u, cr, b, kz in NOSE[:-1]], "void", 0)
    for sx in (1, -1):
        s.on(sx)
        hold("Scanner", s.twin(SKULL @ CARRY))
        away = inside((0, -30, 20))
        pick = lambda g, a=0, b=99: Net([[(q[0], r[0], q[1]) for q in g(r)] for r in NOSE[a:b]])
        brow = pick(lambda r: (r[1], r[2]))
        crown = pick(lambda r: (r[2], r[3]))
        ridge = pick(lambda r: (r[3], (0, r[3][1] + 2)))
        jowl = pick(lambda r: (r[1], r[4]))
        belly = pick(lambda r: (r[4], (0, r[5])))
        # Metal behind, composite in front, and the joint between them bites
        cut_ = 0.44
        for net, u in ((brow, (0, 1)), (crown, (0, 1)), (jowl, (0, 1)), (belly, (0, 1))):
            flat(net, "skin", away, u, (0, 0.22, cut_), points=[(0, 0), (1, 0), *[(a / net.w, b / net.h) for a, b in saw(net.at(1, cut_), net.at(0, cut_), 2, 12)]], thick=5, screws=22, r=1.5)
            flat(net, "composite", away, u, (cut_, 1), points=[*[(a / net.w, b / net.h) for a, b in saw(net.at(1, cut_ + 0.008), net.at(0, cut_ + 0.008), 2, 12)][::-1], (1, 1), (0, 1)], thick=5, screws=0)
        flat(ridge, "composite", away, thick=6, screws=0)
        # The chine: one edge from ear to beak, worn bright
        pts = [(c[0], y, c[1]) for y, c, *_ in NOSE]
        rows = [[(x - 7, y, z + 5.5), (x + 7.5, y - 2, z), (x - 7, y, z - 5.5)] for x, y, z in pts]
        skin(rows, "leading", 0.8)
        # Under the brow: the aperture that finds the range. A slit, lit from inside
        slit = Net([[(118, -96, -4), (76, -190, -32)], [(94, -92, -18), (60, -186, -42)]])
        shell([slit.at(-0.10, -0.25), slit.at(1.08, -0.1), slit.at(1.04, 1.1), slit.at(-0.02, 1.2)], slit, 7, "joint", away, 0, 1.4, seat=2)
        shell([slit.at(0.05, 0.12), slit.at(0.95, 0.30), slit.at(0.93, 0.72), slit.at(0.08, 0.80)], slit, 2.5, "slit", away, 0, 0.6, seat=8.5)
        # The yoke the ball hangs in
        cheek = field(lambda a_, b_: (74 + 0.10 * (b_ + 60), a_, b_))
        honed([(-132, -26), (-60, -30), (20, -28), (34, -70), (-22, -140), (-84, -148), (-112, -110)], cheek, 11, 9, "skin", inside((0, -60, -80)), edge="leading", keen=lambda a_, b_: a_ < -78)
        turned((80, -78, -92), X, [(0, 40), (7, 42), (12, 34), (15, 20)], "joint", 1.2, 40)
        turned((93, -78, -92), X, [(0, 15), (4, 13)], "steel", 0.8, 6)
        # Two raked blades behind the ears. Aerials, on paper
        foil([((64, 74, 84), (10, 96, 8), (1, 0, -0.9), 0.13), ((96, 150, 112), (8, 62, 6), (1, 0, -0.9), 0.12), ((122, 214, 132), (4, 24, 3), (1, 0, -0.9), 0.12)], "composite", 0, 14, camber=0)
        s.louvres((92, 60, 6), 62, 34, 5, "joint", "void", rot(-68, "Z"))
    s.on(1)
    hold("Scanner", SKULL)
    hold("Scanner", SKULL @ CARRY)
    # Pitot boom, one side only, a long way out in clean air
    tube([(-96, -104, 2), (-108, -170, -18), (-110, -300, -44), (-110, -372, -58)], [9, 7, 4.6, 2.2], "leading", 12)
    turned((-96, -104, 2), V((-0.2, -1, -0.25)), [(-10, 14), (6, 12), (14, 8)], "joint", 0.8, 24)
    hold("Scanner", SKULL)
    ball()
    loft([(-150, 0, 38, 84, 78, 16), (-104, 0, 34, 112, 100, 20), (-24, 0, 40, 124, 120, 22)], "joint", 3)
    for sx in (-1, 1):
        hose([(sx * 40, 88, -20), (sx * 52, 108, -80), (sx * 40, 92, -150)], 10, "rubber", 22)


def ball():
    """The eye. One long lens, a wide one, a laser. The ball turns to you; the
    rest of it doesn't need to."""
    c = V((0, -82, -92))
    r = 66.0
    rows = [(r * cos(t), r * sin(t)) for t in np.linspace(-pi / 2 + 0.06, pi / 2 - 0.06, 20 if f.hi else 7)]
    aim = V((0.02, -1, -0.10)).normalized()
    # A sphere turned about its trunnions, with its face milled flat
    turned(c, X, [(b, a) for a, b in rows], "composite", 0, 44)
    ring_ = [(0, 50), (8, 50), (11, 46), (11, 0.5)]
    turned(c + aim * 53, aim, ring_, "joint", 1.2, 48)
    side, up = X, aim.cross(X) * -1
    at = lambda x, z, d=70: c + aim * d + side * x + up * z
    s.lens(at(-8, 5), aim, 27, depth=16, rings=3)
    s.lens(at(30, 20, 69), aim, 9, "lens", depth=10, rings=1, glow="ember")
    turned(at(31, -13, 63.5), aim, [(0, 11), (4, 11), (4, 8), (1, 7), (1, 0.4)], "joint", 0.6, 28)
    disk(at(31, -13, 65), aim, 7, 1.4, "glass", 0.3, 24)
    turned(at(10, -34, 63.5), aim, [(0, 8), (5, 8), (5, 5), (1, 4), (1, 0.4)], "joint", 0.6, 24)
    disk(at(10, -34, 65), aim, 4.4, 1.2, "ember", 0.2, 16)
    if f.hi:
        for i in range(14):
            q = i * pi / 7 + 0.2
            bolt(c + aim * 63.5 + side * cos(q) * 44 + up * sin(q) * 44, aim, 2.8)
        # The gap it turns in
        for x in (-46, 46):
            turned(c + X * x - X * 1.5, X, [(0, (r * r - x * x) ** 0.5 + 0.8), (3, (r * r - x * x) ** 0.5 + 0.8)], "void", 0.3, 44)


def neck():
    joint("Cervical", (0, -48, 2334), "Thorax")
    hold("Cervical")
    path = [(0, 6, 2300), (0, -26, 2348), (0, -74, 2420), (0, -100, 2466)]
    p = s.spline(path, 12 if f.hi else 3)
    tube(p, 46, "rubber", 26)
    if f.hi:
        for a in s.spline(path, 8)[1:-1]:
            turned(V(a) - Z * 5, V((0, -0.42, 1)), [(0, 51), (8, 51)], "joint", 1.2, 34)
    turned((0, 2, 2314), Z, [(0, 96), (6, 102), (18, 102), (26, 88)], "joint", 1.8, 44)
    for sx in (1, -1):
        s.on(sx)
        ram((66, -26, 2318), (46, -104, 2456), 11, "gear")
        hose([(52, 40, 2318), (68, 16, 2372), (48, -36, 2444)], 9, "cable", 22)
        hose([(30, 56, 2318), (40, 34, 2380), (26, -16, 2452)], 7, "rubber", 18)
    s.on(1)


# ------------------------------------------------------------------ arms


def mantle(side, tag, top):
    """The shoulder is a stub wing: flat on top, a knife in front, drooped over
    the joint, teeth behind."""
    hold("Mantle" + tag, top)
    away = inside((20, 10, 10))
    a, b = (-62, -104, 88), (92, -150, 78)
    c, d = (124, 136, 70), (-58, 138, 96)
    lid = Net([[a, b], [d, c]])
    pts = [lid.at(0, 0), lid.at(1, 0), lid.at(1, 0.94), *saw(lid.at(1, 0.94), lid.at(0, 1), 3, -20)[1:]]
    honed(pts, lid, 9, 11, "number" if side > 0 else "skin", away, edge="leading", keen=lambda u, v, h=lid.h: v < h * 0.12 or v > h * 0.86)
    e, g = (166, -102, -92), (178, 128, -122)
    out = Net([[e, b], [g, c]])
    pts = [out.at(0, 0), out.at(1, 0), out.at(1, 0.95), *saw(out.at(1, 0.95), out.at(0, 0.95), 2, -18)[1:]]
    honed(pts, out, 9, 11, "skin", away, edge="leading", keen=lambda u, v, w=out.w, h=out.h: v < h * 0.12 or u < w * 0.1 or v > h * 0.86)
    # Under it, what it's bolted to
    beam((-50, 4, 72), (84, 0, 62), 22, 160, "joint", 2.4, 6, Y)
    beam((106, 6, 44), (150, 8, -70), 16, 150, "joint", 2.4, 6, Y)
    for y in (-46, 56):
        fastener = Net([[(0, y, 84), (40, y, 82)], [(0, y + 10, 84), (40, y + 10, 82)]])
        fasten(fastener, [(4, 0), (74, 0)], 7, away, 9)
    # Position light, let in flush behind a guard
    turned((139, -92, 18), V((0.72, -0.62, 0.18)), [(-10, 9), (2, 9), (2, 6.5), (0, 6)], "joint", 0.6, 20)
    turned((139, -92, 18), V((0.72, -0.62, 0.18)), [(-6, 6.4), (1.4, 5.6)], "strobe", 0.4, 14)


def arm(side):
    s.on(side)
    top = Matrix.Translation(SHOULDER)
    upper = top @ rot(-9 if side > 0 else -15, "Y") @ rot(6 if side > 0 else 13, "X")
    tag = ".L" if side > 0 else ".R"
    joint("Biceps" + tag, SHOULDER, "Thorax")
    joint("Mantle" + tag, SHOULDER, "Thorax")
    elbow = upper @ V((0, 0, -548))
    hold("Biceps" + tag, top)
    cyl((0, -78, 0), (0, 78, 0), 66, "joint", 3, 40)
    # The bearing cap, wired so that nobody undoes it by accident
    turned((0, -78, 0), -Y, [(0, 58), (7, 56), (7, 40), (3, 38), (3, 24), (14, 22), (17, 16)], "joint", 1.2, 40)
    turned((0, -94, 0), -Y, [(0, 13), (5, 11)], "leading", 0.8, 6)
    if f.hi:
        for i in range(10):
            q = i * pi / 5 + 0.2
            bolt((cos(q) * 48, -85, sin(q) * 48), -Y, 4.6)
    hold("Biceps" + tag, upper)
    turned((0, 0, -40), -Z, [(0, 56), (30, 60), (48, 60), (62, 46)], "joint", 2, 40)
    cyl((0, 0, -90), (0, 0, -500), 32, "gear", 2, 32)
    fairing([(-112, 0, -104, 52, 188, 0.56), (-230, 0, -112, 60, 206, 0.54), (-372, 0, -84, 46, 164, 0.54), (-452, 0, -60, 34, 122, 0.54)], cuts=(0, 0.30, 0.66, 1), tooth=(0.66,), flank={1: "stencil"} if side > 0 else None)
    turned((0, 0, -452), -Z, [(0, 48), (12, 48), (18, 40)], "joint", 1.4, 36)
    for x in (-20, 20):
        ram((x, 84, -96), (x, 58, -500), 13, "gear")
    hose([(-46, 30, -60), (-70, 40, -200), (-60, 44, -350), (-36, 30, -496)], 8, "cable", 26)
    cyl((-54, 0, -548), (54, 0, -548), 54, "joint", 2.5, 36)
    for j in (-1, 1):
        disk((j * 54, 0, -548), j * X, 47, 10, "leading", 2, 32)
        disk((j * 64, 0, -548), j * X, 26, 6, "joint", 1.4, 24)
        if f.hi:
            for i in range(6):
                q = i * pi / 3
                bolt((j * 64, cos(q) * 36, -548 + sin(q) * 36), j * X, 4.4)
        beam((0, j * 60, -494), (0, j * 60, -588), 28, 24, "joint", 2, 5)
    mantle(side, tag, top)
    forearm(side, tag, elbow)


def forearm(side, tag, elbow):
    s.on(side)
    fore = Matrix.Translation(elbow) @ rot(0 if side > 0 else 5, "Y") @ rot(-19 if side > 0 else -25, "X")
    joint("Forearm" + tag, elbow, "Biceps" + tag)
    wrist = fore @ V((0, 0, -507))
    hold("Forearm" + tag, fore)
    turned((0, 0, -50), -Z, [(0, 46), (24, 50), (36, 50), (50, 38)], "joint", 1.8, 36)
    cyl((0, 0, -90), (0, 0, -496), 29, "gear", 2, 32)
    fairing([(-92, 0, -100, 46, 172, 0.56), (-190, 0, -112, 54, 190, 0.54), (-342, 0, -80, 42, 148, 0.54), (-446, 0, -56, 30, 108, 0.52)], cuts=(0, 0.34, 0.70, 1), tooth=(0.34,))
    # A strake off the elbow: a fence for the air, a spike for anyone behind
    fin = field(lambda a_, b_: (0 * a_, a_, b_))
    pts = [(70, -78), (112, -40), (158, 62), (132, -86), (104, -230), (66, -330)]
    for j in (-1, 1):
        honed(pts, fin, 7, 9, "skin", inside((-j * 200, 90, -120)), edge="leading", keen=lambda a_, b_: True, seat=0, lip=0.6)
    turned((0, 0, -446), -Z, [(0, 40), (10, 40), (16, 33)], "joint", 1.4, 32)
    for z in (-94, -345):
        box((54, 0, z), (44, 86, 60), "joint", 2.4, IDENTITY, 9)
        if f.hi:
            for j in (-1, 1):
                bolt((76, j * 30, z), X, 8)
    ram((-46, -16, -66), (-32, -12, -470), 13, "gear")
    hose([(-24, 48, -60), (-56, 54, -200), (-48, 48, -360), (-22, 30, -486)], 8, "cable", 26)
    joint("Claw" + tag, wrist, "Forearm" + tag)
    hold("Claw" + tag, Matrix.Translation(wrist) @ fore.to_3x3().to_4x4())
    ground.hand(side)


# ------------------------------------------------------------------ gear


def leg(side):
    s.on(side)
    tag = ".L" if side > 0 else ".R"
    h, k = V((130, 3, 1421)), V((189, 3 if side > 0 else -177, 828))
    a = V((244, 176 if side > 0 else -65, 420))
    joint("Thigh" + tag, h, "Pelvis")
    joint("Shin" + tag, k, "Thigh" + tag)
    joint("Patella" + tag, k, "Shin" + tag)
    joint("Spring" + tag, a, "Shin" + tag)
    joint("Blade" + tag, (a.x, a.y + 10, 335), "Spring" + tag)
    m = align(h, k)
    n = (h - k).length
    hold("Thigh" + tag, m)
    away = inside((0, 0, -300))
    cyl((-50, 0, 0), (66, 0, 0), 74, "joint", 3, 40)
    disk((66, 0, 0), X, 60, 10, "leading", 2, 36)
    disk((76, 0, 0), X, 34, 7, "joint", 1.6, 28)
    if f.hi:
        for i in range(8):
            q = i * pi / 4
            bolt((76, cos(q) * 47, sin(q) * 47), X, 5)
    # The oleo: a fat cylinder, and the chrome it slides on
    turned((0, 0, -30), -Z, [(0, 66), (40, 62), (70, 54), (300, 50), (314, 58), (346, 58), (356, 46)], "gear", 2, 40)
    cyl((0, 0, -370), (0, 0, -n + 70), 38, "chrome", 1, 36)
    turned((0, 0, -n + 96), -Z, [(0, 52), (34, 56), (60, 56)], "gear", 2, 36)
    clamp((0, 0, -180), Z, 53, 10, "joint", ear=X + Y)
    clamp((0, 0, -270), Z, 53, 10, "joint", ear=X + Y)
    ram((-24, 88, -70), (-20, 70, -n + 92), 21, "gear")
    ram((28, 82, -96), (24, 66, -430), 15, "gear")
    # Torque links behind, where nothing gets caught in them
    for j in (-1, 1):
        beam((j * 26, 54, -340), (j * 12, 118, -432), 16, 12, "gear", 1.6, 3, X)
        beam((j * 12, 118, -432), (j * 26, 52, -n + 74), 16, 12, "gear", 1.6, 3, X)
    cyl((-24, 118, -432), (24, 118, -432), 11, "joint", 1, 20)
    # Front door: a wedge
    front = [(-70, -118, 60), (-210, -138, 72), (-360, -112, 60), (-468, -84, 40)]
    for j in (-1, 1):
        net = Net([[(0, y, z), (j * w, y + 84, z + 14)] for z, y, w in reversed(front)])
        flat(net, "skin", away, (0, 1), (0, 0.30, 0.68, 1), tooth=(0.68,), points=[(0, -0.10), (1, 0.12), (1, 1.06), (0, 0.96)])
        ribbon([(0.05, -0.05), (0.05, 0.95)], net, away, 8)
    # Outer door: hung clear of the leg. Its inside is as red as they paint them
    door = Net([[(74, -104, -505), (70, 92, -470)], [(96, -120, -300), (92, 116, -300)], [(84, -96, -52), (78, 96, -70)]])
    w, tall = door.w, door.h
    pts = [door.at(0.10, 0.02), door.at(0.50, -0.05), *saw(door.at(0.92, 0.10), door.at(1.0, 0.90), 5, 17), door.at(0.80, 1.0), door.at(0.06, 0.98), door.at(-0.02, 0.62)]
    honed(pts, door, 6, 9, "door" if side > 0 else "skin", away, edge="leading", keen=lambda u, v: u > w * 0.88 or u < w * 0.12)
    far = tuple(m @ V((400, 0, -300)))
    shell([(w / 2 + (u - w / 2) * 0.88, tall / 2 + (v - tall / 2) * 0.92) for u, v in pts], door, 3, "inner", far, 0, 0.8, seat=0.5)
    if f.hi:
        for z in (-140, -260, -380):
            beam((82, -84, z), (82, 84, z), 10, 8, "inner", 1.2, 0, Z)
    for z in (-120, -360):
        beam((44, 24, z), (88, 24, z), 22, 18, "joint", 1.6, 4, Z)
    hose([(-48, 10, -60), (-62, 30, -220), (-56, 36, -400), (-46, 26, -n + 40)], 8, "cable", 26)
    hose([(-46, -20, -60), (-66, -20, -220), (-60, -24, -380), (-54, -14, -n + 40)], 6, "copper")
    cyl((-62, 0, -n), (62, 0, -n), 58, "joint", 3, 40)
    for j in (-1, 1):
        disk((j * 62, 0, -n), j * X, 50, 11, "leading", 2, 32)
        disk((j * 73, 0, -n), j * X, 28, 7, "joint", 1.6, 24)
        if f.hi:
            for i in range(8):
                q = i * pi / 4
                bolt((j * 73, cos(q) * 40, -n + sin(q) * 40), j * X, 4.6)
    shin(tag, k, a)
    foot(tag, a, side)


def shin(tag, k, a):
    m = align(k, a)
    n = (k - a).length
    hold("Shin" + tag, m)
    turned((0, 0, -26), -Z, [(0, 56), (34, 52), (52, 42), (150, 40), (162, 47), (184, 47), (190, 36)], "gear", 2, 40)
    cyl((0, 0, -210), (0, 0, -n + 58), 30, "chrome", 1, 32)
    turned((0, 0, -n + 82), -Z, [(0, 40), (30, 46), (50, 46)], "gear", 2, 32)
    for j in (-1, 1):
        beam((j * 22, 42, -160), (j * 10, 92, -236), 14, 11, "gear", 1.4, 3, X)
        beam((j * 10, 92, -236), (j * 22, 40, -n + 62), 14, 11, "gear", 1.4, 3, X)
    cyl((-20, 92, -236), (20, 92, -236), 9.5, "joint", 1, 18)
    # The spat: a ploughshare over the strut
    away = inside((0, 20, -190))
    for j in (-1, 1):
        net = Net([[(0, y, z), (j * w, y + d, z)] for z, y, w, d in ((-n + 24, -46, 16, 34), (-300, -78, 40, 66), (-150, -112, 62, 104), (-54, -112, 60, 104))])
        flat(net, "skin", away, (0, 1), (0, 0.48, 1), tooth=(0.48,), points=[(0, 0), (1, 0.04), (1, 0.98), (0, 0.90)])
        ribbon([(0.05, 0.01), (0.05, 0.89)], net, away, 8)
    # The bleed valves the steam comes out of
    for j in (-1, 1):
        cyl((j * 34, 52, -150), (j * 40, 112, -150), 13, "joint", 1.4, 24)
        turned((j * 40, 112, -150), Y, [(0, 13), (4, 13), (4, 8), (-10, 7)], "leading", 0.8, 24)
    hose([(-44, 20, -40), (-56, 34, -170), (-48, 30, -300), (-38, 16, -n + 30)], 8, "cable", 24)
    hold("Patella" + tag, Matrix.Translation(k) @ rot(-6, "X"))
    away = tuple(V(k) + V((0, 40, 0)))
    for j in (-1, 1):
        net = Net([[(0, -96, -108), (j * 40, -48, -74)], [(0, -126, 10), (j * 86, -40, 0)], [(0, -92, 128), (j * 44, -44, 104)]])
        honed([net.at(0, 0), net.at(1, 0.06), net.at(1, 0.5), net.at(1, 0.94), net.at(0, 1)], net, 9, 9, "skin", away, edge="leading", keen=lambda u, v: u > 12)


def foot(tag, a, side):
    m = Matrix.Translation((a.x, a.y, 0))
    hold("Spring" + tag, m)
    cyl((-58, 0, a.z), (58, 0, a.z), 54, "joint", 3, 36)
    for j in (-1, 1):
        disk((j * 58, 0, a.z), j * X, 46, 11, "leading", 2, 32)
        disk((j * 69, 0, a.z), j * X, 25, 7, "joint", 1.5, 24)
        plate([(-50, 452), (6, 470), (44, 424), (56, 346), (16, 300), (-36, 350)], 48 * j, 16 * j, "gear", 4, 1, True)
    loft([(312, 0, 22, 100, 56, 8), (370, 0, -6, 104, 84, 14), (446, 0, -14, 98, 82, 16)], "joint", 3)
    away = tuple(m @ V((0, 30, 400)))
    face = field(lambda x, z: (x, -(np.interp(z, [250, 330, 430, 480], [32, 64, 78, 70])) + 0.34 * np.abs(x) + 0.003 * x * x, z))
    shell([(0, 488), (42, 460), (54, 400), (38, 320), (0, 252), (-38, 320), (-54, 400), (-42, 460)], face, 8, "skin", away, 0, 2.0)
    path = ground.spring_path()
    hold("Blade" + tag, m)
    ground.leaf(path, 0, 50, 0, 17, "carbon", 1.4, 0.66)
    for sx in (-1, 1):
        ground.leaf(path, sx * 44, 7.5, -6, 8, "leading", 0.6, 1.0)
    ground.leaf([row for row in path if row[0] <= 1.42], 0, 38, 20, 11, "carbon", 1.2, 1.0)
    ground.leaf([row for row in path if row[0] >= 1.55], 0, 46, 12.0, 13, "rubber", 1, 0.68)


def body():
    s.on(1)
    hips()
    waist()
    trunk()
    neck()
    head()
    for side in (1, -1):
        arm(side)
        leg(side)
    s.on(1)
