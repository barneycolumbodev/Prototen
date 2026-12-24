"""The joinery and masonry of Deep Water's buildings, modelled in Blender (bkit.py): columns on drum stones,
moulded door cases, slatted shutters, lattice, sashes, cornices, copings, beams, stairs, thatch, decking.
house.py and grounds.py say where; the colliders are theirs too."""
import math

import numpy as np

import bkit as B
from bkit import Model, WHITE, box, boxes, lathe, loft, model, prism, raw, rot_x, rot_y, rot_z, sweep, tube

CREAM, TEAK, STEEL = (0.52, 0.50, 0.45), (0.5, 0.44, 0.38), (0.42, 0.43, 0.45)
STONE = (0.98, 0.92, 0.84)  # over the concrete layer: a pale dressed stone without joints
GOLD = (0.62, 0.52, 0.30)
S = "stucco"
Z3 = (0, 0, 1.0)
UNDER = lambda p, n: n[2] < -0.8  # noqa: E731


class Run:
    """Mouldings built where they stand: a model at the world's origin, put down on leaving."""

    def __init__(self, k, kind="main", lm=0.7, lump=True):
        self.k, self.kind, self.lm, self.lump, self.m, self.n = k, kind, lm, lump, Model(k), 0

    def __enter__(self):
        return self

    def add(self, piece, mat, tint=WHITE, lump=None, **kw):
        self.n += 1
        self.m.add(piece, mat, tint, lump=(self.n if lump is None else lump) if self.lump else None, **kw)

    def __exit__(self, *e):
        if e[0] is None and self.m.parts:
            k = self.k
            keep = (k.kind, k.lm)
            k.kind, k.lm = self.kind, self.lm
            self.m.done(0).place((0, 0, 0), shift=False)
            k.kind, k.lm = keep


# ====================================================================== columns

@model
def column(k, h, r, tint, stone=(0.47, 0.46, 0.43)):
    """A white shaft with a little swell, on a carved drum stone, under a square cap."""
    m = Model(k)
    m.add(box((r * 3.1, r * 3.1, 0.07), 0.012, 1), "granite", stone, (0, 0, 0.035), drop=UNDER)
    m.add(lathe([(r * 1.24, 0), (r * 1.52, 0.09), (r * 1.4, 0.19), (r * 1.06, 0.25)], 12, 60, caps=False), "granite", stone, (0, 0, 0.07))
    t = h - 0.17
    m.add(lathe([(r * 1.06, 0.31), (r * 1.06, 0.36), (r, 0.385), (r * 0.9, t - 0.13), (r * 1.04, t - 0.105), (r * 1.16, t)], 12, 40, caps=False), S, tint)
    m.add(box((r * 2.7, r * 2.7, 0.17), 0.02, 1), S, tint, (0, 0, h - 0.085), drop=lambda p, n: n[2] > 0.8)
    return m.done(0.45, 0.2)


@model
def queti(k, w, h, t=0.05, tint=TEAK):
    """The carved bracket in the corner between a post and its beam: post at x = 0, beam at z = 0."""
    m = Model(k)
    P = [(0, 0), (w, 0), (w, -0.05), (w * 0.86, -0.085), (w * 0.80, -0.055), (w * 0.70, -0.075), (w * 0.66, -h * 0.42), (w * 0.52, -h * 0.50), (w * 0.44, -h * 0.40),
         (w * 0.36, -h * 0.52), (w * 0.33, -h * 0.78), (w * 0.18, -h * 0.84), (w * 0.13, -h * 0.74), (0.045, -h), (0, -h)]
    m.add(raw([(x, s * t / 2, z) for s in (-1, 1) for x, z in P], _slab(len(P)), fix=True).bevel(0.007, 1), "darkwood", tint, grain="x", lump=1)
    return m.done(0.3, 0.1)


def _slab(n):
    """Faces of an outline (first n points) and its twin behind (the next n)."""
    return [list(range(n)), list(range(n, 2 * n))[::-1]] + [[i, i + n, (i + 1) % n + n, (i + 1) % n] for i in range(n)]


# ====================================================================== openings

ARCHI = [(0, 0), (0, 0.012), (0.066, 0.016), (0.076, 0.030), (0.098, 0.030), (0.098, 0)]


@model
def casing(k, w, h, t, mat, tint, sill, plain=False):
    """Everything round an opening: the lining through the wall, a moulded architrave on both faces, and
    either a stone sill or a worn saddle. Origin: middle of the wall, at the floor."""
    m = Model(k)
    z0 = sill or 0.0
    a = w / 2 - 0.02
    f = t / 2 - 0.025  # the face of the wall
    zi = z0 - 0.0
    for q in (-1, 1):
        n = (0, q, 0)
        # up one side, over, down the other, the opening on the right hand
        p = [(-q * -a, 0, zi), (-q * -a, 0, h - 0.02), (-q * a, 0, h - 0.02), (-q * a, 0, zi)]
        m.add(sweep([(x, q * f, z) for x, _, z in p], n, [(u, v) for u, v in ARCHI] if not plain else [(0, 0), (0, 0.02), (0.075, 0.02), (0.075, 0)]), mat, tint, lump=1)
    p = [(a, 0, zi), (a, 0, h - 0.02), (-a, 0, h - 0.02), (-a, 0, zi)]
    m.add(sweep(p, (0, 1, 0), [(0.03, -t / 2 + 0.008), (0, -t / 2 + 0.008), (0, t / 2 - 0.008), (0.03, t / 2 - 0.008)]), mat, tint, lump=2)
    if sill:
        m.add(box((w + 0.26, t + 0.10, 0.075), 0.014), "concrete", STONE, (0, 0, sill - 0.022), lump=3)
        m.add(box((w + 0.16, t + 0.02, 0.05), 0.0), S, CREAM, (0, 0, sill - 0.08), drop=lambda p, n: n[2] > 0.8, lump=3)
    elif not plain:
        m.add(box((w + 0.02, t + 0.05, 0.03), 0.009), "marble_dark", (0.9, 0.85, 0.8), (0, 0, 0.0), drop=UNDER, lump=3)
    return m.done(0.35, 0.12)


@model
def sash(k, w, h, nx, ny, mat, tint):
    """A glazed frame: a moulded rail all round and slim bars, both faces alike. Centre of the opening."""
    m = Model(k)
    a, b = w / 2 - 0.02, h / 2
    R = [(0.05, -0.026), (0.014, -0.026), (0, -0.009), (0, 0.009), (0.014, 0.026), (0.05, 0.026)]
    i = 0.045
    m.add(sweep([(a - i, 0, -b + i), (a - i, 0, b - i), (-a + i, 0, b - i), (-a + i, 0, -b + i)], (0, 1, 0), R, closed=True), mat, tint, lump=1)
    Q = [(0.008, -0.022), (-0.008, -0.022), (-0.017, -0.008), (-0.017, 0.008), (-0.008, 0.022), (0.008, 0.022), (0.017, 0.008), (0.017, -0.008), (0.008, -0.022)]
    for j in range(1, nx):
        x = -a + 2 * a * j / nx
        m.add(sweep([(x, 0, -b + i), (x, 0, b - i)], (0, 1, 0), Q), mat, tint, lump=2)
    for j in range(1, ny):
        z = -b + h * j / ny
        m.add(sweep([(a - i, 0, z), (-a + i, 0, z)], (0, 1, 0), Q), mat, tint, lump=3)
    m.add(box((0.018, 0.018, 0.12), 0), "brass", GOLD, (a - 0.022, -0.04, -b + h * 0.42), lump=4)
    m.add(box((0.018, 0.018, 0.12), 0), "brass", GOLD, (a - 0.022, 0.04, -b + h * 0.42), lump=4)
    return m.done(0.3, 0.1)


