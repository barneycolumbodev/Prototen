"""Material library for Red Teak, the triad logging and tin-mining camp (map 3, owner 2026-12-01).

Same contract as ../materials/build.py and ../hotel/build.py: one texture array
per map (albedo + emission/alpha, normal, ORM), layer index and tile size in
materials.json, read by envkit and the level shaders.

  - Ground, bark, rock, tin and timber are photo-scanned CC0 sets from Poly
    Haven (https://polyhaven.com, 1k JPG: diffuse, OpenGL normal, ARM). They
    are downloaded into _cache/ on first run (not committed; CREDITS.md lists
    every set) and resampled into the array, some regraded (the leaf litter
    is wet and tropical here, not autumn orange).
  - The leaves are painted here (two atlases with alpha: canopy broadleaf
    sprays, palm fronds, banana leaves; ferns, bamboo, grass, rice, elephant
    ears, vines). In those layers the albedo alpha is coverage, not emission
    (the foliage shader cuts them out).
  - Nipa-palm thatch, and the camp atlas: teak log ends (two with the triad's
    red seal), signs in Chinese and Vietnamese, rice sacks, a calendar, taped
    bricks of product, banknotes, mahjong tiles, a straw mat, campfire embers,
    blood. Fonts: Noto Sans/Serif TC and Noto Sans (SIL OFL, raw_assets/env/fonts).
  - Layers shared with Chinatown (concrete, canvas, plastic, paint...) are cut
    out of the existing world array.

Run: python3 raw_assets/env/jungle/build.py [--size 1024]
Writes assets/env/jungle/jungle_{albedo,normal,orm}.webp + materials.json and a
contact sheet at raw_assets/env/jungle/_cache/contact.png.
"""
import importlib.util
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

S = 1024
for i, a in enumerate(sys.argv):
    if a == "--size":
        S = int(sys.argv[i + 1])
OUT = os.path.join(ROOT, "assets", "env", "jungle")
CACHE = os.path.join(HERE, "_cache")
WORLD = os.path.join(ROOT, "assets", "env", "world")


def _load(name, path):
    spec = importlib.util.spec_from_file_location(name, path)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


W = _load("world_materials", os.path.join(HERE, "..", "materials", "build.py"))
A = _load("world_atlases", os.path.join(HERE, "..", "atlases", "build.py"))
result = W.result

REUSED = ["concrete", "canvas", "plastic", "paint_metal", "galv", "rust", "emissive", "lantern", "cardboard",
          "glass", "darkwood", "lacquer"]

# name -> (Poly Haven asset, tile size in metres, tint, grade). grade(alb) regrades the diffuse.
def _litter(a):
    """Leaf litter: the orange autumn leaves go to wet tropical browns and olive."""
    hsv = np.asarray(Image.fromarray((a * 255).astype(np.uint8)).convert("HSV"), np.float32) / 255
    hsv[..., 0] = (hsv[..., 0] * 0.55 + 0.03) % 1.0
    hsv[..., 1] *= 0.72
    hsv[..., 2] *= 0.62
    return np.asarray(Image.fromarray((np.clip(hsv, 0, 1) * 255).astype(np.uint8), "HSV").convert("RGB"), np.float32) / 255


def _darken(k, sat=1.0):
    def g(a):
        m = a.mean(-1, keepdims=True)
        return np.clip((m + (a - m) * sat) * k, 0, 1)
    return g


def _greener(a):
    """The scanned grass is temperate; tropical grass is greener and more saturated."""
    m = a.mean(-1, keepdims=True)
    out = m + (a - m) * 1.05
    out[..., 1] *= 1.02
    out[..., 0] *= 0.96
    return np.clip(out * 0.82, 0, 1)


SCANS = {
    "laterite": ("red_laterite_soil_stones", 3.0, False, None),
    "grass": ("rocky_terrain_02", 4.0, False, _greener),
    "litter": ("leaves_forest_ground", 2.5, False, _litter),
    "mud": ("muddy_tracks", 3.0, False, _darken(0.85)),
    "wetmud": ("brown_mud_02", 3.0, False, _darken(0.8, 1.1)),
    "redmud": ("red_mud_stones", 3.0, False, None),
    "limestone": ("mossy_rock", 3.0, False, _darken(0.95, 0.85)),
    "bark": ("bark_brown_02", 2.0, False, _darken(0.9)),
    "pale_bark": ("palm_tree_bark", 2.5, True, None),
    "tin": ("rusty_corrugated_iron", 2.0, False, None),
    "planks": ("weathered_planks", 2.0, False, None),
    "boards": ("raw_plank_wall", 2.5, False, _darken(0.9)),
    "bamboo": ("bamboo_wall", 1.5, False, None),
    "sawdust": ("wood_chips", 1.5, False, _darken(1.08, 0.9)),
}


def fetch(asset):
    """1k diffuse, OpenGL normal and ARM from Poly Haven into _cache/ (curl: the API refuses urllib)."""
    d = os.path.join(CACHE, "polyhaven", asset)
    os.makedirs(d, exist_ok=True)
    meta = os.path.join(d, "files.json")
    if not os.path.exists(meta):
        subprocess.run(["curl", "-sf", "https://api.polyhaven.com/files/" + asset, "-o", meta], check=True)
    files = json.load(open(meta))
    out = {}
    for key in ("Diffuse", "nor_gl", "arm"):
        v = files[key]["1k"]
        f = v.get("jpg") or v.get("png")
        p = os.path.join(d, f["url"].rsplit("/", 1)[1])
        if not os.path.exists(p):
            subprocess.run(["curl", "-sf", f["url"], "-o", p], check=True)
        out[key] = p
    return out


