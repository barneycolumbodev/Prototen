"""Deep Water's furniture, boats, machines and party wreckage, set down where the layout wants them. Each
function puts one thing at a spot (pos = where it stands, yaw = degrees, 0 faces south) with its colliders.
The things themselves are modelled in Blender: furniture.py, machines.py, garden_.py on bkit.py."""
import math

import numpy as np

from ikit import rot_x, rot_y, rot_z
import furniture as fu
import garden_ as ga
import machines as ma

WHITE = (0.5, 0.5, 0.5)
CREAM = (0.52, 0.50, 0.45)
TEAK = (0.5, 0.44, 0.38)
DARK = (0.34, 0.28, 0.25)
GOLD = (0.62, 0.52, 0.30)
BLACK = (0.10, 0.10, 0.11)
STEEL = (0.42, 0.43, 0.45)
RED = (0.52, 0.10, 0.08)
AQUA = (0.10, 0.42, 0.44)
NAVY = (0.09, 0.16, 0.28)
LINEN = (0.86, 0.83, 0.76)
GREENG = (0.10, 0.22, 0.14)


class At:
    """A local frame on the kit: builds in metres around `pos`, turned by yaw."""

    def __init__(self, k, pos, yaw=0.0, detail=True, lm=None):
        self.k, self.pos, self.yaw, self.R = k, np.asarray(pos, float), yaw, rot_z(yaw)
        self.kind = "detail" if detail else "main"
        self.lm = lm if lm is not None else (0.6 if detail else 0.8)
        self.tumbled = False  # lying about: every side shows

    def __enter__(self):
        self.keep = (self.k.kind, self.k.lm)
        self.k.kind, self.k.lm = self.kind, self.lm
        return self

    def __exit__(self, *a):
        self.k.kind, self.k.lm = self.keep

    def w(self, p):
        return self.pos + self.R @ np.asarray(p, float)

    def b(self, c, s, mat, tint=WHITE, e=0.012, yaw=0.0, tilt=0.0, roll=0.0, emit=0.0, uv=1.0, bottom=False, rect=None):
        R = self.R @ rot_z(yaw) @ rot_x(tilt) @ rot_y(roll)
        if rect:
            with self.k.atlas("atlas", rect):
                self.k.box(self.w(c), s, "atlas", tint, R=R, emit=emit, faces=["+z", "-y", "+y", "-x", "+x"])
            return
        if e > 0:
            self.k.bevel(self.w(c), s, mat, tint, R=R, b=e, uv_scale=uv, emit=emit, bottom=bottom or self.tumbled or abs(tilt) > 1 or abs(roll) > 1)
        else:
            f = ["+z", "-y", "+y", "-x", "+x"] + (["-z"] if bottom or self.tumbled or abs(tilt) > 1 or abs(roll) > 1 else [])
            self.k.box(self.w(c), s, mat, tint, R=R, faces=f, uv_scale=uv, emit=emit)

    def c(self, p0, p1, r, mat, tint=WHITE, sides=10, r1=None, caps=True, emit=0.0):
        self.k.cyl(self.w(p0), self.w(p1), r, mat, tint, sides=sides, r1=r1, caps=caps, emit=emit)

    def l(self, c, prof, mat, tint=WHITE, sides=12, emit=0.0, R=None):
        self.k.lathe(self.w(c), prof, mat, tint, sides=sides, emit=emit, R=self.R if R is None else self.R @ R)

    def t(self, pts, r, mat, tint=WHITE, sides=5):
        self.k.tube([self.w(p) for p in pts], r, mat, tint, sides=sides)

    def q(self, a, b, c, d, mat, tint=WHITE, rect=None, emit=0.0, double=False):
        self.k.quad(self.w(a), self.w(b), self.w(c), self.w(d), mat, tint, emit, rect=rect, double=double)

    def pic(self, c, w, h, rect, tint=WHITE, emit=0.0, frame=0.03, fmat="darkwood", ftint=DARK, depth=0.03):
        """A picture facing local -y."""
        x, y, z = c
        if frame:
            self.b((x, y + depth / 2, z), (w + 2 * frame, depth, h + 2 * frame), fmat, ftint, e=0.006)
        f = y - 0.004
        self.q((x - w / 2, f, z - h / 2), (x + w / 2, f, z - h / 2), (x + w / 2, f, z + h / 2), (x - w / 2, f, z + h / 2), "atlas", tint, rect, emit)

    def flat(self, c, w, d, rect, tint=WHITE, emit=0.0):
        """A sheet lying face up."""
        x, y, z = c
        self.q((x - w / 2, y - d / 2, z), (x + w / 2, y - d / 2, z), (x + w / 2, y + d / 2, z), (x - w / 2, y + d / 2, z), "atlas", tint, rect, emit)

    def put(self, model, at=(0, 0, 0), R=None, scale=1.0, tints=None, yaw=0.0):
        """A Blender model, in this frame."""
        T = self.R @ rot_z(yaw)
        model.place(self.w(at), T if R is None else T @ R, scale, tints, self.k)

    def col(self, c, s, surface, yaw=0.0):
        self.k.col(self.w(c), s, surface, self.yaw + yaw)


