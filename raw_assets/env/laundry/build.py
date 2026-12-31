"""Material library for Spin Cycle, the back-street laundry (map 6, owner 2026-12-31).

Same contract as ../materials/build.py and ../jungle/build.py: one texture array for the map
(albedo + emission, normal, ORM), layer index and tile size in materials.json, read by envkit
and the level's shader.

Owner: "a rustic Chinatown laundry aesthetic, like low income, ghetto, not this like orange and
teal techno laundry". So nothing here is new and nothing is drawn from nothing:

  - Brick, limewash, peeling paint, worn concrete, quarry tile, old boards, rusted enamel,
    shutters, tin, linen and sacking are photo-scanned CC0 sets from Poly Haven (1k: diffuse,
    OpenGL normal, ARM), regraded to sit together. Downloaded into _cache/ on first run (not
    committed; CREDITS.md lists every set).
  - `scans_a/b/c` hold the textures of the second-hand furniture models.py cut down.
  - `signs` and `cloth` are painted here, on top of those scans: brush lettering on limewashed
    brick, stencilled numbers on rusted enamel, a red paper couplet, a price list, tickets, brown
    paper parcels, shirts, the hotel's sheets, red-white-blue nylon. Paint wears off where the
    scan is rough. Fonts: Yuji Boku, LXGW WenKai TC, Saira Stencil One, Noto TC (SIL OFL) and
    Permanent Marker (Apache 2.0), raw_assets/env/fonts.
  - A few layers are cut out of the Chinatown array (galvanised steel, glass, lamps...).

Run, after models.py:  /opt/bpy-venv/bin/python raw_assets/env/laundry/build.py [--size 1024]
Writes assets/env/laundry/laundry_{albedo,normal,orm}.webp + materials.json, and contact sheets
in raw_assets/env/laundry/_cache/.
"""
import json
import math
import os
import subprocess
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", "..", ".."))
sys.path.insert(0, os.path.join(HERE, "..", "..", "_lib"))
from cjk import FontSet  # noqa: E402
from texsynth import Synth  # noqa: E402

S = int(sys.argv[sys.argv.index("--size") + 1]) if "--size" in sys.argv else 1024
OUT = os.path.join(ROOT, "assets", "env", "laundry")
CACHE = os.path.join(HERE, "_cache")
WORLD = os.path.join(ROOT, "assets", "env", "world")

REUSED = ["emissive", "lantern", "glass", "plastic", "paint_metal", "galv", "grate", "cardboard", "wallpaper"]


# ===================================================================== grades

def grade(gain=1.0, sat=1.0, gamma=1.0, tint=(1, 1, 1)):
    def g(a):
        a = np.clip(a, 0, 1) ** gamma
        m = a.mean(-1, keepdims=True)
        return np.clip((m + (a - m) * sat) * gain * np.array(tint, np.float32), 0, 1)
    return g


def jade(a):
    """The scan's paint is pink. Old Hong Kong stairwells are this green; the bare plaster stays grey."""
    m = a.mean(-1, keepdims=True)
    paint = np.clip((a[..., :1] - a[..., 1:2]) * 7.0 - 0.35, 0, 1)
    green = m * np.array([0.84, 1.03, 0.88], np.float32) * 0.92
    bare = (m + (a - m) * 0.6) * np.array([1.04, 1.0, 0.92], np.float32)
    return np.clip(bare * (1 - paint) + green * paint, 0, 1)


def old_enamel(a):
    """Pale stove enamel gone at the edges: the scan's orange bloom pulled back to brown stains and pits."""
    sat = a.max(-1, keepdims=True) - a.min(-1, keepdims=True)
    rust = np.clip((sat - 0.30) / 0.42, 0, 1) ** 1.5
    m = a.mean(-1, keepdims=True)
    pale = np.clip(0.60 + (m - 0.6) * 0.5, 0, 1) * np.array([1.12, 1.09, 0.98], np.float32)
    brown = np.clip(m, 0, 1) * np.array([0.92, 0.60, 0.38], np.float32) * 0.92
    return np.clip(pale * (1 - rust) + brown * rust, 0, 1)


def neutral(level=0.5, gamma=1.0, weave=1.0):
    """Tintable: grey round `level`, so the vertex colour sets the hue. weave: how much of the thread shows."""
    def g(a):
        lum = np.clip(a.mean(-1, keepdims=True), 0, 1) ** gamma
        lum = lum.mean() + (lum - lum.mean()) * weave
        return np.clip(lum / max(float(lum.mean()), 1e-3) * level, 0, 1).repeat(3, -1)
    return g


# name -> (Poly Haven asset, tile size in metres, tintable, grade)
SCANS = {
    "brick": ("red_brick_plaster_patch_02", 2.4, False, grade(0.80, 0.86)),
    "plasterbrick": ("damaged_plaster", 3.0, False, grade(0.92, 0.80, tint=(1.0, 0.98, 0.92))),
    "limewash": ("painted_worn_brick", 2.4, False, grade(1.0, 0.62, tint=(1.02, 1.0, 0.95))),
    "jade": ("peeling_painted_wall", 2.2, False, jade),
    "floor": ("concrete_floor_damaged_01", 3.2, False, grade(1.32, 0.62, 0.95)),
    "concrete": ("dirty_concrete", 3.0, False, grade(0.80, 0.70)),
    "checker": ("floor_tiles_06", 2.0, False, grade(0.92, 0.75, tint=(1.0, 0.99, 0.93))),
    "quarry": ("dirty_tiles", 2.4, False, grade(0.86, 0.36, tint=(1.03, 0.98, 0.92))),
    "whitetile": ("long_white_tiles", 1.6, False, grade(0.94, 0.9)),
    "planks": ("weathered_brown_planks", 2.0, False, grade(1.12, 0.95)),
    "boards": ("dark_wooden_planks", 2.4, False, grade(1.05, 0.9)),
    "enamel": ("rusty_metal_02", 1.8, True, old_enamel),
    "flaked": ("rusty_metal_04", 1.8, True, grade(1.05, 0.9)),
    "rustsheet": ("rusty_metal_sheet", 1.6, True, grade(1.0, 0.8)),
    "shutter": ("rusty_metal_shutter", 1.6, True, grade(0.95, 0.75)),
    "tin": ("worn_corrugated_iron", 2.0, True, grade(0.92, 0.95)),
    "linen": ("rough_linen", 1.0, True, neutral(0.80, 0.6, 0.4)),
    "hessian": ("hessian_230", 0.6, True, grade(0.95, 0.9)),
}


def curl(url, path):
    if not os.path.exists(path):
        os.makedirs(os.path.dirname(path), exist_ok=True)
        subprocess.run(["curl", "-sf", "--retry", "3", url, "-o", path], check=True)
    return path


def fetch(asset):
    d = os.path.join(CACHE, "polyhaven", asset)
    files = json.load(open(curl("https://api.polyhaven.com/files/" + asset, os.path.join(d, "files.json"))))
    out = {}
    for key in ("Diffuse", "nor_gl", "arm"):
        v = files[key]["1k"]
        f = v.get("jpg") or v.get("png")
        out[key] = curl(f["url"], os.path.join(d, f["url"].rsplit("/", 1)[1]))
    return out


def rd(p, size, mode="RGB"):
    im = Image.open(p).convert(mode)
    if im.size != (size, size):
        im = im.resize((size, size), Image.LANCZOS)
    return np.asarray(im, np.float32) / 255


def scan_layer(name):
    asset, tile, tint, g = SCANS[name]
    f = fetch(asset)
    return dict(albedo=np.clip(g(rd(f["Diffuse"], S)), 0, 1), normal=rd(f["nor_gl"], S), orm=rd(f["arm"], S),
                emit=np.zeros((S, S), np.float32)), tile, tint


# ===================================================================== second-hand furniture

