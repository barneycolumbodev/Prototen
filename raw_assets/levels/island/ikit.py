"""Deep Water's building kit: Red Teak's kit (jkit.JKit) with walls that have
openings, tiled roofs and its own export. Models made in Blender (bkit.py)
come in through `raw` with the normals Blender gave them. Every face becomes
triangles with normals, a lightmap chart (UV2) and a cell, and the glTF is
written straight to disk in the layout the other maps use:
  POSITION, NORMAL, TEXCOORD_0 (texture), TEXCOORD_1 (lightmap; leaves: wind),
  TEXCOORD_2 (emission or leaf light; how much open sky it sees), COLOR_0
  (tint, layer / 255).
Mesh names end in their kind: main, detail (drawn within 34 m), fine (within
18 m: whatever is thinner than a hand or smaller than a head), terrain, foliage, grass, water, pool, sea, far.
"""
import json
import math
import os
import sys

import numba
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
# after this folder: Red Teak has a props.py and a flora.py of its own
sys.path += [os.path.join(HERE, "..", "..", "_lib"), os.path.join(HERE, "..", "jungle")]
from envkit import rot_x, rot_y, rot_z  # noqa: E402,F401
from jkit import JKit, Noise2, sample, smoothstep  # noqa: E402,F401

LIT = ("main", "detail", "fine")
CELL = {"main": 20.0, "detail": 18.0, "fine": 12.0, "terrain": 40.0, "foliage": 34.0, "grass": 40.0, "water": 400.0, "pool": 400.0, "sea": 9000.0, "far": 9000.0}


