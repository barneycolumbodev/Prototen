"""Can everyone get everywhere? Walks Deep Water's colliders by the rules IslandMap bakes its
navigation mesh with (cell 0.25 m, radius 0.5, height 1.8, climb 0.2, slope 40) and floods out
from the player's start. Prints every spawn, room and door that can't be reached and draws a map.
    python3 raw_assets/levels/island/navcheck.py"""
import json
import math
import os
import sys

import numba
import numpy as np
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from ikit import rot_x, rot_y, rot_z  # noqa: E402

LAY = os.path.normpath(os.path.join(HERE, "..", "..", "..", "assets", "levels", "island", "layout.json"))
CELL, RAD, TALL, CLIMB = 0.25, 0.5, 1.8, 0.2


def spans(lay, X, Y):
    """Every collider as [bottom, top, top face's upward tilt] over the grid cells it covers."""
    h, w = X.shape
    cols = [[] for _ in range(h * w)]
    x0, y0 = X[0, 0], Y[0, 0]
    for c in lay["colliders"]:
        s = np.array([max(v, 0.02) / 2 for v in c["s"]])
        R = rot_z(c.get("yaw", 0)) @ rot_x(c.get("rx", 0)) @ rot_y(c.get("ry", 0))
        cen = np.array(c["c"])
        ext = np.abs(R) @ s
        i0, i1 = max(0, int((cen[0] - ext[0] - x0) / CELL)), min(w, int((cen[0] + ext[0] - x0) / CELL) + 2)
        j0, j1 = max(0, int((cen[1] - ext[1] - y0) / CELL)), min(h, int((cen[1] + ext[1] - y0) / CELL) + 2)
        if i1 <= i0 or j1 <= j0:
            continue
        gx, gy = X[j0:j1, i0:i1].ravel(), Y[j0:j1, i0:i1].ravel()
        o = (np.stack([gx, gy, np.zeros_like(gx)], 1) - [cen[0], cen[1], cen[2]]) @ R
        d = R.T @ np.array([0, 0, 1.0])
        lo, hi, up = np.full(len(gx), -1e9), np.full(len(gx), 1e9), np.zeros(len(gx))
        ok = np.ones(len(gx), bool)
        axes = (0, 1, 2) if c.get("shape") != "cyl" else (2,)
        for a in axes:
            if abs(d[a]) < 1e-9:
                ok &= np.abs(o[:, a]) <= s[a]
                continue
            t0, t1 = (-s[a] - o[:, a]) / d[a], (s[a] - o[:, a]) / d[a]
            t0, t1 = np.minimum(t0, t1), np.maximum(t0, t1)
            lo = np.maximum(lo, t0)
            up = np.where(t1 < hi, abs(d[a]), up)
            hi = np.minimum(hi, t1)
        if c.get("shape") == "cyl":
            A = d[0] ** 2 + d[1] ** 2
            B = o[:, 0] * d[0] + o[:, 1] * d[1]
            q = o[:, 0] ** 2 + o[:, 1] ** 2 - s[0] ** 2
            if A < 1e-9:
                ok &= q <= 0
            else:
                D = B * B - A * q
                ok &= D > 0
                r = np.sqrt(np.maximum(D, 0))
                up = np.where((-B + r) / A < hi, 0.5, up)
                lo, hi = np.maximum(lo, (-B - r) / A), np.minimum(hi, (-B + r) / A)
        ok &= hi > lo
        for i in np.nonzero(ok)[0]:
            j, k = divmod(i, i1 - i0)
            cols[(j0 + j) * w + i0 + k].append((lo[i], hi[i], up[i]))
    m = max(len(c) for c in cols)
    out = np.full((h * w, m, 3), 1e9)
    for i, c in enumerate(cols):
        for j, q in enumerate(sorted(c)):
            out[i, j] = q
    return out


@numba.njit(cache=True)
def flood(zs, ok, cnt, start, climb):
    h, w, m = zs.shape
    seen = np.zeros((h, w, m), np.bool_)
    st = [start]
    seen[start] = True
    while st:
        y, x, k = st.pop()
        for dy, dx in ((0, 1), (1, 0), (0, -1), (-1, 0)):
            yy, xx = y + dy, x + dx
            if yy < 0 or xx < 0 or yy >= h or xx >= w:
                continue
            for q in range(cnt[yy, xx]):
                if ok[yy, xx, q] and not seen[yy, xx, q] and abs(zs[yy, xx, q] - zs[y, x, k]) <= climb:
                    seen[yy, xx, q] = True
                    st.append((yy, xx, q))
    return seen


