#!/usr/bin/env python3
"""Render weapon and Foley reference strips from the final PCM masters.

Run from the project root. See CREDITS.md for the CC BY recordings.
These strips omit pitch jitter and Godot's room reverb for direct comparison.
"""
from pathlib import Path
import subprocess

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


def foley_preview():
    """19 seconds of isolated cues at listening levels, in game order."""
    out = np.zeros((19 * g.SR, 1))
    for i, name in enumerate(("wheel_open_1", "wheel_tick_1", "wheel_tick_2", "wheel_tick_3",
                              "menu_accept_1", "menu_back_1")):
        play(out, 0.15 + i * 0.26, name, 2)
    for i, surface in enumerate(("concrete", "wood", "metal", "dirt")):
        for j in range(4):
            at = 1.93 + i * 1.31 + j * 0.29
            play(out, at, f"step_{surface}_{j+1}", -2)
            if i >= 2:
                play(out, at, f"step_gear_{j%3+1}", -7)
    play(out, 7.21, "slide_1")
    play(out, 7.97, "step_concrete_3", -4)
    play(out, 7.97, "step_land_2", -4)
    play(out, 8.65, "draw_1")
    for start, prefix in ((9.08, "mp5"), (11.37, "mg42")):
        for t, cue in ((0, "reload_start"), (0.38, "mag_out"), (1.08, "mag_in"), (1.67, "slide_release")):
            play(out, start + t, f"{prefix}_{cue}_1", -1)
    for i, surface in enumerate(("concrete", "wood", "dirt", "can", "drywall", "metal", "glass", "steel", "flesh")):
        play(out, 13.68 + i * 0.36, f"impact_{surface}_1", -1)
    for i, cue in enumerate(("hit_marker", "armor_hit", "headshot", "kill")):
        play(out, 17.13 + i * 0.45, cue + "_1", -1)
    path = PREVIEWS / "polish" / "foley.ogg"
    path.parent.mkdir(parents=True, exist_ok=True)
    subprocess.run([g.ffmpeg(), "-v", "error", "-y", "-f", "f32le", "-ar", str(g.SR), "-ac", "1", "-i", "-",
                    "-c:a", "libvorbis", "-q:a", "6", "-metadata", "title=GRAFT | Foley",
                    "-metadata", "comment=Original Foley generated with OpenAI Sound. CC0 source credits in CREDITS.md.",
                    str(path)], input=g.limit(out * 1.6, -2.8).astype("<f4").tobytes(), check=True)


def main():
    foley_preview()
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
