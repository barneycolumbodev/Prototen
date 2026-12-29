"""Simulated fire for the flamethrower (docs/design.md §4.18): two flipbook atlases from a small gas solver.

  burst   a gout of burning fuel: a hot lump that rolls, tears and burns out into soot. 64 frames, played once
          over a puff's life (the stream, the splashes, a man going up).
  pool    fuel burning on the ground: a base-anchored sheet of tongues. 64 frames that loop (the frames past
          the end are cross-faded into the last ones).

The solver is stable fluids in 3D (numpy + scipy's FFT for the pressure): fuel burns into heat, hot gas swells
(a divergence source) and rises, soot forms where it cools and weighs it down, vorticity confinement keeps the
curls. (Blender's own solver would do, but it crashes in the bpy module the cloud session has.) Each frame is
then looked through along Y: light from the flame through the soot in front of it.

Each atlas is 8 x 8 frames of 128 px. Channels: R = heat (the light the flame gives off; the shader turns it
into colour), G = cover (flame and soot together: the dissolve mask), B = soot alone. No third-party files.

Run (system Python with numpy, scipy, Pillow; about three minutes each):
  python3 raw_assets/vfx/flame_flipbook/build.py --out assets/vfx/fire --kind burst
  python3 raw_assets/vfx/flame_flipbook/build.py --out assets/vfx/fire --kind pool
"""
import argparse
import os
import time

import numpy as np
import scipy.fft as fft
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates, zoom

ap = argparse.ArgumentParser()
ap.add_argument("--out", required=True)
ap.add_argument("--kind", choices=("burst", "pool"), required=True)
ap.add_argument("--res", type=int, default=96, help="cells across the frame")
ap.add_argument("--px", type=int, default=128)
args = ap.parse_args()
os.makedirs(args.out, exist_ok=True)
GRID, FRAMES = 8, 64
BURST = args.kind == "burst"
N = args.res
NX, NY, NZ = N, int(N * (0.75 if BURST else 0.6)), N
F32 = np.float32
rng = np.random.default_rng(7 if BURST else 23)
DX = (2.45 if BURST else 1.75) / N       # metres a cell
DT = 1.0 / 60.0
shape = (NX, NY, NZ)
X, Y, Z = np.meshgrid(*[np.arange(n, dtype=F32) for n in shape], indexing="ij")
kx, ky, kz = (2 * np.pi * fft.fftfreq(NX), 2 * np.pi * fft.fftfreq(NY), 2 * np.pi * fft.rfftfreq(NZ))
KX, KY, KZ = (np.sin(kx)[:, None, None], np.sin(ky)[None, :, None], np.sin(kz)[None, None, :])
K2 = (KX ** 2 + KY ** 2 + KZ ** 2).astype(F32)
K2[K2 < 1e-6] = np.inf
u = [np.zeros(shape, F32) for _ in range(3)]
T, S, F = (np.zeros(shape, F32) for _ in range(3))
CX, CY = NX / 2, NY / 2


def m(cells_from_m):
    return cells_from_m / DX


def noise3(sigma, seed_shape=shape):
    n = gaussian_filter(rng.normal(size=seed_shape).astype(F32), sigma, mode="wrap")
    return n / n.std()


def advect(q, back, sharp=True):
    a = map_coordinates(q, back, order=1, mode="nearest", prefilter=False)
    if not sharp:
        return a
    # MacCormack: add back half of what a round trip loses, held inside the neighbours' range.
    fwd = [2 * X - back[0], 2 * Y - back[1], 2 * Z - back[2]]
    b = map_coordinates(a, fwd, order=1, mode="nearest", prefilter=False)
    c = a + 0.5 * (q - b)
    return np.clip(c, a * 0.7, a * 1.3 + 0.01)


def project(div_target):
    U = [fft.rfftn(c, workers=2) for c in u]
    d = 1j * (KX * U[0] + KY * U[1] + KZ * U[2]) - fft.rfftn(div_target, workers=2)
    p = d / K2
    for i, k in enumerate((KX, KY, KZ)):
        u[i] = fft.irfftn(U[i] + 1j * k * p, s=shape, workers=2).astype(F32)


