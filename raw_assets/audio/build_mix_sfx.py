#!/usr/bin/env python3
"""Two sounds the mix needs (docs/design.md §4.14b), from sounds already built.

- gun_crowd: a loop of several rifles somewhere over there, the one bed that
  the guns too many to follow run into. Cut from the enemies' own reports
  (enemy_t56, enemy_smg; their recordings are in CREDITS.md), with the
  outdoor decay on them and the top taken off.
- hatchet_breath: the breath a Hatchet Man takes through his teeth as the
  blade goes up. Synthesized: noise through a mouth's formants.

Usage: python3 raw_assets/audio/build_mix_sfx.py [out_dir]
"""
from pathlib import Path
import sys

import numpy as np
from scipy import signal
from scipy.io import wavfile

import _real_gun as g

SR = g.SR
SFX = "assets/audio/sfx"
LOOP = 6.0


def wrap_add(out, at, x):
    i = np.arange(round(at * SR), round(at * SR) + len(x)) % len(out)
    np.add.at(out, i, x)


def crowd(rng):
    ak = [g.load(SFX, f"enemy_t56_shot_{i}.wav", 1)[:, 0] for i in (1, 2, 3)]
    smg = [g.load(SFX, f"enemy_smg_shot_{i}.wav", 1)[:, 0] for i in (1, 2, 3)]
    tail = g.load(SFX, "enemy_t56_tail_1.wav", 1)[:, 0]
    out = np.zeros(round(LOOP * SR))
    # Four men: how far (dB, cut), their gun, its rhythm.
    for db, takes, gap, rounds in ((0, ak, 0.1, (3, 6)), (-2, ak, 0.1, (3, 5)), (-3, smg, 0.092, (4, 9)), (-5, ak, 0.11, (2, 5))):
        t = rng.uniform(0, 0.8)
        while t < LOOP - 0.05:
            n = int(rng.integers(rounds[0], rounds[1] + 1))
            for k in range(n):
                shot = takes[int(rng.integers(3))] * 10 ** ((db + rng.uniform(-1.5, 1.5)) / 20)
                wrap_add(out, t + rng.uniform(-0.006, 0.006) + 0.02, shot)
                t += gap
            wrap_add(out, t - gap + 0.05, tail * 10 ** ((db - 9) / 20))
            t += rng.uniform(0.5, 1.3)
    # Filter round the loop, so the seam is filtered like the rest.
    three = np.tile(out, 3)[:, None]
    three = g.lowpass(g.highpass(three, 90), 4200)
    x = three[len(out):2 * len(out)]
    # The crack of each report held down: a crowd is a rumble with edges.
    env = np.sqrt(signal.filtfilt(*signal.butter(1, 9 / (SR / 2)), np.tile(x[:, 0] ** 2, 3)))[len(out):2 * len(out)]
    x = np.tanh(x / (3.2 * (2.5 * env.mean() + env)[:, None]) * 2.2)
    return x * 10 ** ((-19 - g.rms_db(x)) / 20)


def breath(rng, seconds):
    n = round(seconds * SR)
    noise = rng.standard_normal(n + SR // 10)
    x = np.zeros(n)
    # Air drawn in through the teeth: a hiss over the hollow of the mouth.
    for hz, q, gain in ((780, 2.2, 0.55), (1650, 3.0, 0.9), (2700, 3.0, 1.0), (4300, 2.0, 0.6)):
        b, a = signal.iirpeak(hz * rng.uniform(0.94, 1.06), q, SR)
        x += gain * signal.lfilter(b, a, noise)[SR // 10:]
    t = np.linspace(0, 1, n)
    # It rises, flutters once and is cut off by the throat closing.
    shape = np.clip(t / 0.62, 0, 1) ** 1.6 * np.clip((1 - t) / 0.10, 0, 1) ** 0.7
    shape *= 1 + 0.18 * np.sin(2 * np.pi * (31 + 6 * rng.random()) * t * seconds)
    return (x * shape)[:, None]


def main(out):
    Path(out).mkdir(parents=True, exist_ok=True)
    rng = np.random.default_rng(1212)
    x = crowd(rng)
    wavfile.write(Path(out) / "gun_crowd_1.wav", SR, np.rint(np.clip(x[:, 0], -0.95, 0.95) * 32767).astype(np.int16))
    for i in range(3):
        y = breath(rng, (0.31, 0.27, 0.34)[i])
        y = g.fade(y, 0.004, 0.012)
        y = g.limit(y * 10 ** ((-16 - g.rms_db(y)) / 20), -3.0)
        wavfile.write(Path(out) / f"hatchet_breath_{i + 1}.wav", SR, np.rint(y[:, 0] * 32767).astype(np.int16))


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else SFX)
