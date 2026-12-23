"""Trace the Type 1-1 flame gun from a photo of a real one into outline.json (no Blender).

Photo: "JGSDF Flamethrower Type-1-1 Nozzle at Cump Katsura September 18, 2016.jpg" (Wikimedia
Commons; see CREDITS.md), the 960 px copy: the left side of the gun lying on a green cloth at a JGSDF
open day. The cloth keys out, so the silhouette is the photo's own.

Two things the photo needs before its pixels are millimetres:
  tilt   the barrel climbs 1.32 degrees to the right: turned level, the bore is row 177.5 from the
         nozzle shield to the rear coupling;
  view   the gun lies flat and the camera looks at it from the grips' side, so heights are
         foreshortened and undersides show. The JGSDF specification GC-Y600024P (figure 1) gives 730 mm
         long and 203 mm from the shield's top to the front grip's heel. Length: 905.5 px = 730 mm,
         1.2404 px/mm. Height: the grip only measures right if the view is 34 degrees below square
         (`view_deg`); the hex nuts' edges agree (they come out at 0/60 degrees). So a point z above the bore and
         h towards the camera sits at row 177.5 - 1.2404 * (z cos 34 + h sin 34), and build.py undoes
         that for every outline with the half width of the part it belongs to.

Run (system Python with numpy, Pillow, OpenCV):
  python3 raw_assets/weapons/flamethrower/trace.py --photo <photo.jpg> [--debug d.png] \
      [--save-levelled l.png --save-mask m.png]   (the last two are for build.py --overlay)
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
ap.add_argument("--photo", required=True, help="the 960 px copy of the Commons photo")
ap.add_argument("--debug", default="")
ap.add_argument("--save-levelled", default="")
ap.add_argument("--save-mask", default="")
args = ap.parse_args()

ROTATE = -1.32
S = 2
rgb, _ = pt.load(args.photo, rotate=ROTATE)
H, W = rgb.shape[:2]
if args.save_levelled:
    cv2.imwrite(args.save_levelled, rgb[:, :, ::-1].clip(0, 255).astype(np.uint8))
big = cv2.resize(rgb[:, :, ::-1].clip(0, 255).astype(np.uint8), None, fx=S, fy=S, interpolation=cv2.INTER_CUBIC)

# Everything that isn't cloth: the key, then a rough polygon round the gun (the tanks' frame and the
# hose lie behind it on the same cloth and are the same paint).
hsv = cv2.cvtColor(cv2.GaussianBlur(big, (0, 0), 0.8), cv2.COLOR_BGR2HSV)
cloth = ((hsv[:, :, 0] > 50) & (hsv[:, :, 0] < 92) & (hsv[:, :, 1] > 62)).astype(np.uint8)
GUN = [(22, 145), (125, 131), (200, 130), (228, 131), (231, 144), (243, 144), (248, 156.5), (425, 155.8),
       (429, 162.3), (650, 162.3), (676, 148), (690, 146), (722, 146), (730, 151), (868, 151), (873, 147),
       (902, 147), (925, 152), (936, 163), (936, 196), (922, 205), (893, 214), (885, 222), (874, 226),
       (880, 236), (893, 236), (902, 230), (905, 238), (899, 262), (909, 303), (926, 332), (922, 352), (860, 354),
       (845, 330), (828, 328), (828, 352), (815, 352), (780, 245), (776, 224), (752, 222), (740, 208),
       (680, 210), (650, 193.2), (429, 193.2), (428, 206), (430, 238), (418, 240), (453, 330), (446, 356),
       (388, 357), (370, 318), (350, 318), (350, 346), (338, 346), (324, 250), (326, 239), (270, 239),
       (268, 222), (220, 226), (120, 224), (24, 206)]
sil = 1 - cloth
sil &= pt.region_mask(sil.shape, [(x * S, y * S) for x, y in GUN])
sil = cv2.morphologyEx(sil, cv2.MORPH_OPEN, np.ones((3, 3), np.uint8))
sil = cv2.morphologyEx(sil, cv2.MORPH_CLOSE, np.ones((7, 7), np.uint8))
n, lab, st, _ = cv2.connectedComponentsWithStats(sil, connectivity=8)
sil = (lab == 1 + int(np.argmax(st[1:, 4]))).astype(np.uint8)
print(f"flamethrower trace: silhouette {int(sil.sum()) // (S * S)} px")
if args.save_mask:
    cv2.imwrite(args.save_mask, cv2.resize(sil * 255, (W, H), interpolation=cv2.INTER_AREA))

REGIONS = {
    "shield": [(20, 130), (229, 130), (229, 228), (20, 228)],
    "front": [(229, 140), (429, 150), (431, 240), (229, 240)],
    "front_lever": [(322, 226), (341, 226), (349, 300), (349, 346), (322, 346)],
    "front_grip": [(345, 221), (414, 221), (456, 330), (456, 360), (380, 360), (349, 316), (349, 280)],
    "barrel": [(431, 155), (657, 155), (657, 200), (431, 200)],
    "couplings": [(657, 140), (728, 140), (728, 214), (657, 214)],
    "valve": [(728, 140), (871, 140), (893, 200), (893, 226), (868, 236), (782, 236), (728, 214)],
    "rear_nuts": [(871, 140), (940, 140), (940, 214), (893, 214), (893, 200)],
    "rear_lever": [(776, 232), (800, 232), (808, 260), (828, 325), (828, 356), (776, 356)],
    "rear_grip": [(806, 234), (870, 234), (930, 330), (930, 356), (850, 356), (824, 300)],
    "safety": [(872, 228), (910, 228), (912, 306), (904, 306)],
}
out = {"photo": "JGSDF Flamethrower Type-1-1 Nozzle at Cump Katsura September 18, 2016.jpg (960 px)",
       "rotate_deg": ROTATE, "size": [W, H], "px_per_mm": 1.2404, "bore_row": 177.5, "view_deg": 34.0,
       "parts": {}}
for name, reg in REGIONS.items():
    outer, _holes = pt.part_outline(sil, [(x * S, y * S) for x, y in reg], [], eps=1.0)
    out["parts"][name] = [[round(x / S, 2), round(y / S, 2)] for x, y in outer]
    print(f"flamethrower trace: {name}: {len(outer)} points")

# Edge rows along the gun (every 2 px).
out["columns"] = {}
for x in range(26, 934, 2):
    ys = np.where(sil[:, x * S])[0]
    if len(ys):
        out["columns"][x] = [round(ys.min() / S, 1), round(ys.max() / S, 1)]

# Inside the silhouette there is no key to follow: these edges were read off gridded crops (6-7x) of the
# levelled photo. Rows as above; `h` is the half width of the face the feature lies on, in mm.
out["features"] = {
    "nameplate": {"x": [324, 375], "row": [172.5, 198.0], "h": 17},
    "front_screws": {"c": [[281.5, 206], [418, 192]], "r_px": 6, "h": 17},
    "lug_screw": {"c": [238, 151], "r_px": 6, "h": 6},
    "chequer": {"poly": [[355, 224], [398, 224], [431, 309], [390, 312]], "h": 15},
    "front_grip_face": {"poly": [[345, 221], [412, 221], [449, 331], [440, 341], [394, 341], [388, 330]], "h": 15},
    "front_grip_screw": {"c": [413.5, 320], "r_px": 6.5, "h": 15},
    # The levers' wavy front edges on the gun's centre plane (halfway between the near and far edges).
    "front_lever_edge": {"front": [[326, 222], [328, 230], [334, 238], [329, 250], [337, 261], [330, 274], [339, 285],
                                   [332, 296], [340, 306], [341.5, 316], [342, 336]],
                         "back": [[346.5, 336], [345, 300], [342, 222]], "h": 0},
    "rear_lever_edge": {"front": [[785, 228], [787, 239], [797, 248], [791, 257], [803, 270], [797, 281], [807, 293],
                                  [801, 305], [812, 317], [816, 328], [820.5, 344]],
                        "back": [[825, 343], [820, 318], [806, 262], [798, 228]], "h": 0},
    "front_web": {"poly": [[343, 245], [349, 245], [373, 310], [373, 313], [347, 315]], "h": 5},
    "rear_grip_face": {"poly": [[811, 236], [866, 236], [922, 331], [922, 340], [866, 340], [858, 332]], "h": 15},
    "rear_grip_ribs": {"top": [[823, 244], [872, 244]], "bottom": [[868, 318], [907, 318]], "count": 6, "h": 15},
    "rear_grip_screws": {"c": [[868, 332], [913, 330]], "r_px": 6.5, "h": 15},
    "rear_web": {"poly": [[800, 250], [806, 250], [848, 321], [824, 324]], "h": 5},
    "drum": {"x": [795, 867], "top_row": 172.5, "skirt_row": 212, "h": 29},
    "drum_holes": {"c": [[807, 214.5], [864, 214.5]], "r_px": [7, 4.5]},
    "ear_screws": {"c": [[772, 204], [766, 216], [880, 203], [876, 214.5]], "r_px": 5.5, "h": 17},
    "ears": {"front_x": [757, 797], "rear_x": [862, 893], "rows": [178, 220]},
    "collar_slot": {"x": [200, 224], "row": 211},
    "shield_holes": {"x": 106, "rows": [148, 176, 205], "r_px": 3.6},
    "shield_steps": {"tip": 29, "cone_end": 118, "bead": [118, 121.5], "groove": [121.5, 124], "body": [124, 197],
                     "collar": [198, 222], "rim": [222, 228]},
    "nuts": {"sleeve": [659, 676], "thin_hex": [674, 691], "front_hex": [690, 727], "rear_hex": [873, 907],
             "small_hex": [905, 922], "tail_hex": [921, 932]},
}
pt.write(os.path.join(HERE, "outline.json"), out)
if args.debug:
    parts = dict(out["parts"])
    for k, f in out["features"].items():
        if "poly" in f:
            parts["f_" + k] = f["poly"]
    pt.draw_debug(cv2.resize(rgb.clip(0, 255).astype(np.uint8), None, fx=S, fy=S,
                             interpolation=cv2.INTER_CUBIC).astype(np.float32),
                  {k: [[x * S, y * S] for x, y in v] for k, v in parts.items()}, args.debug)
    print(f"flamethrower trace: debug {args.debug}")
