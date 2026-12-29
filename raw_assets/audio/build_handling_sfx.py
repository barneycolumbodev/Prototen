#!/usr/bin/env python3
"""Every magazine gun's own hands: trigger, magazine, release and bolt.

Each gun is cut from its own recording: the gun itself where one exists, else
the closest real mechanism there is (an M60's belt and cover for the MG42, a
Remington 870's hammer for the M14's). No two guns share a take, so the
player can tell by ear what is in their hands. Sources in CREDITS.md. raw_assets/audio/likeness.py
measures how alike the results are.

The hits land on the beats the reload animations were timed to; the levels are
one table for all guns.

Usage: python3 raw_assets/audio/build_handling_sfx.py [out_dir]
"""
from pathlib import Path
import sys

import numpy as np

import _real_gun as g
from _foley import SRC, cut, mix, reel, samples, save

REELS = {
    "shield": ("mp40", "fs_567612_*.mp3"),       # S&W M&P 40 Shield, close
    "fn57": ("firearms", "fs_151074_*.flac"),    # the Five-seveN's own slide
    "mp9": ("magnum", "fs_427505_*.mp3"),        # S&W M&P 9 M2.0, in a room
    "mp5": ("handling", "fs_616757_*.mp3"),      # MP5A3 reload
    "mp7": ("mg42", "fs_161003_*.mp3"),          # MP7 replica, polymer body
    "rifle": ("handling", "oga_assault*.wav"),   # steel rifle replica, magazine rocked in
    "carbine": ("handling", "oga_gunreload1.wav"),
    "belt": ("mg42", "fs_881369_*.mp3"),         # M60: cover, belt, charging handle
    "receiver": ("mg42", "fs_363168_*.mp3"),     # stamped steel receiver, magazine and bolt
    "tube": ("handling", "fs_725401_*.mp3"),     # RPG-7 loaded: heavy steel on steel
    "r870": ("handling", "fs_842738_*.mp3"),     # Remington 870 hammer falling
    "break": ("handling", "fs_741074_*.mp3"),    # 12 gauge pistol, dry
    "pump": ("", "fs_755495_*.mp3"),             # Remington 870 racked
}

# Peak dB, RMS dB over the first 120 ms, by cue. The same for every gun: a
# reload sits under the shots whatever is being loaded.
LEVELS = {
    "reload_start": (-11, -27), "mag_out": (-5, -22), "mag_in": (-3, -20),
    "dry_fire": (-8, -26), "reload_cancel": (-12, -28), "slide_release": (-3, -20),
}


def hit(reel, at, lands, before, after, db=0, speed=1.0):
    """One onset: the hit at `at` s on the reel lands `lands` ms into the cue,
    with `before` and `after` ms of the recording around it (at tape `speed`)."""
    return reel, at, lands, before, after, db, speed


