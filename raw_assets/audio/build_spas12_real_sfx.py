#!/usr/bin/env python3
"""The SPAS-12's shot and pump from real recordings (CC0; see CREDITS.md).

Owner, 2026-11-21: "the sound effects for it are terrible. I want you to find a
real pump shotgun sound effect ... It sounds like a fucking arcade game with
coins." The synthesized pump (build_spas12_sfx.py) was ringing sine partials,
which is what a coin sounds like; a real rack is broadband steel-on-steel noise.

Sources (raw_assets/audio/fetched/):
- pump: "Remington 870 12 gauge shotgun pump racking cha chock" (Freesound
  755495, TotallyPhilip, CC0): sixteen racks of a real 870. Each rack is cut in
  two: the back stroke (the unlock, the bars running back, the hard stop at the
  rear) and the forward stroke (the next shell lifted, the bolt locking home).
  Three racks give three variants of each, so no two pumps sound the same.
- shot and tail: duesto’s own Franchi SPAS-12 in Slovakia (Freesound 156904,
  CC0). Three differently mastered variants of one report, with a separate
  reflection layer from the same recording, played 8 dB under the shot.

The game starts the pump sounds early (WeaponData.pump_back_sound_t,
pump_forward_sound_t) so the recorded stop and lock land when the animated
fore-end reaches the rear and home.

Usage: python3 raw_assets/audio/build_spas12_real_sfx.py [out_dir]  (default assets/audio/sfx)
Needs ffmpeg, numpy, scipy.
"""
import os
import sys

import numpy as np

import _real_gun as g

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, "fetched")
OUT = sys.argv[1] if len(sys.argv) > 1 else "assets/audio/sfx"
SR = g.SR

RACK_SOURCE = "fs_755495_*.mp3"
RACK_PICKS = (2, 6, 11)  # which of the sixteen racks become variants 1..3
SHOT_SOURCE = "firearms/fs_156904_SPAS-12_by_duesto.ogg"


def racks():
    x = g.load(SRC, RACK_SOURCE, 1)
    p = g.peaks(x, rel=0.5, gap=0.15)
    # Each rack is a rear stop then a lock about 0.2 s later.
    pairs = []
    i = 0
    while i + 1 < len(p):
        if 0.15 * SR < p[i + 1] - p[i] < 0.3 * SR:
            pairs.append((p[i], p[i + 1]))
            i += 2
        else:
            i += 1
    print(f"  {len(pairs)} racks found")
    backs, fwds = [], []
    for k in RACK_PICKS:
        stop, lock = pairs[k]
        # back: from the unlock (~0.1 s before the stop) to just before the forward push
        b0 = stop - int(0.105 * SR)
        f0 = lock - int(0.115 * SR)
        back = x[b0:f0 - int(0.005 * SR)]
        fwd = x[f0:lock + int(0.26 * SR)]
        backs.append((back, (stop - b0) / SR))
        fwds.append((fwd, (lock - f0) / SR))
    return backs, fwds


def build_shots():
    raw = g.load(SRC, SHOT_SOURCE)
    # The field recording overloads its microphone at the muzzle blast.
    # Soften the clipped top end and restore weight using the take's own
    # bass. Cut before the second sharp transient (~490 ms) so the pump
    # still follows the hand. Leave headroom for the in-game +2 dB gain.
    for v, (ratio, hz) in enumerate(((1.03, 145), (0.991, 162), (1.05, 138)), 1):
        take = g.pitch(g.clip(raw, 0.0131, 0.415), ratio)
        x = g.lowpass(g.highpass(take, 48), 5300, 3)
        x = g.peaking(x, 1900, 2.)
        sub = g.lowpass(g.pitch(x, 1.62)[:len(x)], 150)
        x = g.normalize(x, -1) + 0.62 * g.normalize(sub, -1)
        x = g.weight(x, body_hz=hz, body_db=2.8, low_drive=1.8, low_gain=0.34, sat=1.28)
        t = np.arange(len(x)) / SR
        x *= (1 + 0.45 * np.exp(-t / 0.009))[:, None]
        x = g.fade(g.duck_echo(x, 0.031, 0.083, 11), 0.00035, 0.175)
        g.save(OUT, f"spas12_shot_{v}", x, -2.65, mono=True, level=(-13.1, 0.25))
    room = g.lowpass(g.highpass(g.pitch(g.clip(raw, 0.284, 0.184), 1.11), 70), 2300)
    room = g.fade(room, 0.04, 0.08)
    echo = g.echoes(room, ((0.04, 0.88), (0.127, 0.66), (0.19, 0.64), (0.258, 0.47),
                           (0.335, 0.38), (0.418, 0.27), (0.527, 0.19), (0.632, 0.12), (0.744, 0.07)))
    g.save(OUT, "spas12_tail_1", echo, -5, mono=True, level=(-25., 1))


def main():
    print("SPAS-12 from recordings:")
    backs, fwds = racks()
    for v, (b, at) in enumerate(backs, 1):
        g.save_handling(OUT, f"spas12_pump_back_{v}", g.fade(b, 0.001, 0.012), -1.0)
        print(f"    rear stop {at:.3f} s in")
    for v, (f, at) in enumerate(fwds, 1):
        g.save_handling(OUT, f"spas12_pump_forward_{v}", g.fade(f, 0.001, 0.08), -0.5)
        print(f"    lock {at:.3f} s in")
    build_shots()


if __name__ == "__main__":
    main()
