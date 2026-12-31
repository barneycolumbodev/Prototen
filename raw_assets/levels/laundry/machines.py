"""The hard cover of Spin Cycle, dressed. Each function takes the plan's box (centre, size) and fills
it to its faces: a round that hits the collider hits something you can see. Nothing stands out more
than about 8 cm.
"""
import math

import numpy as np
from envkit import rot_y, rot_z
from stuff import (COLOURS, RNG, UP, WHITES, Face, crumple, dial, folded, gauge, grey, grid_mesh, heap, knot, nylon_bag, parcel, pick, pipe, place, puff, rnd,
                   shade, valve)

K = None
BLACK = (0.07, 0.07, 0.07)
RED = (0.46, 0.07, 0.05)
JADE = (0.27, 0.36, 0.30)
CREAMY = (0.56, 0.52, 0.42)


def use(kit):
    global K
    K = kit


def faces(c, s):
    """The four sides of a plan box: south, east, north, west, each with its width."""
    x, y = c[0], c[1]
    return (Face(x, y - s[1] / 2, 0), s[0]), (Face(x + s[0] / 2, y, 90), s[1]), (Face(x, y + s[1] / 2, 180), s[0]), (Face(x - s[0] / 2, y, -90), s[1])


def lid(c, s, mat, tint=None, z=None):
    z = s[2] if z is None else z
    x, y = c[0], c[1]
    K.quad((x - s[0] / 2, y - s[1] / 2, z), (x + s[0] / 2, y - s[1] / 2, z), (x + s[0] / 2, y + s[1] / 2, z), (x - s[0] / 2, y + s[1] / 2, z), mat, tint)


def rivets(f, a0, a1, z, n, tint=grey(0.36)):
    for i in range(n):
        a = a0 + (a1 - a0) * i / (n - 1)
        f.box(a, z, 0.022, 0.022, 0.012, "galv", tint)


# ====================================================================== washers

def porthole(f, a, z, r, depth, running, ring=grey(0.42), wash=True):
    """A chrome ring worn dull, the drum behind it, washing slumped inside."""
    f.turn(a, z, [(r + 0.075, 0), (r + 0.075, 0.035), (r + 0.03, 0.062), (r - 0.015, 0.045), (r - 0.02, -0.02)], "galv", ring, sides=20 if r > 0.4 else 16)
    f.turn(a, z, [(r, 0), (r * 0.96, -depth), (0.0, -depth - 0.03)], "galv", grey(0.15), sides=12, smooth=True)
    f.box(a - r - 0.085, z, 0.05, 0.20, 0.06, "galv", grey(0.30))
    f.box(a + r + 0.075, z + 0.02, 0.05, 0.13, 0.085, "galv", grey(0.46))
    if running:
        q = f.at(a, z, -depth * 0.5)
        K.marker("drum", q, yaw=f.yaw, r=round(r * 0.93, 3), speed=round(rnd(0.75, 1.25), 2), load=int(RNG.integers(0, 4)))
    elif wash:
        q = f.at(a, z - r * 0.62, -depth * 0.55)
        crumple(q, r * 1.45, depth * 1.0, r * 0.7, f.yaw, tint=shade(pick(WHITES + COLOURS), 0.7), n=5)


def washer_bank(c, s, number, mat, tint, trim, alive):
    """Industrial washers back to back, driers over them. alive: share of the machines running."""
    zt = s[2]
    n = 5
    for f, L in (faces(c, s)[1], faces(c, s)[3]):
        u = L / n
        f.quad(-L / 2, 0.0, L / 2, 0.14, "concrete", grey(0.42), out=0.03)
        f.box(0, 0.125, L, 0.03, 0.035, "concrete", grey(0.45))
        for i in range(n):
            a = -L / 2 + (i + 0.5) * u
            w = u - 0.035
            t = shade(tint, rnd(0.88, 1.08))
            m = mat
            dead = RNG.random() < 0.16
            if RNG.random() < 0.14:  # a panel off some other machine
                m, t = pick([("rustsheet", grey(0.5)), ("flaked", grey(0.5)), ("enamel", grey(0.46)), ("galv", grey(0.36))])
            # seams between machines
            f.quad(a + w / 2, 0.14, a + w / 2 + 0.035, zt, "plastic", grey(0.05), out=-0.012)
            # washer
            f.holed(a - w / 2, 0.14, a + w / 2, 1.90, a, 1.06, 0.45, m, t, sides=20)
            run = not dead and RNG.random() < alive
            porthole(f, a, 1.06, 0.45, 0.34, run)
            f.box(a, 0.30, w * 0.82, 0.18, 0.012, m, shade(t, 0.92))  # kick panel
            rivets(f, a - w * 0.38, a + w * 0.38, 0.36, 4)
            # controls: a wooden batten, dials, a lamp, a coin tin nobody has emptied
            f.box(a, 2.06, w, 0.30, 0.045, "paint_metal", trim)
            for j, da in enumerate((-0.42, -0.24)):
                f.peg(a + da * w, 2.07, 0.055 - 0.012 * j, 0.03, "plastic", grey(0.10), out=0.045, sides=8)
                f.box(a + da * w, 2.085, 0.012, 0.05, 0.036, "plastic", grey(0.55), out=0.045)
            f.box(a + 0.02 * w, 2.06, 0.26, 0.15, 0.012, "galv", grey(0.42), out=0.045)
            lamp = (0.75, 0.09, 0.05) if dead else ((0.10, 0.55, 0.16) if run else grey(0.10))
            f.peg(a + 0.30 * w, 2.10, 0.022, 0.018, "emissive", lamp, out=0.045, sides=6, emit=3.0 if run or dead else 0.0)
            f.box(a + 0.40 * w, 2.05, 0.045, 0.12, 0.03, "plastic", RED if i % 2 else grey(0.12), out=0.045)
            # drier on top
            f.holed(a - w / 2, 2.22, a + w / 2, zt, a, 2.80, 0.33, m, shade(t, 0.96))
            porthole(f, a, 2.80, 0.33, 0.24, not dead and RNG.random() < alive * 0.5, ring=grey(0.36), wash=RNG.random() < 0.5)
            f.box(a, 3.25, w * 0.6, 0.10, 0.01, "grate", grey(0.4))
            if dead:
                f.paper(a + rnd(-0.1, 0.1), 1.12, 0.32, 0.40, "broken", tilt=rnd(-7, 7), out=0.066)
                f.box(a, 1.30, 0.42, 0.05, 0.004, "cardboard", (0.6, 0.55, 0.40), out=0.064)
            elif RNG.random() < 0.3:
                f.paper(a - w * 0.36, 1.62, 0.20, 0.10, pick(["w_slip", "w_hot", "w_smoke"]), tilt=rnd(-3, 3))
    # the ends: big brushed numbers, so you know which machine you're circling
    for f, W in (faces(c, s)[0], faces(c, s)[2]):
        f.quad(-W / 2, 0.14, W / 2, zt, mat, tint)
        f.box(0, 0.07, W + 0.06, 0.14, 0.03, "concrete", grey(0.42))
        for a in (-W / 2 + 0.045, W / 2 - 0.045):
            f.box(a, zt / 2 + 0.07, 0.09, zt - 0.14, 0.02, mat, shade(tint, 0.8))
        for z in (0.24, zt - 0.05):
            f.box(0, z, W, 0.09, 0.02, mat, shade(tint, 0.8))
        q = min(W - 0.22, 1.42)
        f.paper(0, 1.95, q, q, "n" + number, out=0.004)
        f.quad(-W / 2 + 0.05, 0.30, W / 2 - 0.05, 0.30 + (W - 0.1) / 4, "signs", None, out=0.022, rect="chevron")
        f.box(-W * 0.22, 3.02, 0.34, 0.40, 0.055, "paint_metal", grey(0.34))
        f.paper(-W * 0.22, 3.04, 0.22, 0.11, "w_volt", out=0.058)
        gauge(f, W * 0.18, 3.0, 0.085)
        f.box(W * 0.36, 2.9, 0.05, 0.6, 0.04, "galv", grey(0.38))
    lid(c, s, mat, shade(tint, 0.7))
    # plumbing on the roof of it
    x, y, L = c[0], c[1], s[1]
    for dx, z, r, m, t in ((-0.35, zt + 0.20, 0.075, "galv", grey(0.44)), (0.05, zt + 0.16, 0.05, "flaked", grey(0.5)), (0.40, zt + 0.24, 0.095, "linen", (0.40, 0.38, 0.33))):
        pipe([(x + dx, y - L / 2 + 0.15, z), (x + dx, y + L / 2 - 0.15, z)], r, m, t)
        for i in range(n):
            q = y - L / 2 + (i + 0.5) * L / n + dx * 0.3
            K.cyl((x + dx, q, zt), (x + dx, q, z), r * 0.6, m, t, sides=6, caps=False)
    for i in range(3):
        valve((x + pick([-0.35, 0.05]), y - L * 0.32 + i * L * 0.32, zt + 0.42), UP, 0.10, pick([RED, (0.12, 0.22, 0.34)]))


