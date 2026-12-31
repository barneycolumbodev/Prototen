"""Small things for Spin Cycle: a frame for working on a machine's face, cloth in all its states,
and the second-hand furniture (Poly Haven models cut down by raw_assets/env/laundry/models.py).

Looks only: nothing here makes a collider. The plan's boxes do (layout.json).
"""
import math
import os

import numpy as np
from envkit import basis_from_dir, rot_x, rot_y, rot_z  # noqa: F401  (build.py takes the rotations from here)

HERE = os.path.dirname(os.path.abspath(__file__))
MODELS = os.path.normpath(os.path.join(HERE, "..", "..", "env", "laundry", "_cache", "models"))
RNG = np.random.default_rng(440)
UP = np.array((0, 0, 1.0))
K = None


def use(kit):
    global K
    K = kit


def rnd(a, b):
    return float(RNG.uniform(a, b))


def pick(seq):
    return seq[int(RNG.integers(len(seq)))]


def grey(v):
    return (v, v, v)


def shade(t, k):
    return tuple(float(c) * k for c in t)


def in_rect(mat, rect, u, v):
    """Atlas position for u right, v up in 0..1 (Blender's v runs up, the atlas's down)."""
    u0, v0, u1, v1 = K.rect(mat, rect)
    return u0 + u * (u1 - u0), 1.0 - (v1 - v * (v1 - v0))


# ====================================================================== a face to build on

class Face:
    """A vertical plane: a runs along it, z up, out toward whoever looks at it.
    yaw 0 faces south (-y), 90 east, 180 north, -90 west."""

    def __init__(self, x, y, yaw, z=0.0):
        self.o = np.array((x, y, z), np.float64)
        self.yaw = yaw
        self.R = rot_z(yaw)
        self.x = self.R @ np.array((1.0, 0, 0))
        self.n = self.R @ np.array((0, -1.0, 0))
        self.B = np.stack([self.x, UP, self.n], 1)  # lathe axes: turning about the way out

    def at(self, a, z, out=0.0):
        return self.o + self.x * a + self.n * out + UP * z

    def quad(self, a0, z0, a1, z1, mat, tint=None, out=0.0, rect=None, emit=0.0):
        K.quad(self.at(a0, z0, out), self.at(a1, z0, out), self.at(a1, z1, out), self.at(a0, z1, out), mat, tint, emit, rect=rect)

    def box(self, a, z, w, h, d, mat, tint=None, out=0.0, emit=0.0, chamfer=0.0, back=False, uv=1.0):
        """Centred on (a, z), standing `d` out from `out`."""
        K.box(self.at(a, z, out + d / 2), (w, d, h), mat, tint, yaw=self.yaw, emit=emit, chamfer=chamfer, uv_scale=uv,
              faces="all" if back or chamfer else ["-x", "+x", "-y", "-z", "+z"])

    def peg(self, a, z, r, d, mat, tint=None, out=0.0, sides=10, emit=0.0):
        K.cyl(self.at(a, z, out), self.at(a, z, out + d), r, mat, tint, sides=sides, emit=emit)

    def turn(self, a, z, profile, mat, tint=None, out=0.0, sides=16, emit=0.0, smooth=False):
        """Profile [(radius, out)...]."""
        f = K.lathe if smooth else K.turned
        kw = dict(cap_top=False, cap_bottom=False)
        f(self.at(a, z, out), profile, mat, tint, sides=sides, emit=emit, R=self.B, **kw)

    def holed(self, a0, z0, a1, z1, ca, cz, r, mat, tint=None, sides=16):
        """A panel with a round hole in it."""
        corners = [math.atan2(z - cz, a - ca) for a, z in ((a1, z1), (a0, z1), (a0, z0), (a1, z0))]
        ang = sorted(set(np.round(list(np.linspace(-math.pi, math.pi, sides, endpoint=False)) + corners, 5)))
        inner, outer = [], []
        for t in ang:
            c, s = math.cos(t), math.sin(t)
            q = min((((a1 if c > 0 else a0) - ca) / c) if abs(c) > 1e-6 else 1e9, (((z1 if s > 0 else z0) - cz) / s) if abs(s) > 1e-6 else 1e9)
            inner.append((ca + c * r, 0, cz + s * r))
            outer.append((ca + c * q, 0, cz + s * q))
        n = len(ang)
        v = np.array(inner + outer)
        K.mesh(v, [[i, n + i, n + (i + 1) % n, (i + 1) % n] for i in range(n)], self.R, self.o, mat, tint)

    def paper(self, a, z, w, h, rect, mat="signs", tilt=0.0, out=0.006, tint=None):
        """Something flat stuck on: tilt in degrees, one corner lifting."""
        c, s = math.cos(math.radians(tilt)), math.sin(math.radians(tilt))
        P = [self.at(a + x * c - y * s, z + x * s + y * c, out + (0.012 if i == 2 else 0)) for i, (x, y) in
             enumerate(((-w / 2, -h / 2), (w / 2, -h / 2), (w / 2, h / 2), (-w / 2, h / 2)))]
        K.quad(*P, mat, tint, rect=rect)

    def board(self, a, z, w, h, rect, mat="signs", d=0.035, tint=None, tilt=0.0):
        """A painted board on battens."""
        self.box(a, z, w, h, d, "boards", grey(0.4), out=0.01)
        self.paper(a, z, w, h, rect, mat, tilt, out=d + 0.012, tint=tint or grey(0.36))


