#!/usr/bin/env python3
"""Deep Water's sounds (map 4): its doors, its trap door and its air.

One-shots, cut from the CC0 recordings in fetched/foley (Kenney's Impact
Sounds and the footstep packs, see CREDITS.md) with a little synthesis under
them:
- door_kick: a boot on wood, the lock going, splinters, the leaf hitting its stop.
- door_open: a latch and a hinge, quiet.
- door_shut: the leaf coming home and the latch dropping.
- hatch_open / hatch_shut: gas struts, two steel leaves.
Seamless loops, synthesized with build_ambience.py's helpers:
- amb_island_day: the bed: open sea a way off, wind over a headland, a few cicadas and bulbuls.
- amb_surf: small waves breaking on sand and drawing back (positional).
- amb_palms: fronds rattling in the wind (positional).
- amb_rigging: water slapping a hull, halyards ticking, rope and wood (positional).
- amb_party: a house track with nobody dancing to it, through pool speakers (positional).

Usage: python3 raw_assets/audio/build_island_sfx.py [out_dir]  (default assets/audio/sfx)
"""
import importlib.util
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, "..", "..", "assets", "audio", "sfx")
sys.path.insert(0, HERE)
import _foley as f  # noqa: E402

spec = importlib.util.spec_from_file_location("jam", os.path.join(HERE, "build_jungle_ambience.py"))
rng = np.random.default_rng(2411)


# ------------------------------------------------------------------ doors

def noise(ms, lo, hi, tau):
    n = f.samples(ms)
    x = rng.standard_normal((n, 1))
    x = f.g.lowpass(f.g.highpass(x, lo), hi)
    return f.g.normalize(x * np.exp(-np.arange(n) / f.SR / tau)[:, None], 0)


def thud(ms, hz, tau):
    n = f.samples(ms)
    t = np.arange(n) / f.SR
    ph = 2 * np.pi * np.cumsum(hz * (1 + 0.9 * np.exp(-t / 0.018))) / f.SR
    return (np.sin(ph) * np.exp(-t / tau) * np.minimum(1, t / 0.0015))[:, None]


def creak(ms, f0, f1, grain):
    """A dry hinge: stick-slip clicks through a wooden resonance."""
    n = f.samples(ms)
    x = np.zeros(n)
    t = 0.0
    while t < ms / 1000 - 0.01:
        k = t / (ms / 1000)
        x[int(t * f.SR)] = rng.uniform(0.6, 1.0) * np.sin(np.pi * min(1, k * 1.1)) ** 0.6
        t += 1.0 / (f0 + (f1 - f0) * k) * rng.uniform(0.88, 1.12)
    x = f.g.peaking(f.g.lowpass(f.g.highpass(x[:, None], 260), 3600), grain, 14, 5.0)
    return f.g.normalize(f.g.peaking(x, grain * 2.3, 9, 6.0), 0)


