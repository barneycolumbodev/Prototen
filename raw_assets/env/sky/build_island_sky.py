"""Deep Water's sky panorama (map 4): assets/env/sky/island_day.png.

Late morning on the South China Sea off Hainan: a hard blue overhead, a pale
salt haze on the water, towers of trade-wind cumulus standing along the
horizon with flat grey bases, high wisps, and to the north the mainland's
hills with a line of resort towers in the haze. The map's own sea and islands
(raw_assets/levels/island/vista.py) end at 2 km and meet the horizon here.

Godot's panorama mapping: u = atan2(x, z) / 2 pi (from +Z), v = acos(y) / pi.
Godot -Z is north. Run: python3 raw_assets/env/sky/build_island_sky.py
"""
import math
import os

import cv2
import numpy as np
from PIL import Image

from build_day_sky import fbm, smooth

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.normpath(os.path.join(HERE, "..", "..", "..", "assets", "env", "sky", "island_day.png"))
W, H = 2048, 1024
SUN_AZ, SUN_EL = 145.0, 44.0  # compass; the same numbers as raw_assets/levels/island/plan.py
HORIZON = np.array([0.66, 0.78, 0.86])


def main():
    a, e = math.radians(SUN_AZ), math.radians(SUN_EL)
    sun = np.array([math.sin(a) * math.cos(e), math.sin(e), -math.cos(a) * math.cos(e)])
    U, V = np.meshgrid((np.arange(W) + 0.5) / W, (np.arange(H) + 0.5) / H)
    phi, th = U * 2 * math.pi, V * math.pi
    x, y, z = np.sin(th) * np.sin(phi), np.cos(th), np.sin(th) * np.cos(phi)
    up = np.clip(y, 0, 1)
    cs = np.clip(x * sun[0] + y * sun[1] + z * sun[2], -1, 1)
    t = np.power(up, 0.5)[..., None]
    sky = np.array([0.50, 0.70, 0.88]) * (1 - t) + np.array([0.055, 0.19, 0.56]) * t
    haze = np.exp(-up / 0.075)[..., None]
    sky = sky * (1 - 0.8 * haze) + HORIZON * 0.8 * haze
    glow = np.power(np.clip(cs, 0, 1), 7)[..., None] * np.array([1.0, 0.86, 0.62]) * 0.26
    glow += np.power(np.clip(cs, 0, 1), 70)[..., None] * np.array([1.0, 0.92, 0.76]) * 1.0
    glow += np.power(np.clip(cs, 0, 1), 2200)[..., None] * np.array([1.0, 0.97, 0.9]) * 14.0
    sky = sky + glow
    # ---- high wisps
    with np.errstate(divide="ignore", invalid="ignore"):
        k = np.where(y > 0.05, 1.0 / np.maximum(y, 0.05), 0)
    px, pz = x * k, z * k
    w = fbm(px * 0.8 + pz * 0.35 + 20, pz * 3.2 + 8, oct=6, seed=8)
    m = smooth(0.54, 0.8, w) * smooth(0.18, 0.5, y) * 0.5
    sky = sky * (1 - m[..., None]) + np.array([0.93, 0.95, 0.97]) * m[..., None]
    # ---- cumulus: heaps of lit puffs, far ones first
    rng = np.random.default_rng(24)
    img = sky.astype(np.float32)
    ny, nx = np.mgrid[-1:1:96j, -1:1:96j]
    r2 = nx * nx + ny * ny
    nz = np.sqrt(np.clip(1 - r2, 0, 1))
    grain = [cv2.resize(fbm(*np.meshgrid(np.linspace(0, 5, 96) + 9 * q, np.linspace(0, 5, 96)), oct=4, seed=60 + q).astype(np.float32), (96, 96)) for q in range(8)]
    heaps = []
    for _ in range(46):
        far = rng.random()
        heaps.append((far, rng.uniform(0, W), 0.8 + (1 - far) * rng.uniform(2, 13), (7 + 22 * (1 - far) ** 1.3) * rng.uniform(0.7, 1.5)))
    heaps.sort(key=lambda q: -q[0])
    for far, u0, el0, size in heaps:
        az = u0 / W * 2 * math.pi
        to_sun = math.cos(az - math.atan2(sun[0], sun[2]))
        side = math.sin(math.atan2(sun[0], sun[2]) - az)
        L = np.array([side * 0.62, -0.72, 0.35 - 0.45 * to_sun])
        L /= np.linalg.norm(L)
        base_v = (90 - el0) / 180 * H
        width = size * rng.uniform(2.0, 4.6)
        n = int(26 + size * 3.4)
        puffs = []
        lobes = [(rng.uniform(-0.8, 0.8), rng.uniform(0.35, 1.0)) for _ in range(rng.integers(2, 5))]
        for _ in range(n):
            q = rng.uniform(-1, 1)
            top = max(h * math.exp(-((q - c) / 0.33) ** 2) for c, h in lobes) + 0.16 * (1 - q * q)
            f = rng.uniform(0, 1) ** 0.8
            puffs.append((u0 + q * width, base_v - f * top * size * 2.1, size * rng.uniform(0.28, 0.62) * (1.08 - 0.5 * f) * (0.65 + 0.5 * (1 - q * q)), f * top))
        puffs.sort(key=lambda p: -p[1] * 0 + p[3])
        fade = 0.34 + 0.5 * far
        for (pu, pv, pr, f) in puffs[::-1]:
            s = max(3, int(pr * 2))
            nn = cv2.resize(np.stack([nx, ny, nz], -1).astype(np.float32), (s, s), interpolation=cv2.INTER_AREA)
            g = cv2.resize(grain[rng.integers(8)], (s, s), interpolation=cv2.INTER_AREA)
            rr = np.sqrt(cv2.resize(r2.astype(np.float32), (s, s), interpolation=cv2.INTER_AREA))
            al = np.clip((1.02 - rr - (g - 0.5) * 1.05) * 3.2, 0, 1) * 0.92
            lam = np.clip(nn @ L + (g - 0.5) * 0.85, -1, 1)
            v0 = int(pv - s / 2)
            shade = np.clip(0.5 + 0.55 * lam + 0.12 * (f - 0.5), 0, 1)
            floor = np.clip((np.arange(s) + v0 - base_v) / max(size * 0.22, 1) + 0.15, 0, 1)[:, None]
            al = al * (1 - floor)
            shade = shade * (0.62 + 0.38 * np.clip((base_v - np.arange(s) - v0) / (size * 0.9), 0, 1))[:, None]
            c = np.array([0.50, 0.59, 0.70]) * (1 - shade[..., None]) + np.array([1.0, 0.985, 0.95]) * 1.02 * shade[..., None]
            c = c * (1 - fade) + HORIZON * fade * 1.04
            iu = (np.arange(s) + int(pu - s / 2)) % W
            iv = np.arange(s) + v0
            ok = (iv >= 0) & (iv < H)
            idx = np.ix_(iv[ok], iu)
            aa = al[ok][..., None]
            img[idx] = img[idx] * (1 - aa) + c[ok] * aa
    sky = img.astype(np.float64)
    # ---- the mainland to the north, two ranges and a strip of towers; faint islands elsewhere
    elev = np.degrees(np.arcsin(np.clip(y, -1, 1)))
    north = np.angle(np.exp(1j * (phi - math.pi)))
    for lay, (base, amp, c, lim) in enumerate(((0.5, 2.6, (0.55, 0.68, 0.78), 1.15), (0.2, 1.7, (0.46, 0.60, 0.70), 0.92))):
        ridge = (base + amp * fbm(phi * 5 + lay * 9, phi * 0 + lay, oct=5, seed=70 + lay)) * (1 - smooth(lim * 0.55, lim, np.abs(north)))
        mk = (elev < ridge) & (ridge > 0.06)
        sky = np.where(mk[..., None], np.array(c), sky)
    for _ in range(30):
        c = math.pi + rng.uniform(-0.34, 0.2)
        hh, ww = rng.uniform(0.28, 0.85), rng.uniform(0.0022, 0.0048)
        mk = (np.abs(phi - c) < ww) & (elev < hh)
        g = rng.uniform(0.94, 1.06)
        sky = np.where(mk[..., None], np.array([0.67, 0.76, 0.82]) * g, sky)
    below = smooth(0.0, -0.012, y)[..., None]
    sky = sky * (1 - below) + np.array([0.30, 0.50, 0.62]) * below
    srgb = np.where(sky <= 0.0031308, sky * 12.92, 1.055 * np.power(np.clip(sky, 0, None), 1 / 2.4) - 0.055)
    dith = np.random.default_rng(1).uniform(-0.5, 0.5, srgb.shape)
    Image.fromarray((np.clip(srgb, 0, 1) * 255 + 0.5 + dith * 0.8).clip(0, 255).astype(np.uint8), "RGB").save(OUT)
    print("wrote", OUT)


if __name__ == "__main__":
    main()
