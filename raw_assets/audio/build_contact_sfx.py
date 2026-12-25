#!/usr/bin/env python3
"""Falls, slides and vaults from original Sound movement and cloth recordings.

Usage: python3 raw_assets/audio/build_contact_sfx.py [out_dir]
"""
from pathlib import Path
import sys

from _foley import mix, reel, save


def write_all(out):
    Path(out).mkdir(parents=True, exist_ok=True)
    # Only takes 1-3 here. Takes 4-6 come from the voice session.
    for i, (at, speed, cloth, buckle) in enumerate(((12000, 1.03, 5270, 744),
                                                   (14000, 0.92, 3882, 1497),
                                                   (12024, 1.15, 222, 2001))):
        fall = mix(425, (0, -3, reel("scrape", cloth, 345, speed=speed)),
                   (0, 0, reel("movement", at, 425, speed=speed, lo=75)),
                   (112 + 35 * i, -9, reel("movement", buckle, 165, speed=0.57, hi=5400)))
        save(out, f"body_fall_{i+1}", fall, -4, -18)

    for i, at in enumerate((219, 1814)):
        slide = mix(675, (0, -4, reel("movement", 6000 + i * 3000, 650, speed=(1.08, 0.91)[i], lo=125)),
                    (4, 0, reel("scrape", at, 665, speed=(0.91, 1.07)[i])),
                    (56, -9, reel("texture", (356, 1343)[i], 483, speed=0.66, hi=6000)))
        save(out, f"slide_{i+1}", slide, -6, -22)
        # Hand plants on the lip, sleeve drags past, trailing boot clears.
        vault = mix(493, (0, 0, reel("scrape", (7354, 9132)[i], 185)),
                    (45, -6, reel("scrape", (3835, 5266)[i], 388, speed=1.13)),
                    (307, -4, reel("boots", (1497, 2247)[i], 181, speed=1.08)))
        save(out, f"mantle_{i+1}", vault, -6, -21)


if __name__ == "__main__":
    write_all(sys.argv[1] if len(sys.argv) > 1 else "assets/audio/sfx")
