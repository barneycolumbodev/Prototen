"""Trace the Governor's side outline from a photo of a real Henry Big Boy into outline.json (no Blender).

Photo: "Henry-Big-Boy-Steel-Carbine.jpg" (Picanox, Wikimedia Commons, CC BY-SA 4.0), the 960 px copy:
the right side of a Henry Big Boy Steel Carbine with the large-loop lever, lying on a wooden floor.
Turned 0.55 degrees clockwise so the bore is level (the straight magazine tube shows the tilt);
the bore is then row 57.5. 902 px from butt to muzzle = the carbine's 34 in (863.6 mm): 1.0445 px/mm.

The floor is wood, close to the stock's walnut, so a threshold can't find the gun: GrabCut does,
seeded with a loose polygon round the gun and a few strips that are surely gun, at 2x. Board seams
the cut leaves as one-pixel slivers are opened away. Every part is then the silhouette inside a
region drawn round it (pixel boxes read off gridded crops of the levelled photo). The lever is
modelled from its traced loop; the fore-end, barrel and tube from the edge rows (`columns`).

Run (system Python with numpy, Pillow, OpenCV):
  python3 raw_assets/weapons/governor/trace.py --photo <Henry-Big-Boy-Steel-Carbine.jpg> [--debug /tmp/henry.png]
"""
import argparse
import os
import sys

import cv2
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "..", "_lib"))
import phototrace as pt  # noqa: E402

ap = argparse.ArgumentParser()
ap.add_argument("--photo", required=True, help="Henry-Big-Boy-Steel-Carbine.jpg, 960 px wide")
ap.add_argument("--debug", default="")
ap.add_argument("--save-levelled", default="", help="write the levelled photo (png) for the overlay")
ap.add_argument("--save-mask", default="", help="write the gun's silhouette (png) for the overlay")
args = ap.parse_args()

ROTATE = -0.55  # degrees (negative = clockwise): the muzzle sat 0.55 degrees high
S = 2           # GrabCut works at twice the photo's size

rgb, _ = pt.load(args.photo, rotate=ROTATE)
H, W = rgb.shape[:2]
if args.save_levelled:
    cv2.imwrite(args.save_levelled, rgb[:, :, ::-1].clip(0, 255).astype(np.uint8))
big = cv2.resize(rgb[:, :, ::-1].clip(0, 255).astype(np.uint8), None, fx=S, fy=S, interpolation=cv2.INTER_CUBIC)

# GrabCut seeds (levelled px): everything outside a band round the gun is floor; the polygon is
# probably gun; the strips are surely gun (butt pad, stock, fore-end, barrel, receiver).
GUN = [(16, 96), (60, 92), (240, 82), (360, 40), (520, 38), (895, 32), (925, 40), (925, 88), (705, 102),
       (440, 110), (420, 140), (370, 190), (270, 190), (280, 150), (110, 225), (55, 240), (16, 240)]
SURE = [(30, 110, 40, 215), (80, 110, 230, 150), (520, 55, 690, 80), (720, 52, 880, 58), (395, 50, 495, 85)]
seed = np.full(big.shape[:2], cv2.GC_BGD, np.uint8)
cv2.fillPoly(seed, [np.asarray(GUN, np.int32) * S], cv2.GC_PR_FGD)
band = cv2.dilate((seed == cv2.GC_PR_FGD).astype(np.uint8), np.ones((25, 25), np.uint8))
seed[(band > 0) & (seed != cv2.GC_PR_FGD)] = cv2.GC_PR_BGD
for x0, y0, x1, y1 in SURE:
    seed[y0 * S:y1 * S, x0 * S:x1 * S] = cv2.GC_FGD
cv2.setRNGSeed(1)
bgm, fgm = np.zeros((1, 65)), np.zeros((1, 65))
cv2.grabCut(big, seed, None, bgm, fgm, 10, cv2.GC_INIT_WITH_MASK)
sil = ((seed == cv2.GC_FGD) | (seed == cv2.GC_PR_FGD)).astype(np.uint8)
sil = cv2.morphologyEx(sil, cv2.MORPH_OPEN, np.ones((1, 5), np.uint8))   # board-seam slivers
n, lab, st, _ = cv2.connectedComponentsWithStats(sil, 8)
sil = (lab == 1 + int(np.argmax(st[1:, 4]))).astype(np.uint8)
print(f"governor trace: silhouette {int(sil.sum()) // (S * S)} px")
if args.save_mask:
    cv2.imwrite(args.save_mask, cv2.resize(sil * 255, (W, H), interpolation=cv2.INTER_AREA))

# Regions round each part (levelled photo px).
REGIONS = {
    "stock": [(8, 70), (352, 44), (364, 57), (371, 64), (374, 104), (283, 136.5), (272, 146), (272, 242), (8, 242)],
    "pad": [(8, 70), (48, 70), (51.5, 242), (8, 242)],
    "receiver": [(364, 57), (352, 44), (360, 30), (509, 30), (509, 97.5), (450, 97.5), (440, 90), (374, 104),
                 (371, 64)],
    "hammer": [(352, 44), (360, 30), (388, 30), (381, 42.5), (372, 50), (364, 57)],
    "lever": [(272, 146), (283, 136.5), (374, 104), (440, 90), (450, 97.5), (452, 150), (272, 200)],
    "trigger": [(383, 101), (405, 101), (405, 129.5), (383, 129.5)],
    "forend": [(505, 30), (688, 30), (688, 106), (505, 106)],
    "band": [(688, 30), (708, 30), (708, 106), (688, 106)],
    "rear_sight": [(520, 20), (562, 20), (562, 45.5), (520, 45.5)],
    "front_sight": [(889, 20), (913, 20), (913, 49), (889, 49)],
}
MINUS = {"stock": ["pad"], "receiver": ["hammer"], "lever": ["trigger"]}
out = {"rotate_deg": ROTATE, "photo": os.path.basename(args.photo), "size": [W, H], "px_per_mm": 1.0445,
       "bore_row": 57.5, "parts": {}, "holes": {}}
for name, reg in REGIONS.items():
    sc = lambda poly: [(x * S, y * S) for x, y in poly]  # noqa: E731
    outer, holes = pt.part_outline(sil, sc(reg), [sc(REGIONS[m]) for m in MINUS.get(name, [])], eps=1.0)
    out["parts"][name] = [[round(x / S, 2), round(y / S, 2)] for x, y in outer]
    if holes:
        out["holes"][name] = [[[round(x / S, 2), round(y / S, 2)] for x, y in h] for h in holes]
    print(f"governor trace: {name}: {len(outer)} points, {len(holes)} holes")

# Edge rows along the gun (top and bottom of the silhouette every 2 px).
cols = {}
for x in range(20, 926, 2):
    ys = np.where(sil[:, x * S])[0]
    if len(ys):
        cols[x] = [round(ys.min() / S, 1), round(ys.max() / S, 1)]
out["columns"] = cols
pt.write(os.path.join(HERE, "outline.json"), out)
if args.debug:
    pt.draw_debug(cv2.resize(rgb.clip(0, 255).astype(np.uint8), None, fx=S, fy=S, interpolation=cv2.INTER_CUBIC)
                  .astype(np.float32),
                  {k: [[x * S, y * S] for x, y in v] for k, v in out["parts"].items()}, args.debug,
                  [[[x * S, y * S] for x, y in h] for hs in out["holes"].values() for h in hs])
    print(f"governor trace: debug {args.debug}")
