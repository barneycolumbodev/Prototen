#!/usr/bin/env python3
"""Master the Kestrel from CC0 field recordings. See CREDITS.md.

Run python3 raw_assets/audio/build_kestrel_sfx.py [out_dir] [--preview path.wav]
from the repository root. Requires NumPy, SciPy and ffmpeg.
All input is in raw_assets/audio/fetched.
"""
import argparse
from pathlib import Path

import numpy as np
from scipy.io import wavfile

import _real_gun as rg

SRC = Path(__file__).resolve().parent / "fetched"
SR = rg.SR


def write(path, audio):
    wavfile.write(path, SR, np.rint(np.clip(audio, -1, 1) * 32767).astype(np.int16))
    print(f"{path.name}: {len(audio)/SR:.3f} s, first 100 ms {rg.rms_db(audio[:SR//10]):.1f} dBFS RMS")


def envelope(audio, points):
    """Apply the same gain ride (seconds, dB) to both channels."""
    times, gains = zip(*points)
    db = np.interp(np.arange(len(audio)) / SR, times, gains)
    return audio * (10 ** (db / 20))[:, None]


def rifle(out, preview):
    # areniporgen, Freesound 737570. One outdoor .50 BMG discharge from
    # a suppressed TAC-50. Keep the original attack, pitch and stereo field.
    take = rg.load(SRC / "firearms", "fs_737570_*.mp3")
    take = take[round(.012 * SR):]
    take = rg.highpass(take, 38)
    take = rg.peaking(take, 88, 4.0, .85)
    take = rg.peaking(take, 740, -2.0, 1.1)
    take = rg.peaking(take, 3200, -3.2, .72)
    take = rg.lowpass(take, 14500)

    # The recording's gain brings the distant reflections nearly
    # level with the muzzle. Restore the initial crack and let the body recede.
    # Three subtle EQ/decay variations of that same take for the random bank.
    shots = []
    for i, (body, air, fall) in enumerate(((3.5, -2., 0.), (4., -3., 1.), (3., -1., -1.)), 1):
        shot = rg.peaking(take[:round(.43 * SR)], 175, body, .9)
        shot = rg.peaking(shot, 7100, air, .85)
        shot = envelope(shot, [(0., 2.), (.018, 1.), (.07, -2.), (.13, -4.5),
                               (.21, -8. + fall), (.32, -11. + fall), (.43, -18.)])
        shot = rg.fade(shot, .0008, .09)
        gain = -10.8 - rg.rms_db(shot[:SR//10])
        shot = rg.limit(shot * 10 ** (gain / 20), -1.8, release=.018)
        shots.append(shot)
        write(out / f"kestrel_shot_{i}.wav", shot)

    # Sfx starts both players at the trigger. Keep the original time offset
    # on the Tail bus so it carries only the outdoor return.
    tail = rg.lowpass(take[:round(2.75 * SR)], 4100)
    tail = envelope(tail, [(.32, 0.), (.51, -2.), (1., -6.), (1.4, -12.), (2.75, -18.)])
    tail[:round(.30 * SR)] = 0
    tail[round(.30 * SR):] = rg.fade(tail[round(.30 * SR):], .14, .57)
    tail = rg.normalize(tail, -3.0)
    write(out / "kestrel_tail_1.wav", tail)

    if preview:
        # The first report and its own return at Sfx.play_shot's -8 dB.
        # Leave off the action, room processing and hit sounds for audition.
        solo = tail * 10 ** (-8 / 20)
        solo[:len(shots[0])] += shots[0]
        preview.parent.mkdir(parents=True, exist_ok=True)
        write(preview, np.pad(solo, ((round(.1 * SR), 0), (0, 0))))


def handling(out):
    # Single cuts of real hardware. The slide events are fired at contact
    # by ViewmodelMotion, so trim the run-up to each stop.
    pump = rg.load(SRC, "fs_755495_*.mp3")             # TotallyPhilip, Remington 870
    pistol = rg.load(SRC / "mp40", "fs_567612_*.mp3")  # e9118586020, M&P40 Shield
    for name, source, start, end, peak in [
        ("back", pump, 2.410, 2.521, -8.0),
        ("slam", pump, 2.611, 2.891, -6.0),
        ("slide_release", pistol, 49.384, 49.819, -4.0),
        ("reload_start", pistol, 1.849, 2.073, -7.5),
        ("mag_out", pistol, 2.445, 2.940, -4.0),
        ("mag_in", pistol, 28.310, 28.803, -3.0),
        ("dry_fire", pistol, 60.040, 60.326, -7.0),
        ("reload_cancel", pistol, 46.054, 46.203, -9.0),
    ]:
        cut = source[round(start * SR):round(end * SR)]
        if name == "mag_out":
            # Retain the scrape as the magazine starts moving. The latch
            # at the end is much louder than the first part of the slide.
            cut = envelope(cut, [(0., 16.), (.20, 16.), (.30, 0.)])
        cut = rg.peaking(rg.highpass(cut, 74), 230, 3.0, .9)
        cut = rg.peaking(cut, 4300, -2.0, .9)
        cut = rg.fade(cut, .001, min(.08, (end - start) * .26))
        write(out / f"kestrel_{name}_1.wav", rg.normalize(cut, peak))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("out", type=Path, nargs="?", default=Path("assets/audio/sfx"))
    parser.add_argument("--preview", type=Path, help="Also write an isolated .50 BMG shot")
    args = parser.parse_args()
    args.out.mkdir(parents=True, exist_ok=True)
    rifle(args.out, args.preview)
    handling(args.out)


if __name__ == "__main__":
    main()
