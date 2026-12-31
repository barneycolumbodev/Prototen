"""What the HK-12 fights with: a pile driver on a pole, and a 20 mm.

Both are at their final size, not the chassis's drawing size. Origins, pivots
and reach are what src/ai/hk12/armament.gd expects: the hammer hangs from the
left hand with its haft up Z, the cannon turns on the middle of its slew ring,
both face -Y.
"""

from math import cos, pi, sin

import numpy as np

import shop as s
from body import IDENTITY, Cast, along_x, funnel, octagon, welded, world
from shop import V, X, Y, Z, beam, bolt, box, cyl, disk, f, hose, loft, nut, ram, ring, rot, shift, skin, spline, tube, turned

HEAD = 1306
TRUNNION = 176


def P(x, ahead, up):
    return V((x, -ahead, up))


# ------------------------------------------------------------------ the hammer


def hammer():
    """Taken off a drop hammer: ram, cylinder and breech block, with the haft
    let through the block and two rocket motors where the crosshead was."""
    haft()
    block()
    anvil()
    motors()


def haft():
    turned((0, 0, -300), Z, [(0, 31), (6, 33), (1440, 33), (1450, 31)], "gun", 1.5, 36)
    for h, length in ((-20, 300), (640, 330)):
        # Rubber, moulded in rings and worn flat where the hands go
        n = int(length / 24)
        rows = []
        for i in range(n if f.hi else 1):
            a, b = (i * length / n, (i + 1) * length / n) if f.hi else (0, length)
            rows += [(a + 1, 37), (a + 4, 40), (b - 4, 40), (b - 1, 37)] if f.hi else [(0, 40), (length, 40)]
        turned((0, 0, h - length / 2), Z, rows, "rubber", 0, 32)
        for e in (-1, 1):
            turned((0, 0, h + e * (length / 2 + 12) - 13), Z, [(0, 40), (4, 47), (22, 47), (26, 40)], "iron", 2, 32)
            if f.hi:
                nut((0, -47, h + e * (length / 2 + 12)), -Y, 7, 6, "iron", "iron")
    # The heel: a counterweight, and a spike for doors
    octagon([(-304, 0, 0, 92, 92, 24), (-284, 0, 0, 118, 118, 32), (-218, 0, 0, 118, 118, 32), (-198, 0, 0, 92, 92, 24)], "cast", 5, ())
    turned((0, 0, -300), -Z, [(0, 40), (22, 34), (30, 28), (98, 5)], "face", 2, 8)
    # Conduits up the haft, clipped, not straight
    for x in (-1, 1):
        hose([(x * 20, -36, 182), (x * 27, -45, 236), (x * 25, -46, 330), (x * 28, -44, 402), (x * 20, -35, 462)], 9, "rubber", 12)
        hose([(x * 22, -38, 836), (x * 32, -56, 900), (x * 45, -76, 1010), (x * 52, -98, 1136)], 11, "rubber", 13)
    for h in (246, 330, 398):
        s.clamp((0, 0, h), Z, 42, 20, "iron", (0.4, 1, 0))
        box((0, -40, h), (78, 26, 18), "iron", 3)
    # A splice: somebody has had to weld this back together
    if f.hi:
        s.bead([(34 * cos(q), 34 * sin(q), 508 + 3 * sin(q * 2)) for q in np.linspace(0, 2 * pi, 20)], 5.5, "weld", 7)
    # The socket
    octagon([(842, 0, 0, 92, 92, 24), (870, 0, 0, 104, 108, 28), (1010, 0, 0, 122, 142, 32), (1148, 0, 0, 176, 236, 44)], "cast", 6, (0, 1))
    for x in (-1, 1):
        s.flank([(-(38), 892), (38, 892), (112, 1096), (112, 1160), (-126, 1160), (-126, 1096)], x * 80 + 10, 20, "iron", 4)
        for a, h in ((0, 940), (66, 1104), (-76, 1104)):
            nut((x * 90, -a, h), X * x, 13, 11, "iron", "iron")


