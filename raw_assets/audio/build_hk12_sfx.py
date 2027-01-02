"""Build the HK-12's autocannon, hammer and footfalls.

Run from the project root with NumPy and SciPy. Layers GRAFT's own files (the
gun recordings are CC0 cuts already credited in CREDITS.md) over the HK-09's
synthesized motors and plates.
"""

import build_hk09_sfx as hk
import numpy as np
from build_hk09_sfx import SR, add, motor, noise, peak, plate, sample, time
from scipy.io import wavfile

hk.rng = np.random.default_rng(1212)


def save(name, variant, x, level, drive=1.3, low=42):
    x = np.tanh(hk.band(peak(x), low, 15600) * drive * 1.4)
    x[-880:] *= np.linspace(1, 0, 880)
    wavfile.write(hk.OUT / f"hk12_{name}_{variant}.wav", SR, (peak(x) * level * 32767).astype("<i2"))


def boom(t, start, end, fall, decay):
    """A pressure wave: a sine that drops from `start` to `end` Hz."""
    phase = 2 * np.pi * np.cumsum(end + (start - end) * np.exp(-t / fall)) / SR
    return (np.sin(phase) + 0.4 * np.sin(2.02 * phase + 0.4)) * (1 - np.exp(-t / 0.0015)) * np.exp(-t / decay)


def cannon(variant):
    """A 20 mm round: heavy crack, a chest-high thump, the bolt carrier behind it."""
    k = hk.rng.uniform(0.96, 1.04)
    t = time(0.62)
    x = np.zeros_like(t)
    add(x, 0, sample("kestrel_shot", 0.74 * k, 1 + variant % 3), 1.0)
    add(x, 0.002, sample("bolter_shot", 0.86 * k, 1 + variant % 4), 0.72)
    x += 0.62 * boom(t, 190 * k, 52, 0.018, 0.085)
    x += 0.55 * noise(t, 900, 11000) * np.exp(-t / 0.016)
    x += 0.75 * noise(t, 240, 1500) * np.exp(-t / 0.06)
    # Low partials a phone speaker can still carry
    x += 0.3 * np.sin(2 * np.pi * 233 * k * t) * np.exp(-t / 0.05)
    add(x, 0.064, sample("fenrir_back", 0.92 * k), 0.34)
    add(x, 0.067, plate(0.92 * k), 0.24)
    add(x, 0.118, plate(1.34 * k), 0.16)
    save("cannon_shot", variant, x * np.exp(-t / 0.33), 0.97)


def spool():
    """The feed motor winds up for half a second. This is the warning."""
    x = np.zeros_like(time(0.62))
    add(x, 0, motor(0.60, [(0, 0.3), (0.22, 0.75), (0.7, 1.75), (0.94, 2.1), (1, 2.0)], 262), 0.9)
    add(x, 0.03, motor(0.5, [(0, 0.5), (0.5, 1.2), (1, 1.9)], 131), 0.5)
    for i in range(7):
        add(x, 0.46 * (i / 7) ** 0.62, plate(1.1 + 0.1 * i), 0.32)
    add(x, 0.5, sample("fenrir_slam", 1.05), 0.55)
    save("spool", 1, x, 0.86)


def belt():
    """Empty links out, a fresh belt dragged over the sprocket, bolt home."""
    x = np.zeros_like(time(2.15))
    add(x, 0.0, motor(0.42, [(0, 1.5), (0.4, 0.8), (1, 0.25)], 240), 0.55)
    add(x, 0.09, sample("mg42_reload_start", 0.8), 0.5)
    add(x, 0.30, sample("fenrir_back", 0.72), 0.6)
    add(x, 0.52, motor(1.0, [(0, 0.4), (0.15, 0.8), (0.8, 0.86), (1, 0.4)], 196), 0.42)
    for i in range(15):
        add(x, 0.55 + 0.062 * i, plate(hk.rng.uniform(1.25, 1.75)), 0.3 + 0.12 * (i % 2))
    add(x, 1.60, sample("mg42_mag_in", 0.78), 0.55)
    add(x, 1.80, sample("fenrir_slam", 0.66), 1.0)
    add(x, 1.81, plate(0.6), 0.6)
    save("belt", 1, x, 0.86)


def swing(variant):
    """Thrusters light behind the head, then 90 kg of it goes past."""
    k = hk.rng.uniform(0.95, 1.05)
    t = time(0.78)
    x = np.zeros_like(t)
    jet = np.interp(t, [0, 0.03, 0.16, 0.36, 0.6, 0.78], [0, 0.75, 1, 0.8, 0.16, 0])
    x += 1.0 * noise(t, 190 * k, 2600) * jet
    x += 0.5 * noise(t, 1800, 9000) * jet**2
    add(x, 0, sample("jet_thrust", 1.12 * k)[: round(0.7 * SR)] * np.interp(time(0.7), [0, 0.05, 0.4, 0.7], [0, 1, 0.7, 0])[: round(0.7 * SR)], 0.6)
    sweep = np.exp(-(((t - 0.30) / 0.11) ** 2))
    f = 78 + 64 * sweep
    x += 0.8 * np.sin(2 * np.pi * np.cumsum(f) / SR) * sweep
    x += 1.2 * noise(t, 90, 620) * sweep
    add(x, 0, sample("bolter_ignite", 0.9 * k, variant), 0.55)
    save("swing", variant, x, 0.88)