# ====================================================================== cloth

def grid_mesh(P, mat, tint=None, rect=None, uv=None, double=False, emit=0.0):
    """P: (rows, cols, 3) points; the front is the side from which cols run right and rows run up."""
    h, w = P.shape[:2]
    v = P.reshape(-1, 3)
    faces, uvs = [], []
    tile = K.tile(mat)
    for j in range(h - 1):
        for i in range(w - 1):
            q = [j * w + i, j * w + i + 1, (j + 1) * w + i + 1, (j + 1) * w + i]
            c = [(i / (w - 1), j / (h - 1)), ((i + 1) / (w - 1), j / (h - 1)), ((i + 1) / (w - 1), (j + 1) / (h - 1)), (i / (w - 1), (j + 1) / (h - 1))]
            faces.append(q)
            if rect is not None:
                uvs.append(np.array([in_rect(mat, rect, *t) for t in c]))
            else:
                sx, sy = uv or (1.0, 1.0)
                uvs.append(np.array([(t[0] * sx / tile, t[1] * sy / tile) for t in c]))
    K._add(v, faces, uvs, K.L(mat), tint, emit, True)
    if double:
        K._add(v, [f[::-1] for f in faces], [u[::-1] for u in uvs], K.L(mat), tint, emit, True)


def hung(p, x, w, h, mat="linen", tint=None, rect=None, folds=3.0, depth=0.05, over=0.0, cols=9, rows=4, sway=0.0):
    """A sheet pegged along a line from p in direction x (unit, level). over: how far the back half hangs (0: none)."""
    p, x = np.asarray(p, np.float64), np.asarray(x, np.float64)
    n = np.cross(x, UP)
    ph = rnd(0, 6.28)
    for side, drop in ((1, h), (-1, over)):
        if drop <= 0:
            continue
        P = np.zeros((rows, cols, 3))
        for j in range(rows):
            t = 1 - j / (rows - 1)  # 1 at the hem
            for i in range(cols):
                a = i / (cols - 1)
                wob = math.sin(a * folds * math.tau + ph) * depth * (0.25 + 0.75 * t) + math.sin(a * folds * 2.3 * math.tau + ph * 2) * depth * 0.3 * t
                sag = -0.035 * math.sin(a * math.pi * max(2, round(w / 0.7))) ** 2 * (1 - t)
                P[j, i] = p + x * (a * w + math.sin(ph + a * 5) * 0.02 * t) + n * (side * (0.018 + (0.03 * t if over else 0)) + wob + sway * t * t) + UP * (-t * drop + sag)
        grid_mesh(P if side > 0 else P[:, ::-1], mat, tint, rect, uv=(w, drop), double=over <= 0)


