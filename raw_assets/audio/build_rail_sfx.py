#!/usr/bin/env python3
"""RC-6 Lance. Run python3 raw_assets/audio/build_rail_sfx.py [out_dir].

Reuse the game's CC0 field recordings and handling Foley (see CREDITS.md).
A short pressure crack and a heavy steel frame sit over the capacitor
discharge. The six contactors pull in during recharge and a mechanical
lock replaces the old ready chime. Only the impact is positional.
"""
from pathlib import Path
import sys

import numpy as np
from scipy.io import wavfile

import _real_gun as rg
import build_weapon_sfx as w

SOURCE = Path(__file__).resolve().parents[2] / "assets/audio/sfx"
SR = rg.SR


def take(name, stretch=1., variant=1, start=0.):
    sr, x = wavfile.read(SOURCE / f"{name}_{variant}.wav")
    assert sr == SR and x.dtype == np.int16
    x = x[round(start * SR):].astype(float) / 32768
    return rg.pitch(x[:, None] if x.ndim == 1 else x, stretch)


def mix(seconds, *layers):
    out = np.zeros((round(seconds * SR), 2))
    for at, x, gain in layers:
        i = round(at * SR)
        n = min(len(x), len(out) - i)
        y = rg.normalize(x[:n], 0.)
        out[i:i+n] += gain * (y[:, None] if y.ndim == 1 else y)
    return rg.fade(out, .00025, min(.08, seconds * .22))


def grit(sec, lo, hi, decay, attack=.0005):
    return w.band(w.noise(sec), lo, hi) * w.env(sec, attack, decay)


def contact(k=1, stretch=1.):
    # Isolate the hard stop in a Remington 870 pump recording.
    return rg.decay(take("spas12_pump_forward", stretch, k, .091), .023, .032)


def shot(k):
    # Keep the supersonic transient in front of the main recoil sound.
    snap = rg.highpass(take("spas12_shot", .85, k), 1900)
    rifle = take("kestrel_shot", 1.08 + .025*k, k)
    # Short, irregular arcs. No pitched laser sweep.
    arc = w.noise(.095) * (w.rng.random(int(.095 * SR)) < .084)
    arc = w.band(arc, 1600, 12800) * w.env(.095, .00015, .019)
    shock = np.linspace(1, -1, round(.00155 * SR))
    ring = w.partials(.56, (337, 586, 619, 1211, 1960, 2670),
                      (.12, .17, .15, .11, .063, .027), (1, .57, .46, .34, .28, .2), .014)
    y = mix(.69, (0, shock, .56), (0, arc, .81), (0, rg.decay(snap, .009, .015), .84),
            (.003, rg.decay(rifle, .075, .095), 1.), (.008, contact(k, 1.48), .64),
            (.013, grit(.25, 85, 1140, .046), .6), (.018, ring, .16),
            (.092, contact(4-k, 1.17), .23), (.148, take("slide_release", .82), .12))
    # Preserve the punch on the small speaker, with a lower thump for headphones.
    return rg.weight(y, body_hz=181, body_db=3., low_gain=.38, thump_gain=.45,
                     thump_hz=56., thump_tau=.073, sat=1.13)


def tail():
    room = rg.lowpass(take("m14_tail", 1.22), 3300)
    field = rg.lowpass(take("kestrel_tail", .97), 2100)
    # Offset the two wall reflections slightly across the stereo field.
    slap = rg.decay(rg.highpass(take("kestrel_shot", 1.24), 440), .022, .058)
    return mix(2.55, (.037, slap * [.72, .23], .29), (.094, slap * [.25, .64], .17),
               (.018, room, .62), (0, field, .67), (0, grit(1.75, 58, 320, .33, .08), .55))


def charge():
    # The bank comes back online at 200 ms, reaches full charge at 750 ms.
    t = w.t(.76)
    u = np.clip((t - .2) / .55, 0, 1)
    phase = np.cumsum(113 + 205*u + 2*np.sin(118*t)) * 2*np.pi/SR
    winding = sum(np.sin(i*phase) / i for i in (1, 2, 3, 5, 7))
    winding += .32 * w.band(w.noise(.76), 300, 2200)
    winding *= np.interp(t, [0, .14, .23, .62, .73, .76], [0, 0, .52, .9, 1, 0])
    relays = [(.20 + i*.089, contact(i%3+1, .70 - .046*i), .22 + .019*i) for i in range(6)]
    return mix(.78, (0, winding, 1.), *relays)


def vent():
    t = w.t(1.6)
    hiss = w.band(w.noise(1.6), 670, 8800) * np.interp(
        t, [0, .03, .095, .19, .57, 1.24, 1.46], [0, 0, 1, .68, .55, .24, 0])
    fan = w.band(w.noise(1.6), 150, 590) * (.72 + .28*np.sin(145*t)) * np.sin(np.pi*t/1.6)
    return mix(1.7, (0, take("spas12_pump_back", 1.41), .96), (0, hiss, .83),
               (0, fan, .48), (1.34, contact(2, 1.55), .87), (1.41, contact(), .44))


def write_all(out):
    w.rng = np.random.default_rng(2600)
    for k in range(1, 4):
        rg.save(out, f"rail_shot_{k}", shot(k), -.9, level=(-9.7, .100))
    rg.save(out, "rail_tail_1", tail(), -4.)
    rg.save(out, "rail_charge_1", charge(), -6.)
    lock = take("slide_release", 1.32)
    pawl = take("magnum44_dry_fire", 1.18)
    rg.save(out, "rail_ready_1", mix(.23, (0, lock, .8), (.045, contact(3, .8), .69)), -6.)
    rg.save(out, "rail_vent_1", vent(), -3.)
    trip = mix(.28, (0, contact(2, 1.8), 1.), (.04, grit(.2, 92, 580, .046), .76),
               (.078, contact(1, 1.53), .66))
    rg.save(out, "rail_overheat_1", trip, -4.)
    rg.save(out, "rail_dry_fire_1", mix(.22, (0, pawl, .88), (.042, grit(.09, 760, 6100, .01), .25)), -6.)
    rg.save(out, "rail_reload_start_1", mix(.21, (0, lock, 1.), (.046, contact(2), .47)), -5.)
    scrape = w.band(w.noise(.33), 430, 3800) * np.sin(np.pi * w.t(.33)/.33)**2
    mag_out = mix(.49, (0, take("spas12_pump_back", 1.55, 3), .74), (.02, scrape, .4),
                  (.23, take("magnum44_mag_out", 1.19), .62))
    rg.save(out, "rail_mag_out_1", mag_out, -4.)
    seat = mix(.54, (0, scrape, .36), (.057, take("spas12_pump_forward", 1.26, 2), .88),
               (.171, grit(.19, 97, 630, .04), .71), (.24, lock, .63))
    rg.save(out, "rail_mag_in_1", seat, -2.)
    rg.save(out, "rail_reload_cancel_1", mix(.19, (0, pawl, .65), (.047, contact(), .39)), -7.)
    for k in (1, 2):
        punch = mix(.34, (0, take("impact_flesh", 1.22, k), .91), (0, grit(.12, 800, 5900, .013), .53),
                    (.009, grit(.25, 91, 850, .055), .95), (.024, take("impact_flesh", .73, 3-k), .45))
        rg.save(out, f"rail_punch_{k}", rg.weight(punch, body_hz=227, low_gain=.23), -1., mono=True)


if __name__ == "__main__":
    write_all(sys.argv[1] if len(sys.argv) > 1 else SOURCE)
