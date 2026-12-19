#!/usr/bin/env python3
"""Build four MG42 reports and their reflections. See CREDITS.md for attribution.

The licensed source is Lubini's "MG 42 (Solo) WW2.wav" (Freesound 338242,
CC BY 4.0), a recording of a real MG42 with additional layers. Our FLAC
joins two mono excerpts of this sound (0.66–1.13 s, 1.33–1.59 s).
Each report occupies one in-game 50 ms interval plus a short overlap.
Sfx controls fire timing and tail playback. Belt and dry-fire cues stay intact.

Usage: python3 raw_assets/audio/build_mg42_real_sfx.py [out_dir] [--analyse]
Requires NumPy, SciPy and ffmpeg (or imageio-ffmpeg).
"""
import argparse
from pathlib import Path

import numpy as np

import _real_gun as g

SRC = Path(__file__).resolve().parent / "fetched" / "mg42"
CUES = (0.0874, 0.2442, 0.3335, 0.4060)


def build(out, analyse=False):
    raw = g.load(SRC, "fs_338242_MG42_Lubini_excerpts.flac")
    for v, start in enumerate(CUES, 1):
        take = g.clip(raw, start, 0.061)
        x = g.normalize(g.highpass(take, 62), -1)
        x = g.peaking(x, 3200, 2.5)
        x = g.weight(x, body_hz=180, body_db=1.5, low_gain=0.19, low_drive=1.7, sat=1.1)
        t = np.arange(len(x)) / g.SR
        x *= (1 + 0.55 * np.exp(-t / 0.006))[:, None]
        x = g.fade(g.decay(np.tanh(2.2 * x), 0.016, 0.026), 0.0004, 0.012)
        if analyse:
            print(f"cue {v} at {start:.4f}s, peak {g.envelope(take).argmax()/g.SR*1000:.1f} ms into cut")
        else:
            g.save(out, f"mg42_shot_{v}", x, -1.45, mono=True, level=(-13.8, 0.05))
    if analyse:
        return
    # A short sequence of reflections, all from the post-burst decay.
    room = g.lowpass(g.highpass(g.pitch(g.clip(raw, 0.47, 0.26), 1.15), 60), 3500)
    room = g.fade(room, 0.008, 0.095)
    echo = g.echoes(room, ((0., 1), (0.074, 0.65), (0.145, 0.55), (0.231, 0.42),
                           (0.323, 0.25), (0.465, 0.13), (0.598, 0.09)))
    g.save(out, "mg42_tail_1", echo, -4, mono=True, level=(-21.5, 1))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("out_dir", nargs="?", default="assets/audio/sfx")
    parser.add_argument("--analyse", action="store_true", help="Print transient positions without writing.")
    args = parser.parse_args()
    build(args.out_dir, args.analyse)
