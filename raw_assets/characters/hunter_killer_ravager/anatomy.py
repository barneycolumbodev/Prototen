"""The body of the HK Mk 50: a flayed ape in wire and heat tile.

Bind pose: reared up, arms hanging. Faces -Y. Left is +X.
Read top to bottom it goes skeleton, trunk, head, arm, hand, leg, foot, tail.
"""

from math import atan2, cos, pi, radians, sin

import numpy as np
from mathutils import Matrix
from mathutils import Vector as V
from scipy.interpolate import PchipInterpolator

import forge as f
from forge import (
    IDENTITY, X, Y, Z, W, at, beam, bolt, box, bricks, coil, cyl, disk, fan, ferrule, flank, hexes, hinge, hold,
    hose, joint, limb, loft, muscle, oval, plate, ram, ring, rot, shell, shift, skin, spline, tendon, tube, turned,
)  # fmt: skip

SHO, ELB, WRI = V((374, 22, 1950)), V((539, 65, 1364)), V((583, -55, 747))
HIP, KNE, ANK = V((142, 58, 978)), V((245, -97, 591)), V((263, 65, 232))
NECK, SKULL = V((0, -30, 1995)), V((0, -112, 2110))
HEAD = shift(0, -228, 2186) @ rot(8, "X")
JAW_AT, JAW_OPEN = V((0, 34, -40)), 7
UPPER, FORE = limb(SHO, ELB), limb(ELB, WRI)
THIGH, SHIN = limb(HIP, KNE), limb(KNE, ANK)
HAND = limb(WRI, WRI + V((0.02, -0.10, -0.99)) * 100)
FOOT = shift(263, 65, 116) @ rot(8, "Z")

FINGERS = {
    # name: x across the palm, first joint down it, three bones, width, splay
    "Index": (-64, -132, (84, 58, 48), 45, -4),
    "Middle": (-21, -142, (90, 63, 51), 47, -1),
    "Ring": (23, -138, (86, 60, 49), 46, 2),
    "Little": (65, -124, (74, 50, 44), 42, 6),
}
TAIL = [(0, 205, 1010), (0, 372, 912), (0, 535, 790), (0, 705, 680), (0, 885, 605), (0, 1072, 575), (0, 1258, 596), (0, 1432, 664), (0, 1588, 772), (0, 1712, 902)]


def pchip(rows):
    r = np.array(sorted(rows), float)
    fn = PchipInterpolator(r[:, 0], r[:, 1:], extrapolate=True)
    lo, hi = r[0, 0], r[-1, 0]
    return lambda z: fn(np.clip(z, lo, hi))


# ------------------------------------------------------------------ surfaces


def wrap(m, rows, ref=100.0, twist=0.0):
    """Round a limb. a: arc from the front (-Y) towards +X, in mm at `ref`.
    rows: z, rx, ry"""
    prof = pchip(rows)
    mat = np.array(m)

    def surf(a, b):
        r = prof(b)
        th = a / ref + twist * b / 1000
        p = np.stack([r[..., 0] * np.sin(th), -r[..., 1] * np.cos(th), b], -1)
        return p @ mat[:3, :3].T + mat[:3, 3]

    return surf


def cap(center, radii, out, up=Z, m=IDENTITY):
    """A bowl over a joint, flattened round the direction `out`."""
    d = V(out).normalized()
    e2 = (V(up) - d * V(up).dot(d)).normalized()
    e1 = e2.cross(d)
    d, e1, e2, c, r = (np.array(tuple(q), float) for q in (d, e1, e2, center, radii))
    mean, mat = r.mean(), np.array(m)

    def surf(a, b):
        s = np.hypot(a, b)
        t = s / mean
        k = np.where(s > 1e-6, np.sin(t) / np.maximum(s, 1e-6), 1 / mean)
        p = np.cos(t)[..., None] * d + (k * a)[..., None] * e1 + (k * b)[..., None] * e2
        return (c + p * r) @ mat[:3, :3].T + mat[:3, 3]

    return surf


RIB = pchip([
    # z, middle, half width, half depth
    (1060, 62, 122, 100), (1140, 74, 134, 110), (1250, 66, 166, 134), (1380, 48, 214, 172), (1500, 28, 256, 204),
    (1650, 12, 288, 228), (1800, 6, 304, 232), (1920, 12, 276, 204), (2010, 18, 196, 150), (2090, 6, 120, 104),
])  # fmt: skip


def rib(th, z, off=0.0):
    """On the ribcage. th from the breastbone round to the spine."""
    r = RIB(z)
    yc, a, b = r[..., 0], r[..., 1], r[..., 2]
    n = np.stack([np.sin(th) / a, -np.cos(th) / b], -1)
    n = n / np.linalg.norm(n, axis=-1, keepdims=True)
    return np.stack([a * np.sin(th) + n[..., 0] * off, yc - b * np.cos(th) + n[..., 1] * off, z + 0.0 * th], -1)


def rp(deg, z, off=0.0):
    return V(rib(np.array(radians(deg)), np.array(float(z)), off))


# ------------------------------------------------------------------ skeleton


def skeleton(s, tag):
    joint("Mantle" + tag, (95, -10, 1955), "Thorax")
    joint("Biceps" + tag, SHO, "Mantle" + tag)
    joint("Forearm" + tag, ELB, "Biceps" + tag)
    joint("Claw" + tag, WRI, "Forearm" + tag)
    for name, (x, z, bones, _, _) in FINGERS.items():
        frames = finger_frames(name)
        for i in range(3):
            joint(f"{name}{i + 1}{tag}", frames[i].translation, f"{name}{i}{tag}" if i else "Claw" + tag)
    a, b = thumb_frames()
    joint("Thumb1" + tag, a.translation, "Claw" + tag)
    joint("Thumb2" + tag, b.translation, "Thumb1" + tag)
    joint("Thigh" + tag, HIP, "Pelvis")
    joint("Shin" + tag, KNE, "Thigh" + tag)
    joint("Spring" + tag, ANK, "Shin" + tag)
    joint("Toe" + tag, FOOT @ V((0, -158, 26)), "Spring" + tag)
    joint("Hallux" + tag, FOOT @ V((-52, -66, 34)), "Spring" + tag)


# ------------------------------------------------------------------ trunk


def core():
    joint("Pelvis", (0, 60, 985))
    joint("Lumbar", (0, 80, 1130), "Pelvis")
    joint("Thorax", (0, 70, 1370), "Lumbar")
    joint("Cervical", NECK, "Thorax")
    joint("Scanner", SKULL, "Cervical")
    hold("Thorax")
    oval([(z, 0, RIB(z)[0], RIB(z)[1] - 26, RIB(z)[2] - 26) for z in (1372, 1440, 1500, 1580, 1660, 1740, 1820, 1890, 1950, 2005, 2050)], "void", 36)
    # Breastbone: a keel with the three power cells in it
    front = lambda x, z: -262 + 0.00055 * (z - 1850) ** 2 + 0.0016 * x * x  # noqa: E731
    plate([(-56, 2012), (56, 2012), (60, 1930), (52, 1740), (34, 1682), (0, 1660), (-34, 1682), (-52, 1740), (-60, 1930)], lambda x, z: front(x, z) + 14, 80, "joint", 6)
    plate([(-46, 2020), (-24, 2036), (24, 2036), (46, 2020), (52, 1946), (30, 1918), (-30, 1918), (-52, 1946)], lambda x, z: front(x, z) - 10, 50, "slate", 5)
    for i in range(3):
        box((0, front(0, 1956 + 22 * i) - 11, 1956 + 22 * i), (52, 8, 8), "void", 1.5)
    plate([(-46, 1908), (46, 1908), (44, 1766), (24, 1742), (-24, 1742), (-44, 1766)], lambda x, z: front(x, z) + 6, 40, "void", 3)
    for x in (-30, 0, 30):
        a, b = V((x, front(x, 1760) - 8, 1768 + abs(x) * 0.3)), V((x, front(x, 1890) - 8, 1896))
        for t0, t1, r, m in [(0, 0.15, 14, "steel"), (0.15, 0.25, 12.5, "brass"), (0.25, 0.75, 11, "void"), (0.75, 0.84, 12.5, "brass"), (0.84, 1, 14, "steel")]:
            cyl(a.lerp(b, t0), a.lerp(b, t1), r, m, 1)
        beam(a.lerp(b, 0.30) - Y * 11, a.lerp(b, 0.71) - Y * 11, 8, 5, "amber", 0.8)
    for i in range(2):
        z = 1722 - 28 * i
        plate([(-40 + 5 * i, z + 13), (40 - 5 * i, z + 13), (36 - 5 * i, z - 5), (0, z - 14), (-36 + 5 * i, z - 5)], lambda x, y: front(x, y) + 2, 26, "slate", 2.5)
    # Spine: bright vertebrae down the small of the back
    for i in range(7):
        z = 1096 + 50 * i
        hold("Lumbar" if i < 5 else "Thorax")
        y = float(RIB(z)[0] + RIB(z)[2]) - 6
        cyl((0, y - 52, z - 16), (0, y - 52, z + 16), 46, "joint", 3)
        box((0, y - 14, z), (58, 44, 27), "steel", 4, rot(-14, "X"), 9)
        flank([(y - 6, z + 14), (y + 30, z + 6), (y + 34, z - 14), (y - 6, z - 12)], 9, 18, "slate", 3)
    hold("Lumbar")
    oval([(z, 0, RIB(z)[0], RIB(z)[1] - 34, RIB(z)[2] - 34) for z in (1075, 1140, 1210, 1290, 1385)], "void", 28)
    # Dorsal scutes over the saddle seam
    for i in range(7):
        z = 2010 - 86 * i
        hold("Thorax" if i < 6 else "Lumbar")
        y = float(RIB(z)[0] + RIB(z)[2]) + 26
        h = 40 - 2.4 * i
        flank([(y - 20, z + 44), (y + 12, z + 40), (y + h, z - 6), (y + h - 8, z - 34), (y - 20, z - 40)], 17, 34, "ablator", 5)


