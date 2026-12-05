"""The bolter's sounds (docs/design.md §4.15), built from real CC0 recordings already in the repo.

A bolt is a rocket. Its sound is three things in quick succession, and each one gets a real source:

- The launch: the propellant in the case throws a 62 g bolt out of a 19 mm barrel at about 240 m/s.
  That is a big, slow, gassy charge, closer to a black-powder musket than to a rifle's crack. The
  shot is a real .44 black-powder shot recorded outdoors (Freesound 34708, "44_black_powder.wav",
  Jon285, CC0; already fetched under raw_assets/audio/fetched/magnum/ and not used by any other gun),
  four of its six takes, pitched down for the bigger bore, the spike held down so the blast comes up,
  the lows and a chest thump pushed for a phone speaker.
- The motor: the rocket lights about a metre out and tears away. No recording of a rocket motor is in
  the repo and the session can't fetch one, so this layer is synthesized: band-passed noise with a
  hard onset, crackle, and a falling band as it races off (bolter_ignite, and inside each shot).
  Swap in a real model-rocket recording when one is fetched.
- The burst: the warhead going off in what it hit. The other two black-powder takes, pitched up and
  cut short, with the crack sharpened (a small high-explosive charge is a sharper, shorter bang than
  the launch), over a little of the M32's blast body for weight; inside a man, the same muffled with
  the wet layer of gore_sever; far away, low-passed with a slap-back.

The handling (magazine out and in, the cocking handle, dry fire) is cut from the real S&W M&P 40
handling recording the MP40 uses (Freesound 567612, CC0), slowed and lowered further for a much
heavier steel gun.

Usage: python3 raw_assets/audio/build_bolter_sfx.py [out_dir] [--preview strip.wav]
  (needs numpy, scipy, ffmpeg; default out_dir assets/audio/sfx)
"""
import os
import sys

import numpy as np
from scipy import signal
from scipy.io import wavfile

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import _real_gun as rg  # noqa: E402

PREVIEW = sys.argv[sys.argv.index("--preview") + 1] if "--preview" in sys.argv else ""
ARGS = [a for a in sys.argv[1:] if not a.startswith("--") and a != PREVIEW]
OUT = ARGS[0] if ARGS else "assets/audio/sfx"
SR = rg.SR
SFX = os.path.join(HERE, "..", "..", "assets", "audio", "sfx")
POWDER = ("magnum", "fs_34708_*.mp3")
FOLEY = ("mp40", "fs_567612_*.mp3")
CYCLE = 0.19            # data/weapons/bolter.tres fire_interval
rng = np.random.default_rng(75)


def src(spec):
    return rg.load(os.path.join(HERE, "fetched", spec[0]), spec[1])


def wav(name):
    """A sound already in the game's bank (float stereo)."""
    sr, x = wavfile.read(os.path.join(SFX, name + ".wav"))
    x = x.astype(np.float64) / 32768.0
    if x.ndim == 1:
        x = np.stack([x, x], 1)
    if sr != SR:
        x = signal.resample_poly(x, SR, sr, axis=0)
    return x


def at(dst, x, t):
    i = int(t * SR)
    n = min(len(x), len(dst) - i)
    if n > 0:
        dst[i:i + n] += x[:n]
    return dst


def powder_take(k, length):
    """The kth black-powder shot, from its onset, `length` s."""
    x = src(POWDER)
    return rg.shot_at(x, k, length, rel=0.4, gap=0.3)[0]


def motor(length, start_hz=5200.0, end_hz=1400.0, crackle=0.35, seed=0):
    """The rocket motor tearing away: noise in a band that falls as it recedes, a hard onset, crackle."""
    r = np.random.default_rng(seed)
    n = int(length * SR)
    t = np.arange(n) / SR
    noise = r.standard_normal((n, 2)) * 0.5
    out = np.zeros((n, 2))
    # A band-pass swept down in short blocks (the Doppler fall of a rocket leaving at 900 m/s).
    block = 512
    zi = None
    for i in range(0, n, block):
        f = start_hz * (end_hz / start_hz) ** min(1.0, i / n * 1.4)
        b, a = signal.butter(2, [max(200.0, f * 0.45), min(SR * 0.45, f * 1.6)], btype="band", fs=SR)
        if zi is None:
            zi = np.zeros((max(len(a), len(b)) - 1, 2))
        y, zi = signal.lfilter(b, a, noise[i:i + block], axis=0, zi=zi)
        out[i:i + block] = y
    env = (1 - np.exp(-t / 0.002)) * np.exp(-t / (length * 0.32))
    out *= env[:, None]
    # Crackle: the propellant grain spitting.
    k = int(crackle * 140 * length)
    for j in r.integers(0, max(1, int(n * 0.6)), k):
        w = int(r.integers(20, 90))
        if j + w < n:
            out[j:j + w] += r.standard_normal((w, 2)) * 0.6 * env[j] * np.hanning(w)[:, None]
    return out


def launch(k, ratio, seed):
    """One shot: the black-powder charge, lower, with the motor lighting just after."""
    x = rg.pitch(powder_take(k, 0.62), ratio)
    x = rg.squash(x, 9.0)
    x = rg.weight(x, body_hz=150.0, body_db=5.0, low_drive=3.2, low_gain=0.6, thump_gain=0.55, thump_hz=46.0)
    x = rg.decay(x, 0.32, 0.12)
    out = np.zeros((int(0.85 * SR), 2))
    at(out, x, 0.0)
    m = motor(0.55, seed=seed) * 0.32
    at(out, m, 0.006)
    return rg.fade(out, 0.0005, 0.12)


