#!/usr/bin/env python3
"""Synthesizes Red Teak's ambience (map 3; no third-party audio).

Seamless loops, built with the same helpers as build_ambience.py:
- amb_jungle_day: the bed everywhere: a wall of cicadas that swells and
  fades in waves, crickets, barbets knocking (took-took-took), a koel's
  rising "ko-EL", a gibbon pair whooping far off, wind in the canopy.
- amb_jungle_birds: nearer birds in the trees (positional).
- amb_generator: a single-cylinder 12 hp diesel generator (positional).
- amb_campfire: crackle, pops and the low roar of a wood fire (positional).
- amb_radio_vn: a cheap radio in the longhouse playing a slow bolero
  (a vibrato lead over plucked chords), with static (positional).
- amb_frogs: a frog chorus in the paddies (positional).
- amb_pump: the mine's two-stroke water pump and the gush of its hose.

Usage: python3 raw_assets/audio/build_jungle_ambience.py [out_dir]  (default assets/audio/sfx)
"""
import importlib.util
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
spec = importlib.util.spec_from_file_location("amb", os.path.join(HERE, "build_ambience.py"))
amb = importlib.util.module_from_spec(spec)
sys.argv = sys.argv[:2]
spec.loader.exec_module(amb)
SR = amb.SR
rng = np.random.default_rng(1207)
shaped_noise, place, save, pluck = amb.shaped_noise, amb.place, amb.save, amb.pluck


def tone(f, sec, amp_env=None):
    """A sine glide: f is an array of instantaneous frequencies (or a number)."""
    n = int(sec * SR)
    f = np.broadcast_to(np.asarray(f, float), (n,)) if np.ndim(f) == 0 else np.interp(np.arange(n), np.linspace(0, n - 1, len(f)), f)
    ph = 2 * np.pi * np.cumsum(f) / SR
    x = np.sin(ph) + 0.25 * np.sin(2 * ph)
    t = np.arange(n) / SR
    env = np.minimum(1, t / 0.015) * np.minimum(1, (sec - t) / 0.04) if amp_env is None else amp_env(t)
    return x * env


def cicadas(sec):
    n = int(sec * SR)
    t = np.arange(n) / SR
    x = np.zeros(n)
    for f0, f1, rate, ph in ((4200, 6800, 46.0, 0.0), (5200, 8200, 61.0, 1.3), (3300, 5200, 38.0, 2.2)):
        band = shaped_noise(sec, f0, f1)
        am = 0.55 + 0.45 * np.sin(2 * np.pi * rate * t + ph)
        # swells: the chorus rises and falls in waves (integer cycles per loop)
        swell = 0.35 + 0.65 * (0.5 + 0.5 * np.sin(2 * np.pi * t * round(sec / 9.0) / sec + ph)) ** 2
        x += band * am * swell
    return x / np.abs(x).max()


def crickets(sec, rate=4.0, f=4700):
    n = int(sec * SR)
    x = np.zeros(n)
    k = 0
    while k < sec:
        for c in range(3):
            place(x, int((k + c * 0.045) * SR), tone(f + rng.uniform(-60, 60), 0.03) * 0.6)
        k += 1.0 / rate * rng.uniform(0.9, 1.1)
    return x


def barbet(n_notes=10, f=720):
    out = np.zeros(int((n_notes * 0.38 + 0.3) * SR))
    for i in range(n_notes):
        place(out, int(i * 0.38 * SR), tone(np.linspace(f * 1.05, f * 0.92, 50), 0.09) * (0.8 + 0.2 * rng.random()))
    return out


def koel():
    """'ko-EL', each repeat higher, as the Asian koel does."""
    out = np.zeros(int(4.2 * SR))
    for i in range(4):
        base = 620 * (1.07 ** i)
        place(out, int(i * 1.0 * SR), tone(np.linspace(base, base * 0.95, 40), 0.18) * 0.6)
        place(out, int((i * 1.0 + 0.24) * SR), tone(np.linspace(base * 1.25, base * 1.5, 40), 0.32))
    return out