def trunk(s, tag):
    chest, arm = "Thorax", "Biceps" + tag
    # Ribs show between breast and wing
    for i in range(6):
        z = 1452 + 58 * i
        hold(chest)
        path = [rp(d, z - 78 * max(0, (150 - d) / 118) ** 1.4, 4) for d in (np.linspace(152 if i > 2 else 84, 30, 26) if f.hi else np.linspace(70, 30, 4))]
        tube(path, 10.5, "steel", 10 if f.hi else 4)
    # Wing: from the small of the back and the spine up into the armpit
    hold(chest)
    fan(
        [rp(176, 1905, 14), rp(174, 1700, 14), rp(170, 1450, 12), rp(150, 1190, 12), rp(112, 1130, 10)],
        [rp(128, 1900, 40), rp(120, 1770, 58), rp(112, 1640, 56), rp(104, 1520, 44), rp(92, 1425, 26)],
        [W((0, 0, 0)) + (UPPER @ V(p)) for p in [(-10, 62, -92), (-26, 46, -108), (-34, 24, -122), (-36, 2, -134), (-34, -14, -146)]],
        110, (0, 0, 1650), [(0, "Thorax"), (0.5, "Thorax"), (1, arm)], 6, 20, 6, low=(8, 6),
    )  # fmt: skip
    # The face of the wing, from the ribs: seen when he lifts his arms
    fan(
        [rp(74, 1215, 20), rp(66, 1330, 20), rp(60, 1450, 16), rp(56, 1570, 14), rp(52, 1680, 14)],
        [rp(94, 1430, 24), rp(88, 1530, 40), rp(82, 1620, 50), rp(76, 1700, 50), rp(68, 1770, 44)],
        [UPPER @ V(p) for p in [(-36, -20, -150), (-40, -26, -140), (-40, -32, -128), (-36, -40, -116), (-28, -46, -106)]],
        70, (0, 200, 1650), [(0, "Thorax"), (0.5, "Thorax"), (1, arm)], 6, 14, 7, low=(6, 5),
    )  # fmt: skip
    # Breast: collarbone and breastbone to the arm
    fan(
        [V((150, -168, 2022)), V((62, -218, 1990)), V((54, -254, 1880)), V((54, -250, 1760)), V((74, -232, 1668))],
        [V((292, -166, 1986)), V((236, -246, 1936)), V((216, -276, 1850)), V((214, -272, 1758)), V((230, -240, 1690))],
        [UPPER @ V(p) for p in [(26, -84, -150), (14, -88, -168), (0, -86, -186), (-14, -80, -200), (-26, -70, -210)]],
        92, (0, 0, 1800), [(0, chest), (0.45, chest), (1, arm)], 6, 24, 7, low=(7, 9),
    )  # fmt: skip
    # Collarbone, a real strut
    hold("Mantle" + tag)
    beam((66, -196, 2004), (330, -78, 2040), 30, 24, "steel", 4, 7)
    hinge((74, -204, 2004), (0.35, -0.9, 0.2), 25, "slate", 0.7)
    # Fingers of serratus between the ribs
    hold(chest)
    for i in range(5):
        z = 1505 + 54 * i
        muscle([rp(44 + 3 * i, z - 34, 10), rp(66, z - 8, 18), rp(94, z + 22, 12)], 23, (7, 9), 28, Z, 1.35, 0.42, seg=18, low=(6, 3))
    # Belly: two columns of four, clamped between
    for i in range(5):
        z0, z1 = 1104 + 110 * i, 1208 + 110 * i
        w = [(0, "Pelvis"), (1, "Lumbar")] if i == 0 else "Lumbar" if i < 2 else [(0, "Lumbar"), (1, chest)] if i == 2 else chest
        x = 46 + 4 * i
        y0, y1 = (float(RIB(z)[0] - RIB(z)[2]) for z in (z0, z1))
        muscle([(x - 2, y0 + 2, z0), (x, (y0 + y1) / 2 - 17, (z0 + z1) / 2), (x, y1 + 2, z1)], 30 + i, (21, 21), 36, X, 1.42, 0.5, 0.8, 0.2, w, seg=16, low=(6, 3))
        hold("Lumbar" if i < 2 else chest)
        box((x, y1 - 7, z1 + 3), (86 + 4 * i, 40, 13), "steel", 3, rot(-4, "X"), 5)
        bolt((x + 26, y1 - 27, z1 + 3), -Y, 4.5)
        bolt((x - 26, y1 - 27, z1 + 3), -Y, 4.5)
    # Flank: two layers crossing
    fan(
        [rp(30, 1540, 14), rp(56, 1500, 18), rp(84, 1500, 18), rp(112, 1480, 16)],
        [rp(34, 1330, 22), rp(58, 1310, 30), rp(84, 1300, 30), rp(110, 1290, 26)],
        [rp(30, 1120, 8), rp(52, 1090, 16), rp(80, 1080, 18), rp(108, 1090, 16)],
        78, (0, 60, 1300), [(0, chest), (0.5, "Lumbar"), (1, "Pelvis")], 5, 14, 5, low=(6, 5),
    )  # fmt: skip
    # Trap: the hump an ape has where a man has a neck. Five bellies.
    cerv = "Cervical"
    for (o, b, i), r in [
        (((22, 84, 2214), (112, 158, 2128), (232, 186, 2024)), 47), (((42, 52, 2224), (142, 104, 2158), (296, 132, 2062)), 48),
        (((62, 14, 2218), (156, 40, 2154), (328, 66, 2082)), 46), (((78, -28, 2196), (156, -22, 2120), (322, -6, 2074)), 42),
        (((86, -66, 2168), (142, -78, 2082), (276, -72, 2040)), 38),
    ]:  # fmt: skip
        o, b, i = V(o), V(b), V(i)
        ws = [(0, "Scanner"), (0.35, cerv), (0.75, "Mantle" + tag), (1, "Mantle" + tag)]
        muscle([o, b, i], r, (13, 13), 40, Z, 0.9, 0.46, 0.8, 0.5, ws, seg=26, low=(7, 4))
        ferrule(i + (i - b).normalized() * 6, i - (i - b).normalized() * 26, 15.5, "Mantle" + tag)
        ferrule(o - (o - b).normalized() * 24, o + (o - b).normalized() * 8, 15.5, "Scanner")
        k = HEAD @ V((s * max(14, abs(o.x) * 0.9), 122 - abs(o.x) * 1.15, 6 - abs(o.x) * 0.3))
        tendon([o, (o + k) / 2 + Z * 4, k], 8, "Scanner")
    for pts, r in [([(196, 176, 2104), (232, 132, 2150), (252, 62, 2152), (250, -16, 2118), (218, -84, 2068)], 0), ]:
        path = spline([V(q) + (V(q) - V((190, 40, 2030))).normalized() * 5 for q in pts], 24 if f.hi else 5)
        away = V((190, 40, 2030))
        rows = []
        for j, q in enumerate(path):
            q = V(q)
            d = (V(path[min(j + 1, len(path) - 1)]) - V(path[max(j - 1, 0)])).normalized()
            n = (q - away).normalized()
            n = (n - d * n.dot(d)).normalized()
            m = d.cross(n)
            rows.append([q + m * a + n * b for a, b in [(-17, -8), (-17, 3), (-13, 7), (13, 7), (17, 3), (17, -8)]])
        hold({"Cervical": 0.5, "Mantle" + tag: 0.5})
        skin(rows, "slate", 1.5)
        for j in (2, len(path) // 2, len(path) - 3):
            q = V(path[j])
            n = (q - away).normalized()
            bolt(q + n * 7, n, 6)
    muscle([(66, 150, 1950), (84, 108, 2080), (58, 40, 2200)], 54, (30, 26), 40, X, 1.0, 0.5, w=[(0, chest), (0.45, cerv), (1, "Scanner")], seg=22, low=(7, 4))
    # Lapped bands over the nape, where the silver back runs up into the skull
    for i, (z, y, wide, r) in enumerate([(2212, 104, 168, 84), (2166, 146, 196, 104), (2112, 178, 190, 128)]):
        c = V((0, y - r, z))

        def nape(a, h, c=c, r=r, i=i):
            t = a / (r + 40.0)
            q = r + 34 - 0.26 * h
            return np.stack([c.x + q * np.sin(t) * 1.25, c.y + q * np.cos(t) + 0.35 * -h, c.z + h - 26 * (1 - np.cos(t))], -1)

        hold(cerv)
        shell([(4, 30), (wide * 0.7, 28), (wide, 14), (wide * 0.96, -20), (wide * 0.6, -36), (4, -44)], nape, 15, "ablator", (0, 0, z - 30), 8, 3, lambda q, i=i: bricks(q, 46, 90, 0.05), 2.6, weights={cerv if i else "Scanner": 1})
    if s > 0:
        hold(cerv)
        skin([[c + V((r * sin(2 * pi * i / 16), -r * 0.9 * cos(2 * pi * i / 16), 0)) for i in range(16)] for c, r in ((V((0, 0, 1960)), 128), (V((0, -34, 2060)), 112), (V((0, -90, 2150)), 84), (V((0, -128, 2200)), 60))], "void", 0, True)
    # Neck down to the collarbone
    fan(
        [V((60, -176, 2112)), V((84, -140, 2136)), V((96, -98, 2150)), V((100, -56, 2160))],
        [V((108, -178, 2050)), V((156, -148, 2070)), V((190, -108, 2082)), V((206, -64, 2090))],
        [V((104, -192, 2014)), V((180, -160, 2022)), V((256, -124, 2032)), V((322, -86, 2042))],
        60, (0, 0, 1960), [(0, cerv), (0.4, cerv), (1, "Mantle" + tag)], 6, 26, 7, low=(5, 6),
    )  # fmt: skip
    # Neck cords at the front
    muscle([(36, -204, 2000), (66, -206, 2070), (92, -200, 2150)], 28, (12, 12), 30, X, 1.0, 0.45, w=[(0, chest), (0.4, cerv), (1, "Scanner")], seg=20, low=(6, 4))
    muscle([(112, -140, 2010), (118, -124, 2084), (96, -128, 2172)], 36, (28, 26), 34, X, 1.0, 0.45, w=[(0, chest), (0.4, cerv), (1, "Scanner")], seg=20, low=(6, 4))
    for k in range(2):
        hose([(20 + 26 * k, -196, 1998), (26 + 24 * k, -214 + 12 * k, 2040), (22 + 22 * k, -226 + 16 * k, 2084)], 9, "rubber" if k else "copper", 9 if k else 0, [(0, chest), (0.5, cerv), (1, "Scanner")])
    pec(s, tag)
    saddle(s, tag)


def pec(s, tag):
    hold("Thorax")

    def surf(x, z):
        return np.stack([x, -292 + 0.00125 * (x - 140) ** 2 + 0.0009 * (z - 1868) ** 2, z + 0 * x], -1)

    outer = [(66, 1992), (112, 2030), (236, 2038), (330, 2002), (352, 1916), (322, 1852), (214, 1800), (92, 1782), (66, 1808)]

    def split(poly):
        from shapely.geometry import LineString
        from shapely.ops import split as cut

        pieces = [poly]
        for line in (LineString([(40, 1848), (150, 1846), (208, 1868), (400, 1900)]), LineString([(268, 2100), (268, 1886)]), LineString([(268, 1886), (292, 1780)])):
            pieces = [q for p in pieces for q in cut(p, line).geoms]
        return pieces

    shell(outer, surf, 28, "unit" if s > 0 else "insignia", (0, 0, 1850), 14, 4.5, split, 3.4, ragged=1.4)
    for a, b in [(84, 1980), (92, 1806), (326, 1980), (300, 1862), (232, 2020)]:
        f.world_bolt(surf, a, b, 28, 6.5, (0, 0, 1850))
    # A lift eye by the collar
    p, n = at(surf, 150, 2016, 28, (0, 0, 1850))
    q, _ = at(surf, 214, 2018, 28, (0, 0, 1850))
    hose([p - n * 6, p + n * 16 + V((8, 0, 2)), q + n * 16 - V((8, 0, -2)), q - n * 6], 6, "nickel")


def saddle(s, tag):
    """The silver back: bands of heat tile lapped like a pangolin's, so it can
    curl up and still be shut."""
    rows = [
        # top, bottom, half width in mm of arc, bone
        (2052, 1942, 262, "Thorax"), (1966, 1846, 330, "Thorax"), (1870, 1752, 318, "Thorax"), (1776, 1664, 282, "Thorax"),
        (1688, 1584, 238, "Thorax"), (1606, 1508, 204, "Thorax"), (1530, 1430, 172, "Lumbar"), (1450, 1352, 142, "Lumbar"),
    ]  # fmt: skip
    for i, (top, low, wide, bone) in enumerate(rows):
        hold(bone)

        def surf(a, b, top=top, low=low):
            drop = np.clip((top - b) / (top - low), -0.2, 1.2)
            return rib(pi - a / 262.0, b, 34 + 26 * drop)

        w = wide
        pts = [(15, top), (w * 0.62, top - 4), (w * 0.93, top - 26), (w, low + 48), (w * 0.86, low + 14), (w * 0.45, low - 8), (15, low - 16)]
        shell(pts, surf, 21, "silver" if i else "ablator", (0, 0, (top + low) / 2), 10, 3, lambda q, i=i: hexes(q, 58, (i % 2) * pi / 6), 3.0)
    # Gills: where the heat goes when it charges
    hold("Thorax")
    for j in range(5):
        p, q = rp(140 - 0.5 * j, 2006 - 13 * j, 62), rp(116 - 0.5 * j, 1996 - 13 * j, 58)
        beam(p, q, 6, 26, "joint", 1.5, 0, Z)


# ------------------------------------------------------------------ head


def brow_at(x):
    """Middle of the brow at x, the way it faces, and its half height."""
    k = abs(x)
    z = 19 + 25 * sin(min(k, 74) / 74 * pi / 2) ** 1.25 - 46 * (max(k - 74, 0) / 60) ** 1.7
    n = V((0.0078 * x, -1, 0.03)).normalized()
    return V((x, -128 + 0.0039 * x * x, z)), n, 24 * (1 - 0.26 * (k / 134) ** 3)


def crown(x, y):
    """Height of the braincase."""
    q = 1 - (x / 100) ** 2 - ((y - 22) / 126) ** 2
    return 8 + 94 * max(q, 0) ** 0.5


BROW_LENSES = ((22, -1, 16.5), (55, 5, 12.8), (82, -6, 10.6), (107, 4, 8.4))


def skull(m, x, y, off):
    """A surface over the crown, x across it (as an arc), y along it."""
    a = x / 98.0
    q = np.sqrt(np.clip(1 - ((y - 22) / 136.0) ** 2, 0.05, 1))
    p = np.stack([(98 * q + off) * np.sin(a), y + 0 * x, 8 + (96 * q + off) * np.cos(a)], -1)
    k = np.array(m)
    return p @ k[:3, :3].T + k[:3, 3]


def lens(p, n, r):
    p, n = V(p), V(n).normalized()
    if not f.hi:
        turned(p - n * 6, n, [(0, r * 1.30), (15, r * 1.20), (15, r * 0.98), (11, r * 0.86), (14, r * 0.55), (15.5, 0.1)], "steel", 0, 64, False, 10)
        return
    ring(p - n * 6, n, r * 1.30, r * 1.02, 15, "steel", 1.3, 64)
    ring(p + n * 7, n, r * 1.14, r * 0.98, 4, "joint", 0.8, 64)
    disk(p - n * 5, n, r * 1.05, 6, "void", 0.4, 48)
    ring(p + n * 1, n, r * 0.99, r * 0.86, 6, "void", 0.5, 64)
    turned(p, n, [(2, r * 0.87), (5, r * 0.82), (8.5, r * 0.62), (10.6, r * 0.34), (11.3, 0.05)], "glass", 0.2, 48)
    ring(p + n * 3.6, n, r * 0.90, r * 0.83, 2, "red", 0.2, 48)
    ring(p + n * 7.6, n, r * 0.52, r * 0.44, 1.8, "ember", 0.2, 48)
    disk(p + n * 10.2, n, r * 0.20, 1.4, "ember", 0.3, 24)
    u, v, _ = f.basis(n)
    for i in range(6):
        a = i * pi / 3 + 0.3
        bolt(p + n * 9 + (u * cos(a) + v * sin(a)) * r * 1.17, n, r * 0.075)


def gum(th, k=1.0, out=0.0):
    """The tooth line, th from the front: broad and nearly square, as an ape's is."""
    t = radians(max(-90, min(90, th)))
    c, s = cos(t), sin(t)
    x = (70 * k + out) * np.sign(s) * abs(s) ** 0.82
    y = -112 - (84 * k + out) * abs(c) ** 0.82
    if abs(th) > 90:
        y += (abs(th) - 90) * 1.1
    return V((x, y, 0))


def fang(p, axis, length, r, bend=0.0):
    p, axis = V(p), V(axis).normalized()
    n = 14 if f.hi else 5
    u, v = X, axis.cross(X).normalized()
    rows = []
    for t, k in [(0, 1), (0.35, 0.96), (0.62, 0.76), (0.84, 0.46), (0.96, 0.18), (1, 0.05)] if f.hi else [(0, 1), (0.6, 0.8), (1, 0.08)]:
        c = p + axis * length * t + v * bend * t * t
        rows.append([c + (u * cos(2 * pi * i / n) * r + v * sin(2 * pi * i / n) * r * 1.15) * k for i in range(n)])
    skin(rows, "tooth", 0, True)


def block(th, z, up, w, long, d=9.0, k=1.0, taper=0.86):
    """An incisor or a grinder: a chromed slab standing square to the jaw."""
    p, q = gum(th, k), gum(th + (4 if th > 0 else -4), k)
    along = (q - p).normalized() * (1 if th > 0 else -1)
    out = along.cross(Z).normalized()
    if out.dot(p - V((0, -90, 0))) < 0:
        out = -out
    rows = []
    for t, a, b in [(0, 0.80, 1.0), (0.45, 1.0, 1.05), (1, taper * 1.04, 0.55)]:
        c = p + Z * (z + up * long * t)
        rows.append([c + along * i * w * a + out * j * d * b for i, j in f.outline(1, 1, 0.24)])
    if not f.hi:
        rows = [[c + along * i * w * a + out * j * d * b for i, j in ((-0.5, -0.5), (0.5, -0.5), (0.5, 0.5), (-0.5, 0.5))] for c, a, b in ((p + Z * z, 0.92, 1.05), (p + Z * (z + up * long), taper, 0.6))]
    skin(rows, "tooth", 1.4)


def muzzle(ref=80.0, k=1.0, lean=0.0):
    """The lip: a tall barrel round the teeth. a: arc from the middle, b: height."""
    mat = np.array(base_head)

    def surf(a, b):
        t = a / ref
        c, s = np.cos(t), np.sin(t)
        puff = 1 - 0.00009 * (b + 84) ** 2
        x = 76 * k * puff * np.sign(s) * np.abs(s) ** 0.86
        y = -112 - 91 * k * puff * np.sign(c) * np.abs(c) ** 0.86 + lean * (b + 100)
        p = np.stack([x, y, b + 0 * a], -1)
        return p @ mat[:3, :3].T + mat[:3, 3]

    return surf


base_head = HEAD


def head():
    global base_head
    base_head = HEAD
    hold("Scanner", HEAD)
    joint("Jaw", HEAD @ JAW_AT, "Scanner")
    # Braincase
    zs = np.linspace(-1, 1, 11 if f.hi else 5) * 0.985
    oval([(8 + 90 * q, 0, 22, 94 * (1 - q * q) ** 0.5, 120 * (1 - q * q) ** 0.5) for q in zs], "joint", 32)
    # Crest: five fins, tallest over the crown
    tops = [(-60, 88), (-32, 110), (4, 128), (48, 132), (92, 112), (134, 70)]
    for i in range(5):
        (y0, h0), (y1, h1) = tops[i], tops[i + 1]
        low = 56 if i < 4 else 28
        flank([(y0 - 2, low), (y0 + 8, h0 - 6), (y0 + 20, h0 + 5), (y1 + 9, h1 + 7), (y1 + 13, h1 - 6), (y1 - 5, low - 8 * (i > 2))], 8.5, 17, "ablator", 4)
        beam((-14, (y0 + y1) / 2 + 2, (h0 + h1) / 2 - 34), (14, (y0 + y1) / 2 + 2, (h0 + h1) / 2 - 34), 11, 8, "joint", 1.5)
    # Brow and forehead: one casting a side, meeting under the crest. It juts
    # out over the eyes and runs back into the skull.
    for s in (-1, 1):
        rows = []
        for u in np.linspace(0, 1, 15 if f.hi else 6):
            x = s * (1.5 + 132.5 * u)
            c, n, h = brow_at(x)
            d = 25 * (1 - 0.30 * u**3)
            back = 34 + 52 * (1 - u**1.6)
            top = c + n * -back
            lift = max(crown(x, top.y) + 9 - c.z, h * 0.9)
            sec = [
                c + n * -40 + Z * h * -0.5, c + n * -4 + Z * h * -1.12, c + n * 0.78 * d + Z * h * -1.0, c + n * d + Z * h * -0.66,
                c + n * 0.92 * d + Z * h * 0.62, c + n * 0.5 * d + Z * h * 1.0, c + n * -0.42 * back + Z * (h * 1.02 + (lift - h) * 0.62),
                top + Z * lift, top + Z * (lift - 15),
            ]  # fmt: skip
            rows.append(sec)
        skin(rows, "ablator", 3.0)
        for x, dz, r in BROW_LENSES:
            c, n, h = brow_at(s * x)
            d = 25 * (1 - 0.30 * (x / 134) ** 3)
            q, out = c + n * (d - 4) + Z * dz, (n + Z * 0.03).normalized()
            turned(q, out, [(-26, r * 2.1), (-8, r * 1.86), (4, r * 1.62), (8, r * 1.44), (8, r * 1.2), (-6, r * 1.1)], "ablator", 1.6, 40)
            lens(q, out, r)
    # Bridge of the nose: short, deep between the eyes, then the flat of it
    rows = []
    for y, z, w, h in [(-104, 22, 38, 40), (-126, 4, 30, 34), (-146, -14, 40, 28), (-160, -26, 56, 26)]:
        rows.append([V((i, y, z + j)) for i, j in f.outline(w, h, 7)])
    skin(rows, "ablator", 3)
    # The flat of the nose, and two raked intakes in it
    skew = lambda x, z: -177 + 0.0052 * x * x - 0.30 * (z + 40)  # noqa: E731
    half = [(0, -18), (15, -10), (33, -12), (47, -26), (47, -44), (33, -57), (13, -59), (0, -53)]
    plate(half + [(-x, z) for x, z in half[-2:0:-1]], skew, 34, "ablator", 3.6, 1.12)
    for s in (-1, 1):
        inlet = [(s * x, z) for x, z in [(9, -32), (22, -23), (37, -27), (40, -39), (30, -49), (12, -47)]]
        plate(inlet, lambda x, z: skew(x, z) - 0.8, 12, "steel", 1.2)
        plate([(s * 24.5 + (x - s * 24.5) * 0.80, -37 + (z + 37) * 0.78) for x, z in inlet], lambda x, z: skew(x, z) - 1.6, 12, "void", 0.8)
        for i in range(3):
            x0, x1, z = s * (13 + 1.5 * i), s * (36 - 1.5 * i), -30.5 - 6.2 * i
            beam((x0, skew(x0, z) - 2.6, z - 1), (x1, skew(x1, z + 3) - 2.6, z + 3), 3, 2.4, "slate", 0.5, hint=Y)
    # Upper lip
    from shapely.geometry import LineString
    from shapely.ops import split as cut

    def seams(poly):
        pieces = [poly]
        for line in ([(0, 0), (0, -140)], [(52, 0), (44, -140)], [(-52, 0), (-44, -140)]):
            pieces = [q for p in pieces for q in cut(p, LineString(line)).geoms]
        return pieces

    shell([(-96, -56), (-60, -50), (-26, -60), (0, -63), (26, -60), (60, -50), (96, -56), (126, -66), (124, -97), (70, -102), (0, -104), (-70, -102), (-124, -97), (-126, -66)], muzzle(), 13, "ablator", HEAD @ V((0, -90, -80)), 6, 3.4, seams, 2.6, step=5)
    for a, b in [(-76, -68), (76, -68), (-24, -76), (24, -76)]:
        f.world_bolt(muzzle(), a, b, 14, 3.6, HEAD @ V((0, -90, -80)))
    oval([(-108, 0, -100, 62, 82), (-60, 0, -98, 64, 80), (-24, 0, -88, 58, 56)], "void", 24)
    # Upper teeth: broad incisors, great canines, grinders
    tube([gum(t) + V((0, 0, -106)) for t in np.linspace(-118, 118, 44 if f.hi else 11)], 7.5, "steel", 12)
    for s in (-1, 1):
        hold("Scanner", HEAD)
        block(s * 7.2, -109, -1, 19, 17)
        block(s * 22, -109, -1, 15, 15)
        fang(gum(s * 38) + V((0, -1, -106)), (s * 0.05, -0.04, -1), 41, 10.2, -5)
        for t, w in [(54, 14), (67, 15), (82, 16), (99, 17), (114, 17)]:
            block(s * t, -109, -1, w, 13)
        cheek(s)


def winding():
    """Where an ape's eye would be: a slot in the face, and the wire it runs on.

    Five wound tubes come out from under the lowest brow lens and go down and
    out at 45 degrees, below the armour. p runs along them, q across.
    """
    mask = lambda x, z: -134 + 0.0046 * x * x - 0.20 * (z + 24)  # noqa: E731

    def on(p, q, sink=0.0):
        x, z = (p + q) * 0.7071, (q - p) * 0.7071
        return V((x, mask(x, z) + sink, z))

    box((50, -62, -14), (84, 58, 70), "void", 4, IDENTITY, 14)
    for q, r, sink, mat in [(4, 7.6, 13, "steel"), (21, 8.4, 11, "nickel"), (38, 7.6, 13, "steel"), (12.5, 5.0, 20, "copper"), (29.5, 5.0, 20, "copper")]:
        path = spline([on(12, q, sink + 16), on(30, q, sink + 1), on(64, q, sink), on(92, q, sink + 1), on(108, q, sink + 15)], 260 if f.hi else 5)
        if not f.hi:
            tube(path, r, mat, 6)
            continue
        wire = r * 0.30
        tube(path, r - wire * 1.5, "void", 12)
        _, u, v = f.sweep(path)
        s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))])
        turns = s[-1] / (wire * 2.16)
        t = np.linspace(0, s[-1], int(turns * 14))
        mid, uu, vv = (np.stack([np.interp(t, s, m[:, i]) for i in range(3)], 1) for m in (path, u, v))
        a = (2 * pi * turns * t / s[-1])[:, None]
        tube(mid + (uu * np.cos(a) + vv * np.sin(a)) * (r - wire), wire, mat, 7)
        for p in (30, 91):
            cyl(on(p - 3.5, q, sink + 0.6), on(p + 3.5, q, sink + 0.6), r * 1.14, "joint", 0.8, 20)
    # The lips of the slot, both on the same slant, and the plates outside them
    for q, w in ((-6.5, 7), (48.5, 8)):
        for p0, p1 in ((22, 60), (58, 101)):
            beam(on(p0, q, 5), on(p1, q, 5), w, 22, "ablator", 1.8, 2, Y)
    rim = lambda pts: [((p + q) * 0.7071, (q - p) * 0.7071) for p, q in pts]  # noqa: E731
    plate(rim([(38, 51), (66, 52), (102, 52), (98, 66), (74, 78), (50, 72)]), lambda x, z: mask(x, z) + 1, 34, "slate", 2.4)
    for p in (44, 92):
        bolt(on(p, 59, 0.5), (0.5, -0.85, 0.1), 3.6)


