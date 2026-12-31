"""HK-09: the headsman.

It isn't fast and it doesn't need to be. Every part says it's coming and that
it will arrive: a head sunk between two slabs of shoulder, a cage of blades
where a man has ribs, limbs of forged rod with the rams bare behind the plate,
knives for fingers, and one eye in a slit cut to scowl. The plates are oxide
black, beaten and shot at; only the edges are bright, because somebody dresses
them. Over it hangs a torn thermal shroud (shroud.py).

Joints, lengths and stance are the old HK-09's to the millimetre: the clips,
the arm IK and the hit zones are fitted to them.
"""

from math import cos, pi, sin

import numpy as np
from mathutils import Matrix
from scipy.interpolate import PchipInterpolator

import shop as s
import shroud
from shop import (
    IDENTITY, V, X, Y, Z, basis, beam, bolt, box, chain, clamp, coil, cover, cyl, disk, f, fasten, field, hinge, hold,
    honed, hose, inside, joint, loft, nut, oval, plate, ram, ring, rod, rot, scythe, seam, shell, shift, skin, spar, tube, turned,
)

SHOULDER = V((356, -5, 2254))
SKULL = shift(0, -141, 2571) @ rot(16, "Z") @ rot(15, "X")


def align(p, q):
    """A frame at p, -Z running to q."""
    p, q = V(p), V(q)
    return Matrix.Translation(p) @ Z.rotation_difference(p - q).to_matrix().to_4x4()


def curve(*knots):
    k = np.array(knots, float)
    fn = PchipInterpolator(k[:, 0], k[:, 1:], extrapolate=True)
    return lambda x: np.moveaxis(fn(np.asarray(x, float)), -1, 0)


# ------------------------------------------------------------------ trunk

DEPTH = curve((1700, 84), (1760, 112), (1840, 150), (1930, 186), (2020, 210), (2090, 219), (2170, 216), (2250, 194), (2330, 150))


def front(a, b):
    """The cuirass: two flats off a keel, deepest at the cells."""
    return a, -(DEPTH(b)[0] - 0.34 * np.abs(a) - 0.0010 * a * a), b


def bladeface(a, b):
    return a, -(DEPTH(b)[0] + 8 - 0.10 * np.abs(a)), b


def trunk():
    joint("Thorax", (0, 0, 1855.5), "Lumbar")
    hold("Thorax")
    middle = (0, 0, 2060)
    # What the blades close over: machinery, black, never quite seen
    oval([(1836, 0, 6, 58, 58), (1900, 0, 4, 82, 80), (1990, 0, 2, 122, 100), (2100, 0, 2, 164, 116), (2200, 0, 6, 188, 118), (2268, 0, 12, 160, 100), (2304, 0, 14, 98, 76)], "void", 40)
    for sx in (1, -1):
        s.on(sx)
        # Yoke: one forging from socket to socket
        rows = [(120, 150, 140), (205, 140, 128), (262, 112, 104), (300, 100, 96)]
        skin([[(x, y * d / 2, 2254 + z * h / 2) for y, z in [(-1, -0.5), (-0.55, -1), (0.55, -1), (1, -0.5), (1, 0.5), (0.55, 1), (-0.55, 1), (-1, 0.5)]] for x, h, d in rows], "black", 3)
        ribs()
        breast(middle)
        # Under the arm: the shoulder's own rams, anchored low on the cage
        ram((168, 66, 1986), (286, 44, 2196), 19, "black")
        ram((158, -44, 1972), (282, -44, 2188), 16, "black")
        hose([(120, -70, 1930), (196, -86, 2010), (238, -70, 2110), (262, -52, 2210)], 11, "cable", 24)
        hose([(110, 96, 1920), (190, 104, 2030), (226, 92, 2150), (250, 60, 2240)], 13, "rubber", 28)
        collar()
    s.on(1)
    sword(middle)
    backbone()


def ribs():
    """Five scythes a side, hung on the spine, edges down, closing on the point."""
    for i, (z, w) in enumerate(((2112, 224), (2052, 214), (1992, 196), (1934, 170), (1878, 138))):
        d = DEPTH(z - 96)[0]
        path = [(40, 150 - i * 12, z + 52), (w * 0.72, 112 - i * 9, z + 34), (w, 14, z), (w * 0.80, -d * 0.52, z - 46), (40 - i * 3, -(d - 6), z - 112)]
        scythe(path, (0.25, 0, 1), 50 - i * 2, 15, taper=(0.75, 0.40), hone=0.36)
        if f.hi:
            for t in (0.30, 0.44):
                p = s.spline(path, 100)[int(t * 100)]
                n = V((p[0], p[1] * 0.8, 0)).normalized()
                bolt(V(p) + n * 7 + Z * 8, n, 5)


def breast(away):
    """Two slabs a side, an inch thick, the upper one over the lower."""
    surf = field(front)
    low = [(52, 1966), (112, 2016), (176, 2066), (232, 2132), (238, 2182), (150, 2160), (52, 2110)]
    top = [(56, 2058), (128, 2084), (204, 2128), (262, 2190), (268, 2252), (232, 2306), (150, 2330), (86, 2312), (62, 2262)]
    honed(low, surf, 17, 11, "black", away, seat=2, lip=5, keen=lambda a, b: b < 2010 + (a - 52) * 0.80)
    honed(top, surf, 20, 14, "unit" if f.side > 0 else "tally", away, seat=20, lip=6, keen=lambda a, b: b < 2084 + (a - 56) * 0.62)
    fasten(surf, [(92, 2278), (222, 2262), (232, 2206)], 8, away, 41)
    fasten(surf, [(206, 2136), (74, 2016)], 7, away, 20)
    # A lifting eye by the collar bone, and the weld where one was cut off
    p, n = s.at(surf, 160, 2300, 38, away)
    if f.hi:
        s.grab(p - X * 26, p + X * 26, n * 20, 5.5, "joint")