def scan_layer(name):
    asset, tile, tint, grade = SCANS[name]
    f = fetch(asset)

    def rd(p, mode="RGB"):
        im = Image.open(p).convert(mode)
        if im.size != (S, S):
            im = im.resize((S, S), Image.LANCZOS)
        return np.asarray(im, np.float32) / 255

    alb = rd(f["Diffuse"])
    if grade:
        alb = grade(alb)
    if tint:
        # Tintable: neutral grey around 0.5 so the vertex colour sets the hue.
        lum = alb.mean(-1, keepdims=True)
        alb = np.clip(lum / max(float(lum.mean()), 1e-3) * 0.5, 0, 1).repeat(3, -1)
    nrm = rd(f["nor_gl"])
    arm = rd(f["arm"])
    return dict(albedo=alb, normal=nrm, orm=arm, emit=np.zeros((S, S), np.float32)), tile, tint


# ===================================================================== painted leaves

SS = 2


class LeafCanvas:
    """Colour, height and coverage drawn at SS x; leaves are polygons with a midrib and veins."""

    def __init__(self, seed):
        n = S * SS
        self.n = n
        self.col = Image.new("RGB", (n, n), (60, 80, 30))
        self.h = Image.new("L", (n, n), 0)
        self.a = Image.new("L", (n, n), 0)
        self.dc = ImageDraw.Draw(self.col)
        self.dh = ImageDraw.Draw(self.h)
        self.da = ImageDraw.Draw(self.a)
        self.rng = np.random.default_rng(seed)
        self.rects = {}

    def k(self, v):
        return v * S / 1024 * SS

    def rect(self, name, x0, y0, x1, y1):
        self.rects[name] = [x0 / 1024, y0 / 1024, x1 / 1024, y1 / 1024]

    def stem(self, pts, width, col, h=90):
        p = [(self.k(x), self.k(y)) for x, y in pts]
        w = max(1, int(self.k(width)))
        self.dc.line(p, fill=col, width=w, joint="curve")
        self.dh.line(p, fill=h, width=w, joint="curve")
        self.da.line(p, fill=255, width=w, joint="curve")

    def leaf(self, base, ang, length, width, col, shape="ellipse", droop=0.0, tear=0, vein=True, mid=None, hue_jit=0.12):
        """A leaf from `base` along angle `ang` (radians, 0 = right, y down), `length`/`width` in atlas units.
        shape: ellipse (acuminate tip), lance (narrow), blade (grass), heart (alocasia).
        droop curves the leaf toward +y. tear cuts strips (banana)."""
        r = self.rng
        n = 28
        t = np.linspace(0, 1, n)
        if shape == "lance":
            w = np.sin(np.pi * t ** 0.7) ** 1.2 * (1 - t ** 4)
        elif shape == "blade":
            w = (1 - t) ** 0.8 * np.minimum(1, t * 12)
        elif shape == "heart":
            w = np.sin(np.pi * (t * 0.85 + 0.15)) ** 0.7 * (1 - t ** 3) * (1.25 - 0.25 * t)
        elif shape == "banana":
            w = np.minimum(1, t * 5) ** 0.7 * np.sin(np.pi * (0.12 + 0.88 * t)) ** 0.35 * (1 - t ** 3) ** 0.8
        else:
            w = np.sin(np.pi * t ** 0.85) ** 0.9 * (1 - t ** 5)
        w = w * width * 0.5
        # spine with droop: the leaf bends toward +y along its length
        d = np.array([math.cos(ang), math.sin(ang)])
        nrm = np.array([-d[1], d[0]])
        spine = base + np.outer(t * length, d) + np.outer(droop * length * t ** 2, [0, 1])
        tang = np.gradient(spine, axis=0)
        tang /= np.linalg.norm(tang, axis=1, keepdims=True) + 1e-9
        side = np.stack([-tang[:, 1], tang[:, 0]], 1)
        left = spine + side * w[:, None]
        right = spine - side * w[:, None]
        # colour: per-leaf jitter, yellower toward the tip, darker at the base
        c = np.array(col, np.float32) * (1 + r.uniform(-hue_jit, hue_jit, 3) * np.array([1.0, 0.7, 1.0]))
        c *= r.uniform(0.85, 1.12)
        poly = [(self.k(x), self.k(y)) for x, y in np.concatenate([left, right[::-1]])]
        if tear:
            # banana: draw strip by strip, leaving thin gaps where the wind split it
            cuts = np.sort(r.uniform(0.15, 0.95, tear))
            for s_ in (1, -1):
                for ci in cuts:
                    i = int(ci * (n - 1))
                    a_ = spine[i] + side[i] * w[i] * 0.12 * s_
                    b_ = spine[i] + side[i] * w[i] * 1.05 * s_ + tang[i] * w[i] * 0.4
                    self.da.line([(self.k(a_[0]), self.k(a_[1])), (self.k(b_[0]), self.k(b_[1]))], fill=0, width=int(self.k(1.5)) + 1)
        self.dc.polygon(poly, fill=tuple(int(np.clip(v, 0, 255)) for v in c))
        self.dh.polygon(poly, fill=110)
        self.da.polygon(poly, fill=255)
        if tear:
            for s_ in (1, -1):
                for ci in cuts:
                    i = int(ci * (n - 1))
                    a_ = spine[i] + side[i] * w[i] * 0.12 * s_
                    b_ = spine[i] + side[i] * w[i] * 1.1 * s_ + tang[i] * w[i] * 0.4
                    self.da.line([(self.k(a_[0]), self.k(a_[1])), (self.k(b_[0]), self.k(b_[1]))], fill=0, width=int(self.k(1.2)) + 1)
        # sunburnt/yellowed tip and edge on some leaves
        if r.random() < 0.3:
            k0 = int(n * r.uniform(0.7, 0.9))
            tip = [(self.k(x), self.k(y)) for x, y in np.concatenate([left[k0:], right[k0:][::-1]])]
            if len(tip) > 2:
                self.dc.polygon(tip, fill=tuple(int(v) for v in np.clip(c * [1.35, 1.1, 0.55], 0, 255)))
        if vein:
            mc = tuple(int(np.clip(v, 0, 255)) for v in (c * 1.25 + 12 if mid is None else mid))
            self.dc.line([(self.k(x), self.k(y)) for x, y in spine[:-2]], fill=mc, width=max(1, int(self.k(width * 0.05))))
            self.dh.line([(self.k(x), self.k(y)) for x, y in spine[:-2]], fill=170, width=max(1, int(self.k(width * 0.06))))
            nv = max(3, int(length / max(width, 1) * 4))
            for j in range(1, nv):
                i = int(j / nv * (n - 3))
                for s_ in (1, -1):
                    a_ = spine[i]
                    b_ = spine[min(i + 2, n - 1)] + side[min(i + 2, n - 1)] * w[i] * 0.85 * s_
                    self.dh.line([(self.k(a_[0]), self.k(a_[1])), (self.k(b_[0]), self.k(b_[1]))], fill=85, width=max(1, int(self.k(0.6))))
                    self.dc.line([(self.k(a_[0]), self.k(a_[1])), (self.k(b_[0]), self.k(b_[1]))],
                                 fill=tuple(int(np.clip(v * 0.9, 0, 255)) for v in c), width=max(1, int(self.k(0.5))))

    def finish(self):
        col = np.asarray(self.col.resize((S, S), Image.LANCZOS), np.float32) / 255
        a = np.asarray(self.a.resize((S, S), Image.LANCZOS), np.float32) / 255
        h = np.asarray(self.h.filter(ImageFilter.GaussianBlur(1.2 * SS)).resize((S, S), Image.LANCZOS), np.float32) / 255
        # Bleed leaf colour into the empty texels so mip levels don't fringe grey.
        cover = a > 0.5
        rgb = col.copy()
        m = cover.astype(np.float32)
        for _ in range(24):
            s_ = ndimage.uniform_filter(rgb * m[..., None], size=(3, 3, 1))
            w = ndimage.uniform_filter(m, size=3)
            grow = (m == 0) & (w > 0)
            rgb[grow] = s_[grow] / w[grow][:, None]
            m = np.maximum(m, grow.astype(np.float32))
        rgb[m == 0] = rgb[cover].mean(0) if cover.any() else 0.2
        syn = Synth(S, 1.0, 5)
        grain = syn.noise(beta=1.2, fmin=60) * 0.05
        mottle = syn.noise(beta=2.2, fmin=6) * 0.09
        # veins and the midrib catch light; the leaf darkens toward its edges (thicker, curled)
        ridge = np.clip((h - 0.43) * 3.0, -0.3, 0.6)
        edge = 1.0 - np.clip(ndimage.gaussian_filter(a, 3) * 1.6 - 0.5, 0, 1)
        rgb = np.clip(rgb * (1 + grain[..., None] + mottle[..., None] + ridge[..., None] * 0.25 - edge[..., None] * 0.18), 0, 1)
        hm = h * 0.0015
        ao = np.clip(0.55 + 0.45 * ndimage.gaussian_filter(a, 6), 0, 1)
        return dict(albedo=rgb, normal=syn.normal_from_height(hm, 1.0),
                    orm=np.stack([ao, np.full_like(a, 0.62), np.zeros_like(a)], -1),
                    emit=a, rects=self.rects)