def cheek(s):
    mirror = HEAD @ Matrix.Diagonal((s, 1, 1, 1))
    hold("Scanner", mirror)
    winding()
    # What lifts the lip
    for a, b in [((58, -132, -44), (56, -186, -66)), ((74, -118, -44), (72, -164, -68))]:
        muscle([W(a), W((V(a) + V(b)) / 2 + V((5, -4, 6))), W(b)], 7.5, (3.5, 3.5), 14, W((1, 0, 0)) - W((0, 0, 0)), 1.0, 0.45, w="Scanner", seg=12, low=(5, 2))
    # Cheekbone: an open arch, with the jaw muscle going under it
    beam((88, -98, -26), (124, -48, -20), 18, 30, "ablator", 3, 5, Z)
    beam((121, -52, -20), (126, 24, -8), 16, 26, "ablator", 3, 5, Z)
    bolt((131, -14, -14), (1, -0.05, 0), 5)
    fan(
        [W((66, -58, 72)), W((72, -24, 88)), W((74, 20, 90)), W((72, 62, 80)), W((74, 96, 44))],
        [W((92, -58, 34)), W((103, -24, 40)), W((106, 14, 38)), W((103, 48, 28)), W((98, 74, 8))],
        [W((96, -56, -26)), W((102, -44, -30)), W((106, -28, -32)), W((106, -12, -32)), W((104, 2, -30))],
        54, W((0, 10, 20)), [(0, "Scanner"), (0.8, "Scanner"), (1, "Jaw")], 9, 14, 7, low=(6, 4),
    )  # fmt: skip
    # Crown plates, lapped back from the forehead
    for i, (y0, y1) in enumerate([(-62, 6), (-4, 58), (48, 112)]):
        roof = lambda a, b, i=i: skull(mirror, a, b, 7 + 5.0 * (b - (y0 + y1) / 2) / 40)  # noqa: B023, E731
        w0, w1 = [(58, 74), (76, 78), (78, 62)][i]
        shell([(13, y0), (w0 * 0.8, y0 - 3), (w0, y0 + 10), (w1 + 3, y1 - 12), (w1 - 10, y1 + 4), (13, y1 + 8)], roof, 13, "ablator", W((0, 20, -20)), 7, 3, None, weights={"Scanner": 1}, step=6)
        f.world_bolt(roof, w0 * 0.80, y0 + 18, 13, 3.8, W((0, 20, -20)))
    # Cheek: the plate under the arch, in to the corner of the lip
    def jowl(a, b):
        t = np.clip((-a - 40) / 92.0, 0, 1.2)
        x = 121 - 40 * t**2.0 - 0.10 * (-40 - b)
        p = np.stack([x, a + 0 * b, b + 0 * a], -1)
        k = np.array(mirror)
        return p @ k[:3, :3].T + k[:3, 3]

    shell([(-132, -50), (-108, -42), (-58, -36), (-20, -34), (-16, -54), (-52, -72), (-84, -92), (-124, -94), (-134, -78)], jowl, 10, "ablator", W((0, -60, -60)), 6, 2.6, None, weights={"Scanner": 1}, step=5)
    for a, b in [(-32, -45), (-116, -56), (-112, -84)]:
        f.world_bolt(jowl, a, b, 10, 3.2, W((0, -60, -60)))
    # Ear: small, flat to the skull
    p, n = V((104, 50, 4)), V((0.95, -0.22, 0.10)).normalized()
    turned(p, n, [(0, 33), (20, 36), (27, 37), (29, 34), (29, 28), (15, 23), (15, 0.5)], "slate", 1.4, 36)
    turned(p + n * 14, n, [(0, 16), (8, 16), (10, 13), (10, 0.5)], "joint", 1.2, 24)
    if f.hi:
        u, v, _ = f.basis(n)
        for i in range(3):
            box(p + n * 25 + v * (8 - 8 * i), (4, 22, 3), "void", 0.6)
    # Back of the skull
    dome = cap((0, 24, 4), (108, 130, 98), (0.55, 0.8, 0.0), Z, mirror)
    shell([(-62, 22), (0, 40), (54, 34), (74, -10), (60, -58), (0, -74), (-58, -50)], dome, 14, "ablator", W((0, 20, 0)), 8, 3, lambda q: bricks(q, 46, 34, 0.1), 2.6, weights={"Scanner": 1})
    jaw(s)