def collar():
    """The gorget: lames round the root of the neck. The cowl lies on it."""
    tall = 0.42
    R = 168.0

    def g(a, b):
        r = R + (b - 2290) * 0.16
        q = a / R
        return r * np.sin(q), -34 - r * np.cos(q) * np.where(np.cos(q) > 0, 1.12, 0.92), b

    surf = field(g)
    away = (0, -30, 2400)
    up = lambda pts: [(a, 2286 + (b - 2286) * tall) for a, b in pts]
    honed(up([(378, 2286), (527, 2286), (527, 2496), (470, 2520), (400, 2440)]), surf, 10, 9, "black", away, seat=0, keen=lambda a, b: b > 2380 and a < 516)
    honed(up([(248, 2286), (420, 2286), (424, 2410), (372, 2548), (300, 2468), (256, 2380)]), surf, 11, 10, "black", away, seat=10, keen=lambda a, b: b > 2360)
    honed(up([(112, 2286), (300, 2286), (306, 2430), (254, 2586), (196, 2472), (128, 2362)]), surf, 12, 11, "black", away, seat=21, keen=lambda a, b: b > 2340)
    fasten(surf, up([(150, 2320), (276, 2322)]), 7, away, 34)


def sword(away):
    """The fuller down its chest. The three reserve cells sit in it."""
    surf = field(bladeface)
    pts = [(-44, 2300), (44, 2300), (57, 2254), (54, 2090), (47, 1960), (34, 1850), (0, 1704), (-34, 1850), (-47, 1960), (-54, 2090), (-57, 2254)]
    honed(pts, surf, 34, 15, "black", away, seat=0, lip=12, keen=lambda a, b: b < 2070)
    beam((0, -(DEPTH(2052)[0] + 42.5), 2052), (0, -(DEPTH(1824)[0] + 42.5), 1824), 15, 3, "void", 0, 0, X, 0.5)
    y = -258.0
    box((0, y - 1, 2135), (98, 9, 78), "joint", 2.4, IDENTITY, 10)
    for i in (-1, 0, 1):
        x = i * 32.1
        box((x, y - 5.6, 2135), (18, 3, 58), "void", 0.8, IDENTITY, 3)
        box((x, y - 7.2, 2135), (9.5, 4, 45), "amber", 1.0, IDENTITY, 2.5)
        if f.hi:
            for z in (-1, 1):
                box((x, y - 7.8, 2135 + z * 25), (16, 5, 5), "steel", 0.8)
    if f.hi:
        for x in (-42, 42):
            for z in (-32, 32):
                bolt((x, y - 5, 2135 + z), -Y, 3.8)


def backbone():
    """Shut behind: a rail of blocks, each with its own spur, and the hoses
    that feed the arms."""
    surf = field(lambda a, b: (a, 152 - 0.0016 * a * a - 0.26 * np.maximum(0, 1980 - b) - 0.10 * np.maximum(0, b - 2200), b))
    honed([(-52, 2300), (52, 2300), (66, 2200), (46, 2010), (20, 1866), (-20, 1866), (-46, 2010), (-66, 2200)], surf, 16, 9, "black", (0, 0, 2050), keen=lambda a, b: False)
    for i in range(7):
        z = 1900 + i * 58
        y = 166 - 0.26 * max(0, 1980 - z)
        spar([(z + 26, 0, y + 2, 20, 16, 0.4), (z, 0, y + 4, 19, 26, 0.5), (z - 30, 0, y + 6, 9, 40, 0.7), (z - 44, 0, y + 30, 1.5, 14, 0.7)], "black", 1.2)
    for sx in (1, -1):
        s.on(sx)
        hose([(44, 160, 2290), (84, 168, 2150), (66, 150, 1990), (38, 112, 1850), (34, 74, 1750)], 13, "rubber", 26)
        surf2 = field(lambda a, b: (a, 146 - 0.0024 * (a - 60) ** 2 - 0.30 * np.maximum(0, 2010 - b), b))
        honed([(80, 2286), (176, 2280), (222, 2196), (190, 2110), (118, 2040), (70, 2060)], surf2, 12, 9, "black", (0, 0, 2050), seat=0, keen=lambda a, b: b < 2100)
    s.on(1)


# ------------------------------------------------------------------ waist, hips


