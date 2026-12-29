"""Python side of tracer.c: compiles it when needed, hands it Deep Water's triangles. bake.py asks it about geometry only
(texels, what is buried, how much open sky a corner sees); the light itself is Cycles'."""
import ctypes as C
import json
import math
import os
import subprocess

import cv2
import numpy as np
from PIL import Image

import plan

Image.MAX_IMAGE_PIXELS = None
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", "..", ".."))
ENV = os.path.join(ROOT, "assets", "env", "island")
SKY = os.path.join(ROOT, "assets", "env", "sky", "island_day.png")
SUN_RGB = np.array([1.0, 0.905, 0.765]) * 4.3   # on a face square to it (the unit Red Teak's bake used)
SKY_IRR = 1.5                                   # on open level ground
LAMP = 0.095                                    # a layout light's energy to irradiance at 1 m
ASZ = 512


def lib():
    so, src = os.path.join(HERE, "_build", "tracer.so"), os.path.join(HERE, "tracer.c")
    if not os.path.exists(so) or os.path.getmtime(so) < os.path.getmtime(src):
        os.makedirs(os.path.dirname(so), exist_ok=True)
        subprocess.run(["gcc", "-O3", "-march=native", "-ffast-math", "-fopenmp", "-shared", "-fPIC", src, "-o", so, "-lm"], check=True)
    return C.CDLL(so)


def p(a, t=C.c_float):
    return a.ctypes.data_as(C.POINTER(t))


def srgb(a):
    a = np.asarray(a, np.float64)
    return np.where(a <= 0.04045, a / 12.92, ((a + 0.055) / 1.055) ** 2.4)


class Tracer:
    def __init__(self, soup, lights):
        self.L = lib()
        self.s = soup
        self.meta = json.load(open(os.path.join(ENV, "materials.json")))
        self.alb = np.asarray(Image.open(os.path.join(ENV, "island_albedo.webp")))
        S, cols = self.meta["size"], self.meta["cols"]
        by = sorted(self.meta["layers"].items(), key=lambda q: q[1]["index"])
        self.names = [q[0] for q in by]
        self.tiles = {}
        for n, l in by:
            y, x = (l["index"] // cols) * S, (l["index"] % cols) * S
            self.tiles[n] = self.alb[y:y + S, x:x + S]
        mean = np.array([l["mean_linear"] for _, l in by], np.float32)
        leaf = [n for n, l in by if l.get("alpha")]
        self.alpha = np.stack([cv2.resize(self.tiles[n][..., 3], (ASZ, ASZ), interpolation=cv2.INTER_AREA) for n in leaf]).astype(np.uint8).copy()
        slot = np.full(len(by), -1, np.int32)
        for i, n in enumerate(leaf):
            slot[self.names.index(n)] = i
        tint = soup.tint.mean(1)
        alb = mean[soup.layer] * tint * 2
        ter = soup.is_kind("terrain")
        g = np.array([mean[self.names.index(n)] for n in ("sand", "lawn", "litter", "gravel")])
        w = np.concatenate([tint, np.clip(1 - tint.sum(1, keepdims=True), 0, 1)], 1)
        alb = np.where(ter[:, None], w @ g, alb)
        at = self.names.index("atlas")
        emi = alb * soup.emit[:, None] * np.where(soup.layer == at, 0.55, 1.0)[:, None]
        # the box a lamp hides in mustn't stop its light
        shell = np.isin(soup.layer, [self.names.index("emissive")])
        out = soup.is_kind("sea", "far", "water", "pool")
        thin = soup.is_kind("foliage", "grass")
        flag = (shell * 1 + out * 2 + thin * 4).astype(np.uint8)
        self.keep = [soup.v.astype(np.float32).copy(), soup.uv.astype(np.float32).copy(), slot[soup.layer].astype(np.int32), np.clip(alb, 0, 0.88).astype(np.float32).copy(), emi.astype(np.float32).copy(), flag]
        k = self.keep
        self.L.scene(soup.n, p(k[0]), p(k[1]), p(k[2], C.c_int32), p(k[3]), p(k[4]), p(k[5], C.c_uint8), p(self.alpha, C.c_uint8), ASZ)
        self.sky = self.sky_light()
        li = []
        for m in lights:
            e = m["energy"] * LAMP
            c = np.array(m["color"], float)
            li.append([*m["p"], *(c * e), m.get("radius", 0.06), m["range"] * 1.5, 0, 0, 0, -2])
        self.li = np.array(li, np.float32).reshape(-1, 12)
        sun, se = plan.TO_SUN.astype(np.float32), SUN_RGB.astype(np.float32)
        self.L.lighting(p(sun), p(se), C.c_float(math.radians(0.75)), p(self.sky), self.sky.shape[1], self.sky.shape[0], len(self.li), p(self.li))

    def sky_light(self):
        """The panorama as a lamp: 64 x 32, no sun core, a little less blue, the sea's glow below the horizon."""
        im = srgb(np.asarray(Image.open(SKY).convert("RGB"), np.float32) / 255)
        im = np.minimum(im, 0.98)
        sm = cv2.resize(im.astype(np.float32), (64, 32), interpolation=cv2.INTER_AREA)
        az = (np.arange(64) + 0.5) / 64
        sm = sm[:, ((0.5 - az) % 1.0 * 64).astype(int) % 64]
        lum = sm.mean(-1, keepdims=True)
        sm = lum + (sm - lum) * 0.62
        sm[16:] = np.array([0.16, 0.30, 0.34])
        v = (np.arange(32) + 0.5) / 32 * math.pi
        w = (np.cos(v) * np.sin(v))[:16]
        irr = (sm[:16].mean(1) * w[:, None]).sum(0) * (math.pi / 32) * 2 * math.pi
        sm *= SKY_IRR / irr.mean()
        return sm.astype(np.float32).copy()

    def light(self, pos, nrm, spp=32, nsun=4, bounces=4, thin=None, seed=1, chunk=400000, log=None):
        """Direct and indirect light at each point, as the brightness of a white card lying there."""
        n = len(pos)
        d, i, b = np.zeros((n, 3), np.float32), np.zeros((n, 3), np.float32), np.zeros(n, np.float32)
        pos, nrm = np.ascontiguousarray(pos, np.float32), np.ascontiguousarray(nrm, np.float32)
        th = None if thin is None else np.ascontiguousarray(thin, np.uint8)
        for a in range(0, n, chunk):
            e = min(n, a + chunk)
            self.L.bake(e - a, p(pos[a:e]), p(nrm[a:e]), None if th is None else p(th[a:e], C.c_uint8), spp, nsun, bounces, p(d[a:e]), p(i[a:e]), p(b[a:e]), seed + a)
            if log:
                log(e / n)
        return d, i, b

    def camera(self, o, d, tmin=0.02):
        n = len(o)
        t, uv, tri = np.zeros(n, np.float32), np.zeros((n, 2), np.float32), np.zeros(n, np.int32)
        o, d = np.ascontiguousarray(o, np.float32), np.ascontiguousarray(d, np.float32)
        self.L.camera(n, p(o), p(d), C.c_float(tmin), p(t), p(uv), p(tri, C.c_int32))
        return t, uv, tri

    def texels(self, tris, W, H, reach=1.6):
        u = np.ascontiguousarray(self.s.uv2[tris], np.float32)
        tri, bar = np.zeros((H, W), np.int32), np.zeros((H, W, 2), np.float32)
        self.L.texels(len(tris), p(u), W, H, C.c_float(reach), p(tri, C.c_int32), p(bar))
        return tri, bar
