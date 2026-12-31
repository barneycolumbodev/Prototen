#!/usr/bin/env python3
"""What the HK-50 Ravager leaves in a wall (src/vfx/wall_craters.gd;
docs/design.md §8.8l): the hole a man makes when he's thrown hard enough to
stay in it, the mark of its fist, and broken ground. Made like the dents his
own weight leaves (build_dents.py), only through the brick: depth 1 is
DEPTH_M here, and the cells are bigger.

  crater_shape.png  1024x512, 4x2 cells
  crater_break.png  2048x1024, the same cells

Cells: 0, 1 a man in masonry; 2 in plaster; 3 in boards; 4 in sheet metal;
       5 a fist in masonry; 6, 7 broken ground under both fists.

Usage: python3 raw_assets/gore/build_craters.py assets/gore [--preview x.png]
"""
import os
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_dents as D  # noqa: E402

N = D.N
MAN_M = 2.7
FIST_M = 1.1
GROUND_M = 3.0
DEPTH_M = 0.24
CHEST_UP = 0.06  # of the cell: his chest over its middle (WallCraters has it too)
step, blur, noise = D.step, D.blur, D.value_noise


def capsule(x, y, a, b, r):
    ax, ay = a
    bx, by = b
    dx, dy = bx - ax, by - ay
    t = np.clip(((x - ax) * dx + (y - ay) * dy) / (dx * dx + dy * dy + 1e-9), 0, 1)
    return np.hypot(x - ax - t * dx, y - ay - t * dy) / r


def man(x, y, rng, wob):
    """1 at his outline, less inside: head, trunk, and his limbs thrown wide."""
    c = CHEST_UP * MAN_M
    x, y = x + wob[0], y + wob[1] - c
    s = rng.choice([-1.0, 1.0])
    j = lambda k: rng.uniform(-k, k)  # noqa: E731
    parts = [
        (np.hypot(x / 0.13, (y - 0.42) / 0.16), 1.0),
        (capsule(x, y, (0, 0.12), (0, -0.36), 0.25), 1.0),
        (capsule(x, y, (-0.2, 0.17), (0.2, 0.17), 0.15), 0.95),
    ]
    for side, up in ((s, 0.34 + j(0.1)), (-s, -0.08 + j(0.12))):
        el = (side * (0.47 + j(0.03)), 0.17 + up * 0.55)
        ha = (side * (0.66 + j(0.05)), 0.17 + up * 1.35)
        parts += [(capsule(x, y, (side * 0.22, 0.17), el, 0.085), 0.62), (capsule(x, y, el, ha, 0.072), 0.42)]
    for side, out in ((s, 0.2 + j(0.05)), (-s, 0.1 + j(0.04))):
        kn = (side * (0.12 + out), -0.70 + j(0.04))
        fo = (side * (0.12 + out * 1.3), -1.05 + j(0.05))
        parts += [(capsule(x, y, (side * 0.1, -0.36), kn, 0.115), 0.55), (capsule(x, y, kn, fo, 0.09), 0.34)]
    return parts, (0.0, c)


def hollow(parts, soft):
    deep = np.zeros((N, N))
    near = np.full((N, N), 9.0)
    for d, k in parts:
        deep = np.maximum(deep, k * D.bowl(d, soft))
        near = np.minimum(near, d)
    return deep, near


def jagged(rng, x, y, near, much=0.72, count=620, span=1.3):
    """The hole's edge follows the bits that broke out, not his skin."""
    pts = np.stack([rng.uniform(-span, span, count), rng.uniform(-span, span, count)], 1)
    from scipy.spatial import cKDTree
    q = np.stack([x + (noise(rng, 30, 2) - 0.5) * 0.05, y + (noise(rng, 30, 2) - 0.5) * 0.05], -1).reshape(-1, 2)
    d, i = cKDTree(pts).query(q, k=2)
    who = i[:, 0].reshape(N, N)
    total = np.bincount(who.ravel(), near.ravel(), count)
    size = np.maximum(np.bincount(who.ravel(), minlength=count), 1)
    mean = (total / size)[who]
    lift = rng.random(count)[who]
    seam = (d[:, 1] - d[:, 0]).reshape(N, N)
    return near * (1 - much) + mean * much, lift, seam


def cracked(rng, x, y, cx, cy, radii, counts, jag=0.05):
    pts = D.shards(rng, cx, cy, radii, counts)
    jx = (noise(rng, 26, 3) - 0.5) * jag
    jy = (noise(rng, 26, 3) - 0.5) * jag
    who, gap = D.plates(x + jx, y + jy, pts)
    return pts, who, gap


