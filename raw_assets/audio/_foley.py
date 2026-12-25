"""Offline Foley editing at 44.1 kHz. Sources and licenses in CREDITS.md."""
from pathlib import Path

import numpy as np
from scipy.io import wavfile

import _real_gun as g

SR = g.SR
SRC = Path(__file__).parent / "fetched"


def samples(ms):
    return round(ms * SR / 1000)


def cut(source, duration, *, start=0, speed=1.0, lo=65, hi=9700, attack=0.6):
    """One onset, pitched like tape. Times are ms, frequency limits in Hz.

    A numeric source is the peak time in seconds on the S&W Shield handling
    reel. Keep a little pre-roll to catch the leading edge of the action.
    """
    if isinstance(source, str):
        raw = g.load(SRC / "foley", source + ".ogg", 1)
    else:
        raw = g.load(SRC / "mp40", "fs_567612_*.mp3", 1)
        start += source * 1000 - 7
    return _slice(raw, start, duration, speed, lo, hi, attack)


def reel(name, start, duration, *, speed=1.0, lo=65, hi=12000, attack=0.6):
    """An edit from an original Sound reel. Start and playback length in ms."""
    raw = g.load(Path(__file__).parent / "sound", name + ".flac", 1)
    return _slice(raw, start, duration, speed, lo, hi, attack)


def _slice(raw, start, duration, speed, lo, hi, attack):
    i = samples(start)
    x = raw[i:i + samples(duration * speed)]
    x = g.fade(x, attack / 1000, min(0.034, len(x) / SR * 0.30))
    x = g.pitch(x, 1.0 / speed)
    x = g.lowpass(g.highpass(x, lo), hi)
    return g.normalize(x, 0)


def impact(surface, n, duration, **kwargs):
    return cut(f"impact_{surface}_{n:03}", duration, **kwargs)


def mix(duration, *layers):
    """(offset ms, relative peak dB, mono stem)."""
    out = np.zeros((samples(duration), 1))
    for at, gain, x in layers:
        i = samples(at)
        dest = out[i:i + len(x)]
        dest += x[:len(dest)] * 10 ** (gain / 20)
    return out


def save(out, name, x, peak, level, window=120):
    """Match the energy of short cues over a fixed window (default 120 ms).

    Limit after filtering so the trigger transient survives. Apply very short
    edge fades even on clips trimmed at a nonzero sample.
    """
    x = g.highpass(x, 44)
    x = g.fade(x, 0.0004, 0.009)
    gain = min(level - g.rms_db(x[:samples(window)]), peak + 5 - 20 * np.log10(np.abs(x).max()))
    x = g.limit(x * 10 ** (gain / 20), peak, release=0.024)
    wavfile.write(Path(out) / (name + ".wav"), SR, np.rint(x[:, 0] * 32767).astype(np.int16))