@model
def shutter(k, w, h, mat, tint):
    """One leaf with real slats. Centre of the leaf."""
    m = Model(k)
    a, b = w / 2 - 0.004, h / 2 - 0.006
    st, d = 0.052, 0.019
    fr = [(0, -d), (0, d), (0.006, d + 0.004), (st - 0.006, d + 0.004), (st, d)]
    p = [(a - st, 0, -b + st), (a - st, 0, b - st), (-a + st, 0, b - st), (-a + st, 0, -b + st)]
    m.add(sweep(p, (0, 1, 0), fr, closed=True), mat, tint, lump=1)
    m.add(sweep([(-x, y, z) for x, y, z in p], (0, -1, 0), fr, closed=True), mat, tint, lump=1)
    cuts = [-b + st, b - st] if h < 1.0 else [-b + st, -b + st + (h - 2 * st) * 0.44, b - st]
    for z in cuts[1:-1]:
        m.add(box((2 * (a - st), 2 * d + 0.006, 0.055), 0), mat, tint, (0, 0, z), drop=lambda p, n: abs(n[0]) > 0.8, lump=1)
    V, F, T = [], [], []
    x = a - st
    for z0, z1 in zip(cuts[:-1], cuts[1:]):
        n = max(3, round((z1 - z0) / 0.074))
        for i in range(n):
            z = z0 + (z1 - z0) * (i + 0.5) / n
            q = [(-x, -d, z - 0.026), (x, -d, z - 0.026), (x, d, z + 0.026), (-x, d, z + 0.026)]
            for s in (0.004, -0.004):
                c = len(V)
                V += [(p[0], p[1] - s, p[2] + s) for p in q]
                F.append([c, c + 1, c + 2, c + 3] if s > 0 else [c + 3, c + 2, c + 1, c])
    m.add(raw(V, F), mat, tuple(0.96 * v for v in tint), grain="x", lump=2)
    for s in (-1, 1):
        m.add(box((0.02, 0.012, 0.10), 0), "brass", tuple(0.7 * v for v in GOLD), (a - 0.026, s * (d + 0.008), 0.02), lump=3)
    return m.done(0.45, 0.07)


@model
def lattice(k, w, h, tint=TEAK):
    """Stepped brocade: frames within frames, tied to each other by short bars, a round eye in the middle."""
    m = Model(k)
    t, d = 0.026, 0.045
    bars = []

    def rect(a, b, q=t):
        bars.extend([((0, 0, b), (2 * a + q, d, q)), ((0, 0, -b), (2 * a + q, d, q)), ((a, 0, 0), (q, d, 2 * b - q)), ((-a, 0, 0), (q, d, 2 * b - q))])
    n = max(1, round(w / (h * 0.95)))
    cw = (w - 0.02) / n
    for i in range(n):
        x0 = -w / 2 + 0.01 + cw * (i + 0.5)
        s = len(bars)
        A, H = cw / 2 - 0.02, h / 2 - 0.02
        rect(A, H, 0.045)
        g = 0.15
        L = [(A - g * j, H - g * j) for j in range(1, 4) if min(A, H) - g * j > 0.12]
        for j, (a, b) in enumerate(L):
            rect(a, b)
            pa, pb = (A, H) if j == 0 else L[j - 1]
            ts = (0.0, 0.62, -0.62) if j % 2 == 0 else (0.33, -0.33)
            for f in ts:
                for q in (-1, 1):
                    bars.append(((f * a, 0, q * (b + pb) / 2), (t, d * 0.9, pb - b - t)))
                    bars.append(((q * (a + pa) / 2, 0, f * b), (pa - a - t, d * 0.9, t)))
        a, b = L[-1]
        r = min(a, b) * 0.62
        m.add(sweep([(x0 + math.cos(-q) * r, 0, math.sin(-q) * r) for q in np.arange(12) / 12 * 2 * math.pi], (0, 1, 0), [(0.0, -0.018), (0, 0.018), (0.024, 0.018), (0.024, -0.018), (0, -0.018)], closed=True), "darkwood", tint, lump=2)
        for q in (-1, 1):
            bars.append(((q * (a + r) / 2, 0, 0), (a - r - t + 0.05, d * 0.8, t)))
            bars.append(((0, 0, q * (b + r) / 2), (t, d * 0.8, b - r - t + 0.05)))
        for j in range(s, len(bars)):
            c, z = bars[j]
            bars[j] = ((c[0] + x0, c[1], c[2]), z)
    bars = [q for q in bars if min(q[1]) > 0.004]
    m.add(boxes(bars), "darkwood", tint, grain="x", lump=1)
    return m.done(0.3, 0.1)


# ====================================================================== walls and roofs

def frame_panel(r, c, ux, n, w, h, mat, tint, out=0.018, wd=0.05):
    """A raised bead round a panel on a wall: centre c, along ux, facing n."""
    c, ux, n = [np.asarray(q, float) for q in (c, ux, n)]
    if np.cross(n, ux)[2] < 0:
        ux = -ux
    a, b = ux * w / 2, np.array([0, 0, h / 2])
    p = [c - a - b, c + a - b, c + a + b, c - a + b]
    r.add(sweep(p, n, [(-wd, 0), (-wd * 0.8, out), (-wd * 0.2, out), (0, 0)], closed=True), mat, tint, lump="p%.0f%.0f" % (n[0], n[1]))


def coping(r, x0, y0, x1, y1, z, t=0.07, over=0.045, mat="concrete", tint=None):
    """Capping stones along a low wall, laid in lengths, a moulding under them."""
    L = max(x1 - x0, y1 - y0)
    ax = 0 if x1 - x0 >= y1 - y0 else 1
    n = max(1, round(L / 1.6)) if min(x1 - x0, y1 - y0) < 0.8 else 1
    X0, Y0, X1, Y1 = x0 - over, y0 - over, x1 + over, y1 + over
    it = []
    for i in range(n):
        f0, f1 = i / n, (i + 1) / n
        g = 0.003 if n > 1 else 0
        if ax == 0:
            a, b = X0 + (X1 - X0) * f0 + g, X0 + (X1 - X0) * f1 - g
            it.append((((a + b) / 2, (Y0 + Y1) / 2, z + t / 2), (b - a, Y1 - Y0, t)))
        else:
            a, b = Y0 + (Y1 - Y0) * f0 + g, Y0 + (Y1 - Y0) * f1 - g
            it.append((((X0 + X1) / 2, (a + b) / 2, z + t / 2), (X1 - X0, b - a, t)))
    r.add(boxes(it, 0.014), mat, tint or STONE, drop=UNDER)
    r.add(sweep([(x0, y0, z), (x0, y1, z), (x1, y1, z), (x1, y0, z)], Z3, [(0.022, 0), (0.022, -0.022), (0.006, -0.045), (0, -0.045)], closed=True), S, CREAM)