def shirt(p, x, rect, s=1.0, turn=0.0):
    """On a hanger hooked over a line at p."""
    a = math.radians(turn)
    x = np.asarray(x, np.float64)
    x = x * math.cos(a) + np.cross(UP, x) * math.sin(a)
    n = np.cross(x, UP)
    p = np.asarray(p, np.float64) - UP * 0.10
    w, h = 0.50 * s, 0.70 * s
    K.tube([p + UP * 0.12, p + UP * 0.05, p - x * w * 0.4 - UP * 0.05, p + x * w * 0.4 - UP * 0.05, p + UP * 0.05], 0.004, "galv", grey(0.4), sides=3)
    ph = rnd(0, 6)
    for side in (1, -1):
        P = np.zeros((4, 7, 3))
        for j in range(4):
            t = 1 - j / 3
            for i in range(7):
                u = i / 6
                q = 2 * u - 1
                P[j, i] = p + x * q * w / 2 * (1 - 0.06 * math.sin(t * math.pi)) - UP * (t * h + 0.10 * q * q * (1 - t)) + n * side * (0.045 * (1 - q * q) + 0.012) + n * math.sin(u * 9 + ph) * 0.018 * t
        grid_mesh(P if side > 0 else P[:, ::-1], "cloth", None, rect)
        for sg in (-1, 1):
            q = p + x * sg * w * 0.47 - UP * 0.09
            e = x * sg * 0.13 * s - UP * 0.27 * s
            b = x * sg * -0.03 - UP * 0.23
            S = np.array([[q + b, q + b + e * 0.75], [q, q + e]]) + n * side * 0.022
            front = (side > 0) == (sg > 0)
            u0, u1 = (0.30, 0.45)
            grid = S if front else S[:, ::-1]
            tile = [in_rect("cloth", rect, u0, 0.2), in_rect("cloth", rect, u1, 0.2), in_rect("cloth", rect, u1, 0.6), in_rect("cloth", rect, u0, 0.6)]
            K._add(np.array([grid[0, 0], grid[0, 1], grid[1, 1], grid[1, 0]]), [[0, 1, 2, 3]], [np.array(tile)], K.L("cloth"), None, 0.0, False)


def trousers(p, x, tint=None):
    p, x = np.asarray(p, np.float64), np.asarray(x, np.float64)
    n = np.cross(x, UP)
    for side in (1, -1):
        for leg in (0, 1):
            P = np.zeros((4, 4, 3))
            for j in range(4):
                t = 1 - j / 3
                for i in range(4):
                    u = i / 3
                    P[j, i] = p + x * (leg * 0.21 + u * 0.205 + (0.015 if leg else -0.015) * t) - UP * t * 0.92 + n * side * (0.012 + 0.035 * math.sin(u * math.pi))
            u0 = 0.5 * leg
            v = P if side > 0 else P[:, ::-1]
            faces, uvs = [], []
            for j in range(3):
                for i in range(3):
                    faces.append([j * 4 + i, j * 4 + i + 1, (j + 1) * 4 + i + 1, (j + 1) * 4 + i])
                    c = [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]
                    uvs.append(np.array([in_rect("cloth", "trousers", u0 + (a / 3 if side > 0 else 1 - a / 3) * 0.5, b / 3) for a, b in c]))
            K._add(v.reshape(-1, 3), faces, uvs, K.L("cloth"), tint, 0.0, True)


