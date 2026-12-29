"""Render the SCAR-UH Hati's cues from GRAFT's own sound banks.

A .50 through a short barrel and a can: the crack is held down, the blast is a
hard, low thump in the chest with the gas behind it, and what's left is steel
(design §4.20). Its layers are the real recordings behind the M14, MP5, .44
Magnum, MG42 and Fenrir banks. The .44 and MG42 are CC BY: see CREDITS.md and
src/audio/sound_credits.gd. Run after build_fenrir_sfx.py:

    python3 raw_assets/audio/build_hati_sfx.py [out_dir]

The bolt's rear stop and closing slam play off the animated travel, like the
Fenrir's (PlayerWeapon).
"""
import sys

import numpy as np
from scipy import signal
from scipy.io import wavfile

import _real_gun as rg

BANK = "assets/audio/sfx"
SR = rg.SR


def take(name, speed=1., k=1, start=0.):
    sr, x = wavfile.read(f"{BANK}/{name}_{k}.wav")
    x = x.astype(float) / 32768
    if x.ndim == 1:
        x = np.stack([x, x], axis=1)
    if sr != SR:
        x = signal.resample_poly(x, SR, sr, axis=0)
    return rg.pitch(x[round(start * SR):], speed)


def mix(seconds, *layers):
    out = np.zeros((round(seconds * SR), 2))
    for x, gain, delay in layers:
        a = round(SR * delay)
        n = min(len(x), len(out) - a)
        out[a:a + n] += rg.normalize(x[:n], 0.) * gain
    return rg.fade(out, .00035, min(.09, seconds * .3))


def steel(first, second, duration, pitch, hz):
    a, b = (take(name, pitch, start=t) for name, t in (first, second))
    x = mix(duration, (a, 1., 0.), (b, .55, .006))
    return rg.weight(rg.highpass(x, 110), body_hz=hz, body_db=4., low_gain=.26, thump_gain=.06, thump_hz=118)


def main(out):
    def save(name, x, peak, level=None):
        rg.save(out, "hati_" + name, x, peak, level=level)

    for i in range(1, 5):
        k = (i - 1) % 3 + 1
        wob = 1. + .02 * (i - 2.5)
        # The report the can lets out: the M14's body with the top off it.
        body = rg.lowpass(rg.decay(take("m14_shot", .93 * wob, k), .022, .046), 1750, 3)
        punch = rg.lowpass(rg.decay(take("magnum44_shot", .96 * wob, k), .03, .06), 420)
        gas = rg.highpass(rg.lowpass(take("mp5_shot", .80 * wob, i), 5200), 620)
        crack = rg.decay(rg.highpass(take("mg42_shot", .92 * wob, k), 2600), .006, .013)
        bolt = rg.highpass(take("fenrir_back", 1.12 * wob), 900)
        x = mix(.36, (body, .92, 0.), (punch, .86, .0015), (rg.decay(gas, .05, .06), .80, .001),
                (crack, .28, 0.), (bolt, .24, .030))
        x = rg.weight(x, body_hz=230, body_db=5., low_gain=.24, thump_gain=.30, thump_hz=54, thump_tau=.058)
        save(f"shot_{i}", x, -1., (-11.5, .09))
    # Little of it reaches the walls, and none of the snap.
    save("tail_1", rg.fade(rg.lowpass(take("m14_tail", .96), 1150), .02, .34), -13.)

    back, front = ("spas12_pump_back", .099), ("spas12_pump_forward", .106)
    snap, lock = ("mp40_slide_release", .067), ("governor_lever_close", .058)
    save("back_1", steel(back, lock, .085, 1.42, 520), -6.)
    save("slam_1", steel(snap, front, .115, 1.27, 640), -4.)
    save("slide_release_1", steel(snap, back, .135, 1.30, 480), -5.)
    # The same magazine well and trigger as the Fenrir, a lighter gun round them.
    for cue, peak in (("dry_fire", -8.), ("reload_start", -9.), ("mag_out", -6.), ("mag_in", -4.),
                      ("reload_cancel", -9.)):
        x = take("fenrir_" + cue, 1.09)
        save(cue + "_1", rg.highpass(rg.peaking(x, 1900, 2.5, .9), 95), peak)


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else BANK)
