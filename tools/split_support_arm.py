#!/usr/bin/env python3
"""Splits a baked first-person arms glTF into the firing arm and `support_arm`
(the left hand and arm), without baking again (docs/design.md §5.7c: the Clinch
takes the left hand off the gun, and the game hides the gun's own left hand).

The arms build scripts (raw_assets/characters/fp_arms*/build.py) tag every
LOW piece; `--tags` writes each LOW vertex with its tag. The build is
deterministic, so the exported mesh has exactly these vertex positions: each
triangle goes to the support arm if most of its vertices are tagged. The
vertex data and the textures are left as they are; the index buffer is split
into two meshes on two nodes that share the material.

Usage:
  tools/blender.sh raw_assets/characters/fp_arms/build.py --tags /tmp/fp_arms_tags.json
  python3 tools/split_support_arm.py assets/characters/fp_arms/fp_arms.gltf /tmp/fp_arms_tags.json
"""
import json
import os
import struct
import sys

import numpy as np
from scipy.spatial import cKDTree

COMPONENT = {5121: ("B", 1), 5123: ("H", 2), 5125: ("I", 4), 5126: ("f", 4)}
WIDTH = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}


def read_accessor(gltf, binary, index):
    acc = gltf["accessors"][index]
    view = gltf["bufferViews"][acc["bufferView"]]
    fmt, size = COMPONENT[acc["componentType"]]
    n = WIDTH[acc["type"]]
    start = view.get("byteOffset", 0) + acc.get("byteOffset", 0)
    stride = view.get("byteStride", size * n)
    out = np.empty((acc["count"], n), dtype=np.float64 if fmt == "f" else np.int64)
    for i in range(acc["count"]):
        out[i] = struct.unpack_from("<" + fmt * n, binary, start + i * stride)
    return out


def main():
    path, tags_path = sys.argv[1], sys.argv[2]
    gltf = json.load(open(path))
    if any(n.get("name") == "support_arm" for n in gltf["nodes"]):
        print(f"{path}: already split")
        return
    bin_path = os.path.join(os.path.dirname(path), gltf["buffers"][0]["uri"])
    binary = bytearray(open(bin_path, "rb").read())
    tags = np.array(json.load(open(tags_path)), dtype=np.float64)
    tree = cKDTree(tags[:, :3])
    assert len(gltf["meshes"]) == 1 and len(gltf["meshes"][0]["primitives"]) == 1, "one mesh, one primitive expected"
    mesh = gltf["meshes"][0]
    prim = mesh["primitives"][0]
    pos = read_accessor(gltf, binary, prim["attributes"]["POSITION"])
    dist, nearest = tree.query(pos)
    worst = float(np.max(dist))
    assert worst < 1e-4, f"positions don't match the build (worst {worst:.6f} m): rebuild the tags from the same script"
    vtag = tags[nearest, 3].astype(int)
    idx = read_accessor(gltf, binary, prim["indices"]).reshape(-1, 3)
    tri_support = vtag[idx].sum(axis=1) >= 2
    keep, support = idx[~tri_support], idx[tri_support]
    print(f"{path}: {len(idx)} triangles, {len(support)} to support_arm, {len(keep)} stay")
    assert len(support) > 0 and len(keep) > 0

    def add_indices(tris):
        flat = tris.reshape(-1).astype(np.uint32)
        while len(binary) % 4:
            binary.append(0)
        offset = len(binary)
        binary.extend(flat.tobytes())
        gltf["bufferViews"].append({"buffer": 0, "byteOffset": offset, "byteLength": flat.nbytes, "target": 34963})
        gltf["accessors"].append({"bufferView": len(gltf["bufferViews"]) - 1, "componentType": 5125,
                                  "count": int(flat.size), "type": "SCALAR"})
        return len(gltf["accessors"]) - 1

    prim["indices"] = add_indices(keep)
    sup_prim = dict(prim)
    sup_prim["attributes"] = dict(prim["attributes"])
    sup_prim["indices"] = add_indices(support)
    gltf["meshes"].append({"name": "support_arm", "primitives": [sup_prim]})
    gltf["nodes"].append({"name": "support_arm", "mesh": len(gltf["meshes"]) - 1})
    gltf["scenes"][gltf.get("scene", 0)]["nodes"].append(len(gltf["nodes"]) - 1)
    gltf["buffers"][0]["byteLength"] = len(binary)
    open(bin_path, "wb").write(bytes(binary))
    json.dump(gltf, open(path, "w"), indent=1)
    print(f"{path}: wrote support_arm")


if __name__ == "__main__":
    main()