def puff(c, size, yaw=0.0, mat="linen", tint=None, rect=None, p=4.0, n=3, R=None, sag=0.0, lump=0.0):
    """A stuffed soft box: bags, bundles, bales, pillows. p: 2 a ball, 8 a box."""
    R = rot_z(yaw) if R is None else R
    h = np.asarray(size, np.float64) / 2
    c = np.asarray(c, np.float64)
    seed = rnd(0, 50)
    for ax in range(3):
        b, d = (ax + 1) % 3, (ax + 2) % 3
        for s in (-1, 1):
            P = np.zeros((n + 1, n + 1, 3))
            for j in range(n + 1):
                for i in range(n + 1):
                    q = np.zeros(3)
                    q[ax], q[b], q[d] = s, -1 + 2 * i / n, -1 + 2 * j / n
                    q = q / (np.abs(q) ** p).sum() ** (1 / p)
                    if lump:
                        q = q * (1 + lump * math.sin(q[0] * 5 + seed) * math.cos(q[1] * 4.3 + seed * 2) * math.sin(q[2] * 4.7 + seed * 3 + 1))
                    if sag:
                        q[:2] *= 1 + sag * (-q[2]) * 0.5
                    P[j, i] = q * h
            if s < 0:
                P = P[:, ::-1]
            # sides: z up in the picture; top and bottom as they come
            if ax != 2 and b == 2:  # rows/cols swapped so v is height
                P = P.transpose(1, 0, 2)[:, ::-1]
            W = P @ R.T + c
            if rect is not None:
                grid_mesh(W, mat, tint, rect)
            else:
                grid_mesh(W, mat, tint, uv=(2 * h[0 if ax != 0 else 1], 2 * h[2 if ax != 2 else 1]))


def knot(c, size, tint, rect=None, mat="linen"):
    """A sheet tied up by its corners with washing inside."""
    c = np.asarray(c, np.float64)
    s = np.asarray(size, np.float64)
    puff(c + UP * s[2] * 0.42, (s[0], s[1], s[2] * 0.84), rnd(0, 90), mat, tint, rect, p=2.6, n=3, sag=0.25, lump=0.10)
    top = c + UP * s[2] * 0.80
    a0 = rnd(0, 6)
    K.lathe(top, [(s[0] * 0.13, 0), (s[0] * 0.07, s[2] * 0.09), (s[0] * 0.09, s[2] * 0.14)], mat if rect is None else "linen", tint or grey(0.44), sides=6)
    for i in range(4):
        a = a0 + i * math.pi / 2
        d = np.array((math.cos(a), math.sin(a), 0))
        e = np.array((-math.sin(a), math.cos(a), 0))
        b = top + UP * s[2] * 0.10
        tip = b + d * s[0] * 0.26 + UP * s[2] * rnd(0.05, 0.16)
        K.quad(b - e * 0.03, b + e * 0.03, tip + e * s[0] * 0.05, tip - e * s[0] * 0.05, "linen" if rect else mat, tint or grey(0.44), double=True)


def crumple(c, w, d, h, yaw=0.0, mat="linen", tint=None, rect=None, n=6, seed=None):
    """A thrown sheet lying on whatever is under it: peaks and folds, dropping at the rim."""
    s = rnd(0, 60) if seed is None else seed
    R = rot_z(yaw)
    P = np.zeros((n, n, 3))
    for j in range(n):
        for i in range(n):
            u, v = 2 * i / (n - 1) - 1, 2 * j / (n - 1) - 1
            r = max(abs(u), abs(v))
            f = abs(math.sin(u * 3.1 + v * 2.2 + s)) * 0.5 + abs(math.sin(v * 4.3 - u * 1.7 + s * 1.7)) * 0.35 + 0.3
            P[j, i] = (u * w / 2 * (1 + 0.08 * math.sin(v * 5 + s)), v * d / 2 * (1 + 0.08 * math.sin(u * 5 + s)), h * f * (1 - r ** 3) - 0.02 * r)
    grid_mesh(P @ R.T + np.asarray(c, np.float64), mat, tint, rect, uv=(w, d))


