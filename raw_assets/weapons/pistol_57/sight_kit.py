"""Fit the Five-seveN's sight inserts and Fire-Control Link rear plate.

Called after build.py's bake. The fittings use swatches of the slide's own
baked colour, ORM and emission maps, so the whole slide stays one surface.
This also runs on the existing bake without a second Cycles pass:
    python3 raw_assets/weapons/pistol_57/sight_kit.py assets/weapons/pistol_57/pistol_57.gltf
"""
import json
from pathlib import Path

import numpy as np


def swatches(folder):
    # Inspect averages over small texel neighbourhoods. Prefer flat normals,
    # so the small machined bevels take their shape from the actual geometry.
    def sample(channel):
        path = folder / ("pistol_57_" + channel + ".png")
        try:
            from PIL import Image
        except ImportError:
            # Stock Blender distributions include NumPy but can lack Pillow.
            # Use a private copy so reducing it never resizes the preview bake.
            import bpy
            data = bpy.data.images.load(str(path), check_existing=False)
            try:
                data.colorspace_settings.name = "Non-Color"
                data.scale(256, 256)
                rgba = np.empty(256 * 256 * 4, dtype=np.float32)
                data.pixels.foreach_get(rgba)
                return rgba.reshape((256, 256, 4))[::-1, :, :3] * 255.
            finally:
                bpy.data.images.remove(data)
        with Image.open(path) as im:
            return np.asarray(im.resize((256, 256), Image.Resampling.BOX), dtype=np.float32)[:, :, :3]

    base, orm, normal, lamp = (sample(c) for c in ("basecolor", "orm", "normal", "emission"))
    vector = np.concatenate((base, orm, normal[:, :, :2], lamp), axis=2)
    out = {}
    for key, target in {
        "rim": (132, 134, 137, 253, 78, 245),
        "plate": (67, 68, 72, 246, 131, 168),
        "well": (30, 30, 31, 150, 130, 232),
        "paint": (184, 186, 190, 253, 110, 43),
        "signal": (255, 182, 69, 240, 110, 0),
    }.items():
        lit = (255, 172, 68) if key == "signal" else (0, 0, 0)
        score = np.sum(((vector - (*target, 128, 128, *lit)) *
                        [1, 1, 1, .9, .4, .3, 2, 2, 2, 2, 2]) ** 2, axis=2)
        y, x = np.unravel_index(np.argmin(score), score.shape)
        out[key] = (np.array([x, y]) + .5) / 256
    return out