# body: the gun's own resonance (Hz, dB, Q), what a phone speaker keeps of its
# weight. hi: where its top ends.
GUNS = {
    # Polymer pistol, thin steel slide: small, high, quick.
    "": dict(body=(1500, 3, 1.0), hi=9700, cues={
        "reload_start": (170, [hit("shield", 10.609, 24, 20, 120, 0, 1.1)]),
        "mag_out": (240, [hit("shield", 16.456, 8, 7, 200)]),
        "mag_in": (291, [hit("shield", 40.735, 90, 84, 180)]),
        "dry_fire": (100, [hit("shield", 64.831, 6, 6, 90)]),
        "reload_cancel": (110, [hit("shield", 46.087, 28, 12, 90, 0, 0.9)]),
    }),
    # Fatter polymer pistol recorded in a room, a duller, rounder clack.
    "glock_": dict(body=(620, 5, 0.9), hi=8000, cues={
        "reload_start": (180, [hit("mp9", 62.928, 20, 16, 130, 0, 0.94)]),
        "mag_out": (250, [hit("mp9", 59.043, 22, 28, 215, 0, 0.92)]),
        "mag_in": (300, [hit("mp9", 73.120, 34, 18, 60, -7, 0.92), hit("mp9", 81.338, 90, 60, 190, 0, 0.83)]),
        "dry_fire": (130, [hit("mp9", 78.910, 10, 10, 100, 0, 0.94)]),
        "reload_cancel": (130, [hit("mp9", 52.509, 26, 20, 90, 0, 0.94)]),
        "slide_release": (240, [hit("mp9", 47.385, 22, 22, 190, 0, 0.92)]),
    }),
    # Stamped sheet steel and the slap: hard, dry, all upper mids.
    "mp5_": dict(body=(2300, 4, 1.2), hi=9700, cues={
        "reload_start": (150, [hit("mp5", 0.541, 22, 20, 14), hit("mp5", 0.094, 52, 12, 20, -7)]),
        "mag_out": (240, [hit("mp5", 0.065, 6, 6, 26), hit("mp5", 0.131, 62, 30, 90, -2)]),
        "mag_in": (291, [hit("mp5", 0.616, 6, 12, 60, -9), hit("mp5", 0.721, 70, 24, 180, 0, 1.1)]),
        "dry_fire": (90, [hit("mp5", 1.031, 8, 8, 20), hit("mp5", 0.909, 40, 8, 14, -10)]),
        "reload_cancel": (110, [hit("mp5", 0.065, 26, 10, 26, 0, 1.1)]),
        "slide_release": (235, [hit("mp5", 1.184, 6, 6, 40, -4), hit("mp5", 1.333, 28, 14, 130)]),
    }),
    # Bullpup shell: everything happens inside a hollow polymer box.
    "aug_": dict(body=(480, 7, 1.1), hi=6400, cues={
        "reload_start": (190, [hit("mp7", 1.665, 24, 16, 80), hit("mp7", 1.763, 122, 14, 60, -9)]),
        "mag_out": (260, [hit("mp7", 0.865, 18, 18, 210)]),
        "mag_in": (310, [hit("mp7", 3.530, 70, 66, 140), hit("mp7", 3.708, 190, 8, 90, -6)]),
        "dry_fire": (120, [hit("mp7", 2.700, 10, 12, 80)]),
        "reload_cancel": (140, [hit("mp7", 1.445, 28, 10, 80)]),
        "slide_release": (403, [hit("mp7", 1.761, 6, 6, 70, -3), hit("mp7", 1.882, 190, 50, 160)]),
    }),
    # Forged receiver, wooden-rifle weight: the magazine hooks at the front, then locks.
    "m14_": dict(body=(330, 6, 1.0), hi=7600, cues={
        "reload_start": (200, [hit("rifle", 0.154, 24, 12, 70), hit("rifle", 0.497, 84, 8, 60, -6)]),
        "mag_out": (270, [hit("rifle", 0.281, 60, 66, 160)]),
        "mag_in": (320, [hit("rifle", 1.061, 14, 20, 60, -5), hit("rifle", 1.226, 84, 40, 48)]),
        "dry_fire": (150, [hit("r870", 7.452, 8, 6, 120, 0, 0.79)]),
        "reload_cancel": (140, [hit("rifle", 1.168, 28, 18, 44, 0, 0.9)]),
        "slide_release": (290, [hit("rifle", 1.226, 6, 6, 26, -5), hit("rifle", 1.282, 36, 14, 230)]),
    }),
    # Kalashnikov: loose stamped steel, a big magazine rocked back until it bites.
    "saiga_": dict(body=(760, 5, 0.9), hi=8800, cues={
        "reload_start": (190, [hit("receiver", 0.830, 24, 14, 70, 0, 0.86)]),
        "mag_out": (270, [hit("receiver", 0.073, 16, 16, 200, 0, 0.84)]),
        "mag_in": (330, [hit("receiver", 0.852, 14, 26, 40, -5, 0.86), hit("receiver", 0.919, 75, 40, 170, 0, 0.86)]),
        "dry_fire": (150, [hit("break", 2.560, 8, 8, 110, 0, 0.72)]),
        "reload_cancel": (140, [hit("receiver", 0.791, 30, 20, 34, 0, 0.86)]),
        "slide_release": (290, [hit("receiver", 1.556, 8, 12, 50, -3, 0.86), hit("receiver", 1.730, 56, 18, 170, 0, 0.86)]),
    }),
    # Belt gun: a cover, a box of loose links, a charging handle like a door bolt.
    "mg42_": dict(body=(230, 7, 0.9), hi=9000, cues={
        "reload_start": (210, [hit("belt", 1.437, 24, 20, 60), hit("belt", 1.326, 116, 16, 60, -6)]),
        "mag_out": (300, [hit("belt", 1.605, 50, 60, 200, 0, 0.9)]),
        "mag_in": (400, [hit("belt", 2.912, 14, 20, 140), hit("belt", 3.741, 150, 40, 210, -5)]),
        "dry_fire": (170, [hit("belt", 5.076, 10, 10, 50, 0, 0.72), hit("belt", 5.142, 96, 8, 50, -9, 0.72)]),
        "reload_cancel": (150, [hit("belt", 2.144, 30, 12, 60)]),
        "slide_release": (360, [hit("belt", 1.605, 8, 14, 80, -4), hit("belt", 6.250, 126, 40, 200)]),
    }),
    # Alloy and polymer battle rifle: tight, damped, one clean stop.
    "fenrir_": dict(body=(900, 5, 1.3), hi=7200, trim=2, cues={
        "reload_start": (200, [hit("carbine", 0.143, 24, 30, 70, 0, 1.1)]),
        "mag_out": (287, [hit("carbine", 0.205, 20, 60, 130), hit("carbine", 0.803, 112, 10, 60, -8)]),
        "mag_in": (338, [hit("carbine", 0.952, 26, 20, 60, -8), hit("carbine", 1.294, 93, 20, 220)]),
        "dry_fire": (120, [hit("carbine", 1.013, 8, 8, 70)]),
        "reload_cancel": (140, [hit("carbine", 0.692, 34, 14, 60)]),
    }),
    # A .50: steel you lift with both hands. Slowed down until the parts weigh something.
    "kestrel_": dict(body=(190, 8, 0.9), hi=6000, trim=2, cues={
        "reload_start": (260, [hit("tube", 7.111, 30, 20, 100, 0, 0.7)]),
        "mag_out": (440, [hit("tube", 3.682, 60, 30, 150, 0, 0.72), hit("tube", 3.845, 286, 20, 120, -7, 0.72)]),
        "mag_in": (493, [hit("tube", 5.441, 16, 20, 60, -9, 0.7), hit("tube", 6.580, 110, 40, 200, 0, 0.7)]),
        "dry_fire": (240, [hit("tube", 7.519, 14, 14, 130, 0, 0.62)]),
        "reload_cancel": (160, [hit("tube", 3.209, 24, 14, 80, 0, 0.77)]),
        "slide_release": (435, [hit("pump", 4.783, 20, 24, 90, -4, 0.7), hit("pump", 4.983, 190, 40, 170, 0, 0.7)]),
    }),
}


