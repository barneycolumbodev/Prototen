#!/usr/bin/env python3
"""What a round hits, by ear alone: three takes each of twelve materials.

Recorded impacts (Kenney, TinyWorlds; CREDITS.md) drive the resonances and the
debris each material really has, so they come apart on a phone speaker, which
plays little under 500 Hz: wood is a dry knock at 600-2200 Hz, dirt a dull puff
with nothing over 3 kHz, tile a hard click and chips, glass a bright burst and
falling shards, wet concrete a crack inside a slap of water, water a plunge and
bubbles, flesh a thwack and then the squelch.

Steel comes twice: `impact_steel_ring` is the plate ringing for 1.6 s, and
`impact_steel` the damped clank of a round into a plate that is still ringing.
Sfx picks (data/audio/mix.tres).

`python3 raw_assets/audio/likeness.py --materials` measures how far apart the
materials are above 500 Hz.

Usage: python3 raw_assets/audio/build_impact_sfx.py [out_dir]
"""
from pathlib import Path
import sys

import numpy as np

import _real_gun as g
from _foley import cut, impact, mix, samples, save, scatter

SR = g.SR


def tones(rows, duration, start=0.0004):
    """Damped tones: (Hz, decay time constant ms, gain), a struck body's modes."""
    t = np.arange(samples(duration)) / SR
    out = np.zeros(len(t))
    for hz, decay, gain in rows:
        out += gain * np.exp(-t / (decay / 1000)) * np.sin(2 * np.pi * hz * t)
    return (out * np.minimum(t / start, 1))[:, None]


def struck(source, rows, duration):
    """The modes excited by a real impact, not by a clean click."""
    n = samples(duration)
    size = 2 * (n + len(source))
    ring = np.fft.rfft(tones(rows, duration)[:, 0], size)
    out = np.fft.irfft(np.fft.rfft(source[:, 0], size) * ring, size)[:n]
    return g.normalize(out[:, None], 0)


def hiss(rng, duration, lo, hi, attack, decay):
    t = np.arange(samples(duration)) / SR
    x = g.lowpass(g.highpass(rng.standard_normal((len(t), 1)), lo), hi)
    return g.normalize(x * (np.minimum(t / (attack / 1000), 1) * np.exp(-t / (decay / 1000)))[:, None], 0)


def bubble(hz, rise, decay):
    """An air bubble closing under water: a short tone that climbs as it shrinks."""
    t = np.arange(samples(decay * 6)) / SR
    phase = 2 * np.pi * np.cumsum(hz * (1 + rise * t / t[-1])) / SR
    return (np.sin(phase) * np.exp(-t / (decay / 1000)) * np.minimum(t / 0.0015, 1))[:, None]


def scattered(rng, duration, count, first, spread, make, gain=-6.0, fall=12.0):
    """`count` small events after the hit, thinning out and getting quieter."""
    layers = []
    for _ in range(count):
        late = rng.random() ** 1.7
        layers.append((first + late * spread, gain - late * fall - rng.random() * 5, make()))
    return mix(duration, *layers)


