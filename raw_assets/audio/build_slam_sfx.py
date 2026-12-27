#!/usr/bin/env python3
"""A man hitting a wall or the floor hard (src/vfx/body_slam.gd, docs/design.md
§5.7f): the same body into four materials. Layered from sounds already in
the game (body falls, door kicks, impacts; their sources are in CREDITS.md),
pitched and filtered.

  slam_brick_1..3    dead weight on masonry: a low thump, a slap of cloth and meat
  slam_plaster_1..3  the thump, the board giving in, crumbs running down inside
  slam_wood_1..3     boards taking him and splitting
  slam_metal_1..3    a sheet booming

Usage: python3 raw_assets/audio/build_slam_sfx.py   (needs numpy)
"""
import os
import wave

import numpy as np

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
SFX = os.path.join(ROOT, "assets", "audio", "sfx")
SR = 44100
rng = np.random.default_rng(1227)


def load(name):
    with wave.open(os.path.join(SFX, name + ".wav")) as w:
        assert w.getsampwidth() == 2, name
        rate = w.getframerate()
        x = np.frombuffer(w.readframes(w.getnframes()), np.int16).astype(np.float64) / 32768.0
        x = x.reshape(-1, w.getnchannels()).mean(1)
    if rate != SR:
        x = np.interp(np.arange(int(len(x) * SR / rate)) * rate / SR, np.arange(len(x)), x)
    lead = int(np.argmax(np.abs(x) > 0.05 * np.abs(x).max()))
    x = x[max(lead - 40, 0):]
    return x / np.abs(x).max()


def pitch(x, speed):
    """Tape speed: below 1 is lower and longer."""
    n = int(len(x) / speed)
    return np.interp(np.arange(n) * speed, np.arange(len(x)), x)


def band(x, lo, hi):
    f = np.fft.rfft(np.concatenate([x, np.zeros(2048)]))
    hz = np.fft.rfftfreq(len(x) + 2048, 1 / SR)
    g = 1 / np.sqrt(1 + (hz / hi) ** 6)
    if lo:
        g *= 1 / np.sqrt(1 + (lo / np.maximum(hz, 1)) ** 6)
    return np.fft.irfft(f * g)[:len(x)]


def fade(x, seconds):
    n = min(len(x), int(seconds * SR))
    y = x[:n].copy()
    tail = max(1, int(n * 0.6))
    y[-tail:] *= np.linspace(1, 0, tail) ** 1.6
    return y


def put(out, x, at, db):
    i = int(at * SR)
    x = x[:max(0, len(out) - i)]
    out[i:i + len(x)] += x * 10 ** (db / 20)


def save(name, x, peak_db):
    x = np.tanh(x / np.abs(x).max() * 1.5)
    x = x / np.abs(x).max() * 10 ** (peak_db / 20)
    n = int(0.03 * SR)
    x[-n:] *= np.linspace(1, 0, n)
    with wave.open(os.path.join(SFX, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(np.rint(x * 32767).astype(np.int16).tobytes())
    print("wrote", name, "%.2f s" % (len(x) / SR))


def thump(out, k, db=0.0):
    """The weight of him, whatever he hits."""
    put(out, fade(band(pitch(load(f"body_fall_{4 + k % 3}"), 0.82 + 0.05 * k), 45, 2600), 0.42), 0.0, db)
    put(out, fade(band(pitch(load(f"door_kick_{1 + k}"), 0.62 + 0.04 * k), 35, 190), 0.30), 0.0, db + 1.0)
    put(out, fade(band(pitch(load(f"impact_flesh_{1 + k % 3}"), 0.7), 180, 3200), 0.12), 0.004, db - 7.0)


def crumbs(out, start, stop, count, bank, db, lo=900, hi=7500):
    for _ in range(count):
        at = start + (stop - start) * rng.random() ** 1.5
        x = band(pitch(load(f"{bank}_{rng.integers(1, 4)}"), rng.uniform(1.2, 2.3)), lo, hi)
        put(out, fade(x, 0.05), at, db + rng.uniform(-9, 0) - 9 * (at - start) / (stop - start))


for k in range(3):
    out = np.zeros(int(0.62 * SR))
    thump(out, k)
    put(out, fade(band(pitch(load(f"impact_concrete_{1 + k}"), 0.5), 120, 1500), 0.16), 0.002, -8.0)
    put(out, fade(band(load(f"body_fall_{1 + k}"), 90, 4200), 0.25), 0.055 + 0.01 * k, -12.0)
    save(f"slam_brick_{k + 1}", out, -1.0)

    out = np.zeros(int(1.05 * SR))
    thump(out, k, -2.0)
    for at, sp, db in ((0.0, 0.42, 0.0), (0.014, 0.55, -2.0), (0.034, 0.7, -5.0), (0.07, 0.5, -8.0)):
        x = band(pitch(load(f"impact_drywall_{rng.integers(1, 4)}"), sp + 0.03 * k), 110, 5200)
        put(out, fade(x, 0.26), at, db)
    crumbs(out, 0.09, 0.95, 26, "impact_drywall", -13.0)
    save(f"slam_plaster_{k + 1}", out, -1.0)

    out = np.zeros(int(0.85 * SR))
    thump(out, k, -3.0)
    put(out, fade(band(pitch(load(f"door_kick_{1 + k}"), 0.86), 60, 6500), 0.6), 0.0, -1.0)
    for at, sp, db in ((0.006, 0.5, -3.0), (0.03, 0.8, -5.0), (0.062, 0.65, -9.0)):
        put(out, fade(band(pitch(load(f"impact_wood_{rng.integers(1, 4)}"), sp), 200, 8000), 0.2), at, db)
    crumbs(out, 0.1, 0.5, 6, "impact_wood", -15.0)
    save(f"slam_wood_{k + 1}", out, -1.0)

    out = np.zeros(int(0.95 * SR))
    thump(out, k, -3.0)
    put(out, fade(band(pitch(load(f"impact_metal_{1 + k}"), 0.34 + 0.03 * k), 60, 2600), 0.85), 0.0, -2.0)
    put(out, fade(band(pitch(load(f"hk09_wall_{1 + k}"), 0.7), 50, 3000), 0.6), 0.003, -5.0)
    save(f"slam_metal_{k + 1}", out, -1.0)
