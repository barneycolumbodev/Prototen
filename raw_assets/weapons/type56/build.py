"""The Type 56 (docs/design.md 5.6c): what the gunmen carry, and what you hold after a Snatch.

Everything is measured in the pixels of one side photo: the left side of an early, milled Type 56 that came back from
Vietnam (an auction house's pictures, mirrored so the muzzle points right; 2.105 px a mm from its 874 mm). Pictures of
the right side and the underside gave the rest. They stay out of the repository.

What the photos say. The receiver is one milled block, 31.8 mm wide, brushed lengthwise, with a long shallow pocket
over the magazine on both sides and flush pins. The lid is thin sheet with two rolled steps running its whole length
and a sloped back. The furniture is one open-grained wood, dented and oiled, between steel ferrules. The front sight's
post stands in a closed ring (only the Chinese guns), and the spike bayonet is hinged under it, folded back. The
magazine is pressed from two halves with long curved ribs. On the right, a big stamped selector and the carrier with
its handle; the left, which the player sees, is stamped with the arsenal's triangle, 五六式 and the number.

From the project root, through tools/blender.sh:
  build.py [--only fp|tp]           bake and export both: assets/weapons/snatched/type56_fp.gltf (the player's) and
                                    assets/weapons/enemy/type56.gltf (an enemy's)
  build.py --maps <dir>             where the baked maps go (kept, so finish.py can run again on its own)
  build.py --preview <dir> [--detail high|low|tp] [--views side,left,eye,rear]     flat materials, no bake (seconds)
"""
import math
import os
import sys

import bpy
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "../../_lib"))
import gunkit as g
import hardsurface as hs
from gunkit import L, MM, X, Z

bpy.ops.wm.read_factory_settings(use_empty=True)


def option(name, default):
    return sys.argv[sys.argv.index(name) + 1] if name in sys.argv else default


OX, OY, PX = 612, 220, 2.105        # the top of the grip; pixels a millimetre
g.frame(OX, OY, PX)
BORE = 155
REAR_V, POST_V = 47.5, 54.0         # the line you aim along: over the notch, down to the post (the .tres follows it)
FP_SHIFT = (-.054, 0, -.0472)       # the player's arms hold it here
SIDES = (-1, 1)
RECEIVER = 15.9                     # half widths, mm
LID = 15.5

g.kinds({
    "Receiver": ((.17, .17, .175), .38, 1), "Lid": ((.17, .17, .175), .3, 1), "Steel": ((.12, .115, .11), .42, 1),
    "Pin": ((.3, .29, .28), .32, 1), "Carrier": ((.42, .41, .39), .28, 1), "Spike": ((.55, .55, .55), .2, 1),
    "Magazine": ((.03, .032, .036), .4, .9), "Wood": ((.2, .1, .035), .5, 0), "GripWood": ((.17, .07, .025), .45, 0),
    "Stamp": ((.3, .3, .3), .5, 1), "Dark": ((.004, .004, .004), .9, 0),
})


def cutbox(u0, v0, u1, v1, y0, y1, r=0.):
    return g.solid(g.corners(u0, v0, u1, v1, r) if r else [(u0, v0), (u1, v0), (u1, v1), (u0, v1)], y1 - y0, (y0 + y1) / 2)


