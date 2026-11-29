#!/usr/bin/env python3
"""Straighten the MP40 reference photo before tracing (raw_assets/weapons/mp40/build.py).

The photo: "MP 40 AYF 3.JPG" (Quickload, Wikimedia Commons, CC BY-SA 3.0), its
1920 px copy: https://upload.wikimedia.org/wikipedia/commons/thumb/7/70/MP_40_AYF_3.JPG/1920px-MP_40_AYF_3.JPG
(Wikimedia wants a plain client name in the User-Agent and throttles full-size downloads.)

The camera bent it a little. On the gun the receiver's top edge is dead
straight and parallel to the bore; in the photo it is level from x 580 to 780
and then sags 15 px by x 1560 (fitted here as a quadratic, Q). Lower down the
sag is smaller (the folded stock's strut, at y 278, sags about half as much),
so the vertical shift fades toward y = CY. The magazine, square to the bore on
the gun, leans 1.4 deg back (N). The warp:
    y' = y - d(x) w(y),  d(x) = Q(x) - Q(X_FLAT) behind X_FLAT, w(y) = (CY - y) / (CY - Y_TOP)
    x' = x - N (y - YB)
After it the receiver's top edge is level to 0.3 px rms and the magazine's
front edge vertical to 0.3 px rms.

Usage: python3 straighten_photo.py <photo 1920 px> <out.png>
"""
import sys

import numpy as np
from PIL import Image
from scipy.ndimage import map_coordinates

Q = (1.48673357e-05, -1.56049736e-02, 1.17112896e+02)   # receiver top edge, fitted over x 580..1560
X_FLAT = 525.0
CY = 489.0
Y_TOP = 114.0
N = 0.0240
YB = 170.0


def d(x):
    f = np.polyval(Q, x)
    return np.where(x > X_FLAT, f - np.polyval(Q, X_FLAT), 0.0)


def w(y):
    return (CY - y) / (CY - Y_TOP)


def fwd(x, y):
    """Photo pixel -> straightened pixel."""
    return x - N * (y - YB), y - d(x) * w(y)


def main():
    src, out = sys.argv[1], sys.argv[2]
    im = np.asarray(Image.open(src).convert("RGB")).astype(np.float32)
    H, W = im.shape[:2]
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float64)
    xs, ys = xx.copy(), yy.copy()
    for _ in range(8):   # invert: the source pixel that lands on (xx, yy)
        fx, fy = fwd(xs, ys)
        xs += xx - fx
        ys += yy - fy
    res = np.stack([map_coordinates(im[..., c], [ys, xs], order=1, mode="nearest") for c in range(3)], -1)
    Image.fromarray(np.clip(res, 0, 255).astype(np.uint8)).save(out)
    print(f"straightened -> {out}")


if __name__ == "__main__":
    main()
