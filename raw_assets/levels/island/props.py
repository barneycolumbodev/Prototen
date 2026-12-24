"""Deep Water's furniture, boats, machines and party wreckage. Each function builds one
thing at a spot (pos = where it stands, yaw = degrees, 0 faces south) with its colliders."""
import math

import numpy as np

from ikit import rot_x, rot_y, rot_z
from envkit import basis_from_dir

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

    def col(self, c, s, surface, yaw=0.0):
        self.k.col(self.w(c), s, surface, self.yaw + yaw)


# ====================================================================== indoors

def sofa(k, pos, yaw, w=2.4, tint=LINEN, back=True):
    with At(k, pos, yaw) as a:
        a.b((0, 0, 0.16), (w, 0.92, 0.2), "darkwood", DARK)
        n = max(1, round(w / 0.85))
        for i in range(n):
            x = -w / 2 + 0.14 + (w - 0.28) * (i + 0.5) / n
            a.b((x, -0.06, 0.37), ((w - 0.3) / n - 0.02, 0.74, 0.22), "canvas", tint, e=0.05)
            if back:
                a.b((x, 0.30, 0.62), ((w - 0.3) / n - 0.03, 0.2, 0.46), "canvas", tint, e=0.05, tilt=-9)
        if back:
            a.b((0, 0.41, 0.48), (w, 0.12, 0.62), "canvas", tint, e=0.03)
        for s in (-1, 1):
            a.b((s * (w / 2 - 0.07), 0, 0.42), (0.14, 0.92, 0.42), "canvas", tint, e=0.04)
        a.col((0, 0.05, 0.36), (w, 0.9, 0.72), "cardboard")


def armchair(k, pos, yaw, tint=LINEN):
    sofa(k, pos, yaw, 0.95, tint)


def table(k, pos, yaw, w, d, h, mat="darkwood", tint=TEAK, leg=0.07, surface="wood", top=0.05):
    with At(k, pos, yaw) as a:
        a.b((0, 0, h - top / 2), (w, d, top), mat, tint, bottom=True)
        for sx in (-1, 1):
            for sy in (-1, 1):
                a.b((sx * (w / 2 - leg), sy * (d / 2 - leg), (h - top) / 2), (leg, leg, h - top), mat, tint, e=0)
        a.col((0, 0, h / 2), (w, d, h), surface)


def chair(k, pos, yaw, tint=TEAK, seat=RED, fallen=False):
    with At(k, pos, yaw) as a:
        if fallen:
            a.R = a.R @ rot_x(-88)
            a.pos = a.pos + [0, 0, 0.24]
            a.tumbled = True
        a.b((0, 0, 0.44), (0.46, 0.46, 0.06), "darkwood", tint)
        a.b((0, 0, 0.49), (0.4, 0.4, 0.05), "canvas", seat, e=0.02)
        for sx in (-1, 1):
            for sy in (-1, 1):
                a.b((sx * 0.2, sy * 0.2, 0.21), (0.045, 0.045, 0.42), "darkwood", tint, e=0)
            a.b((sx * 0.2, 0.21, 0.76), (0.045, 0.045, 0.64), "darkwood", tint, e=0)
        a.b((0, 0.21, 1.03), (0.5, 0.05, 0.1), "darkwood", tint)
        a.b((0, 0.21, 0.78), (0.16, 0.02, 0.44), "darkwood", tint, e=0)


def stool(k, pos, h=0.74, tint=GOLD, seat=AQUA):
    with At(k, pos) as a:
        a.l((0, 0, 0), [(0.2, 0), (0.2, 0.02), (0.03, 0.05), (0.03, h - 0.09)], "brass", tint, sides=9)
        a.l((0, 0, h - 0.09), [(0.17, 0), (0.19, 0.03), (0.19, 0.07), (0.15, 0.1)], "canvas", seat, sides=10)


def bed(k, pos, yaw, tint=LINEN, throw=NAVY, w=2.0, canopy=True):
    with At(k, pos, yaw) as a:
        a.b((0, 0, 0.17), (w + 0.14, 2.24, 0.3), "darkwood", TEAK)
        a.b((0, -0.02, 0.44), (w, 2.1, 0.26), "canvas", tint, e=0.06)
        a.b((0, -0.62, 0.575), (w + 0.04, 0.72, 0.03), "canvas", throw, e=0.012)
        for s in (-1, 1):
            a.b((s * w * 0.24, 0.78, 0.64), (w * 0.42, 0.44, 0.15), "canvas", LINEN, e=0.06, tilt=14)
        a.b((0, 1.13, 0.75), (w + 0.3, 0.09, 1.3), "darkwood", TEAK)
        if canopy:
            for sx in (-1, 1):
                for sy in (-1, 1):
                    a.b((sx * (w / 2 + 0.05), sy * 1.08, 1.2), (0.07, 0.07, 2.1), "darkwood", TEAK, e=0)
            for sx in (-1, 1):
                a.b((sx * (w / 2 + 0.05), 0, 2.24), (0.07, 2.2, 0.07), "darkwood", TEAK, e=0, bottom=True)
            for sy in (-1, 1):
                a.b((0, sy * 1.08, 2.24), (w + 0.1, 0.07, 0.07), "darkwood", TEAK, e=0, bottom=True)
        a.col((0, 0, 0.29), (w + 0.1, 2.24, 0.58), "cardboard")
        a.col((0, 1.13, 0.7), (w + 0.3, 0.09, 1.4), "wood")