class Kit(JKit):
    def __init__(self, mats, bounds):
        super().__init__(mats, bounds, (1, 1))
        self.lm = 1.0       # lightmap resolution of what's being built (1 = normal)
        self.piece = 0
        self.zone = ""      # rooms of one building keep to their own cells
        self.wet = 1.0
        self.host = None    # a face: what's built next borrows its lightmap (tiles on a roof)
        self.lump = 0       # small things of one model share six flat charts: a number names the lot
        self.VN = []        # per-vertex normals from Blender (nan = worked out here)

    def _add(self, verts, faces, uvs, layer, tint, emit, smooth=False):
        n0 = len(self.F)
        self.VN.append(np.full((len(verts), 3), np.nan, np.float32))
        super()._add(verts, faces, uvs, layer, tint, emit, smooth)
        self.piece += 1
        more = (self.lm, -self.lump if self.lump else self.piece, self.zone, -1 if self.host is None else self.host)
        for i in range(n0, len(self.F)):
            v, uv, a = self.F[i]
            self.F[i] = (v, uv, a + more)

    def raw(self, verts, faces, uvs, mat, vtint=None, vwind=None, tint=None, emit=0.0, smooth=True, vnorm=None):
        super().raw(verts, faces, uvs, mat, vtint, vwind, tint, emit, smooth)
        if vnorm is not None:
            self.VN[-1][:] = vnorm

    def quad(self, p0, p1, p2, p3, mat, tint=None, emit=0.0, rect=None, double=False, uv=None):
        super().quad(p0, p1, p2, p3, mat, tint, emit, rect, False, uv)
        if double:  # the back a finger's width behind, so the two never fight
            a, b, c, d = [np.asarray(p, float) for p in (p0, p1, p2, p3)]
            m = np.cross(b - a, c - a)
            m = m / (np.linalg.norm(m) + 1e-12) * 0.012
            super().quad(b - m, a - m, d - m, c - m, mat, tint, emit, rect, False, uv)

    # ------------------------------------------------------------------ colliders
    def col(self, c, size, surface, yaw=0.0, **kw):
        d = {"c": [round(float(x), 3) for x in c], "s": [round(float(x), 3) for x in size], "yaw": round(float(yaw), 2), "surface": surface}
        d.update({k: (round(v, 2) if isinstance(v, float) else v) for k, v in kw.items()})
        self.colliders.append(d)

    def ramp_col(self, a, b, width, surface, thick=0.3):
        """A sloped slab whose top runs from a to b (centre line)."""
        a, b = np.asarray(a, float), np.asarray(b, float)
        d = b - a
        L = float(np.linalg.norm(d))
        yaw = math.degrees(math.atan2(d[1], d[0])) - 90.0
        pitch = math.degrees(math.asin(d[2] / L))
        R = rot_z(yaw) @ rot_x(pitch)
        c = (a + b) / 2 - R[:, 2] * thick / 2
        self.col(c, (width, L, thick), surface, yaw, rx=pitch)

    # ------------------------------------------------------------------ solids
    def slab(self, x0, y0, x1, y1, z0, z1, mat, tint=None, surface=None, faces="all", chamfer=0.0, uv_scale=1.0):
        self.box(((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), (x1 - x0, y1 - y0, z1 - z0), mat, tint, faces=faces, chamfer=chamfer, uv_scale=uv_scale)
        if surface:
            self.col(((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), (x1 - x0, y1 - y0, z1 - z0), surface)

    def bevel(self, c, size, mat, tint=None, yaw=0.0, b=0.02, R=None, surface=None, uv_scale=1.0, emit=0.0, bottom=False):
        """A box with its top edges eased: 9 faces, light catches the edge."""
        x, y, z = [s / 2 for s in size]
        b = min(b, x * 0.45, y * 0.45, z * 0.9)
        v = np.array([(-x, -y, -z), (x, -y, -z), (x, y, -z), (-x, y, -z), (-x, -y, z - b), (x, -y, z - b), (x, y, z - b), (-x, y, z - b),
                      (-x + b, -y + b, z), (x - b, -y + b, z), (x - b, y - b, z), (-x + b, y - b, z)])
        f = [[0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7], [4, 5, 9, 8], [5, 6, 10, 9], [6, 7, 11, 10], [7, 4, 8, 11], [8, 9, 10, 11]]
        if bottom:
            f.append([0, 3, 2, 1])
        self.mesh(v, f, rot_z(yaw) if R is None else R, c, mat, tint, emit, uv_scale=uv_scale)
        if surface:
            self.col(c, size, surface, yaw)

    def wall(self, p0, p1, z0, z1, t, out, inn, surface, openings=(), reveal=None, cap=False, ends=(True, True), base=True):
        """A wall from p0 to p1; `out` faces left of the direction, `inn` right: (material, tint).
        openings: dicts with s (centre, m from p0), w, z0, z1 (above the floor). Returns the frame."""
        p0, p1 = np.asarray(p0, float), np.asarray(p1, float)
        d = p1 - p0
        L = float(np.linalg.norm(d))
        yaw = math.degrees(math.atan2(d[1], d[0]))
        R = rot_z(yaw)
        cuts = sorted(openings, key=lambda o: o["s"])
        solid, at = [], 0.0
        for o in cuts:
            a, b = o["s"] - o["w"] / 2, o["s"] + o["w"] / 2
            if a > at + 1e-3:
                solid.append((at, a, z0, z1, at <= 1e-3, False))
            if o["z0"] > 1e-3:
                solid.append((a, b, z0, z0 + o["z0"], False, False))
            if z0 + o["z1"] < z1 - 1e-3:
                solid.append((a, b, z0 + o["z1"], z1, False, False))
            at = b
        if at < L - 1e-3:
            solid.append((at, L, z0, z1, at <= 1e-3, True))
        rv = reveal or out
        h = t / 2
        for a, b, lo, hi, first, last in solid:
            q = lambda s, y, z: p0_(p0, R, s, y, z)  # noqa: E731
            self.quad(q(b, h, lo), q(a, h, lo), q(a, h, hi), q(b, h, hi), out[0], out[1])
            self.quad(q(a, -h, lo), q(b, -h, lo), q(b, -h, hi), q(a, -h, hi), inn[0], inn[1])
            if cap or hi < z1 - 1e-3:
                self.quad(q(a, -h, hi), q(b, -h, hi), q(b, h, hi), q(a, h, hi), rv[0], rv[1])
            if lo > z0 + 1e-3:
                self.quad(q(a, h, lo), q(b, h, lo), q(b, -h, lo), q(a, -h, lo), rv[0], rv[1])
            full = lo <= z0 + 1e-3 and hi >= z1 - 1e-3
            if full and not (first and not ends[0]):
                self.quad(q(a, h, lo), q(a, -h, lo), q(a, -h, hi), q(a, h, hi), rv[0], rv[1])
            if full and not (last and not ends[1]):
                self.quad(q(b, -h, lo), q(b, h, lo), q(b, h, hi), q(b, -h, hi), rv[0], rv[1])
            c = q((a + b) / 2, 0, (lo + hi) / 2)
            self.col(c, (b - a, t, hi - lo), surface, yaw)
        return R, yaw

    # ------------------------------------------------------------------ roofs
    def slope(self, e0, e1, r1, r0, tint, sag=0.16, lift=(0.0, 0.0), mat="rooftile", steps=3, under=("teak", (0.42, 0.40, 0.36)), eave=(0.62, 0.5, 0.4)):
        """One tiled slope: eave e0 -> e1 (left to right seen from outside), ridge r0 (over e0), r1. The
        fall eases toward the eave (sag, m) and the corners turn up (lift, m)."""
        e0, e1, r0, r1 = [np.asarray(p, float) for p in (e0, e1, r0, r1)]
        eu = (e1 - e0) / np.linalg.norm(e1 - e0)
        cols = 8 if max(lift) > 0 else 1
        us, ts = np.linspace(0, 1, cols + 1), np.linspace(0, 1, steps + 1)
        V = np.zeros((steps + 1, cols + 1, 3))
        for i, t in enumerate(ts):
            a, b = e0 + (r0 - e0) * t, e1 + (r1 - e1) * t
            for j, u in enumerate(us):
                p = a + (b - a) * u
                p[2] -= sag * 4 * t * (1 - t) * (1 - 0.35 * t)
                p[2] += (1 - t) ** 2 * (lift[0] * max(0, 1 - u * 3.2) ** 2 + lift[1] * max(0, 1 - (1 - u) * 3.2) ** 2)
                V[i, j] = p
        W = V.reshape(-1, 3)
        n = cols + 1
        slant = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff((V[:, 0] + V[:, -1]) / 2, axis=0), axis=1))])
        tile = self.tile(mat)
        faces, uvs, back, buv = [], [], [], []
        for i in range(steps):
            for j in range(cols):
                f = [i * n + j, i * n + j + 1, (i + 1) * n + j + 1, (i + 1) * n + j]
                faces.append(f)
                uv = [((W[q] - e0) @ eu / tile, slant[q // n] / tile) for q in f]
                uvs.append(np.array(uv))
                back.append(f[::-1])
                buv.append(np.array(uv)[::-1])
        first = len(self.F)
        self.raw(W, faces, uvs, mat, tint=tint, smooth=True)
        if mat == "rooftile":
            self.barrels(V, e0, eu, slant, tint, first, cols)
        keep, self.lm = self.lm, self.lm * 0.6
        if under:
            self.raw(W - [0, 0, 0.09], back, buv, under[0], tint=under[1], smooth=True)
        for j, flip in ((0, False), (cols, True)):  # close the ends of the sandwich
            for i in range(steps):
                a, b = V[i, j], V[i + 1, j]
                q = (b - [0, 0, 0.09], a - [0, 0, 0.09], a, b)
                if np.linalg.norm(b - a) > 1e-3:
                    self.quad(*(q if not flip else (q[1], q[0], q[3], q[2])), "stucco", eave)
        lo = V[0]
        k = [[j, j + 1, n + j + 1, n + j] for j in range(cols)]
        ev = np.concatenate([lo - [0, 0, 0.17], lo + [0, 0, 0.015]])
        self.raw(ev, k, [np.array([(j / cols, 0), ((j + 1) / cols, 0), ((j + 1) / cols, 0.2), (j / cols, 0.2)]) for j in range(cols)], "stucco", tint=eave, smooth=False)
        eb = (r0 + r1 - e0 - e1) / 2 * [1, 1, 0]
        eb = eb / (np.linalg.norm(eb) + 1e-9) * 0.03
        self.raw(ev + eb, [f[::-1] for f in k], [np.array([((j + 1) / cols, 0), (j / cols, 0), (j / cols, 0.2), ((j + 1) / cols, 0.2)]) for j in range(cols)], "stucco", tint=eave, smooth=False)
        self.lm = keep
        return V

    def barrels(self, V, e0, eu, slant, tint, first, cols, pitch=0.2, r=0.062):
        """The barrel tiles as geometry: a half round over every joint of the painted ones, a round
        end cap at the eave and a drip tile between. They borrow the roof's lightmap; what the curve
        does to the light goes in their tint."""
        from plan import TO_SUN
        steps = V.shape[0] - 1
        left, right = (V[:, 0] - e0) @ eu, (V[:, -1] - e0) @ eu
        up = np.cross(eu, (V[-1].mean(0) - V[0].mean(0)))
        up = up / np.linalg.norm(up)
        sun = np.asarray(TO_SUN, float)
        light = lambda n: 1.5 * (0.5 + 0.5 * n[2]) + 4.4 * max(0.0, float(n @ sun))  # noqa: E731
        l0 = light(up)
        tile = self.tile("rooftile")
        a = np.radians([0, 62, 118, 180])
        keep = self.host
        s = np.floor(right[0] / pitch) * pitch

        def at(x, t):
            q = min(t, 1 - 1e-6) * steps
            i = int(q)
            f = q - i
            p = []
            for row in (i, i + 1):
                w = (x - left[row]) / max(right[row] - left[row], 1e-6)
                c = np.clip(w, 0, 1) * cols
                j = min(int(c), cols - 1)
                p.append(V[row, j] + (V[row, j + 1] - V[row, j]) * (c - j))
            P = p[0] + (p[1] - p[0]) * f
            return P + eu * (x - float((P - e0) @ eu)), slant[i] + (slant[i + 1] - slant[i]) * f
        x = pitch / 2
        while x < right[0] - 0.03:
            # how far up this course runs before the hip cuts it off
            top = 1.0
            for g in np.linspace(0, 1, 41):
                if x < np.interp(g, np.linspace(0, 1, steps + 1), left) - 1e-6 or x > np.interp(g, np.linspace(0, 1, steps + 1), right) + 1e-6:
                    top = max(0.0, g - 0.025)
                    break
            if top > 0.03:
                n = max(1, int(math.ceil(top * min(steps, 2))))
                P, N, U, T = [], [], [], []
                for g in np.linspace(0, top, n + 1):
                    p, d = at(x, g)
                    if g == 0:
                        p = p - (at(x, 0.05)[0] - p) / np.linalg.norm(at(x, 0.05)[0] - p) * 0.045
                    for q in a:
                        m = -eu * math.cos(q) + up * math.sin(q)
                        P.append(p + m * r)
                        N.append(m)
                        U.append(((x - math.cos(q) * r) / tile, d / tile))
                        T.append(np.clip(light(m) / l0, 0.5, 1.3))
                w = len(a)
                F = [[i * w + j + 1, i * w + j, (i + 1) * w + j, (i + 1) * w + j + 1][::-1] for i in range(n) for j in range(w - 1)]
                U = np.array(U)
                j = min(int(x / max(right[0], 1e-6) * cols), cols - 1)
                self.host = first + j
                t = np.asarray(tint, float)[None] * np.array(T)[:, None]
                self.raw(np.array(P), F, [U[f] for f in F], "rooftile", vtint=t.astype(np.float32), vnorm=np.array(N), tint=tint)
                # the end cap, a little proud of the row
                c = np.mean(P[:w], 0) - up * 0.012
                out = -(at(x, 0.05)[0] - at(x, 0.0)[0])
                out = out / np.linalg.norm(out)
                q = np.linspace(0, 2 * math.pi, 8, endpoint=False)
                R = np.array([c + out * 0.01 + (eu * math.cos(b) + np.array([0, 0, 1.0]) * math.sin(b)) * r * 1.12 for b in q])
                f = list(range(8))
                nn = np.cross(R[1] - R[0], R[2] - R[0])
                self.raw(R, [f if nn @ out > 0 else f[::-1]], [np.full((8, 2), 0.312 / tile)], "rooftile", vnorm=np.repeat(out[None], 8, 0), tint=tuple(np.asarray(tint) * 1.05))
                # and the drip tile beside it
                if x + pitch < right[0]:
                    p0 = at(x + pitch * 0.18, 0)[0]
                    p1 = at(x + pitch * 0.82, 0)[0]
                    g = out * 0.03
                    d = [p0 + g, p0 + g - [0, 0, 0.045], (p0 + p1) / 2 + g - [0, 0, 0.10], p1 + g - [0, 0, 0.045], p1 + g]
                    nn = np.cross(d[1] - d[0], d[2] - d[0])
                    f = [0, 1, 2, 3, 4]
                    self.raw(np.array(d), [f if nn @ out > 0 else f[::-1]], [np.full((5, 2), 0.31 / tile)], "rooftile", vnorm=np.repeat(out[None], 5, 0), tint=tuple(np.asarray(tint) * 0.85))
            x += pitch
        self.host = keep

    def roof_col(self, e0, e1, r1, r0, surface="concrete", thick=0.14):
        """A slab under a slope, for shots and feet."""
        e0, e1, r0, r1 = [np.asarray(p, float) for p in (e0, e1, r0, r1)]
        a, b = (e0 + e1) / 2, (r0 + r1) / 2
        w = (np.linalg.norm(e1 - e0) + np.linalg.norm(r1 - r0)) / 2
        self.ramp_col(a, b, w, surface, thick)

    def ridge(self, a, b, tint, r=0.13, ends=True):
        a, b = np.asarray(a, float), np.asarray(b, float)
        self.extrude([(-r, -0.08), (r, -0.08), (r * 0.8, 0.12), (r * 0.45, 0.24), (-r * 0.45, 0.24), (-r * 0.8, 0.12)], a, b, "stucco", tint, caps=True)


def p0_(p0, R, s, y, z):
    v = R @ np.array([s, y, 0.0])
    return np.array([p0[0] + v[0], p0[1] + v[1], z])


# ====================================================================== triangles

class Soup:
    """All faces as triangles, arrays per corner."""

    def __init__(self, k, ground):
        V = np.concatenate(k.V)
        VT = np.concatenate(k.VT)
        VW = np.concatenate(k.VW)
        VN = np.concatenate(k.VN)
        keep = [f for f in k.F]
        nf = len(keep)
        kinds = ["main", "detail", "terrain", "foliage", "grass", "water", "pool", "sea", "far", "fine"]
        cnt = np.array([len(f[0]) for f in keep])
        start = np.concatenate([[0], np.cumsum(cnt)])
        fv = np.concatenate([f[0] for f in keep]).astype(np.int64)
        fuv = np.concatenate([np.asarray(f[1], np.float64) for f in keep])
        at = [f[2] for f in keep]
        layer = np.array([a[0] for a in at], np.int32)
        tint = np.array([a[1] if a[1] is not None else (0.5, 0.5, 0.5) for a in at], np.float32)
        emit = np.array([a[2] for a in at], np.float32)
        smooth = np.array([a[6] for a in at], bool)
        kind = np.array([kinds.index(a[8]) for a in at], np.int32)
        lm = np.array([a[9] for a in at], np.float32)
        piece = np.array([a[10] for a in at], np.int64)
        zones = sorted({a[11] for a in at})
        zone = np.array([zones.index(a[11]) for a in at], np.int32)
        host = np.array([a[12] for a in at], np.int64)
        # face normals (Newell) and smooth vertex normals within a piece
        fn = np.zeros((nf, 3))
        p = V[fv]
        nxt = np.arange(len(fv)) + 1
        nxt[start[1:] - 1] = start[:-1]
        fid = np.repeat(np.arange(nf), cnt)
        cr = np.cross(p - np.repeat(p[start[:-1]], cnt, 0), p[nxt] - np.repeat(p[start[:-1]], cnt, 0))
        np.add.at(fn, fid, cr)
        area = np.linalg.norm(fn, axis=1) / 2
        fn /= np.maximum(np.linalg.norm(fn, axis=1, keepdims=True), 1e-12)
        vn = np.zeros_like(V)
        sm = smooth[fid]
        np.add.at(vn, fv[sm], (fn * np.maximum(area, 1e-9)[:, None])[fid[sm]])
        vn /= np.maximum(np.linalg.norm(vn, axis=1, keepdims=True), 1e-12)
        cn = np.where(sm[:, None], vn[fv], fn[fid])
        own = VN[fv]
        cn = np.where(np.isnan(own), cn, own)
        ct = VT[fv]
        ct = np.where(np.isnan(ct), tint[fid], ct)
        # fan triangulation (quads: along the shorter diagonal)
        tri = []
        tf = []
        for i in range(nf):
            s, c = start[i], cnt[i]
            if c == 3:
                tri.append((s, s + 1, s + 2))
                tf.append(i)
            elif c == 4:
                a = np.sum((p[s] - p[s + 2]) ** 2)
                b = np.sum((p[s + 1] - p[s + 3]) ** 2)
                if a <= b * 1.0001:
                    tri += [(s, s + 1, s + 2), (s, s + 2, s + 3)]
                else:
                    tri += [(s, s + 1, s + 3), (s + 1, s + 2, s + 3)]
                tf += [i, i]
            else:
                for q in range(1, c - 1):
                    tri.append((s, s + q, s + q + 1))
                    tf.append(i)
        tri = np.array(tri, np.int64)
        tf = np.array(tf, np.int64)
        good = np.linalg.norm(np.cross(p[tri[:, 1]] - p[tri[:, 0]], p[tri[:, 2]] - p[tri[:, 0]]), axis=1) > 1e-9
        tri, tf = tri[good], tf[good]
        self.kinds = kinds
        self.zones = zones
        self.n = len(tri)
        self.v = p[tri].astype(np.float32)
        self.nrm = cn[tri].astype(np.float32)
        self.uv = fuv[tri].astype(np.float32)
        self.uv[..., 1] = 1.0 - self.uv[..., 1]  # images run down
        self.tint = ct[tri].astype(np.float32)
        self.wind = VW[fv][tri].astype(np.float32)
        self.layer = layer[tf]
        self.emit = emit[tf]
        self.kind = kind[tf]
        self.lm = lm[tf]
        self.piece = piece[tf]
        self.zone = zone[tf]
        # what a borrowed lightmap is borrowed from: the first triangle of that face
        ft = np.full(nf, -1, np.int64)
        ft[tf[::-1]] = np.arange(len(tf))[::-1]
        self.host = np.where(host[tf] >= 0, ft[host[tf]], -1)
        g = np.cross(p[tri[:, 1]] - p[tri[:, 0]], p[tri[:, 2]] - p[tri[:, 0]])
        self.fn = (g / np.linalg.norm(g, axis=1, keepdims=True)).astype(np.float32)
        self.uv2 = self.wind.copy()
        x, y = self.v[..., 0], self.v[..., 1]
        self.clear = (self.v[..., 2] - sample(ground, x.ravel(), y.ravel()).reshape(x.shape)).astype(np.float32)
        self.vkey = fv[tri]

    def is_kind(self, *names):
        return np.isin(self.kind, [self.kinds.index(n) for n in names])

    # ---------------------------------------------------------------- what a phone needn't draw far off
    def sift(self, thin=0.13, small=0.35):
        """Rods, mouldings and small things go to `fine`, the raised roof tiles (their painted selves are
        under them) to `detail`. By connected shape, measured along its own axes."""
        from scipy.sparse import coo_matrix
        from scipy.sparse.csgraph import connected_components
        detail, fine = self.kinds.index("detail"), self.kinds.index("fine")
        self.kind[self.host >= 0] = detail
        ids = np.nonzero(self.is_kind(*LIT) & (self.host < 0))[0]
        P = self.v[ids].reshape(-1, 3).astype(np.float64)
        w = np.unique(np.round(P * 2000).astype(np.int64), axis=0, return_inverse=True)[1].reshape(-1, 3)
        n = w.max() + 1
        lab = connected_components(coo_matrix((np.ones(len(w) * 2), (np.r_[w[:, 0], w[:, 1]], np.r_[w[:, 1], w[:, 2]])), shape=(n, n)), directed=False)[1][w[:, 0]]
        k, L = lab.max() + 1, np.repeat(lab, 3)
        c = np.stack([np.bincount(L, P[:, a], k) for a in range(3)], 1) / np.bincount(L, minlength=k)[:, None]
        D = P - c[L]
        C = np.stack([np.bincount(L, D[:, a] * D[:, b], k) for a in range(3) for b in range(3)], 1).reshape(k, 3, 3)
        R = np.einsum("ij,ijk->ik", D, np.linalg.eigh(C)[1][L])
        lo, hi = np.full((k, 3), 1e9), np.full((k, 3), -1e9)
        np.minimum.at(lo, L, R)
        np.maximum.at(hi, L, R)
        d = np.sort(hi - lo, 1)
        z0, z1 = np.full(k, 1e9), np.full(k, -1e9)
        np.minimum.at(z0, L, P[:, 2])
        np.maximum.at(z1, L, P[:, 2])
        # legs and posts stay as long as what they carry (bottles are shorter)
        stands = (z1 - z0 > 0.38) & (z1 - z0 > 0.75 * d[:, 2]) & (d[:, 1] > 0.03)
        self.kind[ids[(((d[:, 1] < thin) | (d[:, 2] < small)) & ~stands)[lab]]] = fine
        self.kind[ids[((d[:, 1] < thin) & stands)[lab]]] = detail
        # a pane, a rug or a picture lies flat on something: it isn't thin, it's the thing itself
        flat = (d[:, 0] < 0.004)[lab]
        self.kind[ids[flat & (self.kind[ids] == fine)]] = detail
        # what a building is made of, and canopies: seen from the other end of the island
        big = np.zeros(self.n, bool)
        big[ids[((d[:, 2] > 2.2) & (d[:, 1] > 1.3))[lab]]] = True
        self.kind[big & (self.kind == detail)] = self.kinds.index("main")
        # loose things under 0.9 m needn't be seen from there; bits of wall must be, or they'd open holes
        with open(os.path.join(HERE, "..", "..", "..", "assets", "env", "island", "materials.json")) as f:
            table = json.load(f)["layers"]
        loose = np.isin(self.layer[ids], [table[n]["index"] for n in ("concrete", "brass", "granite", "plastic", "paint_metal", "darkwood", "canvas", "galv", "rust", "planks", "emissive")])
        q = ids[(d[:, 2] < 0.9)[lab] & loose]
        self.kind[q[self.kind[q] == self.kinds.index("main")]] = detail
        from plan import ROOMS
        m = np.nonzero(self.is_kind(*LIT))[0]
        c = self.v[m].mean(1)
        self.zones = [""] + [r[0] for r in ROOMS]
        self.zone[:] = 0
        for i, (name, x0, y0, x1, y1, z0, z1) in enumerate(ROOMS):
            inside = name not in ("pavilion", "quarters", "lockers")  # there the box holds the walls too
            e = 0.12
            q = m[(c[:, 0] > x0 + e) & (c[:, 0] < x1 - e) & (c[:, 1] > y0 + e) & (c[:, 1] < y1 - e) & (c[:, 2] > z0 + 0.03) & (c[:, 2] < z1 - 0.03)]
            self.zone[q] = i + 1
            self.kind[q[(self.kind[q] == self.kinds.index("main")) & (inside | ~big[q])]] = detail

    # ---------------------------------------------------------------- faces on top of each other
    def settle(self, eps=0.0012, back=0.003):
        """Two faces in one place flicker in the game and bake black. A triangle wholly under others goes;
        of two that share some ground the bigger steps back 3 mm, all of its piece that lies in that plane."""
        from mathutils.bvhtree import BVHTree
        ids = np.nonzero(self.is_kind(*LIT))[0]
        v, fn = self.v[ids].astype(np.float64), self.fn[ids]
        area = np.linalg.norm(np.cross(v[:, 1] - v[:, 0], v[:, 2] - v[:, 0]), axis=1) / 2
        tree = BVHTree.FromPolygons(v.reshape(-1, 3).tolist(), np.arange(len(ids) * 3).reshape(-1, 3).tolist())
        W = np.array([[4, 4, 4], [10, 1, 1], [1, 10, 1], [1, 1, 10], [5.5, 5.5, 1], [1, 5.5, 5.5], [5.5, 1, 5.5], [7, 2.5, 2.5], [2.5, 7, 2.5], [2.5, 2.5, 7]]) / 12
        hit = {}
        for i in np.nonzero(area > 0.0015)[0]:
            for j, p in enumerate(W @ v[i]):
                for _, _, o, _ in tree.find_nearest_range(p.tolist(), eps):
                    if o != i and fn[o] @ fn[i] > 0.985:
                        hit.setdefault(int(i), {}).setdefault(int(o), set()).add(j)
        dead, moved = np.zeros(len(ids), bool), set()
        for i in sorted(hit, key=lambda q: area[q]):  # the small ones first: they lie on the big ones
            by = set().union(*[s for o, s in hit[i].items() if not dead[o]] or [set()])
            # a decal or a trim laid flush on a wall is the thing to see: the wall gives way, not it
            over = [o for o in hit[i] if not dead[o] and self.layer[ids[o]] != self.layer[ids[i]] and area[o] > area[i]]
            if len(by) == len(W) and not over:
                dead[i] = True
        plane = {}
        for i in range(len(ids)):
            plane.setdefault((int(self.piece[ids[i]]), int(self.layer[ids[i]]), *np.round(fn[i] * 40).astype(int), int(round(float(v[i, 0] @ fn[i]) * 400))), []).append(i)
        where = {i: k for k, f in plane.items() for i in f}
        size = {k: area[f].sum() for k, f in plane.items()}
        meet = {}
        for i in hit:
            for o in hit[i]:
                if not dead[i] and not dead[o] and where[i] != where[o]:
                    meet.setdefault(where[i], set()).add(where[o])
                    meet.setdefault(where[o], set()).add(where[i])
        step = {}
        for k in sorted(meet, key=lambda q: size[q]):  # the bigger one steps behind the smaller
            taken = {step[o] for o in meet[k] if o in step}
            step[k] = next((q for q in range(max(taken, default=-1) + 1, 5)), None)
            if step[k] is None:
                step[k] = next((q for q in range(5) if q not in taken), 4)
            if step[k]:
                moved.add(k)
                f = ids[np.array(plane[k])]
                self.v[f] -= self.fn[f][:, None] * back * step[k]
        # the bake's borrowed charts point at triangles by number
        keep = np.ones(self.n, bool)
        keep[ids[dead]] = False
        hosts = set(self.host[self.host >= 0].tolist())
        keep[[i for i in ids[dead] if i in hosts]] = True
        new = np.cumsum(keep) - 1
        self.host = np.where(self.host >= 0, new[np.maximum(self.host, 0)], -1)
        for a in ("v", "nrm", "uv", "tint", "wind", "layer", "emit", "kind", "lm", "piece", "zone", "host", "fn", "uv2", "clear", "vkey"):
            setattr(self, a, getattr(self, a)[keep])
        self.n = int(keep.sum())
        return int((~keep).sum()), len(moved)

    # ---------------------------------------------------------------- lightmap charts
    def unwrap(self, size, pad=2.0):
        """UV2 for the lit kinds: grow charts of like-facing neighbours within a piece, lay each flat,
        turn it onto its tightest box and pack the boxes. Returns texels per metre."""
        ids = np.nonzero(self.is_kind(*LIT) & (self.host < 0))[0]
        v = self.v[ids].astype(np.float64)
        fn = self.fn[ids].astype(np.float64)
        chart = _charts(ids, v, fn, self.piece[ids])
        n = chart.max() + 1
        order = np.argsort(chart, kind="stable")
        b = np.concatenate([[0], np.nonzero(np.diff(chart[order]))[0] + 1, [len(order)]])
        # every chart onto its mean plane, then turned onto its tightest box
        m = np.zeros((n, 3))
        np.add.at(m, chart, fn)
        m /= np.linalg.norm(m, axis=1, keepdims=True) + 1e-12
        u = np.cross(np.where(np.abs(m[:, 2:]) > 0.7, [[1.0, 0, 0]], [[0, 0, 1.0]]), m)
        u /= np.linalg.norm(u, axis=1, keepdims=True)
        t = np.cross(m, u)
        local = np.stack([np.einsum("ijk,ik->ij", v, u[chart]), np.einsum("ijk,ik->ij", v, t[chart])], -1)
        local, w, h = _tight(local, order, b)
        sc = self.lm[ids[order[b[:-1]]]].astype(np.float64)
        lo, hi = 2.0, 60.0
        slim = 1.6  # texels: a thinner chart would slip between the bake's sample points, so it is stretched
        for _ in range(18):
            mid = (lo + hi) / 2
            pos = _pack(np.maximum(w * sc * mid, slim) + 2 * pad, np.maximum(h * sc * mid, slim) + 2 * pad, size)
            if pos is None:
                hi = mid
            else:
                lo, best = mid, pos
        d = lo
        fx, fy = np.maximum(sc * d, slim / np.maximum(w, 1e-6)), np.maximum(sc * d, slim / np.maximum(h, 1e-6))
        uv = local * np.stack([fx, fy], -1)[chart][:, None, :] + best[chart][:, None, :] + pad
        self.uv2[ids] = (uv / size).astype(np.float32)
        self.chart = np.full(self.n, -1, np.int32)
        self.chart[ids] = chart
        self.charts = n
        # a chart is a flat projection, so whatever lies on it can be laid out with it
        rid = np.nonzero(self.host >= 0)[0]
        hc = self.chart[self.host[rid]]
        for c in np.unique(hc):
            m = self.chart == c
            P, Q = self.v[m].reshape(-1, 3).astype(np.float64), self.uv2[m].reshape(-1, 2).astype(np.float64)
            p0, q0 = P.mean(0), Q.mean(0)
            A = np.linalg.lstsq(P - p0, Q - q0, rcond=1e-4)[0]
            r = rid[hc == c]
            q = (self.v[r].reshape(-1, 3) - p0) @ A + q0
            self.uv2[r] = np.clip(q, Q.min(0) + 0.7 / size, Q.max(0) - 0.7 / size).reshape(-1, 3, 2).astype(np.float32)
        return d


@numba.njit(cache=True)
def _tight(q, order, b):
    """Turns each chart onto the smallest box along one of its own edges, longer side across."""
    out = np.empty_like(q)
    n = len(b) - 1
    w, h = np.zeros(n), np.zeros(n)
    for c in range(n):
        f = order[b[c]:b[c + 1]]
        best, bc, bs = 1e30, 1.0, 0.0
        for i in f:
            for j in range(3):
                dx, dy = q[i, (j + 1) % 3, 0] - q[i, j, 0], q[i, (j + 1) % 3, 1] - q[i, j, 1]
                l = np.sqrt(dx * dx + dy * dy)
                if l < 1e-9:
                    continue
                cx, sx = dx / l, dy / l
                x0 = y0 = 1e30
                x1 = y1 = -1e30
                for k in f:
                    for p in range(3):
                        X, Y = q[k, p, 0] * cx + q[k, p, 1] * sx, -q[k, p, 0] * sx + q[k, p, 1] * cx
                        x0, x1, y0, y1 = min(x0, X), max(x1, X), min(y0, Y), max(y1, Y)
                a = (x1 - x0) * (y1 - y0)
                if a < best - 1e-9:
                    best, bc, bs = a, cx, sx
        x0 = y0 = 1e30
        x1 = y1 = -1e30
        for k in f:
            for p in range(3):
                X, Y = q[k, p, 0] * bc + q[k, p, 1] * bs, -q[k, p, 0] * bs + q[k, p, 1] * bc
                out[k, p, 0], out[k, p, 1] = X, Y
                x0, x1, y0, y1 = min(x0, X), max(x1, X), min(y0, Y), max(y1, Y)
        for k in f:
            for p in range(3):
                X, Y = out[k, p, 0] - x0, out[k, p, 1] - y0
                if y1 - y0 > x1 - x0:
                    X, Y = Y, X
                out[k, p, 0], out[k, p, 1] = X, Y
        w[c], h[c] = max(x1 - x0, y1 - y0), min(x1 - x0, y1 - y0)
    return out, w, h


def _charts(ids, v, fn, piece):
    """Union of triangles in a piece that share an edge and face within 50 degrees of the chart's first."""
    key = np.round(v * 2000).astype(np.int64)
    edges = {}
    n = len(ids)
    nb = [[] for _ in range(n)]
    for i in range(n):
        c = [tuple(key[i, j]) for j in range(3)]
        for j in range(3):
            a, b = c[j], c[(j + 1) % 3]
            e = (piece[i], a, b) if a < b else (piece[i], b, a)
            o = edges.get(e)
            if o is None:
                edges[e] = i
            else:
                nb[i].append(o)
                nb[o].append(i)
    chart = np.full(n, -1, np.int64)
    k = 0
    lump = {}
    ax = np.argmax(np.abs(fn), 1)
    side = ax * 2 + (fn[np.arange(n), ax] > 0)
    for i in np.nonzero(piece < 0)[0]:
        q = (piece[i], side[i])
        if q not in lump:
            lump[q] = k
            k += 1
        chart[i] = lump[q]
    for i in range(n):
        if chart[i] >= 0:
            continue
        seed = fn[i]
        st = [i]
        chart[i] = k
        while st:
            a = st.pop()
            for b in nb[a]:
                if chart[b] < 0 and fn[b] @ seed > 0.68 and fn[b] @ fn[a] > 0.68:
                    chart[b] = k
                    st.append(b)
        k += 1
    return chart


def _pack(w, h, size):
    """Skyline packing, tallest first."""
    order = np.argsort(-h * 100000 - w)
    if w.max() > size or (w * h).sum() > size * size:
        return None
    pos = np.zeros((len(w), 2))
    ok = _skyline(np.ceil(w[order]), np.ceil(h[order]), size, pos)
    if not ok:
        return None
    out = np.zeros_like(pos)
    out[order] = pos
    return out


@numba.njit(cache=True)
def _skyline(w, h, size, pos):
    sky = np.zeros(size, np.int64)
    cur = 0
    for i in range(len(w)):
        wi, hi = int(w[i]), int(h[i])
        bx, by = -1, 1 << 60
        x = 0
        step = max(1, wi // 8)
        while x + wi <= size:
            top = 0
            for q in range(x, x + wi):
                if sky[q] > top:
                    top = sky[q]
            if top < by:
                by, bx = top, x
                if top == 0:
                    break
            x += step
        if bx < 0 or by + hi > size:
            return False
        # slide left into the notch
        while bx > 0:
            if sky[bx - 1] <= by:
                bx -= 1
            else:
                break
        for q in range(bx, bx + wi):
            sky[q] = by + hi
        pos[i, 0], pos[i, 1] = bx, by
        cur += 1
    return True


# ====================================================================== glTF

def export(soup, path, cells=CELL, extra=None):
    """Cuts the soup into cells and writes <path>.gltf + .bin. Blender axes in, Godot axes out."""
    os.makedirs(os.path.dirname(path), exist_ok=True)
    c = soup.v.mean(1)
    names = np.empty(soup.n, object)
    for ki, kn in enumerate(soup.kinds):
        m = np.nonzero(soup.kind == ki)[0]
        if not len(m):
            continue
        s = cells[kn]
        gx, gy = np.floor(c[m, 0] / s).astype(int), np.floor(-c[m, 1] / s).astype(int)
        z = soup.zone[m]
        for i, a, b, q in zip(m, gx, gy, z):
            zn = soup.zones[q]
            names[i] = "dw_%s_%s" % (zn, kn) if zn else ("dw_x%+03d_z%+03d_%s" % (a, b, kn) if s < 300 else "dw_all_%s" % kn)
    blob, views, acc, meshes = [], [], [], []
    size = 0

    def put(arr, ctype, atype, target, norm=False, mm=None):
        nonlocal size
        d = arr.tobytes()
        pad = (-size) % 4
        if pad:
            blob.append(b"\0" * pad)
            size += pad
        views.append({"buffer": 0, "byteOffset": size, "byteLength": len(d), "target": target})
        blob.append(d)
        size += len(d)
        a = {"bufferView": len(views) - 1, "componentType": ctype, "count": len(arr) if arr.ndim > 1 else arr.size, "type": atype}
        if norm:
            a["normalized"] = True
        if mm:
            a["min"], a["max"] = mm
        acc.append(a)
        return len(acc) - 1

    def pair(a):
        """Two numbers a corner: 16 bits each where they lie between 0 and 1."""
        if a.min() >= 0 and a.max() <= 1:
            return put((a * 65535 + 0.5).astype(np.uint16), 5123, "VEC2", 34962, norm=True)
        return put(a.astype(np.float32), 5126, "VEC2", 34962)

    stats = {}
    for nm in sorted(set(names)):
        m = np.nonzero(names == nm)[0]
        kn = nm.rsplit("_", 1)[1]
        v = soup.v[m].reshape(-1, 3)
        n = soup.nrm[m].reshape(-1, 3)
        pos = np.stack([v[:, 0], v[:, 2], -v[:, 1]], 1).astype(np.float32)
        nr = np.stack([n[:, 0], n[:, 2], -n[:, 1]], 1).astype(np.float32)
        uv = soup.uv[m].reshape(-1, 2).copy()
        if kn in ("main", "detail"):
            # whole tiles off, so the numbers stay small
            uv -= np.repeat(np.floor(uv.reshape(-1, 3, 2).min(1)), 3, 0)
        uv2 = soup.uv2[m].reshape(-1, 2)
        dat = np.stack([np.repeat(soup.emit[m], 3), soup.clear[m].reshape(-1)], 1).astype(np.float32)
        col = np.concatenate([np.clip(soup.tint[m].reshape(-1, 3), 0, 1), np.repeat(soup.layer[m] / 255.0, 3)[:, None]], 1)
        col = (col * 255 + 0.5).astype(np.uint8)
        if hasattr(soup, "leaf") and kn in ("foliage", "grass"):
            dat[:, 0] = soup.leaf[m].reshape(-1)
        key = np.concatenate([np.round(pos * 4000), np.round(nr * 500), np.round(uv * 16000), np.round(uv2 * 65536 * (1 if kn in LIT or kn == "terrain" else 0.02)),
                              np.round(dat * [500, 20]), col], 1).astype(np.int64)
        _, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True)
        inv = inv.reshape(-1)
        order = np.argsort(first)
        rank = np.empty_like(order)
        rank[order] = np.arange(len(order))
        idx = rank[inv]
        f = first[order]
        t = idx.reshape(-1, 3)
        t = t[(t[:, 0] != t[:, 1]) & (t[:, 1] != t[:, 2]) & (t[:, 0] != t[:, 2])]
        at = {"POSITION": put(pos[f], 5126, "VEC3", 34962, mm=([float(q) for q in pos[f].min(0)], [float(q) for q in pos[f].max(0)])),
              "NORMAL": put(nr[f], 5126, "VEC3", 34962), "TEXCOORD_0": put(uv[f].astype(np.float32), 5126, "VEC2", 34962),
              "TEXCOORD_1": pair(uv2[f]), "TEXCOORD_2": pair(dat[f]),
              "COLOR_0": put(col[f], 5121, "VEC4", 34962, norm=True)}
        big = len(f) > 65535
        ii = put(t.reshape(-1).astype(np.uint32 if big else np.uint16), 5125 if big else 5123, "SCALAR", 34963)
        meshes.append({"name": nm, "primitives": [{"attributes": at, "indices": ii, "mode": 4}]})
        q = stats.setdefault(kn, [0, 0, 0])
        q[0] += 1
        q[1] += len(t)
        q[2] += len(f)
    name = os.path.basename(path)
    g = {"asset": {"version": "2.0", "generator": "raw_assets/levels/island/ikit.py", "extras": extra or {}}, "scene": 0,
         "scenes": [{"name": "Scene", "nodes": list(range(len(meshes)))}], "nodes": [{"name": m["name"], "mesh": i} for i, m in enumerate(meshes)],
         "meshes": meshes, "accessors": acc, "bufferViews": views, "buffers": [{"uri": name + ".bin", "byteLength": size}]}
    with open(path + ".bin", "wb") as fh:
        for b in blob:
            fh.write(b)
    json.dump(g, open(path + ".gltf", "w"), separators=(",", ":"))
    return stats, len(meshes), size
