#!/usr/bin/env python3
"""Post-split mesh & foliage overdraw optimizer for Red Teak (jungle.gltf).

Runs right after split_cells.split() (and standalone without Blender or numpy):
1. Merges tiny outer cells (> 75 m) of foliage (54 -> 4), terrain (52 -> 4),
   grass (25 -> 4), far vista (< 1500 tris -> 4 quadrants) and outer main
   (3 -> 1), cutting ~130 tiny draw calls with zero visual loss.
2. Pairs foliage triangles back into whole leaf cards before thinning, then
   deterministically thins deeply-stacked unreachable border-wall cards
   (outside PLAY, 44-62 m: keeps 42% at 1.18x scale) and redundant high canopy
   cards (> 12 m inside PLAY: keeps 65% at 1.10x scale) while keeping 100% of
   undergrowth, mid canopy, rice paddies and distant hill blobs intact.

Usage:
    python3 raw_assets/levels/jungle/optimize_cells.py [path/to/jungle.gltf]
"""
import hashlib
import json
import math
import os
import struct
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", "..", ".."))
DEFAULT = os.path.join(ROOT, "assets", "levels", "jungle", "jungle.gltf")

COMP_FMT = {5120: "b", 5121: "B", 5122: "h", 5123: "H", 5125: "I", 5126: "f"}
COMP_SIZE = {5120: 1, 5121: 1, 5122: 2, 5123: 2, 5125: 4, 5126: 4}
NCOMP = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}

# Godot PLAY bounds (z_godot = -y_blender for Blender PLAY [-46, -40, 48, 44]).
PLAY_X0, PLAY_X1 = -46.0, 48.0
PLAY_Z0, PLAY_Z1 = -44.0, 40.0


def _read_bytes_per_vert(g, buf, acc_idx):
    a = g["accessors"][acc_idx]
    bv = g["bufferViews"][a["bufferView"]]
    off = bv.get("byteOffset", 0) + a.get("byteOffset", 0)
    bsize = COMP_SIZE[a["componentType"]] * NCOMP[a["type"]]
    cnt = a["count"]
    return buf[off : off + cnt * bsize], bsize, a


def _read_floats(g, buf, acc_idx):
    a = g["accessors"][acc_idx]
    bv = g["bufferViews"][a["bufferView"]]
    off = bv.get("byteOffset", 0) + a.get("byteOffset", 0)
    nc = NCOMP[a["type"]]
    fmt = "<" + COMP_FMT[a["componentType"]] * (a["count"] * nc)
    raw = struct.unpack_from(fmt, buf, off)
    if nc == 1:
        return list(raw)
    return [raw[i : i + nc] for i in range(0, len(raw), nc)]


def _read_indices(g, buf, acc_idx):
    a = g["accessors"][acc_idx]
    bv = g["bufferViews"][a["bufferView"]]
    off = bv.get("byteOffset", 0) + a.get("byteOffset", 0)
    fmt = "<" + COMP_FMT[a["componentType"]] * a["count"]
    return struct.unpack_from(fmt, buf, off)


def _quadrant(x, z):
    return ("n" if z < 0.0 else "s") + ("w" if x < 0.0 else "e")


def _det_unit(cx, cy, cz):
    """Deterministic [0, 1) hash from quantized card centroid."""
    key = f"{int(round(cx * 10))},{int(round(cy * 10))},{int(round(cz * 10))}".encode()
    h = hashlib.blake2b(key, digest_size=4).digest()
    return int.from_bytes(h, "little") / 4294967296.0


class BinWriter:
    def __init__(self):
        self.chunks = []
        self.size = 0
        self.views = []
        self.accessors = []

    def add_raw(self, data, count, comp_type, acc_type, target, normalized=False, minmax=None):
        pad = (-self.size) % 4
        if pad:
            self.chunks.append(b"\0" * pad)
            self.size += pad
        self.views.append({"buffer": 0, "byteOffset": self.size, "byteLength": len(data), "target": target})
        self.chunks.append(data)
        self.size += len(data)
        acc = {
            "bufferView": len(self.views) - 1,
            "componentType": comp_type,
            "count": count,
            "type": acc_type,
        }
        if normalized:
            acc["normalized"] = True
        if minmax is not None:
            acc["min"] = minmax[0]
            acc["max"] = minmax[1]
        self.accessors.append(acc)
        return len(self.accessors) - 1


