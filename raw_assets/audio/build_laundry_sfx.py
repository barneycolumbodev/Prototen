#!/usr/bin/env python3
"""Synthesizes Wing Kee Laundry's sounds (no third-party audio; see CREDITS.md).

Loops (seamless; everything wraps round the end):
- amb_laundry: the bed: a big brick room with machines in it: a low drone,
  a belt slapping, a pipe ticking as it cools, one drip.
- amb_washers: a bank of front-loaders: motors hunting, water slopping, and
  the slow uneven thump of a drum with its load on one side.
- amb_dryers: gas burners roaring softly, drums rolling, a button and a
  buckle going round.
- amb_boiler: the fire, the water over it, plates ticking.
One-shots:
- press_hiss: the steam press letting go: a clunk, the hiss, the platen
  settling.
- shutter_up: a roller shutter thrown up on its chain.
- shutter_knock: the same shutter shoved from outside: somebody's coming in.

Usage: python3 raw_assets/audio/build_laundry_sfx.py [out_dir]  (default assets/audio/sfx)
"""
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
out_arg = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, "..", "..", "assets", "audio", "sfx")
sys.argv = sys.argv[:1]
import build_ambience as amb  # noqa: E402
import build_weapon_sfx as w  # noqa: E402

amb.OUT = out_arg
w.OUT = out_arg
SR = amb.SR
rng = np.random.default_rng(1961)
amb.rng = rng


def ring(sec, f0, decay, bright=1.0):
    """Sheet metal struck: a few partials that don't agree."""
    t = np.arange(int(sec * SR)) / SR
    x = np.zeros(len(t))
    for i, r in enumerate((1.0, 1.59, 2.14, 2.83, 3.76, 5.1)):
        x += np.sin(2 * np.pi * f0 * r * t + rng.uniform(0, 6)) * np.exp(-t * decay * (1 + i * 0.7)) * bright ** i / (1 + i * 0.6)
    return x * np.clip(t / 0.001, 0, 1)


def clack(sec=0.05, lo=900, hi=7000, decay=90.0):
    """Edge of a steel sheet on steel: the part of it a phone's speaker can play."""
    n = int(sec * SR)
    t = np.arange(n) / SR
    return amb.shaped_noise(sec, lo, hi, -0.2)[:n] * np.exp(-t * decay) * np.clip(t / 0.0006, 0, 1)


def thud(sec=0.35, f0=62.0, decay=14.0):
    t = np.arange(int(sec * SR)) / SR
    f = f0 * (1 + 0.7 * np.exp(-t * 40))
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * decay) * np.clip(t / 0.004, 0, 1)


def slosh(sec, lo=250, hi=2600):
    n = int(sec * SR)
    x = amb.shaped_noise(sec, lo, hi, -0.6)[:n]
    return x * np.sin(np.pi * np.arange(n) / n) ** 1.6


def drone(sec, base, spread=0.5):
    """Induction motors a hair apart. Whole cycles in the loop, so it wraps."""
    t = np.arange(int(sec * SR)) / SR
    x = np.zeros(len(t))
    for h in range(1, 7):
        for d in (-spread, 0.0, spread):
            f = round((base * h + d) * sec) / sec
            x += np.sin(2 * np.pi * f * t + h * 1.7 + d * 9) / h ** 1.3
    return x / np.abs(x).max()


def washers(sec=12.0):
    n = int(sec * SR)
    buf = drone(sec, 49.0) * 0.16 + amb.shaped_noise(sec, 60, 500, -0.7) * 0.16
    turn = sec / 11  # eleven turns a loop
    for i in range(11):
        t0 = i * turn
        late = (0.0, 0.05, -0.03, 0.02)[i % 4]
        hard = (1.0, 0.7, 0.92, 0.55)[i % 4]
        amb.place(buf, int((t0 + late) * SR), thud() * 0.62 * hard)
        amb.place(buf, int((t0 + late + 0.02) * SR), ring(0.4, 118, 16, 0.6) * 0.07 * hard)
        amb.place(buf, int((t0 + 0.42) * SR), slosh(0.62) * 0.55 * (0.7 + 0.3 * hard))
        amb.place(buf, int((t0 + late + 0.01) * SR), clack(0.06, 700, 4000, 60) * 0.16 * hard)
        amb.place(buf, int((t0 + 0.75) * SR), thud(0.25, 84, 22) * 0.18)
    m = 17  # another machine, faster and further off
    for i in range(m):
        amb.place(buf, int((i * sec / m + 0.2) * SR), thud(0.2, 95, 26) * 0.12)
    assert len(buf) == n
    return np.tanh(buf * 1.2)


