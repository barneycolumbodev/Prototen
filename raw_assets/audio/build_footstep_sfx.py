#!/usr/bin/env python3
"""Boots, suit fittings and landings from the Sound reels in sound/.

Usage: python3 raw_assets/audio/build_footstep_sfx.py [out_dir]
"""
import sys
from pathlib import Path

import _real_gun as g
from _foley import mix, reel, save


def write_all(out):
    Path(out).mkdir(parents=True, exist_ok=True)
    # Four separate heel strikes per floor. Keep the short surface tails
    # distinct at a sprint, even above a phone speaker's bass cutoff.
    for i, roll in enumerate((38, 52, 46, 59)):
        speed = (1.0, 0.94, 1.06, 0.98)[i]

        def step(surface, duration, heel, *layers):
            boot = reel("boots", heel, duration, speed=(1.02, 0.96, 1.08, 0.94)[i], lo=85)
            x = mix(duration, (0, 0, boot), *layers)
            save(out, f"step_{surface}_{i+1}", x, -4, -18.8)

        scuff = reel("texture", (12669, 14224, 12874, 14420)[i], 138, speed=0.68, lo=600)
        step("concrete", 245, (0, 749, 1497, 2247)[i], (roll, -15, scuff))

        # The steel deck flexes once. Keep the plate rattle short.
        plate = reel("hardware", (6774, 9554, 9560, 6772)[i], 204, speed=0.54 * speed, lo=370, hi=3100)
        step("metal", 237, (3061, 3772, 4561, 5295)[i], (4, -10, plate), (roll, -19, g.lowpass(plate, 1800)))

        wood = reel("texture", (9370, 10287, 9410, 10354)[i], 145, speed=0.71 * speed, lo=370)
        flex = reel("hinges", (703, 2068, 886, 2172)[i], 168, speed=1.33, lo=360)
        step("wood", 267, (6030, 6760, 7500, 8250)[i], (6, -5, wood), (roll, -14, flex))

        grit = reel("texture", (367, 1360, 2316, 1340)[i], 276, speed=0.73 * speed, lo=240, hi=4500)
        step("dirt", 309, (8996, 9756, 10481, 11265)[i], (1, -5, grit))

        edge = reel("boots", (1500, 2250, 752, 3)[i], 100, speed=1.18, lo=1350)
        step("tile", 200, (11996, 12746, 13496, 14246)[i], (1, -5, edge), (roll, -9, g.highpass(edge, 2600)))

        splash = reel("water", (641, 1158, 1737, 2277)[i], 380, speed=1.07, lo=200)
        step("water", 380, (14995, 15746, 16496, 17246)[i], (1, 2, splash))

    for i, (at, strap) in enumerate(((242, 5270), (1244, 3890), (2245, 9090))):
        kit = mix(229, (5, -4, reel("scrape", strap, 214, speed=1.25, lo=230)),
                  (35 + 8 * i, 0, reel("movement", at, 125, speed=0.72, lo=250, hi=6800)))
        save(out, f"step_gear_{i+1}", kit, -8, -24)

    # The player already triggers the surface sound on landing. Delay the
    # second foot and the load on the harness by a few milliseconds.
    for i, at in enumerate((2998, 3747)):
        land = mix(356, (21, 0, reel("movement", at, 235, speed=(0.94, 1.12)[i], lo=85)),
                   (44, -4, reel("scrape", (3900, 5304)[i], 270, speed=1.12)),
                   (88, -9, reel("movement", (1740, 2746)[i], 145, speed=0.66, hi=5500)))
        save(out, f"step_land_{i+1}", land, -3, -16.5)


if __name__ == "__main__":
    write_all(sys.argv[1] if len(sys.argv) > 1 else "assets/audio/sfx")