def waist():
    """Spine and rams, and daylight between them."""
    joint("Lumbar", (0, 0, 1580), "Pelvis")
    hold("Lumbar")
    for i in range(6):
        z = 1552 + i * 48
        r = [70, 64, 58, 57, 60, 66][i]
        turned((0, 8, z), Z, [(0, r * 0.72), (6, r), (26, r), (32, r * 0.72)], "black", 1.8, 40)
        turned((0, 8, z + 30), Z, [(0, r * 0.62), (20, r * 0.62)], "rubber", 0, 32)
        # Each block has a blade in front and a spur behind, and they lap
        surf = field(lambda a, b, r=r: (a, 8 - np.sqrt(np.maximum(1, (r + 12) ** 2 - a * a)) + 0.10 * (b - 1500) * 0, b))
        honed([(-r * 0.74, z + 36), (r * 0.74, z + 36), (r * 0.80, z + 14), (r * 0.30, z - 16), (0, z - 40), (-r * 0.30, z - 16), (-r * 0.80, z + 14)], surf, 9, 7, "black", (0, 8, z), seat=(5 - i) * 0.5, keen=lambda a, b, z=z: b < z + 12)
        spar([(z + 28, 0, 8 + r - 4, 13, 14, 0.4), (z + 6, 0, 8 + r, 12, 22, 0.5), (z - 22, 0, 8 + r + 14, 2, 20, 0.7)], "black", 1)
    for sx in (1, -1):
        s.on(sx)
        ram((104, -8, 1536), (112, -18, 1872), 21, "black")
        ram((72, 74, 1540), (92, 78, 1868), 16, "black")
        hose([(56, 70, 1540), (76, 104, 1650), (62, 112, 1760), (58, 88, 1862)], 11, "rubber", 22)
        hose([(66, -58, 1548), (92, -70, 1640), (84, -84, 1750), (78, -96, 1862)], 9, "cable", 30)
        hose([(84, -34, 1548), (118, -44, 1660), (112, -52, 1780), (96, -70, 1880)], 7, "cable")
    s.on(1)


def hips():
    joint("Pelvis", (0, 0, 1430))
    hold("Pelvis")
    oval([(1340, 0, 6, 50, 60), (1384, 0, 6, 82, 82), (1440, 0, 6, 92, 88), (1494, 0, 6, 96, 86), (1532, 0, 6, 84, 74), (1552, 0, 6, 70, 66)], "joint", 36)
    away = (0, 0, 1450)
    turned((0, 4, 1500), Z, [(0, 122), (5, 132), (31, 132), (36, 122)], "black", 1.8, 56)
    for sx in (1, -1):
        s.on(sx)
        tag = ".L" if sx > 0 else ".R"
        hold("Pelvis")
        cyl((60, 3, 1421), (106, 3, 1421), 78, "joint", 3, 40)
        surf = field(lambda a, b: (a, -(114 - 0.30 * np.abs(a) - 0.0014 * a * a - 0.0010 * (b - 1470) ** 2), b))
        honed([(8, 1548), (104, 1542), (142, 1496), (124, 1430), (66, 1366), (8, 1300)], surf, 13, 11, "black", away, seat=2, keen=lambda a, b: b < 1500 and a > 10)
        beam((40, 74, 1524), (100, 40, 1416), 40, 34, "black", 2, 6)
        ram((28, 88, 1400), (112, 78, 1330), 12, "black")
        fasten(surf, [(104, 1510), (52, 1520)], 7, away, 15)
        # Tassets: three lames off the belt, hinged to the thigh
        side = field(lambda a, b: (172 - 0.0040 * (a + 34) ** 2 - 0.02 * np.maximum(0, 1500 - b), a, b))
        for (lo, up), share, lift in (((1130, 1330), 0.92, 0), ((1246, 1430), 0.60, 13), ((1356, 1522), 0.25, 26)):
            hold({"Thigh" + tag: share, "Pelvis": 1 - share})
            m = lo + 70
            honed([(-126, up), (14, up), (26, m + 6), (-48, lo), (-130, m)], side, 12, 11, "black", away, seat=lift, keen=lambda a, b, m=m: b < m - 6)
    s.on(1)
    hold("Pelvis")
    surf = field(lambda a, b: (a, -(128 - 0.26 * np.abs(a) - 0.0010 * (b - 1470) ** 2), b))
    honed([(-26, 1556), (26, 1556), (36, 1500), (24, 1390), (0, 1250), (-24, 1390), (-36, 1500)], surf, 18, 11, "black", away, seat=6, keen=lambda a, b: b < 1520)
    box((0, -152, 1522), (72, 12, 46), "steel", 2.4, IDENTITY, 8)
    box((0, -159, 1522), (36, 6, 16), "void", 1)
    # Two turns of chain off the belt, and the hook they're for
    s.on(-1)
    chain([(60, -132, 1500), (96, -150, 1420), (128, -128, 1392), (152, -84, 1430), (150, -40, 1496)], 13, 3.6)
    s.on(1)


# ------------------------------------------------------------------ head


def visor(a, b):
    """Two plane facets meeting at a prow, drawn in to the chin."""
    k = np.interp(b, [-215, -170, -90, 0, 70, 120], [1.05, 0.86, 0.64, 0.58, 0.66, 0.86])
    y = np.interp(b, [-215, -170, -90, 0, 70, 120, 150], [-112, -134, -152, -148, -136, -108, -74])
    return a, y + k * np.abs(a) + 0.0009 * a * a, b


EYE = (40, 5)


def scowl(a):
    """The line of the slit: low at the prow, rising to the temples."""
    return -14 + 0.36 * np.abs(a)


