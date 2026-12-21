"""Bake the reusable 96 mm surface tile for receivers, hand plates and actuators.

Run with python3 raw_assets/_lib/service_finish.py (NumPy, SciPy and Pillow).
The channels store linear masks, not colour. Repeat and mipmap in the importer.
"""
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter


SIZE = 512
OUTPUT = Path(__file__).resolve().parents[2] / "assets" / "weapons" / "service_finish.png"


def generate():
    rng = np.random.default_rng(42)

    def band(sigma):
        v = gaussian_filter(rng.normal(size=(SIZE, SIZE)), sigma, mode="wrap")
        return v / v.std()

    # Drawn metal, oily thumbprints, isolated pits. Brush marks follow the bore.
    grain = (0.5 + 0.065 * band((0.5, 23)) + 0.075 * band(0.35) +
             0.056 * band(3) + 0.060 * band(18) + 0.025 * band((1.5, 14)))
    # Group hairlines into small rubs with a common direction. Mirror each cut
    # at the tile boundaries, then chip through it in places.
    cuts = Image.new("L", (SIZE, SIZE))
    draw = ImageDraw.Draw(cuts)
    for _ in range(115):
        x, y = rng.uniform(0, SIZE, 2)
        a = rng.normal(scale=0.55) if rng.random() < .75 else rng.uniform(-np.pi, np.pi)
        for _ in range(rng.integers(1, 6)):
            dx, dy = rng.normal(scale=6, size=2)
            length = rng.uniform(4, 61)
            r = a + rng.normal(scale=.075)
            for tx in (-SIZE, 0, SIZE):
                for ty in (-SIZE, 0, SIZE):
                    px, py = x + dx + tx, y + dy + ty
                    draw.line((px, py, px + length * np.cos(r), py + length * np.sin(r)), fill=255,
                              width=1 + int(length > 35))
    mask = gaussian_filter(np.asarray(cuts) / 255., 0.6, mode="wrap")
    wear = mask * np.clip(0.62 + 0.23 * band(1) + 0.2 * band(7), 0, 1)
    # Two-over-two carbon twill. Neighbouring tows catch light on opposite axes.
    y, x = np.mgrid[:SIZE, :SIZE] / 12.8
    u, v = x + y, x - y
    warp = (np.floor(u) + np.floor(v)) % 4 < 2
    t = np.where(warp, u, v)
    weave = (0.16 + 0.33 * warp + 0.33 * np.sin(np.pi * (t % 1)) +
             0.058 * np.sin(6 * np.pi * t) + 0.034 * band(0.4))
    tile = np.stack((grain, wear, weave), axis=-1)
    Image.fromarray(np.rint(255 * tile.clip(0, 1)).astype(np.uint8)).save(OUTPUT)


if __name__ == "__main__":
    generate()
