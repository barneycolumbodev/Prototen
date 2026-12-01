#!/usr/bin/env python3
"""Synthesizes the Clinch's sounds (docs/design.md §5.7c; no third-party audio, see CREDITS.md).

Grounded hardware (CLAUDE.md §1): the GS-2's left hand closing on a collar,
the MR clutch in its finger joints locking (a hard servo chunk, the fluid
stiffening), cloth and leather bunching in the fist, the forearm actuators
heaving a man off his feet. Mid-low weight (150-1200 Hz) so it reads on a
phone speaker.

Banks:
- clinch_lock_1..2       : MR clutch lock: servo whine cut off by a hard mechanical chunk
- clinch_grab_1..3       : cloth and leather bunched in a closing fist
- clinch_check_1..2      : the Collar Check: a palm-heel thud into a chest, a grunt of air
- clinch_heave_1..3      : actuators heaving: a hydraulic surge and a rush of air
- clinch_overcharge_1    : the actuators past their rating: a rising whine and a crack
- clinch_spike_1..3      : head-first into the floor: a deep crunch, a body slap, grit
- clinch_spring_1..2     : boots driven off a chest: a double thump and a push of air
- clinch_surf_1..2       : a body dragged face-down at speed: a long scrape
- clinch_knife_1..2      : the KB-1 into a neck: a short wet punch and a gurgle
- clinch_hiss_1          : a punctured aerosol can venting (1.2 s, the cook-off's fuse)
- clinch_thoonk_1        : a 40 mm shell rammed into a vest by hand: a hollow thoonk
- clinch_beep_1          : its armed fuze: a short, hard electronic beep
- clinch_crunch_1..3     : a thrown man breaking on a wall or the floor (2026-11-29): a body
                           slam, a cluster of bone snaps, a grinding crackle, a wet squelch
- clinch_knee_1..2       : a boot stamped into the back of a knee: a dull thwack and a pop

Usage: python3 raw_assets/audio/build_clinch_sfx.py [out_dir]  (default assets/audio/sfx)
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.argv = sys.argv[:2]
import build_weapon_sfx as w  # noqa: E402

w.rng = np.random.default_rng(2811)
SR = w.SR


def sweep(sec, f0, f1, tau, attack, decay, amp=1.0):
    x = w.t(sec)
    f = f1 + (f0 - f1) * np.exp(-x / max(tau, 1e-4))
    return np.sin(2.0 * np.pi * np.cumsum(f) / SR) * w.env(sec, attack, decay) * amp


def grains(sec, density, lo, hi):
    n = int(sec * SR)
    g = (w.rng.random(n) > density).astype(float) * w.rng.standard_normal(n)
    return w.band(g, lo, hi, order=2)


def lock(v):
    sec = 0.36
    # A short servo whine closing the fingers, cut off by the clutch locking.
    x = w.t(sec)
    f = 620 + 900 * np.clip(x / 0.07, 0, 1) + 40 * v
    whine = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.clip(x / 0.01, 0, 1) * (x < 0.075) * 0.22
    chunk = w.band(w.noise(sec), 160, 1300, order=3) * w.env(sec, 0.0008, 0.03) * 1.5
    body = sweep(sec, 210 + 10 * v, 70, 0.02, 0.001, 0.06, 1.0)
    latch = w.click(0.05, (1600, 2500, 3700), 0.01, 2000) * 0.6
    # The fluid stiffening: a brief low hydraulic squeeze after the lock.
    squeeze = w.band(w.noise(sec), 90, 420, order=2) * w.env(sec, 0.01, 0.09) * 0.4
    mix = w.at(sec, (0.0, whine), (0.075, chunk), (0.075, body), (0.078, latch), (0.085, squeeze))
    return np.tanh(mix * 1.3)


def grab(v):
    sec = 0.3
    # Fabric and leather crushed in the fist: dense mid noise bursts with a soft attack.
    rustle = w.band(w.noise(sec), 900, 4200, order=2) * w.env(sec, 0.008, 0.06) * 0.8
    creak = grains(sec, 0.985, 600, 2400) * w.env(sec, 0.02, 0.09) * 1.2
    thump = w.band(w.noise(sec), 120, 600, order=2) * w.env(sec, 0.002, 0.03) * 0.7
    mix = w.at(sec, (0.0, thump), (0.004 * v, rustle), (0.02, creak))
    return np.tanh(mix * 1.1)


def check(v):
    sec = 0.34
    thud = w.band(w.noise(sec), 90, 700, order=3) * w.env(sec, 0.001, 0.04) * 1.6
    sub = sweep(sec, 120 + 8 * v, 45, 0.03, 0.001, 0.08, 1.1)
    plate = w.band(w.noise(sec), 700, 2600, order=2) * w.env(sec, 0.0008, 0.015) * 0.5
    # The wind knocked out of him.
    air = w.band(w.noise(sec), 300, 1500, order=2) * w.env(sec, 0.02, 0.07) * 0.35
    mix = w.at(sec, (0.0, sub), (0.0, thud), (0.002, plate), (0.03, air))
    return np.tanh(mix * 1.4)


def heave(v):
    sec = 0.5
    x = w.t(sec)
    # Hydraulic surge: a falling-then-rising low tone under a strained hiss.
    f = 95 + 60 * np.sin(np.clip(x / 0.25, 0, 1) * np.pi) + 6 * v
    surge = np.sin(2 * np.pi * np.cumsum(f) / SR) * w.env(sec, 0.02, 0.16) * 0.9
    hiss = w.band(w.noise(sec), 1800, 6500, order=2) * w.env(sec, 0.01, 0.08) * 0.35
    rush = w.band(w.noise(sec), 250, 1400, order=2) * (np.clip(x / 0.12, 0, 1) ** 1.5) * np.exp(-np.maximum(x - 0.12, 0) / 0.12) * 1.0
    knock = w.band(w.noise(sec), 140, 900, order=3) * w.env(sec, 0.001, 0.025) * 0.9
    mix = w.at(sec, (0.0, knock), (0.0, surge), (0.01, rush), (0.02, hiss))
    return np.tanh(mix * 1.2)


def overcharge():
    sec = 0.6
    x = w.t(sec)
    f = 300 + 2600 * (x / sec) ** 1.6
    whine = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.clip(x / 0.05, 0, 1) * (x < 0.42) * 0.35
    whine += np.sin(2 * np.pi * np.cumsum(f * 1.5) / SR) * np.clip(x / 0.05, 0, 1) * (x < 0.42) * 0.12
    crack = w.band(w.noise(sec), 400, 5000, order=2) * w.env(sec, 0.0005, 0.03) * 1.4
    boom = sweep(sec, 90, 35, 0.05, 0.001, 0.12, 1.2)
    mix = w.at(sec, (0.0, whine), (0.42, crack), (0.42, boom))
    return np.tanh(mix * 1.3)


def spike(v):
    sec = 0.6
    sub = sweep(sec, 75 + 4 * v, 24, 0.05, 0.001, 0.16, 1.5)
    crunch = (w.band(w.noise(sec), 500, 3800, order=2) * 0.7 + grains(sec, 0.95, 900, 6000) * 1.4) * w.env(sec, 0.0008, 0.045)
    slap = w.band(w.noise(sec), 200, 1500, order=3) * w.env(sec, 0.001, 0.03) * 1.3
    grit = grains(sec, 0.985, 1500, 7000) * w.env(sec, 0.02, 0.18) * 0.5
    mix = w.at(sec, (0.0, sub), (0.0, crunch), (0.012 + 0.004 * v, slap), (0.03, grit))
    return np.tanh(mix * 1.5)


def spring(v):
    sec = 0.4
    a = w.band(w.noise(sec), 110, 800, order=3) * w.env(sec, 0.001, 0.035) * 1.4
    b = w.band(w.noise(sec), 140, 900, order=3) * w.env(sec, 0.001, 0.03) * 1.1
    sub = sweep(sec, 140, 50, 0.025, 0.001, 0.07, 0.9)
    air = w.band(w.noise(sec), 400, 2400, order=2) * w.env(sec, 0.02, 0.09) * 0.45
    mix = w.at(sec, (0.0, sub), (0.0, a), (0.018 + 0.004 * v, b), (0.03, air))
    return np.tanh(mix * 1.3)


def surf(v):
    sec = 1.1
    x = w.t(sec)
    shape = np.clip(x / 0.05, 0, 1) * np.exp(-np.maximum(x - 0.35, 0) / 0.35)
    scrape = (w.band(w.noise(sec), 300, 2200, order=2) * 0.8 + grains(sec, 0.96, 1200, 6500) * 1.0) * shape
    # Cloth and buttons dragging: a rough flutter.
    flutter = w.band(w.noise(sec), 120, 500, order=2) * (0.6 + 0.4 * np.sin(2 * np.pi * (23 + 2 * v) * x)) * shape * 0.6
    mix = w.at(sec, (0.0, scrape), (0.0, flutter))
    return np.tanh(mix * 1.1)


def knife(v):
    sec = 0.45
    punch = w.band(w.noise(sec), 180, 1100, order=3) * w.env(sec, 0.0008, 0.025) * 1.2
    wet = w.band(w.noise(sec), 500, 2600, order=2) * w.env(sec, 0.005, 0.05) * 0.6
    x = w.t(sec)
    # A gurgle: low bubbles amplitude-modulated.
    gurgle = w.band(w.noise(sec), 150, 700, order=2) * (0.5 + 0.5 * np.sin(2 * np.pi * (14 + 3 * v) * x) ** 2) \
        * np.clip((x - 0.08) / 0.05, 0, 1) * np.exp(-np.maximum(x - 0.1, 0) / 0.12) * 0.7
    mix = w.at(sec, (0.0, punch), (0.006, wet), (0.0, gurgle))
    return np.tanh(mix * 1.2)


def hiss():
    sec = 1.25
    x = w.t(sec)
    shape = np.clip(x / 0.03, 0, 1) * (0.85 + 0.15 * np.sin(2 * np.pi * 7 * x))
    jet = w.band(w.noise(sec), 2200, 9000, order=2) * shape * 0.9
    body = w.band(w.noise(sec), 700, 2200, order=2) * shape * 0.35
    pop = w.click(0.04, (2400, 3600, 5200), 0.008, 2600) * 0.8
    mix = w.at(sec, (0.0, pop), (0.005, jet), (0.005, body))
    return np.tanh(mix * 1.0)


def thoonk():
    sec = 0.4
    hollow = w.partials(sec, (180, 362, 545), (0.05, 0.03, 0.02), (1.0, 0.45, 0.2), detune=0.01)
    hollow *= w.env(sec, 0.002, 0.08)
    knock = w.band(w.noise(sec), 250, 1600, order=3) * w.env(sec, 0.0008, 0.02) * 0.9
    cloth = w.band(w.noise(sec), 1000, 4000, order=2) * w.env(sec, 0.01, 0.05) * 0.3
    mix = w.at(sec, (0.0, knock), (0.0, hollow), (0.012, cloth))
    return np.tanh(mix * 1.3)


def beep():
    sec = 0.09
    x = w.t(sec)
    tone = (np.sign(np.sin(2 * np.pi * 2900 * x)) * 0.5 + np.sin(2 * np.pi * 2900 * x) * 0.5)
    shape = np.clip(x / 0.002, 0, 1) * (x < 0.07) * np.clip((0.07 - x) / 0.004, 0, 1)
    return w.band(tone * shape, 600, 9000, order=2)


def snaps(sec, count, spread, v):
    """A cluster of sharp bone snaps: each a 2-6 ms broadband crack with a short dry resonance."""
    out = np.zeros(int(sec * SR))
    for k in range(count):
        off = spread * (k / max(count - 1, 1)) ** 1.4 + w.rng.uniform(0, 0.004)
        nz = w.band(w.noise(w.rng.uniform(0.002, 0.006)), 1400, 9000, order=2)
        crack = nz * np.exp(-np.arange(len(nz)) / (0.0012 * SR))
        f = w.rng.uniform(1800, 3600) + 120 * v
        rn = int(0.03 * SR)
        ring = np.sin(2 * np.pi * f * np.arange(rn) / SR) * np.exp(-np.arange(rn) / (0.004 * SR)) * 0.5
        g = w.rng.uniform(0.6, 1.0) * (1.0 - 0.35 * k / max(count, 1))
        i = int(off * SR)
        for sig in (crack * 1.6, ring):
            m = min(len(sig), len(out) - i)
            if m > 0:
                out[i:i + m] += sig[:m] * g
    return out


def crunch(v):
    sec = 0.95
    slam = sweep(sec, 95 + 6 * v, 32, 0.035, 0.0008, 0.11, 1.7)
    slap = w.band(w.noise(sec), 220, 1600, order=3) * w.env(sec, 0.0006, 0.028) * 1.5
    knock = w.band(w.noise(sec), 140, 900, order=2) * w.env(sec, 0.0005, 0.018) * 0.9
    bone = snaps(0.2, 5 + v, 0.055 + 0.01 * v, v) * 1.25
    grind = grains(sec, 0.993, 800, 5200) * w.env(sec, 0.01, 0.07) * 0.9
    wet_n = int(0.22 * SR)
    wet = w.band(w.noise(0.22), 300, 2200, order=2) * w.env(0.22, 0.004, 0.05) * (1 + 0.5 * np.sin(2 * np.pi * (21 + 3 * v) * w.t(0.22)))
    settle = w.band(w.noise(sec), 90, 700, order=2) * w.env(sec, 0.06, 0.16) * 0.25
    mix = w.at(sec, (0.0, slam), (0.0, slap), (0.002, knock), (0.004, bone), (0.012, grind), (0.018, wet[:wet_n] * 0.9), (0.12, settle))
    return np.tanh(mix * 1.45)


def knee(v):
    sec = 0.32
    thwack = w.band(w.noise(sec), 120, 900, order=3) * w.env(sec, 0.0008, 0.03) * 1.5
    body = sweep(sec, 150 + 10 * v, 55, 0.02, 0.001, 0.05, 0.9)
    pop = snaps(0.06, 2, 0.012, v) * 0.6
    cloth = w.band(w.noise(sec), 900, 4000, order=2) * w.env(sec, 0.004, 0.04) * 0.35
    mix = w.at(sec, (0.0, thwack), (0.0, body), (0.006, pop), (0.0, cloth))
    return np.tanh(mix * 1.4)


def main():
    os.makedirs(w.OUT, exist_ok=True)
    for i in range(1, 3):
        w.save(f"clinch_lock_{i}", lock(i), peak_db=-1.5)
        w.save(f"clinch_check_{i}", check(i), peak_db=-1.0)
        w.save(f"clinch_spring_{i}", spring(i), peak_db=-1.5)
        w.save(f"clinch_surf_{i}", surf(i), peak_db=-3.0)
        w.save(f"clinch_knife_{i}", knife(i), peak_db=-3.0)
    for i in range(1, 4):
        w.save(f"clinch_grab_{i}", grab(i), peak_db=-4.0)
        w.save(f"clinch_heave_{i}", heave(i), peak_db=-1.5)
        w.save(f"clinch_spike_{i}", spike(i), peak_db=-0.5)
    w.save("clinch_overcharge_1", overcharge(), peak_db=-2.0)
    w.save("clinch_hiss_1", hiss(), peak_db=-4.0)
    w.save("clinch_thoonk_1", thoonk(), peak_db=-1.5)
    w.save("clinch_beep_1", beep(), peak_db=-6.0)
    # Added 2026-11-29, after the rest so the earlier banks come out the same.
    for i in range(1, 4):
        w.save(f"clinch_crunch_{i}", crunch(i), peak_db=-0.3)
    for i in range(1, 3):
        w.save(f"clinch_knee_{i}", knee(i), peak_db=-1.0)
    print(f"clinch sfx written to {w.OUT}")


if __name__ == "__main__":
    main()
