#!/usr/bin/env python3
"""The WB-4 Ironstave's sounds: a warbow that folds out of a staff, its arrows,
and what they do to a man against a wall (docs/design.md §4.19).

Every layer you'd notice is a recording, all CC0 1.0 from Freesound; ids and
authors in SOURCES below and in CREDITS.md. The synthesis is only what no
microphone gives: the sub under the loose and the pin (_real_gun.thump), the
magnet's glide, the shaft's spin on the way home, one charge beep.

raw_assets/audio/fetched/ironstave holds the excerpts used, named
fs_<id>_t<start ms>.ogg, so every time below is a time in the original.

- ironstave_*  the operative's own hands: unfold, fold, draw, set, hold (loop),
               shot, tail, snap, nock, letdown, select, recall, catch, the quiver
- arrow_*      in the world, mono: flyby, return (loop), flesh, wall, metal,
               clatter, pin, rip, beep, winch_fire, winch_reel (loop), winch_slam

Usage: python3 raw_assets/audio/build_ironstave_sfx.py [out_dir] [--preview file.ogg]
IRONSTAVE_FULL=<dir of fs_<id>.mp3> builds from whole recordings and
writes the excerpts anew. Requires NumPy, SciPy and ffmpeg.
"""
import argparse
import os
import subprocess
import tempfile
from pathlib import Path

import numpy as np
from scipy import signal
from scipy.io import wavfile

import _real_gun as g

SR = g.SR
SRC = Path(__file__).resolve().parent / "fetched" / "ironstave"
FULL = os.environ.get("IRONSTAVE_FULL")
OUT = "assets/audio/sfx"

SOURCES = {
    "384906": "Crossbow Fire 1, Ali_6868",
    "443832": "42 Disparar Flecha.wav, checholio",
    "540406": "EK Cobra Pistol Crossbow.mp3, Tairblenn",
    "538019": "Expandable Baton Sounds.mp3, Tairblenn",
    "534956": "ARROW_WOOD_IMPACT_SINGLE_ARCHERY_01, JoeDinesSound",
    "321129": "arrow hitting target.wav, dleigh",
    "438618": "G39-01-Arrows fly by.wav, craigsmith",
    "391444": "Arrow Whoosh 2 .R.wav, saturdaysoundguy",
    "728719": "Medium Stick Whooshes, Multiple Takes 02, HECKFRICKER",
    "734609": "Arrow - Bow manipulation & tree branch, Vrymaa",
    "457294": "Air (or steam) pressure release, brunoboselli",
    "185515": "Air compressor valve, soneproject",
    "131304": "air_nailer_single_shot_1.wav, reg7783",
    "749886": "Pneumatic office chair, Fwughox_Official",
    "184843": "vault.aiff, franzzle",
    "516591": "Large Bolt Cutter, jameswrowles",
    "675995": "S34-18 Large spring snaps with a twang.wav, craigsmith",
    "861827": "Creaking Metal Wire of Wooden Gate, qubodup",
    "218163": "Slow wooden creaks x5, peridactyloptrix",
    "559079": "Foley_Leather_Stress_Mono.wav, Nox_Sound",
    "689528": "MECHRtch_Ratchet01, InMotionAudio",
    "161719": "Item Drop (Fiberglass).wav, EchoCinematics",
    "213124": "Iron Bar Drop onto Wood & Straw Floor, dkudos",
    "259542": "stabs.wav, nicktermer",
    "365574": "Blunt Force Trauma (Clean and Juicy), TheFilmLook",
    "574752": "Bone Breaks (celery snaps), ericnorcross81",
    "385965": "Long Wet Pepper Crunch with Rip.wav, minituffy",
    "762900": "Gore_Physical tear, gowoto",
    "234236": "Ripping Apart Carcass.wav, ProductionNow",
    "128103": "Wooden Floor Body Slams, Project_Trident",
    "351312": "Sledgehammer Hitting Spike, petebuchwald",
    "827432": "sledgehammer hitting drywall stonewall, jerry.berumen",
    "716635": "Old fishing reel fast rewinding fishing line, AudioPapkin",
    "683806": "SFX Electric ACtuator Under Load 1.mp3, mpuffenbarger",
    "386287": "Pneumatic drill - Atlas Copco bv7 - Run freely short, ldezem",
    "733736": "50Hz electrical mains hum, chungus43A",
    "682960": "electromagnetic noise #004, Garuda1982",
}
_used = {}
_files = {}


# ------------------------------------------------------------------ cutting

def take(sid, at, length, pitch=1.0, hp=0.0, lp=0.0, lead=0.004, out=None, db=0.0, mono=True):
    """`length` s of recording `sid`, its hit (at `at` s) `lead` s in. `pitch` > 1 is slower and lower.
    Peak-normalised to `db`; the edges faded (`out` s at the end, default a third)."""
    a = max(0.0, at - lead)
    _used.setdefault(sid, []).append((a, a + length))
    if FULL:
        x = g.load(FULL, f"fs_{sid}.mp3", 1 if mono else 2)
        x = x[round(a * SR):round((a + length) * SR)]
    else:
        if sid not in _files:
            _files[sid] = [(int(p.stem.split("_t")[1]) / 1000, p) for p in sorted(SRC.glob(f"fs_{sid}_t*.ogg"))]
        for start, p in _files[sid]:
            x = g.load(SRC, p.name, 1 if mono else 2)
            if start - 0.002 <= a and a + length <= start + len(x) / SR + 0.02:
                i = round((a - start) * SR)
                x = x[max(0, i):i + round(length * SR)]
                break
        else:
            raise SystemExit(f"no excerpt of {sid} holds {a:.3f} + {length:.3f}")
    x = x.copy()
    if pitch != 1.0:
        x = g.pitch(x, pitch)
    if hp:
        x = g.highpass(x, hp)
    if lp:
        x = g.lowpass(x, lp)
    n = len(x) / SR
    x = g.fade(x, min(0.0008, max(lead, 0.0) * 0.5), n / 3 if out is None else min(out, n * 0.95))
    return g.normalize(x, db)


