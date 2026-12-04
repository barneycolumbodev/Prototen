"""Trace the Saiga-12K (исп. 030) side outline from photos into outline.json (no Blender).

Main photo: "Saiga-12K 2013.jpg" (ARMS & Hunting 2013 exhibition, Wikimedia Commons, CC BY-SA 3.0),
the 1920 px copy: a right-side cutout of a real Saiga-12K исп. 030 on a red ground, with the factory
card beside it (12/76, 430 mm barrel, 970 mm overall). Turned 0.7 degrees so the bore is level (row
231.75). Two display pegs (a disc over the trigger guard, another under the barrel) and a red-dot sight
on the top rail hide parts of it; those parts come from the second photo, "Сайга 12К исп.030.jpg"
(Sinodov, Wikimedia Commons, CC BY-SA 3.0; the same model, right side, on white, 1280 px copy),
registered onto the first by an affine ECC fit of the two silhouettes (correlation 0.987).

Every part is the photo's own silhouette inside a region drawn round it (pixel boxes read off
gridded crops of the levelled photo). Coordinates in outline.json are pixels of the levelled main
photo; build.py turns them into metres (1.885 px/mm).

Run (system Python with numpy, Pillow, OpenCV):
  python3 raw_assets/weapons/saiga12k/trace.py --photo <Saiga-12K 2013.jpg> --photo2 <Сайга 12К исп.030.jpg> \
      [--debug /tmp/saiga_trace.png]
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
ap.add_argument("--photo", required=True, help="Saiga-12K 2013.jpg, 1920 px wide")
ap.add_argument("--photo2", required=True, help="Сайга 12К исп.030.jpg, 1280 px wide")
ap.add_argument("--debug", default="")
ap.add_argument("--save-levelled", default="", help="write the levelled main photo (png) for the overlay")
args = ap.parse_args()

ROTATE = 0.7  # degrees, counter-clockwise: the muzzle sat 0.7 degrees low


def largest(mask):
    n, lab, st, _ = cv2.connectedComponentsWithStats(mask.astype(np.uint8), 8)
    return (lab == 1 + int(np.argmax(st[1:, 4]))).astype(np.uint8)


rgb, _ = pt.load(args.photo, rotate=ROTATE)
H, W = rgb.shape[:2]
if args.save_levelled:
    cv2.imwrite(args.save_levelled, rgb[:, :, ::-1].clip(0, 255).astype(np.uint8))
red = largest((rgb[..., 0] - np.maximum(rgb[..., 1], rgb[..., 2])) < 45)
red = cv2.morphologyEx(red, cv2.MORPH_CLOSE, np.ones((3, 3), np.uint8))

rgb2, _ = pt.load(args.photo2)
white = largest(np.sqrt(((rgb2 - 255.0) ** 2).sum(2)) > 60)
white = cv2.morphologyEx(white, cv2.MORPH_CLOSE, np.ones((3, 3), np.uint8))

# Register the white photo onto the levelled red one: a scale-and-shift guess from the two bounding
# boxes, then ECC (affine) on blurred silhouettes, ignoring what only one photo has.
ys, xs = np.where(red)
ys2, xs2 = np.where(white)
s = (xs.max() - xs.min()) / float(xs2.max() - xs2.min())
G = np.array([[s, 0, xs.min() - xs2.min() * s], [0, s, 0]], np.float64)
yr = np.where(red[:, 60:300])[0].mean()
yw = np.where(white[:, xs2.min():xs2.min() + int(238 / s)])[0].mean()
G[1, 2] = yr - yw * s
w0 = cv2.warpAffine(white.astype(np.float32), G, (W, H))
keep = np.ones((H, W), np.uint8)
for x0, y0, x1, y1 in ((560, 0, 840, 160), (690, 260, 840, 380), (1500, 250, 1650, 330), (800, 300, 1250, 700)):
    keep[y0:y1, x0:x1] = 0
R = np.eye(2, 3, dtype=np.float32)
crit = (cv2.TERM_CRITERIA_EPS | cv2.TERM_CRITERIA_COUNT, 300, 1e-7)
cc, R = cv2.findTransformECC(cv2.GaussianBlur(red.astype(np.float32), (0, 0), 3),
                             cv2.GaussianBlur(w0, (0, 0), 3), R, cv2.MOTION_AFFINE, crit, keep, 5)
T = np.linalg.inv(np.linalg.inv(np.vstack([G, [0, 0, 1]])) @ np.vstack([R, [0, 0, 1]]))[:2]
print(f"saiga trace: photo2 registered, correlation {cc:.4f}")
white_r = cv2.warpAffine(white, T, (W, H), flags=cv2.INTER_NEAREST)

# The composite silhouette: the main photo, with the second photo where pegs and the sight hide it.
sil = red.copy()
for x0, y0, x1, y1 in ((560, 100, 845, 160),     # red-dot sight on the top rail
                       (686, 250, 845, 395),     # disc peg over the trigger guard
                       (1525, 248, 1650, 330)):  # disc peg under the barrel
    sil[y0:y1, x0:x1] = white_r[y0:y1, x0:x1]

# Regions round each part (levelled main-photo pixels).
REGIONS = {
    "stock": [(52, 150), (553, 150), (553, 430), (52, 430)],
    "pad": [(52, 150), (118, 150), (118, 430), (52, 430)],
    "receiver": [(549, 150), (1046, 150), (1046, 297), (549, 297)],
    "rear_sight": [(985, 120), (1128, 120), (1128, 203), (1046, 203), (1046, 168), (985, 168)],
    "grip": [(575, 297), (712, 297), (700, 560), (480, 560)],
    "guard": [(684, 297), (812, 297), (812, 380), (684, 380)],
    "magazine": [(836, 297), (1046, 297), (1160, 600), (1080, 720), (930, 720), (836, 420)],
    "lower_hg": [(1046, 203), (1366, 203), (1366, 300), (1046, 300)],
    "upper_hg": [(1126, 135), (1346, 135), (1346, 203), (1126, 203)],
    "gas_block": [(1346, 110), (1495, 110), (1495, 207), (1346, 207)],
    "barrel": [(1346, 207), (1772, 207), (1772, 262), (1346, 262)],
    "rail_low": [(1388, 249), (1490, 249), (1490, 272), (1388, 272)],
    "muzzle": [(1772, 195), (1895, 195), (1895, 270), (1772, 270)],
}
MINUS = {
    "stock": ["pad"],
    "barrel": ["rail_low"],
    "receiver": ["rear_sight"],
    "grip": ["guard"],
}
out = {"rotate_deg": ROTATE, "photo": os.path.basename(args.photo), "size": [W, H], "parts": {}, "holes": {}}
for name, reg in REGIONS.items():
    minus = [REGIONS[m] for m in MINUS.get(name, [])]
    outer, holes = pt.part_outline(sil, reg, minus, eps=0.6)
    out["parts"][name] = outer
    if holes:
        out["holes"][name] = holes
    print(f"saiga trace: {name}: {len(outer)} points, {len(holes)} holes")

# Edge rows sampled along the gun (top and bottom of the silhouette every 4 px): the build reads the
# barrel, the handguards and the dust cover's crown from these.
cols = {}
for x in range(56, 1894, 4):
    ys = np.where(sil[:, x])[0]
    if len(ys):
        cols[x] = [int(ys.min()), int(ys.max())]
out["columns"] = cols
pt.write(os.path.join(HERE, "outline.json"), out)
if args.debug:
    pt.draw_debug(rgb, out["parts"], args.debug, [h for hs in out["holes"].values() for h in hs])
    print(f"saiga trace: debug {args.debug}")
