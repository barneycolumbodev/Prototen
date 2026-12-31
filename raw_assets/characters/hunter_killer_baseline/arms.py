"""HK-09's two weapons: a long gun and a headsman's wheel.

Forearm coordinates as the game mounts them: x out to the robot's left, y back
along the forearm (-Y is where the hand is), z up; the elbow is the origin.
What the game drives keeps its place: the bore at x = 205, the coil windows
between 340 and 680, the hinge at 411, the spindle at 631, the wheel's 154.
"""

from math import cos, pi, sin

import numpy as np

import garment
import shop as s
from shop import (
    IDENTITY, V, X, Y, Z, beam, bolt, box, clamp, cyl, disk, f, fasten, field, honed, hose, loft, nut, plate, ram,
    ring, rot, shell, skin, spline, tube, turned,
)

BORE = 205
F = -Y  # Forward


def wall(x):
    """A vertical face at x: (forward, up) -> point."""
    return field(lambda a, b: (np.full(np.shape(a), float(x)), -np.asarray(a, float), b))


def saddle(x0, x1, at):
    """The forged foot a weapon stands on, and the strap over it."""
    lo, hi_ = sorted((x0, x1))
    mid = (lo + hi_) / 2
    box((mid, -at, 0), (hi_ - lo, 54, 92), "joint", 3, IDENTITY, 14)
    box((x0 + (x1 - x0) * 0.18, -at, 0), (18, 62, 118), "black", 3, IDENTITY, 10)
    for h in (-46, 46):
        nut((x0 + (x1 - x0) * 0.26, -at, h), X if x1 > x0 else -X, 9)


# ------------------------------------------------------------------ the gun


def bar(sign, rows, mat, edge=1.6):
    """A rail: a bar with its inner corners cut away. rows: f, inner h, outer h, half width"""
    skin([[(BORE + x * w, -a, sign * h) for x, h in ((-0.55, i), (0.55, i), (1, i + (o - i) * 0.3), (1, o - (o - i) * 0.3), (0.62, o), (-0.62, o), (-1, o - (o - i) * 0.3), (-1, i + (o - i) * 0.3))][:: sign] for a, i, o, w in rows], mat, edge)


