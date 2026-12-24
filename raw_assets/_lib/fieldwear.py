"""Service-worn finishes for guns, laid down in the order a real one gets them.

Owner, 2026-12-24: guns in this game must not have "a slightly cartoony base". What reads as a toy is an even
colour, an even sheen, and wear drawn as a neat bright line on every edge. So nothing here is even, and none of the
marks are drawn: chips, scratches, runs and grime come from photographed surfaces (raw_assets/_lib/scans/, ambientCG,
CC0), and where they land depends on the part: its edges, its corners, what rubs it.

    bare metal -> hard coat -> sprayed paint -> chips, rubs and scratches through both -> soot, oil, dust

Input: the maps bakeutil.bake_maps() leaves (position, normal, material, cavity and edges, tangent normal). They bake
once; a finish then takes well under a minute, so it can be judged and changed. Needs NumPy, SciPy and Pillow:

    gun = fieldwear.Surface(maps_dir, step=1)       # step=2 for a quick look
    ... masks from gun.edge, gun.cavity, gun.scan(...), gun.noise(...), gun.zone(...)
    gun.save(out_dir, "hati", base, rough, metal, height, glow)
"""
import json
import os

import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt, gaussian_filter, map_coordinates, zoom

SCANS = os.path.join(os.path.dirname(os.path.abspath(__file__)), "scans")


def ramp(x, a, b):
    """0 at a, 1 at b, eased."""
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    if getattr(b, "ndim", 0) == 2 or np.ndim(a) == 2 or isinstance(b, tuple) or isinstance(a, tuple):
        t = np.asarray(t)[:, None]
    return a + (np.asarray(b, np.float32) - a) * t


