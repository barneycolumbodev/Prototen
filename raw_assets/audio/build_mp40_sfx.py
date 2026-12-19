#!/usr/bin/env python3
"""The MP40, from the 1944 US Army Signal Corps film (public domain, CREDITS.md).

The 5 s mono excerpt in fetched/mp40/ is the soundtrack of MP40.ogv, 123-128 s:
ffmpeg -i MP40.ogv -map 0:a -ac 1 -c:a pcm_s16le mp40.wav
ffmpeg -i mp40.wav -ss 123 -t 5 -c:a flac mp40_1944_123s.flac
Four separate bursts. The first round of each and the reflection after the
third are free of narration. The narrow optical track needs a little high
end from saturation and weight from a slowed copy of its own low end.

- reload: cut from a real S&W M&P 40 Shield's handling recorded on a Zoom H5
  (".40 Pistol Various Foley", Freesound 567612, e9118586020, CC0: "Magazine
  out, Mag in, slide, dry fire, safety"), pitched down (the MP40's magazine
  is a long steel box, its bolt far heavier than a pistol's slide):
  reload_start the magazine release pressed, mag_out the magazine sliding
  free, mag_in one seated hard, slide_release (the empty reload's cocking:
  the handle pulled back onto the sear) a slide run back and home, dry_fire a
  trigger pulled on nothing. A real Uzi reload that came with the search
  (Freesound 677160) is, its page says, mixed from airsoft guns, so it isn't used.

Usage: python3 raw_assets/audio/build_mp40_sfx.py [out_dir]  (default assets/audio/sfx)
       --preview <wav>: also write a listening strip (a 10-round burst, a reload) there.
Needs numpy, scipy, ffmpeg.
"""
import os
import sys

import numpy as np
import _real_gun as g
from scipy.io import wavfile

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, "fetched", "mp40")
PREVIEW = sys.argv[sys.argv.index("--preview") + 1] if "--preview" in sys.argv else ""
ARGS = [a for a in sys.argv[1:] if not a.startswith("--") and a != PREVIEW]
OUT = ARGS[0] if ARGS else "assets/audio/sfx"
SR = g.SR
CYCLE = 0.115           # preview only, data/weapons/mp40.tres


def build_shots():
    raw = g.load(SRC, "mp40_1944_123s.flac")
    reflected = g.fade(g.highpass(g.clip(raw, 3.183, 0.25), 65), 0.032, 0.14)
    for v, start in enumerate((0.0573, 1.1712, 2.4537, 4.5422), 1):
        x = g.normalize(g.highpass(g.clip(raw, start, 0.092), 85), -1)
        x = g.peaking(x, 1250, 1.5)
        x += g.highpass(np.tanh(3 * x), 3700) * 0.32
        x += g.lowpass(g.pitch(x, 2.2)[:len(x)], 200) * 0.55
        x = g.weight(x, body_hz=140, body_db=2, low_drive=2.7, low_gain=0.55)
        x = g.fade(g.decay(x, 0.004, 0.040), 0.0004, 0.025)
        g.save(OUT, f"mp40_shot_{v}", g.burst_round(x, reflected, -22), -0.8,
               mono=True, level=(-17.1, 0.25))
    room = g.lowpass(g.highpass(g.clip(raw, 3.185, 1.2), 75), 2300)
    g.save(OUT, "mp40_tail_1", g.fade(room, 0.060, 0.72), -4, mono=True, level=(-28., 1.))


def foley(a, b, ratio, fade_out=0.08):
    x = g.load(SRC, "fs_567612_*.mp3")[int(a * SR):int(b * SR)]
    return g.fade(g.pitch(g.highpass(x, 70), ratio), 0.002, fade_out)


def strip(shots, tails, reload_parts):
    """A listening strip: a 10-round burst at the game's rate with a tail every 0.2 s, then a reload."""
    n = int(4.5 * SR)
    out = np.zeros((n, 2))
    for i in range(10):
        s = shots[i % len(shots)]
        at = int((0.2 + i * CYCLE) * SR)
        out[at:at + len(s)] += s[:max(0, n - at)]
    for i in range(0, 10, 2):
        at = int((0.2 + i * CYCLE) * SR)
        t = tails[0] * 10 ** (-8 / 20)
        out[at:at + len(t)] += t[:max(0, n - at)]
    at = int(2.2 * SR)
    for part in reload_parts:
        out[at:at + len(part)] += part[:max(0, n - at)]
        at += len(part) + int(0.25 * SR)
    return out


def main():
    build_shots()
    # The reload, from the M&P 40 Shield's foley (takes found on its spectrogram, in the order its page
    # lists them): 1.875 s the release pressed, 2.51/2.76 the magazine out; 28.34 a magazine seated;
    # 47.76/47.91 the slide run back and home; 60.06/60.18 a dry fire.
    g.save_handling(OUT, "mp40_reload_start_1", foley(1.80, 2.08, 1.15, 0.05), -9.0)
    g.save_handling(OUT, "mp40_mag_out_1", foley(2.42, 3.02, 1.15, 0.12), -3.0)
    g.save_handling(OUT, "mp40_mag_in_1", foley(28.30, 28.78, 1.18, 0.1), -1.5)
    g.save_handling(OUT, "mp40_slide_release_1", foley(47.70, 48.16, 1.22, 0.1), -1.5)
    g.save_handling(OUT, "mp40_dry_fire_1", foley(60.02, 60.32, 1.1, 0.06), -7.0)
    if PREVIEW:
        shots = [g.load(OUT, f"mp40_shot_{v}.wav") for v in range(1, 5)]
        reloads = [g.load(OUT, f"mp40_{cue}_1.wav") for cue in ("mag_out", "mag_in", "slide_release")]
        mix = strip(shots, [g.load(OUT, "mp40_tail_1.wav")], reloads)
        x = g.limit(g.normalize(mix, 0.5), -1.0)
        wavfile.write(PREVIEW, SR, (np.clip(x, -1, 1) * 32767).astype(np.int16))
        print(f"  preview: {PREVIEW}")


if __name__ == "__main__":
    main()
