"""The House: a courtyard house round a lotus pool, white walls under turquoise tile.

Every room has at least two ways out, most a door and a window. Outer walls are
masonry and stop rounds; the partitions, screens, shutters and doors don't. A
watch passage runs behind the bedrooms, with one-way glass into each of them.
"""
import math

import numpy as np

import arch as ar
import furniture as fu
import machines as ma
import props as pr
from ikit import rot_z
from plan import HOUSE_Z as Z
from props import AQUA, At, BLACK, CREAM, DARK, GOLD, LINEN, NAVY, STEEL, TEAK, WHITE

T = 0.3          # outer walls
P = 0.15         # partitions
TOP = Z + 3.5    # wall heads, underside of the roof slabs
CEIL = Z + 3.28
GLAZE = (0.115, 0.44, 0.45)
RIDGE = (0.50, 0.49, 0.46)
S = "stucco"


class Ctx:
    pass


def door(c, x, y, z, w, h, yaw, style, bld, into, double=False, t=P, hinge=1, frame=True):
    """A door marker (IslandMap hangs a BreachDoor on it) and its casing. yaw: along the wall. into: a point inside."""
    k = c.k
    k.marker("door", (x, y, z), w=round(w, 3), h=round(h, 3), yaw=round(yaw, 1), style=style, building=bld, double=double, hinge=hinge,
             into=[round(float(v), 2) for v in into])
    if frame:
        casing(k, (x, y, z), w, h, yaw, t + 0.05, "darkwood" if style not in ("steel",) else "paint_metal", TEAK if style not in ("steel",) else (0.3, 0.31, 0.33))


def casing(k, p, w, h, yaw, t, mat="darkwood", tint=TEAK, sill=None):
    with At(k, p, yaw, detail=False, lm=0.5) as a:
        a.put(ar.casing(k, round(w, 3), round(h, 3), round(t, 3), mat, tuple(tint), sill, mat != "darkwood"))


def window(c, x, y, z, w, sill, head, yaw, style="glass", t=T, bars=(2, 2), wood=TEAK, tint=WHITE):
    """Glass (breaks: a hotel pane), shutters shut (wood), lattice (open to shots and eyes, shut to people) or nothing."""
    k = c.k
    casing(k, (x, y, z), w, head, yaw, t + 0.04, sill=sill, tint=wood)
    h = head - sill
    m = (x, y, z + sill + h / 2)
    if style == "glass":
        k.marker("pane", m, w=round(w - 0.02, 3), h=round(h - 0.02, 3), t=0.02, yaw=round(yaw, 1))
        with At(k, m, yaw, detail=False, lm=0.4) as a:
            a.put(ar.sash(k, round(w, 3), round(h, 3), *bars, "darkwood", tuple(wood)))
    elif style == "louvre":
        n = max(1, round(w / 0.62))
        dark = tuple(tint) == WHITE
        lf = ar.shutter(k, round((w - 0.04) / n, 3), round(h - 0.02, 3), "darkwood" if dark else "canvas", tuple(wood) if dark else tuple(tint))
        with At(k, m, yaw, detail=False, lm=0.7) as a:
            for i in range(n):
                a.put(lf, (-w / 2 + 0.02 + (w - 0.04) * (i + 0.5) / n, 0, 0))
        k.col(m, (w, 0.04, h), "wood", yaw)
    elif style == "lattice":
        with At(k, m, yaw, detail=False, lm=0.5) as a:
            a.put(ar.lattice(k, round(w - 0.04, 3), round(h - 0.02, 3)))
        k.col(m, (w, 0.06, h), "wood", yaw, clip=True)
    elif style == "open":
        k.col(m, (w, 0.1, h), "wood", yaw, clip=True)


def run(c, p0, p1, items, out, inn, surface, t, bld, z=Z, top=TOP, into=None, ends=(False, False), **kw):
    """A wall with doors and windows. items: (kind, along, w, ...) where along is the world x or y of the centre."""
    p0, p1 = np.asarray(p0, float), np.asarray(p1, float)
    ax = 0 if abs(p1[0] - p0[0]) > abs(p1[1] - p0[1]) else 1
    sgn = 1 if p1[ax] > p0[ax] else -1
    yaw = math.degrees(math.atan2(p1[1] - p0[1], p1[0] - p0[0]))
    ops = []
    for it in items:
        s = (it[1] - p0[ax]) * sgn
        if it[0] in ("door", "arch"):
            ops.append(dict(s=s, w=it[2], z0=0.0, z1=it[3]))
        else:
            ops.append(dict(s=s, w=it[2], z0=it[3], z1=it[4]))
    for it in items:  # for the mouldings, which stop at them: x, y, width, sill
        q = p0.copy()
        q[ax] = it[1]
        c.ops.append((q[0], q[1], it[2], it[3] if it[0] == "win" else 0.0))
    c.k.wall(p0, p1, z, top, t, out, inn, surface, ops, reveal=(S, CREAM), ends=ends, **kw)
    for it in items:
        q = p0.copy()
        q[ax] = it[1]
        if it[0] == "door":
            o = it[5] if len(it) > 5 else {}
            door(c, q[0], q[1], z, it[2], it[3], yaw % 180, it[4], bld, o.get("into", into), o.get("double", False), t, o.get("hinge", 1))
        elif it[0] == "arch":
            casing(c.k, (q[0], q[1], z), it[2], it[3], yaw % 180, t + 0.05)
        else:
            window(c, q[0], q[1], z, it[2], it[3], it[4], yaw % 180, it[5] if len(it) > 5 else "glass", t, *(it[6:7] if len(it) > 6 else []))


def floor(k, x0, y0, x1, y1, mat, tint=WHITE, z=Z, lm=1.0):
    keep, k.lm = k.lm, lm
    k.quad((x0, y0, z), (x1, y0, z), (x1, y1, z), (x0, y1, z), mat, tint)
    k.lm = keep


def ceiling(k, x0, y0, x1, y1, mat="stucco", tint=CREAM, z=CEIL, beams=0, along="x"):
    keep, k.lm = k.lm, 0.6
    k.quad((x0, y1, z), (x1, y1, z), (x1, y0, z), (x0, y0, z), mat, tint)
    k.lm = keep
    with ar.Run(k, "main", 0.6) as r:
        for i in range(beams):
            f = (i + 0.5) / beams
            if along == "x":
                ar.beam(r, (x0, y0 + (y1 - y0) * f, z), (x1, y0 + (y1 - y0) * f, z), 0.15, 0.19, corbel=0.22)
            else:
                ar.beam(r, (x0 + (x1 - x0) * f, y0, z), (x0 + (x1 - x0) * f, y1, z), 0.15, 0.19, corbel=0.22)


def column(k, x, y, z0, z1, r=0.2, tint=WHITE, surface="concrete"):
    keep = (k.kind, k.lm)
    k.kind, k.lm = "main", 0.8
    ar.column(k, round(z1 - z0, 3), r, tuple(tint)).place((x, y, z0), k=k)
    k.kind, k.lm = keep
    k.col((x, y, (z0 + z1) / 2), (2 * r, 2 * r, z1 - z0), surface, shape="cyl")


