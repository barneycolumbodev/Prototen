"""The Golden Dragon's furniture and fittings: what you stand next to.

Only looks. Nothing here adds a collider or a gameplay marker, so what stops a
round, blocks a man or shapes the navigation stays with build.py. Everything
keeps inside the collider build.py gives it, lies flat on a wall (12 cm at
most) or hangs out of reach. Its own random numbers, so build.py's sequence
(and with it the layout) doesn't move.
"""
import math

import fittings
import numpy as np
from envkit import rot_x, rot_z
from fittings import extinguisher, facing, frame, hose_box, number, rnd, switchgear, vending  # noqa: F401 (build.py uses them from here)

BRASS = "brass"
K = None  # the Kit, set by build.py through use()


def use(kit):
    global K
    K = fittings.K = kit


# ---------------------------------------------------------------- furniture

def column(x, y, z0, z1, r):
    c = np.array((x, y, 0.0))
    o, n = r + 0.12, 20 if r > 0.36 else 16
    K.turned(c + (0, 0, z0), [(o, 0.0), (o, 0.11), (o + 0.022, 0.15), (o - 0.01, 0.19), (r + 0.05, 0.225), (r + 0.062, 0.29), (r, 0.34)], BRASS, (0.45, 0.4, 0.33), sides=n)
    top = z1 - 0.42
    K.cyl((x, y, z0 + 0.34), (x, y, top), r, "marble", None, sides=n, caps=False)
    K.turned(c + (0, 0, top), [(r, 0.0), (r + 0.03, 0.03), (r + 0.005, 0.06), (r + 0.03, 0.15), (r + 0.17, 0.29), (r + 0.18, 0.35), (r + 0.15, 0.36), (r + 0.15, 0.42)],
             BRASS, None, sides=n)


CLOTH = dict(uv_scale=2.4)


def sofa(pos, R, length, tint):
    """Rolled arms, loose cushions, a recessed plinth. 0.9 m deep, 0.9 m tall, like its collider."""
    w = frame(pos, R)
    seats = max(int(round((length - 0.4) / 0.68)), 1)
    lit = tuple(min(c * 1.12, 0.6) for c in tint)
    dark = tuple(c * 0.75 for c in tint)
    K.box(w((0, 0.01, 0.09)), (length - 0.12, 0.78, 0.09), "rosewood", (0.4, 0.36, 0.34), R=R)
    K.cushion(w((0, 0.0, 0.24)), (length - 0.04, 0.88, 0.24), "canvas", tint, R=R, r=0.05, **CLOTH)
    K.cushion(w((0, 0.35, 0.56)), (length - 0.1, 0.2, 0.66), "canvas", tint, R=R, r=0.08, puff=0.01, **CLOTH)
    each = (length - 0.44) / seats
    for i in range(seats):
        x = -(length - 0.44) / 2 + (i + 0.5) * each
        K.cushion(w((x, -0.06, 0.42)), (each - 0.012, 0.7, 0.16), "canvas", lit, R=R, r=0.055, puff=0.022, **CLOTH)
        lean = R @ rot_x(-11 + rnd(-2, 2))
        K.cushion(w((x, 0.2, 0.66)), (each - 0.02, 0.17, 0.4), "canvas", lit, R=lean, r=0.075, puff=0.035, **CLOTH)
    for s in (-1, 1):
        K.cushion(w((s * (length / 2 - 0.11), -0.01, 0.41)), (0.21, 0.87, 0.42), "canvas", tint, R=R, r=0.09, puff=0.008, **CLOTH)
        K.cyl(w((s * (length / 2 - 0.11), -0.452, 0.53)), w((s * (length / 2 - 0.11), -0.44, 0.53)), 0.055, "canvas", dark, sides=12)
        for f in (-1, 1):
            K.cyl(w((s * (length / 2 - 0.12), f * 0.35, 0.0)), w((s * (length / 2 - 0.12), f * 0.35, 0.06)), 0.028, BRASS, None, sides=8, r1=0.036)


