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
        # Reject back-facing hits and incomplete samples in Blender's UV padding.
        # A missed ray blended with a hit leaves a non-unit normal, a position
        # metres away and sometimes the id of a completely different material.
        tan = load("tan")[::step, ::step]
        ids = load("id")[::step, ::step]
        normals = load("nor")[::step, ::step].astype(np.float32)
        lost = seen & ((tan[..., 2] < .52) | (ids == 0) | (np.abs(np.linalg.norm(normals, axis=2) - 1) > .05))
        near = distance_transform_edt(lost | ~seen, return_distances=False, return_indices=True)
        self.where_from = tuple(near[i][self.where] for i in (0, 1))
        del near
        pick = lambda a: a[::step, ::step][self.where_from]
        self.pos = pick(load("pos")).astype(np.float32)
        n = normals[self.where_from]
        del normals
        self.nor = n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-4)
        self.id = ids[self.where_from]
        self.tan = tan[self.where_from].astype(np.float32)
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
        """Smooth noise, feature size in metres (one value or XYZ sizes), mean 0, spread 1."""
        rng = np.random.default_rng(seed)
        size = np.asarray(size, np.float32)
        out, amp, total = np.zeros(len(self.pos), np.float32), 1.0, 0.0
        for o in range(octaves):
            grid = rng.normal(size=(32, 32, 32)).astype(np.float32)
            at = (self.pos / (size / 2 ** o) + 100 + o * 7.3).T
            out += amp * map_coordinates(grid, at, order=1, mode="grid-wrap")
            total += amp * amp
            amp *= .55
        return out * np.float32(1.6 / np.sqrt(total))

    def brushed(self, size=.00065, length=.025, seed=5):
        """Drawn or belt-polished parts. Brush down the end faces, along the sides."""
        along = self.noise((length, size, size), seed, 2)
        across = self.noise((size, size, length), seed + 1, 2)
        return mix(along, across, ramp(np.abs(self.nor[:, 0]), .45, .85))

    def timber(self, mask, tone, width, angle=0., offset=(0., 0.)):
        """One oiled blank. Sample Wood063 down the grain in the XZ plane and
        through its thickness, without blending a second plank at rounded edges.
        Return just the selected texels' linear colour and their open pores."""
        scan = np.asarray(Image.open(os.path.join(SCANS, "wood_open_grain.jpg")), np.float32) / 255
        x, y, z = self.pos[mask].T
        c, s = np.cos(angle), np.sin(angle)
        u, v = x * c + z * s, z * c - x * s
        # A shallow arc in the growth rings shows on the roll of the stock.
        v += .18 * y + 7.0 * y ** 2 + .0023 * np.sin(58 * u + 23 * v)
        uv = ((v / width + offset[1]) * scan.shape[0], (u / width + offset[0]) * scan.shape[1])
        rgb = np.stack([map_coordinates(channel, uv, order=1, mode="grid-wrap")
                        for channel in scan.transpose(2, 0, 1)], axis=1) ** 2.2
        grain = rgb / np.maximum(np.median(rgb, axis=0), 1e-4)
        pores = ramp(grain.mean(axis=1), .8, .33)
        return np.asarray(tone, np.float32) * np.clip(grain, .18, 2.4), pores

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

    def save(self, out, prefix, base, rough, metal, height, glow, size=2048, relief=1.0, emission_size=None):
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

        def shrink(a, target=size):
            k = a.shape[0] // target
            return a.reshape(target, k, target, k, -1).mean((1, 3)) if k > 1 else a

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
            lights = self._sheet(np.clip(glow, 0, 1))
            if emission_size and np.any(glow):
                # Keep tiny lights bright after downsampling. Stop their
                # padding just outside the UVs, before an adjacent island.
                gap = max(2, min(14, 2 * self.size // emission_size))
                lights = self._pad(lights)
                lights[distance_transform_edt(~self.seen) > gap] = 0
            write("emission", shrink(lights, emission_size or size), True)


def finish_options():
    """Arguments shared by the gun finish scripts and bake_finished()."""
    import argparse
    p = argparse.ArgumentParser()
    p.add_argument("--maps", required=True)
    p.add_argument("--out", required=True)
    p.add_argument("--fast", action="store_true", help="half-resolution proof")
    return p.parse_args()


class Finish(Surface):
    """Apply a recipe to positions on the assembled weapon. The recipe assigns
    each material (process, linear RGB, roughness, metallic). The gun supplies
    the contact patches, moving surfaces and its own tool or handling marks."""

    # Micrometres of grain. Directional tool marks go on top of this.
    GRAIN = {"blue": 2, "machined": 3, "stamped": 5, "phosphate": 13, "anodised": 6,
             "paint": 5, "ceramic": 7, "cast": 24, "polymer": 13, "grip": 33,
             "phenolic": 4, "rubber": 15, "cartridge": 3, "mark": 0, "glass": 0,
             "lamp": 0, "recess": 0}

    def __init__(self, options, materials, condition, seed):
        super().__init__(options.maps, 2 if options.fast else 1)
        if set(materials) != set(self.kinds):
            raise ValueError("Check finish material names: " + str(set(materials) ^ set(self.kinds)))
        self.out = options.out
        self.fast = options.fast
        self.materials = materials
        self.condition = condition
        self.base, self.rough, self.metal = (self.per_kind({k: v[i] for k, v in materials.items()})
                                             for i in (1, 2, 3))
        self.work = ~self.process("lamp", "glass", "recess", "mark")
        self.mid = self.noise(.017, seed)
        self.fine = self.noise(.0028, seed + 1, 2)
        self.grain = self.noise(.00083, seed + 2, 2)
        self.film = self.scan("grease", .125, .12 * seed)
        cloud = self.scan("mottle", .12, .3 * seed) - .5
        hand = self.scan("grunge", .097, -.32 * seed) - .28

        # Break up reflections first. Keep the colour quiet and keep all
        # distress off glass, lettering and luminous inserts.
        self.height = self.grain * self.per_kind({k: self.GRAIN[v[0]] * 1.e-6 for k, v in materials.items()})
        self.base *= (1 + self.work * (.033 * self.mid + .016 * self.fine + .105 * cloud - .15 * hand))[:, None]
        self.rough += self.work * (.022 * self.mid + .011 * self.fine + .090 * cloud + .145 * hand)
        self.rough += self.grain * self.process("grip", "cast", "phosphate") * .027
        drawn = self.process("machined", "blue", "cartridge", "stamped")
        if drawn.any():
            draw = self.brushed(.00086, .039, seed + 3) * drawn
            self.height += 4.e-6 * draw
            self.rough += .022 * draw
        paint = self.process("paint")
        self.height += paint * 1.05e-5 * self.fine
        self.height += self.process("cast", "grip") * 2.8e-5 * self.fine

    def process(self, *names):
        return np.asarray([False] + [self.materials[k][0] in names for k in self.kinds])[self.id]

    def phenolic(self, mask, scale=.011, seed=52):
        """Short, swirling streaks of fibre just beneath a smooth pressed skin."""
        flow = self.noise((scale * 2.4, scale, scale), seed)
        fibre = np.sin(2.2 * flow + .45 * self.fine) * mask
        self.base *= (1 + .13 * fibre + .057 * flow * mask)[:, None]
        self.rough += .017 * fibre
        self.height -= 1.3e-5 * ramp(self.grain, -1.4, -2.2) * mask

    def coat(self, mask, colour, roughness, metallic):
        self.base = mix(self.base, colour, mask)
        self.rough = mix(self.rough, roughness, mask)
        self.metal = mix(self.metal, metallic, mask)

    def handle(self, touch, rub=0., turn=.1):
        """Hands change gloss. Only the areas in rub can break through to metal."""
        use = self.condition
        contact = np.clip(touch, 0., 1.) * self.work
        handled = contact * ramp(.15 * self.mid + self.film + .28, .03, .66)
        self.rough -= (.075 + .23 * use) * handled
        self.base *= (1 - .19 * handled * self.process("phosphate", "cast", "stamped"))[:, None]

        exposed = np.clip(rub, 0., 1.) * (1 - ramp(self.cavity, .24, .67))
        chips = self.scan("chips_a", .094, turn)
        thin = exposed * (.58 * self.edge + .29 * self.rim + .69 * chips * self.rim
                          + .19 * self.mid + .09 * self.fine)
        reveal = ramp(thin, 1.06 - .83 * use, 1.33 - .75 * use)
        blue = self.process("blue", "phosphate", "stamped", "machined")
        alloy = self.process("anodised", "ceramic", "paint", "cast")
        self.coat(reveal * blue, (.325, .319, .307), .31 + .04 * self.fine, .98)
        self.coat(reveal * alloy, (.265, .26, .249), .39 + .04 * self.fine, .88)
        self.height -= 2.5e-5 * reveal * alloy
        lines = ramp(self.scan("hairlines", .085, turn), .135, .33)
        score = lines * (blue | alloy) * use * np.maximum(exposed, contact)
        self.rough += .105 * score - .032 * self.rim * exposed * (blue | alloy)
        self.height -= 2.e-5 * score

    def write(self, name, lights=None, emission_size=256):
        """Leave dark oil in crevices. Keep emission on its original channels."""
        dirt = ramp(self.cavity + .072 * self.mid, .39, .91) * (.30 + .63 * self.condition) * self.work
        base = mix(self.base, (.019, .016, .013), dirt)
        rough = mix(self.rough, .61, .7 * dirt)
        glow = self.per_kind(lights) if lights else np.zeros_like(base)
        self.save(self.out, name, base, rough, self.metal, self.height, glow,
                  size=1024 if self.fast else 2048, emission_size=emission_size)
