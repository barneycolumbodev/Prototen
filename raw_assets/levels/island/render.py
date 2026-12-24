"""Preview shots of Deep Water with the game's own light: the baked maps, the shaders' maths, AgX.
    python3 raw_assets/levels/island/render.py cam_pool cam_court [--w 960] [--out dir]
    python3 raw_assets/levels/island/render.py --eye x,y,z --at x,y,z --name shot
Not the engine (tools/views.sh is), but the same numbers, in seconds."""
import json
import math
import os
import pickle
import sys

import cv2
import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import ikit  # noqa: E402,F401
from plan import TO_SUN, shore  # noqa: E402
from tracer import SKY, Tracer, srgb  # noqa: E402

OUT = os.path.normpath(os.path.join(HERE, "..", "..", "..", "assets", "levels", "island"))
BUILD = os.path.join(HERE, "_build")
SUNC, SKYC = np.array([1.0, 0.953, 0.80]) ** 2.2, np.array([0.70, 0.82, 0.935]) ** 2.2


def agx(c):
    m = np.array([[0.54490813676363087053, 0.14044005884001287035, 0.088827411851915368603],
                  [0.37377945959812267119, 0.75410959864013760045, 0.17887712465043811023],
                  [0.081384976686407536266, 0.10543358536857773485, 0.73224999956948382528]])
    o = np.array([[1.9645509602733325934, -0.29932243390911083839, -0.16436833806080403409],
                  [-0.85585845117807513559, 1.3264510741502356555, -0.23822464068860595117],
                  [-0.10886710826831608324, -0.027084020983874825605, 1.402665347143271889]])
    c = np.maximum(np.maximum(c, 0) @ m, 1e-10)
    lo, hi = -12.4739311883324, 4.02606881166759
    x = (np.clip(np.log2(c), lo, hi) - lo) / (hi - lo)
    x2 = x * x
    x4 = x2 * x2
    x = 0.021 * x + 4.0111 * x2 - 25.682 * x2 * x + 70.359 * x4 - 74.778 * x4 * x + 27.069 * x4 * x2
    return np.maximum(np.power(np.maximum(x, 0), 2.4) @ o, 0)