WHITES = [grey(0.52), (0.52, 0.50, 0.45), (0.47, 0.45, 0.40), (0.50, 0.48, 0.42)]
COLOURS = [(0.40, 0.14, 0.12), (0.24, 0.30, 0.40), (0.26, 0.34, 0.28), (0.44, 0.36, 0.24), (0.42, 0.30, 0.32)]


def heap(c, w, d, h, n=5, colours=0.35, yaw=0.0):
    """Washing thrown in a cart: a bed and a few sheets over it. c = middle, at the rim."""
    c = np.asarray(c, np.float64)
    R = rot_z(yaw)
    crumple(c - UP * h * 0.4, w, d, h * 0.8, yaw, tint=pick(WHITES), n=5)
    for _ in range(n):
        q = R @ np.array((rnd(-0.28, 0.28) * w, rnd(-0.28, 0.28) * d, 0))
        s = rnd(0.45, 0.7)
        k = rnd(0, 1)
        if k < colours * 0.4:
            crumple(c + q - UP * h * 0.15, w * s, d * s * 1.1, h * rnd(0.7, 1.0), yaw + rnd(-35, 35), "cloth", rect=pick(["floral_a", "floral_b", "gingham", "damask"]))
        else:
            crumple(c + q - UP * h * 0.15, w * s, d * s * 1.1, h * rnd(0.7, 1.0), yaw + rnd(-35, 35), tint=pick(COLOURS) if k < colours else pick(WHITES))


def nylon_bag(c, size=(0.62, 0.36, 0.5), yaw=0.0):
    """The red-white-blue bag. c = middle of its base."""
    c = np.asarray(c, np.float64)
    puff(c + UP * size[2] / 2, size, yaw, "cloth", rect="rwb", p=5.0, n=3, lump=0.05)
    R = rot_z(yaw)
    for s in (-1, 1):
        P = [c + R @ np.array((a * size[0] * 0.2, s * size[1] * 0.12, size[2] * z)) for a, z in ((-1, 0.98), (-0.8, 1.16), (0.8, 1.16), (1, 0.98))]
        K.tube(P, 0.010, "plastic", (0.34, 0.06, 0.05), sides=4)
    K.tube([c + R @ np.array((a * size[0] * 0.42, 0, size[2] * 1.0)) for a in (-1, 0, 1)], 0.006, "plastic", grey(0.06), sides=3)


def folded(c, w, d, h, yaw=0.0, rect=None):
    """A squared-off stack of folded linen. c = middle of its base."""
    c = np.asarray(c, np.float64) + UP * h / 2
    rect = rect or pick(["stack_white", "stack_white", "stack_mixed", "stack_towel"])
    with K.atlas("cloth", rect):
        K.box(c, (w, d, h), "cloth", None, yaw=yaw, faces=["-x", "+x", "-y", "+y"])
    with K.atlas("cloth", "plain"):
        K.box(c, (w * 0.99, d * 0.99, h * 1.01), "cloth", None, yaw=yaw, faces=["+z"])


def parcel(c, w, d, h, yaw=0.0, front="-y"):
    """Brown paper and string, a ticket on the front. c = middle of its base."""
    c = np.asarray(c, np.float64) + UP * h / 2
    with K.atlas("cloth", pick(["parcel_a", "parcel_b", "parcel_c"])):
        K.box(c, (w, d, h), "cloth", None, yaw=yaw, faces=[front, "+z"])
    K.box(c, (w, d, h), "cardboard", grey(rnd(0.38, 0.5)), yaw=yaw, faces=[f for f in ("-x", "+x") if f != front])


# ====================================================================== second-hand furniture

_LOADED = {}
_WHERE = {}