def confinement(eps):
    g = lambda q, a: 0.5 * (np.roll(q, -1, a) - np.roll(q, 1, a))  # noqa: E731
    w = [g(u[2], 1) - g(u[1], 2), g(u[0], 2) - g(u[2], 0), g(u[1], 0) - g(u[0], 1)]
    mag = np.sqrt(w[0] ** 2 + w[1] ** 2 + w[2] ** 2) + 1e-5
    n = [g(mag, a) for a in range(3)]
    ln = np.sqrt(n[0] ** 2 + n[1] ** 2 + n[2] ** 2) + 1e-4
    n = [c / ln for c in n]
    u[0] += eps * (n[1] * w[2] - n[2] * w[1])
    u[1] += eps * (n[2] * w[0] - n[0] * w[2])
    u[2] += eps * (n[0] * w[1] - n[1] * w[0])


if BURST:
    lumps = []
    for _ in range(11):
        p = rng.normal(size=3)
        p /= np.linalg.norm(p)
        lumps.append((p, rng.uniform(0.12, 0.22), rng.uniform(0.09, 0.16)))
else:
    lumps = []
    for _ in range(16):
        a, r = rng.uniform(0, 2 * np.pi), 0.56 * np.sqrt(rng.uniform(0, 1))
        lumps.append((r * np.cos(a), r * np.sin(a) * 0.75, rng.uniform(0.06, 0.13), rng.uniform(0, 6.28), rng.uniform(3.0, 8.0)))
FLOOR = 4            # the pool's ground, in cells


def source(step):
    global F, T
    t = step * DT
    if BURST:
        if t < 0.10:
            for p, off, r in lumps:
                c = (CX + m(p[0] * off), CY + m(p[1] * off), NZ * 0.47 + m(p[2] * off))
                g = np.exp(-(((X - c[0]) ** 2 + (Y - c[1]) ** 2 + (Z - c[2]) ** 2) / m(r) ** 2) * 1.4).astype(F32)
                F += g * 0.34 * (1 + 0.5 * NOISE)
                T = np.maximum(T, g * 0.9)
                for i in range(3):
                    u[i] += g * m(p[i] * 3.4 + 0.9 * NOISE * p[(i + 1) % 3]) * DT * 3.0
    else:
        for x, y, r, ph, w in lumps:
            k = 0.45 + 0.55 * np.sin(ph + w * t) + 0.35 * np.sin(1.7 * ph + 2.3 * w * t)
            if k <= 0:
                continue
            g = np.exp(-((X - CX - m(x)) ** 2 + (Y - CY - m(y)) ** 2) / m(r) ** 2).astype(F32) * np.clip(1.6 - np.abs(Z - FLOOR - 0.03 / DX) * DX / 0.035, 0, 1)
            F += g * 0.15 * k * (1 + 0.6 * np.roll(NOISE, step * 2, 2))
            T = np.maximum(T, g * 0.7)


NOISE = noise3(2.2 * N / 48)
FORCE = [noise3(4.0 * N / 48) for _ in range(3)]
BURN = 4.2 if BURST else 7.5
BUOY = 2.6 if BURST else 12.0
COOL = 1.7 if BURST else 9.5
SOOT = 0.75 if BURST else 0.10
SWELL = 11.5 if BURST else 6.0


def step_once(step):
    global T, S, F
    source(step)
    burn = np.minimum(F, F * BURN * DT * np.clip(0.3 + T * 1.6, 0, 1.6))
    F -= burn
    T += burn * 6.0
    S += burn * SOOT * 1.6 + np.maximum(0, T - 0.12) * np.exp(-T * 2.2) * SOOT * DT * 1.5
    T -= (COOL * T * T * 0.55 + COOL * 0.42 * T + (0.10 if BURST else 0.55)) * DT
    np.maximum(T, 0, out=T)
    S *= 1 - (0.75 if BURST else 1.1) * DT
    u[2] += m(BUOY * T - 0.7 * S) * DT
    gust = step * 3 * N // 48
    for i in range(3):
        u[i] += np.roll(FORCE[i], gust, 2) * m(5.0 if BURST else 1.6) * DT * np.clip(T * 2, 0, 1)
    confinement((8.0 if BURST else 6.0) * DT * N / 48)
    # A sponge at the box's sides and top keeps the periodic images apart; the pool stands on its floor.
    for i in range(3):
        u[i] *= SPONGE
    if not BURST:
        u[2][:, :, :FLOOR] = 0
        # Air drawn in along the ground towards the middle leans the outer tongues inwards.
        low = np.exp(-(Z - FLOOR) / m(0.22)) * (Z >= FLOOR)
        u[0] -= (X - CX) / NX * m(3.2) * DT * low
        u[1] -= (Y - CY) / NY * m(3.2) * DT * low
    project(burn * SWELL)
    for i in range(3):
        np.clip(u[i], -m(9.0), m(9.0), out=u[i])
    if not BURST:
        u[2][:, :, :FLOOR] = np.maximum(u[2][:, :, :FLOOR], 0)
    back = [X - u[0] * DT, Y - u[1] * DT, Z - u[2] * DT]
    T, S, F = (np.clip(advect(q, back), 0, 4) for q in (T, S, F))
    for i in range(3):
        u[i] = advect(u[i], back, sharp=False)
    if not BURST:
        for q in (T, S, F):
            q[:, :, :FLOOR] = 0
            q *= LID