def dryers(sec=10.0):
    buf = drone(sec, 58.0, 0.8) * 0.10 + amb.shaped_noise(sec, 90, 1400, -0.9) * 0.28 + amb.shaped_noise(sec, 600, 3800, -0.6) * 0.07
    n = len(buf)
    buf = buf * (0.85 + 0.15 * np.sin(2 * np.pi * np.arange(n) / n * 8))
    turns = 14
    for i in range(turns):
        t0 = i * sec / turns
        amb.place(buf, int(t0 * SR), slosh(0.45, 120, 900) * 0.28)
        for f0, at, vol in ((2350, 0.10, 0.22), (3900, 0.31, 0.14), (1720, 0.52, 0.12)):
            if rng.random() < 0.8:
                amb.place(buf, int((t0 + at + rng.uniform(-0.03, 0.03)) * SR), ring(0.12, f0, 60, 0.5) * vol * rng.uniform(0.5, 1.0))
    return np.tanh(buf * 1.1)


def boiler(sec=12.0):
    n = int(sec * SR)
    fire = amb.shaped_noise(sec, 35, 420, -1.0) * 0.6 * (0.8 + 0.2 * np.sin(2 * np.pi * np.arange(n) / n * 5))
    flutter = amb.shaped_noise(sec, 300, 1800, -0.6) * 0.14 * (0.6 + 0.4 * np.abs(np.sin(2 * np.pi * np.arange(n) / n * 31)))
    buf = fire + flutter
    for _ in range(70):  # water boiling behind plate
        f0, d = rng.uniform(140, 420), rng.uniform(0.04, 0.1)
        t = np.arange(int(d * SR)) / SR
        amb.place(buf, int(rng.uniform(0, sec) * SR), np.sin(2 * np.pi * f0 * (1 + t / d * 0.6) * t) * np.sin(np.pi * t / d) ** 2 * rng.uniform(0.05, 0.16))
    for _ in range(9):
        amb.place(buf, int(rng.uniform(0, sec) * SR), ring(0.25, rng.uniform(700, 1500), 34, 0.5) * rng.uniform(0.04, 0.12))
    return np.tanh(buf * 1.2)


def bed(sec=20.0):
    n = int(sec * SR)
    buf = drone(sec, 49.0, 0.35) * 0.09 + amb.shaped_noise(sec, 40, 700, -1.0) * 0.30 + amb.shaped_noise(sec, 350, 3200, -0.7) * 0.11
    slap = 46
    for i in range(slap):  # a belt with a join in it
        amb.place(buf, int(i * sec / slap * SR), slosh(0.09, 400, 2600) * 0.10)
    for t0 in (2.1, 2.9, 4.6, 9.3, 13.2, 13.7, 17.4):
        amb.place(buf, int(t0 * SR), ring(0.35, rng.uniform(1100, 1500), 26, 0.45) * 0.07)
    t0 = 0.4
    while t0 < sec - 0.5:
        amb.place(buf, int(t0 * SR), amb.drip(0.1, 1250) * 0.12)
        t0 += rng.uniform(1.6, 2.4)
    assert len(buf) == n
    return amb_room(buf)


def amb_room(x, delays=(0.041, 0.067, 0.093, 0.141, 0.21), decay=0.5):
    y = x.copy()
    for i, d in enumerate(delays):
        y += np.roll(x, int(d * SR)) * decay ** (i + 1)
    return y


def tail(x, sec, delays=(0.043, 0.071, 0.113, 0.17, 0.26), decay=0.42):
    """A brick room's answer, for the one-shots."""
    n = int(sec * SR)
    y = np.zeros(n)
    y[:len(x)] += x[:n]
    for i, d in enumerate(delays):
        k = int(d * SR)
        m = min(len(x), n - k)
        y[k:k + m] += x[:m] * decay ** (i + 1)
    return y