def slabs(rng, x, y, pts, who, lean, sink):
    tilt = rng.normal(0, 1, (len(pts), 2))
    px = np.array([p[0] for p in pts])[who]
    py = np.array([p[1] for p in pts])[who]
    return np.clip((x - px) * tilt[who, 0] + (y - py) * tilt[who, 1], -0.2, 0.2) * lean + rng.random(len(pts))[who] * sink


def masonry_man(seed):
    rng = np.random.default_rng(seed)
    x, y = D.grid(MAN_M)
    wob = [(noise(rng, 9) - 0.5) * 0.10 for _ in range(2)]
    parts, (cx, cy) = man(x, y, rng, wob)
    deep, near = hollow(parts, 0.42)
    near, bit, seam = jagged(rng, x, y, near)
    deep = (0.35 * deep + 0.65 * np.clip(1.18 - near, 0, 1) ** 0.6 * blur(deep + 0.12, 9)) * step(1.16, 0.98, near) * (0.72 + 0.5 * bit)
    # Round him a wide shallow dish where the wall gave.
    dish = np.hypot((x - cx) / 0.92, (y - cy + 0.18) / 1.12)
    far = dish + (noise(rng, 6, 3) - 0.5) * 0.28
    d = deep * 0.15 + 0.055 * D.bowl(far, 0.05)
    pts, who, gap = cracked(rng, x, y, cx, cy - 0.1, (0.16, 0.34, 0.56, 0.82, 1.12), (6, 11, 14, 15, 13))
    ring = step(1.18, 0.45, far)
    d += ring * slabs(rng, x, y, pts, who, 0.20, 0.018) * step(0.8, 1.2, near)
    # Big cracks run right out, a few of them all the way.
    lives = rng.random(len(pts))[who]
    out = step(1.45, 0.75, dish + 0.35 * lives)
    width = (0.012 * ring + 0.0032) * (0.35 + 1.5 * noise(rng, 11, 3) ** 2)
    crack = step(width, width * 0.2, gap) * np.clip(out * 1.6, 0, 1)
    d += crack * 0.022 * (0.3 + ring)
    # Coarse rubble at the bottom of it, bricks' own edges showing.
    grit = noise(rng, 34, 4) - 0.5
    fine = noise(rng, 90, 2) - 0.5
    d += (grit * 0.040 + fine * 0.014) * step(1.25, 0.8, near)
    d += step(0.010, 0.002, seam) * 0.012 * step(1.35, 1.0, near)
    d += grit * 0.012 * ring
    flake = noise(rng, 14, 4)
    opened = step(0.44, 0.52, flake + 0.62 * step(1.5, 0.95, near) + 0.22 * ring - 0.24)
    opened = np.maximum(opened, step(1.06, 0.86, near)) * step(1.12, 0.92, far)
    d += opened * 0.010
    d = np.clip(blur(d, 1), 0, None)
    dark = np.maximum(crack, 0.5 * opened * step(0.03, 0.0, gap) * step(1.4, 0.7, near))
    return D.finish(x, MAN_M, d, opened, dark, DEPTH_M)


def plaster_man(seed):
    rng = np.random.default_rng(seed)
    x, y = D.grid(MAN_M)
    wob = [(noise(rng, 8) - 0.5) * 0.09 for _ in range(2)]
    parts, (cx, cy) = man(x, y, rng, wob)
    deep, near = hollow(parts, 0.5)
    near, bit, seam = jagged(rng, x, y, near, 0.6)
    deep = (0.5 * deep + 0.5 * np.clip(1.15 - near, 0, 1) ** 0.6 * blur(deep + 0.1, 7)) * step(1.14, 1.0, near) * (0.8 + 0.3 * bit)
    far = np.hypot((x - cx) / 0.86, (y - cy + 0.2) / 1.06)
    d = deep * 0.19 + 0.02 * D.bowl(far, 0.1)
    pts, who, gap = cracked(rng, x, y, cx, cy, (0.14, 0.3, 0.5, 0.75, 1.02), (6, 12, 16, 18, 15), 0.035)
    ring = step(1.05, 0.4, far)
    d += ring * slabs(rng, x, y, pts, who, 0.14, 0.010) * step(0.8, 1.2, near)
    lives = rng.random(len(pts))[who]
    width = (0.007 * ring + 0.0022) * (0.35 + 1.4 * noise(rng, 11, 3) ** 2)
    crack = step(width, width * 0.2, gap) * np.clip(step(1.3, 0.6, far + 0.4 * lives) * 1.6, 0, 1)
    d += crack * 0.012
    flake = noise(rng, 15, 4)
    opened = np.maximum(step(1.1, 0.95, near), step(0.52, 0.6, flake + 0.42 * step(1.75, 1.0, near) - 0.10)) * step(1.05, 0.85, far)
    d = np.clip(d + opened * 0.006 + (noise(rng, 50, 3) - 0.5) * 0.012 * step(1.1, 0.8, near), 0, None)
    return D.finish(x, MAN_M, d, opened, np.maximum(crack, 0.6 * opened * step(0.02, 0, gap)), DEPTH_M)


