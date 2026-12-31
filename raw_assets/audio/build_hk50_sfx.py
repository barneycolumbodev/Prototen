"""Build the HK-50 Ravager's sounds: half a ton that runs on its knuckles.

Run from the project root with NumPy, SciPy and FFmpeg. Rebuild just the roars
with `python3 raw_assets/audio/build_hk50_sfx.py roar`.

Layers GRAFT's own files and the CC0 cuts in CREDITS.md over the HK-09's
synthesized motors and plates. The voice combines a Sound reel with real ape
recordings (hk50_voice.py). Weight is in the order things arrive:
steel on the ground, the frame's thump, the dampers taking it, and the loose
plates settling after. Most of each hit sits at 150-500 Hz, where a phone
speaker still has something to say.
"""

import sys

import _real_gun as real
import build_hk09_sfx as hk
import hk50_voice as voice
import numpy as np
from build_hk09_sfx import SR, add, motor, noise, peak, plate, sample, time
from scipy import signal
from scipy.io import wavfile

hk.rng = np.random.default_rng(5050)
rng = hk.rng


def save(name, variant, x, level, drive=1.4, low=38, mids=0.6):
    # The part of it a phone can play, brought up beside the part it can't.
    x = peak(x)
    x = hk.band(x, low, 15200) + mids * hk.band(x, 210, 3400)
    x = np.tanh(peak(x) * drive * 1.35)
    fade = min(1800, len(x) // 4)
    x[-fade:] *= np.linspace(1, 0, fade) ** 1.5
    write(name, variant, x, level)


def write(name, variant, x, level):
    wavfile.write(hk.OUT / f"hk50_{name}_{variant}.wav", SR, (peak(x) * level * 32767).astype("<i2"))


def boom(t, start, end, fall, decay):
    phase = 2 * np.pi * np.cumsum(end + (start - end) * np.exp(-t / fall)) / SR
    return (np.sin(phase) + 0.45 * np.sin(2.02 * phase + 0.4) + 0.25 * np.sin(3.05 * phase)) * (1 - np.exp(-t / 0.0014)) * np.exp(-t / decay)


def ring(t, modes, k, bend=0.0):
    """Steel that goes on after the blow: a frame member, a cable drum."""
    x = np.zeros_like(t)
    for f, decay, gain in modes:
        f = f * k * rng.uniform(0.985, 1.015)
        x += gain * np.sin(2 * np.pi * f * t + bend * np.sin(2 * np.pi * 31 * t)) * np.exp(-t / decay)
    return x


def damper(seconds, k):
    """Oil through a valve: a hiss with a stop at the end of it."""
    t = time(seconds)
    env = np.interp(t / seconds, [0, 0.12, 0.6, 1], [0, 1, 0.45, 0])
    x = (noise(t, 700 * k, 4200 * k) * 0.8 + noise(t, 240, 900) * 0.6) * env
    return peak(x)


def rattle(x, at, count, spread, level, low=1.0, high=1.9):
    for _ in range(count):
        add(x, at + abs(rng.normal(0, spread)), plate(rng.uniform(low, high)), level * rng.uniform(0.4, 1.0))


FRAME = [(148, 0.10, 0.5), (233, 0.12, 0.42), (371, 0.08, 0.3), (588, 0.06, 0.2), (902, 0.045, 0.13), (1490, 0.03, 0.08)]


def step(variant):
    """A hind foot: the grip toes, then everything above them."""
    k = rng.uniform(0.93, 1.07)
    t = time(0.6)
    x = np.zeros_like(t)
    add(x, 0, sample("step_metal", 0.62 * k, variant), 0.6)
    add(x, 0.004, sample("step_concrete", 0.55 * k, variant), 0.8)
    x += 0.8 * boom(t, 190 * k, 62, 0.030, 0.085)
    x += 0.7 * ring(t, FRAME, 0.82 * k) * (1 - np.exp(-t / 0.002))
    x += 0.5 * noise(t, 110, 520) * np.exp(-t / 0.06)
    add(x, 0.045, damper(0.17, 0.8 * k), 0.22)
    add(x, 0.07, plate(0.66 * k), 0.26)
    rattle(x, 0.11, 3, 0.03, 0.16)
    save("step", variant, x, 0.9, 1.6, mids=0.95)


def knuckle(variant):
    """A fist: four steel knuckles a hair apart, and the shoulders behind them."""
    k = rng.uniform(0.93, 1.07)
    t = time(0.68)
    x = np.zeros_like(t)
    at = 0.0
    for i in range(4):
        add(x, at, plate((0.78 + 0.09 * i) * k), 0.5 - 0.07 * i)
        at += rng.uniform(0.003, 0.009)
    add(x, 0.002, sample("impact_concrete", 0.62 * k, 1 + variant % 3), 0.55)
    x += 0.95 * boom(t, 215 * k, 57, 0.034, 0.105)
    x += 0.85 * ring(t, FRAME, 0.68 * k) * (1 - np.exp(-t / 0.002))
    x += 0.62 * noise(t, 90, 460) * np.exp(-t / 0.075)
    add(x, 0.055, damper(0.2, 0.7 * k), 0.26)
    add(x, 0.085, plate(0.5 * k), 0.34)
    rattle(x, 0.13, 4, 0.04, 0.2)
    # Grit thrown up by it
    x += 0.10 * noise(t, 2500, 9000) * np.interp(t, [0, 0.03, 0.09, 0.4], [0, 0.4, 1, 0]) * (rng.random(len(t)) > 0.8)
    save("knuckle", variant, x, 0.95, 1.7, mids=0.95)


def servo(variant):
    """The big joint motors, always under load."""
    k = rng.uniform(0.92, 1.08)
    long = 0.42
    x = np.zeros_like(time(long + 0.1))
    add(x, 0, motor(long, [(0, 0.45), (0.25, 1.15), (0.6, 1.0), (1, 0.5)], 118 * k), 0.8)
    add(x, 0.01, motor(long * 0.9, [(0, 0.6), (0.4, 1.0), (1, 0.55)], 61 * k), 0.75)
    add(x, long - 0.05, plate(0.9 * k), 0.24)
    save("servo", variant, x, 0.72, 1.1)


def piston(variant):
    """Charge the ram, then it lets go."""
    k = rng.uniform(0.94, 1.06)
    t = time(0.46)
    x = np.zeros_like(t)
    add(x, 0, plate(0.7 * k), 0.5)
    add(x, 0.012, damper(0.24, 1.1 * k), 0.75)
    x += 0.6 * boom(t, 210 * k, 74, 0.02, 0.06)
    x += 0.42 * ring(t, [(176, 0.08, 0.6), (412, 0.05, 0.4), (770, 0.03, 0.2)], k)
    add(x, 0.21, sample("fenrir_slam", 0.6 * k), 0.38)
    add(x, 0.215, plate(0.56 * k), 0.34)
    save("piston", variant, x, 0.8)


def creak(variant):
    """Wire rope taking a load: it sticks and slips, faster as it tightens."""
    k = rng.uniform(0.88, 1.12)
    long = rng.uniform(0.75, 0.95)
    t = time(long)
    drive = np.zeros_like(t)
    at = 0.01
    while at < long - 0.12:
        u = at / long
        drive[round(at * SR)] = rng.uniform(0.45, 1.0) * (0.35 + 0.65 * np.sin(np.pi * min(1, u * 1.15)))
        at += np.interp(u, [0, 0.55, 1], [0.021, 0.0072, 0.015]) * rng.uniform(0.72, 1.3)
    x = np.zeros_like(t)
    tail = time(0.14)
    for f, decay, gain in [(196, 0.030, 0.9), (327, 0.024, 0.8), (521, 0.020, 0.62), (884, 0.014, 0.42), (1436, 0.010, 0.27), (2610, 0.006, 0.16)]:
        kernel = np.sin(2 * np.pi * f * k * tail) * np.exp(-tail / decay)
        x += gain * signal.fftconvolve(drive, kernel)[: len(t)]
    x = peak(x)
    x += 0.10 * noise(t, 900, 5200) * np.interp(t / long, [0, 0.5, 1], [0, 1, 0])
    x += 0.22 * noise(t, 120, 420) * np.interp(t / long, [0, 0.6, 1], [0, 1, 0])
    save("creak", variant, x, 0.78, 1.2)


def throat(t, pitch, rough, formants):
    """An air horn with a chest: a pulse train through resonances that move."""
    n = len(t)
    jitter = np.interp(t, np.linspace(0, t[-1], 60), rng.normal(0, 0.022, 60))
    f = pitch * (1 + jitter)
    phase = 2 * np.pi * np.cumsum(f) / SR
    saw = np.zeros(n)
    for h in range(1, 26):
        saw += np.sin(h * phase + 0.3 * h * np.sin(phase * 0.5)) / h**0.75
    # Every other pulse is weaker: that is what makes a roar rough.
    saw *= 1 + rough * np.sin(phase * 0.5) + 0.5 * rough * np.sin(phase * 0.3333 + 1.0)
    saw = peak(saw) + 0.55 * noise(t, 180, 5200) * (0.6 + 0.4 * np.sin(phase * 0.5))
    out = np.zeros(n)
    for f0, width, gain in formants:
        b, a = signal.butter(2, (max(40, f0 - width), f0 + width), "bandpass", fs=SR)
        out += gain * peak(signal.lfilter(b, a, saw))
    return peak(out)


def own_dice(seed):
    """The voice comes out the same whatever was built before it."""
    rng.bit_generator.state = np.random.default_rng(seed).bit_generator.state


def bellow(variant):
    """The apes, before anything is done to them, one after the other as one
    breath: the gorilla opens it, the chimpanzee's scream carries it with the
    baboons behind it, the gorilla's huffs end it."""
    k = [0.93, 1.0, 1.07][variant - 1]
    long = [2.2, 1.95, 2.35][variant - 1]
    t = time(long)
    u = t / long
    first = voice.level(voice.cry(voice.GORILLA, [0.66 * k, 0.55 * k, 0.4 * k], long), 9, 0.35)
    carry = [voice.CHIMP, voice.CHIMP_AGAIN, voice.CHIMP][variant - 1]
    speed = [0.34, 0.36, 0.29][variant - 1] * k
    main = voice.level(voice.cry(carry, [speed * 0.8, speed * 1.25, speed * 1.1, speed * 0.7], long), 7, 0.6)
    troop = voice.level(voice.cry(voice.BABOONS, [0.56 * k, 0.42 * k], long), 7, 0.6)
    main = peak(main + [0.2, 0.15, 0.65][variant - 1] * troop)
    main = voice.rattle(main, 0.7)
    x = first * np.interp(t, [0, 0.4, 0.62, 0.8], [1, 1, 0.45, 0])
    late = round(0.16 * SR)
    x[late:] += (main * np.interp(u, [0, 0.06, 0.24, 0.42, 0.62, 0.8, 1], [0, 0.5, 1.25, 1.0, 1.2, 0.3, 0]))[:-late]
    huffs = voice.cry(voice.GORILLA_HUFFS, 0.44 * k, 0.74)
    add(x, long * 0.7, huffs, 0.75)
    return t, k, peak(x) * np.interp(t, [0, 0.03, 0.09, long * 0.94, long], [0, 0.7, 1, 0.7, 0])


def roar(variant):
    """One howler call per cue over the recorded apes. Keep the original
    lengths and trigger levels so the grab and the charge still hit on time."""
    own_dice(500 + variant)
    t, k, ape = bellow(variant)
    long = len(t) / SR
    u = t / long
    # Reel offset, tape speeds, ape speed, first buffer catch, attack and drive.
    start, speeds, rate, catch, impact, drive = [
        (0.325, [0.58, 0.68, 0.56, 0.46, 0.40], 0.89, 0.57, 0.42, 1.39),
        (3.380, [0.63, 0.65, 0.54, 0.48, 0.42], 0.88, 0.42, 0.50, 1.80),
        (6.465, [0.72, 0.70, 0.75, 0.685, 0.45], 0.73, 0.65, 0.55, 1.83),
    ][variant - 1]
    samples = np.arange(len(t))
    call = peak(voice.howl(start, speeds, long) + 0.84 * np.interp(samples * rate, samples, ape))

    # The low growl of the second take and the strained howl of the third
    # tie the three calls together. The throat pulses gate the octave below.
    low = voice.level(voice.howl(3.37, [0.43, 0.55, 0.43, 0.32], long), 9, 0.32)
    low = peak(hk.band(low, 45, 405))
    sub = voice.octave_under(low, 96, 215) * np.sqrt(peak(voice.follow(call, 32)))
    shadow = voice.howl(6.46, [0.41, 0.38, 0.36, 0.25], long)
    x = call + 0.54 * low + 0.71 * sub + 0.41 * shadow
    x += 0.62 * voice.distort(call, u, k, rng)

    # Throat flutter, two short glitches, then the clock winds down.
    pulse = np.interp(u, [0, 0.18, 0.45, 0.81, 1], [21, 33, 16, 28, 13]) * k
    x *= 0.785 + 0.215 * np.tanh(2.7 * np.sin(2 * np.pi * np.cumsum(pulse) / SR))
    x = 0.21 * x + 0.79 * voice.catch(x, long * catch, 0.041, 5)
    x = 0.35 * x + 0.65 * voice.catch(x, long * 0.8, 0.035, 6, 0.8)
    speed = np.interp(u, [0.81, 0.85, 0.94, 1], [1, 0.82, 0.54, 0.36])
    x = np.interp(np.cumsum(speed), samples, x)
    x *= np.interp(u, [0.74, 0.85, 0.94, 1], [1, 0.84, 0.3, 0])

    add(x, long * 0.74, damper(long * 0.24, 0.56), 0.1)
    add(x, 0, boom(time(0.5), 128 * k, 48, 0.042, 0.18), impact)
    add(x, 0.007, plate(0.36), 0.33)
    x = voice.horn(x, 1.45)
    for delay, gain in [(0.053, 0.15), (0.084, -0.12), (0.124, 0.081), (0.157, -0.052), (0.203, 0.032)]:
        add(x, delay, hk.band(x, 114, 3460), gain)
    x = hk.band(x, 40, 13200) + 0.32 * hk.band(x, 48, 201)
    x *= np.interp(u, [0, 0.11, 0.31, 0.65, 0.76, 0.86, 0.96, 1], [0.81, 0.83, 1, 0.95, 0.92, 0.84, 0.63, 0.33])
    x = np.tanh(peak(x) * drive)
    write("roar", variant, real.fade(x[:, None], 0.0006, 0.2).ravel(), 0.98)


def huff(variant):
    """It breathes out through its gills: the same throat, not trying."""
    own_dice(520 + variant)
    k = rng.uniform(0.92, 1.08)
    long = 0.62
    t = time(long)
    u = t / long
    ape = voice.cry(voice.GORILLA_HUFFS, [0.5 * k, 0.56 * k, 0.42 * k], long)
    if variant == 2:
        ape = voice.cry(voice.BABOONS_AGAIN, [0.5 * k, 0.42 * k], long)
    ape = voice.level(ape, 9, 0.4) * np.interp(u, [0, 0.05, 0.3, 0.7, 1], [0, 1, 0.8, 0.3, 0])
    x = voice.machine(ape, np.interp(u, [0, 0.2, 1], [84, 74, 46]) * k, rng, k, {"clock": 0.3, "chop": 0.0, "edge": 0.25})
    env = np.interp(u, [0, 0.06, 0.3, 0.7, 1], [0, 1, 0.7, 0.25, 0])
    x += 0.4 * noise(t, 420 * k, 3400) * env**1.5
    x += 0.3 * noise(t, 90, 300) * env
    add(x, 0.0, plate(1.1 * k), 0.16)
    save("huff", variant, voice.horn(x, 1.5), 0.84, 1.2)


def swing(variant):
    """An arm as long as a man goes past, and its cables with it."""
    k = rng.uniform(0.93, 1.08)
    t = time(0.5)
    mid = 0.155
    sweep = np.exp(-(((t - mid) / 0.066) ** 2))
    x = 1.1 * noise(t, 150 * k, 900 * k) * sweep
    x += 0.55 * noise(t, 900, 5200) * sweep**2.4
    f = (84 + 70 * sweep) * k
    x += 0.62 * np.sin(2 * np.pi * np.cumsum(f) / SR) * sweep
    add(x, 0.0, motor(0.2, [(0, 0.8), (0.5, 1.7), (1, 1.1)], 132 * k), 0.34)
    # The cables let go
    twang = time(0.3)
    x2 = ring(twang, [(212, 0.09, 0.8), (437, 0.07, 0.5), (668, 0.05, 0.35), (1013, 0.03, 0.2)], k, 1.4)
    add(x, 0.02, x2, 0.26)
    save("swing", variant, x, 0.84)


def blow(variant):
    """A fist of that into a man in a vest."""
    k = rng.uniform(0.94, 1.06)
    t = time(0.62)
    x = np.zeros_like(t)
    add(x, 0, plate(0.55 * k), 0.62)
    add(x, 0.001, sample("exec_punch", 0.72 * k, 1 + variant % 3), 0.95)
    add(x, 0.0, sample("impact_flesh", 0.6 * k, 1 + variant % 3), 0.7)
    x += 1.1 * boom(t, 250 * k, 66, 0.028, 0.09)
    x += 0.8 * noise(t, 140, 780) * np.exp(-t / 0.048)
    x += 0.55 * noise(t, 900, 7200) * np.exp(-t / 0.011)
    x += 0.4 * ring(t, FRAME, 0.9 * k) * (1 - np.exp(-t / 0.002))
    # Ribs
    for i in range(3):
        add(x, 0.012 + 0.019 * i + rng.uniform(0, 0.006), peak(noise(time(0.03), 700, 4200) * np.exp(-time(0.03) / 0.006)), 0.32 - 0.07 * i)
    add(x, 0.05, damper(0.16, 0.9), 0.16)
    save("blow", variant, x, 0.98, 1.9, mids=0.8)


def slam(variant):
    """Both fists, or all of it, into the ground."""
    k = rng.uniform(0.95, 1.05)
    t = time(1.35)
    x = np.zeros_like(t)
    add(x, 0, plate(0.40 * k), 0.9)
    add(x, 0.006, plate(0.47 * k), 0.8)
    add(x, 0.0, sample("slam_brick", 0.62 * k, variant), 0.9)
    add(x, 0.004, sample("impact_concrete", 0.48 * k, 1 + variant % 3), 0.9)
    x += 1.05 * boom(t, 230 * k, 46, 0.045, 0.18)
    x += 1.0 * noise(t, 110, 760) * np.exp(-t / 0.15)
    x += 0.6 * noise(t, 700, 6400) * np.exp(-t / 0.028)
    x += 0.6 * ring(t, FRAME, 0.55 * k) * (1 - np.exp(-t / 0.002))
    add(x, 0.09, damper(0.3, 0.65), 0.26)
    rattle(x, 0.14, 7, 0.07, 0.2, 0.7, 1.6)
    # What it broke comes down again
    for _ in range(16):
        at = 0.22 + rng.gamma(2.0, 0.13)
        if at < 1.2:
            add(x, at, sample("impact_concrete", rng.uniform(0.8, 1.5), 1 + int(rng.integers(3))), 0.16 * rng.uniform(0.3, 1.0))
    save("slam", variant, x, 0.98, 2.0, mids=0.85)


def grab(variant):
    """Five steel fingers close, and the ratchet holds them."""
    k = rng.uniform(0.94, 1.07)
    t = time(0.42)
    x = np.zeros_like(t)
    add(x, 0, sample("clinch_grab", 0.7 * k, variant), 0.5)
    at = 0.0
    for i in range(5):
        add(x, at, plate((1.05 + 0.11 * i) * k), 0.5)
        at += rng.uniform(0.005, 0.012)
    x += 0.7 * boom(t, 180 * k, 82, 0.02, 0.05)
    x += 0.5 * noise(t, 200, 900) * np.exp(-t / 0.035)
    for i in range(5):
        add(x, 0.075 + 0.021 * i, plate(1.75 + 0.05 * i), 0.22 - 0.025 * i)
    save("grab", variant, x, 0.88, 1.5)


def leap(variant):
    """The springs in its legs let go."""
    k = rng.uniform(0.94, 1.06)
    t = time(0.8)
    x = np.zeros_like(t)
    add(x, 0, sample("fenrir_slam", 0.5 * k), 0.6)
    add(x, 0, plate(0.5 * k), 0.7)
    x += 1.1 * boom(t, 240 * k, 58, 0.03, 0.12)
    x += 0.75 * ring(t, [(139, 0.16, 0.8), (217, 0.18, 0.7), (349, 0.13, 0.5), (566, 0.09, 0.32), (931, 0.06, 0.2)], k, 2.2)
    x += 0.7 * noise(t, 170, 1100) * np.exp(-(((t - 0.07) / 0.06) ** 2))
    x += 0.42 * noise(t, 420, 3600) * np.interp(t, [0, 0.05, 0.16, 0.7], [0, 0.4, 1, 0])
    add(x, 0.05, motor(0.4, [(0, 1.8), (0.3, 1.2), (1, 0.4)], 110 * k), 0.26)
    save("leap", variant, x, 0.93, 1.6)


def burnout():
    """Its own head cooks: arcs, the motors running away, then nothing holds it up."""
    long = 3.1
    t = time(long)
    x = np.zeros_like(t)
    for at, speed, level in [(0.0, 0.8, 0.8), (0.24, 1.1, 0.5), (0.43, 0.7, 0.7), (0.71, 1.25, 0.4), (0.98, 0.62, 0.8), (1.22, 0.9, 0.5)]:
        add(x, at, sample("gx4_zap", speed, 1 + int(rng.integers(2))), level)
    add(x, 0.0, motor(1.7, [(0, 1.0), (0.3, 2.1), (0.55, 2.5), (0.72, 1.4), (1, 0.12)], 104), 0.9)
    add(x, 0.05, motor(1.5, [(0, 0.7), (0.4, 1.5), (1, 0.1)], 52), 0.7)
    u = np.clip(t / 1.35, 0, 1)
    env = np.interp(t, [0, 0.1, 0.5, 1.1, 1.45], [0, 0.8, 1, 0.5, 0])
    x += 0.62 * throat(t, np.interp(u, [0, 0.35, 1], [112, 128, 30]), 0.9, [(260, 90, 0.9), (620, 150, 0.8), (1500, 320, 0.4)]) * env
    # Down it goes
    add(x, 1.35, sample("hk12_slam", 0.92, 1), 1.15)
    add(x, 1.36, plate(0.4), 0.7)
    add(x, 1.62, sample("hk12_step", 0.8, 2), 0.5)
    rattle(x, 1.5, 9, 0.14, 0.22, 0.6, 1.7)
    add(x, 1.55, damper(1.4, 0.8), 0.3)
    for i in range(7):  # Hot steel ticking
        add(x, 1.95 + 0.15 * i + rng.uniform(0, 0.05), plate(rng.uniform(2.0, 2.8)), 0.09)
    save("burnout", 1, x, 0.95, 1.7)


def crater(variant):
    """A man into a wall, and the wall gives."""
    k = rng.uniform(0.95, 1.05)
    t = time(1.5)
    x = np.zeros_like(t)
    add(x, 0, sample("slam_brick", 0.7 * k, variant), 1.0)
    add(x, 0, sample("body_fall", 0.7 * k, 1 + variant), 0.6)
    add(x, 0.0, sample("dropkick_hit", 0.95 * k, variant), 0.5)
    for i in range(3):
        add(x, 0.004 + 0.011 * i, sample("impact_concrete", (0.42 + 0.1 * i) * k, 1 + (variant + i) % 3), 0.85 - 0.2 * i)
    x += 1.0 * boom(t, 240 * k, 52, 0.038, 0.14)
    x += 1.0 * noise(t, 130, 900) * np.exp(-t / 0.10)
    x += 0.7 * noise(t, 800, 8000) * np.exp(-t / 0.022)
    # Cracks run out from him
    at = 0.03
    while at < 0.34:
        add(x, at, peak(noise(time(0.02), 1200, 7000) * np.exp(-time(0.02) / 0.004)), 0.4 * (1 - at / 0.4))
        at += rng.exponential(0.024)
    x += 0.12 * noise(t, 1800, 7000) * np.interp(t, [0, 0.1, 0.5, 1.5], [0, 1, 0.5, 0]) * (rng.random(len(t)) > 0.6)
    for _ in range(18):
        at = 0.2 + rng.gamma(2.2, 0.15)
        if at < 1.3:
            add(x, at, sample("impact_concrete", rng.uniform(0.75, 1.5), 1 + int(rng.integers(3))), 0.2 * rng.uniform(0.3, 1.0))
    save("crater", variant, x, 0.98, 2.0, mids=0.85)


def rubble(variant):
    """He comes out of it, and so does what was round him."""
    t = time(1.25)
    x = np.zeros_like(t)
    for _ in range(30):
        at = rng.gamma(2.0, 0.16)
        if at < 1.05:
            add(x, at, sample("impact_concrete", rng.uniform(0.6, 1.5), 1 + int(rng.integers(3))), rng.uniform(0.15, 0.9) * np.exp(-at / 0.6))
    x += 0.3 * noise(t, 260, 2400) * np.interp(t, [0, 0.12, 0.5, 1.2], [0, 1, 0.4, 0]) * (0.5 + 0.5 * (rng.random(len(t)) > 0.5))
    x += 0.4 * noise(t, 90, 420) * np.interp(t, [0, 0.1, 0.35, 0.9], [0, 1, 0.4, 0])
    save("rubble", variant, x, 0.8, 1.3)


ALL = {"step": (step, 4), "knuckle": (knuckle, 4), "servo": (servo, 4), "piston": (piston, 3), "creak": (creak, 4), "roar": (roar, 3),
       "huff": (huff, 3), "swing": (swing, 4), "blow": (blow, 4), "slam": (slam, 3), "grab": (grab, 3), "leap": (leap, 3),
       "crater": (crater, 3), "rubble": (rubble, 3)}

if __name__ == "__main__":
    for name, (make, count) in ALL.items():
        if len(sys.argv) > 1 and name not in sys.argv[1:]:
            continue
        for i in range(1, count + 1):
            make(i)
    if len(sys.argv) < 2 or "burnout" in sys.argv[1:]:
        burnout()