G_DARK = (38, 62, 22)
G_MID = (62, 92, 30)
G_LIGHT = (96, 124, 42)
G_YEL = (128, 136, 52)


def spray(cv, root, ang, length, nleaves, leaf_len, leaf_w, col, spread=1.2):
    """A twig with leaves along it (tropical broadleaf): returns nothing, draws."""
    r = cv.rng
    d = np.array([math.cos(ang), math.sin(ang)])
    pts = [root + d * length * t + np.array([0, 1]) * length * 0.15 * t * t for t in np.linspace(0, 1, 8)]
    cv.stem([tuple(p) for p in pts], 2.2, (70, 58, 40))
    for i in range(nleaves):
        t = 0.25 + 0.75 * i / max(nleaves - 1, 1)
        p = root + d * length * t + np.array([0, 1]) * length * 0.15 * t * t
        side = 1 if i % 2 else -1
        a = ang + side * r.uniform(0.5, spread) + r.uniform(-0.15, 0.15)
        L = leaf_len * r.uniform(0.75, 1.15) * (0.8 + 0.3 * t)
        cv.leaf(p, a, L, leaf_w * r.uniform(0.85, 1.1), col, droop=r.uniform(0.0, 0.25))
    cv.leaf(pts[-1], ang + r.uniform(-0.2, 0.2), leaf_len * 1.05, leaf_w, col, droop=0.1)