def tail_off(x, start, tau):
    return g.decay(x, start, tau)


def shape(x, *points):
    """Gain ride: (seconds, dB) points."""
    t, db = zip(*points)
    return x * (10 ** (np.interp(np.arange(len(x)) / SR, t, db) / 20))[:, None]


def glide(x, *points):
    """Playback speed over the output's time: (seconds, speed) points. Speed 2 is an octave up."""
    t, v = zip(*points)
    n = int(t[-1] * SR)
    speed = np.interp(np.arange(n) / SR, t, v)
    pos = np.cumsum(speed) - speed[0]
    pos = pos[pos < len(x) - 1]
    return np.stack([np.interp(pos, np.arange(len(x)), x[:, c]) for c in range(x.shape[1])], axis=1)


def reverse(x):
    return x[::-1].copy()


def sub(length, hz, tau, db=0.0, fall=90.0, fall_tau=0.016):
    """A struck low note: falls `fall` Hz into `hz` in a few ms."""
    t = np.arange(int(length * SR)) / SR
    f = hz + fall * np.exp(-t / fall_tau)
    y = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / tau) * (1 - np.exp(-t / 0.0012))
    return g.normalize(y[:, None], db)


def mix(length, *layers, stereo=True):
    """Layers are (at s, gain dB, sound[, pan -1..1])."""
    out = np.zeros((int(length * SR), 2 if stereo else 1))
    for layer in layers:
        at, db, x = layer[:3]
        pan = layer[3] if len(layer) > 3 else 0.0
        i = int(at * SR)
        n = min(len(x), len(out) - i)
        if n <= 0:
            continue
        k = 10 ** (db / 20)
        if stereo:
            two = x[:n] if x.shape[1] == 2 else np.repeat(x[:n], 2, axis=1)
            w = np.array([np.cos((pan + 1) * np.pi / 4), np.sin((pan + 1) * np.pi / 4)]) * np.sqrt(2)
            out[i:i + n] += two * w * k
        else:
            out[i:i + n] += x[:n].mean(axis=1, keepdims=True) * k
    return out


def glue(x, drive=1.4):
    x = x / max(np.abs(x).max(), 1e-9)
    return np.tanh(x * drive) / np.tanh(drive)


def loop(x, seconds, cross=0.3):
    n, c = int(seconds * SR), int(cross * SR)
    y = x[:n].copy()
    w = np.linspace(0, np.pi / 2, c)[:, None]
    y[:c] = x[:c] * np.sin(w) + x[n:n + c] * np.cos(w)
    return y


def even(x, window=0.2, amount=0.7):
    n = int(window * SR)
    e = np.sqrt(np.convolve((x ** 2).mean(axis=1), np.ones(n) / n, "same") + 1e-9)
    return x * ((e.mean() / e) ** amount)[:, None]


def loudness(x):
    """Loudest 100 ms, K-weighted (BS.1770): what the ear makes of it, so a sub doesn't count as loud."""
    A, q = 10 ** (4 / 40), 0.707
    w = 2 * np.pi * 1500 / SR
    al, c, r = np.sin(w) / 2 / q, np.cos(w), 2 * np.sqrt(A) * np.sin(w) / 2 / q
    b = np.array([A * ((A + 1) + (A - 1) * c + r), -2 * A * ((A - 1) + (A + 1) * c), A * ((A + 1) + (A - 1) * c - r)])
    a = np.array([(A + 1) - (A - 1) * c + r, 2 * ((A - 1) - (A + 1) * c), (A + 1) - (A - 1) * c - r])
    y = g.highpass(signal.lfilter(b / a[0], a / a[0], x, axis=0), 38)
    n = int(0.1 * SR)
    return -0.691 + 10 * np.log10((np.convolve((y ** 2).sum(axis=1), np.ones(n) / n)).max() + 1e-12)


def save(name, x, loud, peak=-2.0, end=0.02):
    """`loud`: the loudest 100 ms (loudness()); the limiter keeps the peak under `peak`.
    `end` 0 is a loop: worked on three times round, so no filter starts up at the seam."""
    n = len(x)
    x = g.highpass(x if end else np.tile(x, (3, 1)), 34)
    if end:
        heard = np.nonzero(np.abs(x).max(axis=1) > np.abs(x).max() * 0.0015)[0]
        x = x[:min(n, heard[-1] + int(0.03 * SR))]
        end = min(end, len(x) / SR * 0.4)
        x = g.fade(x, 0.0003, end)
    x = x - x.mean(axis=0)
    gain = 10 ** ((loud - loudness(x)) / 20)
    first = gain
    for _ in range(5):
        y = g.limit(x * gain, peak, release=0.03)
        miss = loud - loudness(y)
        if abs(miss) < 0.15:
            break
        gain = min(gain * 10 ** (miss / 20), first * 10 ** (4 / 20))
    if not end:
        y = y[n:2 * n]
    Path(OUT).mkdir(parents=True, exist_ok=True)
    data = np.rint(np.clip(y, -1, 1) * 32767).astype(np.int16)
    wavfile.write(f"{OUT}/{name}.wav", SR, data[:, 0] if data.shape[1] == 1 else data)
    print(f"  {name}: {len(y) / SR:.2f} s, {loudness(y):.1f} dB, peak {20 * np.log10(np.abs(y).max()):.1f}")


# ------------------------------------------------------------------ parts used more than once

def clack(k, pitch):
    """A torsion drum locking: a steel stop, a baton's lock and the weight behind them."""
    steel = take("516591", 0.005, 0.09, pitch, hp=180, lead=0.003)
    lock = take("538019", (10.745, 11.453)[k], 0.16, pitch * 0.96, hp=260, lead=0.004)
    vault = take("184843", 1.517, 0.2, pitch * 1.12, hp=60, lp=2600, lead=0.004)
    return glue(mix(0.3, (0, -4, steel), (0, -3, lock), (0.001, 0, vault), (0.001, -4, sub(0.16, 82, 0.034)), stereo=False), 1.6)


