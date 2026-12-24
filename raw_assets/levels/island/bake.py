"""Daylight for Deep Water: run after build.py.
    python3 raw_assets/levels/island/bake.py [--size 4096] [--spp 48] [--quick]

1. The lit meshes' lightmap (UV2) and the ground's own, seen from above: sun, sky, lamps and
   four bounces from tracer.c, stored as sqrt(light / 8) like the other maps.
2. The light at every leaf corner (both faces) into the leaves' data channel.
3. The light on either side of every door, for the doors that swing in the game.
4. assets/levels/island/island.gltf in cells for the phone.
"""
import json
import os
import pickle
import sys
import time

import cv2
import numba
import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import ikit  # noqa: E402
from plan import H, HM, covered  # noqa: E402
from jkit import Noise2  # noqa: E402
from tracer import Tracer  # noqa: E402

OUT = os.path.normpath(os.path.join(HERE, "..", "..", "..", "assets", "levels", "island"))
BUILD = os.path.join(HERE, "_build")
LM_MAX, LEAF = 8.0, 0.25
QUICK = "--quick" in sys.argv


def arg(n, d):
    return type(d)(sys.argv[sys.argv.index(n) + 1]) if n in sys.argv else d


SIZE, SPP = arg("--size", 1024 if QUICK else 4096), arg("--spp", 12 if QUICK else 48)
TSIZE = 512 if QUICK else 2048
T0 = time.time()


def log(*a):
    print("[%6.1f s]" % (time.time() - T0), *a, flush=True)


@numba.njit(parallel=True, cache=True)
def smooth(rgb, tri, nrm, step, sig):
    """One a-trous pass: averages with texels of the same chart that face the same way and aren't much brighter or darker."""
    h, w = tri.shape
    out = np.empty_like(rgb)
    ker = (0.0625, 0.25, 0.375, 0.25, 0.0625)
    for y in numba.prange(h):
        for x in range(w):
            c = tri[y, x]
            if c < 0:
                out[y, x] = rgb[y, x]
                continue
            l0 = np.sqrt(rgb[y, x, 0] + rgb[y, x, 1] + rgb[y, x, 2])
            s0 = s1 = s2 = ws = 0.0
            for j in range(-2, 3):
                yy = y + j * step
                if yy < 0 or yy >= h:
                    continue
                for i in range(-2, 3):
                    xx = x + i * step
                    if xx < 0 or xx >= w or tri[yy, xx] != c:
                        continue
                    d = nrm[y, x, 0] * nrm[yy, xx, 0] + nrm[y, x, 1] * nrm[yy, xx, 1] + nrm[y, x, 2] * nrm[yy, xx, 2]
                    if d < 0.9:
                        continue
                    dl = (np.sqrt(rgb[yy, xx, 0] + rgb[yy, xx, 1] + rgb[yy, xx, 2]) - l0) / sig
                    q = ker[j + 2] * ker[i + 2] * np.exp(-dl * dl)
                    s0 += q * rgb[yy, xx, 0]
                    s1 += q * rgb[yy, xx, 1]
                    s2 += q * rgb[yy, xx, 2]
                    ws += q
            out[y, x, 0], out[y, x, 1], out[y, x, 2] = s0 / ws, s1 / ws, s2 / ws
    return out


def fill(rgb, ok, n):
    rgb, m = rgb.astype(np.float32).copy(), ok.astype(np.float32)
    for _ in range(n):
        s, w = cv2.blur(rgb * m[..., None], (3, 3)), cv2.blur(m, (3, 3))
        g = (m == 0) & (w > 1e-5)
        rgb[g] = s[g] / w[g][:, None]
        m[g] = 1
    return rgb, m > 0


def encode(rgb):
    return (np.sqrt(np.clip(rgb / LM_MAX, 0, 1)) * 255 + 0.5).astype(np.uint8)