def toppled_sofa(pos, yaw, tint):
    """The same sofa pushed over on its back."""
    R = rot_z(yaw) @ rot_x(-90)
    sofa(np.asarray(pos) + rot_z(yaw) @ np.array([0, -0.42, 0.46]), R, 2.2, tint)


def coffee_table(w, yaw):
    """What was on it when they left."""
    top = 0.446
    if rnd(0, 1) < 0.75:
        a = rnd(-0.4, 0.1)
        K.turned(w((a, 0.1, top)), [(0.0, 0.0), (0.13, 0.004), (0.15, 0.014), (0.145, 0.018), (0.0, 0.01)], "lacquer", (0.42, 0.05, 0.04), sides=16)
        teapot(w((a, 0.1, top + 0.012)), yaw + rnd(0, 360))
        for i in range(3):
            t = rnd(0, 6.28)
            cup(w((a + math.cos(t) * 0.24, 0.1 + math.sin(t) * 0.15, top)))
    for i in range(3):
        p = w((0.42 + rnd(-0.03, 0.03), -0.05 + rnd(-0.03, 0.03), top + 0.004 + i * 0.007))
        K.box(p, (0.21, 0.28, 0.006), "plastic", (rnd(0.2, 0.5), rnd(0.1, 0.4), rnd(0.1, 0.4)), yaw=yaw + rnd(-25, 25))
    K.turned(w((0.12, -0.2, top)), [(0.055, 0.0), (0.07, 0.02), (0.065, 0.035), (0.05, 0.015), (0.0, 0.012)], "glass", (0.5, 0.55, 0.5), sides=12)


def teapot(p, yaw, tint=(0.55, 0.6, 0.62)):
    p = np.asarray(p)
    R = rot_z(yaw)
    K.lathe(p, [(0.03, 0.0), (0.062, 0.02), (0.07, 0.05), (0.052, 0.085), (0.028, 0.095), (0.012, 0.1), (0.014, 0.115), (0.0, 0.12)], "plastic", tint, sides=12)
    K.tube([p + R @ np.array(v) for v in ((0.06, 0, 0.04), (0.095, 0, 0.06), (0.11, 0, 0.09))], 0.009, "plastic", tint, sides=5)
    K.tube([p + R @ np.array(v) for v in ((-0.06, 0, 0.075), (-0.1, 0, 0.07), (-0.1, 0, 0.035), (-0.065, 0, 0.03))], 0.006, "plastic", tint, sides=4)


def cup(p, tint=(0.6, 0.62, 0.62)):
    K.lathe(np.asarray(p), [(0.018, 0.0), (0.033, 0.045), (0.029, 0.045), (0.0, 0.012)], "plastic", tint, sides=9)


def blade(root, out, up, length, width, droop, mat, tint, segs=5):
    """One leaf: a tapering strip with a crease, both sides."""
    out = np.asarray(out, np.float64)
    side = np.cross(out, (0, 0, 1.0))
    side /= np.linalg.norm(side)
    pts, a = [np.asarray(root, np.float64)], up
    for i in range(segs):
        pts.append(pts[-1] + (out * math.cos(a) + np.array((0, 0, 1.0)) * math.sin(a)) * length / segs)
        a -= droop / segs
    verts, faces, uvs = [], [], []
    for i, p in enumerate(pts):
        t = i / segs
        wd = width * (0.35 + 1.5 * t * (1 - t) + 0.3 * (1 - t)) * (0.05 if i == segs else 1.0)
        verts += [p - side * wd, p - np.array((0, 0, wd * 0.45)), p + side * wd]
    for i in range(segs):
        for j in range(2):
            f = [i * 3 + j, i * 3 + j + 1, i * 3 + j + 4, i * 3 + j + 3]
            uv = np.array([(0.1 * j, i * 0.1), (0.1 * (j + 1), i * 0.1), (0.1 * (j + 1), (i + 1) * 0.1), (0.1 * j, (i + 1) * 0.1)])
            faces += [f, f[::-1]]
            uvs += [uv, uv[::-1]]
    K._add(np.array(verts), faces, uvs, K.L(mat), tint, 0.0, False)


