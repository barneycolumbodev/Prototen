#!/usr/bin/env python3
"""The Saiga-12K's bolt at work (owner, 2026-12-25): the carrier hitting the rear of the receiver, then slamming home.

Cut from GRAFT's own banks, all CC0 recordings of real guns (see CREDITS.md): the Remington 870 rack of the SPAS-12,
the Kalashnikov-pattern receiver of the Saiga's charging handle, and the heavy bolt of the Kestrel's. PlayerWeapon plays
them with the animated carrier, so each starts on its transient.
Run python3 raw_assets/audio/build_saiga_bolt_sfx.py from the project root.
"""
import numpy as np
from scipy import signal
from scipy.io import wavfile

import _real_gun as rg

OUT = "assets/audio/sfx"
SR = rg.SR


def take(name, speed=1., rel=.35):
    """A bank's first take from its hardest hit on."""
    sr, x = wavfile.read(f"{OUT}/{name}_1.wav")
    x = x.astype(float) / 32768
    x = np.stack([x, x], axis=1) if x.ndim == 1 else x
    if sr != SR:
        x = signal.resample_poly(x, SR, sr, axis=0)
    level = np.abs(x).max(axis=1)
    top = int(level.argmax())
    near = np.nonzero(level[:top + 1] > rel * level[top])[0]
    first = int(near[near > top - int(.012 * SR)][0])
    return rg.pitch(x[max(0, first - int(.0006 * SR)):], speed)


def mix(seconds, *layers):
    out = np.zeros((round(seconds * SR), 2))
    for x, gain, delay in layers:
        a = round(SR * delay)
        n = min(len(x), len(out) - a)
        out[a:a + n] += rg.normalize(x[:n], 0.) * gain
    return rg.fade(out, .0004, min(.09, seconds * .4))


back = mix(.13, (take("spas12_pump_back", .86), 1., 0.), (take("saiga_slide_release", .8), .45, .004))
back = rg.weight(rg.lowpass(rg.highpass(back, 70), 4200), body_hz=250, body_db=5., low_gain=.4, thump_gain=.25, thump_hz=88)
rg.save(OUT, "saiga_back_1", back, -4.)
home = mix(.21, (take("saiga_slide_release", .84), 1., 0.), (take("kestrel_slide_release", .95), .6, .003),
           (take("spas12_pump_forward", .82), .55, .008))
home = rg.weight(rg.highpass(home, 60), body_hz=300, body_db=6., low_gain=.45, thump_gain=.35, thump_hz=74)
rg.save(OUT, "saiga_slam_1", home, -2.5)