def rail():
    for at in (94, 345):
        saddle(62, 150, at)
    # Breech: one forging, long behind the elbow so the gun hangs level
    loft_ = [(-214, 34, 60), (-176, 46, 92), (40, 52, 120), (180, 52, 118), (236, 44, 96), (262, 38, 84)]
    skin([[(BORE + x * w, -a, h * d / 2) for x, h in ((-1, -0.55), (-0.55, -1), (0.55, -1), (1, -0.55), (1, 0.55), (0.55, 1), (-0.55, 1), (-1, 0.55))] for a, w, d in loft_], "black", 3)
    away = s.inside((BORE, 0, 0))
    outer = wall(BORE + 53)
    honed([(-150, -30), (-120, -48), (150, -50), (212, -24), (212, 24), (150, 50), (-120, 48), (-150, 30)], outer, 9, 9, "gunplate", away, seat=0, keen=lambda a, b: b < -30 or a > 170)
    fasten(outer, [(-124, 30), (-124, -30), (56, 39), (56, -39), (176, 26), (176, -26)], 7, away, 9)
    lettered = field(lambda a, b: (np.full(np.shape(a), BORE + 53.0), np.asarray(a, float), b))  # Reads from outside
    honed([(104, -22), (92, -34), (-34, -36), (-44, -26), (-44, 26), (-34, 36), (92, 34), (104, 22)], lettered, 7, 6, "breech", away, seat=9, keen=lambda a, b: False)
    s.louvres((BORE + 62, -112, 0), 74, 46, 6, "joint", "void", rot(90, "Z"))
    inner = wall(BORE - 53)
    honed([(-150, -30), (-120, -48), (60, -50), (60, 50), (-120, 48), (-150, 30)], inner, 8, 8, "black", away, keen=lambda a, b: False)
    # Three capacitor cans let into the top, and the bus bar over them
    for i, a in enumerate((-128, -62, 4)):
        cyl((BORE - 40, -a, 66), (BORE + 40, -a, 66), 25, "can", 2, 32)
        for x in (-30, 0, 30):
            clamp((BORE + x, -a, 66), X, 25.5, 5, "joint")
        for sx in (-1, 1):
            disk((BORE + sx * 40, -a, 66), sx * X, 17, 5, "joint", 1, 24)
            nut((BORE + sx * 45, -a, 66), sx * X, 6, mat="brass")
    beam((BORE, 152, 95), (BORE, -34, 95), 20, 7, "copper", 1, 2, X)
    if f.hi:
        for a in (-128, -62, 4):
            bolt((BORE, -a, 98), Z, 7)
    hose([(BORE - 20, 208, 20), (BORE - 46, 226, 60), (BORE - 96, 150, 78), (BORE - 128, 40, 40)], 12, "rubber", 24)
    hose([(BORE - 10, 210, -16), (BORE - 40, 236, -40), (BORE - 100, 170, -60), (BORE - 130, 60, -30)], 9, "cable", 28)
    turned((BORE, 214, 0), Y, [(0, 26), (10, 28), (16, 28), (24, 18)], "joint", 1.4, 32)
    # Two long rails, a hand's width of dark between them, drawn to points
    for sign in (1, -1):
        bar(sign, [(200, 15, 62, 34), (300, 15, 58, 32), (520, 15, 52, 27), (640, 15, 49, 24), (700, 16, 46, 22)], "black")
        long = 750 if sign < 0 else 722
        skin([[(BORE + x * w, -a, sign * h) for x, h in ((-1, i), (1, i), (1, (i + o) / 2), (0, o), (-1, (i + o) / 2))][:: sign] for a, i, o, w in ((698, 16, 47, 20), (716, 17, 45, 17), (long - 8, 22, 34, 6), (long, 25, 28, 1))], "ground", 0.6)
        bar(sign, [(206, 11, 15.5, 15), (706, 11, 15.5, 12)], "copper", 0.5)
        # The insulator each window is set in
        for sx in (-1, 1):
            beam((BORE + sx * 21, -330, sign * 12), (BORE + sx * 17, -690, sign * 12), 7, 15, "void", 1, 0, Z)
    tube([(BORE, -190, 0), (BORE, -560, 0)], 7, "void", 10)
    # Clamps hold them together against the shot; closer where it's hottest
    for i, a in enumerate((286, 398, 494, 578, 652)):
        h, w = 66 - i * 3.0, 40 - i * 2.6
        ringed = [(-w, -h * 0.72), (-w * 0.62, -h), (w * 0.62, -h), (w, -h * 0.72), (w, h * 0.72), (w * 0.62, h), (-w * 0.62, h), (-w, h * 0.72)]
        hole = [(x * 0.74, z * 0.80) for x, z in ringed]
        rows = []
        for r, da in ((ringed, 0), (ringed, 22), (hole, 22), (hole, 0)):
            rows.append([(BORE + x, -(a + da), z) for x, z in r])
        skin(rows, "joint", 1.4, loop=True)
        for sz in (-1, 1):
            for sx in (-1, 1):
                nut((BORE + sx * w * 0.36, -(a + 11), sz * h), sz * Z, 6.5)
    # Sight: a slab with its own small eye, offset so the scanner can lie along it
    box((BORE + 6, -168, 78), (40, 118, 30), "black", 2.4, IDENTITY, 8)
    box((BORE + 6, -168, 60), (28, 70, 14), "joint", 1.6)
    s.lens((BORE + 6, -226, 79), F, 12.5, depth=16, rings=2)
    # A blade under the breech: for what's too close to shoot
    honed([(-196, -44), (70, -56), (246, -48), (300, -74), (196, -98), (20, -92), (-120, -72)], wall(BORE + 6), 12, 13, "black", s.inside((BORE - 40, 0, -60)), seat=0, keen=lambda a, b: b < -66)
    honed([(-196, -44), (70, -56), (246, -48), (300, -74), (196, -98), (20, -92), (-120, -72)], wall(BORE - 6), 12, 13, "black", s.inside((BORE + 40, 0, -60)), seat=0, keen=lambda a, b: b < -66)
    scrim()


def scrim():
    """Rags of the shroud wound round the rails to break the outline."""
    turns = 6.4
    n = 240 if f.hi else 66
    t = np.linspace(0, 1, n)
    a = t * turns * 2 * pi
    r = np.random.default_rng(3)
    ph = r.uniform(0, 6, 4)
    at = 214 + 122 * t + 7 * np.sin(a * 0.37 + ph[0])
    wide = 25 + 5 * np.sin(a * 0.61 + ph[1])
    lay = 3 + 2.2 * np.sin(a * 2.0 + ph[2]) + 2.0 * (t * turns % 1)
    square = lambda c: np.sign(c) * np.abs(c) ** 0.62
    rows = []
    for k in np.linspace(-1, 1, 6 if f.hi else 3):
        sag = 2.5 * (1 - k * k)
        x = BORE + square(np.cos(a)) * (37 + lay + sag)
        z = square(np.sin(a)) * (62 + lay + sag)
        rows.append(np.stack([x, -(at + k * wide * 0.5), z], 1))
    g = np.stack(rows, 1)
    ribbon(g, a * 48, wide)
    # The loose end
    n = 34 if f.hi else 8
    t = np.linspace(0, 1, n)
    end = g[-1].mean(0)
    rows = [np.stack([end[0] + 10 * np.sin(t * 5) + 4 * k, end[1] - 26 * t + k * 13 * (1 - 0.35 * t) + 6 * np.sin(t * 7), end[2] - 10 - 168 * t], 1) for k in np.linspace(-1, 1, 5 if f.hi else 3)]
    ribbon(np.stack(rows, 1), t * 170, np.full(n, 25.0))