def foliage_a():
    """Canopy: two broadleaf sprays, a palm frond, a banana leaf."""
    cv = LeafCanvas(31)
    r = cv.rng
    # broad1: twigs fanning up from the bottom centre (a dense terminal cluster)
    cv.rect("broad1", 0, 0, 512, 512)
    for k in range(9):
        a = -math.pi / 2 + (k - 4) * 0.33 + r.uniform(-0.1, 0.1)
        spray(cv, np.array([256.0, 500.0]), a, r.uniform(170, 260), 9, 62, 26, G_MID if k % 3 else G_DARK)
    # broad2: denser, darker; leaves overlapping into a mass
    cv.rect("broad2", 512, 0, 1024, 512)
    for k in range(13):
        a = -math.pi / 2 + (k - 6) * 0.24 + r.uniform(-0.1, 0.1)
        spray(cv, np.array([768.0, 505.0]), a, r.uniform(150, 250), 10, 52, 24, G_DARK if k % 2 else G_MID)
    # palm frond: rachis from the left edge curving right and down, leaflets both sides drooping
    cv.rect("palm", 0, 512, 512, 1024)
    base = np.array([8.0, 700.0])
    t = np.linspace(0, 1, 40)
    rach = np.stack([base[0] + t * 490, base[1] - 90 * np.sin(t * 2.4) + 120 * t * t], 1)
    cv.stem([tuple(p) for p in rach], 5, (120, 120, 60), h=140)
    for i in range(4, 40):
        p = rach[i]
        tang = rach[min(i + 1, 39)] - rach[i - 1]
        a0 = math.atan2(tang[1], tang[0])
        L = 150 * math.sin(math.pi * (i / 40) ** 0.8) + 20
        for side in (1, -1):
            a = a0 + side * r.uniform(0.6, 0.9)
            cv.leaf(p, a, L, 13, G_MID if (i + side) % 3 else G_LIGHT, shape="lance", droop=r.uniform(0.25, 0.5), vein=True)
    # banana leaf: one big blade up the middle of its cell, torn
    cv.rect("banana", 512, 512, 1024, 1024)
    cv.stem([(768, 1022), (768, 900)], 16, (128, 140, 70), h=150)
    cv.leaf(np.array([768.0, 905.0]), -math.pi / 2 + 0.03, 372, 220, (70, 108, 34), shape="banana", tear=22,
            mid=(168, 172, 92), hue_jit=0.04)
    return cv.finish()


def foliage_b():
    """Undergrowth: fern, bamboo spray, grass, rice, elephant ear, vine, dense far canopy."""
    cv = LeafCanvas(47)
    r = cv.rng
    # fern frond, vertical, pinnae both sides
    cv.rect("fern", 0, 0, 512, 512)
    t = np.linspace(0, 1, 36)
    rach = np.stack([256 + 40 * np.sin(t * 2.2) * t, 505 - t * 490], 1)
    cv.stem([tuple(p) for p in rach], 3, (70, 80, 30))
    for i in range(3, 35):
        L = 150 * math.sin(math.pi * (i / 36) ** 0.75) + 10
        for side in (1, -1):
            a = -math.pi / 2 + side * 1.15 + r.uniform(-0.08, 0.08)
            p = rach[i]
            # a pinna is a row of tiny lobes: draw a narrow lance plus notches
            cv.leaf(p, a, L, 16, G_MID, shape="lance", droop=0.15, vein=True, hue_jit=0.05)
    # bamboo spray
    cv.rect("bamboo", 512, 0, 1024, 512)
    for k in range(7):
        root = np.array([530.0 + k * 14, 500.0 - k * 30])
        a = -0.45 - k * 0.13 + r.uniform(-0.1, 0.1)
        pts = [root + np.array([math.cos(a), math.sin(a)]) * 380 * s for s in np.linspace(0, 1, 6)]
        cv.stem([tuple(p) for p in pts], 2, (110, 112, 60))
        for j in range(8):
            p = root + np.array([math.cos(a), math.sin(a)]) * 380 * r.uniform(0.25, 0.95)
            for _ in range(3):
                cv.leaf(p, a + r.uniform(0.3, 1.6), r.uniform(70, 105), 13, G_LIGHT if r.random() < 0.4 else G_MID,
                        shape="lance", droop=r.uniform(0.2, 0.45), hue_jit=0.08)
    # grass clump (512 x 256)
    cv.rect("grass", 0, 512, 512, 768)
    for _ in range(70):
        x = 256 + r.normal(0, 70)
        a = -math.pi / 2 + (x - 256) / 300 + r.uniform(-0.25, 0.25)
        cv.leaf(np.array([x, 766.0]), a, r.uniform(120, 245), r.uniform(6, 11), G_MID if r.random() < 0.6 else G_YEL,
                shape="blade", droop=r.uniform(0.0, 0.35), vein=False, hue_jit=0.15)
    # rice clump (512 x 256): upright blades, drooping golden-green panicles
    cv.rect("rice", 0, 768, 512, 1024)
    for _ in range(55):
        x = 256 + r.normal(0, 55)
        a = -math.pi / 2 + (x - 256) / 400 + r.uniform(-0.15, 0.15)
        cv.leaf(np.array([x, 1022.0]), a, r.uniform(150, 240), r.uniform(5, 8), (92, 128, 40),
                shape="blade", droop=r.uniform(0.0, 0.2), vein=False, hue_jit=0.1)
    for _ in range(14):
        x = 256 + r.normal(0, 60)
        top = np.array([x, 1022.0 - r.uniform(180, 235)])
        cv.stem([(x, 1022), tuple(top)], 2, (130, 140, 60))
        for g in range(9):
            p = top + np.array([r.uniform(-4, 14), g * 7.0])
            cv.leaf(p, math.pi / 2 - 0.4 + r.uniform(-0.3, 0.3), 14, 6, (176, 160, 70), vein=False, hue_jit=0.1)
    # elephant ear (Alocasia)
    cv.rect("alocasia", 512, 512, 768, 768)
    cv.stem([(640, 766), (640, 700)], 6, (100, 120, 50))
    cv.leaf(np.array([640.0, 700.0]), -math.pi / 2, 175, 150, (48, 86, 26), shape="heart", mid=(140, 160, 80), hue_jit=0.04)
    # hanging vine strand (256 x 512)
    cv.rect("vine", 768, 512, 1024, 1024)
    t = np.linspace(0, 1, 30)
    strand = np.stack([896 + 30 * np.sin(t * 7), 515 + t * 500], 1)
    cv.stem([tuple(p) for p in strand], 2.5, (80, 70, 40))
    for i in range(1, 30):
        cv.leaf(strand[i], math.pi / 2 + (1 if i % 2 else -1) * r.uniform(0.6, 1.3), r.uniform(26, 42), 20, G_MID if i % 3 else G_DARK,
                shape="heart", droop=0.2, vein=False)
    # dense canopy blob for far trees / canopy fill
    cv.rect("blob", 512, 768, 768, 1024)
    for _ in range(140):
        ang = r.uniform(0, 2 * math.pi)
        rad = 110 * math.sqrt(r.uniform(0, 1))
        p = np.array([640 + math.cos(ang) * rad, 896 + math.sin(ang) * rad * 0.92])
        cv.leaf(p, r.uniform(0, 2 * math.pi), r.uniform(18, 28), 11, G_DARK if r.random() < 0.5 else G_MID, vein=False, hue_jit=0.15)
    return cv.finish()