def parapet(k, x0, y0, x1, y1, z0, z1, below=0.0, panels=True, surface="concrete", tint=WHITE):
    """A rendered parapet with sunk panels and a stone cap. z1: the top of the wall under its cap."""
    k.slab(x0, y0, x1, y1, z0 - below, z1, S, tint, surface=surface)
    with Run(k, "main", 0.7) as r:
        coping(r, x0, y0, x1, y1, z1)
        ax = 0 if x1 - x0 >= y1 - y0 else 1
        L = (x1 - x0, y1 - y0)[ax]
        r.add(sweep([(x0, y0, z0), (x0, y1, z0), (x1, y1, z0), (x1, y0, z0)], Z3, [(0, 0.17), (0.014, 0.155), (0.014, 0)], closed=True), S, CREAM)
        if panels and L > 1.0 and z1 - z0 > 0.6:
            n = max(1, round(L / 2.1))
            h = z1 - z0 - 0.42
            for i in range(n):
                c = (x0, y0)[ax] + L * (i + 0.5) / n
                for s in (-1, 1):
                    if ax == 0:
                        frame_panel(r, (c, y0 if s < 0 else y1, z0 + 0.235 + h / 2), (1, 0, 0), (0, s, 0), L / n - 0.28, h, S, CREAM)
                    else:
                        frame_panel(r, (x0 if s < 0 else x1, c, z0 + 0.235 + h / 2), (0, 1, 0), (s, 0, 0), L / n - 0.28, h, S, CREAM)


SKIRT = [(0, 0.15), (0.010, 0.145), (0.018, 0.125), (0.018, 0)]
CROWN = [(0.10, 0), (0.10, -0.018), (0.066, -0.032), (0.030, -0.074), (0.016, -0.112), (0, -0.112)]


def around(r, rect, z, prof, mat, tint, gaps=(), inside=True, **kw):
    """A moulding round a rectangle, inside a room or outside a building, broken at the gaps: (x, y, width)."""
    x0, y0, x1, y1 = rect
    P = [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]
    if not inside:
        P = P[::-1]
    P = [np.array([x, y, z]) for x, y in P]
    cut = []  # every stretch of the loop, in order, as (t0, t1) along each side
    any_gap = False
    for i in range(4):
        a, b = P[i], P[(i + 1) % 4]
        L = np.linalg.norm(b - a)
        d = (b - a) / L
        g = []
        for x, y, w in gaps:
            q = np.array([x, y, z]) - a
            s = float(q @ d)
            if abs(np.cross(d, q)[2]) < 0.35 and -0.01 < s < L + 0.01:
                g.append((max(0.0, s - w / 2), min(L, s + w / 2)))
        g.sort()
        at = 0.0
        out = []
        for lo, hi in g:
            if lo > at + 1e-3:
                out.append((at, lo))
            at = max(at, hi)
        if at < L - 1e-3:
            out.append((at, L))
        any_gap |= bool(g)
        cut.append((a, d, L, out))
    if not any_gap:
        r.add(sweep(P, Z3, prof, closed=True), mat, tint, **kw)
        return
    lines, cur = [], None
    for a, d, L, out in cut:
        for lo, hi in out:
            if lo < 1e-6 and cur is not None:
                cur.append(a + d * hi)
            else:
                if cur is not None:
                    lines.append(cur)
                cur = [a + d * lo, a + d * hi]
            if hi < L - 1e-6:
                lines.append(cur)
                cur = None
    if cur is not None:
        if lines and np.linalg.norm(lines[0][0] - P[0]) < 1e-6:
            lines[0] = cur + lines[0][1:]
        else:
            lines.append(cur)
    for q in lines:
        r.add(sweep(q, Z3, prof), mat, tint, **kw)


def beam(r, a, b, w, h, mat="darkwood", tint=TEAK, corbel=0.0):
    """A ceiling beam whose top runs from a to b, its lower edges chamfered; corbels carry the ends."""
    c = min(0.022, w * 0.22)
    prof = [(-w / 2, 0), (-w / 2, -h + c), (-w / 2 + c, -h), (w / 2 - c, -h), (w / 2, -h + c), (w / 2, 0)]
    # sweep looks along +z, so hang it: walk the profile the other way
    r.add(sweep([a, b], Z3, prof[::-1]), mat, tint)
    if corbel:
        a, b = np.asarray(a, float), np.asarray(b, float)
        d = (b - a) / np.linalg.norm(b - a)
        s = np.cross(Z3, d)
        for p, e in ((a, d), (b, -d)):
            O = [(0, -h), (corbel, -h), (corbel * 0.94, -h - 0.05), (corbel * 0.62, -h - 0.075), (corbel * 0.5, -h - 0.14), (corbel * 0.2, -h - 0.17), (0, -h - 0.21)]
            V = [p + e * x + s * q * w * 0.42 + np.array([0, 0, z]) for q in (-1, 1) for x, z in O]
            r.add(raw(V, _slab(len(O)), fix=True), mat, tint, grain="x")


def slats(r, path_a, path_b, n, size, mat, tint):
    """n boxes set out from a to b."""
    a, b = np.asarray(path_a, float), np.asarray(path_b, float)
    r.add(boxes([(a + (b - a) * (i + 0.5) / n, size) for i in range(n)]), mat, tint)


@model
def rafter(k, L, w, h, tint=TEAK):
    """A rafter tail: x from 0 (at the wall) to L, the end cut to an ogee. Top at z = 0."""
    m = Model(k)
    O = [(0, 0), (L, 0), (L, -h * 0.38), (L - 0.03, -h * 0.55), (L - 0.075, -h * 0.62), (L - 0.10, -h * 0.92), (L - 0.16, -h), (0, -h)]
    V = [(x, s * w / 2, z) for s in (-1, 1) for x, z in O]
    m.add(raw(V, _slab(len(O)), fix=True), "darkwood", tint, grain="x", drop=lambda p, n: n[2] > 0.8 or n[0] < -0.8, lump=1)
    return m.done(0)


@model
def owl_tail(k):
    """The curled fish tail at the end of a ridge, brass, biting the tile."""
    m = Model(k)
    O = [(-0.30, 0), (0.34, 0), (0.36, 0.20), (0.30, 0.42), (0.36, 0.60), (0.52, 0.72), (0.66, 0.74), (0.62, 0.86), (0.44, 0.95), (0.22, 0.90), (0.06, 0.74), (0.0, 0.52),
         (-0.06, 0.36), (-0.20, 0.30), (-0.34, 0.33), (-0.44, 0.24), (-0.36, 0.14)]
    V = [(x, s * 0.065, z) for s in (-1, 1) for x, z in O]
    m.add(raw(V, _slab(len(O)), fix=True).bevel(0.02, 1), "brass", GOLD, lump=1)
    for i, (x, z) in enumerate(((0.16, 0.18), (0.18, 0.36), (0.17, 0.54), (0.24, 0.70), (0.40, 0.81))):
        for s in (-1, 1):
            m.add(tube([(x - 0.12, s * 0.068, z - 0.03), (x, s * 0.078, z + 0.03), (x + 0.10, s * 0.068, z - 0.04)], [0.006, 0.013, 0.006], 5, caps=False), "brass", tuple(1.15 * q for q in GOLD), lump=2)
    for s in (-1, 1):
        m.add(lathe([(0.032, 0), (0.026, 0.018), (0.0, 0.026)], 8, 60, caps=False), "brass", tuple(1.2 * q for q in GOLD), (-0.18, s * 0.06, 0.19), rot_x(-90 * s), lump=2)
    return m.done(0.4, 0.2)