def hiss(length, hold, tau, hp=1100, lp=9000):
    x = take("457294", 0.30, length + 0.02, 1.0, hp=hp, lp=lp, lead=0.0, out=0.02)
    return g.normalize(g.decay(x, hold, tau), 0)


def twang(pitch, tau, lp=900):
    """The string's own note, from an arrow quivering in a target."""
    x = take("321129", 0.262, 1.1, pitch, hp=50, lp=lp, lead=0.002, out=0.3)
    return g.normalize(g.decay(x, 0.012, tau), 0)


def thrum(pitch, tau, lp=1500):
    """A shaft quivering in what it hit."""
    x = take("321129", 0.300, 1.3, pitch, hp=110, lp=lp, lead=0.0, out=0.4)
    n = np.arange(len(x)) / SR
    x *= (1 - np.exp(-n / 0.006))[:, None]
    return g.normalize(g.decay(x, 0.02, tau), 0)


def snap_of_string(k):
    """The crack: real crossbows let go, close up."""
    bow = take("384906", 0.096, 0.2, (0.96, 1.02, 0.99)[k], hp=420, lead=0.005)
    cobra = take("540406", (20.408, 22.310, 9.198)[k], 0.12, (1.02, 0.98, 1.05)[k], hp=700, lead=0.003)
    return mix(0.22, (0, 0, bow), (0.0015, -5, cobra), stereo=False)


# ------------------------------------------------------------------ the bow

