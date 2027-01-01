"""HK-09's weapons: a shard gun and a headsman's wheel. (The long gun before it
is still the HK-09F's.)

Forearm coordinates as the game mounts them: x out to the robot's left, y back
along the forearm (-Y is where the hand is), z up; the elbow is the origin.
What the game drives keeps its place: the bore at x = 205, the coil windows
between 340 and 680, the hinge at 411, the spindle at 631, the wheel's 154.
"""

from math import cos, pi, sin

import numpy as np
from mathutils import Matrix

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


# ------------------------------------------------------------------ the shard gun
#
# The K-40 Splinter's accelerator (raw_assets/weapons/splinter), as a crew puts
# one on a machine: no stock, no grips, laid along the top of the forearm so the
# arm comes up to the lens the way a man shoulders a rifle. The same open build:
# raked vertebrae with the windings bare between them, two cans where a stock
# would be, the blades standing in an open rack, four ground prongs.
# What the game drives keeps its place (src/ai/hk09/armament.gd): the bore at
# SX, SH; the lamps every PITCH from FIRST; the sight line 118 over the bore.

SX, SH = 72, 146
FIRST, PITCH = 232, 57
COUNT = 5
RAKE = 0.26
SIGHT = 118


def slab(a0, a1, w, h0, h1, mat, corner=4, x=0.0, edge=1.6, rake=0.0, w1=None):
    """A block on the bore: from a0 to a1 along it, leaning `rake` into the shot."""
    def ring_(a, w):
        b = w / 2
        r = min(corner, b * 0.9, (h1 - h0) * 0.45)
        pts = [(-b + r, h0), (b - r, h0), (b, h0 + r), (b, h1 - r), (b - r, h1), (-b + r, h1), (-b, h1 - r), (-b, h0 + r)]
        return [(SX + x + i, -(a + h * rake), SH + h) for i, h in pts]
    skin([ring_(a0, w), ring_(a1, w1 or w)], mat, edge)


def tablet(a, x, h, size, mat, edge=0.8, turn=0.0):
    """A small block by its middle: size along the bore, across, up."""
    box((SX + x, -a, SH + h), (size[1], size[0], size[2]), mat, edge, rot(turn, "X"))


def post(pts, x, w, mat, edge=1.4):
    """A flame-cut plate standing along the bore. pts: (forward, up) from the bore."""
    lay = lambda q: [(SX + q, -a, SH + h) for a, h in pts]
    skin([lay(x - w / 2), lay(x + w / 2)][:: 1], mat, edge)


def stud(a, x, h, r=6.5, mat="joint"):
    d = X if x > 0 else -X
    if f.hi:
        disk((SX + x, -a, SH + h), d, r, 3.4, mat, 0.6, 20)
        disk((SX + x + (3 if x > 0 else -3), -a, SH + h), d, r * 0.55, 0.8, "void", 0.2, 6)


def prong(stations, spin):
    """Flat on the bore, ground to a chisel outside. a, near, far, half widths."""
    c, n = cos(spin), sin(spin)
    rows = []
    for a, near, far, wide, top in stations:
        knee = near + (far - near) * 0.42
        rows.append([(SX + y * c - o * n, -a, SH + y * n + o * c) for y, o in ((-wide, near), (wide, near), (wide, knee), (top, far), (-top, far), (-wide, knee))])
    skin(rows, "prong", 0.7)


def cradle():
    """Two forged straps off the forearm's own hard points, over the top of it."""
    for a in (94, 345):
        # The foot on the outboard hard point, the arch, and the saddle the gun lies in
        box((92, -a, 6), (30, 58, 104), "joint", 3, IDENTITY, 12)
        for h in (-34, 42):
            nut((107, -a, h), X, 9)
        skin([[(x, -(a + d), h) for x, h in ((84, 44), (110, 44), (116, 70), (106, 92), (40, 92), (34, 80), (80, 76))] for d in (-25, 25)], "black", 2.4)
        box((SX, -a, 91), (86, 54, 13), "joint", 2)
        for sx in (-1, 1):
            nut((SX + sx * 34, -a - 16, 97), Z, 7)
            nut((SX + sx * 34, -a + 16, 97), Z, 7)
        # A hook under the inboard edge, so a shot can't lift it
        skin([[(x, -(a + d), h) for x, h in ((34, 92), (44, 92), (44, 76), (24, 66), (16, 71), (30, 80))] for d in (-17, 17)], "black", 1.6)
    # The key it recoils along
    box((SX, -215, 96), (30, 420, 8), "steel", 1.4)
    for sx in (-1, 1):
        cyl((SX + sx * 27, 20, 99), (SX + sx * 27, -130, 99), 8, "chrome", 0.8, 18)
    # What it draws comes up out of the elbow, tied down, sheathed where it bends
    hose([(52, 62, -24), (30, 96, 30), (40, 92, 82), (SX - 14, 62, 108), (SX - 16, 10, 108)], 12, "rubber", 22)
    hose([(66, 58, -40), (76, 112, 10), (84, 110, 74), (SX + 14, 66, 110), (SX + 16, 10, 110)], 10, "cable", 26)
    for p, d in (((31, 95, 34), Z), ((79, 112, 40), Z)):
        clamp(p, d, 13, 9, "steel")