# ====================================================================== indoors

def sofa(k, pos, yaw, w=2.4, tint=LINEN, back=True):
    with At(k, pos, yaw) as a:
        a.put(fu.sofa(k, w, tuple(tint), back))
        a.col((0, 0.05, 0.36), (w, 0.9, 0.72), "cardboard")


def armchair(k, pos, yaw, tint=LINEN):
    sofa(k, pos, yaw, 0.95, tint)


def table(k, pos, yaw, w, d, h, mat="darkwood", tint=TEAK, leg=0.07, surface="wood", top=0.05):
    with At(k, pos, yaw) as a:
        a.put(fu.table(k, w, d, h, mat, tuple(tint), leg, top))
        a.col((0, 0, h / 2), (w, d, h), surface)


def chair(k, pos, yaw, tint=TEAK, seat=RED, fallen=False):
    with At(k, pos, yaw) as a:
        # on its back: the crest rail and the hind legs on the floor
        a.put(fu.chair(k, tuple(tint), tuple(seat)), (0, 0, 0.29) if fallen else (0, 0, 0), rot_x(-86) if fallen else None)


def stool(k, pos, h=0.74, tint=GOLD, seat=AQUA):
    with At(k, pos) as a:
        a.put(fu.stool(k, h, tuple(tint), tuple(seat)))


def bed(k, pos, yaw, tint=LINEN, throw=NAVY, w=2.0, canopy=True):
    with At(k, pos, yaw) as a:
        a.put(fu.bed(k, tuple(tint), tuple(throw), w, canopy))
        a.col((0, 0, 0.29), (w + 0.1, 2.24, 0.58), "cardboard")
        a.col((0, 1.13, 0.7), (w + 0.3, 0.09, 1.4), "wood")


def shelf(k, pos, yaw, w=2.0, h=2.2, rows=5, what="books", d=0.34, tint=TEAK):
    with At(k, pos, yaw) as a:
        a.put(fu.shelf(k, w, h, rows, what, d, tuple(tint), int(abs(pos[0] * 7 + pos[1] * 13)) % 4))
        a.col((0, 0, h / 2), (w, d + 0.03, h), "wood")


def desk(k, pos, yaw, w=2.2, clutter=True):
    with At(k, pos, yaw) as a:
        a.put(fu.desk(k, w))
        if clutter:
            a.put(fu.laptop(k), (0.1, 0.02, 0.788), yaw=180)
            a.put(fu.papers(k), (-0.62, 0.10, 0.788))
            a.put(fu.cash(k), (0.72, 0.1, 0.788), yaw=12)
            a.put(fu.desklamp(k), (-0.95, -0.25, 0.785), yaw=18)
        a.col((0, 0, 0.39), (w, 0.95, 0.78), "wood")


