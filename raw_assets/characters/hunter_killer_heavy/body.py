"""HK-12: the main battle tank that stood up.

Nothing on it was drawn for a man. The running gear became its joints: road
wheels at the shoulder and the knee, track links for kneecaps and soles, a
turret race for a waist. The glacis became its chest, and the turret, cast in
one piece and set too low to have a neck, looks out through its gunner's sight.
Everything it lost in the field was welded back on or replaced with something
heavier, so no two sides match.

Joints, rest frames and the grip are the old HK-12's to the millimetre: the
clips in motion.py, the hit zones and both hands on the haft are fitted to them.
"""

from math import cos, pi, sin

import numpy as np
from mathutils import Matrix
from scipy.interpolate import PchipInterpolator

import shop as s
from shop import (
    IDENTITY, V, X, Y, Z, basis, beam, bolt, box, cyl, disk, f, field, hold, hose, inside, joint, loft, nut, plate,
    ram, ring, rot, shell, shift, skin, spline, sweep, tube, turned,
)

SKULL = shift(0, -187, 2378) @ rot(11, "Z") @ rot(13, "X")
SHOULDER = shift(516, -8, 2110)
HAFT = V((-82, 0, -142))
SIDES = ((1, ".L"), (-1, ".R"))
frames = {}


# ------------------------------------------------------------------ ways of making


def place(name, m, pivot, parent=None):
    """A bone: its rest frame for the clips, its joint, and what follows is on it."""
    joint(name, m @ V(pivot), parent)
    frames[name] = Matrix.Diagonal((f.side, 1, 1, 1)) @ m
    hold(name, m)


def curve(rows):
    k = np.array(rows, float)
    fn = PchipInterpolator(k[:, 0], k[:, 1:], extrapolate=True)
    return lambda x: np.moveaxis(fn(np.asarray(x, float)), -1, 0)


class Cast:
    """A sand casting: superelliptic hoops up Z, faired between the stations.
    rows: z, x, y, half width, half depth. Its faces can carry plates."""

    def __init__(self, rows, power=3.0):
        self.rows = sorted(rows)
        self.fn, self.p = curve(self.rows), power

    def make(self, mat="cast", n=64, low=14, rim=9, edge=0):
        zs = [r[0] for r in self.rows]
        lo, hi = zs[0], zs[-1]
        if f.hi:
            zs = [lo, lo + rim * 0.3, lo + rim, *np.linspace(lo, hi, 40)[1:-1], hi - rim, hi - rim * 0.3, hi]
            zs = sorted(set(round(float(z), 3) for z in zs))
        k = n if f.hi else low
        hoops = []
        for z in zs:
            x, y, a, b = (float(q) for q in self.fn(z))
            if f.hi:
                d = min(z - lo, hi - z)
                if d < rim:
                    c = rim - (rim**2 - (rim - d) ** 2) ** 0.5
                    a, b = a - c, b - c
            row = []
            for i in range(k):
                q = 2 * pi * (i + 0.5) / k
                u, v = sin(q), -cos(q)
                row.append((x + a * np.sign(u) * abs(u) ** (2 / self.p), y + b * np.sign(v) * abs(v) ** (2 / self.p), z))
            hoops.append(row)
        skin(hoops, mat, edge, True)

    def face(self, which, flip=1):
        """The front, back, out or in side as a surface: (along, up)."""

        def fn(a, b):
            x, y, hw, hd = self.fn(b)
            if which in ("front", "back"):
                t = np.clip(np.abs((a - x) / hw), 0, 0.999)
                d = hd * (1 - t**self.p) ** (1 / self.p)
                return a, y + (d if which == "back" else -d), b
            a = a * flip
            t = np.clip(np.abs((a - y) / hd), 0, 0.999)
            d = hw * (1 - t**self.p) ** (1 / self.p)
            return x + (d if which == "out" else -d), a, b

        return field(fn)


def on_plate(surf, a, b, lift, away, turn=0.0):
    """A frame standing on a plate: -Y out of it, Z up it. For `f.base`."""
    p, n = s.at(surf, a, b, lift, away)
    x = (s.at(surf, a + 4, b, lift, away)[0] - p).normalized()
    y = -n
    x = (x - y * x.dot(y)).normalized()
    if x.cross(y).dot(s.at(surf, a, b + 4, lift, away)[0] - p) < 0:
        x = -x
    z = x.cross(y)
    m = Matrix((x, y, z)).transposed().to_4x4()
    m.translation = p
    return m @ rot(turn, "Y")


class world:
    """Whatever is made inside is already in the machine's millimetres."""

    def __init__(self, m=IDENTITY):
        self.m = m

    def __enter__(self):
        self.keep, f.base = f.base, self.m

    def __exit__(self, *_):
        f.base = self.keep


def brick(surf, a, b, w, h, d, away, lift=0.0, turn=0.0, mat="brick"):
    """An explosive reactive block: a pressed box on two studs, with a lid."""
    j = f.rng.uniform(-1, 1, 3) if f.hi else (0, 0, 0)
    with world(on_plate(surf, a + j[0] * 1.5, b + j[1] * 1.2, lift, away, turn + j[2] * 0.7)):
        box((0, -d / 2, 0), (w, d, h), mat, 4.5, IDENTITY, 0 if not f.hi else 7)
        if f.hi:
            box((0, -d - 1.2, 0), (w - 15, 3.2, h - 15), mat, 1.5, IDENTITY, 8)
            for x in (-1, 1):
                box((x * w * 0.19, -d - 3.6, 0), (9, 4, h * 0.56), mat, 1.8)
                nut((x * (w / 2 - 13), -d - 2, x * (h / 2 - 13)), -Y, 5.2, 4)
            box((0, -d * 0.55, h / 2 + 1), (w * 0.34, 14, 5), "iron", 1)


def pocked(surf, spots, away, lift=0.0):
    """Rounds that hit and went somewhere else: paint spalled off to primer, a
    dish knocked in the steel. (a, b, radius[, how long, which way])"""
    if not f.hi:
        return
    for a, b, r, *slant in spots:
        long, turn = slant or (1.0, 0.0)
        wild = lambda k, n=22: k * (1 + 0.16 * np.sin(np.arange(n) * 2 * pi / n * 3 + f.rng.uniform(0, 6)) + f.rng.uniform(-0.16, 0.16, n))
        q = np.arange(22) * 2 * pi / 22
        with world(on_plate(surf, a, b, lift, away, turn)):
            for mat, rows in (("spall", ((1.75, -0.5), (1.70, 0.7), (0.9, 0.9))), ("dent", ((1.0, 0.0), (0.86, 0.26 * r), (0.62, 0.13 * r), (0.22, 0.09 * r)))):
                lobe = wild(r)
                skin([[(x * long, -h, z) for x, z in zip(np.cos(q) * lobe * k, np.sin(q) * lobe * k)] for k, h in rows], mat, 0, mat == "dent")


def studs(surf, a, b, w, h, away):
    """Where a block has already gone off: the rail, two studs and the scorch."""
    with world(on_plate(surf, a, b, 0, away)):
        box((0, -3, 0), (w * 0.92, 5, 20), "burnt", 1.5)
        if f.hi:
            for x in (-1, 1):
                cyl((x * w * 0.28, 0, 0), (x * w * 0.28, -26, 0), 5.5, "burnt", 0.8, 12)
                ring((x * w * 0.28, -4, 0), -Y, 11, 5.5, 4, "burnt", 0.6, 20)


def funnel(c, rows, mat, edge=2.0, m=IDENTITY):
    """A stepped rectangular opening: rows of w, h, y, corner, x, z run from the
    outside of the casting round to the back of the hole."""
    c = V(c)
    rings = []
    for w, h, y, cut, *off in rows:
        dx, dz = off or (0, 0)
        rings.append([m.to_3x3() @ V((x + dx, y, z + dz)) + c for x, z in s.outline(w, h, cut)])
    skin(rings, mat, edge, False, True)


def link(m, w=190, p=80, t=30):
    """One track shoe. X across it, Z the way the track runs, -Y to the ground."""
    with world(m):
        box((0, -t * 0.32, 0), (w * 0.84, t * 0.62, p * 0.74), "track", 3)
        for x in (-1, 1):
            box((x * w * 0.455, -t * 0.40, p * 0.5), (w * 0.09, t * 0.86, p * 0.70), "track", 3.5, IDENTITY, 6 if f.hi else 0)
        if not f.hi:
            box((0, -t * 0.80, 0), (w * 0.80, t * 0.56, p * 0.30), "track", 0)
            return
        # The grouser: a heavy chevron, worn round
        for x in (-1, 1):
            skin([[(x * w * 0.40, -t * 0.4, p * (z + 0.10)), (x * w * 0.02, -t * 0.4, p * (z - 0.06)), (x * w * 0.02, -t * 1.08, p * (z * 0.66 - 0.04)), (x * w * 0.40, -t * 1.08, p * (z * 0.66 + 0.07))] for z in (-0.18, 0.18)], "track", 4)
        n = 7
        for i in range(n):
            x, z = (i - (n - 1) / 2) * w * 0.81 / n, p * (0.5 if i % 2 else -0.5)
            cyl((x - w * 0.053, -t * 0.34, z), (x + w * 0.053, -t * 0.34, z), t * 0.44, "track", 2, 20)
        for x in (-1, 1):
            nut((x * w * 0.455, -t * 0.84, p * 0.5), -Y, 8, 6, "track", "track")


def track(points, out, w, t=30):
    """Shoes along a line. `out(i)` which way the ground was."""
    for i, (a, b) in enumerate(zip(points, points[1:])):
        a, b = V(a), V(b)
        z = (b - a).normalized()
        y = -V(out(i) if callable(out) else out)
        y = (y - z * y.dot(z)).normalized()
        m = Matrix((y.cross(z), y, z)).transposed().to_4x4()
        m.translation = (a + b) / 2
        link(f.base @ m, w, (b - a).length, t)