def top_clutter(c, s, seed_items):
    for kind, dx, dy, yaw in seed_items:
        p = (c[0] + dx, c[1] + dy, s[2] + 0.005)
        if kind == "box":
            place("cardboard_box_01", p, yaw, 1.2)
        elif kind == "rwb":
            nylon_bag(p, (0.66, 0.4, 0.5), yaw)
        elif kind == "knot":
            knot(p, (0.62, 0.62, 0.55), None, pick(["floral_a", "floral_b"]), "cloth")
        elif kind == "bucket":
            place("wooden_bucket_02", p, yaw, 0.8)
        elif kind == "soap":
            place("multi_cleaner_5_litre", p, yaw, 1.1)
        elif kind == "basin":
            K.lathe(np.array(p), [(0.17, 0), (0.26, 0.12), (0.275, 0.12), (0.18, 0.008)], "enamel", pick([(0.52, 0.52, 0.5), (0.5, 0.36, 0.34)]), sides=12)
        elif kind == "stack":
            folded(p, 0.42, 0.32, rnd(0.2, 0.4), yaw)


# ====================================================================== the west: press and steam

def press(c, s):
    """The mangle: a flatwork ironer as long as the room is wide, sheet-iron hood, padded rollers.
    A Golden Dragon tablecloth has been left half through it."""
    L = s[1]
    sides = faces(c, s)
    for k, (f, _w) in enumerate((sides[1], sides[3])):
        f.box(0, 0.08, L, 0.16, 0.02, "concrete", grey(0.4))
        n = 4
        for i in range(n):
            a = -L / 2 + (i + 0.5) * L / n
            w = L / n
            f.quad(a - w / 2, 0.16, a + w / 2, 0.92, "paint_metal", shade(JADE, rnd(0.9, 1.1)))
            f.box(a, 0.54, w - 0.16, 0.52, 0.018, "paint_metal", shade(JADE, rnd(0.8, 0.95)))
            rivets(f, a - w * 0.40, a + w * 0.40, 0.78, 5)
            f.box(a + w * 0.34, 0.5, 0.03, 0.16, 0.05, "galv", grey(0.4))
        # the feed: a worn timber table edge, then the rollers in their slot
        f.box(0, 0.96, L, 0.09, 0.05, "planks", grey(0.5))
        f.quad(-L / 2, 1.0, L / 2, 1.66, "plastic", grey(0.045), out=-0.22)
        for z, t in ((1.18, (0.50, 0.47, 0.40)), (1.47, (0.46, 0.42, 0.34))):
            K.cyl(f.at(-L / 2 + 0.16, z, -0.12), f.at(L / 2 - 0.16, z, -0.12), 0.135, "linen", t, sides=14, caps=False)
        for a in (-L / 2 + 0.08, 0.0, L / 2 - 0.08):
            f.box(a, 1.33, 0.16, 0.70, 0.22, "paint_metal", shade(JADE, 0.7), out=-0.20)
        for a in (-L / 2 + 0.08, L / 2 - 0.08):
            f.peg(a, 1.33, 0.10, 0.05, "galv", grey(0.4), out=0.02, sides=10)
        # hood
        f.box(0, 1.72, L, 0.10, 0.05, "galv", grey(0.40))
        for i in range(n):
            a = -L / 2 + (i + 0.5) * L / n
            w = L / n
            f.quad(a - w / 2, 1.77, a + w / 2, s[2], "rustsheet", grey(rnd(0.44, 0.54)))
            f.box(a + w / 2 - 0.02, 2.58, 0.05, s[2] - 1.8, 0.025, "rustsheet", grey(0.38))
            if i in (0, 3):
                f.box(a, 2.95, 1.0, 0.42, 0.015, "grate", grey(0.38))
        for i, a in enumerate((-0.6, -0.36, 0.42)):
            gauge(f, a, 2.12, 0.095 if i < 2 else 0.12)
        f.board(0.0 if k else 0.1, 2.82, 1.7, 0.64, "b_press")
        f.paper(-L * 0.36, 2.2, 0.44, 0.22, "w_hot", tilt=2)
        f.paper(L * 0.36, 2.2, 0.44, 0.22, "w_steam", tilt=-1.5)
        f.box(L * 0.24, 1.98, 0.24, 0.3, 0.06, "paint_metal", grey(0.34))
        for j, col in enumerate(((0.1, 0.5, 0.16), (0.7, 0.08, 0.05))):
            f.peg(L * 0.24 - 0.05 + j * 0.10, 2.03, 0.024, 0.02, "plastic", col, out=0.06, sides=7)
        # what was going through
        for a, w, rect, m in (((-1.9, 1.6, "damask", "cloth"), (1.3, 1.3, None, "linen")) if k == 0 else ((1.5, 1.7, "hotel_sheet", "cloth"),)):
            cloth_drop(f, a, w, rect, m)
    for f, W in (sides[0], sides[2]):
        f.quad(-W / 2, 0, W / 2, s[2], "paint_metal", shade(JADE, 0.92))
        f.box(0, 0.08, W, 0.16, 0.02, "concrete", grey(0.4))
        for a in (-W / 2 + 0.05, W / 2 - 0.05):
            f.box(a, s[2] / 2, 0.10, s[2], 0.02, "paint_metal", shade(JADE, 0.7))
        # chain guard: the drive that turns the rollers
        f.box(0.0, 1.3, 1.3, 0.62, 0.06, "paint_metal", (0.42, 0.10, 0.07))
        for a in (-0.38, 0.38):
            f.turn(a, 1.3, [(0.24, 0.06), (0.24, 0.075), (0.18, 0.08)], "paint_metal", (0.36, 0.09, 0.06), sides=14)
        rivets(f, -0.55, 0.55, 1.55, 6)
        f.paper(0.55, 2.3, 0.42, 0.21, "w_volt", tilt=1)
        f.box(-0.45, 2.45, 0.5, 0.7, 0.05, "paint_metal", grey(0.34))
        f.box(-0.45, 2.45, 0.42, 0.6, 0.008, "paint_metal", grey(0.40), out=0.05)
        f.box(0.1, 2.9, 0.05, 1.0, 0.04, "galv", grey(0.4))
    lid(c, s, "rustsheet", grey(0.34))
    # flues
    for dy in (-2.1, 2.1):
        pipe([(c[0], c[1] + dy, s[2]), (c[0], c[1] + dy, 8.4)], 0.24, "galv", grey(0.38), sides=12, flange=1.3)