def rug(k, x, y, z, w, d, yaw=0.0, rect="rug"):
    with At(k, (x, y, z), yaw, lm=0.9) as a:
        a.put(fu.rug(k, w, d, rect))


def lamp(k, pos, h=1.6, light=None, emit=2.6):
    with At(k, pos) as a:
        a.put(fu.lamp(k, h, emit))
    if light:
        light(np.asarray(pos, float) + [0, 0, h - 0.12], (1.0, 0.78, 0.52), 34, rng=6.5)


def pendant(k, pos, z_top, r=0.3, tint=(0.52, 0.40, 0.26), light=None, power=60, emit=2.4, h=0.34):
    p = np.asarray(pos, float)
    with At(k, p) as a:
        a.c((0, 0, h), (0, 0, z_top - p[2]), 0.012, "brass", GOLD, sides=5, caps=False)
        a.put(fu.pendant(k, r, h, tuple(tint), emit, tint[0] > 2.5 * tint[1]))
        a.put(fu.rose(k), (0, 0, z_top - p[2]))
    if light:
        light(p + [0, 0, h * 0.4], (1.0, 0.8, 0.56), power, rng=8.0)


def counter(k, pos, yaw, w, d=0.65, h=1.08, top="marble", body="rosewood", tint=WHITE, surface="wood"):
    with At(k, pos, yaw, detail=False) as a:
        a.put(fu.counter(k, w, d, h, top, body, tuple(tint)))
        a.col((0, 0, h / 2), (w, d, h), surface)


def bottles(k, pos, yaw, n, spread, rng, fallen=0.2):
    with At(k, pos, yaw) as a:
        for i in range(n):
            x, y = rng.uniform(-spread, spread), rng.uniform(-0.18, 0.18)
            m = fu.bottle(k, int(rng.integers(4)))
            if rng.random() < fallen:
                q = rng.uniform(0, 6.28)
                a.put(m, (x, y, 0.042), rot_z(math.degrees(q)) @ rot_y(90))
            else:
                a.put(m, (x, y, 0), yaw=(x * 977) % 360)
            # a glass by every other bottle
            if i % 2:
                a.put(fu.glassware(k, 0 if i % 4 == 1 else 1), (x + 0.07, y - 0.09, 0))


def piano(k, pos, yaw):
    """A concert grand, lid up."""
    with At(k, pos, yaw, detail=False) as a:
        a.put(fu.piano(k))
        a.col((0, -0.1, 0.5), (1.5, 1.9, 1.0), "wood")


# ====================================================================== the party

def lounger(k, pos, yaw, towel=True, up=28):
    with At(k, pos, yaw) as a:
        a.put(fu.lounger(k, up, towel, LINEN))
        a.col((0, 0, 0.2), (0.7, 1.9, 0.4), "wood")


def parasol(k, pos, r=1.6, h=2.5, tint=LINEN, tint2=AQUA, lean=0.0):
    with At(k, pos, 0.0) as a:
        a.R = a.R @ rot_x(lean)
        a.put(fu.parasol(k, r, h, tuple(tint), tuple(tint2)))
        a.col((0, 0, h / 2), (0.1, 0.1, h), "steel_post")


def speaker(k, pos, yaw, h=1.5):
    with At(k, pos, yaw) as a:
        a.put(fu.speaker(k, h))
        a.col((0, 0, h / 2), (0.6, 0.55, h), "wood")


def dj(k, pos, yaw):
    with At(k, pos, yaw) as a:
        a.put(fu.dj(k))
        a.col((0, 0, 0.55), (2.4, 0.8, 1.1), "wood")
    for s in (-1, 1):
        p = np.asarray(pos, float) + rot_z(yaw) @ np.array([s * 1.75, 0.1, 0])
        speaker(k, p, yaw, 1.7)


def balloons(k, pos, rng, n=6, z=(0.12, 0.3)):
    with At(k, pos) as a:
        for _ in range(n):
            x, y = rng.uniform(-1.4, 1.4), rng.uniform(-1.4, 1.4)
            m = fu.balloon(k, int(rng.integers(4)))
            r = rng.uniform(0.11, 0.16)
            a.put(m, (x, y, 0.01 + r * 0.9), rot_z(x * 400) @ rot_x(60 + y * 50), r)


