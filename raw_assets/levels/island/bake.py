"""Daylight for Deep Water, in Cycles. Run after build.py:
    tools/blender.sh raw_assets/levels/island/bake.py [--size 4096] [--spp 64] [--quick] [--stage light|finish]

1. The lit meshes' lightmap (UV2) and the ground's own, seen from above, in three passes: the sun by
   itself (sharp), the sky with the lamps, and the bounces of all of them. The last two change slowly:
   they are baked at half size (thin charts apart) and smoothed within a chart, never across an edge.
   Stored as sqrt(light / 8) like the other maps. About 14 minutes on four cores.
2. The light at every leaf corner, both faces, into the leaves' data channel.
3. The light on either side of every door, for the doors that swing in the game.
4. assets/levels/island/island.gltf in cells for the phone.
tracer.c does the geometry questions: which chart a texel belongs to, which texels are buried in
something, how much open sky a corner sees. All light is Cycles'.
"""
import json
import os
import pickle
import sys

import bpy  # noqa: F401  (before the rest: it brings its own numpy)
import cv2
import numba
import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(HERE, "..", "jungle"))
import cyc  # noqa: E402
import ikit  # noqa: E402
from cyc import log  # noqa: E402
from plan import H, HM, covered  # noqa: E402

OUT, BUILD = cyc.OUT, cyc.BUILD
A = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
LM_MAX, LEAF = 8.0, 0.25
QUICK = "--quick" in A


def arg(n, d):
    return type(d)(A[A.index(n) + 1]) if n in A else d


SIZE, SPP, STAGE = arg("--size", 1024 if QUICK else 4096), arg("--spp", 12 if QUICK else 32), arg("--stage", "all")
TSIZE = arg("--ground", 512 if QUICK else 2048)


@numba.njit(parallel=True, cache=True)
def smooth(rgb, tri, nrm, step, sig):
    """One a-trous pass: averages with texels of the same chart that face the same way and aren't much brighter or darker."""
    h, w = tri.shape
    out = np.empty_like(rgb)
    ker = (0.0625, 0.25, 0.375, 0.25, 0.0625)
    for y in numba.prange(h):
        for x in range(w):
            c = tri[y, x]
            if c < 0:
                out[y, x] = rgb[y, x]
                continue
            l0 = np.sqrt(rgb[y, x, 0] + rgb[y, x, 1] + rgb[y, x, 2])
            s0 = s1 = s2 = ws = 0.0
            for j in range(-2, 3):
                yy = y + j * step
                if yy < 0 or yy >= h:
                    continue
                for i in range(-2, 3):
                    xx = x + i * step
                    if xx < 0 or xx >= w or tri[yy, xx] != c:
                        continue
                    d = nrm[y, x, 0] * nrm[yy, xx, 0] + nrm[y, x, 1] * nrm[yy, xx, 1] + nrm[y, x, 2] * nrm[yy, xx, 2]
                    if d < 0.9:
                        continue
                    dl = (np.sqrt(rgb[yy, xx, 0] + rgb[yy, xx, 1] + rgb[yy, xx, 2]) - l0) / sig
                    q = ker[j + 2] * ker[i + 2] * np.exp(-dl * dl)
                    s0 += q * rgb[yy, xx, 0]
                    s1 += q * rgb[yy, xx, 1]
                    s2 += q * rgb[yy, xx, 2]
                    ws += q
            out[y, x, 0], out[y, x, 1], out[y, x, 2] = s0 / ws, s1 / ws, s2 / ws
    return out


@numba.njit(parallel=True, cache=True)
def spread(rgb, ok, own):
    """Fills the texels of a chart that have no light from the ones beside them that do."""
    h, w = own.shape
    out, ok2 = rgb.copy(), ok.copy()
    for y in numba.prange(h):
        for x in range(w):
            if ok[y, x] or own[y, x] < 0:
                continue
            s0 = s1 = s2 = n = 0.0
            for j in range(max(0, y - 1), min(h, y + 2)):
                for i in range(max(0, x - 1), min(w, x + 2)):
                    if ok[j, i] and own[j, i] == own[y, x]:
                        s0 += rgb[j, i, 0]
                        s1 += rgb[j, i, 1]
                        s2 += rgb[j, i, 2]
                        n += 1
            if n > 0:
                out[y, x, 0], out[y, x, 1], out[y, x, 2] = s0 / n, s1 / n, s2 / n
                ok2[y, x] = True
    return out, ok2