def stair(k, a, b, w, mat, tint, n, nose=0.025):
    """Treads with a rounded nosing over a riser set back. a (low) to b (high): the line of the nosings."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    d = b - a
    L = math.hypot(d[0], d[1])
    yaw = math.degrees(math.atan2(d[1], d[0])) - 90
    R = rot_z(yaw)
    run, rise = L / n, d[2] / n
    m = Model(k)
    open_ = abs(d[2]) >= 1.4
    tr, rs = [], []
    for i in range(n):
        y = run * (i + 0.5)
        zt = rise * (i + 1)
        tr.append(((0, y - nose / 2, zt - 0.03), (w, run + nose, 0.06)))
        zb = min(0.0, zt - 0.5) if not open_ else zt - 0.6
        rs.append(((0, y + 0.012, (zt - 0.06 + zb) / 2), (w - 0.04, run, zt - 0.06 - zb)))
    m.add(boxes(tr, 0.014), mat, tint, drop=lambda p, q: q[1] > 0.8 or q[2] < -0.8, lump=1)
    m.add(boxes(rs), mat, tuple(0.92 * q for q in tint), drop=lambda p, q: q[1] > 0.8 or q[2] > 0.8 or (q[2] < -0.8 and not open_), lump=2)
    keep = (k.kind, k.lm)
    k.kind, k.lm = "main", 0.75
    m.done(0.25, 0.1).place(a, R, shift=False)
    k.kind, k.lm = keep


# ====================================================================== timber decks, thatch

SEAMS = [0.0615 + i / 9 for i in range(9)]  # where the planks layer has its joints (u)


def decking(k, x0, y0, x1, y1, z, t=0.045, along="y", tint=(0.56, 0.52, 0.47), seed=0, over=0.03, gap=0.012, lm=0.8, sag=0.006, kind="main"):
    """Boards laid across a deck that runs `along` an axis, each its own plank out of the texture: a gap
    between, ends not quite in line, one or two sprung."""
    rng = np.random.default_rng(seed)
    P = 2.0 / 9
    lo, hi, c0, c1 = (y0, y1, x0, x1) if along == "y" else (x0, x1, y0, y1)
    n = max(1, round((hi - lo) / P))
    p = (hi - lo) / n
    m = Model(k)
    V, F, U = [], [], []
    for i in range(n):
        s = lo + p * (i + 0.5)
        h = z + rng.uniform(-sag, sag * 0.4)
        a, b = c0 - over + rng.uniform(-0.02, 0.02), c1 + over + rng.uniform(-0.02, 0.02)
        w = p / 2 - gap / 2
        q = rng.uniform(-0.004, 0.004)
        c = len(V)
        e = 0.006
        pts = [(-w, -t), (-w, -e), (-w + e, 0), (w - e, 0), (w, -e), (w, -t)]
        for u in (a, b):
            V += [(u, s + y, h + z_ + q * y / w) if along == "y" else (s - y, u, h + z_ + q * y / w) for y, z_ in pts]
        sm = SEAMS[rng.integers(9)] * 2.0
        off = rng.uniform(0, 2)
        for j in range(5):
            f = [c + j, c + j + 6, c + j + 7, c + j + 1]
            F.append(f)
            U.append(np.array([(sm + 0.012 + (pts[g % 6 if g < 6 else g - 6][0] + w) * 0.93, off + (0 if g < 6 else b - a)) for g in (j, j + 6, j + 7, j + 1)]))
        F.append([c + 5 - j for j in range(6)][::-1][::-1])
        U.append(np.array([(sm + 0.012 + (pts[5 - j][0] + w), off + pts[5 - j][1]) for j in range(6)]))
        F.append([c + 6 + j for j in range(6)])
        U.append(np.array([(sm + 0.012 + (pts[j][0] + w), off + pts[j][1]) for j in range(6)]))
    pc = raw(V, F, 20)
    pc.fuv = U
    m.add(pc, "planks", tint, lump=1)
    keep = (k.kind, k.lm)
    k.kind, k.lm = kind, lm
    m.done(0).place((0, 0, 0), shift=False)
    k.kind, k.lm = keep


def thatch(k, p, w, d, rise, g, seed):
    """Palm thatch in courses, ragged at every lower edge, on bamboo rafters. g: half the ridge."""
    rng = np.random.default_rng(seed)
    x, y, z = p
    m = Model(k)
    n = 5
    sag = 0.10

    def at(t, side, s, up=0.0):
        """Point on the roof: t up the slope, s 0..1 along that side at that height, lifted by up."""
        hx, hy = w / 2 * (1 - t) + g * t, d / 2 * (1 - t) + 0.02 * t
        c = [(-hx, -hy), (hx, -hy), (hx, hy), (-hx, hy)]
        a, b = np.array(c[side]), np.array(c[(side + 1) % 4])
        q = a + (b - a) * s
        o = [(0, -1), (1, 0), (0, 1), (-1, 0)][side]
        return np.array([x + q[0] + o[0] * up * 0.5, y + q[1] + o[1] * up * 0.5, z + rise * t - sag * 4 * t * (1 - t) + up])
    for i in range(n):
        t0, t1 = i / n, (i + 1) / n
        V, F, U = [], [], []
        for side in range(4):
            L0 = np.linalg.norm(at(t0, side, 1) - at(t0, side, 0))
            cols = max(4, round(L0 / 0.24))
            c = len(V)
            j0 = rng.uniform(-0.05, 0.035, cols + 1)
            for j in range(cols + 1):
                s = j / cols
                lo = t0 - 0.035 + j0[j] * 0.7
                V += [at(max(lo, -0.09), side, s, 0.02), at(max(lo, -0.09) + 0.004, side, s, 0.085 + rng.uniform(-0.012, 0.012)), at((t0 + t1) / 2, side, s, 0.075 + rng.uniform(-0.01, 0.01)), at(min(t1 + 0.03, 1.0), side, s, 0.03)]
            sl = np.linalg.norm(at(t1, side, 0.5) - at(t0, side, 0.5))
            for j in range(cols):
                a, b = c + j * 4, c + (j + 1) * 4
                u0, u1 = L0 * j / cols, L0 * (j + 1) / cols
                for q, (v0, v1) in enumerate(((0.0, 0.05), (0.05, 0.05 + sl / 2), (0.05 + sl / 2, 0.08 + sl))):
                    F.append([a + q, b + q, b + q + 1, a + q + 1])
                    U.append(np.array([(u0, v0), (u1, v0), (u1, v1), (u0, v1)]) + [0, i * 0.61])
        pc = raw(V, F, 40)
        pc.fuv = U
        m.add(pc, "thatch", tuple(np.array(WHITE) * rng.uniform(0.92, 1.12)))
    # the ridge: a bundle lashed down
    m.add(tube([(x - g - 0.15, y, z + rise + 0.02), (x, y, z + rise + 0.05), (x + g + 0.15, y, z + rise + 0.02)], 0.13, 8, flat=0.8), "thatch", (0.44, 0.40, 0.34), grain="swap")
    for q in np.linspace(-g, g, 5):
        m.add(tube([(x + q, y - 0.16, z + rise - 0.1), (x + q, y, z + rise + 0.17), (x + q, y + 0.16, z + rise - 0.1)], 0.018, 5, caps=False), "darkwood", (0.34, 0.28, 0.25), lump=5)
    # underneath: the leaf seen from below, bamboo rafters, a ring beam
    for side in range(4):
        q = [at(0, side, 0), at(0, side, 1), at(1, side, 1), at(1, side, 0)]
        f = [0, 3, 2, 1] if np.linalg.norm(q[2] - q[3]) > 1e-3 else [0, 2, 1]
        pc = raw([v - [0, 0, 0.0] for v in q], [f])
        m.add(pc, "thatch", (0.34, 0.31, 0.27))
        L = np.linalg.norm(q[1] - q[0])
        for s in (np.arange(max(2, round(L / 1.15))) + 0.5) / max(2, round(L / 1.15)):
            m.add(tube([at(0.0, side, s, -0.05), at(0.94, side, 0.5 + (s - 0.5) * 0.9, -0.05)], 0.034, 6, caps=False), "palm_bark", (0.62, 0.50, 0.28), lump="r%d" % side)
        i = at(0.12, side, 0, -0.10), at(0.12, side, 1, -0.10)
        m.add(tube([i[0], i[1]], 0.05, 7), "palm_bark", (0.55, 0.44, 0.26), lump="b")
    keep = (k.kind, k.lm)
    k.kind, k.lm = "main", 0.6
    m.done(0).place((0, 0, 0), shift=False)
    k.kind, k.lm = keep


@model
def pile(k, h, r=0.15, seed=0):
    """A mooring pile: worn round at the top, checked, a rope burn, iron hoop. Origin at the waterline's foot."""
    m = Model(k)
    rng = np.random.default_rng(seed)
    z = [0, h * 0.5, h - 0.34, h - 0.32, h - 0.27, h - 0.25, h - 0.05, h]
    q = [1.06, 1.0, 1.0, 0.95, 0.95, 1.0, 0.98, 0.84]
    n = 10
    w = rng.uniform(0.94, 1.06, n)
    rings = [[(math.cos(a) * r * s * w[i], math.sin(a) * r * s * w[i], zz) for i, a in enumerate(np.arange(n) / n * 2 * math.pi)] for zz, s in zip(z, q)]
    p = loft(rings, cap0=False)
    p.uv = lathe([(r, 0), (r, 1)], 6).uv
    m.add(p, "palm_bark", (0.36, 0.33, 0.30))
    return m.done(0.4, 0.2)