def shelf(k, pos, yaw, w=2.0, h=2.2, rows=5, what="books", d=0.34, tint=TEAK):
    with At(k, pos, yaw) as a:
        a.b((0, d / 2, h / 2), (w, 0.03, h), "darkwood", DARK, e=0)
        for s in (-1, 1):
            a.b((s * (w / 2 - 0.02), 0, h / 2), (0.04, d, h), "darkwood", tint, e=0)
        for i in range(rows + 1):
            a.b((0, 0, 0.05 + (h - 0.08) * i / rows), (w, d, 0.035), "darkwood", tint, e=0, bottom=True)
        step = (h - 0.08) / rows
        for i in range(rows):
            z = 0.07 + step * i
            u0, v0, u1, v1 = k.rect("atlas", what)
            m = max(1, round((w - 0.1) / (step * 0.8 * 3)))
            for j in range(m):
                x0, x1 = -w / 2 + 0.05 + (w - 0.1) * j / m, -w / 2 + 0.05 + (w - 0.1) * (j + 1) / m
                a.q((x0, -0.02, z), (x1, -0.02, z), (x1, -0.02, z + step * 0.8), (x0, -0.02, z + step * 0.8), "atlas", WHITE, what)
        a.col((0, 0, h / 2), (w, d + 0.03, h), "wood")


def desk(k, pos, yaw, w=2.2, clutter=True):
    with At(k, pos, yaw) as a:
        a.b((0, 0, 0.75), (w, 0.95, 0.07), "rosewood", WHITE, e=0.02, bottom=True)
        for s in (-1, 1):
            a.b((s * (w / 2 - 0.28), 0, 0.36), (0.5, 0.85, 0.71), "rosewood", (0.42, 0.42, 0.42))
        a.b((0, -0.38, 0.45), (w - 1.0, 0.04, 0.5), "rosewood", (0.42, 0.42, 0.42), e=0)
        if clutter:
            a.b((0.1, 0.05, 0.8), (0.34, 0.24, 0.02), "plastic", BLACK, e=0)
            a.b((0.1, -0.09, 0.92), (0.34, 0.015, 0.23), "plastic", BLACK, e=0, tilt=12)
            a.q((0.27, -0.06, 0.82), (-0.07, -0.06, 0.82), (-0.07, -0.106, 1.03), (0.27, -0.106, 1.03), "atlas", WHITE, "laptop", 1.4)
            a.flat((-0.55, 0.05, 0.79), 0.42, 0.32, "ledger")
            a.flat((-0.75, 0.22, 0.793), 0.4, 0.3, "ledger")
            a.b((0.75, 0.1, 0.83), (0.36, 0.26, 0.1), "atlas", rect="cash")
            a.l((-0.95, -0.25, 0.785), [(0.09, 0), (0.09, 0.02), (0.015, 0.04), (0.015, 0.32), (0.13, 0.34), (0.08, 0.48)], "brass", GOLD, sides=9)
        a.col((0, 0, 0.39), (w, 0.95, 0.78), "wood")


def rug(k, x, y, z, w, d, yaw=0.0, rect="rug"):
    with At(k, (x, y, z), yaw, lm=0.9) as a:
        a.q((-w / 2, -d / 2, 0.012), (w / 2, -d / 2, 0.012), (w / 2, d / 2, 0.012), (-w / 2, d / 2, 0.012), "atlas", WHITE, rect)


def lamp(k, pos, h=1.6, light=None, emit=2.6):
    with At(k, pos) as a:
        a.l((0, 0, 0), [(0.16, 0), (0.16, 0.025), (0.016, 0.05), (0.016, h - 0.28)], "brass", GOLD, sides=8)
        a.l((0, 0, h - 0.3), [(0.2, 0), (0.14, 0.28)], "emissive", (0.5, 0.42, 0.3), sides=10, emit=emit)
    if light:
        light(np.asarray(pos, float) + [0, 0, h - 0.12], (1.0, 0.78, 0.52), 34, rng=6.5)


def pendant(k, pos, z_top, r=0.3, tint=(0.52, 0.40, 0.26), light=None, power=60, emit=2.4, h=0.34):
    p = np.asarray(pos, float)
    with At(k, p) as a:
        a.c((0, 0, h), (0, 0, z_top - p[2]), 0.012, "brass", GOLD, sides=5, caps=False)
        a.l((0, 0, 0), [(r * 0.55, 0), (r, h * 0.3), (r * 0.95, h * 0.65), (r * 0.4, h)], "emissive", tint, sides=12, emit=emit)
        a.l((0, 0, -0.03), [(r * 0.5, 0), (r * 0.58, 0.04)], "brass", GOLD, sides=12)
    if light:
        light(p + [0, 0, h * 0.4], (1.0, 0.8, 0.56), power, rng=8.0)


def counter(k, pos, yaw, w, d=0.65, h=1.08, top="marble", body="rosewood", tint=WHITE, surface="wood"):
    with At(k, pos, yaw, detail=False) as a:
        a.b((0, 0, h - 0.03), (w + 0.06, d + 0.08, 0.06), top, WHITE, e=0.015, bottom=True)
        a.b((0, 0, (h - 0.06) / 2), (w, d, h - 0.06), body, tint, e=0)
        a.b((0, -d / 2 - 0.02, 0.17), (w, 0.03, 0.03), "brass", GOLD, e=0, bottom=True)
        a.col((0, 0, h / 2), (w, d, h), surface)


def bottles(k, pos, yaw, n, spread, rng, fallen=0.2):
    with At(k, pos, yaw) as a:
        for i in range(n):
            x, y = rng.uniform(-spread, spread), rng.uniform(-0.18, 0.18)
            t = [(0.06, 0.16, 0.08), (0.36, 0.2, 0.05), (0.5, 0.52, 0.5), (0.2, 0.06, 0.05)][rng.integers(4)]
            if rng.random() < fallen:
                q = rng.uniform(0, 6.28)
                a.c((x, y, 0.04), (x + math.cos(q) * 0.2, y + math.sin(q) * 0.2, 0.04), 0.036, "glass", (0.5 + t[0] * 2, 0.5 + t[1] * 3, 0.5 + t[2] * 2), sides=6)
            else:
                a.l((x, y, 0), [(0.036, 0), (0.036, 0.17), (0.013, 0.22), (0.013, 0.29)], "plastic", t, sides=7)