def block():
    """The breech ring. One forging, with the hammer scale still on it."""
    cast = Cast([(1132, 0, 0, 104, 128), (1160, 0, 2, 124, 150), (1306, 0, 4, 130, 158), (1452, 0, 2, 124, 150), (1482, 0, 0, 102, 126)], 5.5)
    cast.make("iron", 64, 12, 12)
    for x in (-1, 1):
        # Cheek slab with a slot stepped down to the bank inside it
        m = rot(90 * x, "Z")
        funnel(
            (x * 112, 6, HEAD),
            [(270, 300, 8, 44), (266, 296, -26, 44), (246, 276, -36, 34), (166, 68, -36, 12), (160, 62, -24, 10), (150, 52, -24, 9), (142, 46, 4, 8), (142, 46, 8, 8)],
            "olive", 4, m,
        )
        box((x * 109, 6, HEAD), (8, 150, 56), "void", 0)
        for k in (-36, 0, 36):
            box((x * 124, 6 + k, HEAD), (22, 10, 50), "iron", 2)
        if f.hi:
            for a in (-104, 104):
                for h in (-118, 118):
                    nut((x * 147, 6 + a, HEAD + h), X * x, 12, 11, "iron", "iron")
                nut((x * 147, 6 + a, HEAD), X * x, 10, 9, "iron", "iron")
        # Tie rods from the crosshead to the front plate, the way a drop hammer has
        for h in (-1, 1):
            cyl((x * 118, 186, HEAD + h * 176 * 0.86), (x * 118, -206, HEAD + h * 176 * 0.86), 13, "gun", 1.5, 24)
            for y in (-206, 186):
                nut((x * 118, y, HEAD + h * 151), Y * (-1 if y < 0 else 1), 21, 20, "iron", "iron")
    along_x([(x, [(-112, 1476), (-92, 1506), (92, 1506), (118, 1476)]) for x in (-74, 74)], "olive", 5)
    if f.hi:
        for i in range(4):
            box((0, -54 + i * 36, 1508), (96, 14, 9), "void", 0)
        s.grab((-54, 104, 1488), (54, 104, 1488), (0, 14, 26), 8, "iron")


def anvil():
    """The ram, out at the end of its stroke, and what it hits with."""
    c = P(0, 146, HEAD)
    turned(c, -Y, [(0, 168), (12, 178), (52, 178), (62, 168), (62, 138), (72, 132), (72, 116)], "cast", 5, 56)
    if f.hi:
        for i in range(12):
            q = 2 * pi * (i + 0.5) / 12
            nut(c + V((157 * cos(q), -62, 157 * sin(q))), -Y, 11, 10, "iron", "iron")
    # The gland, dark, with the light getting out round it
    turned(P(0, 210, HEAD), -Y, [(0, 114), (70, 114)], "gun", 0, 48)
    # The head: forged square, mushroomed at the lip from use
    rows = []
    for a, r, p in ((262, 150, 2.4), (274, 172, 3.0), (352, 180, 3.6), (396, 186, 3.4), (414, 182, 3.2), (426, 164, 3.2)):
        n = 72 if f.hi else 16
        hoop = []
        for i in range(n):
            q = 2 * pi * (i + 0.5) / n
            u, v = cos(q), sin(q)
            lump = 1 + (0.012 * sin(q * 5 + 1) + 0.008 * sin(q * 11)) * (a > 380) if f.hi else 1
            hoop.append((r * np.sign(u) * abs(u) ** (2 / p) * lump, -a, HEAD + r * np.sign(v) * abs(v) ** (2 / p) * lump))
        rows.append(hoop)
    skin(rows[:4], "iron", 3, True)
    skin(rows[3:], "face", 2, True)
    # Teeth, cast in, half worn away
    for i in range(-2, 3):
        for j in range(-2, 3):
            if abs(i) == 2 and abs(j) == 2:
                continue
            x, h = i * 58, j * 58
            t = 17 - 2.2 * (f.rng.random() if f.hi else 0.5) - (4 if abs(i) + abs(j) < 2 else 0)
            loft_ahead(x, HEAD + h, 424, 42, 34, t)


def loft_ahead(x, h, start, w, tip, t):
    ring_ = lambda k, a: [(x + i, -a, h + j) for i, j in s.outline(k, k, k * 0.18)]
    skin([ring_(w, start), ring_(w, start + t * 0.35), ring_(tip, start + t)], "face", 2.5)