def take(reel, at, _lands, before, after, _db, speed):
    folder, name = REELS[reel]
    raw = g.load(SRC / folder, name, 1)
    start = max(0, round((at - before / 1000) * g.SR))
    x = raw[start:round((at + after / 1000) * g.SR)]
    x = g.fade(x, min(0.004, before / 3000), min(0.05, after / 2200))
    return g.normalize(g.highpass(g.pitch(x, 1 / speed), 70), 0)


def body_up(x, crest):
    """Bring what follows a click's first spike up until the cue's peak is `crest`
    dB over its first 120 ms. One bare click is all spike; on a phone it is gone."""
    x = g.normalize(x, 0)
    for _ in range(12):
        if -g.rms_db(x[:samples(120)]) <= crest:
            break
        x = g.normalize(np.tanh(x * 1.35), 0)
    return x


def action(out, prefix):
    Path(out).mkdir(parents=True, exist_ok=True)
    gun = GUNS[prefix]
    for cue, (duration, hits) in gun["cues"].items():
        x = mix(duration, *((max(0, h[2] - h[3] / h[6]), h[5], take(*h)) for h in hits))
        x = g.lowpass(g.peaking(x, *gun["body"]), gun["hi"])
        peak, level = LEVELS[cue]
        trim = gun.get("trim", 0)
        x = body_up(x, peak - level + 3.5)
        save(out, f"{prefix}{cue}_1", x, min(-2, peak + trim), level + trim)


def shared(out):
    Path(out).mkdir(parents=True, exist_ok=True)
    # Keep the draw catch at 153 ms and the holster's retention click at 178 ms.
    takes = ((756, 4181, 48, 1.03), (2245, 5960, 5, 0.95), (2258, 4176, 55, 1.14))
    for i, (lift, seat, offset, speed) in enumerate(takes):
        cloth = reel("scrape", (3844, 5256, 1819)[i], 246, speed=1.23, lo=270)
        draw = reel("carry", lift, 265, speed=speed)
        lock = reel("carry", seat, 280, speed=speed)
        save(out, f"draw_{i+1}", mix(314, (0, -7, cloth), (5, -2, draw),
                                     (153, -3, reel("movement", (748, 1747, 2248)[i], 130, speed=0.76))), -8, -26)
        save(out, f"holster_{i+1}", mix(322, (0, -5, cloth), (offset, 0, lock),
                                        (160, -4, reel("boots", (2248, 1498, 748)[i], 150, speed=0.85))), -9, -27)

    # Enemy cues keep the existing latch, seat and rack timing.
    reload = mix(2200, (296, -4, cut(1.876, 240)), (343, -6, cut(2.764, 270)),
                 (1295, 0, cut(28.344, 226, speed=0.81)), (1895, -4, cut(47.759, 142)),
                 (2015, -3, cut(47.914, 174, speed=0.84)))
    save(out, "enemy_reload_1", reload, -6, -25, window=2200)


def write_all(out):
    shared(out)
    for prefix in GUNS:
        action(out, prefix)


if __name__ == "__main__":
    write_all(sys.argv[1] if len(sys.argv) > 1 else "assets/audio/sfx")
