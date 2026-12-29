#!/usr/bin/env python3
"""The Type 1-1 flamethrower's sounds, all cut from recordings (docs/design.md §4.18).

Sources (raw_assets/audio/fetched/flamethrower, excerpts, all CC0 1.0, Freesound):
  675762 "S31-10 Flame thrower" by craigsmith          bursts and a long steady jet
  490166 "Flamethrower" by SamsterBirdies              the low roar, its start and its end
  395039, 395038 "Flamethrower_Weapon_..." by AslakHostaker   the jet's texture
  387924 "Fire -massive no cracking" by Aegersum       a big fire burning
  244229 "Gas Torch Light" by SyntaxSeed               gas hissing, then catching
  260554, 260584 "Basic Fire whoosh" by LookIMadeAThing

- flamethrower_roar_1    the jet, looping
- flamethrower_spray_1   unlit fuel leaving under pressure, looping
- flamethrower_pool_1    burning fuel on the ground, looping
- flamethrower_ignite_1..2, _open_1, _stop_1..2, _igniter_1, _splash_1..3, _whoosh_1..2
- flamethrower_reload_start_1, _mag_out_1, _mag_in_1, _slide_release_1, _dry_fire_1, _reload_cancel_1:
  heavy steel couplings (an RPG-7 being loaded, slowed) with the gas let out and let in.

Usage: python3 raw_assets/audio/build_flamethrower_sfx.py [out_dir]
Requires NumPy, SciPy and ffmpeg.
"""
import sys
from pathlib import Path

import numpy as np

import _real_gun as g
import build_handling_sfx as h

SRC = Path(__file__).resolve().parent / "fetched" / "flamethrower"
OUT = sys.argv[1] if len(sys.argv) > 1 else "assets/audio/sfx"


def src(pattern, start=0.0, length=None):
    x = g.load(SRC, pattern)
    a = int(start * g.SR)
    return x[a:a + int(length * g.SR)] if length else x[a:]


def level(x, db):
    return x * 10 ** ((db - g.rms_db(x)) / 20)


def even(x, window=0.35, amount=0.7):
    """Evens out slow swells, so a loop has no beat of its own."""
    n = int(window * g.SR)
    e = np.sqrt(np.convolve((x ** 2).mean(axis=1), np.ones(n) / n, "same") + 1e-9)
    return x * ((e.mean() / e) ** amount)[:, None]


def loop(x, seconds, cross=0.5):
    """`seconds` of `x` whose end runs into its start (equal-power cross-fade)."""
    n, c = int(seconds * g.SR), int(cross * g.SR)
    y = x[:n].copy()
    w = np.linspace(0, np.pi / 2, c)[:, None]
    y[:c] = x[:c] * np.sin(w) + x[n:n + c] * np.cos(w)
    return y


def pad(x, seconds):
    n = int(seconds * g.SR)
    return x[:n] if len(x) >= n else np.pad(x, ((0, n - len(x)), (0, 0)))


def put(total, *layers):
    y = np.zeros((int(total * g.SR), 2))
    for at, x in layers:
        a = int(at * g.SR)
        k = min(len(x), len(y) - a)
        y[a:a + k] += x[:k]
    return y


# The jet: craigsmith's old studio flamethrower for the tearing top, SamsterBirdies' for the weight
# under it, a big fire for the air it moves.
L = 4.0
jet = level(even(g.highpass(src("fs_675762_*steady*"), 180)), -18)
low = level(even(g.lowpass(src("fs_490166_*steady*"), 900)), -19)
fire = level(even(g.highpass(src("fs_387924_*"), 60)), -22)
top = level(even(g.highpass(src("fs_395039_*"), 1400)), -29)
n = int((L + 0.6) * g.SR)
roar = np.tanh(1.6 * g.peaking(jet[:n] + low[:n] + fire[:n] + top[:n], 320, 2.5)) / 1.6
g.save(OUT, "flamethrower_roar_1", loop(roar, L), -3.0, level=(-15.5, L))

gas = src("fs_244229_*", 0.9, 2.9)
hiss = level(even(g.highpass(np.concatenate([gas, gas[::-1]]), 500)), -22)
wet = level(even(g.lowpass(g.highpass(src("fs_395039_*"), 260), 2600)), -25)
n = int(3.5 * g.SR)
spray = g.peaking(hiss[:n] + wet[:n], 1700, 3)
g.save(OUT, "flamethrower_spray_1", loop(spray, 3.0, 0.4), -6.0, level=(-21, 3.0))