@numba.njit(cache=True)
def edges(zs, walk, cnt, climb):
    """Distance (in cells, by steps) from each floor cell to the nearest place its floor stops."""
    h, w, m = zs.shape
    dist = np.full((h, w, m), 99, np.int32)
    for y in range(h):
        for x in range(w):
            for k in range(cnt[y, x]):
                if not walk[y, x, k]:
                    dist[y, x, k] = 0
                    continue
                n = 0
                for dy, dx in ((0, 1), (1, 0), (0, -1), (-1, 0)):
                    yy, xx = y + dy, x + dx
                    if yy < 0 or xx < 0 or yy >= h or xx >= w:
                        continue
                    for q in range(cnt[yy, xx]):
                        if walk[yy, xx, q] and abs(zs[yy, xx, q] - zs[y, x, k]) <= climb:
                            n += 1
                            break
                if n < 4:
                    dist[y, x, k] = 0
    for it in range(1, 5):
        for y in range(h):
            for x in range(w):
                for k in range(cnt[y, x]):
                    if dist[y, x, k] <= it:
                        continue
                    for dy, dx in ((0, 1), (1, 0), (0, -1), (-1, 0), (1, 1), (1, -1), (-1, 1), (-1, -1)):
                        yy, xx = y + dy, x + dx
                        if yy < 0 or xx < 0 or yy >= h or xx >= w:
                            continue
                        for q in range(cnt[yy, xx]):
                            if dist[yy, xx, q] == it - 1 and abs(zs[yy, xx, q] - zs[y, x, k]) <= climb * (1.4 if dy and dx else 1):
                                dist[y, x, k] = it
                                break
    return dist


class Nav:
    def __init__(self, lay, x0=-68, x1=68, y0=-62, y1=68):
        self.lay = lay
        xs, ys = np.arange(x0 + CELL / 2, x1, CELL), np.arange(y0 + CELL / 2, y1, CELL)
        self.x0, self.y0 = x0, y0
        X, Y = np.meshgrid(xs, ys)
        h, w = X.shape
        hm = lay["heightmap"]
        n = hm["w"]
        g = np.array(hm["data"]).reshape(n, n)[::-1]  # rows by y now
        gx, gy = np.clip(X - hm["origin"][0], 0, n - 1.001), np.clip(Y - hm["origin"][1], 0, n - 1.001)
        i, j = gx.astype(int), gy.astype(int)
        u, v = gx - i, gy - j
        a, b, c, d = g[j, i], g[j, i + 1], g[j + 1, i], g[j + 1, i + 1]
        z = (a * (1 - u) + b * u) * (1 - v) + (c * (1 - u) + d * u) * v
        sl = np.hypot((b - a) * (1 - v) + (d - c) * v, (c - a) * (1 - u) + (d - b) * u)
        self.zs, self.walk, self.cnt = _floors(spans(lay, X, Y), z.ravel(), 1 / np.sqrt(1 + sl.ravel() ** 2), h, w, 14, TALL, math.cos(math.radians(40)))
        step = CLIMB + 0.03
        self.dist = edges(self.zs, self.walk, self.cnt, max(step, CELL * math.tan(math.radians(40))))
        self.ok = self.dist >= 2
        s = next(m for m in lay["markers"] if m["kind"] == "player_start")["p"]
        self.start = self.near(s, 1.5)
        self.seen = flood(self.zs, self.ok, self.cnt, self.start, max(step, CELL * math.tan(math.radians(40))))

    def near(self, q, r, seen=None):
        best, at = 1e9, None
        cx, cy, n = int((q[0] - self.x0) / CELL), int((q[1] - self.y0) / CELL), int(r / CELL)
        for y in range(max(0, cy - n), min(self.zs.shape[0], cy + n + 1)):
            for x in range(max(0, cx - n), min(self.zs.shape[1], cx + n + 1)):
                for k in range(self.cnt[y, x]):
                    if self.ok[y, x, k] and (seen is None or seen[y, x, k]):
                        d = math.hypot((x + 0.5) * CELL + self.x0 - q[0], (y + 0.5) * CELL + self.y0 - q[1]) + 2 * abs(self.zs[y, x, k] - q[2])
                        if d < best:
                            best, at = d, (y, x, k)
        self.d = best
        return at