def ribbon(g, along, wide):
    m, k, _ = g.shape
    fs = [(i * k + j, i * k + j + 1, (i + 1) * k + j + 1, (i + 1) * k + j) for i in range(m - 1) for j in range(k - 1)]
    v = np.linspace(-0.5, 0.5, k)
    plan = np.stack(np.broadcast_arrays(np.asarray(along)[:, None], v[None] * np.asarray(wide)[:, None]), -1).reshape(-1, 2)
    hem = np.broadcast_to((np.abs(v) * 2) ** 3, (m, k)).reshape(-1)
    p = g.reshape(-1, 3)
    mid = g.mean(1)
    nr = np.cross(np.gradient(mid, axis=0), g[:, -1] - g[:, 0])
    nr = nr / np.maximum(np.linalg.norm(nr, axis=1, keepdims=True), 1e-6)
    nr = np.repeat(nr, k, 0)
    crest = np.full(len(p), 0.55) + 0.25 * np.sin(np.repeat(np.asarray(along), k) * 0.09)
    tone = np.stack([crest, hem], 1)
    s.add(p + nr * 1.2, fs, "shroud", 0, True, plan, tone)
    s.add(p - nr * 1.2, [tuple(reversed(q)) for q in fs], "shroud", 0, True, plan, tone)


def induction():
    """What the coil shader lights, in the order the shot runs."""
    for i in range(6):
        a = 364 + 49 * i
        for sx in (-1, 1):
            for sz in (-1, 1):
                x = 25.2 - (a - 330) / 360 * 4
                box((BORE + sx * x, -a, sz * 12), (2.4, 34, 5.5), "window", 0.6)
    for sz in (-1, 1):
        box((BORE, -716, sz * 15.5), (20, 34, 2.4), "window", 0.5)
    turned((BORE, -690, 0), F, [(0, 9), (3, 9)], "window", 0.5, 24)


# ------------------------------------------------------------------ the wheel

HUB = (-154, 411)
SPIN = (-154, 631)


def crescent(r0, r1, a0, a1, n=20, lean=0.0):
    """An axe's outline about the stowed wheel's centre, in (forward, up)."""
    c = 411 - (631 - 411)
    out = [(c + r1 * cos(q), r1 * sin(q)) for q in np.linspace(a0, a1, n)]
    inn = [(c + r0 * cos(q) + lean, r0 * sin(q)) for q in np.linspace(a1, a0, n)]
    return out + inn


def cassette():
    for at in (95, 326):
        saddle(-60, -128, at)
    away = s.inside((-154, -200, 0))
    # Two cheeks, shaped by what they sheathe: axe heads, open below
    c = 191
    head = [(c + 168 * cos(q), 168 * sin(q)) for q in np.linspace(-2.5, -0.62, 16)]
    back = [(352, -52), (452, -34), (462, 30), (366, 66), (300, 122), (188, 138), (76, 112), (22, 46), (30, -40)]
    for x, side in ((-186, -1), (-122, 1)):
        surf = wall(x)
        honed(head + back, surf, 11, 20, "gunplate" if side < 0 else "black", away, seat=0, lip=2, keen=lambda a, b: b < -60)
        fasten(surf, [(66, 82), (188, 106), (300, 88), (430, -16), (430, 14)], 8, away, 11)
    # The scabbard's spine: what the cheeks are bolted through
    for a, h in ((66, 82), (188, 106), (300, 88), (52, -22)):
        cyl((-186, -a, h), (-122, -a, h), 13, "joint", 1.5, 24)
    skin([[(-154 + x, -a, h) for x, h in ((-26, h0), (26, h0), (26, h1), (-26, h1))] for a, h0, h1 in ((40, 30, 70), (90, 84, 116), (190, 108, 134), (290, 92, 118), (350, 40, 66))], "void", 2)
    # Outside: the drive, belted, under a guard with the maker's tally on it
    turned((-197, -c, 0), -X, [(0, 74), (6, 78), (20, 78), (26, 66)], "joint", 2, 48)
    turned((-223, -c, 0), -X, [(0, 50), (10, 46), (14, 30)], "black", 1.6, 40)
    turned((-237, -c, 0), -X, [(0, 21), (7, 19)], "steel", 1.2, 6)
    if f.hi:
        for i in range(12):
            q = i * pi / 6
            bolt((-223, -(c + 63 * cos(q)), 63 * sin(q)), -X, 5)
    ram((-206, -286, 28), (-206, -424, 6), 15, "black")
    hose([(-214, -118, 40), (-222, -60, 74), (-160, 10, 60), (-92, 24, 28), (-58, -40, 20)], 11, "cable", 26)
    hose([(-206, -130, -36), (-212, -60, -40), (-150, 14, -30), (-80, 20, -20)], 9, "rubber", 20)
    for x in (-196, -112):
        turned((x + (9 if x < -154 else -9), -411, 0), (-X if x < -154 else X), [(0, 40), (12, 42), (20, 30)], "joint", 1.6, 36)
        turned((x + (-11 if x < -154 else 11), -411, 0), (-X if x < -154 else X), [(0, 18), (6, 16)], "steel", 1, 6)