def jaw(s):
    drop = shift(*JAW_AT) @ rot(JAW_OPEN, "X") @ shift(*-JAW_AT)
    frame = HEAD @ drop @ Matrix.Diagonal((s, 1, 1, 1))
    J = lambda *p: frame @ V(p)  # noqa: E731
    hold("Scanner", HEAD @ Matrix.Diagonal((s, 1, 1, 1)))
    wire = [(0, "Scanner"), (0.35, "Scanner"), (1, "Jaw")]
    down = (0, 1, 0)
    # The bite: three stub muscles from the arch to the corner of the jaw
    for (x0, y0, x1, y1, z1), r in [((102, -78, 84, -90, -140), 14), ((105, -50, 91, -58, -145), 17), ((105, -18, 95, -26, -140), 16)]:
        a, b = W((x0, y0, -34)), J(x1, y1, z1)
        mid = (a + b) / 2 + (W((1, 0, 0)) - W((0, 0, 0))) * 5
        muscle([a, mid, b], r * 1.06, (r * 0.62, r * 0.62), 26, W((1, 0, 0)) - W((0, 0, 0)), 0.86, 0.5, 0.7, 0.2, wire, seg=14, low=(6, 3))
        d = (b - a).normalized()
        ferrule(a - d * 4, a + d * 13, r * 0.78, "Scanner")
        ferrule(b + d * 4, b - d * 13, r * 0.78, "Jaw")
    hold("Jaw", frame)
    hinge((104, 34, -40), X, 18, "slate", 0.6)
    beam((101, 32, -42), (92, -10, -130), 14, 46, "slate", 3, 6, X)
    beam((92, 0, -138), (72, -118, -158), 20, 46, "slate", 3, 7, X)
    flank([(-28, -122), (6, -104), (22, -122), (4, -158), (-44, -168), (-52, -142)], 106, 14, "ablator", 3)
    bolt((106, -14, -134), X, 5.5)
    if s < 0:
        return
    rows = []
    for t in np.linspace(-100, 100, 27 if f.hi else 9):
        c = gum(t, 1.0) + V((0, 0, -160))
        o = (c - V((0, -96, -160))).normalized()
        rows.append([c + o * a + Z * b for a, b in [(-13, 17), (5, 17), (8, 4), (3, -22), (-6, -30), (-17, -20)]])
    skin(rows, "slate", 2.5)
    # Chin: slopes away under the mouth, no point to it
    global base_head
    base_head = frame
    from shapely.geometry import LineString
    from shapely.ops import split as cut

    def seams(poly):
        pieces = [poly]
        for line in ([(30, -100), (22, -240)], [(-30, -100), (-22, -240)]):
            pieces = [q for p in pieces for q in cut(p, LineString(line)).geoms]
        return pieces

    chin = muzzle(80.0, 0.97, -0.42)
    shell([(-98, -148), (0, -146), (98, -148), (104, -168), (62, -192), (24, -206), (-24, -206), (-62, -192), (-104, -168)], chin, 13, "ablator", J(0, -80, -170), 7, 3.4, seams, 2.6, step=5)
    for a in (-46, 46, -10, 10):
        f.world_bolt(chin, a, -166, 14, 3.6, J(0, -80, -170))
    base_head = HEAD
    tube([gum(t, 0.93) + V((0, 0, -140)) for t in np.linspace(-116, 116, 44 if f.hi else 11)], 7.5, "steel", 12)
    oval([(-172, 0, -88, 48, 66), (-140, 0, -92, 54, 70)], "void", 20)
    for q in (-1, 1):
        block(q * 6.5, -138, 1, 14, 17, k=0.93)
        block(q * 19, -138, 1, 13, 16, k=0.93)
        fang(gum(q * 30.5, 0.95) + V((0, -1, -140)), (q * 0.04, -0.03, 1), 34, 8.8, 3)
        for t, w in [(47, 14), (61, 14), (77, 15), (94, 16), (110, 16)]:
            block(q * t, -138, 1, w, 11, k=0.93)