def carbine():
    # One billet, cheek plates bolted over it, the supply bus running past their windows
    slab(-172, 196, 60, -40, 40, "bareplate", 7, edge=2.0)
    away = s.inside((SX, -10, SH))
    for sx in (-1, 1):
        surf = field(lambda a, b, sx=sx: (np.full(np.shape(a), SX + sx * 30.0), -np.asarray(a, float), SH + np.asarray(b, float)))
        honed([(-178, 30), (-166, 40), (34, 40), (56, 26), (56, -26), (36, -46), (-120, -46), (-178, -14)], surf, 9, 6, "gunplate", away, keen=lambda a, b: b > 34)
        for a in (-132, -88, -44):
            pts = [(a - 16, -4), (a + 10, -4), (a + 20, 23), (a - 6, 23)]
            lay = lambda d, pts=pts, sx=sx: [(SX + sx * (39.2 + d), -q, SH + h) for q, h in pts]
            skin([lay(0), lay(0.8)], "void", 0)
            tablet(a + 2, sx * 39.6, 9, (22, 3, 10), "copper", 0.6)
        for a, h in ((-160, 26), (-160, -8), (-104, -35), (6, -36), (40, 16)):
            stud(a, sx * 39, h)
        # Trunnion: takes the sight, the first stage and the shot
        slab(58, 196, 18, -42, 54, "bareplate", 5, sx * 36, 1.8)
        tablet(84, sx * 46.5, -6, (22, 6, 26), "varnish", 1.0)
        tablet(116, sx * 47, -7, (70, 5, 11), "copper", 0.8)
        for a, h in ((84, 1), (84, -13), (143, -7)):
            stud(a, sx * 50, h, 5)
        for a, h in ((108, -32), (172, -32)):
            stud(a, sx * 45, h, 7.5, "steel")
        hose([(SX + sx * 30, 196, SH - 16), (SX + sx * 46, 164, SH - 26), (SX + sx * 48, 90, SH - 30), (SX + sx * 47, 0, SH - 22), (SX + sx * 49, -90, SH - 24), (SX + sx * 46, -190, SH - 20)], 6.5, "cable", 0)
        # The feed dogs' slideway, and the can behind
        slab(-96, 30, 6, 23, 33, "void", 1, sx * 39)
        for a0, a1, r, m in ((-296, -190, 25, "can"), (-304, -290, 26, "varnish"), (-196, -182, 26, "varnish")):
            cyl((SX + sx * 27, -a0, SH - 2), (SX + sx * 27, -a1, SH - 2), r, m, 1.8, 36)
        for a in (-272, -216):
            clamp((SX + sx * 27, -a, SH - 2), Y, 26, 9, "steel")
        for a in (-250, -243, -236):
            ring((SX + sx * 27, -a, SH - 2), F, 25.8, 24, 2.4, "joint", 0.4)
        nut((SX + sx * 27, 304, SH - 2), Y, 9, mat="brass")
    tablet(-314, 0, -2, (6, 66, 12), "copper", 1)
    slab(-306, -176, 26, 20, 34, "gunplate", 4)
    s.louvres((SX, 173, SH + 8), 44, 26, 4, "joint", "void", rot(180, "Z"))
    accelerator()
    rack()
    gate()
    letters()