def welded(rings, mat="cast", edge=7, seams=(), r=6.0, paint="olive"):
    """A box of plate: flat faces, and a run of weld down the corners named."""
    skin(rings, mat, edge)
    for i in seams:
        s.bead([ring_[i] for ring_ in rings], r, paint, 10)


def octagon(rows, mat="cast", edge=7, seams=(0, 1, 2, 3)):
    """Corners cut by hand. rows: z, x, y, width, depth, cut"""
    welded([[(x + i, y + j, z) for i, j in s.outline(w, d, c)] for z, x, y, w, d, c in rows], mat, edge, seams)


def along_x(rows, mat="cast", edge=6):
    """A profile in (y, z) carried across: rows of x, points."""
    skin([[(x, y, z) for y, z in pts] for x, pts in rows], mat, edge)


def level(y=0.0, k=0.0, lean=0.0, mid=0.0, sign=-1):
    """A flat plate standing up, facing front (or back): (x, z)."""
    return field(lambda a, b: (a, sign * (y - k * np.abs(a) + lean * (b - mid)), b))


def beside(x=0.0, lean=0.0, mid=0.0, flip=1, bow=0.0):
    """A flat plate standing up, facing out: (y, z)."""
    return field(lambda a, b: (x + lean * (b - mid) - bow * a * a, a * flip, b))


def cable(ctrl, r, mat="track", eyes=False):
    """Wire rope, six strands."""
    length = np.linalg.norm(np.diff(spline(ctrl, 24), axis=0), axis=1).sum()
    n = max(8, int(length / 9)) if f.hi else 2 * (len(ctrl) - 1)
    p = spline(ctrl, n)
    if not f.hi:
        tube(p, r, mat, 5)
    else:
        t, u, v = sweep(p)
        turn = np.linspace(0, length / (r * 7.5) * 2 * pi, n + 1)
        for i in range(6):
            q = turn + i * pi / 3
            tube(p + u * (np.cos(q) * r * 0.62)[:, None] + v * (np.sin(q) * r * 0.62)[:, None], r * 0.38, mat, 7)
        tube(p, r * 0.45, "void", 6)
    if eyes:
        for i, j in ((0, 1), (-1, -2)):
            a = V(p[i])
            d = (a - V(p[j])).normalized()
            cyl(a - d * 34, a + d * 8, r * 1.5, "track", 2, 16)
            u, v, _ = basis(d)
            e = a + d * (8 + r * 1.9)
            ring(e - u * r * 0.7, u, r * 2.3, r * 1.2, r * 1.4, "track", 2, 28)


def hook(p, m=IDENTITY, k=1.0, shackle=True):
    """A towing horn cut from plate, welded on, with its shackle hanging."""
    with world(f.base @ shift(*p) @ m):
        pts = [(-34, -34), (30, -34), (46, -8), (40, 22), (14, 34), (-34, 30)]
        for x in (-17, 17):
            skin([[(x + i, -(a + 34) * k, b * k) for a, b in pts] for i in (-8, 8)], "cast", 3)
        cyl((-30, -56 * k, 2), (30, -56 * k, 2), 13 * k, "track", 2, 20)
        if shackle:
            path = [(-24, -56 * k, 0), (-32, -64 * k, -34 * k), (-24, -70 * k, -70 * k), (0, -72 * k, -86 * k), (24, -70 * k, -70 * k), (32, -64 * k, -34 * k), (24, -56 * k, 0)]
            tube(spline(path, 20 if f.hi else 6), 9.5 * k, "track", 12)


def lift_eye(surf, a, b, away, k=1.0, turn=0.0):
    """A bent bar welded on at both feet, to hang the whole thing from a crane."""
    with world(on_plate(surf, a, b, 0, away, turn)):
        path = [(-26 * k, 6, 0), (-26 * k, -18 * k, 0), (-14 * k, -34 * k, 0), (14 * k, -34 * k, 0), (26 * k, -18 * k, 0), (26 * k, 6, 0)]
        tube(spline(path, 18) if f.hi else path[0:1] + path[2:4] + path[5:], 8 * k, "cast", 10)
        if f.hi:
            for x in (-1, 1):
                ring((x * 26 * k, 1, 0), -Y, 16 * k, 7 * k, 5, "cast", 2.4, 20)


def periscope(p, yaw=0.0, k=1.0, lit=False):
    """A vision block: an armoured cowl over a prism."""
    with world(f.base @ shift(*p) @ rot(yaw, "Z")):
        loft([(-14 * k, 0, 0, 62 * k, 46 * k, 5), (16 * k, 0, 0, 60 * k, 44 * k, 6), (28 * k, 0, 8 * k, 50 * k, 26 * k, 6)], "cast", 3)
        box((0, -22 * k, 6 * k), (46 * k, 4, 15 * k), "void", 0.8)
        box((0, -23.4 * k, 6 * k), (41 * k, 3, 10 * k), "sight" if lit else "lamp", 0.8)
        box((0, -30 * k, 18 * k), (60 * k, 18 * k, 5), "cast", 1.5, rot(-10, "X"))


# ------------------------------------------------------------------ hull

NOSE = curve([(1560, 178), (1640, 196), (1740, 240), (1830, 276), (1910, 299), (1968, 304), (2030, 292), (2110, 256), (2200, 210), (2262, 176)])
PIKE = 0.34


def glacis(a, b):
    """Two rolled plates meeting on a ridge, like an IS-3's."""
    return a, -(NOSE(b)[0] - PIKE * np.abs(a)), b


def thorax():
    s.on(1)
    place("Thorax", IDENTITY, (0, 0, 1660), "Lumbar")
    away = (0, 60, 1960)
    rows = [(1620, 318, 150), (1700, 344, 186), (1800, 374, 214), (1905, 392, 226), (1968, 398, 228), (2030, 398, 228), (2120, 390, 226), (2204, 360, 214), (2240, 330, 196)]
    rings = []
    for z, w, back in rows:
        n = float(NOSE(z)[0]) - 16
        half = [(0, -n), (w, -n + PIKE * w), (w + 10, 0), (w, back - 70), (w - 80, back), (0, back)]
        rings.append([(x, y, z) for x, y in half] + [(-x, y, z) for x, y in half[-2:0:-1]])
    skin(rings, "olive", 6)
    for sx in (1, -1):
        s.on(sx)
        hold("Thorax")
        surf = field(glacis)
        upper = [(5, 1974), (394, 1974), (398, 2050), (356, 2196), (300, 2226), (5, 2226)]
        lower = [(5, 1966), (392, 1966), (372, 1830), (340, 1690), (318, 1588), (238, 1572), (5, 1572)]
        shell(upper, surf, 36, "cast", away, 3, 8)
        shell(lower, surf, 28, "olive", away, 3, 7)
        s.rim([(5, 1970), (394, 1970)], surf, away, 7.5, "olive", 29, 10, False)
        s.rim([(356, 2196), (398, 2050), (394, 1974), (372, 1830), (318, 1588)], surf, away, 7.5, "olive", 1, 10, False)
    s.on(1)
    hold("Thorax")
    surf = field(glacis)
    for lo, hi, h in ((2066, 2222, 41), (1582, 1876, 33)):
        s.bead([s.at(surf, 0.5, z, h - 5, away)[0] for z in np.linspace(lo, hi, 14)], 9.5, "olive", 12)
    armour(away)
    cells()
    roof()
    flanks()
    shoulders()
    engine()


def armour(away):
    """What the field workshop hung on the front."""
    lay = ((2012, (190, 330)), (2096, (72, 206, 338)), (2178, (150, 284)))
    for sx in (1, -1):
        s.on(sx)
        hold("Thorax")
        surf, mid = field(glacis), inside(away)
        for b, xs in lay:
            for a in xs:
                if sx < 0 and (a, b) == (206, 2096):
                    studs(surf, a, b, 126, 82, mid)  # That one did its job
                else:
                    brick(surf, a, b, 116 if a > 335 else 128, 82, 50, mid, 36, -4 if sx < 0 and a == 330 else 0)
    # Lower plate: spare shoes on the left, the towing gear on the right
    s.on(1)
    hold("Thorax")
    surf = field(glacis)
    for i in range(5):
        link(on_plate(surf, 52 + i * 70, 1806, 28, away, 90), 208, 70, 32)
    for b in (1910, 1702):
        with world(on_plate(surf, 192, b, 28, away)):
            box((0, -20, 0), (360, 14, 26), "iron", 2.5)
            if f.hi:
                for x in (-172, -100, 100, 172):
                    nut((x, -27, 0), -Y, 9, 8, "iron", "iron")
    s.on(-1)
    hold("Thorax")
    surf, mid = field(glacis), inside(away)
    for a, b in ((104, 1760), (274, 1760)):
        with world(on_plate(surf, a, b, 28, mid)):
            hook((0, 0, 0), IDENTITY, 1.25, a == 104)
    p = lambda a, b, h=15: tuple(s.at(surf, a, b, 28 + h, mid)[0])
    keep = f.base
    f.base = IDENTITY
    cable([(430, 20, 1888), (420, -80, 1890), p(384, 1900), p(300, 1902), p(170, 1902), p(66, 1902), p(30, 1884, 20), p(66, 1864), p(170, 1862), p(300, 1860), p(384, 1856), (418, -80, 1850), (426, 20, 1846)], 13)
    f.base = keep
    for a in (120, 340):
        with world(on_plate(surf, a, 1882, 28, mid)):
            box((0, -16, 0), (24, 36, 84), "iron", 3, IDENTITY, 0)
            nut((0, -33, 0), -Y, 9, 8, "iron", "iron")
    s.on(1)
    hold("Thorax")
    surf = field(glacis)
    pocked(surf, [(212, 1652, 13), (300, 1668, 9, 2.6, 24), (60, 1660, 10), (344, 1930, 8)], away, 28)
    s.on(-1)
    hold("Thorax")
    pocked(field(glacis), [(206, 1812, 15), (190, 1700, 11, 2.4, -18), (312, 1690, 9), (338, 1790, 8), (150, 1652, 10), (60, 1816, 9)], inside(away), 28)
    pocked(field(glacis), [(214, 2110, 14), (176, 2086, 9)], inside(away), 36)
    # An apron of belting under the lip, to keep the mud off the turret race
    for sx in (1, -1):
        s.on(sx)
        hold("Thorax")
        surf = field(glacis)
        shell([(8, 1606), (300, 1606), (296, 1512), (180, 1500), (12, 1508)], surf, 10, "rubber", away, 6, 2, seat=4)
        with world(on_plate(surf, 154, 1592, 28, away)):
            box((0, -4, 0), (292, 9, 26), "iron", 2)
            if f.hi:
                for i in range(6):
                    nut((-124 + i * 50, -8, 0), -Y, 7, 6, "iron", "iron")
    s.on(1)