# ===================================================================== thatch and the camp atlas

def thatch():
    """Nipa-palm thatch: overlapping courses of folded fronds, grey-brown and weathered."""
    s = Synth(S, 1.0, 77)
    course = 0.125
    row = np.floor(s.y / course)
    v = (s.y % course) / course
    fib = s.noise(beta=0.4, fmin=120, aniso=(1.0, 0.03))
    edge = s.smooth(0.0, 0.08, v) * s.smooth(1.0, 0.75, v)
    shade = 0.55 + 0.45 * v
    tone = s.smooth(-1.5, 1.5, s.noise(beta=2.2, fmin=2))
    alb = s.mix(s.col((0.34, 0.28, 0.2)), s.col((0.46, 0.4, 0.3)), tone)
    alb = alb * (shade * (1 + fib * 0.12))[..., None]
    moss = s.smooth(1.0, 2.4, s.noise(beta=2.4, fmin=2))
    alb = s.mix(alb, s.col((0.2, 0.24, 0.12)), moss * 0.4)
    h = v * 0.02 + fib * 0.001
    rough = 0.9
    return result(alb, h, rough, s=s, ao_k=0.8, nstr=1.0, extra_ao=(0.5 + 0.5 * edge))


LATIN = FontSet("latin")
SANS = A.SANS
SERIF = A.SERIF
C = A.C


