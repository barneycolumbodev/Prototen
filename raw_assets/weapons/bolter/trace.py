"""Trace the bolter's side outline from the owner's reference photo into outline.json (no Blender).

Photo (owner, 2026-12-05, sent in the session as "bolter.jpg", 1440 x 1440): a stockless boltgun
replica on a white background, its left side, the muzzle up and to the left, tilted 37 degrees. It
stays out of the repository (the design is Games Workshop's, CLAUDE.md §13); this file and
outline.json hold only the traced coordinates.

Levelling: padded, turned 37.25 degrees counter-clockwise (the receiver's long top edge and the
handguard's bottom then run level to 0.05 degrees), mirrored so the muzzle points right like every
other trace (+X = muzzle), cropped to the gun. The visible side is the gun's LEFT side, the side the
player sees in first person; build.py puts the photo's details on the left (+Y) at the same x and z.

Scale: the replica is built round a human hand. The finger grooves on the grip's front strap sit
about 45 px apart and the trigger guard's opening is 100 px long: 0.53 mm per px puts a 24 mm
finger in each groove and a 53 mm opening, a gloved hand on a real gun. That makes the boltgun
0.64 m long and 0.18 m deep at the receiver: a slab of steel for two hands.

Every part is the photo's silhouette inside a region drawn round it (levelled pixels, read off
gridded crops: `--grid`). Inner boundaries the silhouette can't show (the raised upper plate, the
seam between the front block and the handguard, the magazine's base plate) are the region's own
edges. The winged skull is traced from its colour (the gilt is the only yellow on the gun). Small
details (bosses, screws, the window, the slots, the grille, the magazine catch, the trigger) are
measured circles and boxes.

Output (outline.json), millimetres, x forward from the origin (the bore above the front of the
grip), z up from the bore:
  parts.<name>  outer outline [[x, z], ...]      holes.<name>  its holes
  lathe.<name>  [[x, r], ...] (barrel, tubes)    features.*    measured details

Run (system Python with numpy, Pillow, OpenCV):
  python3 raw_assets/weapons/bolter/trace.py --photo bolter.jpg [--debug /tmp/b.png] \
      [--save-levelled /tmp/lev.png] [--overlay-photo /tmp/ov.png] [--grid /tmp/grid]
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
ap.add_argument("--photo", required=True, help="the owner's bolter.jpg, 1440 px square")
ap.add_argument("--debug", default="", help="png: the part outlines drawn on the levelled photo")
ap.add_argument("--save-levelled", default="", help="write the levelled photo (png)")
ap.add_argument("--overlay-photo", default="", help="write the levelled photo in build.py's overlay frame (png)")
ap.add_argument("--grid", default="", help="stem: write gridded crops for reading coordinates")
args = ap.parse_args()

ROTATE = 37.25            # degrees counter-clockwise
PAD = 300
CROP = (383, 677, 1627, 1455)   # x0, y0, x1, y1 in the padded, turned photo (before the mirror)
PX_PER_MM = 1.0 / 0.53
ORIGIN_X = 300.0          # levelled px: the front of the grip, under the trigger guard's rear
BORE_ROW = 236.5          # levelled px: the barrel's axis (its edges at rows 181.5 and 291.5)
# build.py's overlay frame (millimetres; 2 px per mm)
OV = {"px_mm": 2.0, "x": (-170.0, 510.0), "z": (-300.0, 130.0)}


def level(path):
    im = cv2.imread(path)
    big = cv2.copyMakeBorder(im, PAD, PAD, PAD, PAD, cv2.BORDER_CONSTANT, value=(255, 255, 255))
    h, w = big.shape[:2]
    m = cv2.getRotationMatrix2D((w / 2, h / 2), ROTATE, 1.0)
    r = cv2.warpAffine(big, m, (w, h), flags=cv2.INTER_CUBIC, borderValue=(255, 255, 255))
    x0, y0, x1, y1 = CROP
    return cv2.flip(r[y0:y1, x0:x1], 1)


def to_mm(pts):
    return [[round((x - ORIGIN_X) / PX_PER_MM, 2), round((BORE_ROW - y) / PX_PER_MM, 2)] for x, y in pts]


def mmx(x):
    return round((x - ORIGIN_X) / PX_PER_MM, 2)


def mmz(y):
    return round((BORE_ROW - y) / PX_PER_MM, 2)


def mmd(d):
    return round(d / PX_PER_MM, 2)


bgr = level(args.photo)
H, W = bgr.shape[:2]
if args.save_levelled:
    cv2.imwrite(args.save_levelled, bgr)
if args.grid:
    for name, (x0, y0, x1, y1, s) in {"rear": (0, 80, 460, 500, 2.0), "front": (640, 0, 1244, 470, 1.6),
                                      "mid": (360, 80, 700, 778, 1.4), "grip": (0, 360, 440, 680, 2.2),
                                      "magbase": (400, 600, 700, 778, 2.4)}.items():
        c = cv2.resize(bgr[y0:y1, x0:x1], None, fx=s, fy=s, interpolation=cv2.INTER_CUBIC)
        for x in range((x0 // 20 + 1) * 20, x1, 20):
            col = (0, 0, 255) if x % 100 == 0 else (0, 170, 0)
            cv2.line(c, (int((x - x0) * s), 0), (int((x - x0) * s), c.shape[0]), col, 1)
            cv2.putText(c, str(x), (int((x - x0) * s) + 2, 12), cv2.FONT_HERSHEY_SIMPLEX, 0.38, col, 1)
        for y in range((y0 // 20 + 1) * 20, y1, 20):
            col = (0, 0, 255) if y % 100 == 0 else (0, 170, 0)
            cv2.line(c, (0, int((y - y0) * s)), (c.shape[1], int((y - y0) * s)), col, 1)
            cv2.putText(c, str(y), (2, int((y - y0) * s) - 2), cv2.FONT_HERSHEY_SIMPLEX, 0.38, col, 1)
        cv2.imwrite(f"{args.grid}_{name}.png", c)

# The silhouette: the photo is a cut-out on pure white. Two holes are real: the trigger guard's
# opening and the cross-hole through the barrel.
rgb = bgr[:, :, ::-1].astype(np.float32)
sil = pt.silhouette(rgb, None, 12.0, keep_holes=2)
print(f"bolter trace: {W}x{H} levelled, silhouette {int(sil.sum())} px")

# Regions round each part (levelled px).
REGIONS = {
    # The grey frame: the rear block and the lower receiver down to the magazine well's lip (the
    # raised upper plate covers its top half).
    "frame": [(30, 160), (172, 160), (172, 112), (662, 112), (662, 392.5), (613, 392.5), (613, 469),
              (398, 469), (398, 393), (300, 393), (300, 397), (180, 397), (130, 397), (30, 397)],
    # The raised black upper plate: square at the back, an arch round the rear boss, level along the
    # bottom to the seam with the front block.
    "upper_plate": [(171.5, 106.5), (662, 106.5), (662, 296), (361, 296), (361, 252), (356, 236), (346, 223),
                    (331, 214.5), (315, 212), (299, 214.5), (284, 223), (274, 236), (270, 254.5), (171.5, 254.5)],
    "rear_rail": [(198, 84), (410, 84), (410, 107.5), (198, 107.5)],
    "front_block": [(661, 95), (878, 95), (878, 104.6), (1110, 104.6), (1110, 296), (661, 296)],
    "front_rail": [(876, 12), (1100, 12), (1100, 104.8), (876, 104.8)],
    "handguard": [(661, 296), (1110, 296), (1110, 452), (661, 452)],
    "rear_cap": [(8, 240), (42.5, 240), (42.5, 356), (8, 356)],
    "well_lip": [(380, 469), (636, 469), (636, 488.5), (380, 488.5)],
    "magazine": [(405, 488.5), (690, 488.5), (690, 633.6), (405, 735.9)],
    # The base plate: everything under the slanted line where the plate starts, and its two feet.
    "mag_base": [(405, 735.9), (690, 633.6), (700, 633.6), (700, 790), (405, 790)],
    "grip": [(30, 392.5), (300, 397.5), (300, 480), (250, 480), (240, 700), (30, 700)],
    "guard": [(298, 386), (404, 386), (404, 490), (298, 490)],
    "grip_screw": [(60, 606), (165, 618), (165, 660), (60, 660)],
}
MINUS = {"grip": ["grip_screw"], "frame": ["rear_cap"], "magazine": [], "front_block": ["front_rail"]}
out = {"photo": os.path.basename(args.photo), "rotate_deg": ROTATE, "mirrored": True, "crop": list(CROP),
       "size": [W, H], "px_per_mm": round(PX_PER_MM, 5), "origin_px": [ORIGIN_X, BORE_ROW],
       "units": "mm", "parts": {}, "holes": {}, "lathe": {}, "features": {}}
for name, reg in REGIONS.items():
    try:
        outer, holes = pt.part_outline(sil, reg, [REGIONS[m] for m in MINUS.get(name, [])], eps=0.8)
    except TypeError:
        sys.exit(f"bolter trace: the {name} region holds none of the silhouette")
    out["parts"][name] = to_mm(outer)
    if holes:
        out["holes"][name] = [to_mm(h) for h in holes]
    print(f"bolter trace: {name}: {len(outer)} points, {len(holes)} holes")


# Lathe parts out of the front face: the silhouette's top and bottom rows every 2 px give the
# radius about each tube's axis.
def lathe(x0, x1, ylo, yhi, axis_row):
    prof = []
    for x in np.arange(x0, x1 + 0.1, 2.0):
        col = sil[int(ylo):int(yhi), int(x)]
        ys = np.where(col)[0]
        if not len(ys):
            continue
        top, bot = ylo + ys.min(), ylo + ys.max() + 1
        prof.append([mmx(x), mmd(min(axis_row - top, bot - axis_row))])
    return prof


FRONT_X = 1108.0
out["lathe"]["barrel"] = lathe(FRONT_X, 1222, 172, 296, BORE_ROW)
out["lathe"]["top_tube"] = lathe(FRONT_X, 1146, 128, 180, 156.5)
out["lathe"]["under_rod"] = lathe(FRONT_X, 1198, 326, 366, 348.0)
out["features"]["axes_z"] = {"barrel": 0.0, "top_tube": mmz(156.5), "under_rod": mmz(348.0)}
out["features"]["front_x"] = mmx(FRONT_X)

# The winged skull: the gilt pixels (yellow: red and green well over blue).
b, g, r = [bgr[:, :, i].astype(np.float32) for i in range(3)]
gold = ((r - b > 45) & (g - b > 25) & (r > 120)).astype(np.uint8)
gold[:, :650] = 0
gold = cv2.morphologyEx(gold, cv2.MORPH_CLOSE, np.ones((3, 3), np.uint8))
gold = cv2.morphologyEx(gold, cv2.MORPH_OPEN, np.ones((2, 2), np.uint8))
n, lab, st, _ = cv2.connectedComponentsWithStats(gold, 8)
gold = (lab == 1 + int(np.argmax(st[1:, 4]))).astype(np.uint8)
# The skull's sockets and teeth are dark in the photo and fall out of the colour mask: close the skull
# (columns 990 on) with a wide kernel and fill it; its features are cut back in from emblem_holes and
# emblem_lines.
skull = cv2.morphologyEx(gold[:, 990:], cv2.MORPH_CLOSE, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (15, 15)))
ff = skull.copy()
cv2.floodFill(ff, np.zeros((ff.shape[0] + 2, ff.shape[1] + 2), np.uint8), (0, 0), 1)
gold[:, 990:] = skull | (1 - ff)
# Smooth the edge (the paint and the photo's noise leave it ragged at pixel scale) and contour at 4x.
smooth = cv2.GaussianBlur(cv2.resize(gold.astype(np.float32), None, fx=4, fy=4, interpolation=cv2.INTER_LINEAR),
                          (0, 0), 5.0)
cs, hier = cv2.findContours((smooth > 0.5).astype(np.uint8), cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_NONE)
c = max(cs, key=cv2.contourArea).reshape(-1, 2).astype(np.float32) / 4.0
c = cv2.approxPolyDP(c.reshape(-1, 1, 2), 0.35, True).reshape(-1, 2)
out["parts"]["emblem"] = to_mm([(float(x), float(y)) for x, y in c])
print(f"bolter trace: emblem: {len(c)} points, {int(gold.sum())} px of gilt")

# Measured details (levelled px read off the gridded crops, then millimetres).
F = out["features"]
F["bosses"] = [[mmx(116.5), mmz(236.0), mmd(34.5)], [mmx(315.0), mmz(257.5), mmd(27.5)]]
F["screws"] = [[mmx(x), mmz(y), mmd(8.5)] for x, y in ((198.5, 134), (198.5, 232.5), (1085, 137.5), (1084, 263.5))]
F["window"] = {"x": [mmx(390.5), mmx(656.0)], "z": [mmz(212.0), mmz(140.0)], "r_back": mmd(36.0)}
F["grille"] = {"x": [mmx(205.0), mmx(301.0)], "z": [mmz(348.0), mmz(305.0)], "ribs": 4}
# The handguard's six slots: centres, width, the rounded top; they run out through the bottom edge.
F["slots"] = {"x": [mmx(x) for x in (723.5, 788.0, 854.0, 921.0, 988.0, 1054.0)], "w": mmd(28.0),
              "top": mmz(357.5), "bottom": mmz(452.0)}
F["seams"] = {"front_block_x": mmx(661.5), "handguard_z": mmz(296.0), "plate_bottom_z": mmz(296.0),
              "rear_panel": to_mm([(80, 245), (80, 346), (140, 346), (140, 388)]),
              "rear_panel_top": to_mm([(42, 245), (80, 245)])}
# The magazine catch on the well: an oblong frame round a short lever.
F["mag_catch"] = {"outer": {"x": [mmx(507.5), mmx(582.5)], "z": [mmz(419.0), mmz(370.0)]},
                  "inner": {"x": [mmx(512.5), mmx(575.0)], "z": [mmz(410.0), mmz(377.5)]},
                  "lever": to_mm([(442, 390), (490, 389), (508, 385), (530, 385), (530, 405), (508, 405),
                                  (490, 399), (442, 398)])}
# The magazine's two long recessed flutes (centre lines, top to bottom), and their width.
F["mag_flutes"] = {"lines": [to_mm([(469, 494), (474, 540), (484, 600), (498, 650)]),
                             to_mm([(547.5, 494), (551, 540), (561, 590), (574, 625)])], "w": mmd(24.0)}
# The trigger, inside the guard: a curved blade (front edge down, then back up the rear edge).
F["trigger"] = to_mm([(328, 397), (342, 397), (348, 415), (349, 435), (345, 452), (339, 452), (339, 435),
                      (337, 418), (330, 405)])
# The emblem's relief, read off a contrast-stretched 3x crop of the gilt: the grooves between the
# feathers (each from a notch in the wing's lower edge forward to the curved root line where the wing
# meets the skull's neck), the root line itself, and the skull's eye socket, nose and teeth.
F["emblem_lines"] = [to_mm(l) for l in (
    [(720, 153.3), (898, 153.3), (913, 163.3), (933, 175), (950, 185), (960, 196.7), (965, 213)],
    [(742, 173), (900, 171.5), (912, 170)],
    [(762, 200), (820, 193), (913, 183)],
    [(790, 208), (850, 201), (937, 191)],
    [(835, 226), (890, 215), (946, 202)],
    [(877, 237), (920, 225), (955, 210)],
    # The skull (in profile, facing the muzzle; a 6x crop): the cheekbone, the jaw, the mouth, three
    # teeth.
    [(1040, 200), (1051, 205), (1062, 207)],
    [(1016, 214), (1026, 226), (1040, 236), (1060, 243)],
    [(1046, 228), (1068, 228)],
    [(1052, 220), (1052, 236)], [(1058, 220), (1058, 237)], [(1064, 220), (1064, 236)],
)]
# The eye socket and the nose, sunk into the skull: [x, z, r] mm.
F["emblem_holes"] = [[mmx(1058.0), mmz(187.5), mmd(6.5)], [mmx(1066.5), mmz(201.0), mmd(3.0)]]
# The front sight is the fin's tip; the rear strip carries the rear sight (built in build.py).
F["front_sight_tip"] = [mmx(1086.5), mmz(21.0)]
# The cross-hole through the barrel (side to side).
F["barrel_hole"] = [mmx(1151.0), mmz(236.0), mmd(19.0)]
F["rear_rail_x"] = [mmx(205.0), mmx(400.0)]

pt.write(os.path.join(HERE, "outline.json"), out)
print(f"bolter trace: wrote {os.path.join(HERE, 'outline.json')}")

if args.overlay_photo:
    # The levelled photo resampled into build.py's overlay frame (2 px per mm), alpha = silhouette.
    s = OV["px_mm"] / PX_PER_MM
    ow = int((OV["x"][1] - OV["x"][0]) * OV["px_mm"])
    oh = int((OV["z"][1] - OV["z"][0]) * OV["px_mm"])
    # frame px (u, v) -> levelled px: x = ORIGIN_X + (x0 + u / px_mm) * PX_PER_MM, y = BORE_ROW - (z1 - v / px_mm) * ...
    m = np.float32([[1 / s, 0, ORIGIN_X + OV["x"][0] * PX_PER_MM], [0, 1 / s, BORE_ROW - OV["z"][1] * PX_PER_MM]])
    img = cv2.warpAffine(bgr, m, (ow, oh), flags=cv2.INTER_CUBIC | cv2.WARP_INVERSE_MAP, borderValue=(255, 255, 255))
    a = cv2.warpAffine(sil * 255, m, (ow, oh), flags=cv2.INTER_LINEAR | cv2.WARP_INVERSE_MAP, borderValue=0)
    cv2.imwrite(args.overlay_photo, np.dstack([img, a]))
    print(f"bolter trace: overlay photo {args.overlay_photo} ({ow}x{oh})")

if args.debug:
    pt.draw_debug(rgb, {k: [[x * PX_PER_MM + ORIGIN_X, BORE_ROW - z * PX_PER_MM] for x, z in v]
                        for k, v in out["parts"].items()}, args.debug,
                  [[[x * PX_PER_MM + ORIGIN_X, BORE_ROW - z * PX_PER_MM] for x, z in h]
                   for hs in out["holes"].values() for h in hs])
    print(f"bolter trace: debug {args.debug}")
