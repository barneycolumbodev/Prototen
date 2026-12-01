#!/usr/bin/env python3
"""Trace the triad weapons' outlines from reference photos (docs/design.md §5.6c).

Not Blender: plain Python with numpy, Pillow and OpenCV
(`pip install opencv-python-headless`). For each weapon the photo is
segmented from its plain background, and every part is the photo's own
silhouette inside a region drawn round that part (pixel polygons below, read
off zoomed crops of the photo). Round parts (barrels, tubes, the gas block)
are measured column by column from their edges to the bore line. The result,
in metres in the enemy-gun frame (origin = top of the pistol grip, the right
hand's web; +X = muzzle, +Z = up), goes to outlines/<weapon>.json, which
build.py turns into the models. The photos are not committed; their sources
are in CREDITS.md and at the top of each entry below.

Run (photos from Wikimedia Commons, 1920 px thumbnails unless noted):
  python3 raw_assets/weapons/triad_arms/trace.py type56 --photo t56.jpg --photo2 t56_cutaway.jpg \
      --debug /tmp/type56_trace.png
  python3 raw_assets/weapons/triad_arms/trace.py <weapon> --photo <file> [--debug out.png]
"""
import argparse
import json
import math
import os
import sys

import cv2
import numpy as np
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from trace_specs import SPECS  # noqa: E402


def load(path, rotate=0.0, flip=False):
    im = Image.open(path)
    alpha = None
    if im.mode in ("RGBA", "LA", "P"):
        im = im.convert("RGBA")
        alpha = np.asarray(im)[:, :, 3]
    rgb = np.asarray(im.convert("RGB")).astype(np.float32)
    if alpha is not None:
        rgb = rgb * (alpha[:, :, None] / 255.0) + 255.0 * (1.0 - alpha[:, :, None] / 255.0)
    if flip:
        rgb = rgb[:, ::-1].copy()
        if alpha is not None:
            alpha = alpha[:, ::-1].copy()
    if rotate:
        h, w = rgb.shape[:2]
        m = cv2.getRotationMatrix2D((w / 2, h / 2), rotate, 1.0)
        rgb = cv2.warpAffine(rgb, m, (w, h), flags=cv2.INTER_CUBIC, borderValue=(255, 255, 255))
        if alpha is not None:
            alpha = cv2.warpAffine(alpha, m, (w, h), flags=cv2.INTER_LINEAR, borderValue=0)
    return rgb, alpha


def silhouette(rgb, alpha, thresh, min_hole=60, bg=None):
    """Object mask: alpha where there is one, else distance from the background colour."""
    if alpha is not None:
        mask = (alpha > 127).astype(np.uint8)
    else:
        if bg is None:
            border = np.concatenate([rgb[:6].reshape(-1, 3), rgb[-6:].reshape(-1, 3),
                                     rgb[:, :6].reshape(-1, 3), rgb[:, -6:].reshape(-1, 3)])
            bg = np.median(border, axis=0)
        d = np.sqrt(((rgb - np.asarray(bg, np.float32)) ** 2).sum(axis=2))
        mask = (d > thresh).astype(np.uint8)
    mask = cv2.morphologyEx(mask, cv2.MORPH_OPEN, np.ones((2, 2), np.uint8))
    mask = cv2.morphologyEx(mask, cv2.MORPH_CLOSE, np.ones((3, 3), np.uint8))
    # Fill pinholes (glare, engraving) but keep real openings like the trigger guard's.
    inv = 1 - mask
    n, lab, stats, _ = cv2.connectedComponentsWithStats(inv, connectivity=4)
    for i in range(1, n):
        x, y, w, h, area = stats[i]
        touches = x == 0 or y == 0 or x + w >= mask.shape[1] or y + h >= mask.shape[0]
        if not touches and area < min_hole:
            mask[lab == i] = 1
    return mask


def region_mask(shape, poly):
    m = np.zeros(shape, np.uint8)
    cv2.fillPoly(m, [np.round(np.asarray(poly, np.float32)).astype(np.int32)], 1)
    return m