def bow():
    # Unfold: the seals let go, the limbs come round, both drums lock, the tips
    # flick out and latch, the string pulls taut.
    for i, (p, w) in enumerate(((1.0, 0.961), (1.05, 3.379)), 1):
        air = take("728719", w, 0.34, 1.35 * p, hp=120, lp=5200, lead=0.12)
        air2 = take("728719", w + 0.001, 0.34, 1.52 * p, hp=120, lp=4200, lead=0.12)
        flick = take("538019", (11.543, 17.400)[i - 1], 0.22, 0.92 * p, hp=500, lead=0.07)
        x = mix(0.92,
                (0.0, -5, take("185515", 0.007, 0.10, 1.1 * p, hp=140, lead=0.003)),          # the valve pops
                (0.002, -6.5, hiss(0.42, 0.07, 0.085), -0.35), (0.006, -7.5, hiss(0.44, 0.06, 0.1, 900, 7000), 0.4),
                (0.02, -7, air, -0.45), (0.034, -8, air2, 0.45),
                (0.196, 5, clack(0, 1.10 * p), -0.35), (0.229, 6, clack(1, 1.22 * p), 0.35),
                (0.202, -13, hiss(0.2, 0.02, 0.05, 1600, 9000)),
                (0.27, -7, flick, 0.2), (0.342, 0, take("540406", 5.650, 0.07, 0.9 * p, hp=300, lead=0.002), -0.25),
                (0.42, -2, twang(1.1 * p, 0.10, 1100)), (0.418, -5, snap_of_string(0)),
                (0.42, -11, sub(0.4, 61, 0.075, fall=40)))
        save(f"ironstave_unfold_{i}", glue(x, 1.5), -12, -2, end=0.22)

    x = mix(0.5,
            (0.0, -3, take("540406", 7.468, 0.08, 1.1, hp=250, lead=0.003), 0.2),
            (0.004, -8, hiss(0.24, 0.03, 0.05), -0.2),
            (0.02, -9, take("728719", 1.798, 0.3, 1.3, hp=150, lp=4500, lead=0.11), 0.3),
            (0.10, -5, take("538019", 19.750, 0.2, 1.06, hp=300, lead=0.06)),
            (0.235, -2, clack(0, 1.2), -0.3), (0.262, -1, clack(1, 1.32), 0.3),
            (0.262, -5, take("749886", 5.614, 0.2, 1.0, hp=45, lp=700, lead=0.003)))
    save("ironstave_fold_1", glue(x, 1.4), -15, -4, end=0.12)

    # The draw: wire and carbon under load, the slip-stick closing up as it winds.
    for i, (at, wood, p) in enumerate(((0.22, 8.386, 1.0), (0.30, 13.2, 1.06)), 1):
        n = 0.75
        wire = take("861827", at, 1.10, 1.0, hp=170, lp=5200, lead=0.0, out=0.02)
        wire = even(glide(wire, (0, 0.62 / p), (0.45, 0.85 / p), (n, 1.22 / p)), 0.12, 0.6)
        creak = take("218163", wood, 1.0, 1.0, hp=110, lp=2600, lead=0.0, out=0.02)
        creak = even(glide(creak, (0, 0.66), (n, 1.0)), 0.12, 0.5)
        t = np.arange(int(n * SR)) / SR
        f = np.interp(t, [0, n], [46, 78]) / p
        ph = 2 * np.pi * np.cumsum(f) / SR
        load = (np.sin(ph) + 0.55 * np.sin(2 * ph) + 0.35 * np.sin(3 * ph))[:, None]   # the drums, felt more than heard
        load = g.normalize(np.tanh(load * 1.4), 0)
        stress = take("559079", 1.154, 0.8, 1.0, hp=300, lp=6000, lead=0.12, out=0.02)
        x = mix(n + 0.03, (0, 0, g.normalize(wire, 0), -0.25), (0, -1.5, g.normalize(creak, 0), 0.25), (0, -12, load), (0.0, -5, stress))
        x = shape(x, (0, -16), (0.06, -11), (0.3, -7), (0.6, -1.5), (0.72, 0), (n + 0.03, -7))
        save(f"ironstave_draw_{i}", glue(x, 1.6), -17, -6, end=0.03)

    # Set: it locks. One tight clunk with a ring that lifts out of it.
    ring = take("351312", 3.448, 0.75, 1.0, hp=1500, lp=9000, lead=-0.02, out=0.4)
    ring = glide(ring, (0, 0.93), (0.45, 1.07), (0.6, 1.08))
    ring = shape(g.normalize(even(ring, 0.06, 0.7), 0), (0, -30), (0.05, -3), (0.12, 0), (0.55, -20))
    vault = take("184843", 1.517, 0.22, 1.28, hp=45, lp=3200, lead=0.003)
    x = mix(0.62, (0, 0, vault), (0, -1.5, clack(1, 1.42)), (0.0, -5, sub(0.3, 58, 0.05)), (0.004, -8, take("749886", 7.181, 0.2, 1.1, lp=600, lead=0.003)),
            (0.012, -6.5, g.normalize(ring, 0)))
    save("ironstave_set_1", glue(x, 1.8), -12, -2.5, end=0.2)

    # Held at full draw: quiet, never quite still.
    n = 3.0
    leather = lambda at: take("559079", at, 2.1, 1.0, hp=220, lp=5000, lead=0.0, out=0.3)
    stress = even(mix(n + 0.5, (0, 0, leather(9.5)), (1.75, 0, leather(3.2)), stereo=False), 0.5, 0.5)
    wood = take("218163", 14.0, 1.4, 1.0, hp=100, lp=1800, lead=0.0, out=0.02)
    wood = glide(wood, (0, 0.36), (n + 0.5, 0.40))
    t = np.arange(int((n + 0.5) * SR)) / SR
    hum = (np.sin(2 * np.pi * 78 * t) + 0.5 * np.sin(2 * np.pi * 156 * t) + 0.25 * np.sin(2 * np.pi * 235 * t))[:, None]
    hum *= (1 + 0.25 * np.sin(2 * np.pi * 5 / 3 * t))[:, None]
    x = mix(n + 0.5, (0, 0, stress, -0.3), (0, -5, g.normalize(wood, 0), 0.3), (0, -15, g.normalize(hum, 0)))
    save("ironstave_hold_1", loop(glue(x, 3.0), n, 0.45), -25, -12, end=0)

    # The loose. The crack is the string, the blow is 0.7 m of limb stopping dead.
    for i in range(3):
        p = (1.0, 0.965, 1.03)[i]
        crack = snap_of_string(i)
        slap = take("540406", (22.801, 20.814, 22.801)[i], 0.24, 1.3 * p, hp=95, lp=5200, lead=0.004)
        whack = take("534956", 0.121, 0.24, 1.15 * p, hp=130, lp=3800, lead=0.003)
        body = take("443832", 0.022, 0.42, 1.0 * p, hp=95, lp=1700, lead=0.003)
        fist = take("365574", (4.363, 4.996, 3.654)[i], 0.25, 1.05 * p, hp=80, lp=1500, lead=0.003)
        gust = take("728719", (5.252, 3.379, 0.174)[i], 0.24, 1.0, hp=300, lp=6000, lead=0.05)
        spring = take("675995", (2.843, 4.194, 5.543)[i], 0.4, 1.5 * p, hp=500, lp=5000, lead=0.002)
        steel = take("351312", (3.448, 4.938, 6.786)[i], 0.4, 1.32 * p, hp=700, lp=6500, lead=0.002)
        x = mix(0.75,
                (0.0, 3.5, crack), (0.0, -6.5, sub(0.5, 50 * p, 0.075, fall=130, fall_tau=0.013)),
                (0.0, -4, g.normalize(g.decay(body, 0.03, 0.08), 0)), (0.001, -3, fist), (0.004, -2, whack),
                (0.014, 2.0, slap, -0.2), (0.019, -3.5, take("516591", 0.114, 0.16, 1.15 * p, hp=110, lp=3600, lead=0.004), 0.25),
                (0.006, -6.5, twang(1.3 * p, 0.085, 900)), (0.014, -11, gust, 0.1))
        x = g.weight(g.normalize(x, 0), body_hz=185, body_db=3, low_gain=0.12, sat=1.5)
        x = g.normalize(tail_off(g.lowpass(x, 11000), 0.16, 0.09), 0)
        x = mix(0.75, (0, 0, x), (0.014, -13, g.decay(steel, 0.02, 0.12), 0.3), (0.012, -14, g.decay(spring, 0.03, 0.10), -0.25))
        save(f"ironstave_shot_{i + 1}", x, -8, -1.2, end=0.2)
        if i == 0:
            shot = x
    # The room's answer: low, no crack in it (without one the game would play a pistol's).
    rng = np.random.default_rng(4)
    t = np.arange(int(1.5 * SR)) / SR
    ir = rng.standard_normal((len(t), 2)) * np.exp(-t / 0.24)[:, None] * (1 - np.exp(-t / 0.02))[:, None]
    dry = shot.mean(axis=1)
    wet = np.stack([signal.fftconvolve(dry, ir[:, c])[:len(t)] for c in range(2)], axis=1)
    save("ironstave_tail_1", g.lowpass(g.highpass(wet, 70), 1500), -15, -8, end=0.6)

    for i in range(2):
        p = (0.92, 0.97)[i]
        crack = snap_of_string(i + 1)
        slap = take("540406", (20.814, 22.801)[i], 0.16, 1.18 * p, hp=110, lp=5000, lead=0.004)
        body = take("443832", 0.022, 0.25, 0.85 * p, hp=130, lp=1900, lead=0.003)
        x = mix(0.36, (0, 0, crack), (0, -2, g.normalize(g.decay(body, 0.02, 0.045), 0)), (0.008, -3, slap, -0.2),
                (0, -8, sub(0.2, 70 * p, 0.035, fall=110, fall_tau=0.011)), (0.004, -9, twang(1.1 * p, 0.045, 1000)),
                (0.01, -14, take("728719", (2.655, 4.468)[i], 0.2, 0.9, hp=400, lp=7000, lead=0.05)))
        x = g.weight(g.normalize(x, 0), body_hz=230, body_db=2.5, low_gain=0.08, sat=1.3)
        save(f"ironstave_snap_{i + 1}", tail_off(x, 0.12, 0.06), -11, -2, end=0.1)

    # Nocking: carbon along the rest, then the nock bites the string.
    for i, (slide, click) in enumerate(((13.117, 13.373), (15.0, 15.250), (0.631, 0.960)), 1):
        rub = take("734609", (2.026, 3.029, 5.020)[i - 1], 0.2, 1.05, hp=600, lp=7500, lead=0.09)
        x = mix(0.34, (0.0, -9, rub), (0.02, -7, take("540406", slide, 0.10, 1.08, hp=300, lead=0.006)),
                (0.165, 0, take("540406", click, 0.11, 1.0, hp=230, lead=0.004)),
                (0.166, -4, take("538019", (13.431, 9.337, 16.560)[i - 1], 0.05, 0.85, hp=900, lead=0.003)),
                (0.166, -5, twang(0.8, 0.03, 1400)), stereo=False)
        save(f"ironstave_nock_{i}", glue(x, 1.6), -19, -6, end=0.08)

    # Let down: the draw backwards, eased, and a soft stop.
    wire = take("861827", 0.45, 0.9, 1.0, hp=150, lp=3600, lead=0.0, out=0.02)
    wire = shape(reverse(glide(wire, (0, 0.7), (0.42, 1.15))), (0, -4), (0.05, 0), (0.38, -16))
    x = mix(0.55, (0, -2, wire), (0, -8, take("559079", 0.549, 0.45, 1.1, hp=250, lp=4500, lead=0.02)),
            (0.36, -1, take("749886", 7.181, 0.16, 0.9, hp=60, lp=900, lead=0.003)),
            (0.362, -7, take("540406", 5.650, 0.07, 1.1, hp=250, lead=0.002)), stereo=False)
    save("ironstave_letdown_1", x, -22, -9, end=0.08)

    # A head turned home on its shaft.
    for i, p in enumerate((1.15, 1.02), 1):
        x = mix(0.26, (0.0, -8, take("689528", 0.056, 0.11, p, hp=700, lp=7000, lead=0.03)),
                (0.128, 0, take("538019", (13.431, 21.699)[i - 1], 0.09, 1.1 * p, hp=400, lp=8000, lead=0.004)),
                (0.129, 0, take("540406", (6.669, 7.468)[i - 1], 0.08, 1.15 * p, hp=200, lead=0.003)), stereo=False)
        save(f"ironstave_select_{i}", glue(x, 1.5), -20, -8, end=0.05)

    x = mix(0.28, (0, 0, take("540406", 8.344, 0.09, 1.1, hp=200, lead=0.003)), (0.001, -3, twang(1.1, 0.03, 900)),
            (0.09, -7, take("538019", 1.280, 0.06, 0.95, hp=500, lead=0.003)), stereo=False)
    save("ironstave_dry_fire_1", glue(x, 1.5), -20, -7, end=0.06)


