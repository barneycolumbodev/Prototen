"""Bakes the light of a lamp-lit map onto its walls, and into its air.

Cycles picks one of some 240 lamps for every sample, and most are behind a
wall: an hour of samples still left blotches that smeared over the pillars.
A baker for maps can do better, because it knows the lamps and can read light
it has already worked out:

1. Every texel asks every lamp that could reach it, with a few shadow rays
   each for soft edges. Nothing is left to chance but the edge of a shadow.
2. Bounced light is gathered on a smaller copy of the atlas: rays leave a
   texel, and take the light already baked where they land. Three rounds are
   three bounces.

Same units as Cycles' DIFFUSE bake (light / pi), same lamps, sky and glow:
one lamp over a plane was checked against it. Needs `embreex` (the ray
tracer, MIT) and scipy beside bpy; neither goes into the game.
"""
import math
import multiprocessing as mp
import os

import numpy as np

import lightmap_uv
import oidn

EPS = 0.004        # rays start this far off the surface (m)
LONE = 0.004       # lamps weaker than this on a texel are asked only now and then
_scene = None      # what the forked workers read


def _fields(o, albedo_names):
    """Triangles of a mesh with what light needs, from bake_attributes' colours."""
    me = o.data
    me.calc_loop_triangles()
    nt = len(me.loop_triangles)
    lo = np.zeros(nt * 3, np.int32)
    me.loop_triangles.foreach_get("loops", lo)
    nl = len(me.loops)
    vi = np.zeros(nl, np.int32)
    me.loops.foreach_get("vertex_index", vi)
    co = np.zeros(len(me.vertices) * 3, np.float32)
    me.vertices.foreach_get("co", co)
    mw = np.array(o.matrix_world, np.float32)
    co = co.reshape(-1, 3) @ mw[:3, :3].T + mw[:3, 3]
    nr = np.zeros(nl * 3, np.float32)
    me.corner_normals.foreach_get("vector", nr)
    nr = nr.reshape(-1, 3) @ np.linalg.inv(mw[:3, :3])
    out = [co[vi[lo]].reshape(-1, 3, 3), nr[lo].reshape(-1, 3, 3)]
    for name in albedo_names:
        c = np.zeros(nl * 4, np.float32)
        me.color_attributes[name].data.foreach_get("color", c)
        out.append(c.reshape(-1, 4)[lo, :3].reshape(-1, 3, 3).mean(1))
    return out, lo