def headlight(p, k=1.0):
    """Blackout driving lamp behind its brush guard."""
    with world(f.base @ shift(*p) @ Matrix.Scale(k, 4)):
        box((0, 10, -36), (70, 60, 44), "iron", 4, IDENTITY, 12)
        turned((0, 30, 0), -Y, [(0, 30), (14, 44), (58, 47), (62, 47), (62, 40), (52, 37), (52, 0.5)], "olive", 1.5, 40)
        disk((0, -23, 0), -Y, 39, 4, "lamp", 0.8, 36)
        if f.hi:
            for i in (-1, 0, 1):
                box((0, -30, i * 13 - 2), (66 - abs(i) * 14, 6, 3), "olive", 0.8, rot(20, "X"))
            box((0, -28, 23), (74, 4, 28), "olive", 1.2, IDENTITY, 12)
        for x in (-58, 0, 58):
            path = [(x, 40, 62), (x, -20, 66), (x * 0.94, -60, 40), (x * 0.92, -64, -24), (x * 0.94, -50, -56)]
            tube(spline(path, 22) if f.hi else path, 6.5, "iron", 8)
        tube([(-57, -54, 46), (57, -54, 46)], 5.5, "iron", 8)


def cells():
    """The driver's hatch, welded up. Three reserve cells sit where his vision
    blocks were; the game closes a shutter over the outer two as they empty."""
    hold("Thorax")
    c = V((0, 0, 1962))
    funnel(c, [(248, 190, -262, 40), (232, 176, -362, 36), (210, 156, -388, 28), (166, 92, -388, 12), (160, 86, -374, 10), (152, 80, -374, 9), (142, 74, -352, 8), (140, 72, -318, 8)], "cast", 4)
    box((0, -322, 1962), (150, 14, 84), "void", 0)
    for x in (-50, 0, 50):
        m = rot(-10, "X")
        box((x, -334, 1962), (26, 14, 66), "iron", 1.5, m)
        box((x, -339.5, 1962), (11, 5, 46), "amber", 1, m)
        if f.hi:
            for z in (-28, 28):
                box((x, -342, 1962 + z * 0.98), (20, 5, 5), "steel", 0.8, m)
    along_x([(x, [(-300, 2050), (-404 + abs(x) * 0.08, 2026), (-406 + abs(x) * 0.08, 2042), (-300, 2076)]) for x in (-134, 0, 134)], "cast", 5)
    for x in (-78, 78):
        cyl((x - 26, -332, 2080), (x + 26, -332, 2080), 15, "iron", 2, 20)
    if f.hi:
        for x in (-98, 98):
            for z in (-62, 62):
                nut((x, -378, 1962 + z), V((0.2 * np.sign(x), -1, 0)), 9, 8, "iron", "iron")


def roof():
    """The race the head turns in, sunk in a well of armour."""
    hold("Thorax")
    n = V((0, -0.18, 1))
    turned((0, -92, 2212), n, [(0, 206), (22, 206), (30, 198), (30, 150), (0, 150)], "iron", 3, 64, True)
    if f.hi:
        for i in range(30):
            q = 2 * pi * i / 30
            bolt((sin(q) * 176, -97 - cos(q) * 173, 2242 - cos(q) * 31), n, 7)

    def wall(a, b):
        q = a / 262
        r = 262 + (b - 2230) * 0.16
        return r * np.sin(q), -124 - r * np.cos(q), b

    for sx in (1, -1):
        s.on(sx)
        hold("Thorax")
        surf, mid = field(wall), (0, -124, 2260)
        q = lambda deg: deg * pi / 180 * 262
        high = 2332 if sx > 0 else 2352
        shell([(q(58), 2206), (q(172), 2206), (q(172), high + 14), (q(146), high + 14), (q(98), high), (q(74), high - 34), (q(58), 2262)], surf, 48, "cast", mid, 6, 9)
        s.rim([(q(172), 2216), (q(58), 2216)], surf, mid, 9, "olive", 46, 11, False)
        for deg in (92, 124):
            with world(on_plate(surf, q(deg), high - 44, 48, mid)):
                box((0, -7, 0), (74, 16, 34), "cast", 3)
                box((0, -15, 0), (58, 3, 16), "lamp", 0.8)
    s.on(1)
    # The bustle: what it needs behind its head is behind armour
    rings = [[(x * w, y, z) for x, y in ((-1, a), (-0.86, a - 26), (0.86, a - 26), (1, a), (1, c - 40), (0.8, c), (-0.8, c), (-1, c - 40))] for z, w, a, c in ((2196, 262, 150, 306), (2300, 254, 156, 300), (2356, 214, 172, 276))]
    welded(rings, "olive", 7, (1, 2))
    for x in (-108, 108):
        with world(shift(x, 226, 2352) @ rot(-90, "X")):
            s.louvres((0, 0, 0), 150, 84, 6, "iron", "void", IDENTITY, 34, 12, 5)


def flanks():
    """Hull sides: slabs over the ribs, a vent for the pumps."""
    for sx in (1, -1):
        s.on(sx)
        hold("Thorax")
        away = (0, 0, 1840)
        side = field(lambda a, b: (np.interp(b, [1620, 1700, 1800, 1905, 1968], [328, 354, 384, 402, 408]) - 0.0002 * a * a, a * f.side, b))
        flat = lambda pts: [(a * sx, b) for a, b in pts]
        shell(flat([(-128, 1930), (-146, 1820), (-134, 1640), (-120, 1590), (110, 1590), (156, 1690), (160, 1930)]), side, 28, "cast", away, 6, 7)
        if f.hi:
            for a, b in ((-108, 1896), (-108, 1640), (108, 1660), (132, 1896), (14, 1896)):
                with world(on_plate(side, a * sx, b, 28, away)):
                    nut((0, 0, 0), -Y, 13, 11, "iron", "iron")
        with world(on_plate(side, 16 * sx, 1770, 28, away)):
            s.louvres((0, -4, 0), 150, 108, 5, "iron", "void", IDENTITY, 30, 16, 7)
            funnel((0, 0, 0), [(188, 144, 4, 14), (182, 138, -20, 14), (156, 114, -20, 8), (154, 112, 4, 8)], "olive", 3)
    s.on(1)


def shoulders():
    """Final drives. The arms turn on the same bearings the sprockets did."""
    for sx in (1, -1):
        s.on(sx)
        hold("Thorax")
        c = V((0, -8, 2110))
        turned(c + X * 318, X, [(0, 168), (54, 164), (64, 152), (92, 150), (100, 138), (188, 134)], "cast", 5, 56)
        if f.hi:
            for i in range(16):
                q = 2 * pi * i / 16
                nut(c + V((412, cos(q) * 142, sin(q) * 142)), X, 9, 8, "iron", "iron")
        ram((304, 118, 1812), (446, 70, 2050), 24, "iron")
        ram((318, -96, 1800), (446, -70, 2036), 20, "iron")
    s.on(1)