A512 = [(0, 0, 512, 512), (512, 0, 1024, 512), (0, 512, 512, 1024), (512, 512, 1024, 1024)]
A256 = [(x, y, x + 256, y + 256) for y in range(0, 1024, 256) for x in range(0, 1024, 256)]
FURNITURE = {
    "scans_a": list(zip(["vintage_day_bed", "industrial_storage_cart", "painted_wooden_cabinet", "chinese_commode"], A512)),
    "scans_b": list(zip(["old_military_compressor", "utility_box_02"], A512[:2])) + list(zip(
        ["Television_01", "worn_metal_rack", "painted_wooden_shelves", "WoodenTable_01", "hand_truck", "small_lpg_tank",
         "power_box_01", "barrel_03"], A256[8:])),
    "scans_c": list(zip(["metal_trash_can", "wicker_basket_02", "cardboard_box_01", "painted_wooden_stool", "plastic_monobloc_chair_01",
                         "wooden_bucket_02", "boombox", "trashbag", "barrel_stove", "chinese_stool", "wooden_ladder",
                         "hanging_industrial_lamp", "wooden_broom", "multi_cleaner_5_litre", "plastic_thermos", "pot_enamel_01"], A256)),
}
FADE = {"industrial_storage_cart": (0.95, 0.8), "multi_cleaner_5_litre": (0.9, 0.8), "small_lpg_tank": (0.95, 0.85)}