def cloth_drop(f, a, w, rect, mat):
    """Cloth out of the rollers and down the front, over the table edge."""
    P = np.zeros((7, 8, 3))
    prof = [(0.30, 0.055), (0.52, 0.062), (0.78, 0.060), (0.94, 0.066), (1.02, 0.040), (1.10, -0.02), (1.30, -0.07)]
    for j, (z, o) in enumerate(prof):
        for i in range(8):
            u = i / 7
            fold = math.sin(u * 17 + a) * 0.018 * (1 - min(j / 4, 1))
            P[j, i] = f.at(a + (u - 0.5) * w * (1 - 0.05 * (1 - j / 6)), z - 0.03 * math.sin(u * 4 + a) * (j == 0), o + fold)
    grid_mesh(P, mat, None if rect else WHITES[1], rect, uv=(w, 1.3))


def tumblers(c, s):
    """Gas-fired driers in old green paint, a door as wide as a man's arms."""
    n = 3
    for f, L in (faces(c, s)[1], faces(c, s)[3]):
        u = L / n
        for i in range(n):
            a = -L / 2 + (i + 0.5) * u
            w = u - 0.03
            t = shade(JADE, rnd(0.95, 1.2))
            f.quad(a + w / 2, 0, a + w / 2 + 0.03, s[2], "plastic", grey(0.05), out=-0.01)
            f.box(a, 0.08, w, 0.16, 0.02, "concrete", grey(0.4))
            f.holed(a - w / 2, 0.16, a + w / 2, 2.35, a, 1.32, 0.52, "paint_metal", t, sides=18)
            porthole(f, a, 1.32, 0.52, 0.36, i != 1, ring=shade(t, 0.75))
            f.quad(a - w / 2, 2.35, a + w / 2, s[2], "paint_metal", shade(t, 0.9))
            f.box(a, 2.35, w, 0.05, 0.03, "galv", grey(0.38))
            f.box(a, 2.92, w * 0.72, 0.5, 0.014, "grate", grey(0.42))
            f.box(a, 0.40, w * 0.7, 0.26, 0.014, "grate", grey(0.35))
            gauge(f, a - 0.45, 2.12, 0.07)
            f.peg(a + 0.45, 2.12, 0.05, 0.035, "plastic", grey(0.1), sides=8)
            f.peg(a + 0.30, 2.12, 0.02, 0.02, "emissive", (0.75, 0.35, 0.06), sides=6, emit=3.0 if i != 1 else 0)
        f.paper(-L / 2 + u * 0.5, 2.62, 0.5, 0.25, "w_steam", out=0.02)
    for f, W in (faces(c, s)[0], faces(c, s)[2]):
        f.quad(-W / 2, 0, W / 2, s[2], "paint_metal", shade(JADE, 1.05))
        f.box(0, 0.08, W, 0.16, 0.02, "concrete", grey(0.4))
        f.box(0, 1.5, W - 0.24, 1.9, 0.02, "paint_metal", shade(JADE, 0.9))
        rivets(f, -W / 2 + 0.2, W / 2 - 0.2, 2.36, 6)
        f.paper(0.05, 1.75, 0.72, 0.72, pick(["fu"]), tilt=45, out=0.026)
        f.box(-0.3, 2.85, 0.4, 0.5, 0.05, "paint_metal", grey(0.33))
    lid(c, s, "paint_metal", shade(JADE, 0.6))
    for i in range(n):
        y = c[1] - s[1] / 2 + (i + 0.5) * s[1] / n
        pipe([(c[0], y, s[2]), (c[0], y, 5.6 + 0.3 * i), (c[0] - 1.2, y, 6.1 + 0.3 * i), (c[0] - 1.2, y, 8.4)], 0.20, "galv", grey(0.40), sides=10, flange=1.2)


# ====================================================================== the racks and the counter

def pigeonholes(c, s, cols=10, rows=5):
    """Clean return: a wall of parcels. Brown paper, white string, a ticket on every one."""
    x, y, _ = c
    W, D, H = s
    for f, w in (faces(c, s)[0], faces(c, s)[2]):
        t = 0.04
        z0, dz = 0.16, (H - 0.24) / rows
        f.quad(-w / 2, 0.0, w / 2, 0.16, "planks", grey(0.42))
        f.quad(-w / 2, 0.16, w / 2, H, "boards", grey(0.26), out=-0.42)
        cw = w / cols
        for i in range(cols + 1):
            a = -w / 2 + i * cw
            f.box(np.clip(a, -w / 2 + t / 2, w / 2 - t / 2), H / 2 + 0.06, t, H - 0.12, 0.42, "planks", grey(rnd(0.42, 0.52)), out=-0.42)
        for j in range(rows + 1):
            f.box(0, z0 + j * dz, w, t, 0.42, "planks", grey(0.5), out=-0.42)
        for i in range(cols):
            for j in range(rows):
                a = -w / 2 + (i + 0.5) * cw
                z = z0 + j * dz + t / 2
                r = RNG.random()
                back = f.at(a, z, -0.20)
                front = "-y"
                if r < 0.52:
                    n = int(RNG.integers(1, 4))
                    h = min((dz - 0.12) / n, 0.2)
                    for q in range(n):
                        parcel(back + UP * q * h + f.x * rnd(-0.02, 0.02) + f.n * rnd(-0.03, 0.05), cw * rnd(0.74, 0.86), 0.32, h * 0.97, f.yaw + rnd(-4, 4), front)
                elif r < 0.84:
                    folded(back + f.n * 0.03, cw * rnd(0.72, 0.86), 0.30, (dz - 0.12) * rnd(0.55, 0.98), f.yaw + rnd(-2, 2))
                elif r < 0.92:
                    puff(back + UP * 0.17, (cw * 0.8, 0.34, 0.33), f.yaw, "cloth", rect=pick(["bag", "floral_a", "floral_b"]), p=3.2, n=2)
        for j in range(1, rows):  # shelf numbers in marker on tape
            f.box(-w / 2 + cw * 0.5 + (j % 3) * cw * 3, z0 + j * dz, 0.12, 0.034, 0.003, "cardboard", (0.7, 0.68, 0.55), out=0.0)
    for f, w in (faces(c, s)[1], faces(c, s)[3]):
        f.quad(-w / 2, 0, w / 2, H, "planks", grey(0.5))
        for a in (-w / 2 + 0.05, w / 2 - 0.05):
            f.box(a, H / 2, 0.10, H, 0.03, "planks", grey(0.40))
        f.board(0, 2.55, 1.16, 0.44, "b_pickup")
        f.paper(-0.30, 1.75, 0.34, 0.43, "rota", tilt=-2)
        f.paper(0.22, 1.72, 0.26, 0.325, "calendar", tilt=1)
        f.box(0.1, 1.2, 0.5, 0.04, 0.06, "planks", grey(0.4))
        for i in range(3):
            f.peg(-0.05 + i * 0.15, 1.17, 0.012, 0.075, "galv", grey(0.4), sides=5)
    lid(c, s, "planks", grey(0.36))