def engine():
    """The back deck: Tiger-pattern stacks in cast shrouds, grilles, the hatch."""
    s.on(1)
    hold("Thorax")
    welded([[(x * w, y, z) for x, y in ((-1, 190), (1, 190), (1, d - 30), (0.86, d), (-0.86, d), (-1, d - 30))] for z, w, d in ((1640, 190, 232), (1730, 222, 292), (2190, 228, 306), (2214, 220, 296))], "olive", 7, (3, 4))
    welded([[(x * 82, y, z) for x, y in ((-1, 280), (1, 280), (0.9, d), (-0.9, d))] for z, d in ((1790, 316), (1810, 330), (2130, 336), (2150, 322))], "cast", 6, ())
    s.louvres((0, 338, 2050), 128, 130, 7, "iron", "void", rot(180, "Z"), 34, 18, 6)
    disk((0, 326, 1896), Y, 40, 20, "cast", 4, 40)
    disk((0, 344, 1896), Y, 16, 7, "iron", 1.5, 6)
    s.grab((-50, 330, 1966), (50, 330, 1966), (0, 34, 0), 8, "iron")
    for sx in (1, -1):
        s.on(sx)
        hold("Thorax")
        x, y = 156, 356
        # Muffler, and the cast cup that keeps rounds off its foot
        turned((x, y, 1770), Z, [(0, 54), (14, 64), (380, 64), (404, 48)], "burnt", 3, 40)
        turned((x, y, 2164), Z, [(0, 40), (208, 40), (212, 46), (230, 46), (230, 34), (120, 32)], "burnt", 2, 32, True)
        octagon([(1716, x, y, 148, 148, 42), (1744, x, y, 172, 170, 50), (1860, x, y, 170, 168, 50), (1886, x, y, 152, 150, 44)], "cast", 7, ())
        # Sheet heat guard, open at the back, dented
        guard = field(lambda a, b: (x + 86 * np.sin(a / 86), y + 86 * np.cos(a / 86), b))
        shell([(-138, 1882), (138, 1882), (138, 2080), (104, 2120), (-104, 2120), (-138, 2080)], guard, 5, "soot", (x, y, 1980), 12, 1.4)
        if f.hi:
            for z in (1918, 2070):
                s.clamp((x, y, z), Z, 70, 20, "burnt", (0.3, 1, 0))
        # The end cut on the slant, with a bar across to stop a grenade
        ring((x, y, 2388), V((0, 0.5, 1)), 48, 33, 16, "burnt", 2.5, 36)
        box((x, y, 2404), (9, 74, 8), "burnt", 1.5, rot(-26, "X"))
        s.louvres((302, 214, 2070), 110, 200, 7, "iron", "void", rot(158, "Z"), 34, 18, 7)
        hose([(210, 282, 1800), (262, 262, 1720), (232, 214, 1600), (150, 160, 1500)], 19, "rubber", 18)
        hose([(90, 268, 1740), (108, 262, 1640), (92, 214, 1560), (70, 160, 1490)], 14, "rubber", 0)
    s.on(1)
    magazine()
    rack()


def magazine():
    """Left: the pedestal the cannon turns on, and its ammunition."""
    hold("Thorax")
    foot = Cast([(2186, 372, 128, 98, 108), (2240, 380, 136, 88, 98), (2310, 396, 148, 88, 92), (2368, 402, 150, 96, 96)], 2.4)
    foot.make("cast", 56, 12)
    turned((402, 150, 2364), Z, [(0, 104), (18, 104), (24, 98), (28, 98), (28, 74), (0, 74)], "iron", 2, 56, True)
    disk((402, 150, 2360), Z, 90, 24, "void", 0, 40)
    if f.hi:
        for i in range(16):
            q = 2 * pi * i / 16
            bolt((402 + 88 * cos(q), 150 + 88 * sin(q), 2391), Z, 6)
    # The box: 120 rounds, bolted to the hull through two brackets
    box((420, 334, 2122), (186, 172, 300), "olive", 6, IDENTITY, 10)
    box((420, 334, 2280), (194, 180, 26), "olive", 5, IDENTITY, 10)
    surf = field(lambda a, b: (513 + 0 * a, 334 + a, 2130 + b))
    shell([(-72, -108), (72, -108), (72, 108), (-72, 108)], surf, 7, "breech", (420, 334, 2130), 10, 3)
    for z in (2020, 2232):
        box((420, 334, z), (200, 186, 14), "iron", 2, IDENTITY, 8)
    if f.hi:
        for y in (278, 390):
            box((520, y, 2262), (12, 20, 48), "steel", 2)
            cyl((514, y, 2240), (530, y, 2240), 7, "steel", 1, 12)
        s.grab((372, 422, 2160), (468, 422, 2160), (0, 26, 0), 6.5, "iron")
    for z in (1998, 2196):
        beam((330, 236, z), (352, 300, z), 46, 40, "iron", 3, 8)
    # Chute mouth
    funnel((404, 300, 2306), [(98, 62, 28, 8), (98, 62, -28, 8), (82, 46, -28, 5), (82, 46, 28, 5)], "iron", 1.6, rot(-90, "X"))


def rack():
    """Right: what it carries for itself. A spare road wheel, two whips."""
    s.on(-1)
    hold("Thorax")
    c = V((352, 270, 2060))
    n = V((0.52, 0.84, 0.10)).normalized()
    with world(IDENTITY):
        pass
    s.wheel(c + n * 34, n, 128, 58, "rubber", "olive", "iron", 10)
    cyl(c - n * 60, c + n * 60, 26, "iron", 3, 24)
    nut(c + n * 66, n, 24, 20, "iron", "iron")
    for i in range(2):
        x, y = 300 + i * 52, 120 + i * 40
        box((x, y, 2246), (48, 48, 24), "iron", 3, IDENTITY, 8)
        cyl((x, y, 2256), (x, y, 2300), 15, "rubber", 2, 18, 11)
        s.coil((x, y, 2300), (x, y, 2348), 11, 7, 3, 0.4) if f.hi else cyl((x, y, 2300), (x, y, 2348), 9, "iron", 0, 8)
        cyl((x, y, 2348), (x + 6, y + 34 + i * 20, 2690 - i * 170), 3.6, "iron", 0, 8, 1.8)
    s.on(1)


# ------------------------------------------------------------------ waist and hips


def waist():
    """A turret race, and lames of plate over it. It turns, it hardly bends."""
    place("Lumbar", IDENTITY, (0, 0, 1362), "Pelvis")
    cyl((0, 0, 1330), (0, 0, 1700), 176, "void", 0, 40)
    turned((0, 0, 1380), Z, [(0, 256), (10, 264), (34, 264), (44, 254), (44, 170), (0, 170)], "iron", 3, 72, True)
    if f.hi:
        for i in range(34):
            q = 2 * pi * i / 34
            nut((sin(q) * 238, cos(q) * 238, 1424), Z, 9, 8, "iron", "iron")
    for i in range(3):
        z, k = 1430 + i * 62, 1 + i * 0.055
        rings = []
        for dz, g in ((0, 1.0), (10, 1.03), (54, 1.0), (72, 0.93)):
            w, n, d = 246 * k * g, 214 * k * g, 196 * k * g
            half = [(0, -n), (w * 0.72, -n + PIKE * w * 0.72), (w, -40), (w, 90), (w * 0.62, d), (0, d)]
            rings.append([(x, y, z + dz) for x, y in half] + [(-x, y, z + dz) for x, y in half[-2:0:-1]])
        welded(rings, "olive" if i % 2 else "cast", 6, (0,))
    for sx in (1, -1):
        s.on(sx)
        hold("Lumbar")
        ram((226, -96, 1404), (300, -84, 1690), 26, "iron")
        ram((206, 116, 1404), (268, 120, 1690), 26, "iron")
        hose([(236, 10, 1420), (292, 24, 1500), (300, 24, 1590), (276, 16, 1680)], 17, "rubber", 18)
    s.on(1)


def pelvis():
    """A hull with a transmission under it, and fenders over the legs."""
    s.on(1)
    place("Pelvis", IDENTITY, (0, 0, 1200))
    away = (0, 0, 1260)
    bow = curve([(1170, 168), (1210, 206), (1290, 234), (1392, 206)])
    rings = []
    for z, w, back in [(1178, 150, 150), (1216, 214, 190), (1290, 274, 206), (1356, 284, 200), (1388, 262, 186)]:
        n = float(bow(z)[0]) - 12
        half = [(0, -n), (w, -n + PIKE * w), (w + 4, 40), (w - 40, back), (0, back)]
        rings.append([(x, y, z) for x, y in half] + [(-x, y, z) for x, y in half[-2:0:-1]])
    skin(rings, "olive", 6)
    # Three-piece transmission cover, flanges bolted
    turned((-150, 0, 1172), X, [(0, 108), (12, 128), (44, 128), (44, 146), (66, 146), (66, 132), (234, 132), (234, 146), (256, 146), (256, 128), (288, 128), (300, 108)], "cast", 5, 48)
    if f.hi:
        for x in (-106, 84):
            for i in range(18):
                q = 2 * pi * i / 18
                for e, d in ((x, -X), (x + 22, X)):
                    nut((e, 137 * cos(q), 1172 + 137 * sin(q)), d, 6.5, 6, "iron", "iron")
    nose = lambda a, b: (a, -(bow(b)[0] - PIKE * np.abs(a)), b)
    for sx in (1, -1):
        s.on(sx)
        hold("Pelvis")
        surf = field(nose)
        pts = [(4, 1382), (240, 1382), (276, 1340), (262, 1262), (206, 1206), (4, 1192)]
        shell(pts, surf, 32, "cast", away, 4, 8)
        s.rim(pts[1:], surf, away, 7.5, "olive", 1, 10, False)
        with world(on_plate(surf, 128, 1280, 32, away)):
            hook((0, 0, 0), IDENTITY, 1.15, sx > 0)
        if f.hi:
            for a, b in ((226, 1352), (216, 1236), (36, 1352), (36, 1222)):
                with world(on_plate(surf, a, b, 32, away)):
                    nut((0, 0, 0), -Y, 13, 11, "iron", "iron")
        turned((176, 12, 1195), X, [(0, 128), (24, 134), (44, 134)], "iron", 4, 48)
        pocked(surf, [(196, 1300, 12), (60, 1240, 9, 2.4, 16)] if sx > 0 else [(70, 1330, 10), (216, 1290, 9)], away, 32)
        fender()
        skirts()
        box((140, 206, 1300), (150, 26, 104), "olive", 5, IDENTITY, 10)
        disk((180, 218, 1316), Y, 19, 10, "iron", 1.5, 24)
        disk((180, 227, 1316), Y, 13, 3, "lens", 0.8, 24)
        hose([(96, 196, 1370), (126, 236, 1430), (160, 216, 1490), (160, 170, 1550)], 15, "rubber", 18)
    s.on(1)
    hold("Pelvis")
    s.bead([(0, -(float(bow(z)[0]) + 30), z) for z in np.linspace(1200, 1376, 12)], 9, "olive", 12)
    box((0, 214, 1270), (110, 40, 110), "iron", 5, IDENTITY, 16)
    s.grab((-24, 230, 1270), (24, 230, 1270), (0, 52, 0), 13, "track")