def head():
    s.on(1)
    f.joints["Scanner"] = (SKULL @ V((0, 40, -111)) * 0.001 * f.SCALE, "Cervical")
    hold("Scanner", SKULL)
    away = inside((0, 30, -40))
    surf = field(visor)
    oval([(-172, 0, -34, 26, 44), (-120, 0, -8, 50, 78), (-50, 0, 6, 74, 98), (20, 0, 10, 84, 108), (80, 0, 12, 78, 100), (118, 0, 14, 54, 74), (138, 0, 14, 26, 40)], "void", 40)
    a, b = EYE
    socket = [(a + 24 * cos(q * pi / 12), b + 24 * sin(q * pi / 12)) for q in range(24)]
    for sx in (1, -1):
        s.on(sx)
        hold("Scanner", s.twin(SKULL))
        away, surf = inside((0, 30, -40)), field(visor)
        # The mask below the slit: cut away at the cheek, drawn to a point
        cut = [(0, scowl(0) - 9), (30, scowl(30) - 9), (62, scowl(62) - 9), (88, scowl(88) - 9), (84, -40), (56, -74), (50, -118), (30, -168), (0, -222)]
        if sx > 0:
            cut = carve(cut, socket)
        shell(cut, surf, 11, "mask", away, 0, 2.6, grid=9, step=5)
        # Three raked gills by the prow
        if f.hi:
            for i in range(3):
                z = -66 - i * 26
                p0, n0 = s.at(surf, 13, z - 9, 10.4, away)
                p1, _ = s.at(surf, 36 - i * 4, z + 5, 10.4, away)
                keep, f.base = f.base, IDENTITY
                beam(p0, p1, 6.5, 5, "void", 0, 0, n0)
                f.base = keep
        # The face above it
        top = [(0, scowl(0) + 9), (62, scowl(62) + 9), (90, scowl(90) + 9), (90, 70), (58, 108), (0, 124)]
        if sx > 0:
            top = carve(top, socket)
        shell(top, surf, 9, "mask", away, 0, 2.2, grid=9, step=5)
        # Brow: a peak of plate, thrown forward so the slit is always in shade
        brow = field(lambda a_, b_: (a_, visor(a_, scowl(a_) + 14)[1] - 8 - 30 * np.clip(1 - b_ / 58.0, 0, 1) ** 1.2 + 0.05 * a_, scowl(a_) + 12 + b_ * 0.86 + 0.0006 * a_ * a_))
        peak = [(-1, -4), (60, -2), (104, 10), (112, 40), (78, 76), (-1, 84)]
        if sx > 0:
            # Bitten out round the eye: nothing comes between it and you
            peak = carve(peak, [(a + 28 * cos(q * pi / 9), -4 + 31 * sin(q * pi / 9)) for q in range(18)])
        honed(peak, brow, 13, 9, "mask", away, seat=0, lip=3, keen=lambda x, y: y < 14, grid=9, step=5)
        # Cheek blade: hangs past the jaw and leaves a hollow behind the mask
        cheek = field(lambda a_, b_: (101 - 0.0016 * (a_ - 20) ** 2 - 0.0010 * (b_ + 10) ** 2 + 0.05 * np.minimum(0, b_ + 60), a_, b_))
        honed([(-78, 34), (-20, 74), (72, 82), (112, 30), (104, -66), (58, -116), (-8, -150), (-66, -214), (-84, -120), (-74, -30)], cheek, 11, 9, "black", away, seat=0, keen=lambda x, y: x < -40 or y < -80)
        fasten(cheek, [(66, 40), (76, -50)], 6, away, 11)
        # Jaw rams in the hollow
        ram((66, -26, -44), (36, -82, -150), 9, "black")
        hose([(74, 10, -60), (66, -20, -120), (40, -50, -168)], 6, "cable")
    s.on(1)
    hold("Scanner", SKULL)
    away, surf = inside((0, 30, -40)), field(visor)
    # The edge let into the prow, brow to chin
    for lo, hi_ in ((-232, -26), (0, 128)):
        rows = []
        for z in np.linspace(hi_, lo, 20 if f.hi else 5):
            _, y, _ = visor(0.0, z)
            fall = np.interp(z, [-232, -205], [0.25, 1.0])
            rows.append([(-10 * fall, y - 8, z), (-3.4, y - 15 * fall - 2, z), (0, y - 26 * fall - 2, z), (3.4, y - 15 * fall - 2, z), (10 * fall, y - 8, z), (0, y + 8, z)])
        skin(rows, "ground", 0.4)
    # Comb and crown, lapped back like a lobster tail
    for i, (y0, z0, w) in enumerate(((66, 0, 58), (6, 0, 70), (-58, 0, 64))):
        crown = field(lambda a_, b_: (a_, b_, 136 - 0.0040 * a_ * a_ - 0.0026 * (b_ - 0) ** 2 - 0.20 * np.abs(a_)))
        honed([(-w * 0.7, y0 - 52), (w * 0.7, y0 - 52), (w, y0 + 6), (w * 0.5, y0 + 50), (0, y0 + 74), (-w * 0.5, y0 + 50), (-w, y0 + 6)], crown, 9, 8, "black", away, seat=i * 9, keen=lambda x, y, y0=y0: y > y0 + 12)
    # Light in the slit
    for sx in (1, -1):
        s.on(sx)
        hold("Scanner", s.twin(SKULL))
        beam((2, -124, scowl(2)), (84, -82, scowl(84)), 22, 18, "void", 0, 0, Y)
        for x0, x1 in (((66, 86),) if sx > 0 else ((10, 34), (38, 58), (62, 82))):
            y0, y1 = visor(x0, scowl(x0))[1] + 12, visor(x1, scowl(x1))[1] + 12
            beam((x0, y0, scowl(x0)), (x1, y1, scowl(x1)), 3, 5, "slit", 0, 0, Y)
    s.on(1)
    hold("Scanner", SKULL)
    away, surf = inside((0, 30, -40)), field(visor)
    q, n = s.at(surf, a, b, 0, away)
    keep, f.base = f.base, IDENTITY
    n = (n * 0.5 + (SKULL.to_3x3() @ V((0.02, -1, 0)))).normalized()
    s.lens(q + n * 9, n, 18.5, depth=33)
    f.base = keep


def carve(points, hole):
    p = s.Polygon(points).difference(s.Polygon(hole))
    if p.geom_type != "Polygon":
        p = max(p.geoms, key=lambda g: g.area)
    return list(p.exterior.coords)[:-1]


