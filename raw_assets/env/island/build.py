"""Material library for Deep Water, the triad's private island (map 4, owner 2026-12-24).

Same contract as ../jungle/build.py: one texture array per map, layer index and
tile size in materials.json, read by envkit and the level shaders. Two things
are different here:

  - Occlusion is multiplied into the albedo and there is no ORM array: this
    map's shader (src/levels/island/world_island.gdshader) gets its shine from
    a per-layer gloss table (`gloss` below). The normal array is half size
    (512 a layer): it only bends the baked light.
  - Nothing is downloaded. Layers shared with the other maps are cut out of
    their arrays (Poly Haven CC0 scans among them, see CREDITS.md); the rest
    is painted here.

Painted here: sea-washed white stucco, the Pavilion's blue and white bands,
its red labyrinth paving, glazed roof tile, travertine, pool mosaic, coral-stone
masonry, sand, granite, headland gravel, clipped hedge; a leaf atlas (coconut
fronds, bougainvillea, sea grape, banana, agave, lattice); and the island atlas
(signs, camera monitors, paintings, the ledger board...). Text: Noto Sans/Serif
CJK (SIL OFL), installed on the build machine.

Run: python3 raw_assets/env/island/build.py
Writes assets/env/island/island_{albedo,normal}.webp + materials.json and a contact
sheet at raw_assets/env/island/_cache/contact.png.
"""
import json
import math
import os
import sys

import cv2
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont
from scipy import ndimage

Image.MAX_IMAGE_PIXELS = None
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", "..", ".."))
sys.path.insert(0, os.path.join(HERE, "..", "..", "_lib"))
from texsynth import Synth  # noqa: E402

S = 1024
OUT = os.path.join(ROOT, "assets", "env", "island")
CACHE = os.path.join(HERE, "_cache")
SERIF = "/usr/share/fonts/opentype/noto/NotoSerifCJK-Bold.ttc"
SANS = "/usr/share/fonts/opentype/noto/NotoSansCJK-Black.ttc"

# name -> (source array, source layer, tile (None: as it was), gain, saturation, gloss)
REUSED = {
    "concrete": ("jungle", "concrete", None, 1.55, 0.8, 0.0),
    "plastic": ("jungle", "plastic", None, 1.0, 1.0, 0.25),
    "paint_metal": ("jungle", "paint_metal", None, 1.0, 0.8, 0.3),
    "galv": ("jungle", "galv", None, 1.0, 1.0, 0.45),
    "rust": ("jungle", "rust", None, 1.0, 1.0, 0.0),
    "emissive": ("jungle", "emissive", None, 1.0, 1.0, 0.0),
    "cardboard": ("jungle", "cardboard", None, 1.0, 1.0, 0.0),
    "glass": ("jungle", "glass", None, 1.0, 1.0, 1.0),
    "lacquer": ("jungle", "lacquer", None, 1.0, 1.0, 0.55),
    "planks": ("jungle", "planks", None, 1.5, 0.7, 0.0),
    "teak": ("jungle", "boards", None, 0.86, 1.1, 0.1),
    "palm_bark": ("jungle", "pale_bark", None, 1.0, 1.0, 0.0),
    "thatch": ("jungle", "thatch", None, 1.35, 1.1, 0.0),
    "marble": ("hotel", "marble", None, 1.0, 1.0, 0.8),
    "marble_dark": ("hotel", "marble_dark", None, 1.6, 0.5, 0.7),
    "brass": ("hotel", "brass", None, 1.05, 1.1, 0.9),
    "rosewood": ("hotel", "rosewood", None, 1.7, 1.0, 0.4),
    "silk": ("hotel", "silk", None, 1.0, 1.0, 0.1),
    "litter": ("jungle", "litter", None, 0.85, 0.8, 0.0),
    "foliage_b": ("jungle", "foliage_b", None, 1.12, 1.05, 0.0),
}


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    t = np.asarray(t)
    if t.ndim == 2:
        t = t[..., None]
    return np.asarray(a) * (1 - t) + np.asarray(b) * t


def col(*c):
    return np.array(c, np.float32)


def layer(alb, h, s, ao_k=1.0, emit=None):
    """Occlusion from the height goes straight into the colour (0.85 strength, as in the old shaders)."""
    ao = 1.0 - (1.0 - s.cavity(h)) * ao_k * 0.85
    return dict(albedo=np.clip(alb * ao[..., None], 0, 1), emit=np.zeros((S, S), np.float32) if emit is None else emit, normal=s.normal_from_height(h, 1.0))


# ===================================================================== walls and floors

def stucco():
    s = Synth(S, 3.0, 11)
    trowel = s.noise(beta=1.6, fmin=8, aniso=(1.0, 0.45))
    broad = s.noise(beta=2.6, fmin=1, fmax=8)
    fine = s.noise(beta=0.4, fmin=120)
    salt = s.streak(np.clip(s.noise(beta=1.8, fmin=6, aniso=(1, 0.3)) - 1.3, 0, 1), 150)
    a = np.full((S, S, 3), 1.0, np.float32) * col(0.86, 0.845, 0.805)
    a *= (1 + broad * 0.018 + trowel * 0.014 + fine * 0.016)[..., None]
    a = mix(a, a * col(0.86, 0.83, 0.76), np.clip(salt * 1.8, 0, 0.55))
    crack = np.abs(s.noise(beta=2.0, fmin=3))
    a = mix(a, a * 0.78, (1 - smooth(0.0, 0.012, crack)) * smooth(0.4, 1.3, broad) * 0.5)
    return layer(a, trowel * 0.0009 + fine * 0.0002, s, 0.5)


def stripe():
    """The Pavilion: hand-painted blue and white courses, 0.6 m each, chalky from the salt."""
    s = Synth(S, 1.2, 12)
    fine = s.noise(beta=0.6, fmin=60)
    broad = s.noise(beta=2.4, fmin=2)
    brush = s.noise(beta=1.2, fmin=16, aniso=(0.06, 1.0))
    wob = s.noise(beta=2.0, fmin=2, fmax=24) * 0.0022
    y = (s.y + wob) % 1.2
    blue = smooth(-0.0015, 0.0015, y) * (1 - smooth(0.5985, 0.6015, y))
    white = np.ones((S, S, 3), np.float32) * col(0.88, 0.87, 0.835)
    b = np.ones((S, S, 3), np.float32) * col(0.13, 0.335, 0.585)
    b *= (1 + brush * 0.045 + broad * 0.03)[..., None]
    chalk = smooth(1.0, 2.3, s.noise(beta=1.7, fmin=5)) * 0.55
    b = mix(b, col(0.55, 0.65, 0.74), chalk)
    a = mix(white * (1 + broad * 0.015)[..., None], b, blue)
    run = s.streak(np.clip(s.noise(beta=1.5, fmin=9, aniso=(1, 0.25)) - 1.5, 0, 1), 220)
    a = mix(a, a * col(0.8, 0.8, 0.78), np.clip(run * 2, 0, 0.5))
    a *= (1 + fine * 0.02)[..., None]
    joint = np.minimum(np.abs(y - 0.6), np.minimum(y, 1.2 - y))
    a *= (1 - 0.18 * (1 - smooth(0.0, 0.004, joint)))[..., None]
    return layer(a, fine * 0.0002 + brush * 0.0002, s, 0.4)


