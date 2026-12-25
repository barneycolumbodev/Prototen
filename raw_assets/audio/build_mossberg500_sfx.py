#!/usr/bin/env python3
"""The Mossberg 500's pump, from two real Mossbergs being racked (CC0; see CREDITS.md).

Owner, 2026-12-25: "like a satisfying pump". Until then the stolen shotgun borrowed the SPAS-12's rack.

Sources (raw_assets/audio/fetched/mossberg/):
- "shotgun_rack.wav" (Freesound 351226, Pacifici): a 590A1 racked once, close, loud and heavy. The body of every stroke.
- "Pump Action Shotgun" (Freesound 387190, awrmacd): four racks of a Mossberg 12 gauge, clean and sharp. A different one
  on top each time, so no two pumps sound the same.
Each stroke is laid over the other on its hard stop, then given weight with its own low end at half speed (a phone can't
play a real action's thud). The stop of the back stroke and the lock of the forward one sit LEAD seconds into the files:
data/weapons/snatched/mossberg500.tres starts them that much early.

Usage: python3 raw_assets/audio/build_mossberg500_sfx.py [out_dir]  (default assets/audio/sfx)
"""
import os
import sys

import numpy as np

import _real_gun as g

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, "fetched/mossberg")
OUT = sys.argv[1] if len(sys.argv) > 1 else "assets/audio/sfx"
SR = g.SR
LEAD = 0.092
HEAVY = (0.337, 0.615)                                      # where the stop and the lock are, by eye, s
SHARP = ((1.555, 1.802), (2.952, 3.352), (4.243, 4.432))
PITCH = (1.0, 1.035, 0.97)


def stroke(pattern, near, before, after, ratio):
    """One stroke, its loudest moment exactly `before` s in."""
    x = g.highpass(g.load(SRC, pattern, 1), 70)
    a = int((near - 0.03) * SR)
    hit = a + int(np.argmax(g.envelope(x[a:a + int(0.06 * SR)], 1.5)))
    x = g.pitch(x[hit - int(before / ratio * SR):hit + int(after / ratio * SR)], ratio)
    return x[:int((before + after) * SR) - 8]


def build(name, which, after, low, peak_db):
    for v, (times, ratio) in enumerate(zip(SHARP, PITCH), 1):
        heavy = g.limit(g.normalize(stroke("fs_351226_*.mp3", HEAVY[which], LEAD, after, 1.06 * ratio), 0), -5)
        sharp = g.normalize(stroke("fs_387190_*.mp3", times[which], LEAD, after, 1.02 * ratio), -1)
        n = min(len(heavy), len(sharp))
        x = 0.80 * heavy[:n] + 0.75 * sharp[:n]
        hit = int(LEAD * SR)
        sub = np.zeros_like(x)
        slow = g.lowpass(g.pitch(x[hit - int(0.004 * SR):], 2.1), 330)[:n - hit]
        sub[hit:hit + len(slow)] = g.fade(slow, 0.001, 0.05)
        x = g.lowpass(g.peaking(g.peaking(x, 240, 5, 0.8), 1500, 2.5, 0.8), 9500, 1)
        x = np.tanh(1.5 * (g.normalize(x, -2) + low * g.normalize(sub, 0))) / np.tanh(1.5)
        g.save_handling(OUT, f"mossberg500_{name}_{v}", g.fade(x, 0.004, 0.09), peak_db)
        print(f"  {name} {v}: {n / SR:.3f} s, the hit {np.argmax(g.envelope(x, 1.5)) / SR:.3f} s in")


print("Mossberg 500 pump:")
build("pump_back", 0, 0.125, 0.45, -1.0)
build("pump_forward", 1, 0.26, 0.75, -0.5)
