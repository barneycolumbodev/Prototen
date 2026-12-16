"""Build the HK-09's positional one-shots from synthesis and GRAFT's own Foley.

Run from the project root with NumPy and SciPy. The two Fenrir mechanical
samples are CC0 derivatives already credited in CREDITS.md. No film audio.
"""

from pathlib import Path

import numpy as np
from scipy import signal
from scipy.io import wavfile

OUT = Path("assets/audio/sfx")
SR = 44100
rng = np.random.default_rng(9009)


def time(seconds):
    return np.arange(round(seconds * SR)) / SR


def peak(x):
    return x / max(1e-8, np.max(np.abs(x)))


def band(x, low, high):
    return signal.sosfilt(signal.butter(3, (low, high), "bandpass", fs=SR, output="sos"), x)


def noise(t, low, high):
    return peak(band(rng.normal(size=len(t)), low, high))


def sample(name, speed=1, variant=1):
    rate, x = wavfile.read(OUT / f"{name}_{variant}.wav")
    x = x.astype(float)
    if x.ndim > 1:
        x = x.mean(axis=1)
    return peak(signal.resample_poly(x, 1000, round(1000 * rate * speed / SR)))


def add(dst, at, src, level):
    i = round(at * SR)
    n = min(len(dst) - i, len(src))
    dst[i : i + n] += src[:n] * level


def save(name, variant, x, level):
    # Short early reflections from inside the mechanical housing.
    reflections = np.zeros_like(x)
    for delay, gain in [(0.009, 0.12), (0.016, -0.09), (0.023, 0.07), (0.041, 0.051)]:
        add(reflections, delay, x, gain)
    x = band(x + reflections, 33, 15300)
    x = np.tanh(x * 1.22)
    x[-880:] *= np.linspace(1, 0, 880)
    wavfile.write(OUT / f"hk09_{name}_{variant}.wav", SR, (peak(x) * level * 32767).astype("<i2"))


def plate(pitch):
    """A cluster of short, inharmonic modes excited by a steel-on-steel stop."""
    t = time(0.155)
    out = noise(t, 950, 9500) * np.exp(-t / 0.009)
    for freq, decay, gain in [
        (216, 0.04, 0.26),
        (486, 0.025, 0.21),
        (811, 0.029, 0.14),
        (1450, 0.018, 0.12),
        (2480, 0.011, 0.09),
        (4286, 0.016, 0.06),
    ]:
        f = freq * pitch * rng.uniform(0.961, 1.039)
        out += np.sin(2 * np.pi * f * t) * gain * np.exp(-t / decay)
    return peak(out)


def motor(duration, rpm, pitch):
    """Accelerating gear teeth, two loaded motor windings and the air bearing."""
    t = time(duration)
    u = t / duration
    speed = np.interp(u, *zip(*rpm))
    # Small correlated errors roughen the gear mesh and smear the harmonics.
    wobble = np.interp(u, np.linspace(0, 1, 83), rng.normal(0, 0.012, 83))
    f = pitch * speed * (1 + wobble + 0.012 * np.sin(2 * np.pi * 48 * t))
    phase = np.cumsum(f) * 2 * np.pi / SR
    torque = np.sin(phase * 0.087) + 0.37 * np.sin(phase * 0.19)
    carrier = phase + 0.34 * torque
    hum = 0.29 * np.sin(carrier) + 0.19 * np.sin(2 * carrier + 0.36) + 0.12 * np.sin(4 * carrier)
    whine = 0.24 * np.sin(3.024 * phase + 0.65 * torque) + 0.14 * np.sin(5.041 * phase + torque)
    whine += 0.11 * np.sin(6.08 * phase) + 0.07 * np.sin(9.11 * phase)
    # Commutator brushes chattering faster with the shaft.
    brushes = noise(t, 580, 6000) * (0.54 + 0.39 * np.sin(phase * 0.32))
    out = (hum + whine) * (0.8 + 0.14 * torque) + brushes + 0.36 * noise(t, 170, 1150)
    gate = np.interp(u, [0, 0.045, 0.18, 0.74, 0.915, 1], [0, 0.59, 1, 0.83, 0.62, 0])
    return peak(out * gate)


