"""Puts the bake and the clips into the game: assets/characters/hk50/.

    python build.py --bake 2048 --out <bake>      about 70 s
    python export.py <bake>                       about 20 s
"""
import shutil
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
OUT = ROOT / "assets/characters/hk50"
bake = Path(sys.argv[1])
(OUT / "textures").mkdir(parents=True, exist_ok=True)
sys.path[:0] = [str(HERE), str(ROOT / "raw_assets/_lib")]
import json
import struct

import numpy as np


def tail(g, blob):
    """The tail once more by itself, for its pilot's eyes: in the seat the body
    isn't drawn, but the tail comes round through the view."""
    node = next(n for n in g["nodes"] if n.get("name") == "HK-50")
    skin = g["skins"][node["skin"]]
    mine = [k for k, j in enumerate(skin["joints"]) if g["nodes"][j]["name"].startswith("Tail")]
    kinds = {5121: np.uint8, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
    wide = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}

    def read(i):
        a = g["accessors"][i]
        v = g["bufferViews"][a["bufferView"]]
        n = wide[a["type"]]
        at = v.get("byteOffset", 0) + a.get("byteOffset", 0)
        assert "byteStride" not in v
        return np.frombuffer(blob, kinds[a["componentType"]], a["count"] * n, at).reshape(-1, n)

    def write(like, data):
        nonlocal blob
        a = dict(g["accessors"][like], count=len(data), bufferView=len(g["bufferViews"]))
        a.pop("byteOffset", None)
        if "min" in a:
            a["min"], a["max"] = data.min(0).tolist(), data.max(0).tolist()
        blob += b"\0" * (-len(blob) % 4)
        g["bufferViews"].append({"buffer": 0, "byteOffset": len(blob), "byteLength": data.nbytes})
        blob += data.tobytes()
        g["accessors"].append(a)
        return len(g["accessors"]) - 1

    parts = []
    for p in g["meshes"][node["mesh"]]["primitives"]:
        joints, weights = read(p["attributes"]["JOINTS_0"]), read(p["attributes"]["WEIGHTS_0"]).astype(float)
        on = (np.isin(joints, mine) * weights).sum(1) > weights.sum(1) * 0.5
        tris = read(p["indices"]).reshape(-1, 3)
        tris = tris[on[tris].all(1)]
        if not len(tris):
            continue
        keep, new = np.unique(tris, return_inverse=True)
        parts.append({**p, "indices": write(p["indices"], new.reshape(-1, 1).astype(read(p["indices"]).dtype)),
                      "attributes": {k: write(v, read(v)[keep]) for k, v in p["attributes"].items()}})
        print("tail", len(tris), "triangles")
    g["meshes"].append({"name": "HK-50 Tail", "primitives": parts})
    g["nodes"].append({**node, "name": "HK-50 Tail", "mesh": len(g["meshes"]) - 1})
    k = g["nodes"].index(node)
    for n in [*g["nodes"], *g["scenes"]]:
        for key in ("children", "nodes"):
            if k in n.get(key, []):
                n[key].append(len(g["nodes"]) - 1)
    return blob


def pack(src, dst, textures):
    """The body without its pictures (they go beside it) and without clips."""
    b = src.read_bytes()
    n = struct.unpack("<I", b[12:16])[0]
    g = json.loads(b[20 : 20 + n])
    blob = b[28 + n :]
    drop = set()
    for i in g["images"]:
        v = g["bufferViews"][i["bufferView"]]
        drop.add(i.pop("bufferView"))
        i.pop("mimeType", None)
        i["uri"] = f"textures/{i['name']}.png"
        at = v.get("byteOffset", 0)
        (textures / f"{i['name']}.png").write_bytes(blob[at : at + v["byteLength"]])
    g.pop("animations", None)
    blob = tail(g, blob)
    used = {a["bufferView"] for m in g["meshes"] for p in m["primitives"] for a in [g["accessors"][k] for k in [*p["attributes"].values(), p["indices"]]]}
    used |= {g["accessors"][s["inverseBindMatrices"]]["bufferView"] for s in g["skins"]}
    views, new, out = [], {}, b""
    for k in sorted(used):
        v = g["bufferViews"][k]
        chunk = blob[v.get("byteOffset", 0) :][: v["byteLength"]]
        new[k] = len(views)
        views.append({**v, "byteOffset": len(out)})
        out += chunk + b"\0" * (-len(chunk) % 4)
    keep = [i for i, a in enumerate(g["accessors"]) if a.get("bufferView") in new]
    at = {k: i for i, k in enumerate(keep)}
    g["accessors"] = [{**g["accessors"][k], "bufferView": new[g["accessors"][k]["bufferView"]]} for k in keep]
    for m in g["meshes"]:
        for p in m["primitives"]:
            p["indices"] = at[p["indices"]]
            p["attributes"] = {k: at[v] for k, v in p["attributes"].items()}
    for s in g["skins"]:
        s["inverseBindMatrices"] = at[s["inverseBindMatrices"]]
    g["bufferViews"], g["buffers"] = views, [{"byteLength": len(out)}]
    head = json.dumps(g, separators=(",", ":")).encode()
    head += b" " * (-len(head) % 4)
    dst.write_bytes(struct.pack("<4sII", b"glTF", 2, 28 + len(head) + len(out)) + struct.pack("<I4s", len(head), b"JSON") + head + struct.pack("<I4s", len(out), b"BIN\0") + out)
    print(dst, dst.stat().st_size // 1000, "kB", [i["uri"] for i in g["images"]])


pack(bake / "hk50.glb", OUT / "hk50.glb", OUT / "textures")
if "--body" not in sys.argv:
    subprocess.run([sys.executable, HERE / "moves.py", OUT / "moves.glb"], check=True)