def accelerator():
    end = FIRST + PITCH * COUNT
    for h in (-1, 1):
        slab(190, end + 44, 26, 12 * h - 5, 12 * h + 5, "copper", 1, edge=0.6)
        slab(190, end + 30, 38, 22 * h - 4, 22 * h + 4, "ceramic", 1, edge=0.6)
    slab(196, end - 44, 56, -56, -40, "gunplate", 7)
    for i in range(COUNT):
        a = FIRST + PITCH * i
        # A vertebra leans into the shot; between two, the winding
        slab(a - 12, a + 12, 90, -46, 48, "bareplate", 15, edge=1.8, rake=RAKE)
        slab(a - 13, a + 13, 58, 40, 52, "joint", 4, edge=1.2, rake=RAKE)
        for sx in (-1, 1):
            post([(a - 15, -30), (a + 3, -30), (a + 14, 30), (a - 4, 30)], sx * 47, 8, "gunplate", 1.3)
            stud(a - 5, sx * 51, -20, 6)
            stud(a + 5, sx * 51, 20, 6)
            tablet(a, sx * 50.6, 0, (17, 2.4, 10), "void", 0.4)
        for sx in (-1, 1):  # the dorsal blades
            post([(a - 20, 51), (a + 20, 51), (a + 32, 74), (a + 14, 74), (a - 12, 58)], sx * 15, 4.5, "prong", 0.9)
        tablet(a, 0, 54, (30, 34, 5), "joint", 0.8)
        if i < COUNT - 1:
            winding(a + PITCH / 2, 11)
    winding(FIRST - 27, 7)
    for sx in (-1, 1):
        tube([(SX + sx * 24, -(FIRST - 8), SH + 55), (SX + sx * 24, -(end - 30), SH + 55)], 3.4, "steel", 10)
    # The collar, and four prongs the blade leaves between with the field still on it
    slab(end - 28, end + 4, 94, -52, 54, "gunplate", 17, edge=2.0, rake=RAKE)
    for sx in (-1, 1):
        for h in (-33, 33):
            stud(end - 12 + h * RAKE, sx * 47, h, 8.5, "steel")
            tablet(end + 9, sx * 20, h * 1.15, (12, 13, 13), "steel", 1.4)
    prong([(end - 8, 8, 40, 20, 13), (end + 18, 8, 37, 20, 11), (end + 62, 8, 26, 15.5, 7), (end + 112, 8.5, 11, 4, 2)], 0)
    prong([(end - 8, 8, 40, 20, 13), (end + 16, 8, 36, 20, 11), (end + 50, 8, 25, 15.5, 7), (end + 92, 8.5, 11, 4, 2)], pi)
    for sx in (-1, 1):
        prong([(end - 8, 24, 44, 13, 7), (end + 12, 24, 41, 13, 6.5), (end + 40, 25, 34, 9, 4), (end + 64, 26, 28.5, 2.6, 1.2)], -sx * pi / 2)


def winding(a, n):
    """Bare copper strip on edge round a varnished former."""
    step = 2.9
    w = n * step
    slab(a - w / 2 - 1, a + w / 2 + 1, 66, -32, 34, "varnish", 11, edge=0.8, rake=RAKE)
    if f.hi:
        for k in range(n):
            at_ = a + (k - (n - 1) / 2) * step
            slab(at_ - 1.05, at_ + 1.05, 77, -38, 40, "winding", 15, edge=0.5, rake=RAKE)
    else:
        slab(a - w / 2, a + w / 2, 77, -38, 40, "winding", 15, rake=RAKE)


RACK = (-252, 44)


def rack():
    """The open magazine: walls, straps and a rake. The blades are made apart (`blades`)."""
    a0, a1 = RACK
    slab(a0, a1, 64, 40, 54, "gunplate", 3)
    for sx in (-1, 1):
        post([(a0, 52), (a1, 52), (a1, 84), (-16, 84), (-28, 76), (a0 + 20, 76), (a0, 86)], sx * 29, 5, "bareplate", 1.1)
        for a in range(-214, -40, 38):
            tablet(a, sx * 32, 64, (26, 2, 9), "void", 0.3, 24)
        tablet((a0 - 20) / 2, sx * 25, 76, (a0 * -1 - 20, 7, 3), "bareplate", 0.8)
    slab(-20, a1, 66, 54, 90, "bareplate", 6, edge=1.5)
    slab(-20, a1 + 2, 42, 88, 95, "gunplate", 2)
    if f.hi:
        for a in (-8, 3, 14, 25, 36):
            for sx in (-1, 1):
                tablet(a, sx * 33, 71, (4.6, 3.4, 26), "gunplate", 0.6, 17)
    slab(a0 - 12, a0 + 22, 68, 40, 90, "gunplate", 7, edge=1.6)
    stud(a0 + 6, 34, 66, 6)
    stud(a0 + 6, -34, 66, 6)
    for a in (-186, -112, -38):
        tablet(a, 0, 88, (7, 56, 2.6), "bareplate", 0.6)
        for sx in (-1, 1):
            tablet(a, sx * 29, 82, (7, 5, 13), "bareplate", 0.6)
    tablet(-116, 0, 56.5, (230, 46, 1.4), "void", 0)