def fender():
    """The track guard. It carries what the hull can't."""
    line = [(-300, 1236), (-306, 1290), (-284, 1346), (-236, 1376), (-120, 1384), (180, 1384), (240, 1370), (276, 1330), (284, 1270)]
    prof = [(y, z) for y, z in line] + [(y + (14 if y < -230 else -14 if y > 230 else 0), z - (4 if abs(y) > 230 else 13)) for y, z in line[::-1]]
    along_x([(232, prof), (430, prof)], "olive", 3.5)
    if f.hi:
        for x in (262, 400):
            s.rivets([(x, -300, 1300), (x, -306, 1262)], 34, 6, "olive", -Y)
    if f.side > 0:
        octagon([(1384, 336, -150, 150, 170, 10), (1478, 336, -150, 150, 170, 10)], "olive", 5, ())
        octagon([(1478, 336, -150, 160, 180, 12), (1500, 336, -150, 152, 172, 12)], "cast", 4, ())
        if f.hi:
            for y in (-196, -104):
                box((414, y, 1468), (9, 22, 54), "steel", 2)
    else:
        headlight((348, -236, 1452), 1.12)
        box((336, -96, 1420), (140, 150, 74), "olive", 6, IDENTITY, 12)
    box((336, 100, 1424), (150, 220, 82), "cast", 7, IDENTITY, 16)
    if f.hi:
        s.grab((336, 60, 1465), (336, 140, 1465), (0, 0, 24), 7, "iron")


def skirts():
    """Side skirts on their hinges, rubber along the bottom."""
    away = (0, 0, 1200)
    side = field(lambda a, b: (424 - 0.12 * (b - 1190), a * f.side, b))
    for i, (lo, hi, a0, a1) in enumerate(((1092, 1362, -258, -90), (1062, 1362, -82, 88), (1092, 1362, 96, 258))):
        a0, a1 = (a0, a1) if f.side > 0 else (-a1, -a0)
        front = (i == 0) == (f.side > 0)
        c0, c1 = ((44, 0) if front else (0, 44)) if i != 1 else (0, 0)
        shell([(a0, hi), (a1, hi), (a1, lo + c1), (a1 - c1, lo), (a0 + c0, lo), (a0, lo + c0)], side, 20, ("olive", "cast", "brick")[i], away, 4, 4, seat=(3, 0, 3)[i])
        shell([(a0 + 8 + c0 * 0.6, lo + 26), (a1 - 8 - c1 * 0.6, lo + 26), (a1 - 14 - c1 * 0.6, lo - 50), (a0 + 14 + c0 * 0.6, lo - 44)], side, 9, "rubber", away, 4, 1.5, seat=4)
        m = (a0 + a1) / 2
        with world(on_plate(side, m, lo + 26, 22, away)):
            box((0, -4, 0), (abs(a1 - a0) - 34 - c0 - c1, 8, 24), "iron", 2)
            if f.hi:
                for x in (-46, 0, 46):
                    nut((x, -8, 0), -Y, 7.5, 7, "iron", "iron")
        for a in (a0 + 36, a1 - 36):
            with world(on_plate(side, a, hi - 12, 22, away)):
                box((0, -5, -10), (38, 11, 62), "iron", 2.5)
                cyl((-25, -6, 24), (25, -6, 24), 12, "iron", 1.5, 16)
                if f.hi:
                    nut((0, -10, -24), -Y, 8, 7, "iron", "iron")


def skirts():
    """Side skirts on their hinges, rubber along the bottom."""
    away = (0, 0, 1200)
    side = field(lambda a, b: (366 - 0.00036 * a * a - 0.10 * (b - 1190), a * f.side, b))
    for i, (lo, hi, a0, a1) in enumerate(((1086, 1352, -168, -14), (1070, 1358, -4, 176))):
        a0, a1 = (a0, a1) if f.side > 0 else (-a1, -a0)
        c = 34
        pts = [(a0, hi), (a1, hi), (a1, lo + (c if i else 0)), (a1 - (c if i else 0), lo), (a0 + (0 if i else c), lo), (a0, lo + (0 if i else c))]
        shell(pts, side, 15, "olive" if i else "cast", away, 5, 3)
        flap = [(a0 + 6, lo + 26), (a1 - 6, lo + 26), (a1 - 12, lo - 46), (a0 + 12, lo - 40)]
        shell(flap, side, 9, "rubber", away, 4, 1.5, seat=3)
        m = (a0 + a1) / 2
        with world(on_plate(side, m, lo + 22, 15, away)):
            box((0, -3, 0), (abs(a1 - a0) - 30, 6, 20), "iron", 1.5)
        for a in (a0 + 34, a1 - 34):
            with world(on_plate(side, a, hi - 8, 15, away)):
                box((0, -5, -6), (34, 9, 52), "iron", 2)
                cyl((-22, -5, 22), (22, -5, 22), 10, "iron", 1.5, 16)
                if f.hi:
                    nut((0, -9, -18), -Y, 7, 6)
        if f.hi:
            for a in (a0 + 26, m, a1 - 26):
                with world(on_plate(side, a, lo + 22, 15, away)):
                    nut((0, -6, 0), -Y, 6.5, 6)


# ------------------------------------------------------------------ head

DOME = Cast(
    [(-134, 0, 26, 152, 156), (-112, 0, 28, 186, 184), (-80, 0, 30, 212, 208), (-46, 0, 32, 217, 212), (-10, 0, 34, 205, 202), (24, 0, 40, 172, 172), (46, 0, 46, 128, 130), (60, 0, 50, 66, 72)],
    2.25,
)


def head():
    s.on(1)
    place("Cervical", IDENTITY, (0, -20, 2262), "Thorax")
    turned((0, -118, 2206), V((0, -0.3, 1)), [(0, 160), (50, 156), (60, 142), (96, 138)], "iron", 3, 56)
    place("Scanner", SKULL, (0, 28, -125), "Cervical")
    hold("Scanner", SKULL)
    # Twelve plates to a ring, rolled armour cut and welded: no curve on it
    rings = []
    for z in (-134, -108, -58, -8, 34, 58):
        x, y, hw, hd = (float(v) for v in DOME.fn(z))
        q = [2 * pi * (i + 0.5) / 12 for i in range(12)]
        bend = lambda v: np.sign(v) * abs(v) ** (2 / DOME.p) * 1.02
        rings.append([(x + hw * bend(sin(a)), y - hd * bend(cos(a)), z) for a in q])
    skin(rings, "cast", 6)
    if f.hi:
        # Beads down the corners the plates meet at
        for k in range(12):
            s.bead([rings[i][k] for i in (1, 2, 3)], 6, "olive", 11)
    sight()
    lid()
    for sx in (1, -1):
        s.on(sx)
        hold("Scanner", s.twin(SKULL))
        middle = inside((0, 30, -40))
        cheek = DOME.face("out", sx)
        # Applique, burned to shape with a torch and welded on over the cheek
        a = [(q * sx, z) for q, z in [(-112, -104), (-118, -40), (-96, 2), (40, 6), (120, -4), (150, -44), (136, -100)]]
        shell(a, cheek, 30, "olive" if sx > 0 else "cast", middle, 4, 7)
        s.rim(a, cheek, middle, 7.5, "olive", 3, 10)
        lift_eye(DOME.face("back"), 110, 4, middle, 1.0, 90)
        pocked(cheek, [(-60 * sx, -40, 12), (30 * sx, -70, 9, 2.8, 12 * sx), (90 * sx, -34, 8)] if sx > 0 else [(-40 * sx, -66, 10), (54 * sx, -30, 13)], middle, 30)
    s.on(1)


