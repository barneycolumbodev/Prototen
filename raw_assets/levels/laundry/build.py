"""Wing Kee Laundry (永記洗衣): Spin Cycle, map 6. A poor family's laundry in Chinatown that washes the
Golden Dragon's linen and pays the triad for the privilege.

The layout is the plan's, to the centimetre (docs/spin-cycle; layout.json here is a copy of its file).
Every collider and spawn point below comes out of that file; this script dresses them and builds the
room around them. The look isn't the plan's: the owner asked for a rustic, low-income Chinatown laundry
instead of its orange pipes and teal signs (2026-12-31).

Run:
    tools/blender.sh raw_assets/env/laundry/models.py        (once: the furniture)
    tools/blender.sh raw_assets/levels/laundry/build.py
    tools/blender.sh raw_assets/levels/laundry/bake.py -- [--size 4096] [--nobake] [--grid-only]

Writes _build/laundry.blend (for the bake) and assets/levels/laundry/layout.json.

What this adds to the plan's colliders: the furniture along the walls (WALLSIDE), each with a box of its
own, in corners none of the plan's routes run through. test_laundry.gd runs the plan's checks on the result.
"""
import json
import math
import os
import sys

import bpy
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "..", "_lib"))
sys.path.insert(0, HERE)
import machines as M  # noqa: E402
import stuff as S  # noqa: E402
from envkit import Kit  # noqa: E402
from stuff import UP, Face, folded, grey, hung, knot, nylon_bag, parcel, pick, pipe, place, puff, rnd, shade, shirt, trousers, valve, wire  # noqa: E402

ROOT = os.path.normpath(os.path.join(HERE, "..", "..", ".."))
MATS = os.path.join(ROOT, "assets", "env", "laundry", "materials.json")
OUT_DIR = os.path.join(ROOT, "assets", "levels", "laundry")
BUILD_DIR = os.path.join(HERE, "_build")
PLAN = json.load(open(os.path.join(HERE, "layout.json")))
BOX = {c["id"]: c for c in PLAN["colliders"]}

X, Y, ROOF = 22.0, 18.0, 9.0
RNG = np.random.default_rng(1961)

k = Kit(MATS, (-X - 2, -Y - 2, X + 2, Y + 2), chunks=(4, 3))
k.wet = 0.0
S.use(k)
M.use(k)

BULB = (1.0, 0.79, 0.56)
TUBE = (0.80, 0.98, 0.84)
RED_LIGHT = (1.0, 0.24, 0.13)
STREET = (1.0, 0.62, 0.34)
NIGHT = (0.42, 0.60, 1.0)
TIMBER = (0.36, 0.33, 0.30)


def light(pos, color, energy, radius=0.05, kind="POINT", spot=None, direction=None, rng=8.0, dyn=False):
    d = dict(color=[round(c, 3) for c in color], energy=energy, radius=radius, type=kind, dyn=dyn, range=rng)
    if spot:
        d["spot"] = spot
    if direction is not None:
        d["dir"] = [round(float(x), 3) for x in direction]
    k.marker("light", pos, **d)


def bulb(x, y, z, energy=26.0, top=8.1, shade_col=(0.20, 0.30, 0.25), color=BULB, dyn=False):
    """A bare bulb on a long flex, most of them under a chipped enamel shade."""
    k.cyl((x, y, top), (x, y, z), 0.007, "plastic", grey(0.06), sides=3, caps=False)
    if shade_col is not None:
        k.turned(np.array((x, y, z - 0.20)), [(0.25, 0.0), (0.24, 0.02), (0.10, 0.17), (0.04, 0.2)], "paint_metal", shade_col, sides=12)
        k.turned(np.array((x, y, z - 0.02)), [(0.04, 0.02), (0.10, -0.01), (0.235, -0.16), (0.25, -0.18)], "enamel", (0.6, 0.58, 0.52), sides=12, emit=0.35)
    k.lathe(np.array((x, y, z - 0.13)), [(0.0, -0.06), (0.036, -0.04), (0.036, 0.0), (0.016, 0.03)], "emissive", tuple(c * 0.5 for c in color), sides=7, emit=12.0)
    light((x, y, z - 0.15), color, energy, radius=0.05, rng=7.0, dyn=dyn)


def tube(x, y, z, yaw=0.0, length=1.2, energy=26.0, top=None, color=TUBE, dead=False, size=None):
    """A battened fluorescent on two chains; some have gone."""
    R = S.rot_z(yaw)
    p = np.array((x, y, z))
    if top:
        for s in (-1, 1):
            q = p + R @ np.array((s * length * 0.4, 0, 0))
            k.cyl((q[0], q[1], top), q, 0.005, "galv", grey(0.3), sides=3, caps=False)
    k.box(p - UP * 0.03, (length + 0.06, 0.13, 0.055), "enamel", grey(0.46), yaw=yaw)
    a, b = (p + R @ np.array((s * length / 2, 0, -0.078)) for s in (-1, 1))
    if dead:
        k.cyl(a, b, 0.016, "plastic", grey(0.42), sides=6)
        return
    k.cyl(a, b, 0.016, "emissive", tuple(c * 0.5 for c in color), sides=6, emit=9.0)
    light(p - UP * 0.16, color, energy, kind="AREA", radius=size or length, rng=7.0)


# ====================================================================== the floor

FLOORS = {".": ("floor", grey(0.47), 0), "c": ("concrete", grey(0.42), 0), "q": ("quarry", grey(0.47), 1),
          "k": ("checker", grey(0.44), 0), "w": ("concrete", grey(0.38), 1)}