def furniture_layer(items):
    """Each model's own maps at 512 or 256 px, side by side."""
    alb = np.full((S, S, 3), 0.3, np.float32)
    nrm = np.zeros((S, S, 3), np.float32) + np.array([0.5, 0.5, 1.0], np.float32)
    orm = np.zeros((S, S, 3), np.float32) + np.array([1.0, 0.8, 0.0], np.float32)
    rects = {}
    for name, (x0, y0, x1, y1) in items:
        d = os.path.join(CACHE, "polyhaven", name, "textures")
        px = [v * S // 1024 for v in (x0, y0, x1, y1)]
        files = sorted(os.listdir(d))

        def pick(*keys):
            hit = [f for f in files if any(k in f.lower() for k in keys)]
            hit.sort(key=lambda f: ("glass" in f or "bristle" in f or "rust_" in f and "trash" not in f or "speaker" in f, len(f)))
            return os.path.join(d, hit[0]) if hit else None
        a = rd(pick("_diff_", "_diffuse", "_color"), px[2] - px[0])
        k, sat = FADE.get(name, (1.0, 0.92))
        alb[px[1]:px[3], px[0]:px[2]] = grade(k, sat)(a)
        n = pick("_nor_gl_")
        if n:
            nrm[px[1]:px[3], px[0]:px[2]] = rd(n, px[2] - px[0])
        o = pick("_arm_")
        if o:
            orm[px[1]:px[3], px[0]:px[2]] = rd(o, px[2] - px[0])
        rects[name] = [x0 / 1024, y0 / 1024, x1 / 1024, y1 / 1024]
    return dict(albedo=alb, normal=nrm, orm=orm, emit=np.zeros((S, S), np.float32), rects=rects)


# ===================================================================== painted sheets

class Hand:
    """A FontSet that falls back to another for characters it hasn't got."""

    def __init__(self, *families):
        self.sets = [FontSet(f) for f in families]

    def pick(self, ch):
        return next((s for s in self.sets if ch == " " or s.has(ch)), self.sets[-1])

    def width(self, text, size, tr=0.0):
        return sum(self.pick(c).advance(c, size) for c in text) + tr * size * max(0, len(text) - 1)

    def draw(self, d, xy, text, size, fill, vertical=False, tr=0.0, rng=None, jitter=0.0):
        """Centred on xy; jitter moves and turns each letter the way a hand does."""
        x, y = xy
        size = int(size)
        if vertical:
            step = size * (1 + tr)
            y -= step * (len(text) - 1) / 2
        else:
            x -= self.width(text, size, tr) / 2
        for c in text:
            s = self.pick(c)
            adv = s.advance(c, size)
            if c != " ":
                jx, jy = (rng.uniform(-jitter, jitter, 2) * size) if rng is not None and jitter else (0, 0)
                if vertical:
                    d.text((x + jx, y + jy), c, font=s.font(c, size), fill=fill, anchor="mm")
                else:
                    d.text((x + adv / 2 + jx, y + jy), c, font=s.font(c, size), fill=fill, anchor="mm")
            if vertical:
                y += size * (1 + tr)
            else:
                x += adv + tr * size


BRUSH = Hand("brush", "hand", "serif")
KAI = Hand("hand", "sans")
PRINT = Hand("sans", "hand")
SONG = Hand("serif", "hand")
STENCIL = Hand("stencil", "sans")
MARKER = Hand("marker", "hand")
SS = 2


class Sheet:
    """An atlas painted on real surfaces. Coordinates are 0..1024, whatever the output size."""

    def __init__(self, seed, layers):
        self.rng = np.random.default_rng(seed)
        self.syn = Synth(S, 1.0, seed)
        self.layers = layers
        self.alb = np.full((S, S, 3), 0.2, np.float32)
        self.nrm = np.zeros((S, S, 3), np.float32) + np.array([0.5, 0.5, 1.0], np.float32)
        self.orm = np.zeros((S, S, 3), np.float32) + np.array([1.0, 0.85, 0.0], np.float32)
        self.emit = np.zeros((S, S), np.float32)
        self.rects = {}
        self.wearmap = self.syn.noise(beta=1.7, fmin=6)
        self.fine = self.syn.noise(beta=0.8, fmin=60)
        self.cloudy = self.syn.noise(beta=2.6, fmin=2)

    def sl(self, r):
        a = [int(round(v * S / 1024)) for v in r]
        return slice(a[1], a[3]), slice(a[0], a[2])

    def ground(self, name, r, scan=None, metres=1.0, col=(1, 1, 1), offset=(0, 0), flat=None, rough=0.85, turn=False):
        """Fill rect r with a scan (metres = how much of it the rect's width shows) or a flat colour."""
        if name:
            self.rects[name] = [r[0] / 1024, r[1] / 1024, r[2] / 1024, r[3] / 1024]
        ys, xs = self.sl(r)
        h, w = ys.stop - ys.start, xs.stop - xs.start
        if scan:
            L, tile = self.layers[scan]
            px = metres / tile * S / w  # source texels per texel here
            yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
            if turn:
                xx, yy = yy, xx
            c = [(yy * px + offset[1] * S) % S, (xx * px + offset[0] * S) % S]

            def smp(a):
                if px > 1.5:
                    a = ndimage.gaussian_filter(a, (px / 2.5, px / 2.5, 0), mode="wrap")
                return np.stack([ndimage.map_coordinates(a[..., i], c, order=1, mode="wrap") for i in range(a.shape[2])], -1)
            self.alb[ys, xs] = np.clip(smp(L["albedo"]) * np.array(col, np.float32), 0, 1)
            self.nrm[ys, xs] = smp(L["normal"])
            self.orm[ys, xs] = smp(L["orm"])
        else:
            self.alb[ys, xs] = np.array(flat, np.float32)
            self.nrm[ys, xs] = (0.5, 0.5, 1.0)
            self.orm[ys, xs] = (1.0, rough, 0.0)
        self.emit[ys, xs] = 0

    def paint(self, r, fn, wear=0.3, rough=0.55, metal=0.0, opacity=1.0, flatten=0.35, emit=0.0, ragged=0.0):
        """fn(draw, w, h) draws RGBA in local 1024-grid units × SS; wear scrapes it off in patches."""
        ys, xs = self.sl(r)
        h, w = ys.stop - ys.start, xs.stop - xs.start
        k = SS * S / 1024
        im = Image.new("RGBA", (int((r[2] - r[0]) * k), int((r[3] - r[1]) * k)), (0, 0, 0, 0))
        fn(ImageDraw.Draw(im), (r[2] - r[0]) * k, (r[3] - r[1]) * k)
        a = np.asarray(im, np.float32) / 255
        al = a[..., 3]
        # colour bleeds under the edge, so the alpha blend doesn't pick up black
        solid = al > 0.5
        if solid.any() and not solid.all():
            idx = ndimage.distance_transform_edt(~solid, return_distances=False, return_indices=True)
            a = a[idx[0], idx[1]]
        if ragged:
            n = Synth(max(al.shape), 1.0, int(self.rng.integers(1 << 30)))
            dx, dy = n.noise(beta=1.6, fmin=24)[:al.shape[0], :al.shape[1]] * ragged * SS, n.noise(beta=1.6, fmin=24)[:al.shape[0], :al.shape[1]] * ragged * SS
            yy, xx = np.mgrid[0:al.shape[0], 0:al.shape[1]]
            al = ndimage.map_coordinates(al, [yy + dy, xx + dx], order=1, mode="nearest")
        small = Image.fromarray((np.clip(a[..., :3], 0, 1) * 255).astype(np.uint8)).resize((w, h), Image.LANCZOS)
        col = np.asarray(small, np.float32) / 255
        al = np.asarray(Image.fromarray((np.clip(al, 0, 1) * 255).astype(np.uint8)).resize((w, h), Image.LANCZOS), np.float32) / 255
        lum = self.alb[ys, xs].mean(-1)
        lum = (lum - lum.mean()) / (lum.std() + 1e-3)
        edge = self.wearmap[ys, xs] * 0.8 + self.fine[ys, xs] * 0.35 + lum * -0.35
        keep = 1 - Synth.smooth(1.9 - wear * 3.2, 2.5 - wear * 3.2, edge) if wear > 0 else 1.0
        al = al * keep * opacity
        A = al[..., None]
        shade = np.clip(1 + lum * 0.07, 0.75, 1.2)[..., None]
        self.alb[ys, xs] = np.clip(self.alb[ys, xs] * (1 - A) + col * shade * A, 0, 1)
        flat = np.array([0.5, 0.5, 1.0], np.float32)
        self.nrm[ys, xs] = self.nrm[ys, xs] * (1 - A * flatten) + flat * A * flatten
        self.orm[ys, xs, 1] = self.orm[ys, xs, 1] * (1 - al) + rough * al
        self.orm[ys, xs, 2] = self.orm[ys, xs, 2] * (1 - al) + metal * al
        if emit:
            self.emit[ys, xs] = np.maximum(self.emit[ys, xs], al * emit)
        return al

    def grime(self, r, amount=0.4, edge=0.5, runs=0.0, col=(0.16, 0.12, 0.08)):
        """Hand dirt toward the edges and clouds of it elsewhere; water runs down from the top."""
        ys, xs = self.sl(r)
        h, w = ys.stop - ys.start, xs.stop - xs.start
        yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
        d = np.minimum(np.minimum(xx, w - xx), np.minimum(yy, h - yy)) / max(min(w, h), 1)
        m = np.clip(self.cloudy[ys, xs] * 0.35 + 0.15, 0, 1) * amount + np.clip(1 - d * 7, 0, 1) ** 2 * edge
        if runs:
            top = Synth.smooth(1.0, 2.2, self.syn.noise(beta=1.0, fmin=20, aniso=(1, 0.04))[ys, xs])
            m = m + top * runs * np.linspace(1, 0.15, h)[:, None]
        m = np.clip(m, 0, 0.92)[..., None]
        self.alb[ys, xs] = self.alb[ys, xs] * (1 - m) + self.alb[ys, xs] * np.array(col, np.float32) * 1.6 * m + np.array(col, np.float32) * 0.15 * m

    def creases(self, r, depth=0.0012, freq=4, seed_n=3):
        """Fold lines in paper: lit on one side, dark on the other, and in the normals."""
        ys, xs = self.sl(r)
        h, w = ys.stop - ys.start, xs.stop - xs.start
        hm = np.zeros((h, w), np.float32)
        for _ in range(seed_n):
            hor = self.rng.random() < 0.5
            t = self.rng.uniform(0.2, 0.8) * (h if hor else w)
            yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
            v = (yy if hor else xx) - t + (xx if hor else yy) * self.rng.uniform(-0.05, 0.05)
            hm += np.exp(-np.abs(v) / 2.2) * self.rng.choice([-1, 1])
        gy, gx = np.gradient(hm)
        self.alb[ys, xs] = np.clip(self.alb[ys, xs] * (1 + (gx - gy)[..., None] * 0.22), 0, 1)
        self.nrm[ys, xs] = np.clip(self.nrm[ys, xs] + np.stack([-gx, gy, np.zeros_like(gx)], -1) * 0.25, 0, 1)

    def done(self):
        return dict(albedo=self.alb, normal=self.nrm, orm=self.orm, emit=self.emit, rects=self.rects)


RED = (150, 22, 18)
INK = (26, 22, 20)
FADED = (172, 58, 44)
NAVY = (34, 48, 84)
CREAM = (226, 214, 184)


def u(v):
    return v * SS * S / 1024


def drips(d, rng, xs, y, length, col, w=5):
    for x in xs:
        L = rng.uniform(0.3, 1.0) * length
        d.line([(u(x), u(y)), (u(x), u(y + L))], fill=col, width=int(u(w)))
        d.ellipse([u(x - w * 0.7), u(y + L - w * 0.7), u(x + w * 0.7), u(y + L + w)], fill=col)


def signs(layers):
    """Everything somebody lettered, printed or pinned up."""
    s = Sheet(71, layers)
    rng = s.rng

    def rule(d, x0, y0, x1, y1, col, w=2):
        d.line([(u(x0), u(y0)), (u(x1), u(y1))], fill=col, width=max(1, int(u(w))))

    # --- the shop's name, painted straight onto the brick years ago (6.4 m × 1.6 m)
    r = (0, 0, 768, 192)
    s.ground("name_wall", r, "limewash", 6.4, offset=(0.1, 0.3))
    s.paint(r, lambda d, w, h: d.rectangle([u(6), u(6), w - u(6), h - u(6)], fill=(196, 178, 132, 255)), wear=0.36, opacity=0.8)

    def nm(d, w, h):
        d.rectangle([u(14), u(14), w - u(14), h - u(14)], outline=RED + (255,), width=int(u(4)))
        BRUSH.draw(d, (w * 0.5, h * 0.42), "永記洗衣", u(108), RED + (255,), tr=0.32, rng=rng, jitter=0.012)
        PRINT.draw(d, (w * 0.5, h * 0.86), "WING KEE LAUNDRY   EST. 1961", u(21), NAVY + (255,), tr=0.14)
    s.paint(r, nm, wear=0.34, ragged=0.5)
    s.grime(r, 0.35, 0.15, runs=0.35)

    # --- numbers on the washer banks: brushed onto rusted enamel, with runs
    for i, (n, x) in enumerate((("01", 768), ("02", 0), ("03", 256))):
        r = (768, 0, 1024, 256) if i == 0 else (x, 192, x + 256, 448)
        s.ground("n" + n, r, {"01": "rustsheet", "02": "enamel", "03": "flaked"}[n], 1.3, offset=(0.2 + i * 0.3, 0.1 * i), col=(1.05, 1.05, 1.0))
        c = {"01": (232, 222, 190), "02": (158, 20, 16), "03": (232, 222, 190)}[n]

        def num(d, w, h, n=n, c=c):
            MARKER.draw(d, (w * 0.5, h * 0.47), n, u(158), c + (255,), tr=-0.02)
            drips(d, rng, (72, 94, 170, 192), 172, 58, c + (255,), 4)
        s.paint(r, num, wear=0.24, ragged=1.2, rough=0.42)

    # --- trade boards: old planks, cream paint, brush lettering
    boards = (("b_intake", "收衣", "INTAKE", RED), ("b_press", "熨衣", "PRESSING", NAVY), ("b_fold", "摺衣", "FOLDING", (30, 84, 58)),
              ("b_dispatch", "出貨", "DISPATCH", RED), ("b_boiler", "鍋爐", "BOILER", INK), ("b_pickup", "取衣", "PICK UP", NAVY))
    for i, (nme, han, lat, c) in enumerate(boards):
        x, y = 512 + (i % 2) * 256, 256 + (i // 2) * 96
        r = (x, y, x + 256, y + 96)
        s.ground(nme, r, "planks", 1.5, offset=(0.13 * i, 0.21 * i))
        s.paint(r, lambda d, w, h: d.rectangle([0, 0, w, h], fill=CREAM + (255,)), wear=0.30, opacity=0.92)

        def bd(d, w, h, han=han, lat=lat, c=c):
            BRUSH.draw(d, (w * 0.33, h * 0.5), han, u(62), c + (255,), tr=0.06, rng=rng, jitter=0.02)
            STENCIL.draw(d, (w * 0.79, h * 0.52), lat, u(19 if len(lat) < 8 else 16.5), c + (255,), tr=0.03)
        s.paint(r, bd, wear=0.26, ragged=0.4)
        s.grime(r, 0.3, 0.5)

    # --- debts: red paint thrown and brushed on the plaster by the people who collect
    r = (0, 448, 512, 640)
    # the same piece of the scan that's on the wall behind it (levels/laundry/build.py, DEBT): it reads as paint
    s.ground("debt", r, "plasterbrick", 3.4, offset=(0.4, 0.8875))

    def debt(d, w, h):
        BRUSH.draw(d, (w * 0.5, h * 0.42), "欠債還錢", u(112), (168, 14, 12, 255), tr=0.02, rng=rng, jitter=0.05)
        for x, yv in ((70, 118), (118, 112), (190, 122), (238, 116), (330, 120), (392, 112), (446, 118)):
            drips(d, rng, (x,), yv, 66, (168, 14, 12, 255), 3.5)
        for _ in range(46):
            x, yv, q = rng.uniform(20, 500), rng.uniform(8, 184), rng.uniform(0.8, 4.5)
            d.ellipse([u(x - q), u(yv - q), u(x + q), u(yv + q)], fill=(168, 14, 12, 255))
    s.paint(r, debt, wear=0.10, ragged=1.3, rough=0.4)

    # --- the price list: hand-written on a sheet of painted ply, prices taped over
    r = (512, 544, 768, 800)
    s.ground("prices", r, "planks", 1.2, offset=(0.5, 0.4), col=(0.5, 0.45, 0.4))
    s.paint(r, lambda d, w, h: d.rectangle([u(8), u(8), w - u(8), h - u(8)], fill=(232, 226, 206, 255)), wear=0.16)

    def pl(d, w, h):
        BRUSH.draw(d, (w * 0.5, u(34)), "價目表", u(40), RED + (255,), tr=0.25, rng=rng, jitter=0.02)
        rows = (("恤衫", "SHIRT", "2.25"), ("西褲", "TROUSERS", "4.00"), ("床單", "SHEET", "3.50"), ("檯布", "TABLECLOTH", "5.00"),
                ("被套", "QUILT COVER", "6.00"), ("毛巾 每磅", "TOWELS / LB", "1.10"))
        for i, (a, b, c) in enumerate(rows):
            y = 74 + i * 27
            KAI.draw(d, (u(62), u(y)), a, u(21), INK + (255,), rng=rng, jitter=0.03)
            PRINT.draw(d, (u(146), u(y + 2)), b, u(11), INK + (255,))
            MARKER.draw(d, (u(218), u(y)), c, u(19), (150, 22, 18, 255) if i in (1, 4) else INK + (255,), rng=rng, jitter=0.03)
            rule(d, 20, y + 14, 236, y + 14, (90, 80, 70, 120), 1)
        MARKER.draw(d, (w * 0.5, u(240)), "CASH ONLY  只收現金", u(15), RED + (255,))
    s.paint(r, pl, wear=0.0, rough=0.6)
    s.grime(r, 0.25, 0.35, runs=0.2)

    # --- paper: notices, the calendar, a drawing, tickets, the two manifests
    def paper(name, r, col, fn, wear=0.0, crease=2, grime=0.22):
        s.ground(name, r, flat=np.array(col) / 255.0, rough=0.9)
        s.paint(r, fn, wear=wear, rough=0.88, flatten=0)
        s.creases(r, seed_n=crease)
        s.grime(r, grime, 0.35)

    def broken(d, w, h):
        MARKER.draw(d, (w * 0.5, h * 0.36), "壞", u(66), (170, 24, 18, 255))
        KAI.draw(d, (w * 0.5, h * 0.72), "機壞勿用", u(23), INK + (255,), rng=rng, jitter=0.03)
        MARKER.draw(d, (w * 0.5, h * 0.89), "BROKEN", u(17), INK + (255,))
    paper("broken", (768, 544, 896, 704), (206, 178, 132), broken)

    def calendar(d, w, h):
        d.rectangle([0, 0, w, h * 0.30], fill=RED + (255,))
        BRUSH.draw(d, (w * 0.5, h * 0.15), "福", u(36), (222, 178, 80, 255))
        KAI.draw(d, (w * 0.5, h * 0.38), "十二月 DEC", u(15), RED + (255,))
        PRINT.draw(d, (w * 0.5, h * 0.62), "31", u(62), RED + (255,), tr=-0.03)
        KAI.draw(d, (w * 0.5, h * 0.88), "三十一日", u(15), INK + (255,))
    paper("calendar", (896, 544, 1024, 704), (232, 226, 210), calendar, crease=0)

    def rota(d, w, h):
        KAI.draw(d, (w * 0.5, u(20)), "夜班 NIGHT SHIFT", u(12.5), NAVY + (255,))
        for i in range(6):
            rule(d, 8, 38 + i * 15, 120, 38 + i * 15, (60, 70, 110, 140), 1)
        for x in (44, 72, 98):
            rule(d, x, 38, x, 113, (60, 70, 110, 140), 1)
        for i, nm2 in enumerate(("阿明", "阿龍", "阿永", "阿平", "小明")):
            KAI.draw(d, (u(26), u(46 + i * 15)), nm2, u(12), INK + (255,), rng=rng, jitter=0.05)
            for x in (58, 85, 110):
                if rng.random() < 0.62:
                    MARKER.draw(d, (u(x), u(46 + i * 15)), "x", u(11), (150, 24, 20, 255))
    paper("rota", (768, 704, 896, 832), (226, 222, 204), rota)

    def kid(d, w, h):
        house = [(20, 100), (20, 62), (50, 36), (80, 62), (80, 100)]
        d.line([(u(a), u(b)) for a, b in house + house[:1]], fill=(196, 40, 34, 255), width=int(u(3)))
        d.ellipse([u(96), u(10), u(116), u(30)], outline=(226, 160, 30, 255), width=int(u(3)))
        for x, c, hh in ((92, (40, 70, 160, 255), 22), (106, (190, 60, 120, 255), 20), (118, (40, 120, 70, 255), 13)):
            d.ellipse([u(x - 4), u(98 - hh - 10), u(x + 4), u(98 - hh - 2)], outline=c, width=int(u(2)))
            for a, b in (((x, 98 - hh), (x, 90)), ((x, 90), (x - 4, 102)), ((x, 90), (x + 4, 102)), ((x - 6, 96 - hh + 6), (x + 6, 96 - hh + 6))):
                d.line([(u(a[0]), u(a[1])), (u(b[0]), u(b[1]))], fill=c, width=int(u(2)))
        KAI.draw(d, (u(52), u(116)), "我的家", u(15), (60, 60, 160, 255), rng=rng, jitter=0.08)
    paper("drawing", (896, 704, 1024, 832), (236, 234, 224), kid, crease=1, grime=0.12)

    def manifest(d, w, h, secret):
        KAI.draw(d, (w * 0.5, u(18)), "金龍大酒店 貨單", u(15), (120, 24, 20, 255))
        rows = (("五六式", "40"), (".44", "12"), ("M32", "4 箱"), ("今晚五點", ""), ("後門交", "")) if secret else (("床單", "120"), ("檯布", "36"), ("毛巾", "200"), ("枕袋", "240"), ("被套", "80"))
        for i, (a, b) in enumerate(rows):
            y = 42 + i * 22
            (MARKER if secret else KAI).draw(d, (u(42), u(y)), a, u(17), INK + (255,), rng=rng, jitter=0.05)
            MARKER.draw(d, (u(98), u(y)), b, u(17), (150, 24, 20, 255) if secret else INK + (255,), rng=rng, jitter=0.04)
            rule(d, 8, y + 11, 120, y + 11, (80, 80, 80, 110), 1)
    paper("manifest", (0, 640, 128, 800), (234, 230, 216), lambda d, w, h: manifest(d, w, h, False), crease=1)
    paper("manifest_b", (128, 640, 256, 800), (214, 196, 152), lambda d, w, h: manifest(d, w, h, True), crease=3)

    def hotel_tag(d, w, h):
        d.rectangle([u(5), u(5), w - u(5), h - u(5)], outline=(150, 112, 46, 255), width=int(u(2.5)))
        SONG.draw(d, (w * 0.5, h * 0.30), "龍", u(44), (150, 112, 46, 255))
        SONG.draw(d, (w * 0.5, h * 0.60), "金龍大酒店", u(19), (120, 24, 20, 255))
        PRINT.draw(d, (w * 0.5, h * 0.76), "GOLDEN DRAGON HOTEL", u(8.4), INK + (255,), tr=0.05)
        PRINT.draw(d, (w * 0.5, h * 0.89), "布草 LINEN", u(12), INK + (255,), tr=0.05)
    paper("hotel_tag", (256, 640, 384, 768), (232, 224, 200), hotel_tag, crease=0, grime=0.12)

    def diamond(d, w, h):
        d.rectangle([0, 0, w, h], fill=(176, 26, 20, 255))
        d.rectangle([u(6), u(6), w - u(6), h - u(6)], outline=(214, 164, 66, 255), width=int(u(3)))
        BRUSH.draw(d, (w * 0.5, h * 0.5), "福", u(84), (24, 16, 12, 255))
    s.ground("fu", (384, 640, 512, 768), flat=(0.62, 0.10, 0.08), rough=0.85)
    s.paint((384, 640, 512, 768), diamond, wear=0.0, rough=0.85)
    s.creases((384, 640, 512, 768), seed_n=1)
    s.grime((384, 640, 512, 768), 0.3, 0.3)

    # --- vertical red paper: door couplets and the earth god's tablet
    for i, (nme, txt, c) in enumerate((("cp_a", "生意興隆", INK), ("cp_b", "財源廣進", INK), ("cp_c", "出入平安", (216, 166, 66)), ("cp_d", "一帆風順", (216, 166, 66)))):
        r = (i * 64, 800, i * 64 + 64, 1024)
        s.ground(nme, r, flat=(0.60, 0.085, 0.07), rough=0.9)
        s.paint(r, lambda d, w, h, txt=txt, c=c: BRUSH.draw(d, (w * 0.5, h * 0.5), txt, u(46), c + (255,), vertical=True, tr=0.08, rng=rng, jitter=0.02), wear=0.0, rough=0.7)
        s.creases(r, seed_n=2)
        s.grime(r, 0.45, 0.3, runs=0.3, col=(0.30, 0.24, 0.20))

    def tablet(d, w, h):
        d.rectangle([0, 0, w, h], fill=(150, 20, 16, 255))
        d.rectangle([u(5), u(5), w - u(5), h - u(5)], outline=(222, 176, 76, 255), width=int(u(3)))
        SONG.draw(d, (w * 0.32, h * 0.5), "前後地主財神", u(25), (226, 180, 80, 255), vertical=True, tr=0.12)
        SONG.draw(d, (w * 0.68, h * 0.5), "五方五土龍神", u(25), (226, 180, 80, 255), vertical=True, tr=0.12)
    s.ground("tablet", (256, 832, 384, 1024), flat=(0.5, 0.07, 0.05), rough=0.45)
    s.paint((256, 832, 384, 1024), tablet, wear=0.0, rough=0.45)
    s.grime((256, 832, 384, 1024), 0.35, 0.3)

    # --- warnings on tin, stencilled
    for i, (nme, a, b, bg, fg) in enumerate((("w_steam", "小心蒸汽", "HOT STEAM", (206, 162, 40), INK), ("w_hot", "小心燙手", "HOT PIPE", (206, 162, 40), INK),
                                             ("w_smoke", "請勿吸煙", "NO SMOKING", (220, 214, 200), RED), ("w_staff", "閒人免進", "STAFF ONLY", (220, 214, 200), RED),
                                             ("w_slip", "小心地滑", "WET FLOOR", (206, 162, 40), INK), ("w_volt", "電房 危險", "DANGER", (190, 40, 30), (230, 224, 210)))):
        x, y = 384 + (i % 2) * 128, 832 + (i // 2) * 64
        r = (x, y, x + 128, y + 64)
        s.ground(nme, r, "flaked", 0.7, offset=(0.17 * i, 0.3))
        s.paint(r, lambda d, w, h, bg=bg: d.rectangle([0, 0, w, h], fill=bg + (255,)), wear=0.26)

        def wn(d, w, h, a=a, b=b, fg=fg):
            PRINT.draw(d, (w * 0.5, h * 0.36), a, u(26), fg + (255,), tr=0.04)
            STENCIL.draw(d, (w * 0.5, h * 0.78), b, u(14), fg + (255,), tr=0.04)
        s.paint(r, wn, wear=0.2)

    # --- stencilled bay numbers on shutter paint, 128 each, and the clock
    for i in range(6):
        x = 640 + (i % 3) * 128
        y = 832 + (i // 3) * 96
        r = (x, y, x + 128, y + 96)
        s.ground("bay%d" % (i + 1), r, "limewash", 1.1, offset=(0.15 * i, 0.4))
        s.paint(r, lambda d, w, h: d.rectangle([u(4), u(4), w - u(4), h - u(4)], fill=(62, 60, 56, 255)), wear=0.3)
        s.paint(r, lambda d, w, h, i=i: STENCIL.draw(d, (w * 0.5, h * 0.5), "%d" % (i + 1), u(86), (222, 210, 172, 255)), wear=0.25)

    r = (640, 800, 768, 832)  # hazard edge: hand-painted chevrons
    s.ground("chevron", r, "concrete", 0.9)

    def chev(d, w, h):
        for i in range(-2, 9):
            x = i * 18
            d.polygon([(u(x), u(32)), (u(x + 9), u(32)), (u(x + 27), 0), (u(x + 18), 0)], fill=(196, 150, 34, 255))
    s.paint(r, chev, wear=0.36)

    def clock(d, w, h):
        cx, cy, q = w / 2, h / 2, w * 0.47
        d.ellipse([cx - q, cy - q, cx + q, cy + q], fill=(70, 66, 60, 255))
        q *= 0.90
        d.ellipse([cx - q, cy - q, cx + q, cy + q], fill=(224, 216, 192, 255))
        for i in range(60):
            a = i / 60 * math.tau
            t = 0.86 if i % 5 else 0.80
            d.line([(cx + math.sin(a) * q * t, cy - math.cos(a) * q * t), (cx + math.sin(a) * q * 0.93, cy - math.cos(a) * q * 0.93)], fill=INK + (255,), width=int(u(1 if i % 5 else 2.4)))
        for i in range(1, 13):
            a = i / 12 * math.tau
            PRINT.draw(d, (cx + math.sin(a) * q * 0.66, cy - math.cos(a) * q * 0.66), str(i), u(12), INK + (255,))
        for a, L, wd in (((4 + 40 / 60) / 12 * math.tau, 0.48, 4.5), (40 / 60 * math.tau, 0.74, 3)):  # 04:40
            d.line([(cx - math.sin(a) * q * 0.1, cy + math.cos(a) * q * 0.1), (cx + math.sin(a) * q * L, cy - math.cos(a) * q * L)], fill=INK + (255,), width=int(u(wd)))
        d.ellipse([cx - u(3), cy - u(3), cx + u(3), cy + u(3)], fill=RED + (255,))
    # yellow dashes for the exits of the middle bank
    s.ground("dash", (512, 800, 640, 832), "floor", 1.3, offset=(0.2, 0.5))
    s.paint((512, 800, 640, 832), lambda d, w, h: d.rectangle([0, u(3), w, h - u(3)], fill=(200, 156, 40, 255)), wear=0.42, rough=0.92)
    s.ground("newsprint", (384, 768, 512, 832), flat=(0.72, 0.69, 0.60), rough=0.95)

    def news(d, w, h):
        SONG.draw(d, (w * 0.5, u(10)), "今日 平安 新 工 作", u(12), INK + (255,), tr=0.1)
        chars = "永安年大小中日月人工水電收送交貨門時間休息今晚後門記得老闆關燈鎖門茶飯"
        for cx in range(15):
            for cy in range(6):
                if 4 < cx < 10 and cy < 4:
                    continue
                KAI.draw(d, (u(6 + cx * 8.2), u(21 + cy * 7.6)), chars[int(rng.integers(len(chars)))], u(6.6), (60, 56, 50, 255))
        d.rectangle([u(44), u(18), u(84), u(47)], fill=(120, 114, 102, 255))
    s.paint((384, 768, 512, 832), news, wear=0.0, rough=0.95)
    s.grime((384, 768, 512, 832), 0.3, 0.2)
    r = (256, 768, 320, 832)
    s.ground("clock", r, "limewash", 0.3)
    s.paint(r, clock, wear=0.0, rough=0.3)
    r = (320, 768, 384, 832)
    s.ground("ticket", r, flat=(0.80, 0.42, 0.36), rough=0.9)

    def ticket(d, w, h):
        d.rectangle([u(3), u(3), w - u(3), h - u(3)], outline=INK + (255,), width=int(u(1.5)))
        KAI.draw(d, (w * 0.5, h * 0.28), "永記", u(17), INK + (255,))
        MARKER.draw(d, (w * 0.5, h * 0.68), "0447", u(20), INK + (255,))
    s.paint(r, ticket, wear=0.0, rough=0.9)
    return s.done()


def cloth(layers):
    """What the laundry is full of."""
    s = Sheet(83, layers)
    rng = s.rng
    LIN = layers["linen"][0]

    def weave(name, r, col, metres, fn=None, wear=0.0, stain=0.12, opacity=1.0):
        s.ground(name, r, "linen", metres, col=np.array(col) / 0.8, offset=tuple(rng.random(2)))
        if fn:
            s.paint(r, fn, wear=wear, rough=0.92, flatten=0.0, opacity=opacity)
        s.grime(r, stain, 0.08, col=(0.42, 0.34, 0.22))

    # red-white-blue nylon: every family in Hong Kong has moved house with it
    def rwb(d, w, h):
        x = 0
        for c, t in ((RED, 34), ((226, 224, 216), 15), ((28, 60, 132), 34), ((226, 224, 216), 15), (RED, 12), ((226, 224, 216), 9), ((28, 60, 132), 12), ((226, 224, 216), 15)) * 3:
            d.rectangle([u(x), 0, u(x + t), h], fill=c + (255,))
            x += t
        for i in range(0, 512, 6):  # the plastic weave
            d.line([(0, u(i)), (w, u(i))], fill=(20, 20, 30, 34), width=1)
            d.line([(u(i), 0), (u(i), h)], fill=(20, 20, 30, 26), width=1)
    weave("rwb", (0, 0, 384, 384), (0.8, 0.8, 0.8), 1.4, rwb, stain=0.2, opacity=0.9)
    ys, xs = s.sl((0, 0, 384, 384))
    s.orm[ys, xs, 1] = 0.55

    def hotel(d, w, h):  # a sheet with the hotel's border and monogram
        for q, c, t in ((10, (164, 122, 48), 5), (19, (122, 24, 22), 3)):
            d.rectangle([u(q), u(q), w - u(q), h - u(q)], outline=c + (255,), width=int(u(t)))
        SONG.draw(d, (w * 0.5, h * 0.80), "龍", u(40), (164, 122, 48, 255))
        PRINT.draw(d, (w * 0.5, h * 0.92), "GOLDEN DRAGON", u(8), (122, 24, 22, 255), tr=0.2)
    weave("hotel_sheet", (384, 0, 640, 256), (0.86, 0.84, 0.77), 2.0, hotel, stain=0.10)

    def floral(d, w, h, a, b):
        for _ in range(46):
            x, y, q = rng.uniform(0, 256), rng.uniform(0, 256), rng.uniform(6, 13)
            for i in range(5):
                an = i / 5 * math.tau + x
                px, py = x + math.cos(an) * q * 0.6, y + math.sin(an) * q * 0.6
                d.ellipse([u(px - q * 0.5), u(py - q * 0.5), u(px + q * 0.5), u(py + q * 0.5)], fill=a + (255,))
            d.ellipse([u(x - q * 0.3), u(y - q * 0.3), u(x + q * 0.3), u(y + q * 0.3)], fill=(222, 178, 80, 255))
            for i in range(2):
                an = x * 3 + i * 2.4
                d.ellipse([u(x + math.cos(an) * q * 1.4 - 3), u(y + math.sin(an) * q * 1.4 - 3), u(x + math.cos(an) * q * 1.4 + 3), u(y + math.sin(an) * q * 1.4 + 3)], fill=b + (255,))
    weave("floral_a", (640, 0, 896, 256), (0.80, 0.70, 0.66), 1.9, lambda d, w, h: floral(d, w, h, (176, 62, 70), (70, 104, 74)), opacity=0.8)
    weave("floral_b", (384, 256, 640, 512), (0.72, 0.76, 0.76), 1.9, lambda d, w, h: floral(d, w, h, (66, 92, 146), (82, 120, 96)), opacity=0.75)

    def ticking(d, w, h):
        for i in range(0, 256, 16):
            d.rectangle([u(i), 0, u(i + 4), h], fill=(52, 66, 104, 255))
            d.line([(u(i + 9), 0), (u(i + 9), h)], fill=(52, 66, 104, 255), width=int(u(1)))
    weave("ticking", (896, 0, 1024, 256), (0.78, 0.75, 0.66), 0.9, ticking, stain=0.3, opacity=0.85)

    def gingham(d, w, h):
        for i in range(0, 256, 22):
            d.rectangle([u(i), 0, u(i + 11), h], fill=(56, 104, 82, 120))
        for i in range(0, 256, 22):
            d.rectangle([0, u(i), w, u(i + 11)], fill=(56, 104, 82, 120))
    weave("gingham", (640, 256, 768, 384), (0.80, 0.79, 0.72), 0.9, gingham)

    def towel(d, w, h):
        for y, t in ((14, 5), (24, 2), (100, 2), (108, 5)):
            d.rectangle([0, u(y), w, u(y + t)], fill=(132, 30, 28, 255))
        SONG.draw(d, (w * 0.5, h * 0.5), "龍", u(34), (132, 30, 28, 255))
    weave("towel", (768, 256, 896, 384), (0.83, 0.81, 0.74), 0.5, towel)

    # folded linen seen from the front of a shelf: a stack of soft edges
    def stack(name, r, cols, n):
        s.ground(name, r, "linen", 0.5, col=(1, 1, 1))
        ys, xs = s.sl(r)
        h, w = ys.stop - ys.start, xs.stop - xs.start
        yy = np.arange(h, dtype=np.float32)
        edges = np.concatenate([[0], np.sort(rng.uniform(0.04, 0.96, n - 1)), [1]]) * h
        edges = edges * 0.4 + np.linspace(0, h, n + 1) * 0.6
        out = s.alb[ys, xs].copy()
        nz = np.zeros((h, w), np.float32)
        x = np.linspace(0, 1, w)
        for i in range(n):
            wob = (np.sin(x * rng.uniform(2, 6) + rng.uniform(0, 6)) * 1.6)[None, :]
            t = np.clip((yy[:, None] - edges[i] - wob) / max(edges[i + 1] - edges[i], 1), 0, 1)
            inside = (yy[:, None] - edges[i] - wob >= 0) & (yy[:, None] - edges[i + 1] - wob < 0)
            prof = np.sqrt(np.clip(1 - (2 * t - 1) ** 2, 0, 1))
            inner = 1 - 0.35 * np.exp(-((t - 0.52) / 0.07) ** 2)  # the fold inside each piece
            c = np.array(cols[int(rng.integers(len(cols)))], np.float32) * rng.uniform(0.9, 1.06)
            lit = (0.30 + 0.70 * prof ** 0.7) * inner * (1.08 - 0.25 * t)
            out = np.where(inside[..., None], s.alb[ys, xs] / 0.8 * c * lit[..., None], out)
            nz = np.where(inside, (1 - 2 * t), nz)
        s.alb[ys, xs] = np.clip(out, 0, 1)
        s.nrm[ys, xs, 1] = np.clip(0.5 + nz * 0.38, 0, 1)
        s.nrm[ys, xs, 2] = 0.9
    white, cream2 = (0.80, 0.78, 0.71), (0.74, 0.69, 0.58)
    stack("stack_white", (640, 384, 896, 512), (white, white, cream2), 9)
    stack("stack_mixed", (0, 384, 256, 512), (white, (0.46, 0.18, 0.16), (0.30, 0.42, 0.40), cream2, (0.36, 0.42, 0.56), (0.70, 0.55, 0.50)), 8)
    stack("stack_towel", (256, 384, 384, 512), (cream2, white, (0.52, 0.20, 0.18)), 6)

    # garments, seen flat: the level cuts their outlines out of these
    def shirt(d, w, h, line):
        c = line + (255,)
        d.line([(w * 0.5, h * 0.10), (w * 0.5, h)], fill=c, width=int(u(1.6)))
        d.line([(w * 0.53, h * 0.12), (w * 0.53, h)], fill=c[:3] + (120,), width=int(u(1)))
        for i in range(6):
            y = h * (0.18 + i * 0.14)
            d.ellipse([w * 0.515 - u(1.6), y - u(1.6), w * 0.515 + u(1.6), y + u(1.6)], fill=c)
        d.polygon([(w * 0.40, 0), (w * 0.5, h * 0.12), (w * 0.44, h * 0.14), (w * 0.36, h * 0.02)], outline=c, fill=(255, 255, 250, 60))
        d.polygon([(w * 0.60, 0), (w * 0.5, h * 0.12), (w * 0.56, h * 0.14), (w * 0.64, h * 0.02)], outline=c, fill=(255, 255, 250, 60))
        d.rectangle([w * 0.58, h * 0.30, w * 0.70, h * 0.44], outline=c, width=int(u(1.2)))
        for sx in (0.24, 0.76):
            d.line([(w * sx, h * 0.02), (w * (0.26 if sx < 0.5 else 0.74), h * 0.40)], fill=c[:3] + (150,), width=int(u(1.4)))
    weave("shirt_white", (0, 512, 192, 704), (0.80, 0.79, 0.74), 1.0, lambda d, w, h: shirt(d, w, h, (120, 116, 108)))
    weave("shirt_blue", (192, 512, 384, 704), (0.40, 0.48, 0.58), 1.0, lambda d, w, h: shirt(d, w, h, (44, 54, 78)))
    weave("shirt_red", (384, 512, 576, 704), (0.50, 0.20, 0.17), 1.0, lambda d, w, h: shirt(d, w, h, (64, 18, 16)))

    def singlet(d, w, h):
        d.arc([w * 0.28, -h * 0.22, w * 0.72, h * 0.22], 0, 180, fill=(120, 116, 108, 255), width=int(u(2.4)))
        for sx in (-0.18, 0.86):
            d.arc([w * sx, -h * 0.05, w * (sx + 0.32), h * 0.36], 0, 360, fill=(120, 116, 108, 255), width=int(u(2.4)))
        for i in range(0, 192, 6):
            d.line([(u(i), 0), (u(i), h)], fill=(120, 116, 108, 50), width=1)
    weave("singlet", (576, 512, 768, 704), (0.80, 0.78, 0.70), 0.8, singlet, stain=0.3)

    def trousers(d, w, h):
        c = (24, 24, 28, 255)
        d.rectangle([0, 0, w, h * 0.06], outline=c, width=int(u(2)))
        d.line([(w * 0.5, 0), (w * 0.5, h * 0.42)], fill=c, width=int(u(2)))
        for sx in (0.25, 0.75):
            d.line([(w * sx, h * 0.08), (w * sx, h)], fill=(90, 90, 98, 180), width=int(u(1.4)))
        for sx in (0.12, 0.88):
            d.line([(w * sx, h * 0.08), (w * (0.04 if sx < 0.5 else 0.96), h * 0.24)], fill=c, width=int(u(1.6)))
    weave("trousers", (768, 512, 960, 704), (0.20, 0.20, 0.22), 0.9, trousers)

    # brown paper parcels tied with string, a ticket under it: how a hand laundry gives it back
    def parcel(name, r, tone, tk):
        s.ground(name, r, "cardboard_", 0.5, col=tone)

        def fn(d, w, h):
            f = (int(150 * tone[0]), int(108 * tone[1]), int(66 * tone[2]))
            d.line([(0, h * 0.5), (w * 0.20, h * 0.42), (w * 0.8, h * 0.42), (w, h * 0.5)], fill=(60, 40, 22, 150), width=int(u(1.6)))
            d.line([(w * 0.2, h * 0.42), (w * 0.5, h * 0.6), (w * 0.8, h * 0.42)], fill=(60, 40, 22, 130), width=int(u(1.6)))
            del f
            for a, b in (((0, h * 0.5), (w, h * 0.52)), ((w * 0.5, 0), (w * 0.49, h))):
                d.line([(a[0], a[1] + u(1.6)), (b[0], b[1] + u(1.6))], fill=(40, 26, 14, 190), width=int(u(3)))
                d.line([a, b], fill=(214, 200, 164, 255), width=int(u(2.6)))
            d.ellipse([w * 0.5 - u(5), h * 0.51 - u(4), w * 0.5 + u(5), h * 0.51 + u(4)], fill=(222, 208, 172, 255))
            if tk:
                d.rectangle([w * 0.56, h * 0.16, w * 0.90, h * 0.42], fill=tk + (255,))
                KAI.draw(d, (w * 0.73, h * 0.22), "永記", u(9), INK + (255,))
                MARKER.draw(d, (w * 0.73, h * 0.33), "%03d" % rng.integers(100, 999), u(14), INK + (255,))
        s.paint(r, fn, wear=0.0, rough=0.85, flatten=0)
        s.creases(r, seed_n=4)
        s.grime(r, 0.2, 0.3)
    parcel("parcel_a", (0, 704, 192, 832), (1.0, 0.98, 0.95), (206, 104, 92))
    parcel("parcel_b", (192, 704, 384, 832), (0.82, 0.80, 0.76), (226, 214, 176))
    parcel("parcel_c", (384, 704, 576, 832), (1.12, 1.08, 1.0), (122, 160, 146))

    # a sack of soap powder, and one of soda
    def sack(d, w, h):
        d.rectangle([w * 0.08, h * 0.22, w * 0.92, h * 0.80], fill=(178, 34, 28, 235))
        BRUSH.draw(d, (w * 0.5, h * 0.42), "洗衣", u(48), (236, 226, 200, 255), tr=0.1)
        PRINT.draw(d, (w * 0.5, h * 0.66), "SOAP POWDER", u(15), (236, 226, 200, 255), tr=0.05)
        PRINT.draw(d, (w * 0.5, h * 0.89), "25 KG", u(13), (120, 28, 24, 255))
    s.ground("sack", (576, 704, 768, 896), "linen", 0.5, col=(1.0, 0.96, 0.84))
    s.paint((576, 704, 768, 896), sack, wear=0.22, rough=0.9, flatten=0.1)
    s.grime((576, 704, 768, 896), 0.35, 0.3)

    # laundry bag canvas with the hotel's stencil
    def bag(d, w, h):
        SONG.draw(d, (w * 0.5, h * 0.36), "龍", u(66), (128, 30, 26, 255))
        STENCIL.draw(d, (w * 0.5, h * 0.68), "GOLDEN DRAGON", u(17), (128, 30, 26, 255), tr=0.03)
        STENCIL.draw(d, (w * 0.5, h * 0.80), "LINEN", u(17), (128, 30, 26, 255), tr=0.1)
    s.ground("bag", (768, 704, 960, 896), "linen", 0.45, col=(0.92, 0.88, 0.74))
    s.paint((768, 704, 960, 896), bag, wear=0.20, rough=0.92, flatten=0.0)
    s.grime((768, 704, 960, 896), 0.35, 0.25)

    # the lorry's side: signwriting on its boards (4.6 m × 1.5 m)
    r = (0, 832, 576, 1024)
    s.ground("lorry", r, "planks", 4.6, offset=(0.3, 0.2))
    s.paint(r, lambda d, w, h: d.rectangle([0, 0, w, h], fill=(64, 92, 78, 255)), wear=0.30, opacity=0.94)

    def lorry(d, w, h):
        BRUSH.draw(d, (w * 0.5, h * 0.40), "永記洗衣", u(96), (228, 214, 172, 255), tr=0.22, rng=rng, jitter=0.012)
        PRINT.draw(d, (w * 0.5, h * 0.82), "WING KEE LAUNDRY    TEL 555-0144", u(19), (228, 214, 172, 255), tr=0.08)
        d.rectangle([u(10), u(10), w - u(10), h - u(10)], outline=(228, 214, 172, 255), width=int(u(2.5)))
    s.paint(r, lorry, wear=0.27, ragged=0.4)
    s.grime(r, 0.35, 0.2, runs=0.35)

    # clean sheet, no print: for the ends and backs of folded things
    weave("plain", (896, 256, 1024, 512), (0.82, 0.80, 0.73), 0.8)
    weave("damask", (576, 896, 960, 1024), (0.52, 0.12, 0.11), 1.4, lambda d, w, h: [SONG.draw(d, (u(24 + i * 48), u(22 + j * 42 + (i % 2) * 21)), "龍", u(24), (190, 146, 64, 255)) for i in range(8) for j in range(3)], opacity=0.8)
    del LIN
    return s.done()


# ===================================================================== build

def world_slices(names):
    meta = json.load(open(os.path.join(WORLD, "materials.json")))
    ws, cols = meta["size"], meta["cols"]
    maps = [np.asarray(Image.open(os.path.join(WORLD, "world_%s.webp" % n)).convert(m)) for n, m in (("albedo", "RGBA"), ("normal", "RGB"), ("orm", "RGB"))]
    out = []
    for name in names:
        L = meta["layers"][name]
        i = L["index"]
        y, x = (i // cols) * ws, (i % cols) * ws
        cut = [a[y:y + ws, x:x + ws] for a in maps]
        if ws != S:
            cut = [np.asarray(Image.fromarray(c).resize((S, S), Image.LANCZOS)) for c in cut]
        out.append((name, {k: v for k, v in L.items() if k != "index"}, cut))
    return out


def to8(a):
    return (np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8)


def main():
    os.makedirs(CACHE, exist_ok=True)
    os.makedirs(OUT, exist_ok=True)
    reused = world_slices(REUSED)
    layers = {}
    new = []
    for name in SCANS:
        r, tile, tint = scan_layer(name)
        layers[name] = (r, tile)
        new.append((name, tile, tint, r))
    card = next(c for n, _i, c in reused if n == "cardboard")
    layers["cardboard_"] = (dict(albedo=card[0][..., :3] / 255.0, normal=card[1] / 255.0, orm=card[2] / 255.0), 1.0)
    print("scans", flush=True)
    for name, items in FURNITURE.items():
        new.append((name, 1.0, False, furniture_layer(items)))
    print("furniture", flush=True)
    new.append(("signs", 1.0, False, signs(layers)))
    print("signs", flush=True)
    new.append(("cloth", 1.0, False, cloth(layers)))
    print("cloth", flush=True)

    total, cols = len(reused) + len(new), 6
    rows = (total + cols - 1) // cols
    alb = np.zeros((rows * S, cols * S, 4), np.uint8)
    nrm = np.zeros((rows * S, cols * S, 3), np.uint8)
    nrm[...] = (128, 128, 255)
    orm = np.zeros((rows * S, cols * S, 3), np.uint8)
    orm[...] = (255, 255, 0)
    meta = {"size": S, "cols": cols, "rows": rows, "layers": {}}
    thumbs = []

    def place(name, a8, n8, o8, info):
        i = len(meta["layers"])
        y, x = (i // cols) * S, (i % cols) * S
        alb[y:y + S, x:x + S], nrm[y:y + S, x:x + S], orm[y:y + S, x:x + S] = a8, n8, o8
        meta["layers"][name] = dict(info, index=i)
        t = Image.new("RGB", (320, 340))
        t.paste(Image.fromarray(a8[..., :3]).resize((320, 320)), (0, 0))
        ImageDraw.Draw(t).text((4, 324), "%d %s" % (i, name), fill=(255, 255, 255))
        thumbs.append(t)
        if name in ("signs", "cloth", "scans_a", "scans_b", "scans_c"):
            Image.fromarray(a8[..., :3]).save(os.path.join(CACHE, name + ".png"))

    for name, info, cut in reused:
        place(name, *cut, info)
    for name, tile, tint, r in new:
        lin = np.clip(r["albedo"], 0, 1) ** 2.2
        info = {"tile_m": tile, "tint": tint, "mean_linear": [round(float(c), 4) for c in lin.reshape(-1, 3).mean(0)],
                "rough": round(float(r["orm"][..., 1].mean()), 3)}
        if "rects" in r:
            info["rects"] = r["rects"]
        place(name, np.concatenate([to8(r["albedo"]), to8(r["emit"])[..., None]], -1), to8(r["normal"]), to8(r["orm"]), info)
    Image.fromarray(alb, "RGBA").save(os.path.join(OUT, "laundry_albedo.webp"), quality=90, method=4, exact=True)
    Image.fromarray(nrm, "RGB").save(os.path.join(OUT, "laundry_normal.webp"), quality=90, method=4)
    Image.fromarray(orm, "RGB").save(os.path.join(OUT, "laundry_orm.webp"), quality=88, method=4)
    with open(os.path.join(OUT, "materials.json"), "w") as f:
        json.dump(meta, f, indent=1)
    sheet = Image.new("RGB", (320 * 7, 340 * ((len(thumbs) + 6) // 7)))
    for k, t in enumerate(thumbs):
        sheet.paste(t, ((k % 7) * 320, (k // 7) * 340))
    sheet.save(os.path.join(CACHE, "contact.jpg"), quality=88)
    print("layers:", len(meta["layers"]), "grid", cols, "x", rows)


if __name__ == "__main__":
    main()