def doors():
    for i in range(4):
        sp = 1.0 + 0.05 * (i - 1.5)
        splits = [(18 + 26 * j + rng.uniform(-6, 10), -5 - 1.4 * j, f.impact("wood_light", (i + j) % 3, 190, speed=0.72 + 0.17 * j, lo=300)) for j in range(6)]
        x = f.mix(
            980,
            (0, -1, f.impact("punch_heavy", i % 3, 260, speed=0.82 * sp)),
            (0, -8, thud(420, 62 * sp, 0.075)),
            (2, -2, f.impact("plank_medium", (i + 3) % 4, 300, speed=1.05 * sp, lo=320)),
            (3, -4, f.impact("plank_medium", i % 4, 420, speed=0.66 * sp, lo=70)),
            (8, -9, f.impact("metal_light", i % 3, 260, speed=1.25 * sp, lo=500)),
            (4, -5, noise(170, 600, 4200, 0.028)),
            (12, -10, noise(260, 2200, 9000, 0.06)),
            *splits,
            (138, -4, f.impact("plank_medium", (i + 1) % 4, 460, speed=0.52 * sp, lo=60)),
            (140, -13, thud(300, 78 * sp, 0.045)),
            (139, -7, f.impact("plank_medium", i % 4, 320, speed=0.95 * sp, lo=300)),
            (232, -15, f.impact("plank_medium", (i + 2) % 4, 260, speed=0.6 * sp)),
            (322, -21, f.impact("wood_light", i % 3, 200, speed=0.6 * sp)))
        # A phone has no bottom end: the weight has to be heard in the crack.
        x = x / np.abs(x).max()
        x = 0.55 * np.tanh(3.2 * x) + 0.8 * f.g.normalize(np.tanh(5.0 * f.g.highpass(x, 380)), 0)
        f.save(OUT, f"door_kick_{i + 1}", f.g.peaking(x, 1250, 5.0, 0.8), -0.8, -12.5)
    for i in range(3):
        sp = 1.0 + 0.07 * (i - 1)
        f.save(OUT, f"door_open_{i + 1}", f.mix(
            760,
            (0, -8, f.impact("metal_light", i, 120, speed=1.7 * sp, lo=700)),
            (46, -14, f.impact("tin_medium", i, 110, speed=1.5 * sp, lo=600)),
            (90, -11, creak(520, 95 * sp, 46 * sp, 690 * sp)),
            (80, -26, noise(560, 180, 1400, 0.3))), -5, -26, 300)
        f.save(OUT, f"door_shut_{i + 1}", f.mix(
            420,
            (0, -5, f.impact("plank_medium", i, 260, speed=0.9 * sp, hi=3800)),
            (2, -9, thud(180, 92 * sp, 0.035)),
            (30, -12, f.impact("metal_light", i, 130, speed=1.45 * sp, lo=600))), -4, -23, 200)
    for i in range(2):
        sp = 1.0 + 0.06 * i
        f.save(OUT, f"hatch_open_{i + 1}", f.mix(
            1500,
            (0, -5, f.impact("metal_heavy", i, 420, speed=0.62 * sp)),
            (20, -9, noise(780, 1500, 9000, 0.24)),
            (60, -16, creak(620, 60, 34, 420)),
            (640, -1, f.impact("metal_heavy", i + 2, 620, speed=0.5 * sp, lo=50)),
            (655, -5, f.impact("plate_heavy", i, 520, speed=0.6 * sp)),
            (644, -4, thud(420, 47, 0.09))), -1, -17, 900)
        f.save(OUT, f"hatch_shut_{i + 1}", f.mix(
            2300,
            (0, -15, creak(1300, 30, 52, 380)),
            (1470, -1, f.impact("metal_heavy", i + 1, 640, speed=0.46 * sp, lo=48)),
            (1476, -5, thud(480, 42, 0.11)),
            (1492, -8, f.impact("plate_heavy", i + 1, 420, speed=0.55 * sp)),
            (1700, -16, f.impact("metal_light", i, 200, speed=1.1))), -2, -19, 2000)


# ------------------------------------------------------------------ the air

