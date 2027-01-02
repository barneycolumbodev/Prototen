"""Put clips from motion.py into the exported machine without baking it again.

    reclip.py --clips SweepDrive SlamDrive          into assets/characters/hk12/hk12.glb
    reclip.py --clips Sweep --check                 only compare with what's in it

Makes the same rig from the same joints, moves it, and writes the animations
over the ones of that name (or adds them). The meshes, the skins and every other
clip stay as they are. Import the project afterwards.
"""

import argparse
import json
import struct
import sys
import tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE), str(HERE.parent / "hunter_killer_shop"), str(HERE.parents[1] / "_lib")]
import bpy

import body
import drive
import finish
import motion

SIZE = {"SCALAR": 1, "VEC3": 3, "VEC4": 4}


def read(path):
    raw = Path(path).read_bytes()
    n = struct.unpack("<I", raw[12:16])[0]
    doc = json.loads(raw[20 : 20 + n])
    start = 20 + n + 8
    return doc, bytearray(raw[start : start + struct.unpack("<I", raw[20 + n : 24 + n])[0]])


def write(path, doc, data):
    doc["buffers"][0]["byteLength"] = len(data)
    text = json.dumps(doc, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    data += b"\0" * (-len(data) % 4)
    whole = struct.pack("<4sII", b"glTF", 2, 28 + len(text) + len(data))
    whole += struct.pack("<I4s", len(text), b"JSON") + text + struct.pack("<I4s", len(data), b"BIN\0") + data
    Path(path).write_bytes(whole)


def values(doc, data, index):
    a = doc["accessors"][index]
    view = doc["bufferViews"][a["bufferView"]]
    width = SIZE[a["type"]]
    at = view.get("byteOffset", 0) + a.get("byteOffset", 0)
    return struct.unpack_from("<%df" % (a["count"] * width), data, at), width


def channels(doc, data, clip):
    """(bone, path) -> (times, values, width)"""
    out = {}
    for c in clip["channels"]:
        sampler = clip["samplers"][c["sampler"]]
        times, _ = values(doc, data, sampler["input"])
        out[doc["nodes"][c["target"]["node"]]["name"], c["target"]["path"]] = times, *values(doc, data, sampler["output"])
    return out


def put(doc, data, name, tracks):
    nodes = {n["name"]: i for i, n in enumerate(doc["nodes"]) if "name" in n}
    seen = {}

    def store(numbers, kind, bounds=False):
        key = kind, numbers
        if key not in seen:
            data.extend(b"\0" * (-len(data) % 4))
            doc["bufferViews"].append({"buffer": 0, "byteOffset": len(data), "byteLength": 4 * len(numbers)})
            data.extend(struct.pack("<%df" % len(numbers), *numbers))
            a = {"bufferView": len(doc["bufferViews"]) - 1, "componentType": 5126, "count": len(numbers) // SIZE[kind], "type": kind}
            if bounds:
                a |= {"min": [min(numbers)], "max": [max(numbers)]}
            doc["accessors"].append(a)
            seen[key] = len(doc["accessors"]) - 1
        return seen[key]

    clip = {"name": name, "channels": [], "samplers": []}
    for (bone, path), (times, numbers, width) in tracks.items():
        clip["channels"].append({"sampler": len(clip["samplers"]), "target": {"node": nodes[bone], "path": path}})
        clip["samplers"].append({
            "input": store(times, "SCALAR", True), "interpolation": "LINEAR",
            "output": store(numbers, "VEC4" if width == 4 else "VEC3"),
        })
    for i, old in enumerate(doc["animations"]):
        if old["name"] == name:
            doc["animations"][i] = clip
            return
    doc["animations"].append(clip)


ap = argparse.ArgumentParser(description=__doc__)
ap.add_argument("--clips", nargs="+", required=True)
ap.add_argument("--glb", type=Path, default=HERE.parents[2] / "assets/characters/hk12/hk12.glb")
ap.add_argument("--out", type=Path)
ap.add_argument("--check", action="store_true")
args = ap.parse_args()

sc = drive.scene()
_, joints = drive.generate(sc, "HK-12", body.body, finish.look, False)
for o in list(bpy.data.objects):
    if o.type != "EMPTY" or o.name not in joints:
        bpy.data.objects.remove(o, do_unlink=True)
stub = bpy.data.objects.new("Stub", bpy.data.meshes.new("Stub"))
stub.data.from_pydata([(0, 0, 0), (0.1, 0, 0), (0, 0.1, 0)], [], [(0, 1, 2)])
sc.collection.objects.link(stub)
stub.vertex_groups.new(name="Pelvis").add([0, 1, 2], 1, "REPLACE")
rig = motion.install([stub], joints, body.frames, body.HAFT, names=args.clips)
bpy.ops.object.select_all(action="DESELECT")
stub.select_set(True)
rig.select_set(True)
with tempfile.TemporaryDirectory() as tmp:
    made = Path(tmp) / "clips.glb"
    bpy.ops.export_scene.gltf(filepath=str(made), use_selection=True, export_format="GLB", export_yup=True,
                              export_animation_mode="ACTIONS", export_force_sampling=True, export_materials="NONE")
    new, new_data = read(made)
doc, data = read(args.glb)
for clip in new["animations"]:
    name = clip["name"].split("_")[0].split(".")[0]
    if name not in args.clips:
        continue
    tracks = channels(new, new_data, clip)
    old = next((c for c in doc["animations"] if c["name"] == name), None)
    if old:
        have, worst = channels(doc, data, old), (0.0, "")
        for key, (_, numbers, width) in tracks.items():
            was = have.get(key)
            if was is None or len(was[1]) != len(numbers):
                print(name, *key, "isn't the same length as what's there" if was else "is new")
                continue
            for i in range(0, len(numbers), width):
                p, q = numbers[i : i + width], was[1][i : i + width]
                far = max(abs(x - y) for x, y in zip(p, q))
                if width == 4:  # a quaternion and its negative are the same turn
                    far = min(far, max(abs(x + y) for x, y in zip(p, q)))
                worst = max(worst, (far, "%s %s at key %d" % (*key, i // width)))
        print(name, "differs by at most %.5f" % worst[0], worst[1])
    if not args.check:
        put(doc, data, name, tracks)
        print(name, len(tracks), "channels")
if not args.check:
    write(args.out or args.glb, doc, data)