def _extract_mesh(g, buf, node):
    prim = g["meshes"][node["mesh"]]["primitives"][0]
    attrs = {}
    for an, ai in prim["attributes"].items():
        raw, bsize, acc = _read_bytes_per_vert(g, buf, ai)
        attrs[an] = (raw, bsize, acc)
    pos = _read_floats(g, buf, prim["attributes"]["POSITION"])
    idx = _read_indices(g, buf, prim["indices"])
    p_acc = g["accessors"][prim["attributes"]["POSITION"]]
    mn, mx = p_acc["min"], p_acc["max"]
    cx, cz = (mn[0] + mx[0]) * 0.5, (mn[2] + mx[2]) * 0.5
    return {
        "name": node["name"],
        "attrs": attrs,
        "pos": pos,
        "idx": idx,
        "tris": len(idx) // 3,
        "verts": len(pos),
        "cx": cx,
        "cz": cz,
        "dist": math.hypot(cx, cz),
    }


def _merge_meshes(pieces, name, writer):
    """Concatenate a list of extracted meshes into one glTF mesh."""
    attr_names = list(pieces[0]["attrs"].keys())
    new_attrs = {}
    total_verts = sum(p["verts"] for p in pieces)
    for an in attr_names:
        _, _, acc0 = pieces[0]["attrs"][an]
        blob = b"".join(p["attrs"][an][0] for p in pieces)
        minmax = None
        if an == "POSITION":
            xs = [v[0] for p in pieces for v in p["pos"]]
            ys = [v[1] for p in pieces for v in p["pos"]]
            zs = [v[2] for p in pieces for v in p["pos"]]
            minmax = ([min(xs), min(ys), min(zs)], [max(xs), max(ys), max(zs)])
        new_attrs[an] = writer.add_raw(
            blob,
            total_verts,
            acc0["componentType"],
            acc0["type"],
            34962,
            normalized=bool(acc0.get("normalized", False)),
            minmax=minmax,
        )
    all_idx = []
    off = 0
    for p in pieces:
        if off == 0:
            all_idx.extend(p["idx"])
        else:
            all_idx.extend(i + off for i in p["idx"])
        off += p["verts"]
    big = total_verts > 65535
    icomp = 5125 if big else 5123
    ifmt = "<" + ("I" if big else "H") * len(all_idx)
    ibytes = struct.pack(ifmt, *all_idx)
    ii = writer.add_raw(ibytes, len(all_idx), icomp, "SCALAR", 34963)
    return {"name": name, "primitives": [{"attributes": new_attrs, "indices": ii, "mode": 4}]}