def contours(mask, eps, min_area):
    """Outer outlines and their holes as [[outer, hole, ...], ...] in pixels."""
    cs, hier = cv2.findContours(mask, cv2.RETR_CCOMP, cv2.CHAIN_APPROX_NONE)
    out = []
    if hier is None:
        return out
    hier = hier[0]
    for i, c in enumerate(cs):
        if hier[i][3] != -1 or cv2.contourArea(c) < min_area:
            continue
        group = [cv2.approxPolyDP(c, eps, True)[:, 0, :].astype(float).tolist()]
        j = hier[i][2]
        while j != -1:
            if cv2.contourArea(cs[j]) >= min_area * 0.25:
                group.append(cv2.approxPolyDP(cs[j], eps, True)[:, 0, :].astype(float).tolist())
            j = hier[j][0]
        out.append(group)
    return out


def lathe_profile(mask, x0, x1, axis_y, edge, step, smooth, max_r=1e9):
    """(x px, r px) along the part: the edge's distance from the bore line, per column."""
    xs, rs = [], []
    for x in range(int(x0), int(x1) + 1):
        col = np.nonzero(mask[:, x])[0]
        if col.size == 0:
            continue
        top, bot = col.min(), col.max() + 1
        if edge == "top":
            r = axis_y - top
        elif edge == "bottom":
            r = bot - axis_y
        else:
            r = (bot - top) / 2.0
        xs.append(x)
        rs.append(min(max(r, 0.5), max_r))
    if not xs:
        return []
    rs = np.convolve(np.pad(rs, smooth, mode="edge"), np.ones(2 * smooth + 1) / (2 * smooth + 1), mode="valid") \
        if smooth else np.asarray(rs)
    prof = [(xs[0], rs[0])]
    for x, r in zip(xs[1:], rs[1:]):
        if x - prof[-1][0] >= step or abs(r - prof[-1][1]) > 1.2:
            prof.append((x, float(r)))
    if prof[-1][0] != xs[-1]:
        prof.append((xs[-1], float(rs[-1])))
    return prof


def trace(name, photo, photo2=None, debug=""):
    spec = SPECS[name]
    imgs = {"main": (photo, spec)}
    if spec.get("second"):
        imgs["second"] = (photo2, spec["second"])
    out = {"weapon": name, "source": spec["source"], "parts": {}}
    dbg_layers = {}
    for key, (path, sp) in imgs.items():
        rgb, alpha = load(path, sp.get("rotate", 0.0), sp.get("flip", False))
        mask = silhouette(rgb, alpha, sp.get("thresh", 26), sp.get("min_hole", 60), sp.get("bg"))
        s = sp["px_per_mm"]
        ox, oy = sp["origin_px"]
        out.setdefault("frames", {})[key] = {"px_per_mm": s, "origin_px": [ox, oy], "rotate": sp.get("rotate", 0.0),
                                             "flip": sp.get("flip", False), "size": [rgb.shape[1], rgb.shape[0]]}

        def to_m(p):
            return [round((p[0] - ox) / s / 1000.0, 5), round(-(p[1] - oy) / s / 1000.0, 5)]

        dbg_layers[key] = (rgb, mask, [])
        for pname, part in sp["parts"].items():
            kind = part.get("kind", "extrude")
            if kind == "manual":
                continue
            rm = region_mask(mask.shape, part["region"])
            pm = mask & rm
            if part.get("solid"):  # fill everything inside (e.g. a glare hole the threshold left)
                cs, _ = cv2.findContours(pm, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_NONE)
                pm = np.zeros_like(pm)
                cv2.drawContours(pm, cs, -1, 1, -1)
            if part.get("blur"):  # smooth photo noise (wood grain, glare) off the edge
                pm = (cv2.GaussianBlur(pm.astype(np.float32), (0, 0), part["blur"]) > 0.5).astype(np.uint8)
            if kind == "extrude":
                groups = contours(pm, part.get("eps", 0.8), part.get("min_area", 30))
                out["parts"][pname] = {"kind": "extrude", "polys": [[[to_m(p) for p in ring] for ring in g] for g in groups]}
                dbg_layers[key][2].append((pname, groups, None))
            elif kind == "lathe":
                xs = [p[0] for p in part["region"]]
                prof = lathe_profile(pm, min(xs), max(xs), part["axis_y"], part.get("edge", "both"),
                                     part.get("step", 3), part.get("smooth", 1), part.get("max_r", 1e9))
                axis_z = -(part["axis_y"] - oy) / s / 1000.0
                out["parts"][pname] = {"kind": "lathe", "axis_z": round(axis_z, 5),
                                       "profile": [[round((x - ox) / s / 1000.0, 5), round(r / s / 1000.0, 5)] for x, r in prof]}
                dbg_layers[key][2].append((pname, None, (prof, part["axis_y"])))
    os.makedirs(os.path.join(HERE, "outlines"), exist_ok=True)
    path = os.path.join(HERE, "outlines", f"{name}.json")
    with open(path, "w") as f:
        json.dump(out, f, indent=None, separators=(",", ":"))
    print(f"{name}: {len(out['parts'])} parts -> {path}")
    for pname, p in out["parts"].items():
        if p["kind"] == "extrude":
            print(f"  {pname}: {len(p['polys'])} outline(s), {sum(len(r) for g in p['polys'] for r in g)} points")
        else:
            print(f"  {pname}: lathe {len(p['profile'])} stations")
    if debug:
        sheets = []
        for key, (rgb, mask, layers) in dbg_layers.items():
            base = (rgb * 0.55 + 255 * 0.45).astype(np.uint8)
            base[mask > 0] = (base[mask > 0] * 0.8).astype(np.uint8)
            im = Image.fromarray(base)
            d = ImageDraw.Draw(im)
            for i, (pname, groups, lathe) in enumerate(layers):
                col = tuple(int(c) for c in (np.array([(i * 97) % 255, (i * 57 + 120) % 255, (i * 151 + 60) % 255])))
                if groups:
                    for g in groups:
                        for ring in g:
                            d.line([tuple(p) for p in ring] + [tuple(ring[0])], fill=col, width=1)
                    x, y = groups[0][0][0]
                    d.text((x, y - 10), pname, fill=col)
                if lathe:
                    prof, ay = lathe
                    d.line([(x, ay - r) for x, r in prof], fill=col, width=1)
                    d.line([(x, ay + r) for x, r in prof], fill=col, width=1)
                    d.line([(prof[0][0], ay), (prof[-1][0], ay)], fill=col, width=1)
                    d.text((prof[0][0], ay - prof[0][1] - 12), pname, fill=col)
            sp = imgs[key][1]
            for pname, part in sp["parts"].items():
                if "region" in part and part.get("kind", "extrude") != "manual":
                    d.line([tuple(p) for p in part["region"]] + [tuple(part["region"][0])], fill=(255, 0, 255), width=1)
            ox, oy = sp["origin_px"]
            d.ellipse((ox - 4, oy - 4, ox + 4, oy + 4), outline=(255, 0, 0), width=2)
            sheets.append(im)
        w = max(s.size[0] for s in sheets)
        h = sum(s.size[1] for s in sheets)
        sheet = Image.new("RGB", (w, h), "white")
        y = 0
        for s in sheets:
            sheet.paste(s, (0, y))
            y += s.size[1]
        sheet.save(debug)
        print("debug:", debug)


