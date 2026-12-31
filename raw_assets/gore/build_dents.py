#!/usr/bin/env python3
"""What a body leaves in a wall (src/vfx/wall_dents.gd, wall_dent.gdshader;
docs/design.md §5.7f). All procedural (numpy): height fields first, the maps
from them.

  dent_shape.png  1024x512, 4x2 cells: R, G = the surface's normal (x right,
                  y up, out of the wall; 128 is flat), B = how deep (1 = deepest)
  dent_break.png  2048x1024, the same cells: R = light that still gets in (occlusion),
                  G = broken open (what's under the paint shows),
                  B = cracks and crushed edges

Cells: 0, 1 a head in plaster; 2, 3 head and shoulders in plaster;
       4 a head in wood, 5 a body in wood; 6 a head in sheet metal, 7 a body.
A head cell is HEAD_M across, a body cell BODY_M, its head at HEAD_UP of the
way up from the middle (WallDents has the same numbers).

Usage: python3 raw_assets/gore/build_dents.py [out_dir]  (default assets/gore)
"""
import os
import sys

import numpy as np
from PIL import Image

OUT = sys.argv[1] if len(sys.argv) > 1 else "assets/gore"
N = 512
HEAD_M = 0.62
BODY_M = 1.24
HEAD_UP = 0.24  # of the cell, above its middle
DEPTH_M = 0.075  # what B = 1 stands for


def grid(size_m):
    u = ((np.arange(N) + 0.5) / N - 0.5) * size_m
    x, y = np.meshgrid(u, -u)
    return x, y  # metres, y up