edge = lambda c, n, w: np.clip(np.minimum(c, n - 1 - c) / w, 0, 1)  # noqa: E731
SPONGE = (edge(X, NX, 7) * edge(Y, NY, 6) * np.clip((NZ - 1 - Z) / 9, 0, 1)).astype(F32) ** 0.35
LID = np.clip((NZ * 0.97 - Z) / (NZ * 0.16), 0, 1).astype(F32) ** 0.06
if BURST:
    SPONGE *= np.clip(Z / 6, 0, 1).astype(F32) ** 0.35


def look():
    """Front to back along Y: heat light through soot, and cover."""
    e = np.clip(T - 0.10, 0, None) ** 1.35
    ss = S * (7.0 if BURST else 4.0) * DX
    sf = np.clip(T - 0.06, 0, None) * 20.0 * DX
    tau = np.cumsum(ss + sf * 0.35, axis=1)
    tr = np.exp(-(tau - (ss + sf * 0.35)))
    heat = (e * tr).sum(1) * DX
    cover = 1 - np.exp(-(ss + sf).sum(1))
    soot = 1 - np.exp(-ss.sum(1))
    return [np.rot90(c) for c in (heat, cover, soot)]     # rows from the top


t0 = time.time()
frames = []
if BURST:
    for s in range(1, FRAMES * 2 + 3):
        step_once(s)
        # Quick at first, slower as it burns out: the shader plays the 64 frames evenly over a puff's life.
        if s >= 3 and (s - 3) % 2 == 0:
            frames.append(look())
    frames = frames[:FRAMES]
else:
    warm, fade = 90, 18
    for s in range(1, warm + (FRAMES + fade) * 2):
        step_once(s)
        if s >= warm and (s - warm) % 2 == 0:
            frames.append(look())
    a = np.array(frames[:FRAMES + fade])
    for k in range(fade):                       # the frames before the first, blended into the last ones
        w = (k + 1) / (fade + 1)
        a[FRAMES + k] = a[FRAMES + k] * (1 - w) + a[k] * w
    frames = list(np.concatenate([a[FRAMES:], a[fade:FRAMES]]))
a = np.array(frames, F32)
print(f"flame {args.kind}: {len(a)} frames in {time.time() - t0:.0f} s")
px = args.px
yy, xx = np.mgrid[0:px, 0:px] / (px - 1) * 2 - 1
rim = np.clip((1 - np.abs(xx)) * 8, 0, 1) * np.clip((1 + yy) * 8, 0, 1)
if BURST:
    # What reaches the box's side is let go in a round, soft edge, not a square one.
    rim *= np.clip((1.0 - np.sqrt(xx ** 2 + yy ** 2)) * 4.5, 0, 1)
top = np.percentile(a[:, 0][a[:, 0] > 0.02], 98.5)
print(f"flame {args.kind}: heat top {top:.3f}; mean cover by eighth "
      + " ".join(f"{a[i * 8:(i + 1) * 8, 1].mean():.3f}" for i in range(8)))
atlas = np.zeros((px * GRID, px * GRID, 3), F32)
for i in range(FRAMES):
    r, c = divmod(i, GRID)
    ch = [np.clip(zoom(q, px / N, order=1 if px == N else 3), 0, None) for q in (a[i, 0] / top, a[i, 1], a[i, 2])]
    atlas[r * px:(r + 1) * px, c * px:(c + 1) * px] = np.stack([np.clip(q, 0, 1) * rim for q in ch], -1)
path = os.path.join(args.out, f"fire_{args.kind}.png")
Image.fromarray((atlas * 255 + 0.5).astype(np.uint8)).save(path)
print(f"flame {args.kind}: wrote {path}")