def _optimize_foliage(pieces, writer, do_thin=True):
    """Merge foliage, pair triangles into whole cards, thin dense wall/canopy, re-bucket."""
    attr_names = list(pieces[0]["attrs"].keys())
    attr_meta = {an: (pieces[0]["attrs"][an][1], pieces[0]["attrs"][an][2]) for an in attr_names}

    # Concatenate all vertices and triangles globally so split-boundary cards re-pair.
    all_attr_raw = {an: bytearray() for an in attr_names}
    all_pos = []
    all_tris = []
    off = 0
    for p in pieces:
        for an in attr_names:
            all_attr_raw[an].extend(p["attrs"][an][0])
        all_pos.extend(p["pos"])
        ix = p["idx"]
        for t in range(0, len(ix), 3):
            all_tris.append((ix[t] + off, ix[t + 1] + off, ix[t + 2] + off))
        off += p["verts"]

    # Pair triangles sharing a quantized edge (within 1 mm) into whole leaf cards.
    def qpos(v):
        return (int(round(v[0] * 1000.0)), int(round(v[1] * 1000.0)), int(round(v[2] * 1000.0)))

    edge_map = {}
    for ti, (a, b, c) in enumerate(all_tris):
        qa, qb, qc = qpos(all_pos[a]), qpos(all_pos[b]), qpos(all_pos[c])
        for u, v in ((qa, qb), (qb, qc), (qc, qa)):
            e = (u, v) if u < v else (v, u)
            edge_map.setdefault(e, []).append(ti)

    paired = [False] * len(all_tris)
    cards = []  # list of [tri_indices]
    for ts in edge_map.values():
        if len(ts) == 2:
            t0, t1 = ts[0], ts[1]
            if not paired[t0] and not paired[t1]:
                paired[t0] = True
                paired[t1] = True
                cards.append((t0, t1))
    for ti in range(len(all_tris)):
        if not paired[ti]:
            cards.append((ti,))

    # Classify, optionally thin dense border-wall & high-canopy cards, and bucket by card center.
    # Surviving scaled cards rewrite POSITION for their vertices (each card has unshared or
    # card-local verts; we clone card vertices per kept card so scaling never affects neighbors).
    buckets = {}  # bucket_name -> list of (card_tris, scale, center)
    stats = {"kept_cards": 0, "dropped_cards": 0, "wall_kept": 0, "wall_drop": 0, "high_kept": 0, "high_drop": 0}
    for card in cards:
        vset = set()
        for ti in card:
            vset.update(all_tris[ti])
        pts = [all_pos[vi] for vi in vset]
        cx = sum(p[0] for p in pts) / len(pts)
        cy = sum(p[1] for p in pts) / len(pts)
        cz = sum(p[2] for p in pts) / len(pts)
        in_play = (PLAY_X0 <= cx <= PLAY_X1) and (PLAY_Z0 <= cz <= PLAY_Z1)
        scale = 1.0
        if do_thin:
            is_rice = (-12.0 <= cx <= 46.0 and 12.0 <= cz <= 44.0 and cy < 1.5)
            is_far_blob = (not in_play) and (abs(cx) > 62.0 or cz < -62.0 or cz > 46.0)
            if not is_rice and not is_far_blob:
                if not in_play:
                    # Dense unreachable border wall (44-62 m): keep 42% at 1.18x scale.
                    if _det_unit(cx, cy, cz) > 0.42:
                        stats["dropped_cards"] += 1
                        stats["wall_drop"] += 1
                        continue
                    stats["wall_kept"] += 1
                    scale = 1.18
                elif cy > 12.0:
                    # High emergent canopy (> 12 m): keep 65% at 1.10x scale.
                    if _det_unit(cx, cy, cz) > 0.65:
                        stats["dropped_cards"] += 1
                        stats["high_drop"] += 1
                        continue
                    stats["high_kept"] += 1
                    scale = 1.10
        stats["kept_cards"] += 1
        if math.hypot(cx, cz) > 75.0:
            bname = f"jg_outer_{_quadrant(cx, cz)}_foliage"
        else:
            gx = int(math.floor(cx / 32.0))
            gz = int(math.floor(cz / 32.0))
            bname = f"ct_x{gx:+03d}_z{gz:+03d}_foliage"
        buckets.setdefault(bname, []).append((card, scale, (cx, cy, cz)))

    # Merge any tiny inner buckets (< 80 tris) into outer quadrants to avoid tiny draw calls.
    for bname in list(buckets.keys()):
        if bname.startswith("jg_outer_"):
            continue
        ntris = sum(len(c[0]) for c in buckets[bname])
        if ntris < 80:
            items = buckets.pop(bname)
            for item in items:
                cx, _, cz = item[2]
                qname = f"jg_outer_{_quadrant(cx, cz)}_foliage"
                buckets.setdefault(qname, []).append(item)

    out_meshes = []
    for bname, items in sorted(buckets.items()):
        b_attr = {an: bytearray() for an in attr_names}
        b_pos = []
        b_idx = []
        vcount = 0
        for card, scale, (cx, cy, cz) in items:
            local_map = {}
            for ti in card:
                for vi in all_tris[ti]:
                    if vi not in local_map:
                        local_map[vi] = vcount
                        vcount += 1
                        px, py, pz = all_pos[vi]
                        if scale != 1.0:
                            px = cx + (px - cx) * scale
                            py = cy + (py - cy) * scale
                            pz = cz + (pz - cz) * scale
                        b_pos.append((px, py, pz))
                        for an in attr_names:
                            if an == "POSITION":
                                b_attr[an].extend(struct.pack("<fff", px, py, pz))
                            else:
                                bsize = attr_meta[an][0]
                                raw = all_attr_raw[an]
                                b_attr[an].extend(raw[vi * bsize : (vi + 1) * bsize])
                    b_idx.append(local_map[vi])
        new_attrs = {}
        for an in attr_names:
            _, acc0 = attr_meta[an]
            minmax = None
            if an == "POSITION":
                xs = [v[0] for v in b_pos]
                ys = [v[1] for v in b_pos]
                zs = [v[2] for v in b_pos]
                minmax = ([min(xs), min(ys), min(zs)], [max(xs), max(ys), max(zs)])
            new_attrs[an] = writer.add_raw(
                bytes(b_attr[an]),
                vcount,
                acc0["componentType"],
                acc0["type"],
                34962,
                normalized=bool(acc0.get("normalized", False)),
                minmax=minmax,
            )
        big = vcount > 65535
        icomp = 5125 if big else 5123
        ibytes = struct.pack("<" + ("I" if big else "H") * len(b_idx), *b_idx)
        ii = writer.add_raw(ibytes, len(b_idx), icomp, "SCALAR", 34963)
        out_meshes.append({"name": bname, "primitives": [{"attributes": new_attrs, "indices": ii, "mode": 4}]})

    print(
        f"  foliage: {len(pieces)} -> {len(out_meshes)} meshes, "
        f"cards kept={stats['kept_cards']} dropped={stats['dropped_cards']} "
        f"(wall -{stats['wall_drop']}, high -{stats['high_drop']})"
    )
    return out_meshes


