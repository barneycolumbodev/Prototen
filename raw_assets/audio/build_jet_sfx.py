#!/usr/bin/env python3
"""Synthesizes the jet troopers' sounds (docs/design.md §8.8f; no third-party audio, see CREDITS.md).

Two hobby turbojets on a man's back: a hard, tearing roar with a turbine's whine riding on top, never quite steady.

- jet_thrust_1: the engines at a hover, a seamless 2 s loop (the game sets its volume and pitch by the thrust).
- jet_ignite_1..3: the burn: a starter's chirp, a gulp of fuel catching, the roar rising.
- jet_dive_1: falling in with the engines cut: wind and a falling whistle, the burn's crackle at the end.
- jet_land_1..2: the superhero landing: a slam into the ground, grit, the frame's struts taking it.
- jet_sputter_1..3: an engine choking: coughs, a pop, the whine dropping.
- jet_spinout_1..2: the runaway: one engine screaming up in pitch, the other dead, grinding metal.
- jet_pack_hit_1..3: a round into the pack: a dull steel knock and a hiss.
- jet_short_1..2: the control box shorting out: an electric snap and a buzz dying.
- jet_kick_hit_1..2: his boots into the operative: a heavy body blow, a crunch, air knocked out.

Usage: python3 raw_assets/audio/build_jet_sfx.py [out_dir]  (default assets/audio/sfx)
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.argv = sys.argv[:2]
import build_weapon_sfx as w  # noqa: E402

w.rng = np.random.default_rng(1404)
SR = w.SR


def flutter(sec, lo, hi, depth):
    m = w.band(w.noise(sec), lo, hi)
    m = m / (np.max(np.abs(m)) + 1e-6)
    return 1.0 + depth * m


def whine(sec, f0, f1=None, harm=(1.0, 0.45, 0.2), wobble=0.006):
    """Turbine tone sweeping f0 -> f1, with harmonics and a little pitch wobble."""
    x = w.t(sec)
    f = np.linspace(f0, f1 if f1 else f0, len(x)) * (1 + wobble * w.band(w.noise(sec), 2, 9) * 8)
    ph = 2 * np.pi * np.cumsum(f) / SR
    return sum(a * np.sin((k + 1) * ph) for k, a in enumerate(harm))


def roar(sec, lo=90, hi=2600):
    """Combustion roar: broadband noise with a rough low end and crackle."""
    body = w.band(w.noise(sec), lo, hi) * flutter(sec, 4, 18, 0.35)
    low = w.band(w.noise(sec), 35, 160) * flutter(sec, 2, 7, 0.5) * 1.4
    imp = (w.rng.random(int(sec * SR)) < 60.0 / SR).astype(float) * w.rng.standard_normal(int(sec * SR))
    crackle = w.band(imp, 1200, 7000) * 3.0
    return body + low + crackle


def thrust_loop():
    sec, xf = 2.0, 0.25
    total = sec + xf
    s = roar(total) * 1.0 + whine(total, 3150) * 0.06 + whine(total, 1320, harm=(1.0, 0.3)) * 0.05
    s += w.band(w.noise(total), 5000, 12000) * 0.12  # the jet's hiss
    # Seamless: crossfade the tail over the head.
    n, k = int(sec * SR), int(xf * SR)
    out = s[:n].copy()
    fade = np.linspace(0, 1, k)
    out[:k] = out[:k] * fade + s[n:n + k] * (1 - fade)
    return out


def ignite(v):
    sec = 1.1
    x = w.t(sec)
    chirp = whine(0.35, 900 + 80 * v, 2600, harm=(1.0, 0.3)) * np.exp(-w.t(0.35) / 0.2) * 0.12
    gulp = w.band(w.noise(0.25), 60, 500) * w.env(0.25, 0.01, 0.08) * 2.2
    rise = np.clip(x / 0.35, 0, 1) ** 1.5 * np.exp(-np.maximum(x - 0.55, 0) / 0.35)
    r = roar(sec) * rise * 1.2 + whine(sec, 2200, 3300 + 120 * v) * rise * 0.07
    return w.at(sec, (0.0, chirp), (0.12, gulp), (0.1, r[:int((sec - 0.1) * SR)]))


def dive():
    sec = 1.6
    x = w.t(sec)
    wind = w.band(w.noise(sec), 250, 3000) * np.clip(x / 0.6, 0, 1) * 0.9
    whistle = whine(sec, 1900, 900, harm=(1.0,), wobble=0.02) * np.clip(x / 0.4, 0, 1) * 0.05
    return wind + whistle


def land(v):
    sec = 1.3
    thud = w.band(w.noise(0.4), 25, 220) * w.env(0.4, 0.002, 0.11) * 3.5
    sub = np.sin(2 * np.pi * np.cumsum(np.linspace(70, 32, int(0.5 * SR))) / SR) * w.env(0.5, 0.002, 0.16) * 1.6
    crack = w.band(w.noise(0.08), 900, 6000) * w.env(0.08, 0.0005, 0.02) * 1.4
    grit = w.band(w.noise(0.9), 1500, 8000) * w.env(0.9, 0.02, 0.25) * 0.35
    strut = w.partials(0.5, (310 + 15 * v, 740, 1260), (0.08, 0.05, 0.03), (0.4, 0.25, 0.15), detune=0.02)
    hiss = w.band(w.noise(0.6), 3000, 10000) * w.env(0.6, 0.05, 0.18) * 0.3
    return w.at(sec, (0.0, thud), (0.0, sub), (0.0, crack), (0.02, grit), (0.03, strut), (0.18, hiss))


def sputter(v):
    sec = 0.9
    parts = []
    tt = 0.0
    for k in range(3 + v):
        c = w.band(w.noise(0.07), 80, 1800) * w.env(0.07, 0.002, 0.025) * (1.4 - 0.2 * k)
        parts.append((tt, c))
        tt += w.rng.uniform(0.06, 0.16)
    pop = w.band(w.noise(0.05), 200, 4000) * w.env(0.05, 0.0005, 0.012) * 2.0
    wd = whine(0.8, 3000, 1100) * np.exp(-w.t(0.8) / 0.35) * 0.06
    return w.at(sec, *parts, (tt, pop), (0.05, wd))


def spinout(v):
    sec = 1.8
    x = w.t(sec)
    scream = whine(sec, 2600, 5200 + 300 * v, harm=(1.0, 0.5, 0.3), wobble=0.03) * 0.09 * np.clip(x / 0.1, 0, 1)
    r = roar(sec, 150, 4000) * (0.8 + 0.4 * np.sin(2 * np.pi * 3.2 * x))
    grind = w.band(w.noise(sec), 2000, 6000) * flutter(sec, 10, 40, 0.8) * 0.3
    return scream + r * 0.9 + grind


def pack_hit(v):
    sec = 0.5
    knock = w.band(w.noise(0.06), 200, 2500) * w.env(0.06, 0.0005, 0.015) * 1.6
    body = w.partials(0.3, (420 + 40 * v, 1030, 1810), (0.05, 0.03, 0.02), (0.5, 0.3, 0.2), detune=0.03)
    hiss = w.band(w.noise(0.45), 3500, 11000) * w.env(0.45, 0.01, 0.15) * (0.25 + 0.1 * v)
    return w.at(sec, (0.0, knock), (0.0, body), (0.02, hiss))


def short(v):
    sec = 0.9
    x = w.t(sec)
    snap = w.band(w.noise(0.03), 2000, 12000) * w.env(0.03, 0.0002, 0.006) * 2.0
    buzz_f = 120 if v == 1 else 100
    buzz = np.sign(np.sin(2 * np.pi * buzz_f * x)) * w.band(w.noise(sec), 400, 5000) * 0.5
    buzz *= np.exp(-x / 0.25) * (w.rng.random(len(x)) < 0.9)
    zaps = (w.rng.random(len(x)) < 25.0 / SR).astype(float) * np.exp(-x / 0.3)
    zaps = w.band(zaps * w.rng.standard_normal(len(x)), 3000, 12000) * 6.0
    return w.at(sec, (0.0, snap), (0.0, buzz), (0.0, zaps))


def kick_hit(v):
    sec = 0.7
    thump = w.band(w.noise(0.25), 30, 300) * w.env(0.25, 0.001, 0.06) * 3.2
    slap = w.band(w.noise(0.05), 600, 4500) * w.env(0.05, 0.0005, 0.012) * 1.6
    crunch = w.band(w.noise(0.12), 1500, 6000) * w.env(0.12, 0.002, 0.03) * (0.6 + 0.2 * v)
    sub = np.sin(2 * np.pi * np.cumsum(np.linspace(80, 40, int(0.3 * SR))) / SR) * w.env(0.3, 0.001, 0.09) * 1.2
    air = w.band(w.noise(0.35), 300, 2500) * w.env(0.35, 0.02, 0.1) * 0.35
    return w.at(sec, (0.0, thump), (0.0, slap), (0.008, crunch), (0.0, sub), (0.06, air))


def write_all():
    out = sys.argv[1] if len(sys.argv) > 1 else "assets/audio/sfx"
    w.OUT = out
    os.makedirs(out, exist_ok=True)
    w.save("jet_thrust_1", thrust_loop(), -4)
    w.save("jet_dive_1", dive(), -4)
    for v in (1, 2, 3):
        w.save(f"jet_ignite_{v}", ignite(v), -2)
        w.save(f"jet_sputter_{v}", sputter(v), -3)
        w.save(f"jet_pack_hit_{v}", pack_hit(v), -3)
    for v in (1, 2):
        w.save(f"jet_land_{v}", land(v), -1)
        w.save(f"jet_spinout_{v}", spinout(v), -2)
        w.save(f"jet_short_{v}", short(v), -3)
        w.save(f"jet_kick_hit_{v}", kick_hit(v), -1)
    print(f"wrote jet sounds to {out}")


if __name__ == "__main__":
    write_all()
