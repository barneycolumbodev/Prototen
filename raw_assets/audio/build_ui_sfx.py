#!/usr/bin/env python3
"""Physical controls and hit confirmation. CC0 source details in CREDITS.md.

Usage: python3 raw_assets/audio/build_ui_sfx.py [out_dir]
"""
import sys
from pathlib import Path

from _foley import cut, impact, mix, save


def write_all(out):
    Path(out).mkdir(parents=True, exist_ok=True)
    # Short switch detents from the S&W handling reel. A rising click for
    # commit, lower double return for dismissal. No continuous pitched tone.
    for i, peak in enumerate((73.756, 75.585, 77.336)):
        tick = mix(64, (0, 0, cut(peak, 61, speed=0.81, hi=5900)),
                   (2, -6, impact("generic_light", i, 52, speed=1.27, lo=360)))
        save(out, f"wheel_tick_{i+1}", tick, -11, -29)
    latch = cut(27.327, 107, speed=0.73, hi=7200)
    seat = cut(44.423, 131, speed=0.79, hi=6100)
    plate = impact("plate_light", 2, 127, speed=0.67, lo=200, hi=2900)
    save(out, "menu_accept_1", mix(184, (0, -3, latch), (4, -3, plate),
                                   (48, 0, cut(73.957, 117, speed=1.07))), -8, -23)
    save(out, "menu_back_1", mix(176, (0, -4, cut(75.713, 76)), (38, 0, seat),
                                 (40, -2, impact("generic_light", 0, 126, speed=0.72))), -9, -24)
    save(out, "wheel_open_1", mix(283, (0, 0, latch), (15, -4, plate),
                                  (3, -4, impact("punch_medium", 1, 266, speed=0.68)),
                                  (53, -6, cut(24.266, 207, speed=0.69))), -8, -22)
    # Each result has its own envelope: compact snap, armor's two stops,
    # a bright fracture, and a heavier locking bolt with a delayed catch.
    for i, peak in enumerate((54.971, 55.973, 65.033)):
        snap = cut(peak, 84, speed=0.92, lo=630, hi=9300)
        edge = impact("wood_light", i, 56, speed=1.42, lo=480)
        save(out, f"hit_marker_{i+1}", mix(87, (0, 0, snap), (4, -2, edge)), -8, -25)
    save(out, "armor_hit_1", mix(176, (0, 0, seat), (0, -4, plate),
                                 (46, -3, cut(50.920, 113, speed=0.82))), -7, -22)
    save(out, "headshot_1", mix(200, (0, -2, cut(60.983, 155, speed=1.09)),
                                (6, -2, impact("plate_light", 0, 111, speed=1.25)),
                                (16, 0, impact("metal_light", 1, 155, speed=0.86))), -5, -19)
    save(out, "kill_1", mix(289, (0, 0, cut(47.914, 192, speed=0.69)),
                            (2, -2, impact("punch_medium", 0, 257, speed=0.88)),
                            (63, -2, cut(31.583, 159, speed=0.73, hi=5900)),
                            (66, -5, plate)), -5, -18)


if __name__ == "__main__":
    write_all(sys.argv[1] if len(sys.argv) > 1 else "assets/audio/sfx")