def counter(c, s):
    """Intake: the old shop counter, moved in here whole when the street front was bricked up."""
    H = s[2]
    for k, (f, w) in enumerate((faces(c, s)[2], faces(c, s)[0])):
        # panelled front
        f.quad(-w / 2, 0, w / 2, 1.05, "planks", grey(0.44))
        n = 5
        for i in range(n):
            a = -w / 2 + (i + 0.5) * w / n
            f.box(a, 0.56, w / n - 0.16, 0.66, 0.02, "jade", grey(0.5))
        f.box(0, 0.07, w, 0.14, 0.03, "planks", grey(0.3))
        f.box(0, 1.09, w, 0.08, 0.07, "planks", grey(0.58))
        # the grille over it, and what's behind
        f.quad(-w / 2, 1.13, w / 2, 2.35, "boards", grey(0.24), out=-0.45)
        K.quad(f.at(-w / 2, 1.13, 0), f.at(w / 2, 1.13, 0), f.at(w / 2, 1.13, -0.45), f.at(-w / 2, 1.13, -0.45), "planks", grey(0.5))
        for i in range(n + 1):
            f.box(np.clip(-w / 2 + i * w / n, -w / 2 + 0.05, w / 2 - 0.05), 1.76, 0.10, 1.24, 0.45, "planks", grey(0.42), out=-0.45)
        f.box(0, 2.38, w, 0.10, 0.05, "planks", grey(0.42))
        for i in range(n):
            a = -w / 2 + (i + 0.5) * w / n
            if i in (0, 2, 4) or k:
                m = 7
                for j in range(m):
                    aa = a - w / n * 0.40 + j * w / n * 0.8 / (m - 1)
                    K.cyl(f.at(aa, 1.13, -0.03), f.at(aa, 2.33, -0.03), 0.011, "paint_metal", (0.16, 0.24, 0.20), sides=5, caps=False)
                f.box(a, 1.76, w / n - 0.1, 0.03, 0.012, "paint_metal", (0.16, 0.24, 0.20), out=-0.036)
            q = f.at(a, 1.14, -0.24)
            r = (i + 2 * k) % 5
            if r == 0:
                parcel(q, 0.5, 0.3, 0.2, f.yaw + rnd(-6, 6))
                parcel(q + UP * 0.2, 0.44, 0.3, 0.16, f.yaw + rnd(-9, 9))
            elif r == 1:
                nylon_bag(q, (0.62, 0.34, 0.5), f.yaw + rnd(-8, 8))
            elif r == 2:
                folded(q, 0.5, 0.32, 0.5, f.yaw)
                folded(q + UP * 0.5, 0.46, 0.30, 0.3, f.yaw + 3)
            elif r == 3:
                place("boombox", q, f.yaw, 0.85)
            else:
                knot(q, (0.5, 0.40, 0.5), None, "floral_b", "cloth")
        # the header: shop board, prices, tickets
        f.quad(-w / 2, 2.43, w / 2, H, "planks", grey(0.46))
        f.board(0, 2.92, 2.1, 0.79, "b_intake", tint=grey(0.27))
        if k == 0:
            f.board(-w * 0.35, 2.88, 0.92, 0.92, "prices", tint=grey(0.27))
            for i in range(3):
                for j in range(7):
                    f.paper(w * 0.24 + j * 0.13, 2.68 + i * 0.20, 0.095, 0.095, "ticket", tilt=rnd(-9, 9), tint=pick([grey(0.5), (0.42, 0.52, 0.46), (0.56, 0.54, 0.40)]))
            f.paper(w * 0.39, 1.95, 0.40, 0.20, "w_smoke", out=0.01)
        else:
            f.paper(-w * 0.36, 2.9, 0.5, 0.5, "fu", tilt=45)
            f.paper(w * 0.36, 2.9, 0.36, 0.45, "calendar", tilt=-1)
    for f, w in (faces(c, s)[1], faces(c, s)[3]):
        f.quad(-w / 2, 0, w / 2, H, "planks", grey(0.47))
        for a in (-w / 2 + 0.05, w / 2 - 0.05):
            f.box(a, H / 2, 0.1, H, 0.03, "planks", grey(0.36))
        f.box(0, 1.09, w, 0.08, 0.05, "planks", grey(0.55))
        f.paper(-0.42, 1.95, 0.30, 1.05, "cp_c")
        f.paper(0.42, 1.95, 0.30, 1.05, "cp_d")
        f.peg(0.0, 2.05, 0.22, 0.045, "planks", grey(0.3), sides=18)
        dial(f, 0.0, 2.05, 0.195, 0.05)
    lid(c, s, "planks", grey(0.34))


