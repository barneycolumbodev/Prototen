#!/usr/bin/env python3
"""Trace the FN Five-seveN's side outlines from a photo (owner, 2026-12-03; design §4.1).

Reference: "FN Five Seven.jpg", U.S. Bureau of Alcohol, Tobacco, Firearms and
Explosives, public domain (Wikimedia Commons), the 1920 x 960 thumbnail. A
Five-seveN (FNH USA, Fredericksburg VA: the USG/IOM pattern with the adjustable
rear sight, the ambidextrous safety over the trigger and the four-slot rail),
right side, muzzle right, on white. Level: the slide top is on row 128-130 along
the whole gun.

Scale 5.32 px/mm: the frame's heel (x 407) to the muzzle (x 1511) is FN's 208 mm,
and the 122 mm barrel then ends at the ejection port's rear wall (x 870), where the
breech face is. Every region below was read off gridded, zoomed crops of the photo
(raw_assets/_lib/phototrace.py); the outline of each part is the photo's own
silhouette inside its region. Output: outline.json (photo pixels), which build.py
turns into millimetres.

Run (the photo is not committed; source in CREDITS.md):
  python3 raw_assets/weapons/pistol_57/trace.py --photo "FN_Five_Seven.jpg" --debug /tmp/fn57_trace.png
"""
import argparse
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "..", "_lib"))
import phototrace as pt  # noqa: E402

PX_MM = 1104.0 / 208.0   # 5.31 px/mm (heel 407 .. muzzle 1511)


def parting(x):
    """Slide / frame parting line (a bright edge on the photo: row 239.5 at the back, 232 at the front)."""
    return 239.5 + (232.0 - 239.5) * (x - 440.0) / (1480.0 - 440.0)


# Regions (photo pixels). The slide is everything over the parting line except the sights;
# its nose wraps 4 mm down over the front of the dust cover (rows 232..256 at x 1490+).
SLIDE = [(395, parting(395)), (395, 131.5), (652, 131.5), (652, 60), (1386, 60), (1386, 127.6), (1490, 127.6),
         (1490, 60), (1530, 60), (1530, 257), (1490, 257), (1490, parting(1490))]
REAR_SIGHT = [(476, 70), (652, 70), (652, 131.5), (476, 131.5)]
FRONT_SIGHT = [(1386, 60), (1490, 60), (1490, 127.6), (1386, 127.6)]
TRIGGER = [(881, 366), (924, 366), (928, 420), (954, 466), (956, 502), (912, 494), (881, 434)]
# Magazine: the floor plate runs under the whole grip (a strip under the heel) and shows
# 8 mm tall at the front, where the frame is cut away for the fingers.
BASEPLATE = [(566, 813.5), (770, 813.5), (770, 900), (410, 900), (410, 853.5), (500, 851.5), (562, 846)]
# The trigger guard's opening, drawn along its dark inner edge: the front strap's inner face
# catches the light where it curves into the guard, and a threshold reads it as background.
GUARD_OPENING = [(845, 363.5), (1055, 363), (1070, 370), (1080, 390), (1081, 440), (1075, 460), (1060, 475),
                 (1030, 482.5), (955, 488), (880, 490.5), (832.5, 491), (820, 485), (811, 470), (809, 450),
                 (810, 420), (815, 395), (827.5, 375)]
# Light parts the threshold reads as background: the grey magazine release, the safety and
# the bright insert in the dust cover.
FILL = [
    [(740, 458), (802, 466), (814, 494), (806, 512), (740, 500)],
    [(872, 250), (980, 244), (984, 304), (872, 304)],
    [(1212, 280), (1395, 280), (1395, 313), (1212, 313)],
]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--photo", required=True)
    ap.add_argument("--debug", default="")
    ap.add_argument("--out", default=os.path.join(HERE, "outline.json"))
    a = ap.parse_args()
    rgb, alpha = pt.load(a.photo)
    sil = pt.silhouette(rgb, alpha, 60, keep_holes=0, fill=FILL)
    sil &= 1 - pt.region_mask(sil.shape, GUARD_OPENING)
    whole, holes = pt.outline(sil)
    parts = {}
    parts["slide"], _ = pt.part_outline(sil, SLIDE)
    parts["rear_sight"], _ = pt.part_outline(sil, REAR_SIGHT)
    parts["front_sight"], _ = pt.part_outline(sil, FRONT_SIGHT)
    parts["trigger"], _ = pt.part_outline(pt.silhouette(rgb, alpha, 60, keep_holes=1, fill=FILL), TRIGGER)
    parts["baseplate"], _ = pt.part_outline(sil, BASEPLATE)
    frame_region = [(380, parting(380)), (1490, parting(1490)), (1490, 257), (1540, 257), (1540, 960), (380, 960)]
    parts["frame"], _ = pt.part_outline(sil, frame_region, minus=[TRIGGER, BASEPLATE])
    guard = [[float(x), float(y)] for x, y in GUARD_OPENING]
    data = {
        "source": "FN Five Seven.jpg (U.S. ATF, public domain), Wikimedia Commons, 1920 x 960",
        "px_per_mm": PX_MM,
        "image": [int(rgb.shape[1]), int(rgb.shape[0])],
        "parting": [[395, parting(395)], [1530, parting(1530)]],
        "outline": [[round(float(x), 1), round(float(y), 1)] for x, y in whole],
        "parts": parts,
        "guard_opening": guard,
    }
    pt.write(a.out, data)
    print(f"fn57 trace: {', '.join(f'{k} {len(v)}' for k, v in parts.items())}, guard {len(guard)} -> {a.out}")
    if a.debug:
        pt.draw_debug(rgb, parts, a.debug, holes=[guard])


if __name__ == "__main__":
    main()