def gibbon():
    """A far gibbon's great call: whoops that rise and quicken."""
    out = np.zeros(int(6.0 * SR))
    tt = 0.0
    for i in range(9):
        lo, hi = 520 + i * 25, 1050 + i * 70
        d = 0.55 - i * 0.035
        f = np.concatenate([np.linspace(lo, hi, 60), np.linspace(hi, lo * 0.9, 30)])
        place(out, int(tt * SR), tone(f, d) * (0.5 + 0.05 * i))
        tt += d + 0.08
    return out


def birds_layer(sec, count, near=1.0):
    n = int(sec * SR)
    x = np.zeros(n)
    for _ in range(count):
        kind = rng.random()
        at = int(rng.uniform(0, sec) * SR)
        if kind < 0.35:
            b = barbet(int(rng.integers(6, 14)), rng.uniform(650, 820))
        elif kind < 0.6:
            b = koel()
        elif kind < 0.8:
            # a bulbul's bubbling phrase
            b = np.zeros(int(1.0 * SR))
            for j in range(6):
                f0 = rng.uniform(1500, 2600)
                place(b, int(j * 0.11 * SR), tone(np.linspace(f0, f0 * rng.uniform(0.8, 1.3), 30), 0.09) * 0.7)
        else:
            # a drongo's metallic chip
            b = np.zeros(int(0.5 * SR))
            for j in range(3):
                place(b, int(j * 0.13 * SR), tone(np.linspace(3200, 2400, 20), 0.05))
        place(x, at, b * near * rng.uniform(0.4, 1.0))
    return x


def jungle_day(sec=36.0):
    n = int(sec * SR)
    t = np.arange(n) / SR
    x = cicadas(sec) * 0.32
    x += crickets(sec) * 0.05
    birds = birds_layer(sec, 10, 0.45)
    # distance: soften the birds (a little low-pass, periodic)
    spec_ = np.fft.rfft(birds)
    f = np.fft.rfftfreq(n, 1 / SR)
    birds = np.fft.irfft(spec_ / (1 + (f / 4500) ** 2), n)
    x += birds
    g = np.zeros(n)
    place(g, int(sec * 0.55 * SR), gibbon() * 0.22)
    spec_ = np.fft.rfft(g)
    g = np.fft.irfft(spec_ / (1 + (f / 1800) ** 2), n)
    x += g
    wind = shaped_noise(sec, 120, 1800, tilt=-0.8) * (0.4 + 0.6 * (0.5 + 0.5 * np.sin(2 * np.pi * t * 3 / sec)))
    x += wind * 0.12
    return x


def generator(sec=6.0):
    n = int(sec * SR)
    t = np.arange(n) / SR
    rpm_hz = 25.0  # firing pulses (1500 rpm, 4-stroke single: 12.5 Hz... ×2 for the knock)
    x = np.zeros(n)
    period = int(SR / rpm_hz)
    pulse = np.exp(-np.arange(period) / SR * 70) * np.sin(2 * np.pi * 70 * np.arange(period) / SR)
    for k in range(0, n, period):
        place(x, k, pulse * rng.uniform(0.85, 1.0))
    x += np.sin(2 * np.pi * rpm_hz * t) * 0.3 + np.sin(2 * np.pi * rpm_hz * 2 * t) * 0.15
    mech = shaped_noise(sec, 800, 5000) * (0.5 + 0.5 * np.sin(2 * np.pi * rpm_hz * t) ** 2)
    return x + mech * 0.18 + shaped_noise(sec, 60, 400) * 0.15


def campfire(sec=10.0):
    n = int(sec * SR)
    x = shaped_noise(sec, 40, 700, tilt=-1.0) * 0.35
    for _ in range(int(sec * 14)):
        at = int(rng.uniform(0, sec) * SR)
        L = int(rng.uniform(0.002, 0.012) * SR)
        c = rng.standard_normal(L) * np.exp(-np.arange(L) / L * 4) * rng.uniform(0.2, 1.0)
        place(x, at, c)
    for _ in range(int(sec * 0.6)):
        at = int(rng.uniform(0, sec) * SR)
        L = int(0.05 * SR)
        place(x, at, rng.standard_normal(L) * np.exp(-np.arange(L) / L * 9) * 1.6)
    return x


