"""The lift frame: a pack on the spine, wing roots, two raked tails, and an
engine on each side that tilts with its own outer wing and a rocket launcher.

In the frame's own coordinates: the origin is the chest joint (1855.5 mm up),
-Y forward. The engines turn about X at PIVOT; the game's flame starts 478 mm
under it, 106 mm across, and rockets leave from 250 mm ahead and 34 mm below.
"""

from math import cos, pi, sin

import numpy as np

import shop as s
from airframe import Net, flat, ribbon, saw
from shop import V, X, Y, Z, beam, bolt, box, cyl, disk, f, field, foil, honed, hose, louvres, nut, ram, rot, shell, shift, skin, tube, turned

PIVOT = (598, 355, 327)


def flatblade(points, y, thick, bevel, mat, back=None, keen=None, tilt=0.0, away=60, weights=None):
    """A wing panel: two honed sheets back to back with one edge between them."""
    for j in (-1, 1):
        surf = field(lambda a, b: (a, y(a, b) if callable(y) else y + 0 * a, b))
        q = s.V(np.mean(np.array(points), 0).tolist() + [0])
        yy = y(q.x, q.y) if callable(y) else y
        honed(points, surf, thick / 2, bevel, mat if j < 0 else back or mat, s.inside((q.x, yy - j * away, q.y)), edge="leading", keen=keen or (lambda a, b: True), lip=0.8)


def spine():
    """The pack, and everything that doesn't tilt."""
    s.on(1)
    away = (0, 330, 250)
    rows = [(-52, 46, 232, 300), (30, 104, 226, 380), (150, 140, 222, 432), (330, 150, 222, 452), (470, 126, 226, 420), (580, 66, 240, 344)]
    skin([[(-w, a + 4, z), (w, a + 4, z), (w * 0.92, b - 40, z), (w * 0.42, b - 8, z), (-w * 0.42, b - 8, z), (-w * 0.92, b - 40, z)] for z, w, a, b in rows], "void", 0)
    for sx in (1, -1):
        s.on(sx)
        side_ = Net([[(w, a, z), (w * 0.94, b - 38, z)] for z, w, a, b in rows])
        chamfer = Net([[(w * 0.94, b - 38, z), (w * 0.42, b, z)] for z, w, a, b in rows])
        rear = Net([[(w * 0.42, b, z), (0, b + 8, z)] for z, w, a, b in rows])
        for net, mat in ((side_, "skin"), (chamfer, "skin"), (rear, "tail")):
            flat(net, mat, away, (0, 1), (0, 0.30, 0.62, 1), tooth=(0.30, 0.62))
        # Bolted to the back it was made for
        for z in (154.5, 354.5):
            beam((88, 214, z), (88, 250, z), 40, 40, "joint", 2, 8, X)
            nut((112, 236, z), X, 12)
        root(sx)
        tail(sx)
    s.on(1)
    # Heat has to go somewhere
    louvres((0, 462, 250), 96, 150, 9, "joint", "void", rot(180, "Z"))
    for sx in (-1, 1):
        for z in (90, 420):
            if f.hi:
                bolt((sx * 40, 446, z), Y, 5)
    turned((0, 440, 505), V((0, 1, 0.5)), [(0, 10), (4, 9), (7, 4)], "beacon", 0.6, 20)


def root(sx):
    """Wing root to engine: a knife on top, teeth below, the shaft through it."""
    y = lambda a, b: 318 + 0.10 * (a - 130)
    pts = [(118, 520), (250, 500), (438, 418), (446, 262), *saw((446, 226), (126, -46), 6, -17)[1:]]
    flatblade(pts, y, 76, 26, "wing", "skin", keen=lambda a, b: b > 380 - (a - 250) * 0.2 or b < 250 - (446 - a) * 0.85)
    # Shaft bearing, and the actuator that turns the engine
    cyl((400, 355, 327), (478, 355, 327), 62, "joint", 3, 40)
    turned((452, 355, 327), X, [(0, 74), (6, 80), (20, 80), (26, 70)], "leading", 1.4, 44)
    if f.hi:
        for i in range(10):
            q = i * pi / 5
            bolt((478, 355 + 52 * cos(q), 327 + 52 * sin(q)), X, 5)
    ram((200, 420, 150), (438, 412, 268), 19, "gear")
    hose([(150, 400, 360), (240, 420, 400), (340, 412, 392), (430, 390, 366)], 12, "rubber", 24)
    hose([(150, 410, 330), (240, 432, 350), (340, 424, 350), (430, 400, 340)], 7, "copper")
    # A hard point under the root
    beam((300, 336, 40), (300, 336, 120), 30, 70, "joint", 2, 6, Y)