def tail(k, seed):
    """The room after the charge and the motor fading off downrange."""
    x = rg.pitch(powder_take(k, 1.6), 1.18)
    x = rg.lowpass(rg.decay(x, 0.05, 0.45), 2400.0)
    x[: int(0.06 * SR)] *= np.linspace(0.0, 1.0, int(0.06 * SR))[:, None]
    m = rg.lowpass(motor(1.4, start_hz=2600.0, end_hz=700.0, crackle=0.1, seed=seed), 3000.0) * 0.35
    out = np.zeros((int(1.8 * SR), 2))
    at(out, x, 0.0)
    at(out, m, 0.02)
    return rg.fade(out, 0.002, 0.4)


def burst(k, ratio, seed, body=0.25):
    """The warhead: a black-powder take, pitched up and cut short, the crack sharpened, the M32 blast's body under it."""
    x = rg.pitch(powder_take(k, 0.9), ratio)
    x = rg.squash(x, 4.0)
    x = rg.peaking(x, 3200.0, 5.0, 0.9)
    x = rg.weight(x, body_hz=120.0, body_db=4.0, low_drive=4.0, low_gain=0.7, thump_gain=0.7, thump_hz=40.0)
    x = rg.decay(x, 0.16, 0.10)
    blast = wav(f"grenade_blast_{1 + seed % 3}")
    blast = rg.decay(rg.pitch(blast, 0.82), 0.12, 0.10) * body
    out = np.zeros((int(0.9 * SR), 2))
    at(out, x, 0.0)
    at(out, blast, 0.004)
    return rg.fade(out, 0.0005, 0.2)


def foley(a, b, ratio, fade_out=0.08):
    x = src(FOLEY)[int(a * SR):int(b * SR)]
    return rg.fade(rg.pitch(rg.highpass(x, 60), ratio), 0.002, fade_out)


def strip(shots, tails, bursts, reload_parts):
    """Listening strip: eight shots at the game's rate with their bursts landing 25 m out, then a reload."""
    n = int(5.4 * SR)
    out = np.zeros((n, 2))
    for i in range(8):
        t0 = 0.2 + i * CYCLE
        at(out, shots[i % len(shots)], t0)
        if i % 2 == 0:
            at(out, tails[0] * 10 ** (-8 / 20), t0)
        at(out, bursts[i % len(bursts)] * 0.5, t0 + 0.05)
    t = 2.6
    for part in reload_parts:
        at(out, part, t)
        t += len(part) / SR + 0.25
    return out


def main():
    print("Bolter from recordings (a .44 black-powder charge, M&P 40 handling) and a synthesized motor:")
    shots = []
    for i, (k, ratio) in enumerate(((0, 1.16), (1, 1.12), (2, 1.2), (3, 1.14))):
        shots.append(launch(k, ratio, seed=i))
        rg.save(OUT, f"bolter_shot_{i + 1}", shots[-1], -0.4)
    tails = []
    for i, k in enumerate((1, 3)):
        tails.append(tail(k, seed=10 + i))
        rg.save(OUT, f"bolter_tail_{i + 1}", tails[-1], -3.0)
    for i in range(3):
        ig = motor(0.42, start_hz=6200.0 - 400 * i, end_hz=1600.0, crackle=0.5, seed=20 + i)
        rg.save(OUT, f"bolter_ignite_{i + 1}", rg.fade(ig, 0.0005, 0.1), -4.0)
    bursts = []
    for i, (k, ratio) in enumerate(((4, 0.84), (5, 0.8), (4, 0.9), (5, 0.88))):
        bursts.append(burst(k, ratio, seed=i))
        rg.save(OUT, f"bolt_burst_{i + 1}", bursts[-1], -0.5)
    gore = wav("gore_sever_1")
    for i in range(3):
        b = rg.lowpass(burst((4, 5, 4)[i], 0.95 + 0.05 * i, seed=i, body=0.1), 900.0)
        out = np.zeros((int(0.9 * SR), 2))
        at(out, b, 0.0)
        at(out, gore * 0.9, 0.002)
        rg.save(OUT, f"bolt_burst_flesh_{i + 1}", rg.fade(out, 0.0005, 0.2), -1.0)
    for i in range(2):
        b = rg.lowpass(burst(4 + i, 0.92, seed=5 + i, body=0.35), 700.0)
        out = np.zeros((int(1.4 * SR), 2))
        at(out, b, 0.0)
        at(out, b * 0.35, 0.21 + 0.07 * i)
        rg.save(OUT, f"bolt_burst_far_{i + 1}", rg.fade(out, 0.002, 0.4), -6.0)
    start = foley(1.80, 2.08, 1.45, 0.05)
    rg.save(OUT, "bolter_reload_start_1", start, -9.0)
    mag_out = foley(2.42, 3.02, 1.42, 0.12)
    rg.save(OUT, "bolter_mag_out_1", mag_out, -2.0)
    mag_in = foley(28.30, 28.78, 1.48, 0.1)
    rg.save(OUT, "bolter_mag_in_1", rg.weight(mag_in, body_hz=170.0, body_db=4.0, thump_gain=0.4), -1.0)
    cock = foley(47.70, 48.16, 1.5, 0.1)
    rg.save(OUT, "bolter_slide_release_1", rg.weight(cock, body_hz=170.0, body_db=4.0, thump_gain=0.35), -1.0)
    dry = foley(60.02, 60.32, 1.35, 0.06)
    rg.save(OUT, "bolter_dry_fire_1", dry, -6.0)
    if PREVIEW:
        rg.save(os.path.dirname(PREVIEW) or ".", os.path.basename(PREVIEW).rsplit(".", 1)[0],
                strip(shots, tails, bursts, [start, mag_out, mag_in, cock]), -1.0)


if __name__ == "__main__":
    main()