# ---------------------------------------------------------------- receiver and lid
def receiver():
    ob = g.slab([(528, 136), (535, 137), (537, 140.5), (945, 141.5), (949, 137), (951, 129), (956, 125.5), (1040, 125),
                 (1040, 104), (1080, 104), (1082, 106), (1084, 207), (846, 215.5), (840, 217), (836, 221), (795, 221),
                 (788, 217), (735, 217.5), (540, 224), (535, 200)], RECEIVER * 2, "Receiver", .5)
    # Open on the right where the carrier runs, and the pocket milled over the magazine on both sides.
    hs.cut(ob, cutbox(862, 95, 1040.5, 136.5, -30, -3))
    for s, pts in ((1, [(897, 172), (900, 167), (906, 165.5), (1056, 160.5), (1066, 163), (1071, 171), (1071, 192), (1067, 200),
                        (1059, 202), (906, 205.5), (899, 203), (897, 196)]),
                   (-1, [(904, 172), (908, 166), (915, 164), (1062, 159.5), (1070, 162), (1074, 169), (1074, 192), (1070, 199),
                         (1062, 201.5), (913, 205.5), (906, 203), (904, 197)])):
        hs.cut(ob, g.pocket(pts, s * RECEIVER, 2.8, 2.2))
    if not g.tp():      # hollow behind, where the stock goes in: the stock is out of sight while you aim
        hs.cut(ob, g.solid([(500, 146), (566, 146), (566, 214), (500, 216)], 24.5))
    # Flush pins: bright, barely proud.
    for u, v, r in ((661, 165, 4.6), (710, 208, 8.4), (793, 194, 8.4), (824, 202, 8.4)):
        g.pin(u, v, r, RECEIVER, .5, "Pin", .3, 24)
    for u, v, r in ((712, 210, 5.4), (752, 206, 4.2), (795, 195, 5.4), (826, 202, 5)):
        g.pin(u, v, r, -RECEIVER, .5, "Pin", .3, 20)
    if g.high():
        stamp()
        for v in (180.5, 204):      # where the selector clicks in
            g.pressed([(848, v, 862, v)], 2.2, .45, -RECEIVER, "Receiver", .8)
        g.lettering("L", 890, 179, 8, -RECEIVER)
        g.lettering("D", 890, 200, 8, -RECEIVER)


def stamp():
    """The left side's marks, struck by hand: the arsenal's triangle, 'type 56', the number."""
    y, h, t = RECEIVER + .025, .05, .9
    g.wire([(X(u), y * MM, Z(v)) for u, v in ((1050, 141.5), (1068, 141.5), (1059, 127))], .22, "Stamp", True)
    stroke = lambda pts: g.strip(pts, t / PX, h, "Stamp", 0, y)
    # u runs towards the muzzle and is read from the left: mirrored.
    glyphs = (                                          # 五, 六, 式 on a 10 x 11 grid
        [[(1, 1), (9, 1)], [(5, 1), (3.6, 10)], [(2, 5), (7.4, 5), (6.8, 10)], [(.5, 10), (9.5, 10)]],
        [[(4.6, .3), (5.6, 2)], [(.5, 4), (9.5, 4)], [(4, 5.6), (1.4, 10.2)], [(6, 5.6), (8.8, 10.2)]],
        [[(.8, 3), (9.4, 3)], [(1.4, 6), (5.2, 6)], [(3.3, 6), (3.3, 9.6)], [(.8, 9.8), (5.6, 9)], [(6.2, .6), (7, 6), (9.4, 10.2)],
         [(8, .8), (9, 1.8)]])
    for i, glyph in enumerate(glyphs):
        for pts in glyph:
            stroke([(1044 - i * 14.5 - a * 1.06, 131 + b * 1.0) for a, b in pts])
    for body, u, v, size in (("66", 1059, 137, 5), ("58", 1052, 117, 7.5), ("13820456", 978, 137, 7), ("3J5821", 1038, 151.5, 8)):
        g.lettering(body, u, v, size, RECEIVER, spacing=1.15)