def impact(mode, variant):
    walk = mode == "walk"
    wall = mode == "wall"
    scale = rng.uniform(0.93, 1.07) * (1.16 if wall else 1)
    t = time(0.51)
    x = np.zeros_like(t)
    # Contact tick, a broad structural thump and a low frame resonance.
    add(x, 0, sample("step_metal" if wall else "step_concrete", 0.75 * scale, variant), 0.63)
    add(x, 0.002, plate(0.72 * scale), 0.45)
    freq = (49 + 56 * np.exp(-t / 0.026)) * scale
    phase = 2 * np.pi * np.cumsum(freq) / SR
    env = (1 - np.exp(-t / 0.003)) * np.exp(-t / (0.063 if walk else 0.088))
    x += (0.47 * np.sin(phase) + 0.22 * np.sin(2.07 * phase) + 0.17 * np.sin(3.13 * phase)) * env
    x += noise(t, 57, 273) * env * 1.24
    x += noise(t, 280, 1000) * np.exp(-t / 0.051) * 0.53
    if wall:
        x += noise(t, 140, 429) * np.exp(-t / 0.12) * 0.77
        add(x, 0.024, sample("impact_metal", 0.68 * scale), 0.39)
    # The knee carriage hits its travel limit before the shoulder plates seat.
    stop = (0.079 if walk else 0.042) + rng.uniform(-0.005, 0.005)
    add(x, stop, sample("fenrir_back", 0.66 * scale), 0.72)
    add(x, stop + 0.004, plate(0.61 * scale), 0.55)
    add(x, stop + 0.027, sample("step_gear", 0.76 * scale, 1 + variant % 3), 0.29)
    add(x, stop + (0.074 if walk else 0.047), sample("fenrir_slam", 0.80 * scale), 0.51)
    add(x, stop + (0.088 if walk else 0.056), plate(1.29 * scale), 0.21)
    save(mode, variant, x, 0.93)


def drive(fast, variant):
    # Start as the leaf unloads. Motor cuts out before the next landing.
    ratio = rng.uniform(0.91, 1.09)
    duration = 0.187 if fast else 0.439
    x = np.zeros_like(time(duration + 0.087))
    add(x, 0, sample("fenrir_slam", 1.29 * ratio), 0.36)
    add(x, 0.007, plate(0.87 * ratio), 0.31)
    add(
        x,
        0,
        motor(
            duration,
            [(0, 0.49), (0.09, 0.74), (0.28, 1.0), (0.59, 1.07), (0.72, 1.05), (0.87, 0.75), (1, 0.38)],
            (373 if fast else 284) * ratio,
        ),
        0.78,
    )
    add(
        x, 0.012, motor(duration * 0.69, [(0, 1), (0.27, 0.94), (0.78, 0.55), (1, 0.36)], 183 * ratio), 0.44
    )
    if not fast:
        add(x, 0.247, motor(0.19, [(0, 0.61), (0.28, 1), (0.65, 0.87), (1, 0.45)], 391 * ratio), 0.47)
        add(x, 0.218, plate(1.29 * ratio), 0.17)
    add(x, duration - 0.008, sample("fenrir_back", 1.38 * ratio), 0.48)
    save("drive" if fast else "swing", variant, x, 0.63)


def brace():
    x = np.zeros_like(time(0.62))
    add(x, 0, plate(0.69), 0.41)
    add(x, 0.03, motor(0.47, [(0, 0.6), (0.28, 1), (0.38, 0.75), (0.68, 1.3), (1, 1.42)], 245), 0.69)
    add(x, 0.154, sample("fenrir_back", 0.59), 0.62)
    add(x, 0.206, plate(0.88), 0.38)
    add(x, 0.235, motor(0.29, [(0, 0.63), (0.21, 0.71), (0.82, 0.97), (1, 0.92)], 416), 0.49)
    add(x, 0.466, sample("fenrir_slam", 0.57), 0.8)
    save("load", 1, x, 0.8)
    t = time(0.71)
    x = np.zeros_like(t)
    for at, low in [(0, 640), (0.026, 1260)]:
        valve = noise(t, low, 10900) + 0.58 * noise(t, 240, 1600)
        add(
            x,
            at,
            valve * np.interp(t, [0, 0.009, 0.034, 0.148, 0.31, 0.51], [0, 1, 0.74, 0.57, 0.14, 0]),
            0.69,
        )
    add(x, 0, plate(1.09), 0.45)
    add(x, 0.274, motor(0.16, [(0, 0.32), (0.55, 0.85), (0.95, 1), (1, 0.87)], 473), 0.71)
    add(x, 0.345, sample("fenrir_back", 0.87), 0.51)
    add(x, 0.364, sample("step_land", 0.79), 0.69)
    add(x, 0.382, plate(0.71), 0.44)
    save("purge", 1, x, 0.91)


if __name__ == "__main__":
    for i in range(1, 5):
        for surface in ("walk", "run", "wall"):
            impact(surface, i)
        drive(False, i)
        drive(True, i)
    brace()
