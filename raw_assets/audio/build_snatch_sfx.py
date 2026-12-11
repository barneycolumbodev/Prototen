#!/usr/bin/env python3
"""Synthesizes sound banks for the Snatch mechanic and first-person melee weapons
(Fire Axe and Chinese Cleaver; docs/design.md §5.7d).

Output: assets/audio/sfx/
  snatch_pop_1..3.wav       metallic knock + airborne spinning whistle when an enemy is disarmed
  snatch_catch_1..3.wav     prosthetic MR-hand slap + crisp mechanical weapon lock
  snatch_toss_1..3.wav      snappy discard flick of a spent stolen weapon
  axe_swing_1..3.wav        heavy top-weighted air cleave
  axe_power_1..2.wav        deep overhead wind-cutting roar
  axe_hit_1..3.wav          heavy wet chop + dull bone crunch
  axe_embed_1..2.wav        deep collarbone/shoulder sink-in THUNK-CRACK
  axe_wrench_1..2.wav       brutal wrench-out bone rip + pressurized arterial shower
  cleaver_swing_1..3.wav    fast broad-blade horizontal slice
  cleaver_chop_1..3.wav     sharp butcher's cleave SHLACK-CRACK
  cleaver_embed_1..2.wav    deep ribcage bite-in THWACK-SQUELCH
  cleaver_rip_1..2.wav      horizontal tearing rip-free + blood gush
  melee_throw_1..3.wav      whirling end-over-end thrown blade whoosh
  melee_stick_flesh_1..2.wav heavy buried impact into flesh/bone
  melee_stick_world_1..2.wav sharp metallic bite + handle thrum into wall/wood

Run: python3 raw_assets/audio/build_snatch_sfx.py
"""
import os
import wave
import numpy as np
from scipy.signal import butter, sosfilt

SR = 44100
OUT = "assets/audio/sfx"


