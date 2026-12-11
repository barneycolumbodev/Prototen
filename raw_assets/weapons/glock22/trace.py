#!/usr/bin/env python3
"""Trace the Glock's side outlines from photos (owner, 2026-12-03; design §4.5a).

Reference: "GLOCK 17 Gen 4 Pistol MOD 45160305.jpg" (Steve Dock, UK Ministry of
Defence, Open Government Licence v1.0, Wikimedia Commons), the 1920 x 1522 thumbnail:
a Gen 4 Glock 17, left side (muzzle left), on white, level (the slide top is on row
296-298 from end to end). The Glock 22 is the same pistol in .40: the same frame and,
outside, the same slide (186.5 mm), so its outlines are the G22's. The right side
(the ejection port, the extractor) is read from "Glock 17 MOD 45154998 (Transparent).png"
(Andrew Linnett, UK MOD, OGL v1.0), scaled by the slide's length.

Scale 7.53 px/mm: the slide spans 1,404 px (x 171 to 1575), Glock's 186.5 mm. It gives
201 mm from the muzzle to the heel of the backstrap (Glock: 202) and 140 mm from the rear
sight to the floor plate (Glock: 139), so the camera is square on.

Every region below was read off gridded, zoomed crops (raw_assets/_lib/phototrace.py); a
part's outline is the photo's own silhouette inside its region. Output: outline.json
(photo pixels), which build.py turns into millimetres.

Run (the photos are not committed; sources in CREDITS.md):
  python3 raw_assets/weapons/glock22/trace.py --photo "GLOCK_17_Gen_4_Pistol_MOD_45160305.jpg" \\
      --debug /tmp/glock_trace.png
"""
import argparse
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "..", "_lib"))
import phototrace as pt  # noqa: E402

SLIDE_FRONT, SLIDE_REAR = 171.0, 1575.0
PX_MM = (SLIDE_REAR - SLIDE_FRONT) / 186.5
PARTING = 451.5          # the slide's lower edge (452.6 at the back, 450 at the front)

SLIDE = [(150, PARTING), (150, 297.5), (213, 297.5), (213, 240), (330, 240), (330, 297.5), (1455, 297.5),
         (1455, 240), (1560, 240), (1560, 297.5), (1600, 297.5), (1600, PARTING)]
FRONT_SIGHT = [(205, 240), (335, 240), (335, 297.5), (205, 297.5)]
REAR_SIGHT = [(1455, 240), (1560, 240), (1560, 297.5), (1455, 297.5)]
TRIGGER = [(976, 612), (1052, 612), (1056, 660), (1046, 710), (1020, 745), (995, 766), (966, 766), (968, 720),
           (985, 660)]
# The flush 17-round floor plate (the game's G22 carries the 22-round magazine instead; its
# floor plate is this outline, lower).
BASEPLATE = [(1285, 1243), (1650, 1243), (1650, 1345), (1285, 1345)]
# The trigger guard's opening, along its dark inner edge (the trigger is a part of its own).
GUARD_OPENING = [(778, 590), (812.5, 588), (900, 594), (962.5, 602.5), (975, 610), (990, 616), (1047, 647.5),
                 (1062.5, 685), (1056, 722.5), (1037.5, 747.5), (1012.5, 760), (962.5, 766), (837.5, 763),
                 (794, 757), (772, 741), (761, 722.5), (759, 680), (759, 619), (762.5, 604)]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--photo", required=True)
    ap.add_argument("--debug", default="")
    ap.add_argument("--out", default=os.path.join(HERE, "outline.json"))
    a = ap.parse_args()
    rgb, alpha = pt.load(a.photo)
    sil = pt.silhouette(rgb, alpha, 50, keep_holes=0)
    sil &= 1 - pt.region_mask(sil.shape, GUARD_OPENING)
    whole, _ = pt.outline(sil)
    parts = {}
    parts["slide"], _ = pt.part_outline(sil, SLIDE)
    parts["front_sight"], _ = pt.part_outline(sil, FRONT_SIGHT)
    parts["rear_sight"], _ = pt.part_outline(sil, REAR_SIGHT)
    trig_sil = pt.silhouette(rgb, alpha, 50, keep_holes=2)
    parts["trigger"], _ = pt.part_outline(trig_sil, TRIGGER)
    parts["baseplate"], _ = pt.part_outline(sil, BASEPLATE)
    frame_region = [(150, PARTING), (1700, PARTING), (1700, 1243), (150, 1243)]
    parts["frame"], _ = pt.part_outline(sil, frame_region, minus=[TRIGGER])
    data = {
        "source": "GLOCK 17 Gen 4 Pistol MOD 45160305.jpg (UK MOD, OGL v1.0), Wikimedia Commons, 1920 x 1522",
        "px_per_mm": PX_MM,
        "image": [int(rgb.shape[1]), int(rgb.shape[0])],
        "parting": PARTING,
        "outline": [[round(float(x), 1), round(float(y), 1)] for x, y in whole],
        "parts": parts,
        "guard_opening": [[float(x), float(y)] for x, y in GUARD_OPENING],
    }
    pt.write(a.out, data)
    print(f"glock trace: {', '.join(f'{k} {len(v)}' for k, v in parts.items())} -> {a.out}")
    if a.debug:
        pt.draw_debug(rgb, parts, a.debug, holes=[GUARD_OPENING])


if __name__ == "__main__":
    main()