def place(name, pos, yaw=0.0, s=1.0, R=None, tint=None):
    """A scanned model standing on pos, turned by yaw."""
    if name not in _LOADED:
        z = np.load(os.path.join(MODELS, name + ".npz"))
        v, t, uv = z["v"], z["t"], z["uv"].astype(np.float64)
        uv = uv - np.floor(uv.min(1, keepdims=True) + 1e-3)
        _LOADED[name] = v, t, np.clip(uv, 0.002, 0.998)
        _WHERE[name] = next(m for m in ("scans_a", "scans_b", "scans_c") if name in K.layers[m]["rects"])
    v, t, uv = _LOADED[name]
    mat = _WHERE[name]
    u0, v0, u1, v1 = K.rect(mat, name)
    R = rot_z(yaw) if R is None else R
    s = np.asarray(s, np.float64) * np.ones(3)
    q = np.stack([u0 + uv[..., 0] * (u1 - u0), 1.0 - (v1 - uv[..., 1] * (v1 - v0))], -1)
    K._add((v * s) @ R.T + np.asarray(pos, np.float64), [list(f) for f in t], list(q), K.L(mat), tint, 0.0, True)


# ====================================================================== lines and pipes

def wire(p0, p1, sag=0.12, r=0.006, n=7, mat="plastic", tint=(0.1, 0.1, 0.1), sides=3):
    p0, p1 = np.asarray(p0, np.float64), np.asarray(p1, np.float64)
    t = np.linspace(0, 1, n)
    P = p0 + np.outer(t, p1 - p0) - np.outer(4 * sag * t * (1 - t), UP)
    K.tube(P, r, mat, tint, sides=sides)
    return P


def pipe(pts, r, mat="galv", tint=None, sides=8, flange=2.4):
    """A run of pipe with a collar every `flange` metres and at each bend."""
    pts = [np.asarray(p, np.float64) for p in pts]
    for a, b in zip(pts, pts[1:]):
        K.cyl(a, b, r, mat, tint, sides=sides, caps=False)
        L = np.linalg.norm(b - a)
        d = (b - a) / L
        for q in list(np.arange(flange * 0.5, L - 0.1, flange)) + [r, L - r]:
            K.cyl(a + d * (q - 0.025), a + d * (q + 0.025), r * 1.35, mat, shade(tint or grey(0.5), 0.75), sides=sides)


def valve(c, n, r=0.11, tint=(0.46, 0.07, 0.05)):
    """A red handwheel on a stem, facing n."""
    c, n = np.asarray(c, np.float64), np.asarray(n, np.float64)
    B = basis_from_dir(n)
    K.cyl(c - n * 0.1, c, 0.014, "galv", grey(0.4), sides=5)
    a = np.linspace(0, math.tau, 11)[:-1]
    K.tube([c + B @ np.array((math.cos(t) * r, math.sin(t) * r, 0)) for t in a], 0.013, "paint_metal", tint, sides=4, closed=True)
    for t in (0, math.pi / 2):
        e = B @ np.array((math.cos(t) * r, math.sin(t) * r, 0))
        K.cyl(c - e, c + e, 0.008, "paint_metal", tint, sides=4, caps=False)


def dial(f, a, z, r, out=0.0, sides=18):
    """A round face with the shop clock's numbers (gauges borrow it: from two metres nobody can tell)."""
    q = f.at(a, z, out)
    ts = np.linspace(0, math.tau, sides + 1)[:-1]
    ring = np.array([q + f.x * math.cos(t) * r + UP * math.sin(t) * r for t in ts])
    uv = np.array([in_rect("signs", "clock", 0.5 + 0.47 * math.cos(t), 0.5 + 0.47 * math.sin(t)) for t in ts])
    K._add(ring, [list(range(sides))], [uv], K.L("signs"), grey(0.46), 0.0, False)


def gauge(f, a, z, r=0.09, out=0.0):
    f.turn(a, z, [(r, 0), (r, 0.05), (r * 0.86, 0.05)], "galv", grey(0.36), out=out, sides=12)
    dial(f, a, z, r * 0.88, out + 0.045, 12)
