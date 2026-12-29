#!/usr/bin/env python3
"""Deep Water's sounds (map 4): its doors, its trap door and its air.

Door and hatch one-shots use original Sound reels in sound/.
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
# The old door synthesis consumed the first 224138 draws of this stream.
# Keep the existing island ambience identical when rebuilding it separately.
rng = np.random.default_rng(2411)
rng.bit_generator.advance(224138)


def doors():
    for i, (start, speed) in enumerate(((8117, 0.98), (10821, 1.05), (8117, 1.09), (10821, 0.91))):
        # The leaf hits its stop 130 ms after the boot lands (BreachConfig).
        # Move the frame impact independently of the first crack.
        boot = f.reel("doors", start, 90, speed=speed)
        stop = f.reel("doors", (8215, 10926)[i % 2], 825, speed=speed, lo=60)
        split = f.reel("breaks", 3200 + 1600 * i, 410, speed=0.85 * speed)
        x = f.mix(980, (0, 0, boot), (1, -2, split), (118, -1, stop),
                  (4, -2, f.reel("boots", (3061, 3772, 4561, 5295)[i], 240, speed=0.76)))
        f.save(OUT, f"door_kick_{i+1}", x, -0.8, -12.5)

    handles = (("doors", 490, 2402, 636, 1.0), ("doors", 4590, 6257, 1830, 0.96),
               ("hardware", 1160, 4274, 707, 1.11))
    for i, (source, latch, seat, hinge, speed) in enumerate(handles):
        handle = f.reel(source, latch, 237, speed=speed)
        swing = f.reel("hinges", hinge, 632, speed=speed, lo=105)
        f.save(OUT, f"door_open_{i+1}", f.mix(760, (0, 0, handle), (76, -7, swing)), -5, -26, 300)
        shut = f.reel("doors", seat, 265, speed=speed)
        catch = f.reel("hardware", (1160, 1785, 573)[i], 183, speed=0.82 * speed)
        f.save(OUT, f"door_shut_{i+1}", f.mix(420, (0, 0, shut), (42, -9, catch)), -4, -23, 200)

    # TrapHatch moves for 700 ms on opening and 1500 ms on closing.
    for i, speed in enumerate((0.91, 1.05)):
        latch = f.reel("hardware", (509, 2401)[i], 389, speed=0.74 * speed)
        piston = f.reel("hardware", (3523, 4150)[i], 511, speed=0.64 * speed)
        travel = f.reel("hinges", (3650, 3740)[i], 1490, speed=1.14 * speed, lo=90)
        clang = f.reel("hardware", (6775, 9560)[i], 752, speed=0.54 * speed, hi=6400)
        weight = f.reel("hardware", 5112, 656, speed=0.61 * speed, lo=52)
        f.save(OUT, f"hatch_open_{i+1}", f.mix(1500, (0, -4, latch), (62, -11, piston),
               (687, 0, weight), (697, -5, clang)), -1, -17, 900)
        f.save(OUT, f"hatch_shut_{i+1}", f.mix(2300, (0, -11, travel), (1481, 0, weight),
               (1490, -4, clang), (1657, -10, latch)), -2, -19, 2000)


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