def lid():
    """Sheet rolled into a crown and two shoulders, cut down at a slope behind."""
    crown = np.array([(0, 70.4), (4.5, 70.6), (8, 72.2), (10.6, 75.5), (12.1, 80), (12.7, 84.5), (12.6, 88), (12.4, 92.5), (12.9, 96.5),
                      (14, 100.5), (15, 104.5), (15.45, 109), (LID, 113), (LID, 140.5)], float)
    if g.tp():
        crown = crown[[0, 2, 4, 6, 8, 10, 12, 13]]
    elif not g.high():
        crown = crown[[0, 1, 2, 3, 4, 6, 8, 9, 10, 11, 13]]
    if g.high():
        s = np.linspace(0, 1, len(crown))
        t = np.linspace(0, 1, 70)
        crown = np.stack([g.curve(t, s, crown[:, i] + (np.arange(len(crown)) * 1e-6)) for i in (0, 1)], 1)
    slope = lambda u: np.interp(u, (535, 592.5, 597), (139.5, 72.5, 40))
    us = np.concatenate((np.arange(535.5, 603, .8), np.arange(604, 1040, 3), [1040])) if g.high() else \
        np.array([535.5, 537.5, 541, 552, 566, 580, 589, 594, 599, 1040]) if not g.tp() else np.array([535.5, 541, 566, 590, 598, 1040])
    rings = []
    for u in us:
        k, vt = 3.2, float(slope(u))
        v = crown[:, 1] * 1.
        v = np.where(np.abs(v - vt) < k, (v + vt) / 2 + (v - vt) ** 2 / (4 * k) + k / 4, np.maximum(v, vt))
        v = np.minimum(v, 140.5)
        # Pressed in at the back corners, so the end isn't a sawn plank.
        # The steps end at the slope: over it the sheet only gets wider, or it would fold back on itself.
        flat = np.where(crown[:, 1] < vt, np.maximum.accumulate(np.minimum(crown[:, 0], np.interp(vt, crown[:, 1], crown[:, 0]))), crown[:, 0])
        y = flat * np.interp(u, (535, 537.5, 542, 556, 575), (.80, .90, .955, .99, 1)) * \
            (1 - .07 * np.clip((vt + 9 - v) / 9, 0, 1) * (u < 600))
        half = np.stack((np.full(len(v), X(u)), y * MM, Z(v)), 1)
        rings.append(np.concatenate((half, (half * (1, -1, 1))[:0:-1])))
    ob = g.loft(rings, "Lid", .25)
    hs.cut(ob, g.solid([(864, 150), (864, 119), (866, 104), (872, 93), (882, 87.5), (1050, 85), (1050, 150)], 40, -20 - 3))
    hs.cut(ob, cutbox(951, 124.6, 1050, 150, 0, 30))
    g.slab([(545, 113), (553, 103.5), (562, 104), (566, 112), (560, 122)], 7, "Steel", .4)      # the catch behind


def sling_loop():
    r = RECEIVER + 2.2
    g.turned([(-6.6, 2.3), (6.6, 2.3)], "Steel", (X(600), r * MM, Z(182)), "z", .2, 14)
    g.slab([(592, 170), (600, 170), (600, 195), (592, 195)], 1.4, "Steel", .2, RECEIVER + .6)
    pts = [(600, 168), (599, 162), (593.5, 157), (592.5, 150), (588, 143.5), (580, 141), (571, 143), (565.5, 150), (564.5, 160), (565.5, 180),
           (567.5, 200), (572, 213), (580, 220), (589, 219), (596, 212), (600, 197)]
    pts = g.smooth(pts, 5) if not g.tp() else pts[::3] + [pts[-1]]
    g.wire([(X(u), (r + .5 * math.sin((v - 140) / 25)) * MM, Z(v)) for u, v in pts], 1.25, "Steel")


def selector():
    y = -(RECEIVER + .9)
    g.slab([(640, 166), (642, 157), (647, 149), (656, 144), (668, 143.5), (698, 142), (722, 119.5), (806, 119), (816, 120.5), (848, 121),
            (860, 126), (860, 138), (822, 151), (768, 163), (710, 179), (668, 190), (654, 188), (645, 180)], 1.5, "Steel", .35, y)
    g.slab([(662, 178), (650, 170), (650, 158), (660, 150), (700, 148.5), (726, 126), (800, 125.5), (812, 130), (812, 145), (764, 157), (706, 172),
            (674, 182)], .9, "Steel", .7, y - 1)
    g.pin(661.5, 165, 11.5, y - 1.2, 1.1, "Steel", .7, 28)
    g.pin(661.5, 165, 8.6, y - 2.2, .4, "Pin", .3, 24)
    g.slab([(818, 129), (846, 124), (858, 128), (857, 138), (822, 150), (815, 146)], 5.6, "Steel", .7, y - 3)


# ---------------------------------------------------------------- the working parts
def carrier():
    ob = g.slab([(858, 89), (1036, 88), (1036, 137), (858, 137.5)], 9, "Carrier", .5, -9.6)
    if g.high():
        hs.cut(ob, cutbox(850, 120.5, 1022, 122, -20, -13.3))
    g.turned([(0, 3.4), (1.2, 4.6), (4.5, 4.9), (11, 3.6), (19, 4.4), (25.5, 6.2)], "Carrier", (X(1027), -38.5 * MM, Z(126)), "y", .3, 24)