def wood_man(seed):
    rng = np.random.default_rng(seed)
    x, y = D.grid(MAN_M)
    wob = [(noise(rng, 8) - 0.5) * 0.06 for _ in range(2)]
    parts, (cx, cy) = man(x, y, rng, wob)
    deep, near = hollow(parts, 0.4)
    fibre = np.repeat(noise(rng, 130, 3)[:1, :], N, 0) - 0.5 + (noise(rng, 40, 3) - 0.5) * 0.35
    # Boards break to the plank, in long splinters.
    near = near + fibre * 1.1 * step(0.5, 1.1, near)
    deep = blur(deep, 5) * step(1.2, 0.95, near)
    far = np.hypot((x - cx) / 0.8, (y - cy + 0.2) / 1.1)
    ring = step(1.15, 0.45, far)
    d = deep * 0.16 + 0.03 * D.bowl(far, 0.1)
    split, snap, torn = np.zeros_like(x), np.zeros_like(x), np.zeros_like(x)
    wide = 0.14
    for b in range(-10, 11):
        x0 = b * wide + rng.uniform(-0.012, 0.012)
        inb = (x >= x0) & (x < x0 + wide)
        split = np.maximum(split, step(0.008, 0.002, np.abs(x - x0)) * step(0.05, 0.4, ring))
        for _ in range(3):
            at = cy + rng.choice([0.45, 0.05, -0.4, -0.8]) + rng.normal(0, 0.09)
            jag = y - at - fibre * 0.42
            snap = np.maximum(snap, step(0.02, 0.004, np.abs(jag)) * inb * step(0.25, 0.7, ring))
            torn = np.maximum(torn, step(0.13, 0.0, np.abs(jag)) * inb * ring)
        d += inb * ring * rng.uniform(-0.006, 0.022)
    d += split * 0.02 + snap * 0.035 + ring * fibre * 0.012
    opened = np.maximum(step(0.30, 0.42, torn * (0.62 + 0.9 * fibre)), step(1.0, 0.8, near)) * step(1.05, 0.85, far)
    return D.finish(x, MAN_M, np.clip(d, 0, None), opened, np.maximum(split, snap * 0.9), DEPTH_M)


def metal_man(seed):
    rng = np.random.default_rng(seed)
    x, y = D.grid(MAN_M)
    parts, (cx, cy) = man(x, y, rng, [(noise(rng, 5) - 0.5) * 0.08 for _ in range(2)])
    deep, near = hollow(parts, 0.1)
    far = np.hypot((x - cx) / 0.95, (y - cy + 0.2) / 1.15)
    d = blur(deep * 0.10, 20) + 0.115 * np.exp(-(far ** 2) * 2.2)
    for _ in range(13):
        a = rng.random() * 6.283
        u = (x - cx) * np.cos(a) + (y - cy + 0.1) * np.sin(a)
        v = -(x - cx) * np.sin(a) + (y - cy + 0.1) * np.cos(a) + 0.4 * rng.normal(0, 0.5) * u * u
        d += 0.012 * np.exp(-(v / 0.022) ** 2) * step(0.18, 0.4, u) * step(1.25, 0.6, u) * rng.uniform(0.4, 1.0)
    return D.finish(x, MAN_M, blur(d, 3), np.zeros_like(x), np.zeros_like(x), DEPTH_M)


