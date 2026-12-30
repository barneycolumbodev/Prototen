#!/usr/bin/env python3
"""One skin for every gun's arms.

The arms of all the guns are the same prosthetic parts (raw_assets/_lib/
prosthetic.py) in another pose, built in the same order, so their triangles
correspond one to one. Each build still unwraps and bakes its own 2K atlas:
eleven copies of the same surface, 14 MB of video memory and 8 MB of download
apiece. This gives them all the atlas of one set, SOURCE, whose finger links
are nearest to everyone's in length (so nothing stretches visibly):

    python3 raw_assets/characters/fp_arms/share_skin.py [set ...]

- every triangle takes the UVs of its twin in SOURCE
- the occlusion is the mean over the sets, texel by texel: a hand's own
  shade, not the shade of one particular grip
- the shared maps go to assets/characters/fp_arms/textures/, the glTFs point
  there, and the sets' own maps are deleted

Run it after rebuilding any fp_arms_* with its build.py (that writes the
set's own maps again); name the set. It needs numpy, scipy and Pillow.
"""
import json
import os
import sys

import numpy as np
from PIL import Image
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
CHARS = os.path.join(ROOT, "assets", "characters")
sys.path.insert(0, os.path.join(ROOT, "raw_assets", "levels", "chinatown"))
from split_cells import Writer, read_accessor  # noqa: E402

SOURCE = "fp_arms_mp40"
SHARED = "fp_arms"
SETS = ["fp_arms", "fp_arms_aug", "fp_arms_bolter", "fp_arms_governor", "fp_arms_m14p", "fp_arms_mg42", "fp_arms_mp40",
        "fp_arms_mp5", "fp_arms_rail", "fp_arms_saiga", "fp_arms_spas12"]
MAPS = ("basecolor", "normal", "orm", "emission", "regions")
FINGER = 12  # parts in one finger; two sets build their trigger finger last


def load(name):
    d = os.path.join(CHARS, name)
    g = json.load(open(os.path.join(d, name + ".gltf")))
    b = open(os.path.join(d, name + ".bin"), "rb").read()
    out = []
    for n in g["nodes"]:
        if "mesh" in n:
            p = g["meshes"][n["mesh"]]["primitives"][0]
            a = {k: read_accessor(g, b, v)[0] for k, v in p["attributes"].items()}
            i = read_accessor(g, b, p["indices"])[0].reshape(-1, 3).astype(int)
            out.append({k: v[i] for k, v in a.items()})  # (triangle, corner, xyz)
    return g, out


def parts(m):
    """The part (connected piece) of each triangle, numbered in build order."""
    _u, inv = np.unique(np.round(m["POSITION"].reshape(-1, 3), 6), axis=0, return_inverse=True)
    t = inv.reshape(-1, 3)
    e = np.concatenate([t[:, :2], t[:, 1:]])
    n = t.max() + 1
    lab = connected_components(coo_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), shape=(n, n)), directed=False)[1][t[:, 0]]
    order = {}
    for k in lab:
        order.setdefault(k, len(order))
    c = np.array([order[k] for k in lab])
    return [np.flatnonzero(c == k) for k in range(len(order))]


def twins(src, dst):
    """[(part of dst, part of src, exact)...]"""
    ks, kd = [len(p) for p in src], [len(p) for p in dst]
    first = list(range(len(src)))
    if ks[:FINGER] != kd[:FINGER] or ks[FINGER:FINGER * 2] == kd[:FINGER] and kd[-FINGER:] == ks[:FINGER]:
        first = first[FINGER:] + first[:FINGER]
    out, j = [], 0
    for i, n in enumerate(kd):
        k = j
        while k < len(first) and ks[first[k]] != n:
            k += 1
        if k < len(first) and k - j <= 2:
            out.append((i, first[k], True))
            j = k + 1
        else:
            out.append((i, first[j], False))  # a part of its own: drawn with its neighbour's surface
            j += 1
    return out


def borrow_uv(p, q, quv):
    """UVs for a part without a twin: each triangle continues the nearest one of the part it stands in for."""
    norm = lambda x, ref: (x - ref.reshape(-1, 3).min(0)) / np.maximum(np.ptp(ref.reshape(-1, 3), axis=0), 1e-6)
    a, b = norm(p, p), norm(q, q)
    near = np.linalg.norm(a.mean(1)[:, None] - b.mean(1)[None], axis=2).argmin(1)
    return quv[near]