# ------------------------------------------------------------------ arm


def arm(s, tag):
    up, fore, hand = "Biceps" + tag, "Forearm" + tag, "Claw" + tag
    mantle, chest = "Mantle" + tag, "Thorax"
    U, F = lambda *p: UPPER @ V(p), lambda *p: FORE @ V(p)  # noqa: E731
    # Shoulder: a ball in a race
    hold(mantle)
    cyl(SHO - V((150, 6, -2)), SHO - V((30, 0, 0)), 84, "void", 3)
    for k in range(3):
        disk(SHO - V((112 - 30 * k, 4, 0)), X, 94, 17, "steel" if k % 2 else "joint", 2)
    hold(up)
    disk(SHO - V((26, 0, 0)), X, 78, 52, "joint", 5)
    # Bones
    hold(up, UPPER)
    cyl((0, 6, -30), (0, 8, -580), 27, "steel", 2)
    for z in (-250, -330, -410):
        cyl((0, 7, z), (0, 7, z - 26), 33, "joint", 2)
    hold(fore, FORE)
    cyl((22, 4, -20), (24, 4, -615), 19, "steel", 2)
    cyl((-24, 10, -20), (-24, 6, -615), 19, "steel", 2)
    # Deltoid: three heads into one strap
    hold(mantle)
    fan(
        [V((304, -112, 2046)), V((352, -40, 2094)), V((372, 34, 2100)), V((346, 118, 2070)), V((290, 172, 2006))],
        [V((434, -124, 1916)), V((520, -62, 1938)), V((548, 24, 1940)), V((520, 114, 1916)), V((430, 158, 1868))],
        [U(28, -56, -292), U(48, -36, -304), U(58, -10, -310), U(56, 18, -308), U(44, 42, -298)],
        92, SHO, [(0, mantle), (0.25, mantle), (0.7, up), (1, up)], 6, 24, 7, low=(7, 6),
    )  # fmt: skip
    # Biceps, two heads, one bright tendon each across the elbow
    hold(up, UPPER)
    flex = [(0, up), (0.80, up), (1, fore)]
    for x, r, lift in [(30, 47, 0), (-30, 50, 4)]:
        muscle([U(x * 0.6, -64, -120), U(x * 1.05, -88 - lift, -300), U(x * 0.7, -62, -482)], r, (15, 15), 44, UPPER.to_3x3() @ X, 1.0, 0.52, 1.15, 0.6)
        ferrule(U(x * 0.7, -62, -478), U(x * 0.62, -56, -516), 15, up)
    tendon([U(18, -56, -512), U(12, -58, -570), F(10, -38, -46), F(18, -22, -96)], 10, flex)
    tendon([U(-18, -56, -512), U(-14, -58, -570), F(-14, -38, -46), F(-20, -22, -96)], 10, flex)
    # Under it, brachialis
    muscle([U(58, -10, -210), U(66, -28, -370), U(40, -26, -520), F(26, -14, -60)], 34, (12, 10), 26, UPPER.to_3x3() @ X, 0.9, 0.45, w=flex, low=(7, 5))
    muscle([U(-54, -4, -210), U(-60, -18, -360), U(-38, -20, -520), F(-26, -12, -60)], 30, (12, 10), 24, UPPER.to_3x3() @ X, 0.9, 0.45, w=flex, low=(6, 5))
    # Triceps: three heads on to the point of the elbow
    for x, y, r, top in [(48, 62, 49, -110), (-40, 68, 53, -70), (6, 92, 40, -190)]:
        muscle([U(x * 0.8, y * 0.72, top), U(x * 1.1, y * 1.12, -290), U(x * 0.55, y * 0.86, -496)], r, (15, 14), 44, UPPER.to_3x3() @ X, 1.05, 0.46, 1.1, 0.5)
        ferrule(U(x * 0.55, y * 0.86, -492), U(x * 0.42, y * 0.84, -528), 14, up)
        tendon([U(x * 0.42, y * 0.84, -524), U(x * 0.3, 80, -580), F(x * 0.25, 72, -18)], 9, [(0, up), (0.6, up), (1, fore)])
    # The spring that throws the punch
    coil((98, 54, -150), (88, 60, -512), 22, 15, 5.4)
    beam((50, 40, -150), (98, 54, -150), 30, 26, "steel", 3, 5, Z)
    beam((40, 44, -512), (88, 60, -512), 30, 26, "steel", 3, 5, Z)
    # Elbow
    for j in (-1, 1):
        hold(up, FORE)
        hinge((j * 66, 10, 0), j * X, 56, "slate")
        flank([(-34, 96), (42, 96), (52, 20), (30, -34), (-22, -34), (-46, 20)], j * 60, j * 14, "slate", 4)
    cyl((-70, 10, 0), (70, 10, 0), 45, "joint", 3)
    hold(fore, FORE)
    knob = cap((0, 22, -14), (60, 70, 78), (0, 1, 0.05), Z, FORE)
    shell([(-34, 66), (34, 66), (50, 10), (34, -66), (0, -92), (-34, -66), (-50, 10)], knob, 19, "ablator", FORE @ V((0, 0, -10)), 9, 4, chevrons, 3.0, weights={fore: 1})
    for a, b in [(-28, 42), (28, 42), (0, -70)]:
        f.world_bolt(knob, a, b, 20, 5.5, FORE @ V((0, 0, -10)))
    # Forearm: bellies by the elbow, all tendon at the wrist
    ax = FORE.to_3x3() @ X
    for x, y, r, m, n in [(46, -44, 47, 0.30, 42), (-48, -34, 50, 0.28, 44), (-34, 54, 49, 0.27, 44), (36, 52, 42, 0.27, 38)]:
        end = [F(x * 0.66, y * 0.64, -430), F(x * 0.58, y * 0.52, -470)]
        muscle([F(x * 0.7, y * 0.6, 18), F(x * 1.12, y * 1.16, -130), F(x * 0.92, y * 0.92, -290), end[0]], r, (20, 12), n, ax, 1.05, m, 1.05, 0.5)
        ferrule(end[0], end[1], 12.5, fore)
        for q in (-7, 7):
            tendon([F(x * 0.58 + q, y * 0.52, -466), F(x * 0.52 + q, y * 0.46, -556), HAND @ V((x * 0.7 + q, y * 0.46, -34))], 6.5, [(0, fore), (0.7, fore), (1, hand)], 6)
    hold(fore, FORE)
    ram((-80, 14, -92), (-54, 12, -552), 16)
    beam((-30, 12, -92), (-80, 14, -92), 24, 22, "steel", 3, 4, Z)
    beam((-24, 12, -552), (-58, 12, -552), 22, 20, "steel", 3, 4, Z)
    gauntlet(s, tag)
    pauldron(s, tag)
    # Upper arm guard, tiled, leaving both muscle groups bare
    side_plate = wrap(UPPER, [(-180, 128, 104), (-330, 122, 104), (-500, 92, 84)])
    shell([(108, -262), (186, -250), (212, -300), (204, -420), (168, -468), (124, -440), (102, -330)], side_plate, 20, "ablator", U(0, 0, -340), 10, 3, lambda q: hexes(q, 50, pi / 6), 2.8, weights={up: 1})
    the_hand(s, tag)


