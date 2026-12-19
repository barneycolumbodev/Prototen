#!/usr/bin/env python3
"""The .44 Magnum's sounds, from real recordings (see CREDITS.md).

Owner, 2026-11-23: "really, really punchy ... a meaty fucking hand cannon ...
choose another real sound." Every sound here is cut from a recording of a real
revolver; only the low end is reinforced (a phone speaker can't play what a
magnum puts below 100 Hz, so the weight has to come from 100-300 Hz).

Sources (raw_assets/audio/fetched/magnum/):
- shot and tail: dcsimon, "44 Magnum.wav" (Freesound 139979, CC BY 3.0),
  field recording edited by IDontLikeFruit / LUDATOR Interactive. The make
  and model of the recorded .44 are unspecified. Source and licence travel
  in src/audio/sound_credits.gd. Three reports in the edit, which appear
  to come from the same original take. Shape each separately, leaving
  headroom for the player's +2 dB gain, and feed the real reflections
  into a short series of outdoor echoes for the Tail bus.
- Handling cues were all recorded separately (CC0, Freesound).
- reload_start (cylinder latch, the crane swinging out): "Clean Revolver Reload"
  (Freesound 177863, Dredile, CC0; a prop revolver and real cases).
- mag_in (the speedloader pushing six rounds in, its knob turned): "Revolver
  Reload Break 2" (Freesound 722902, tkane0512, CC0: "break, speed loader, close").
- mag_out (the ejector rod slapped, the cases raining down): ".22lr Revolver
  ejecting bullets from cylinder" (Freesound 693125, serøutōnin--deprivəd, CC0),
  pitched down a fifth: .44 cases are three times the size.
- slide_release (the cylinder snapped shut): "22lr revolver handling clicking
  foley" (Freesound 677159) and tkane0512's close, pitched down.
- dry_fire (the hammer falling on an empty chamber): "Revolver Dryfire"
  (Freesound 508745, AugustSandberg, CC0: a Ruger GP100 .357 Magnum, 96 kHz).

Usage: python3 raw_assets/audio/build_magnum44_sfx.py [out_dir]  (default assets/audio/sfx)
Needs numpy, scipy, ffmpeg.
"""
import os
import sys

import numpy as np

import _real_gun as g

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, "fetched", "magnum")
OUT = sys.argv[1] if len(sys.argv) > 1 else "assets/audio/sfx"
SR = g.SR

def cut(pattern, a, b):
    return g.load(SRC, pattern)[int(a * SR):int(b * SR)]


def build_shots():
    raw = g.load(SRC, "magnum44_field.wav")
    for v, (start, ratio) in enumerate(((0.0118, 1.), (0.4802, 0.99), (0.8334, 1.018)), 1):
        take = g.pitch(g.clip(raw, start, 0.334), ratio)
        shot = g.normalize(g.highpass(take, 60), -1)
        body = g.lowpass(g.pitch(shot, 2.38)[:len(shot)], 133)
        x = shot + 0.76 * g.normalize(body, -1)
        x = g.weight(x, body_hz=150, body_db=3.5, low_drive=2.5, low_gain=0.52)
        x = g.fade(g.duck_echo(x, 0.032, 0.090, 14), 0.0004, 0.120)
        g.save(OUT, f"magnum44_shot_{v}", x, -2.65, mono=True, level=(-11.3, 0.25))
    room = g.lowpass(g.highpass(g.pitch(g.clip(raw, 0.114, 0.270), 1.21), 70), 2400)
    room = g.fade(room, 0.060, 0.115)
    echo = g.echoes(room, ((0.022, 1), (0.125, 0.56), (0.274, 0.30), (0.466, 0.15), (0.587, 0.07)))
    g.save(OUT, "magnum44_tail_1", echo, -4, mono=True, level=(-24.8, 1.0))


def main():
    build_shots()
    # Cylinder latch and the crane swinging out.
    g.save_handling(OUT, "magnum44_reload_start_1", g.fade(cut("fs_177863_*.mp3", 0.27, 0.68), 0.002, 0.06), -4.0)
    # Ejector rod slapped, the cases raining down (pitched a fifth down: .44 brass).
    ej = g.pitch(cut("fs_693125_*.mp3", 0.03, 1.25), 1.5)
    g.save_handling(OUT, "magnum44_mag_out_1", g.fade(g.peaking(ej, 300, 3.0, 0.8), 0.001, 0.25), -2.0)
    # Speedloader: the rounds ringing into the chambers, the loader's knob turned.
    sl = g.pitch(cut("fs_722902_*.mp3", 1.36, 1.78), 1.12)
    g.save_handling(OUT, "magnum44_mag_in_1", g.fade(sl, 0.001, 0.08), -2.5)
    # Cylinder snapped shut (two takes).
    g.save_handling(OUT, "magnum44_slide_release_1", g.fade(g.pitch(cut("fs_677159_*.mp3", 0.26, 0.64), 1.2), 0.001, 0.08), -1.0)
    g.save_handling(OUT, "magnum44_slide_release_2", g.fade(g.pitch(cut("fs_722902_*.mp3", 2.22, 2.56), 1.15), 0.001, 0.08), -1.5)
    # The hammer falling on an empty chamber.
    g.save_handling(OUT, "magnum44_dry_fire_1", g.fade(cut("fs_508745_*.mp3", 4.56, 4.82), 0.001, 0.05), -6.0)
    g.save_handling(OUT, "magnum44_reload_cancel_1", g.fade(g.pitch(cut("fs_677159_*.mp3", 0.07, 0.24), 1.2), 0.001, 0.04), -8.0)


if __name__ == "__main__":
    main()