def strike(name, variant, ground):
    k = hk.rng.uniform(0.95, 1.05)
    t = time(1.25 if ground else 0.8)
    x = np.zeros_like(t)
    add(x, 0, plate(0.42 * k), 1.0)
    add(x, 0.003, sample("fenrir_slam", 0.5 * k), 1.0)
    add(x, 0, sample("impact_metal", 0.55 * k, 1 + variant % 3), 0.7)
    x += 0.8 * boom(t, 170 * k, 38 if ground else 47, 0.035, 0.19 if ground else 0.11)
    x += 1.1 * noise(t, 130, 1100) * np.exp(-t / (0.2 if ground else 0.09))
    x += 0.7 * noise(t, 500, 6500) * np.exp(-t / 0.03)
    # The capacitor bank dumps through the face
    for f in (310, 467, 702, 1121):
        x += 0.10 * np.sin(2 * np.pi * f * k * t + 2.2 * np.sin(2 * np.pi * 61 * t)) * np.exp(-t / 0.16)
    if ground:
        add(x, 0.008, sample("explosion", 1.3 * k, 1 + variant % 2)[: round(1.1 * SR)], 0.75)
        add(x, 0.012, sample("impact_concrete", 0.5 * k, 1 + variant % 3), 1.0)
        x += 0.5 * noise(t, 900, 5200) * np.interp(t, [0, 0.12, 0.3, 1.25], [0, 0.3, 0.16, 0]) * (hk.rng.random(len(t)) > 0.7)
    save(name, variant, x, 0.98, 1.6)


def step(variant):
    k = hk.rng.uniform(0.94, 1.06)
    t = time(0.62)
    x = np.zeros_like(t)
    add(x, 0, sample("hk09_run", 0.72 * k, variant), 1.0)
    x += 0.7 * boom(t, 92 * k, 36, 0.03, 0.12)
    x += 0.55 * noise(t, 60, 330) * np.exp(-t / 0.10)
    # Toe plates come down after the heel block
    add(x, 0.082, plate(0.52 * k), 0.42)
    add(x, 0.088, sample("step_concrete", 0.6 * k, variant), 0.45)
    save("step", variant, x, 0.95)


def catch():
    """Pilot only. The hips lock on a bearing: a short, dry latch, no ring."""
    t = time(0.17)
    x = 0.9 * boom(t, 260, 118, 0.008, 0.022) + 0.5 * noise(t, 700, 5200) * np.exp(-t / 0.006)
    add(x, 0.0, plate(1.15)[: round(0.1 * SR)], 0.55)
    add(x, 0.034, plate(0.82)[: round(0.12 * SR)], 0.8)
    x += 0.35 * noise(t, 320, 1900) * np.exp(-((t - 0.036) ** 2) / 0.00006)
    save("catch", 1, x * np.exp(-t / 0.07), 0.8)


def plant(variant):
    """The near boot, a stride ahead of everything else it weighs."""
    k = hk.rng.uniform(0.95, 1.05)
    t = time(0.75)
    x = np.zeros_like(t)
    x += 1.1 * boom(t, 118 * k, 33, 0.028, 0.15)
    add(x, 0, sample("impact_concrete", 0.62 * k, 1 + variant % 3), 0.75)
    add(x, 0, sample("hk12_step", 0.84 * k, 1 + variant % 4), 0.9)
    add(x, 0.018, plate(0.38 * k), 0.5)
    # The knee takes it: a strut going down on its oil
    sink = np.interp(t, [0, 0.03, 0.10, 0.26, 0.75], [0, 0.2, 1, 0, 0])
    x += 0.34 * noise(t, 420, 2400) * sink
    add(x, 0.05, motor(0.24, [(0, 1.3), (0.35, 0.7), (1, 0.3)], 118), 0.3)
    # and grit from under the pads
    x += 0.4 * noise(t, 1500, 7000) * np.exp(-t / 0.09) * (hk.rng.random(len(t)) > 0.82)
    save("plant", variant, x, 0.95, 1.5)


def stop(variant):
    """Nothing there. Ninety kilos brought up short by the arms alone."""
    k = hk.rng.uniform(0.96, 1.05)
    t = time(0.66)
    x = np.zeros_like(t)
    add(x, 0, motor(0.34, [(0, 2.1), (0.3, 1.5), (0.75, 0.55), (1, 0.2)], 176 * k), 0.75)
    x += 0.5 * noise(t, 240, 1500) * np.interp(t, [0, 0.04, 0.22, 0.66], [0, 0.8, 0.1, 0])
    add(x, 0.20, plate(0.62 * k), 0.65)
    add(x, 0.215, sample("fenrir_back", 0.62 * k), 0.5)
    x += 0.5 * boom(t, 96 * k, 48, 0.02, 0.05) * (t > 0)
    add(x, 0.31, plate(0.95 * k), 0.24)
    save("stop", variant, x * np.exp(-t / 0.4), 0.8)


if __name__ == "__main__":
    for i in range(1, 5):
        cannon(i)
        step(i)
    for i in (1, 2):
        swing(i)
        strike("smash", i, False)
        strike("slam", i, True)
    spool()
    belt()
    # Last, and from their own seed, so that the rest come out as they were.
    hk.rng = np.random.default_rng(2027)
    catch()
    for i in (1, 2):
        plant(i)
        stop(i)