def radio_vn(sec=20.0):
    """A slow bolero: plucked A-minor chords on the beat, a sung-like vibrato lead."""
    n = int(sec * SR)
    t = np.arange(n) / SR
    buf = np.zeros(n)
    chords = [(220.0, 261.63, 329.63), (196.0, 246.94, 293.66), (174.61, 220.0, 261.63), (164.81, 207.65, 246.94)]
    beat = 0.6
    for bar in range(int(sec / (beat * 4))):
        ch = chords[bar % 4]
        for b in range(4):
            at = int((bar * 4 + b) * beat * SR)
            for k, f in enumerate(ch):
                place(buf, at + int(k * 0.02 * SR), pluck(f * (2 if b % 2 else 1), 0.5) * 0.25)
    melody = [(0, 440.0, 1.6), (1.8, 493.88, 0.6), (2.4, 523.25, 1.8), (4.8, 493.88, 1.2), (6.0, 440.0, 0.6), (6.6, 392.0, 2.4),
              (9.6, 349.23, 1.2), (10.8, 392.0, 0.6), (11.4, 440.0, 2.4), (14.4, 329.63, 1.2), (15.6, 392.0, 0.6), (16.2, 440.0, 3.0)]
    for at, f, d in melody:
        tt = np.arange(int(d * SR)) / SR
        vib = f * (1 + 0.012 * np.sin(2 * np.pi * 5.5 * tt) * np.minimum(1, tt / 0.4))
        env = np.minimum(1, tt / 0.08) * np.minimum(1, (d - tt) / 0.25)
        ph = 2 * np.pi * np.cumsum(vib) / SR
        v = (np.sin(ph) + 0.4 * np.sin(2 * ph) + 0.2 * np.sin(3 * ph)) * env * 0.35
        place(buf, int(at * SR), v)
    spec_ = np.fft.rfft(buf)
    f = np.fft.rfftfreq(n, 1 / SR)
    spec_ *= 1 / (1 + (500 / np.maximum(f, 1)) ** 4) / (1 + (f / 3200) ** 4)
    x = np.tanh(np.fft.irfft(spec_, n) * 3.0) * 0.6
    return x + shaped_noise(sec, 2500, 9000) * 0.03 * (0.6 + 0.4 * np.sin(2 * np.pi * t * 2 / sec))


def frogs(sec=12.0):
    n = int(sec * SR)
    x = np.zeros(n)
    for _ in range(int(sec * 5)):
        at = int(rng.uniform(0, sec) * SR)
        f0 = rng.uniform(280, 650)
        d = rng.uniform(0.12, 0.35)
        tt = np.arange(int(d * SR)) / SR
        pulses = 0.5 + 0.5 * np.sign(np.sin(2 * np.pi * rng.uniform(18, 34) * tt))
        v = np.sin(2 * np.pi * f0 * tt) * pulses * np.minimum(1, tt / 0.01) * np.minimum(1, (d - tt) / 0.03)
        place(x, at, v * rng.uniform(0.3, 1.0))
    return x + shaped_noise(sec, 200, 1200) * 0.05


def pump(sec=6.0):
    n = int(sec * SR)
    t = np.arange(n) / SR
    rate = 40.0
    x = np.zeros(n)
    period = int(SR / rate)
    pulse = np.exp(-np.arange(period) / SR * 120) * rng.standard_normal(period)
    for k in range(0, n, period):
        place(x, k, pulse * rng.uniform(0.7, 1.0))
    x += np.sin(2 * np.pi * rate * t) * 0.25
    gush = shaped_noise(sec, 300, 6000, tilt=-0.4) * (0.8 + 0.2 * np.sin(2 * np.pi * t * 1.5))
    return x * 0.6 + gush * 0.35


if __name__ == "__main__":
    save("amb_jungle_day", jungle_day(), -4.0)
    save("amb_jungle_birds", birds_layer(20.0, 9, 1.0) + crickets(20.0) * 0.03, -4.0)
    save("amb_generator", generator(), -4.0)
    save("amb_campfire", campfire(), -4.0)
    save("amb_radio_vn", radio_vn(), -5.0)
    save("amb_frogs", frogs(), -4.0)
    save("amb_pump", pump(), -4.0)