def call():
    # The magnet: mains hum wound up under load, everything loose drawn in, one pulse.
    for i, p in enumerate((1.0, 1.08), 1):
        n = 0.62
        hum = take("733736", 0.5, 2.0, 1.0, hp=40, lp=1700, lead=0.0, out=0.02)
        left = glide(hum, (0, 0.42 * p), (0.34, 1.15 * p), (0.40, 0.62 * p), (n, 0.40 * p))
        right = glide(hum, (0, 0.425 * p), (0.34, 1.17 * p), (0.40, 0.63 * p), (n, 0.41 * p))
        k = min(len(left), len(right))
        coil = np.concatenate([left[:k], right[:k]], axis=1)
        coil = g.normalize(coil, 0)
        coil = g.normalize(coil + 1.1 * g.highpass(np.tanh(coil * 6), 260), 0)   # overtones a phone can play
        coil = shape(coil, (0, -22), (0.10, -10), (0.33, 0), (0.36, 1), (0.44, -9), (n, -34))
        buzz = take("682960", 6.0, 0.62, 0.8, hp=900, lp=6500, lead=0.0, out=0.02)
        buzz = shape(buzz, (0, -30), (0.33, 0), (0.37, -8), (0.5, -40))
        suck = reverse(take("728719", (0.961, 6.326)[i - 1], 0.36, 1.1, hp=200, lp=5000, lead=0.06))
        x = mix(n, (0, 0, coil), (0, -7, g.normalize(buzz, 0)), (0.02, -4, suck),
                (0.335, -3, sub(0.28, 52 * p, 0.06, fall=70, fall_tau=0.02)),
                (0.336, -1, clack(0, 1.35 * p)))
        save(f"ironstave_recall_{i}", glue(x, 1.6), -12, -2.5, end=0.1)

    # Home: a shaft slapped into the quiver.
    for i, (at, p, q) in enumerate(((0.554, 0.82, 4.363), (1.825, 0.78, 4.996), (2.925, 0.86, 3.018), (1.200, 0.80, 2.566)), 1):
        x = mix(0.2, (0, 0, take("161719", at, 0.16, p, hp=190, lp=7000, lead=0.003)),
                (0, -4, take("365574", q, 0.1, 0.8, hp=80, lp=1200, lead=0.003)),
                (0.0005, -4, take("538019", (10.745, 11.453, 17.307, 9.222)[i - 1], 0.05, 0.95, hp=700, lead=0.003)),
                (0.03, -13, take("161719", at + 0.05, 0.12, 0.7, hp=900, lead=0.0)), stereo=False)
        save(f"ironstave_catch_{i}", tail_off(glue(x, 2.0), 0.05, 0.04), -15.5, -3, end=0.05)