def sight():
    """The gunner's sight: slabs welded round a slot, steps cut into the slot
    to throw splash aside, and doors that never close any more."""
    hold("Scanner", SKULL)
    # Where the slabs run back at the ends
    fall = lambda x: max(0.0, abs(x) - 118) * 0.62
    span = (-196, -118, 0, 118, 196)
    along_x([(x, [(-80, 62), (-196 + fall(x), 50), (-272 + fall(x), 22), (-276 + fall(x), 4), (-150, 6)]) for x in span], "cast", 7)
    along_x([(x, [(-130, -52), (-262 + fall(x), -54), (-264 + fall(x), -72), (-226 + fall(x), -122), (-150, -140)]) for x in (-178, -118, 0, 118, 178)], "cast", 7)
    for x0, x1 in ((-190, -128), (62, 190)):
        ends = [(x, -250 + fall(x)) for x in (x0, *([-118] if x0 < -118 < x1 else []), *([118] if x0 < 118 < x1 else []), x1)]
        skin([[*[(x, y, z) for x, y in ends], (x1, -140, z), (x0, -140, z)] for z in (-54, 6)], "cast", 3)
    o = (-33, -24)
    funnel((0, 0, 0), [(198, 62, -170, 3, *o), (198, 62, -244, 3, *o), (182, 52, -246, 6, *o), (178, 48, -232, 6, *o), (166, 42, -232, 5, *o), (162, 38, -216, 5, *o), (150, 33, -216, 4, *o), (148, 32, -180, 4, *o)], "iron", 1.6)
    # Behind the slot: one wide prism, hottest in the middle
    x, z = o
    box((x, -178, z), (156, 8, 38), "void", 0)
    box((x, -184, z), (148, 6, 32), "sight", 1)
    box((x, -188, z), (112, 4, 11), "ember", 1)
    box((x, -191, z), (36, 3, 6), "core", 1)
    if f.hi:
        for i in (-46, 46):
            box((x + i, -193, z), (4, 8, 34), "iron", 0.8)
    # Coaxial lens, in its own splash cup
    p = V((112, -248, z - 1))
    turned(p, -Y, [(-10, 27), (6, 27), (12, 23), (12, 18), (4, 15), (4, 12), (-8, 11)], "iron", 1.2, 36, True)
    disk(p + Y * 4, -Y, 12, 3, "lens", 0.4, 28)
    disk(p + Y * 1.5, -Y, 5.5, 2, "ember", 0.3, 20)
    if f.hi:
        s.bead([(i, -268 + fall(i) + 6, 0) for i in np.linspace(-190, -132, 6)], 5, "olive", 9)
        s.bead([(i, -248 + fall(i), -52) for i in np.linspace(66, 188, 9)], 5, "olive", 9)
        for i in (-150, -60, 60, 150):
            nut((i, -238 + fall(i), 38), V((0, -0.35, 0.94)), 10, 9, "iron", "iron")
        for i in (-140, 140):
            nut((i, -246 + fall(i), -96), V((0, -0.82, -0.57)), 10, 9, "iron", "iron")
    brow = field(lambda a, b: (a, b, 22 - (b + 272) * (28 / 76)))
    # Straight at the eye, and too high
    pocked(brow, [(-104, -236, 11), (30, -222, 8, 2.8, 80), (92, -240, 9)], inside((0, -200, -80)), 1.5)
    prow = field(lambda a, b: (a, -(264 - (b + 72) * -0.76), b))
    pocked(prow, [(-84, -86, 10), (104, -92, 8)], inside((0, -100, -80)), 1.5)
    # Slots it breathes through, in the lower slab
    for i in range(6):
        t = (i - 2.5) * 27
        with world(f.base @ shift(t, -245, -97) @ rot(-37, "X")):
            box((0, 0, 0), (9, 9, 34), "void", 0)
    # Shutter doors, swung out past square
    for x, turn, w in ((-168, -118, 92), (178, -62, 84)):
        hold("Scanner", SKULL @ shift(x, -232 + fall(x), z) @ rot(turn if x > 0 else 180 - turn - 62 - 62, "Z"))
        cyl((0, 0, -44), (0, 0, 44), 9, "iron", 1.2, 18)
        k = 1 if x > 0 else -1
        skin([[(4, -8, -46), (w, -8, -38), (w, -8, 34), (4, -8, 46)], [(4, 9, -46), (w, 9, -38), (w, 9, 34), (4, 9, 46)]], "cast", 3.5)
        if f.hi:
            for zz in (-28, 28):
                box((16, -10 * k, zz), (38, 8, 18), "iron", 1.5)
    hold("Scanner", SKULL)


def lid():
    """Commander's cupola, low, and its vision blocks. Nobody has sat there."""
    hold("Scanner", SKULL)
    c = V((40, 74, 38))
    turned(c, Z, [(0, 92), (14, 92), (24, 84), (32, 64), (32, 0.5)], "cast", 4, 56)
    disk(c + Z * 30, Z, 58, 12, "olive", 3, 48)
    box(c + V((0, 66, 32)), (60, 36, 20), "iron", 3, IDENTITY, 6)
    s.grab(c + V((-22, -12, 41)), c + V((22, -12, 41)), (0, 0, 18), 6, "iron")
    for q in (-70, -24, 24, 70):
        periscope(c + V((sin(s.rad(q)) * 92, -cos(s.rad(q)) * 92, 8)), q, 0.66, False)
    box((-104, 40, 34), (64, 96, 26), "cast", 5, rot(-18, "Y"), 14)


# ------------------------------------------------------------------ arms


def arm_frames(side):
    sx = side > 0
    upper = SHOULDER @ rot(-18, "Y") @ rot(5 if sx else 12, "X")
    fore = upper @ shift(0, 0, -523) @ rot(-4 if sx else 3, "Y") @ rot(-24 if sx else -33, "X")
    claw = fore @ shift(0, 0, -481) @ rot(15 if sx else 24, "X") @ rot(7, "Y") @ rot(-38 if sx else -10, "Z") @ Matrix.Scale(1.16, 4)
    return upper, fore, claw


def mantle(side, tag):
    """The track guard: a wedge of slab over the wheel, hollow, like the cheek
    of a turret that has had more bolted on to it every winter."""
    s.on(side)
    place("Mantle" + tag, SHOULDER, (0, 0, 0), "Thorax")
    middle = inside((110, 0, 20))
    high = 0 if side > 0 else 34
    rings = []
    for z, x0, x1, y0, y1, c in ((-92, -8, 236, -196, 204, 44), (30, -20, 252, -206, 214, 46), (140 + high, -20, 206, -178, 190, 44), (206 + high, 0, 112, -128, 138, 34)):
        rings.append([(x0, y0, z), (x1 - c, y0, z), (x1, y0 + c, z), (x1, y1 - c, z), (x1 - c, y1, z), (x0, y1, z)])
    welded(rings, "cast", 8, (1, 2, 3, 4), 7)
    # The arrowhead: two plates and the air between them and the casting
    for y0, y1, mat in ((0, 34, "olive"),):
        prof = lambda k: [(-206 + k, -112), (-316 + k, -26), (-312 + k, -4), (-196 + k, 158 + high), (-170 + k, 158 + high), (-280 + k, -14), (-184 + k, -92)]
        along_x([(-14, prof(0)), (186, prof(0)), (250, prof(52))], mat, 6)
    for x in (20, 210):
        beam((x, -170, -60), (x, -286 + (30 if x > 100 else 0), -20), 40, 16, "iron", 2, 0, X)
    slope = field(lambda a, b: (a, -(312 - (b + 4) * 116 / (162 + high)) + np.maximum(0, a - 186) * 0.8, b))
    if side > 0:
        for a in (56, 178):
            brick(slope, a, 46, 112, 104, 46, middle, 2)
        brick(slope, 116, 122, 128, 40, 34, middle, 2)
    else:
        for a in (56, 178):
            brick(slope, a, 36, 112, 84, 46, middle, 2)
        smoke(slope, middle)
    # The side it turns to you: spaced plate on posts, and a number
    out = beside(252)
    q = lambda pts: [(a * side, b) for a, b in pts]
    shell(([(-150, -84), (168, -84), (184, -56), (172, 78), (138, 112), (-104, 112), (-156, 56)]), out, 26, "hull", middle, 4, 6, seat=22)
    for a, b in ((-122, -58), (146, -58), (136, 84), (-92, 84)):
        with world(on_plate(out, a, b, 0, middle)):
            cyl((0, 10, 0), (0, -30, 0), 19, "iron", 1, 16)
            nut((0, -48, 0), -Y, 16, 13, "iron", "iron")
    pocked(out, [(-104, 20, 13), (-60, -52, 9, 2.6, 14), (92, -28, 10), (-20, 74, 8)] if side > 0 else [(84, 46, 14), (-96, -40, 10), (30, -58, 9), (-70, 62, 8, 2.8, -20)], middle, 48)
    pocked(field(lambda a, b: (a, -(206 + 110 * (b + 112) / 86) + np.maximum(0, a - 186) * 0.8, b)), [(60, -66, 12), (150, -80, 9), (108, -48, 8, 2.4, 10)], middle, 1)
    # Slope above it, and rubber below
    up = beside(252, -46 / 110, 30, side)
    shell(q([(-150, 118), (158, 118), (142, 138 + high), (-132, 138 + high)]), beside(252 - 30, -0.42, 118, side), 22, "olive", middle, 3, 5, seat=6)
    shell(q([(-150, -76), (166, -76), (160, -148), (60, -160), (-60, -154), (-142, -140)]), beside(244, 0.06, -80, side), 11, "rubber", middle, 5, 2)
    roofing = field(lambda a, b: (a, b, 206 + high + (112 - a) * 0.0))
    lift_eye(roofing, 56, -80, middle, 1.1)
    lift_eye(roofing, 56, 92, middle, 1.1)
    # Stowage on the back of it: a pressed bin with a hasp
    with world(shift(108, 214, 0) @ rot(180, "Z") if f.base == IDENTITY else f.base @ shift(108, 204, 0) @ rot(180, "Z")):
        box((0, -34, 0), (200, 70, 130), "olive", 5, IDENTITY, 8)
        box((0, -34, 62), (208, 78, 22), "cast", 4, IDENTITY, 8)
        if f.hi:
            for x in (-58, 58):
                box((x, -74, 42), (20, 9, 48), "steel", 1.5)


def smoke(front, middle):
    """Six dischargers. Two have been used."""
    with world(on_plate(front, 112, 142, 0, middle)):
        box((0, -14, 0), (226, 34, 78), "iron", 5, IDENTITY, 12)
        for j in range(2):
            for i in range(3):
                x, z = (i - 1) * 72 + j * 14 - 7, j * 44 - 20
                d = V(((i - 1) * 0.20 + 0.10, -1, 0.34 + j * 0.16)).normalized()
                p = V((x, -22, z))
                spent = (i, j) in ((1, 1), (2, 0))
                turned(p, d, [(0, 31), (18, 31), (20, 28), (112, 28), (116, 32), (130, 32), (130, 24), (70 if spent else 122, 23), (70 if spent else 122, 0.5)], "olive", 1.6, 32)
                if not spent:
                    disk(p + d * 121, d, 23.5, 6, "rubber", 1.5, 24)
                elif f.hi:
                    disk(p + d * 72, d, 22, 1, "void", 0, 20)