def main():
    s = pickle.load(open(os.path.join(BUILD, "soup.pkl"), "rb"))
    lp = os.path.join(OUT, "layout.json")
    lay = json.load(open(lp))
    tr = Tracer(s, [m for m in lay["markers"] if m["kind"] == "light"])
    log("scene", s.n, "triangles")
    tell = [0.0]

    def prog(f):
        if f - tell[0] > 0.2:
            tell[0] = f
            log("  %.0f %%" % (f * 100))
    # ---- buildings and props
    lit = np.nonzero(s.is_kind(*ikit.LIT))[0]
    tri, bar = tr.texels(lit, SIZE, SIZE)
    on = np.nonzero(tri.ravel() >= 0)[0]
    t = lit[tri.ravel()[on]]
    b = bar.reshape(-1, 2)[on]
    w = np.stack([1 - b.sum(1), b[:, 0], b[:, 1]], 1)
    pos = np.einsum("ij,ijk->ik", w, s.v[t])
    nr = np.einsum("ij,ijk->ik", w, s.nrm[t])
    nr /= np.maximum(np.linalg.norm(nr, axis=1, keepdims=True), 1e-9)
    flat = s.fn[t]
    nr = np.where((nr * flat).sum(1, keepdims=True) > 0.3, nr, flat).astype(np.float32)
    # start clear of the face itself where the smooth normal leans away from it
    pos = (pos + flat * 0.004).astype(np.float32)
    # texels in random order: neighbours don't share noise, threads share work
    order = np.random.default_rng(0).permutation(len(on)) if not QUICK else np.arange(len(on))
    log("lightmap: %.1f M texels at %d spp" % (len(on) / 1e6, SPP))
    d, i, back = tr.light(pos[order], nr[order], SPP, 6, 4, log=prog)
    inv = np.empty_like(order)
    inv[order] = np.arange(len(order))
    d, i, back = d[inv], i[inv], back[inv]
    log("traced")
    shp = (SIZE * SIZE, 3)
    D, I, N = np.zeros(shp, np.float32), np.zeros(shp, np.float32), np.zeros(shp, np.float32)
    D[on], I[on], N[on] = d, i, nr
    C = np.full(SIZE * SIZE, -1, np.int32)
    ok = back < 0.35
    C[on[ok]] = s.chart[t[ok]] if hasattr(s, "chart") else s.piece[t[ok]]
    C = C.reshape(SIZE, SIZE)
    D, I, N = D.reshape(SIZE, SIZE, 3), I.reshape(SIZE, SIZE, 3), N.reshape(SIZE, SIZE, 3)
    for st, sg in ((1, 0.5), (2, 0.28), (4, 0.16)) if not QUICK else ((1, 0.8),):
        I = smooth(I, C, N, st, sg)
    D = smooth(D, C, N, 1, 0.22)
    rgb, _ = fill(D + I, C >= 0, 10)
    Image.fromarray(encode(rgb)).save(os.path.join(OUT, "lightmap.png"))
    v = (D + I)[C >= 0]
    log("lightmap.png: mean %.3f, median %.3f, p99 %.2f, buried %.1f %%" % (v.mean(), np.median(v), np.percentile(v, 99), 100 * (1 - ok.mean())))
    # ---- the ground, from above
    a = (np.arange(TSIZE) + 0.5) / TSIZE * 2 * HM - HM
    X, Y = np.meshgrid(a, -a)
    gx = np.arange(-HM, HM + 1.0)
    GX, GY = np.meshgrid(gx, gx)
    Z = H(GX, GY).astype(np.float32)
    mx, my = (X + HM).astype(np.float32), (Y + HM).astype(np.float32)
    z = cv2.remap(Z, mx, my, cv2.INTER_LINEAR)
    zx, zy = np.gradient(Z)[1], np.gradient(Z)[0]
    nx, ny = cv2.remap(zx.astype(np.float32), mx, my, cv2.INTER_LINEAR), cv2.remap(zy.astype(np.float32), mx, my, cv2.INTER_LINEAR)
    nn = np.stack([-nx, -ny, np.ones_like(nx)], -1)
    nn /= np.linalg.norm(nn, axis=-1, keepdims=True)
    use = (z > -0.6) & ~covered(X, Y)
    q = np.stack([X, Y, z + 0.03], -1)[use]
    d, i, back = tr.light(q, nn[use], SPP, 8, 3)
    D, I = np.zeros((TSIZE, TSIZE, 3), np.float32), np.zeros((TSIZE, TSIZE, 3), np.float32)
    D[use], I[use] = d, i
    C = np.where(use, 0, -1).astype(np.int32)
    bad = np.zeros((TSIZE, TSIZE), bool)
    bad[use] = back > 0.5
    N = nn.astype(np.float32)
    for st, sg in ((1, 0.5), (2, 0.26), (4, 0.15)) if not QUICK else ((1, 0.8),):
        I = smooth(I, C, N, st, sg)
    rgb, _ = fill(D + I, use & ~bad, 12)
    n1, n2 = Noise2(5, 3.2, 4)(X, Y), Noise2(6, 0.5, 2)(X, Y)
    soil = np.clip(0.18 + 0.15 * n1 + 0.05 * n2, 0.0, 0.36)
    Image.fromarray(np.dstack([encode(rgb), (soil * 255).astype(np.uint8)]), "RGBA").save(os.path.join(OUT, "terrain_lightmap.png"))
    log("terrain_lightmap.png: median %.3f" % np.median((D + I)[use]))
    m = s.is_kind("terrain")
    s.uv2[m] = np.stack([(s.v[m][..., 0] + HM) / (2 * HM), (HM - s.v[m][..., 1]) / (2 * HM)], -1)
    # ---- leaves, at the corners
    m = np.nonzero(s.is_kind("foliage", "grass"))[0]
    c = s.v[m].mean(1, keepdims=True)
    q = (s.v[m] * 0.93 + c * 0.07).reshape(-1, 3)
    nl = np.repeat(s.fn[m], 3, 0)
    d, i, _ = tr.light(q, nl, max(12, SPP // 2), 8, 3, thin=np.ones(len(q), np.uint8))
    lum = (d + i) @ np.array([0.3, 0.55, 0.15], np.float32)
    s.leaf = np.zeros((s.n, 3), np.float32)
    # one value per corner of a card, whichever triangle asks
    key, ix = np.unique(s.vkey[m].ravel(), return_inverse=True)
    lum = (np.bincount(ix, lum) / np.bincount(ix))[ix]
    s.leaf[m] = np.clip(lum * LEAF, 0, 1).reshape(-1, 3)
    log("leaves: median %.2f" % np.median(lum))
    # ---- how much open sky each corner of the buildings sees: outdoors tile and glass mirror it, indoors they don't
    m = np.nonzero(s.is_kind(*ikit.LIT))[0]
    c = s.v[m].mean(1, keepdims=True)
    q = (s.v[m] * 0.9 + c * 0.1).reshape(-1, 3)
    _, i, _ = tr.light(q, np.repeat(s.fn[m], 3, 0), 40, 1, 1)
    top = float(tr.light(np.array([[0, 0, 60.0]]), np.array([[0, 0, 1.0]]), 4000, 1, 1)[1].mean())
    vis = i.mean(1) / top
    key, ix = np.unique(np.concatenate([s.vkey[m].reshape(-1, 1), np.repeat(np.round(s.fn[m] * 20), 3, 0).astype(np.int64)], 1), axis=0, return_inverse=True)
    ix = ix.reshape(-1)
    vis = (np.bincount(ix, vis) / np.bincount(ix))[ix]
    s.clear = np.ones((s.n, 3), np.float32)
    s.clear[m] = np.clip(vis, 0, 1).reshape(-1, 3)
    # ---- doors: what falls on each face
    ds = [k for k in lay["markers"] if k["kind"] == "door"]
    P, NN = [], []
    for k in ds:
        y = np.radians(k["yaw"])
        n = np.array([-np.sin(y), np.cos(y), 0.0])
        for sg in (1, -1):
            for h in (0.6, 1.5):
                P.append(np.array(k["p"]) + n * sg * 0.32 + [0, 0, h])
                NN.append(n * sg)
    d, i, _ = tr.light(np.array(P), np.array(NN), 512, 32, 4)
    L = (d + i).reshape(len(ds), 2, 2, 3).mean(2)
    for k, l in zip(ds, L):
        k["lit"] = [[round(float(v), 3) for v in f] for f in l]
    json.dump(lay, open(lp, "w"), separators=(",", ":"))
    st, n, size = ikit.export(s, os.path.join(OUT, "island"), extra={"map": "Deep Water"})
    log("island.gltf: %d meshes, %.1f MB" % (n, size / 1e6), st)
    pickle.dump(s, open(os.path.join(BUILD, "baked.pkl"), "wb"), protocol=4)


if __name__ == "__main__":
    main()