def piano(k, pos, yaw):
    """A concert grand, lid up."""
    with At(k, pos, yaw, detail=False) as a:
        out = [(-0.76, -0.95), (0.76, -0.95), (0.76, -0.2), (0.62, 0.25), (0.35, 0.62), (0.12, 1.02), (-0.18, 1.2), (-0.5, 1.12), (-0.76, 0.85)]
        rim = [a.w((x, y, 0))[:2] for x, y in out]
        z = a.pos[2]
        k.prism(rim, z + 0.62, z + 0.98, "lacquer", (0.03, 0.025, 0.03), bottom=True)
        k.prism([a.w((x * 0.94, y * 0.94, 0))[:2] for x, y in out], z + 0.981, z + 0.99, "brass", (0.5, 0.42, 0.26))
        a.b((0, -1.02, 0.74), (1.5, 0.3, 0.12), "lacquer", (0.03, 0.025, 0.03))
        a.q((-0.64, -1.15, 0.805), (0.64, -1.15, 0.805), (0.64, -0.96, 0.805), (-0.64, -0.96, 0.805), "atlas", WHITE, "keys")
        lid = np.array([a.w((x, y, 0.99)) for x, y in out])
        hinge = a.w((-0.76, 0, 0.99))
        ax = a.R @ np.array([0, 1.0, 0])
        ang = math.radians(-34)
        rel = lid - hinge
        par = np.outer(rel @ ax, ax)
        per = rel - par
        lid = hinge + par + per * math.cos(ang) + np.cross(ax, per) * math.sin(ang)
        k.mesh(lid, [list(range(len(lid)))], np.eye(3), np.zeros(3), "lacquer", (0.03, 0.025, 0.03), uv_origin=np.zeros(3))
        k.mesh(lid - [0, 0, 0.02], [list(range(len(lid)))[::-1]], np.eye(3), np.zeros(3), "lacquer", (0.03, 0.025, 0.03), uv_origin=np.zeros(3))
        a.c((0.55, 0.0, 0.98), (0.5, 0.0, 1.68), 0.014, "brass", GOLD, sides=5, caps=False)
        for x, y in ((-0.6, -0.8), (0.6, -0.8), (-0.3, 0.85)):
            a.l((x, y, 0), [(0.05, 0), (0.045, 0.08), (0.07, 0.4), (0.09, 0.63)], "lacquer", (0.03, 0.025, 0.03), sides=8)
        a.b((0, -1.62, 0.46), (0.95, 0.36, 0.1), "canvas", BLACK, e=0.03, bottom=True)
        for s in (-1, 1):
            a.b((s * 0.42, -1.62, 0.21), (0.05, 0.3, 0.42), "lacquer", (0.03, 0.025, 0.03), e=0)
        a.col((0, -0.1, 0.5), (1.5, 1.9, 1.0), "wood")


# ====================================================================== the party

def lounger(k, pos, yaw, towel=True, up=28):
    with At(k, pos, yaw) as a:
        a.b((0, -0.3, 0.27), (0.68, 1.3, 0.05), "teak", TEAK, bottom=True)
        a.b((0, 0.62, 0.27 + math.sin(math.radians(up)) * 0.36), (0.68, 0.76, 0.05), "teak", TEAK, tilt=up)
        for sx in (-1, 1):
            for y in (-0.8, 0.25):
                a.b((sx * 0.3, y, 0.12), (0.06, 0.06, 0.25), "teak", TEAK, e=0)
        a.b((0, -0.3, 0.33), (0.62, 1.26, 0.07), "canvas", LINEN, e=0.025)
        a.b((0, 0.60, 0.34 + math.sin(math.radians(up)) * 0.36), (0.62, 0.72, 0.07), "canvas", LINEN, e=0.025, tilt=up)
        if towel:
            a.q((-0.27, -0.72, 0.372), (0.27, -0.72, 0.372), (0.27, 0.06, 0.372), (-0.27, 0.06, 0.372), "atlas", WHITE, "towel")
        a.col((0, 0, 0.2), (0.7, 1.9, 0.4), "wood")


def parasol(k, pos, r=1.6, h=2.5, tint=LINEN, tint2=AQUA, lean=0.0):
    with At(k, pos, 0.0) as a:
        a.R = a.R @ rot_x(lean)
        a.c((0, 0, 0), (0, 0, h), 0.03, "teak", TEAK, sides=7)
        a.l((0, 0, 0), [(0.28, 0), (0.28, 0.08), (0.06, 0.12)], "concrete", WHITE, sides=10)
        n = 8
        for i in range(n):
            a0, a1 = i / n * 2 * math.pi, (i + 1) / n * 2 * math.pi
            c = tint if i % 2 else tint2
            p = [(math.cos(a0) * r, math.sin(a0) * r, h - 0.52), (math.cos(a1) * r, math.sin(a1) * r, h - 0.52), (0, 0, h + 0.02)]
            for f, s in ((p, 1), (p[::-1], -1)):
                q = np.array([a.w(v) for v in f])
                k.mesh(q - [0, 0, 0.012 if s < 0 else 0], [[0, 1, 2]], np.eye(3), np.zeros(3), "canvas", c, uv_origin=np.zeros(3))
            e = [a.w(p[0]), a.w(p[1]), a.w((p[1][0], p[1][1], h - 0.68)), a.w((p[0][0], p[0][1], h - 0.68))]
            k.quad(e[3], e[2], e[1], e[0], "canvas", c, double=True)
        a.col((0, 0, h / 2), (0.1, 0.1, h), "steel_post")


def speaker(k, pos, yaw, h=1.5):
    with At(k, pos, yaw) as a:
        a.b((0, 0, h / 2), (0.6, 0.55, h), "plastic", BLACK, e=0.02)
        for z, r in ((h * 0.28, 0.23), (h * 0.66, 0.2)):
            a.k.cyl(a.w((0, -0.27, z)), a.w((0, -0.285, z)), r, "plastic", (0.18, 0.18, 0.19), sides=14)
            a.k.cyl(a.w((0, -0.285, z)), a.w((0, -0.30, z)), r * 0.45, "plastic", (0.05, 0.05, 0.05), sides=12)
        a.b((0, -0.277, h * 0.9), (0.36, 0.02, 0.1), "galv", STEEL, e=0)
        a.col((0, 0, h / 2), (0.6, 0.55, h), "wood")