def neck():
    joint("Cervical", (0, -48, 2334), "Thorax")
    hold("Cervical")
    path = [(0, 6, 2276), (0, -26, 2340), (0, -74, 2420), (0, -98, 2470)]
    tube(s.spline(path, 12 if f.hi else 3), 54, "rubber", 28)
    if f.hi:
        for p in s.spline(path, 7)[1:-1]:
            turned(V(p) - Z * 6, V((0, -0.42, 1)), [(0, 61), (11, 61)], "joint", 1.5, 36)
    for sx in (1, -1):
        s.on(sx)
        ram((80, -30, 2286), (52, -104, 2462), 13, "black")
        hose([(60, 40, 2290), (76, 10, 2370), (54, -40, 2450)], 10, "cable", 24)
    s.on(1)


# ------------------------------------------------------------------ arms


def arm(side):
    s.on(side)
    top = Matrix.Translation(SHOULDER)
    upper = top @ rot(-9 if side > 0 else -15, "Y") @ rot(6 if side > 0 else 13, "X")
    tag = ".L" if side > 0 else ".R"
    joint("Biceps" + tag, SHOULDER, "Thorax")
    joint("Mantle" + tag, SHOULDER, "Thorax")
    elbow = upper @ V((0, 0, -548))
    hold("Biceps" + tag, top)
    cyl((0, -86, 0), (0, 86, 0), 74, "joint", 3, 40)
    for j in (-1, 1):
        disk((0, j * 86, 0), j * Y, 64, 11, "black", 2, 36)
        disk((0, j * 97, 0), j * Y, 40, 8, "joint", 1.6, 28)
        disk((0, j * 105, 0), j * Y, 23, 3, "void", 0.6, 6)
        if f.hi:
            for i in range(8):
                q = i * pi / 4
                bolt((cos(q) * 52, j * 97, sin(q) * 52), j * Y, 5)
    hold("Biceps" + tag, upper)
    rod([(-28, 0, 0, 96, 124, 44, 24), (-70, 0, 0, 90, 120, 26, 21), (-260, 0, 0, 78, 104, 20, 19), (-430, 0, 0, 72, 94, 22, 19), (-486, 0, 0, 88, 102, 44, 24)], "black", 2.4)
    away = tuple(upper @ V((0, 0, -260)))
    outer = field(lambda a, b: (48 - 0.0030 * a * a, a, b))
    honed([(-58, -118), (58, -118), (64, -190), (50, -350), (18, -452), (0, -486), (-18, -452), (-50, -350), (-64, -190)], outer, 14, 12, "black", away, seat=2, lip=4, keen=lambda a, b: b < -160)
    fasten(outer, [(-40, -210), (40, -210), (0, -420)], 7, away, 16)
    face = field(lambda a, b: (a, -(62 - 0.0030 * a * a), b))
    honed([(-40, -140), (40, -140), (44, -210), (28, -330), (0, -400), (-28, -330), (-44, -210)], face, 11, 10, "black", away, seat=2, keen=lambda a, b: b < -180)
    ram((0, 78, -96), (0, 72, -470), 21, "black")
    ram((-46, 22, -90), (-40, 18, -470), 13, "black")
    hose([(-40, -46, -60), (-56, -60, -190), (-50, -56, -340), (-34, -48, -490)], 10, "cable", 28)
    hose([(26, 66, -70), (44, 92, -200), (38, 88, -350), (22, 62, -490)], 9, "rubber", 24)
    cyl((-54, 0, -548), (54, 0, -548), 58, "joint", 2.5, 36)
    for j in (-1, 1):
        disk((j * 54, 0, -548), j * X, 48, 11, "black", 2, 32)
        disk((j * 65, 0, -548), j * X, 27, 6, "steel", 1.4, 24)
        if f.hi:
            for i in range(6):
                q = i * pi / 3
                bolt((j * 65, cos(q) * 38, -548 + sin(q) * 38), j * X, 4.4)
        beam((0, j * 68, -494), (0, j * 68, -588), 30, 26, "black", 2, 5)
        nut((0, j * 68, -590), -Z, 11)
    pauldron(side, tag, top)
    forearm(side, tag, elbow)


SLAB = curve((-40, -128, 156), (0, -92, 158), (60, -32, 152), (130, 36, 126), (200, 94, 80), (260, 124, 26), (330, 138, -42), (420, 142, -132), (500, 140, -212))


def pauldron(side, tag, top):
    """A slab over the socket and two lames under it. Nothing gets in here."""
    away = tuple(top @ V((-90, 0, -60)))

    def slab(lift):
        def g(a, b):
            x, z = SLAB(b)
            k = lift / 150.0
            return x * (1 + k) - 0.0008 * a * a, a, z * (1 + k * 0.8) - 0.0052 * a * a

        return field(g)

    hold({"Mantle" + tag: 0.25, "Biceps" + tag: 0.75}, top)
    honed([(-104, 300), (104, 300), (116, 372), (54, 430), (0, 468), (-54, 430), (-116, 372)], slab(-22), 12, 12, "black", away, keen=lambda a, b: b > 352)
    hold({"Mantle" + tag: 0.6, "Biceps" + tag: 0.4}, top)
    honed([(-130, 196), (130, 196), (142, 276), (72, 338), (0, 376), (-72, 338), (-142, 276)], slab(-8), 13, 13, "black", away, keen=lambda a, b: b > 258)
    hold("Mantle" + tag, top)
    cap = slab(8)
    honed([(-112, -30), (112, -30), (152, 24), (160, 150), (112, 224), (0, 278), (-112, 224), (-160, 150), (-152, 24)], cap, 19, 15, "shoulder" if side > 0 else "black", away, lip=5, keen=lambda a, b: b > 130 or abs(a) > 140)
    # Its reinforcing ridge, and the four bolts that hold it to the yoke
    honed([(-20, -10), (20, -10), (24, 120), (0, 236), (-24, 120)], slab(27), 10, 8, "black", away, keen=lambda a, b: False)
    fasten(cap, [(-96, 14), (96, 14), (-112, 132), (112, 132)], 10, away, 20)
    if f.hi:
        # Weld, where the slab was split once and closed again
        if side > 0:
            pts = [s.at(cap, a, b, 19, away)[0] for a, b in ((60, 196), (74, 150), (66, 108), (84, 66))]
            keep, f.base = f.base, IDENTITY
            s.bead(pts, 4.2)
            f.base = keep