def tail(sx):
    """Raked back and out: what you see over its shoulders, and what's left of
    the sky when it's above you."""
    base = shift(96, 372, 430) @ rot(27, "Y") @ rot(-9, "X")
    keep, part = f.base, f.part
    f.hold(part, keep @ base)
    pts = [(-88, -40), (86, -30), (96, 120), *saw((92, 150), (68, 500), 5, 11), (44, 566), (6, 596), (-34, 380)]
    flatblade(pts, 0, 30, 15, "fin" if sx > 0 else "tail", "tail", keen=lambda a, b: a < 20 or b > 480)
    # The rudder's hinge line, and what moves it
    if f.hi:
        for j in (-1, 1):
            beam((44, j * 14.5, 60), (34, j * 14.5, 470), 3, 3, "void", 0, 0, Y)
            for z in (110, 250, 400):
                beam((26, j * 15, z), (58, j * 15, z), 16, 9, "joint", 1.2, 2, Y)
    beam((14, 24, 30), (40, 24, 130), 20, 14, "gear", 1.6, 4, Y)
    turned((30, 0, 590), V((0.2, 0, 1)), [(-6, 5), (3, 5), (8, 2)], "beacon", 0.5, 16)
    f.hold(part, keep)


# ------------------------------------------------------------------ engine


def octo(z, w, d, y=0.0, c=0.42, rake=0.0):
    """A chined hoop: wide flats, knife corners at the sides."""
    pts = [(-w * c, -d), (w * c, -d), (w * 0.86, -d * 0.50), (w, 0.0), (w * 0.86, d * 0.56), (w * c, d), (-w * c, d), (-w * 0.86, d * 0.56), (-w, 0.0), (-w * 0.86, -d * 0.50)]
    return [(a, b + y, z + rake * b / d) for a, b in pts]


def tubewall(rings, mat, edge=0, smooth=False, flip=False):
    """A skin with no ends."""
    n = len(rings[0])
    fs = [(j * n + i, j * n + (i + 1) % n, j * n + n + (i + 1) % n, j * n + n + i) for j in range(len(rings) - 1) for i in range(n)]
    s.add([tuple(p) for r in rings for p in r], [tuple(reversed(q)) for q in fs] if flip else fs, mat, edge, smooth)


def engine(sx):
    s.on(sx)
    keep, part = f.base, f.part
    f.hold(part, keep @ shift(*PIVOT))
    away = s.inside((0, 0, 0))
    rows = [octo(-300, 116, 112), octo(-210, 146, 138), octo(-40, 156, 148), octo(150, 150, 142), octo(262, 138, 134, 0, 0.42, 58)]
    tubewall([[(x * 0.955, y * 0.95, z) for x, y, z in r] for r in rows], "void")
    n = len(rows[0])
    for i in range(n):
        k = (i + 1) % n
        if i % 5 == 0 or i % 5 in (1, 4):
            cut = (0, 0.33, 0.66, 1)
        else:
            cut = (0, 0.5, 1)
        net = Net([[r[i], r[k]] for r in rows])
        flat(net, "sooty" if i in (4, 5, 6, 0, 1, 9) else "skin", away, (0, 1), cut, tooth=(cut[1],), screws=28)
    for j in (-1, 1):
        edge = [(j * (r[3][0]), r[3][1], r[3][2]) for r in rows]
        skin([[(x - j * 7, y - 5, z), (x + j * 7, y, z), (x - j * 7, y + 5, z)] for x, y, z in edge], "leading", 0.8)
    mouth(rows[-1])
    nozzle()
    launcher()
    wing(sx)
    # Shaft end, and the service door over the gearbox
    turned((-150, 0, 0), -X, [(0, 60), (10, 66), (22, 66), (28, 54)], "joint", 1.6, 36)
    f.hold(part, keep)


def mouth(top):
    """Raked so that it opens towards you, sharp all the way round, the fan
    turning a hand's breadth down."""
    p = [np.array(q, float) for q in top]
    c = np.mean(p, 0)
    g = lambda k, z: [tuple(c + (q - c) * (k, k, 1) + (0, 0, z)) for q in p]
    tubewall([g(1.03, -10), g(1.0, 16), g(0.93, 6), g(0.88, -30)], "leading", 1.2)
    tubewall([g(0.885, -26), [(x * 0.90, y * 0.92, 130) for x, y, z in octo(130, 126, 122)]], "duct", 0)
    turned((0, 0, 112), Z, [(0, 128), (3, 128)], "void", 0, 40)
    k = 16 if f.hi else 9
    for i in range(k):
        q = 2 * pi * i / k
        d, t = V((cos(q), sin(q), 0)), V((-sin(q), cos(q), 0))
        a, b = d * 30, d * 118
        s.skin([[a + t * 12 + Z * 126, a - t * 9 + Z * 146, a - t * 11 + Z * 143], [b + t * 19 + Z * 128, b - t * 15 + Z * 140, b - t * 17 + Z * 137]], "titanium", 0.4)
    turned((0, 0, 126), Z, [(0, 34), (18, 32), (48, 16), (60, 3)], "joint", 0.8, 28)
    if f.hi:
        # Two struts, and the bar that stops it eating birds
        for q in (0.6, 0.6 + pi / 2):
            d = V((cos(q), sin(q), 0))
            beam(tuple(d * -116 + Z * 176), tuple(d * 116 + Z * 176), 12, 26, "joint", 2, 4, Z)