def write_all(out):
    Path(out).mkdir(parents=True, exist_ok=True)
    for i, transient in enumerate((49.567, 51.108, 47.914)):
        rng = np.random.default_rng(40 + i)
        v = (1.0, 1.07, 0.94)[i]
        crack = cut(transient, 40, speed=1.12, lo=900, hi=10300)
        thud = impact("punch_medium", i, 150, speed=1.40, lo=90, hi=2400)
        grit = scatter(i, 205, speed=1.26, lo=1800)
        gravel = cut("gravel1", 184, start=135 * i, speed=1.21, lo=1500)

        def surface(name, duration, level, *layers, peak=-3):
            save(out, f"impact_{name}_{i+1}", mix(duration, *layers), peak, level)

        # Dry concrete: the crack, then chips and sand running off.
        surface("concrete", 230, -21, (0, 0, crack), (0, -7, thud), (4, -4, g.fade(gravel, 0.001, 0.09)),
                (16, -7, g.fade(grit, 0.001, 0.1)))

        # The same wall in the rain: the crack is inside a slap of water, and drops keep landing.
        drops = scattered(rng, 330, 16, 45, 260, lambda: bubble(rng.uniform(1700, 4300), 0.5, rng.uniform(2, 5)), -9)
        surface("concrete_wet", 340, -21, (0, -5, g.lowpass(crack, 5200)), (0, -8, thud),
                (1, -1, hiss(rng, 160, 900, 4200, 2, 26)), (12, -8, hiss(rng, 300, 3200, 9500, 14, 60)), (0, -3, drops))

        # Wood knocks: three or four modes, no tail, a few splinters.
        plank = impact("plank_medium", i, 90, speed=1.26, lo=128)
        knock = struck(plank[:samples(9)], [(470 * v, 20, .7), (840 * v, 19, 1), (1330 * v, 15, .9), (2150 * v, 8, .6)], 150)
        splinters = impact("wood_light", i, 60, speed=1.45, lo=2600, hi=7500)
        surface("wood", 160, -20, (0, 0, knock), (0, -4, g.highpass(plank, 260)), (0, -7, g.lowpass(crack, 5000)), (26, -9, splinters))

        # Plasterboard: paper and powder, no ring at all.
        leaves = cut(f"leaves{1 + i % 2}", 168, speed=1.06, lo=900, hi=5200)
        surface("drywall", 150, -23, (0, 0, hiss(rng, 60, 600, 2200, 1, 13)), (0, -5, thud),
                (12, -9, g.fade(g.lowpass(leaves, 3000), 0.004, 0.1)))

        # Earth: a dull puff, then clods. Nothing above 3 kHz.
        clods = g.lowpass(cut("gravel1", 230, start=60 + 150 * i, speed=0.80, lo=320), 2300, 4)
        puff = g.lowpass(hiss(rng, 260, 380, 1500, 9, 42), 1900, 4)
        surface("dirt", 330, -21, (0, -3, g.lowpass(thud, 900)), (0, 0, puff), (62, -3, g.fade(clods, 0.002, 0.1)))

        # Flesh: the thwack, then 20 ms later the wet part.
        slap = g.peaking(impact("punch_heavy", i, 90, speed=1.35, lo=120, hi=3200), 720, 6, 1.0)
        wet = g.peaking(cut("mud1", 110, speed=1.10 + 0.11 * i, lo=620, hi=3600), 1450, 8, 1.4)
        surface("flesh", 190, -19, (0, 0, slap), (0, -9, impact("wood_light", i, 40, speed=1.5, lo=700, hi=4000)),
                (21, 0, wet), (74, -8, wet[:samples(60)]))

        # Glazed tile and marble: a hard click with short high modes, then chips skittering.
        hard = [(2350 * v, 13, 1), (3820 * v, 10, .8), (5600 * v, 7, .7), (7700 * v, 5, .4)]
        click = struck(impact("plate_light", i, 24, speed=1.4, lo=900), hard, 120)
        chips = scattered(rng, 330, 9, 55, 240, lambda: tones([(rng.uniform(3000, 6400), rng.uniform(4, 9), 1)], 50), -5, 10)
        surface("tile", 340, -22, (0, 0, click), (0, -2, crack), (0, -13, thud), (0, -2, chips))

        # Glass: it goes all at once, and then it falls.
        shard = lambda: tones([(rng.uniform(2900, 8800), rng.uniform(16, 60), 1),
                               (rng.uniform(5200, 9600), rng.uniform(8, 22), .5)], 240)
        rain = scattered(rng, 640, 26, 18, 430, shard, -3, 15)
        pane = impact("glass_light", i, 152, speed=1.36, lo=710)
        surface("glass", 650, -17, (0, 0, crack), (0, -2, hiss(rng, 260, 2600, 11000, 1, 48)), (1, -5, pane), (0, -2, rain),
                peak=-2)

        # Sheet steel, posts, containers, plates on a man: a clang that dies fast.
        plate = impact("metal_heavy", i, 190, speed=0.93, lo=130)
        sheet = [(610 * v, 58, .6), (1040 * v, 62, .8), (1730 * v, 55, 1), (2690 * v, 42, .9), (3900 * v, 26, .7),
                 (5450 * v, 14, .5)]
        surface("metal", 340, -21, (0, -1, struck(crack[:samples(10)], sheet, 320)), (0, 0, plate),
                (2, -5, impact("plate_heavy", i, 160, speed=1.03, lo=300)), (0, -3, crack))

        # A tin: one light tick with a note in it.
        tin = [(1320 * v, 20, .7), (2750 * v, 18, 1), (4400 * v, 11, .7)]
        surface("can", 150, -23, (0, 0, struck(impact("tin_medium", i, 12, speed=1.1, lo=400), tin, 140)), (0, -6, crack))

        # Hanging steel plate. Pairs a few Hz apart beat, as a real one does.
        low = 1080 * v
        ring = [(low, 420, .75), (low * 1.004, 420, .75), (low * 2.32, 300, .85), (low * 2.327, 300, .6),
                (low * 3.86, 150, .5), (low * 5.7, 70, .35)]
        bar = impact("metal_light", i, 60, speed=0.9, lo=500)
        surface("steel_ring", 1600, -15, (0, 0, struck(bar, ring, 1600)), (0, -1, crack), peak=-2)
        damped = [(hz, min(decay * .16, 48), gain) for hz, decay, gain in ring]
        surface("steel", 300, -18, (0, 0, struck(bar, damped, 300)), (0, -1, crack), peak=-2)

        # Water: the slap, the hole closing, bubbles coming up, spray.
        bubbles = scattered(rng, 430, 14, 60, 300, lambda: bubble(rng.uniform(620, 1900), 0.9, rng.uniform(6, 14)), -4, 9)
        surface("water", 440, -20, (0, 0, hiss(rng, 90, 700, 3400, 1, 14)), (0, -2, g.lowpass(thud, 900)),
                (16, 1, bubble(560 * v, 1.1, 24)), (0, 0, bubbles), (10, -11, hiss(rng, 380, 3000, 8500, 40, 90)))


if __name__ == "__main__":
    write_all(sys.argv[1] if len(sys.argv) > 1 else "assets/audio/sfx")