def quiver():
    cloth = lambda at, n, p=1.0: take("559079", at, n, p, hp=350, lp=5500, lead=0.03)
    rattle = lambda at, n, p=0.85: take("161719", at, n, p, hp=300, lp=7500, lead=0.004)
    x = mix(0.3, (0, -4, cloth(3.756, 0.24)), (0.03, 0, take("540406", 6.669, 0.09, 1.05, hp=250, lead=0.003)), stereo=False)
    save("ironstave_reload_start_1", x, -22, -6, end=0.06)
    x = mix(0.5, (0.02, -1, take("538019", 1.575, 0.12, 1.1, hp=250, lead=0.004)), (0.03, -4, cloth(7.0, 0.3)),
            (0.09, -3, rattle(0.854, 0.34)), (0.2, -7, rattle(3.287, 0.25, 0.8)), stereo=False)
    save("ironstave_mag_out_1", glue(x, 1.5), -16, -4, end=0.1)
    x = mix(0.55, (0.0, -7, rattle(1.076, 0.2, 0.8)), (0.02, -9, cloth(10.2, 0.2)),
            (0.10, 0, clack(1, 1.05)), (0.10, -4, take("365574", 4.363, 0.14, 1.0, hp=70, lp=900, lead=0.003)),
            (0.104, -3, rattle(1.825, 0.36)), stereo=False)
    save("ironstave_mag_in_1", glue(x, 1.6), -13, -3, end=0.12)
    x = mix(0.34, (0.0, -3, take("540406", 7.468, 0.07, 0.95, hp=250, lead=0.003)), (0.05, 0, clack(0, 0.98)), stereo=False)
    save("ironstave_slide_release_1", glue(x, 1.4), -14.5, -4, end=0.1)
    x = mix(0.24, (0, -3, cloth(4.6, 0.2)), (0.03, 0, rattle(3.906, 0.14)), stereo=False)
    save("ironstave_reload_cancel_1", x, -24, -10, end=0.05)


# ------------------------------------------------------------------ the arrows

def arrows():
    for i, (at, q, p) in enumerate(((0.489, 13.810, 0.62), (1.762, 0.709, 0.68)), 1):
        real = take("391444", at, 0.40, p, hp=250, lp=10000, lead=0.12)
        near = take("438618", (33.810, 0.709)[i - 1], 0.34, 0.8, hp=500, lp=12000, lead=0.12)
        a, b = int(np.argmax(g.envelope(real))), int(np.argmax(g.envelope(near)))
        x = mix(0.42, (0.10 - a / SR if a / SR < 0.10 else 0, 0, real[max(0, a - int(0.10 * SR)):]),
                (0, -3, near[max(0, b - int(0.10 * SR)):]), stereo=False)
        x = shape(x, (0, -30), (0.05, -14), (0.095, 0), (0.105, 0), (0.16, -9), (0.30, -26))[:int(0.3 * SR)]
        save(f"arrow_flyby_{i}", glue(x, 1.5), -14, -3, end=0.08)

    # Coming home: the vanes chop the air 34 times a second.
    n, t = 1.0, np.arange(int(1.4 * SR)) / SR
    air = even(take("457294", 0.6, 1.4, 1.5, hp=260, lp=3400, lead=0.0, out=0.01)[:len(t)], 0.1, 0.9)
    whip = even(take("391444", 0.44, 0.12, 6.0, hp=120, lp=1500, lead=0.0, out=0.01), 0.08, 0.9)
    whip = np.tile(whip, (3, 1))[:len(t)]
    air = g.peaking(g.peaking(air, 620, 9, 2.2), 1240, 6, 3)
    x = g.normalize(air, 0) + 0.5 * g.normalize(g.highpass(whip, 150), 0)
    chop = 0.42 + 0.58 * (0.5 + 0.5 * np.sin(2 * np.pi * 34 * t)) ** 1.6
    x = x * (chop * (1 + 0.18 * np.sin(2 * np.pi * 3 * t)))[:, None]
    save("arrow_return_1", loop(x, n, 0.3), -17, -6, end=0)

    for i in range(4):
        p = (1.12, 1.2, 1.05, 1.16)[i]
        stab = take("259542", (0.191, 1.535, 2.761, 5.195)[i], 0.26, p, hp=90, lp=9000, lead=0.003)
        fist = take("365574", (4.363, 4.996, 2.566, 3.018)[i], 0.2, p, hp=100, lp=2200, lead=0.003)
        bone = take("574752", (0.364, 1.254, 4.666, 5.718)[i], 0.16, 1.1, hp=300, lp=8000, lead=0.004)
        wet = take("385965", (0.531, 0.715, 0.994, 0.594)[i], 0.2, 1.05, hp=250, lp=6500, lead=0.01)
        x = mix(0.42, (0, 0, stab), (0, -1.5, fist), (0.004, -1.5, bone), (0.012, -3, wet), (0, -9, sub(0.18, 82, 0.03)), stereo=False)
        save(f"arrow_flesh_{i + 1}", tail_off(glue(x, 1.8), 0.14, 0.07), -11.5, -1.5, end=0.1)

    for i in range(3):
        p = (1.0, 1.1, 0.94)[i]
        wood = take("534956", 0.121, 0.34, p, hp=90, lp=9000, lead=0.003)
        stone = take("827432", (6.723, 9.642, 5.687)[i], 0.3, 0.9, hp=200, lp=9000, lead=0.003)
        spike = take("259542", (6.294, 7.403, 8.423)[i], 0.1, 0.9, hp=500, lead=0.003)
        x = mix(0.95, (0, 0, wood), (0.001, 3.5, g.decay(stone, 0.03, 0.07)), (0, 4, spike), (0, -8, sub(0.2, 92, 0.03)),
                (0.006, -6.5, thrum(0.9 * p, 0.17, 2200)), stereo=False)
        save(f"arrow_wall_{i + 1}", glue(x, 1.6), -12, -1.5, end=0.35)

    for i in range(2):
        hit = take("351312", (3.448, 8.715)[i], 0.75, (1.12, 1.0)[i], hp=160, lp=9500, lead=0.003, out=0.5)
        sheet = take("516591", 0.005, 0.12, 1.1, hp=200, lead=0.003)
        x = mix(0.85, (0, 0, g.decay(hit, 0.02, 0.11)), (0, -2, sheet), (0.0, -3, take("184843", 1.517, 0.18, 1.0, hp=80, lp=1800, lead=0.003)),
                (0, -6, sub(0.16, 105, 0.026)), (0.01, -9, thrum(0.72, 0.12, 2600)), stereo=False)
        save(f"arrow_metal_{i + 1}", glue(x, 1.7), -12, -1.5, end=0.35)

    for i, (a, b, p) in enumerate(((2.925, 3.906, 0.72), (1.200, 1.825, 0.66)), 1):
        x = mix(0.8, (0, -1, take("540406", 20.408, 0.06, 1.1, hp=600, lead=0.002)), (0.002, 0, take("161719", a, 0.34, p, hp=450, lead=0.003)),
                (0.17, -3, take("161719", b, 0.36, p * 0.92, hp=450, lead=0.003)),
                (0.31, -8, take("161719", 1.200, 0.3, 0.6, hp=600, lead=0.003)),
                (0.0, -10, g.decay(take("213124", 0.548, 0.5, 0.75, hp=500, lead=0.004), 0.05, 0.12)), stereo=False)
        save(f"arrow_clatter_{i}", glue(x, 1.4), -14.5, -4, end=0.2)