def fill(rgb, ok, n):
    rgb, m = rgb.astype(np.float32).copy(), ok.astype(np.float32)
    for _ in range(n):
        s, w = cv2.blur(rgb * m[..., None], (3, 3)), cv2.blur(m, (3, 3))
        g = (m == 0) & (w > 1e-5)
        rgb[g] = s[g] / w[g][:, None]
        m[g] = 1
    return rgb, m > 0


def encode(rgb):
    return (np.sqrt(np.clip(rgb / LM_MAX, 0, 1)) * 255 + 0.5).astype(np.uint8)


def up(uv):
    """Image rows run down, Blender's v runs up."""
    return np.stack([uv[..., 0], 1 - uv[..., 1]], -1)


def ground_uv(s, m):
    return np.stack([(s.v[m][..., 0] + HM) / (2 * HM), (HM - s.v[m][..., 1]) / (2 * HM)], -1)


def chart_size(s):
    """Every chart's narrow and wide side, in texels."""
    m = np.nonzero(s.chart >= 0)[0]
    n = s.charts
    lo, hi = np.full((n, 2), 9.0), np.full((n, 2), -9.0)
    for j in range(3):
        np.minimum.at(lo, s.chart[m], s.uv2[m, j])
        np.maximum.at(hi, s.chart[m], s.uv2[m, j])
    return (hi - lo).min(1) * SIZE, (hi - lo).max(1) * SIZE


def thin_charts(s):
    """The charts too narrow to be baked at half size."""
    return (chart_size(s)[0] < 6.0).astype(int)


def probed(s):
    """Triangles of charts so small that a texel's centre may miss them: their light is read near their three corners."""
    a, b = chart_size(s)
    return np.nonzero(s.is_kind(*ikit.LIT) & (s.host < 0) & np.append((a < 2.5) | (b < 12), False)[s.chart])[0]


def probe_points(s, t):
    c = s.v[t].mean(1, keepdims=True)
    return (c + (s.v[t] - c) * 0.6 + s.fn[t][:, None] * 0.003).astype(np.float32)


@numba.njit(parallel=True, cache=True)
def double(rgb, ok, own, big):
    """Half size to full: each texel from the nearest four of its own chart."""
    h, w = big.shape
    out, got = np.zeros((h, w, 3), np.float32), np.zeros((h, w), np.bool_)
    for y in numba.prange(h):
        for x in range(w):
            c = big[y, x]
            if c < 0:
                continue
            fy, fx = (y + 0.5) / 2 - 0.5, (x + 0.5) / 2 - 0.5
            y0, x0 = int(np.floor(fy)), int(np.floor(fx))
            s0 = s1 = s2 = ws = 0.0
            for j in range(y0, y0 + 2):
                for i in range(x0, x0 + 2):
                    if 0 <= j < h // 2 and 0 <= i < w // 2 and ok[j, i] and own[j, i] == c:
                        q = (1 - abs(fy - j)) * (1 - abs(fx - i)) + 1e-4
                        s0 += q * rgb[j, i, 0]
                        s1 += q * rgb[j, i, 1]
                        s2 += q * rgb[j, i, 2]
                        ws += q
            if ws > 0:
                out[y, x, 0], out[y, x, 1], out[y, x, 2] = s0 / ws, s1 / ws, s2 / ws
                got[y, x] = True
    return out, got


# ====================================================================== the light