def lockers(c, s):
    """Two rows of dented steel lockers, bolted to a timber frame."""
    H = s[2]
    cols = 9
    for k, (f, w) in enumerate((faces(c, s)[2], faces(c, s)[0])):
        cw = w / cols
        f.box(0, 0.06, w, 0.12, 0.02, "planks", grey(0.3))
        f.box(0, 1.76, w, 0.08, 0.02, "planks", grey(0.42))
        f.box(0, H - 0.03, w, 0.06, 0.02, "planks", grey(0.42))
        for j, (z0, z1) in enumerate(((0.12, 1.72), (1.80, H - 0.06))):
            for i in range(cols):
                a = -w / 2 + (i + 0.5) * cw
                t = pick([(0.30, 0.36, 0.33), (0.28, 0.33, 0.31), (0.34, 0.36, 0.33), (0.40, 0.38, 0.32), (0.26, 0.31, 0.36)])
                z = (z0 + z1) / 2
                f.quad(a - cw / 2, z0, a + cw / 2, z1, "plastic", grey(0.05), out=-0.015 if RNG.random() > 0.1 else -0.25)
                if RNG.random() < 0.08:  # door gone, somebody's things
                    f.quad(a - cw / 2, z0, a - cw / 2 + 0.03, z1, "paint_metal", shade(t, 0.8))
                    f.quad(a + cw / 2 - 0.03, z0, a + cw / 2, z1, "paint_metal", shade(t, 0.8))
                    folded(f.at(a, z0 + 0.02, -0.12), cw * 0.8, 0.2, 0.4, f.yaw, "stack_mixed")
                    continue
                bent = rnd(-2.5, 2.5) if RNG.random() < 0.2 else 0
                K.box(f.at(a, z, 0.008), (cw - 0.022, 0.016, z1 - z0 - 0.02), "paint_metal", t, yaw=f.yaw + bent, faces=["-x", "+x", "-y", "-z", "+z"])
                for q in range(4):
                    f.box(a, z1 - 0.18 - q * 0.045, cw * 0.5, 0.012, 0.004, "plastic", grey(0.04), out=0.017)
                f.box(a + cw * 0.34, z, 0.03, 0.12, 0.03, "galv", grey(0.38), out=0.016)
                if RNG.random() < 0.25:
                    f.paper(a, z + rnd(-0.1, 0.35), 0.17, 0.17, pick(["fu", "ticket", "drawing", "hotel_tag"]), tilt=rnd(-12, 12), out=0.022)
        f.paper(0.1 if k else -0.7, 1.45, 0.40, 0.20, "w_staff", out=0.024, tilt=1)
    for f, w in (faces(c, s)[1], faces(c, s)[3]):
        f.quad(-w / 2, 0, w / 2, H, "paint_metal", (0.29, 0.34, 0.31))
        for a in (-w / 2 + 0.05, w / 2 - 0.05):
            f.box(a, H / 2, 0.10, H, 0.025, "planks", grey(0.4))
        f.paper(0.05, 1.8, 0.52, 0.65, "rota", tilt=-2)
        f.paper(-0.42, 2.3, 0.30, 0.36, "drawing", tilt=4)
        for i in range(3):
            f.peg(-0.4 + i * 0.35, 1.35, 0.012, 0.07, "galv", grey(0.4), sides=5)
    lid(c, s, "planks", grey(0.34))


def bins(c, s):
    """The hotel's linen, stacked in its hampers in a timber rack against the wall."""
    sides = faces(c, s)
    H = s[2]
    for f, w in (sides[3], sides[0], sides[2]):
        n = max(2, int(round(w / 1.05)))
        cw = w / n
        f.quad(-w / 2, 0, w / 2, H, "boards", grey(0.22), out=-0.5)
        for i in range(n + 1):
            f.box(np.clip(-w / 2 + i * cw, -w / 2 + 0.05, w / 2 - 0.05), H / 2, 0.10, H, 0.5, "planks", grey(0.44), out=-0.5)
        for j in range(4):
            f.box(0, 0.06 + j * 1.1, w, 0.10, 0.5, "planks", grey(0.5), out=-0.5)
        for i in range(n):
            for j in range(3):
                a, z = -w / 2 + (i + 0.5) * cw, 0.12 + j * 1.1
                for q in range(2):
                    puff(f.at(a + rnd(-0.03, 0.03), z + 0.24 + q * 0.46, -0.22), (cw * 0.86, 0.44, 0.48), f.yaw + rnd(-5, 5), "cloth", rect="bag" if RNG.random() < 0.7 else pick(["rwb", "plain", "floral_a"]), p=4.0, n=2, lump=0.05)
    lid(c, s, "planks", grey(0.3))


# ====================================================================== brick housings

def brickwork(f, w, h, lower="brick", upper="limewash", split=1.35, tint=grey(0.46)):
    f.quad(-w / 2, 0, w / 2, split, lower, tint)
    f.quad(-w / 2, split, w / 2, h, upper, tint)


def boiler(c, s):
    """The boiler set in brick, its iron front facing the room."""
    S, E, N, _ = faces(c, s)
    H = s[2]
    f, w = E
    f.quad(-w / 2, 0, w / 2, H, "brick", grey(0.40))
    f.turn(0, 2.05, [(1.12, 0.0), (1.12, 0.05), (1.02, 0.075), (0.0, 0.075)], "flaked", grey(0.36), sides=26)
    for i in range(22):
        t = i / 22 * math.tau
        f.peg(math.cos(t) * 1.07, 2.05 + math.sin(t) * 1.07, 0.022, 0.025, "flaked", grey(0.3), out=0.055, sides=5)
    # fire doors, a line of light round them
    for a in (-0.36, 0.36):
        f.box(a, 1.45, 0.60, 0.50, 0.05, "flaked", grey(0.28), out=0.07)
        f.box(a, 1.45, 0.42, 0.05, 0.008, "emissive", (0.75, 0.17, 0.03), out=0.115, emit=3.0)
        f.box(a, 1.36, 0.42, 0.025, 0.008, "emissive", (0.75, 0.15, 0.03), out=0.115, emit=3.0)
        f.box(a + math.copysign(0.24, a), 1.45, 0.05, 0.22, 0.05, "galv", grey(0.3), out=0.11)
    f.box(0, 0.62, 1.7, 0.42, 0.03, "flaked", grey(0.3))
    f.box(0, 0.62, 1.4, 0.06, 0.006, "emissive", (0.7, 0.14, 0.03), out=0.03, emit=2.2)
    for a, z, r in ((-0.38, 2.45, 0.12), (0.0, 2.62, 0.15), (0.38, 2.45, 0.12)):
        gauge(f, a, z, r, out=0.075)
    f.board(0, 3.62, 1.5, 0.56, "b_boiler")
    f.paper(-1.05, 3.1, 0.40, 0.20, "w_steam", tilt=1)
    f.paper(1.05, 3.1, 0.40, 0.20, "w_hot", tilt=-2)
    f.box(0, 0.05, w + 0.04, 0.10, 0.05, "concrete", grey(0.36))
    for g, gw in (S, N):
        g.quad(-gw / 2, 0, gw / 2, H, "brick", grey(0.40))
        for z in (1.2, 3.3):
            g.box(0, z, gw, 0.09, 0.03, "flaked", grey(0.3))  # iron straps
    lid(c, s, "concrete", grey(0.3))
    x, y = c[0], c[1]
    K.lathe(np.array((x, y, H)), [(1.05, 0), (1.05, 0.2), (0.8, 0.6), (0.4, 0.85), (0.34, 0.9)], "flaked", grey(0.34), sides=20)
    pipe([(x, y, H + 0.85), (x, y, 8.6)], 0.30, "flaked", grey(0.34), sides=12, flange=1.1)
    pipe([(x + 0.9, y + 0.7, H), (x + 0.9, y + 0.7, 5.6), (x + 0.9, 4.0, 5.6), (-14.0, 4.0, 5.6)], 0.13, "linen", (0.38, 0.36, 0.31), sides=9)
    pipe([(x + 0.9, y - 0.7, H), (x + 0.9, y - 0.7, 5.25), (x + 0.9, -7.0, 5.25), (-9.4, -7.0, 5.25)], 0.10, "flaked", grey(0.45), sides=8)
    valve((x + 1.55, y + 0.9, 4.75), (1, 0, 0), 0.16)