@numba.njit(cache=True)
def _floors(S, G, GN, h, w, M, tall, cosm):
    """Tops of the solid (boxes joined where they touch) with room for a man over them."""
    zs, walk, cnt = np.zeros((h, w, M)), np.zeros((h, w, M), np.bool_), np.zeros((h, w), np.int32)
    n = S.shape[1]
    lo, hi, up = np.zeros(n + 1), np.zeros(n + 1), np.zeros(n + 1)
    for i in range(len(S)):
        y, x = i // w, i % w
        m = 1
        lo[0], hi[0], up[0] = -1e9, G[i], GN[i]
        for j in range(n):
            if S[i, j, 0] > 1e8:
                break
            lo[m], hi[m], up[m] = S[i, j]
            m += 1
        # merge from the bottom (sorted by lo)
        k = 0
        top, tu = hi[0], up[0]
        for j in range(1, m + 1):
            nl = lo[j] if j < m else 1e9
            if nl > top + 0.02:
                if nl - top >= tall and k < M:
                    zs[y, x, k], walk[y, x, k] = top, tu >= cosm
                    k += 1
                if j < m:
                    top, tu = hi[j], up[j]
            elif j < m and hi[j] > top:
                top, tu = hi[j], up[j]
        cnt[y, x] = k
        for q in range(k // 2):  # highest first, as the map draws them
            a, b = zs[y, x, q], walk[y, x, q]
            zs[y, x, q], walk[y, x, q] = zs[y, x, k - 1 - q], walk[y, x, k - 1 - q]
            zs[y, x, k - 1 - q], walk[y, x, k - 1 - q] = a, b
    return zs, walk, cnt


def main():
    lay = json.load(open(LAY))
    nv = Nav(lay)
    bad = 0
    print("reached %.0f m2 of floor" % (nv.seen.sum() * CELL ** 2))
    for m in lay["markers"]:
        if m["kind"] == "spawn":
            nv.near(m["p"], 3.0, nv.seen)
            if nv.d > 0.8:
                bad += 1
                print("SPAWN off the net", m["p"], "nearest %.2f m" % nv.d)
        elif m["kind"] == "door":
            y = math.radians(m["yaw"])
            for s in (-1, 1):
                q = [m["p"][0] - math.sin(y) * 0.9 * s, m["p"][1] + math.cos(y) * 0.9 * s, m["p"][2]]
                nv.near(q, 1.2, nv.seen)
                if nv.d > 0.75:
                    bad += 1
                    print("DOOR side unreachable", m["building"], m["style"], [round(v, 1) for v in m["p"]], "side", s, "%.2f" % nv.d)
        elif m["kind"] == "cover":
            nv.near([*m["p"][:2], m["p"][2]], m["half"], nv.seen)
            if nv.d > 6:
                print("cover sheet far from floor", m["p"], nv.d)
    print("problems:", bad)
    h, w = nv.cnt.shape
    im = np.full((h, w, 3), 30, np.uint8)
    for lvl in range(nv.zs.shape[2] - 1, -1, -1):
        z, s, o, wk = nv.zs[..., lvl], nv.seen[..., lvl], nv.ok[..., lvl], nv.walk[..., lvl]
        on = (nv.cnt > lvl) & (z > -1.0) & (z < 6.9)
        g = np.clip(70 + z * 18, 40, 220).astype(np.uint8)
        im[on & ~wk] = (24, 24, 24)
        im[on & wk & ~o] = (90, 60, 40)
        im[on & o & ~s] = (200, 40, 40)
        for c, f in enumerate((0.55, 1.0, 0.7)):
            im[..., c] = np.where(on & s, (g * f).astype(np.uint8), im[..., c])
    q = Image.fromarray(im[::-1]).resize((w * 2, h * 2), Image.NEAREST)
    d = ImageDraw.Draw(q)
    P = lambda v: ((v[0] - nv.x0) / CELL * 2, (h - (v[1] - nv.y0) / CELL) * 2)  # noqa: E731
    for m in lay["markers"]:
        if m["kind"] in ("spawn", "player_start", "door"):
            x, y = P(m["p"])
            c = {"spawn": (255, 70, 60), "player_start": (80, 170, 255), "door": (255, 210, 60)}[m["kind"]]
            r = 3 if m["kind"] == "door" else 6
            d.ellipse([x - r, y - r, x + r, y + r], fill=c)
    q.save(os.path.join(HERE, "_build", "nav.png"))


if __name__ == "__main__":
    main()