def forearm(side, tag, elbow):
    s.on(side)
    fore = Matrix.Translation(elbow) @ rot(0 if side > 0 else 5, "Y") @ rot(-19 if side > 0 else -25, "X")
    joint("Forearm" + tag, elbow, "Biceps" + tag)
    wrist = fore @ V((0, 0, -507))
    hold("Forearm" + tag, fore)
    rod([(-34, 0, 4, 80, 104, 44, 22), (-84, 0, 6, 82, 124, 30, 22), (-250, 0, 2, 72, 104, 24, 18), (-420, 0, 0, 58, 76, 20, 15), (-474, 0, 0, 62, 70, 36, 18)], "black", 2.2)
    away = tuple(fore @ V((0, 0, -250)))
    # The elbow blade: one long knife along the ulna, past the joint
    scythe([(0, 88, 190), (0, 112, 90), (0, 112, -40), (0, 92, -200), (0, 68, -350), (0, 48, -462)], (0, -1, 0.1), 84, 20, hone=0.40, taper=(0.10, 0.35), low=7)
    # Gauntlet: three lames down the outside, two down the front
    outer = field(lambda a, b: (np.interp(b, [-480, -60], [36, 50]) - 0.0034 * a * a, a, b))
    for i, (z, w, n) in enumerate(((-318, 48, 134), (-186, 58, 150), (-42, 66, 160))):
        honed([(-w, z), (w, z), (w * 1.04, z - n * 0.55), (w * 0.42, z - n * 0.86), (0, z - n), (-w * 0.42, z - n * 0.86), (-w * 1.04, z - n * 0.55)], outer, 11, 10, "black", away, seat=i * 8, keen=lambda a, b, z=z, n=n: b < z - n * 0.42)
    face = field(lambda a, b: (a, -(np.interp(b, [-480, -60], [34, 56]) - 0.0040 * a * a), b))
    for i, (z, w, n) in enumerate(((-230, 34, 190), (-46, 42, 230))):
        honed([(-w, z), (w, z), (w, z - n * 0.6), (0, z - n), (-w, z - n * 0.6)], face, 10, 9, "black", away, seat=i * 8, keen=lambda a, b, z=z, n=n: b < z - n * 0.5)
    for z in (-94, -345):
        box((62, 0, z), (30, 92, 64), "joint", 2.4, IDENTITY, 9)
        if f.hi:
            for j in (-1, 1):
                bolt((77, j * 32, z), X, 8)
    ram((-44, -20, -66), (-34, -16, -450), 14, "black")
    ram((-40, 30, -70), (-30, 22, -440), 11, "black")
    hose([(-20, -52, -60), (-34, -70, -200), (-26, -56, -360), (-14, -36, -480)], 8, "cable", 26)
    joint("Claw" + tag, wrist, "Forearm" + tag)
    hold("Claw" + tag, Matrix.Translation(wrist) @ fore.to_3x3().to_4x4())
    hand(side)


def hand(side):
    """Knives, with enough of a hand behind them to hold you still."""
    cyl((0, 0, 24), (0, 0, -30), 36, "joint", 2, 30)
    turned((0, 0, -28), -Z, [(0, 42), (14, 42)], "steel", 1.6, 30)
    loft([(-148, 2, 0, 34, 138, 10), (-92, 0, 0, 46, 140, 12), (-38, 0, 0, 46, 90, 12)], "joint", 3)
    back = field(lambda a, b: (26 - 0.0011 * a * a, a, b))
    honed([(-42, -40), (42, -40), (70, -96), (62, -138), (24, -152), (-24, -152), (-62, -138), (-70, -96)], back, 11, 8, "black", inside((-30, 0, -80)), keen=lambda a, b: b < -118)
    if f.hi:
        for j in (-1.5, -0.5, 0.5, 1.5):
            cyl((20, j * 34, -50), (24, j * 35, -140), 5, "chrome", 0.5, 12)
    curl = (0.24, 0.40, 0.44) if side > 0 else (0.36, 0.52, 0.50)
    for i, (y, z, k) in enumerate([(-53, -146, 0.94), (-18, -154, 1.0), (18, -152, 0.97), (53, -142, 0.86)]):
        finger(V((4, y, z)), 0.08 + 0.03 * i, [c + 0.05 * i for c in curl], [74 * k, 54 * k, 92 * k], y * 0.0014)
    p = V((-12, -62, -66))
    for r, a, last in [(19, V((-34, -96, -104)), 0), (16, V((-56, -112, -156)), 0), (13, V((-84, -108, -232)), 1)]:
        phalanx(p, a, r, last, Y if not last else V((0.3, 1, 0)))
        p = a


