#!/usr/bin/env python3
"""Build the common pistol and long-gun Foley without touching any reports.

Each gun gets a designed mix of the same physical mechanisms.
The live latch, magazine, slide and safety are cuts from the CC0 S&W Shield
handling reel by e9118586020. See CREDITS.md for sources. Cue offsets follow
the old reload beats in the individual weapon generators.

Usage: python3 raw_assets/audio/build_handling_sfx.py [out_dir]
"""
from pathlib import Path
import sys

from _foley import cut, impact, mix, save, scatter


# Release, magazine moving, seating, trigger, playback speed, seat delay,
# empty reload's bolt return delay. Times in seconds in source, ms in mix.
ACTIONS = {
    "":      (1.876, 2.764, 28.344, 60.056, 1.00, 90, None),
    "mp5_":  (0.748, 5.991, 31.583, 62.033, 0.89, 70, 22),
    "aug_":  (8.232, 9.410, 35.281, 62.972, 0.91, 70, 190),
    "m14_":  (10.609, 11.876, 40.735, 63.623, 0.77, 80, 30),
    "saiga_": (14.356, 16.456, 44.423, 64.831, 0.70, 75, 50),
    "mg42_": (19.576, 20.428, 22.675, 60.824, 0.60, 0, 120),
}


def action(out, prefix):
    Path(out).mkdir(parents=True, exist_ok=True)
    release, extract, seat, trigger, speed, delay, return_ms = ACTIONS[prefix]
    latch = cut(release, 133, speed=speed, hi=7950)
    scrape = cut(19.411, 182, speed=speed, hi=4100)
    slide = cut(extract, 186, speed=speed)
    stop = cut(seat, 188, speed=speed)
    reset = cut(75.918, 106, speed=speed)
    hollow = impact("generic_light", 2, 131, speed=speed)
    knock = impact("metal_heavy", 1, 142, speed=speed, lo=130)
    # The AUG's polymer box seats with a hollow tap. The Saiga has the
    # secondary click as its heavy magazine rocks clear of the catch.
    moving = [(0, 0, latch), (27, -4, scrape), (41, -2, slide)]
    locking = [(0, -6, scrape), (delay, 0, stop), (delay+1, -3, hollow if prefix == "aug_" else knock)]
    if prefix == "aug_":
        moving += [(17, -3, hollow), (45, -8, reset), (78, -9, reset)]
        locking.append((delay+32, -8, reset))
    elif prefix == "saiga_":
        moving.append((120, -6, reset))
        locking.append((delay+13, -6, latch))
    elif prefix == "mg42_":
        # Box strikes the receiver before a short cascade of loose links.
        moving.append((13, -3, knock))
        for i, peak in enumerate((73.650, 73.756, 75.586, 77.185, 77.336, 77.447)):
            locking.append((104 + i*28, -5 - i, cut(peak, 81, speed=0.83)))
    save(out, prefix+"reload_start_1", mix(191, (0, -2, scrape), (22, 0, latch)), -11, -27)
    save(out, prefix+"mag_out_1", mix(247, *moving), -5, -22)
    save(out, prefix+"mag_in_1", mix(360 if prefix == "mg42_" else 291, *locking), -3, -20)
    save(out, prefix+"dry_fire_1", mix(111, (0, 0, cut(trigger, 104, speed=speed)),
                                       (1, -7, hollow)), -8, -26)
    save(out, prefix+"reload_cancel_1", mix(126, (0, -4, scrape), (26, 0, reset)), -12, -28)
    if return_ms is None:
        return  # The Five-seveN has its own recorded slide release.
    pull = cut(49.404, 148, speed=speed)
    slam = cut(49.567, 190, speed=speed)
    if prefix == "mp5_":
        pull = impact("punch_medium", 2, 117, speed=1.41, start=16)
    if prefix == "mg42_":
        pull = mix(156, (0, 0, knock), (1, -3, stop))
    bolt = mix(return_ms + 213, (0, -3, pull), (return_ms, 0, slam), (return_ms+3, -4, knock))
    save(out, prefix+"slide_release_1", bolt, -3, -20)


def shared(out):
    Path(out).mkdir(parents=True, exist_ok=True)
    for i, (lift, release) in enumerate(((21.414, 27.327), (24.266, 27.438), (25.577, 26.663))):
        buckle = cut(lift, 158, speed=0.77, hi=5500)
        latch = cut(release, 151, speed=0.89, hi=6300)
        grip = impact("generic_light", i, 133, speed=0.84)
        cloth = scatter(i, 246, speed=0.73, lo=350, hi=2250, attack=24)
        save(out, f"draw_{i+1}", mix(314, (0, -4, buckle), (1, -6, cloth), (153, 0, latch),
                                     (155, -4, grip)), -8, -26)
        save(out, f"holster_{i+1}", mix(322, (0, -5, latch), (4, -6, cloth), (168, 0, grip),
                                        (178, -4, buckle)), -9, -27)

    # Enemy cues keep the existing latch, seat and rack timing.
    reload = mix(2200, (296, -4, cut(1.876, 240)), (343, -6, cut(2.764, 270)),
                 (1295, 0, cut(28.344, 226, speed=0.81)), (1895, -4, cut(47.759, 142)),
                 (2015, -3, cut(47.914, 174, speed=0.84)))
    save(out, "enemy_reload_1", reload, -6, -25, window=2200)


def write_all(out):
    shared(out)
    for prefix in ACTIONS:
        action(out, prefix)


if __name__ == "__main__":
    write_all(sys.argv[1] if len(sys.argv) > 1 else "assets/audio/sfx")