def sight_block():
    g.slab([(1034, 69), (1038, 67), (1092, 65.5), (1101, 61), (1173, 61), (1174, 65), (1174, 125), (1080, 125), (1080, 105), (1040, 105),
            (1040, 86), (1034, 86)], 23, "Steel", .8)
    for s in SIDES:                 # two walls, the leaf hinged between them
        g.slab([(1092, 65.5), (1101, 58), (1110, 51.5), (1122, 49), (1160, 49.8), (1168, 52.5), (1173, 58), (1173, 64), (1092, 68)], 3.4, "Steel", .6, s * 9.8)
    g.slab([(1036, 71), (1094, 70), (1104, 62), (1172, 62), (1172, 66), (1106, 67), (1097, 75), (1036, 76)], 24.4, "Steel", .35)
    # The leaf with its slide, and the notch you look through.
    g.slab([(1034, 53.2), (1112, 54), (1140, 56), (1140, 62), (1112, 59), (1034, 58)], 11, "Steel", .3)
    if g.high():
        for u in np.arange(1060, 1108, 3.4):
            g.slab([(u, 52.4), (u + 1.5, 52.4), (u + 1.5, 56), (u, 56)], 2.4, "Steel", .1, -4.3)
    k = g.knurl(1.1, .28)
    for s in SIDES:
        prof = [(0, 3.4), (.4, 4.6), (4.6, 4.6), (5, 4.1)]
        g.turned(prof, "Steel", (X(1048), (5.4 if s > 0 else -10.4) * MM, Z(55)), "y", .2, 24,
                 lambda x, t, r: k(x, t, r) if .6 < x < 4.4 else 0)
    g.slab([(1041, 52), (1055, 52), (1055, 60), (1041, 60)], 12.4, "Steel", .4)
    g.across([(-6.4, 58), (-6.4, 46.4), (-5, 44), (-2.4, 44), (-1.9, 53), (1.9, 53), (2.4, 44), (5, 44), (6.4, 46.4), (6.4, 58)],
             1028.5, 1035, "Steel", .25)
    # The lever that lets the gas tube go: its pivot's end on the left, the arm on the right.
    ring = g.pin(1161, 65.5, 8.8, 12, .8, "Steel", .4, 24)
    if not g.tp():
        hs.cut(ring, hs.cyl_y("hole", L(5), 4 * MM, (X(1161), 13.2 * MM, Z(65.5)), 20))
    g.pin(1160, 61, 10, -12, 2, "Steel", .5, 24)
    g.slab([(1166, 54), (1168, 66), (1140, 84), (1122, 92), (1115, 80), (1120, 74), (1143, 65), (1154, 53)], 1.8, "Steel", .5, -13.2)