def light():
    s, M, lay = cyc.load(), cyc.meta(), cyc.layout()
    sc = cyc.reset()
    base, glow, names = cyc.albedos(s, M)
    big = lambda n, q: bpy.data.images.new(n, q, q, alpha=True, float_buffer=True)  # noqa: E731
    im, half, tim, thalf, dim = big("lm", SIZE), big("half", SIZE // 2), big("ground", TSIZE), big("ground2", TSIZE // 2), big("doors", 256)
    lit = np.nonzero(s.is_kind(*ikit.LIT) & (s.host < 0))[0]
    # a lamp's globe and a pane of glass let the light through
    clear = np.isin(s.layer[lit], [names.index(n) for n in ("emissive", "glass")]).astype(int)
    wide = [cyc.plain("world", im), cyc.plain("shell", im, True)]
    world = cyc.mesh("world", s.v[lit], cyc.flat_normals(s, lit), {"UV2": up(s.uv2[lit])}, {"Base": base[lit], "Glow": glow[lit]},
                     wide + [cyc.plain("thin", im), cyc.plain("thin_shell", im, True)], clear + 2 * thin_charts(s)[s.chart[lit]])
    t = np.nonzero(s.is_kind("terrain"))[0]
    soil = cyc.plain("ground", tim)
    ground = cyc.mesh("ground", s.v[t], cyc.flat_normals(s, t), {"UV2": up(ground_uv(s, t))}, {"Base": base[t], "Glow": glow[t]}, [soil])
    lf = np.nonzero(s.is_kind("foliage", "grass"))[0]
    ks, mi = np.unique(s.layer[lf], return_inverse=True)
    pics = [cyc.layer_image(M, names[k]) for k in ks]
    cut, whole = [cyc.leaf("leaf%d" % k, i) for k, i in zip(ks, pics)], [cyc.leaf("corner%d" % k, i, True) for k, i in zip(ks, pics)]
    leaves = cyc.mesh("leaves", s.v[lf], cyc.flat_normals(s, lf), {"UV": up(s.uv[lf])}, {"Base": base[lf]}, cut, mi)
    # a card on either side of every door
    ds = [k for k in lay["markers"] if k["kind"] == "door"]
    P, U = [], []
    n = 16
    for i, k in enumerate(ds):
        y = np.radians(k["yaw"])
        nn, al = np.array([-np.sin(y), np.cos(y), 0.0]), np.array([np.cos(y), np.sin(y), 0.0])
        for j, sg in enumerate((1, -1)):
            c = np.array(k["p"]) + nn * sg * 0.32
            w = al * 0.4 * -sg
            q = [c - w + [0, 0, 0.3], c + w + [0, 0, 0.3], c + w + [0, 0, 1.9], c - w + [0, 0, 1.9]]
            a, b = divmod(i * 2 + j, n)
            g = [((b + u) / n, (a + v) / n) for u, v in ((0.02, 0.02), (0.98, 0.02), (0.98, 0.98), (0.02, 0.98))]
            P += [[q[0], q[1], q[2]], [q[0], q[2], q[3]]]
            U += [[g[0], g[1], g[2]], [g[0], g[2], g[3]]]
    P, U = np.array(P), np.array(U)
    grey = np.full((len(P), 3, 3), 0.5)
    cards = cyc.mesh("cards", P, None, {"UV2": U}, {"Base": grey, "Glow": grey * 0}, [cyc.plain("card", dim)])
    fn = np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0])
    for i, k in enumerate(ds):
        y = np.radians(k["yaw"])
        assert fn[i * 4] @ [-np.sin(y), np.cos(y), 0] > 0 > fn[i * 4 + 2] @ [-np.sin(y), np.cos(y), 0]
    for a in ("camera", "diffuse", "glossy", "transmission", "shadow"):
        setattr(cards, "visible_" + a, False)
    pt = probed(s)
    probes = cyc.mesh("probes", probe_points(s, pt), cyc.flat_normals(s, pt), {"UV2": up(s.uv2[pt])}, {"Base": np.full((len(pt), 3, 3), 0.5), "Glow": np.zeros((len(pt), 3, 3))}, [cyc.plain("probe", dim)])
    for a in ("camera", "diffuse", "glossy", "transmission", "shadow"):
        setattr(probes, "visible_" + a, False)
    probes.data.color_attributes.active_color = probes.data.color_attributes.new("Light", "FLOAT_COLOR", "CORNER")
    log("scene", s.n, "triangles;", len(pt), "probed;", len(lit), "in the lightmap,", len(lf), "leaves")
    sc.cycles.samples = 64
    cyc.daylight(lay)
    sun, lamps = bpy.data.objects["sun"], [o for o in bpy.data.objects if o.name.startswith("lamp")]
    day = sc.world
    dark = bpy.data.worlds.new("night")
    res = {}

    def bake(name, what, spp):
        sc.cycles.samples = spp
        # the direct passes would trace the bounces too, and throw them away
        sc.cycles.max_bounces = sc.cycles.diffuse_bounces = {"sun": 0, "sky": 1}.get(name, 4)
        for m in wide:
            m.node_tree.nodes.active.image = im if name == "sun" else half
        soil.node_tree.nodes.active.image = tim if name == "sun" else thalf
        bpy.ops.object.select_all(action="DESELECT")
        for o in (world, ground, cards):
            o.select_set(True)
        bpy.context.view_layer.objects.active = world
        bpy.ops.object.bake(type="DIFFUSE", pass_filter={what}, uv_layer="UV2", margin=0, use_clear=True)
        for k, i in (("world", im), ("ground", tim if name == "sun" else thalf), ("doors", dim)) + ((("half", half),) if name != "sun" else ()):
            a = np.empty(i.size[0] * i.size[1] * 4, np.float32)
            i.pixels.foreach_get(a)
            res[name, k] = a.reshape(i.size[1], i.size[0], 4)[::-1].copy()
        bpy.ops.object.select_all(action="DESELECT")
        probes.select_set(True)
        bpy.context.view_layer.objects.active = probes
        sc.cycles.samples = max(spp, 16)
        bpy.ops.object.bake(type="DIFFUSE", pass_filter={what}, target="VERTEX_COLORS", use_clear=True)
        q = np.empty(len(pt) * 12, np.float32)
        probes.data.color_attributes["Light"].data.foreach_get("color", q)
        res[name, "probe"] = q.reshape(-1, 3, 4)[..., :3].copy()
        log(name, "baked")
    sc.world = dark
    for o in lamps:
        o.hide_render = True
    bake("sun", "DIRECT", max(8, SPP // 4))
    sc.world = day
    for o in lamps:
        o.hide_render = False
    sun.hide_render = True
    bake("sky", "DIRECT", SPP)
    sun.hide_render = False
    bake("bounce", "INDIRECT", SPP)
    # the leaves, at their corners
    leaves.data.materials.clear()
    for m in whole:
        leaves.data.materials.append(m)
    a = leaves.data.color_attributes.new("Light", "FLOAT_COLOR", "CORNER")
    leaves.data.color_attributes.active_color = a
    bpy.ops.object.select_all(action="DESELECT")
    leaves.select_set(True)
    bpy.context.view_layer.objects.active = leaves
    sc.cycles.samples = SPP
    side = []
    for f in range(2):
        bpy.ops.object.bake(type="DIFFUSE", pass_filter={"DIRECT", "INDIRECT"}, target="VERTEX_COLORS", use_clear=True)
        q = np.empty(len(lf) * 12, np.float32)
        leaves.data.color_attributes["Light"].data.foreach_get("color", q)
        side.append(q.reshape(-1, 3, 4)[..., :3] @ np.array([0.3, 0.55, 0.15], np.float32))
        # the other face: the same corners, wound the other way
        if f == 0:
            v = np.empty(len(lf) * 3, np.int32)
            leaves.data.loops.foreach_get("vertex_index", v)
            u = np.empty(len(lf) * 6, np.float32)
            leaves.data.uv_layers["UV"].data.foreach_get("uv", u)
            leaves.data.loops.foreach_set("vertex_index", v.reshape(-1, 3)[:, ::-1].ravel())
            leaves.data.uv_layers["UV"].data.foreach_set("uv", u.reshape(-1, 3, 2)[:, ::-1].ravel())
            leaves.data.update()
            leaves.data.normals_split_custom_set(np.repeat(-s.fn[lf], 3, 0))
    side[1] = side[1][:, ::-1]
    log("leaves baked")
    np.savez(os.path.join(BUILD, "light.npz"), leaf=np.stack(side), **{"%s_%s" % k: v.astype(np.float16) if k[1] != "doors" else v for k, v in res.items()})


# ====================================================================== and what becomes of it

def finish():
    from jkit import Noise2
    from tracer import Tracer
    s, lay = cyc.load(), cyc.layout()
    L = np.load(os.path.join(BUILD, "light.npz"))
    tr = Tracer(s, [])
    lit = np.nonzero(s.is_kind(*ikit.LIT) & (s.host < 0))[0]

    def chartmap(size):
        """For every texel: its chart (-1: none), its normal, and whether it lies buried in something."""
        tri, bar = tr.texels(lit, size, size)
        on = np.nonzero(tri.ravel() >= 0)[0]
        t = lit[tri.ravel()[on]]
        b = bar.reshape(-1, 2)[on]
        w = np.stack([1 - b.sum(1), b[:, 0], b[:, 1]], 1)
        pos = np.einsum("ij,ijk->ik", w, s.v[t])
        nr = np.einsum("ij,ijk->ik", w, cyc.flat_normals(s, t))
        nr /= np.maximum(np.linalg.norm(nr, axis=1, keepdims=True), 1e-9)
        _, _, back = tr.light((pos + s.fn[t] * 0.004).astype(np.float32), s.fn[t], 8, 0, 1)
        own, deep, N = np.full(size * size, -1, np.int32), np.zeros(size * size, bool), np.zeros((size * size, 3), np.float32)
        own[on], deep[on], N[on] = s.chart[t], back > 0.4, nr
        return own.reshape(size, size), deep.reshape(size, size), N.reshape(size, size, 3), (on, t, w)

    def even(ok, C, N, *names):
        """The sky's light keeps its edges; the bounces are averaged widely first, stray samples and all, or they'd stay as blotches."""
        out = 0
        for n in names:
            A = L[n][..., :3].astype(np.float32)
            C1 = np.where(ok, C, -1).astype(np.int32)
            for st, sg in ((1, 9.0), (2, 9.0), (4, 0.6), (8, 0.22), (1, 0.3)) if n.startswith("bounce") else ((1, 1.2), (2, 0.5), (4, 0.2)):
                A = smooth(A, C1, N, st, sg)
            out = out + A
        return out

    def light_of(*names):
        a = sum(L[n].astype(np.float32) for n in names)
        return a[..., :3], L[names[0]][..., 3] > 0.5
    thin = np.append(thin_charts(s), 0).astype(bool)
    own, deep, N, (on, tri, bar) = chartmap(SIZE)
    own2, deep2, N2, _ = chartmap(SIZE // 2)
    D, okd = light_of("sun_world")
    S, oks = light_of("sky_world", "bounce_world")
    H2, okh = light_of("sky_half", "bounce_half")
    owned = own >= 0
    okd &= owned & ~deep
    oks &= owned & ~deep & thin[own]
    okh &= (own2 >= 0) & ~deep2 & ~thin[own2]
    log("texels: %.1f M owned, %.1f %% lit, %.1f %% buried" % (owned.sum() / 1e6, 100 * okd.sum() / owned.sum(), 100 * (deep & owned).sum() / owned.sum()))
    D = smooth(D, np.where(okd, own, -1).astype(np.int32), N, 1, 0.22)
    S = even(oks, own, N, "sky_world", "bounce_world")
    H2 = even(okh, own2, N2, "sky_half", "bounce_half")
    # the small charts, from their probes; a corner that lies inside something doesn't count
    pt = probed(s)
    where = np.full(s.n, -1, np.int64)
    where[pt] = np.arange(len(pt))
    _, _, back = tr.light(probe_points(s, pt).reshape(-1, 3), np.repeat(s.fn[pt], 3, 0), 8, 0, 1)
    open_ = (back < 0.4).reshape(-1, 3)
    i = np.nonzero(where[tri] >= 0)[0]
    j = where[tri[i]]
    w = np.clip(bar[i], 0.02, None) * open_[j]
    see = w.sum(1) > 0
    i, j, w = i[see], j[see], (w[see] / w[see].sum(1, keepdims=True)).astype(np.float32)
    for A, ok, ns in ((D, okd, ("sun",)), (S, oks, ("sky", "bounce"))):
        A.reshape(-1, 3)[on[i]] = np.einsum("ij,ijk->ik", w, sum(L[q + "_probe"].astype(np.float32) for q in ns)[j])
        ok.reshape(-1)[on[i]] = True
    for _ in range(3):
        H2, okh = spread(H2, okh, own2)
    U, oku = double(H2, okh, own2, own)
    S, oks = np.where(oku[..., None], U, S), oks | oku
    for _ in range(24):
        D, okd = spread(D, okd, own)
        S, oks = spread(S, oks, own)
    ok = okd & oks
    rgb = D + S
    lost = np.setdiff1d(np.unique(own[owned]), np.unique(own[ok]))
    log("charts with no light of their own: %d of %d" % (len(lost), s.charts))
    v = rgb[ok]
    rgb, _ = fill(rgb, ok, 10)
    Image.fromarray(encode(rgb)).save(os.path.join(OUT, "lightmap.png"))
    log("lightmap.png: mean %.3f, median %.3f, p99 %.2f" % (v.mean(), np.median(v), np.percentile(v, 99)))
    # ---- the ground, from above
    def ground(size, *names):
        a = (np.arange(size) + 0.5) / size * 2 * HM - HM
        X, Y = np.meshgrid(a, -a)
        e = 0.5
        nn = np.stack([H(X - e, Y) - H(X + e, Y), H(X, Y - e) - H(X, Y + e), np.full_like(X, 2 * e)], -1)
        nn = (nn / np.linalg.norm(nn, axis=-1, keepdims=True)).astype(np.float32)
        z = H(X, Y)
        rgb, ok = light_of(*names)
        ok &= (z > -0.6) & ~covered(X, Y)
        _, _, back = tr.light(np.stack([X, Y, z + 0.05], -1)[ok].astype(np.float32), nn[ok], 8, 0, 1)
        ok[ok] = back < 0.5
        return X, Y, rgb, ok, np.where(ok, 0, -1).astype(np.int32), nn
    X, Y, D, use, _, _ = ground(TSIZE, "sun_ground")
    _, _, S, ok, C, nn = ground(TSIZE // 2, "sky_ground", "bounce_ground")
    S, _ = fill(even(ok, C, nn, "sky_ground", "bounce_ground"), ok, 12)
    S = cv2.resize(S, (TSIZE, TSIZE), interpolation=cv2.INTER_LINEAR)
    rgb, _ = fill(D + S, use, 12)
    n1, n2 = Noise2(5, 3.2, 4)(X, Y), Noise2(6, 0.5, 2)(X, Y)
    soil = np.clip(0.18 + 0.15 * n1 + 0.05 * n2, 0.0, 0.36)
    Image.fromarray(np.dstack([encode(rgb), (soil * 255).astype(np.uint8)]), "RGBA").save(os.path.join(OUT, "terrain_lightmap.png"))
    log("terrain_lightmap.png: median %.3f" % np.median((D + S)[use]))
    m = s.is_kind("terrain")
    s.uv2[m] = ground_uv(s, m)
    # ---- leaves: the brighter face, some of the darker one; one value per corner of a card, whichever triangle asks
    m = np.nonzero(s.is_kind("foliage", "grass"))[0]
    q = L["leaf"]
    lum = (0.65 * q.max(0) + 0.35 * q.min(0)).ravel()
    s.leaf = np.zeros((s.n, 3), np.float32)
    _, ix = np.unique(s.vkey[m].ravel(), return_inverse=True)
    lum = (np.bincount(ix, lum) / np.bincount(ix))[ix]
    s.leaf[m] = np.clip(lum * LEAF, 0, 1).reshape(-1, 3)
    log("leaves: median %.2f, p95 %.2f" % (np.median(lum), np.percentile(lum, 95)))
    # ---- how much open sky each corner of the buildings sees: outdoors tile and glass mirror it, indoors they don't
    m = np.nonzero(s.is_kind(*ikit.LIT))[0]
    c = s.v[m].mean(1, keepdims=True)
    q = (s.v[m] * 0.9 + c * 0.1 + s.fn[m][:, None] * 0.004).reshape(-1, 3)
    _, i, _ = tr.light(q, np.repeat(s.fn[m], 3, 0), 32, 1, 1)
    top = float(tr.light(np.array([[0, 0, 60.0]]), np.array([[0, 0, 1.0]]), 4000, 1, 1)[1].mean())
    vis = i.mean(1) / top
    _, ix = np.unique(np.concatenate([s.vkey[m].reshape(-1, 1), np.repeat(np.round(s.fn[m] * 20), 3, 0).astype(np.int64)], 1), axis=0, return_inverse=True)
    ix = ix.reshape(-1)
    vis = (np.bincount(ix, vis) / np.bincount(ix))[ix]
    s.clear = np.ones((s.n, 3), np.float32)
    s.clear[m] = np.clip(vis, 0, 1).reshape(-1, 3)
    # ---- doors
    a = L["sun_doors"][..., :3] + L["sky_doors"][..., :3] + L["bounce_doors"][..., :3]
    g = a.shape[0] // 16
    ds = [k for k in lay["markers"] if k["kind"] == "door"]
    for i, k in enumerate(ds):
        f = []
        for j in range(2):
            r, c = divmod(i * 2 + j, 16)
            r = 15 - r  # the array runs down, the cards were laid from the bottom
            f.append([round(float(v), 3) for v in a[r * g + 2:(r + 1) * g - 2, c * g + 2:(c + 1) * g - 2].mean((0, 1))])
        k["lit"] = f
    json.dump(lay, open(os.path.join(OUT, "layout.json"), "w"), separators=(",", ":"))
    log("doors: outer sides median %.2f, inner %.2f" % (np.median([np.mean(k["lit"][0]) for k in ds]), np.median([np.mean(k["lit"][1]) for k in ds])))
    st, n, size = ikit.export(s, os.path.join(OUT, "island"), extra={"map": "Deep Water"})
    log("island.gltf: %d meshes, %.1f MB" % (n, size / 1e6), st)


if __name__ == "__main__":
    if STAGE in ("all", "light"):
        light()
    if STAGE in ("all", "finish"):
        finish()