n = int(6.6 * g.SR)
pool = level(even(g.pitch(src("fs_387924_*"), 1.12)[:n], 0.5, 0.5), -20)
g.save(OUT, "flamethrower_pool_1", loop(pool, 6.0), -5.0, mono=True, level=(-18, 6.0))

# Catching: the gas pops, then the burst comes up through it.
pop = g.fade(src("fs_244229_*", 5.72, 0.5), 0.004, 0.25)
for i, (burst, at) in enumerate((("fs_675762_*burst_a*", 0.55), ("fs_675762_*burst_b*", 0.45)), 1):
    b = g.fade(src(burst, at, 0.75), 0.01, 0.45)
    s = g.fade(g.lowpass(src("fs_490166_*start*", 0.05, 0.6), 1200), 0.03, 0.3)
    x = put(0.8, (0.0, level(pop, -17)), (0.03, level(b, -13)), (0.02, level(s, -17)))
    g.save(OUT, f"flamethrower_ignite_{i}", g.weight(x, body_hz=140, body_db=3, low_gain=0.3), -2.0, level=(-13.5, 0.4))
g.save(OUT, "flamethrower_open_1", g.fade(g.highpass(src("fs_244229_*", 1.0, 0.35), 700), 0.006, 0.2), -8, level=(-21, 0.2))
g.save(OUT, "flamethrower_igniter_1", g.fade(g.highpass(src("fs_244229_*", 5.72, 0.4), 160), 0.002, 0.28), -5, level=(-18, 0.2))
for i, (pat, at) in enumerate((("fs_490166_*end*", 0.1), ("fs_395038_*", 1.75)), 1):
    x = g.fade(g.decay(src(pat, at, 0.8), 0.05, 0.22), 0.01, 0.35)
    g.save(OUT, f"flamethrower_stop_{i}", g.lowpass(x, 5200), -6, level=(-19, 0.3))
for i, (at, p) in enumerate(((0.12, 1.0), (0.62, 0.9), (1.05, 1.12)), 1):
    x = g.pitch(src("fs_395038_*", at, 0.5), p)
    x = g.fade(g.decay(g.peaking(x, 420, 4), 0.05, 0.12), 0.012, 0.18)
    g.save(OUT, f"flamethrower_splash_{i}", x, -5, mono=True, level=(-18, 0.25))
for i, pat in enumerate(("fs_260554_*", "fs_260584_*"), 1):
    x = g.fade(g.weight(src(pat, 0.12, 1.5), body_hz=110, body_db=4, low_gain=0.35), 0.01, 0.8)
    g.save(OUT, f"flamethrower_whoosh_{i}", x, -2.0, mono=True, level=(-14.5, 0.6))

# The hose coupling: big hex nuts and a bayonet joint; the pressure goes out with a hiss and comes back.
h.GUNS["flamethrower_"] = dict(body=(260, 7, 0.9), hi=6500, trim=2, cues={
    "reload_start": (260, [h.hit("tube", 7.111, 30, 20, 100, 0, 0.8)]),
    "mag_out": (520, [h.hit("tube", 3.682, 40, 30, 150, 0, 0.8), h.hit("tube", 3.845, 230, 20, 120, -7, 0.8)]),
    "mag_in": (560, [h.hit("tube", 5.441, 16, 20, 60, -9, 0.78), h.hit("tube", 6.580, 110, 40, 200, 0, 0.78)]),
    "slide_release": (420, [h.hit("belt", 1.605, 8, 14, 80, -3, 0.8), h.hit("tube", 7.519, 150, 14, 130, -2, 0.7)]),
    "dry_fire": (240, [h.hit("tube", 7.519, 14, 14, 130, 0, 0.7)]),
    "reload_cancel": (160, [h.hit("tube", 3.209, 24, 14, 80, 0, 0.8)]),
})
h.action(OUT, "flamethrower_")
for cue, at, length, db in (("mag_out", 0.10, 0.75, -21), ("slide_release", 0.16, 0.6, -23), ("dry_fire", 0.02, 0.3, -27)):
    from scipy.io import wavfile
    path = Path(OUT) / f"flamethrower_{cue}_1.wav"
    _, base = wavfile.read(path)
    base = np.repeat((base.astype(float) / 32768.0).reshape(len(base), -1)[:, :1], 2, axis=1)
    out_gas = g.fade(g.highpass(src("fs_244229_*", 1.3, length), 900), 0.02, length * 0.7)
    x = put(at + length, (0.0, base), (at, level(out_gas, db)))
    g.save(OUT, f"flamethrower_{cue}_1", x, -3, mono=True)