def dj(k, pos, yaw):
    with At(k, pos, yaw) as a:
        a.b((0, 0, 0.5), (2.4, 0.8, 1.0), "lacquer", (0.05, 0.05, 0.06))
        for i in range(5):
            a.b((-0.96 + i * 0.48, -0.405, 0.5), (0.4, 0.02, 0.8), "emissive", [(0.6, 0.08, 0.32), (0.08, 0.34, 0.5)][i % 2], e=0, emit=1.6)
        a.b((0, 0.02, 1.04), (1.7, 0.5, 0.08), "plastic", BLACK)
        a.flat((0, 0.02, 1.083), 1.66, 0.46, "deck", emit=1.0)
        a.col((0, 0, 0.55), (2.4, 0.8, 1.1), "wood")
    for s in (-1, 1):
        p = np.asarray(pos, float) + rot_z(yaw) @ np.array([s * 1.75, 0.1, 0])
        speaker(k, p, yaw, 1.7)


def balloons(k, pos, rng, n=6, z=(0.12, 0.3)):
    with At(k, pos) as a:
        for _ in range(n):
            x, y = rng.uniform(-1.4, 1.4), rng.uniform(-1.4, 1.4)
            t = [(0.62, 0.5, 0.2), (0.6, 0.58, 0.55), (0.55, 0.14, 0.32), (0.10, 0.36, 0.44)][rng.integers(4)]
            r = rng.uniform(0.11, 0.16)
            a.l((x, y, 0.01), [(0.02, 0), (r * 0.75, r * 0.35), (r, r), (r * 0.72, r * 1.68), (0.02, r * 2)], "plastic", t, sides=8)


def planter(k, pos, r=0.42, h=0.62, tint=WHITE, mat="stucco"):
    with At(k, pos, 0, lm=0.7) as a:
        a.l((0, 0, 0), [(r * 0.62, 0), (r * 0.95, h * 0.35), (r, h * 0.7), (r * 0.8, h * 0.92), (r * 0.9, h), (r * 0.74, h), (r * 0.72, h - 0.08)], mat, tint, sides=12)
        a.l((0, 0, h - 0.09), [(r * 0.74, 0), (0.0, 0.02)], "litter", WHITE, sides=12)
        a.k.col(a.w((0, 0, h / 2)), (r * 1.8, r * 1.8, h), "concrete", shape="cyl")


def bucket(k, pos):
    with At(k, pos) as a:
        a.l((0, 0, 0), [(0.1, 0), (0.13, 0.22), (0.14, 0.23)], "galv", (0.6, 0.6, 0.62), sides=10)
        a.c((0.02, 0, 0.1), (0.1, 0.03, 0.4), 0.034, "plastic", (0.07, 0.16, 0.08), sides=7, r1=0.014)


# ====================================================================== boats and machines

