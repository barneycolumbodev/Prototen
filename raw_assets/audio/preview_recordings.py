#!/usr/bin/env python3
"""Render the MG42 and Model 629 reference strips from the final PCM masters.

Run from the project root. See CREDITS.md for the CC BY recordings.
These strips omit pitch jitter and Godot's room reverb for direct comparison.
"""
from pathlib import Path

import numpy as np
from scipy.io import wavfile

import _real_gun as g

SFX = Path("assets/audio/sfx")
PREVIEWS = Path("docs/previews")


def play(out, start, name, db=0.0):
    rate, x = wavfile.read(SFX / (name + ".wav"))
    assert rate == g.SR and x.dtype == np.int16
    if x.ndim == 1:
        x = x[:, None]
    start = round(start * g.SR)
    out[start:start + len(x)] += x * (10 ** (db / 20) / 32768)


def burst(out, start, prefix, count, interval, takes, tail_interval, db=0.0):
    next_tail = start
    for i in range(count):
        t = start + interval * i
        play(out, t, f"{prefix}_shot_{i % takes + 1}", db)
        if t >= next_tail:
            play(out, t, prefix + "_tail_1", db - 8)
            next_tail = t + tail_interval


def write(path, out):
    mastered = g.limit(out, -1.0)
    wavfile.write(path, g.SR, (mastered * 32767).astype(np.int16))


def main():
    mg = np.zeros((round(2.6 * g.SR), 2))
    burst(mg, 0.2, "mg42", 26, 0.05, 4, 0.22)
    write(PREVIEWS / "mg42_burst_preview.wav", mg)
    revolver = np.zeros((8 * g.SR, 2))
    burst(revolver, 0.25, "magnum44", 3, 0.82, 3, 0., 2.)
    for at, cue in ((3.1, "reload_start"), (3.58, "mag_out"), (4.35, "mag_in"), (4.86, "slide_release")):
        play(revolver, at, "magnum44_" + cue + "_1", -3)
    burst(revolver, 6., "magnum44", 1, 0.3, 3, 0., 2.)
    write(PREVIEWS / "magnum44_sound_preview.wav", revolver)


if __name__ == "__main__":
    main()