def planter(k, pos, r=0.42, h=0.62, tint=WHITE, mat="stucco"):
    with At(k, pos, 0, lm=0.7) as a:
        a.put(fu.planter(k, r, h, tuple(tint), mat))
        a.k.col(a.w((0, 0, h / 2)), (r * 1.8, r * 1.8, h), "concrete", shape="cyl")


def bucket(k, pos):
    with At(k, pos) as a:
        a.put(fu.bucket(k))


# ====================================================================== boats and machines

def speedboat(k, pos, yaw):
    """浪子 (Lang Zi): the 10.6 m go-fast that brought them, moored on the pier. +y is the bow."""
    with At(k, pos, yaw, detail=False, lm=0.75) as a:
        a.put(ma.speedboat(k))
        a.col((0, -2.1, 0.38), (2.8, 5.9, 0.34), "wood")
        # the rail on the pier side is open where the gangplank comes aboard
        a.col((1.42, -2.1, 0.62), (0.14, 5.9, 0.7), "thin_metal")
        a.col((-1.42, -3.85, 0.62), (0.14, 2.3, 0.7), "thin_metal")
        a.col((-1.42, 0.0, 0.62), (0.14, 1.8, 0.7), "thin_metal")
        a.col((0, 2.6, 0.7), (2.0, 3.4, 0.9), "thin_metal")
        a.col((0, 4.6, 0.95), (0.9, 1.4, 0.6), "thin_metal")
        a.col((0, -5.0, 0.7), (2.6, 0.2, 0.9), "thin_metal")
        a.col((0, -3.05, 0.95), (2.3, 0.7, 0.9), "cardboard")
        a.col((0, -4.1, 0.75), (2.4, 1.5, 0.36), "cardboard")
        a.col((0, -0.5, 0.95), (2.0, 0.8, 0.9), "cardboard")


def dinghy(k, pos, yaw):
    """A rubber boat run up the sand."""
    with At(k, pos, yaw, lm=0.7) as a:
        a.put(ma.dinghy(k))
        a.col((0, 0, 0.3), (2.0, 4.4, 0.6), "cardboard")


def jetski(k, pos, yaw, tint=(0.10, 0.36, 0.46)):
    with At(k, pos, yaw) as a:
        a.put(ma.jetski(k, tuple(tint)))
        a.col((0, 0, 0.5), (1.0, 2.7, 1.0), "thin_metal")


def helicopter(k, pos, yaw):
    """A light five-seat helicopter on skids, doors shut, rotor tied. +y is the nose."""
    with At(k, pos, yaw, detail=False, lm=0.8) as a:
        a.put(ma.helicopter(k))
        a.col((0, 0.35, 1.35), (1.55, 3.4, 1.7), "thin_metal")
        a.col((0, -3.6, 2.0), (0.4, 4.2, 0.5), "thin_metal")
        for s in (-1, 1):
            a.col((s * 0.98, 0.2, 0.2), (0.12, 3.6, 0.4), "steel_post")


def golf_cart(k, pos, yaw):
    with At(k, pos, yaw) as a:
        a.put(ma.golf_cart(k))
        a.col((0, 0, 0.5), (1.2, 2.3, 1.0), "thin_metal")


def container(k, pos, yaw, tint, open_ends=False, L=6.0):
    with At(k, pos, yaw, detail=False, lm=0.8) as a:
        W, Hh = 2.44, 2.6
        a.put(ma.container(k, tuple(tint), open_ends, L))
        for s in (-1, 1):
            a.col((s * (W / 2 - 0.03), 0, Hh / 2), (0.07, L, Hh), "sheet_metal")
        for sy in (-1, 1):
            if not open_ends:
                a.col((0, sy * (L / 2 - 0.04), Hh / 2), (W, 0.07, Hh), "sheet_metal")
        a.col((0, 0, Hh - 0.04), (W, L, 0.08), "sheet_metal")
        a.col((0, 0, 0.06), (W, L, 0.12), "wood")