def handguards():
    st = lambda *a: np.array(a, float)
    wood = 64 if g.high() else 22 if not g.tp() else 10
    # Lower: a long swell at the back, flat on top, the bayonet's groove underneath.
    u = st(1096, 1101, 1118, 1140, 1165, 1200, 1260, 1330, 1404, 1413)
    lo = st(212, 217, 220.5, 217, 209.5, 203.5, 200.5, 200, 199, 195)
    hi = st(126.5, 126, 126, 126, 126.2, 126.5, 127, 127, 127, 129)
    w = st(17.6, 18.6, 19.6, 19.6, 19.2, 18.8, 18.5, 18.2, 17.6, 16.8)
    us = np.arange(1096, 1413.1, 1.2) if g.high() else u if not g.tp() else u[[0, 2, 4, 6, 8, 9]]
    ob = g.loft([g.ring("x", X(q), Z(g.curve(q, u, lo)), Z(g.curve(q, u, hi)), float(g.curve(q, u, w)) * MM, 12.5 * MM, 3.4 * MM, wood)
                 for q in us], "Wood", .3)
    if not g.tp():
        hs.cut(ob, hs.cyl_x("groove", 4.6 * MM, X(1120), X(1430), 24, Z(207)))
        for a, b in ((1213, 1272), (1318, 1376)):
            hs.cut(ob, g.solid([(a, 110), (a + 3, 126), (a + 12, 131.5), (b - 14, 131.5), (b - 3, 126), (b, 110)], 60))
    # Upper: a half round with two finger slots along its lower edge.
    u = st(1194, 1199, 1230, 1300, 1370, 1406, 1414)
    hi = st(62.5, 60.5, 60.3, 62.4, 65.6, 68, 70.5)
    w = st(16.4, 17.2, 17.6, 17.5, 17.1, 16.7, 16)
    us = np.arange(1194, 1414.1, 1.2) if g.high() else u if not g.tp() else u[[0, 2, 4, 6]]
    ob = g.loft([g.ring("x", X(q), Z(121), Z(g.curve(q, u, hi)), float(g.curve(q, u, w)) * MM, 2.5 * MM, 14.5 * MM, wood) for q in us],
                "Wood", .3)
    if not g.tp():
        for a, b in ((1212, 1272), (1318, 1376)):
            hs.cut(ob, g.solid([(a, 132), (a + 4, 121), (a + 14, 115.5), (b - 14, 115.5), (b - 4, 121), (b, 132)], 60))
        g.lathe([(1190, 16), (1420, 16)], 118, "Dark", 0, 14)
    # Steel ferrules at both ends of each.
    for a, b, v0, v1, half, r0, r1 in ((1083, 1097.5, 209, 124, 18.2, 9, 3), (1412, 1425, 197, 124.5, 17, 11, 3),
                                       (1182, 1196, 122.5, 61.5, 17, 2, 13.5), (1412, 1423, 122.5, 68, 16.6, 2, 13.5)):
        g.loft([g.ring("x", X(q), Z(v0 - d), Z(v1 + d), (half - d / PX) * MM, r0 * MM, r1 * MM, 56 if g.high() else 16 if not g.tp() else 10)
                for q, d in ((a, 1.4), (a + 1.6, 0), (b - 1.6, 0), (b, 1.4))], "Steel", .2)


def front_end():
    g.lathe([(1172, 21), (1184, 21)], 97, "Steel", .3, 28)
    g.lathe([(1083, 20), (1300, 20), (1302, 17.6), (1592, 17.4), (1592, 15), (1790, 15)], BORE, "Steel", .4, 32)
    # Gas tube, its four holes a side, and the block it plugs into.
    tube = g.lathe([(1420, 21.6), (1455, 21.6), (1457, 19.6), (1541, 19.6)], 99.5, "Steel", .3, 28)
    if not g.tp():
        for u in (1472, 1488.5, 1505, 1522):
            hs.cut(tube, hs.cyl_y("vent", L(3.1), 40 * MM, (X(u), 0, Z(91)), 16))
    g.slab([(1423, 126), (1441, 126), (1443, 130), (1443, 170), (1438, 174), (1423, 174)], 25, "Steel", .8)
    g.pin(1432, 133, 7, 12.5, .7, "Pin", .3, 18)
    g.lathe([(1540, 20.6), (1588, 20.6), (1590, 19.4)], 101, "Steel", .4, 28)
    g.slab([(1552, 84), (1586, 83), (1592, 90), (1601, 105), (1612, 119), (1624, 129), (1634, 134), (1634, 160), (1575, 160), (1575, 134), (1571, 122),
            (1552, 120)], 15, "Steel", 1.2)
    g.lathe([(1574, 21.6), (1576, 22.6), (1652, 22.6), (1655, 21)], 155.5, "Steel", .4, 28)
    g.slab([(1622, 172), (1651, 172), (1649, 181), (1624, 181)], 11, "Steel", .6)
    g.lathe([(1425, 3.4), (1814, 3.4), (1818, 4.2), (1828, 4.2)], 184, "Steel", .1, 12)       # the cleaning rod