def labyrinth():
    """The terrace round the Pavilion: a red key-fret maze in cream mosaic, one 4 m panel, mirrored to tile."""
    n = 32
    q = np.zeros((n // 2, n // 2), np.uint8)
    # nested L-shaped walls with offset gates: a quarter of a square labyrinth
    for r in range(1, n // 2, 2):
        q[r, r:] = 1
        q[r:, r] = 1
        gate = r + 2 + (r * 5) % max(2, n // 2 - r - 1)
        if gate < n // 2:
            q[r, gate:gate + 1] = 0
            q[min(r + 1, n // 2 - 1), min(gate + 1, n // 2 - 1)] = 1
        if r % 4 == 1 and r + 4 < n // 2:
            q[r + 3:r + 5, r] = 0
            q[r + 4, max(r - 1, 0):r + 1] = 1
    q[-2:, -2:] = 1
    q[0, :] = 0
    q[:, 0] = 0
    grid = np.block([[q, q[:, ::-1]], [q[::-1], q[::-1, ::-1]]])
    big = cv2.resize(grid * 255, (S, S), interpolation=cv2.INTER_NEAREST).astype(np.float32) / 255
    s = Synth(S, 4.0, 13)
    _, _, _, edge = s.grid(96, 96, gap_m=0.006)
    cid = (np.floor(s.y / 4 * 96) * 97 + np.floor(s.x / 4 * 96)).astype(np.int32)
    jit = s.rand_per_id(cid, 0.86, 1.08)
    cream = np.ones((S, S, 3), np.float32) * col(0.80, 0.755, 0.66)
    red = np.ones((S, S, 3), np.float32) * col(0.555, 0.135, 0.09)
    a = mix(cream, red, big) * jit[..., None]
    miss = s.rand_per_id(cid, 0, 1) > 0.992
    a[miss] = a[miss] * 0.5
    a = mix(col(0.5, 0.46, 0.4) * np.ones((S, S, 3), np.float32), a, smooth(-0.001, 0.003, edge))
    worn = smooth(0.2, 2.2, s.noise(beta=2.2, fmin=2))
    a = mix(a, a.mean(-1, keepdims=True) * col(1.02, 0.98, 0.9), worn * 0.22)
    a *= (1 + s.noise(beta=1.0, fmin=40) * 0.03)[..., None]
    return layer(a, smooth(-0.001, 0.004, edge) * 0.002, s, 0.5)


def rooftile():
    """Glazed Chinese barrel tile, neutral so the tint sets the glaze: turquoise here."""
    s = Synth(S, 1.6, 14)
    px, course = 0.2, 0.32
    u = (s.x % px) / px
    v = (s.y % course) / course
    tube = np.sqrt(np.clip(1 - ((u - 0.5) / 0.31) ** 2, 0, 1))
    pan = np.clip(np.abs(u - 0.5) - 0.31, 0, 1) / 0.19
    h = np.maximum(tube * 0.05, 0.004 * (1 - pan))
    cid = (np.floor(s.y / course) * 9 + np.floor(s.x / px)).astype(np.int32)
    jit = s.rand_per_id(cid, 0.84, 1.13)
    lit = 0.34 + 0.24 * tube + 0.32 * np.exp(-((u - 0.4) / 0.055) ** 2) * (tube > 0)
    lit = np.where(tube > 0, lit, 0.2 + 0.1 * pan)
    lip = smooth(0.0, 0.07, v)
    a = np.ones((S, S, 3), np.float32) * (lit * jit * (0.62 + 0.38 * lip) * (0.88 + 0.16 * v))[..., None]
    grime = smooth(0.8, 2.2, s.noise(beta=2.0, fmin=3))
    a = mix(a, a * col(0.72, 0.7, 0.62), grime * 0.55)
    a *= (1 + s.noise(beta=0.9, fmin=30) * 0.035)[..., None]
    return layer(a, h * 0.4, s, 0.4)


def travertine():
    s = Synth(S, 2.4, 15)
    cid, u, v, edge = s.grid(4, 6, offset_rows=0.5, gap_m=0.008)
    jit = s.rand_per_id(cid, 0.92, 1.05)
    band = s.noise(beta=1.8, fmin=3, aniso=(0.16, 1.0))
    pit = smooth(1.7, 2.5, s.noise(beta=1.0, fmin=50, aniso=(0.45, 1.0)))
    a = np.ones((S, S, 3), np.float32) * col(0.77, 0.72, 0.625)
    a *= (jit * (1 + band * 0.045))[..., None]
    a = mix(a, a * col(0.62, 0.55, 0.46), pit * 0.7)
    a = mix(col(0.46, 0.42, 0.36) * np.ones_like(a), a, smooth(0.0, 0.004, edge))
    wet = smooth(0.9, 2.2, s.noise(beta=2.6, fmin=1))
    a = mix(a, a * 0.82, wet * 0.6)
    return layer(a, smooth(0, 0.006, edge) * 0.004 - pit * 0.002, s, 0.7)


def pooltile():
    s = Synth(S, 2.0, 16)
    _, _, _, edge = s.grid(64, 64, gap_m=0.003)
    cid = (np.floor(s.y / 2 * 64) * 65 + np.floor(s.x / 2 * 64)).astype(np.int32)
    r = s.rand_per_id(cid, 0, 1)
    a = mix(col(0.05, 0.42, 0.53) * np.ones((S, S, 3), np.float32), col(0.16, 0.68, 0.72), r)
    a = np.where((r > 0.94)[..., None], col(0.55, 0.86, 0.84), a)
    a = mix(col(0.5, 0.75, 0.75) * np.ones_like(a), a, smooth(-0.0005, 0.0015, edge))
    # light bent by the ripples onto the bottom
    f1, f2, _ = s.cells(34, 0.95)
    wob = s.noise(beta=2.2, fmin=2, fmax=20)
    ca = np.exp(-np.maximum((f2 - f1) / S * 64 + wob * 0.25, 0) * 1.35)
    a = a * (0.8 + 0.55 * ca)[..., None]
    return layer(a, smooth(0, 0.002, edge) * 0.001, s, 0.3)


def stonewall():
    """Coral-stone rubble masonry, lime joints: the cabanas and the garden walls."""
    s = Synth(S, 2.0, 17)
    wob = (s.noise(beta=2.0, fmin=3, fmax=40) * 9, s.noise(beta=2.0, fmin=3, fmax=40) * 6)
    f1, f2, cid = s.cells(62, 0.85)
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float32)
    d = (f2 - f1)
    d = ndimage.map_coordinates(d, [(yy + wob[1]) % S, (xx + wob[0]) % S], order=1, mode="wrap")
    c2 = cid[((yy + wob[1]) % S).astype(int), ((xx + wob[0]) % S).astype(int)]
    st = smooth(5, 15, d)
    warm = s.rand_per_id(c2, 0, 1)
    val = s.rand_per_id(c2, 0.72, 1.12)
    a = mix(col(0.62, 0.55, 0.44) * np.ones((S, S, 3), np.float32), col(0.56, 0.54, 0.5), warm)
    pits = smooth(0.9, 2.0, s.noise(beta=0.9, fmin=40))
    a = a * (val * (1 + s.noise(beta=1.4, fmin=14) * 0.07))[..., None]
    a = mix(a, a * 0.55, pits * 0.55)
    lime = col(0.72, 0.68, 0.6) * (1 + s.noise(beta=1.0, fmin=30) * 0.05)[..., None]
    a = mix(lime, a, st)
    h = st * 0.03 * (0.7 + 0.3 * val) - pits * 0.004
    a = mix(a, a * col(0.62, 0.68, 0.5), smooth(1.1, 2.4, s.noise(beta=2.4, fmin=2)) * 0.5)
    return layer(a, h, s, 0.9)


# ===================================================================== ground

def sand():
    s = Synth(S, 4.0, 18)
    warp = s.noise(beta=2.4, fmin=1, fmax=10)
    rip = np.sin((s.y * 2 * math.pi / 4 * 22) + warp * 1.6 + np.sin(s.x * 2 * math.pi / 4 * 2) * 1.2)
    fade = smooth(-0.5, 1.4, s.noise(beta=2.6, fmin=1, fmax=6))
    grain = s.noise(beta=0.15, fmin=150)
    a = np.ones((S, S, 3), np.float32) * col(0.835, 0.755, 0.615)
    a *= (1 + rip * 0.022 * fade + grain * 0.035 + s.noise(beta=2.0, fmin=3) * 0.025)[..., None]
    rng = np.random.default_rng(5)
    im = Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8))
    d = ImageDraw.Draw(im)
    for _ in range(150):
        x, y, r = rng.uniform(0, S), rng.uniform(0, S), rng.uniform(1, 3.4)
        c = [(236, 226, 208), (196, 150, 122), (150, 128, 104), (120, 104, 84)][rng.integers(4)]
        d.ellipse([x - r, y - r * 0.7, x + r, y + r * 0.7], fill=c)
    for _ in range(26):
        x, y, a0 = rng.uniform(0, S), rng.uniform(0, S), rng.uniform(0, 6.28)
        L = rng.uniform(8, 26)
        d.line([(x, y), (x + math.cos(a0) * L, y + math.sin(a0) * L)], fill=(112, 88, 62), width=2)
    a = np.asarray(im, np.float32) / 255
    return layer(a, rip * 0.004 * fade + grain * 0.0004, s, 0.6)


def lawn(src):
    """Clipped island turf: the scanned grass regreened, mown finer, no bald patches."""
    s = Synth(S, 3.0, 19)
    blade = s.noise(beta=0.5, fmin=90, aniso=(1.0, 0.35))
    patch = s.noise(beta=2.3, fmin=2)
    a = mix(col(0.225, 0.325, 0.12) * np.ones((S, S, 3), np.float32), col(0.385, 0.455, 0.195), smooth(-1.6, 1.8, patch))
    a *= (1 + blade * 0.16)[..., None]
    lum = src.mean(-1, keepdims=True)
    a = a * (0.72 + 0.28 * lum / max(float(lum.mean()), 1e-3))
    dry = smooth(1.5, 2.6, s.noise(beta=1.8, fmin=5))
    a = mix(a, col(0.52, 0.49, 0.24), dry * 0.45)
    return layer(a, blade * 0.002, s, 0.7)


def gravel():
    """Headland ground: ochre grit between chips of granite, dry weeds in it."""
    s = Synth(S, 3.0, 20)
    f1, f2, cid = s.cells(1500, 1.0)
    chip = smooth(0.8, 3.5, f2 - f1) * (s.rand_per_id(cid, 0, 1) > 0.45)
    val = s.rand_per_id(cid, 0.7, 1.15)
    soil = col(0.53, 0.41, 0.28) * (1 + s.noise(beta=1.6, fmin=4) * 0.09 + s.noise(beta=0.4, fmin=100) * 0.06)[..., None]
    stone = mix(col(0.6, 0.55, 0.47) * np.ones((S, S, 3), np.float32), col(0.5, 0.48, 0.45), s.rand_per_id(cid, 0, 1)) * val[..., None]
    a = mix(soil, stone, chip)
    weed = smooth(1.2, 2.2, s.noise(beta=2.2, fmin=3)) * smooth(-0.4, 0.8, s.noise(beta=0.6, fmin=70))
    a = mix(a, col(0.36, 0.38, 0.16), weed * 0.8)
    return layer(a, chip * 0.012 * val, s, 1.0)


def granite():
    """Hainan's shore boulders: warm grey granite, speckled, black where rain runs down."""
    s = Synth(S, 4.0, 21)
    broad = s.noise(beta=2.4, fmin=1)
    a = mix(col(0.60, 0.53, 0.44) * np.ones((S, S, 3), np.float32), col(0.68, 0.64, 0.57), smooth(-1.4, 1.4, broad))
    sp = s.noise(beta=0.2, fmin=110)
    a *= (1 + sp * 0.09)[..., None]
    a = mix(a, a * 0.45, smooth(1.7, 2.3, s.noise(beta=0.5, fmin=70)) * 0.8)
    run = s.streak(np.clip(s.noise(beta=1.9, fmin=3, aniso=(1.0, 0.35)) - 0.55, 0, 2), 330)
    a = mix(a, col(0.17, 0.16, 0.145), np.clip(run * 1.5, 0, 0.72))
    lich = smooth(1.4, 2.0, s.noise(beta=1.5, fmin=9))
    a = mix(a, col(0.72, 0.6, 0.28), lich * 0.45)
    crack = np.abs(s.noise(beta=2.2, fmin=1, fmax=60))
    a = mix(a, a * 0.4, (1 - smooth(0.0, 0.022, crack)) * 0.7)
    return layer(a, broad * 0.01 + sp * 0.001 - (1 - smooth(0, 0.03, crack)) * 0.012, s, 0.8)


def linen():
    """Clean woven cloth for cushions, parasols and sheets, neutral so the tint colours it."""
    s = Synth(S, 1.0, 23)
    n = 256
    warp = 0.5 + 0.5 * np.sin(s.x * 2 * math.pi * n)
    weft = 0.5 + 0.5 * np.sin(s.y * 2 * math.pi * n)
    over = (np.floor(s.x * n) + np.floor(s.y * n)) % 2
    w = np.where(over > 0.5, warp, weft)
    slub = s.noise(beta=1.0, fmin=24, aniso=(0.06, 1.0)) + s.noise(beta=1.0, fmin=24, aniso=(1.0, 0.06))
    fold = s.noise(beta=3.0, fmin=1, fmax=6)
    v = 0.66 * (0.93 + 0.1 * w + slub * 0.012 + fold * 0.022)
    return layer(np.ones((S, S, 3), np.float32) * v[..., None], fold * 0.004, s, 0.4)


def darkwood():
    """Oiled mahogany: long straight grain, a few darker heart lines."""
    s = Synth(S, 1.0, 24)
    fine = s.noise(beta=1.1, fmin=20, aniso=(0.025, 1.0))
    broad = s.noise(beta=2.2, fmin=2, aniso=(0.05, 1.0))
    pore = smooth(1.3, 2.4, s.noise(beta=0.4, fmin=90, aniso=(0.05, 1.0)))
    a = mix(col(0.40, 0.235, 0.145) * np.ones((S, S, 3), np.float32), col(0.53, 0.335, 0.21), smooth(-1.8, 1.8, broad))
    a *= (1 + fine * 0.055)[..., None]
    a = mix(a, a * 0.62, pore * 0.6)
    return layer(a, fine * 0.0003, s, 0.4)


def hedge():
    s = Synth(S, 1.0, 22)
    im = np.zeros((S, S, 3), np.uint8)
    im[:] = (14, 26, 9)
    rng = np.random.default_rng(3)
    for k in range(5200):
        t = k / 5200
        x, y, a = rng.uniform(0, S), rng.uniform(0, S), rng.uniform(0, 6.28)
        L, w = rng.uniform(13, 24), rng.uniform(6, 10)
        b = 0.35 + 0.75 * t + rng.uniform(-0.12, 0.12)
        c = (np.array([62, 98, 34]) * b + rng.uniform(-6, 6, 3)).clip(0, 255)
        if rng.random() < 0.05:
            c = np.array([134, 146, 58]) * b
        for ox in (-S, 0, S):
            for oy in (-S, 0, S):
                if -30 < x + ox < S + 30 and -30 < y + oy < S + 30:
                    cv2.ellipse(im, (int(x + ox), int(y + oy)), (int(L / 2), int(w / 2)), math.degrees(a), 0, 360, tuple(int(v) for v in c), -1, cv2.LINE_AA)
                    e = (int(x + ox + math.cos(a) * L / 2), int(y + oy + math.sin(a) * L / 2))
                    cv2.line(im, (int(x + ox - math.cos(a) * L / 2), int(y + oy - math.sin(a) * L / 2)), e, tuple(int(min(255, v * 1.25)) for v in c), 1, cv2.LINE_AA)
    return dict(albedo=im.astype(np.float32) / 255, emit=np.zeros((S, S), np.float32))


# ===================================================================== leaves

SS = 2


class Leaves:
    def __init__(self, seed):
        n = S * SS
        self.c = np.zeros((n, n, 3), np.uint8)
        self.c[:] = (52, 78, 30)
        self.a = np.zeros((n, n), np.uint8)
        self.r = np.random.default_rng(seed)
        self.rects = {}

    def rect(self, name, x0, y0, x1, y1):
        self.rects[name] = [x0 / S, y0 / S, x1 / S, y1 / S]

    def poly(self, pts, c, alpha=255):
        p = np.round(np.asarray(pts) * SS * 16).astype(np.int32)
        cc = tuple(int(np.clip(v, 0, 255)) for v in c)
        cv2.fillPoly(self.c, [p], cc, cv2.LINE_AA, 4)
        cv2.fillPoly(self.a, [p], alpha, cv2.LINE_AA, 4)

    def line(self, pts, w, c):
        p = np.round(np.asarray(pts) * SS * 16).astype(np.int32)
        cc = tuple(int(np.clip(v, 0, 255)) for v in c)
        cv2.polylines(self.c, [p], False, cc, max(1, int(round(w * SS))), cv2.LINE_AA, 4)
        cv2.polylines(self.a, [p], False, 255, max(1, int(round(w * SS))), cv2.LINE_AA, 4)

    def leaf(self, base, ang, L, W, c, shape="ovate", droop=0.0, vein=True, jit=0.12):
        r = self.r
        t = np.linspace(0, 1, 18)
        if shape == "lance":
            w = np.sin(np.pi * t ** 0.62) ** 0.9 * (1 - t ** 5)
        elif shape == "round":
            w = np.sin(np.pi * (0.06 + 0.94 * t)) ** 0.5
        elif shape == "blade":
            w = np.minimum(1, t * 7 + 0.35) * (1 - t) ** 0.7
        else:
            w = np.sin(np.pi * t ** 0.8) ** 0.85 * (1 - t ** 6)
        w = w * W * 0.5
        d = np.array([math.cos(ang), math.sin(ang)])
        sp = np.asarray(base) + np.outer(t * L, d) + np.outer(droop * L * t * t, [0, 1])
        tg = np.gradient(sp, axis=0)
        tg /= np.linalg.norm(tg, axis=1, keepdims=True) + 1e-9
        sd = np.stack([-tg[:, 1], tg[:, 0]], 1)
        cc = np.array(c, np.float32) * (1 + r.uniform(-jit, jit, 3) * [1, 0.7, 1]) * r.uniform(0.84, 1.14)
        # two halves: the one turned from the light a shade darker
        self.poly(np.concatenate([sp + sd * w[:, None], sp[::-1]]), cc * 1.07)
        self.poly(np.concatenate([sp - sd * w[:, None], sp[::-1]]), cc * 0.84)
        if vein:
            self.line(sp[:-2], max(0.5, W * 0.045), cc * 1.3 + 14)

    def finish(self):
        c = cv2.resize(self.c, (S, S), interpolation=cv2.INTER_AREA).astype(np.float32) / 255
        a = cv2.resize(self.a, (S, S), interpolation=cv2.INTER_AREA).astype(np.float32) / 255
        cover = a > 0.5
        m = cover.astype(np.float32)
        rgb = c.copy()
        for _ in range(28):
            sm = cv2.blur(rgb * m[..., None], (3, 3))
            w = cv2.blur(m, (3, 3))
            g = (m == 0) & (w > 1e-4)
            rgb[g] = sm[g] / w[g][:, None]
            m[g] = 1
        rgb[m == 0] = rgb[cover].mean(0)
        syn = Synth(S, 1.0, 5)
        rgb = np.clip(rgb * (1 + syn.noise(beta=1.2, fmin=60) * 0.05 + syn.noise(beta=2.2, fmin=5) * 0.07)[..., None], 0, 1)
        return dict(albedo=rgb, emit=a, rects=self.rects)


def foliage_a():
    cv = Leaves(41)
    r = cv.r
    # a coconut frond, 1024 x 352: the midrib arches, leaflets hang off both sides
    cv.rect("palm", 0, 0, 1024, 352)
    t = np.linspace(0, 1, 74)
    rib = np.stack([6 + t * 1000, 150 - 62 * np.sin(t * 2.2) + 96 * t * t], 1)
    for i in range(5, 73):
        p = rib[i]
        d = rib[min(i + 1, 73)] - rib[i - 1]
        a0 = math.atan2(d[1], d[0])
        k = i / 73
        L = (196 * math.sin(math.pi * k ** 0.62) ** 0.75 + 16) * r.uniform(0.86, 1.06)
        for side in (-1, 1):
            if r.random() < 0.05:
                continue
            a = a0 + side * r.uniform(0.86, 1.12) * (1 - 0.42 * k)
            c = (104, 132, 44) if r.random() < 0.32 else (74, 106, 34)
            if side < 0:
                c = tuple(v * 1.1 for v in c)
            if r.random() < 0.06:
                c = (166, 142, 70)
            cv.leaf(p, a, L * (0.72 if side < 0 else 1.0), 12.5, c, "lance", droop=r.uniform(0.16, 0.42) if side > 0 else r.uniform(0.34, 0.6))
    cv.line(rib, 7, (150, 150, 74))
    cv.line(rib + [0, -1.5], 2.5, (196, 188, 110))
    # bougainvillea, 512 x 384: papery magenta bracts on arching twigs
    cv.rect("bougain", 0, 352, 512, 736)
    for k in range(15):
        a = -math.pi / 2 + (k - 7) * 0.2 + r.uniform(-0.08, 0.08)
        L = r.uniform(190, 330)
        root = np.array([256 + (k - 7) * 6, 730.0])
        d = np.array([math.cos(a), math.sin(a)])
        pts = [root + d * L * u + [0, 0.22 * L * u * u] for u in np.linspace(0, 1, 9)]
        cv.line(pts, 1.6, (92, 66, 42))
        for j in range(17):
            u = 0.22 + 0.78 * j / 16
            p = root + d * L * u + [0, 0.22 * L * u * u] + r.normal(0, 9, 2)
            if r.random() < 0.3:
                cv.leaf(p, r.uniform(0, 6.28), r.uniform(20, 30), 13, (78, 116, 40))
            for b in range(3):
                c = [(214, 36, 122), (232, 60, 146), (190, 22, 104), (238, 96, 164)][r.integers(4)]
                cv.leaf(p, b * 2.09 + r.uniform(0, 2), r.uniform(15, 23), 14, c, "round", vein=False, jit=0.06)
    # sea grape / frangipani: big round leathery leaves, 512 x 384
    cv.rect("broad", 512, 352, 1024, 736)
    for k in range(15):
        a = -math.pi / 2 + (k - 7) * 0.21 + r.uniform(-0.1, 0.1)
        L = r.uniform(170, 310)
        root = np.array([768 + (k - 7) * 5, 730.0])
        d = np.array([math.cos(a), math.sin(a)])
        cv.line([root + d * L * u for u in np.linspace(0, 1, 6)], 2.4, (110, 90, 62))
        for j in range(8):
            u = 0.3 + 0.7 * j / 7
            p = root + d * L * u
            c = [(58, 98, 38), (84, 124, 46), (44, 80, 32), (118, 146, 60)][r.integers(4)]
            if r.random() < 0.05:
                c = (176, 92, 46)
            cv.leaf(p, a + (1 if j % 2 else -1) * r.uniform(0.4, 1.3), r.uniform(50, 74), r.uniform(34, 46), c, "round")
    # banana leaf lying on its side, 512 x 288
    cv.a[int(733 * SS):int(752 * SS)] = 0  # a clear strip: mip levels mustn't pull flowers onto these leaves
    cv.rect("banana", 0, 756, 512, 1024)
    t = np.linspace(0, 1, 60)
    sp = np.stack([8 + t * 494, 880 - 40 * np.sin(t * 2.6) + 30 * t * t], 1)
    w = np.minimum(1, t * 6) ** 0.6 * np.sin(np.pi * (0.1 + 0.9 * t)) ** 0.4 * 104
    for i in range(3, 59):
        for sd in (-1, 1):
            if r.random() < 0.07:
                continue
            g = r.uniform(0.82, 1.12)
            p0, p1 = sp[i], sp[min(i + 1, 59)]
            lean = 14
            q = [p0, p1, p1 + [lean, sd * w[i] * r.uniform(0.92, 1.0)], p0 + [lean, sd * w[i] * r.uniform(0.92, 1.0)]]
            cv.poly(q, np.array((86, 128, 40) if sd < 0 else (66, 104, 32)) * g)
    cv.line(sp, 7, (170, 176, 96))
    # Chinese lattice panel in dark teak, 256 x 288
    cv.rect("lattice", 512, 736, 768, 1024)
    wood, hi = (74, 44, 26), (112, 72, 44)

    def bar(x0, y0, x1, y1, wd):
        cv.line([(x0, y0), (x1, y1)], wd, wood)
        cv.line([(x0 - 1, y0 - 1), (x1 - 1, y1 - 1)], wd * 0.3, hi)
    for x in (518, 762):
        bar(x, 738, x, 1022, 11)
    for y in (742, 1018):
        bar(514, y, 766, y, 11)
    for i in range(1, 6):
        bar(518 + i * 40.7, 742, 518 + i * 40.7, 1018, 5)
    for i in range(1, 7):
        bar(518, 742 + i * 39.4, 762, 742 + i * 39.4, 5)
    cv.a[int(820 * SS):int(940 * SS), int(585 * SS):int(695 * SS)] = 0
    for (x0, y0, x1, y1) in ((585, 820, 695, 820), (695, 820, 695, 940), (695, 940, 585, 940), (585, 940, 585, 820),
                             (585, 880, 640, 820), (640, 820, 695, 880), (695, 880, 640, 940), (640, 940, 585, 880)):
        bar(x0, y0, x1, y1, 6)
    # agave, 256 x 288
    cv.rect("agave", 768, 736, 1024, 1024)
    for k in range(17):
        a = -math.pi / 2 + (k - 8) * 0.19
        cv.leaf(np.array([896.0 + (k - 8) * 2, 1020.0]), a, r.uniform(150, 262) * (1 - 0.02 * abs(k - 8)), 26,
                (112, 142, 104) if k % 2 else (88, 122, 88), "blade", droop=0.05 * abs(k - 8) / 8)
    return cv.finish()


# ===================================================================== the island atlas

class Atlas:
    def __init__(self):
        self.im = Image.new("RGB", (S * 2, S * 2), (96, 90, 82))
        self.e = Image.new("L", (S * 2, S * 2), 0)
        self.d = ImageDraw.Draw(self.im)
        self.de = ImageDraw.Draw(self.e)
        self.rects = {}
        self.r = np.random.default_rng(77)

    def rect(self, name, x0, y0, x1, y1, c=None, e=0):
        self.rects[name] = [x0 / S, y0 / S, x1 / S, y1 / S]
        if c is not None:
            self.box(x0, y0, x1, y1, c, e)
        return x0, y0, x1, y1

    def box(self, x0, y0, x1, y1, c, e=None):
        q = [x0 * 2, y0 * 2, x1 * 2 - 1, y1 * 2 - 1]
        self.d.rectangle(q, fill=tuple(int(v) for v in c))
        if e is not None:
            self.de.rectangle(q, fill=int(e))

    def ell(self, x, y, rx, ry, c, e=None, w=0):
        q = [(x - rx) * 2, (y - ry) * 2, (x + rx) * 2, (y + ry) * 2]
        if w:
            self.d.ellipse(q, outline=tuple(int(v) for v in c), width=int(w * 2))
        else:
            self.d.ellipse(q, fill=tuple(int(v) for v in c))
        if e is not None:
            self.de.ellipse(q, fill=int(e))

    def line(self, pts, c, w):
        self.d.line([(x * 2, y * 2) for x, y in pts], fill=tuple(int(v) for v in c), width=max(1, int(w * 2)), joint="curve")

    def text(self, xy, t, size, c, font=SERIF, anchor="mm", e=None):
        f = ImageFont.truetype(font, size * 2, index=3 if "Serif" in font else 0)
        self.d.text((xy[0] * 2, xy[1] * 2), t, font=f, fill=tuple(int(v) for v in c), anchor=anchor)
        if e is not None:
            self.de.text((xy[0] * 2, xy[1] * 2), t, font=f, fill=int(e), anchor=anchor)

    def finish(self):
        a = np.asarray(self.im.resize((S, S), Image.LANCZOS), np.float32) / 255
        e = np.asarray(self.e.resize((S, S), Image.LANCZOS), np.float32) / 255
        s = Synth(S, 1.0, 9)
        a = np.clip(a * (1 + s.noise(beta=1.4, fmin=12) * 0.03)[..., None], 0, 1)
        return dict(albedo=a, emit=e, rects=self.rects)


def cctv(at, x, y, w, h, cam, label, scene):
    """One tile of the surveillance wall: a grey-green view of the island, time-stamped, nobody in it."""
    at.box(x, y, x + w, y + h, (24, 34, 32), 210)
    hz = y + h * 0.42
    at.box(x, y, x + w, hz, (96, 118, 112), 235)
    at.box(x, hz, x + w, y + h, (58, 74, 66), 210)
    L = lambda v: (v * 0.86, v, v * 0.93)  # noqa: E731
    if scene == "dock":
        at.box(x, hz, x + w, y + h, L(70))
        at.d.polygon([((x + w * u) * 2, (y + h * v) * 2) for u, v in ((0.42, 0.42), (0.58, 0.42), (0.9, 1), (0.1, 1))], fill=tuple(int(c) for c in L(142)))
        at.d.polygon([((x + w * u) * 2, (y + h * v) * 2) for u, v in ((0.66, 0.56), (0.92, 0.6), (0.86, 0.7), (0.68, 0.68))], fill=tuple(int(c) for c in L(205)))
    elif scene == "gate":
        for k in range(5):
            px = x + w * (0.1 + 0.2 * k)
            at.box(px, y + h * 0.2, px + 3, hz + 8, L(52))
            at.ell(px + 1, y + h * 0.18, 9, 5, L(44))
        at.d.polygon([((x + w * u) * 2, (y + h * v) * 2) for u, v in ((0.45, 0.42), (0.55, 0.42), (0.8, 1), (0.2, 1))], fill=tuple(int(c) for c in L(126)))
    elif scene == "pool":
        at.d.polygon([((x + w * u) * 2, (y + h * v) * 2) for u, v in ((0.25, 0.5), (0.75, 0.5), (0.95, 0.95), (0.05, 0.95))], fill=tuple(int(c) for c in L(168)))
        at.box(x + w * 0.1, y + h * 0.2, x + w * 0.9, hz, L(150))
    elif scene == "hall":
        at.box(x, y, x + w, y + h, L(66), 190)
        for k in range(4):
            q = 0.08 + 0.1 * k
            at.d.rectangle([(x + w * q) * 2, (y + h * q) * 2, (x + w * (1 - q)) * 2, (y + h * (1 - q * 0.6)) * 2], outline=tuple(int(c) for c in L(98 + 20 * k)), width=2)
        at.box(x + w * 0.44, y + h * 0.42, x + w * 0.56, y + h * 0.72, L(176))
    elif scene == "room":
        at.box(x, y, x + w, y + h, L(78), 190)
        at.d.polygon([((x + w * u) * 2, (y + h * v) * 2) for u, v in ((0.2, 0.5), (0.7, 0.45), (0.9, 0.8), (0.3, 0.92))], fill=tuple(int(c) for c in L(180)))
        at.box(x + w * 0.1, y + h * 0.15, x + w * 0.3, y + h * 0.45, L(150))
    else:
        at.box(x, y, x + w, y + h, (18, 22, 24), 60)
        at.text((x + w / 2, y + h / 2), "NO SIGNAL", 9, (160, 176, 170), SANS, e=200)
    for k in range(0, int(h), 3):
        at.line([(x, y + k), (x + w, y + k)], (30, 40, 38), 0.4)
    at.text((x + 4, y + 7), cam, 7, (230, 240, 232), SANS, "lm", e=255)
    at.text((x + w - 4, y + h - 7), label, 6, (230, 240, 232), SANS, "rm", e=255)


def atlas():
    at = Atlas()
    r = at.r
    # ---- the monitor wall, 512 x 256: six feeds
    at.rect("cctv", 0, 0, 512, 256, (12, 13, 14), 0)
    feeds = [("CAM 01", "DOCK", "dock"), ("CAM 04", "DRIVE", "gate"), ("CAM 07", "POOL", "pool"),
             ("CAM 11", "WEST HALL", "hall"), ("CAM 14", "GUEST 3", "room"), ("CAM 19", "PAVILION", "none")]
    for i, (c, l, sc) in enumerate(feeds):
        cctv(at, 6 + (i % 3) * 169, 6 + (i // 3) * 124, 162, 118, c, l + " 03:14:0%d" % i, sc)
    # ---- the ledger board, 512 x 256: photographs with the faces cut out, string, a map
    at.rect("board", 512, 0, 1024, 256, (150, 112, 70), 0)
    for _ in range(900):
        x, y = r.uniform(514, 1022), r.uniform(2, 254)
        at.ell(x, y, 1, 1, (128 + r.uniform(-20, 30), 92, 56))
    pins = []
    for k in range(13):
        x, y = 528 + (k % 7) * 70 + r.uniform(-8, 8), 14 + (k // 7) * 128 + r.uniform(0, 40)
        w, h = 46, 58
        at.box(x, y, x + w, y + h, (226, 222, 210))
        at.box(x + 4, y + 4, x + w - 4, y + h - 13, (92, 98, 104))
        at.ell(x + w / 2, y + 23, 9, 11, (24, 24, 26))
        at.box(x + 8, y + 35, x + w - 8, y + h - 13, (52, 56, 64))
        at.box(x + 6, y + h - 10, x + w - 6, y + h - 5, (26, 24, 24))
        pins.append((x + w / 2, y + 3))
    at.box(760, 90, 868, 168, (196, 206, 200))
    at.d.polygon([(v[0] * 2, v[1] * 2) for v in ((778, 130), (800, 104), (836, 106), (856, 128), (838, 152), (800, 156))], fill=(150, 166, 120))
    pins.append((814, 128))
    for a, b in zip(pins, pins[3:] + pins[:3]):
        at.line([a, b], (176, 18, 16), 1.2)
    for p in pins:
        at.ell(p[0], p[1], 3, 3, (206, 26, 20))
    # ---- the name board: 深水
    at.rect("sign_name", 0, 256, 512, 384, (22, 58, 86), 0)
    at.box(8, 264, 504, 376, (232, 226, 208))
    at.box(12, 268, 500, 372, (20, 62, 94))
    at.text((150, 318), "深水", 82, (226, 178, 74))
    at.text((364, 304), "DEEP WATER", 34, (236, 230, 212))
    at.text((364, 344), "私人島嶼 PRIVATE ISLAND", 16, (210, 204, 186), SANS)
    # ---- signs
    at.rect("sign_nolanding", 512, 256, 768, 384, (232, 228, 214))
    at.box(520, 264, 760, 376, (178, 24, 20))
    at.box(526, 270, 754, 370, (236, 232, 220))
    at.text((640, 300), "禁止登岸", 40, (178, 24, 20), SANS)
    at.text((640, 345), "NO LANDING", 26, (24, 24, 24), SANS)
    at.rect("sign_nophones", 768, 256, 1024, 384, (24, 26, 30))
    at.text((896, 298), "禁止攝影", 36, (226, 180, 80), SANS)
    at.text((896, 344), "NO PHONES. NO CAMERAS.", 15, (236, 232, 220), SANS)
    at.rect("sign_fuel", 256, 384, 512, 448, (222, 172, 30))
    at.text((384, 406), "易燃 嚴禁煙火", 25, (24, 20, 18), SANS)
    at.text((384, 433), "MARINE DIESEL", 14, (24, 20, 18), SANS)
    # ---- hazard stripes
    at.rect("hazard", 768, 384, 1024, 416, (218, 170, 26))
    for k in range(-2, 18):
        x = 768 + k * 17
        at.d.polygon([(x * 2, 416 * 2), ((x + 9) * 2, 416 * 2), ((x + 25) * 2, 384 * 2), ((x + 16) * 2, 384 * 2)], fill=(24, 22, 20))
    at.rect("boat_name", 512, 384, 768, 448, (240, 240, 238))
    at.text((640, 415), "浪子 LANG ZI", 32, (18, 40, 74))
    at.rect("keys", 768, 416, 1024, 448, (238, 234, 222))
    for k in range(36):
        x = 768 + k * 7.12
        at.line([(x, 416), (x, 448)], (120, 116, 108), 0.6)
        if k % 7 not in (2, 6):
            at.box(x + 4.8, 416, x + 9.2, 436, (18, 16, 16))
    # ---- paintings: a wave in ink, an empty beach at night, the house portrait with no face
    at.rect("art_wave", 0, 448, 256, 608, (226, 216, 194))
    for k in range(26):
        y0 = 590 - k * 5
        pts = [(x, y0 - 34 * math.exp(-((x - 168) / 50.0) ** 2) * (k / 13) + 6 * math.sin(x / 13 + k * 0.7)) for x in range(6, 252, 6)]
        g = 40 + k * 6
        at.line(pts, (g, g + 14, g + 30), 2.2 - k * 0.06)
    at.box(224, 460, 244, 480, (176, 22, 18))
    at.text((234, 470), "潮", 14, (236, 226, 204))
    at.rect("sign_staff", 0, 384, 256, 448, (236, 232, 220))
    at.text((128, 406), "員工專用", 26, (178, 24, 20), SANS)
    at.text((128, 433), "STAFF ONLY", 14, (30, 30, 30), SANS)
    at.rect("art_night", 256, 448, 512, 608, (16, 26, 44))
    for k in range(80):
        y = 448 + k
        at.line([(256, y), (512, y)], (16 + k * 0.5, 26 + k * 0.7, 46 + k * 0.9), 1)
    at.ell(420, 486, 15, 15, (232, 222, 186))
    for k in range(50):
        y = 530 + k * 1.5
        w = r.uniform(6, 40) * (0.4 + k / 50)
        at.line([(420 - w, y), (420 + w, y)], (150, 146, 128), 1.0)
    at.d.polygon([(v[0] * 2, v[1] * 2) for v in ((256, 608), (256, 560), (330, 572), (512, 600), (512, 608))], fill=(8, 12, 18))
    at.rect("art_portrait", 512, 448, 640, 608, (54, 34, 24))
    at.box(516, 452, 636, 604, (30, 20, 18))
    at.ell(576, 508, 21, 27, (142, 108, 84))
    at.d.polygon([(v[0] * 2, v[1] * 2) for v in ((530, 604), (544, 556), (576, 542), (608, 556), (622, 604))], fill=(18, 18, 24))
    at.d.polygon([(v[0] * 2, v[1] * 2) for v in ((566, 546), (586, 546), (578, 590))], fill=(222, 216, 204))
    at.box(548, 498, 604, 512, (10, 8, 8))
    # ---- shelves: books, bottles
    at.rect("books", 640, 448, 832, 512, (40, 26, 18))
    x = 642
    while x < 829:
        w = r.uniform(5, 11)
        c = [(108, 26, 22), (28, 52, 74), (150, 118, 60), (40, 66, 44), (196, 186, 162), (64, 40, 30), (24, 24, 28)][r.integers(7)]
        h = r.uniform(44, 60)
        at.box(x, 512 - h, min(x + w - 0.8, 830), 512, c)
        at.box(x + 1, 512 - h * 0.8, min(x + w - 1.8, 830), 512 - h * 0.72, (206, 170, 84))
        x += w
    at.rect("bottles", 832, 448, 1024, 512, (30, 20, 16))
    for k in range(15):
        x = 836 + k * 12.5
        c = [(24, 60, 34), (140, 84, 26), (216, 220, 216), (66, 26, 16), (196, 150, 60)][k * 7 % 5]
        at.box(x, 474, x + 9, 512, c)
        at.box(x + 3, 456, x + 6, 476, c)
        at.box(x + 0.5, 486, x + 8.5, 500, (232, 224, 200))
    # ---- server rack
    at.rect("rack", 640, 512, 768, 768, (16, 17, 20), 0)
    for k in range(16):
        y = 518 + k * 15.4
        at.box(646, y, 762, y + 12.5, (32, 34, 38))
        for j in range(26):
            at.box(652 + j * 3, y + 3, 653.4 + j * 3, y + 9.5, (12, 12, 14))
        for j in range(5):
            on = r.random() < 0.75
            at.box(738 + j * 4.4, y + 5, 740.4 + j * 4.4, y + 7.6, [(60, 255, 110), (70, 170, 255), (255, 160, 40)][r.integers(3)] if on else (30, 30, 30), 255 if on else 0)
    # ---- passports and phones in evidence bags
    at.rect("passports", 768, 512, 896, 640, (62, 52, 42))
    for _ in range(26):
        x, y, a = r.uniform(780, 872), r.uniform(524, 622), r.uniform(-0.8, 0.8)
        c = [(104, 20, 26), (22, 36, 78), (20, 62, 44), (40, 30, 28)][r.integers(4)]
        q = [(x + (u * math.cos(a) - v * math.sin(a)), y + (u * math.sin(a) + v * math.cos(a))) for u, v in ((-11, -15), (11, -15), (11, 15), (-11, 15))]
        at.d.polygon([(p[0] * 2, p[1] * 2) for p in q], fill=c)
        at.ell(x, y - 2, 4, 4, (208, 172, 86), w=1)
    at.rect("phones", 896, 512, 1024, 640, (44, 44, 48))
    for _ in range(24):
        x, y, a = r.uniform(908, 1012), r.uniform(526, 626), r.uniform(-1.4, 1.4)
        for s_, c in ((1.0, (18, 18, 20)), (0.84, [(36, 42, 52), (14, 14, 16), (58, 66, 80)][r.integers(3)])):
            q = [(x + s_ * (u * math.cos(a) - v * math.sin(a)), y + s_ * (u * math.sin(a) + v * math.cos(a))) for u, v in ((-8, -16), (8, -16), (8, 16), (-8, 16))]
            at.d.polygon([(p[0] * 2, p[1] * 2) for p in q], fill=c)
    # ---- cash, mahjong, DJ desk, laptop
    at.rect("cash", 768, 640, 896, 704, (128, 40, 40))
    for i in range(4):
        for j in range(4):
            x, y = 770 + i * 32, 641 + j * 16
            at.box(x, y, x + 30, y + 14, (188, 74, 80))
            at.box(x + 11, y, x + 19, y + 14, (232, 226, 210))
    at.rect("mahjong", 896, 640, 1024, 704, (22, 84, 54))
    for i in range(9):
        for j in range(3):
            x, y = 900 + i * 13.6, 644 + j * 20
            at.box(x, y, x + 11.6, y + 17, (238, 234, 216))
            at.text((x + 5.8, y + 8), "東南西北中發白萬九"[(i * 5 + j) % 9], 10, [(178, 22, 18), (20, 90, 40), (20, 40, 110)][(i + j) % 3], SANS)
    at.rect("deck", 768, 704, 1024, 768, (18, 18, 20))
    for x in (806, 986):
        at.ell(x, 736, 27, 27, (42, 42, 46))
        at.ell(x, 736, 22, 22, (12, 12, 13))
        at.ell(x, 736, 7, 7, (196, 40, 90), 120)
    for i in range(5):
        at.box(850 + i * 20, 712, 853 + i * 20, 758, (60, 60, 66))
        at.box(847 + i * 20, 724 + (i * 13) % 22, 856 + i * 20, 730 + (i * 13) % 22, (210, 210, 214))
        at.box(860 + i * 18, 709, 864 + i * 18, 713, [(60, 255, 110), (255, 60, 70), (80, 160, 255)][i % 3], 255)
    # ---- the sundial, 256 x 256
    at.rect("dial", 0, 608, 256, 864, (196, 184, 158))
    at.ell(128, 736, 126, 126, (176, 152, 110))
    at.ell(128, 736, 116, 116, (214, 202, 176))
    at.ell(128, 736, 84, 84, (150, 60, 40), w=2)
    at.ell(128, 736, 40, 40, (176, 134, 60))
    at.ell(128, 736, 34, 34, (206, 192, 164))
    for k, ch in enumerate("子丑寅卯辰巳午未申酉戌亥"):
        a = k / 12 * 2 * math.pi - math.pi / 2
        at.text((128 + math.cos(a) * 100, 736 + math.sin(a) * 100), ch, 22, (92, 34, 24))
        at.line([(128 + math.cos(a + 0.26) * 84, 736 + math.sin(a + 0.26) * 84), (128 + math.cos(a + 0.26) * 114, 736 + math.sin(a + 0.26) * 114)], (150, 60, 40), 1.4)
        at.line([(128 + math.cos(a) * 42, 736 + math.sin(a) * 42), (128 + math.cos(a) * 80, 736 + math.sin(a) * 80)], (176, 134, 60), 1.4)
    # ---- the door that isn't: painted on the Pavilion's seaward face, 128 x 256
    at.rect("false_door", 256, 608, 384, 864, (214, 208, 192))
    at.box(264, 660, 376, 864, (88, 52, 30))
    at.d.pieslice([264 * 2, 612 * 2, 376 * 2, 712 * 2], 180, 360, fill=(88, 52, 30))
    at.line([(320, 616), (320, 864)], (44, 24, 14), 2)
    for y in (690, 750, 810):
        for x in (270, 326):
            at.box(x, y, x + 44, y + 44, (108, 66, 38))
            at.line([(x, y + 44), (x, y), (x + 44, y)], (54, 30, 18), 1.6)
            at.line([(x + 44, y), (x + 44, y + 44), (x, y + 44)], (146, 96, 58), 1.2)
    for y in (680, 745, 806, 856):
        at.line([(264, y), (376, y)], (36, 34, 34), 3)
    at.ell(312, 776, 4, 4, (206, 168, 80))
    at.ell(328, 776, 4, 4, (206, 168, 80))
    # ---- louvred shutter, tintable, 128 x 256
    at.rect("louvre", 384, 608, 512, 864, (128, 128, 128))
    at.box(392, 616, 504, 856, (92, 92, 92))
    for y in range(618, 854, 9):
        at.box(394, y, 502, y + 5.4, (150, 150, 150))
        at.box(394, y + 5.4, 502, y + 7.2, (54, 54, 54))
    at.box(444, 612, 452, 860, (134, 134, 134))
    at.box(388, 732, 508, 742, (134, 134, 134))
    # ---- rug, 128 x 256; screen (karaoke) 256 x 128
    at.rect("rug", 512, 608, 640, 864, (92, 20, 26))
    for k, c in enumerate(((196, 156, 84), (24, 44, 74), (196, 156, 84), (120, 28, 32))):
        q = 5 + k * 6
        at.box(512 + q, 608 + q, 640 - q, 864 - q, c)
    at.ell(576, 736, 26, 38, (24, 44, 74))
    at.ell(576, 736, 18, 28, (206, 170, 96))
    at.text((576, 736), "福", 28, (120, 22, 24))
    at.rect("karaoke", 640, 768, 896, 896, (40, 10, 60), 235)
    for k in range(128):
        t = k / 128
        at.box(640, 768 + k, 896, 769 + k, (40 + 150 * t, 14 + 40 * t, 92 + 40 * t), 235)
    at.ell(832, 830, 26, 26, (250, 190, 90), 255)
    at.text((744, 806), "月落潮生", 34, (252, 244, 230), e=255)
    at.box(664, 862, 872, 868, (120, 90, 150), 235)
    at.box(664, 862, 742, 868, (255, 214, 90), 255)
    at.text((716, 846), "NEXT SONG  2 / 14", 12, (240, 230, 244), SANS, e=255)
    # ---- ice, crate, laptop, plain
    at.rect("crate", 896, 768, 1024, 896, (166, 124, 78))
    for y in (768, 811, 854):
        at.box(896, y, 1024, y + 1.6, (92, 62, 36))
    at.box(896, 768, 906, 896, (142, 102, 62))
    at.box(1014, 768, 1024, 896, (142, 102, 62))
    at.text((960, 832), "易碎", 34, (110, 30, 22), SANS)
    at.text((960, 866), "FRAGILE", 14, (110, 30, 22), SANS)
    at.rect("laptop", 0, 864, 128, 960, (20, 26, 36), 220)
    at.box(4, 868, 124, 956, (26, 40, 58), 220)
    for k in range(9):
        w = r.uniform(30, 104)
        at.box(9, 874 + k * 9, 9 + w, 878 + k * 9, (120, 214, 170) if k % 4 else (240, 96, 80), 240)
    at.rect("heli_reg", 128, 864, 384, 928, (28, 30, 34))
    at.text((256, 895), "B-7D88", 44, (232, 232, 228), SANS)
    at.rect("towel", 384, 864, 512, 992, (232, 228, 218))
    for k in range(8):
        at.box(384 + k * 16, 864, 392 + k * 16, 992, (32, 110, 146))
    at.rect("ledger", 512, 864, 640, 960, (228, 220, 198))
    for k in range(13):
        at.line([(518, 872 + k * 6.6), (634, 872 + k * 6.6)], (150, 160, 176), 0.6)
        at.line([(520, 870 + k * 6.6), (520 + r.uniform(20, 50), 870 + k * 6.6)], (30, 34, 60), 1.4)
        if k % 3:
            at.box(580, 867 + k * 6.6, 580 + r.uniform(16, 46), 871 + k * 6.6, (16, 14, 14))
    at.rect("seal", 640, 896, 768, 1024, (168, 22, 18))
    at.box(648, 904, 760, 1016, (232, 220, 196))
    at.box(654, 910, 754, 1010, (168, 22, 18))
    at.text((704, 958), "潮", 78, (236, 224, 200))
    at.rect("blank", 768, 896, 1024, 1024, (128, 128, 128))
    return at.finish()


# ===================================================================== build

def cut(src, name, cache={}):  # noqa: B006
    if src not in cache:
        d = os.path.join(ROOT, "assets", "env", src)
        cache[src] = (json.load(open(os.path.join(d, "materials.json"))),
                      np.asarray(Image.open(os.path.join(d, src + "_albedo.webp")).convert("RGBA")),
                      np.asarray(Image.open(os.path.join(d, src + "_orm.webp")).convert("RGB")),
                      np.asarray(Image.open(os.path.join(d, src + "_normal.webp")).convert("RGB")))
    meta, alb, orm, nrm = cache[src]
    L = meta["layers"][name]
    y, x = (L["index"] // meta["cols"]) * S, (L["index"] % meta["cols"]) * S
    return L, alb[y:y + S, x:x + S].astype(np.float32) / 255, orm[y:y + S, x:x + S, 0].astype(np.float32) / 255, nrm[y:y + S, x:x + S].astype(np.float32) / 255


PAINTED = [("stucco", stucco, 3.0, 0.0), ("stripe", stripe, 1.2, 0.05), ("labyrinth", labyrinth, 4.0, 0.15),
           ("rooftile", rooftile, 1.6, 0.6), ("travertine", travertine, 2.4, 0.2), ("pooltile", pooltile, 2.0, 0.5),
           ("stonewall", stonewall, 2.0, 0.0), ("sand", sand, 4.0, 0.0), ("gravel", gravel, 3.0, 0.0),
           ("granite", granite, 4.0, 0.0), ("hedge", hedge, 1.0, 0.0), ("canvas", linen, 1.0, 0.0), ("darkwood", darkwood, 1.0, 0.25)]


# How deep the relief reads: the painted heights are honest metres, and honest plaster is flat at 1.8 m.
RELIEF = {"stucco": 2.2, "stripe": 2.0, "labyrinth": 1.3, "rooftile": 0.35, "travertine": 1.5, "pooltile": 1.0, "stonewall": 1.0, "sand": 1.6, "gravel": 1.2, "granite": 1.6,
          "canvas": 1.2, "darkwood": 2.5, "hedge": 0.0, "lawn": 1.0, "concrete": 1.2, "planks": 1.2, "teak": 1.2, "litter": 1.0}
NS = 512


def relief(name, n):
    """A layer's normals at half size, steeper or flatter by RELIEF."""
    v = n * 2 - 1
    v[..., :2] *= RELIEF.get(name, 1.0)
    v = cv2.resize(v, (NS, NS), interpolation=cv2.INTER_AREA)
    v /= np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-6)
    return (v * 127.5 + 128).clip(0, 255).astype(np.uint8)


def main():
    os.makedirs(CACHE, exist_ok=True)
    os.makedirs(OUT, exist_ok=True)
    layers = []

    def add(name, r, tile, gloss, extra=None):
        a8 = (np.clip(np.concatenate([r["albedo"], r["emit"][..., None]], -1), 0, 1) * 255 + 0.5).astype(np.uint8)
        cover = r["emit"] > 0.5 if extra and extra.get("alpha") else np.ones(r["emit"].shape, bool)
        lin = np.clip(r["albedo"], 0, 1) ** 2.2
        info = {"tile_m": tile, "gloss": gloss, "mean_linear": [round(float(c), 4) for c in lin[cover].reshape(-1, 3).mean(0)]}
        if "rects" in r:
            info["rects"] = r["rects"]
        info.update(extra or {})
        flat = np.zeros((S, S, 3), np.float32) + col(0.5, 0.5, 1.0)
        layers.append((name, info, a8, relief(name, r.get("normal", flat).copy())))

    for name, (src, was, tile, gain, sat, gloss) in REUSED.items():
        L, a, ao, nm = cut(src, was)
        rgb = a[..., :3]
        g = rgb.mean(-1, keepdims=True)
        rgb = np.clip((g + (rgb - g) * sat) * gain, 0, 1)
        if name in ("concrete", "palm_bark"):  # a cleaner pour than the camp's: half the stains
            m = rgb.mean((0, 1), keepdims=True)
            rgb = np.clip(m + (rgb - m) * 0.5, 0, 1)
        alpha = bool(L.get("alpha"))
        if not alpha:
            rgb = rgb * (1 - (1 - ao[..., None]) * 0.85)
        r = {"albedo": rgb, "emit": a[..., 3]}
        if not alpha:
            r["normal"] = nm
        if "rects" in L:
            r["rects"] = L["rects"]
        add(name, r, tile or L["tile_m"], gloss, {"alpha": True} if alpha else None)
    for name, fn, tile, gloss in PAINTED:
        print("paint", name, flush=True)
        add(name, fn(), tile, gloss)
    print("paint lawn", flush=True)
    add("lawn", lawn(cut("jungle", "grass")[1][..., :3]), 3.0, 0.0)
    print("paint leaves, atlas", flush=True)
    add("foliage_a", foliage_a(), 1.0, 0.0, {"alpha": True})
    if os.path.exists(SANS):
        add("atlas", atlas(), 1.0, 0.12)
    else:  # no such font on this machine (fonts-noto-cjk-extra): the signs stay as they were painted
        print("atlas: kept from the last sheet (no %s)" % os.path.basename(SANS), flush=True)
        was = json.load(open(os.path.join(OUT, "materials.json")))
        i, c = was["layers"]["atlas"]["index"], was["cols"]
        a = np.asarray(Image.open(os.path.join(OUT, "island_albedo.webp")).convert("RGBA"))[(i // c) * S:(i // c + 1) * S, (i % c) * S:(i % c + 1) * S].astype(np.float32) / 255
        add("atlas", {"albedo": a[..., :3], "emit": a[..., 3], "rects": was["layers"]["atlas"]["rects"]}, 1.0, 0.12)

    cols = 6
    rows = (len(layers) + cols - 1) // cols
    alb = np.zeros((rows * S, cols * S, 4), np.uint8)
    nrm = np.zeros((rows * NS, cols * NS, 3), np.uint8)
    meta = {"size": S, "cols": cols, "rows": rows, "layers": {}}
    T = 300
    sheet = Image.new("RGB", (cols * T, rows * (T + 16)), (30, 30, 30))
    d = ImageDraw.Draw(sheet)
    for i, (name, info, a8, n8) in enumerate(layers):
        nrm[(i // cols) * NS:(i // cols + 1) * NS, (i % cols) * NS:(i % cols + 1) * NS] = n8
        alb[(i // cols) * S:(i // cols + 1) * S, (i % cols) * S:(i % cols + 1) * S] = a8
        meta["layers"][name] = dict(info, index=i)
        rgb = a8[..., :3].astype(np.float32)
        if info.get("alpha"):
            m = a8[..., 3:].astype(np.float32) / 255
            rgb = rgb * m + 205 * (1 - m)
        x, y = (i % cols) * T, (i // cols) * (T + 16)
        sheet.paste(Image.fromarray(rgb.astype(np.uint8)).resize((T, T), Image.LANCZOS), (x, y + 16))
        d.text((x + 4, y + 2), "%d %s" % (i, name), fill=(255, 255, 255))
    out = CACHE if "--dry" in sys.argv else OUT
    Image.fromarray(alb, "RGBA").save(os.path.join(out, "island_albedo.webp"), quality=92, method=4, exact=True)
    Image.fromarray(nrm, "RGB").save(os.path.join(out, "island_normal.webp"), quality=94, method=5)
    json.dump(meta, open(os.path.join(out, "materials.json"), "w"), indent=1)
    sheet.save(os.path.join(CACHE, "contact.png"))
    print("layers:", len(layers), "grid", cols, "x", rows)


if __name__ == "__main__":
    main()
