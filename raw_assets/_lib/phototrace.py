"""Photo tracing helpers (no Blender): turn a side photo of a gun into part outlines.

Used by the pistols' trace.py scripts (raw_assets/weapons/pistol_57, glock22). The
photo is segmented from its plain background; every part is the photo's own
silhouette inside a region drawn round that part (pixel polygons read off zoomed,
gridded crops of the photo), and its outline is written in photo pixels to an
outline.json next to the build script, which turns pixels into millimetres.

Needs numpy, Pillow and OpenCV (`pip install opencv-python-headless`).
"""
import json

import cv2
import numpy as np
from PIL import Image, ImageDraw


def load(path, rotate=0.0):
    """RGB float image (alpha composited over white) and its alpha (or None)."""
    im = Image.open(path)
    alpha = None
    if im.mode in ("RGBA", "LA", "P"):
        im = im.convert("RGBA")
        alpha = np.asarray(im)[:, :, 3].copy()
    rgb = np.asarray(im.convert("RGB")).astype(np.float32)
    if alpha is not None:
        a = alpha[:, :, None] / 255.0
        rgb = rgb * a + 255.0 * (1.0 - a)
    if rotate:
        h, w = rgb.shape[:2]
        m = cv2.getRotationMatrix2D((w / 2, h / 2), rotate, 1.0)
        rgb = cv2.warpAffine(rgb, m, (w, h), flags=cv2.INTER_CUBIC, borderValue=(255, 255, 255))
        if alpha is not None:
            alpha = cv2.warpAffine(alpha, m, (w, h), flags=cv2.INTER_LINEAR, borderValue=0)
    return rgb, alpha


def silhouette(rgb, alpha, thresh, keep_holes=1, fill=()):
    """Object mask. Every enclosed hole is filled except the `keep_holes` largest (the
    trigger guard's opening); `fill` polygons are forced solid (light parts the threshold
    reads as background: a grey button, a bright insert)."""
    if alpha is not None:
        mask = (alpha > 127).astype(np.uint8)
    else:
        d = np.sqrt(((rgb - 255.0) ** 2).sum(axis=2))
        mask = (d > thresh).astype(np.uint8)
    for poly in fill:
        cv2.fillPoly(mask, [np.round(np.asarray(poly, np.float32)).astype(np.int32)], 1)
    mask = cv2.morphologyEx(mask, cv2.MORPH_OPEN, np.ones((2, 2), np.uint8))
    mask = cv2.morphologyEx(mask, cv2.MORPH_CLOSE, np.ones((3, 3), np.uint8))
    n, lab, stats, _ = cv2.connectedComponentsWithStats(mask, connectivity=8)
    big = 1 + int(np.argmax(stats[1:, 4]))
    mask = (lab == big).astype(np.uint8)
    inv = 1 - mask
    n, lab, stats, _ = cv2.connectedComponentsWithStats(inv, connectivity=4)
    holes = []
    for i in range(1, n):
        x, y, w, h, area = stats[i]
        if x == 0 or y == 0 or x + w >= mask.shape[1] or y + h >= mask.shape[0]:
            continue
        holes.append((area, i))
    holes.sort(reverse=True)
    for _, i in holes[keep_holes:]:
        mask[lab == i] = 1
    return mask


def region_mask(shape, poly):
    m = np.zeros(shape, np.uint8)
    cv2.fillPoly(m, [np.round(np.asarray(poly, np.float32) * 4).astype(np.int32)], 1, shift=2)
    return m


def outline(mask, eps=0.7, min_area=30.0):
    """Largest outer contour of a mask (pixels, sub-pixel smoothed) and its holes."""
    m = cv2.resize(mask, None, fx=4, fy=4, interpolation=cv2.INTER_NEAREST)
    m = cv2.GaussianBlur(m.astype(np.float32), (0, 0), 2.0)
    m = (m > 0.5).astype(np.uint8)
    cs, hier = cv2.findContours(m, cv2.RETR_CCOMP, cv2.CHAIN_APPROX_NONE)
    if hier is None:
        return None, []
    hier = hier[0]
    best = max((i for i in range(len(cs)) if hier[i][3] == -1), key=lambda i: cv2.contourArea(cs[i]))
    outer = cv2.approxPolyDP(cs[best], eps * 4, True)[:, 0, :] / 4.0
    holes = []
    j = hier[best][2]
    while j != -1:
        if cv2.contourArea(cs[j]) >= min_area * 16:
            holes.append(cv2.approxPolyDP(cs[j], eps * 4, True)[:, 0, :] / 4.0)
        j = hier[j][0]
    return outer, holes


def part_outline(sil, region, minus=(), eps=0.7):
    m = sil & region_mask(sil.shape, region)
    for poly in minus:
        m &= 1 - region_mask(sil.shape, poly)
    o, h = outline(m, eps)
    return [[round(float(x), 1), round(float(y), 1)] for x, y in o], \
           [[[round(float(x), 1), round(float(y), 1)] for x, y in hh] for hh in h]


def draw_debug(rgb, parts, path, holes=None):
    im = Image.fromarray(rgb.clip(0, 255).astype(np.uint8))
    d = ImageDraw.Draw(im)
    colours = [(255, 0, 0), (0, 160, 255), (0, 200, 0), (255, 140, 0), (200, 0, 200), (0, 200, 200), (120, 60, 0)]
    for i, (name, pts) in enumerate(parts.items()):
        c = colours[i % len(colours)]
        d.line([tuple(p) for p in pts] + [tuple(pts[0])], fill=c, width=1)
        d.text(tuple(pts[0]), name, fill=c)
    for pts in holes or []:
        d.line([tuple(p) for p in pts] + [tuple(pts[0])], fill=(255, 0, 255), width=1)
    im.save(path)


def write(path, data):
    with open(path, "w") as f:
        json.dump(data, f, indent=1)
        f.write("\n")