def hull(k, pos, yaw, sections, mat, tint, deck_z=None, deck=None, stripe=None, rail=None):
    """A boat from cross-sections: (y, half width at the rail, half width at the chine, keel z, chine z, rail z), stern to bow."""
    R = rot_z(yaw)
    P = np.asarray(pos, float)
    ring = []
    for y, w, c, kz, cz, rz in sections:
        ring.append([(-w, y, rz), (-c - (w - c) * 0.45, y, cz + (rz - cz) * 0.45), (-c, y, cz), (0, y, kz), (c, y, cz), (c + (w - c) * 0.45, y, cz + (rz - cz) * 0.45), (w, y, rz)])
    V = np.array(ring).reshape(-1, 3) @ R.T + P
    n = 7
    faces = [[i * n + j, (i + 1) * n + j, (i + 1) * n + j + 1, i * n + j + 1] for i in range(len(ring) - 1) for j in range(n - 1)]
    tile = k.tile(mat)
    uvs = [np.array([(sections[q // n][0] / tile, (q % n) * 0.4 / tile) for q in f]) for f in faces]
    k.raw(V, faces, uvs, mat, tint=tint, smooth=True)
    k.raw(V[:n], [list(range(n))], [np.array([(v[0], v[2]) for v in np.array(ring[0])]) / tile], mat, tint=tint, smooth=False)
    if deck:
        for i in range(len(sections) - 1):
            a, b = sections[i], sections[i + 1]
            z = deck_z
            # half width inside the planking at deck height
            in_ = lambda s_: 0.95 * (s_[2] + (s_[1] - s_[2]) * min(1, max(0, (z - s_[4]) / (s_[5] - s_[4]))))  # noqa: E731
            wa, wb = in_(a), in_(b)
            q = [(-wa, a[0], z), (wa, a[0], z), (wb, b[0], z), (-wb, b[0], z)]
            k.quad(*[P + R @ np.array(v) for v in q], deck[0], deck[1])
            for s in (1, -1):
                g = [(s * wa, a[0], z), (s * wb, b[0], z), (s * b[1], b[0], b[5]), (s * a[1], a[0], a[5])]
                g = g if s < 0 else g[::-1]
                k.quad(*[P + R @ np.array(v) for v in g], mat, tint)


def speedboat(k, pos, yaw):
    """浪子 (Lang Zi): the 10.6 m go-fast that brought them, moored on the pier. +y is the bow."""
    with At(k, pos, yaw, detail=False, lm=0.75) as a:
        s = [(-5.0, 1.42, 1.18, -0.62, -0.12, 0.92), (-3.0, 1.52, 1.24, -0.62, -0.1, 0.94), (0.0, 1.5, 1.12, -0.58, 0.0, 1.0), (2.2, 1.24, 0.74, -0.42, 0.22, 1.1),
             (4.0, 0.74, 0.32, -0.08, 0.52, 1.2), (5.2, 0.24, 0.06, 0.5, 0.86, 1.27), (5.6, 0.03, 0.02, 1.0, 1.12, 1.3)]
        hull(k, pos, yaw, s, "stucco", (0.55, 0.56, 0.57), deck_z=0.55, deck=("teak", TEAK))
        # foredeck, engine hatch, windscreen, seats, twin outboards
        fd = [(-1.38, 0.9), (1.38, 0.9), (1.16, 2.2), (0.68, 4.0), (0.2, 5.2), (-0.2, 5.2), (-0.68, 4.0), (-1.16, 2.2)]
        k.mesh(np.array([a.w((x, y, 1.06 + max(0, y - 0.9) * 0.045)) for x, y in fd]), [list(range(8))], np.eye(3), np.zeros(3), "stucco", (0.55, 0.56, 0.57), uv_origin=np.zeros(3))
        a.q((-1.38, 0.9, 0.55), (1.38, 0.9, 0.55), (1.38, 0.9, 1.06), (-1.38, 0.9, 1.06), "stucco", (0.5, 0.5, 0.52))
        for x0, x1 in ((-0.5, -0.32), (0.32, 0.5)):
            a.q((x0, 1.0, 1.075), (x1, 1.0, 1.075), (x1 * 0.4, 4.9, 1.255), (x0 * 0.4, 4.9, 1.255), "stucco", (0.52, 0.09, 0.08))
        for (x0, y0), (x1, y1) in (((-1.3, 0.75), (-0.95, 1.5)), ((-0.95, 1.5), (0.95, 1.5)), ((0.95, 1.5), (1.3, 0.75))):
            a.q((x0, y0, 1.08), (x1, y1, 1.1), (x1 * 0.92, y1 - 0.42, 1.62), (x0 * 0.92, y0 - 0.3, 1.58), "glass", (0.9, 1.1, 1.3), double=True)
            a.t([(x0 * 0.92, y0 - 0.3, 1.59), (x1 * 0.92, y1 - 0.42, 1.63)], 0.02, "galv", STEEL)
        for x in (-0.62, 0.62):
            a.b((x, -0.4, 0.85), (0.6, 0.6, 0.6), "canvas", LINEN, e=0.06)
            a.b((x, -0.68, 1.3), (0.58, 0.14, 0.75), "canvas", LINEN, e=0.05, tilt=8)
        a.b((0, -2.98, 0.82), (2.3, 0.6, 0.54), "canvas", LINEN, e=0.06)
        a.b((0, -3.3, 1.18), (2.3, 0.16, 0.5), "canvas", LINEN, e=0.05)
        a.b((0, -4.1, 0.86), (2.4, 1.5, 0.12), "stucco", (0.5, 0.5, 0.52), e=0.03)
        a.b((0.55, 0.42, 1.0), (0.8, 0.3, 0.5), "plastic", BLACK, e=0.03)
        for x in (-0.62, 0.62):
            a.b((x, -5.35, 0.95), (0.44, 0.62, 0.7), "plastic", BLACK, e=0.1)
            a.b((x, -5.32, 0.25), (0.2, 0.34, 1.1), "plastic", BLACK, e=0.03)
        # arch
        for s_ in (-1, 1):
            a.t([(s_ * 1.4, -3.3, 0.95), (s_ * 1.28, -3.0, 1.9), (s_ * 0.9, -2.9, 2.12), (0, -2.88, 2.16)], 0.045, "galv", STEEL, sides=7)
        for s_ in (-1, 1):
            pts = [(s_ * (w + 0.004), y, rz - 0.3) for y, w, c, kz, cz, rz in s[:5]]
            for p, q in zip(pts[:-1], pts[1:]):
                f = [p, q, (q[0], q[1], q[2] + 0.12), (p[0], p[1], p[2] + 0.12)]
                a.q(*(f if s_ > 0 else [f[1], f[0], f[3], f[2]]), "stucco", (0.52, 0.09, 0.08))
        for s_ in (1, -1):
            y0, y1 = -4.6, -2.4
            f = [(s_ * 1.5, y0, 0.36), (s_ * 1.55, y1, 0.36), (s_ * 1.55, y1, 0.62), (s_ * 1.5, y0, 0.62)]
            a.q(*(f if s_ > 0 else [f[1], f[0], f[3], f[2]]), "atlas", WHITE, "boat_name")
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
        g = (0.20, 0.21, 0.22)
        for s in (-1, 1):
            a.k.tube([a.w(p) for p in [(s * 0.78, -2.1, 0.3), (s * 0.82, 0.4, 0.3), (s * 0.7, 1.5, 0.36), (s * 0.35, 2.15, 0.46), (0, 2.35, 0.5)]], 0.25, "plastic", g, sides=9)
            a.l((s * 0.78, -2.1, 0.3), [(0.25, 0), (0.05, 0.3)], "plastic", g, sides=9, R=rot_x(90))
        a.b((0, -0.2, 0.17), (1.2, 3.8, 0.06), "teak", (0.4, 0.38, 0.35), e=0)
        a.b((0, -1.95, 0.42), (1.1, 0.07, 0.55), "teak", TEAK, e=0)
        for y in (-0.9, 0.4):
            a.b((0, y, 0.45), (1.2, 0.28, 0.05), "teak", TEAK, bottom=True)
        a.b((0, -2.22, 0.75), (0.32, 0.4, 0.45), "plastic", BLACK, e=0.08)
        a.b((0, -2.25, 0.25), (0.13, 0.22, 0.75), "plastic", BLACK, e=0.02)
        a.col((0, 0, 0.3), (2.0, 4.4, 0.6), "cardboard")


def jetski(k, pos, yaw, tint=(0.10, 0.36, 0.46)):
    with At(k, pos, yaw) as a:
        hull(k, a.pos, yaw, [(-1.3, 0.5, 0.42, 0.05, 0.16, 0.45), (0.2, 0.55, 0.42, 0.03, 0.16, 0.5), (1.0, 0.36, 0.2, 0.12, 0.28, 0.6), (1.5, 0.05, 0.03, 0.42, 0.5, 0.66)], "plastic", tint, deck_z=0.46, deck=("plastic", (0.5, 0.5, 0.5)))
        a.b((0, -0.35, 0.66), (0.36, 1.35, 0.34), "canvas", BLACK, e=0.08)
        a.b((0, 0.62, 0.78), (0.5, 0.8, 0.4), "plastic", tint, e=0.14)
        a.t([(-0.38, 0.38, 1.04), (0, 0.5, 1.06), (0.38, 0.38, 1.04)], 0.022, "plastic", BLACK)
        a.col((0, 0, 0.5), (1.0, 2.7, 1.0), "thin_metal")


def helicopter(k, pos, yaw):
    """A light five-seat helicopter on skids, doors shut, rotor tied. +y is the nose."""
    P = np.asarray(pos, float)
    with At(k, pos, yaw, detail=False, lm=0.8) as a:
        body = [(-1.7, 0.28, 0.30, 1.72), (-1.1, 0.62, 0.62, 1.55), (-0.3, 0.8, 0.8, 1.42), (0.6, 0.83, 0.82, 1.4), (1.4, 0.72, 0.7, 1.33), (2.0, 0.48, 0.44, 1.22), (2.35, 0.14, 0.14, 1.12)]
        n = 14
        V, uv = [], []
        for y, w, h, z in body:
            for j in range(n):
                q = j / n * 2 * math.pi
                V.append((math.copysign(abs(math.cos(q)) ** 0.8, math.cos(q)) * w, y, z + math.copysign(abs(math.sin(q)) ** 0.8, math.sin(q)) * h))
        V = np.array(V) @ a.R.T + P
        glassy, paint = [], []
        for i in range(len(body) - 1):
            for j in range(n):
                f = [i * n + j, (i + 1) * n + j, (i + 1) * n + (j + 1) % n, i * n + (j + 1) % n]
                top = math.sin((j + 0.5) / n * 2 * math.pi)
                (glassy if (i >= 3 and top > -0.28) or (i == 2 and 0.0 < top < 0.8) else paint).append(f)
        uvq = np.array([(0, 0), (0.4, 0), (0.4, 0.4), (0, 0.4)])
        k.raw(V, paint, [uvq] * len(paint), "paint_metal", tint=NAVY, smooth=True)
        k.raw(V, glassy, [uvq] * len(glassy), "glass", tint=(1.0, 1.3, 1.5), smooth=True)
        k.raw(V[-n:], [list(range(n))[::-1]], [np.array([(v[0], v[2]) for v in V[-n:]][::-1])], "glass", tint=(1.0, 1.3, 1.5), smooth=False)
        k.raw(V[:n], [list(range(n))], [np.array([(v[0], v[2]) for v in V[:n]])], "paint_metal", tint=NAVY, smooth=False)
        a.k.cyl(a.w((0, -1.5, 1.8)), a.w((0, -5.6, 2.12)), 0.24, "paint_metal", NAVY, sides=10, r1=0.1)
        a.b((0, -5.55, 2.55), (0.06, 0.62, 1.25), "paint_metal", (0.5, 0.42, 0.2), e=0, tilt=-18)
        a.b((0, -5.0, 2.08), (1.4, 0.34, 0.04), "paint_metal", NAVY, e=0, bottom=True)
        a.k.cyl(a.w((0.1, -5.62, 2.16)), a.w((0.16, -5.62, 2.16)), 0.09, "galv", STEEL, sides=8)
        for q in (20, 200):
            a.b((0.15, -5.62 + math.cos(math.radians(q)) * 0.4, 2.16 + math.sin(math.radians(q)) * 0.4), (0.02, 0.76, 0.1), "plastic", BLACK, e=0, tilt=q)
        a.b((0, -0.35, 2.28), (0.7, 1.7, 0.36), "paint_metal", NAVY, e=0.1)
        a.c((0, -0.2, 2.4), (0, -0.2, 2.86), 0.06, "galv", STEEL, sides=8)
        for q in (24, 144, 264):
            r = math.radians(q)
            c = (math.cos(r) * 2.55, -0.2 + math.sin(r) * 2.55, 2.84)
            a.b(c, (4.9, 0.2, 0.035), "plastic", (0.16, 0.16, 0.17), e=0, yaw=q, roll=1.6, bottom=True)
        for s in (-1, 1):
            a.t([(s * 0.98, 2.15, 0.28), (s * 0.98, 1.75, 0.07), (s * 0.98, -1.5, 0.07)], 0.045, "galv", STEEL, sides=6)
            for y in (0.95, -0.75):
                a.t([(s * 0.98, y, 0.07), (s * 0.62, y, 0.82)], 0.04, "galv", STEEL, sides=6)
            f = [(s * 0.845, -0.9, 1.0), (s * 0.845, 0.2, 1.0), (s * 0.845, 0.2, 1.2), (s * 0.845, -0.9, 1.2)]
            a.q(*(f if s > 0 else [f[1], f[0], f[3], f[2]]), "atlas", WHITE, "heli_reg")
        a.col((0, 0.35, 1.35), (1.55, 3.4, 1.7), "thin_metal")
        a.col((0, -3.6, 2.0), (0.4, 4.2, 0.5), "thin_metal")
        for s in (-1, 1):
            a.col((s * 0.98, 0.2, 0.2), (0.12, 3.6, 0.4), "steel_post")


def golf_cart(k, pos, yaw):
    with At(k, pos, yaw) as a:
        a.b((0, 0, 0.42), (1.15, 2.2, 0.28), "stucco", (0.5, 0.5, 0.48), e=0.06)
        a.b((0, 0.85, 0.72), (1.1, 0.5, 0.42), "stucco", (0.5, 0.5, 0.48), e=0.1)
        for y in (-0.05, -0.85):
            a.b((0, y, 0.68), (1.0, 0.45, 0.22), "canvas", TEAK, e=0.05)
            a.b((0, y - 0.24, 0.98), (1.0, 0.1, 0.45), "canvas", TEAK, e=0.04)
        for sx in (-1, 1):
            for y in (0.72, -1.0):
                a.t([(sx * 0.53, y, 0.6), (sx * 0.5, y * 0.92, 1.88)], 0.02, "galv", STEEL)
            for y in (0.72, -0.72):
                a.k.cyl(a.w((sx * 0.46, y, 0.24)), a.w((sx * 0.62, y, 0.24)), 0.24, "plastic", (0.07, 0.07, 0.07), sides=12)
                a.k.cyl(a.w((sx * 0.62, y, 0.24)), a.w((sx * 0.63, y, 0.24)), 0.12, "galv", (0.55, 0.55, 0.56), sides=10)
        a.b((0, -0.1, 1.92), (1.2, 2.0, 0.06), "canvas", AQUA, e=0.02, bottom=True)
        a.col((0, 0, 0.5), (1.2, 2.3, 1.0), "thin_metal")


def container(k, pos, yaw, tint, open_ends=False, L=6.0):
    with At(k, pos, yaw, detail=False, lm=0.8) as a:
        W, Hh = 2.44, 2.6
        prof = []
        n = int(L / 0.28)
        for i in range(n):
            y = -L / 2 + i * 0.28
            prof += [(y, 0.0), (y + 0.09, 0.035), (y + 0.16, 0.035), (y + 0.25, 0.0)]
        prof.append((L / 2, 0.0))
        for s in (-1, 1):
            for (y0, d0), (y1, d1) in zip(prof[:-1:2] if False else prof[:-1], prof[1:]):
                x0, x1 = s * (W / 2 - d0), s * (W / 2 - d1)
                f = [(x0, y0, 0.12), (x1, y1, 0.12), (x1, y1, Hh - 0.1), (x0, y0, Hh - 0.1)]
                a.q(*(f if s > 0 else [f[1], f[0], f[3], f[2]]), "paint_metal", tint)
            if open_ends:
                f = [(s * (W / 2 - 0.06), -L / 2, 0.12), (s * (W / 2 - 0.06), L / 2, 0.12), (s * (W / 2 - 0.06), L / 2, Hh), (s * (W / 2 - 0.06), -L / 2, Hh)]
                a.q(*(f if s < 0 else [f[1], f[0], f[3], f[2]]), "paint_metal", tint)
            a.col((s * (W / 2 - 0.03), 0, Hh / 2), (0.07, L, Hh), "sheet_metal")
        a.b((0, 0, Hh - 0.04), (W, L, 0.08), "paint_metal", tint, e=0, bottom=open_ends)
        a.b((0, 0, 0.06), (W, L, 0.12), "planks" if open_ends else "paint_metal", (0.4, 0.38, 0.35) if open_ends else tint, e=0)
        for sx in (-1, 1):
            for sy in (-1, 1):
                a.b((sx * (W / 2 - 0.07), sy * (L / 2 - 0.07), Hh / 2), (0.15, 0.15, Hh), "paint_metal", tuple(t * 0.85 for t in tint), e=0)
        for sy in (-1, 1):
            if not open_ends:
                y = sy * (L / 2 - 0.04)
                f = [(-W / 2, y, 0.1), (W / 2, y, 0.1), (W / 2, y, Hh), (-W / 2, y, Hh)]
                a.q(*(f if sy < 0 else [f[1], f[0], f[3], f[2]]), "paint_metal", tint)
                for x in (-0.7, -0.35, 0.35, 0.7):
                    a.c((x, y + sy * 0.05, 0.15), (x, y + sy * 0.05, Hh - 0.1), 0.022, "galv", STEEL, sides=5, caps=False)
                a.col((0, y, Hh / 2), (W, 0.07, Hh), "sheet_metal")
            else:
                for sx in (-1, 1):
                    q = 62 * sx * sy
                    c = (sx * (W / 2 + 0.5), sy * (L / 2 + 0.28), Hh / 2)
                    a.b(c, (1.14, 0.06, Hh - 0.15), "paint_metal", tint, e=0, yaw=-28 * sx * sy, bottom=True)
        a.col((0, 0, Hh - 0.04), (W, L, 0.08), "sheet_metal")
        a.col((0, 0, 0.06), (W, L, 0.12), "wood")


def tank(k, pos, r=1.5, h=2.8, tint=(0.46, 0.48, 0.5)):
    with At(k, pos, 0, detail=False, lm=0.7) as a:
        a.l((0, 0, 0), [(r, 0), (r, h), (r * 0.6, h + 0.28), (0.02, h + 0.34)], "paint_metal", tint, sides=18)
        for z in (0.25, h * 0.5, h - 0.2):
            a.l((0, 0, z), [(r + 0.02, 0), (r + 0.045, 0.04), (r + 0.02, 0.08)], "galv", STEEL, sides=18)
        for x in (-0.2, 0.2):
            a.c((x, -r - 0.12, 0), (x, -r - 0.12, h + 0.4), 0.018, "galv", STEEL, sides=5, caps=False)
        a.k.col(a.w((0, 0, h / 2)), (2 * r, 2 * r, h), "sheet_metal", shape="cyl")


def drum(k, pos, tint=(0.10, 0.24, 0.42), surface="sheet_metal"):
    with At(k, pos) as a:
        a.l((0, 0, 0), [(0.29, 0), (0.3, 0.02), (0.29, 0.04), (0.29, 0.29), (0.305, 0.31), (0.29, 0.33), (0.29, 0.58), (0.305, 0.6), (0.29, 0.62), (0.29, 0.87), (0.3, 0.89), (0.27, 0.88)], "paint_metal", tint, sides=12)
        a.k.col(a.w((0, 0, 0.45)), (0.6, 0.6, 0.9), surface, shape="cyl")


def crate(k, pos, yaw, s=(0.9, 0.9, 0.8)):
    with At(k, pos, yaw) as a:
        a.b((0, 0, s[2] / 2), s, "atlas", rect="crate", e=0)
        a.col((0, 0, s[2] / 2), s, "crate")


def generator(k, pos, yaw):
    with At(k, pos, yaw, detail=False) as a:
        a.b((0, 0, 0.75), (1.3, 2.8, 1.3), "paint_metal", (0.46, 0.38, 0.12), e=0.04)
        for s in (-1, 1):
            for i in range(7):
                a.b((s * 0.66, -0.9 + i * 0.3, 0.8), (0.02, 0.2, 0.7), "paint_metal", (0.14, 0.13, 0.1), e=0)
        a.b((0, 0, 0.06), (1.5, 3.0, 0.12), "paint_metal", (0.14, 0.14, 0.15), e=0)
        a.t([(0.3, 0.9, 1.4), (0.3, 0.9, 2.2), (0.3, 1.4, 2.5)], 0.08, "rust", WHITE, sides=8)
        a.col((0, 0, 0.7), (1.4, 2.9, 1.4), "sheet_metal")


# ====================================================================== the garden

def crane(k, pos, yaw, s=1.0):
    """A gilded crane, neck up, on one leg: four stand guard at the Pavilion's corners."""
    with At(k, pos, yaw, detail=False, lm=0.8) as a:
        g = (0.62, 0.52, 0.28)
        a.c((0, 0, 0), (0, 0.02, 0.95 * s), 0.028 * s, "brass", g, sides=6)
        a.t([(0.02, 0.0, 0.95 * s), (0.10, -0.12 * s, 0.72 * s), (0.04, 0.12 * s, 0.6 * s)], 0.02 * s, "brass", g)
        a.l((0, 0.42 * s, 1.02 * s), [(0.02, 0), (0.13 * s, 0.16 * s), (0.2 * s, 0.4 * s), (0.17 * s, 0.68 * s), (0.07 * s, 0.9 * s), (0.02, 0.98 * s)], "brass", g, sides=10, R=rot_x(68))
        neck = [(0, -0.38 * s, 1.36 * s), (0, -0.55 * s, 1.55 * s), (0, -0.5 * s, 1.82 * s), (0, -0.38 * s, 2.02 * s), (0, -0.44 * s, 2.2 * s)]
        a.t(neck, 0.045 * s, "brass", g, sides=7)
        a.l((0, -0.44 * s, 2.16 * s), [(0.02, 0), (0.07 * s, 0.05 * s), (0.05 * s, 0.14 * s), (0.01, 0.17 * s)], "brass", g, sides=8)
        a.c((0, -0.48 * s, 2.24 * s), (0, -0.86 * s, 2.3 * s), 0.024 * s, "brass", g, sides=6, r1=0.004)
        for sd in (-1, 1):
            a.b((sd * 0.19 * s, 0.12 * s, 1.2 * s), (0.03, 0.72 * s, 0.24 * s), "brass", g, tilt=-22, roll=sd * 14, e=0.01)
        for i in range(-2, 3):
            a.b((i * 0.05 * s, 0.66 * s, 1.02 * s), (0.05 * s, 0.42 * s, 0.02), "brass", g, tilt=-34, yaw=i * 9, e=0)


def hedge(k, x0, y0, x1, y1, z, h=1.35, tint=(0.5, 0.5, 0.5)):
    """A clipped hedge: a man crouched behind it is gone, and it stops nothing but leaves."""
    cx, cy, sx, sy = (x0 + x1) / 2, (y0 + y1) / 2, x1 - x0, y1 - y0
    keep = (k.kind, k.lm)
    k.kind, k.lm = "main", 0.8
    k.bevel((cx, cy, z + h / 2 - 0.15), (sx, sy, h + 0.3), "hedge", tint, b=0.09)
    k.kind, k.lm = keep
    k.col((cx, cy, z + h / 2 - 0.15), (sx, sy, h + 0.3), "cardboard")


def lantern(k, pos, h=0.72, light=None):
    with At(k, pos) as a:
        a.b((0, 0, 0.06), (0.4, 0.4, 0.12), "granite", (0.55, 0.54, 0.52))
        a.c((0, 0, 0.1), (0, 0, h - 0.2), 0.09, "granite", (0.55, 0.54, 0.52), sides=8)
        a.b((0, 0, h - 0.14), (0.36, 0.36, 0.08), "granite", (0.55, 0.54, 0.52), bottom=True)
        a.b((0, 0, h + 0.03), (0.24, 0.24, 0.26), "emissive", (0.5, 0.40, 0.26), e=0, emit=0.8)
        a.l((0, 0, h + 0.16), [(0.31, 0), (0.2, 0.08), (0.05, 0.18), (0.05, 0.24)], "granite", (0.55, 0.54, 0.52), sides=4)
        a.k.col(a.w((0, 0, h / 2)), (0.36, 0.36, h + 0.2), "concrete")


def boulder(k, pos, r, rng, squash=0.72, sink=0.3, surface="concrete", lm=0.6, segs=None):
    """A rounded granite boulder, colliders as two crossed boxes and a cylinder."""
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
    V = np.array(V)
    n = nu + 1
    faces = [[i * n + j, (i + 1) * n + j, (i + 1) * n + j + 1, i * n + j + 1] for i in range(nv) for j in range(nu)]
    faces = [f for f in faces if V[f][:, 2].max() > P[2] - 0.45]
    keep = (k.kind, k.lm)
    k.kind, k.lm = "main", lm
    t = rng.uniform(0.86, 1.1)
    # stone has no poles: each face takes the grain from the side it looks at
    def lay(f):
        a, b, c_ = V[f[0]], V[f[1]], V[f[2]]
        m = np.cross(b - a, c_ - a) + np.cross(c_ - a, V[f[3]] - a)
        q = V[f] / 4.0
        return q[:, [0, 1]] if abs(m[2]) > 0.8 * math.hypot(m[0], m[1]) else (q[:, [1, 2]] if abs(m[0]) > abs(m[1]) else q[:, [0, 2]])
    k.raw(V, faces, [lay(f) for f in faces], "granite", tint=(0.5 * t, 0.49 * t, 0.475 * t), smooth=True)
    k.kind, k.lm = keep
    top = V[:, 2].max()
    if surface:
        z0 = P[2] - 0.5
        k.col((P[0], P[1], (z0 + top * 1.0) / 2 - 0.06 * r), (2 * r * 0.8, 2 * r * 0.8, max(0.3, top - z0 - 0.12 * r)), surface, shape="cyl")
    return top