@model
def bollard_lamp(k, h):
    """The pier's lamp standard: a turned post, four ribs, a glass under a hat."""
    m = Model(k)
    c = (0.14, 0.2, 0.2)
    m.add(lathe([(0.12, 0), (0.12, 0.04), (0.10, 0.06), (0.09, 0.22), (0.10, 0.24), (0.05, 0.32), (0.043, h * 0.55), (0.055, h * 0.56), (0.055, h * 0.57), (0.038, h * 0.585), (0.034, h - 0.42), (0.06, h - 0.40), (0.06, h - 0.38), (0.03, h - 0.36)], 10, 38, caps=False), "paint_metal", c)
    m.add(lathe([(0.07, h - 0.36), (0.105, h - 0.31), (0.125, h - 0.12), (0.10, h - 0.05)], 10, 60, caps=False), "emissive", (0.5, 0.45, 0.36), emit=0.7)
    m.add(lathe([(0.16, h - 0.07), (0.17, h - 0.055), (0.10, h + 0.02), (0.035, h + 0.06), (0.03, h + 0.09), (0.0, h + 0.12)], 10, 34), "paint_metal", c)
    for q in range(4):
        a = q * math.pi / 2 + 0.4
        m.add(tube([(math.cos(a) * s, math.sin(a) * s, z) for s, z in ((0.075, h - 0.36), (0.115, h - 0.31), (0.135, h - 0.12), (0.12, h - 0.05))], 0.008, 4, caps=False), "paint_metal", c)
    return m.done(0.35, 0.15)


@model
def ladder(k, h=1.15):
    """Pool steps in polished steel. Origin on the coping's edge, the water toward -y."""
    m = Model(k)
    c = (0.62, 0.63, 0.66)
    for s in (-1, 1):
        m.add(tube([(s * 0.24, 0.36, 0.0), (s * 0.24, 0.36, 0.55), (s * 0.24, 0.24, 0.74), (s * 0.24, 0.02, 0.74), (s * 0.24, -0.10, 0.60), (s * 0.24, -0.10, -h)], 0.021, 7, smooth_path=2), "galv", c)
        m.add(lathe([(0.05, 0), (0.05, 0.012), (0.022, 0.016)], 10, caps=False), "galv", c, (s * 0.24, 0.36, 0.0))
    for i in range(4):
        m.add(box((0.46, 0.09, 0.025), 0.008, 1), "galv", c, (0, -0.10, -0.16 - i * 0.26))
    return m.done(0.3, 0.15)


# ====================================================================== the Pavilion

def bands(k, cx, cy, w, z0, course, n, ops, first=1, out=0.035):
    """Every other course of a square building (half width w) stands proud of the wall, its edges eased,
    stopping at the openings. ops: (x, y, width, sill, head) on any wall."""
    with Run(k, "main", 0.8) as r:
        for side in range(4):
            o = np.array([(0, -1, 0), (1, 0, 0), (0, 1, 0), (-1, 0, 0)][side], float)
            u = np.cross(Z3, o)
            c = np.array([cx, cy, 0]) + o * w
            holes = [((np.array([x, y, 0]) - c) @ u, ow / 2 + 0.12, s - 0.13, h + 0.12) for x, y, ow, s, h in ops if abs((np.array([x, y, 0]) - c) @ o) < 0.5]
            for i in range(first, n, 2):
                lo, hi = z0 + course * i + 0.012, z0 + course * (i + 1) - 0.012
                xs = sorted({-w - out, w + out} | {q for s, hw, _, _ in holes for q in (s - hw, s + hw)})
                rects = []
                for a, b in zip(xs[:-1], xs[1:]):
                    m = (a + b) / 2
                    zs = [(lo, hi)]
                    for s, hw, h0, h1 in holes:
                        if abs(m - s) < hw:
                            zs = [q for z_0, z_1 in zs for q in ((z_0, min(z_1, z0 + h0)), (max(z_0, z0 + h1), z_1)) if q[1] - q[0] > 0.04]
                    for q in zs:
                        if rects and abs(rects[-1][1] - a) < 1e-6 and rects[-1][2] == q:
                            rects[-1][1] = b
                        else:
                            rects.append([a, b, q])
                V, F = [], []
                e = 0.012
                for a, b, (z_0, z_1) in rects:
                    j = len(V)
                    ca, cb = a <= -w - out + 1e-6, b >= w + out - 1e-6  # corners are mitred with the next wall
                    for d, g in ((0.0, 0.0), (out - e, 0.0), (out, e)):
                        for x, y in ((a, z_0), (b, z_0), (b, z_1), (a, z_1)):
                            sx = (g if x == a else -g) if not (ca if x == a else cb) else ((out - d) if x == a else -(out - d))
                            V.append(c + u * (x + sx) + o * d + np.array([0, 0, y + (g if y == z_0 else -g)]))
                    F += [[j + 8, j + 9, j + 10, j + 11]] + [[j + p * 4 + q, j + p * 4 + (q + 1) % 4, j + (p + 1) * 4 + (q + 1) % 4, j + (p + 1) * 4 + q] for p in (0, 1) for q in range(4)
                                                             if not ((q == 3 and ca) or (q == 1 and cb))]
                if V:
                    pc = raw(V, F, 20)
                    pc.uv = lambda P, nm: np.stack([P @ np.abs(u), P[:, 2]], 1)
                    r.add(pc, "stripe", WHITE)