def tank(k, pos, r=1.5, h=2.8, tint=(0.46, 0.48, 0.5)):
    with At(k, pos, 0, detail=False, lm=0.7) as a:
        a.put(ma.tank(k, r, h, tuple(tint)))
        a.k.col(a.w((0, 0, h / 2)), (2 * r, 2 * r, h), "sheet_metal", shape="cyl")


def drum(k, pos, tint=(0.10, 0.24, 0.42), surface="sheet_metal"):
    with At(k, pos) as a:
        a.put(ma.drum(k, tuple(tint)), yaw=(pos[0] * 311) % 360)
        a.k.col(a.w((0, 0, 0.45)), (0.6, 0.6, 0.9), surface, shape="cyl")


def crate(k, pos, yaw, s=(0.9, 0.9, 0.8)):
    with At(k, pos, yaw) as a:
        a.put(ma.crate(k, tuple(s)))
        a.col((0, 0, s[2] / 2), s, "crate")


def generator(k, pos, yaw):
    with At(k, pos, yaw, detail=False) as a:
        a.put(ma.generator(k))
        a.col((0, 0, 0.7), (1.4, 2.9, 1.4), "sheet_metal")


# ====================================================================== the garden

def crane(k, pos, yaw, s=1.0):
    """A gilded crane, neck up, on one leg: four stand guard at the Pavilion's corners."""
    with At(k, pos, yaw, detail=False, lm=0.8) as a:
        a.put(ga.crane(k), scale=s)


def hedge(k, x0, y0, x1, y1, z, h=1.35, tint=(0.5, 0.5, 0.5)):
    """A clipped hedge: a man crouched behind it is gone, and it stops nothing but leaves."""
    cx, cy, sx, sy = (x0 + x1) / 2, (y0 + y1) / 2, x1 - x0, y1 - y0
    keep = (k.kind, k.lm)
    k.kind, k.lm = "main", 0.8
    V, F, T = ga.hedge(k, cx, cy, sx, sy, z - 0.3, h + 0.3, tint)
    U = []
    for f in F:
        q = V[f]
        n = np.abs(np.cross(q[1] - q[0], q[2] - q[0]))
        U.append(q[:, [1, 2]] if n[0] > max(n[1], n[2]) else (q[:, [0, 2]] if n[1] > n[2] else q[:, [0, 1]]))
    k.raw(V, F, U, "hedge", vtint=T.astype(np.float32), tint=tint, smooth=True)
    # sprigs the shears missed, along the shoulders
    r = np.random.default_rng(int(abs(cx * 31 + cy * 17)) + 5)
    k.lm = keep[1]
    for _ in range(int((sx + sy) * 2 * 2.6)):
        t = r.uniform(0, 2 * (sx + sy))
        if t < 2 * sx:
            p = np.array([x0 + t % sx, y0 if t < sx else y1, 0.0])
            o = np.array([0, -1.0 if t < sx else 1.0, 0])
        else:
            p = np.array([x0 if t < 2 * sx + sy else x1, y0 + (t - 2 * sx) % sy, 0.0])
            o = np.array([-1.0 if t < 2 * sx + sy else 1.0, 0, 0])
        up = r.random() < 0.55
        p[2] = z + h - 0.05 if up else z + r.uniform(0.15, h - 0.2)
        d = o * (0.35 if up else 1.0) + np.array([0, 0, 1.0 if up else 0.45]) + r.uniform(-0.25, 0.25, 3)
        k.card(p - o * (0.10 if up else 0.03), np.cross(d, o + r.uniform(-0.4, 0.4, 3)), d, r.uniform(0.22, 0.34), r.uniform(0.16, 0.26), "foliage_b", "blob", tint=tuple(np.array([0.36, 0.46, 0.34]) * r.uniform(0.8, 1.2)), wind=(0.0, 0.05), flip=r.random() < 0.5, kind="foliage")
    k.kind, k.lm = keep
    k.col((cx, cy, z + h / 2 - 0.15), (sx, sy, h + 0.3), "cardboard")