class Shot:
    def __init__(self, leafy=True):
        self.s = s = pickle.load(open(os.path.join(BUILD, "baked.pkl"), "rb"))
        self.flag = "--backs" in sys.argv
        self.lay = json.load(open(os.path.join(OUT, "layout.json")))
        self.tr = Tracer(s, [])
        self.mips = {}
        for i, n in enumerate(self.tr.names):
            a = self.tr.tiles[n].astype(np.float32) / 255
            a = np.dstack([srgb(a[..., :3]), a[..., 3]]).astype(np.float32)
            lv = [a]
            while lv[-1].shape[0] > 8:
                lv.append(cv2.resize(lv[-1], None, fx=0.5, fy=0.5, interpolation=cv2.INTER_AREA))
            self.mips[i] = lv
        dec = lambda f: (np.asarray(Image.open(os.path.join(OUT, f))).astype(np.float32) / 255)  # noqa: E731
        self.lm, self.tlm = dec("lightmap.png"), dec("terrain_lightmap.png")
        self.sky = srgb(np.asarray(Image.open(SKY).convert("RGB"), np.float32) / 255).astype(np.float32)
        self.gloss = np.array([self.tr.meta["layers"][n].get("gloss", 0) for n in self.tr.names], np.float32)
        e1, e2 = s.v[:, 1] - s.v[:, 0], s.v[:, 2] - s.v[:, 0]
        a3 = np.linalg.norm(np.cross(e1, e2), axis=1)
        u1, u2 = s.uv[:, 1] - s.uv[:, 0], s.uv[:, 2] - s.uv[:, 0]
        self.dens = np.sqrt(np.abs(u1[:, 0] * u2[:, 1] - u1[:, 1] * u2[:, 0]) / np.maximum(a3, 1e-9)) * 1024

    @staticmethod
    def bil(img, u, v, wrap=True):
        h, w = img.shape[:2]
        x, y = u * w - 0.5, v * h - 0.5
        i, j = np.floor(x).astype(np.int64), np.floor(y).astype(np.int64)
        f, g = (x - i)[:, None], (y - j)[:, None]
        q = (lambda a, n: a % n) if wrap else (lambda a, n: np.clip(a, 0, n - 1))
        a, b, c, d = img[q(j, h), q(i, w)], img[q(j, h), q(i + 1, w)], img[q(j + 1, h), q(i, w)], img[q(j + 1, h), q(i + 1, w)]
        return (a * (1 - f) + b * f) * (1 - g) + (c * (1 - f) + d * f) * g

    def tex(self, layer, u, v, texels):
        out = np.zeros((len(u), 4), np.float32)
        lod = np.clip(np.round(np.log2(np.maximum(texels, 1e-6))), 0, 7).astype(int)
        for l in np.unique(layer):
            for q in np.unique(lod[layer == l]):
                m = (layer == l) & (lod == q)
                out[m] = self.bil(self.mips[l][min(q, len(self.mips[l]) - 1)], u[m], v[m])
        return out

    def sky_at(self, d):
        u = np.arctan2(d[:, 0], -d[:, 1]) / (2 * math.pi) % 1.0
        v = np.arccos(np.clip(d[:, 2], -1, 1)) / math.pi
        return self.bil(self.sky, u, v)[:, :3]

    def shoot(self, eye, at, w=960, h=540, fov=70.0, ss=2, fog=True, glow=True):
        W, HH = w * ss, h * ss
        eye, at = np.asarray(eye, float), np.asarray(at, float)
        f = at - eye
        f /= np.linalg.norm(f)
        r = np.cross(f, [0, 0, 1.0])
        r /= np.linalg.norm(r)
        up = np.cross(r, f)
        tv = math.tan(math.radians(fov / 2))
        x, y = np.meshgrid((np.arange(W) + 0.5) / W * 2 - 1, 1 - (np.arange(HH) + 0.5) / HH * 2)
        d = f + r * (x * tv * w / h)[..., None] + up * (y * tv)[..., None]
        d = (d / np.linalg.norm(d, axis=-1, keepdims=True)).reshape(-1, 3)
        t, b, tri = self.tr.camera(np.broadcast_to(eye, d.shape), d)
        col = np.zeros((len(d), 3), np.float32)
        miss = tri < 0
        col[miss] = self.sky_at(d[miss])
        pa = 2 * tv / HH
        for a in range(0, len(d), 2000000):
            q = np.arange(a, min(len(d), a + 2000000))
            q = q[tri[q] >= 0]
            col[q] = self.shade(tri[q], b[q], eye + d[q] * t[q][:, None], d[q], t[q], pa)
        if fog:
            k = np.where(miss, 0, np.clip((t - 20) / 1500, 0, 1) ** 0.8 * 0.9)[:, None]
            hz = np.array([0.60, 0.75, 0.845])
            col = col * (1 - k) + hz * k
        img = col.reshape(HH, W, 3)
        img = cv2.resize(img.astype(np.float32), (w, h), interpolation=cv2.INTER_AREA)
        if glow:
            br = np.maximum(img - 1.15, 0)
            img = img + cv2.GaussianBlur(br, (0, 0), w / 90) * 0.25 + cv2.GaussianBlur(br, (0, 0), w / 28) * 0.12
        o = agx(img.reshape(-1, 3)).reshape(h, w, 3)
        o = np.where(o <= 0.0031308, o * 12.92, 1.055 * np.power(np.maximum(o, 1e-9), 1 / 2.4) - 0.055)
        g = o.mean(-1, keepdims=True)
        o = g + (o - g) * 1.12
        o = np.where(o < 0.42, 0.42 * np.power(np.clip(o, 0, 1) / 0.42, 1.06), 1 - 0.58 * np.power(np.clip(1 - o, 0, 1) / 0.58, 1.06))
        return Image.fromarray((np.clip(o, 0, 1) * 255 + 0.5).astype(np.uint8))

    def shade(self, tri, b, P, d, t, pa):
        s = self.s
        w = np.stack([1 - b.sum(1), b[:, 0], b[:, 1]], 1)
        mix = lambda a: np.einsum("ij,ij...->i...", w, a[tri])  # noqa: E731
        uv, uv2, tint, n = mix(s.uv), mix(s.uv2), mix(s.tint), mix(s.nrm)
        n /= np.linalg.norm(n, axis=1, keepdims=True) + 1e-9
        n = np.where((n * d).sum(1, keepdims=True) > 0, -n, n)
        kind, lay = s.kind[tri], s.layer[tri]
        cosv = np.abs((s.fn[tri] * d).sum(1))
        texels = t * pa * self.dens[tri] / np.sqrt(np.maximum(cosv, 0.06))
        out = np.zeros((len(tri), 3), np.float32)
        K = s.kinds.index
        wrong = ((s.fn[tri] * d).sum(1) > 0) & ~np.isin(kind, [K("foliage"), K("grass")])
        refl = d - 2 * (d * n).sum(1, keepdims=True) * n
        f1 = 1 - np.clip(-(d * n).sum(1), 0, 1)
        fres = (0.04 + 0.96 * f1 ** 5)[:, None]
        half = TO_SUN - d
        half /= np.linalg.norm(half, axis=1, keepdims=True)
        ndh = np.clip((n * half).sum(1), 0, 1)
        m = np.isin(kind, [K("main"), K("detail")])
        if m.any():
            a = self.tex(lay[m], uv[m, 0], uv[m, 1], texels[m])
            alb = a[:, :3] * tint[m] * 2
            l = self.bil(self.lm, uv2[m, 0], uv2[m, 1], False)[:, :3]
            l = l * l * 8
            l = l + 0.17 / (1 + 4 * l)
            c = alb * l + alb * a[:, 3:] * s.emit[tri[m]][:, None]
            gl = self.gloss[lay[m]][:, None] ** 2
            lit = np.clip((l.mean(1) - 0.5) / 0.7, 0, 1)[:, None]
            rs = np.maximum(refl[m], [-1, -1, 0.02])
            metal = (lay[m] == self.tr.names.index("brass"))[:, None]
            op = np.clip(mix(s.clear)[m] * 2.2, 0, 1)[:, None]
            env = self.sky_at(rs / np.linalg.norm(rs, axis=1, keepdims=True)) * op + l * 0.35 * (1 - op)
            c = c + gl * (fres[m] * env + lit * (ndh[m] ** 90)[:, None] * 1.6 * SUNC)
            c = np.where(metal, alb * (0.35 * l + 1.15 * env) + lit * (ndh[m] ** 50)[:, None] * 3.0 * alb, c)
            out[m] = c
        m = kind == K("terrain")
        if m.any():
            ix = [self.tr.names.index(q) for q in ("sand", "lawn", "litter", "gravel")]
            ti = [self.tr.meta["layers"][q]["tile_m"] for q in ("sand", "lawn", "litter", "gravel")]
            bk = self.bil(self.tlm, uv2[m, 0], uv2[m, 1], False)
            W = np.concatenate([tint[m], np.clip(1 - tint[m].sum(1, keepdims=True), 0, 1)], 1)
            soil = np.minimum(bk[:, 3], 0.36) - 0.18
            W = W * (1 + soil[:, None] * np.array([2.0, -2.6, -1.6, 2.4]))
            cs, hs = [], []
            for l, tl in zip(ix, ti):
                a = self.tex(np.full(m.sum(), l), P[m, 0] / tl, -P[m, 1] / tl, t[m] * pa / tl * 1024 / np.sqrt(np.maximum(cosv[m], 0.06)))[:, :3]
                cs.append(a)
                hs.append(np.sqrt(a.mean(1)) * 0.5)
            hw = W + np.stack(hs, 1) * (W > 0.03)
            e = np.maximum(hw - (hw.max(1, keepdims=True) - 0.24), 0) * (W > 0.03)
            alb = sum(c * e[:, i:i + 1] for i, c in enumerate(cs)) / np.maximum(e.sum(1, keepdims=True), 1e-4)
            l = bk[:, :3] ** 2 * 8
            l = l + 0.08 / (1 + 4 * l)
            wet = 1 - np.clip((P[m, 2] - 0.10) / 0.28, 0, 1)
            out[m] = alb * l * (1 - 0.5 * wet)[:, None] + (wet * 0.35)[:, None] * fres[m] * self.sky_at(np.maximum(refl[m], [-1, -1, 0.02]))
        m = np.isin(kind, [K("foliage"), K("grass")])
        if m.any():
            a = self.tex(lay[m], uv[m, 0], uv[m, 1], texels[m] * 0.6)
            l = mix(s.leaf)[m] * 4 * 1.42
            l = l + 0.16 / (1 + 4 * l)
            sl = np.clip(l / 3, 0, 1)[:, None]
            light = l[:, None] * (SKYC * (1 - sl) + SUNC * sl)
            nd = np.clip((d[m] @ TO_SUN), 0, 1) ** 4
            light = light + np.array([1.0, 0.95, 0.5]) * (nd * 0.6 * 2)[:, None] * sl
            out[m] = a[:, :3] * tint[m] * 2 * light
        m = kind == K("far")
        if m.any():
            nd = np.clip(n[m] @ TO_SUN, 0, 1)[:, None]
            sk = np.array([0.22, 0.24, 0.18]) * (1 - (n[m, 2:] * 0.5 + 0.5)) + SKYC * (n[m, 2:] * 0.5 + 0.5)
            out[m] = tint[m] * (SUNC * nd * 1.15 + sk * 0.42)
        for kn, mm in (("sea", kind == K("sea")), ("pool", kind == K("pool"))):
            if not mm.any():
                continue
            x, y = P[mm, 0], P[mm, 1]
            fz = np.clip(1 - t[mm] / 160, 0.12, 1)
            sx = (np.sin(x * 1.7 + y * 0.6) + np.sin(x * 0.63 - y * 1.31 + 2) + 0.6 * np.sin(x * 4.1 + y * 3.2)) * 0.035 * fz
            sy = (np.sin(y * 1.9 - x * 0.5) + np.sin(y * 0.71 + x * 1.13 + 1) + 0.6 * np.sin(y * 4.7 - x * 2.9)) * 0.035 * fz
            nn = np.stack([-sx, -sy, np.ones_like(x)], 1)
            nn /= np.linalg.norm(nn, axis=1, keepdims=True)
            rr = d[mm] - 2 * (d[mm] * nn).sum(1, keepdims=True) * nn
            rr[:, 2] = np.abs(rr[:, 2]) + 0.01
            fr = (0.02 + 0.98 * (1 - np.clip(-(d[mm] * nn).sum(1), 0, 1)) ** 5)[:, None]
            hh = TO_SUN - d[mm]
            hh /= np.linalg.norm(hh, axis=1, keepdims=True)
            gl = np.clip((hh * nn).sum(1), 0, 1) ** 240 * 5
            if kn == "sea":
                e = shore(x, y)
                dep = np.clip(-e, 0, None)
                sand, tq, bl, deep = np.array([0.62, 0.60, 0.46]), np.array([0.13, 0.52, 0.52]), np.array([0.02, 0.26, 0.38]), np.array([0.008, 0.085, 0.20])
                k1, k2, k3 = np.clip(dep / 4.0, 0, 1)[:, None], np.clip((dep - 4) / 16, 0, 1)[:, None], np.clip((dep - 18) / 70, 0, 1)[:, None]
                body = ((sand * (1 - k1) + tq * k1) * (1 - k2) + bl * k2) * (1 - k3) + deep * k3
                foam = np.clip(1 - np.abs(dep - 0.5 - 0.5 * np.sin(x * 0.35 + y * 0.3)) / 0.55, 0, 1) + 0.7 * np.clip(1 - np.abs(dep - 3.4 - 0.8 * np.sin(x * 0.21 - y * 0.27)) / 0.35, 0, 1)
                out[mm] = body * (1 - fr) + self.sky_at(rr) * fr * 0.9 + SUNC * gl[:, None] * 0.6 + (foam * 0.6)[:, None]
            else:
                a = self.tex(lay[mm], x / 2 + sx * 2, y / 2 + sy * 2, t[mm] * pa * 512)[:, :3]
                out[mm] = a * tint[mm] * 2 * 1.35 * (1 - fr) + self.sky_at(rr) * fr + SUNC * gl[:, None] * 0.8
        if self.flag:  # faces seen from behind: the game wouldn't draw them
            out[wrong] = (2.0, 0.0, 2.0)
        return out


def main():
    a = sys.argv[1:]
    opt = lambda n, d: a[a.index(n) + 1] if n in a else d  # noqa: E731
    out = opt("--out", BUILD)
    w = int(opt("--w", 960))
    sh = Shot()
    if "--eye" in a:
        v = lambda n: [float(q) for q in opt(n, "").split(",")]  # noqa: E731
        sh.shoot(v("--eye"), v("--at"), w, w * 9 // 16, float(opt("--fov", 70))).save(os.path.join(out, opt("--name", "shot") + ".png"))
        return
    cams = {m["name"]: m for m in sh.lay["markers"] if m["kind"] == "camera"}
    for n in [q for q in a if q.startswith("cam_")] or list(cams):
        sh.shoot(cams[n]["p"], cams[n]["target"], w, w * 9 // 16).save(os.path.join(out, n + ".png"))
        print(n, flush=True)


if __name__ == "__main__":
    main()
