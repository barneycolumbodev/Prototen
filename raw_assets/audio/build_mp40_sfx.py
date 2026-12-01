#!/usr/bin/env python3
"""The MP40's sounds, from real recordings (CC0; see CREDITS.md).

Owner, 2026-11-29: "I want, you know, real sounds for the sound." No CC0
recording of an MP40 fired on a modern microphone was found: the one real MP40
on Commons (the US War Department's 1944 film bulletin, "MP40.ogv") is a 1940s
optical soundtrack, nothing above about 3 kHz. The closest real gun that was
recorded cleanly is the Carl Gustav m/45: a Swedish 9x19 submachine gun of the
same years that, like the MP40, fires from an open bolt by simple blowback, at
about 600 rpm (the MP40: 500-550). So the shot is the m/45's.

Sources (raw_assets/audio/fetched/mp40/, fetched by the "Fetch sounds" workflow):
- shot (three takes): the m/45's three single shots in "Carl Gustav M45/G_31P"
  (The Free Firearm Sound Library, Prepared SFX, OpenGameArt, CC0: a close
  stereo pair, 96 kHz), each with its own decay. Only shaped: the 1 ms spike
  held down a little so the blast's body comes up, its 150-250 Hz pushed (what a
  phone speaker can play of the low end), one soft chest thump, a gentle
  saturation. A fourth take is the first round of a burst in G_33P.
- tail: the room after the 14-round burst in G_35P (the same position), from
  80 ms after the last round; the game plays one at most every 0.2 s.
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
import glob
import os
import shutil
import subprocess
import sys

import numpy as np
from scipy import signal
from scipy.io import wavfile

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, "fetched", "mp40")
PREVIEW = sys.argv[sys.argv.index("--preview") + 1] if "--preview" in sys.argv else ""
ARGS = [a for a in sys.argv[1:] if not a.startswith("--") and a != PREVIEW]
OUT = ARGS[0] if ARGS else "assets/audio/sfx"
SR = 44100
CYCLE = 0.115           # the game's 522 rpm (data/weapons/mp40.tres fire_interval)
SHOT_LEN = 0.62
SHOT_SQUASH_DB = 12.0
# The spaced pair's width kept (side x this): a phone plays it in mono, where a wide pair thins out.
SHOT_WIDTH = 0.45
BODY_GAIN = 0.6
BODY_LIFT_DB = 7.0


def ffmpeg():
    ff = shutil.which("ffmpeg")
    if not ff:
        import imageio_ffmpeg
        ff = imageio_ffmpeg.get_ffmpeg_exe()
    return ff


def load(pattern, channels=2):
    paths = sorted(glob.glob(os.path.join(SRC, pattern)))
    if not paths:
        sys.exit(f"missing source {pattern} (run the Fetch sounds workflow)")
    raw = subprocess.run([ffmpeg(), "-v", "error", "-i", paths[0], "-ac", str(channels), "-ar", str(SR),
                          "-f", "f32le", "-"], capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.float32).reshape(-1, channels).astype(np.float64)


def cut(pattern, a, b, channels=2):
    return load(pattern, channels)[int(a * SR):int(b * SR)]


def envelope(x, ms=2.0):
    mono = np.abs(x).max(axis=1)
    n = max(1, int(ms * 0.001 * SR))
    return np.convolve(mono, np.ones(n) / n, mode="same")


def onsets(x, rel=0.25, gap=0.05, hp=1500.0):
    """Sample indices of shot onsets: peaks of the high-passed envelope, at least `gap` s apart."""
    b, a = signal.butter(2, hp / (SR / 2), "high")
    e = np.abs(signal.lfilter(b, a, x.mean(axis=1)))
    e = np.convolve(e, np.ones(int(0.002 * SR)) / int(0.002 * SR), "same")
    pk, _ = signal.find_peaks(e, height=rel * e.max(), distance=int(gap * SR))
    return list(pk)


def onset_before(x, at, look=0.02, rel=0.03):
    env = envelope(x, 0.5)
    a = max(0, at - int(look * SR))
    floor = env[at] * rel
    quiet = np.where(env[a:at] < floor)[0]
    return a + (quiet[-1] if len(quiet) else 0)


def fade(x, fade_in=0.002, fade_out=0.03):
    y = x.copy()
    a = int(fade_in * SR)
    b = int(fade_out * SR)
    if a:
        y[:a] *= np.linspace(0, 1, a)[:, None]
    if b:
        y[-b:] *= np.linspace(1, 0, b)[:, None] ** 2
    return y


def limit(x, ceiling_db=-0.5, release=0.05):
    ceil = 10 ** (ceiling_db / 20)
    peak = np.abs(x).max(axis=1)
    la = int(0.002 * SR)
    ahead = np.array([peak[i:i + la].max() if i < len(peak) else 0 for i in range(len(peak))])
    gain = np.minimum(1.0, ceil / np.maximum(ahead, 1e-9))
    coef = np.exp(-1.0 / (release * SR))
    g = np.empty_like(gain)
    cur = 1.0
    for i, v in enumerate(gain):
        cur = v if v < cur else v + (cur - v) * coef
        g[i] = cur
    return x * g[:, None]


def normalize(x, peak_db):
    return x * (10 ** (peak_db / 20) / max(np.abs(x).max(), 1e-9))


def lowpass(x, hz, order=2):
    b, a = signal.butter(order, hz / (SR / 2), "low")
    return signal.lfilter(b, a, x, axis=0)


def highpass(x, hz, order=2):
    b, a = signal.butter(order, hz / (SR / 2), "high")
    return signal.lfilter(b, a, x, axis=0)


def peaking(x, hz, gain_db, q=1.0):
    """RBJ peaking EQ."""
    A = 10 ** (gain_db / 40)
    w = 2 * np.pi * hz / SR
    al = np.sin(w) / (2 * q)
    b = [1 + al * A, -2 * np.cos(w), 1 - al * A]
    a = [1 + al / A, -2 * np.cos(w), 1 - al / A]
    return signal.lfilter(np.array(b) / a[0], np.array(a) / a[0], x, axis=0)


def pitch(x, ratio):
    """Slower and lower by `ratio` (tape-style)."""
    return signal.resample(x, int(len(x) * ratio), axis=0)


def finish_out(x, peak_db):
    x = x - x.mean(axis=0)
    return limit(normalize(x, peak_db + 1.5), peak_db)


def save(name, x, peak_db):
    x = finish_out(x, peak_db)
    os.makedirs(OUT, exist_ok=True)
    data = (np.clip(x, -1, 1) * 32767).astype(np.int16)
    wavfile.write(os.path.join(OUT, name + ".wav"), SR, data)
    print(f"  {name}: {len(x) / SR:.2f} s")
    return x


def thump(n, hz=60.0):
    """One short chest hit (a falling cycle), stereo."""
    t = np.arange(n) / SR
    f = hz + 110 * np.exp(-t / 0.01)
    y = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / 0.04) * (1 - np.exp(-t / 0.0012))
    return np.stack([y, y], axis=1)


def squash(x, db):
    """Hold the first spike down so the blast behind it comes up."""
    return limit(normalize(x, -1.0), -1.0 - db, release=0.03)


def take(pattern, index, length):
    x = load(pattern, 2)
    p = onsets(x)
    a = onset_before(x, p[index])
    seg = x[a:a + int(length * SR)]
    if len(seg) < int(length * SR):
        seg = np.pad(seg, ((0, int(length * SR) - len(seg)), (0, 0)))
    return seg, a, p


def first_round(pattern, index, length):
    """A burst's round `index` with the next round faded out under its decay."""
    x, a, p = take(pattern, index, length)
    nxt = [q for q in p if q > a + int(0.04 * SR)]
    if nxt:
        k = nxt[0] - a - int(0.004 * SR)
        g = np.ones(len(x))
        g[k:] = 0.0
        g[max(0, k - int(0.012 * SR)):k] = np.linspace(1, 0, min(k, int(0.012 * SR)))
        x = x * g[:, None]
    return x, a