class Surface:
    """The gun's texels as flat arrays, and the ways to ask about them."""

    def __init__(self, maps, step=1):
        load = lambda n: np.load(os.path.join(maps, n + ".npy"))
        seen = load("seen")[::step, ::step]
        self.size = seen.shape[0]
        self.where = np.nonzero(seen)
        self.seen = seen
        # Along a sharp edge a few rays meet the inside of the next wall: those texels take their neighbour's answer.
        tan = load("tan")[::step, ::step]
        lost = seen & (tan[..., 2] < .52)
        near = distance_transform_edt(lost | ~seen, return_distances=False, return_indices=True)
        self.where_from = tuple(np.where(lost, near[i], np.indices(seen.shape)[i])[self.where] for i in (0, 1))
        pick = lambda a: a[::step, ::step][self.where_from]
        self.pos = pick(load("pos")).astype(np.float32)
        n = pick(load("nor")).astype(np.float32)
        self.nor = n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-4)
        self.id = pick(load("id"))
        self.tan = pick(load("tan")).astype(np.float32)
        cav = load("cav").astype(np.float32)
        while cav.shape[0] < self.size:
            cav = cav.repeat(2, 0).repeat(2, 1)
        k = cav.shape[0] // self.size
        cav = cav[::k, ::k]
        cav = np.stack([gaussian_filter(cav[:, :, i], .7) for i in range(3)], -1)[self.where_from]
        self.cavity = 1 - np.clip(cav[:, 0], 0, 1)
        self.edge = np.clip((1 - cav[:, 1]) * 2, 0, 1)            # within a millimetre of a corner
        self.rim = np.clip((1 - cav[:, 2]) * 2, 0, 1)             # within three
        with open(os.path.join(maps, "kinds.json")) as f:
            self.kinds = json.load(f)
        w = np.abs(self.nor) ** 4 + 1e-6
        self.weight = w / w.sum(1, keepdims=True)
        self._scan = {}

    def is_(self, *names):
        return np.isin(self.id, [self.kinds.index(n) + 1 for n in names])

    def per_kind(self, table, default=0.0):
        """One value (or colour) for each texel, by what it's made of."""
        first = np.asarray(next(iter(table.values())), np.float32)
        lut = np.zeros((len(self.kinds) + 1,) + first.shape, np.float32) + np.asarray(default, np.float32)
        for name, v in table.items():
            lut[self.kinds.index(name) + 1] = v
        return lut[self.id]

    def scan(self, name, width, turn=0.0, shift=(0.0, 0.0)):
        """A scanned surface `width` metres across, laid on from the three sides. A greyscale file gives one value a
        texel, a colour one (wood, leather) three, linear. `turn` 0 runs the picture's width along the bore."""
        if name not in self._scan:
            self._scan[name] = np.asarray(Image.open(os.path.join(SCANS, name + ".jpg")), np.float32) / 255
        img = self._scan[name]
        h, w = img.shape[:2]
        c, s = np.cos(turn), np.sin(turn)
        out = np.zeros((len(self.pos),) + img.shape[2:], np.float32)
        x, y, z = self.pos.T
        for axis, (a, b) in enumerate(((y, z), (x, z), (x, y))):
            u = (a * c - b * s) / width + shift[0] + axis * .37
            v = (a * s + b * c) / width + shift[1] + axis * .61
            i, j = (v * h).astype(np.int64) % h, (u * w).astype(np.int64) % w
            out += img[i, j] * (self.weight[:, axis] if img.ndim == 2 else self.weight[:, axis, None])
        return out if img.ndim == 2 else out ** 2.2

    def noise(self, size, seed, octaves=3):
        """Smooth noise in the gun's own space, features about `size` metres, mean 0, spread 1."""
        rng = np.random.default_rng(seed)
        out, amp, total = np.zeros(len(self.pos), np.float32), 1.0, 0.0
        for o in range(octaves):
            grid = rng.normal(size=(32, 32, 32)).astype(np.float32)
            at = (self.pos / (size / 2 ** o) + 100 + o * 7.3).T
            out += amp * map_coordinates(grid, at, order=1, mode="grid-wrap")
            total += amp * amp
            amp *= .55
        return out / np.sqrt(total) * 1.6

    def zone(self, centre, radius):
        """1 at `centre`, gone at `radius` (metres; a number or one for each axis)."""
        d = (self.pos - np.asarray(centre, np.float32)) / np.asarray(radius, np.float32)
        return ramp((d * d).sum(1), 1.0, 0.0)

    def _sheet(self, flat, fill=0.0):
        a = np.full((self.size, self.size) + flat.shape[1:], fill, np.float32)
        a[self.where] = flat
        return a

    def _pad(self, sheet):
        """Runs the islands' colours out past their edges, so mipmaps don't pull in the gaps."""
        if not hasattr(self, "_near"):
            self._near = distance_transform_edt(~self.seen, return_distances=False, return_indices=True)
        return sheet[self._near[0], self._near[1]]

    def save(self, out, prefix, base, rough, metal, height, glow, size=2048, relief=1.0):
        """`base` linear colour, `height` in metres. The relief goes into the baked tangent normal."""
        os.makedirs(out, exist_ok=True)
        h = self._pad(self._sheet(height.astype(np.float32)))
        p = self._pad(self._sheet(self.pos))
        gx, gy = np.gradient(h, axis=1), np.gradient(h, axis=0)
        # How much gun a texel covers, from the baked positions; seams between islands don't count.
        wide = np.median(np.linalg.norm(np.diff(p[::4], axis=1), axis=2)[self.seen[::4, 1:]])
        slope = np.clip(np.stack((-gx, -gy), -1) / max(wide, 1e-6) * relief, -.9, .9)
        n = self._pad(self._sheet(self.tan, 0.0)) * 2 - 1
        n = np.stack((n[..., 0] + slope[..., 0], n[..., 1] + slope[..., 1], n[..., 2]), -1)
        n /= np.maximum(np.linalg.norm(n, axis=2, keepdims=True), 1e-4)
        orm = np.stack((1 - np.clip(self.cavity, 0, 1) ** 1.2 * .85, np.clip(rough, .05, 1), np.clip(metal, 0, 1)), -1)

        def shrink(a):
            k = a.shape[0] // size
            return a.reshape(size, k, size, k, -1).mean((1, 3)) if k > 1 else a

        def write(key, a, srgb=False):
            a = np.clip(a, 0, 1)
            if srgb:
                a = np.where(a <= .0031308, a * 12.92, 1.055 * a ** (1 / 2.4) - .055)
            # Images run top down, bakes bottom up.
            Image.fromarray(np.rint(a[::-1] * 255).astype(np.uint8)).save(os.path.join(out, f"{prefix}_{key}.png"))

        write("basecolor", shrink(self._pad(self._sheet(np.clip(base, 0, 1)))), True)
        write("orm", shrink(self._pad(self._sheet(orm))))
        n = shrink(n)
        n /= np.maximum(np.linalg.norm(n, axis=2, keepdims=True), 1e-4)
        write("normal", n * .5 + .5)
        if glow is not None:        # None: nothing on this gun lights up
            write("emission", shrink(self._sheet(np.clip(glow, 0, 1))), True)