def pipe_chase(c, s):
    """Where every drain and main in the building comes up: brick, half of it patched in tin."""
    H = s[2]
    for f, w in faces(c, s)[:2] + faces(c, s)[3:]:
        brickwork(f, w, H, "jade", "plasterbrick", 1.3)
        f.box(0, 1.30, w, 0.05, 0.02, "paint_metal", RED)
        f.box(w * 0.12, 2.75, w * 0.62, 1.9, 0.03, "tin", grey(0.44))
        rivets(f, -w * 0.18, w * 0.42, 3.62, 5)
        for i, a in enumerate((-w * 0.42, -w * 0.34, -w * 0.27)):
            r = (0.055, 0.04, 0.065)[i]
            K.cyl(f.at(a, 0, 0.02), f.at(a, H + 1.5, 0.02), r, "galv" if i != 1 else "flaked", grey(0.42), sides=7, caps=False)
        valve(f.at(-w * 0.34, 1.45, 0.12), f.n, 0.10)
    lid(c, s, "concrete", grey(0.3))


def power(c, s):
    """The electric room, padlocked. Everything beyond it is on one fuse."""
    H = s[2]
    for i, (f, w) in enumerate((faces(c, s)[2], faces(c, s)[1], faces(c, s)[3])):
        brickwork(f, w, H, "jade", "limewash", 1.3)
        f.box(0, 1.30, w, 0.05, 0.02, "paint_metal", RED)
        if i == 0:
            f.box(0, 1.08, 1.12, 2.16, 0.05, "paint_metal", (0.20, 0.27, 0.25))
            f.box(0, 1.08, 1.0, 2.04, 0.012, "paint_metal", (0.25, 0.33, 0.30), out=0.05)
            f.box(0.38, 1.05, 0.06, 0.16, 0.06, "galv", grey(0.4), out=0.05)
            f.paper(0, 1.65, 0.62, 0.31, "w_volt", out=0.066)
            f.paper(0.0, 2.62, 0.44, 0.44, "fu", tilt=45)
        else:
            place("utility_box_02", f.at(-0.7, 1.28, -0.16), f.yaw)
            place("power_box_01", f.at(0.55, 1.75, -0.12), f.yaw, 1.15)
            f.paper(0.55, 2.75, 0.56, 0.28, "w_volt")
        for a in (-0.9, -0.82, 0.62):
            K.cyl(f.at(a, 2.3, 0.02), f.at(a, H + 2.0, 0.02), 0.022, "galv", grey(0.4), sides=6, caps=False)
    lid(c, s, "concrete", grey(0.3))


# ====================================================================== vehicles

def wheel(c, n, r, w):
    n = np.asarray(n, np.float64)
    R = np.stack([np.cross(UP, n), UP, n], 1)
    h = w / 2
    K.lathe(np.asarray(c), [(r, -h), (r, h * 0.7), (r * 0.93, h), (r * 0.62, h * 1.03), (r * 0.58, h * 0.7)], "plastic", grey(0.09), sides=16, R=R, cap_top=False, cap_bottom=False)
    K.turned(np.asarray(c), [(r * 0.60, h * 0.85), (r * 0.48, h * 0.3), (r * 0.24, h * 0.5), (r * 0.16, h * 0.95)], "flaked", grey(0.42), sides=12, R=R, cap_top=True)