def steps(k, a, b, w, mat, tint, surface="concrete", n=None):
    """A stair whose nosings run from a (low) to b (high); feet get a ramp."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    d = b - a
    n = n or max(2, round(abs(d[2]) / 0.17))
    ar.stair(k, a, b, w, mat, tint, n)
    e = d / np.linalg.norm(d)
    k.ramp_col(a - e * [0.15, 0.15, 0.15], b, w, surface, 0.35)


def shell(c):
    k = c.k
    W, C = (S, WHITE), (S, CREAM)
    x0, y0, x1, y1 = -15.0, 0.0, 15.0, 29.0
    h = T / 2
    ins = {"karaoke": (S, (0.13, 0.05, 0.12)), "hall": (S, (0.52, 0.48, 0.40)), "cloak": (S, (0.17, 0.30, 0.31)), "games": (S, (0.46, 0.30, 0.13)),
           "bar": (S, (0.12, 0.30, 0.32)), "study": (S, (0.12, 0.19, 0.14)), "lobby": C, "watch": (S, (0.17, 0.18, 0.20)), "great": (S, (0.51, 0.475, 0.405)),
           "w1": (S, (0.34, 0.46, 0.46)), "w2": (S, (0.52, 0.42, 0.36)), "e1": (S, (0.44, 0.47, 0.36)), "e2": (S, (0.50, 0.34, 0.33)), "pass": ("concrete", (0.5, 0.5, 0.5))}
    c.ins = ins
    con, dry = "concrete", "drywall"
    # outer walls, one stretch per room so each keeps its own colour inside
    k.zone = ""
    R = lambda *a, **q: run(c, *a, **q)  # noqa: E731
    e = dict(bld="house")
    R((x0 + h, y0), (x0 + h, 7.0), [("win", 3.3, 1.9, 0.9, 2.35, "louvre")], W, ins["karaoke"], con, T, **e)
    R((x0 + h, 7.0), (x0 + h, 10.2), [("win", 8.6, 1.0, 1.2, 2.3, "louvre")], W, ins["cloak"], con, T, **e)
    R((x0 + h, 10.2), (x0 + h, 16.0), [("door", 13.0, 2.4, 2.75, "grand", dict(double=True, into=(-12, 13, Z))), ("win", 10.95, 0.8, 0.7, 2.4), ("win", 15.2, 0.8, 0.7, 2.4)], W, ins["hall"], con, T, **e)
    R((x0 + h, 16.0), (x0 + h, 22.4), [("win", 17.9, 1.6, 0.85, 2.35), ("win", 20.7, 1.6, 0.85, 2.35)], W, ins["games"], con, T, **e)
    R((x0 + h, 22.4), (x0 + h, 27.1), [("win", 24.7, 1.9, 0.75, 2.35)], W, ins["w1"], con, T, **e)
    R((x0 + h, 27.1), (x0 + h, y1), [], W, ins["pass"], con, T, **e)
    R((x0, y1 - h), (-1.5, y1 - h), [("win", -11.6, 0.9, 2.0, 2.6, "louvre"), ("win", -4.8, 0.9, 2.0, 2.6, "louvre")], W, ins["pass"], con, T, **e)
    R((-1.5, y1 - h), (1.5, y1 - h), [("door", 0.0, 1.5, 2.45, "plank", dict(into=(0, 26, Z)))], W, ins["lobby"], con, T, **e)
    R((1.5, y1 - h), (x1, y1 - h), [("win", 4.8, 0.9, 2.0, 2.6, "louvre"), ("win", 10.8, 0.9, 2.0, 2.6, "louvre")], W, ins["pass"], con, T, **e)
    R((x1 - h, y1), (x1 - h, 22.4), [("win", 25.6, 0.9, 2.0, 2.6, "louvre")], W, ins["pass"], con, T, **e)
    R((x1 - h, 22.4), (x1 - h, 15.6), [("win", 19.0, 1.6, 1.1, 2.2, "louvre")], W, ins["watch"], con, T, **e)
    R((x1 - h, 15.6), (x1 - h, 12.4), [("door", 14.0, 1.6, 2.45, "plank", dict(into=(11.5, 14, Z)))], W, ins["lobby"], con, T, **e)
    R((x1 - h, 12.4), (x1 - h, 7.0), [("win", 9.7, 1.8, 0.85, 2.35)], W, ins["study"], con, T, **e)
    R((x1 - h, 7.0), (x1 - h, y0), [], W, ins["bar"], con, T, **e)
    R((x1, y0 + h), (8.6, y0 + h), [("door", 13.6, 1.5, 2.4, "plank", dict(into=(13.4, 2, Z), hinge=-1)), ("win", 10.8, 2.6, 1.08, 2.35, "open")], W, ins["bar"], con, T, **e)
    fr = lambda x, hg=1: ("door", x, 2.4, 2.7, "french", dict(double=True, into=(x, 3, Z)))  # noqa: E731
    R((8.6, y0 + h), (-8.6, y0 + h), [fr(5.6), fr(0.0), fr(-5.6), ("win", 2.8, 1.5, 0.6, 2.7), ("win", -2.8, 1.5, 0.6, 2.7)], W, ins["great"], con, T, **e)
    R((-8.6, y0 + h), (x0, y0 + h), [("win", -11.8, 2.2, 0.9, 2.35, "louvre")], W, ins["karaoke"], con, T, **e)
    # partitions: rounds go through these
    # south wing | arcade
    R((-8.6, 7.0), (8.6, 7.0), [("win", -5.4, 2.4, 0.7, 2.6, "lattice"), ("door", 0.0, 2.4, 2.7, "lacquer", dict(double=True, into=(0, 3, Z))), ("win", 5.4, 2.4, 0.7, 2.6, "lattice")], C, ins["great"], dry, P, **e)
    R((x0 + T, 7.0), (-8.6, 7.0), [("door", -11.8, 1.5, 2.4, "plank", dict(into=(-11.8, 4, Z)))], ins["cloak"], ins["karaoke"], dry, P, **e)
    R((8.6, 7.0), (x1 - T, 7.0), [("door", 11.8, 1.5, 2.4, "plank", dict(into=(11.8, 9, Z)))], ins["study"], ins["bar"], dry, P, **e)
    R((-8.6, y0 + T), (-8.6, 7.0), [("door", 3.5, 1.5, 2.4, "lacquer", dict(into=(-11, 3.5, Z)))], ins["karaoke"], ins["great"], dry, P, **e)
    R((8.6, y0 + T), (8.6, 7.0), [("arch", 3.5, 2.2, 2.6)], ins["great"], ins["bar"], dry, P, **e)
    # west wing
    R((x0 + T, 10.2), (-8.6, 10.2), [("door", -11.8, 1.5, 2.4, "plank", dict(into=(-11.8, 8.6, Z)))], ins["hall"], ins["cloak"], dry, P, **e)
    R((x0 + T, 16.0), (-8.6, 16.0), [("door", -11.8, 1.5, 2.4, "plank", dict(into=(-11.8, 19, Z)))], ins["games"], ins["hall"], dry, P, **e)
    R((x0 + T, 22.4), (-8.6, 22.4), [("door", -12.2, 1.5, 2.4, "plank", dict(into=(-12, 25, Z)))], ins["w1"], ins["games"], dry, P, **e)
    R((-8.6, 7.0), (-8.6, 10.2), [], ins["cloak"], C, dry, P, **e)
    R((-8.6, 10.2), (-8.6, 16.0), [("arch", 13.0, 2.6, 2.75)], ins["hall"], C, dry, P, **e)
    R((-8.6, 16.0), (-8.6, 22.4), [("win", 18.0, 2.0, 0.8, 2.5, "lattice"), ("door", 20.9, 1.5, 2.4, "plank", dict(into=(-11, 20.9, Z)))], ins["games"], C, dry, P, **e)
    # east wing
    R((8.6, 7.0), (8.6, 12.4), [("door", 9.9, 1.5, 2.4, "lacquer", dict(into=(11, 9.9, Z)))], C, ins["study"], dry, P, **e)
    R((8.6, 12.4), (8.6, 15.6), [("arch", 14.0, 1.8, 2.6)], C, ins["lobby"], dry, P, **e)
    R((8.6, 15.6), (8.6, 22.4), [], C, ins["watch"], dry, P, **e)
    R((8.6, 12.4), (x1 - T, 12.4), [("door", 11.8, 1.5, 2.4, "plank", dict(into=(11.8, 10, Z)))], ins["lobby"], ins["study"], dry, P, **e)
    R((8.6, 15.6), (x1 - T, 15.6), [("door", 11.8, 1.5, 2.3, "steel", dict(into=(11.8, 18, Z)))], ins["watch"], ins["lobby"], dry, P, **e)
    R((8.6, 22.4), (x1 - T, 22.4), [("door", 10.5, 1.5, 2.3, "panel", dict(into=(10.5, 24.5, Z))), ("arch", 13.9, 1.5, 2.3)], ins["e2"], ins["watch"], dry, P, **e)
    # north wing
    R((-8.6, 22.4), (-1.5, 22.4), [("door", -5.0, 1.5, 2.4, "plank", dict(into=(-5, 25, Z)))], ins["w2"], C, dry, P, **e)
    R((-1.5, 22.4), (1.5, 22.4), [("arch", 0.0, 2.0, 2.6)], ins["lobby"], C, dry, P, **e)
    R((1.5, 22.4), (8.6, 22.4), [("door", 5.0, 1.5, 2.4, "plank", dict(into=(5, 25, Z)))], ins["e1"], C, dry, P, **e)
    R((-8.4, 22.4), (-8.4, 27.1), [("door", 23.7, 1.5, 2.4, "plank", dict(into=(-11, 23.7, Z)))], ins["w1"], ins["w2"], dry, P, **e)
    R((-1.5, 22.4), (-1.5, 27.1), [], ins["w2"], ins["lobby"], dry, P, **e)
    R((1.5, 22.4), (1.5, 27.1), [], ins["lobby"], ins["e1"], dry, P, **e)
    R((8.4, 22.4), (8.4, 27.1), [("door", 23.7, 1.5, 2.4, "plank", dict(into=(10.5, 23.7, Z)))], ins["e1"], ins["e2"], dry, P, **e)
    R((13.05, 22.4), (13.05, 27.1), [], ins["e2"], ins["pass"], dry, P, **e)
    # the watch passage, one-way glass at head height into every bedroom
    R((x0 + T, 27.1), (-1.5, 27.1), [("win", -11.6, 1.7, 1.0, 2.1), ("win", -5.0, 1.7, 1.0, 2.1)], ins["pass"], ins["w2"], dry, P, **e)
    R((1.5, 27.1), (13.05, 27.1), [("win", 5.0, 1.7, 1.0, 2.1), ("win", 10.8, 1.7, 1.0, 2.1)], ins["pass"], ins["e1"], dry, P, **e)
    R((-1.5, 27.1), (-1.5, y1 - T), [("door", 27.95, 1.45, 2.3, "panel", dict(into=(-4, 27.9, Z)))], ins["pass"], ins["lobby"], dry, P, **e)
    R((1.5, 27.1), (1.5, y1 - T), [("door", 27.95, 1.45, 2.3, "panel", dict(into=(4, 27.9, Z)))], ins["lobby"], ins["pass"], dry, P, **e)


def trims(c):
    """Skirtings, dado rails and cornices room by room; the water table and the frieze outside."""
    k, ins = c.k, c.ins
    doors = [(x, y, w + 0.19) for x, y, w, sill in c.ops if sill < 0.2]
    low = doors + [(x, y, w + 0.19) for x, y, w, sill in c.ops if 0.2 <= sill < 1.0]
    zg = TOP - 0.02
    a, b = 8.525, 8.675
    dado = [(0, 0.035), (0.012, 0.03), (0.030, 0.012), (0.030, -0.006), (0.012, -0.02), (0.008, -0.045), (0, -0.05)]
    rooms = [("karaoke", (-14.7, 0.3, -b, 6.925), CEIL, "darkwood", None), ("great", (-a, 0.3, a, 6.925), zg, "darkwood", 0.96), ("bar", (b, 0.3, 14.7, 6.925), None, "stucco", None),
             ("cloak", (-14.7, 7.075, -b, 10.125), CEIL, "darkwood", 0.96), ("hall", (-14.7, 10.275, -b, 15.925), CEIL, "darkwood", 0.96), ("games", (-14.7, 16.075, -b, 22.325), None, "darkwood", 0.96),
             ("study", (b, 7.075, 14.7, 12.325), None, "darkwood", 0.96), ("lobby", (b, 12.475, 14.7, 15.525), CEIL, "darkwood", None),
             ("w1", (-14.7, 22.475, -8.475, 27.025), CEIL, "darkwood", None), ("w2", (-8.325, 22.475, -1.575, 27.025), CEIL, "darkwood", None),
             ("e1", (1.575, 22.475, 8.325, 27.025), CEIL, "darkwood", None), ("e2", (8.475, 22.475, 12.975, 27.025), CEIL, "darkwood", None),
             ("lobby", (-1.425, 22.475, 1.425, 28.7), CEIL, "darkwood", None), ("court", (-a, 7.075, a, 22.325), CEIL + 0.1, "travertine", None)]
    for name, rect, crown, skirt, rail in rooms:
        with ar.Run(k, "main", 0.6) as r:
            t = TEAK if skirt == "darkwood" else CREAM
            ar.around(r, rect, Z, ar.SKIRT, skirt, t, doors)
            if crown:
                w = ins[name][1] if name in ins else CREAM
                ar.around(r, rect, crown, ar.CROWN, S, tuple(min(1.0, q * 1.06) for q in w))
            if rail:
                ar.around(r, rect, Z + rail, dado, "darkwood", TEAK, low)
    o = (-15.0, 0.0, 15.0, 29.0)
    with ar.Run(k, "main", 0.6) as r:  # outside: a stone water table, a stepped frieze under the rafters
        ar.around(r, o, Z, [(0, 0.44), (0.034, 0.40), (0.034, 0)], "concrete", ar.STONE, doors, inside=False)
        ar.around(r, o, TOP, [(0.15, -0.02), (0.15, -0.09), (0.09, -0.12), (0.09, -0.20), (0.045, -0.23), (0.045, -0.34), (0.016, -0.37), (0, -0.37)], S, WHITE, inside=False)


def slabs(c):
    k = c.k
    # floors; first one sheet under everything, for the sills
    for a in ((-15, 0, 15, 11.2), (-15, 18.2, 15, 29), (-15, 11.2, -3.2, 18.2), (3.2, 11.2, 15, 18.2)):
        floor(k, *a, "travertine", CREAM, Z - 0.012, 0.4)
    floor(k, -14.7, 0.3, -8.6, 7, "silk", (0.16, 0.07, 0.16))
    floor(k, -8.6, 0.3, 8.6, 7, "marble")
    floor(k, 8.6, 0.3, 14.7, 7, "travertine", (0.44, 0.46, 0.47))
    floor(k, -14.7, 7, -8.6, 10.2, "travertine", (0.40, 0.42, 0.42))
    floor(k, -14.7, 10.2, -8.6, 16, "marble")
    floor(k, -14.7, 16, -8.6, 22.4, "teak", TEAK)
    floor(k, 8.6, 7, 14.7, 12.4, "teak", (0.36, 0.30, 0.26))
    floor(k, 8.6, 12.4, 14.7, 15.6, "travertine")
    floor(k, 8.6, 15.6, 14.7, 22.4, "concrete", (0.40, 0.41, 0.43))
    for a, b in ((-14.7, -8.4), (-8.4, -1.5), (1.5, 8.4), (8.4, 13.05)):
        floor(k, a, 22.4, b, 27.1, "teak", (0.52, 0.47, 0.41))
    floor(k, -1.5, 22.4, 1.5, 28.7, "travertine")
    floor(k, -14.7, 27.1, -1.5, 28.7, "concrete")
    floor(k, 1.5, 27.1, 14.7, 28.7, "concrete")
    floor(k, 13.05, 22.4, 14.7, 27.1, "concrete")
    # arcade and court
    for a in ((-8.6, 7, 8.6, 9.2), (-8.6, 20.2, 8.6, 22.4), (-8.6, 9.2, -6.2, 20.2), (6.2, 9.2, 8.6, 20.2)):
        floor(k, *a, "travertine", (0.52, 0.49, 0.45))
    for a in ((-6.2, 9.2, 6.2, 11.2), (-6.2, 18.2, 6.2, 20.2), (-6.2, 11.2, -3.2, 18.2), (3.2, 11.2, 6.2, 18.2)):
        floor(k, *a, "travertine", (0.46, 0.45, 0.42))
    for a, b in (((-15, 0, 15, 11.2), 0), ((-15, 18.2, 15, 29), 0), ((-15, 11.2, -3.2, 18.2), 0), ((3.2, 11.2, 15, 18.2), 0)):
        x0, y0, x1, y1 = a
        k.col(((x0 + x1) / 2, (y0 + y1) / 2, Z - 0.3), (x1 - x0, y1 - y0, 0.6), "concrete")
    k.col((0, 14.7, Z - 0.75), (6.6, 7.2, 0.5), "concrete")
    # plinth
    k.slab(-15.12, -0.12, 15.12, 29.12, Z - 0.75, Z + 0.02, "stonewall", WHITE, faces=["-x", "+x", "-y", "+y"])
    # ceilings
    dk = (0.09, 0.045, 0.09)
    ceiling(k, -14.7, 0.3, -8.6, 7, tint=dk)
    ceiling(k, 8.6, 0.3, 14.7, 7, "teak", (0.46, 0.41, 0.36), beams=5, along="x")
    ceiling(k, -14.7, 7, -8.6, 10.2)
    ceiling(k, -14.7, 10.2, -8.6, 16, beams=4, along="x")
    ceiling(k, -14.7, 16, -8.6, 22.4, "teak", (0.38, 0.32, 0.27), beams=4, along="x")
    ceiling(k, 8.6, 7, 14.7, 12.4, "darkwood", TEAK, beams=4, along="x")
    ceiling(k, 8.6, 12.4, 14.7, 15.6)
    ceiling(k, 8.6, 15.6, 14.7, 22.4, "concrete", (0.3, 0.3, 0.32))
    for a, b in ((-14.7, -8.4), (-8.4, -1.5), (1.5, 8.4), (8.4, 13.05)):
        ceiling(k, a, 22.4, b, 27.1, beams=4, along="y")
    ceiling(k, -1.5, 22.4, 1.5, 28.7)
    ceiling(k, -14.7, 27.1, -1.5, 28.7, "concrete", (0.4, 0.4, 0.4))
    ceiling(k, 1.5, 27.1, 14.7, 28.7, "concrete", (0.4, 0.4, 0.4))
    ceiling(k, 13.05, 22.4, 14.7, 27.1, "concrete", (0.4, 0.4, 0.4))
    # roof slabs (feet, rounds): the flat terrace over the south wing with the skylight's hole, the rest above the ceilings
    sk = (-2.2, 2.0, 2.2, 5.0)
    c.sky = sk
    for a in ((-15, -3.3, 15, sk[1]), (-15, sk[3], 15, 7.0), (-15, sk[1], sk[0], sk[3]), (sk[2], sk[1], 15, sk[3]), (-5.6, 7.0, 5.6, 9.5)):
        k.slab(*a[:2], *a[2:], TOP - 0.02, TOP + 0.3, "travertine", (0.50, 0.485, 0.45), surface="concrete", faces=["+z"] + (["-y"] if a[1] < -3 else ["+y", "-x", "+x"] if a[3] > 9 else []))
    # its underside: ceiling of the great room (coffered round the skylight) and the loggia
    zc = TOP - 0.02
    for a in ((-8.6, 0.3, 8.6, sk[1]), (-8.6, sk[3], 8.6, 7.0), (-8.6, sk[1], sk[0], sk[3]), (sk[2], sk[1], 8.6, sk[3])):
        k.quad((a[0], a[3], zc), (a[2], a[3], zc), (a[2], a[1], zc), (a[0], a[1], zc), S, CREAM)
    with ar.Run(k, "main", 0.6) as r:
        for x in np.linspace(-7.4, 7.4, 7):
            if abs(x) > 2.4:
                ar.beam(r, (x, 0.3, zc), (x, 6.93, zc), 0.18, 0.25, corbel=0.34)
        # round the skylight's well
        r.add(ar.sweep([(sk[0], sk[1], zc), (sk[0], sk[3], zc), (sk[2], sk[3], zc), (sk[2], sk[1], zc)], (0, 0, 1), [(0.14, 0), (0.14, -0.03), (0.09, -0.045), (0.02, -0.045), (0, -0.02), (0, 0.1)], closed=True), "darkwood", TEAK)
    k.quad((-15, 0, zc), (15, 0, zc), (15, -3.3, zc), (-15, -3.3, zc), "teak", (0.52, 0.47, 0.41))
    k.quad((-5.6, 9.5, zc), (5.6, 9.5, zc), (5.6, 7.0, zc), (-5.6, 7.0, zc), "teak", (0.52, 0.47, 0.41))
    for a in ((-15, 7, -5.6, 29), (5.6, 7, 15, 29), (-5.6, 20.0, 5.6, 29)):
        k.col(((a[0] + a[2]) / 2, (a[1] + a[3]) / 2, TOP + 0.06), (a[2] - a[0], a[3] - a[1], 0.16), "concrete")
    # arcade ceiling
    for a in ((-8.6, 9.5, -5.6, 22.4), (5.6, 9.5, 8.6, 22.4), (-5.6, 19.6, 5.6, 22.4), (-8.6, 7, -5.6, 9.5), (5.6, 7, 8.6, 9.5)):
        ceiling(k, *a, "teak", (0.46, 0.41, 0.36), z=CEIL + 0.1)


def roofs(c):
    k = c.k
    ez, rz = TOP + 0.02, TOP + 2.72
    o, i, r = 16.0, 5.4, 10.75
    yo, yi, yr, ys = 30.1, 19.4, 24.75, 7.05
    k.lm = 0.75
    sl = [((-o, yo), (-o, ys), (-r, ys), (-r, yr), (0.42, 0.0)), ((o, yo), (-o, yo), (-r, yr), (r, yr), (0.42, 0.42)), ((o, ys), (o, yo), (r, yr), (r, ys), (0.0, 0.42)),
          ((-i, ys), (-i, yi), (-r, yr), (-r, ys), (0, 0)), ((-i, yi), (i, yi), (r, yr), (-r, yr), (0, 0)), ((i, yi), (i, ys), (r, ys), (r, yr), (0, 0))]
    for e0, e1, r1, r0, lift in sl:
        f = ((*e0, ez), (*e1, ez), (*r1, rz), (*r0, rz))
        k.slope(*f, GLAZE, lift=lift)
        k.roof_col(*f)
    for a, b in (((-r, ys), (-r, yr)), ((-r, yr), (r, yr)), ((r, yr), (r, ys))):
        k.ridge((*a, rz), (*b, rz), RIDGE, r=0.15)
    for sx in (-1, 1):
        for (x, y, z), (x2, y2, z2) in (((sx * r, yr, rz), (sx * (o - 0.25), yo - 0.25, ez + 0.42)), ((sx * r, yr, rz), (sx * i, yi, ez))):
            pts = [np.array([x, y, z]) + (np.array([x2, y2, z2]) - [x, y, z]) * t - [0, 0, 0.32 * t * (1 - t) - 0.02] for t in np.linspace(0, 1, 5)]
            for p, q in zip(pts[:-1], pts[1:]):
                k.ridge(p, q, RIDGE, r=0.11)
        for y, q in ((ys + 0.24, -90), (yr, 90)):  # an owl's tail at each ridge end, curling in
            ar.owl_tail(k).place((sx * r, y, rz + 0.12), rot_z(q + 180), 0.95, k=k)
        # gable over the terrace
        g = [(sx * (o - 0.9), ys, TOP + 0.3), (sx * (i + 0.5), ys, TOP + 0.3), (sx * (i + 0.5), ys, ez + 0.2), (sx * r, ys, rz - 0.12), (sx * (o - 0.9), ys, ez + 0.2)]
        g = g if sx < 0 else g[::-1]
        g = [(q[0], q[1] + 0.12, q[2]) for q in g]
        k.mesh(np.array(g), [list(range(5))], np.eye(3), np.zeros(3), S, WHITE, uv_origin=np.zeros(3))
        with ar.Run(k, "main", 0.6) as u:  # barge boards down either rake
            e0, e1, top = [np.array([x, ys + 0.12, z]) for x, z in ((sx * r - (o - 0.6 - r), ez + 0.12), (sx * r + (o - 0.6 - r), ez + 0.12), (sx * r, rz - 0.06))]
            u.add(ar.sweep([e1, top, e0], (0, -1, 0), [(-0.0, 0), (0.0, 0.07), (0.05, 0.09), (0.22, 0.09), (0.26, 0.05), (0.26, 0)]), S, RIDGE)
        k.col((sx * r, ys + 0.2, TOP + 0.95), (9.6, 0.2, 1.3), "concrete")
        with At(k, (sx * r, ys + 0.1, TOP + 1.25), 0) as a:
            a.pic((0, 0, 0.1), 1.0, 1.0, "seal", frame=0.05)
    k.lm = 1.0
    # rafters along the court and either flank
    rf, rc = ar.rafter(k, 0.98, 0.10, 0.14), ar.rafter(k, 0.75, 0.10, 0.13)
    k.kind, k.lm = "detail", 0.4
    for y in np.arange(7.6, 19.2, 0.95):
        for s in (-1, 1):
            rc.place((s * 6.1, y, ez - 0.08), rot_z(180 if s > 0 else 0), k=k)
    for x in np.arange(-4.9, 5.0, 0.95):
        rc.place((x, 20.05, ez - 0.08), rot_z(-90), k=k)
    for y in np.arange(7.7, 29.9, 1.05):
        for s in (-1, 1):
            rf.place((s * 14.98, y, ez - 0.05), rot_z(180 if s < 0 else 0), k=k)
    for x in np.arange(-14.6, 14.8, 1.05):
        rf.place((x, 28.98, ez - 0.05), rot_z(90), k=k)
    k.kind, k.lm = "main", 1.0


def court(c):
    k, light, rng = c.k, c.light, c.rng
    for x in (-6.0, -2.4, 2.4, 6.0):
        for y in (9.35, 20.05):
            column(k, x, y, Z, TOP + 0.02, 0.17)
    for y in (12.9, 16.5):
        for x in (-6.0, 6.0):
            column(k, x, y, Z, TOP + 0.02, 0.17)
    # beam round the court
    for a in ((-6.2, 9.2, 6.2, 9.5), (-6.2, 19.9, 6.2, 20.2), (-6.2, 9.5, -5.85, 19.9), (5.85, 9.5, 6.2, 19.9)):
        k.slab(*a, TOP - 0.34, TOP, S, WHITE, faces=["-z", "-x", "+x", "-y", "+y"])
    k.kind, k.lm = "detail", 0.4  # carved brackets where the beam meets each column
    qt = ar.queti(k, 0.46, 0.30)
    zb = TOP - 0.34
    for x in (-6.0, -2.4, 2.4, 6.0):
        for y in (9.35, 20.05):
            for q in (0, 180):
                if abs(x + (1 if q == 0 else -1) * 0.5) < 6.2:
                    qt.place((x + (0.16 if q == 0 else -0.16), y, zb), rot_z(q), k=k)
    for x in (-6.0, 6.0):
        for y in (9.35, 12.9, 16.5, 20.05):
            for q in (90, -90):
                if 9.3 < y + (0.5 if q > 0 else -0.5) < 20.1:
                    qt.place((x, y + (0.16 if q > 0 else -0.16), zb), rot_z(q), k=k)
    k.kind, k.lm = "main", 1.0
    # the lotus pool, a frangipani on its island
    for a in ((-3.5, 10.9, 3.5, 11.25), (-3.5, 18.15, 3.5, 18.5), (-3.5, 11.25, -3.15, 18.15), (3.15, 11.25, 3.5, 18.15)):
        k.col(((a[0] + a[2]) / 2, (a[1] + a[3]) / 2, Z - 0.07), (a[2] - a[0], a[3] - a[1], 1.06), "concrete")
    with ar.Run(k, "main", 1.0, lump=False) as r:  # the pool's wall: a plinth, a panelled face, a rounded marble cap
        r.add(ar.sweep([(-3.325, 11.075, Z), (3.325, 11.075, Z), (3.325, 18.325, Z), (-3.325, 18.325, Z)], (0, 0, 1),
                       [(-0.205, -0.02), (-0.205, 0.09), (-0.175, 0.115), (-0.175, 0.37), (-0.215, 0.385), (-0.215, 0.44), (-0.195, 0.46), (0.195, 0.46), (0.215, 0.44), (0.215, 0.385), (0.175, 0.375), (0.175, 0.0)], closed=True, smooth=50), "marble", (0.5, 0.49, 0.46))
        for i in range(4):
            for q in (-1, 1):
                ar.frame_panel(r, (-2.49 + 1.66 * i, 14.7 + q * 3.8, Z + 0.243), (1, 0, 0), (0, q, 0), 1.42, 0.17, "marble", (0.5, 0.49, 0.46), 0.012, 0.03)
                ar.frame_panel(r, (q * 3.5, 11.98 + 1.81 * i, Z + 0.243), (0, 1, 0), (q, 0, 0), 1.56, 0.17, "marble", (0.5, 0.49, 0.46), 0.012, 0.03)
    k.kind = "pool"
    k.quad((-3.15, 11.25, Z + 0.3), (3.15, 11.25, Z + 0.3), (3.15, 18.15, Z + 0.3), (-3.15, 18.15, Z + 0.3), "pooltile", (0.16, 0.30, 0.26))
    k.kind = "main"
    with ar.Run(k, "main", 1.0, lump=False) as r:
        r.add(ar.lathe([(1.2, 0), (1.2, 0.80), (1.27, 0.84), (1.30, 0.90), (1.27, 0.97), (1.20, 1.0), (1.10, 1.0), (1.05, 0.95), (1.05, 0.84)], 22, 45, caps=False), "granite", (0.52, 0.51, 0.49), at=(0, 14.7, Z - 0.2))
    k.lathe((0, 14.7, Z + 0.62), [(1.07, 0), (0.0, 0.1)], "lawn", WHITE, sides=14, cap_bottom=False)
    k.col((0, 14.7, Z + 0.3), (2.4, 2.4, 1.1), "concrete", shape="cyl")
    c.trees.append(("frangipani", (0, 14.7, Z + 0.66), 1.25))
    k.kind, k.lm = "detail", 0.4
    for _ in range(26):
        a, r = rng.uniform(0, 6.28), rng.uniform(1.5, 3.4)
        x, y = math.cos(a) * r * 0.86, 14.7 + math.sin(a) * r * 0.95
        if abs(x) < 2.9 and abs(y - 14.7) < 3.2:
            s = rng.uniform(0.14, 0.26)
            pr.ga.lily_pad(k).place((x, y, Z + 0.305), rot_z(math.degrees(a * 3)), s, k=k)
            if rng.random() < 0.22:
                pr.ga.lotus(k).place((x, y, Z + 0.31), rot_z(math.degrees(a)), k=k)
    k.kind, k.lm = "main", 1.0
    for x, y in ((-5.0, 10.2), (5.0, 10.2), (-5.0, 19.2), (5.0, 19.2)):
        pr.planter(k, (x, y, Z), 0.44, 0.7, AQUA if x * y < 60 else WHITE)
        c.plants.append(((x, y, Z + 0.66), "fan", 0.95))
    pr.table(k, (4.75, 12.6, Z), 90, 1.2, 0.7, 0.45, "teak", TEAK)
    pr.armchair(k, (4.8, 14.1, Z), 0, (0.18, 0.40, 0.42))
    pr.armchair(k, (4.8, 11.4, Z), 180, (0.18, 0.40, 0.42))
    pr.bottles(k, (4.75, 12.6, Z + 0.45), 90, 4, 0.4, rng)
    pr.chair(k, (-4.6, 17.2, Z), 200, fallen=True)
    for x, y in ((-7.4, 14.5), (7.4, 18.0), (0, 21.3)):
        pr.pendant(k, (x, y, Z + 2.45), CEIL + 0.1, 0.24, (0.6, 0.2, 0.09), light, 26)
    for y in (11.0, 18.6):
        with At(k, (-8.5, y, Z + 1.75), 90) as a:
            a.pic((0, 0, 0), 1.5, 0.94, "art_wave", frame=0.06)


def rooms(c):
    k, light, rng = c.k, c.light, c.rng
    A = lambda x, y, yaw=0.0, z=Z: At(k, (x, y, z), yaw)  # noqa: E731
    # ---- great room
    pr.rug(k, -4.6, 3.5, Z, 3.4, 4.6, 90, "rug")
    pr.sofa(k, (-4.6, 5.3, Z), 0, 3.0)
    pr.sofa(k, (-6.7, 3.0, Z), 90, 2.4)
    pr.sofa(k, (-2.7, 2.6, Z), -90, 1.7)
    pr.table(k, (-4.6, 3.4, Z), 0, 1.5, 0.9, 0.42, "marble", WHITE)
    pr.bottles(k, (-4.6, 3.4, Z + 0.42), 0, 5, 0.6, rng)
    pr.bucket(k, (-4.0, 3.55, Z + 0.42))
    pr.piano(k, (4.7, 4.4, Z), 205)
    pr.planter(k, (7.8, 0.95, Z), 0.36, 0.6, AQUA)
    c.plants.append(((7.8, 0.95, Z + 0.55), "fan", 1.1))
    pr.planter(k, (-7.8, 0.95, Z), 0.36, 0.6, AQUA)
    c.plants.append(((-7.8, 0.95, Z + 0.55), "fan", 1.1))
    pr.lamp(k, (-7.9, 6.3, Z), 1.65, light)
    pr.lamp(k, (7.9, 6.3, Z), 1.65, light)
    with A(-8.5, 1.35, 90, Z + 1.8) as a:
        a.pic((0, 0, 0), 1.15, 0.8, "art_night", frame=0.05)
    pr.balloons(k, (2.2, 1.7, Z), rng, 7)
    with A(0, 6.9, 0, Z + 2.98) as a:
        a.pic((0, 0, 0), 0.42, 0.42, "seal", frame=0.04, fmat="brass", ftint=GOLD)
    for x in (-5.2, 5.2):
        pr.pendant(k, (x, 3.5, Z + 2.35), TOP, 0.42, (0.52, 0.41, 0.27), light, 60)
    # skylight: the frame and a pane lying flat. Shoot it and drop in.
    x0, y0, x1, y1 = c.sky
    for a in ((x0 - 0.2, y0 - 0.2, x1 + 0.2, y0), (x0 - 0.2, y1, x1 + 0.2, y1 + 0.2), (x0 - 0.2, y0, x0, y1), (x1, y0, x1 + 0.2, y1)):
        k.slab(*a, TOP - 0.02, TOP + 0.66, S, WHITE, surface="concrete")
    with ar.Run(k, "main", 0.6) as r:
        r.add(ar.sweep([(x0, y0, TOP + 0.66), (x1, y0, TOP + 0.66), (x1, y1, TOP + 0.66), (x0, y1, TOP + 0.66)], (0, 0, 1), [(-0.24, -0.05), (-0.24, 0.02), (-0.21, 0.045), (-0.02, 0.045), (0.02, 0.02), (0.02, -0.06)], closed=True), "concrete", ar.STONE)
    k.marker("pane", ((x0 + x1) / 2, (y0 + y1) / 2, TOP + 0.52), w=x1 - x0, h=y1 - y0, t=0.03, yaw=0.0, pitch=90.0)
    for x in np.linspace(x0, x1, 5)[1:-1]:
        with ar.Run(k, "main", 0.5) as r:
            ar.beam(r, (x, y0, TOP + 0.5), (x, y1, TOP + 0.5), 0.06, 0.09)
            r.add(ar.box((0.06, y1 - y0, 0.012), 0), "darkwood", TEAK, at=(x, (y0 + y1) / 2, TOP + 0.5), grain="y", drop=ar.UNDER)
    # ---- karaoke: velvet, a screen still running
    pr.sofa(k, (-11.8, 0.95, Z), 180, 4.2, (0.30, 0.05, 0.10))
    pr.sofa(k, (-14.0, 3.9, Z), 90, 2.6, (0.30, 0.05, 0.10))
    pr.table(k, (-11.6, 2.7, Z), 0, 2.2, 0.8, 0.44, "marble_dark", WHITE)
    pr.bottles(k, (-11.6, 2.7, Z + 0.44), 0, 9, 0.95, rng, 0.4)
    pr.bucket(k, (-12.4, 2.75, Z + 0.44))
    with A(-14.62, 5.9, 90, Z + 1.7) as a:
        a.pic((0, 0, 0), 1.6, 0.9, "karaoke", emit=1.5, frame=0.05, fmat="plastic", ftint=BLACK)
    with A(-9.6, 6.93, 0, Z + 1.75) as a:
        a.pic((0, 0, 0), 1.7, 0.94, "karaoke", emit=1.8, frame=0.05, fmat="plastic", ftint=BLACK)
    pr.speaker(k, (-14.3, 6.55, Z), 45, 1.3)
    pr.speaker(k, (-9.0, 6.4, Z), -45, 1.3)
    for x in (-14.6, -8.72):
        k.slab(min(x, x + 0.06), 0.35, max(x, x + 0.06), 6.95 if x < -10 else 2.6, Z + 3.0, Z + 3.08, "emissive", (0.55, 0.10, 0.34), faces="all")
    light((-11.8, 3.4, Z + 2.6), (1.0, 0.16, 0.5), 40, rng=7)
    light((-10.2, 5.9, Z + 1.7), (0.6, 0.35, 1.0), 26, rng=6)
    # ---- bar and kitchen: the counter faces the loggia hatch
    pr.counter(k, (10.8, 0.72, Z), 180, 3.6, 0.6)
    pr.counter(k, (11.4, 3.7, Z), 0, 2.9, 0.95, 0.94, "marble", "stucco", (0.12, 0.30, 0.32))
    pr.counter(k, (10.0, 6.55, Z), 0, 1.7, 0.62, 0.94, "marble_dark", "stucco", CREAM)
    pr.shelf(k, (14.42, 6.1, Z), -90, 1.3, 2.3, 4, "bottles", 0.3)
    with A(13.6, 6.72, 0) as a:
        a.put(fu.fridge(k), (0.2, 0, 0))
        a.col((0.2, 0, 1.0), (0.9, 0.5, 2.0), "sheet_metal")
    for x in (10.4, 11.4, 12.4):
        pr.pendant(k, (x, 3.7, Z + 2.2), CEIL, 0.16, (0.5, 0.42, 0.3), light if x == 11.4 else None, 46)
    pr.bottles(k, (10.8, 0.72, Z + 1.08), 180, 6, 1.4, rng, 0.1)
    # ---- entrance hall
    pr.table(k, (-9.15, 15.2, Z), 90, 1.1, 0.42, 0.85, "rosewood", WHITE)
    pr.table(k, (-9.15, 10.9, Z), 90, 1.1, 0.42, 0.85, "rosewood", WHITE)
    for y in (15.2, 10.9):
        pr.planter(k, (-9.15, y, Z + 0.85), 0.16, 0.34, NAVY)
    pr.rug(k, -11.7, 13.0, Z, 1.7, 4.2, 90, "rug")
    pr.pendant(k, (-11.8, 13.0, Z + 2.2), CEIL, 0.46, (0.6, 0.2, 0.09), light, 60)
    with A(-11.8, 15.9, 0, Z + 1.8) as a:
        a.pic((-1.75, 0, 0), 0.95, 1.18, "art_portrait", frame=0.07, fmat="brass", ftint=GOLD)
    with A(-13.3, 10.3, 180, Z + 1.7) as a:
        a.pic((0, 0, 0), 1.0, 0.5, "sign_nophones", frame=0.02)
    # ---- cloakroom: where the phones go
    pr.shelf(k, (-14.45, 8.9, Z), 90, 1.0, 2.0, 5, "books", 0.3)
    pr.counter(k, (-9.6, 7.45, Z), 0, 1.6, 0.6, 0.9, "marble", "stucco", CREAM)
    with A(-9.6, 7.45, 0, Z + 0.9) as a:
        a.put(fu.phone_tray(k))
    light((-11.8, 8.6, Z + 2.8), (1.0, 0.85, 0.65), 28, rng=6)
    # ---- games room
    for x, y, r in ((-12.6, 18.3, 12), (-10.6, 20.6, -20)):
        with A(x, y, r) as a:
            a.put(fu.mahjong(k))
            a.col((0, 0, 0.4), (1.0, 1.0, 0.8), "wood")
        for i in range(4):
            q = math.radians(r + 90 * i)
            pr.chair(k, (x + math.cos(q) * 0.86, y + math.sin(q) * 0.86, Z), math.degrees(q) + 90, fallen=(i == 2 and x < -11))
        pr.pendant(k, (x, y, Z + 2.0), CEIL, 0.3, (0.2, 0.46, 0.3), light, 40)
    pr.shelf(k, (-14.42, 19.3, Z), 90, 1.0, 2.2, 5, "bottles", 0.3)
    pr.counter(k, (-14.1, 22.0, Z), 0, 1.0, 0.5, 1.05)
    # ---- study: the ledgers, the board
    pr.desk(k, (12.2, 9.3, Z), 90, 2.3)
    pr.armchair(k, (13.6, 9.3, Z), 90, (0.18, 0.10, 0.07))
    pr.shelf(k, (9.5, 7.3, Z), 180, 1.5, 2.5, 6, "books")
    pr.shelf(k, (13.6, 7.3, Z), 180, 1.7, 2.5, 6, "books")
    pr.rug(k, 11.2, 9.7, Z, 2.0, 3.2, 0, "rug")
    with A(10.0, 12.32, 0, Z + 1.7) as a:
        a.pic((0, 0, 0), 1.9, 1.0, "board", frame=0.05)
    with A(13.8, 12.0, 0) as a:
        a.put(fu.safe(k))
        a.col((0, 0, 0.55), (0.8, 0.6, 1.1), "steel_target")
    pr.lamp(k, (9.05, 11.9, Z), 1.6, light)
    light((11.8, 9.7, Z + 2.6), (1.0, 0.78, 0.5), 34, rng=7)
    # ---- east lobby
    pr.table(k, (13.4, 15.2, Z), 0, 1.3, 0.4, 0.85, "rosewood", WHITE)
    with A(13.4, 15.5, 0, Z + 1.75) as a:
        a.pic((0, 0, 0), 1.2, 0.75, "art_wave", frame=0.05)
    pr.pendant(k, (11.8, 14.0, Z + 2.4), CEIL, 0.24, (0.52, 0.42, 0.28), light, 40)
    # ---- watch room: the monitor wall, racks, what the guests left behind
    with A(8.76, 18.6, 90, Z + 1.75) as a:
        a.pic((0, 0, 0.0), 3.6, 1.8, "cctv", emit=1.5, frame=0.04, fmat="plastic", ftint=BLACK)
    pr.desk(k, (9.75, 18.6, Z), 90, 3.0, clutter=False)
    with A(9.75, 18.6, 90, Z + 0.785) as a:
        for x in (-0.9, 0.0, 0.9):
            a.put(fu.keyboard(k), (x, -0.12, 0.0))
    pr.chair(k, (10.8, 18.2, Z), 80, BLACK, BLACK)
    pr.chair(k, (10.9, 19.7, Z), 120, BLACK, BLACK, fallen=True)
    for y in (17.0, 18.0, 20.4, 21.4):
        with A(14.25, y, -90) as a:
            a.put(fu.rack(k))
            a.col((0, 0, 1.05), (0.8, 0.8, 2.1), "sheet_metal")
    with A(12.4, 16.1, 0) as a:
        a.put(ma.crate(k, (0.7, 0.5, 0.8)), (-0.9, 0.05, 0))
        a.flat((-0.9, 0.05, 0.805), 0.62, 0.44, "passports")
        a.col((-0.9, 0.05, 0.4), (0.7, 0.5, 0.8), "crate")
    k.slab(9.6, 16.4, 13.2, 16.5, CEIL - 0.06, CEIL - 0.02, "emissive", (0.42, 0.5, 0.56), faces="all")
    k.slab(9.6, 20.6, 13.2, 20.7, CEIL - 0.06, CEIL - 0.02, "emissive", (0.42, 0.5, 0.56), faces="all")
    light((11.4, 17.4, Z + 3.0), (0.72, 0.88, 1.0), 40, rng=7)
    light((11.4, 20.6, Z + 3.0), (0.72, 0.88, 1.0), 40, rng=7)
    # ---- bedrooms
    for x, y, yaw, thr, lx in ((-12.9, 25.8, 0, NAVY, -9.2), (-5.4, 25.8, 0, (0.40, 0.12, 0.09), -2.2), (5.6, 25.8, 0, (0.13, 0.26, 0.14), 2.2), (11.2, 25.8, 0, (0.36, 0.10, 0.20), 12.6)):
        pr.bed(k, (x, y, Z), yaw, LINEN, thr)
        pr.rug(k, x, 23.9, Z, 1.2, 2.2, 90, "rug")
        pr.lamp(k, (lx, 26.6, Z), 1.5, light)
    for x in (-7.6, 7.6):
        with A(x, 26.75, 0) as a:
            a.put(fu.cabinet(k, 1.3, 0.55, 2.2))
            a.col((0, 0, 1.1), (1.3, 0.55, 2.2), "wood")
    pr.table(k, (-9.3, 22.95, Z), 0, 1.1, 0.5, 0.78)
    pr.table(k, (2.6, 22.95, Z), 0, 1.2, 0.5, 0.78)
    pr.chair(k, (2.5, 23.7, Z), 10)
    # ---- the watch passage: a stool at every pane, a tripod, an ashtray
    for x in (-11.6, -5.0, 5.0, 10.8):
        pr.stool(k, (x + 0.7, 28.25, Z), 0.62, STEEL, BLACK)
        with A(x - 0.35, 27.75, 0) as a:
            a.put(fu.tripod(k))
    for x0, x1 in ((-14.6, -1.7), (1.7, 14.6)):
        k.tube([(x0, 28.55, Z + 2.9), (x1, 28.55, Z + 2.9)], 0.045, "galv", STEEL, sides=6)
        k.tube([(x0, 28.45, Z + 2.78), (x1, 28.45, Z + 2.8)], 0.025, "plastic", BLACK, sides=5)
    for x in (-13.6, -8.2, -3.0, 3.0, 8.2, 13.9):
        light((x, 28.3, Z + 2.7), (1.0, 0.5, 0.3), 9, rng=4.5)
        with A(x, 28.62, 0, Z + 2.55) as a:
            a.put(fu.bulkhead(k), (0, 0.075, 0))
    pr.pendant(k, (0, 25.2, Z + 2.4), CEIL, 0.24, (0.52, 0.42, 0.28), light, 34)


def outside(c):
    k, light, rng = c.k, c.light, c.rng
    # ---- the loggia
    k.slab(-15.3, -3.4, 15.3, 0.0, Z - 0.9, Z, "travertine", (0.52, 0.49, 0.45), surface="concrete", faces=["+z", "-y", "-x", "+x"])
    for x in (-14.6, -9.6, -3.3, 3.3, 9.6, 14.6):
        column(k, x, -3.0, Z, TOP - 0.02, 0.21)
    k.slab(-15.0, -3.3, 15.0, -2.75, TOP - 0.32, TOP - 0.02, S, WHITE, faces=["-z", "-y", "+y", "-x", "+x"])
    steps(k, (0, -5.3, 3.0), (0, -3.4, Z), 11.0, "travertine", (0.54, 0.51, 0.47), n=4)
    for s in (-1, 1):
        ar.parapet(k, s * 9.5 - 3.9, -3.36, s * 9.5 + 3.9, -3.1, Z, Z + 0.72)
        c.boug.append(((s * 10.6, -3.3, Z + 0.75), (2.6, 0.4), 12))
        pr.sofa(k, (s * (11.4 if s < 0 else 8.6), -0.65 - (0.9 if s > 0 else 0), Z), 0 if s < 0 else 90, 2.2, LINEN)
        pr.table(k, (s * (11.4 if s < 0 else 10.0), -1.75, Z), 0, 1.1, 0.6, 0.42, "teak", TEAK)
        for x in (s * 6.9, ):
            pr.planter(k, (x, -0.5, Z), 0.4, 0.66, AQUA)
            c.plants.append(((x, -0.5, Z + 0.62), "fan", 1.05))
        pr.pendant(k, (s * 8.4, -1.6, Z + 2.3), TOP - 0.02, 0.26, (0.52, 0.41, 0.27))
    # ---- roof terrace: parapets, the stairs up either flank
    ph = 1.02
    RT = TOP + 0.3
    def para(x0, y0, x1, y1):  # noqa: E306
        ar.parapet(k, x0, y0, x1, y1, RT, RT + ph, below=0.42)
    para(-15.0, -3.3, -9.0, -3.08)
    para(-7.2, -3.3, -1.6, -3.08)
    para(1.6, -3.3, 7.2, -3.08)
    para(9.0, -3.3, 15.0, -3.08)
    for x in (-8.1, 0.0, 8.1):  # gaps with a rail: shots go through, people don't
        w = 0.9 if x else 1.6
        with At(k, (x, -3.19, RT), 0) as a:
            a.put(fu.rail(k, 2 * w, 1.02))
        k.col((x, -3.19, RT + 0.5), (2 * w, 0.1, 1.0), "steel_post", clip=True)
    for s in (-1, 1):
        para(min(s * 15, s * 14.78), -3.08, max(s * 15, s * 14.78), 5.3)
        x = s * 16.05
        steps(k, (x, -1.45, Z - 0.1), (x, 5.35, RT), 1.7, "travertine", (0.52, 0.49, 0.45))
        k.slab(min(s * 15.0, s * 16.95), 5.35, max(s * 15.0, s * 16.95), 7.0, RT - 0.3, RT, "travertine", (0.52, 0.49, 0.45), surface="concrete", faces="all")
        # the stair's outer wall, stepped, and the landing's
        n = 5
        for i in range(n):
            y0, y1 = -1.45 + 6.8 * i / n, -1.45 + 6.8 * (i + 1) / n
            zt = Z - 0.1 + (RT - Z + 0.1) * (i + 1) / n + 0.75
            k.slab(min(s * 16.95, s * 17.15), y0, max(s * 16.95, s * 17.15), y1, Z - 1.0, zt, S, WHITE, surface="concrete")
            with ar.Run(k, "main", 0.6) as r:
                ar.coping(r, min(s * 16.95, s * 17.15), y0, max(s * 16.95, s * 17.15), y1, zt, 0.06, 0.04)
        k.slab(min(s * 16.95, s * 17.15), 5.35, max(s * 16.95, s * 17.15), 7.2, Z - 1.0, RT + 0.95, S, WHITE, surface="concrete")
        k.slab(min(s * 15.0, s * 17.15), 7.0, max(s * 15.0, s * 17.15), 7.2, Z - 1.0, RT + 0.95, S, WHITE, surface="concrete")
        with ar.Run(k, "main", 0.6) as r:
            ar.coping(r, min(s * 16.95, s * 17.15), 5.35, max(s * 16.95, s * 17.15), 7.2, RT + 0.95, 0.07, 0.045)
            ar.coping(r, min(s * 15.0, s * 16.90), 7.0, max(s * 15.0, s * 16.90), 7.2, RT + 0.95, 0.07, 0.045)
        c.boug.append(((s * 17.2, 3.0, Z + 2.6), (0.4, 2.6), 13))
    para(-5.6, 9.28, 5.6, 9.5)
    for s in (-1, 1):
        para(min(s * 5.6, s * 5.38), 7.2, max(s * 5.6, s * 5.38), 9.28)
    pr.parasol(k, (-10.5, 1.2, RT), 1.7, 2.6, LINEN, AQUA)
    pr.lounger(k, (-11.8, 1.6, RT), 0)
    pr.lounger(k, (-9.2, 1.4, RT), 8)
    pr.sofa(k, (10.6, 4.6, RT), 0, 3.0, (0.18, 0.40, 0.42))
    pr.sofa(k, (12.6, 2.6, RT), -90, 2.0, (0.18, 0.40, 0.42))
    pr.table(k, (10.6, 2.9, RT), 0, 1.3, 0.8, 0.42, "teak", TEAK)
    pr.bottles(k, (10.6, 2.9, RT + 0.42), 0, 6, 0.5, rng)
    pr.counter(k, (-6.6, 6.0, RT), 0, 3.0, 0.6, 1.1, "teak", "teak", TEAK)
    for x in (-12.8, 12.8, -4.2, 4.2):
        pr.planter(k, (x, 6.2 if abs(x) > 5 else 8.4, RT), 0.42, 0.66)
        c.plants.append(((x, 6.2 if abs(x) > 5 else 8.4, RT + 0.62), "fan", 1.0))
    # strings of bulbs over the terrace
    k.kind, k.lm = "detail", 0.3
    for (x0, y0), (x1, y1) in (((-14.9, -3.2), (-4.8, 6.9)), ((-4.8, 6.9), (4.8, -3.2)), ((4.8, -3.2), (14.9, 6.9))):
        pts = [(x0 + (x1 - x0) * t, y0 + (y1 - y0) * t, RT + 2.7 - 2.4 * t * (1 - t)) for t in np.linspace(0, 1, 13)]
        k.tube(pts, 0.012, "plastic", BLACK, sides=3)
        for p in pts[1:-1]:
            fu.bulb(k).place((p[0], p[1], p[2]), k=k)
    for x, y in ((-14.9, -3.2), (-4.8, 6.9), (4.8, -3.2), (14.9, 6.9)):
        k.cyl((x, y, RT), (x, y, RT + 2.75), 0.035, "darkwood", TEAK, sides=8)
    k.kind, k.lm = "main", 1.0
    # ---- front door: steps, lions' plinths with lanterns, the name on a board
    for s in (-1, 1):
        k.slab(-16.2, 13 + s * 2.0 - 0.35, -15.0, 13 + s * 2.0 + 0.35, Z - 0.8, Z + 0.62, S, WHITE, surface="concrete")
        with ar.Run(k, "main", 0.7) as r:
            ar.coping(r, -16.2, 13 + s * 2.0 - 0.35, -15.0, 13 + s * 2.0 + 0.35, Z + 0.55, 0.075, 0.05)
        pr.planter(k, (-15.7, 13 + s * 2.0, Z + 0.62), 0.34, 0.5, AQUA)
        c.plants.append(((-15.7, 13 + s * 2.0, Z + 1.1), "fan", 0.9))
        c.boug.append(((-15.2, 13 + s * 4.6, Z + 2.9), (0.4, 1.3), 13))
    k.slab(-16.4, 11.4, -15.0, 14.6, Z - 0.5, Z, "travertine", WHITE, surface="concrete", faces=["+z", "-x", "-y", "+y"])
    k.ramp_col((-17.2, 13.0, Z - 0.2), (-16.3, 13.0, Z), 3.2, "concrete")
    # a tiled hood over the door
    k.lm = 0.7
    k.slope((-17.3, 15.0, Z + 3.05), (-17.3, 11.0, Z + 3.05), (-15.1, 11.0, Z + 3.72), (-15.1, 15.0, Z + 3.72), GLAZE, sag=0.05, lift=(0.24, 0.24), steps=2)
    for y in (11.2, 14.8):
        with ar.Run(k, "main", 0.6) as r:  # a carved arm out of the wall, a beam along the front
            O = [(0, 0), (-0.12, 0), (-0.16, 0.18), (-0.55, 0.50), (-1.45, 0.66), (-1.95, 0.70), (-1.95, 0.60), (-1.50, 0.55), (-0.70, 0.34), (-0.36, 0.10), (-0.30, -0.18), (0, -0.30)]
            r.add(ar.raw([(-15.02 + x, y + q * 0.06, Z + 2.36 + h) for q in (-1, 1) for x, h in O], ar._slab(len(O)), fix=True).bevel(0.012, 1), "darkwood", TEAK, grain="x")
    with ar.Run(k, "main", 0.6) as r:
        ar.beam(r, (-16.75, 11.05, Z + 3.12), (-16.75, 14.95, Z + 3.12), 0.11, 0.13)
    k.lm = 1.0
    # the back door's and the side doors' steps, wall lamps
    k.slab(-1.4, 29.0, 1.4, 30.6, Z - 0.6, Z, "travertine", WHITE, surface="concrete", faces=["+z", "-x", "+x", "+y"])
    k.slab(15.0, 12.9, 16.4, 15.1, Z - 0.6, Z, "travertine", WHITE, surface="concrete", faces=["+z", "+x", "-y", "+y"])
    k.ramp_col((17.4, 14.0, Z - 0.2), (16.3, 14.0, Z), 2.2, "concrete")
    k.ramp_col((0, 31.6, Z - 0.22), (0, 30.5, Z), 2.6, "concrete")


def zones(c):
    """Rooms, for the hiding rules and the sound: (building, box)."""
    k = c.k
    for a in ((-15, 0, 15, 7), (-15, 7, -8.6, 29), (8.6, 7, 15, 29), (-8.6, 22.4, 8.6, 29)):
        k.marker("room", ((a[0] + a[2]) / 2, (a[1] + a[3]) / 2, Z + 1.7), size=[a[2] - a[0], a[3] - a[1], 3.6], building="house")


def build(c):
    c.k.zone = ""
    shell(c)
    trims(c)
    slabs(c)
    roofs(c)
    court(c)
    rooms(c)
    outside(c)
    zones(c)