def pauldron(s, tag):
    mantle, up = "Mantle" + tag, "Biceps" + tag
    c = SHO + V((8, 2, 2))
    share = {mantle: 0.62, up: 0.38}
    hold(share)
    lame = cap(c, (176, 166, 150), (0.93, -0.06, 0.22))
    shell([(-150, 60), (-60, 86), (70, 86), (156, 54), (150, -22), (84, -84), (0, -112), (-84, -86), (-148, -26)], lame, 20, "ablator", c, 16, 3.5, lambda q: bricks(q, 84, 54, 0.0), 3.0, weights=share)
    top = cap(c, (190, 182, 166), (0.52, -0.05, 0.85), (-0.85, 0, 0.52))
    shell([(-158, -58), (-168, 34), (-112, 110), (0, 134), (112, 112), (170, 34), (160, -60), (92, -112), (0, -124), (-92, -112)], top, 24, "stripe" if s > 0 else "shoulder", c, 18, 4, lambda q: hexes(q, 62, 0.0), 3.0, weights=share)
    for a, b in [(-128, -20), (128, -20), (0, 104)]:
        f.world_bolt(top, a, b, 25, 7, c)


def gauntlet(s, tag):
    fore = "Forearm" + tag
    ref = FORE @ V((0, 0, -300))
    long = wrap(FORE, [(-20, 104, 104), (-120, 117, 114), (-240, 112, 108), (-420, 88, 86), (-600, 72, 68)])
    shell([(-66, -76), (40, -46), (150, -60), (232, -110), (236, -240), (190, -306), (60, -322), (-50, -296), (-86, -190)], long, 24, "vambrace" if s > 0 else "ablator", ref, 14, 4, lambda q: hexes(q, 58, pi / 6), 3.0, weights={fore: 1})
    lower = wrap(FORE, [(-280, 102, 98), (-440, 84, 80), (-600, 72, 68)])
    shell([(-60, -300), (62, -328), (186, -304), (212, -350), (196, -536), (150, -588), (30, -598), (-64, -566), (-82, -400)], lower, 20, "ablator", ref, 12, 3.5, lambda q: hexes(q, 50, 0.0), 2.8, weights={fore: 1})
    # A steel keel on the leading edge: what it blocks with
    hold(fore, FORE)
    for z0, z1, r0, r1 in [(-96, -196, 146, 146), (-206, -296, 145, 136), (-336, -446, 118, 104), (-458, -566, 103, 93)]:
        t = radians(62)
        d = V((sin(t), -cos(t), 0))
        beam(d * (r0 - 8) + Z * z0, d * (r1 - 8) + Z * z1, 34, 24, "slate", 5, 8, d)
    for z, r in [(-604, 61), (-619, 57), (-634, 61)]:
        ring((0, 3, z), -Z, r, 36, 13, "steel" if z != -619 else "joint", 2.5, 40)


# ------------------------------------------------------------------ hand


def finger_frames(name):
    x, z, bones, w, splay = FINGERS[name]
    m = HAND @ shift(x, -8, z) @ rot(-splay, "Y") @ rot(9, "X")
    out = [m]
    for length, bend in [(bones[0], 21), (bones[1], 17)]:
        m = m @ shift(0, 0, -length) @ rot(bend, "X")
        out.append(m)
    return out


def thumb_frames():
    m = HAND @ shift(-78, 22, -46) @ rot(40, "Y") @ rot(4, "X") @ rot(38, "Z")
    return m, m @ shift(0, 0, -86) @ rot(20, "X")


def phalanx(bone, m, length, w, kind, tag):
    """-Y is the back of the finger: that's what it walks on."""
    hold(bone, m)
    cyl((-w * 0.50, 0, 0), (w * 0.50, 0, 0), w * 0.46, "steel", 2, 24)
    for j in (-1, 1) if f.hi else ():
        disk((j * w * 0.48, 0, 0), j * X, w * 0.34, 5, "joint", 1, 20)
        if f.hi:
            disk((j * (w * 0.48 + 5), 0, 0), j * X, w * 0.17, 2, "nickel", 0.6, 6)
    if kind == "tip":
        # A blunt hook, thick enough to punch through a door and not break
        rows = [(-w * 0.34, 0, 0.94, 0.86), (-length * 0.45, 1, 0.86, 0.82), (-length * 0.78, 6, 0.62, 0.62), (-length, 14, 0.30, 0.34), (-length * 1.12, 21, 0.09, 0.12)]
        skin([[(i, y + j, z) for i, j in f.outline(w * a, w * b, w * 0.2 * a)] for z, y, a, b in rows], "slate", 2.2)
        loft([(-length * 0.20, 0, -w * 0.40, w * 0.70, 10, 3), (-length * 0.80, 0, -w * 0.24, w * 0.46, 10, 3)], "hoof", 2)
        return
    beam((0, 1, -w * 0.3), (0, 1, -length + w * 0.3), w * 0.60, w * 0.60, "joint", 2, 5, X)
    if kind == "walk":
        loft([(-w * 0.40, 0, -w * 0.40, w * 0.96, w * 0.50, 7), (-length * 0.5, 0, -w * 0.52, w * 1.04, w * 0.56, 8), (-length + w * 0.38, 0, -w * 0.38, w * 0.90, w * 0.48, 7)], "hoof", 3)
        if f.hi:
            for i in range(3):
                box((0, -w * 0.80, -length * (0.36 + 0.14 * i)), (w * 0.72, 4, 3), "void", 0.8)
    else:
        loft([(-w * 0.42, 0, -w * 0.34, w * 0.88, w * 0.46, 8), (-length * 0.45, 0, -w * 0.44, w * 0.96, w * 0.52, 9), (-length + w * 0.42, 0, -w * 0.34, w * 0.82, w * 0.44, 7)], "ablator", 3)
        bolt((0, -w * 0.70, -length * 0.45), -Y, 4.5)
    loft([(-w * 0.42, 0, w * 0.32, w * 0.70, w * 0.26, 5), (-length + w * 0.42, 0, w * 0.30, w * 0.64, w * 0.24, 5)], "rubber", 3)