def fist(seed):
    rng = np.random.default_rng(seed)
    x, y = D.grid(FIST_M)
    wob = (noise(rng, 6) - 0.5) * 0.07
    near = np.hypot((x + wob) / 0.14, (y + wob * 0.7) / 0.12)
    far = np.hypot(x, y) / 0.42 + (noise(rng, 5, 3) - 0.5) * 0.35
    ring = step(1.15, 0.3, far)
    pts, who, gap = cracked(rng, x, y, 0, 0, (0.08, 0.17, 0.29, 0.44), (5, 9, 11, 10), 0.03)
    d = 0.11 * D.bowl(near, 0.2) + 0.022 * D.bowl(far, 0.05)
    d += ring * slabs(rng, x, y, pts, who, 0.22, 0.012) * step(0.7, 1.1, near)
    width = (0.008 * ring + 0.002) * (0.35 + 1.4 * noise(rng, 11, 3) ** 2)
    crack = step(width, width * 0.2, gap) * np.clip(step(1.4, 0.7, far + 0.4 * rng.random(len(pts))[who]) * 1.6, 0, 1)
    grit = noise(rng, 40, 4) - 0.5
    d += crack * 0.014 + grit * 0.030 * step(1.3, 0.8, near) + grit * 0.006 * ring
    opened = np.maximum(step(1.15, 0.9, near), step(0.5, 0.58, noise(rng, 13, 4) + 0.35 * ring - 0.12)) * step(1.05, 0.85, far)
    return D.finish(x, FIST_M, np.clip(d + opened * 0.006, 0, None), opened, crack, DEPTH_M)


def ground(seed):
    rng = np.random.default_rng(seed)
    x, y = D.grid(GROUND_M)
    far = np.hypot(x, y) / 1.3 + (noise(rng, 6, 3) - 0.5) * 0.25
    near = np.minimum(np.hypot((x - 0.2) / 0.26, y / 0.24), np.hypot((x + 0.2) / 0.26, y / 0.24)) + (noise(rng, 8) - 0.5) * 0.3
    ring = step(1.1, 0.25, far)
    pts, who, gap = cracked(rng, x, y, 0, 0, (0.18, 0.4, 0.68, 0.98, 1.3), (6, 11, 14, 15, 13), 0.06)
    d = 0.07 * D.bowl(near, 0.15) + 0.03 * D.bowl(far, 0.0) + ring * slabs(rng, x, y, pts, who, 0.15, 0.030)
    width = (0.014 * ring + 0.003) * (0.35 + 1.5 * noise(rng, 11, 3) ** 2)
    crack = step(width, width * 0.2, gap) * np.clip(step(1.3, 0.6, far + 0.4 * rng.random(len(pts))[who]) * 1.6, 0, 1)
    grit = noise(rng, 40, 4) - 0.5
    d += crack * 0.03 + grit * 0.026 * step(1.5, 0.8, near) + grit * 0.006 * ring
    opened = np.maximum(step(1.1, 0.8, near), step(0.56, 0.64, noise(rng, 14, 4) + 0.3 * ring * step(0.04, 0, gap))) * step(1.05, 0.8, far)
    return D.finish(x, GROUND_M, np.clip(d, 0, None), opened, crack, DEPTH_M)


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else "assets/gore"
    cells = [masonry_man(11), masonry_man(83), plaster_man(5), wood_man(8), metal_man(6), fist(3), ground(21), ground(44)]
    for k, name in ((0, "crater_shape"), (1, "crater_break")):
        sheet = np.zeros((2 * N, 4 * N, 3))
        for i, c in enumerate(cells):
            r, q = divmod(i, 4)
            sheet[r * N:(r + 1) * N, q * N:(q + 1) * N] = c[k]
        if k == 0:
            sheet = (sheet[::2, ::2] + sheet[1::2, ::2] + sheet[::2, 1::2] + sheet[1::2, 1::2]) / 4
            sheet = np.where([True, True, False], 128 / 255 + (sheet - 0.5) * 254 / 255, sheet)
        Image.fromarray((np.clip(sheet, 0, 1) * 255 + 0.5).astype(np.uint8)).save(os.path.join(out, name + ".png"), optimize=True)
        print("wrote", name)
    if "--preview" in sys.argv:
        s = np.concatenate([np.concatenate([c[0] for c in cells[r * 4:r * 4 + 4]], 1) for r in (0, 1)], 0)
        b = np.concatenate([np.concatenate([c[1] for c in cells[r * 4:r * 4 + 4]], 1) for r in (0, 1)], 0)
        nx, ny = s[..., 0] * 2 - 1, s[..., 1] * 2 - 1
        nz = np.sqrt(np.clip(1 - nx * nx - ny * ny, 0, 1))
        lit = np.clip((nx * -0.3 + ny * 0.62 + nz * 0.72) / 0.72, 0, 2) * (0.35 + 0.65 * b[..., 0])
        col = np.where(b[..., 1:2] > 0.5, np.array([0.62, 0.58, 0.52]), np.array([0.5, 0.42, 0.36]))
        img = col * lit[..., None] * (1 - 0.8 * b[..., 2:3])
        Image.fromarray((np.clip(img, 0, 1) * 255).astype(np.uint8)).save(sys.argv[sys.argv.index("--preview") + 1])


main()
