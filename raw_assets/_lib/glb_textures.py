#!/usr/bin/env python3
"""Takes the pictures out of a .glb and puts them beside it.

    python3 raw_assets/_lib/glb_textures.py assets/characters/hk09/hk09.glb [...]

Godot keeps the pictures inside a .glb as Basis Universal, in the scene file:
several times the size of the ETC2 the phone reads, and unpacked on the phone
at every load. As files in textures/ they are imported like everyone else's
maps, with a size limit and mipmaps of their own. The mesh, the skeleton and
the clips stay as they are. Run it again after exporting the model again.
"""
import json
import os
import re
import struct
import sys


def pad(b, fill):
    return b + fill * (-len(b) % 4)


def split(path):
    b = open(path, "rb").read()
    size = struct.unpack("<I", b[12:16])[0]
    g = json.loads(b[20:20 + size])
    blob = b[20 + size + 8:]
    stem = os.path.splitext(os.path.basename(path))[0]
    out = os.path.join(os.path.dirname(path), "textures")
    images = [i for i in g.get("images", []) if "bufferView" in i]
    if not images:
        return print(path, "has no pictures inside")
    os.makedirs(out, exist_ok=True)
    gone = set()
    for i in images:
        v = i.pop("bufferView")
        gone.add(v)
        view = g["bufferViews"][v]
        kind = re.search("basecolor|normal|orm|emission", i["name"].lower()).group(0)
        i.pop("mimeType", None)
        i["name"] = "%s_%s" % (stem, kind)
        i["uri"] = "textures/%s.png" % i["name"]
        at = view.get("byteOffset", 0)
        open(os.path.join(out, i["name"] + ".png"), "wb").write(blob[at:at + view["byteLength"]])
    views, new, chunks, at = [], {}, [], 0
    for k, view in enumerate(g["bufferViews"]):
        if k in gone:
            continue
        o = view.get("byteOffset", 0)
        chunk = pad(blob[o:o + view["byteLength"]], b"\0")
        new[k] = len(views)
        views.append({**view, "byteOffset": at})
        chunks.append(chunk)
        at += len(chunk)
    g["bufferViews"] = views
    g["buffers"][0]["byteLength"] = at
    for a in g["accessors"]:
        if "bufferView" in a:
            a["bufferView"] = new[a["bufferView"]]
    head, body = pad(json.dumps(g, separators=(",", ":")).encode(), b" "), b"".join(chunks)
    with open(path, "wb") as f:
        f.write(struct.pack("<4sII", b"glTF", 2, 28 + len(head) + len(body)))
        f.write(struct.pack("<I4s", len(head), b"JSON") + head)
        f.write(struct.pack("<I4s", len(body), b"BIN\0") + body)
    print(path, len(b) // 1000, "kB ->", os.path.getsize(path) // 1000, "kB,", ", ".join(i["uri"] for i in images))


for p in sys.argv[1:]:
    split(p)
