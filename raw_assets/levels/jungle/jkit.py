"""Red Teak's extension of envkit.Kit (raw_assets/_lib/envkit.py).

Adds what an outdoor jungle map needs on top of the shared kit:

  kind        every face belongs to a mesh kind; the level picks a shader by
              the mesh-name suffix: main / detail (lightmapped, opaque),
              terrain (lightmapped, four ground layers blended by vertex
              weights), foliage / grass (alpha-cut cards, lit per vertex,
              wind), water (paddies, the mine pond), far (the vista, lit per
              vertex, no lightmap).
  per-vertex  tint (terrain blend weights, colour variation down a frond) and
              a second channel (foliage: wind weight) that faces otherwise
              take per face.
  card()      an alpha-cut quad mapped onto an atlas rect (leaves, fronds, rice).
"""
import math

import numpy as np
from scipy.ndimage import map_coordinates

from envkit import Kit, basis_from_dir, rot_z  # noqa: F401

KINDS = ("main", "detail", "terrain", "foliage", "grass", "water", "far")
LIT = ("main", "detail", "terrain")


class JKit(Kit):
    def __init__(self, materials_json, bounds, chunks=(4, 4)):
        super().__init__(materials_json, bounds, chunks)
        self.kind = "main"
        self.wet = 0.0
        self.VT = []  # per-vertex tint (nan = use the face tint)
        self.VW = []  # per-vertex second channel (foliage: wind weight, phase)

    def _add(self, verts, faces, uvs, layer, tint, emit, smooth=False):
        n = len(verts)
        self.VT.append(np.full((n, 3), np.nan, np.float32))
        self.VW.append(np.zeros((n, 2), np.float32))
        nf = len(self.F)
        super()._add(verts, faces, uvs, layer, tint, emit, smooth)
        kind = self.kind
        for i in range(nf, len(self.F)):
            v, uv, attrs = self.F[i]
            self.F[i] = (v, uv, attrs + (kind,))

    def raw(self, verts, faces, uvs, mat, vtint=None, vwind=None, tint=None, emit=0.0, smooth=True):
        """Faces in world space with per-vertex tint and wind. uvs: per-face (k, 2) arrays."""
        self._add(np.asarray(verts, np.float64), faces, uvs, self.L(mat), tint, emit, smooth)
        if vtint is not None:
            self.VT[-1][:] = vtint
        if vwind is not None:
            self.VW[-1][:] = vwind

    # ------------------------------------------------------------------ cards
    def card(self, base, right, up, w, h, mat, rect, tint=(0.5, 0.5, 0.5), wind=(0.0, 1.0), centred=False, flip=False, kind=None):
        """An alpha-cut card: bottom-centre at `base` (or centred), spanning `right` x w and `up` x h.
        wind = (weight at the bottom edge, weight at the top edge). Cards are kind foliage unless
        the kit is in grass (or `kind` says otherwise)."""
        keep_kind = self.kind
        self.kind = kind or (self.kind if self.kind in ("foliage", "grass") else "foliage")
        b = np.asarray(base, np.float64)
        r = np.asarray(right, np.float64)
        u = np.asarray(up, np.float64)
        r = r / (np.linalg.norm(r) + 1e-9) * w * 0.5
        u = u / (np.linalg.norm(u) + 1e-9) * h
        if centred:
            b = b - u * 0.5
        p = np.array([b - r, b + r, b + r + u, b - r + u])
        u0, v0, u1, v1 = self.rect(mat, rect) if isinstance(rect, str) else rect
        uv = np.array([(u0, 1 - v1), (u1, 1 - v1), (u1, 1 - v0), (u0, 1 - v0)])
        if flip:
            uv = uv[[1, 0, 3, 2]]
        vt = np.tile(np.asarray(tint, np.float32), (4, 1))
        ph = float(np.dot(b[:2], (0.37, 0.61)) % 6.283)
        vw = np.array([(wind[0], ph), (wind[0], ph), (wind[1], ph), (wind[1], ph)], np.float32)
        self.raw(p, [[0, 1, 2, 3]], [uv], mat, vtint=vt, vwind=vw, tint=tint, smooth=False)
        self.kind = keep_kind

    # ------------------------------------------------------------------ output
    def build_objects(self, name, ground):
        import bpy
        V = np.concatenate(self.V)
        VT = np.concatenate(self.VT)
        VW = np.concatenate(self.VW)
        buckets = {}
        for verts, uv, attrs in self.F:
            kind = attrs[8]
            centre = V[verts].mean(0)
            key = "%s_%s" % ("far" if kind == "far" else "c%02d" % self.chunk_of(centre), kind)
            buckets.setdefault(key, []).append((verts, uv, attrs))
        objs = {}
        for key, faces in buckets.items():
            used = sorted({i for f in faces for i in f[0]})
            remap = {o: n for n, o in enumerate(used)}
            polys = [[remap[i] for i in f[0]] for f in faces]
            me = bpy.data.meshes.new("%s_%s" % (name, key))
            me.from_pydata(V[used].tolist(), [], polys)
            me.update()
            nl = sum(len(p) for p in polys)
            uvs = np.concatenate([f[1] for f in faces]).astype(np.float32)
            col = np.zeros((nl, 4), np.float32)
            dat = np.zeros((nl, 2), np.float32)
            uv2 = uvs.copy()
            smooth = np.zeros(len(polys), bool)
            k = 0
            foliage = key.endswith(("_foliage", "_grass", "_far", "_water"))
            for fi, (vv, uv, attrs) in enumerate(faces):
                layer, tint, emit, wet = attrs[0], attrs[1], attrs[2], attrs[3]
                n = len(vv)
                vt = VT[vv]
                ft = np.asarray(tint if tint is not None else (0.5, 0.5, 0.5), np.float32)
                col[k:k + n, :3] = np.where(np.isnan(vt), ft, vt)
                col[k:k + n, 3] = layer / 255.0
                dat[k:k + n] = (emit, 1.0 - wet)
                if foliage:
                    uv2[k:k + n] = VW[vv]
                smooth[fi] = attrs[6]
                k += n
            if key.endswith("_main"):
                # glTF flips V: the world shader receives clearance in metres
                # in CUSTOM0.y. Interpolate clearance before shading tall posts.
                xyz = V[np.concatenate([f[0] for f in faces])]
                dat[:, 1] = 1 - (xyz[:, 2] - sample(ground, xyz[:, 0], xyz[:, 1]))
            uvl = me.uv_layers.new(name="UVMap")
            uvl.data.foreach_set("uv", uvs.ravel())
            lm = me.uv_layers.new(name="UV2")
            lm.data.foreach_set("uv", uv2.ravel())
            ca = me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
            ca.data.foreach_set("color", col.ravel())
            d = me.uv_layers.new(name="Data")
            d.data.foreach_set("uv", dat.ravel())
            me.uv_layers.active = uvl
            me.polygons.foreach_set("use_smooth", smooth)
            ob = bpy.data.objects.new(me.name, me)
            bpy.context.scene.collection.objects.link(ob)
            objs[key] = ob
        return objs