def overlay(render, photo, out, rotate=0.0, flip=False):
    """The model's outline (an orthographic side render at the photo's scale, build.py --overlay) in red
    over the photo, the model's area tinted: the photo match."""
    rgb, _ = load(photo, rotate, flip)
    a = np.asarray(Image.open(render).convert("RGBA"))[:, :, 3] > 127
    h, w = min(a.shape[0], rgb.shape[0]), min(a.shape[1], rgb.shape[1])
    a, img = a[:h, :w], rgb[:h, :w].copy()
    edge = a & ~(np.roll(a, 1, 0) & np.roll(a, -1, 0) & np.roll(a, 1, 1) & np.roll(a, -1, 1))
    edge = cv2.dilate(edge.astype(np.uint8), np.ones((2, 2), np.uint8)) > 0
    img[a] = img[a] * 0.8 + np.array([0, 90, 140]) * 0.2
    img[edge] = (255, 0, 0)
    Image.fromarray(img.astype(np.uint8)).save(out)
    print("overlay:", out)


if __name__ == "__main__":
    if len(sys.argv) > 1 and sys.argv[1] == "overlay":
        ap = argparse.ArgumentParser()
        ap.add_argument("cmd")
        ap.add_argument("render")
        ap.add_argument("--photo", required=True)
        ap.add_argument("--out", required=True)
        ap.add_argument("--rotate", type=float, default=0.0)
        a = ap.parse_args()
        overlay(a.render, a.photo, a.out, a.rotate)
        sys.exit(0)
    ap = argparse.ArgumentParser()
    ap.add_argument("weapon")
    ap.add_argument("--photo", required=True)
    ap.add_argument("--photo2", default=None)
    ap.add_argument("--debug", default="")
    a = ap.parse_args()
    trace(a.weapon, a.photo, a.photo2, a.debug)