def dentils(r, x0, y0, x1, y1, z, size, pitch, mat, tint):
    """A row of small blocks under a cornice, all round."""
    it = []
    sx, sy, sz = size
    for a, b, ax, o in ((x0, x1, 0, y0 - sy / 2), (x0, x1, 0, y1 + sy / 2), (y0, y1, 1, x0 - sy / 2), (y0, y1, 1, x1 + sy / 2)):
        n = round((b - a) / pitch)
        for i in range(n):
            q = a + (b - a) * (i + 0.5) / n
            it.append(((q, o, z - sz / 2), (sx, sy, sz)) if ax == 0 else ((o, q, z - sz / 2), (sy, sx, sz)))
    r.add(boxes(it), mat, tint, drop=lambda p, n: n[2] > 0.8)


@model
def dome(k, R=2.5, h=2.55):
    """The gilded dome: sixteen melon ribs on a drum with blind arches, a lotus collar, a spire."""
    m = Model(k)
    n = 32
    g = (0.66, 0.56, 0.30)
    m.add(lathe([(2.98, 0), (2.98, 0.10), (2.90, 0.16), (2.90, 0.24), (2.68, 0.30), (2.62, 0.34), (2.62, 0.96), (2.70, 1.00), (2.84, 1.08), (2.84, 1.16), (2.74, 1.22), (2.56, 1.24)], n, 32, caps=False), S, WHITE)
    for i in range(16):
        a = i / 16 * 360
        Q = rot_z(a)
        m.add(box((0.16, 0.09, 0.64), 0.014, 1), S, WHITE, Q @ np.array([0, -2.655, 0.65]), Q, lump=1)
        q = rot_z(a + 11.25)
        A = [(-0.21, 0.0), (0.21, 0.0), (0.21, 0.24), (0.14, 0.37), (0, 0.45), (-0.14, 0.37), (-0.21, 0.24)]
        m.add(raw([(x, -2.614, 0.42 + z) for x, z in A], [list(range(7))]), "stripe", (0.42, 0.46, 0.52), (0, 0, 0), q, lump=2, uvs=0.01)
    t = np.linspace(0, math.pi / 2 * 0.97, 10)
    V, F = [], []
    N = 64
    for a in t:
        r = R * math.cos(a) ** 0.90
        for j in range(N):
            f = abs(math.sin(j / N * 16 * math.pi))
            q = r * (0.945 + 0.055 * f ** 0.7)
            V.append((math.cos(j / N * 2 * math.pi) * q, math.sin(j / N * 2 * math.pi) * q, h * math.sin(a)))
    for i in range(len(t) - 1):
        for j in range(N):
            F.append([i * N + j, i * N + (j + 1) % N, (i + 1) * N + (j + 1) % N, (i + 1) * N + j])
    m.add(raw(V, F, 50), "brass", g, (0, 0, 1.22))
    m.add(lathe([(0.52, 0), (0.60, 0.06), (0.50, 0.14), (0.26, 0.20), (0.13, 0.30), (0.10, 0.42), (0.25, 0.56), (0.28, 0.68), (0.20, 0.80), (0.08, 0.90), (0.06, 1.0), (0.11, 1.08), (0.05, 1.18), (0.03, 1.6), (0.0, 1.75)], 14, 45, caps=False), "brass", g, (0, 0, 1.22 + h - 0.12))
    return m.done(0.4, 0.4)


@model
def corner_urn(k):
    m = Model(k)
    g = (0.62, 0.52, 0.28)
    m.add(box((0.62, 0.62, 0.10), 0.02, 1), S, WHITE, (0, 0, 0.05), drop=UNDER)
    m.add(lathe([(0.24, 0.10), (0.26, 0.14), (0.15, 0.20), (0.12, 0.28), (0.27, 0.40), (0.33, 0.56), (0.30, 0.70), (0.17, 0.84), (0.10, 0.90), (0.13, 0.96), (0.05, 1.06), (0.0, 1.22)], 14, 45, caps=False), "brass", g)
    return m.done(0.4, 0.2)


@model
def altar(k):
    """A long rosewood altar with upturned ends and a cloud-carved apron, a brass bowl on it."""
    m = Model(k)
    t = (0.55, 0.55, 0.55)
    m.add(box((2.6, 0.7, 0.07), 0.016, 1), "rosewood", t, (0, 0, 0.955), grain="x")
    for s in (-1, 1):
        m.add(raw([(s * x, y, z) for y in (-0.35, 0.35) for x, z in ((1.24, 0.99), (1.32, 0.99), (1.40, 1.10), (1.34, 1.11), (1.29, 1.03))], _slab(5), fix=True).bevel(0.008, 1), "rosewood", t)
        m.add(box((0.10, 0.62, 0.92), 0.012, 1), "rosewood", t, (s * 1.12, 0, 0.46), grain="z", drop=UNDER)
    m.add(box((2.14, 0.52, 0.74), 0), "rosewood", tuple(0.8 * q for q in t), (0, 0, 0.50))
    for y in (-1, 1):
        O = [(-1.07, 0.0), (1.07, 0.0), (1.07, -0.22), (0.92, -0.24), (0.84, -0.15), (0.62, -0.13), (0.50, -0.19), (0.30, -0.10), (0, -0.16), (-0.30, -0.10), (-0.50, -0.19), (-0.62, -0.13), (-0.84, -0.15), (-0.92, -0.24), (-1.07, -0.22)]
        m.add(raw([(x, y * 0.30 + q * 0.018, 0.92 + z) for q in (-1, 1) for x, z in O], _slab(len(O)), fix=True), "rosewood", tuple(1.2 * q for q in t), grain="x")
    m.add(lathe([(0.30, 0), (0.30, 0.05), (0.09, 0.12), (0.12, 0.18), (0.36, 0.34), (0.50, 0.62), (0.52, 0.80), (0.42, 0.98), (0.47, 1.04), (0.44, 1.05), (0.36, 0.96), (0.40, 0.70), (0.0, 0.50)], 20, 40, caps=False), "brass", GOLD, (0, 0, 0.99))
    return m.done(0.5, 0.3)


# ====================================================================== the garden

def edging(k, L, R_, z_in, skip, tint, mat="concrete"):
    """Kerb stones down both sides of a path: L and R_ are its edges (points on the ground), left and right.
    None where skip(point) says another way joins."""
    V, F, U = [], [], []
    for e, o in ((np.asarray(L, float), np.asarray(R_, float)), (np.asarray(R_, float), np.asarray(L, float))):
        a = (o - e) * [1, 1, 0]
        a /= np.linalg.norm(a, axis=1, keepdims=True)
        prof = [(-0.13, -0.16), (-0.13, 0.022), (-0.11, 0.036), (0.015, 0.036), (0.03, 0.022), (0.03, -0.02)]
        c, n = len(V), len(prof)
        s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(e, axis=0), axis=1))])
        V += [e[i] + a[i] * x + np.array([0, 0, z + z_in]) for i in range(len(e)) for x, z in prof]
        for i in range(len(e) - 1):
            if skip((e[i] + e[i + 1]) / 2):
                continue
            for j in range(n - 1):
                f = [c + i * n + j, c + (i + 1) * n + j, c + (i + 1) * n + j + 1, c + i * n + j + 1]
                p = [V[q] for q in f]
                nm = np.cross(p[1] - p[0], p[3] - p[0])
                want = np.array([0, 0, 1.0]) if j in (1, 2, 3) else a[i] * (-1 if j == 0 else 1)
                g = [0, 1, 2, 3] if nm @ want > 0 else [3, 2, 1, 0]
                uv = [(s[i], j * 0.1), (s[i + 1], j * 0.1), (s[i + 1], j * 0.1 + 0.1), (s[i], j * 0.1 + 0.1)]
                F.append([f[q] for q in g])
                U.append(np.array([uv[q] for q in g]))
    pc = raw(V, F, 40)
    pc.fuv = U
    with Run(k, "main", 0.6, lump=False) as r:
        r.add(pc, mat, tint)