def lorry(c, s, nose=1):
    """Wing Kee's own lorry: a cab older than its driver, a box he built himself out of boards."""
    x, y, _ = c
    L, W, H = s
    R = rot_z(0 if nose > 0 else 180)
    at = lambda a, b, z: np.array((x, y, 0.0)) + R @ np.array((a, b, z))
    yaw = 0 if nose > 0 else 180
    cab = 1.75
    xb = L / 2 - cab  # where the cab starts
    paint = (0.24, 0.32, 0.36)
    # box body, timber
    bl = L - cab - 0.06
    bx = -L / 2 + bl / 2
    K.box(at(bx, 0, 0.66), (bl, W - 0.1, 0.20), "flaked", grey(0.26), yaw=yaw)
    for sd in (-1, 1):
        f = Face(*at(bx, sd * W / 2, 0)[:2], yaw + (0 if sd < 0 else 180))
        f.quad(-bl / 2, 0.76, bl / 2, H, "planks", (0.30, 0.36, 0.32))
        f.paper(0, 2.12, bl - 0.5, (bl - 0.5) / 3.0, "lorry", mat="cloth", out=0.012)
        for a in np.linspace(-bl / 2 + 0.05, bl / 2 - 0.05, 6):
            f.box(a, (H + 0.76) / 2, 0.08, H - 0.76, 0.03, "planks", grey(0.34))
        for z in (0.80, H - 0.05):
            f.box(0, z, bl, 0.09, 0.035, "planks", grey(0.34))
        f.quad(-bl / 2, 0.0, bl / 2, 0.66, "plastic", grey(0.045), out=-0.12)
    b = Face(*at(-L / 2, 0, 0)[:2], yaw - 90)
    b.quad(-W / 2, 0.76, W / 2, H, "planks", (0.30, 0.36, 0.32))
    b.quad(-W / 2, 0.0, W / 2, 0.76, "plastic", grey(0.045), out=-0.1)
    for a in (-W / 4, W / 4):
        b.box(a, 2.0, W / 2 - 0.08, 2.3, 0.025, "planks", (0.33, 0.40, 0.35))
        b.box(a - math.copysign(0.38, a) * -1, 2.0, 0.05, 2.4, 0.04, "flaked", grey(0.32))
        for z in (1.1, 2.9):
            b.box(a, z, W / 2 - 0.1, 0.05, 0.035, "flaked", grey(0.32))
    b.box(0, 0.66, W, 0.12, 0.05, "flaked", grey(0.3))
    for a in (-0.85, 0.85):
        b.box(a, 0.66, 0.16, 0.09, 0.02, "emissive", (0.55, 0.05, 0.03), out=0.05, emit=0.4)
    K.quad(at(-L / 2, -W / 2, H), at(-L / 2 + bl, -W / 2, H), at(-L / 2 + bl, W / 2, H), at(-L / 2, W / 2, H), "tin", grey(0.4))
    # cab: a side profile drawn across
    prof = [(xb, 0.42), (L / 2 - 0.04, 0.42), (L / 2, 0.55), (L / 2 - 0.02, 1.32), (L / 2 - 0.20, 2.18), (L / 2 - 0.34, 2.36), (xb, 2.40)]
    cy = W / 2 - 0.03
    v = np.array([(px, -cy, pz) for px, pz in prof] + [(px, cy, pz) for px, pz in prof])
    n = len(prof)
    fs = [list(range(n)), list(range(n, 2 * n))[::-1]] + [[(i + 1) % n, i, n + i, n + (i + 1) % n] for i in range(n)]
    K.mesh(v, fs, R, np.array((x, y, 0.0)), "paint_metal", paint)
    sl = math.degrees(math.atan2(0.18, 0.86))
    Rw = R @ rot_y(-sl)
    K.box(at(L / 2 - 0.105, 0, 1.75), (0.02, W - 0.34, 0.70), "glass", grey(0.5), R=Rw)
    K.box(at(L / 2 - 0.10, 0, 1.75), (0.024, 0.05, 0.74), "paint_metal", paint, R=Rw)
    K.box(at(L / 2 - 0.005, 0, 1.0), (0.03, 1.2, 0.34), "galv", grey(0.2), yaw=yaw)
    for i in range(5):
        K.box(at(L / 2 + 0.012, 0, 0.88 + i * 0.06), (0.012, 1.14, 0.018), "galv", grey(0.42), yaw=yaw)
    K.box(at(L / 2 - 0.02, 0, 0.50), (0.12, W, 0.17), "flaked", grey(0.36), yaw=yaw)
    K.box(at(L / 2 + 0.042, 0.0, 0.5), (0.006, 0.42, 0.11), "plastic", (0.62, 0.56, 0.30), yaw=yaw)
    for sd in (-1, 1):
        q = at(L / 2 - 0.01, sd * 0.78, 1.0)
        K.cyl(q, q + R @ np.array((0.035, 0, 0)), 0.13, "galv", grey(0.42), sides=12)
        K.cyl(q, q + R @ np.array((0.042, 0, 0)), 0.105, "glass" if sd < 0 else "emissive", grey(0.7) if sd < 0 else (0.5, 0.46, 0.38), sides=12)
        f = Face(*at(xb + cab / 2, sd * (W / 2 - 0.03), 0)[:2], yaw + (0 if sd < 0 else 180))
        f.quad(-0.62, 1.36, 0.42, 2.10, "glass", grey(0.5), out=0.008)
        for a in (-0.70, 0.50):
            f.box(a, 1.35, 0.018, 1.7, 0.004, "plastic", grey(0.07))
        f.box(-0.1, 1.33, 1.2, 0.03, 0.02, "paint_metal", shade(paint, 0.7))
        f.box(-0.52, 1.18, 0.16, 0.03, 0.03, "galv", grey(0.4))
        # arches and wheels
        for a, r in ((L / 2 - 0.98, 0.42), (-L / 2 + 1.35, 0.42)):
            w0 = at(a, sd * (W / 2 - 0.19), r)
            wheel(w0, R @ np.array((0, float(sd), 0)), r, 0.26)
        K.box(at(L / 2 - 0.98, sd * (W / 2 - 0.02), 0.93), (1.06, 0.05, 0.09), "paint_metal", shade(paint, 0.6), yaw=yaw)
        K.tube([at(L / 2 - 0.35, sd * (W / 2 - 0.05), 1.9), at(L / 2 - 0.22, sd * (W / 2 + 0.05), 1.95), at(L / 2 - 0.22, sd * (W / 2 + 0.05), 1.7)], 0.012, "plastic", BLACK, sides=4)
        K.box(at(L / 2 - 0.22, sd * (W / 2 + 0.05), 1.75), (0.04, 0.05, 0.28), "plastic", BLACK, yaw=yaw)
    K.box(at(xb + 0.2, 0, 0.25), (cab * 1.5, W - 0.5, 0.42), "plastic", grey(0.045), yaw=yaw)
    # lashed on the cab roof, up to the height of the box
    for i, (a, b2, kind) in enumerate(((0.45, -0.60, "rwb"), (0.45, 0.10, "rwb"), (0.50, 0.70, "knot"), (1.02, -0.45, "knot"), (1.02, 0.35, "rwb"))):
        p = at(xb + a, b2, 2.42)
        nylon_bag(p, (0.62, 0.42, 0.66), yaw + 90 + rnd(-9, 9)) if kind == "rwb" else knot(p, (0.62, 0.62, 0.80), None, pick(["floral_a", "floral_b"]), "cloth")
    for a in (0.4, 1.0):
        K.tube([at(xb + a, -W / 2 + 0.02, 2.30), at(xb + a + 0.02, -0.6, 3.14), at(xb + a, 0.4, 3.16), at(xb + a, W / 2 - 0.02, 2.30)], 0.012, "hessian", grey(0.6), sides=4)


