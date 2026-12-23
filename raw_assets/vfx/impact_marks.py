#!/usr/bin/env python3
"""The marks rounds leave: a 2x2 atlas of what each kind of surface does.

    python3 raw_assets/vfx/impact_marks.py      # -> assets/vfx/impact_marks.png

Cells (SurfaceMaterial.mark): 0 chip (concrete, plaster, brick: a crater of
fresh material round the hole), 1 splinter (wood torn along the grain, which
runs up the cell), 2 dent (metal: bare rim, scraped paint), 3 star (glass,
glaze and tile: a web of cracks). White is the surface's own mark_color.
Drawn 4x too large and averaged down. Needs numpy and Pillow.
"""
import os

import numpy as np
from PIL import Image

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
CELL, OVER = 128, 4
N = CELL * OVER
rng = np.random.default_rng(57)
Y, X = np.mgrid[0:N, 0:N] / (N - 1) * 2 - 1
R, A = np.hypot(X, Y), np.arctan2(Y, X)


def step(a, b, v):
    t = np.clip((v - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def ring_noise(octaves, seed, a=None):
    """A wobble round the circle, about -1..1."""
    r = np.random.default_rng(seed)
    a = A if a is None else a
    out, amp = np.zeros_like(a), 0.0
    for k in octaves:
        w = 1.0 / np.sqrt(k)
        out += w * np.sin(k * a + r.uniform(0, 7)) * r.uniform(0.6, 1)
        amp += w
    return out / amp * 1.6


def grain(n, seed):
    """Smooth value noise, n cells across, 0..1."""
    r = np.random.default_rng(seed)
    g = r.random((n + 2, n + 2))
    u, v = (X + 1) / 2 * n, (Y + 1) / 2 * n
    i, j = u.astype(int), v.astype(int)
    f, h = step(0, 1, u - i), step(0, 1, v - j)
    return (g[j, i] * (1 - f) + g[j, i + 1] * f) * (1 - h) + (g[j + 1, i] * (1 - f) + g[j + 1, i + 1] * f) * h


def cracks(count, seed, width, start, stop, wander=0.12):
    """Hairlines running outwards, forking once."""
    r = np.random.default_rng(seed)
    out = np.zeros_like(R)
    for a0 in np.linspace(0, 2 * np.pi, count, endpoint=False) + r.uniform(-0.25, 0.25, count):
        end = r.uniform(0.7, 1.0) * stop
        for fork in (0.0, r.uniform(0.2, 0.45) * r.choice([-1, 1])):
            bend = a0 + fork * step(0.45, 1.0, R) + wander * np.sin(R * r.uniform(7, 13) + r.uniform(0, 6))
            d = np.abs((A - bend + np.pi) % (2 * np.pi) - np.pi) * np.maximum(R, 0.05)
            line = 1 - step(width * 0.4, width, d / np.maximum(1.15 - R, 0.15))
            out = np.maximum(out, line * step(start * 0.8, start, R) * (1 - step(end * 0.8, end, R)))
    return out


def over(shade, alpha, s, a):
    """Paint shade s with coverage a on top."""
    out = a + alpha * (1 - a)
    return np.where(out > 1e-4, (s * a + shade * alpha * (1 - a)) / np.maximum(out, 1e-4), shade), out


def chip():
    edge = 0.62 + 0.17 * ring_noise((2, 3, 5, 9, 14), 1)
    inner = 0.33 + 0.07 * ring_noise((3, 4, 7, 12), 2)
    rough = 0.62 + 0.38 * grain(18, 3) * (0.6 + 0.4 * grain(47, 4))
    s, a = np.full_like(R, 0.35), 0.85 * cracks(5, 5, 0.022, 0.5, 0.98)           # hairlines beyond the crater
    s, a = over(s, a, 0.55 * rough, 0.45 * (1 - step(edge, edge + 0.22, R)))      # powder
    slope = 0.72 + 0.28 * step(-0.6, 0.6, (X * 0.35 + Y) / np.maximum(R, 0.05))   # its lower lip catches the light
    s, a = over(s, a, rough * slope, 1 - step(edge - 0.05, edge, R))
    s, a = over(s, a, 0.34 * rough, 1 - step(inner - 0.04, inner + 0.1, R))
    return over(s, a, 0.03, 1 - step(0.11, 0.17, R))


def splinter():
    fibre = grain(3, 11) * 0.2
    lines = np.random.default_rng(12).random(64)
    col = np.clip(((X + 1) * 32 + fibre * 9).astype(int), 0, 63)
    tear = 0.35 + 0.62 * lines[col] * (0.5 + 0.5 * np.random.default_rng(13).random(64)[col])
    width = 0.20 + 0.20 * grain(5, 16) * (0.5 + 0.5 * grain(19, 17))
    inside = (1 - step(width, width + 0.05, np.abs(X))) * (1 - step(tear, tear + 0.06, np.abs(Y)))
    s, a = np.full_like(R, 0.2), 0.5 * (1 - step(0.1, 0.5, np.hypot(X * 1.4, Y * 0.6)))
    s, a = over(s, a, 0.55 + 0.45 * np.random.default_rng(14).random(64)[col], inside)
    s, a = over(s, a, 0.2, (1 - step(0.02, 0.05, np.abs(X - 0.11 * np.sin(Y * 3)))) * (1 - step(0.6, 0.95, np.abs(Y))) * 0.8)
    return over(s, a, 0.03, 1 - step(0.15, 0.2, np.hypot(X, Y * 0.75) + 0.02 * ring_noise((3, 5, 8), 15)))


def dent():
    s, a = np.full_like(R, 0.10), 0.55 * (1 - step(0.45, 0.95 + 0.1 * ring_noise((2, 3, 7), 21), R))  # lead and soot
    rim = 0.5 + 0.05 * ring_noise((2, 5, 9), 22)
    light = 0.5 + 0.5 * step(-0.5, 0.7, (X * 0.3 + Y) / np.maximum(R, 0.05))
    s, a = over(s, a, light, (1 - step(rim, rim + 0.04, R)))
    s, a = over(s, a, 0.42 - 0.2 * light, 1 - step(rim - 0.17, rim - 0.1, R))
    return over(s, a, 0.02, 1 - step(0.21, 0.27, R))


def star():
    web = cracks(12, 31, 0.026, 0.12, 1.0, 0.015)
    for r0 in (0.36, 0.63):
        w = r0 + 0.05 * ring_noise((5, 7, 11), int(r0 * 100))
        web = np.maximum(web, (1 - step(0.008, 0.022, np.abs(R - w))) * step(0.35, 0.5, grain(7, 33)))
    s, a = np.full_like(R, 0.9), web
    s, a = over(s, a, 0.8 * (0.6 + 0.4 * grain(40, 34)), (1 - step(0.16, 0.24 + 0.05 * ring_noise((5, 9, 13), 35), R)) * 0.9)
    return over(s, a, 0.03, 1 - step(0.07, 0.11, R))


def main():
    sheet = Image.new("RGBA", (CELL * 2, CELL * 2))
    for i, (s, a) in enumerate((chip(), splinter(), dent(), star())):
        a = a * (1 - step(0.93, 1.0, R)) if i != 1 else a * (1 - step(0.93, 1.0, np.maximum(np.abs(X), np.abs(Y))))
        block = lambda v: v.reshape(CELL, OVER, CELL, OVER).mean((1, 3))
        cover = block(a)
        shade = np.where(cover > 1e-3, block(s * a) / np.maximum(cover, 1e-3), block(s))
        px = (np.clip(np.dstack([np.clip(shade, 0, 1) ** (1 / 2.2)] * 3 + [cover]), 0, 1) * 255 + 0.5).astype(np.uint8)
        sheet.paste(Image.fromarray(px, "RGBA"), ((i % 2) * CELL, (i // 2) * CELL))
    out = os.path.join(ROOT, "assets", "vfx", "impact_marks.png")
    os.makedirs(os.path.dirname(out), exist_ok=True)
    sheet.save(out, optimize=True)
    print(out, os.path.getsize(out) // 1000, "kB")


main()