def camp_atlas():
    cv = A.Canvas(S, 91)
    r = np.random.default_rng(91)
    # ---- teak log ends: growth rings, checks, two stamped with the red seal
    for i in range(4):
        x0 = i * 256
        name = "log_end_%d" % i
        cv.rect(name, x0, 0, x0 + 256, 256)
        cx, cy = x0 + 128, 128
        cv.box(x0, 0, x0 + 256, 256, col=C(70, 48, 30), h=40, r=230, m=0, e=0)
        for k in range(30, 0, -1):
            rad = k * 4.1 + r.uniform(-1, 1)
            t = k / 30
            c = (150 + 40 * t + r.uniform(-12, 12), 96 + 30 * t, 52 + 16 * t)
            if k == 30:
                c = (84, 56, 34)  # sapwood/bark rim
            cv.dc.ellipse(cv.px(cx - rad, cy - rad * 0.97, cx + rad, cy + rad * 0.97), fill=C(*c))
            cv.dh.ellipse(cv.px(cx - rad, cy - rad * 0.97, cx + rad, cy + rad * 0.97), fill=60 + (k % 2) * 8)
        for _ in range(3):
            a = r.uniform(0, 2 * math.pi)
            cv.dc.line(cv.px(cx, cy, cx + math.cos(a) * 110, cy + math.sin(a) * 110), fill=C(50, 32, 20), width=int(3 * cv.k))
            cv.dh.line(cv.px(cx, cy, cx + math.cos(a) * 110, cy + math.sin(a) * 110), fill=10, width=int(3 * cv.k))
        if i < 2:
            # the triad's seal: a red square, 紅柚, and a painted lot number
            cv.box(cx - 46, cy - 46, cx + 46, cy + 46, col=C(168, 16, 14), h=70, r=190)
            cv.box(cx - 40, cy - 40, cx + 40, cy + 40, col=C(150, 72, 40), h=60, r=200)
            cv.text(SERIF, (cx, cy - 2), "紅柚", 34, col=C(168, 16, 14), h=72, tracking=0.0)
            cv.text(LATIN, (cx, cy + 74), "NO.%d%02d" % (7 + i, int(r.integers(10, 99))), 26, col=C(230, 230, 220), h=70)
        cv.weather(x0, 0, x0 + 256, 256, 0.6, streaks=False)
    # ---- camp sign on a plank: 紅柚木林場 / CẤM VÀO
    cv.rect("sign_camp", 0, 256, 512, 384)
    cv.box(0, 256, 512, 384, col=C(92, 70, 48), h=60, r=220)
    for k in range(4):
        cv.dc.line(cv.px(0, 288 + k * 32, 512, 288 + k * 32), fill=C(62, 46, 30), width=int(2 * cv.k))
    cv.text(SERIF, (256, 300), "紅柚木林場", 62, col=C(176, 20, 18), h=90, tracking=0.08)
    cv.text(LATIN, (256, 357), "CẤM VÀO - KHU VỰC TƯ NHÂN", 30, col=C(236, 232, 220), h=80, tracking=0.08)
    cv.weather(0, 256, 512, 384, 1.0)
    # ---- danger sign: 危險 / NGUY HIỂM, red on white, a skull's worth of warning
    cv.rect("sign_danger", 512, 256, 768, 384)
    cv.box(512, 256, 768, 384, col=C(226, 222, 210), h=50, r=180)
    cv.box(518, 262, 762, 378, col=C(190, 22, 20), h=50, r=180)
    cv.box(526, 270, 754, 370, col=C(232, 228, 214), h=50, r=180)
    cv.text(SANS, (640, 300), "危險", 52, col=C(190, 22, 20), h=90, tracking=0.2)
    cv.text(LATIN, (640, 348), "NGUY HIỂM", 34, col=C(30, 30, 30), h=80, tracking=0.1)
    cv.weather(512, 256, 768, 384, 1.0)
    # ---- rice sack print on woven poly
    cv.rect("rice_sack", 768, 256, 1024, 384)
    cv.box(768, 256, 1024, 384, col=C(214, 208, 190), h=40, r=230)
    for k in range(0, 256, 6):
        cv.dc.line(cv.px(768 + k, 256, 768 + k, 384), fill=C(200, 194, 176), width=1)
    cv.text(SANS, (850, 310), "米", 70, col=C(36, 110, 46), h=60)
    cv.text(LATIN, (950, 300), "25KG", 28, col=C(160, 30, 26), h=60)
    cv.text(LATIN, (950, 340), "GẠO", 30, col=C(36, 110, 46), h=60)
    cv.weather(768, 256, 1024, 384, 0.7, streaks=False)
    # ---- calendar poster (a red-gold dragon year calendar, faded)
    cv.rect("calendar", 0, 384, 256, 640)
    cv.box(0, 384, 256, 640, col=C(196, 30, 28), h=30, r=200)
    cv.box(14, 398, 242, 520, col=C(220, 176, 90), h=30, r=200)
    cv.dc.arc(cv.px(40, 410, 216, 520), 200, 520, fill=C(160, 24, 20), width=int(9 * cv.k))
    cv.text(SERIF, (128, 455), "福", 76, col=C(170, 22, 20), h=60)
    for row in range(5):
        for col in range(7):
            cv.box(18 + col * 32, 530 + row * 20, 44 + col * 32, 546 + row * 20, col=C(236, 226, 200), h=30, r=200)
    cv.weather(0, 384, 256, 640, 1.0)
    # ---- spirit-house red and gold
    cv.rect("shrine", 256, 384, 512, 512)
    cv.box(256, 384, 512, 512, col=C(150, 20, 16), h=40, r=120)
    for k in range(5):
        cv.box(270 + k * 48, 396, 300 + k * 48, 500, col=C(210, 166, 64), h=70, r=90, m=150)
    cv.text(SERIF, (384, 448), "神", 60, col=C(150, 20, 16), h=80)
    cv.weather(256, 384, 512, 512, 0.6, streaks=False)
    # ---- mahjong tiles and a scatter of cards
    cv.rect("mahjong", 256, 512, 512, 640)
    cv.box(256, 512, 512, 640, col=C(30, 90, 50), h=20, r=240)
    for k in range(12):
        x = 262 + (k % 6) * 41
        y = 520 + (k // 6) * 60
        cv.box(x, y, x + 36, y + 52, col=C(236, 232, 214), h=90, r=80, radius=4)
        cv.text(SANS, (x + 18, y + 26), "一二三四五六七八九中發萬"[k], 26, col=C(30, 80, 40) if k % 3 else C(170, 30, 26), h=110)
    # ---- taped bricks of product with a red tiger stamp
    cv.rect("bricks", 512, 384, 768, 512)
    cv.box(512, 384, 768, 512, col=C(198, 186, 150), h=60, r=150)
    for k in range(5):
        cv.box(512, 390 + k * 26, 768, 398 + k * 26, col=C(170, 160, 120), h=70, r=80)
    cv.box(600, 410, 680, 490, col=C(180, 26, 24), h=70, r=160)
    cv.text(SERIF, (640, 448), "虎", 56, col=C(220, 200, 150), h=80)
    cv.text(LATIN, (640, 500), "999", 18, col=C(180, 26, 24), h=70)
    # ---- banknotes in bundles
    cv.rect("cash", 512, 512, 768, 640)
    for k in range(4):
        y = 512 + k * 32
        cv.box(512, y, 768, y + 32, col=C(116, 136, 120) if k % 2 else C(150, 110, 120), h=60 + k * 5, r=200)
        cv.box(628, y, 652, y + 32, col=C(224, 212, 180), h=80, r=180)
        cv.dc.ellipse(cv.px(540, y + 6, 566, y + 26), outline=C(70, 80, 70), width=int(2 * cv.k))
    # ---- straw mat (woven pandanus)
    cv.rect("mat", 768, 384, 1024, 640)
    cv.box(768, 384, 1024, 640, col=C(186, 156, 100), h=40, r=230)
    for k in range(0, 256, 16):
        for j in range(0, 256, 16):
            c = C(170, 140, 86) if (k // 16 + j // 16) % 2 else C(198, 170, 110)
            if 96 <= k < 160:
                c = C(140, 36, 30) if (k // 16 + j // 16) % 2 else C(120, 30, 26)
            cv.box(768 + j, 384 + k, 768 + j + 16, 384 + k + 16, col=c, h=40 + ((k // 16 + j // 16) % 2) * 30, r=230)
    cv.weather(768, 384, 1024, 640, 0.9, streaks=False)
    # ---- campfire embers (glowing coals, emission)
    cv.rect("embers", 0, 640, 256, 896)
    cv.box(0, 640, 256, 896, col=C(26, 20, 16), h=30, r=240)
    for _ in range(260):
        x, y = r.uniform(6, 250), 640 + r.uniform(6, 250)
        rad = r.uniform(4, 14)
        hot = r.uniform(0, 1)
        c = C(255, 120 + 100 * hot, 40 + 50 * hot) if hot > 0.35 else C(60, 44, 36)
        cv.dc.ellipse(cv.px(x - rad, y - rad, x + rad, y + rad), fill=c)
        cv.dh.ellipse(cv.px(x - rad, y - rad, x + rad, y + rad), fill=int(60 + rad * 6))
        if hot > 0.35:
            cv.de.ellipse(cv.px(x - rad, y - rad, x + rad, y + rad), fill=int(120 + 135 * hot))
    # ---- charred wood
    cv.rect("char", 256, 640, 512, 768)
    cv.box(256, 640, 512, 768, col=C(22, 20, 18), h=50, r=240)
    for _ in range(90):
        x, y = r.uniform(256, 512), r.uniform(640, 768)
        cv.dc.rectangle(cv.px(x, y, x + r.uniform(6, 24), y + r.uniform(3, 8)), fill=C(40, 36, 32))
        cv.dh.rectangle(cv.px(x, y, x + r.uniform(6, 24), y + r.uniform(3, 8)), fill=20)
    # ---- a teak board face with the seal (sawn planks stacked at the mill)
    cv.rect("teak_board", 256, 768, 512, 896)
    cv.box(256, 768, 512, 896, col=C(150, 100, 56), h=50, r=170)
    for k in range(40):
        y = 768 + k * 3.2
        cv.dc.line(cv.px(256, y + r.uniform(-1, 1), 512, y + r.uniform(-2, 2)), fill=C(128 + r.uniform(-14, 14), 82, 44), width=int(1.2 * cv.k))
    cv.box(460, 790, 500, 830, col=C(168, 16, 14), h=60, r=190)
    # ---- dried blood on dirt (alpha is not available here: blood stains are drawn on the ground layer by decals)
    cv.rect("tarp_print", 512, 640, 1024, 768)
    cv.box(512, 640, 1024, 768, col=C(30, 78, 150), h=40, r=150)
    for k in range(0, 512, 32):
        cv.dc.line(cv.px(512 + k, 640, 512 + k, 768), fill=C(24, 66, 130), width=int(2 * cv.k))
    cv.weather(512, 640, 1024, 768, 1.0)
    # ---- generator and engine plates
    cv.rect("plate", 512, 768, 768, 896)
    cv.box(512, 768, 768, 896, col=C(190, 170, 40), h=60, r=120, m=60)
    cv.text(LATIN, (640, 810), "DIESEL 12HP", 30, col=C(30, 30, 30), h=90, tracking=0.1)
    cv.text(SANS, (640, 856), "柴油發電機", 34, col=C(30, 30, 30), h=90)
    cv.weather(512, 768, 768, 896, 1.0)
    # ---- the paddy hut's red cloth and a faded Buddhist flag strip
    cv.rect("cloth", 768, 768, 1024, 896)
    for k in range(5):
        cv.box(768 + k * 51, 768, 768 + (k + 1) * 51, 896, col=[C(40, 70, 160), C(230, 200, 40), C(190, 30, 28), C(236, 236, 230), C(220, 120, 30)][k], h=30, r=230)
    cv.weather(768, 768, 1024, 896, 1.0)
    # ---- beer crate (plastic) side
    cv.rect("crate", 0, 896, 256, 1024)
    cv.box(0, 896, 256, 1024, col=C(28, 96, 50), h=50, r=120)
    for k in range(4):
        cv.box(16 + k * 60, 916, 60 + k * 60, 950, col=C(18, 66, 34), h=10, r=120)
    cv.text(LATIN, (128, 985), "BIA", 40, col=C(236, 232, 210), h=80)
    # ---- the dried fish and meat strung by the cook shelter
    cv.rect("fish", 256, 896, 512, 1024)
    cv.box(256, 896, 512, 1024, col=C(80, 64, 44), h=40, r=150)
    for k in range(6):
        x = 270 + k * 40
        cv.dc.ellipse(cv.px(x, 905, x + 32, 1015), fill=C(176, 150, 106))
        cv.dh.ellipse(cv.px(x, 905, x + 32, 1015), fill=120)
    cv.rect("blank", 512, 896, 1024, 1024)
    cv.box(512, 896, 1024, 1024, col=C(128, 128, 128), h=0, r=200)
    return cv.finish()


# ===================================================================== build

def world_slices():
    meta = json.load(open(os.path.join(WORLD, "materials.json")))
    ws, cols = meta["size"], meta["cols"]
    alb = np.asarray(Image.open(os.path.join(WORLD, "world_albedo.webp")).convert("RGBA"))
    nrm = np.asarray(Image.open(os.path.join(WORLD, "world_normal.webp")).convert("RGB"))
    orm = np.asarray(Image.open(os.path.join(WORLD, "world_orm.webp")).convert("RGB"))
    out = []
    for name in REUSED:
        L = meta["layers"][name]
        i = L["index"]
        y, x = (i // cols) * ws, (i % cols) * ws
        cut = [arr[y:y + ws, x:x + ws] for arr in (alb, nrm, orm)]
        if ws != S:
            cut = [np.asarray(Image.fromarray(c).resize((S, S), Image.LANCZOS)) for c in cut]
        out.append((name, L, cut))
    return out


def to8(a):
    return (np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8)


def main():
    os.makedirs(CACHE, exist_ok=True)
    os.makedirs(OUT, exist_ok=True)
    layers = []  # (name, info, (a8, n8, o8))
    for name, L, cut in world_slices():
        layers.append((name, {k: v for k, v in L.items() if k != "index"}, cut))

    def add(name, r, tile, tint, extra=None):
        a8 = np.concatenate([to8(r["albedo"]), to8(r["emit"])[..., None]], -1)
        lin = np.clip(r["albedo"], 0, 1) ** 2.2
        cover = r["emit"] > 0.5 if extra and extra.get("alpha") else np.ones(r["emit"].shape, bool)
        info = {"tile_m": tile, "tint": tint, "mean_linear": [round(float(c), 4) for c in lin[cover].reshape(-1, 3).mean(0)],
                "rough": round(float(r["orm"][..., 1].mean()), 3)}
        if "rects" in r:
            info["rects"] = r["rects"]
        if extra:
            info.update(extra)
        layers.append((name, info, (a8, to8(r["normal"]), to8(r["orm"]))))

    for name in SCANS:
        print("scan", name, flush=True)
        r, tile, tint = scan_layer(name)
        add(name, r, tile, tint)
    print("thatch", flush=True)
    add("thatch", thatch(), 1.0, False)
    print("foliage_a", flush=True)
    add("foliage_a", foliage_a(), 1.0, True, {"alpha": True})
    print("foliage_b", flush=True)
    add("foliage_b", foliage_b(), 1.0, True, {"alpha": True})
    print("camp_atlas", flush=True)
    add("camp_atlas", camp_atlas(), 1.0, False)

    cols = 6
    rows = (len(layers) + cols - 1) // cols
    alb = np.zeros((rows * S, cols * S, 4), np.uint8)
    nrm = np.zeros((rows * S, cols * S, 3), np.uint8)
    nrm[..., :] = (128, 128, 255)
    orm = np.zeros((rows * S, cols * S, 3), np.uint8)
    orm[..., :] = (255, 255, 0)
    meta = {"size": S, "cols": cols, "rows": rows, "layers": {}}
    thumbs = []
    for i, (name, info, (a8, n8, o8)) in enumerate(layers):
        y, x = (i // cols) * S, (i % cols) * S
        alb[y:y + S, x:x + S] = a8
        nrm[y:y + S, x:x + S] = n8
        orm[y:y + S, x:x + S] = o8
        info = dict(info)
        info["index"] = i
        meta["layers"][name] = info
        t = Image.new("RGB", (512, 276), (16, 16, 16))
        rgb = a8[..., :3].astype(np.float32)
        if info.get("alpha"):
            m = a8[..., 3:4].astype(np.float32) / 255
            rgb = rgb * m + np.array([200, 200, 210]) * (1 - m)
        t.paste(Image.fromarray(rgb.astype(np.uint8)).resize((256, 256)), (0, 0))
        t.paste(Image.fromarray(n8).resize((256, 256)), (256, 0))
        ImageDraw.Draw(t).text((4, 260), "%d %s" % (i, name), fill=(255, 255, 255))
        thumbs.append(t)
    Image.fromarray(alb, "RGBA").save(os.path.join(OUT, "jungle_albedo.webp"), quality=92, method=5, exact=True)
    Image.fromarray(nrm, "RGB").save(os.path.join(OUT, "jungle_normal.webp"), quality=94, method=5)
    Image.fromarray(orm, "RGB").save(os.path.join(OUT, "jungle_orm.webp"), quality=92, method=5)
    with open(os.path.join(OUT, "materials.json"), "w") as f:
        json.dump(meta, f, indent=1)
    sheet = Image.new("RGB", (512 * 4, 276 * ((len(thumbs) + 3) // 4)))
    for k, t in enumerate(thumbs):
        sheet.paste(t, ((k % 4) * 512, (k // 4) * 276))
    sheet.save(os.path.join(CACHE, "contact.png"))
    print("layers:", len(layers), "grid", cols, "x", rows)


if __name__ == "__main__":
    main()