def front_sight():
    v = 153.5
    g.lathe([(1719, 19), (1722, 22), (1786, 22), (1788, 21), (1848, 21), (1851, 19.6), (1854, 17)], v, "Steel", .4, 32)
    g.lathe([(1850, 15.5), (1856, 17.8), (1866, 17.8), (1868, 15.8), (1871, 15.8), (1873, 18.2), (1879, 18.2), (1880.5, 16.4), (1880.5, 9.4),
             (1864, 9.4)], v, "Steel", .3, 32)
    g.lathe([(1860, 9.6), (1865, 9.6)], v, "Dark", 0, 18)
    # The tower with its window; the ring that closes over the post.
    tower = g.slab([(1780, 137), (1797, 98), (1808, 72), (1850, 72), (1850, 137)], 9.6, "Steel", .9)
    if not g.tp():
        hs.cut(tower, g.solid([(1795, 126.5), (1809, 104), (1833, 103), (1833, 126.5)], 40))
    g.turned([(-9.2, 4.9), (9.2, 4.9)], "Steel", (X(1829), 0, Z(85)), "y", .4, 24)
    # A slope from the bore's sleeve up to the ring, as the casting has it.
    outer, inner = 17.6, 13
    n = 40 if g.high() else 20 if not g.tp() else 10
    pts = [[(math.cos(2 * math.pi * i / n) * r / PX, 58.5 - math.sin(2 * math.pi * i / n) * r) for i in range(n)] for r in (outer, inner)]
    ring = g.across(pts[0], 1807, 1850, "Steel", .5)
    hs.cut(ring, hs.section("bore", [(y * MM, Z(q)) for y, q in pts[1]], X(1790), X(1870)))
    g.turned([(0, 2.6), (3.4, 2.5), (3.5, 1.05), ((76 - POST_V) / PX, .95)], "Steel", (X(1829), 0, Z(76)), "z", .1, 14)
    # Bayonet hinge behind, the lug it locks on in front.
    g.slab([(1721, 160), (1750, 160), (1750, 204), (1758, 207), (1752, 216), (1741, 224), (1731, 224), (1722, 218), (1719, 206)], 15.5, "Steel", .9)
    g.pin(1735.5, 210, 6.4, 7.75, .6, "Pin", .3, 20)
    g.slab([(1818, 160), (1841, 160), (1841, 191), (1858, 192), (1858, 205), (1815, 204.5), (1812.5, 199), (1818, 197)], 13, "Steel", .8)


def bayonet():
    ob = g.loft([g.ring("x", X(u), Z(v0), Z(v1), w * MM, r * MM, r * MM, 40 if g.high() else 12 if not g.tp() else 8)
                 for u, v0, v1, w, r in ((1597, 225.5, 193.5, 7.4, 6), (1664, 225.5, 193, 7.4, 6), (1708, 224, 192, 7.2, 6), (1716, 219, 197, 6, 5))],
                "Steel", .3)
    if not g.tp():
        hs.cut(ob, cutbox(1604, 215.5, 1656, 230, -20, 20))
    g.lathe([(1581, 15), (1583, 17.4), (1603, 17.4), (1606, 15.4)], 209, "Steel", .4, 28)
    g.slab([(1583, 215), (1606, 215), (1606, 228), (1612, 233), (1610, 238.5), (1590, 238.5), (1583, 230)], 9, "Steel", .7)
    spike = [(1144, .8), (1152, 2.6), (1300, 6.2), (1470, 8.4), (1530, 10.4), (1562, 13), (1582, 13.6)]
    g.lathe(spike, 208.5, "Spike", .1, 20)


# ---------------------------------------------------------------- trigger, grip, stock, magazine
def trigger_group():
    path = [(683, 226), (683, 262), (684.5, 272), (688.5, 281), (696, 288.5), (706, 291.5), (745, 290.5), (781, 288.5), (790, 285), (795, 279), (797, 270)]
    g.strip(g.smooth(path, 5) if not g.tp() else path[::2], 1.4, 12, "Steel", .35)
    g.slab([(795.5, 220), (836.5, 220), (836.5, 262), (832, 271), (825, 277), (795.5, 277)], 16.5, "Steel", .7)
    for s in SIDES:
        ring = g.pin(820, 258, 5, s * 8.25, .6, "Pin", .2, 18)
        if g.high():
            hs.cut(ring, hs.cyl_y("dimple", L(2.4), 2 * MM, (X(820), s * 9.4 * MM, Z(258)), 16))
    g.strip(g.smooth([(829, 274), (825, 282), (822, 291), (821.5, 300), (823, 309)], 5), 1.8, 12, "Steel", .3)
    g.slab([(694, 219), (734, 217), (726, 226), (721, 238), (721.5, 250), (727, 260), (735, 267), (745, 271.5), (741, 274.5), (729, 270), (717, 260),
            (711, 247), (708, 236), (701, 229)], 6.2, "Steel", 1.1)