def ring(cx, cy, z, R, n):
    a = np.arange(n) / n * 2 * math.pi
    return [(cx + math.cos(q) * R, cy + math.sin(q) * R, z) for q in a]


@model
def pier_cap(k, s, ball=True):
    """The cap of a gate pier: a moulded slab and a stone ball on a neck."""
    m = Model(k)
    m.add(box((s + 0.06, s + 0.06, 0.05), 0.0), S, WHITE, (0, 0, 0.025))
    m.add(box((s + 0.14, s + 0.14, 0.08), 0.022, 1), "concrete", STONE, (0, 0, 0.09), drop=UNDER)
    if ball:
        m.add(lathe([(0.17, 0.13), (0.17, 0.16), (0.08, 0.20), (0.08, 0.23), (0.15, 0.27), (0.20, 0.36), (0.20, 0.42), (0.14, 0.51), (0.05, 0.55), (0.0, 0.56)], 14, 45, caps=False), "granite", (0.62, 0.60, 0.57))
    return m.done(0.4, 0.15)


@model
def gnomon(k):
    """The sundial's blade: a gilt fin on scrolls, y from -0.9 (tip of the shadow) to 0.75."""
    m = Model(k)
    O = [(-0.90, 0), (0.75, 0), (0.75, 0.90), (0.66, 0.86), (0.40, 0.70), (0.58, 0.50), (0.58, 0.16), (0.44, 0.08), (0.20, 0.14), (0.24, 0.34), (0.10, 0.50), (-0.80, 0.055)]
    m.add(raw([(s * 0.028, y, z) for s in (-1, 1) for y, z in O], _slab(len(O)), fix=True).bevel(0.007, 1), "brass", GOLD, lump=1)
    m.add(box((0.16, 1.70, 0.03), 0.008, 1), "brass", GOLD, (0, -0.07, 0.012), drop=UNDER)
    return m.done(0.3, 0.2)


@model
def bargeboard_truss(k, span, rise):
    """A plain king-post truss, open to the room. Tie beam's underside at z = 0, centred."""
    m = Model(k)
    t = TEAK
    a = span / 2
    m.add(box((span, 0.14, 0.18), 0.010, 1), "darkwood", t, (0, 0, 0.09), grain="x")
    m.add(box((0.14, 0.12, rise - 0.22), 0.010, 1), "darkwood", t, (0, 0, 0.18 + (rise - 0.22) / 2), grain="z")
    L = math.hypot(a, rise - 0.16)
    g = math.degrees(math.atan2(rise - 0.16, a))
    for s in (-1, 1):
        R = rot_y(s * g)
        m.add(box((L, 0.12, 0.14), 0.010, 1), "darkwood", t, (s * a / 2, 0, 0.14 + (rise - 0.16) / 2), R, grain="x")
        b0, b1 = np.array([s * 0.05, 0, 0.42]), np.array([s * a * 0.46, 0, 0.12 + (rise - 0.16) * 0.52])
        c = (b0 + b1) / 2
        h = math.degrees(math.atan2(b1[2] - b0[2], abs(b1[0] - b0[0])))
        m.add(box((np.linalg.norm(b1 - b0), 0.09, 0.10), 0.008, 1), "darkwood", t, c, rot_y(-s * h), grain="x")
    return m.done(0.3, 0.2)


@model
def surfboard(k, tint):
    m = Model(k)
    n, w, L = 12, 0.27, 2.35
    rings = []
    for i in range(9):
        t = i / 8
        q = w * (math.sin(math.pi * (0.06 + 0.90 * t ** 0.86)) ** 0.62)
        rings.append([(math.sin(a) * 0.036 * (0.5 + 0.5 * math.sin(math.pi * min(1, t + 0.1))) + 0.10 * (t - 0.45) ** 2, math.cos(a) * q, 0.02 + L * t) for a in np.arange(n) / n * 2 * math.pi])
    m.add(loft(rings, smooth=70), "canvas", tint, lump=1)
    m.add(box((0.012, 0.012, 2.2), 0), "canvas", (0.75, 0.72, 0.66), (0.058, 0, 1.15), lump=1)
    return m.done(0.3, 0.15)


# ====================================================================== odds and ends out of doors

@model
def sign_post(k, h):
    m = Model(k)
    m.add(box((0.14, 0.14, h), 0.012, 1), "darkwood", TEAK, (0, 0, h / 2 - 0.05), grain="z", drop=UNDER)
    m.add(box((0.20, 0.20, 0.04), 0.01, 1), "darkwood", TEAK, (0, 0, h - 0.04))
    m.add(loft([[(-0.07, -0.07, 0), (0.07, -0.07, 0), (0.07, 0.07, 0), (-0.07, 0.07, 0)], [(-0.012, -0.012, 0.09), (0.012, -0.012, 0.09), (0.012, 0.012, 0.09), (-0.012, 0.012, 0.09)]], smooth=20), "darkwood", TEAK, (0, 0, h - 0.02))
    return m.done(0.3, 0.1)


@model
def rope_coil(k):
    m = Model(k)
    c = (0.62, 0.54, 0.40)
    P = []
    for i in range(66):
        a = i / 13 * 2 * math.pi
        P.append((math.cos(a) * (0.33 - 0.004 * i), math.sin(a) * (0.33 - 0.004 * i), 0.022 + 0.03 * (i / 13)))
    P += [(0.12, 0.30, 0.10), (0.34, 0.42, 0.02), (0.62, 0.40, 0.02), (0.85, 0.52, 0.02)]
    m.add(tube(P, 0.022, 5), "canvas", c, lump=1)
    return m.done(0.6, 0.08)


def wall_cap(k, m_, L, t, z, yaw):
    """Coping flags along a garden wall: each its own length, a little off line."""
    rng = np.random.default_rng(int(abs(m_[0] * 31 + m_[1] * 17)))
    R = rot_z(yaw)
    cuts = [-L / 2 - 0.04]
    while cuts[-1] < L / 2 - 0.7:
        cuts.append(cuts[-1] + rng.uniform(0.75, 1.25))
    cuts[-1] = L / 2 + 0.04
    it = []
    for a, b in zip(cuts[:-1], cuts[1:]):
        c = R @ np.array([(a + b) / 2, rng.uniform(-0.012, 0.012), 0]) + [m_[0], m_[1], z + 0.04 + rng.uniform(-0.006, 0.006)]
        it.append((c, (b - a - 0.012, t + 0.11 + rng.uniform(-0.02, 0.02), 0.085), yaw + rng.uniform(-0.7, 0.7)))
    with Run(k, "main", 0.7) as r:
        r.add(boxes(it, 0.016), "concrete", tuple(0.86 * q for q in STONE), drop=UNDER)


