#!/usr/bin/env python3
"""Three takes for each of thirteen surfaces, cut for the game's short hit cues.

The Sound reels supply the hard contacts, debris and water. Flesh keeps the
original CC0 mix. Check separation above 500 Hz with likeness.py --materials.

Usage: python3 raw_assets/audio/build_impact_sfx.py [out_dir]
"""
from pathlib import Path
import sys

import _real_gun as g
from _foley import cut, impact, mix, reel, samples, save


def write_all(out):
    Path(out).mkdir(parents=True, exist_ok=True)
    for i, speed in enumerate((1.0, 1.09, 0.92)):
        def surface(name, duration, level, *layers, peak=-3):
            save(out, f"impact_{name}_{i+1}", mix(duration, *layers), peak, level)

        # A dry punch through the wall followed by grit. On Harbour Street
        # leave the crack in front of the spray so the wall is still audible.
        crack = reel("breaks", (0, 1598, 2)[i], 228, speed=1.24 * speed, lo=125)
        grit = reel("texture", (386, 1368, 2304)[i], 205, speed=1.23, lo=1600)
        surface("concrete", 230, -21, (0, 0, crack), (8, -7, grit))
        spray = reel("water", (645, 1162, 1739)[i], 330, speed=1.31, lo=1450, hi=8200)
        surface("concrete_wet", 340, -21, (0, 0, g.lowpass(crack, 4900)), (8, -3, g.decay(spray, 0.051, 0.100)))

        plank = reel("breaks", 3198 + 1600 * i, 160, speed=1.34 * speed, hi=5100)
        wood = reel("boots", (6032, 6764, 7503)[i], 118, speed=1.31, lo=170)
        split = reel("texture", (9404, 10398, 9374)[i], 110, speed=1.09 * speed, lo=410)
        surface("wood", 160, -20, (0, -1, plank), (0, -2, wood), (1, -4, split))

        # Short paper tear against a dull impact vs. a longer spray of soil.
        tear = reel("texture", (3799, 5465, 7282)[i], 141, speed=1.2, lo=480, hi=6800)
        surface("drywall", 150, -23, (0, 0, tear), (0, -4, g.lowpass(crack, 2200)))
        clods = reel("texture", (429, 1372, 2338)[i], 315, speed=0.49 * speed, lo=180, hi=1900)
        puff = reel("scrape", (7363, 9137, 5299)[i], 160, speed=1.2, hi=1900)
        surface("dirt", 330, -21, (0, 0, puff), (14, -7, clods))

        # Flesh: the thwack, then 20 ms later the wet part.
        slap = g.peaking(impact("punch_heavy", i, 90, speed=1.35, lo=120, hi=3200), 720, 6, 1.0)
        wet = g.peaking(cut("mud1", 110, speed=1.10 + 0.11 * i, lo=620, hi=3600), 1450, 8, 1.4)
        surface("flesh", 190, -19, (0, 0, slap), (0, -9, impact("wood_light", i, 40, speed=1.5, lo=700, hi=4000)),
                (21, 0, wet), (74, -8, wet[:samples(60)]))

        # Ceramic chips skitter briefly. A window leaves a longer, brighter
        # trail of individual shards after the first break.
        chips = reel("breaks", 4798 + 1600 * i, 340, speed=1.62 * speed, lo=1600)
        tick = reel("steel", (10136, 11742, 121)[i], 76, speed=1.22 * speed)
        surface("tile", 340, -22, (0, 0, chips), (0, -4, tick))
        glass = reel("breaks", 9595 + 1600 * i, 650, speed=0.95, lo=600)
        shards = reel("breaks", (11317, 12921, 9702)[i], 538, speed=0.83 * speed, lo=3200)
        surface("glass", 650, -17, (0, 0, glass), (43, -4, shards), peak=-2)

        plate = reel("hardware", (6775, 9558, 6778)[i], 340, speed=0.74 * speed, lo=140)
        panel = reel("hardware", 5119, 308, speed=1.43 * speed, lo=120)
        surface("metal", 340, -21, (0, 0, plate), (1, -3, panel))
        tin = reel("steel", (10141, 11748, 10141)[i], 150, speed=1.1 * speed, lo=1400)
        surface("can", 150, -23, (0, 0, g.squash(tin, 4)), (9, -9, tick))

        # The first hit makes the target sing. Sfx selects the muted version
        # for subsequent hits on the same plate while it's still ringing.
        ring = reel("steel", (4471, 6802, 4472)[i], 1600, speed=0.51 * speed, lo=400)
        strike = reel("steel", (4291, 6601, 4292)[i], 112, speed=0.39 * speed, lo=340)
        bell = g.squash(mix(1600, (0, -4, ring), (0, 0, strike), (2, -7, plate)), 7)
        surface("steel_ring", 1600, -15, (0, 0, bell), peak=-2)
        damped = g.decay(bell[:samples(300)], 0.021, 0.039)
        surface("steel", 300, -18, (0, 0, damped), peak=-2)

        plunge = reel("water", (4838, 6981, 2282)[i], 440, speed=1.01 * speed, lo=290, hi=7400)
        splash = reel("water", (1740, 648, 1160)[i], 334, speed=1.15, lo=240)
        surface("water", 440, -20, (0, 0, plunge), (8, -4, splash))


if __name__ == "__main__":
    write_all(sys.argv[1] if len(sys.argv) > 1 else "assets/audio/sfx")