def grip():
    g.slab([(562, 238), (573, 224), (683, 221.5), (683.5, 250), (640, 246), (574, 241)], 26.5, "Steel", .7)
    v = np.array([239, 247, 256, 266, 285, 300, 330, 360, 395, 412, 426, 436, 441.5])
    a = np.array([557, 559, 564.5, 570, 572.5, 568, 554.5, 541, 526, 523, 527, 541, 562.])
    b = np.array([682.5, 682.5, 682, 679.5, 666, 652.5, 636, 624, 619.5, 622, 618, 607, 586.])
    w = np.array([13.2, 13.6, 13.8, 13.9, 13.8, 13.7, 14, 14.4, 15, 15.2, 14.8, 13, 8.5])
    vs = np.arange(239, 441.6, 1.2) if g.high() else np.unique(np.concatenate((v, np.arange(272, 426, 12)))) if not g.tp() else v[[0, 2, 4, 6, 8, 9, 11, 12]]
    at = lambda q, k: float(g.curve(q, v, k))
    rings = []
    for q in vs:
        half = at(q, w)
        r = g.ring("z", Z(q), X(at(q, a)), X(at(q, b)), half * MM, half * .86 * MM, half * .70 * MM, 72 if g.high() else 20 if not g.tp() else 10)
        # The top is cut on the slant of the steel collar over it.
        r[:, 2] -= (r[:, 0] - X(557)) * .072 * np.clip((262 - q) / 23, 0, 1)
        rings.append(r)
    g.loft(rings, "GripWood", .4)


def stock():
    u = np.array([49, 56, 75, 110, 150, 250, 312, 335, 350, 364, 381, 402, 440, 490, 534.])
    hi = np.array([180, 175.5, 170.5, 166, 161.5, 150, 146.2, 145.6, 148.5, 154.5, 158, 157.5, 151.5, 144.5, 138.5])
    lo = np.array([378, 379, 377.5, 370, 357.5, 325.5, 303.5, 295, 289, 283.5, 277, 268.5, 253, 234, 218.])
    w = np.array([17.6, 18.8, 19.5, 19.6, 19.4, 18.2, 17.4, 17, 16.6, 16.2, 15.8, 15.4, 14.8, 14.3, 14.1])
    lean = lambda q: np.interp(q, (49, 300, 534), (.168, .15, .12))
    us = np.concatenate((np.arange(49, 58, .8), np.arange(58, 534, 1.8), [534])) if g.high() else u if not g.tp() else u[[0, 2, 5, 7, 9, 10, 12, 14]]
    rings = []
    for q in us:
        z1, z0, half = (float(g.curve(q, u, k)) for k in (hi, lo, w))
        r = g.ring("x", X(q), Z(z0), Z(z1), half * MM, half * .78 * MM, half * .80 * MM, 76 if g.high() else 24 if not g.tp() else 10)
        top = 178 if q < 100 else z1
        r[:, 0] += (Z(top) - r[:, 2]) * lean(q)
        rings.append(r)
    g.loft(rings, "Wood", .4)
    # The butt plate: thick sheet, rolled over the top.
    plate = []
    for q, d in ((39.5, 3.5), (41, 1), (45, 0), (50.5, 0), (52, 1)):
        r = g.ring("x", X(q), Z(380.5 - d), Z(177.5 + d), (18.6 - d / PX) * MM, 13 * MM, 13 * MM, 76 if g.high() else 24 if not g.tp() else 10)
        r[:, 0] += (Z(178) - r[:, 2]) * .168
        plate.append(r)
    g.loft(plate, "Steel", .2)