def biceps(side, tag):
    s.on(side)
    upper, fore, _ = arm_frames(side)
    place("Biceps" + tag, upper, (0, 0, 0), "Thorax")
    cyl((-60, 0, 0), (52, 0, 0), 116, "iron", 4, 40)
    s.wheel((100, 0, 0), X, 172, 100, "rubber", "olive", "iron", 12)
    # Forged beam with a plate each side of it and the rams left bare behind
    octagon([(-512, 0, 0, 118, 128, 30), (-430, 0, 0, 140, 160, 40), (-120, 6, 0, 156, 176, 44), (-50, 6, 0, 130, 140, 40)], "iron", 5, ())
    middle = inside((6, 0, -300))
    q = lambda pts: [(a * side, b) for a, b in pts]
    out = beside(98, 0.02, -300, side)
    shell(q([(-112, -392), (-84, -432), (84, -432), (116, -386), (122, -190), (-122, -190)]), out, 32, "cast", middle, 4, 7)
    inn = beside(-88, -0.02, -300, side)
    shell(q([(-96, -420), (96, -420), (104, -180), (-104, -180)]), inn, 20, "olive", middle, 4, 5)
    front = level(110, 0, 0.0, 0)
    pts = [(-86, -424), (90, -424), (112, -380), (116, -176), (-92, -176), (-96, -380)]
    shell(pts, front, 30, "olive", middle, 4, 7)
    s.rim(pts[:4], front, middle, 7, "olive", 2, 10, False)
    brick(front, 10, -232, 132, 86, 44, middle, 31)
    if side > 0:
        with world(on_plate(front, 10, -350, 30, middle)):
            box((0, -12, 0), (132, 24, 80), "cast", 5, IDENTITY, 14)
    else:
        brick(front, 10, -332, 132, 86, 44, middle, 31, 3)
    if f.hi:
        for a, b in ((-84, -222), (84, -222), (-74, -392), (74, -392)):
            with world(on_plate(out, a * side, b, 32, middle)):
                nut((0, 0, 0), -Y, 14, 12, "iron", "iron")
    ram((50, 118, -100), (34, 112, -480), 32, "iron")
    ram((-40, 118, -100), (-40, 106, -480), 32, "iron")
    hose([(-72, 70, -70), (-124, 84, -200), (-118, 84, -360), (-84, 60, -500)], 15, "rubber", 16)


def forearm(side, tag):
    s.on(side)
    _, fore, _ = arm_frames(side)
    place("Forearm" + tag, fore, (0, 0, 0), "Biceps" + tag)
    cyl((-108, 0, 0), (108, 0, 0), 62, "iron", 3, 36)
    for x in (-1, 1):
        s.wheel((x * 94, 0, 0), X * x, 106, 52, "rubber", "iron", "iron", 8)
    rows = [(-466, 0, 0, 176, 180, 50), (-430, 0, 0, 216, 218, 60), (-330, 0, -4, 268, 266, 72), (-170, 0, -4, 268, 266, 72), (-104, 0, 0, 212, 214, 60), (-64, 0, 0, 170, 180, 50)]
    octagon(rows, "cast", 8, (0, 1, 2, 3))
    middle = inside((0, 0, -260))
    q = lambda pts: [(a * side, b) for a, b in pts]
    # The shield: slab enough to stop what the arm is raised against
    out = beside(138, 0.0, 0, side)
    pts = [(-124, -420), (-92, -470), (92, -470), (124, -420), (128, -70), (92, -20), (-92, -20), (-128, -70)]
    shell(q(pts), out, 34, "olive", middle, 5, 8, seat=10)
    if f.hi:
        for a, b in ((-98, -424), (98, -424), (-100, -64), (100, -64)):
            with world(on_plate(out, a * side, b, 44, middle)):
                nut((0, 0, 0), -Y, 15, 13, "iron", "iron")
    pocked(out, [(-108, -160, 9), (106, -250, 12), (60, -440, 9), (-40, -442, 10, 2.4, 10)], middle, 44)
    if side > 0:
        # Track over the forearm, the way crews have always done it
        for i in range(3):
            link(on_plate(out, 0, -338 + i * 92, 46, middle), 214, 92, 36)
    else:
        for b in (-364, -262, -160):
            brick(out, 0, b, 196, 92, 48, middle, 45, 0 if b != -262 else 2)
    front = level(136, 0, 0.0, 0)
    pts = [(-70, -424), (70, -424), (92, -340), (92, -160), (66, -100), (-66, -100), (-92, -160), (-92, -340)]
    shell(pts, front, 24, "cast", middle, 5, 7)
    s.rim(pts, front, middle, 7, "olive", 2, 10)
    pocked(front, [(-40, -180, 13), (36, -286, 9, 2.8, 30), (-22, -330, 8), (50, -150, 8)], middle, 24)
    lift_eye(front, 0, -370, middle, 1.0, 90)
    ram((0, 146, -110), (0, 118, -470), 38, "iron")
    for x in (-66, 66):
        ram((x, 130, -140), (x * 0.8, 104, -470), 20, "iron")
    hose([(-104, 60, -60), (-162, 62, -190), (-158, 58, -330), (-92, 40, -470)], 16, "rubber", 16)
    s.bellows((0, 0, -456), (0, 0, -506), 78, 3, "rubber")
    ring((0, 0, -476), Z, 98, 66, 26, "iron", 3, 44)


def hand(side, tag):
    """Forged fingers, shut round 66 mm of steel and not meant to open."""
    s.on(side)
    _, _, claw = arm_frames(side)
    place("Claw" + tag, claw, (0, 0, 0), "Forearm" + tag)
    cyl((0, 0, 8), (0, 0, -34), 60, "iron", 4, 36)
    palm = Cast([(-160, 2, 0, 38, 92), (-128, 2, 0, 48, 104), (-70, 0, 0, 54, 104), (-24, 0, 0, 50, 72)], 4)
    palm.make("iron", 48, 12, 6)
    box((-49, 0, -104), (17, 176, 74), "rubber", 4, IDENTITY, 12)
    middle = inside((0, 0, -90))
    out = palm.face("out", side)
    shell([(-88, -140), (88, -140), (92, -92), (62, -38), (-62, -38), (-92, -92)], out, 18, "cast", middle, 6, 5)
    if f.hi:
        s.fasten(out, [(-62, -118), (62, -118), (44, -56), (-44, -56)], 7.5, middle, 18, lambda p, n, r: nut(p, n, r, 6, "iron", "iron"))
    for j in (-1, 0, 1):
        y = 66 * j
        a, b, c, d = V((8, y, -150)), V((-40, y * 1.05, -207)), V((-126, y * 1.07, -199)), V((-150, y * 1.05, -124))
        for p, q, r, k in ((a, b, 30, 54), (b, c, 26, 50), (c, d, 20, 46)):
            u = (q - p).normalized()
            beam(p + u * 6, q - u * 4, k, r * 1.7, "iron", 5, 9, Y)
            # Each bone has a shoe of armour on its back
            o = Y.cross(u) * (1 if (Y.cross(u)).dot((p + q) / 2 - HAFT) > 0 else -1)
            beam(p + u * (r * 0.5) + o * r * 0.86, q - u * (r * 0.35) + o * r * 0.80, k * 0.92, 13, "cast", 3.5, 4, Y)
        for p, r in ((a, 30), (b, 26), (c, 21)):
            cyl(p - Y * 29, p + Y * 29, r, "joint", 3, 28)
            if f.hi:
                for e in (-1, 1):
                    disk(p + Y * 29 * e, Y * e, r * 0.5, 3, "steel", 1, 6)
        u = (d - c).normalized()
        beam(d - u * 10, d + u * 20, 42, 26, "steel", 5, 9, Y, 0.62)
    a, b, c, d = V((-32, -78, -62)), V((-92, -122, -84)), V((-143, -132, -122)), V((-128, -130, -186))
    for p, q, r in ((a, b, 38), (b, c, 31), (c, d, 23)):
        u = (q - p).normalized()
        beam(p + u * 4, q - u * 3, r * 1.55, r * 1.6, "iron", 5, 9, Y)
    for p, r in ((a, 36), (b, 30), (c, 24)):
        w = (c - b).cross(d - c).normalized() if p is not a else (b - a).cross(Z).normalized()
        cyl(p - w * r * 0.95, p + w * r * 0.95, r, "joint", 3, 24)
    u = (d - c).normalized()
    beam(d - u * 8, d + u * 20, 40, 30, "steel", 5, 8, Y, 0.62)


# ------------------------------------------------------------------ legs


def align(p, q):
    """A frame at p, -Z running to q."""
    p, q = V(p), V(q)
    return Matrix.Translation(p) @ Z.rotation_difference(p - q).to_matrix().to_4x4()


def leg_points(side):
    return V((190, 12, 1195)), V((296, -29 if side > 0 else -177, 680)), V((376, 182 if side > 0 else -81, 162))


def thigh(side, tag):
    s.on(side)
    h, k, _ = leg_points(side)
    place("Thigh" + tag, align(h, k), (0, 0, 0), "Pelvis")
    cyl((-20, 0, 0), (96, 0, 0), 118, "iron", 4, 44)
    octagon([(-492, 0, 0, 136, 140, 36), (-420, 0, -2, 180, 190, 50), (-330, 4, -4, 246, 256, 70), (-160, 6, -6, 262, 280, 76), (-80, 6, -2, 220, 240, 66), (-40, 6, 0, 180, 200, 56)], "cast", 8, (0, 1, 2, 3))
    middle = inside((4, 0, -250))
    front = level(146, 0.0, 0.02, -250)
    pts = [(-106, -372), (-70, -430), (78, -430), (114, -372), (122, -150), (88, -90), (-76, -90), (-114, -150)]
    shell(pts, front, 34, "olive", middle, 4, 8)
    s.rim(pts, front, middle, 7.5, "olive", 2, 10)
    for b in (-140, -230, -320):
        for a in (-50, 62):
            if side < 0 and (a, b) == (62, -230):
                studs(front, a, b, 106, 84, middle)
            else:
                brick(front, a, b, 106, 84, 46, middle, 35, 3 if (a, b, side) == (-50, -320, 1) else 0)
    with world(on_plate(front, 4, -396, 34, middle)):
        box((0, -10, 0), (120, 20, 34), "iron", 4, IDENTITY, 10)
    out = beside(136, 0, 0, side)
    q = lambda pts: [(a * side, b) for a, b in pts]
    shell(q([(-80, -430), (72, -430), (108, -350), (112, -110), (-112, -110), (-114, -350)]), out, 22, "olive", middle, 4, 6)
    ram((-48, 158, -80), (-38, 112, -478), 36, "iron")
    ram((52, 158, -80), (42, 112, -478), 36, "iron")
    hose([(-104, 100, -50), (-160, 92, -190), (-146, 84, -340), (-86, 66, -470)], 16, "rubber", 16)


