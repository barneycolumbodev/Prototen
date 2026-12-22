#!/usr/bin/env python3
"""Falls, slides and vaults from CC0 Foley (CREDITS.md). Rounds landing: build_impact_sfx.py.

Usage: python3 raw_assets/audio/build_contact_sfx.py [out_dir]
"""
from pathlib import Path
import sys

from _foley import cut, impact, mix, save, scatter


def write_all(out):
    Path(out).mkdir(parents=True, exist_ok=True)
    for i in range(3):
        splinter = impact("wood_light", i, 85, speed=1.22)
        plank = impact("plank_medium", i, 158, speed=1.26, lo=128)
        gravel = cut("gravel1", 184, start=135 * i, speed=1.21, lo=350)
        grit = scatter(i, 205, speed=1.26)
        thud = impact("punch_medium", i, 161, speed=1.46, lo=109, hi=4600)

        # Limb contact, body mass, then loose kit. Keep each useful on its
        # own, including slow-motion throws and armor collisions.
        heavy = impact("punch_heavy", i, 295, speed=0.96, lo=76)
        buckle = cut((25.577, 24.266, 21.414)[i], 213, speed=0.66, hi=4200)
        fall = mix(425, (0, -6, splinter), (0, 0, heavy), (10, -4, grit),
                   (45, -2, thud), (97, -8, buckle), (112, -9, gravel))
        save(out, f"body_fall_{i+1}", fall, -4, -18)
        if i < 2:
            scrape = cut("gravel1", 583, start=60 * i, speed=0.85, lo=120, hi=4500)
            slide = mix(675, (0, -2, thud), (0, -3, grit), (43, 0, scrape),
                        (111, -8, buckle), (222, -4, scatter(i+2, 355, speed=0.71, hi=3600)))
            save(out, f"slide_{i+1}", slide, -6, -22)
            vault = mix(493, (0, 0, thud), (15, -5, gravel), (73, -6, buckle),
                        (308, -3, plank), (318, -7, grit))
            save(out, f"mantle_{i+1}", vault, -6, -21)


if __name__ == "__main__":
    write_all(sys.argv[1] if len(sys.argv) > 1 else "assets/audio/sfx")