def planter(pos, size, dead):
    x, y, z = pos
    p = np.array(pos, np.float64)
    prof = [(0.29, 0.0), (0.33, 0.03), (0.33, 0.06), (0.36, 0.1), (0.435, 0.33), (0.46, 0.55), (0.445, 0.74), (0.405, 0.82), (0.4, 0.85), (0.44, 0.87),
            (0.44, 0.9), (0.39, 0.9), (0.385, 0.84)]
    glaze = (0.12, 0.17, 0.3)
    K.lathe(p, [(r * size, h * size) for r, h in prof[3:8]], "lacquer", glaze, sides=22, cap_top=False, cap_bottom=False)
    K.turned(p, [(r * size, h * size) for r, h in prof[:4]], "lacquer", glaze, sides=22)
    K.turned(p, [(r * size, h * size) for r, h in prof[7:]], "lacquer", glaze, sides=22)
    K.turned(p + (0, 0, 0.52 * size), [(0.458 * size, 0.0), (0.468 * size, 0.008), (0.468 * size, 0.03), (0.458 * size, 0.038)], BRASS, None, sides=22)
    K.cyl((x, y, z + 0.8 * size), (x, y, z + 0.84 * size), 0.39 * size, "canvas", (0.09, 0.07, 0.05), sides=16)
    stem = (0.3, 0.25, 0.14)
    n = 17
    for i in range(n):
        a = i * 2.399 + rnd(-0.2, 0.2)
        inner = i / n
        leaf = (rnd(0.26, 0.36), rnd(0.22, 0.29), rnd(0.09, 0.14)) if dead else (0.13, 0.27, 0.1)
        out = (math.cos(a), math.sin(a), 0.0)
        h = 0.84 + 0.42 * inner
        blade((x + out[0] * 0.03, y + out[1] * 0.03, z + h * size), out, 1.35 - 0.5 * (1 - inner) + rnd(-0.1, 0.1), rnd(0.75, 1.0) * size,
              0.042 * size, rnd(1.6, 2.6) if dead else rnd(1.0, 1.6), "canvas", leaf)
    K.tube([(x, y, z + 0.8 * size), (x + 0.02, y, z + 1.05 * size), (x, y + 0.02, z + 1.3 * size)], 0.03 * size, "canvas", stem, sides=6)


def suitcase(c, size, yaw, tint):
    """Bands, corners and a handle over a rounded shell."""
    R = rot_z(yaw)
    w = frame(c, R)
    sx, sy, sz = size
    K.cushion(c, size, "plastic", tint, R=R, r=0.035, puff=0.004)
    strap = tuple(v * 0.45 for v in tint)
    for s in (-0.28, 0.28):
        K.box(w((s * sx, 0, 0)), (0.035, sy + 0.008, sz + 0.008), "canvas", strap, R=R)
        K.box(w((s * sx, -sy / 2 - 0.006, sz * 0.2)), (0.05, 0.008, 0.04), BRASS, None, R=R)
    K.box(w((0, 0, 0)), (sx + 0.006, 0.014, sz + 0.006), BRASS, (0.4, 0.36, 0.3), R=R)
    K.tube([w((-0.07, 0, sz / 2)), w((-0.06, 0, sz / 2 + 0.035)), w((0.06, 0, sz / 2 + 0.035)), w((0.07, 0, sz / 2))], 0.011, "canvas", strap, sides=6)


