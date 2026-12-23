"""Small fittings the maps share: brass numerals, breaker cabinets, a drinks
machine, hose reels, extinguishers, and wheels for whatever is parked there.
Looks only, no colliders: each lies on a wall and stands out 12 cm at most (an
extinguisher 14).

A level sets `K` (its Kit) and `METAL` (its trim: brass in the hotel).
"""
import math

import numpy as np
from envkit import rot_z

RNG = np.random.default_rng(1911)
METAL = "brass"
K = None
RUBBER = (0.12, 0.12, 0.125)


def rnd(a, b):
    return float(RNG.uniform(a, b))


def frame(pos, R):
    P = np.asarray(pos, np.float64)
    return lambda v: P + R @ np.asarray(v, np.float64)


def facing(x, n):
    """Box faces worth having on a wall: all but the back."""
    out = float(np.dot(np.cross((0, 0, 1.0), np.asarray(x, np.float64)), n))
    return ["+z", "-z", "-x", "+x", "+y" if out > 0 else "-y"]


SEG = {"0": "abcdef", "1": "bc", "2": "abged", "3": "abgcd", "4": "fgbc", "5": "afgcd", "6": "afgecd", "7": "abc", "8": "abcdefg", "9": "abcdfg"}


def number(text, c, x, n, h):
    """Brass numerals, square-cut like the lift indicators. x: along the wall, n: out of it."""
    w, t = h * 0.5, h * 0.13
    yaw = math.degrees(math.atan2(x[1], x[0]))
    bars = {"a": (0, h / 2, 1), "g": (0, 0, 1), "d": (0, -h / 2, 1), "f": (-w / 2, h / 4, 0), "b": (w / 2, h / 4, 0), "e": (-w / 2, -h / 4, 0), "c": (w / 2, -h / 4, 0)}
    front = facing(x, n)[-1:]
    for i, ch in enumerate(text):
        o = (i - (len(text) - 1) / 2) * h * 0.78
        for s in SEG[ch]:
            dx, dz, flat = bars[s]
            K.box(c + x * (o + dx) + np.array((0, 0, dz)) + n * 0.004, ((w + t) if flat else t, 0.008, t if flat else h / 2), METAL, (0.62, 0.52, 0.36), yaw=yaw, faces=front)


