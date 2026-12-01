"""Red Teak's daytime sky panorama (map 3): assets/env/sky/jungle_day.png.

Late morning in the hills of the Golden Triangle: a deep tropical blue
overhead fading to a pale, humid haze at the horizon, a hot glow round the
sun, fair-weather cumulus lit from the sun side with grey bases, and beyond
the map's own vista geometry (which ends at 1.5 km) more ranges of hills and
karst in the haze, fainter with each layer.

Godot's panorama mapping (PanoramaSkyMaterial): u = atan2(x, z) / 2π (from
+Z, Godot axes), v = acos(y) / π (0 at the zenith). The sun direction is read
from the map's layout.json so the glow sits where the bake's sun was.

Run: python3 raw_assets/env/sky/build_day_sky.py [--w 2048]
"""
import json
import math
import os
import sys

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", "..", ".."))
OUT = os.path.join(ROOT, "assets", "env", "sky", "jungle_day.png")
LAYOUT = os.path.join(ROOT, "assets", "levels", "jungle", "layout.json")
W = 2048  # the texture budget (tests) caps every texture at 2048
for i, a in enumerate(sys.argv):
    if a == "--w":
        W = int(sys.argv[i + 1])
H = W // 2


def fbm(x, y, oct=5, seed=0, base=1.0):
    """Periodic-free value noise fbm on arbitrary float coords (numpy)."""
    rng = np.random.default_rng(seed)
    tab = rng.uniform(0, 1, (oct, 512, 512))
    out = np.zeros_like(x)
    amp, tot, f = 1.0, 0.0, base
    for o in range(oct):
        X, Y = x * f, y * f
        i, j = np.floor(X).astype(np.int64), np.floor(Y).astype(np.int64)
        u, v = X - i, Y - j
        u = u * u * (3 - 2 * u)
        v = v * v * (3 - 2 * v)
        t = tab[o]
        a = t[i % 512, j % 512]
        b = t[(i + 1) % 512, j % 512]
        c = t[i % 512, (j + 1) % 512]
        d = t[(i + 1) % 512, (j + 1) % 512]
        out += amp * ((a * (1 - u) + b * u) * (1 - v) + (c * (1 - u) + d * u) * v)
        tot += amp
        amp *= 0.5
        f *= 2.03
    return out / tot


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def main():
    lay = json.load(open(LAYOUT))
    sb = np.array(lay["sun"]["dir"])  # Blender axes
    sun = np.array([sb[0], sb[2], -sb[1]])  # Godot axes
    sun /= np.linalg.norm(sun)
    u = (np.arange(W) + 0.5) / W
    v = (np.arange(H) + 0.5) / H
    U, V = np.meshgrid(u, v)
    phi = U * 2 * math.pi
    th = V * math.pi
    x = np.sin(th) * np.sin(phi)
    z = np.sin(th) * np.cos(phi)
    y = np.cos(th)
    up = np.clip(y, 0, 1)
    cs = np.clip(x * sun[0] + y * sun[1] + z * sun[2], -1, 1)
    # ---- the sky gradient (linear)
    zen = np.array([0.11, 0.25, 0.62])
    hor = np.array([0.62, 0.72, 0.82])
    t = np.power(up, 0.45)[..., None]
    sky = hor * (1 - t) + zen * t
    # a whiter, hazier band just above the horizon
    haze = np.exp(-up / 0.06)[..., None]
    sky = sky * (1 - 0.6 * haze) + np.array([0.82, 0.85, 0.86]) * 0.6 * haze
    # sun glow (Mie): a wide warm halo and a tight hot core
    glow = np.power(np.clip(cs, 0, 1), 6)[..., None] * np.array([1.0, 0.85, 0.6]) * 0.35
    glow += np.power(np.clip(cs, 0, 1), 60)[..., None] * np.array([1.0, 0.92, 0.75]) * 1.2
    glow += np.power(np.clip(cs, 0, 1), 1800)[..., None] * np.array([1.0, 0.97, 0.9]) * 12.0
    sky = sky + glow
    # ---- cumulus on a plane 1.8 km up
    hgt = 1800.0
    with np.errstate(divide="ignore", invalid="ignore"):
        k = np.where(y > 0.02, hgt / np.maximum(y, 0.02), 0)
    px, pz = x * k / 2200.0, z * k / 2200.0
    n = fbm(px + 40, pz + 70, oct=6, seed=3, base=1.0)
    n2 = fbm(px * 2.5 + 10, pz * 2.5 + 5, oct=4, seed=4)
    cov = smooth(0.52, 0.72, n * 0.85 + n2 * 0.15)
    # light: compare with the noise a little toward the sun (thicker toward it = shadowed)
    sx, sz = sun[0] / max(sun[1], 0.2) * 0.04, sun[2] / max(sun[1], 0.2) * 0.04
    n_s = fbm(px + 40 + sx, pz + 70 + sz, oct=6, seed=3)
    lit = np.clip(0.55 + (n - n_s) * 9.0, 0.15, 1.0)
    fade = smooth(0.02, 0.18, y) * (1 - smooth(0.55, 0.95, y) * 0.6)
    cov = cov * fade
    base_col = np.array([0.55, 0.58, 0.64])
    top_col = np.array([1.0, 0.98, 0.94])
    cloud = base_col * (1 - lit[..., None]) + top_col * lit[..., None]
    cloud = cloud * (1.0 + 0.6 * np.power(np.clip(cs, 0, 1), 8)[..., None])  # silver lining near the sun
    cloud = cloud * (1 - 0.5 * haze) + sky * 0.5 * haze  # distant clouds fade into the haze
    sky = sky * (1 - cov[..., None]) + cloud * cov[..., None]
    # ---- far hills and karst beyond the vista, in layers of haze
    elev = np.degrees(np.arcsin(np.clip(y, -1, 1)))
    az = phi
    rng = np.random.default_rng(9)
    for layer, (base, amp, col, karst) in enumerate(((1.1, 1.6, (0.56, 0.64, 0.7), 0.6), (0.6, 1.2, (0.5, 0.58, 0.64), 0.4),
                                                       (0.25, 0.8, (0.44, 0.52, 0.56), 0.2))):
        ridge = base + amp * fbm(np.cos(az) * 3 + layer * 7, np.sin(az) * 3, oct=5, seed=20 + layer)
        # karst: narrow tall bumps, mostly toward the south (+Z in Godot = u near 0)
        south = np.power(np.clip(np.cos(az), 0, 1), 1.5)
        bumps = np.zeros_like(az)
        for _ in range(26):
            c = rng.uniform(0, 2 * math.pi)
            w = rng.uniform(0.012, 0.035)
            hgt_k = rng.uniform(1.0, 3.2) * karst
            d = np.angle(np.exp(1j * (az - c)))
            bumps = np.maximum(bumps, hgt_k * np.power(np.clip(1 - (d / w) ** 2, 0, 1), 0.35))
        ridge = ridge + bumps * (0.3 + 0.7 * np.power(np.clip(np.cos(az), 0, 1), 0.5)) * (0.5 + south)
        m = (elev < ridge) & (elev > -2.0)
        shade = np.array(col) * (0.92 + 0.08 * fbm(az * 30, elev * 2, oct=2, seed=40 + layer))[..., None]
        sky = np.where(m[..., None], shade, sky)
    # below the horizon: the valley haze (the map's geometry covers it)
    below = smooth(0.0, -0.04, y)[..., None]
    sky = sky * (1 - below) + np.array([0.42, 0.48, 0.44]) * below
    # ---- encode: sRGB 8-bit, scaled so the bright sun core clips but the sky keeps its colour
    scale = 1.0
    srgb = np.where(sky <= 0.0031308, sky * 12.92, 1.055 * np.power(np.clip(sky / scale, 0, None), 1 / 2.4) - 0.055)
    img = (np.clip(srgb, 0, 1) * 255 + 0.5).astype(np.uint8)
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    Image.fromarray(img, "RGB").save(OUT, optimize=True)
    Image.fromarray(img, "RGB").resize((1024, 512)).save("/tmp/claude-0/sky_preview.png")
    print("wrote", OUT, img.shape)


if __name__ == "__main__":
    main()
