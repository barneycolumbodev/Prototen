"""Copies named animation clips from a freshly built triad.gltf into the shipped one and
touches nothing else: the shipped meshes and skins stay byte for byte (another Blender
version builds slightly different ones).

  python3 raw_assets/characters/triad/add_clips.py <built.gltf> <shipped.gltf> clip [clip ...]
"""
import json
import os
import sys

src_path, dst_path, names = sys.argv[1], sys.argv[2], sys.argv[3:]
src, dst = json.load(open(src_path)), json.load(open(dst_path))
src_bin = open(os.path.join(os.path.dirname(src_path), src["buffers"][0]["uri"]), "rb").read()
bin_path = os.path.join(os.path.dirname(dst_path), dst["buffers"][0]["uri"])
out = bytearray(open(bin_path, "rb").read())
node_of = {n["name"]: i for i, n in enumerate(dst["nodes"])}
old = {a["name"]: i for i, a in enumerate(dst["animations"])}
copied = {}


def accessor(i):
    """The source accessor in the shipped file (its bytes appended once)."""
    if i in copied:
        return copied[i]
    a = dict(src["accessors"][i])
    view = src["bufferViews"][a["bufferView"]]
    start = view.get("byteOffset", 0)
    while len(out) % 4:
        out.append(0)
    dst["bufferViews"].append({"buffer": 0, "byteLength": view["byteLength"], "byteOffset": len(out)})
    out.extend(src_bin[start:start + view["byteLength"]])
    a["bufferView"] = len(dst["bufferViews"]) - 1
    dst["accessors"].append(a)
    copied[i] = len(dst["accessors"]) - 1
    return copied[i]


for clip in names:
    anim = next(a for a in src["animations"] if a["name"] == clip)
    new = {"channels": [], "name": clip, "samplers": []}
    for s in anim["samplers"]:
        new["samplers"].append(dict(s, input=accessor(s["input"]), output=accessor(s["output"])))
    for c in anim["channels"]:
        name = src["nodes"][c["target"]["node"]]["name"]
        new["channels"].append({"sampler": c["sampler"], "target": {"node": node_of[name], "path": c["target"]["path"]}})
    if clip in old:
        dst["animations"][old[clip]] = new
    else:
        dst["animations"].append(new)
    print("copied", clip, len(new["channels"]), "channels")
dst["buffers"][0]["byteLength"] = len(out)
open(bin_path, "wb").write(bytes(out))
json.dump(dst, open(dst_path, "w"), indent="\t", separators=(",", ":"))