def fork():
    """Two forged tines that swing the wheel out."""
    away = s.inside((-154, -520, 0))
    for x, side in ((-172, -1), (-136, 1)):
        surf = wall(x)
        shell([(378, -22), (398, -36), (430, -40), (520, -20), (628, -30), (664, -18), (672, 0), (664, 18), (628, 30), (520, 22), (430, 44), (394, 36), (376, 18)], surf, 9, "black", away, 8, 2.6)
        honed([(448, -14), (520, -7), (596, -10), (596, 10), (520, 8), (448, 16)], surf, 5, 5, "joint", away, seat=9, keen=lambda a, b: False)
    cyl((-184, -411, 0), (-124, -411, 0), 25, "steel", 1.5, 32)
    for x, d in ((-181, -X), (-127, X)):
        turned((x, -631, 0), d, [(0, 34), (5, 34), (9, 24)], "joint", 1.4, 32)
        turned((x, -631, 0), d, [(8, 14), (15, 12)], "steel", 1, 6)


def disc():
    """Thin, plain, ground right to the edge. No teeth: it isn't a carpenter's."""
    c = (-154, -631, 0)
    n = 96 if f.hi else 48
    q = np.linspace(0, 2 * pi, n, endpoint=False)
    circle = lambda r, x: [(-154 + x, -631 + r * cos(a), r * sin(a)) for a in q]

    def face(r0, x0, r1, x1, mat):
        ro = np.array(circle(r0, x0) + circle(r1, x1))
        fs = [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)]
        if x0 < 0 or x1 < 0:
            fs = [tuple(reversed(k)) for k in fs]
        s.add(ro, fs, mat, 0, True)

    for sx in (-1, 1):
        face(112, sx * 3.2, 154, sx * 0.0001, "wheel")
        face(104, sx * 2.2, 112, sx * 3.2, "black")
        face(40, sx * 2.2, 104, sx * 2.2, "black")
        turned((-154 + sx * 2.2, -631, 0), sx * X, [(0, 42), (6, 42), (12, 34)], "steel", 1.2, 40)
        if f.hi:
            for i in range(6):
                a = i * pi / 3
                bolt((-154 + sx * 9, -631 + 36 * cos(a), 36 * sin(a)), sx * X, 5)
        # Three slots cut through it, so you can see that it's turning
        for i in range(3):
            a0 = i * 2 * pi / 3
            pts = [(r * cos(a0 + w), r * sin(a0 + w)) for r, w in ((92, 0.10), (92, 0.5), (92, 0.9), (76, 1.06), (62, 0.8), (62, 0.45), (74, 0.16))]
            vs = [(-154 + sx * 2.9, -631 + a, b) for a, b in pts]
            s.add(vs, [tuple(range(7)) if sx < 0 else tuple(reversed(range(7)))], "void", 0, False)


GUN = {
    "Rail": dict(make=rail),
    "Induction": dict(make=induction, parent="Rail"),
}
SAW = {
    "Cassette": dict(make=cassette),
    "Hinge": dict(make=fork, pivot=(-154, -411, 0), parent="Cassette"),
    "Disc": dict(make=disc, pivot=(-154, -631, 0), parent="Hinge"),
}


def both():
    """On the arms of nothing, for a look at them."""
    for kit, m in ((GUN, s.shift(-260, 200, 930)), (SAW, s.shift(160, 200, 500))):
        for name, part in kit.items():
            f.hold(name, m)
            part["make"]()