def lantern(k, pos, h=0.72, light=None):
    with At(k, pos) as a:
        a.put(ga.lantern(k, h))
        a.k.col(a.w((0, 0, h / 2)), (0.36, 0.36, h + 0.2), "concrete")


def boulder(k, pos, r, rng, squash=0.72, sink=0.3, surface="concrete", lm=0.6, segs=None):
    """A granite boulder out of the six in garden_.py. Its height, and so its colliders (two crossed boxes
    and a cylinder), are those of the plain rounded one the layout was drawn with."""
    nu, nv = segs or ((14, 9) if r > 1.2 else (10, 6))
    P = np.asarray(pos, float)
    ax = rng.uniform(0.8, 1.2, 3) * [1, 1, squash]
    yaw = rng.uniform(0, 360)
    R = rot_z(yaw) @ rot_x(rng.uniform(-14, 14))
    ph = rng.uniform(0, 6.28, 6)
    V = []
    for i in range(nv + 1):
        th = math.pi * i / nv
        for j in range(nu + 1):
            f = 2 * math.pi * (j % nu) / nu
            d = np.array([math.sin(th) * math.cos(f), math.sin(th) * math.sin(f), math.cos(th)])
            s = 1 + 0.12 * math.sin(3 * d[0] + ph[0]) * math.sin(3 * d[1] + ph[1]) + 0.06 * math.sin(4 * d[2] + 3 * d[0] + ph[2]) + 0.03 * math.sin(6 * d[1] + ph[3])
            sq = np.sign(d) * np.abs(d) ** 0.86
            V.append(R @ (sq * ax * s * r) + P + [0, 0, r * squash * (1 - 2 * sink) + 0.0])
    top = np.array(V)[:, 2].max()
    t = rng.uniform(0.86, 1.1)
    p = ga.stone(k, int(ph[0] * 7) % 6, r > 0.9).parts[0]
    # as wide as the plain one, and exactly as high
    Q = (p["V"] * ax * r * 1.14) @ R.T
    N = p["N"] / ax @ R.T
    N /= np.linalg.norm(N, axis=1, keepdims=True)
    Q += P + [0, 0, top - P[2] - Q[:, 2].max()]
    keep = (k.kind, k.lm)
    k.kind, k.lm = "main", lm
    F = [f for f in p["F"] if Q[f][:, 2].max() > P[2] - 0.45]
    U = []
    for f in F:  # stone has no poles: each face takes the grain from the side it looks at
        n = np.abs(np.cross(Q[f[1]] - Q[f[0]], Q[f[2]] - Q[f[0]]))
        q = Q[f] / 4.0
        U.append(q[:, [0, 1]] if n[2] > 0.8 * math.hypot(n[0], n[1]) else (q[:, [1, 2]] if n[0] > n[1] else q[:, [0, 2]]))
    # weathered: paler where the sun and rain get at it, damp and dark at the foot, lichen on the shoulders
    up = np.clip(N[:, 2], 0, 1)[:, None]
    foot = np.clip((Q[:, 2:] - P[2]) / max(0.5, 0.4 * r), 0, 1)
    c = np.array([0.5, 0.485, 0.46]) * t * (0.82 + 0.26 * up) * (0.68 + 0.32 * foot) * p["occ"][:, None]
    k.raw(Q, F, U, "granite", vtint=c.astype(np.float32), vnorm=N, tint=(0.5 * t, 0.49 * t, 0.475 * t), smooth=True)
    k.kind, k.lm = keep
    if surface:
        z0 = P[2] - 0.5
        k.col((P[0], P[1], (z0 + top * 1.0) / 2 - 0.06 * r), (2 * r * 0.8, 2 * r * 0.8, max(0.3, top - z0 - 0.12 * r)), surface, shape="cyl")
    return top
