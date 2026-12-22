#!/usr/bin/env python3
"""How alike do the guns' handling sounds come out? Lower is better.

A mix can be louder, cleaner and better balanced and still make every gun click
the same way. This compares each cue between every pair of guns and averages:

- wave: the largest normalised cross-correlation of the two waveforms over all
  lags, either polarity. 1 is the same recording, 0 shares nothing. It catches
  the same take used twice. This is the figure in docs/polish-plan.md (dry fire
  0.16 before PR #104 and 0.36 after it; magazine in 0.12 and 0.24).
- ear: the same comparison on what a listener follows, the level of nine bands
  (150 Hz to 10 kHz) every 4 ms over 360 ms, in dB down to -45, with the mean of
  all guns and all folders compared taken off first, best lag within 48 ms. 1 is
  the same rhythm in the same colour, 0 unrelated, below 0 opposite. It catches
  two takes that sound alike. Its values only compare folders in one run.

Usage: python3 raw_assets/audio/likeness.py [folder or git revision ...]
       [--guns=,mp5_,aug_] [--cues=dry_fire,mag_in] [--target=0.16] [--all]
       [--materials]
Defaults to assets/audio/sfx and the six guns of the plan's figures. --all takes
every gun that has the cue and lists the closest pairs. With --target, exits 1
if any cue's mean `wave` is over it in the last folder. --materials compares
what rounds hit instead, on `ear` alone and only above 500 Hz (what a phone
speaker plays): for each material, the one it is nearest to, against how alike
its own takes are. A material should be nearer to itself than to any other.
"""
from itertools import combinations
from pathlib import Path
import subprocess
import sys
import tempfile

import numpy as np
from scipy import signal
from scipy.io import wavfile

SR = 44100
BANK = "assets/audio/sfx"
GUNS = ["", "mp5_", "aug_", "m14_", "saiga_", "mg42_"]
CUES = ["dry_fire", "mag_out", "mag_in", "reload_start", "reload_cancel", "slide_release"]
EDGES = [150, 250, 400, 630, 1000, 1600, 2500, 4000, 6300, 10000]
FLOOR_DB = -45.0


def load(path):
    sr, x = wavfile.read(path)
    x = x.astype(float) / 32768
    if x.ndim > 1:
        x = x.mean(axis=1)
    return x if sr == SR else signal.resample_poly(x, SR, sr)


def wave(a, b):
    a, b = a - a.mean(), b - b.mean()
    return np.abs(signal.fftconvolve(a, b[::-1])).max() / np.sqrt((a * a).sum() * (b * b).sum())


def bands(x):
    pre, n = round(0.02 * SR), round(0.36 * SR)
    x = np.pad(x, (pre, max(0, n - len(x))))[:n + pre]
    win, hop = round(0.012 * SR), round(0.004 * SR)
    f, _, z = signal.stft(x, SR, nperseg=win, noverlap=win - hop, nfft=2048, boundary=None, padded=False)
    p = np.abs(z) ** 2
    db = 10 * np.log10(np.array([p[(f >= lo) & (f < hi)].sum(axis=0)
                                 for lo, hi in zip(EDGES, EDGES[1:])]) + 1e-12)
    return np.maximum(db - db.max(), FLOOR_DB)


def ear(a, b, lag=12):
    size = np.sqrt((a * a).sum() * (b * b).sum())
    best = -1.0
    for k in range(-lag, lag + 1):
        left = a[:, max(0, k):a.shape[1] + min(0, k)]
        right = b[:, max(0, -k):b.shape[1] + min(0, -k)]
        best = max(best, (left * right).sum() / size)
    return best


def folder(source, scratch):
    """A folder as it is, or a git revision's copy of the sound bank."""
    if Path(source).is_dir():
        return Path(source)
    out = Path(scratch) / source.replace("/", "_")
    out.mkdir()
    names = subprocess.run(["git", "ls-tree", "-r", "--name-only", source, BANK], check=True,
                           capture_output=True, text=True).stdout.split("\n")
    for name in names:
        if name.endswith(".wav") and any(c in name for c in CUES + ["impact_"]):
            data = subprocess.run(["git", "show", f"{source}:{name}"], check=True, capture_output=True).stdout
            (out / Path(name).name).write_bytes(data)
    return out


def materials(source, path):
    """Above 500 Hz: is each material nearer to its own takes than to the others?"""
    takes = {}
    for p in sorted(path.glob("impact_*_[0-9].wav")):
        x = signal.sosfilt(signal.butter(4, 500, "high", fs=SR, output="sos"), load(p))
        takes.setdefault(p.stem[7:-2], []).append(bands(x)[2:])
    mean = np.mean([b for t in takes.values() for b in t], axis=0)
    print(source)
    for a, own in takes.items():
        others = {b: np.mean([ear(x - mean, y - mean) for x in own for y in t]) for b, t in takes.items() if b != a}
        near = max(others, key=others.get)
        itself = [ear(x - mean, y - mean) for x, y in combinations(own, 2)]
        print(f"  {a:13s} itself {np.mean(itself) if itself else 1:+.2f}  nearest other {near} {others[near]:+.2f}")


def option(name, default):
    for a in sys.argv[1:]:
        if a.startswith(f"--{name}="):
            return a.split("=", 1)[1]
    return default


def main():
    sources = [a for a in sys.argv[1:] if not a.startswith("--")] or [BANK]
    guns = option("guns", ",".join(GUNS)).split(",")
    cues = option("cues", ",".join(CUES)).split(",")
    target = option("target", None)
    over = []
    with tempfile.TemporaryDirectory() as scratch:
        dirs = [(s, folder(s, scratch)) for s in sources]
        if "--materials" in sys.argv:
            for source, path in dirs:
                materials(source, path)
            return
        for cue in cues:
            sets = []
            for source, path in dirs:
                names = guns
                if "--all" in sys.argv:
                    names = sorted(p.name[:-len(cue + "_1.wav")] for p in path.glob(f"*{cue}_1.wav"))
                sets.append((source, {g: load(path / f"{g}{cue}_1.wav") for g in names
                                      if (path / f"{g}{cue}_1.wav").exists()}))
            seen = [{g: bands(x) for g, x in s.items()} for _, s in sets]
            mean = np.mean([b for s in seen for b in s.values()], axis=0)
            for (source, sounds), shapes in zip(sets, seen):
                pairs = list(combinations(sounds, 2))
                w = {p: wave(sounds[p[0]], sounds[p[1]]) for p in pairs}
                e = [ear(shapes[a] - mean, shapes[b] - mean) for a, b in pairs]
                top = sorted(w.items(), key=lambda kv: -kv[1])[:5 if "--all" in sys.argv else 1]
                close = ", ".join(f"{(a or 'pistol_')[:-1]}/{(b or 'pistol_')[:-1]} {v:.2f}" for (a, b), v in top)
                print(f"{cue:14s} {source:18s} wave {np.mean(list(w.values())):.3f}  ear {np.mean(e):+.3f}  closest {close}")
            if target and np.mean(list(w.values())) > float(target):
                over.append(cue)
    if over:
        sys.exit(f"over {target}: {', '.join(over)}")


if __name__ == "__main__":
    main()