class Scene:
    """`atlas`: the lit meshes (lightmap_uv.Atlas); `others`: meshes that only
    glow or stand in the way. Colours come from BakeCol, BakeEmit, BakeShell.
    `sky(directions)` is the light from outside, `lamps` a dict of arrays."""

    def __init__(self, atlas, others, lamps, sky, threads=0, log=print):
        self.atlas, self.lamps, self.sky, self.log = atlas, lamps, sky, log
        self.threads = threads or os.cpu_count()
        pos, nrm, alb, emi, shell, loops, glass = [], [], [], [], [], [], []
        at = 0
        for k, o in enumerate(list(atlas.objs) + list(others)):
            (p, n, a, e, s), lo = _fields(o, ("BakeCol", "BakeEmit", "BakeShell"))
            pos.append(p), nrm.append(n), alb.append(a), emi.append(e), shell.append(s[:, 0] > 0.5)
            lit = k < len(atlas.objs)
            loops.append(lo.reshape(-1, 3) + at if lit else np.full((len(p), 3), -1, np.int64))
            at += len(o.data.loops) if lit else 0
            glass.append(np.full(len(p), o.name.endswith("_glass")))
        cat = np.concatenate
        self.pos, self.nrm, self.alb, self.emi, self.loops = cat(pos), cat(nrm), cat(alb), cat(emi), cat(loops)
        shell, glass = cat(shell), cat(glass)
        self.blocks = np.flatnonzero(~shell & ~glass)  # lantern paper and bulbs let their own light out
        self.seen = np.flatnonzero(~glass)
        self.flat = np.cross(self.pos[:, 1] - self.pos[:, 0], self.pos[:, 2] - self.pos[:, 0])
        self.light = None
        self._texels = {}
        from embreex import rtcore_scene
        from embreex.mesh_construction import TriangleMesh
        self.shadow, self.world = rtcore_scene.EmbreeScene(), rtcore_scene.EmbreeScene()
        self._keep = (TriangleMesh(self.shadow, self.pos[self.blocks]), TriangleMesh(self.world, self.pos[self.seen]))
        # the trees are built on the first ray: do it before the workers fork
        for s in (self.shadow, self.world):
            s.run(np.zeros((1, 3), np.float32), np.ones((1, 3), np.float32))
        log("scene: %d triangles, %d lamps" % (len(self.pos), len(lamps["p"])))

    # -- texels -----------------------------------------------------------------

    def texels(self, size):
        """Which triangle covers each texel's centre, and where: flat index, triangle, barycentrics."""
        uv = self.atlas.packed.astype(np.float64)
        lit = np.flatnonzero(self.loops[:, 0] >= 0)
        t = uv[self.loops[lit]] * size - 0.5
        lo = np.maximum(np.ceil(t.min(1) - 1e-6), 0).astype(np.int64)
        hi = np.minimum(np.floor(t.max(1) + 1e-6), size - 1).astype(np.int64)
        wh = np.maximum(hi - lo + 1, 0)
        n = wh[:, 0] * wh[:, 1]
        e1, e2 = t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]
        det = e1[:, 0] * e2[:, 1] - e1[:, 1] * e2[:, 0]
        det = np.where(np.abs(det) < 1e-12, 1e-12, det)
        idx, tri, bar = [], [], []
        cuts = np.r_[0, np.flatnonzero(np.diff(np.cumsum(n) // 4_000_000)) + 1, len(n)]
        for a, b in zip(cuts[:-1], cuts[1:]):
            k = np.repeat(np.arange(a, b), n[a:b])
            j = np.arange(len(k)) - np.repeat(np.cumsum(n[a:b]) - n[a:b], n[a:b])
            x, y = lo[k, 0] + j % np.maximum(wh[k, 0], 1), lo[k, 1] + j // np.maximum(wh[k, 0], 1)
            dx, dy = x - t[k, 0, 0], y - t[k, 0, 1]
            u = (dx * e2[k, 1] - dy * e2[k, 0]) / det[k]
            v = (e1[k, 0] * dy - e1[k, 1] * dx) / det[k]
            ok = (u >= -1e-6) & (v >= -1e-6) & (u + v <= 1 + 1e-6)
            idx.append((y * size + x)[ok]), tri.append(lit[k[ok]]), bar.append(np.stack([u, v], 1)[ok].astype(np.float32))
        idx, tri, bar = np.concatenate(idx), np.concatenate(tri), np.concatenate(bar)
        idx, first = np.unique(idx, return_index=True)
        return idx, tri[first], bar[first]

    def points(self, tri, bar):
        w = np.stack([1 - bar[:, 0] - bar[:, 1], bar[:, 0], bar[:, 1]], 1)[:, :, None].astype(np.float32)
        p = (self.pos[tri] * w).sum(1)
        f = self.flat[tri]
        f = f / np.maximum(np.linalg.norm(f, axis=1, keepdims=True), 1e-12)
        n = (self.nrm[tri] * w).sum(1)
        size = np.linalg.norm(n, axis=1, keepdims=True)
        n = np.where(size > 0.05, n / np.maximum(size, 1e-6), f)  # opposite corner normals cancel out
        return p + f * EPS, n

    # -- light --------------------------------------------------------------------

    def direct(self, p, n, rng, soft=4):
        """Every lamp and the sun at each point."""
        L = self.lamps
        out = np.zeros((len(p), 3), np.float32)
        d = L["p"][None] - p[:, None]
        r2 = np.maximum((d * d).sum(-1), 1e-4)
        far = np.sqrt(r2)
        cos = (d * n[:, None]).sum(-1) / far
        # a lamp just under the horizon still lights through its own size
        cos = np.maximum(cos, 0) + (cos <= 0) * (cos > -L["r"][None] / far) * 0.01
        amount = L["power"][None] * cos / r2 * self._cone(d / far[..., None])
        amount[far < 0.02] = 0
        chance = np.clip(amount * L["bright"][None] / LONE, 0, 1)
        pick = rng.random(amount.shape, np.float32) < chance
        i, j = np.nonzero(pick)
        many = np.where(amount[i, j] * L["bright"][j] > 0.02, soft, 1)
        i, j, share = np.repeat(i, many), np.repeat(j, many), np.repeat(1.0 / (many * chance[i, j]), many)
        # one lamp's rays from one point are spread over it evenly (R2 sequence from a random start), not at random
        start = np.repeat(np.cumsum(many) - many, many)
        turn = (np.arange(len(i)) - start)[:, None] * np.array([0.7548776662, 0.5698402910])
        q = ((np.repeat(rng.random((len(many), 2)), many, 0) + turn) % 1.0).astype(np.float32)
        rad, th = np.sqrt(q[:, 0]) * L["r"][j], 2 * np.pi * q[:, 1]
        # a disc: the lamp's own for area lights, facing the point for bulbs
        ax = np.where((L["kind"][j] == 1)[:, None], L["dir"][j], d[i, j] / far[i, j][:, None])
        t1 = np.cross(ax, np.where(np.abs(ax[:, 2:]) < 0.9, [[0.0, 0.0, 1.0]], [[1.0, 0.0, 0.0]]))
        t1 /= np.linalg.norm(t1, axis=1, keepdims=True)
        t2 = np.cross(ax, t1)
        to = L["p"][j] + t1 * (rad * np.cos(th))[:, None] + t2 * (rad * np.sin(th))[:, None] - p[i]
        dist = np.maximum(np.linalg.norm(to, axis=1), 1e-3)
        to = to / dist[:, None]
        c = np.maximum((to * n[i]).sum(1), 0)
        got = L["power"][j] * c / np.maximum(dist, 0.02) ** 2 * self._cone(to[:, None], j)[:, 0] * share
        ask = np.flatnonzero(got > 0)
        i, j, to, dist, got = i[ask], j[ask], to[ask], dist[ask], got[ask]
        if len(i):
            hit = self.shadow.run(p[i].astype(np.float32), to.astype(np.float32), dists=(dist - 0.01).astype(np.float32), query="OCCLUDED")
            got = got * (hit < 0)
            for ch in range(3):
                out[:, ch] += np.bincount(i, got * L["color"][j, ch], len(p)).astype(np.float32)
        for sun in L.get("suns", ()):
            c = n @ sun["to"]
            k = np.flatnonzero(c > 0)
            if len(k):
                to = np.tile(sun["to"], (len(k), 1)) + rng.normal(size=(len(k), 3)) * sun["size"]
                hit = self.shadow.run(p[k].astype(np.float32), to.astype(np.float32), dists=np.full(len(k), 1e4, np.float32), query="OCCLUDED")
                out[k] += (c[k] * (hit < 0))[:, None] * sun["light"]
        return out

    def _cone(self, to, j=None):
        """How much of its light a lamp sends that way (`to` points at the lamp)."""
        L = self.lamps
        kind, ax, cut, blend = (L[k] if j is None else L[k][j] for k in ("kind", "dir", "cut", "blend"))
        if j is None:
            c = -(to * ax[None]).sum(-1)
        else:
            c = -(to[:, 0] * ax).sum(-1)[:, None]
            kind, cut, blend = kind[:, None], cut[:, None], blend[:, None]
        t = np.clip((c - cut) / blend, 0, 1)
        return np.where(kind == 0, 1.0, np.where(kind == 1, np.maximum(c, 0), t * t * (3 - 2 * t))).astype(np.float32)

    def gather(self, p, n, rng, rays):
        """Light arriving from the room, off surfaces already lit, and from the sky."""
        m = len(p)
        i = np.arange(rays)
        a = (i + 0.5) / rays
        b = (i * 0.6180339887) % 1.0
        a = (a[None] + rng.random((m, 1))) % 1.0
        b = (b[None] + rng.random((m, 1))) % 1.0
        r, th, z = np.sqrt(a), 2 * np.pi * b, np.sqrt(1 - a)
        t1 = np.cross(n, np.where(np.abs(n[:, 2:]) < 0.9, [[0.0, 0.0, 1.0]], [[1.0, 0.0, 0.0]]))
        t1 /= np.linalg.norm(t1, axis=1, keepdims=True)
        t2 = np.cross(n, t1)
        d = ((r * np.cos(th))[..., None] * t1[:, None] + (r * np.sin(th))[..., None] * t2[:, None] + z[..., None] * n[:, None]).reshape(-1, 3).astype(np.float32)
        got = self.world.run(np.repeat(p, rays, 0).astype(np.float32), d, output=1)
        rad = np.zeros((len(d), 3), np.float32)
        away = got["primID"] < 0
        rad[away] = self.sky(d[away])
        k = np.flatnonzero(~away)
        tri = self.seen[got["primID"][k]]
        front = (self.flat[tri] * d[k]).sum(1) < 0  # from behind, a wall is dark
        k, tri = k[front], tri[front]
        rad[k] = self.emi[tri]
        lit = self.loops[tri, 0] >= 0
        k, tri = k[lit], tri[lit]
        u, v = got["u"][k], got["v"][k]
        uv = self.atlas.packed[self.loops[tri]]
        q = uv[:, 0] * (1 - u - v)[:, None] + uv[:, 1] * u[:, None] + uv[:, 2] * v[:, None]
        size = self.light.shape[0]
        x = np.clip((q * size).astype(np.int64), 0, size - 1)
        rad[k] += self.light[x[:, 1], x[:, 0]] * self.alb[tri]
        return rad.reshape(m, rays, 3).mean(1)

    # -- whole atlases --------------------------------------------------------------

    def run(self, what, p, n, amount):
        """`direct` or `gather` over many points, spread over the workers."""
        global _scene
        _scene = self
        step = 6000 if what == "direct" else max(400, 400_000 // amount)
        jobs = [(what, p[a:a + step], n[a:a + step], amount, a) for a in range(0, len(p), step)]
        with mp.get_context("fork").Pool(self.threads) as pool:
            return np.concatenate(pool.map(_work, jobs, chunksize=4))

    def picture(self, size, idx, light):
        px = np.zeros((size * size, 4), np.float32)
        px[idx, :3], px[idx, 3] = light, 1
        return px.reshape(size, size, 4)

    def bounce(self, small, rays=(24, 32, 96)):
        """Works out the light of the whole map on an atlas `small` texels wide."""
        at = self.atlas
        at.pack(small)
        idx, tri, bar = self.texels(small)
        p, n = self.points(tri, bar)
        lamps = self.run("direct", p, n, 2)
        self.log("lamps on %d texels" % len(idx))
        dark = at.dark(self.picture(small, idx, lamps)[..., :3].max(-1))
        first, bounce = clean(self.picture(small, idx, lamps)), None
        self.light = first
        for r in rays:
            got = self.run("gather", p, n, r)
            pic = self.picture(small, idx, got)
            bounce = clean(pic)
            self.light = first + bounce
            self.log("bounce, %d rays: mean %.3f" % (r, got.mean()))
        dark &= at.dark(pic[..., :3].max(-1))
        area = at.w * at.h
        self.log("buried: %.0f %% of the charts, %.0f %% of the surface" % (100 * dark.mean(), 100 * area[dark].sum() / area.sum()))
        # the light on the small atlas stays for `bake` and `bake_points`
        self.buried, self._small = dark, (at.packed, self.light, bounce)

    def bake(self, size, soft=4):
        """The lightmap at `size`, after `bounce`. H x W x 4, bottom up."""
        at = self.atlas
        old_uv, _room, old = self._small
        small = old.shape[0]
        at.pack(size, np.where(self.buried, lightmap_uv.DARK_SCALE, 1.0))
        idx, tri, bar = self.texels(size)
        p, n = self.points(tri, bar)
        big = self.run("direct", p, n, soft)
        self.log("lamps on %d texels" % len(idx))
        # the bounces move over from the small atlas chart by chart
        c = old_uv[self.loops[tri]]
        q = c[:, 0] * (1 - bar.sum(1))[:, None] + c[:, 1] * bar[:, :1] + c[:, 2] * bar[:, 1:]
        from scipy import ndimage
        for ch in range(3):
            big[:, ch] += ndimage.map_coordinates(old[..., ch], [q[:, 1] * small - 0.5, q[:, 0] * small - 0.5], order=1, mode="nearest")
        return self.picture(size, idx, big)

    def bake_points(self, p, n, rays=256, soft=16):
        """The same light at any point, after `bounce` (people's light)."""
        now = self.atlas.packed
        self.atlas.packed, self.light, _bounce = self._small
        got = self.run("direct", p, n, soft) + self.run("gather", p, n, rays)
        self.atlas.packed = now
        return got


def _work(job):
    what, p, n, amount, seed = job
    rng = np.random.default_rng(seed + 1)
    return getattr(_scene, what)(p, n, rng, amount).astype(np.float32)


def dilate(px, cover, n=8):
    """Grow lit texels into empty space so mip levels and filtering don't pull in black."""
    from scipy import ndimage
    rgb = px[..., :3].copy()
    m = cover.astype(np.float32)
    for _ in range(n):
        s = ndimage.uniform_filter(rgb * m[..., None], size=(3, 3, 1))
        w = ndimage.uniform_filter(m, size=3)
        grow = (m == 0) & (w > 1e-4)
        rgb[grow] = s[grow] / w[grow][:, None]
        m = np.maximum(m, grow.astype(np.float32))
    return rgb


def clean(px):
    """Fills buried texels from their neighbours (black, they'd draw a dark line
    along every joint) and denoises. H x W x 4 in, H x W x 3 out."""
    cover = (px[..., 3] > 0.5) & (px[..., :3].max(-1) > lightmap_uv.DARK)
    return dilate(np.maximum(oidn.clean(dilate(px, cover)), 0), cover, 4)


def lamps(markers, scale):
    """Layout light markers -> arrays, in Blender's units (energy x scale = watts)."""
    ls = [m for m in markers if m["kind"] == "light"]
    out = {k: [] for k in ("p", "color", "r", "power", "kind", "dir", "cut", "blend")}
    for m in ls:
        kind = {"POINT": 0, "AREA": 1, "SPOT": 2}[m["type"]]
        half = math.radians(m.get("spot", 90)) / 2
        d = np.array(m.get("dir") or (0, 0, -1), np.float32)
        watts = m["energy"] * scale
        out["p"].append(m["p"]), out["color"].append(m["color"]), out["kind"].append(kind)
        out["r"].append(max(0.1, m["radius"]) / 2 if kind == 1 else m["radius"])
        out["power"].append(watts / math.pi ** 2 if kind == 1 else watts / (4 * math.pi ** 2))
        out["dir"].append(d / np.linalg.norm(d))
        out["cut"].append(math.cos(half)), out["blend"].append((1 - math.cos(half)) * 0.6)
    out = {k: np.array(v, np.int64 if k == "kind" else np.float32) for k, v in out.items()}
    out["bright"] = out["color"].max(1)
    return out


def sun(color, energy, rotation, size):
    """A Blender sun lamp with that Euler rotation."""
    from mathutils import Euler, Vector
    to = np.array(Euler(rotation).to_matrix() @ Vector((0, 0, 1)), np.float32)
    return {"to": to, "light": np.array(color, np.float32) * energy / math.pi, "size": size / 2}


def night_sky(low, high, strength):
    """Light from the horizon up: `low` to half way, `high` above three quarters.
    None from below: floors are single sheets, and what lies under them is buried."""
    low, high = np.array(low, np.float32) * strength, np.array(high, np.float32) * strength

    def sky(d):
        t = np.clip((d[:, 2:3] - 0.5) / 0.25, 0, 1)
        return (low + (high - low) * t) * (d[:, 2:3] > 0)
    return sky