def frame(pos, yaw):
    R = rot_z(yaw)
    P = np.asarray(pos, np.float64)
    return R, (lambda local: P + R @ np.asarray(local, np.float64))


def sample(grid, x, y):
    """Bilinear interpolation of the one-metre ground grid (north last)."""
    half_y, half_x = (np.array(grid.shape) - 1) * .5
    coords = np.stack(np.broadcast_arrays(y + half_y, x + half_x))
    return map_coordinates(grid, coords.reshape(2, -1), order=1, mode="nearest").reshape(coords.shape[1:])


def smoothstep(a, b, x):
    t = np.clip((np.asarray(x, np.float64) - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


class Noise2:
    """Smooth value noise (tileless, for terrain): sum of octaves on lattices."""

    def __init__(self, seed, scale, octaves=3):
        self.rng = np.random.default_rng(seed)
        self.scale = scale
        self.oct = octaves
        self.tab = self.rng.uniform(-1, 1, (octaves, 256, 256))

    def __call__(self, x, y):
        x = np.asarray(x, np.float64)
        y = np.asarray(y, np.float64)
        out = np.zeros(np.broadcast(x, y).shape)
        amp, tot = 1.0, 0.0
        for o in range(self.oct):
            f = (2 ** o) / self.scale
            X, Y = x * f + 37.1 * o, y * f + 11.7 * o
            i, j = np.floor(X).astype(int), np.floor(Y).astype(int)
            u, v = X - i, Y - j
            u = u * u * (3 - 2 * u)
            v = v * v * (3 - 2 * v)
            t = self.tab[o]
            a = t[i % 256, j % 256]
            b = t[(i + 1) % 256, j % 256]
            c = t[i % 256, (j + 1) % 256]
            d = t[(i + 1) % 256, (j + 1) % 256]
            out += amp * ((a * (1 - u) + b * u) * (1 - v) + (c * (1 - u) + d * u) * v)
            tot += amp
            amp *= 0.5
        return out / tot


def ang_dir(deg):
    a = math.radians(deg)
    return np.array([math.cos(a), math.sin(a), 0.0])