def optimize(path=DEFAULT):
    with open(path, "r") as f:
        g = json.load(f)
    already_thinned = bool(g.get("asset", {}).get("extras", {}).get("jungle_optimized"))
    bin_path = os.path.join(os.path.dirname(path), g["buffers"][0]["uri"])
    with open(bin_path, "rb") as f:
        buf = f.read()

    by_kind = {}
    before_tris = 0
    before_meshes = 0
    for node in g["nodes"]:
        if "mesh" not in node:
            continue
        k = node["name"].rsplit("_", 1)[1]
        m = _extract_mesh(g, buf, node)
        by_kind.setdefault(k, []).append(m)
        before_tris += m["tris"]
        before_meshes += 1

    writer = BinWriter()
    out_meshes = []

    # 1. foliage: pair cards, thin border wall & high canopy once, merge outer ring into 4 quadrants
    if "foliage" in by_kind:
        out_meshes.extend(_optimize_foliage(by_kind["foliage"], writer, do_thin=not already_thinned))

    # 2. terrain: keep inner (<= 75 m), merge outer (> 75 m) into 4 quadrants
    if "terrain" in by_kind:
        inner, outer = [], {}
        for m in by_kind["terrain"]:
            if m["dist"] <= 75.0:
                inner.append(m)
            else:
                outer.setdefault(f"jg_outer_{_quadrant(m['cx'], m['cz'])}_terrain", []).append(m)
        for m in inner:
            out_meshes.append(_merge_meshes([m], m["name"], writer))
        for name, group in sorted(outer.items()):
            out_meshes.append(_merge_meshes(group, name, writer))
        print(f"  terrain: {len(by_kind['terrain'])} -> {len(inner) + len(outer)} meshes")

    # 3. grass: drop unreachable outer grass (> 10 m past PLAY), merge rest into 4 quadrants
    if "grass" in by_kind:
        quads = {}
        dropped_t = 0
        for m in by_kind["grass"]:
            if m["cx"] < PLAY_X0 - 12.0 or m["cx"] > PLAY_X1 + 12.0 or m["cz"] < PLAY_Z0 - 12.0 or m["cz"] > PLAY_Z1 + 12.0:
                dropped_t += m["tris"]
                continue
            quads.setdefault(f"jg_q_{_quadrant(m['cx'], m['cz'])}_grass", []).append(m)
        for name, group in sorted(quads.items()):
            out_meshes.append(_merge_meshes(group, name, writer))
        print(f"  grass: {len(by_kind['grass'])} -> {len(quads)} meshes (dropped {dropped_t} outer tris)")

    # 4. far: keep big sectors (>= 1500 tris), merge small sectors into 4 quadrants
    if "far" in by_kind:
        big, small = [], {}
        for m in by_kind["far"]:
            if m["tris"] >= 1500:
                big.append(m)
            else:
                small.setdefault(f"jg_far_{_quadrant(m['cx'], m['cz'])}_far", []).append(m)
        for m in big:
            out_meshes.append(_merge_meshes([m], m["name"], writer))
        for name, group in sorted(small.items()):
            out_meshes.append(_merge_meshes(group, name, writer))
        print(f"  far: {len(by_kind['far'])} -> {len(big) + len(small)} meshes")

    # 5. main: keep inner (<= 75 m) for culling, merge tiny outer (> 75 m) into 1
    if "main" in by_kind:
        inner, outer = [], []
        for m in by_kind["main"]:
            if m["dist"] <= 75.0:
                inner.append(m)
            else:
                outer.append(m)
        for m in inner:
            out_meshes.append(_merge_meshes([m], m["name"], writer))
        if outer:
            out_meshes.append(_merge_meshes(outer, "jg_outer_main", writer))
        print(f"  main: {len(by_kind['main'])} -> {len(inner) + (1 if outer else 0)} meshes")

    # 6. any other kinds (water, detail, etc.): keep verbatim
    for k, items in sorted(by_kind.items()):
        if k in ("foliage", "terrain", "grass", "far", "main"):
            continue
        for m in items:
            out_meshes.append(_merge_meshes([m], m["name"], writer))
        print(f"  {k}: {len(items)} meshes (kept)")

    nodes = [{"name": m["name"], "mesh": i} for i, m in enumerate(out_meshes)]
    blob = b"".join(writer.chunks)
    out_bin = os.path.splitext(os.path.basename(path))[0] + ".bin"
    asset = dict(g["asset"])
    extras = dict(asset.get("extras", {}))
    extras["jungle_optimized"] = True
    asset["extras"] = extras
    gl = {
        "asset": asset,
        "scene": 0,
        "scenes": [{"name": "Scene", "nodes": list(range(len(nodes)))}],
        "nodes": nodes,
        "meshes": out_meshes,
        "accessors": writer.accessors,
        "bufferViews": writer.views,
        "buffers": [{"uri": out_bin, "byteLength": len(blob)}],
    }
    with open(os.path.join(os.path.dirname(path), out_bin), "wb") as f:
        f.write(blob)
    with open(path, "w") as f:
        json.dump(gl, f, separators=(",", ":"))

    after_tris = sum(writer.accessors[m["primitives"][0]["indices"]]["count"] // 3 for m in out_meshes)
    print(
        f"optimize_cells: {before_meshes} -> {len(out_meshes)} meshes, "
        f"{before_tris} -> {after_tris} tris, {len(buf)/1e6:.2f} -> {len(blob)/1e6:.2f} MB"
    )


if __name__ == "__main__":
    optimize(sys.argv[1] if len(sys.argv) > 1 else DEFAULT)