def rewrite(name, src_mesh, src_parts):
    g, meshes = load(name)
    w = Writer()
    prims, uvs = [], []
    f = {"componentType": 5126}
    for m, s, sp in zip(meshes, src_mesh, src_parts):
        dp = parts(m)
        uv = np.zeros((len(m["POSITION"]), 3, 2), np.float32)
        own = 0
        for i, j, exact in twins(sp, dp):
            if exact:
                uv[dp[i]] = s["TEXCOORD_0"][sp[j]]
            else:
                own += 1
                uv[dp[i]] = borrow_uv(m["POSITION"][dp[i]], s["POSITION"][sp[j]], s["TEXCOORD_0"][sp[j]])
        la = np.linalg.norm(m["POSITION"][:, [1, 2, 0]] - m["POSITION"], axis=2)
        uvs.append(m["TEXCOORD_0"].copy())
        flat = np.concatenate([m["POSITION"].reshape(-1, 3), m["NORMAL"].reshape(-1, 3), uv.reshape(-1, 2)], 1).astype(np.float32)
        verts, inv = np.unique(np.round(flat, 6), axis=0, return_inverse=True)
        print("  %-18s %5d triangles, %d parts (%d without a twin), %d vertices" % (name, len(la), len(dp), own, len(verts)))
        att = {"POSITION": w.add(verts[:, :3], {**f, "type": "VEC3"}, 34962, minmax=True),
               "NORMAL": w.add(verts[:, 3:6], {**f, "type": "VEC3"}, 34962),
               "TEXCOORD_0": w.add(verts[:, 6:], {**f, "type": "VEC2"}, 34962)}
        prims.append((att, w.add(inv.astype(np.uint16).reshape(-1, 1), {"componentType": 5123, "type": "SCALAR"}, 34963)))
    k = 0
    for n in g["nodes"]:
        if "mesh" in n:
            p = g["meshes"][n["mesh"]]["primitives"][0]
            p["attributes"], p["indices"] = prims[k]
            k += 1
    blob = b"".join(w.chunks)
    g["accessors"], g["bufferViews"] = w.accessors, w.views
    g["buffers"] = [{"uri": name + ".bin", "byteLength": len(blob)}]
    for im in g["images"]:
        kind = im["uri"].rsplit("_", 1)[1]
        im["name"] = "%s_%s" % (SHARED, kind[:-4])
        im["uri"] = ("" if name == SHARED else "../%s/" % SHARED) + "textures/%s_%s" % (SHARED, kind)
    d = os.path.join(CHARS, name)
    open(os.path.join(d, name + ".bin"), "wb").write(blob)
    json.dump(g, open(os.path.join(d, name + ".gltf"), "w"), indent="\t")
    return uvs


def raster(uv, size):
    """(texel y, x, triangle, barycentric) for every texel centre inside a UV triangle."""
    ys, xs, ts, bs = [], [], [], []
    for t, tri in enumerate(uv.astype(np.float64) * size - 0.5):
        lo = np.maximum(np.floor(tri.min(0)).astype(int), 0)
        hi = np.minimum(np.ceil(tri.max(0)).astype(int), size - 1)
        x, y = np.meshgrid(np.arange(lo[0], hi[0] + 1), np.arange(lo[1], hi[1] + 1))
        e1, e2 = tri[1] - tri[0], tri[2] - tri[0]
        det = e1[0] * e2[1] - e1[1] * e2[0]
        if abs(det) < 1e-9:
            continue
        dx, dy = x - tri[0, 0], y - tri[0, 1]
        b1 = (dx * e2[1] - dy * e2[0]) / det
        b2 = (dy * e1[0] - dx * e1[1]) / det
        ok = (b1 >= -0.02) & (b2 >= -0.02) & (b1 + b2 <= 1.02)
        ys.append(y[ok]); xs.append(x[ok]); ts.append(np.full(ok.sum(), t))
        bs.append(np.stack([1 - b1[ok] - b2[ok], b1[ok], b2[ok]], 1))
    return tuple(np.concatenate(v) for v in (ys, xs, ts, bs))


def tex(name, kind):
    return os.path.join(CHARS, name, "textures", "%s_%s.png" % (name, kind))


def main():
    todo = sys.argv[1:] or SETS
    full = os.path.exists(tex(SOURCE, "basecolor"))
    ref = SOURCE if full else SHARED  # once shared, any set carries the shared UVs
    _g, src = load(ref)
    sp = [parts(m) for m in src]
    shade = None
    if full:
        size = 2048
        where = [raster(m["TEXCOORD_0"], size) for m in src]
        orm = np.asarray(Image.open(tex(SOURCE, "orm")).convert("RGB"), np.float32).copy()
        shade, count = np.zeros((size, size), np.float32), np.zeros((size, size), np.float32)
    for name in todo:
        own_ao = np.asarray(Image.open(tex(name, "orm")).convert("RGB"), np.float32)[..., 0] if full else None
        uvs = rewrite(name, src, sp)
        if not full:
            continue
        g, now = load(name)
        for h, (ys, xs, ts, bs) in enumerate(where):
            # texel in the shared atlas -> the same spot in this set's own atlas
            dp = parts(now[h])
            twin = np.full(len(src[h]["POSITION"]), -1)
            for i, j, exact in twins(sp[h], dp):
                if exact:
                    twin[sp[h][j]] = dp[i]
            t = twin[ts]
            ok = t >= 0
            at = (uvs[h][t[ok]] * bs[ok][:, :, None]).sum(1) * own_ao.shape[0]
            v = own_ao[np.clip(at[:, 1].astype(int), 0, own_ao.shape[0] - 1), np.clip(at[:, 0].astype(int), 0, own_ao.shape[1] - 1)]
            np.add.at(shade, (ys[ok], xs[ok]), v)
            np.add.at(count, (ys[ok], xs[ok]), 1.0)
    if full:
        mean = np.where(count > 0, shade / np.maximum(count, 1), orm[..., 0])
        print("occlusion: source mean %.1f, shared mean %.1f" % (orm[..., 0][count > 0].mean(), mean[count > 0].mean()))
        orm[..., 0] = mean
        maps = {k: Image.open(tex(SOURCE, k)).copy() for k in MAPS}
        maps["orm"] = Image.fromarray((orm + 0.5).astype(np.uint8))
        for k, im in maps.items():
            im.save(tex(SHARED, k), optimize=True)
    for name in todo:
        if name != SHARED:
            for k in MAPS:
                for ext in ("", ".import"):
                    if os.path.exists(tex(name, k) + ext):
                        os.remove(tex(name, k) + ext)
            if os.path.isdir(os.path.join(CHARS, name, "textures")) and not os.listdir(os.path.join(CHARS, name, "textures")):
                os.rmdir(os.path.join(CHARS, name, "textures"))


if __name__ == "__main__":
    main()