def floor():
    nx, ny = int(2 * X), int(2 * Y)
    g = np.full((ny, nx), ".", "<U1")

    def fill(ch, x0, x1, y0, y1):
        g[y0 + int(Y):y1 + int(Y), x0 + int(X):x1 + int(X)] = ch
    fill("c", 8, 22, -18, 18)       # the truck side
    fill("c", -22, -17, -18, 18)    # the bays
    fill("c", -22, 22, -18, -14)
    fill("c", -22, 22, 14, 18)
    fill("q", -7, 7, -7, 7)         # round the machines: red quarry tile, wet
    fill("k", -8, 2, -13, -8)       # the old shop floor came with the counter
    fill("k", -5, 4, 8, 12)
    fill("w", 9, 17, 15, 18)
    fill("w", -22, -18, -4, -3)
    done = np.zeros_like(g, bool)
    for j in range(ny):
        for i in range(nx):
            if done[j, i]:
                continue
            ch = g[j, i]
            w = 1
            while i + w < nx and w < 6 and g[j, i + w] == ch and not done[j, i + w]:
                w += 1
            h = 1
            while j + h < ny and h < 6 and all(g[j + h, i + a] == ch and not done[j + h, i + a] for a in range(w)):
                h += 1
            done[j:j + h, i:i + w] = True
            mat, tint, wet = FLOORS[ch]
            k.wet = float(wet)
            x0, y0 = i - X, j - Y
            k.quad((x0, y0, 0), (x0 + w, y0, 0), (x0 + w, y0 + h, 0), (x0, y0 + h, 0), mat, tint)
    k.wet = 0.0
    # drains down both wet lanes, and what's left of the lines painted at the ends of them
    for x in (-2.55, 2.55):
        for i in range(8):
            k.box((x, -5.6 + i * 1.6, 0.004), (0.30, 1.56, 0.012), "grate", grey(0.40), faces=["+z", "-x", "+x", "-y", "+y"])
    for y in (-5.1, 5.1):
        for i in range(5):
            x = -2.0 + i * 1.0
            k.quad((x - 0.36, y - 0.07, 0.008), (x + 0.36, y - 0.07, 0.008), (x + 0.36, y + 0.07, 0.008), (x - 0.36, y + 0.07, 0.008), "signs", rect="dash", tint=grey(0.36))
    # the truck lane's edge
    for x in (12.7, 16.3):
        for y in np.arange(-11.5, 11.6, 2.0):
            k.quad((x - 0.05, y - 0.55, 0.008), (x + 0.05, y - 0.55, 0.008), (x + 0.05, y + 0.55, 0.008), (x - 0.05, y + 0.55, 0.008), "signs", rect="dash", tint=grey(0.42))
    # damp patches of lino, flattened boxes, newspaper put down by the wet
    for x, y, w, h, mat, rect, a in ((-1.2, 7.4, 0.9, 0.62, "signs", "newsprint", 12), (3.9, -7.3, 0.9, 0.62, "signs", "newsprint", -20),
                                     (-6.4, -8.4, 0.9, 0.62, "signs", "newsprint", 80), (9.8, 4.6, 1.1, 0.8, "cardboard", None, 8),
                                     (14.6, 9.6, 1.2, 0.8, "cardboard", None, -14), (-12.6, 8.9, 1.1, 0.7, "cardboard", None, 33), (6.6, 9.4, 1.0, 0.7, "cardboard", None, 60)):
        R = S.rot_z(a)
        P = [np.array((x, y, 0.009)) + R @ np.array((sx * w / 2, sy * h / 2, 0)) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        k.quad(*P, mat, grey(0.36) if rect else grey(0.40), rect=rect)


# ====================================================================== the walls

def sides():
    """The four inside walls: name, face, length."""
    return (("N", Face(0, Y, 0), 2 * X), ("S", Face(0, -Y, 180), 2 * X), ("E", Face(X, 0, -90), 2 * Y), ("W", Face(-X, 0, 90), 2 * Y))


# where each wall has a shutter (along the wall, from the room: + is right) and its number
SHUTTERS = {"W": ((-8.5, "bay1"), (8.5, "bay2")), "E": ((8.5, "bay3"), (-8.5, "bay4")), "S": ((-3.5, "bay5"),), "N": ((-3.5, "bay6"),)}


def walls():
    for name, f, L in sides():
        n = int(round(L / 5.5))
        u = L / n
        gates = SHUTTERS[name]
        for i in range(n):
            a0, a1 = -L / 2 + i * u, -L / 2 + (i + 1) * u
            low = "whitetile" if name == "N" and i < 3 else ("jade" if (i + len(name)) % 4 != 1 else "limewash")
            mid = "plasterbrick" if (i * 7 + ord(name)) % 3 else "limewash"
            t = grey(rnd(0.40, 0.46))
            cuts = [(a0, a1)]
            for g, _r in gates:
                nxt = []
                for c0, c1 in cuts:
                    if g + 2.1 <= c0 or g - 2.1 >= c1:
                        nxt.append((c0, c1))
                    else:
                        if g - 2.1 > c0:
                            nxt.append((c0, g - 2.1))
                        if g + 2.1 < c1:
                            nxt.append((g + 2.1, c1))
                cuts = nxt
            for c0, c1 in cuts:
                f.quad(c0, 0, c1, 1.42, low, t)
                f.quad(c0, 1.42, c1, 3.3, mid, t)
            f.quad(a0, 3.3, a1, 5.2, mid, t)
            f.quad(a0, 5.2, a1, ROOF, "brick", grey(rnd(0.34, 0.42)))
            f.box((a0 + a1) / 2, 5.2, u, 0.16, 0.05, "brick", grey(0.36))
            for c0, c1 in cuts:
                f.box((c0 + c1) / 2, 1.44, c1 - c0, 0.05, 0.018, "paint_metal", (0.40, 0.09, 0.06))
                f.box((c0 + c1) / 2, 0.08, c1 - c0, 0.16, 0.03, "concrete", grey(0.34))
        # brick piers between
        for i in range(n + 1):
            a = -L / 2 + i * u
            if any(abs(a - g) < 2.5 for g, _r in gates):
                f.box(np.clip(a, -L / 2 + 0.24, L / 2 - 0.24), 6.7, 0.48, 4.5, 0.12, "brick", grey(0.36))
                continue
            f.box(np.clip(a, -L / 2 + 0.24, L / 2 - 0.24), 4.5, 0.48, 9.0, 0.12, "brick", grey(0.38))
        for g, rect in gates:
            shutter(f, g, rect)
    windows()
    wall_clutter()


def shutter(f, a, rect):
    """A roller shutter jammed knee-high, the street's light coming in under it."""
    w, h, gap = 4.2, 3.3, rnd(0.42, 0.62)
    d = -0.30
    f.quad(a - w / 2, gap, a + w / 2, h, "shutter", grey(rnd(0.40, 0.5)), out=d + 0.12)
    f.box(a, gap, w, 0.10, 0.06, "flaked", grey(0.36), out=d + 0.09)
    for s in (-1, 1):
        f.box(a + s * (w / 2 - 0.05), h / 2, 0.14, h, 0.36, "flaked", grey(0.36), out=d)
    f.box(a, h - 0.10, w, 0.34, 0.42, "rustsheet", grey(0.40), out=d)
    # the lane outside: wet ground and a wall across it, seen through the gap
    P = lambda aa, z, o: f.at(aa, z, o)
    k.quad(P(a - w / 2, 0, 0), P(a + w / 2, 0, 0), P(a + w / 2, 0, -1.7), P(a - w / 2, 0, -1.7), "concrete", grey(0.36))
    f.quad(a - w / 2, 0, a + w / 2, 1.2, "emissive", (0.10, 0.14, 0.22), out=-1.7, emit=1.2)
    for s in (-1, 1):
        q0, q1 = P(a + s * w / 2, 0, -1.7), P(a + s * w / 2, 0, 0)
        (k.quad(q0, q1, q1 + UP * 1.2, q0 + UP * 1.2, "concrete", grey(0.3)) if s < 0 else k.quad(q1, q0, q0 + UP * 1.2, q1 + UP * 1.2, "concrete", grey(0.3)))
    # small and low, so the light clears the shutter's edge (one big lamp outside is mostly wasted on it, and noisy)
    for s in (-1.3, 0.0, 1.3):
        light(P(a + s, 0.27, -0.55), NIGHT, 2.3, kind="AREA", radius=0.36, direction=tuple(f.n - UP * 0.1), rng=5.0)
    f.paper(a + 0.9, 2.3, 0.92, 0.69, rect, out=d + 0.13)
    if rect in ("bay3", "bay4"):
        f.board(a, 3.78, 1.5, 0.56, "b_dispatch")
    tube(*(f.at(a - 0.3, 4.15, 0.35)), f.yaw, 1.2, 15.0, size=0.5)


def windows():
    """High factory windows, half the panes gone. A street lamp to the north, the neon next door to the west and the night get in through the dirt."""
    for name, f, L in sides():
        n = int(round(L / 5.5))
        u = L / n
        for i in range(n):
            if name in "EW" and i % 2 == 0:
                continue
            a = -L / 2 + (i + 0.5) * u
            w, z0, z1 = 3.7, 5.75, 7.75
            hue = {"N": STREET, "S": NIGHT, "E": NIGHT, "W": RED_LIGHT}[name]
            nx, nz = 6, 3
            for p in range(nx):
                for q in range(nz):
                    b0, b1 = a - w / 2 + p * w / nx, a - w / 2 + (p + 1) * w / nx
                    y0, y1 = z0 + q * (z1 - z0) / nz, z0 + (q + 1) * (z1 - z0) / nz
                    r = RNG.random()
                    if r < 0.10:
                        f.quad(b0, y0, b1, y1, "cardboard", grey(0.4), out=0.012)
                    elif r < 0.17:
                        f.quad(b0, y0, b1, y1, "tin", grey(0.4), out=0.012)
                    else:
                        dirt = rnd(0.35, 1.0) * (0.55 + 0.45 * q / 2)
                        f.quad(b0, y0, b1, y1, "emissive", tuple(0.07 + c * 0.40 * dirt for c in hue), out=0.012, emit=0.45)
            for p in range(nx + 1):
                f.box(a - w / 2 + p * w / nx, (z0 + z1) / 2, 0.045 if p % 3 else 0.09, z1 - z0, 0.05, "flaked", grey(0.30))
            for q in range(nz + 1):
                f.box(a, z0 + q * (z1 - z0) / nz, w + 0.08, 0.045 if q % 3 else 0.09, 0.05, "flaked", grey(0.30))
            f.box(a, z0 - 0.09, w + 0.4, 0.10, 0.14, "concrete", grey(0.36))
            light(f.at(a, 6.7, 0.35), hue, 9.0 if name in "NW" else 11.0, kind="AREA", radius=2.6, direction=tuple(f.n - UP * 0.35), rng=7.0)


def wall_clutter():
    N, SO, E, W = (s[1] for s in sides())
    # the name over the end of the main lane: the first thing you see
    N.board(2.75, 4.35, 4.8, 1.2, "name_wall", d=0.06)
    # pipes round the room at head height and a half
    for f, L, runs in ((N, 2 * X, (-21.5, 21.5)), (SO, 2 * X, (-21.5, 21.5)), (E, 2 * Y, (-17.5, 17.5)), (W, 2 * Y, (-17.5, 17.5))):
        for z, r, m, t in ((5.42, 0.075, "flaked", grey(0.42)), (5.60, 0.045, "galv", grey(0.42))):
            pipe([f.at(runs[0], z, 0.22), f.at(runs[1], z, 0.22)], r, m, t, sides=6, flange=5.5)
    # papers, posters and warnings
    for f, items in (
        (N, ((9.9, 2.0, 0.50, 0.62, "calendar", 1), (12.4, 2.1, 0.7, 0.26, "w_smoke", 0))),
        (SO, ((-9.5, 2.0, 0.55, 0.69, "rota", -2), (9.4, 2.2, 0.62, 0.31, "w_slip", 0), (14.0, 2.1, 0.36, 0.44, "drawing", 3))),
        (E, ((2.7, 2.05, 0.62, 0.78, "manifest", 1), (3.45, 2.1, 0.28, 0.28, "hotel_tag", -8), (-14.5, 2.1, 0.7, 0.35, "w_volt", 0))),
        (W, ((14.8, 2.1, 0.6, 0.3, "w_staff", 1), (-14.9, 2.2, 0.6, 0.3, "w_steam", -1))),
    ):
        for a, z, w, h, rect, tilt in items:
            f.paper(a, z, w, h, rect, tilt=tilt, out=0.012)
    # tin over holes, a meter, conduit
    for f, L in ((N, 44), (SO, 44), (E, 36), (W, 36)):
        for _ in range(4):
            a, z = rnd(-L / 2 + 1.5, L / 2 - 1.5), rnd(3.9, 4.7)
            f.box(a, z, rnd(0.7, 1.7), rnd(0.6, 1.0), 0.02, pick(["tin", "rustsheet", "tin"]), grey(rnd(0.36, 0.46)))
        for _ in range(3):
            a = rnd(-L / 2 + 1.0, L / 2 - 1.0)
            if any(abs(a - g) < 2.6 for g, _r in SHUTTERS["N" if f is N else "S" if f is SO else "E" if f is E else "W"]) or f is N and 2 < a < 9:
                continue
            k.cyl(f.at(a, 0.16, 0.05), f.at(a, 5.4, 0.05), 0.03, "galv", grey(0.4), sides=5, caps=False)
    # extractor fans by the presses and the driers
    for f, a in ((W, -3.4), (W, 3.4), (SO, 8.2), (N, -9.3)):
        f.box(a, 4.45, 1.0, 1.0, 0.10, "flaked", grey(0.36))
        f.turn(a, 4.45, [(0.42, 0.10), (0.42, 0.115), (0.38, 0.115), (0.38, 0.02), (0.0, 0.02)], "galv", grey(0.20), sides=16)
        for i in range(5):
            t = i * math.tau / 5 + a
            c = f.at(a + math.cos(t) * 0.19, 4.45 + math.sin(t) * 0.19, 0.07)
            k.box(c, (0.34, 0.02, 0.13), "galv", grey(0.3), R=f.R @ S.rot_y(-math.degrees(t)) @ S.rot_x(24))
        for i in range(7):
            f.box(a, 4.12 + i * 0.11, 0.84, 0.012, 0.012, "galv", grey(0.4), out=0.12)


# ====================================================================== the six screens

# "Pay what you owe", in red, straight on the wall: the picture holds the same piece of the plaster scan as
# the wall under it, so it only fits where the scan repeats (3 m) and on a wall of one tint.
DEBT = {("SE bay", 3), ("NW bay", 1)}  # screen, side (south, east, north, west)
DEBT_TINT = grey(0.45)


def screens():
    """Old party walls cut down to head and a half: plaster off, brick showing, a timber wall-plate on top."""
    names = ["SW bay", "NW bay", "SE bay", "NE bay", "S bay", "N bay"]
    for c in PLAN["colliders"]:
        if c["kind"] != "screen":
            continue
        ce, s = c["c"], c["s"]
        i = names.index(c["id"])
        for j, (f, L) in enumerate(M.faces(ce, s)):
            H = s[2]
            n = max(1, int(round(L / 3.0)))
            for q in range(n):
                a0, a1 = -L / 2 + q * L / n, -L / 2 + (q + 1) * L / n
                r = (i * 3 + j + q * 2) % 5
                t = grey(rnd(0.42, 0.48))
                f.quad(a0, 0, a1, 1.42, "jade" if r != 2 else "limewash", t)
                if (c["id"], j) in DEBT:
                    continue
                f.quad(a0, 1.42, a1, H, ("plasterbrick", "limewash", "plasterbrick", "brick", "plasterbrick")[r], t if r != 3 else grey(0.42))
            if (c["id"], j) in DEBT:  # let into the wall, not stuck on it: no edge to see
                d0, d1, y0, y1 = 0.4 - 1.7, 0.4 + 1.7, 2.7 - 0.6375, 2.7 + 0.6375
                for q in ((-L / 2, 1.42, d0, H), (d1, 1.42, L / 2, H), (d0, 1.42, d1, y0), (d0, y1, d1, H)):
                    f.quad(*q, "plasterbrick", DEBT_TINT)
                k.quad(f.at(d0, y0), f.at(d1, y0), f.at(d1, y1), f.at(d0, y1), "signs", DEBT_TINT, rect="debt")
            f.box(0, 1.44, L, 0.05, 0.018, "paint_metal", (0.40, 0.09, 0.06))
            f.box(0, 0.08, L, 0.16, 0.03, "concrete", grey(0.34))
            for e in (-1, 1):  # corners knocked about, angle iron on them
                f.box(e * (L / 2 - 0.05), 0.95, 0.10, 1.9, 0.012, "flaked", grey(0.34))
        x, y = ce[0], ce[1]
        k.box((x, y, s[2] - 0.02), (s[0] + 0.12, s[1] + 0.12, 0.12), "planks", shade(TIMBER, 0.9))
        long_x = s[0] > s[1]
        for e in (-1, 1):  # posts up to the roof beams
            px, py = (x + e * (s[0] / 2 - 0.5), y) if long_x else (x, y + e * (s[1] / 2 - 0.5))
            k.box((px, py, 6.1), (0.24, 0.24, 3.8), "planks", TIMBER, faces=["-x", "+x", "-y", "+y"])
            for d in (-1, 1):
                q0, q1 = np.array((px, py, 7.1)), np.array((px, py, 7.9))
                if long_x:
                    q1[0] += d * 0.8
                else:
                    q1[1] += d * 0.8
                k.extrude([(-0.06, -0.06), (0.06, -0.06), (0.06, 0.06), (-0.06, 0.06)], q0, q1, "planks", TIMBER, caps=False)
    # what's painted and pasted on them, by the way you meet them
    SWe, NWe = Face(-16.6, -8.5, 90), Face(-16.6, 8.5, 90)
    SEw, NEw = Face(16.6, -8.5, -90), Face(16.6, 8.5, -90)
    Ns, Sn = Face(-3.5, 12.8, 0), Face(3.5, -12.8, 180)
    NEw.board(-0.6, 2.85, 2.2, 0.82, "b_dispatch")
    NEw.paper(2.4, 2.0, 0.36, 0.45, "calendar", tilt=2, out=0.02)
    SWe.board(1.1, 2.9, 1.9, 0.71, "b_press")
    SWe.paper(-2.6, 2.1, 0.8, 0.4, "w_hot", out=0.02)
    NWe.paper(2.3, 2.0, 0.62, 0.78, "rota", tilt=-1.5, out=0.02)
    Ns.board(1.4, 2.95, 2.0, 0.75, "b_fold")
    Ns.paper(-2.6, 2.3, 0.62, 0.62, "fu", tilt=45, out=0.02)
    Ns.paper(3.6, 2.1, 0.5, 0.25, "w_smoke", out=0.02)
    Sn.paper(-2.5, 2.1, 0.44, 0.55, "calendar", tilt=-1, out=0.02)
    Sn.paper(2.2, 2.5, 0.40, 1.4, "cp_a", out=0.024)
    Sn.paper(-0.6, 2.5, 0.40, 1.4, "cp_b", out=0.024)
    Sn.paper(0.8, 2.75, 0.7, 0.7, "fu", tilt=45, out=0.014)
    for f, nm in ((SWe, "bay1"), (NWe, "bay2"), (SEw, "bay3"), (NEw, "bay4")):
        f.paper(3.8 if nm in ("bay1", "bay3") else -3.8, 3.5, 0.72, 0.54, nm, out=0.012)
        f.paper(-3.8 if nm in ("bay1", "bay3") else 3.8, 3.5, 0.72, 0.54, nm, out=0.012)


# ====================================================================== the roof

BEAMS = (-12.9, -4.6, 4.6, 12.9)
SKY = ((-9.0, -2.0, 4.4, 3.0), (6.6, 8.2, 4.4, 3.0), (12.2, -8.4, 3.3, 3.0))


def roof():
    for y in BEAMS:
        k.box((0, y, 8.06), (2 * X, 0.26, 0.40), "planks", TIMBER, faces=["-y", "+y", "-z"])
        for x in np.arange(-19.25, 20, 5.5):  # iron straps
            k.box((x, y, 8.06), (0.08, 0.30, 0.44), "flaked", grey(0.28), faces=["-y", "+y", "-z", "-x", "+x"])
    for x in (-11.0, 0.0, 11.0):
        k.box((x, 0, 7.76), (0.20, 2 * BEAMS[3], 0.22), "planks", shade(TIMBER, 0.9), faces=["-x", "+x", "-z"])
    n = 36
    for i in range(n):
        x = -X + (i + 0.5) * 2 * X / n
        k.box((x, 0, 8.37), (0.10, 2 * Y, 0.22), "planks", shade(TIMBER, rnd(0.8, 1.05)), faces=["-x", "+x", "-z"])
    # boards, with whatever stopped the last leak
    z = 8.5
    cells = [(-X + i * 5.5, -Y + j * 6.0) for i in range(8) for j in range(6)]
    for x0, y0 in cells:
        mat = "boards" if RNG.random() < 0.72 else "tin"
        k.quad((x0, y0, z), (x0, y0 + 6.0, z), (x0 + 5.5, y0 + 6.0, z), (x0 + 5.5, y0, z), mat, grey(0.30 if mat == "boards" else 0.36))
    for x, y, w, d in SKY:
        # a skylight: dirty glass, a tarpaulin half over it
        k.quad((x - w / 2, y - d / 2, z - 0.02), (x - w / 2, y + d / 2, z - 0.02), (x + w / 2, y + d / 2, z - 0.02), (x + w / 2, y - d / 2, z - 0.02), "emissive", (0.09, 0.13, 0.21), emit=0.5)
        for i in range(5):
            k.box((x - w / 2 + i * w / 4, y, z - 0.05), (0.06, d, 0.07), "flaked", grey(0.3), faces=["-x", "+x", "-z"])
        for i in range(3):
            k.box((x, y - d / 2 + i * d / 2, z - 0.05), (w, 0.06, 0.07), "flaked", grey(0.3), faces=["-y", "+y", "-z"])
        light((x, y, z - 0.3), NIGHT, 22.0, kind="AREA", radius=2.6, direction=(0, 0, -1), rng=9.0)
        P = np.zeros((4, 7, 3))
        for j in range(4):
            for i in range(7):
                u, v = i / 6, j / 3
                P[j, i] = (x - w * 0.55 + w * 0.62 * u, y - d * 0.6 + d * 1.2 * v, z - 0.16 - 0.22 * math.sin(u * math.pi) * math.sin(v * math.pi) - 0.04 * math.sin(u * 9))
        S.grid_mesh(P[:, ::-1], "cloth", None, "rwb")
    # the ducts: driers and presses to the west wall, all of it second-hand
    for y, x0, x1, r in ((7.7, -21.8, -11.5, 0.30), (-7.0, -21.8, -10.6, 0.26)):
        pipe([(x0, y, 7.35), (x1, y, 7.35)], r, "galv", grey(0.36), sides=10, flange=2.2)
        for x in np.arange(x0 + 1.5, x1, 3.0):
            k.box((x, y, 7.85), (0.03, 0.03, 0.6), "galv", grey(0.34), faces=["-x", "+x", "-y", "+y"])
    # mains across the washers
    for x, z2, r, m, t in ((-5.1, 5.35, 0.09, "flaked", grey(0.44)), (0.4, 5.0, 0.11, "linen", (0.40, 0.38, 0.33)), (5.1, 5.2, 0.09, "flaked", grey(0.44))):
        pipe([(x, -9.0, z2), (x, 9.6, z2)], r, m, t, sides=7, flange=3.1)
        for y in (-6.5, 0.0, 6.5):
            k.cyl((x, y, z2), (x, y, 7.7), 0.012, "galv", grey(0.3), sides=3, caps=False)
    for x, y in ((-5.1, -2.0), (0.4, 1.0), (5.1, 2.0)):
        k.cyl((x, y, 3.6), (x, y, 5.1), 0.06, "flaked", grey(0.42), sides=6, caps=False)
        valve((x + 0.14, y, 4.4), (1, 0, 0), 0.13)
    pipe([(-14.5, 15.0, 5.0), (-14.5, 9.5, 5.0), (-5.1, 9.5, 5.0)], 0.10, "flaked", grey(0.42), sides=7, flange=3.0)


# ====================================================================== washing on lines

RECTS = ["floral_a", "floral_b", "hotel_sheet", "ticking", "gingham"]
SHIRTS = ["shirt_white", "shirt_blue", "shirt_red", "shirt_white", "singlet"]


def line(p0, p1, kinds, sag=0.16):
    """A rope with washing on it. All of it hangs above 4.35 m: nothing to hide in, nothing in the way."""
    p0, p1 = np.asarray(p0, np.float64), np.asarray(p1, np.float64)
    wire(p0, p1, sag, 0.007, 9, "hessian", grey(0.42), sides=3)
    L = np.linalg.norm(p1 - p0)
    d = (p1 - p0) / L
    d = d / np.linalg.norm(d[:2])
    x = np.array((d[0], d[1], 0.0))
    x /= np.linalg.norm(x)
    s = 0.5
    kinds = list(kinds)
    while kinds and s < L - 0.6:
        kind = kinds.pop(0)
        w = {"sheet": rnd(1.5, 1.9), "white": rnd(1.4, 1.9), "towel": 0.62, "shirt": 0.62, "trousers": 0.52, "gap": 1.0, "case": 0.62}[kind]
        if s + w > L - 0.3:
            break
        t = (s + w / 2) / L
        p = p0 + (p1 - p0) * (s / L)
        p[2] -= 4 * sag * t * (1 - t)
        room = p[2] - 4.4
        if kind in ("sheet", "white"):
            h = min(rnd(1.2, 1.6), room)
            hung(p, x, w, h, "cloth" if kind == "sheet" else "linen", None if kind == "sheet" else pick(S.WHITES), pick(RECTS) if kind == "sheet" else None, over=h * rnd(0.3, 0.8), cols=8, rows=4)
        elif kind in ("towel", "case"):
            hung(p, x, w - 0.1, min(0.85, room), "cloth", None, "towel" if kind == "towel" else pick(["gingham", "ticking"]), over=0.0, cols=5, rows=3, folds=1.5, depth=0.03)
        elif kind == "shirt":
            shirt(p + x * 0.25, x, pick(SHIRTS), turn=rnd(-20, 20))
        elif kind == "trousers":
            trousers(p, x)
        s += w + rnd(0.05, 0.18)


def washing():
    s, w, t, h, p, c, g = "sheet", "white", "towel", "shirt", "trousers", "case", "gap"
    # across the main lanes, over the machines
    line((-7.6, -8.6, 6.15), (7.6, -8.6, 6.1), [w, w, h, h, s, g, t, t, c, w, h, p, h, s])
    line((-7.6, -4.4, 6.25), (7.4, -4.0, 6.2), [h, h, t, g, w, s, t, c, h, g, p, p, h, w])
    line((-7.6, 1.4, 6.3), (7.6, 0.6, 6.25), [s, w, g, t, t, h, h, g, w, w, s, h])
    line((-7.4, 6.6, 6.15), (7.6, 7.0, 6.2), [h, p, h, s, w, g, c, c, t, w, s, h, h])
    # over the press side and the truck side
    line((-15.6, -4.2, 6.0), (-15.8, 4.2, 6.0), [w, w, s, w, h])
    line((-13.6, 9.2, 6.1), (-5.6, 10.6, 6.0), [t, t, s, w, c, h, h])
    line((9.0, -4.3, 6.1), (16.8, -4.2, 6.1), [w, s, w, h, t])
    line((9.2, 4.3, 6.1), (16.8, 4.4, 6.0), [h, h, p, s, w, t])
    line((9.6, 9.0, 6.2), (16.9, 9.4, 6.1), [w, w, t, s])
    line((-12.6, -10.4, 6.0), (-6.2, -11.6, 6.0), [s, w, h, h])
    # bamboo over the folding end: the hotel's jackets
    for y in (10.9, 11.7):
        a, b = (-5.2, y, 5.55), (3.0, y, 5.5)
        k.cyl(a, b, 0.028, "planks", (0.62, 0.56, 0.36), sides=6)
        for x in (-4.4, 2.2):
            k.cyl((x, y, 5.5), (x, y, 7.9), 0.006, "hessian", grey(0.4), sides=3, caps=False)
        for i in range(13):
            shirt((-4.9 + i * 0.6 + rnd(-0.05, 0.05), y, 5.5), (0, 1, 0), "shirt_red" if y > 11 else pick(["shirt_white", "shirt_white", "shirt_blue"]), turn=rnd(-12, 12))


# ====================================================================== light

def lights():
    # down the wet lanes: tired tubes
    for x, ys in ((-2.55, (-5.6, -1.8, 2.0, 5.8)), (2.55, (-5.8, -2.0, 1.8, 5.6))):
        for i, y in enumerate(ys):
            tube(x, y, 4.75, 90, 1.5, 24.0, top=7.7, dead=(x > 0 and i == 3))
    # intake, folding, lockers
    bulb(-5.0, -8.3, 3.95, 20.0)
    bulb(-1.6, -8.4, 4.0, 18.0)
    bulb(1.7, -9.8, 4.2, 19.0, dyn=True)
    bulb(-3.4, -12.0, 4.0, 18.0)
    bulb(-2.4, 7.9, 4.0, 24.0)
    bulb(2.2, 8.0, 4.0, 24.0, dyn=True)
    bulb(-0.4, 11.4, 4.3, 17.0)
    bulb(10.0, -7.3, 4.0, 22.0)
    # the press: heat and yellow light
    bulb(-13.8, 1.8, 4.2, 21.0, dyn=True)
    bulb(-13.8, 6.2, 4.2, 21.0)
    bulb(-8.6, 3.4, 4.1, 22.0)
    bulb(-12.6, -4.2, 4.1, 24.0)
    bulb(-7.9, -8.4, 4.4, 14.0, shade_col=None)
    bulb(-12.0, -9.6, 4.4, 20.0)
    bulb(-10.4, 11.6, 4.2, 20.0)
    # the truck side: work lamps
    for x, y, e in ((14.2, -9.8, 32.0), (14.2, -2.4, 34.0), (14.2, 3.4, 34.0), (14.4, 9.6, 34.0), (9.2, 0.2, 26.0), (8.8, 9.6, 27.0)):
        bulb(x, y, 4.7, e, shade_col=(0.16, 0.17, 0.18))
    # corners behind the screens
    for x, y in ((-19.6, -15.6), (-19.4, 15.4), (19.4, -15.4), (19.6, 15.6), (9.6, -15.8), (6.4, 15.6), (-11.8, -16.4)):
        bulb(x, y, 4.2, 21.0, shade_col=None)
    bulb(-17.6, -1.2, 4.5, 13.0)
    # bare tubes light the washing and the roof too
    for x, y in ((-2.5, -4.5), (2.5, -4.5), (-2.5, 4.0), (2.5, 4.0), (0.0, 10.5), (-12.0, 0.0), (-12.0, 9.0), (-11.0, -9.5), (13.0, -8.0), (13.0, 1.0), (13.0, 9.5), (-3.0, -11.0)):
        light((x, y, 5.0), (1.0, 0.92, 0.80), 10.5, kind="AREA", radius=3.4, direction=(0, 0, 1), rng=6.0)
    # the furnace on the floor in front of it
    light((-18.3, -1.15, 1.35), (1.0, 0.36, 0.08), 22.0, kind="AREA", radius=1.2, direction=(1, 0, -0.35), rng=5.0)


# ====================================================================== the family's things

WALLSIDE = []  # (name, centre, size, surface)


def solid(name, x, y, w, d, h, surface="crate"):
    WALLSIDE.append((name, x, y, w, d, h))
    k.collider((x, y, h / 2), (w, d, h), 0, surface)


def home():
    """The end of the main lane: where they eat, sleep and watch television, against the north wall."""
    y = Y
    place("vintage_day_bed", (6.4, y - 0.56, 0), 0)
    puff((5.75, y - 0.55, 0.66), (0.42, 0.62, 0.16), 5, "cloth", rect="floral_b", p=3.5, n=2)
    S.crumple((6.7, y - 0.52, 0.56), 1.15, 0.8, 0.16, 6, "cloth", rect="floral_a", n=6)
    solid("Day bed", 6.4, y - 0.5, 2.0, 1.0, 0.62)
    place("painted_wooden_cabinet", (4.45, y - 0.36, 0), 0)
    place("Television_01", (4.3, y - 0.36, 1.18), 4)
    tv = Face(4.3, y - 0.36 - 0.235, 4)
    tv.quad(-0.21, 1.26, 0.10, 1.53, "emissive", (0.24, 0.34, 0.46), out=0.004, emit=1.6)
    light((4.25, y - 1.05, 1.45), (0.55, 0.75, 1.0), 9.0, kind="AREA", radius=0.6, direction=(0, -1, -0.15), rng=4.0)
    place("plastic_thermos", (4.86, y - 0.30, 1.18), 20)
    solid("Cabinet", 4.45, y - 0.4, 1.2, 0.8, 1.2)
    N = Face(0, Y, 0)
    N.paper(6.3, 2.05, 0.62, 0.78, "calendar", out=0.012)
    N.paper(7.3, 1.75, 0.34, 0.42, "drawing", tilt=-4, out=0.012)
    N.paper(5.5, 1.85, 0.34, 0.42, "drawing", tilt=6, out=0.014)
    N.paper(2.78, 2.1, 0.46, 1.61, "cp_c", out=0.024)
    N.paper(8.35, 2.1, 0.46, 1.61, "cp_d", out=0.024)
    N.peg(4.4, 2.35, 0.31, 0.055, "planks", grey(0.3), sides=20)
    S.dial(N, 4.4, 2.35, 0.275, 0.06, 24)
    place("chinese_stool", (3.4, y - 0.36, 0), 8)
    place("pot_enamel_01", (3.4, y - 0.36, 0.63), 40)
    solid("Stool", 3.4, y - 0.35, 0.6, 0.7, 0.64)
    bulb(5.4, Y - 1.5, 3.4, 22.0)


def shrine():
    """The ancestors, next to the boiler: the only thing in here nobody has ever sold."""
    f = Face(-X, 2.3, 90)
    s = 0.52
    place("chinese_commode", (-X + 0.34, 2.3, 0), 90, (s, s, s * 0.86))
    top = 2.02 * s * 0.86
    f.box(0, top + 0.62, 0.90, 1.06, 0.30, "planks", (0.42, 0.10, 0.07), out=0.04)
    f.box(0, top + 0.60, 0.72, 0.86, 0.012, "emissive", (0.55, 0.05, 0.03), out=0.34, emit=0.45)
    f.paper(0, top + 0.60, 0.42, 0.63, "tablet", out=0.358)
    f.box(0, top + 1.19, 1.10, 0.08, 0.42, "planks", (0.42, 0.10, 0.07), out=0.02)
    f.paper(-0.98, 1.95, 0.42, 1.47, "cp_a", out=0.024)
    f.paper(0.98, 1.95, 0.42, 1.47, "cp_b", out=0.024)
    f.paper(0, top + 1.62, 0.55, 0.55, "fu", tilt=45, out=0.012)
    for a in (-0.32, 0.32):
        q = f.at(a, top, 0.44)
        k.lathe(q, [(0.05, 0), (0.04, 0.02), (0.012, 0.05), (0.012, 0.12), (0.03, 0.14)], "galv", (0.55, 0.40, 0.14), sides=7)
        k.lathe(q + UP * 0.14, [(0.018, 0), (0.04, 0.04), (0.036, 0.09), (0.012, 0.13)], "emissive", (0.55, 0.05, 0.03), sides=7, emit=8.0)
        light(q + UP * 0.22 + f.n * 0.10, RED_LIGHT, 5.0, radius=0.04, rng=4.0)
    q = f.at(0, top, 0.46)
    k.lathe(q, [(0.05, 0), (0.09, 0.03), (0.095, 0.08), (0.08, 0.09), (0.075, 0.07), (0, 0.07)], "galv", (0.50, 0.38, 0.16), sides=10)
    for i, (dx, dy) in enumerate(((-0.02, 0.01), (0.025, -0.01), (0.0, 0.02))):
        k.cyl(q + np.array((dx, dy, 0.07)), q + np.array((dx * 2, dy * 2, 0.30)), 0.003, "plastic", (0.45, 0.12, 0.08), sides=3)
        k.box(q + np.array((dx * 2, dy * 2, 0.305)), (0.008, 0.008, 0.010), "emissive", (0.7, 0.2, 0.04), emit=9.0)
    k.marker("incense", q + UP * 0.32)
    for a in (-0.7, 0.7):
        place("pot_enamel_01", f.at(a, top, 0.34), 30, 0.8) if a < 0 else place("wicker_basket_02", f.at(a, top, 0.34), 80, 0.9)
    solid("Shrine", -X + 0.35, 2.3, 0.7, 2.36, 0.92, "crate")
    light(f.at(0, 2.9, 1.2), BULB, 6.5, kind="AREA", radius=0.8, direction=(-1, 0, -0.5), rng=4.0)
    # two paper lanterns over it
    for a in (-1.45, 1.45):
        q = f.at(a, 3.3, 0.55)
        k.cyl(f.at(a, 4.0, 0.55), q + UP * 0.2, 0.006, "plastic", grey(0.1), sides=3, caps=False)
        k.cyl(f.at(a, 4.0, 0.0), f.at(a, 4.0, 0.6), 0.014, "planks", grey(0.3), sides=4)
        k.lathe(q - UP * 0.19, [(0.10, 0), (0.20, 0.09), (0.215, 0.19), (0.20, 0.29), (0.10, 0.38)], "lantern", (0.62, 0.05, 0.03), sides=12, emit=2.6)
        light(q, RED_LIGHT, 10.0, radius=0.2, rng=6.0)


def office():
    """Where the books are done, by the hotel's linen: a table, a stool, and what the ledger doesn't say."""
    x = X
    place("WoodenTable_01", (x - 0.42, -2.6, 0), 90, (0.86, 1.0, 1.36))
    solid("Desk", x - 0.4, -2.6, 0.8, 1.6, 0.78)
    E = Face(X, 0, -90)
    top = 0.755
    for i, (dy, r) in enumerate(((-0.35, 0), (-0.02, 1), (0.42, 2))):
        q = np.array((x - 0.45, -2.6 + dy, top))
        if r == 0:
            for j in range(4):
                k.box(q + UP * (0.02 + j * 0.035), (0.26, 0.36, 0.033), "cardboard", pick([(0.42, 0.12, 0.09), (0.24, 0.30, 0.26), (0.5, 0.46, 0.36)]), yaw=rnd(-8, 8))
        elif r == 1:
            k.quad(q + (-0.17, 0.12, 0.004), q + (-0.17, -0.12, 0.004), q + (0.17, -0.12, 0.004), q + (0.17, 0.12, 0.004), "signs", rect="manifest_b")
            k.quad(q + (-0.05, 0.02, 0.012), q + (-0.02, -0.13, 0.012), q + (0.13, -0.10, 0.012), q + (0.10, 0.05, 0.012), "signs", rect="hotel_tag")
        else:
            place("plastic_thermos", q, 0, 0.9)
    E.paper(1.7, 1.75, 0.52, 0.65, "rota", tilt=1, out=0.012)
    tube(x - 0.5, -2.6, 2.9, 90, 0.9, 13.0, top=4.8)
    place("worn_metal_rack", (x - 0.34, -4.35, 0), 90)
    for z, n in ((0.22, 3), (0.80, 3), (1.36, 4)):
        for i in range(n):
            place("multi_cleaner_5_litre", (x - 0.34, -4.68 + i * 0.22, z), 90 + rnd(-9, 9), 0.95) if z < 1 else folded((x - 0.34, -4.6 + i * 0.2, z), 0.4, 0.17, 0.12, 0)
    solid("Soap rack", x - 0.35, -4.35, 0.7, 0.96, 1.86, "steel_post")


def stores():
    """The south wall behind the van and the bales: soap, ladders, everything that might come in useful."""
    y = -Y
    for dx, rot in ((0, 4), (0.62, -6)):  # soap powder in sacks
        for j in range(3):
            puff((-13.6 + dx, y + 0.42, 0.11 + j * 0.19), (0.58, 0.40, 0.21), rot + rnd(-5, 5), "cloth", rect="sack", p=4, n=2)
    puff((-13.3, y + 0.42, 0.68), (0.58, 0.40, 0.21), 12, "cloth", rect="sack", p=4, n=2)
    solid("Soap", -13.3, y + 0.42, 1.25, 0.84, 0.78)
    place("barrel_03", (-12.05, y + 0.42, 0), 20)
    place("wooden_bucket_02", (-12.05, y + 0.42, 0.93), 10, 0.8)
    solid("Drum", -12.05, y + 0.42, 0.64, 0.64, 0.95, "steel_post")
    place("old_military_compressor", (-9.6, y + 0.44, 0), 90)
    solid("Compressor", -9.6, y + 0.42, 1.7, 0.76, 1.12, "steel_post")
    place("wooden_ladder", (-7.4, y + 0.32, 0), 4, (1.0, 1.0, 1.75))
    place("wooden_broom", (-6.75, y + 0.12, 0), 6)
    place("hand_truck", (8.6, y + 0.40, 0), 170)
    solid("Hand truck", 8.6, y + 0.36, 0.62, 0.72, 1.4, "steel_post")
    nylon_bag((10.1, y + 0.36, 0), (0.72, 0.46, 0.6), 4)
    nylon_bag((10.9, y + 0.36, 0), (0.72, 0.46, 0.6), -5)
    nylon_bag((10.5, y + 0.36, 0.6), (0.72, 0.46, 0.55), 9)
    solid("Bags", 10.5, y + 0.36, 1.6, 0.7, 1.1)
    # rubbish and gas by the north-west
    y = Y
    place("metal_trash_can", (-11.9, y - 0.42, 0), 12)
    place("trashbag", (-11.0, y - 0.4, 0), 40, 1.15)
    solid("Bin", -11.6, y - 0.4, 1.6, 0.76, 0.95, "steel_post")
    place("small_lpg_tank", (-9.75, y - 0.30, 0), 0)
    place("small_lpg_tank", (-9.3, y - 0.30, 0), 60)
    solid("Gas", -9.5, y - 0.30, 0.9, 0.5, 0.66, "steel_post")
    place("barrel_stove", (-8.2, y - 0.38, 0), 10)
    k.cyl((-8.2, y - 0.38, 0.84), (-8.2, y - 0.38, 4.2), 0.07, "flaked", grey(0.3), sides=8, caps=False)
    solid("Stove", -8.2, y - 0.36, 0.62, 0.68, 0.88, "steel_post")
    # tyres and crates behind the lorry
    for i in range(4):
        k.lathe(np.array((13.2, y - 0.5, 0.02 + i * 0.21)), [(0.24, 0.0), (0.40, 0.02), (0.43, 0.06), (0.43, 0.14), (0.40, 0.19), (0.24, 0.20)], "plastic", grey(0.09), sides=16, cap_top=False, cap_bottom=False)
    solid("Tyres", 13.2, y - 0.5, 0.86, 0.86, 0.86, "crate")
    for i in range(3):
        place("cardboard_box_01", (14.6 + (i % 2) * 0.55, y - 0.36, 0.0 if i < 2 else 0.41), 90 + rnd(-8, 8), 1.2)
    solid("Boxes", 14.85, y - 0.36, 1.2, 0.62, 0.8)
    nylon_bag((11.6, y - 0.36, 0), (0.72, 0.46, 0.6), 3)
    solid("Bag", 11.6, y - 0.36, 0.74, 0.6, 0.62)
    place("painted_wooden_shelves", (9.6, y - 0.22, 0), 0, (1.4, 1.0, 1.5))
    for z in (0.14, 0.62, 1.10):
        folded((9.6, y - 0.22, z), 0.5, 0.26, 0.28, 0)
    solid("Shelves", 9.6, y - 0.24, 0.8, 0.48, 1.7)


def back_door():
    """A plank door nobody has the key to, by the boiler."""
    f, a = Face(-X, 0, 90), -3.35
    f.box(a, 1.06, 1.02, 2.12, 0.05, "planks", (0.36, 0.42, 0.37))
    for i in range(4):
        f.box(a - 0.33 + i * 0.22, 1.02, 0.19, 1.94, 0.014, "jade", grey(0.44), out=0.05)
    f.box(a, 2.17, 1.2, 0.12, 0.07, "planks", grey(0.36))
    for s in (-1, 1):
        f.box(a + s * 0.56, 1.06, 0.10, 2.12, 0.07, "planks", grey(0.36))
    f.peg(a + 0.36, 1.0, 0.028, 0.06, "galv", (0.5, 0.38, 0.2), out=0.06, sides=8)
    f.paper(a, 1.62, 0.4, 0.4, "fu", tilt=45, out=0.07)
    f.paper(a, 2.42, 0.62, 0.31, "w_staff", out=0.012)


def litter():
    """What gets dropped and never picked up. All of it flat: nothing to trip on, nothing to hide behind."""
    for x, y, w, rect in ((7.7, 5.2, 0.7, "towel"), (-13.2, 6.4, 0.8, "gingham"), (-9.0, 8.8, 0.7, "floral_b"), (10.6, -5.6, 0.7, "towel"),
                          (16.0, 6.2, 0.8, "hotel_sheet"), (-15.6, -4.6, 0.7, "floral_a"), (7.4, 10.4, 0.7, "ticking")):
        S.crumple((x, y, 0.004), w, w * 0.8, 0.055, rnd(0, 180), "cloth", rect=rect, n=6)
    # hoses out of the machines to the drains, a lead taped across the floor
    for x0, x1, y in ((-4.15, -2.66, -4.1), (-4.15, -2.66, 0.7), (0.85, 2.44, -1.6), (-0.85, -2.44, 2.4), (4.15, 2.66, 3.9), (4.15, 2.66, -0.4)):
        d = 1 if x1 > x0 else -1
        k.tube([(x0, y, 0.20), (x0 + d * 0.16, y, 0.07), (x0 + d * 0.5, y + 0.22, 0.022), (x0 + d * 1.0, y - 0.12, 0.022), (x1, y, 0.03)], 0.020, "plastic", pick([(0.10, 0.10, 0.10), (0.16, 0.24, 0.17), (0.30, 0.10, 0.08)]), sides=5)
    k.tube([(7.4, 9.0, 0.012), (8.6, 8.2, 0.012), (10.2, 8.6, 0.012), (12.4, 8.0, 0.012), (15.8, 8.6, 0.012), (16.5, 8.4, 0.012)], 0.012, "plastic", (0.34, 0.12, 0.06), sides=4)
    for x, y, a in ((9.4, 8.35, 20), (13.6, 8.2, 80)):
        k.box((x, y, 0.013), (0.10, 0.34, 0.026), "cardboard", (0.40, 0.38, 0.30), yaw=a, faces=["+z", "-x", "+x"])


# ====================================================================== the plan's boxes, dressed

def cover():
    b = lambda n: next((c["c"], c["s"]) for i, c in BOX.items() if i.startswith(n))
    M.washer_bank(*b("Wash 01"), "01", "rustsheet", grey(0.48), (0.38, 0.36, 0.31), 0.55)
    M.washer_bank(*b("Wash 02"), "02", "enamel", grey(0.45), (0.40, 0.09, 0.06), 0.8)
    M.washer_bank(*b("Wash 03"), "03", "flaked", grey(0.46), (0.42, 0.37, 0.25), 0.5)
    M.press(*b("Press"))
    M.tumblers(*b("Steam"))
    M.pigeonholes(*b("Clean"))
    M.counter(*b("Intake"))
    M.lockers(*b("Lockers"))
    M.bins(*b("Bins"))
    M.boiler(*b("Boiler"))
    M.pipe_chase(*b("Pipe"))
    M.power(*b("Power"))
    M.lorry(*b("Lorry"), nose=1)
    M.hotel_van(*b("Van"), nose=1)
    M.cart(*b("Fold A"), "fold")
    M.cart(*b("Fold B"), "fold")
    M.cart(*b("Blue A"), "heap", number="hotel_tag")
    M.cart(*b("Blue B"), "heap", number="hotel_tag")
    M.cart(*b("Blue C"), "heap", number="hotel_tag")
    M.scale_bed(*b("Scale"))
    M.cart(*b("Sorting"), "heap", castors=False)
    M.cart(*b("Pallet"), "parcels", castors=False)
    M.cart(*b("Bales"), "bales", castors=False)
    top = M.top_clutter
    top(*b("Clean"), (("rwb", -2.7, 0.1, 5), ("rwb", -1.9, -0.1, -8), ("box", -0.9, 0, 12), ("stack", 0.1, 0.2, 4), ("box", 0.9, -0.1, -20), ("knot", 1.9, 0, 0), ("rwb", 2.8, 0, 9)))
    top(*b("Intake"), (("box", -1.9, 0.1, 9), ("box", -1.3, -0.1, -14), ("rwb", 0.2, 0.1, 3), ("knot", 1.3, 0, 0), ("basin", 2.1, 0.1, 0)))
    top(*b("Lockers"), (("rwb", -1.4, 0, 5), ("box", -0.5, 0.1, 22), ("bucket", 0.5, 0, 0), ("rwb", 1.3, 0, -7)))
    top(*b("Bins"), (("rwb", -0.9, -0.5, 90), ("rwb", -0.8, 0.4, 80), ("box", 0.3, 0.2, 12)))


# ====================================================================== markers

def markers():
    for m in PLAN["markers"]:
        d = {a: v for a, v in m.items() if a not in ("kind", "p")}
        k.marker(m["kind"], m["p"], **d)
    # where the reflections are taken
    for c, sz in (((-13.5, 0, 3.6), (17, 36, 9)), ((0, -9.5, 3.6), (18, 17, 9)), ((0, 9.5, 3.6), (18, 17, 9)), ((15.0, 0, 3.6), (14, 36, 9))):
        k.marker("probe", c, s=list(sz))
    for p, name, vol in (((0.0, 0.0, 1.6), "washers", -9.0), ((-5.1, -2.4, 1.6), "washers", -12.0),
                         ((-9.4, -7.0, 1.8), "dryers", -11.0), ((-19.0, -1.1, 2.0), "boiler", -9.0), ((4.3, 17.4, 1.4), "radio", -16.0)):
        k.marker("audio", p, sound=name, volume=vol)
    for p, up, size in (((-11.5, 1.4, 3.35), 1, 1.0), ((-11.5, 6.4, 3.35), 1, 1.0), ((-10.35, 3.8, 1.35), 0, 0.7), ((-9.4, -5.6, 3.4), 1, 0.8), ((-19.0, 0.6, 4.6), 1, 1.0), ((5.1, 4.8, 3.5), 1, 0.7),
                        ((-2.55, 1.2, 0.05), 1, 0.7), ((2.55, -3.6, 0.05), 1, 0.7)):
        k.marker("steam", p, up=up, size=size)


# ====================================================================== export

def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for c in PLAN["colliders"]:
        k.collider(c["c"], c["s"], c["yaw"], c["surface"])
    parts = (floor, walls, screens, roof, cover, washing, lights, litter, home, shrine, office, stores, back_door, markers)
    at = 0
    for f in parts:
        f()
        n = sum(len(q[0]) - 2 for q in k.F[at:])
        at = len(k.F)
        print("  %-12s %7d tris" % (f.__name__, n), flush=True)
    print("kit:", k.stats(), flush=True)

    def group(attrs, centre, kit):
        ch = kit.chunk_of(centre)
        if attrs[2] > 0.5 and attrs[0] == kit.L("emissive"):
            return "c%02d_glow" % ch
        if attrs[0] == kit.L("glass"):
            return "c%02d_glass" % ch
        return "c%02d_main" % ch
    objs = k.build_objects("ld", group)
    os.makedirs(BUILD_DIR, exist_ok=True)
    os.makedirs(OUT_DIR, exist_ok=True)
    with open(os.path.join(OUT_DIR, "layout.json"), "w") as f:
        json.dump({"bounds": [-X, -Y, X, Y], "colliders": k.colliders, "markers": k.markers}, f, indent=0)
    blend = os.path.join(BUILD_DIR, "laundry.blend")
    bpy.ops.wm.save_as_mainfile(filepath=blend)
    print("objects:", len(objs), "saved", blend)


if __name__ == "__main__":
    main()