def cart_frame(w, R):
    K.box(w((0, 0, 0.2)), (1.18, 0.63, 0.04), "carpet", None, R=R)
    rim = [(-0.6, -0.325), (0.6, -0.325), (0.6, 0.325), (-0.6, 0.325)]
    for i in range(4):
        K.tube([w((*rim[i], 0.2)), w((*rim[(i + 1) % 4], 0.2))], 0.02, BRASS, None, sides=8)
        K.lathe(w((*rim[i], 0.2)), [(0.0, -0.03), (0.032, -0.02), (0.036, 0.0), (0.032, 0.02), (0.0, 0.03)], BRASS, None, sides=8)
    for sx in (-1, 1):
        for sy in (-1, 1):
            K.tube([w((sx * 0.56, sy * 0.29, 0.2)), w((sx * 0.56, sy * 0.29, 1.55)), w((sx * 0.5, sy * 0.24, 1.75)), w((sx * 0.3, sy * 0.12, 1.92)), w((0, 0, 1.98))],
                   0.018, BRASS, None, sides=8)
            R2 = R @ np.array([[1, 0, 0], [0, 0, 1], [0, -1, 0]], np.float64)
            K.turned(w((sx * 0.46, sy * 0.22 - 0.02, 0.085)), [(0.0, 0.0), (0.085, 0.0), (0.085, 0.04), (0.0, 0.04)], "plastic", (0.05, 0.05, 0.05), sides=12, R=R2)
            K.box(w((sx * 0.46, sy * 0.22, 0.14)), (0.03, 0.06, 0.1), BRASS, (0.35, 0.3, 0.25), R=R)
    K.lathe(w((0, 0, 1.98)), [(0.0, -0.03), (0.04, -0.01), (0.03, 0.03), (0.0, 0.06)], BRASS, None, sides=10)


def bench(c, size):
    """A marble slab on two feet with a buttoned leather pad, filling its collider."""
    x, y, z = c
    sx, sy, sz = size
    top = z + sz / 2
    for s in (-1, 1):
        K.box((x + s * sx * 0.34, y, z - 0.07), (0.34, sy - 0.16, sz - 0.14), "marble_dark", None)
        K.box((x + s * sx * 0.34, y, z - sz / 2 + 0.02), (0.4, sy - 0.1, 0.04), BRASS, (0.4, 0.35, 0.28))
    K.box((x, y, top - 0.12), (sx, sy, 0.05), "marble_dark", None, chamfer=0.012)
    for i in range(3):
        K.cushion((x + (i - 1) * (sx - 0.1) / 3, y, top - 0.045), ((sx - 0.12) / 3, sy - 0.1, 0.1), "canvas", (0.36, 0.06, 0.05), r=0.045, puff=0.014, **CLOTH)


def stool(x, y):
    K.turned(np.array((x, y, 0.0)), [(0.2, 0.0), (0.2, 0.012), (0.17, 0.024), (0.04, 0.05), (0.028, 0.07), (0.028, 0.69), (0.05, 0.71)], BRASS, (0.44, 0.38, 0.3), sides=16)
    ring = [(x + math.cos(a) * 0.15, y + math.sin(a) * 0.15, 0.26) for a in np.linspace(0, math.tau, 13)[:-1]]
    K.tube(ring, 0.011, BRASS, None, sides=6, closed=True)
    for a in (0.5, 0.5 + math.tau / 3, 0.5 + 2 * math.tau / 3):
        K.cyl((x, y, 0.26), (x + math.cos(a) * 0.15, y + math.sin(a) * 0.15, 0.26), 0.008, BRASS, None, sides=5, caps=False)
    K.turned(np.array((x, y, 0.7)), [(0.19, 0.0), (0.2, 0.012), (0.2, 0.03)], BRASS, None, sides=16)
    K.lathe(np.array((x, y, 0.73)), [(0.2, 0.0), (0.212, 0.025), (0.2, 0.055), (0.14, 0.075), (0.0, 0.082)], "canvas", (0.4, 0.07, 0.07), sides=16)


def bar_front(x, y0, y1, h):
    """Panels, a brass foot rail and a lip on the public side of the counter (facing +x)."""
    n = 6
    for i in range(n + 1):
        y = y0 + (y1 - y0) * i / n
        K.box((x + 0.02, min(max(y, y0 + 0.06), y1 - 0.06), h / 2), (0.04, 0.11, h), "rosewood", (0.42, 0.38, 0.36))
    for i in range(n):
        a, b = y0 + (y1 - y0) * i / n + 0.12, y0 + (y1 - y0) * (i + 1) / n - 0.12
        for lo, hi, m in ((0.24, 0.27, a), (0.92, 0.95, a)):
            K.box((x + 0.012, (a + b) / 2, (lo + hi) / 2), (0.024, b - a, hi - lo), BRASS, (0.45, 0.38, 0.28))
        for y in (a, b):
            K.box((x + 0.012, y, 0.595), (0.024, 0.025, 0.71), BRASS, (0.45, 0.38, 0.28))
    K.cyl((x + 0.1, y0, 0.16), (x + 0.1, y1, 0.16), 0.022, BRASS, None, sides=8)
    for i in range(n + 1):
        y = y0 + 0.05 + (y1 - y0 - 0.1) * i / n
        K.tube([(x, y, 0.16), (x + 0.1, y, 0.16)], 0.014, BRASS, None, sides=6)