def build_shot(pattern, index, length=SHOT_LEN, burst=False, body=("oga_Prepared_SFX_Library/*G_24P.wav", 0)):
    x, a, p = take(pattern, index, length)
    print(f"    {pattern} #{index} at {a / SR:.2f} s + body {body[0].split('/')[-1]} #{body[1]}")
    if burst:
        # A burst's first round: the next one lands a cycle later in the recording; fade
        # it out under the decay so only this round's sound is kept.
        nxt = [q for q in p if q > a + int(0.04 * SR)]
        if nxt:
            k = nxt[0] - a - int(0.004 * SR)
            g = np.ones(len(x))
            g[k:] = 0.0
            g[max(0, k - int(0.012 * SR)):k] = np.linspace(1, 0, min(k, int(0.012 * SR)))
            x = x * g[:, None]
    # The body: the same gun from the further position (G_2x: a longer, darker room), a hair later.
    b, _ = first_round(body[0], body[1], length)
    b = np.roll(lowpass(squash(highpass(b, 40), SHOT_SQUASH_DB + 2), 3200, 2), int(0.0015 * SR), axis=0)
    x = normalize(x, -1.0) + normalize(b, -1.0) * BODY_GAIN
    mid, side = (x[:, :1] + x[:, 1:]) / 2, (x[:, :1] - x[:, 1:]) / 2
    x = np.concatenate([mid + side * SHOT_WIDTH, mid - side * SHOT_WIDTH], axis=1)
    x = squash(highpass(x, 40), SHOT_SQUASH_DB)
    x = peaking(peaking(x, 200, 4.0, 0.9), 1600, 3.0, 0.8)
    # Body: the blast behind the spike lifted (up to BODY_LIFT_DB from 8 to 60 ms, back by 160 ms).
    t = np.arange(len(x)) / SR
    s1 = np.clip((t - 0.002) / 0.006, 0, 1)
    s2 = np.clip((t - 0.06) / 0.1, 0, 1)
    lift = 10 ** (BODY_LIFT_DB * (s1 * s1 * (3 - 2 * s1)) * (1 - s2 * s2 * (3 - 2 * s2)) / 20)
    x = x * lift[:, None]
    low = np.tanh(lowpass(x, 160, 2) * 2.6) * 0.45
    mix = x + low + thump(len(x)) * 0.24
    mix = np.tanh(mix * 1.6) / np.tanh(1.6)
    return fade(mix, 0.0005, 0.25)