def hotel_van(c, s, nose=1):
    """The Golden Dragon's linen van: a step van in the hotel's red, parked where it shouldn't be."""
    x, y, _ = c
    L, W, H = s
    yaw = 0 if nose > 0 else 180
    R = rot_z(yaw)
    at = lambda a, b, z: np.array((x, y, 0.0)) + R @ np.array((a, b, z))
    paint = (0.33, 0.085, 0.07)
    cream = (0.55, 0.51, 0.42)
    prof = [(-L / 2 + 0.03, 0.40), (L / 2 - 0.75, 0.40), (L / 2 - 0.02, 0.50), (L / 2, 1.12), (L / 2 - 0.12, 1.36), (L / 2 - 0.42, 2.62), (L / 2 - 0.62, 3.08), (L / 2 - 0.95, H), (-L / 2 + 0.03, H)]
    cy = W / 2
    v = np.array([(px, -cy, pz) for px, pz in prof] + [(px, cy, pz) for px, pz in prof])
    n = len(prof)
    K.mesh(v, [list(range(n)), list(range(n, 2 * n))[::-1]], R, np.array((x, y, 0.0)), "paint_metal", paint)
    K.mesh(v, [[(i + 1) % n, i, n + i, n + (i + 1) % n] for i in range(n)], R, np.array((x, y, 0.0)), "paint_metal", paint)
    sl = math.degrees(math.atan2(0.30, 1.26))
    Rw = R @ rot_y(-sl)
    for sd in (-1, 1):
        K.box(at(L / 2 - 0.262, sd * 0.49, 1.98), (0.02, 0.86, 1.0), "glass", grey(0.5), R=Rw)
    K.box(at(L / 2 - 0.255, 0, 1.98), (0.03, 0.09, 1.1), "paint_metal", shade(paint, 0.8), R=Rw)
    K.box(at(L / 2 - 0.0, 0, 0.86), (0.03, 1.0, 0.36), "galv", grey(0.18), yaw=yaw)
    for i in range(6):
        K.box(at(L / 2 + 0.016, 0, 0.72 + i * 0.056), (0.012, 0.96, 0.016), "galv", grey(0.42), yaw=yaw)
    K.box(at(L / 2 - 0.0, 0, 0.42), (0.12, W + 0.02, 0.18), "galv", grey(0.34), yaw=yaw)
    for sd in (-1, 1):
        q = at(L / 2 - 0.02, sd * 0.76, 0.88)
        K.cyl(q, q + R @ np.array((0.04, 0, 0)), 0.135, "galv", grey(0.42), sides=12)
        K.cyl(q, q + R @ np.array((0.048, 0, 0)), 0.11, "glass", grey(0.7), sides=12)
        f = Face(*at(0, sd * W / 2, 0)[:2], yaw + (0 if sd < 0 else 180))
        k = 1 if sd < 0 else -1  # +a runs toward the nose on the near side only
        f.box(-0.35 * k, 1.35, L - 1.7, 0.30, 0.006, "paint_metal", cream)
        for z in (0.62, 1.15, 1.56):
            f.box(-0.3 * k, z, L - 1.2, 0.035, 0.022, "galv", grey(0.36))
        for i in range(7):
            f.box((-L / 2 + 0.4 + i * 0.74) * k, 2.42, 0.03, 1.66, 0.012, "paint_metal", shade(paint, 0.8))
        f.paper(-0.95 * k, 2.36, 1.5, 1.5, "hotel_tag", out=0.016)
        f.quad(min(1.55 * k, 2.35 * k), 1.72, max(1.55 * k, 2.35 * k), 2.62, "glass", grey(0.5), out=0.01)
        for a in (1.42, 2.5):
            f.box(a * k, 1.7, 0.02, 2.4, 0.006, "plastic", grey(0.05))
        f.quad(-L / 2 + 0.05, 0.0, L / 2 - 0.5, 0.42, "plastic", grey(0.045), out=-0.14)
        for a, r in ((L / 2 - 1.1, 0.40), (-L / 2 + 1.35, 0.40)):
            arch = Face(*at(a, sd * W / 2, 0)[:2], yaw + (0 if sd < 0 else 180))
            arch.turn(0, r, [(r + 0.10, 0.0), (r + 0.10, 0.012), (0.0, 0.012)], "plastic", grey(0.05), sides=16)
            wheel(at(a, sd * (W / 2 - 0.09), r), R @ np.array((0, float(sd), 0)), r, 0.24)
        K.box(at(L / 2 - 0.35, sd * (W / 2 + 0.05), 1.95), (0.05, 0.06, 0.36), "plastic", BLACK, yaw=yaw)
        K.tube([at(L / 2 - 0.4, sd * (W / 2 - 0.02), 2.2), at(L / 2 - 0.35, sd * (W / 2 + 0.05), 2.12)], 0.012, "plastic", BLACK, sides=4)
    b = Face(*at(-L / 2 + 0.03, 0, 0)[:2], yaw - 90)
    for a in (-0.5, 0.5):
        b.box(a, 1.82, 0.94, 2.5, 0.02, "paint_metal", shade(paint, 1.05))
        b.box(a, 2.45, 0.6, 0.5, 0.006, "glass", grey(0.5), out=0.02)
        b.box(a - math.copysign(0.38, a), 1.6, 0.04, 1.6, 0.05, "galv", grey(0.4), out=0.02)
        b.box(math.copysign(0.92, a), 0.72, 0.13, 0.30, 0.02, "emissive", (0.5, 0.05, 0.03), emit=0.3)
    b.paper(0.45, 1.45, 0.40, 0.40, "hotel_tag", out=0.026)
    b.box(0, 0.42, W, 0.16, 0.05, "galv", grey(0.34))
    b.quad(-W / 2, 0, W / 2, 0.42, "plastic", grey(0.045), out=-0.1)


# ====================================================================== the wooden carts

def cart(c, s, load="heap", number=None, castors=True, planks=grey(0.56)):
    """Boards, corner posts, strap iron. Everything else in the room is steel; this isn't."""
    x, y, _ = c
    W, D, H = s
    z0 = 0.15 if castors else 0.0
    for f, w in faces(c, s):
        n = 4
        h = (H - z0) / n
        for i in range(n):
            t = shade(planks, rnd(0.82, 1.12))
            f.box(0, z0 + (i + 0.5) * h, w - 0.03, h - 0.014, 0.022, "planks", t, out=-0.028)
        f.quad(-w / 2 + 0.02, z0, w / 2 - 0.02, H, "plastic", grey(0.05), out=-0.03)
        for a in (-w / 2 + 0.05, w / 2 - 0.05):
            f.box(a, (H + z0) / 2, 0.10, H - z0, 0.03, "planks", shade(planks, 0.72), out=-0.022)
            for z in (z0 + 0.12, H - 0.12):
                f.box(a, z, 0.12, 0.035, 0.036, "flaked", grey(0.3), out=-0.02)
        f.box(0, H - 0.03, w, 0.06, 0.03, "planks", shade(planks, 1.1), out=-0.018, back=True)
        if number and w > 1.5:
            f.paper(-w * 0.22, H * 0.56, 0.52, 0.39, number, out=0.0)
        if w > 1.5:
            f.box(w * 0.2, H * 0.62, 0.42, 0.035, 0.045, "flaked", grey(0.34), out=0.0)
    if castors:
        for sx in (-1, 1):
            for sy in (-1, 1):
                q = np.array((x + sx * (W / 2 - 0.14), y + sy * (D / 2 - 0.14), 0.07))
                K.cyl(q - (0.02, 0, 0), q + (0.02, 0, 0), 0.07, "plastic", grey(0.10), sides=9)
                K.box(q + (0, 0, 0.05), (0.07, 0.06, 0.07), "galv", grey(0.3))
        K.quad((x - W / 2, y - D / 2, z0), (x - W / 2, y + D / 2, z0), (x + W / 2, y + D / 2, z0), (x + W / 2, y - D / 2, z0), "plastic", grey(0.05))
    long_x = W >= D
    if load == "heap":
        K.quad((x - W / 2 + 0.03, y - D / 2 + 0.03, H - 0.16), (x + W / 2 - 0.03, y - D / 2 + 0.03, H - 0.16), (x + W / 2 - 0.03, y + D / 2 - 0.03, H - 0.16), (x - W / 2 + 0.03, y + D / 2 - 0.03, H - 0.16), "linen", grey(0.36))
        heap((x, y, H - 0.10), W - 0.10, D - 0.10, 0.19, n=7 if W * D > 2.3 else 5)
    else:
        lid(c, (W, D, H), "planks", shade(planks, 0.95), z=H)
        L = max(W, D)
        for i in range(int(L / 0.52)):
            a = -L / 2 + 0.32 + i * 0.52
            b = rnd(-0.12, 0.12)
            p = np.array((x + (a if long_x else b), y + (b if long_x else a), H + 0.002))
            yw = (0 if long_x else 90) + rnd(-7, 7)
            if load == "fold":
                (folded(p, 0.44, 0.36, rnd(0.06, 0.16), yw) if RNG.random() < 0.8 else crumple(p, 0.5, 0.4, 0.10, yw, "cloth", rect="towel"))
            elif load == "parcels":
                parcel(p, 0.44, 0.34, rnd(0.10, 0.17), yw)
            elif load == "bales":
                puff(p + UP * 0.06, (0.52, 0.8, 0.16), yw, "hessian", grey(0.5), p=5, n=2)


def scale_bed(c, s):
    """The platform scale: weigh it in, write it down."""
    cart(c, s, "fold", castors=False, planks=(0.50, 0.46, 0.40))
    f = Face(c[0], c[1] + s[1] / 2, 180)
    gauge(f, 0.5, 0.72, 0.20, out=0.0)

