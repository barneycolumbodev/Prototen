"""Second-hand furniture and junk for the laundry: Poly Haven scans, cut down to phone size.

Each model (CC0, https://polyhaven.com/a/<name>, listed in CREDITS.md) is downloaded once into
_cache/ (not committed), its parts joined, decimated to the triangle count in MODELS and saved as
_cache/models/<name>.npz: vertices in metres (Blender axes, standing on z = 0, centred), triangles
and one UV per corner. build.py packs their textures into the map's array; the level's build.py
places them (raw_assets/levels/laundry/scans.py).

Run: tools/blender.sh raw_assets/env/laundry/models.py   (add names after -- to redo only those)
"""
import json
import os
import subprocess
import sys

import bpy
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
CACHE = os.path.join(HERE, "_cache")

# name -> (triangles, only the objects whose name contains this)
MODELS = {
    "vintage_day_bed": (1700, None),
    "industrial_storage_cart": (1900, None),
    "old_military_compressor": (3000, None),
    "painted_wooden_cabinet": (1100, None),
    "chinese_commode": (1300, None),
    "Television_01": (620, None),
    "hand_truck": (1500, None),
    "utility_box_02": (620, None),
    "metal_trash_can": (900, "metal_trash_can_rust"),
    "wicker_basket_02": (900, None),
    "cardboard_box_01": (420, None),
    "painted_wooden_shelves": (524, None),
    "painted_wooden_stool": (400, None),
    "WoodenTable_01": (520, None),
    "plastic_monobloc_chair_01": (760, None),
    "small_lpg_tank": (800, None),
    "power_box_01": (1300, None),
    "wooden_bucket_02": (560, None),
    "boombox": (620, None),
    "wooden_broom": (420, None),
    "trashbag": (560, None),
    "multi_cleaner_5_litre": (320, None),
    "worn_metal_rack": (640, None),
    "barrel_03": (420, None),
    "wooden_ladder": (800, None),
    "hanging_industrial_lamp": (560, None),
    "barrel_stove": (900, None),
    "pot_enamel_01": (520, None),
    "plastic_thermos": (420, None),
    "chinese_stool": (420, None),
}


def curl(url, path):
    if not os.path.exists(path):
        os.makedirs(os.path.dirname(path), exist_ok=True)
        subprocess.run(["curl", "-sf", "--retry", "3", url, "-o", path], check=True)
    return path


def fetch(name, res="1k"):
    d = os.path.join(CACHE, "polyhaven", name)
    files = json.load(open(curl("https://api.polyhaven.com/files/" + name, os.path.join(d, "files.json"))))
    g = files["gltf"][res]["gltf"]
    main = curl(g["url"], os.path.join(d, os.path.basename(g["url"])))
    for rel, inc in g["include"].items():
        curl(inc["url"], os.path.join(d, rel))
    return main, d


def corners(obj):
    me = obj.data
    me.calc_loop_triangles()
    n = len(me.vertices)
    co = np.empty(n * 3)
    me.vertices.foreach_get("co", co)
    co = co.reshape(-1, 3) @ np.array(obj.matrix_world)[:3, :3].T + np.array(obj.matrix_world)[:3, 3]
    uv = np.empty(len(me.loops) * 2)
    me.uv_layers.active.data.foreach_get("uv", uv)
    tl = np.empty(len(me.loop_triangles) * 3, np.int32)
    tv = np.empty(len(me.loop_triangles) * 3, np.int32)
    me.loop_triangles.foreach_get("loops", tl)
    me.loop_triangles.foreach_get("vertices", tv)
    return co, tv.reshape(-1, 3), uv.reshape(-1, 2)[tl].reshape(-1, 3, 2)


def cook(name):
    tris, only = MODELS[name]
    path, d = fetch(name)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=path)
    obs = [o for o in bpy.data.objects if o.type == "MESH"]
    names = [(o.name, len(o.data.polygons)) for o in obs]
    mats = sorted({m.name for o in obs for m in o.data.materials if m})
    if only:
        obs = [o for o in obs if only in o.name] or obs
    for o in bpy.data.objects:
        o.select_set(o in obs)
    bpy.context.view_layer.objects.active = obs[0]
    bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
    if len(obs) > 1:
        bpy.ops.object.join()
    o = bpy.context.view_layer.objects.active
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.remove_doubles(threshold=0.0002)
    bpy.ops.object.mode_set(mode="OBJECT")
    have = sum(len(p.vertices) - 2 for p in o.data.polygons)
    if have > tris:
        m = o.modifiers.new("d", "DECIMATE")
        m.ratio = tris / have
        m.use_collapse_triangulate = True
        bpy.ops.object.modifier_apply(modifier="d")
    m = o.modifiers.new("e", "EDGE_SPLIT")  # crisp corners: the level shades these smooth
    m.split_angle = 0.65
    bpy.ops.object.modifier_apply(modifier="e")
    V, T, UV = corners(o)
    lo, hi = V.min(0), V.max(0)
    V = V - [(lo[0] + hi[0]) / 2, (lo[1] + hi[1]) / 2, lo[2]]
    os.makedirs(os.path.join(CACHE, "models"), exist_ok=True)
    np.savez_compressed(os.path.join(CACHE, "models", name + ".npz"), v=V, t=T, uv=UV)
    print("MODEL %-26s %6d -> %5d tris  size %.2f %.2f %.2f  uv %.2f..%.2f  mats %s objs %s" % (
        name, have, len(T), *(hi - lo), UV.min(), UV.max(), mats, names if len(names) < 6 else len(names)), flush=True)


if __name__ == "__main__":
    want = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    for n in want or MODELS:
        try:
            cook(n)
        except Exception as e:  # noqa: BLE001 (one bad download shouldn't lose the rest)
            print("MODEL", n, "FAILED", repr(e), flush=True)