def the_hand(s, tag):
    hand = "Claw" + tag
    H = lambda *p: HAND @ V(p)  # noqa: E731
    hold(hand, HAND)
    cyl((-44, 2, 0), (44, 2, 0), 36, "joint", 3)
    for j in (-1, 1):
        hinge((j * 46, 2, 0), j * X, 33, "slate", 0.7)
    # Palm
    skin([[(x + i, y + j, z) for i, j in f.outline(w, d, c)] for z, x, y, w, d, c in [(-18, 0, 4, 104, 58, 14), (-62, -2, 4, 160, 70, 18), (-112, 0, 0, 176, 66, 16), (-134, 2, -4, 172, 50, 12)]], "joint", 4)
    for x, w in [(-46, 66), (44, 74)]:
        box((x, 38, -92), (w, 22, 66), "rubber", 6, rot(4, "X"), 12)
    box((0, 36, -44), (98, 20, 34), "rubber", 6, IDENTITY, 10)
    # Back of the hand: plate at the wrist, then the cords run bare to the knuckles
    back = lambda x, z: -44 - 0.05 * (z + 60) + 0.0011 * x * x  # noqa: E731
    plate([(-46, -14), (46, -14), (72, -46), (62, -86), (0, -98), (-62, -86), (-72, -46)], lambda x, z: back(x, z) - 6, 26, "ablator", 5)
    plate([(-30, -26), (30, -26), (44, -48), (36, -72), (-36, -72), (-44, -48)], lambda x, z: back(x, z) - 11, 12, "slate", 3)
    for q in (-1, 1):
        bolt((q * 52, back(52, -52) - 7, -52), -Y, 5)
    for name, (x, z, bones, w, splay) in FINGERS.items():
        frames = finger_frames(name)
        n = [f"{name}{i}{tag}" for i in (1, 2, 3)]
        phalanx(n[0], frames[0], bones[0], w, "first", tag)
        phalanx(n[1], frames[1], bones[1], w * 0.96, "walk", tag)
        phalanx(n[2], frames[2], bones[2], w * 0.86, "tip", tag)
        # Knuckle: a boss of worn steel, the thing you see coming
        hold(n[0], frames[0])
        skin([[(i, y + j, zz) for i, j in f.outline(w * a, w * b, w * 0.26 * a)] for zz, y, a, b in [(w * 0.52, -w * 0.18, 0.72, 0.60), (w * 0.18, -w * 0.32, 1.0, 0.86), (-w * 0.20, -w * 0.34, 1.0, 0.86), (-w * 0.46, -w * 0.20, 0.78, 0.62)]], "hoof", 3.5)
        # Extensor, from under the plate, over the knuckle
        tendon([H(x * 0.62, -42, -84), H(x * 0.92, -44, -108), frames[0] @ V((0, -w * 0.74, 6)), frames[0] @ V((0, -w * 0.62, -bones[0] * 0.55)), frames[1] @ V((0, -w * 0.52, 8))], 5.2, [(0, hand), (0.35, hand), (0.7, n[0]), (1, n[0])], 6)
        if f.hi:
            for q in (-1, 1):
                for i in (0, 1):
                    a, b = frames[i], frames[i + 1]
                    tendon([a @ V((q * w * 0.43, w * 0.12, -10)), a @ V((q * w * 0.40, w * 0.16, -bones[i] * 0.5)), b @ V((q * w * 0.40, w * 0.14, 6))], 3.0, n[i], 5)
    a, b = thumb_frames()
    phalanx("Thumb1" + tag, a, 86, 46, "first", tag)
    phalanx("Thumb2" + tag, b, 60, 43, "tip", tag)
    muscle([H(-40, 30, -40), H(-76, 40, -66), a @ V((0, 16, -52))], 25, (12, 9), 22, HAND.to_3x3() @ X, 1.0, 0.4, w=[(0, hand), (0.4, hand), (1, "Thumb1" + tag)], seg=16, low=(6, 3))


# ------------------------------------------------------------------ hips and leg


def pelvis():
    hold("Pelvis")
    oval([(870, 0, 60, 70, 74), (930, 0, 60, 118, 96), (1000, 0, 62, 128, 100), (1070, 0, 66, 104, 88), (1100, 0, 72, 80, 74)], "joint", 28)
    plate([(-62, 1090), (62, 1090), (74, 1030), (48, 930), (22, 872), (-22, 872), (-48, 930), (-74, 1030)], lambda x, z: -62 - 0.10 * (z - 960) + 0.004 * x * x, 60, "ablator", 6)
    plate([(-34, 1062), (34, 1062), (40, 1026), (18, 978), (-18, 978), (-40, 1026)], lambda x, z: -68 - 0.10 * (z - 960), 20, "slate", 4)
    for i in range(3):
        box((0, -78, 1010 + 15 * i), (38, 8, 6), "void", 1.2)
    # Root of the tail
    a, b = V(TAIL[0]), V(TAIL[1])
    d = (b - a).normalized()
    cyl(a - d * 90, a - d * 6, 74, "joint", 4)
    ring(a - d * 26, d, 84, 58, 26, "steel", 4, 40)


def chevrons(poly):
    """A cap in three lapped pieces."""
    from shapely.geometry import Polygon

    out, edges = [], [90, 26, -30, -110]
    for top, low in zip(edges, edges[1:], strict=False):
        out.append(Polygon([(-90, top + 26), (0, top - 10), (90, top + 26), (90, low + 26), (0, low - 10), (-90, low + 26)]))
    return out


def leg(s, tag):
    th, sh, ft = "Thigh" + tag, "Shin" + tag, "Spring" + tag
    T, S = lambda *p: THIGH @ V(p), lambda *p: SHIN @ V(p)  # noqa: E731
    hold("Pelvis")
    disk(HIP - V((56, 0, 0)), X, 80, 40, "joint", 4)
    hold(th)
    disk(HIP - V((18, 0, 0)), X, 72, 50, "steel", 5)
    hold(th, THIGH)
    cyl((0, 0, -20), (0, 0, -420), 25, "steel", 2)
    hold(sh, SHIN)
    cyl((0, -14, -10), (0, -4, -385), 21, "steel", 2)
    # Buttock and hip
    hold("Pelvis")
    fan(
        [V((40, 168, 1070)), V((96, 150, 1096)), V((146, 90, 1100)), V((158, 20, 1086)), V((138, -36, 1062))],
        [V((112, 214, 962)), V((190, 178, 990)), V((236, 92, 1006)), V((238, 4, 994)), V((206, -58, 972))],
        [T(12, 70, -190), T(36, 58, -196), T(56, 34, -200), T(66, 4, -202), T(58, -26, -196)],
        86, V((80, 50, 980)), [(0, "Pelvis"), (0.3, "Pelvis"), (1, th)], 6, 26, 7, low=(7, 5),
    )  # fmt: skip
    ax = THIGH.to_3x3() @ X
    # Thigh: four in front into the kneecap, two behind
    for x, y, r, m in [(50, -46, 57, 0.44), (-46, -44, 53, 0.52), (4, -80, 47, 0.42)]:
        muscle([T(x * 0.72, y * 0.6, -26), T(x * 1.12, y * 1.12, -176), T(x * 0.62, y * 0.98, -340)], r, (18, 14), 48, ax, 1.0, m, 1.05, 0.5, th)
        ferrule(T(x * 0.62, y * 0.98, -336), T(x * 0.5, y * 0.94, -368), 14, th)
        tendon([T(x * 0.5, y * 0.94, -364), T(x * 0.36, -74, -410), S(x * 0.3, -76, -18)], 8.5, [(0, th), (0.6, th), (1, sh)])
    for x, y, r in [(38, 58, 49), (-34, 62, 52)]:
        muscle([T(x * 0.7, y * 0.7, -20), T(x * 1.1, y * 1.10, -176), T(x * 1.0, y * 0.86, -340)], r, (18, 13), 44, ax, 1.0, 0.48, 1.05, 0.5, th)
        ferrule(T(x, y * 0.86, -336), T(x * 1.04, y * 0.82, -368), 13, th)
        tendon([T(x * 1.04, y * 0.82, -364), T(x * 1.2, 44, -420), S(x * 0.9, 30, -52)], 8, [(0, th), (0.6, th), (1, sh)])
    outer = wrap(THIGH, [(-20, 112, 118), (-150, 124, 126), (-270, 108, 114), (-390, 84, 92)])
    shell([(76, -30), (160, -24), (232, -70), (228, -200), (180, -300), (128, -334), (72, -296), (48, -160)], outer, 22, "thigh" if s > 0 else "ablator", T(0, 0, -200), 14, 4, lambda q: hexes(q, 58, 0.0), 3.0, weights={th: 1})
    # Knee
    for j in (-1, 1):
        hold(th, SHIN)
        hinge((j * 56, -8, 0), j * X, 50, "slate", 0.9)
    cyl((-58, -8, 0), (58, -8, 0), 42, "joint", 3)
    hold(sh, SHIN)
    knee = cap((0, -14, 2), (66, 82, 84), (0, -1, 0.06), Z, SHIN)
    shell([(-40, 62), (40, 62), (60, 16), (44, -56), (0, -88), (-44, -56), (-60, 16)], knee, 20, "ablator", S(0, 0, 0), 9, 4, chevrons, 3.0, weights={sh: 1})
    for a, b in [(-34, 40), (34, 40), (0, -66)]:
        f.world_bolt(knee, a, b, 21, 6, S(0, 0, 0))
    # Calf, and the cord of the heel
    ax = SHIN.to_3x3() @ X
    heel = FOOT @ V((0, 74, 58))
    for x in (30, -30):
        muscle([S(x * 0.9, 28, 0), S(x * 1.2, 76, -102), S(x * 0.5, 60, -232)], 49, (16, 13), 44, ax, 0.92, 0.42, 1.1, 0.4, sh)
        ferrule(S(x * 0.5, 60, -228), S(x * 0.34, 60, -260), 13.5, sh)
        tendon([S(x * 0.34, 60, -256), S(x * 0.3, 62, -330), heel + V((x * 0.3, 0, 0))], 10.5, [(0, sh), (0.7, sh), (1, ft)])
    muscle([S(46, -8, -36), S(54, -18, -140), S(34, -14, -270)], 27, (11, 8), 30, ax, 0.85, 0.36, w=sh, low=(6, 4))
    muscle([S(-44, -4, -36), S(-50, -10, -140), S(-32, -8, -270)], 25, (11, 8), 28, ax, 0.85, 0.36, w=sh, low=(6, 4))
    for x in (34, -32):
        tendon([S(x, -12, -266), S(x * 0.9, -14, -340), FOOT @ V((x * 0.8, -70, 78))], 6.5, [(0, sh), (0.6, sh), (1, ft)], 6)
    front = wrap(SHIN, [(-40, 66, 66), (-150, 62, 60), (-270, 52, 50), (-380, 50, 48)])
    shell([(-52, -66), (0, -92), (52, -66), (70, -124), (56, -262), (34, -342), (-34, -342), (-56, -262), (-70, -124)], front, 21, "ablator", S(0, 0, -200), 10, 4, lambda q: bricks(q, 72, 58, 0.0), 3.0, weights={sh: 1})
    hold(sh, SHIN)
    coil((72, 36, -80), (60, 38, -336), 16, 11, 4.4)
    beam((26, 16, -80), (72, 36, -80), 24, 20, "steel", 3, 4, Z)
    beam((22, 16, -336), (60, 38, -336), 24, 20, "steel", 3, 4, Z)
    the_foot(s, tag)