def tin_roof(k, x0, y0, x1, y1, z, t, tint):
    """Corrugated sheet over a flat roof: ridges run along y; the edge shows the wave."""
    n = round((x1 - x0) / 0.20)
    V, F = [], []
    for i in range(n * 2 + 1):
        x = x0 + (x1 - x0) * i / (2 * n)
        h = z + t + (0.022 if i % 2 else -0.012)
        V += [(x, y0, h), (x, y1, h)]
    F = [[2 * i, 2 * i + 2, 2 * i + 3, 2 * i + 1] for i in range(2 * n)]
    with Run(k, "main", 0.6, lump=False) as r:
        r.add(raw(V, F, 60).solidify(0.012), "paint_metal", tint, grain="y")
        r.add(box((x1 - x0 - 0.08, 0.05, 0.12), 0), "darkwood", TEAK, at=((x0 + x1) / 2, y0 + 0.08, z + 0.05), grain="x")
        r.add(box((x1 - x0 - 0.08, 0.05, 0.12), 0), "darkwood", TEAK, at=((x0 + x1) / 2, y1 - 0.08, z + 0.05), grain="x")
        for q in (x0 + 0.06, x1 - 0.06):
            r.add(box((0.05, y1 - y0 - 0.1, 0.12), 0), "darkwood", TEAK, at=(q, (y0 + y1) / 2, z + 0.05), grain="y")
    k.quad((x0 + 0.05, y1 - 0.05, z), (x1 - 0.05, y1 - 0.05, z), (x1 - 0.05, y0 + 0.05, z), (x0 + 0.05, y0 + 0.05, z), "teak", (0.42, 0.40, 0.36))


@model
def tarp_stack(k):
    """Sacks on a pallet under a tarpaulin, roped down: 1.6 x 1.0 x 1.15."""
    m = Model(k)
    P = B.cloth(18, 14, 2.5, 1.9, lambda u, v: ((u - 0.5) * 2.5, (v - 0.5) * 1.9, 1.24), solids=[B.solid_of((1.5, 0.92, 0.55), (0, 0, 0.42), 0.06), B.solid_of((0.8, 0.86, 0.45), (-0.33, 0.0, 0.90), 0.08), B.solid_of((0.62, 0.8, 0.36), (0.42, 0.02, 0.86), 0.08)], frames=42, bend=0.8, thick=0.014)
    P[..., 2] = np.maximum(P[..., 2], 0.05)
    m.add(B.sheet(P, 0.0), "canvas", (0.13, 0.22, 0.20))
    m.add(boxes([((0, y, 0.05), (1.6, 0.12, 0.10)) for y in (-0.42, 0, 0.42)]), "teakwood", (0.45, 0.40, 0.35), grain="x")
    m.add(box((1.44, 0.88, 0.5), 0.05, 2), "canvas", (0.52, 0.46, 0.36), (0, 0, 0.36))
    return m.done(0.5, 0.25)


@model
def washing(k, w):
    """A sheet on the line: pegged at the top, hanging in folds. Origin: middle of the top edge."""
    m = Model(k)
    P = B.cloth(16, 12, w, 1.45, lambda u, v: ((u - 0.5) * w * 0.93, 0.03 * math.sin(u * 19), -1.45 * v), pins=lambda u, v: v == 0 and (round(u * 16) % 4 == 0), frames=36, bend=0.4, wind=((0.15, 1, 0.1), 60.0))
    m.add(B.sheet(P, 0.008), "canvas", (0.86, 0.83, 0.76))
    for u in (-0.42, 0.0, 0.42):
        m.add(box((0.014, 0.03, 0.07), 0), "teakwood", (0.6, 0.55, 0.45), (u * w, 0, 0.01), lump=1)
    return m.done(0.3, 0.2)


@model
def pad_light(k):
    m = Model(k)
    m.add(lathe([(0.13, 0), (0.13, 0.03), (0.10, 0.05), (0.09, 0.05)], 12, 34, caps=False), "paint_metal", (0.40, 0.32, 0.08), lump=1)
    m.add(lathe([(0.088, 0.04), (0.085, 0.09), (0.05, 0.13), (0.0, 0.14)], 10, 70, caps=False), "emissive", (0.2, 0.55, 0.3), emit=0.8, lump=2)
    return m.done(0.2, 0.08)


@model
def windsock(k):
    """Orange and white, half full, along +x from its hoop."""
    m = Model(k)
    n = 9
    R_ = [0.21, 0.20, 0.185, 0.165, 0.15, 0.13, 0.115]
    Pc = [(0.05 + 0.26 * i, 0, -0.03 - 0.045 * i ** 1.35) for i in range(7)]
    rings = [[(Pc[i][0] + 0.02 * math.sin(3 * a + i), math.cos(a) * R_[i], Pc[i][2] + math.sin(a) * R_[i] * (1 - 0.05 * i)) for a in np.arange(n) / n * 2 * math.pi] for i in range(7)]
    for i in range(6):
        m.add(loft([rings[i], rings[i + 1]], cap0=False, cap1=False, smooth=70).solidify(0.006), "canvas", (0.62, 0.20, 0.05) if i % 2 == 0 else (0.86, 0.83, 0.76), lump=1)
    m.add(tube([(0.05, math.cos(a) * 0.215, -0.03 + math.sin(a) * 0.215) for a in np.arange(10) / 10 * 2 * math.pi], 0.012, 5, closed=True), "galv", STEEL, lump=1)
    m.add(tube([(0, 0, 0), (0.05, 0, 0.185)], 0.014, 5), "galv", STEEL, lump=1)
    return m.done(0.2, 0.15)


@model
def log(k, L, r):
    """A palm trunk for a bench: ringed, sawn ends pale, lying along x."""
    m = Model(k)
    n = 9
    rng = np.random.default_rng(3)
    xs = np.linspace(-L / 2, L / 2, 9)
    rings = [[(x, math.cos(a) * r * (0.96 + 0.05 * (i % 2)) * (1 + 0.05 * math.sin(3 * a + 1)), math.sin(a) * r * (0.96 + 0.05 * (i % 2)) * (1 + 0.05 * math.sin(3 * a + 1))) for a in np.arange(n) / n * 2 * math.pi] for i, x in enumerate(xs)]
    m.add(loft(rings, cap0=False, cap1=False, smooth=60), "palm_bark", (0.48, 0.42, 0.35))
    for s, q in ((-1, rings[0]), (1, rings[-1])):
        m.add(raw(q, [list(range(n)) if s > 0 else list(range(n))[::-1]], fix=False), "teakwood", (0.55, 0.50, 0.42), lump=1)
    del rng
    return m.done(0.3, 0.2)


@model
def flag_foot(k):
    """The flagpole's stone foot, its cleat and halyard, the ball at the top (z = 9)."""
    m = Model(k)
    m.add(lathe([(0.42, 0), (0.42, 0.10), (0.38, 0.14), (0.20, 0.17), (0.17, 0.34), (0.08, 0.38)], 14, 34, caps=False), "granite", (0.62, 0.60, 0.57))
    m.add(lathe([(0.02, 8.98), (0.10, 9.05), (0.115, 9.12), (0.09, 9.2), (0.0, 9.24)], 10, 60, caps=False), "brass", GOLD)
    m.add(tube([(0.075, 0, 1.2), (0.055, 0, 5.0), (0.06, 0, 8.9)], 0.006, 4, caps=False), "canvas", (0.7, 0.68, 0.62), lump=1)
    m.add(tube([(0.06, 0, 1.08), (0.085, 0, 1.12), (0.085, 0, 1.28), (0.06, 0, 1.32)], 0.012, 5), "galv", STEEL, lump=1)
    return m.done(0.2, 0.15)