def bar_top(x, y0, y1, z):
    """Taps, a tray of glasses, a till: on the counter, out of the way."""
    for dy in (0.0, 0.16, 0.32):
        p = np.array((x - 0.12, (y0 + y1) / 2 - 0.16 + dy, z))
        K.turned(p, [(0.035, 0.0), (0.035, 0.012), (0.018, 0.02), (0.018, 0.27), (0.028, 0.28), (0.028, 0.31), (0.0, 0.32)], BRASS, None, sides=10)
        K.tube([p + (0, 0, 0.23), p + (0.09, 0, 0.23), p + (0.1, 0, 0.18)], 0.011, BRASS, None, sides=6)
        K.lathe(p + (0.0, 0, 0.32), [(0.012, 0.0), (0.02, 0.04), (0.016, 0.12), (0.0, 0.13)], "lacquer", ((0.5, 0.05, 0.04), (0.05, 0.2, 0.15), (0.4, 0.3, 0.05))[int(dy / 0.15)], sides=8)
    y = y1 - 0.9
    K.box((x - 0.1, y, z + 0.1), (0.36, 0.42, 0.2), "plastic", (0.07, 0.07, 0.07), chamfer=0.02)
    K.box((x - 0.16, y, z + 0.29), (0.05, 0.34, 0.22), "plastic", (0.07, 0.07, 0.07), chamfer=0.01)
    K.box((x - 0.19, y, z + 0.29), (0.006, 0.3, 0.18), "emissive", (0.12, 0.25, 0.32), emit=1.4)
    for i in range(9):
        q = np.array((x + 0.05 + (i % 3) * 0.085, y0 + 1.1 + (i // 3) * 0.085, z))
        K.lathe(q, [(0.03, 0.0), (0.036, 0.09), (0.033, 0.09), (0.028, 0.008)], "glass", (0.62, 0.66, 0.66), sides=8, cap_top=False)


def desk_front(x0, x1, y, h):
    """Mullions and a lip over the reception's lit onyx (facing -y)."""
    n = 8
    for i in range(n + 1):
        K.box((x0 + (x1 - x0) * i / n, y - 0.01, h / 2), (0.05, 0.03, h), BRASS, (0.46, 0.39, 0.29))
    for z, d in ((h - 0.05, 0.05), (0.32, 0.03)):
        K.box(((x0 + x1) / 2, y - d / 2 + 0.01, z), (x1 - x0, d, 0.035), BRASS, (0.46, 0.39, 0.29))


def desk_top(y, z):
    """Registers, a telephone, a bell, brass lamps."""
    for x in (-4.9, 4.6):
        p = np.array((x, y - 0.1, z))
        K.turned(p, [(0.09, 0.0), (0.09, 0.012), (0.03, 0.03), (0.012, 0.05), (0.012, 0.3), (0.0, 0.31)], BRASS, None, sides=14)
        K.box(p + (0, 0, 0.33), (0.3, 0.12, 0.07), "lantern", (0.12, 0.42, 0.22), chamfer=0.03, emit=1.6)
    for x in (-2.6, 3.6):
        K.box((x, y - 0.12, z + 0.018), (0.44, 0.3, 0.035), "lacquer", (0.2, 0.05, 0.04), chamfer=0.006, yaw=rnd(-12, 12))
        K.box((x, y - 0.12, z + 0.038), (0.4, 0.27, 0.008), "canvas", (0.62, 0.6, 0.53), yaw=rnd(-12, 12))
    p = (1.7, y - 0.1, z + 0.035)
    K.box(p, (0.2, 0.22, 0.07), "plastic", (0.06, 0.06, 0.06), chamfer=0.02, yaw=12)
    K.cushion((p[0], p[1], p[2] + 0.055), (0.24, 0.06, 0.05), "plastic", (0.05, 0.05, 0.05), yaw=12, r=0.022)


def key_rack(x0, x1, y, z0, z1):
    """Pigeonholes and room keys on the back of the reception screen's front face (facing -y)."""
    cols, rows = int((x1 - x0) / 0.19), int((z1 - z0) / 0.16)
    K.box(((x0 + x1) / 2, y - 0.01, (z0 + z1) / 2), (x1 - x0 + 0.08, 0.02, z1 - z0 + 0.08), BRASS, (0.4, 0.33, 0.24))
    K.box(((x0 + x1) / 2, y - 0.022, (z0 + z1) / 2), (x1 - x0, 0.004, z1 - z0), "darkwood", (0.2, 0.17, 0.15))
    for i in range(cols + 1):
        K.box((x0 + (x1 - x0) * i / cols, y - 0.05, (z0 + z1) / 2), (0.012, 0.06, z1 - z0), "rosewood", None)
    for j in range(rows + 1):
        K.box(((x0 + x1) / 2, y - 0.05, z0 + (z1 - z0) * j / rows), (x1 - x0, 0.06, 0.012), "rosewood", None)
    for i in range(cols):
        for j in range(rows):
            if rnd(0, 1) < 0.45:
                x, z = x0 + (x1 - x0) * (i + 0.5) / cols, z0 + (z1 - z0) * (j + 0.72) / rows
                K.box((x, y - 0.084, z - 0.035), (0.028, 0.008, 0.07), BRASS, None, faces=["-y", "-x", "+x"])


# ---------------------------------------------------------------- on the walls

def door(p, x, n, tint, room, lit=False, tag=None, width=0.95):
    """A guest-room door in a wall: architrave, four raised panels, lever, peephole, number. 6 cm proud."""
    p = np.array((p[0], p[1], p[2]), np.float64)
    x = np.array((x[0], x[1], 0.0))
    n = np.array((n[0], n[1], 0.0))
    yaw = math.degrees(math.atan2(x[1], x[0]))
    at = lambda a, z, out: p + x * a + n * out + np.array((0, 0, z))
    h = 2.12
    f = facing(x, n)
    for s in (-1, 1):
        K.box(at(s * (width / 2 + 0.05), h / 2, 0.028), (0.1, 0.056, h), "rosewood", (0.4, 0.36, 0.34), yaw=yaw, faces=f)
        K.box(at(s * (width / 2 + 0.012), h / 2, 0.034), (0.024, 0.068, h), BRASS, (0.45, 0.38, 0.28), yaw=yaw, faces=f)
    K.box(at(0, h + 0.06, 0.03), (width + 0.26, 0.06, 0.12), "rosewood", (0.4, 0.36, 0.34), yaw=yaw, faces=f)
    K.box(at(0, h + 0.13, 0.036), (width + 0.3, 0.072, 0.03), BRASS, (0.45, 0.38, 0.28), yaw=yaw, faces=f)
    K.box(at(0, h / 2, 0.01), (width, 0.02, h), "lacquer", tint, yaw=yaw, faces=f)
    for a in (-0.22, 0.22):
        for z, ph in ((0.55, 0.62), (1.42, 0.92)):
            K.box(at(a, z, 0.024), (0.34, 0.012, ph), "lacquer", tuple(v * 1.15 for v in tint), yaw=yaw, faces=f)
    hs = 1 if rnd(0, 1) < 0.5 else -1
    K.box(at(hs * 0.41, 1.02, 0.024), (0.05, 0.012, 0.2), BRASS, None, yaw=yaw, faces=f)
    K.tube([at(hs * 0.41, 1.06, 0.02), at(hs * 0.41, 1.06, 0.065), at(hs * 0.29, 1.06, 0.065)], 0.01, BRASS, None, sides=6)
    number(room, at(0, 1.72, 0.031), x, n, 0.085)
    K.box(at(0, 0.004, 0.02), (width, 0.05, 0.012), "emissive" if lit else BRASS, (1.0, 0.72, 0.4) if lit else (0.3, 0.26, 0.2), yaw=yaw, faces=f, emit=5.0 if lit else 0.0)
    if tag:
        K.box(at(hs * 0.41, 0.86, 0.07), (0.075, 0.004, 0.2), "plastic", tag, yaw=yaw, faces=f)


def police_tape(a, b, z, n):
    """Two crossed tapes over a doorway."""
    a, b, n = (np.asarray(v, np.float64) for v in (a, b, n))
    for za, zb in ((z + 0.55, z - 0.35), (z - 0.3, z + 0.6)):
        p, q = a + (0, 0, za), b + (0, 0, zb)
        for o in (n * 0.012,):
            K.quad(p + o - (0, 0, 0.04), q + o - (0, 0, 0.04), q + o + (0, 0, 0.04), p + o + (0, 0, 0.04), "plastic", (0.62, 0.5, 0.05), double=True)


def panel_out(x, y, z, along):
    """A ceiling panel gone: a black hole with its battens, cables hanging, the panel swinging by one edge."""
    s = 0.6
    K.box((x, y, z - 0.004), (2 * s, 2 * s, 0.006), "plastic", (0.015, 0.015, 0.015), faces=["-z"])
    for v in (-1, 1):
        K.box((x + v * s, y, z - 0.012), (0.05, 2 * s + 0.05, 0.024), "galv", (0.35, 0.35, 0.35))
        K.box((x, y + v * s, z - 0.012), (2 * s + 0.05, 0.05, 0.024), "galv", (0.35, 0.35, 0.35))
    for i in range(4):
        a, b = rnd(-0.45, 0.45), rnd(-0.45, 0.45)
        d = rnd(0.25, 0.62)
        K.tube([(x + a, y + b, z), (x + a + 0.02, y + b, z - d * 0.6), (x + a + rnd(-0.12, 0.12), y + b + rnd(-0.12, 0.12), z - d)], 0.007, "plastic",
               ((0.05, 0.05, 0.05), (0.45, 0.06, 0.04), (0.5, 0.42, 0.08), (0.05, 0.05, 0.05))[i], sides=5)
    R = rot_z(0 if along else 90) @ rot_x(-68)
    c = np.array((x, y, z)) + rot_z(0 if along else 90) @ np.array((0, s - 0.11, -0.3))
    K.box(c, (1.14, 0.6, 0.018), "plaster", (0.5, 0.47, 0.42), R=R)


def aquarium(p, x, n, width=2.6, height=1.0):
    """A tank let into the wall, still lit: the only blue in the building."""
    p, x, n = np.array(p, np.float64), np.array((x[0], x[1], 0.0)), np.array((n[0], n[1], 0.0))
    yaw = math.degrees(math.atan2(x[1], x[0]))
    at = lambda a, z, out: p + x * a + n * out + np.array((0, 0, z))
    K.box(at(0, 0, 0.012), (width, 0.02, height), "emissive", (0.05, 0.36, 0.46), yaw=yaw, emit=1.5)
    K.box(at(0, height / 2 - 0.03, 0.03), (width, 0.03, 0.05), "emissive", (0.6, 0.95, 1.0), yaw=yaw, emit=7.0)
    K.box(at(0, -height / 2 + 0.05, 0.03), (width, 0.03, 0.1), "canvas", (0.5, 0.42, 0.28), yaw=yaw)
    for i in range(9):
        a = rnd(-width / 2 + 0.15, width / 2 - 0.15)
        base = at(a, -height / 2 + 0.09, 0.03)
        for j in range(3):
            tip = [base + x * (j - 1) * 0.02, base + x * ((j - 1) * 0.06 + 0.03) + np.array((0, 0, 0.2)), base + x * ((j - 1) * 0.05 - 0.03) + np.array((0, 0, rnd(0.3, 0.6)))]
            K.tube(tip, 0.012, "canvas", (0.05, 0.24, 0.12), sides=4)
    for i in range(7):
        a, z, s = rnd(-width / 2 + 0.3, width / 2 - 0.3), rnd(-0.2, 0.3), rnd(0.05, 0.09)
        d = 1 if rnd(0, 1) < 0.5 else -1
        c = at(a, z, 0.032)
        gold = (0.9, 0.36, 0.05) if i % 3 else (0.8, 0.78, 0.72)
        up = np.array((0, 0, 1.0))
        K.quad(c - x * s * 1.3, c - up * s * 0.5, c + x * s * 1.3, c + up * s * 0.5, "emissive", gold, emit=1.1, double=True)
        t = c - x * d * s * 1.25
        K.quad(t, t - x * d * s * 0.8 - up * s * 0.6, t - x * d * s * 0.5, t - x * d * s * 0.8 + up * s * 0.6, "emissive", gold, emit=1.0, double=True)
    for s in (-1, 1):
        K.box(at(s * (width / 2 + 0.05), 0, 0.05), (0.1, 0.1, height + 0.2), BRASS, (0.42, 0.35, 0.26), yaw=yaw)
        K.box(at(0, s * (height / 2 + 0.05), 0.05), (width, 0.1, 0.1), BRASS, (0.42, 0.35, 0.26), yaw=yaw)


def linen_bin(c, size):
    """A canvas laundry skip on wheels, heaped. Fills its collider."""
    x, y, _z = c
    sx, sy, sz = size
    K.cushion((x, y, 0.52), (sx - 0.02, sy - 0.02, 0.82), "canvas", (0.4, 0.42, 0.44), r=0.07, puff=0.02, **CLOTH)
    rim = [(x - sx / 2, y - sy / 2), (x + sx / 2, y - sy / 2), (x + sx / 2, y + sy / 2), (x - sx / 2, y + sy / 2)]
    for i in range(4):
        a, b = rim[i], rim[(i + 1) % 4]
        K.tube([(*a, 0.9), (*b, 0.9)], 0.018, "galv", None, sides=6)
        K.tube([(*a, 0.12), (*a, 0.9)], 0.014, "galv", None, sides=6)
        K.lathe(np.array((a[0] * 0.9 + x * 0.1, a[1] * 0.9 + y * 0.1, 0.0)), [(0.0, 0.0), (0.045, 0.015), (0.05, 0.05), (0.04, 0.09), (0.0, 0.1)], "plastic", (0.05, 0.05, 0.05), sides=8)
    for i in range(6):
        K.cushion((x + rnd(-0.32, 0.32), y + rnd(-0.14, 0.14), 0.95 + rnd(-0.03, 0.06)), (rnd(0.35, 0.5), rnd(0.25, 0.36), 0.14), "canvas",
                  (rnd(0.55, 0.62),) * 3, R=rot_z(rnd(0, 180)) @ rot_x(rnd(-18, 18)), r=0.055, puff=0.03, **CLOTH)


def pipes(x0, x1, y, z):
    """Hangers, valves and a drip under the service corridor's pipes."""
    for i in range(int((x1 - x0) / 3.0)):
        x = x0 + 1.2 + i * 3.0
        K.box((x, y - 0.06, z + 0.05), (0.04, 0.42, 0.02), "galv", (0.4, 0.4, 0.4))
        for dy in (-0.24, 0.12):
            K.cyl((x, y + dy, z + 0.04), (x, y + dy, 2.8), 0.006, "galv", None, sides=4, caps=False)
        if i % 4 == 1:
            K.turned(np.array((x + 0.8, y, z - 0.02)), [(0.0, -0.16), (0.085, -0.15), (0.085, -0.13), (0.02, -0.12), (0.02, 0.0)], "paint_metal", (0.55, 0.05, 0.04), sides=12)
        if i % 4 == 3:
            K.cyl((x + 0.5, y, z), (x + 0.72, y, z), 0.105, "paint_metal", (0.12, 0.3, 0.42), sides=12)


def poster(p, x, n, w, h, tint):
    """A notice torn at one corner."""
    p, x, n = np.array(p, np.float64), np.array((x[0], x[1], 0.0)), np.array((n[0], n[1], 0.0))
    up = np.array((0, 0, 1.0))
    a = p + n * 0.006
    K.quad(a - x * w / 2 - up * h / 2, a + x * w / 2 - up * h / 2, a + x * w / 2 + up * h * 0.2, a - x * w / 2 + up * h / 2, "canvas", tint)