def shin(side, tag):
    s.on(side)
    _, k, a = leg_points(side)
    place("Shin" + tag, align(k, a), (0, 0, 0), "Thigh" + tag)
    cyl((-164, 0, 0), (164, 0, 0), 52, "iron", 3, 32)
    for x in (-1, 1):
        s.wheel((x * 126, 0, 0), X * x, 142, 72, "rubber", "olive", "iron", 10)
    box((0, 30, -50), (166, 140, 150), "iron", 6, IDENTITY, 24)
    middle = inside((0, 0, -300))
    # A small hull stood on end: the ridge in front, open behind for the engine
    ridge = curve([(-546, 176), (-440, 196), (-320, 208), (-200, 206), (-110, 180)])
    rings = []
    for z, w, back in ((-540, 128, 110), (-440, 146, 124), (-320, 154, 132), (-200, 148, 132), (-120, 122, 112)):
        n = float(ridge(z)[0]) - 14
        rings.append([(0, -n, z), (w, -n + 0.40 * w, z), (w + 6, 20, z), (w - 30, back, z), (-w + 30, back, z), (-w - 6, 20, z), (-w, -n + 0.40 * w, z)])
    welded(rings, "cast", 7, (2, 5), 7)
    for sx in (1, -1):
        surf = field(lambda a, b: (a, -(ridge(b)[0] - 0.40 * np.abs(a)), b))
        q = [(3, -122), (98, -122), (142, -200), (148, -320), (138, -450), (118, -548), (3, -548)]
        shell([(x * sx, z) for x, z in q], surf, 34, "olive" if sx * side > 0 else "cast", middle, 3, 8)
        s.rim([(x * sx, z) for x, z in q[1:6]], surf, middle, 7.5, "olive", 1, 10, False)
        if f.hi:
            for a, b in ((88, -160), (118, -300), (104, -490), (30, -490), (30, -160)):
                with world(on_plate(surf, a * sx, b, 34, middle)):
                    nut((0, 0, 0), -Y, 13, 11, "iron", "iron")
    s.bead([(0, -(float(ridge(z)[0]) + 31), z) for z in np.linspace(-540, -130, 16)], 9, "olive", 12)
    surf = field(lambda a, b: (a, -(ridge(b)[0] - 0.40 * np.abs(a)), b))
    if side > 0:
        for z in (-218, -312, -406):
            brick(surf, 78, z, 116, 88, 44, middle, 35, 2 if z == -312 else 0)
    else:
        with world(on_plate(surf, 78, -262, 35, middle)):
            box((0, -12, 0), (118, 24, 190), "cast", 6, IDENTITY, 16)  # A patch over a hole
            s.bead([(-60, -2, -80), (-60, -2, 80)], 6.5, "weld", 10)
            s.bead([(60, -2, -80), (60, -2, 80)], 6.5, "weld", 10)
            s.bead([(-44, -2, 96), (44, -2, 96)], 6.5, "weld", 10)
            s.bead([(-44, -2, -96), (44, -2, -96)], 6.5, "weld", 10)
    pocked(surf, [(-70 * side, -300, 14), (-104 * side, -410, 10), (-46 * side, -460, 9, 2.6, 20), (-90 * side, -204, 9), (40, -520, 10)], middle, 34)
    # Calf: the leg's own engine, breathing out behind
    welded([[(x * w, y, z) for x, y in ((-1, 96), (1, 96), (1, d - 24), (0.8, d), (-0.8, d), (-1, d - 24))] for z, w, d in ((-404, 92, 158), (-376, 108, 186), (-126, 108, 190), (-100, 96, 168))], "olive", 7, (3, 4))
    for x in (-1, 1):
        funnel((x * 50, 196, -243), [(84, 188, 14, 8), (82, 184, -14, 8), (64, 164, -14, 5), (62, 162, 14, 5)], "soot", 2.5)
        s.louvres((x * 50, 190, -243), 62, 162, 6, "soot", "void", rot(180, "Z"), 38, 18, 7)
        ram((x * 62, 118, -390), (x * 62, 84, -556), 22, "iron")
    if side < 0:
        cable([(-70, -60, -96), (-160, -50, -128), (-180, 40, -160), (-150, 130, -140), (-70, 204, -104), (70, 204, -100), (150, 130, -118), (178, 30, -150), (164, -60, -124), (80, -70, -96)], 10)


def patella(side, tag):
    """Five shoes of track, still pinned together, bent round the wheels."""
    s.on(side)
    _, k, _ = leg_points(side)
    place("Patella" + tag, Matrix.Translation(k) @ rot(-6, "X"), (0, 0, 0), "Shin" + tag)
    R = 158
    pts = [(0, -R * cos(q), R * sin(q)) for q in (s.rad(d) for d in (-58, -28, 2, 32, 62))]
    track(pts, lambda i: V(pts[i]) + V(pts[i + 1]), 232, 42)
    for x in (-1, 1):
        beam((x * 60, -20, 0), (x * 60, -R + 8, 6), 24, 56, "iron", 3, 8)


def foot(side, tag):
    s.on(side)
    _, _, a = leg_points(side)
    frame = shift(a.x, a.y, 0) @ rot(23 if side > 0 else 14, "Z") @ Matrix.Diagonal((1.09, 1.08, 1, 1))
    place("Spring" + tag, frame, (0, 0, 162), "Shin" + tag)
    W, P = 288, 74
    cyl((-124, 0, 162), (124, 0, 162), 74, "iron", 4, 40)
    for x in (-1, 1):
        s.wheel((x * 122, 0, 162), X * x, 78, 34, "iron", "iron", "iron", 8)
    welded([[(x, y, z) for x, y in ((-w, -138), (w, -138), (w, d - 40), (w - 40, d), (40 - w, d), (-w, d - 40))] for z, w, d in ((44, 136, 160), (92, 136, 156), (142, 106, 126), (186, 84, 100))], "cast", 7, (3, 4), 7)
    # Sole: four shoes here, three on the toe
    ys = [152 - P * i for i in range(5)]
    down = lambda y: (0, y, 48)
    track([down(y) for y in ys], (0, 0, -1), W, 48)
    middle = inside((0, 0, 100))
    for flip in (1, -1):
        surf = field(lambda a, b: (flip * (136 - np.maximum(0, b - 92) * 0.6), a * flip * side, b))
        shell([(a * flip * side, b) for a, b in [(-124, 58), (112, 58), (104, 100), (72, 138), (-96, 138), (-124, 100)]], surf, 20, "olive", middle, 4, 6)
    with world(f.base @ shift(0, 158, 100) @ rot(180, "Z")):
        box((0, -8, 0), (170, 34, 84), "iron", 6, IDENTITY, 14)
        s.grab((-44, -22, 0), (44, -22, 0), (0, -30, 0), 10, "track")
    s.bellows((0, 6, 186), (0, 18, 268), 88, 3, "rubber")
    place("Toe" + tag, frame, (0, -130, 85), "Spring" + tag)
    y = ys[-1]
    track([down(y), down(y - P), down(y - 2 * P), (0, y - 2 * P - 60, 88)], (0, 0, -1), W, 48)
    rings = []
    for yy, w, top, base, cut in [(-132, 134, 166, 46, 24), (-200, 138, 154, 46, 24), (-280, 134, 122, 48, 22), (-338, 126, 98, 66, 12)]:
        rings.append([(x, yy, z + (top + base) / 2) for x, z in s.outline(w * 2, top - base, cut)])
    skin(rings, "cast", 7)
    # Toe plate, bolted down over the casting: the part that arrives first
    cap = field(lambda a, b: (a, b, np.interp(b, [-350, -338, -280, -200, -132], [90, 98, 122, 154, 166])))
    mid = inside((0, -230, 40))
    shell([(-108, -146), (108, -146), (124, -260), (106, -346), (-106, -346), (-124, -260)], cap, 32, "olive", mid, 6, 9)
    if f.hi:
        for a, b in ((-86, -172), (86, -172), (-98, -258), (98, -258), (-78, -322), (78, -322)):
            with world(on_plate(cap, a, b, 32, mid)):
                nut((0, 0, 0), -Y, 14, 12, "iron", "iron")
    lift_eye(cap, 0, -216, mid, 1.0, 0)
    cyl((-132, -136, 100), (132, -136, 100), 26, "iron", 3, 24)


# ------------------------------------------------------------------ all of it


def leg(side, tag):
    thigh(side, tag)
    shin(side, tag)
    patella(side, tag)
    foot(side, tag)


def arm(side, tag):
    biceps(side, tag)
    mantle(side, tag)
    forearm(side, tag)
    hand(side, tag)


def body():
    pelvis()
    waist()
    thorax()
    head()
    for side, tag in SIDES:
        arm(side, tag)
        leg(side, tag)
    s.on(1)


def rest():
    """Only the frames, for an export from a kept bake."""
    s.start(False)
    body()
    return frames
