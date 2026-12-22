#!/usr/bin/env python3
"""Boots, suit fittings and landings. CC0 Foley sources in CREDITS.md.

Usage: python3 raw_assets/audio/build_footstep_sfx.py [out_dir]
"""
import sys
from pathlib import Path

import numpy as np

import _real_gun as g
from _foley import cut, impact, mix, save, scatter
from build_impact_sfx import bubble, hiss, scattered, struck


def write_all(out):
    Path(out).mkdir(parents=True, exist_ok=True)
    for i, roll in enumerate((51, 69, 58, 75)):
        # Keep a common tread across all four surfaces. The contact starts
        # immediately. The quieter toe and scuff roll through afterwards.
        heel = cut(f"footstep_concrete_00{i}", 136, speed=0.88, hi=3500)
        toe = impact("generic_light", i % 3, 104, speed=0.77, hi=2400)
        grit = scatter(i, 194, speed=1.04, lo=450, hi=6700)
        sand = scatter(i, 254, speed=0.80, lo=180, hi=5800)
        wood = cut(f"wood{6 + i % 3}", 236, speed=0.96, lo=78)
        plank = impact("plank_medium", i, 209, speed=0.90)
        # Damped deck flex only. Long metallic rings mask enemy fire.
        deck = impact("metal_heavy", i, 138, speed=0.75, lo=100, hi=2400)
        plate = impact("plate_light", i, 114, speed=0.69, lo=270, hi=3150)
        earth = impact("soft_medium", i % 3, 132, speed=0.90)
        bed = cut("gravel1", 144, start=80 * i, speed=0.95, lo=350, hi=4800)
        concrete = mix(245, (0, 0, heel), (4, -10, grit), (roll, -7, toe), (roll, -14, bed))
        metal = mix(237, (0, -3, heel), (1, 0, deck), (13, -3, plate), (roll, -9, toe), (8, -13, grit))
        boards = mix(267, (0, -5, heel), (1, -2, wood), (6, 0, plank), (roll, -9, grit), (8, -8, toe))
        dirt = mix(309, (0, -6, heel), (2, -6, earth), (0, -4, sand), (roll, -4, bed), (roll, -9, toe))
        for surface, x in (("concrete", concrete), ("metal", metal), ("wood", boards), ("dirt", dirt)):
            save(out, f"step_{surface}_{i+1}", x, -4, -18.8)

        # A hotel floor: a hard sole on marble clicks, and nothing gives.
        rng = np.random.default_rng(80 + i)
        sole = cut(f"footstep_concrete_00{i}", 60, speed=1.0, lo=700)
        click = struck(impact("plate_light", i, 16, speed=1.2, lo=900), [(1950, 9, 1), (3300, 7, .8), (5100, 5, .5)], 80)
        marble = mix(200, (0, 0, heel), (0, -1, sole), (0, -5, click), (roll, -5, toe), (roll, -10, click))
        save(out, f"step_tile_{i+1}", marble, -4, -18.8)
        # Ankle deep in a paddy: the boot slaps in, the hole closes, mud lets go.
        suck = g.peaking(cut("mud1", 150, start=30 * i, speed=0.92, lo=350, hi=3200), 900, 5, 1.2)
        drops = scattered(rng, 360, 11, 120, 220, lambda: bubble(rng.uniform(900, 2600), 0.8, rng.uniform(4, 9)), -9, 9)
        paddy = mix(380, (0, -2, hiss(rng, 150, 600, 3800, 3, 30)), (0, -8, heel), (22, -3, bubble(430 + 40 * i, 1.0, 26)),
                    (roll + 30, -4, suck), (0, 0, drops))
        save(out, f"step_water_{i+1}", paddy, -4, -18.8)

    for i, (strap, buckle) in enumerate(((19.411, 73.756), (25.577, 75.585), (43.079, 77.336))):
        # Only mixed in during faster strides. Offset the sling from the boot.
        kit = mix(229, (8, -4, cut(strap, 173, speed=0.61, hi=4100)),
                  (45 + 8 * i, 0, cut(buckle, 94, speed=0.64, hi=5600)),
                  (13, -9, scatter(i, 167, speed=0.74, hi=2500)))
        save(out, f"step_gear_{i+1}", kit, -8, -24)
    for i, latch in enumerate((43.749, 49.404)):
        # A second boot follows the surface sound already played by Player.
        land = mix(356, (15, 0, impact("punch_heavy", i, 280, speed=0.82)),
                   (27, -1, impact("plank_medium", i, 172, speed=0.72)),
                   (43, -3, cut(latch, 198, speed=0.64, hi=3800)),
                   (58, -10, scatter(i, 255, speed=0.82)))
        save(out, f"step_land_{i+1}", land, -3, -16.5)


if __name__ == "__main__":
    write_all(sys.argv[1] if len(sys.argv) > 1 else "assets/audio/sfx")
