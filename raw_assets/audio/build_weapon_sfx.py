#!/usr/bin/env python3
"""Shared synthesis helpers, optional synthetic pistol report and game Foley.

Rebuild shared handling, equipment, movement, surface impact and UI sounds
from Sound reels in sound/ and CC0 recordings in fetched/. Uses NumPy, SciPy and FFmpeg.
Use build_real_guns_sfx.py for reports and build_metal_sfx.py for casings.

Usage: python3 raw_assets/audio/build_weapon_sfx.py [out_dir]  (default assets/audio/sfx)
"""
import os, sys
import numpy as np
from scipy import signal
from scipy.io import wavfile

SR = 44100
OUT = sys.argv[1] if len(sys.argv) > 1 else "assets/audio/sfx"
rng = np.random.default_rng(57)


def t(sec):
    return np.arange(int(sec * SR)) / SR


def noise(sec):
    return rng.standard_normal(int(sec * SR))


def env(sec, attack, decay, curve=1.0):
    x = t(sec)
    a = np.clip(x / max(attack, 1e-5), 0, 1)
    return a * np.exp(-np.maximum(x - attack, 0) / decay) ** curve


def band(x, lo, hi, order=2):
    nyq = SR / 2
    if lo <= 0:
        b, a = signal.butter(order, hi / nyq, "low")
    elif hi >= nyq:
        b, a = signal.butter(order, lo / nyq, "high")
    else:
        b, a = signal.butter(order, [lo / nyq, hi / nyq], "band")
    return signal.lfilter(b, a, x)


def partials(sec, freqs, decays, amps=None, detune=0.0):
    x = t(sec)
    out = np.zeros_like(x)
    amps = amps or [1.0] * len(freqs)
    for f, d, a in zip(freqs, decays, amps):
        f2 = f * (1 + rng.uniform(-detune, detune))
        out += a * np.sin(2 * np.pi * f2 * x + rng.uniform(0, 6.28)) * np.exp(-x / d)
    return out


def at(total_sec, *parts):
    """Mix (offset_sec, signal) pairs into one buffer."""
    out = np.zeros(int(total_sec * SR))
    for off, sig in parts:
        i = int(off * SR)
        n = min(len(sig), len(out) - i)
        if n > 0:
            out[i:i + n] += sig[:n]
    return out


def click(sec=0.03, freqs=(3100, 4700, 6900), decay=0.012, bright=3000):
    tr = band(noise(sec), bright, SR / 2) * env(sec, 0.0002, 0.002)
    ring = partials(sec, freqs, [decay] * len(freqs), [1, 0.7, 0.5], detune=0.03)
    return tr * 0.8 + ring * 0.35


# Keep the enemy synth from overwriting the damped build_metal_sfx.py takes.
REPLACED = {"ricochet_1", "ricochet_2", "ricochet_3"}


def save(name, x, peak_db=-1.0):
    if name in REPLACED:
        return
    x = x - np.mean(x)
    # Short fades so nothing clicks at the edges.
    fade = min(len(x) // 4, int(0.004 * SR))
    if fade > 0:
        x[-fade:] *= np.linspace(1, 0, fade)
    x = x / (np.max(np.abs(x)) + 1e-9) * 10 ** (peak_db / 20)
    wavfile.write(os.path.join(OUT, name + ".wav"), SR, (x * 32767).astype(np.int16))


def shot(variant):
    sec = 0.42
    # Supersonic crack: short N-wave-like burst, very bright.
    crack = band(noise(0.04), 2500, 11000) * env(0.04, 0.0003, 0.006)
    nwave = np.concatenate([np.linspace(1, -1, int(0.0009 * SR)), np.zeros(10)])
    # Suppressed blast: the "pfft" and a soft low thump.
    pfft = band(noise(0.15), 350, 2600) * env(0.15, 0.001, 0.035)
    thump = band(noise(0.2), 40, 420) * env(0.2, 0.002, 0.05)
    sub = np.sin(2 * np.pi * np.cumsum(np.linspace(85, 42, int(0.18 * SR))) / SR) * env(0.18, 0.002, 0.06)
    # Mechanism: slide back, then slams forward (the loudest part of a suppressed pistol).
    mech1 = click(0.05, (2900 + variant * 60, 4400, 6600), 0.01)
    mech2 = click(0.07, (2100 + variant * 40, 3500, 5200), 0.02, bright=1800) * 1.2
    return at(sec, (0.0, nwave * 0.9), (0.0, crack * 1.4), (0.001, pfft * 1.1), (0.0, thump * 1.3),
              (0.0, sub * 0.9), (0.008, mech1 * 0.55), (0.048, mech2 * 0.65))


def tail():
    sec = 1.4
    base = band(noise(sec), 250, 3200) * env(sec, 0.01, 0.32)
    refl = at(sec, *[(d, band(noise(0.03), 1500, 7000) * env(0.03, 0.0005, 0.008) * g)
                     for d, g in ((0.011, 0.6), (0.023, 0.45), (0.037, 0.35), (0.058, 0.25), (0.083, 0.18))])
    return base * 0.5 + refl


def write_all():
    os.makedirs(OUT, exist_ok=True)
    # Since 2026-11-27 the shot and tail come from real recordings
    # (build_real_guns_sfx.py); these synthesized ones are only written
    # with SYNTH_SHOT=1 in the environment, for comparison.
    if os.environ.get("SYNTH_SHOT"):
        for v in (1, 2, 3):
            save(f"shot_{v}", shot(v))
        save("tail_1", tail(), -4)
        snap = click(0.12, (2200, 3550, 5300), 0.045, bright=2000)
        thunk = band(noise(0.1), 80, 600) * env(0.1, 0.001, 0.025)
        save("slide_release_1", at(0.2, (0, snap * 1.2), (0, thunk)), -3)
    # Rebuild shared gear, reloads, movement, contacts, controls and confirms.
    # Rebuild the dependent banks afterwards in order: Fenrir, HK-09, HK-12.
    import build_contact_sfx
    import build_footstep_sfx
    import build_handling_sfx
    import build_impact_sfx
    import build_ui_sfx
    for module in (build_contact_sfx, build_impact_sfx, build_footstep_sfx, build_handling_sfx, build_ui_sfx):
        module.write_all(OUT)
    print("wrote", len([f for f in os.listdir(OUT) if f.endswith(".wav")]), "sounds to", OUT)


if __name__ == "__main__":
    write_all()