def vending(p, x, n):
    """A drinks machine let into the wall, humming."""
    p, x, n = np.array(p, np.float64), np.array((x[0], x[1], 0.0)), np.array((n[0], n[1], 0.0))
    yaw = math.degrees(math.atan2(x[1], x[0]))
    at = lambda a, z, out: p + x * a + n * out + np.array((0, 0, z))
    K.box(at(0, 0.92, 0.05), (1.0, 0.1, 1.84), "paint_metal", (0.5, 0.05, 0.04), yaw=yaw, chamfer=0.02)
    K.box(at(-0.1, 1.2, 0.104), (0.66, 0.008, 0.96), "emissive", (0.55, 0.85, 0.95), yaw=yaw, emit=2.2)
    for r in range(4):
        z = 0.84 + r * 0.24
        K.box(at(-0.1, z - 0.012, 0.112), (0.66, 0.01, 0.018), "plastic", (0.1, 0.1, 0.1), yaw=yaw)
        for i in range(8):
            t = ((0.6, 0.06, 0.05), (0.05, 0.4, 0.14), (0.6, 0.4, 0.05), (0.08, 0.16, 0.5))[(i // 2 + r) % 4]
            K.box(at(-0.38 + i * 0.08, z + 0.065, 0.112), (0.056, 0.012, 0.125), "plastic", t, yaw=yaw)
    K.box(at(0.36, 1.25, 0.104), (0.14, 0.01, 0.5), "plastic", (0.06, 0.06, 0.06), yaw=yaw)
    K.box(at(0.36, 1.42, 0.112), (0.1, 0.006, 0.05), "emissive", (0.95, 0.2, 0.1), yaw=yaw, emit=3.0)
    K.box(at(-0.05, 0.36, 0.104), (0.7, 0.01, 0.24), "plastic", (0.03, 0.03, 0.03), yaw=yaw)


def extinguisher(p, n, bracket=True):
    p, n = np.array(p, np.float64), np.array((n[0], n[1], 0.0))
    q = p + n * 0.075
    K.lathe(q, [(0.05, 0.0), (0.062, 0.015), (0.064, 0.38), (0.045, 0.44), (0.02, 0.455), (0.02, 0.49), (0.0, 0.5)], "plastic", (0.55, 0.04, 0.03), sides=12)
    side = np.cross(n, (0, 0, 1.0))
    K.tube([q + (0, 0, 0.47), q + side * 0.06 + (0, 0, 0.45), q + side * 0.075 + (0, 0, 0.3), q + side * 0.07 + (0, 0, 0.14)], 0.01, "plastic", (0.05, 0.05, 0.05), sides=5)
    yaw = math.degrees(math.atan2(side[1], side[0]))
    K.box(q + (0, 0, 0.5) + side * 0.02, (0.12, 0.02, 0.025), "plastic", (0.05, 0.05, 0.05), yaw=yaw)
    K.box(p + n * 0.006 + (0, 0, 0.85), (0.2, 0.008, 0.26), "plastic", (0.55, 0.05, 0.04), yaw=yaw)


def hose_box(p, x, n):
    p, x, n = np.array(p, np.float64), np.array((x[0], x[1], 0.0)), np.array((n[0], n[1], 0.0))
    yaw = math.degrees(math.atan2(x[1], x[0]))
    at = lambda a, z, out: p + x * a + n * out + np.array((0, 0, z))
    K.box(at(0, 0, 0.05), (0.72, 0.1, 0.8), "paint_metal", (0.52, 0.05, 0.04), yaw=yaw, chamfer=0.01)
    K.box(at(0, 0.03, 0.102), (0.58, 0.006, 0.58), "plastic", (0.05, 0.05, 0.055), yaw=yaw)
    B = np.stack([x, np.array((0, 0, 1.0)), n], 1)
    for r in (0.23, 0.18, 0.13):
        K.turned(at(0, 0.03, 0.1), [(r - 0.022, 0.0), (r - 0.012, 0.012), (r + 0.012, 0.012), (r + 0.022, 0.0)], "canvas", (0.55, 0.5, 0.4), sides=20, R=B)
    K.turned(at(0, 0.03, 0.1), [(0.05, 0.0), (0.05, 0.02), (0.0, 0.02)], METAL, None, sides=12, R=B)


def switchgear(p, x, n):
    """Breaker cabinet, conduit up to the ceiling."""
    p, x, n = np.array(p, np.float64), np.array((x[0], x[1], 0.0)), np.array((n[0], n[1], 0.0))
    yaw = math.degrees(math.atan2(x[1], x[0]))
    at = lambda a, z, out: p + x * a + n * out + np.array((0, 0, z))
    K.box(at(0, 0, 0.055), (0.6, 0.11, 0.85), "paint_metal", (0.42, 0.45, 0.43), yaw=yaw, chamfer=0.008)
    K.box(at(0, 0, 0.114), (0.54, 0.008, 0.78), "paint_metal", (0.46, 0.49, 0.47), yaw=yaw)
    K.box(at(0.2, 0.0, 0.122), (0.025, 0.012, 0.1), "plastic", (0.05, 0.05, 0.05), yaw=yaw)
    K.box(at(-0.05, 0.2, 0.12), (0.16, 0.003, 0.14), "plastic", (0.62, 0.5, 0.05), yaw=yaw)
    for a in (-0.18, 0.0, 0.16):
        K.tube([at(a, 0.42, 0.04), at(a, 1.1, 0.04)], 0.016, "galv", None, sides=6)


def wheel(k, c, axle, r, width, hub="galv", hub_tint=(0.4, 0.4, 0.4), sides=16):
    """A tyre on a dished rim, seen from the side `axle` points to; `c` is the hub's middle."""
    n = np.asarray(axle, np.float64)
    n = n / np.linalg.norm(n)
    up = np.array((0, 0, 1.0))
    R = np.stack([np.cross(up, n), up, n], 1)
    h = width / 2
    k.lathe(np.asarray(c), [(r, -h), (r, h * 0.7), (r * 0.93, h), (r * 0.64, h * 1.03), (r * 0.6, h * 0.75)], "plastic", RUBBER, sides=sides, R=R,
            cap_top=False, cap_bottom=False)
    k.turned(np.asarray(c), [(r * 0.62, h * 0.85), (r * 0.5, h * 0.35), (r * 0.24, h * 0.5), (r * 0.18, h * 0.9)], hub, hub_tint, sides=sides, R=R, cap_top=True)