def pins():
    # The man hits the wall, and the arrow goes on into it.
    for i in range(3):
        p = (1.0, 1.08, 0.95)[i]
        slam = g.decay(take("128103", (10.019, 0.573, 18.933)[i], 0.45, 1.0 * p, hp=100, lp=7000, lead=0.004), 0.03, 0.05)
        meat = g.decay(take("365574", (4.996, 4.363, 3.654)[i], 0.25, 1.0 * p, hp=100, lp=3200, lead=0.003), 0.025, 0.035)
        ribs = take("574752", (1.254, 3.914, 7.060)[i], 0.2, 1.15, hp=260, lp=9000, lead=0.004)
        wet = take("385965", (0.994, 0.715, 0.531)[i], 0.24, 1.15, hp=220, lp=6000, lead=0.008)
        wood = take("534956", 0.121, 0.4, 1.15 * p, hp=80, lp=7000, lead=0.003)
        stone = take("827432", (7.732, 0.265, 9.642)[i], 0.7, 1.0 * p, hp=120, lp=8000, lead=0.003, out=0.4)
        spike = take("351312", (4.938, 6.786, 10.553)[i], 0.3, 1.2 * p, hp=300, lp=7000, lead=0.002)
        x = mix(1.05,
                (0.0, -2, slam), (0.0, -2, meat), (0.012, 0, ribs), (0.02, -4, wet),
                (0.062, 3, wood), (0.062, 5, stone), (0.062, 0, g.decay(spike, 0.02, 0.06)),
                (0.0, -12, sub(0.4, 62 * p, 0.03, fall=80)), (0.062, -5, sub(0.6, 47 * p, 0.10, fall=80, fall_tau=0.018)),
                (0.07, -7, thrum(0.9 * p, 0.15, 1900)),
                (0.34, -17, take("161719", 1.200, 0.3, 0.95, hp=350, lp=5000, lead=0.003)),
                (0.45, -15, take("128103", 14.828, 0.35, 1.0, hp=60, lp=2500, lead=0.004)),
                (0.53, -21, take("161719", 1.323, 0.25, 0.85, hp=350, lp=5000, lead=0.003)), stereo=False)
        x = g.weight(g.normalize(x, 0), body_hz=210, body_db=2, low_gain=0.06, sat=1.8)
        save(f"arrow_pin_{i + 1}", x, -7, -0.8, end=0.35)

    for i in range(3):
        tear = take("762900", (0.293, 0.386, 0.449)[i], 0.42, (1.15, 1.25, 1.08)[i], hp=110, lp=5500, lead=0.05, out=0.2)
        car = take("234236", (2.042, 7.469, 3.007)[i], 0.36, 1.2, hp=100, lp=7000, lead=0.02)
        crack = take("574752", (2.534, 3.799, 5.553)[i], 0.16, 1.05, hp=250, lp=8000, lead=0.004)
        suck = reverse(take("385965", (0.994, 1.086, 0.715)[i], 0.16, 1.3, hp=200, lp=5000, lead=0.01))
        x = mix(0.62, (0, -3, suck), (0.05, -1, tear), (0.055, 0, car), (0.06, -4, crack),
                (0.06, 0, take("365574", 4.363, 0.18, 0.95, hp=90, lp=1500, lead=0.003)), (0.17, -10, take("161719", 2.121, 0.2, 0.7, hp=700, lead=0.003)),
                stereo=False)
        save(f"arrow_rip_{i + 1}", glue(x, 1.8), -11.5, -2, end=0.18)


def specials():
    t = np.arange(int(0.07 * SR)) / SR
    tone = (np.sin(2 * np.pi * 2350 * t) + 0.35 * np.sin(2 * np.pi * 4700 * t)) * np.minimum(1, t / 0.0008) * np.exp(-np.maximum(0, t - 0.03) / 0.007)
    x = mix(0.09, (0, 0, tone[:, None]), (0, -6, take("538019", 13.431, 0.03, 0.7, hp=1500, lead=0.002)), stereo=False)
    save("arrow_beep_1", x, -17, -8, end=0.02)

    line = take("716635", 0.17, 0.45, 0.72, hp=700, lp=11000, lead=0.0, out=0.02)
    line = shape(line, (0, 0), (0.08, -2), (0.32, -26))
    x = mix(0.5, (0, 0, take("131304", 0.294, 0.2, 0.95, hp=70, lp=9000, lead=0.003)),
            (0, -3, take("540406", 22.310, 0.14, 1.0, hp=250, lead=0.003)), (0.0, -3, sub(0.2, 88, 0.035)),
            (0.015, -5, line), (0.02, -8, take("728719", 5.252, 0.3, 0.85, hp=300, lead=0.04)), stereo=False)
    save("arrow_winch_fire_1", glue(x, 1.6), -12, -2, end=0.15)

    n = 1.0
    motor = even(take("683806", 3.0, 1.0, 1.3, hp=120, lp=5000, lead=0.0, out=0.01), 0.1, 0.8)
    motor = glide(np.concatenate([motor, reverse(motor)]), (0, 1.75), (1.3, 1.75))
    cable = even(take("716635", 1.0, 1.4, 1.0, hp=500, lp=9000, lead=0.0, out=0.01), 0.1, 0.8)
    tt = np.arange(int(1.3 * SR)) / SR
    teeth = np.zeros((len(tt), 1))
    pawl = take("386287", 0.098, 0.05, 1.0, hp=110, lp=3500, lead=0.004)
    for k in range(26):   # the pawl, 20 teeth a second
        a = int(k * SR / 20)
        m = min(len(pawl), len(teeth) - a)
        teeth[a:a + m] += pawl[:m] * (1.0 if k % 2 else 0.8)
    x = mix(1.3, (0, 0, motor), (0, -7, cable), (0, -2, teeth), stereo=False)
    save("arrow_winch_reel_1", loop(glue(x, 1.8), n, 0.2), -17, -6, end=0)

    x = mix(0.95, (0, 0, take("128103", 21.204, 0.4, 0.95, hp=85, lp=6500, lead=0.004)), (0, 0, clack(0, 1.15)),
            (0, -7, sub(0.4, 52, 0.08, fall=80)), (0.002, -1, take("574752", 1.254, 0.18, 1.1, hp=250, lp=8000, lead=0.004)),
            (0.004, -7, g.decay(take("675995", 4.194, 0.7, 2.3, hp=150, lp=2600, lead=0.002, out=0.4), 0.04, 0.16)),
            (0.012, -4, twang(2.0, 0.14, 700)), (0.36, -11, take("540406", 13.373, 0.1, 1.2, hp=250, lead=0.003)), stereo=False)
    x = g.weight(g.normalize(x, 0), body_hz=180, body_db=2.5, low_gain=0.12, sat=1.6)
    save("arrow_winch_slam_1", x, -8.5, -1, end=0.3)


