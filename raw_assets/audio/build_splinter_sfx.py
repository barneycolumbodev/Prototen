#!/usr/bin/env python3
"""K-40 Splinter. Run python3 raw_assets/audio/build_splinter_sfx.py [out_dir].

There's no powder in it: what you hear is a 1.1 g blade leaving faster than
anything else in the game. A crack like a plank breaking, then the steel
winding frame taking the shove. Short, dry and high, so 400 a minute stays a
rattle of separate cracks and never turns into a buzz. Built from the game's
own CC0 recordings (CREDITS.md); the HK-09's arm gun is the same accelerator
with a machine behind it, lower and longer.
"""
from pathlib import Path
import sys

import numpy as np

import _real_gun as rg
import build_rail_sfx as rail
import build_weapon_sfx as w

SR = rg.SR
take, mix, grit, contact = rail.take, rail.mix, rail.grit, rail.contact


def arc(sec, lo, hi, tau, density=.1):
    x = w.noise(sec) * (w.rng.random(int(sec * SR)) < density)
    return w.band(x, lo, hi) * w.env(sec, .0001, tau)


def plank(k, stretch=1.):
    """The board: its first split, and the fibres going after it."""
    split = rg.decay(rg.highpass(take("impact_wood", 1.30 * stretch, k), 420), .016, .03)
    fibres = rg.decay(rg.highpass(take("slam_wood", 1.75 * stretch, k), 900), .012, .05)
    return split, fibres


def shot(k):
    split, fibres = plank(k)
    snap = rg.highpass(take("spas12_shot", 1.22, k), 2400)
    body = take("kestrel_shot", 1.42 + .03 * k, k)
    shock = np.linspace(1, -1, round(.0008 * SR))
    ring = w.partials(.34, (1480, 2210, 3390, 5120), (.06, .05, .035, .02), (1, .7, .5, .3), .004)
    y = mix(.36, (0, shock, .62), (0, arc(.05, 2200, 14000, .009), .7), (0, rg.decay(snap, .006, .011), .95),
            (.0015, split, .82), (.004, fibres, .46), (.002, rg.decay(body, .034, .044), .78),
            (.005, grit(.12, 110, 900, .024), .42), (.008, ring, .10),
            # the dogs snatch the next one down
            (.078, contact(k % 3 + 1, 2.05), .24))
    return rg.weight(y, body_hz=236, body_db=2.5, low_gain=.30, thump_gain=.26, thump_hz=68., thump_tau=.04, sat=1.15)


def tail():
    field = rg.lowpass(take("kestrel_tail", 1.25), 3000)
    room = rg.lowpass(take("m14_tail", 1.5), 3800)
    slap = rg.decay(rg.highpass(take("kestrel_shot", 1.5), 700), .014, .04)
    return mix(1.6, (.029, slap * [.7, .2], .3), (.07, slap * [.25, .65], .2), (.012, room, .55), (0, field, .6),
               (0, grit(1.1, 90, 420, .2, .05), .3))


def machine_shot(k):
    """The same thing bolted to three hundred kilos of robot, heard from in front."""
    split, fibres = plank(k, .84)
    snap = rg.highpass(take("spas12_shot", 1.02, k), 1900)
    body = take("kestrel_shot", 1.16 + .025 * k, k)
    hull = take("hk09_rail_shot", 1.35, k)
    shock = np.linspace(1, -1, round(.0011 * SR))
    y = mix(.50, (0, shock, .6), (0, arc(.06, 1700, 12500, .013), .7), (0, rg.decay(snap, .008, .014), .9),
            (.0015, split, .8), (.004, fibres, .5), (.002, rg.decay(body, .05, .062), .9),
            (.004, rg.decay(hull, .04, .06), .55), (.006, grit(.18, 80, 720, .036), .55),
            (.082, contact(k % 3 + 1, 1.5), .26))
    return rg.weight(y, body_hz=190, body_db=3., low_gain=.38, thump_gain=.42, thump_hz=54., thump_tau=.055, sat=1.16)


def cut(k):
    """A blade through cloth and a man: the slap of the slit, then what comes out."""
    rip = w.band(w.noise(.11), 2400, 11500) * w.env(.11, .0006, .016)
    return mix(.42, (0, rg.decay(rg.highpass(take("mw7_cut", 1.3, k), 500), .02, .05), .95), (0, rip, .5),
               (.006, take("impact_flesh", 1.5, k), .62), (.03, rg.lowpass(take("gore_sever", 1.3, 1), 4200), .33))


def write_all(out):
    w.rng = np.random.default_rng(1711)
    for k in range(1, 4):
        rg.save(out, f"splinter_shot_{k}", shot(k), -1.2, level=(-11.5, .06))
        rg.save(out, f"hk09_splinter_shot_{k}", machine_shot(k), -1., level=(-10.5, .08), mono=True)
    rg.save(out, "splinter_tail_1", tail(), -6.)
    lock, pawl = take("slide_release", 1.55), take("magnum44_dry_fire", 1.4)
    rg.save(out, "splinter_vent_1", rail.vent(), -4.)
    trip = mix(.24, (0, contact(2, 2.1), 1.), (.03, grit(.16, 120, 700, .035), .6), (.066, contact(1, 1.8), .6))
    rg.save(out, "splinter_overheat_1", trip, -4.)
    rg.save(out, "splinter_dry_fire_1", mix(.18, (0, pawl, .9), (.034, contact(3, 2.2), .4)), -6.)
    rg.save(out, "splinter_reload_start_1", mix(.19, (0, lock, 1.), (.04, contact(2, 1.4), .4)), -6.)
    # Forty loose blades in an open rack: they chatter when it moves.
    def chatter(sec, n):
        x = np.zeros(round(sec * SR))
        for at in np.sort(w.rng.uniform(0, sec * .8, n)):
            p = w.partials(.07, (3900 * w.rng.uniform(.8, 1.3), 6400, 9100), (.018, .012, .008), (1, .6, .4), .0005)
            i = round(at * SR)
            m = min(len(p), len(x) - i)
            x[i:i+m] += p[:m] * w.rng.uniform(.3, 1.)
        return x
    rg.save(out, "splinter_mag_out_1", mix(.50, (0, take("spas12_pump_back", 1.8, 3), .7), (.03, chatter(.36, 16), .34),
                                           (.19, take("magnum44_mag_out", 1.35), .5)), -5.)
    rg.save(out, "splinter_mag_in_1", mix(.52, (0, chatter(.3, 12), .28), (.05, take("spas12_pump_forward", 1.5, 2), .86),
                                          (.15, grit(.14, 110, 700, .03), .5), (.21, lock, .62)), -3.)
    rg.save(out, "splinter_reload_cancel_1", mix(.17, (0, pawl, .65), (.04, contact(1, 1.4), .35)), -7.)
    for k in (1, 2):
        rg.save(out, f"splinter_cut_{k}", cut(k), -2., mono=True)


if __name__ == "__main__":
    write_all(sys.argv[1] if len(sys.argv) > 1 else rail.SOURCE)