def value_noise(rng, cells, octaves=4):
    out = np.zeros((N, N))
    amp, total = 1.0, 0.0
    for _ in range(octaves):
        g = rng.random((cells + 2, cells + 2))
        p = np.linspace(0, cells, N, endpoint=False)
        i = p.astype(int)
        f = p - i
        f = f * f * (3 - 2 * f)
        a = g[np.ix_(i, i)]
        b = g[np.ix_(i, i + 1)]
        c = g[np.ix_(i + 1, i)]
        d = g[np.ix_(i + 1, i + 1)]
        fx, fy = f[None, :], f[:, None]
        out += amp * ((a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy)
        total += amp
        amp *= 0.5
        cells *= 2
    return out / total


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def blur(a, r):
    if r < 1:
        return a
    k = np.exp(-0.5 * (np.arange(-3 * r, 3 * r + 1) / r) ** 2)
    k /= k.sum()
    p = np.pad(a, 3 * r, mode="edge")
    p = np.apply_along_axis(lambda m: np.convolve(m, k, "valid"), 0, p)
    return np.apply_along_axis(lambda m: np.convolve(m, k, "valid"), 1, p)


def plates(x, y, pts):
    """Nearest shard centre, and how far from the crack to the next one (m)."""
    d1 = np.full(x.shape, 9.0)
    d2 = np.full(x.shape, 9.0)
    who = np.zeros(x.shape, int)
    for i, (px, py) in enumerate(pts):
        d = np.hypot(x - px, y - py)
        near = d < d1
        d2 = np.where(near, d1, np.minimum(d2, d))
        who = np.where(near, i, who)
        d1 = np.where(near, d, d1)
    return who, d2 - d1


def shards(rng, cx, cy, radii, counts):
    """Shard centres in rings round the hit, long along the radius further out."""
    pts = [(cx + rng.normal(0, 0.012), cy + rng.normal(0, 0.012))]
    for r, n in zip(radii, counts):
        a0 = rng.random() * 6.28
        for i in range(n):
            a = a0 + (i + rng.uniform(-0.32, 0.32)) * 6.2832 / n
            q = r * rng.uniform(0.86, 1.16)
            pts.append((cx + np.cos(a) * q, cy + np.sin(a) * q * 1.12))
    return pts


def bowl(d, flat=0.35):
    """1 in the middle, 0 at d = 1, a steep side."""
    return 1.0 - step(flat, 1.0, d)


def finish(x, size_m, depth_m, opened, crack, full_m=DEPTH_M):
    """Height field (m into the wall) to the two maps."""
    px = size_m / N
    gy, gx = np.gradient(depth_m, px)
    # The surface is z = -depth, x right, rows run down.
    nx, ny = gx, -gy
    nz = np.ones_like(nx)
    ln = np.sqrt(nx * nx + ny * ny + nz)
    nx, ny = nx / ln, ny / ln
    # Light that gets in: how much lower than its surroundings, at three sizes.
    occ = np.zeros_like(depth_m)
    for r, w in ((4, 14.0), (12, 9.0), (34, 6.0)):
        occ += np.clip(depth_m - blur(depth_m, r), 0, None) * w
    ao = np.clip(1.0 - (occ * 1.7 + depth_m * 3.2) * DEPTH_M / full_m, 0.12, 1.0)
    edge = np.minimum(1.0, np.minimum.reduce([
        np.arange(N)[None, :].repeat(N, 0), np.arange(N)[:, None].repeat(N, 1),
        N - 1 - np.arange(N)[None, :].repeat(N, 0), N - 1 - np.arange(N)[:, None].repeat(N, 1)]) / 14.0)
    shape = np.stack([0.5 + 0.5 * nx * edge, 0.5 + 0.5 * ny * edge, np.clip(depth_m / full_m, 0, 1) * edge], -1)
    brk = np.stack([1 - (1 - ao) * edge, np.clip(opened, 0, 1) * edge, np.clip(crack, 0, 1) * edge], -1)
    return shape, brk


def plaster(seed, body):
    rng = np.random.default_rng(seed)
    size = BODY_M if body else HEAD_M
    x, y = grid(size)
    wob = (value_noise(rng, 5) - 0.5) * 0.05
    wob2 = (value_noise(rng, 5) - 0.5) * 0.05
    hx, hy = 0.0, (BODY_M * HEAD_UP if body else 0.0)
    # The head: an egg, chin down.
    eggw = 0.092 * (1 + 0.16 * step(-0.1, 0.1, y - hy))
    dh = np.hypot((x - hx + wob) / eggw, (y - hy + wob2) / 0.122)
    deep = 0.062 * bowl(dh, 0.25)
    if body:
        # Shoulders and chest, not as deep; the arms' upper halves go in too.
        ds = np.hypot((x + wob) / 0.27, (y - hy + 0.30 + wob2) / 0.175)
        dc = np.hypot((x + wob) / 0.20, (y - hy + 0.47 + wob2) / 0.24)
        deep = np.maximum(deep, 0.030 * bowl(ds, 0.45))
        deep = np.maximum(deep, 0.024 * bowl(dc, 0.4))
        pts = shards(rng, hx, hy, (0.055, 0.115, 0.2, 0.33), (5, 9, 11, 10))
        pts += [(px, py) for px, py in shards(rng, 0.0, hy - 0.36, (0.13, 0.24, 0.36, 0.5), (6, 10, 13, 14)) if np.hypot(px - hx, py - hy) > 0.16]
        dent = np.minimum(dh, np.minimum(ds, dc))
        reach = 0.5
        far = np.minimum(np.hypot(x - hx, y - hy) / 0.34, np.hypot(x / 0.44, (y - hy + 0.36) / 0.46))
    else:
        pts = shards(rng, hx, hy, (0.05, 0.1, 0.165, 0.25), (5, 9, 11, 9))
        dent = dh
        reach = 0.29
        far = np.hypot(x - hx, y - hy) / reach
    # Crack lines wander.
    jx = (value_noise(rng, 22, 3) - 0.5) * 0.022
    jy = (value_noise(rng, 22, 3) - 0.5) * 0.022
    who, gap = plates(x + jx, y + jy, pts)
    # Every shard tips and sinks as a piece.
    tilt = rng.normal(0, 1, (len(pts), 2))
    sink = rng.random(len(pts))
    px = np.array([p[0] for p in pts])[who]
    py = np.array([p[1] for p in pts])[who]
    near = step(1.0, 0.25, far)
    lean = ((x - px) * tilt[who, 0] + (y - py) * tilt[who, 1]) * 0.11
    grit = value_noise(rng, 60, 3) - 0.5
    d = deep + near * (0.0035 * sink[who] + lean * step(1.5, 0.7, dent))
    d += grit * 0.004 * step(1.1, 0.75, dent)
    # Cracks: wide at the hole, hairlines where they run out; not every one gets far.
    lives = rng.random(len(pts))[who]
    thin = 0.25 + 1.0 * value_noise(rng, 9, 3) ** 2 * 1.6
    width = (0.0050 * near ** 1.6 * (0.55 if body else 1.0) + 0.0011) * thin
    fade = near * step(0.0, 0.25, near + 0.75 * lives + 0.5 * thin - (1.05 if body else 0.75))
    crack = step(width, width * 0.25, gap) * np.clip(fade * 1.7, 0, 1)
    d += crack * 0.006 * near
    # The skin comes off round the rim, in flakes along the cracks.
    flake = value_noise(rng, 16, 4)
    rim = np.exp(-((dent - 0.98) / 0.26) ** 2)
    opened = step(0.52, 0.58, flake + rim * 0.27 - 0.08 + 0.10 * step(0.012, 0.0, gap) * near - 0.34 * step(1.1, 1.55, dent))
    # Inside, only where it was crushed: the head's hole, and patches of the rest.
    inside = step(0.95, 0.6, dh) * step(0.42, 0.5, flake + 0.12)
    if body:
        opened *= step(0.56, 0.66, flake + 0.5 * step(1.35, 1.0, dh))
        inside = np.maximum(inside, step(0.95, 0.7, dent) * step(0.64, 0.68, flake))
    opened = np.maximum(opened, inside)
    opened *= step(1.7, 1.25, dent)
    d += opened * 0.0026
    d = np.clip(d, 0, None)
    shade = np.maximum(crack, 0.55 * opened * step(0.02, 0.0, gap) * step(1.2, 0.6, dent))
    return finish(x, size, d, opened, shade)


def wood(seed, body):
    """Boards stove in: each snaps at its own height and splits along the grain."""
    rng = np.random.default_rng(seed)
    size = BODY_M if body else HEAD_M
    x, y = grid(size)
    hy = BODY_M * HEAD_UP if body else 0.0
    warp = (value_noise(rng, 4, 3) - 0.5) * 0.02
    fibre = np.repeat(value_noise(rng, 90 if body else 48, 3)[:1, :], N, 0) - 0.5
    fibre += (value_noise(rng, 30, 3) - 0.5) * 0.35
    dh = np.hypot(x / 0.12, (y - hy) / 0.17)
    dent = dh
    d = 0.030 * bowl(dh, 0.15)
    if body:
        dc = np.hypot(x / 0.27, (y - hy + 0.40) / 0.32)
        d = np.maximum(d, 0.020 * bowl(dc, 0.3))
        dent = np.minimum(dh, dc)
    near = step(1.9, 0.7, dent)
    split = np.zeros_like(x)
    snap = np.zeros_like(x)
    torn = np.zeros_like(x)
    wide = 0.105
    for b in range(-6, 7):
        x0 = b * wide + rng.uniform(-0.012, 0.012)
        inb = (x + warp * 0.4 >= x0) & (x + warp * 0.4 < x0 + wide)
        # The seam opens where the boards sink by different amounts.
        seam = step(0.0045, 0.001, np.abs(x + warp * 0.4 - x0)) * step(0.05, 0.4, near)
        split = np.maximum(split, seam)
        for _ in range(2 if body else 1):
            at = (hy if not body else rng.choice([hy, hy - 0.4])) + rng.normal(0, 0.05)
            jag = y - at - fibre * 0.20
            line = step(0.011, 0.002, np.abs(jag)) * inb * step(0.25, 0.7, near)
            snap = np.maximum(snap, line)
            torn = np.maximum(torn, step(0.055, 0.0, np.abs(jag)) * inb * near)
            d += inb * near * 0.007 * np.exp(-np.abs(jag) / 0.05)
        d += inb * near * rng.uniform(-0.002, 0.005)
        for _ in range(2):
            cx = x0 + rng.uniform(0.02, wide - 0.02)
            top, bot = hy + rng.uniform(0.0, 0.2), hy - rng.uniform(0.05, 0.62 if body else 0.22)
            w = 0.0022 * step(top, top - 0.1, y) * step(bot, bot + 0.1, y) * near
            split = np.maximum(split, step(1.7, 0.6, np.abs(x - cx + warp * 0.6) / np.maximum(w, 1e-5)) * (w > 2e-4))
    d += split * 0.007 + snap * 0.010 + near * fibre * 0.004
    opened = step(0.30, 0.42, torn * (0.62 + 0.9 * fibre)) * step(1.35, 1.0, dent)
    return finish(x, size, np.clip(d, 0, None), opened, np.maximum(split, snap * 0.9))


def metal(seed, body):
    """Sheet steel gives and creases, it doesn't crack."""
    rng = np.random.default_rng(seed)
    size = BODY_M if body else HEAD_M
    x, y = grid(size)
    hy = BODY_M * HEAD_UP if body else 0.0
    w1 = (value_noise(rng, 3, 2) - 0.5) * 0.09
    dh = np.hypot((x + w1) / 0.17, (y - hy + w1 * 0.6) / 0.2)
    d = 0.036 * np.exp(-(dh ** 2) * 1.5)
    if body:
        dc = np.hypot((x + w1) / 0.36, (y - hy + 0.4) / 0.42)
        d = np.maximum(d, 0.03 * np.exp(-(dc ** 2) * 1.6))
        d = blur(d, 9)
    cx, cy, far = 0.0, hy - (0.2 if body else 0.0), (0.5 if body else 0.27)
    for _ in range(7):
        a = rng.random() * 6.283
        u = (x - cx) * np.cos(a) + (y - cy) * np.sin(a)
        v = -(x - cx) * np.sin(a) + (y - cy) * np.cos(a) + 0.5 * rng.normal(0, 0.6) * u * u
        d += 0.0045 * np.exp(-(v / 0.011) ** 2) * step(0.03, 0.09, u) * step(far, far * 0.45, u) * rng.uniform(0.4, 1.0)
    d = blur(d, 2)
    ding = 0.0 * step(0.6, 0.72, value_noise(rng, 40, 3)) * np.exp(-(dh * 1.6) ** 2)
    return finish(x, size, d, ding * 0.6, ding * 0.15)


def main():
    cells = [plaster(11, False), plaster(29, False), plaster(5, True), plaster(47, True),
             wood(3, False), wood(8, True), metal(2, False), metal(6, True)]
    for k, name in ((0, "dent_shape"), (1, "dent_break")):
        sheet = np.zeros((2 * N, 4 * N, 3), np.float64)
        for i, c in enumerate(cells):
            r, q = divmod(i, 4)
            sheet[r * N:(r + 1) * N, q * N:(q + 1) * N] = c[k]
        if k == 0:
            # Smooth, and block compression would step it: half the size, kept lossless.
            sheet = (sheet[::2, ::2] + sheet[1::2, ::2] + sheet[::2, 1::2] + sheet[1::2, 1::2]) / 4
            sheet = np.where([True, True, False], 128 / 255 + (sheet - 0.5) * 254 / 255, sheet)
        Image.fromarray((np.clip(sheet, 0, 1) * 255 + 0.5).astype(np.uint8)).save(os.path.join(OUT, name + ".png"), optimize=True)
        print("wrote", name)
    if "--preview" in sys.argv:
        s = np.concatenate([np.concatenate([c[0] for c in cells[r * 4:r * 4 + 4]], 1) for r in (0, 1)], 0)
        b = np.concatenate([np.concatenate([c[1] for c in cells[r * 4:r * 4 + 4]], 1) for r in (0, 1)], 0)
        nx, ny = s[..., 0] * 2 - 1, s[..., 1] * 2 - 1
        nz = np.sqrt(np.clip(1 - nx * nx - ny * ny, 0, 1))
        lit = np.clip((nx * -0.3 + ny * 0.62 + nz * 0.72) / 0.72, 0, 2) * (0.35 + 0.65 * b[..., 0])
        col = np.where(b[..., 1:2] > 0.5, np.array([0.86, 0.85, 0.82]), np.array([0.6, 0.52, 0.4]))
        img = col * lit[..., None] * (1 - 0.75 * b[..., 2:3])
        Image.fromarray((np.clip(img, 0, 1) * 255).astype(np.uint8)).save(sys.argv[sys.argv.index("--preview") + 1])


if __name__ == "__main__":
    main()