# ------------------------------------------------------------------ excerpts, preview

def write_excerpts():
    SRC.mkdir(parents=True, exist_ok=True)
    for f in SRC.glob("fs_*_t*.ogg"):
        f.unlink()
    for sid, spans in sorted(_used.items()):
        spans, merged = sorted(set(spans)), []
        for a, b in spans:
            a, b = max(0.0, a - 0.01), b + 0.03
            if merged and a <= merged[-1][1] + 0.3:
                merged[-1][1] = max(merged[-1][1], b)
            else:
                merged.append([a, b])
        for a, b in merged:
            a = round(a, 3)
            subprocess.run([g.ffmpeg(), "-v", "error", "-y", "-i", f"{FULL}/fs_{sid}.mp3", "-af",
                            f"atrim=start={a}:end={b},asetpts=N/SR/TB", "-ar", str(SR), "-ac", "1", "-c:a", "libvorbis", "-q:a", "7",
                            str(SRC / f"fs_{sid}_t{round(a * 1000):06d}.ogg")], check=True)
    missing = set(_used) ^ set(SOURCES)
    print("excerpts:", sum(f.stat().st_size for f in SRC.glob("*.ogg")) // 1024, "KB; SOURCES mismatch:", sorted(missing) or "none")


def preview(path):
    """The order a player hears them in, at the levels the game plays them."""
    def wav(name):
        sr, x = wavfile.read(f"{OUT}/{name}.wav")
        x = x.astype(float) / 32768
        return x if x.ndim == 2 else np.repeat(x[:, None], 2, axis=1)
    hold = np.tile(wav("ironstave_hold_1"), (1, 1))[:int(1.1 * SR)]
    home = shape(np.tile(wav("arrow_return_1"), (1, 1)), (0, -24), (0.55, -4), (0.6, -40))
    reel = shape(np.tile(wav("arrow_winch_reel_1"), (2, 1))[:int(1.2 * SR)], (0, -3), (1.18, -3), (1.2, -40))
    cues = [(0.2, "ironstave_unfold_1", 0), (1.5, "ironstave_nock_1", 0),
            (2.3, "ironstave_draw_1", 0), (3.05, "ironstave_set_1", 0), (3.2, hold, 0),
            (4.3, "ironstave_shot_1", 0), (4.3, "ironstave_tail_1", -8), (4.44, "arrow_pin_1", 0),
            (5.7, "ironstave_nock_2", 0), (6.2, "ironstave_snap_1", 0), (6.32, "arrow_flesh_1", -2),
            (7.0, "ironstave_nock_3", 0), (7.5, "ironstave_shot_2", 0), (7.5, "ironstave_tail_1", -8), (7.68, "arrow_wall_1", -3),
            (9.2, "ironstave_recall_1", 0), (9.55, "arrow_rip_1", -2), (9.7, home, 0), (9.72, "arrow_rip_2", -4),
            (10.28, "ironstave_catch_1", 0), (10.41, "ironstave_catch_2", 0), (10.60, "ironstave_catch_3", 0),
            (11.4, "ironstave_select_1", 0), (12.0, "ironstave_shot_3", 0), (12.0, "ironstave_tail_1", -8), (12.14, "arrow_flesh_3", -2),
            (12.35, "arrow_winch_fire_1", 0), (12.55, reel, -2), (13.75, "arrow_winch_slam_1", 0), (15.2, "ironstave_fold_1", 0)]
    out = np.zeros((int(16.0 * SR), 2))
    for at, what, db in cues:
        x = wav(what) if isinstance(what, str) else what
        a = int(at * SR)
        out[a:a + len(x)] += x[:len(out) - a] * 10 ** (db / 20)
    out = g.limit(out, -1.0)
    with tempfile.NamedTemporaryFile(suffix=".wav") as f:
        wavfile.write(f.name, SR, (np.clip(out, -1, 1) * 32767).astype(np.int16))
        subprocess.run([g.ffmpeg(), "-v", "error", "-y", "-i", f.name, "-c:a", "libvorbis", "-q:a", "6", path], check=True)
    print("preview:", path)


if __name__ == "__main__":
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("out", nargs="?", default=OUT)
    ap.add_argument("--preview", default="")
    args = ap.parse_args()
    OUT = args.out
    for build in (bow, call, quiver, arrows, pins, specials):
        build()
    if FULL:
        write_excerpts()
    if args.preview:
        preview(args.preview)