def gate():
    """The sight: two blades and a pane, no roof. A man crossing it is never hidden."""
    for sx in (-1, 1):
        # They lean into the shot like everything else on it
        wing = [(58, 48), (150, 48), (163, 84), (174, 134), (168, 146), (136, 146), (110, 112), (80, 86), (58, 76)]
        post(wing, sx * 43, 9, "bareplate", 2.0)
        post([(64, 54), (104, 54), (108, 84), (136, 118), (158, 118), (163, 139), (139, 139), (114, 106), (84, 80), (64, 71)], sx * 48.4, 2.6, "gunplate", 0.8)
        post([(114, 62), (142, 62), (154, 110), (138, 110), (116, 82)], sx * 48.0, 1.6, "void", 0.2)
        tablet(136, sx * 49.0, 86, (4, 2.4, 46), "copper", 0.5, -13)
        stud(80, sx * 49.6, 64, 6, "steel")
        # The dark inner cheek, the last thing the eye sees of it
        post([(106, 98), (152, 98), (160, 136), (156, 143), (140, 143), (112, 110)], sx * 37.6, 2.4, "rubber", 0.5)
        tablet(118, sx * 38.4, 118, (1.8, 2.6, 18), "ceramic", 0, -40)
    slab(62, 154, 82, 48, 88, "gunplate", 6, edge=1.7)
    slab(66, 150, 56, 86, 97, "bareplate", 4, edge=1.2)
    tablet(94, 0, 97.6, (26, 26, 2), "void", 0.3)
    tablet(61.5, 0, 91, (3, 50, 10), "void", 0.5)


def letters():
    """Struck by hand into the bare plate, where nobody could miss it."""
    for sx, key in ((1, "struck"), (-1, "strucker")):
        surf = field(lambda a, b, sx=sx: (np.full(np.shape(a), SX + sx * 45.0), np.asarray(a, float) * sx, SH + np.asarray(b, float)))
        at_ = -(sx * 132)
        honed([(at_ - 46, 8), (at_ + 46, 8), (at_ + 46, 46), (at_ - 46, 46)], surf, 1.0, 0.8, key, s.inside((SX, -132, SH)), keen=lambda a, b: False)


def lamps():
    """What the coil shader lights, in the order the shot runs."""
    for i in range(COUNT):
        for sx in (-1, 1):
            tablet(FIRST + PITCH * i, sx * 51.9, 0, (12, 1.4, 5), "window", 0.3)
    for i in range(COUNT):
        tablet(59.6, 18 - 9 * i, 91, (1.2, 6.6, 4.4), "window", 0.2)


def dogs():
    """They snatch the next blade down, four hundred times a minute."""
    for sx in (-1, 1):
        slab(-92, 20, 7, 24, 32, "prong", 1.4, sx * 42, 1.0)
        post([(18, 20), (40, 20), (40, 48), (28, 54), (18, 40)], sx * 42, 6, "prong", 1.0)


BLADES, RANK = 40, 5.6


def blades():
    """Unbaked, one mesh: UV.x is the blade's place from the front, plus .25 or .75 by face."""
    import bmesh
    import bpy
    from math import radians

    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    lean = radians(27)
    along, up = V((0, -cos(lean), sin(lean))), V((0, sin(lean), cos(lean)))
    for i in range(BLADES):
        root = V((SX + (11 if i % 2 else -11), (27 + i * RANK) + 6, SH + 58))
        mid = root + along * 13
        ring_ = [mid + up * 1.5, mid + V((9.4, 0, 0)), mid - up * 1.5, mid - V((9.4, 0, 0))]
        vs = [bm.verts.new(p * 0.001) for p in (*ring_, root + along * 38, root)]
        for k in range(4):
            n = (k + 1) % 4
            for tri, shade in (((vs[k], vs[n], vs[4]), 0.25), ((vs[n], vs[k], vs[5]), 0.75)):
                q = bm.faces.new(tri)
                for c in q.loops:
                    c[uv].uv = (i + shade, 0.5)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new("Blades")
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new("Blades", me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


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
SPLINTER = {
    "Cradle": dict(make=cradle),
    "Carbine": dict(make=carbine, parent="Cradle"),
    "Induction": dict(make=lamps, parent="Carbine"),
    "Dogs": dict(make=dogs, parent="Carbine"),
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


def raised():
    """The shard gun on its arm, as the kit frame has it, for a look."""
    import body

    turn = Matrix(((1, 0, 0, 0), (0, 0, 1, 0), (0, -1, 0, 0), (0, 0, 0, 1)))  # hanging down to reaching forward
    was, body.rot = body.rot, lambda d, axis: turn if axis == "X" else IDENTITY
    s.on(1)
    body.forearm(1, ".L", V((0, 0, 1000)))
    body.rot = was
    for name, part in SPLINTER.items():
        f.hold(name, s.shift(0, 0, 1000))
        part["make"]()