def magazine():
    front = np.array([(975, 208), (978, 235), (986, 265), (999, 302), (1022, 344), (1048, 382), (1076, 415), (1104, 443), (1136, 467), (1166, 485),
                      (1200, 501), (1229, 511.5)], float)
    rear = np.array([(849, 208), (851, 235), (856, 270), (869, 318), (888, 364), (911, 408), (938, 449), (972, 493), (1012, 533), (1062, 572),
                     (1118, 606), (1180, 632)], float)
    s = np.linspace(0, 1, len(front))
    ts = np.linspace(0, 1, 420) if g.high() else np.linspace(0, 1, 23) if not g.tp() else s[[0, 2, 4, 6, 8, 11]]
    n = 260 if g.high() else 12 if not g.tp() else 8
    rows = []
    for t in ts:
        F, R = (np.array([float(g.curve(t, s, k[:, i] + s * 1e-6)) for i in (0, 1)]) for k in (front, rear))
        span = np.linalg.norm(F - R) / PX * MM
        r = g.ring("x", 0, 0, span, 12.6 * MM, 3 * MM, 3.2 * MM, n)
        a, y = r[:, 2] / span, r[:, 1]
        if g.high():
            # Pressed out: a raised rail along the front, four ribs behind it, two across the foot.
            smooth = lambda q: np.clip(q, 0, 1) ** 2 * (3 - 2 * np.clip(q, 0, 1))
            lift = .75 * smooth((a - .755) / .035)
            run = smooth((t - .055) / .018) * smooth((.868 - t) / .018)
            for c in (.10, .315, .47, .62):
                lift = np.maximum(lift, .95 * run * smooth((.030 - np.abs(a - c)) / .024 + .35))
            for c in (.915, .962):
                lift = lift + .55 * smooth((.0105 - abs(t - c)) / .006) * smooth((a - .04) / .02) * smooth((.93 - a) / .02)
            y = y + np.sign(y) * lift * MM * (np.abs(y) > 11.9 * MM)
        c = R[None] + (F - R)[None] * a[:, None]
        rows.append(np.stack((X(c[:, 0]), y, Z(c[:, 1])), 1))
    g.loft(rows, "Magazine", 0)
    # The floor plate and the lugs at the top.
    d = np.array((1180 - 1229, 632 - 511.5))
    d = d / np.linalg.norm(d)
    down = np.array((-d[1], d[0])) * -1
    P = lambda a, b: tuple(np.array((1229, 511.5)) + d * a + down * b)
    g.slab([P(-3, -9), P(133, -9), P(133, 2), P(131, 3.5), P(-1, 3.5), P(-3, 2)], 27.4, "Magazine", .5)
    g.slab([(842, 217), (852, 214), (852, 238), (842, 239)], 13, "Magazine", .5)


BODY = [receiver, lid, sling_loop, selector, sight_block, handguards, front_end, front_sight, bayonet, trigger_group, grip]
GROUPS = [("body", BODY), ("slide", [carrier]), ("magazine", [magazine]), ("stock", [stock])]


def closeup(c, n, name):
    """More texture on the lid, the left side and the sights, less on what the player never faces."""
    u = c.x * g.FRAME[2] + OX
    f = 1.25 if 520 < u < 1190 else .8 if u > 1440 else 1.
    if name == "Lid":
        f *= 1.1
    if n.y < -.5:
        f *= .72
    if n.z < -.6:
        f *= .6
    if u < 640 and n.x < -.35 and name != "Wood":     # the back of the lid and the receiver: right in front of the eye when aiming
        f *= 1.7
    if name in ("Dark", "Spike"):
        f *= .5
    return f


if "--preview" in sys.argv:
    d = {"high": hs.HIGH, "low": hs.LOW, "tp": g.TP}[option("--detail", "low")]
    ob = g.assemble(GROUPS, d)
    g.settle(ob)
    g.snapshots([ob], option("--preview", "/tmp"), option("--views", "side,left,eye,rear").split(","), d["name"])
else:
    maps, only = os.path.abspath(option("--maps", "/tmp/type56_maps")), option("--only", "fp,tp").split(",")
    fin_py = os.path.join(HERE, "finish.py")
    if "fp" in only:
        g.produce(GROUPS, hs.LOW, "type56_fp", "assets/weapons/snatched/type56_fp.gltf", fin_py, maps + "/fp", 2048, 2048,
                  FP_SHIFT, closeup=closeup)
    if "tp" in only:
        g.produce(GROUPS, g.TP, "type56", "assets/weapons/enemy/type56.gltf", fin_py, maps + "/tp", 1024, 1024,
                  one_mesh="type56", cage=.0025, ray=.006, margin=.003)