def motors():
    """Two solid motors on the back plate, and the spike between them."""
    box((0, 176, HEAD), (214, 40, 268), "iron", 7, IDENTITY, 0)
    for i in range(7):
        box((0, 194, HEAD - 114 + i * 38), (236, 46, 11), "burnt", 2)
    for h in (-78, 78):
        c = P(0, -204, HEAD + h)
        turned(c, Y, [(0, 66), (10, 74), (44, 74), (54, 62), (70, 52), (92, 56), (128, 76), (154, 86), (160, 84), (156, 80), (128, 70), (100, 50), (94, 46), (94, 0.5)], "burnt", 1.5, 44)
        ring(c + Y * 14, Y, 80, 72, 16, "iron", 2, 44)
        ring(c + Y * 128, Y, 86, 74, 9, "iron", 2, 44)
        for x in (-1, 1):
            hose([(x * 96, 148, HEAD + h * 1.42), (x * 116, 206, HEAD + h * 1.36), (x * 104, 256, HEAD + h * 1.16), (x * 60, 268, HEAD + h * 1.05)], 9, "burnt")
    skin([[(x * w, y, HEAD + z * h) for x, z in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for y, w, h in ((190, 34, 26), (298, 24, 18), (392, 3, 3))], "face", 2.5)


def core():
    """The light. Its own mesh: the game gives it a shader and drives it."""
    for x in (-1, 1):
        box((x * 116, 6, HEAD), (6, 138, 30), "neon", 0)
    turned(P(0, 236, HEAD), -Y, [(0, 117), (16, 117)], "neon", 0, 40)
    for h in (150, 474, 822):
        turned((0, 0, h - 3), Z, [(0, 36), (6, 36)], "neon", 0, 24)
    for h in (-78, 78):
        disk(P(0, -292, HEAD + h), Y, 44, 5, "neon", 0, 28)


# ------------------------------------------------------------------ the cannon


def ahead(up=TRUNNION):
    """A frame whose Z runs up the barrel and whose Y is up."""
    return f.base @ shift(0, 0, up) @ rot(90, "X")


def turret():
    """A two-armed fork cast in one piece on the slew ring, and the chute."""
    turned((0, 0, 0), Z, [(0, 92), (0, 100), (20, 100), (28, 92), (28, 40), (0, 40)], "iron", 2.5, 56, True, 24)
    foot = Cast([(24, 0, 0, 90, 88), (44, 0, 0, 88, 84), (66, 0, 0, 80, 66)], 3.0)
    foot.make("cast", 48, 12, 5)
    if f.hi:
        for i in range(14):
            q = 2 * pi * i / 14
            nut((94 * cos(q), 94 * sin(q), 24), Z, 5.5, 5, "iron", "iron")
    for x in (-1, 1):
        pts = [(-76, 34), (74, 34), (70, 104), (48, 196), (26, 222), (-26, 222), (-50, 196), (-72, 104)]
        welded([[(x * a, y * k, 128 + (z - 128) * k) for y, z in pts] for a, k in ((76, 1), (98, 1), (106, 0.90))], "cast", 5, ())
        turned((x * 100, 0, TRUNNION), X * x, [(0, 40), (8, 40), (13, 34), (13, 0.5)], "iron", 2, 36, False, 16)
        nut((x * 112, 0, TRUNNION), X * x, 17, 9, "iron", "iron")
        if f.hi:
            for y, z in ((-52, 62), (52, 62), (-44, 128), (44, 128)):
                nut((x * 105, y, z), X * x, 7, 6, "iron", "iron")
    # Armoured link chute: segments that lap, bending up to the breech
    path = [(26, 196, -74), (28, 206, -10), (31, 202, 52), (36, 176, 112), (42, 132, 156), (44, 84, 176)]
    n = 13
    p = spline(path, n)
    t, *_ = s.sweep(p, (1, 0, 0))
    for i in range(n):
        a, b = V(p[i]), V(p[i + 1])
        d = (b - a).normalized()
        u = X
        v = d.cross(u).normalized()
        for w, h, k, mat in ((104, 54, 0.62, "iron"), (92, 44, 1.04, "gun")):
            rings = [[a + d * ((b - a).length * q) + u * x + v * y for x, y in s.outline(w, h, 8)] for q in (0.0, k)]
            if f.hi or mat == "iron":
                skin(rings, mat, 1.5)


def cradle():
    """A mantlet the size of a dustbin lid, and the gun behind it."""
    with world(ahead()):
        body = Cast([(-262, 0, 14, 44, 46), (-232, 0, 14, 60, 64), (-60, 0, 8, 68, 80), (120, 0, 4, 68, 80)], 4.2)
        body.make("gun", 56, 12, 8)
        # Slab, cut and welded: a wedge to every side of the bore
        octagon([(86, 0, 6, 190, 176, 44), (104, 0, 6, 222, 204, 52), (134, 0, 5, 222, 204, 52), (196, 0, 0, 150, 142, 42), (218, 0, 0, 128, 126, 40)], "cast", 5, (0, 1, 2, 3))
        # Jacket: a sleeve drilled for air, stepping down to a collar
        turned((0, 0, 214), Z, [(0, 62), (14, 62), (22, 54), (316, 50), (322, 56), (346, 56), (346, 36), (0, 36)], "gun", 1.5, 40, True, 16)
        for z in (300, 388, 476):
            turned((0, 0, z), Z, [(0, 54), (3, 58), (21, 58), (24, 54)], "iron", 1.5, 40, False, 16)
        if f.hi:
            for j, z in enumerate((264, 346, 434, 516)):
                for i in range(8):
                    q = 2 * pi * (i + 0.5 * (j % 2)) / 8
                    d = V((cos(q), sin(q), 0))
                    disk(V((0, 0, z)) + d * 45.5, d, 11, 7, "void", 0, 20)
        # Recuperators under it
        for x in (-1, 1):
            cyl((x * 38, -74, 176), (x * 38, -74, 366), 18, "iron", 2.5, 28)
            cyl((x * 38, -74, 366), (x * 38, -74, 436), 10, "chrome", 1, 20)
            box((x * 38, -62, 440), (30, 52, 20), "iron", 3)
        # Grenade scars and lifting eyes on the snout
        if f.hi:
            for x, y in ((-82, 62), (82, 62), (-82, -58), (82, -58)):
                nut((x, y, 172), V((x * 0.006, y * 0.006, 1)), 9, 8, "iron", "iron")
    for x in (-1, 1):
        # Side plates over the action
        s.flank([(-104, 128), (-92, 214), (214, 214), (236, 190), (236, 146), (196, 118), (-88, 118)], x * 68 + 7, 14, "olive", 3)
        if f.hi:
            for y, z in ((-78, 138), (-78, 200), (190, 200), (190, 134), (90, 206), (90, 128)):
                nut((x * (75 if x > 0 else 75), y, z), X * x, 6.5, 6, "iron", "iron")
    if f.hi:
        for i in range(5):
            box((74, 108 + i * 22, 184), (5, 11, 44), "void", 0, rot(20, "X"))
    # The chain drive's motor, and the port the hulls fall from
    turned((-96, 62, TRUNNION - 12), Y, [(0, 34), (8, 42), (160, 42), (168, 36), (188, 32), (188, 0.5)], "iron", 2, 36, False, 14)
    if f.hi:
        for i in range(8):
            turned((-96, 80 + i * 17, TRUNNION - 12), Y, [(0, 41), (2, 45), (8, 45), (10, 41)], "iron", 0.8, 36)
    box((-72, -44, TRUNNION + 22), (12, 84, 40), "void", 0)
    # Feed cover, latched
    along_x([(x, [(196, 244), (180, 270), (-60, 270), (-84, 244)]) for x in (-50, 50)], "olive", 4)
    if f.hi:
        for i in range(5):
            box((0, 40 + i * 24, 272), (66, 9, 6), "iron", 1.5)
        s.grab((-26, 168, 262), (26, 168, 262), (0, 6, 24), 6, "iron")
    # The gunner's box: day sight and rangefinder behind stepped openings
    z = TRUNNION + 126
    skin([[(x, y, z + h) for x, y in ((-82 + k, -46), (42 - k, -46), (42 - k, -164), (-82 + k, -164))] for h, k in ((-34, 10), (-22, 0), (28, 0))], "cast", 5)
    skin([[(x, y, z + 28) for x, y in ((-92, -46), (52, -46), (52, -206), (-92, -206))], [(x, y, z + 44) for x, y in ((-88, -46), (48, -46), (48, -196), (-88, -196))]], "olive", 3.5)
    for x, w in ((-46, 60), (18, 46)):
        funnel((x, -160, z), [(w, 56, 8, 5), (w, 56, -28, 5), (w - 12, 44, -28, 4), (w - 14, 42, -16, 4), (w - 20, 36, -16, 3), (w - 20, 36, 8, 3)], "cast", 2)
    box((-20, -40, TRUNNION + 88), (96, 60, 30), "iron", 3)


def barrel():
    with world(ahead()):
        # Fluted for half its length, then plain to the brake
        n = 48 if f.hi else 16
        rings = []
        for z, r, cut in ((214, 34, 0), (548, 34, 0), (566, 31, 0), (584, 31, 3.6), (770, 28.5, 3.4), (788, 28.5, 0), (806, 28.5, 0)):
            rings.append([((r - cut * (0.5 + 0.5 * cos(8 * q)) ** 0.6 if f.hi else r - cut * 0.4) * cos(q), (r - cut * (0.5 + 0.5 * cos(8 * q)) ** 0.6 if f.hi else r - cut * 0.4) * sin(q), z) for q in (2 * pi * i / n for i in range(n))])
        skin(rings, "gun", 0, True)
        # Two-baffle brake, cut from a block and open at the sides
        turned((0, 0, 796), Z, [(0, 34), (6, 40), (26, 40), (32, 36)], "iron", 2, 36, False, 16)
        for z0, z1, a, b in ((826, 846, 50, 40), (880, 898, 54, 42), (930, 946, 46, 38)):
            skin([[(x * k, y * k, z) for x, y in s.outline(a * 2, b * 2, 22)] for z, k in ((z0, 0.94), (z0 + 5, 1), (z1 - 5, 1), (z1, 0.92))], "gun", 2)
        for y in (-1, 1):
            box((0, y * 31, 886), (54, 16, 116), "gun", 3)
        cyl((0, 0, 820), (0, 0, 936), 19, "void", 0, 20)
        disk((0, 0, 944), Z, 17, 2.4, "void", 0, 24)
        ring((0, 0, 943), Z, 27, 16.5, 5, "gun", 1.5, 32)


def lens():
    """Behind the openings: the glass the game lights up as it charges."""
    z = TRUNNION + 126
    # The day sight is a slit like the one in the head; the rangefinder is dead glass
    box((-46, -168, z), (40, 4, 36), "lens", 0)
    box((-46, -171, z), (36, 4, 15), "sight", 0.6)
    box((-46, -174, z), (24, 2, 5), "ember", 0.4)
    disk((18, -168, z), -Y, 13, 4, "lens", 0.4, 28)
    ring((18, -170, z), -Y, 13, 10.5, 5, "iron", 0.6, 28)


HAMMER = {
    "Hammer": dict(make=hammer),
    "Core": dict(make=core, parent="Hammer"),
}
CANNON = {
    "Turret": dict(make=turret),
    "Cradle": dict(make=cradle, pivot=(0, 0, TRUNNION), parent="Turret"),
    "Barrel": dict(make=barrel, pivot=(0, -214, TRUNNION), parent="Cradle"),
    "Lens": dict(make=lens, pivot=(0, 0, TRUNNION), parent="Cradle"),
}


def _show(kit, m):
    for name, part in kit.items():
        f.hold(name, m)
        part["make"]()


def pole():
    _show(HAMMER, shift(0, 0, 420))


def gun():
    _show(CANNON, shift(0, 0, 1040))


def armed():
    """The whole of it, at the chassis's size, for a look."""
    import body
    from mathutils import Matrix

    body.body()
    _show(CANNON, shift(402, 150, 2392) @ Matrix.Scale(1 / 1.07, 4))
