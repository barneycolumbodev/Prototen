#!/usr/bin/env python3
"""Short material impacts, landings and movement from CC0 Foley (CREDITS.md).

Usage: python3 raw_assets/audio/build_contact_sfx.py [out_dir]
"""
from pathlib import Path
import sys

from _foley import cut, impact, mix, save, scatter


def write_all(out):
    Path(out).mkdir(parents=True, exist_ok=True)
    for i, transient in enumerate((49.567, 51.108, 47.914)):
        # A common broadband transient under the different materials leaves
        # the front of the round intact while debris travels on behind it.
        crack = cut(transient, 54, speed=1.12, lo=600, hi=10300)
        splinter = impact("wood_light", i, 85, speed=1.22)
        plank = impact("plank_medium", i, 158, speed=1.26, lo=128)
        gravel = cut("gravel1", 184, start=135 * i, speed=1.21, lo=350)
        grit = scatter(i, 205, speed=1.26)
        glass = impact("glass_light", i, 152, speed=1.36, lo=710)
        shard = impact("metal_light", i, 127, speed=1.37, lo=1430)
        sheet = impact("tin_medium", i, 121, speed=0.90, lo=180)
        flex = impact("plate_heavy", i, 205, speed=1.03, lo=130, hi=4800)
        plate = impact("metal_heavy", i, 141, speed=0.93, lo=130)
        thud = impact("punch_medium", i, 161, speed=1.46, lo=109, hi=4600)
        wet = cut("mud1", 124, speed=1.15 + 0.11 * i, lo=330, hi=4750)
        leaves = cut(f"leaves{1 + i % 2}", 168, speed=1.06, lo=730, hi=6800)

        def surface(name, duration, level, *layers):
            save(out, f"impact_{name}_{i+1}", mix(duration, *layers), -3, level)

        surface("concrete", 225, -21, (0, 0, crack), (1, -2, splinter), (5, -6, gravel), (19, -10, grit))
        surface("wood", 210, -20, (0, -4, crack), (1, 0, plank), (2, -1, splinter), (8, -9, leaves))
        surface("drywall", 202, -22, (0, -3, crack), (1, 0, splinter), (4, -5, leaves), (9, -8, grit))
        surface("dirt", 223, -22, (0, -6, crack), (0, 0, thud), (2, -5, grit), (6, -8, gravel))
        surface("flesh", 171, -19, (0, -4, splinter), (0, 0, thud), (6, -3, wet), (4, -6, crack))
        surface("can", 145, -23, (0, 0, sheet), (0, -3, crack), (13, -10, plate))
        surface("metal", 240, -22, (0, 0, crack), (2, -1, plate), (5, -3, flex), (25, -9, sheet))
        # Keep a recognizable ring for range plates and successful deflections.
        # The previous 1.6 s resonator masked multiple following shots.
        surface("steel", 358, -19, (0, -3, crack), (2, 0, flex), (4, -2, plate),
                (3, -6, impact("metal_light", i, 331, speed=0.72)))
        surface("glass", 414, -22, (0, 0, crack), (2, -3, glass), (8, -5, leaves),
                (14, -5, shard), (51, -8, glass), (93, -10, leaves), (152, -12, shard), (241, -18, glass))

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