def save_wav(name, x, peak=0.92):
    os.makedirs(OUT, exist_ok=True)
    x = np.asarray(x, dtype=np.float64)
    m = np.max(np.abs(x))
    if m > 1e-9:
        x = x / m * peak
    pcm = np.clip(x * 32767.0, -32768, 32767).astype(np.int16)
    path = os.path.join(OUT, f"{name}.wav")
    with wave.open(path, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        wf.writeframes(pcm.tobytes())


def bp(x, lo, hi, order=3):
    sos = butter(order, [max(lo, 20) / (SR * 0.5), min(hi, SR * 0.48) / (SR * 0.5)], btype="bandpass", output="sos")
    return sosfilt(sos, x)


def lp(x, cut, order=3):
    sos = butter(order, min(cut, SR * 0.48) / (SR * 0.5), btype="lowpass", output="sos")
    return sosfilt(sos, x)


def hp(x, cut, order=3):
    sos = butter(order, max(cut, 20) / (SR * 0.5), btype="highpass", output="sos")
    return sosfilt(sos, x)


def fade(x, fi=0.002, fo=0.02):
    n = len(x)
    y = x.copy()
    a = min(int(fi * SR), n // 2)
    b = min(int(fo * SR), n // 2)
    if a > 0:
        y[:a] *= np.linspace(0.0, 1.0, a)
    if b > 0:
        y[-b:] *= np.linspace(1.0, 0.0, b)
    return y


def snatch_pop(rng):
    dur = 0.34
    t = np.linspace(0, dur, int(dur * SR), endpoint=False)
    # Metallic knock + short upward ringing rattle + spinning air flutter
    clack = np.exp(-t * 55.0) * (np.sin(2 * np.pi * rng.uniform(1350, 1750) * t)
                                 + 0.7 * np.sin(2 * np.pi * rng.uniform(2400, 3100) * t))
    knock = lp(rng.standard_normal(len(t)), 520) * np.exp(-t * 36.0) * 1.4
    spin_lfo = 0.5 + 0.5 * np.sin(2 * np.pi * rng.uniform(14.0, 20.0) * t)
    whoosh = bp(rng.standard_normal(len(t)), 700, 2600) * np.exp(-((t - 0.14) / 0.09) ** 2) * spin_lfo * 0.55
    return fade(np.tanh((clack * 0.8 + knock + whoosh) * 1.5), 0.001, 0.05)


def snatch_catch(rng):
    dur = 0.24
    t = np.linspace(0, dur, int(dur * SR), endpoint=False)
    # Crisp prosthetic glove slap + hard mechanical MR-clutch lock click
    slap = bp(rng.standard_normal(len(t)), 160, 1800) * np.exp(-t * 38.0) * 1.6
    thump = np.sin(2 * np.pi * (145 * np.exp(-t * 14.0) + 48) * t) * np.exp(-t * 22.0) * 1.2
    t2 = np.maximum(t - 0.022, 0.0)
    latch = (t >= 0.022) * np.exp(-t2 * 95.0) * (
        np.sin(2 * np.pi * rng.uniform(1900, 2400) * t2) + 0.6 * np.sin(2 * np.pi * 4100 * t2)
    )
    servo = bp(rng.standard_normal(len(t)), 2200, 5200) * np.exp(-((t - 0.035) / 0.022) ** 2) * 0.4
    return fade(np.tanh((slap + thump + latch * 0.9 + servo) * 1.4), 0.001, 0.03)


def snatch_toss(rng):
    dur = 0.22
    t = np.linspace(0, dur, int(dur * SR), endpoint=False)
    env = np.exp(-((t - 0.075) / 0.055) ** 2)
    n = rng.standard_normal(len(t))
    w = bp(n, 320, 1650) * env * 1.1 + bp(n, 1600, 3800) * np.exp(-((t - 0.055) / 0.035) ** 2) * 0.4
    return fade(w, 0.005, 0.04)


def axe_swing(rng, heavy=False):
    dur = 0.42 if heavy else 0.30
    t = np.linspace(0, dur, int(dur * SR), endpoint=False)
    peak_t = 0.19 if heavy else 0.11
    w_sig = 0.085 if heavy else 0.058
    env = np.exp(-((t - peak_t) / w_sig) ** 2)
    n = rng.standard_normal(len(t))
    low = bp(n, 110 if heavy else 170, 520 if heavy else 780) * env * 1.8
    mid = bp(n, 500, 1600) * np.exp(-((t - peak_t * 1.08) / (w_sig * 0.72)) ** 2) * (1.1 if heavy else 0.7)
    tone = np.sin(2 * np.pi * (rng.uniform(110, 150) * (1.0 - 0.4 * t / dur)) * t) * env * (0.45 if heavy else 0.2)
    return fade(np.tanh((low + mid + tone) * 1.3), 0.01, 0.05)


def axe_hit(rng):
    dur = 0.36
    t = np.linspace(0, dur, int(dur * SR), endpoint=False)
    n = rng.standard_normal(len(t))
    thud = np.sin(2 * np.pi * (120 * np.exp(-t * 18.0) + 42) * t) * np.exp(-t * 14.0) * 1.8
    meat = bp(n, 180, 1300) * np.exp(-t * 22.0) * 1.5
    crack = hp(n, 1600) * np.exp(-t * 58.0) * 1.3
    wet = bp(n, 900, 3200) * np.exp(-((t - 0.045) / 0.04) ** 2) * 0.7
    return fade(np.tanh((thud + meat + crack + wet) * 1.6), 0.0005, 0.05)


def axe_embed(rng):
    dur = 0.46
    t = np.linspace(0, dur, int(dur * SR), endpoint=False)
    n = rng.standard_normal(len(t))
    # Massive collarbone impact + bone splinter cluster + deep wet stop
    sub = np.sin(2 * np.pi * (95 * np.exp(-t * 14.0) + 34) * t) * np.exp(-t * 10.5) * 2.2
    crunch = np.zeros_like(t)
    for dt_c in (0.0, 0.014, 0.032, 0.054):
        idx = int(dt_c * SR)
        seg_t = np.maximum(t - dt_c, 0.0)
        crunch += (t >= dt_c) * bp(rng.standard_normal(len(t)), 1200, 4800) * np.exp(-seg_t * 75.0) * rng.uniform(0.7, 1.2)
    metal = np.exp(-t * 28.0) * np.sin(2 * np.pi * rng.uniform(620, 780) * t) * 0.45
    squelch = bp(n, 450, 2200) * np.exp(-((t - 0.08) / 0.06) ** 2) * 0.85
    return fade(np.tanh((sub + crunch * 1.1 + metal + squelch) * 1.7), 0.0005, 0.06)


def axe_wrench(rng):
    dur = 0.62
    t = np.linspace(0, dur, int(dur * SR), endpoint=False)
    n = rng.standard_normal(len(t))
    # Strain creak (0..0.18s) -> brutal bone snap & rip (0.18s) -> pressurized wet blood shower (0.20..0.58s)
    creak = bp(n, 240, 820) * np.exp(-((t - 0.10) / 0.07) ** 2) * (0.6 + 0.4 * np.sin(2 * np.pi * 42 * t))
    t_rip = np.maximum(t - 0.17, 0.0)
    mask = (t >= 0.17).astype(np.float64)
    snap = mask * (
        np.sin(2 * np.pi * (140 * np.exp(-t_rip * 20.0) + 38) * t_rip) * np.exp(-t_rip * 12.0) * 1.9
        + hp(rng.standard_normal(len(t)), 1400) * np.exp(-t_rip * 45.0) * 1.6
    )
    shower = mask * (
        bp(rng.standard_normal(len(t)), 550, 3800) * np.exp(-t_rip * 5.2) * (0.65 + 0.35 * np.sin(2 * np.pi * 19 * t_rip))
        + bp(rng.standard_normal(len(t)), 1800, 6200) * np.exp(-t_rip * 7.5) * 0.65
    )
    return fade(np.tanh((creak * 0.9 + snap + shower * 1.15) * 1.5), 0.005, 0.08)


def cleaver_swing(rng):
    dur = 0.24
    t = np.linspace(0, dur, int(dur * SR), endpoint=False)
    n = rng.standard_normal(len(t))
    env = np.exp(-((t - 0.085) / 0.042) ** 2)
    slice_w = bp(n, 550, 3200) * env * 1.3 + bp(n, 2400, 6800) * np.exp(-((t - 0.095) / 0.03) ** 2) * 0.65
    return fade(np.tanh(slice_w * 1.3), 0.004, 0.035)


def cleaver_chop(rng):
    dur = 0.34
    t = np.linspace(0, dur, int(dur * SR), endpoint=False)
    n = rng.standard_normal(len(t))
    # Razor-sharp wet shear + snappy cartilage/bone sever + high steel ring
    slap = bp(n, 380, 2600) * np.exp(-t * 28.0) * 1.6
    sever = hp(n, 2200) * np.exp(-t * 68.0) * 1.5
    punch = np.sin(2 * np.pi * (155 * np.exp(-t * 24.0) + 52) * t) * np.exp(-t * 19.0) * 1.3
    ring = np.exp(-t * 22.0) * np.sin(2 * np.pi * rng.uniform(1650, 2050) * t) * 0.35
    spray = bp(rng.standard_normal(len(t)), 1100, 4400) * np.exp(-((t - 0.05) / 0.05) ** 2) * 0.75
    return fade(np.tanh((slap + sever + punch + ring + spray) * 1.5), 0.0005, 0.05)


def cleaver_embed(rng):
    dur = 0.40
    t = np.linspace(0, dur, int(dur * SR), endpoint=False)
    n = rng.standard_normal(len(t))
    thwack = np.sin(2 * np.pi * (125 * np.exp(-t * 16.0) + 44) * t) * np.exp(-t * 13.0) * 1.8
    bite = bp(n, 600, 3600) * np.exp(-t * 32.0) * 1.6
    steel = np.exp(-t * 18.0) * np.sin(2 * np.pi * rng.uniform(1150, 1450) * t) * 0.55
    squelch = bp(rng.standard_normal(len(t)), 420, 2400) * np.exp(-((t - 0.07) / 0.055) ** 2) * 0.9
    return fade(np.tanh((thwack + bite + steel + squelch) * 1.6), 0.0005, 0.05)


def cleaver_rip(rng):
    dur = 0.54
    t = np.linspace(0, dur, int(dur * SR), endpoint=False)
    n = rng.standard_normal(len(t))
    # Horizontal slashing rip across ribs + violent blood spray
    t_tear = np.maximum(t - 0.11, 0.0)
    m = (t >= 0.11).astype(np.float64)
    pull = bp(n, 420, 2400) * np.exp(-((t - 0.07) / 0.05) ** 2) * 0.9
    tear = m * bp(rng.standard_normal(len(t)), 800, 5200) * np.exp(-t_tear * 7.5) * 1.7
    bone = m * hp(rng.standard_normal(len(t)), 1900) * np.exp(-t_tear * 52.0) * 1.4
    gush = m * bp(rng.standard_normal(len(t)), 1200, 5600) * np.exp(-t_tear * 5.8) * (0.6 + 0.4 * np.sin(2 * np.pi * 24 * t_tear))
    return fade(np.tanh((pull + tear + bone + gush) * 1.5), 0.004, 0.07)


def melee_throw(rng):
    dur = 0.42
    t = np.linspace(0, dur, int(dur * SR), endpoint=False)
    n = rng.standard_normal(len(t))
    # Strong initial whip + rhythmic spinning flutter fading out
    whip = bp(n, 280, 1800) * np.exp(-((t - 0.055) / 0.038) ** 2) * 1.5
    lfo = 0.35 + 0.65 * np.abs(np.sin(2 * np.pi * rng.uniform(9.5, 13.5) * t))
    whirl = bp(rng.standard_normal(len(t)), 400, 2400) * np.exp(-t * 5.5) * lfo * 0.95
    return fade(np.tanh((whip + whirl) * 1.3), 0.003, 0.06)


def melee_stick_flesh(rng):
    dur = 0.34
    t = np.linspace(0, dur, int(dur * SR), endpoint=False)
    n = rng.standard_normal(len(t))
    thok = np.sin(2 * np.pi * (135 * np.exp(-t * 20.0) + 46) * t) * np.exp(-t * 15.0) * 2.0
    meat = bp(n, 300, 2200) * np.exp(-t * 24.0) * 1.6
    crack = hp(n, 1800) * np.exp(-t * 55.0) * 1.1
    return fade(np.tanh((thok + meat + crack) * 1.6), 0.0005, 0.05)


def melee_stick_world(rng):
    dur = 0.36
    t = np.linspace(0, dur, int(dur * SR), endpoint=False)
    n = rng.standard_normal(len(t))
    bite = hp(n, 1400) * np.exp(-t * 65.0) * 1.3
    thrum = np.sin(2 * np.pi * rng.uniform(180, 240) * t) * np.exp(-t * 11.0) * 1.1
    ring = np.sin(2 * np.pi * rng.uniform(1250, 1600) * t) * np.exp(-t * 18.0) * 0.55
    return fade(np.tanh((bite + thrum + ring) * 1.4), 0.0005, 0.05)


def main():
    rng = np.random.default_rng(20261201)
    for i in range(1, 4):
        save_wav(f"snatch_pop_{i}", snatch_pop(rng))
        save_wav(f"snatch_catch_{i}", snatch_catch(rng))
        save_wav(f"snatch_toss_{i}", snatch_toss(rng))
        save_wav(f"axe_swing_{i}", axe_swing(rng, heavy=False))
        save_wav(f"axe_hit_{i}", axe_hit(rng))
        save_wav(f"cleaver_swing_{i}", cleaver_swing(rng))
        save_wav(f"cleaver_chop_{i}", cleaver_chop(rng))
        save_wav(f"melee_throw_{i}", melee_throw(rng))
    for i in range(1, 3):
        save_wav(f"axe_power_{i}", axe_swing(rng, heavy=True))
        save_wav(f"axe_embed_{i}", axe_embed(rng))
        save_wav(f"axe_wrench_{i}", axe_wrench(rng))
        save_wav(f"cleaver_embed_{i}", cleaver_embed(rng))
        save_wav(f"cleaver_rip_{i}", cleaver_rip(rng))
        save_wav(f"melee_stick_flesh_{i}", melee_stick_flesh(rng))
        save_wav(f"melee_stick_world_{i}", melee_stick_world(rng))
    print("Built all snatch & melee SFX in", OUT)


if __name__ == "__main__":
    main()