def nozzle():
    turned((0, 0, -292), -Z, [(0, 112), (12, 120), (34, 120), (40, 112)], "joint", 1.6, 48)
    k = 14 if f.hi else 10
    for i in range(k):
        q0, q1 = 2 * pi * (i + 0.04) / k, 2 * pi * (i + 0.96) / k
        ring_ = lambda r, z, q: (r * cos(q), r * sin(q), z)
        rows = [(121, -328), (124, -384), (116, -440), (108, -482)]
        net = Net([[ring_(r, z, q0), ring_(r, z, q1)] for r, z in rows])
        if f.hi:
            shell([net.at(0, 0), net.at(1, 0), net.at(1, 0.94), net.at(0.5, 1.0), net.at(0, 0.94)], net, 5, "titanium" if i % 2 else "burnt", s.inside((0, 0, -400)), 0, 1.0)
        else:
            sg = f.facing(net, np.array([net.at(0.5, 0.5)] * 2), s.inside((0, 0, -400)))
            f.panel(s.Polygon([net.at(0, 0), net.at(1, 0), net.at(1, 1), net.at(0, 1)]), net, sg, 0, 5, 0, "titanium" if i % 2 else "burnt", None, 400, 200, 0.5)
    m = 40 if f.hi else 12
    hoop = lambda r, z: [(r * cos(2 * pi * i / m), r * sin(2 * pi * i / m), z) for i in range(m)]
    tubewall([hoop(114, -330), hoop(108, -440), hoop(104, -480)], "burnt", 0, True, False)
    turned((0, 0, -352), -Z, [(0, 108), (2, 108)], "void", 0, 36)
    turned((0, 0, -352), -Z, [(0, 52), (30, 44), (80, 14), (92, 3)], "burnt", 0.8, 28)
    if f.hi:
        for i in range(7):
            q = 2 * pi * (i + 0.5) / 7
            ram((136 * cos(q), 130 * sin(q), -262), (128 * cos(q), 128 * sin(q), -390), 7, "gear")


def launcher():
    """Seven tubes in a hex block, slung where the engine is widest."""
    y0, y1, z = -246, -128, -34
    hexa = lambda r, y, k=1.0: [(r * sin(pi * i / 3), y, z + r * cos(pi * i / 3) * k) for i in range(6)]
    tubewall([hexa(82, y1 + 30), hexa(104, y1 - 10), hexa(104, y0 + 8), hexa(100, y0)], "launcher", 1.6, False, True)
    s.add(hexa(98, y0 + 3), [tuple(range(6))], "void", 0, False)
    face = hexa(100, y0) + hexa(92, y0 - 1)
    s.add(face, [(i, (i + 1) % 6, 6 + (i + 1) % 6, 6 + i) for i in range(6)], "leading", 0, False)
    spots = [(0, 0)] + [(58 * sin(pi * i / 3 + pi / 6), 58 * cos(pi * i / 3 + pi / 6)) for i in range(6)]
    for i, (x, dz) in enumerate(spots):
        p = V((x, y0 + 14, z + dz))
        turned(p, -Y, [(0, 27), (17, 27), (17, 23.5), (-8, 23.5)], "joint", 0.7, 24, True) if f.hi else turned(p, -Y, [(0, 27), (17, 27), (17, 23), (2, 23)], "joint", 0, 10, True)
        if i != 3:
            turned(p, -Y, [(-10, 21), (-2, 21), (6, 15), (12, 5)], "warhead", 0.5, 18)
    beam((-62, y1 + 8, z + 96), (62, y1 + 8, z + 96), 20, 60, "joint", 2, 4, Y)
    beam((-62, y1 + 8, z - 96), (62, y1 + 8, z - 96), 20, 60, "joint", 2, 4, Y)


def wing(sx):
    """The outer wing goes round with the engine."""
    y = lambda a, b: 6 + 0.05 * (a - 160)
    # Cranked: out, then hard down into a talon
    pts = [(146, 236), (214, 222), (404, 36), (446, -120), (424, -404), (384, -250), *saw((372, -214), (146, -170), 4, -22)[1:]]
    flatblade(pts, y, 40, 20, "wing_" if sx < 0 else "wing_", "skin", keen=lambda a, b: True)
    beam((140, 4, 120), (188, 8, 104), 70, 54, "joint", 2.4, 8, Y)
    beam((140, 4, -110), (188, 8, -100), 60, 54, "joint", 2.4, 8, Y)
    turned((446, 20, -120), V((1, 0, -0.1)), [(-8, 6), (2, 6), (6, 2.5)], "strobe", 0.6, 18)
    # Static wicks, off the tip
    if f.hi:
        for a, b in ((290, -214), (346, -224)):
            tube([(a, 16, b + 24), (a + 4, 20, b - 34)], [2.6, 1.0], "cable", 6)


KIT = {
    "Spine": dict(make=spine),
    "VectorL": dict(make=lambda: engine(1), pivot=PIVOT, parent="Spine"),
    "VectorR": dict(make=lambda: engine(-1), pivot=(-PIVOT[0], *PIVOT[1:]), parent="Spine"),
}


def lift():
    """On the machine's back, for a look at it."""
    for name, part in KIT.items():
        f.hold(name, shift(0, 0, 1855.5))
        part["make"]()
    s.on(1)
