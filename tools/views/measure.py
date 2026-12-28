#!/usr/bin/env python3
"""Measures the fixed views (tools/views.sh) and builds before/after sheets.

    measure.py <dir> [--before <dir>] [--sheet out.jpg] [--views a,b] [--crop x,y,w,h]

Per picture, on display brightness (luma, 0-255):
  contrast  standard deviation: how far apart the lights and darks are
  edges     mean step between neighbouring pixels: fine detail and crisp edges
  dark      the level the darkest 1 % of the picture stays under
  bright    the level the brightest 1 % is over
  black     share of pixels that are pure black (no channel over 3), in %
and what the frame cost, from the capture's own cost_<map>.json: draw calls,
thousands of triangles, texture and video memory (MB, desktop formats).
Measurements go to <dir>/measure.json. With --before, compare the original
RGB pixels before any resizing or JPEG compression in <dir>/differences.json.
"""
import argparse
import glob
import json
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFont

KEYS = ["contrast", "edges", "dark", "bright", "black"]
COSTS = ["draws", "ktris", "texture_mb", "video_mb"]


def luma(a):
    return a[..., 0] * 0.2126 + a[..., 1] * 0.7152 + a[..., 2] * 0.0722


def measure(path):
    a = np.asarray(Image.open(path).convert("RGB"), np.float32)
    y = luma(a)
    gx = np.abs(np.diff(y, axis=1))[:-1]
    gy = np.abs(np.diff(y, axis=0))[:, :-1]
    return {
        "contrast": float(y.std()),
        "edges": float((gx + gy).mean()),
        "dark": float(np.percentile(y, 1)),
        "bright": float(np.percentile(y, 99)),
        "black": float((a.max(-1) <= 3).mean() * 100.0),
    }


def costs(d):
    """What each view's frame cost ({} for captures from before this was written)."""
    out = {}
    for p in glob.glob(os.path.join(d, "cost_*.json")):
        out.update(json.load(open(p)))
    return out


def differences(before, after, names):
    """Per-view evidence. Animated views can vary even between identical builds."""
    report = {}
    exact = 0
    for name in names:
        source = os.path.join(before, name)
        if not os.path.isfile(source):
            report[name] = {"skipped": "no baseline"}
            continue
        a = np.asarray(Image.open(source).convert("RGB"), np.int16)
        b = np.asarray(Image.open(os.path.join(after, name)).convert("RGB"), np.int16)
        if a.shape != b.shape:
            report[name] = {"skipped": "different image sizes"}
            continue
        delta = np.abs(a - b)
        changed = int(np.count_nonzero(np.any(delta, axis=2)))
        exact += changed == 0
        report[name] = {
            "pixels": a.shape[0] * a.shape[1],
            "changed_pixels": changed,
            "mean_abs_rgb": float(delta.mean()),
            "max_channel_delta": int(delta.max()),
        }
    with open(os.path.join(after, "differences.json"), "w") as f:
        json.dump(report, f, indent=1, sort_keys=True)
    skipped = sum("skipped" in row for row in report.values())
    print(f"RGB comparison of {len(names)} views, {exact} pixel-exact, {skipped} skipped. See differences.json")


def font(size):
    for p in ("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",):
        if os.path.exists(p):
            return ImageFont.truetype(p, size)
    return ImageFont.load_default()


def label(img, text):
    d = ImageDraw.Draw(img)
    f = font(15)
    box = d.textbbox((0, 0), text, font=f)
    d.rectangle((0, 0, box[2] + 12, box[3] + 8), fill=(0, 0, 0))
    d.text((6, 3), text, font=f, fill=(255, 255, 255))
    return img


def sheet(out, dirs, names, crop=None, width=640, columns=1, tags=("before", "after"), limit=390_000):
    """One row per view (or several across), one picture per directory."""
    rows = []
    for name in names:
        cells = []
        for i, d in enumerate(dirs):
            im = Image.open(os.path.join(d, name)).convert("RGB")
            if crop:
                x, y, w, h = crop
                im = im.crop((x, y, x + w, y + h))
            im = im.resize((width, round(im.height * width / im.width)), Image.LANCZOS)
            cells.append(label(im, "%s  %s" % (name[:-4].replace("_", " "), tags[i] if i < len(tags) else "")))
        row = Image.new("RGB", (width * len(cells), cells[0].height))
        for i, c in enumerate(cells):
            row.paste(c, (i * width, 0))
        rows.append(row)
    lines = []
    for i in range(0, len(rows), columns):
        part = rows[i:i + columns]
        line = Image.new("RGB", (part[0].width * columns, part[0].height))
        for k, r in enumerate(part):
            line.paste(r, (k * r.width, 0))
        lines.append(line)
    full = Image.new("RGB", (lines[0].width, sum(l.height for l in lines)))
    y = 0
    for l in lines:
        full.paste(l, (0, y))
        y += l.height
    for q in range(90, 30, -6):
        full.save(out, quality=q, optimize=True, progressive=True)
        if os.path.getsize(out) <= limit:
            break
    print("sheet: %s (%d kB)" % (out, os.path.getsize(out) // 1024))


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("dir")
    ap.add_argument("--before")
    ap.add_argument("--sheet")
    ap.add_argument("--views", default="")
    ap.add_argument("--crop", default="")
    ap.add_argument("--width", type=int, default=480)
    ap.add_argument("--columns", type=int, default=2)
    ap.add_argument("--limit", type=int, default=390_000)
    ap.add_argument("--tags", default="before,after")
    ap.add_argument("--also", action="append", default=[], help="more directories for the sheet")
    args = ap.parse_args()
    names = sorted(os.path.basename(p) for p in glob.glob(os.path.join(args.dir, "*_*.png")))
    if args.views:
        names = [n for n in names if any(v in n for v in args.views.split(","))]
    spent = costs(args.dir)
    now = {n: measure(os.path.join(args.dir, n)) | spent.get(n, {}) for n in names}
    json.dump(now, open(os.path.join(args.dir, "measure.json"), "w"), indent=1, sort_keys=True)
    was = {}
    if args.before:
        differences(args.before, args.dir, names)
        both = [n for n in names if os.path.exists(os.path.join(args.before, n))]
        spent = costs(args.before)
        was = {n: measure(os.path.join(args.before, n)) | spent.get(n, {}) for n in both}
    keys = KEYS + [k for k in COSTS if now and all(k in now[n] for n in names)]
    print("%-26s" % "" + "".join("%18s" % k for k in keys))
    for group in sorted({n.split("_")[0] for n in names}) + ["all"]:
        mine = [n for n in names if group == "all" or n.startswith(group + "_")]
        for n in ([] if group == "all" else mine) + [None]:
            pick = mine if n is None else [n]
            cells = ""
            for k in keys:
                v = float(np.mean([now[x][k] for x in pick]))
                old = [was[x][k] for x in pick if k in was.get(x, {})]
                note = ""
                if len(old) == len(pick):
                    o = float(np.mean(old))
                    if k in ["contrast", "edges"] + COSTS:
                        note = "%+.0f%%" % (100.0 * (v / o - 1.0)) if o else ""
                    else:
                        note = "%+.1f" % (v - o)
                cells += "%11.2f %6s" % (v, note)
            print("%-26s" % ("= " + group if n is None else n[:-4]) + cells)
    if args.sheet and args.before:
        crop = [int(x) for x in args.crop.split(",")] if args.crop else None
        sheet(args.sheet, [args.before] + args.also + [args.dir], [n for n in names if n in was], crop,
              args.width, args.columns, args.tags.split(","), args.limit)


if __name__ == "__main__":
    main()