def build_tail(pattern, burst_index):
    x = load(pattern, 2)
    p = onsets(x)
    groups = np.split(np.array(p), np.where(np.diff(p) > int(0.3 * SR))[0] + 1)
    last = int(groups[burst_index][-1])
    seg = x[last + int(0.02 * SR):last + int(1.6 * SR)]
    seg = lowpass(seg, 4200, 2)
    env = np.ones(len(seg))
    k = int(0.09 * SR)
    env[:k] = np.linspace(0, 1, k) ** 2  # the shot itself plays the first moments
    print(f"    tail: {pattern} after the round at {last / SR:.2f} s")
    return fade(seg * env[:, None], 0.0, 0.7)


FOLEY = "fs_567612_*.mp3"


def foley(a, b, ratio, fade_out=0.08):
    """A cut of the M&P 40 recording, slowed and lowered by `ratio`."""
    return fade(pitch(highpass(cut(FOLEY, a, b), 70), ratio), 0.002, fade_out)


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
    print("MP40 from recordings (Carl Gustav m/45 shot, M&P 40 handling):")
    shots = []
    for v, (pat, i, burst) in enumerate([("oga_Prepared_SFX_Library/*G_31P.wav", 0, False),
                                         ("oga_Prepared_SFX_Library/*G_31P.wav", 1, False),
                                         ("oga_Prepared_SFX_Library/*G_31P.wav", 2, False),
                                         ("oga_Prepared_SFX_Library/*G_33P.wav", 0, True)], 1):
        shots.append(save(f"mp40_shot_{v}", build_shot(pat, i, burst=burst), -0.4))
    tails = [save("mp40_tail_1", build_tail("oga_Prepared_SFX_Library/*G_35P.wav", 1), -3.0)]
    # The reload, from the M&P 40 Shield's foley (takes found on its spectrogram, in the order its page
    # lists them): 1.875 s the release pressed, 2.51/2.76 the magazine out; 28.34 a magazine seated;
    # 47.76/47.91 the slide run back and home; 60.06/60.18 a dry fire.
    save("mp40_reload_start_1", foley(1.80, 2.08, 1.15, 0.05), -9.0)
    mag_out = save("mp40_mag_out_1", foley(2.42, 3.02, 1.15, 0.12), -3.0)
    mag_in = save("mp40_mag_in_1", foley(28.30, 28.78, 1.18, 0.1), -1.5)
    cock = save("mp40_slide_release_1", foley(47.70, 48.16, 1.22, 0.1), -1.5)
    save("mp40_dry_fire_1", foley(60.02, 60.32, 1.1, 0.06), -7.0)
    if PREVIEW:
        x = finish_out(strip(shots, tails, [mag_out, mag_in, cock]), -1.0)
        wavfile.write(PREVIEW, SR, (np.clip(x, -1, 1) * 32767).astype(np.int16))
        print(f"  preview: {PREVIEW}")


if __name__ == "__main__":
    main()