def ambience():
    argv, sys.argv = sys.argv, [sys.argv[0], OUT]
    jam = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(jam)
    sys.argv = argv
    amb, SR = jam.amb, jam.SR
    amb.OUT = OUT
    amb.rng = jam.rng = rng
    shaped, place = jam.shaped_noise, jam.place

    def loop_env(n, parts, floor=0.0):
        """Smooth, wraps: a sum of whole cycles per loop."""
        t = np.arange(n) / n
        e = sum(a * np.sin(2 * np.pi * (k * t + p)) for k, a, p in parts)
        e = (e - e.min()) / (e.max() - e.min())
        return floor + (1 - floor) * e

    def wave_break(sec, size):
        """One wave: it gathers, folds over, and the sand drinks it."""
        n = int(sec * SR)
        t = np.arange(n) / SR
        w = np.zeros(n)
        top = sec * 0.34
        for lo, hi, lead, tail, g in ((90, 420, 0.75, 0.5, 1.0), (350, 1700, 0.42, 0.75, 0.8), (1500, 7200, 0.22, 1.35, 0.55)):
            env = np.where(t < top, np.exp(-(np.clip(top - t, 0, None) / lead) ** 1.6), np.exp(-(t - top) / tail))
            w += shaped(sec, lo, hi) * env * g
        hiss = shaped(sec, 2600, 9000) * np.clip((t - top) / 0.6, 0, 1) * np.exp(-np.clip(t - top - 0.6, 0, None) / 1.1)
        return (w + hiss * 0.4) * size * np.minimum(1, (sec - t) / 0.3)

    def surf(sec=24.0):
        n = int(sec * SR)
        x = shaped(sec, 120, 1400) * 0.10 * loop_env(n, [(3, 1, 0.1), (5, 0.6, 0.4)], 0.5)
        at = 0.0
        while at < sec - 1.0:
            place(x, int(at * SR), wave_break(rng.uniform(4.6, 6.4), rng.uniform(0.6, 1.0)))
            at += rng.uniform(3.2, 5.0)
        return x

    def day(sec=30.0):
        n = int(sec * SR)
        sea = shaped(sec, 60, 700) * loop_env(n, [(2, 1, 0.0), (5, 0.5, 0.3), (7, 0.3, 0.7)], 0.45) * 0.55
        air = shaped(sec, 300, 2600) * loop_env(n, [(1, 1, 0.2), (3, 0.7, 0.6), (4, 0.4, 0.1)], 0.2) * 0.30
        bugs = jam.cicadas(sec) * 0.05
        birds = jam.birds_layer(sec, 9, 0.16)
        gulls = np.zeros(n)
        for _ in range(4):
            call = np.zeros(int(1.6 * SR))
            for j in range(int(rng.integers(2, 5))):
                f0 = rng.uniform(1300, 1650)
                place(call, int(j * 0.3 * SR), jam.tone(np.concatenate([np.linspace(f0, f0 * 1.45, 20), np.linspace(f0 * 1.45, f0 * 0.9, 40)]), 0.24))
            place(gulls, int(rng.uniform(0, sec) * SR), call * rng.uniform(0.03, 0.07))
        return sea + air + bugs + birds + gulls

    def palms(sec=16.0):
        n = int(sec * SR)
        gust = loop_env(n, [(2, 1, 0.0), (3, 0.8, 0.35), (7, 0.35, 0.8)], 0.08)
        x = shaped(sec, 900, 5200) * gust * 0.5 + shaped(sec, 2600, 9500) * gust ** 2 * 0.35
        for _ in range(int(sec * 34)):  # leaflets ticking against each other
            at = int(rng.uniform(0, sec) * SR)
            k = int(rng.uniform(0.004, 0.018) * SR)
            tick = rng.standard_normal(k) * np.exp(-np.arange(k) / (k * 0.3))
            place(x, at, tick * 0.35 * gust[at % n] * rng.uniform(0.2, 1.0))
        return x

    def rigging(sec=18.0):
        n = int(sec * SR)
        x = shaped(sec, 90, 600) * loop_env(n, [(4, 1, 0.0), (7, 0.7, 0.5)], 0.25) * 0.22
        at = 0.3
        while at < sec - 1:  # the hull and the piles
            m = int(0.5 * SR)
            t = np.arange(m) / SR
            slap = shaped(0.5, 160, 1500) * np.exp(-t / 0.09) + shaped(0.5, 700, 4200) * np.exp(-t / 0.05) * 0.4
            place(x, int(at * SR), slap * rng.uniform(0.35, 0.9))
            at += rng.uniform(0.7, 1.9)
        for _ in range(9):  # a halyard on an aluminium mast
            p = rng.uniform(1900, 2300)
            m = int(0.35 * SR)
            t = np.arange(m) / SR
            ping = sum(np.sin(2 * np.pi * p * r * t) * g for r, g in ((1, 1), (2.76, 0.5), (5.4, 0.25))) * np.exp(-t / 0.06)
            place(x, int(rng.uniform(0, sec) * SR), ping * rng.uniform(0.04, 0.12))
        for _ in range(4):
            d = rng.uniform(0.7, 1.2)
            m = int(d * SR)
            t = np.arange(m) / SR
            fr = 62 + 26 * np.sin(np.pi * t / d)
            c = np.sign(np.sin(2 * np.pi * np.cumsum(fr) / SR)) * np.sin(np.pi * t / d) ** 2
            c = np.convolve(np.diff(c, prepend=0), np.hanning(24) / 12, "same")
            place(x, int(rng.uniform(0, sec) * SR), c * 0.16)
        return x

    def party():
        """Eight bars, 118 bpm, C minor: a kick, an offbeat hat, a round bass, four chords. Our own tune."""
        beat = 60.0 / 118
        sec = beat * 32
        n = int(round(sec * SR))
        x = np.zeros(n)
        def env(m, a, d):
            t = np.arange(m) / SR
            return np.minimum(1, t / a) * np.exp(-t / d)
        for b in range(32):
            m = int(0.3 * SR)
            t = np.arange(m) / SR
            place(x, int(b * beat * SR), np.sin(2 * np.pi * np.cumsum(48 + 95 * np.exp(-t / 0.022)) / SR) * env(m, 0.001, 0.09) * 0.95)
            m = int(0.09 * SR)
            place(x, int((b + 0.5) * beat * SR), shaped(0.09, 5200, 10000)[:m] * env(m, 0.001, 0.028) * 0.20)
            if b % 2:
                m = int(0.2 * SR)
                place(x, int(b * beat * SR), shaped(0.2, 900, 6500)[:m] * env(m, 0.001, 0.05) * 0.30)
        roots = (130.81, 103.83, 155.56, 116.54)  # Cm Ab Eb Bb
        for bar in range(8):
            r = roots[bar % 4]
            for s, k in ((0.75, 1), (1.5, 1), (2.25, 2), (3.0, 1), (3.5, 1.5)):
                m = int(0.30 * SR)
                t = np.arange(m) / SR
                h = r / 2 * k
                place(x, int((bar * 4 + s) * beat * SR), (np.sin(2 * np.pi * h * t) + 0.35 * np.sin(4 * np.pi * h * t)) * env(m, 0.006, 0.13) * 0.42)
            third = 1.1892 if bar % 4 == 0 else 1.2599
            for s in (0.5, 1.5, 2.75):
                m = int(0.55 * SR)
                t = np.arange(m) / SR
                ch = sum(np.sin(2 * np.pi * r * 2 * q * t + p) + 0.3 * np.sin(4 * np.pi * r * 2 * q * t) for q, p in ((1, 0), (third, 1), (1.4983, 2), (1.8877 if bar % 4 else 1.7818, 3)))
                place(x, int((bar * 4 + s) * beat * SR), ch * env(m, 0.012, 0.2) * 0.075)
        # pool speakers: no bottom, no top, the terrace answering
        X = np.fft.rfft(x)
        q = np.fft.rfftfreq(n, 1 / SR)
        X *= 1 / (1 + (110 / np.maximum(q, 1)) ** 4) / (1 + (q / 5200) ** 4)
        y = np.tanh(np.fft.irfft(X, n) * 1.5)
        return y + 0.22 * np.roll(y, int(0.061 * SR)) + 0.12 * np.roll(y, int(0.137 * SR))

    amb.save("amb_island_day", day(), -4.0)
    amb.save("amb_surf", surf(), -3.0)
    amb.save("amb_palms", palms(), -5.0)
    amb.save("amb_rigging", rigging(), -5.0)
    amb.save("amb_party", party(), -4.0)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    doors()
    ambience()