def finger(p, bend, curls, lengths, splay):
    for i, (c, n) in enumerate(zip(curls, lengths)):
        q = p + V((-sin(bend) * n, splay * n, -cos(bend) * n))
        phalanx(p, q, 17.5 - i * 2.2, i == 2)
        p, bend = q, bend + c


def phalanx(a, b, r, last, axis=Y):
    cyl(a - axis * r * 0.96, a + axis * r * 0.96, r, "joint", 1, 20)
    if f.hi:
        for j in (-1, 1):
            disk(a + j * axis * r * 0.96, j * axis, r * 0.56, 2.6, "joint", 0.7, 16)
    d = b - a
    out = X - d.normalized() * d.normalized().x
    out = out.normalized()
    if last:
        # The blade: broad at the root, honed underneath, no thicker than it has to be
        beam(a + d * 0.04, a + d * 0.30, r * 1.3, r * 1.4, "black", 1.4, r * 0.4, Y, 0.9)
        scythe([a + d * 0.16 + out * r * 0.35, a + d * 0.5 + out * r * 0.46, a + d * 0.8 + out * r * 0.20, b - out * r * 0.35], out, r * 1.75, r * 0.72, hone=0.52, taper=(0.9, 0.10), n=16, low=3)
        return
    beam(a + d * 0.12, b, r * 1.34, r * 1.50, "black", 1.6, r * 0.4, Y, 0.88)
    if f.hi:
        beam(a + d * 0.24 + out * r * 0.70, b - d * 0.18 + out * r * 0.60, r * 1.2, r * 0.6, "black", 1.2, 3, Y, 0.84)
        cyl(a + d * 0.1 - out * r * 0.6, b - out * r * 0.55, r * 0.2, "chrome", 0.3, 10)


# ------------------------------------------------------------------ legs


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
    thigh = align(h, k)
    n = (h - k).length
    hold("Thigh" + tag, thigh)
    cyl((-54, 0, 0), (62, 0, 0), 76, "joint", 3, 40)
    disk((62, 0, 0), X, 64, 12, "black", 2, 36)
    disk((74, 0, 0), X, 38, 8, "steel", 1.6, 28)
    disk((82, 0, 0), X, 21, 3, "void", 0.5, 6)
    rod([(-34, 0, 0, 100, 146, 46, 28), (-86, 0, 0, 96, 142, 30, 25), (-300, 0, 0, 84, 122, 24, 22), (-n + 130, 0, 0, 76, 106, 26, 21), (-n + 62, 0, 0, 90, 112, 50, 26)], "black", 2.6)
    away = tuple(thigh @ V((0, 0, -300)))
    # Cuisse: a slab off a keel, and another down the outside
    face = field(lambda a_, b: (a_, -(np.interp(b, [-520, -260, -80], [66, 88, 82])) + 0.44 * np.abs(a_) + 0.0008 * a_ * a_, b))
    honed([(-10, -56), (54, -70), (84, -130), (78, -270), (44, -430), (0, -528), (-42, -430), (-68, -270), (-70, -140), (-48, -72)], face, 17, 14, "thigh" if side > 0 else "black", away, seat=2, lip=5, keen=lambda a_, b: b < -120)
    honed([(-34, -92), (30, -92), (36, -190), (0, -300), (-34, -190)], face, 13, 11, "black", away, seat=18, keen=lambda a_, b: b < -110)
    outer = field(lambda a_, b: (54 - 0.0020 * a_ * a_ - 0.012 * np.maximum(0, -b - 160), a_, b))
    honed([(-34, -84), (66, -84), (76, -180), (56, -350), (10, -496), (-38, -350), (-50, -180)], outer, 13, 12, "black", away, seat=2, keen=lambda a_, b: b < -150)
    fasten(outer, [(-18, -120), (46, -120), (8, -400)], 8, away, 14)
    for x in (-24, 24):
        ram((x, 84, -92), (x, 76, -n + 100), 18, "black")
    coil((0, 98, -150), (0, 92, -n + 160), 17, 13, 4.2)
    hose([(-50, 44, -70), (-62, 66, -240), (-56, 62, -420), (-44, 44, -n + 40)], 11, "cable", 30)
    hose([(-52, -20, -90), (-66, -24, -250), (-58, -22, -420), (-46, -10, -n + 50)], 9, "rubber", 24)
    cyl((-64, 0, -n), (64, 0, -n), 62, "joint", 3, 40)
    for j in (-1, 1):
        disk((j * 64, 0, -n), j * X, 53, 12, "black", 2, 32)
        disk((j * 76, 0, -n), j * X, 30, 7, "steel", 1.6, 24)
        if f.hi:
            for i in range(8):
                q = i * pi / 4
                bolt((j * 76, cos(q) * 42, -n + sin(q) * 42), j * X, 4.6)
    shin(tag, k, a)
    foot(tag, a)