def the_foot(s, tag):
    """An ape's: a heel, a long sole, four toes and a thumb."""
    ft, toe, hal = "Spring" + tag, "Toe" + tag, "Hallux" + tag
    hold(ft, FOOT)
    for j in (-1, 1):
        hinge((j * 46, 0, 118), j * X, 38, "slate", 0.8)
    cyl((-48, 0, 118), (48, 0, 118), 33, "joint", 3)
    skin([[(i, y, z + j) for i, j in f.outline(w, h, c)] for y, z, w, h, c in [(98, 40, 62, 60, 16), (56, 50, 82, 84, 18), (-10, 62, 92, 92, 18), (-80, 46, 110, 62, 14), (-150, 32, 118, 44, 12)]], "joint", 4)
    loft([(0, 0, 60, 70, 84, 18), (16, 0, 60, 74, 88, 18)], "rubber", 3)
    loft([(0, 4, -104, 116, 104, 18), (14, 4, -104, 122, 110, 18)], "rubber", 3)
    flank([(50, 96), (106, 66), (112, 26), (84, 14), (40, 40)], 34, 68, "slate", 5)
    plate_top = [(-44, -30), (44, -30), (54, -86), (46, -140), (-46, -140), (-54, -86)]
    skin([[(x, y, 88 + 0.36 * (y + 30) - 0.004 * x * x + h) for x, y in plate_top] for h in (-10, 12)], "ablator", 4)
    for i in range(4):
        x = -45 + 31 * i
        long = (76, 82, 78, 66)[i]
        m = FOOT @ shift(x, -158, 28) @ rot((3, 1, -2, -6)[i], "Z") @ rot(-90, "X")
        # -Z now runs forward along the toe, -Y is up... turn it over
        m = FOOT @ shift(x, -158, 30) @ rot((-3, -1, 2, 6)[i], "Z") @ Matrix(((1, 0, 0, 0), (0, 0, 1, 0), (0, -1, 0, 0), (0, 0, 0, 1)))
        phalanx(toe, m @ rot(-9, "X"), long * 0.62, 29, "first", tag)
        phalanx(toe, m @ rot(-9, "X") @ shift(0, 0, -long * 0.62) @ rot(-16, "X"), long * 0.56, 27, "tip", tag)
        tendon([FOOT @ V((x * 0.6, -118, 72)), FOOT @ V((x * 0.9, -146, 62)), m @ V((0, -20, -16))], 4.4, [(0, ft), (0.5, ft), (1, toe)], 6)
    m = FOOT @ shift(-52, -66, 36) @ rot(-46, "Z") @ Matrix(((1, 0, 0, 0), (0, 0, 1, 0), (0, -1, 0, 0), (0, 0, 0, 1)))
    phalanx(hal, m @ rot(-10, "X"), 74, 37, "first", tag)
    phalanx(hal, m @ rot(-10, "X") @ shift(0, 0, -74) @ rot(-14, "X"), 52, 35, "tip", tag)


# ------------------------------------------------------------------ tail


def tail():
    """Counterweight in the charge, third hand in the fight."""
    for i in range(len(TAIL) - 1):
        joint(f"Tail{i + 1}", TAIL[i], f"Tail{i}" if i else "Pelvis")
    n = len(TAIL) - 1
    path = spline(TAIL, 200)
    where = lambda t: V(path[min(200, max(0, round(t * 200)))])  # noqa: E731
    count = 30 if f.hi else 14
    for k in range(count):
        t0, t1 = k / count, (k + 0.62) / count
        a, b = where(t0), where(t1)
        r = 38 - 21 * t0
        d = (b - a).normalized()
        up = X.cross(d).normalized() * -1
        if up.z < 0:
            up = -up
        hold(f"Tail{min(n, int(t0 * n) + 1)}")
        if f.hi:
            turned(a, d, [(0, r * 0.74), (4, r), ((b - a).length - 4, r * 0.96), ((b - a).length, r * 0.7)], "slate" if k % 2 else "joint", 1.5, 24)
        # Scute, raked back
        w = r * 0.62
        p = a + up * r * 0.8
        q = [p - d * 4, p + up * r * 0.72 + d * 14, p + up * r * 0.80 + d * ((b - a).length * 1.05 + 10), b + up * r * 0.72 + d * 4]
        skin([[v + X * j * w * c for v, c in zip(q, (1, 0.42, 0.34, 1), strict=True)] for j in (-1, 1)], "ablator", 3)
    if not f.hi:
        ts = np.linspace(0, 1, 19)
        low = [(0, "Pelvis")] + [((i + 0.5) / n, f"Tail{i + 1}") for i in range(n)]
        muscle([where(t) for t in ts], 26, (35, 14), 16, X, 1.0, 0.5, 0.0, w=low, low=(6, 18))
    chain = [(0, "Pelvis")] + [((i + 0.5) / n, f"Tail{i + 1}") for i in range(n)]
    for k in range(6):
        a = k * pi / 3 + pi / 6
        pts = []
        for j in range(10):
            t = j / 9
            p = where(t)
            d = (where(min(1, t + 0.02)) - where(max(0, t - 0.02))).normalized()
            up = X.cross(d).normalized()
            if up.z < 0:
                up = -up
            r = 47 - 26 * t
            pts.append(p + (X * cos(a) + up * sin(a)) * r)
        if sin(a) > 0.9:
            continue
        if f.hi:
            tendon(pts, 9 - 3.5 / 2, chain, 6, 2.0, "chrome" if k % 2 else "joint")
    # Haunches of the tail: it's thrown from here
    for x in (-1, 1):
        for up in (-1, 1):
            muscle([(x * 62, 150, 1040 + 26 * up), (x * 66, 268, 972 + 34 * up), (x * 34, 470, 838 + 22 * up)], 36, (18, 10), 28, Z, 1.0, 0.34, w=[(0, "Pelvis"), (0.3, "Tail1"), (0.75, "Tail2"), (1, "Tail2")], seg=26, low=(6, 4))
    # The grip
    a, b = V(TAIL[-2]), V(TAIL[-1])
    d = (b - a).normalized()
    end = b + d * 6
    hold(f"Tail{n}")
    turned(b - d * 40, d, [(0, 18), (10, 26), (34, 28), (46, 22)], "steel", 2, 28)
    up = X.cross(d).normalized()
    for k in range(3):
        q = 2 * pi * k / 3 + pi / 2
        o = X * cos(q) + up * sin(q)
        name = f"TailGrip{k + 1}"
        joint(name, end + o * 16, f"Tail{n}")
        hold(name)
        rows = []
        for t, out_, w in [(0, 18, 19), (0.3, 42, 18), (0.62, 48, 15), (0.86, 36, 11), (1, 20, 4)]:
            c = end + d * (t * 120 - 8) + o * out_
            side_ = d.cross(o)
            rows.append([c + side_ * i + o * j for i, j in f.outline(w, w * 1.1, w * 0.25)])
        skin(rows, "slate", 2)
        cyl(end + o * 16 - d.cross(o) * 13, end + o * 16 + d.cross(o) * 13, 11, "steel", 1.5, 16)


def body():
    f.side = 1
    core()
    pelvis()
    head()
    tail()
    for s, tag in ((1, ".L"), (-1, ".R")):
        f.side = s
        skeleton(s, tag)
        trunk(s, tag)
        arm(s, tag)
        leg(s, tag)
    f.side = 1