def hardware(palette):
    # glTF axes, millimetres: +X forward, Y up, Z right. The cap follows
    # the raked back of the slide. Faces wind towards the shooter (-X).
    verts, normals, tangents, uvs, indices = [], [], [], [], []

    def face(points, key):
        pts = np.array(points)
        n = np.cross(pts[1] - pts[0], pts[2] - pts[0])
        first = len(verts)
        verts.extend(pts * .001)
        normals.extend([n / np.linalg.norm(n)] * len(pts))
        t = pts[1] - pts[0]
        tangents.extend([[*(t / np.linalg.norm(t)), 1.0]] * len(pts))
        uvs.extend(palette[key] + np.array([[0, 0], [1, 0], [1, 1], [0, 1]])[:len(pts)] / 4096)
        indices.extend([first, first + 1, first + 2])
        if len(pts) == 4:
            indices.extend([first, first + 2, first + 3])

    def profile(plane, outline, key, below=None):
        ring = [(plane(y), y, z) for z, y in outline]
        if below:
            for i in range(len(ring)):
                face([below[i], below[i-1], ring[i-1], ring[i]], key)
        else:
            center = np.mean(ring, axis=0)
            for i in range(len(ring)):
                face([center, ring[i-1], ring[i]], key)
        return ring

    def round_cap(plane, y, z, radii):
        prev = None
        angles = np.arange(16) * (2 * np.pi / 16)
        for r, offset, key in radii:
            shape = [(z + r*np.cos(a), y + r*np.sin(a)) for a in angles]
            prev = profile(lambda h: plane(h) - offset, shape, key, prev)

    # Ceramic light wells. The amber front is deliberately distinct from
    # the two off-white rear dots. Keep the U notch and blade silhouette clear.
    for side in (-1, 1):
        round_cap(lambda h: -91.06, 14.59, side * 4.1,
                  [(1.0, .18, "paint"), (1.27, .29, "plate"), (1.46, -.38, "rim")])
    round_cap(lambda h: 85.42 + .33*(h-15), 15, 0,
              [(.98, .25, "signal"), (1.2, .36, "well"), (1.35, -.20, "rim")])

    def plane(h):
        return -100.0 + .275 * h

    # Stepped, chamfered recess, frame and retaining bolts.
    prev = None
    for w, bottom, top, depth, key in [
        (6.4, -8.9, 3.2, 1.0, "plate"), (6.9, -9.4, 3.7, 1.32, "well"),
        (7.4, -9.9, 4.2, 1.32, "plate"), (7.9, -10.4, 4.7, .80, "rim"),
        (7.9, -10.4, 4.7, -2.4, "well"),
    ]:
        outline = [(-w+1.6, bottom), (w-1.6, bottom), (w, bottom+1.6), (w, top-1.6),
                   (w-1.6, top), (-w+1.6, top), (-w, top-1.6), (-w, bottom+1.6)]
        prev = profile(lambda h: plane(h) - depth, outline, key, prev)
    for side in (-1, 1):
        round_cap(plane, .85, side * 4.4,
                  [(.61, 1.25, "well"), (.86, 1.42, "rim"), (1.18, 1.42, "plate"), (1.46, 1.07, "well")])
    for y in (-6.9, -5.1, -3.3):
        face([(plane(h) - 1.14, h, z) for z, h in
              [(-4.6, y), (4.6, y), (4.6, y+.75), (-4.6, y+.75)]], "well")
    profile(lambda h: plane(h) - 1.12, [(-1.48, 1.67), (0, -.58), (1.48, 1.67)], "signal")
    return dict(POSITION=verts, NORMAL=normals, TANGENT=tangents, TEXCOORD_0=uvs, indices=indices)


def fit(path):
    path = Path(path)
    doc = json.loads(path.read_text())
    slide = next(n for n in doc["nodes"] if n["name"] == "slide")
    mesh = doc["meshes"][slide["mesh"]]
    if mesh.get("extras", {}).get("sight_kit"):
        return
    prim = mesh["primitives"][0]
    rows = dict(prim["attributes"], indices=prim["indices"])
    mesh.setdefault("extras", {})["sight_kit"] = True
    added = hardware(swatches(path.parent / "textures"))
    binary = path.parent / doc["buffers"][0]["uri"]
    original, buf = binary.read_bytes(), bytearray()
    start = doc["accessors"][rows["POSITION"]]["count"]
    added["indices"] = np.asarray(added["indices"]) + start
    for view_index, view in enumerate(doc["bufferViews"]):
        offset = view.get("byteOffset", 0)
        buf.extend(bytes(-len(buf) % 4))
        view["byteOffset"] = len(buf)
        buf.extend(original[offset:offset + view["byteLength"]])
        for name, idx in rows.items():
            acc = doc["accessors"][idx]
            if acc["bufferView"] != view_index:
                continue
            data = np.asarray(added[name], dtype={5126: "<f4", 5123: "<u2", 5125: "<u4"}[acc["componentType"]])
            if name == "POSITION":
                acc["min"] = np.minimum(acc["min"], data.min(axis=0)).tolist()
                acc["max"] = np.maximum(acc["max"], data.max(axis=0)).tolist()
            buf.extend(data.tobytes())
            acc["count"] += len(data)
            view["byteLength"] += data.nbytes
    doc["buffers"][0]["byteLength"] = len(buf)
    binary.write_bytes(buf)
    path.write_text(json.dumps(doc, indent="\t", separators=(",", ":")) + "\n")


if __name__ == "__main__":
    import sys
    fit(sys.argv[1])