def shin(tag, k, a):
    m = align(k, a)
    n = (k - a).length
    hold("Shin" + tag, m)
    rod([(-36, 0, 6, 92, 100, 50, 24), (-84, 0, 6, 82, 102, 30, 21), (-n + 120, 0, 2, 66, 82, 24, 18), (-n + 56, 0, 0, 78, 80, 44, 22)], "black", 2.2)
    away = tuple(m @ V((0, 0, -200)))
    # Greave: wide under the knee, a prow all the way down
    face = field(lambda a_, b: (a_, -(np.interp(b, [-430, -220, -60, 40], [56, 78, 92, 84])) + 0.60 * np.abs(a_), b))
    honed([(-8, 30), (8, 30), (60, -34), (76, -120), (58, -250), (30, -350), (4, -n + 14), (-4, -n + 14), (-30, -350), (-58, -250), (-76, -120), (-60, -34)], face, 17, 13, "black", away, seat=0, lip=5, keen=lambda a_, b: b < -70)
    honed([(0, -20), (22, -70), (20, -200), (0, -330), (-20, -200), (-22, -70)], face, 13, 10, "black", away, seat=16, keen=lambda a_, b: b < -200)
    fasten(face, [(48, -110), (-48, -110), (34, -256), (-34, -256)], 7, away, 17)
    # Calf: two rams and the spring that throws the blade
    for x in (-32, 32):
        ram((x, 66, -50), (x * 0.8, 54, -n + 66), 16, "black")
    coil((0, 78, -70), (0, 62, -n + 84), 20, 10, 5)
    hose([(-46, 24, -40), (-60, 34, -170), (-50, 30, -300), (-40, 16, -n + 30)], 9, "cable", 24)
    hold("Patella" + tag, Matrix.Translation(k) @ rot(-6, "X"))
    away = tuple(V(k) + V((0, 40, 0)))
    cap = field(lambda a_, b: (a_, -(104 - 0.0020 * b * b) + 0.50 * np.abs(a_) + 0.0012 * a_ * a_, b))
    honed([(0, 172), (30, 104), (74, 62), (92, 4), (58, -62), (0, -134), (-58, -62), (-92, 4), (-74, 62), (-30, 104)], cap, 18, 14, "black", away, seat=0, lip=5, keen=lambda a_, b: b < 0)
    honed([(0, 92), (30, 40), (32, -10), (0, -72), (-32, -10), (-30, 40)], cap, 12, 10, "black", away, seat=17, keen=lambda a_, b: False)
    fasten(cap, [(60, 10), (-60, 10)], 7, away, 18)


def spring_path():
    """The running blade's J, unchanged: the toe lands where it always has."""
    controls = [((0, 428), (2, 318), (45, 224), (45, 142)), ((45, 142), (45, 60), (-6, 17), (-92, 17)), ((-92, 17), (-119, 17), (-141, 22), (-163, 34))]
    path = []
    for seg, p in enumerate(controls):
        a, b, c, d = map(V, p)
        count = (16, 23, 12)[seg] if f.hi else (5, 8, 4)[seg]
        for i in range(count + int(seg == 2)):
            t = i / count
            u = 1 - t
            y, z = a * u**3 + 3 * b * t * u * u + 3 * c * u * t * t + d * t**3
            dy, dz = ((b - a) * u * u + 2 * (c - b) * u * t + (d - c) * t * t).normalized()
            path.append((seg + t, y, z, -dz, dy))
    return path


def leaf(curve_, x, half, offset, thick, mat, edge, tip=1.0, from_=0.0):
    rows = []
    for t, y, z, ny, nz in curve_:
        k = min(t, 1)
        w = half * (0.80 + 0.20 * k) * (1 - (1 - tip) * max(t - 2, 0) ** 2)
        h = thick * (1.06 - 0.14 * t)
        rows.append([(x + dx * w, y + ny * (offset + h * dh), z + nz * (offset + h * dh)) for dx, dh in [(-1, -0.12), (-0.74, -0.5), (0.74, -0.5), (1, -0.12), (1, 0.5), (-1, 0.5)]])
    skin(rows, mat, edge)


def foot(tag, a):
    m = Matrix.Translation((a.x, a.y, 0))
    hold("Spring" + tag, m)
    cyl((-62, 0, a.z), (62, 0, a.z), 58, "joint", 3, 36)
    for j in (-1, 1):
        disk((j * 62, 0, a.z), j * X, 50, 12, "black", 2, 32)
        disk((j * 74, 0, a.z), j * X, 28, 7, "steel", 1.5, 24)
        plate([(-58, 456), (4, 478), (46, 430), (62, 350), (16, 296), (-42, 350)], 50 * j, 20 * j, "black", 4, 1, True)
        for q in ((26, 356), (-14, 352)):
            bolt((60 * j, q[0], q[1]), j * X, 8)
    loft([(312, 0, 22, 104, 60, 8), (370, 0, -6, 112, 90, 14), (446, 0, -18, 104, 88, 16)], "joint", 3)
    away = tuple(m @ V((0, 30, 400)))
    # Instep: a prow over the clamp
    face = field(lambda x, z: (x, -(np.interp(z, [250, 330, 430, 480], [34, 70, 84, 74])) + 0.42 * np.abs(x), z))
    honed([(0, 500), (46, 468), (58, 410), (40, 330), (0, 236), (-40, 330), (-58, 410), (-46, 468)], face, 13, 11, "black", away, seat=0, keen=lambda x, z: z < 330)
    # Heel spur, the clamp's lower jaw drawn out to a point
    scythe([(0, 60, 420), (0, 104, 372), (0, 132, 306), (0, 134, 236)], (0, -1, 0.5), 52, 18, hone=0.45, taper=(0.9, 0.08), n=18, low=4)
    path = spring_path()
    hold("Blade" + tag, m)
    leaf(path, 0, 50, 0, 17, "carbon", 1.4, 0.66)
    for sx in (-1, 1):
        leaf(path, sx * 44, 7.5, -6, 8, "ground", 0.6, 1.0)
    # The helper leaf behind it, shorter, clipped on
    helper = [row for row in path if row[0] <= 1.42]
    leaf(helper, 0, 38, 20, 11, "black", 1.2, 1.0)
    leaf([row for row in path if row[0] >= 1.55], 0, 46, 12.0, 13, "rubber", 1, 0.68)


def body(cloth=True):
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
    if cloth:
        shroud.wear()