def hiss(v):
    sec = (1.7, 1.3, 2.1)[v]
    t = np.arange(int(sec * SR)) / SR
    env = np.clip(t / 0.02, 0, 1) * np.exp(-t * (2.0, 2.9, 1.7)[v]) * (0.75 + 0.25 * np.sin(2 * np.pi * (19 + 5 * v) * t) ** 2)
    x = amb.shaped_noise(sec, 1500, 12000, 0.1)[:len(t)] * env * 1.5
    x += amb.shaped_noise(sec, 500, 2500)[:len(t)] * env * 0.5
    x[:int(0.35 * SR)] += thud(0.35, 90, 22)[:int(0.35 * SR)] * 0.26
    c = ring(0.3, 420 + 60 * v, 24, 0.6) * 0.22
    x[:len(c)] += c
    c = thud(0.25, 80, 26) * 0.16
    k = int(sec * 0.62 * SR)
    x[k:k + len(c)] += c[:len(x) - k]
    return tail(x, sec + 0.5)


def slats(sec, rate0, rate1, f=310.0, loud=0.5):
    """Steel laths going over the drum one at a time, faster and faster."""
    n = int(sec * SR)
    x = np.zeros(n + SR)
    t = 0.0
    while t < sec:
        r = rate0 + (rate1 - rate0) * t / sec
        c = ring(0.16, f * rng.uniform(0.85, 1.2), 30, 0.75) * rng.uniform(0.5, 1.0)
        k = int(t * SR)
        x[k:k + len(c)] += c * loud * 0.6
        c = clack(0.05, 1100, 8000, 80) * rng.uniform(0.5, 1.0)
        x[k:k + len(c)] += c * loud * 1.7
        t += rng.uniform(0.85, 1.15) / r
    x = x[:n + SR // 2]
    m = len(x)
    rattle = amb.shaped_noise(m / SR + 0.01, 500, 6000, -0.3)[:m] * np.clip(np.arange(m) / SR / 0.1, 0, 1) * np.clip((sec - np.arange(m) / SR) / 0.2, 0, 1)
    return x + rattle * 0.42


def shutter_up(v):
    x = slats(1.25 + 0.15 * v, 17, 34, 290 + 25 * v)
    c = thud(0.35, 70, 14) * 0.8
    k = int((1.25 + 0.15 * v) * SR)
    x[k:k + len(c)] += c[:len(x) - k]
    c = ring(0.5, 210, 9, 0.8) * 0.5
    x[k:k + len(c)] += c[:len(x) - k]
    return tail(np.tanh(x * 1.3), 2.6)


def shutter_knock(v):
    x = np.zeros(int(0.9 * SR))
    for t0, g in ((0.0, 1.0), (0.13 + 0.03 * v, 0.6), (0.34 + 0.05 * v, 0.35)):
        k = int(t0 * SR)
        for c in (ring(0.4, 290 + 40 * v, 15, 0.9) * 0.42, ring(0.25, 910 + 90 * v, 26, 0.8) * 0.20, thud(0.25, 84, 20) * 0.30, clack(0.09, 800, 6500, 38) * 0.8):
            x[k:k + len(c)] += c * g
        for j in range(5):  # the laths shaking after it
            c = clack(0.04, 1400, 8000, 90) * g * 0.4 * 0.7 ** j
            q = k + int((0.05 + j * 0.036 + rng.uniform(0, 0.008)) * SR)
            x[q:q + len(c)] += c
    return tail(np.tanh(x * 1.2), 1.5)


if __name__ == "__main__":
    os.makedirs(out_arg, exist_ok=True)
    amb.save("amb_laundry", bed(), -5.0)
    amb.save("amb_washers", washers(), -4.0)
    amb.save("amb_dryers", dryers(), -5.0)
    amb.save("amb_boiler", boiler(), -5.0)
    for i in range(3):
        w.save("press_hiss_%d" % (i + 1), hiss(i), -3.0)
    for i in range(2):
        w.save("shutter_up_%d" % (i + 1), shutter_up(i), -2.0)
        w.save("shutter_knock_%d" % (i + 1), shutter_knock(i), -3.0)
