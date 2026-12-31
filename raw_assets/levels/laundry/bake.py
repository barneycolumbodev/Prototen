"""Lightmap bake and glTF export for Wing Kee Laundry (Spin Cycle, map 6).

The pipeline of raw_assets/levels/hotel/bake.py (read its notes) with the laundry's own texture array and
the mesh prefix `ld_`. No sky: the room is shut, and what comes in from the street comes from the light
markers under the shutters, behind the windows and over the skylights.

Run after build.py:
    tools/blender.sh raw_assets/levels/laundry/bake.py -- [--size 2048] [--quick] [--nobake] [--grid-only]

Always commit laundry.gltf, laundry.bin, lightmap.png and light_grid.tres of the same run together.
"""
import json
import os
import sys
import time

import bpy
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", "..", ".."))
OUT_DIR = os.path.join(ROOT, "assets", "levels", "laundry")
BLEND = os.path.join(HERE, "_build", "laundry.blend")
MATS = os.path.join(ROOT, "assets", "env", "laundry", "materials.json")
LM_MAX = 8.0
# Layout light energies are relative; these bring them to Cycles units so the
# lit street lands in the lightmap's range (the shader's lm_gain trims it).
LIGHT_SCALE = 14.0
EMIT_SCALE = 3.0

args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []


def arg(name, default):
    return type(default)(args[args.index(name) + 1]) if name in args else default


SIZE = arg("--size", 2048)
SMALL = min(SIZE, 2048)  # the atlas the bounces are worked out on (tens of thousands of small charts: 1024 is too tight)
THREADS = arg("--threads", 0)  # 0: every core
NOBAKE = "--nobake" in args
QUICK = "--quick" in args  # noisy bounces, for looking at while the room is being arranged
GRID_ONLY = "--grid-only" in args  # people's light only: the mesh and lightmap stay

sys.path.insert(0, os.path.join(HERE, "..", "_lib"))
import light_grid  # noqa: E402
import lightbake  # noqa: E402
import lightmap_uv  # noqa: E402


def log(*a):
    print("[bake %6.1fs]" % (time.time() - T0), *a, flush=True)


T0 = time.time()


def lit_objects():
    return [o for o in bpy.data.objects if o.type == "MESH" and (o.name.endswith("_main") or o.name.endswith("_detail"))]


def bake_attributes(objs, meta):
    """Per-corner linear base colour and emission for the bake material."""
    layers = sorted(meta["layers"].values(), key=lambda l: l["index"])
    mean = np.array([l["mean_linear"] for l in layers], np.float32)
    for o in objs:
        me = o.data
        n = len(me.loops)
        col = np.zeros(n * 4, np.float32)
        me.color_attributes["Col"].data.foreach_get("color", col)
        col = col.reshape(-1, 4)
        dat = np.zeros(n * 2, np.float32)
        me.uv_layers["Data"].data.foreach_get("uv", dat)
        dat = dat.reshape(-1, 2)
        idx = np.clip(np.rint(col[:, 3] * 255).astype(int), 0, len(mean) - 1)
        tint = np.clip(col[:, :3] * 2.0, 0, 4)
        base = np.clip(mean[idx] * tint, 0, 0.9)
        emit = base * dat[:, 0:1] * 1.6 * EMIT_SCALE  # emissive albedo is lighter than its mean
        # lantern paper, bulbs and lamp lenses let their own light out (no shadow)
        shell = np.isin(idx, [meta["layers"]["lantern"]["index"], meta["layers"]["emissive"]["index"]]).astype(np.float32)
        for name, arr in (("BakeCol", base), ("BakeEmit", emit), ("BakeShell", np.repeat(shell[:, None], 3, 1))):
            if name in me.color_attributes:
                me.color_attributes.remove(me.color_attributes[name])
            a = me.color_attributes.new(name, "FLOAT_COLOR", "CORNER")
            a.data.foreach_set("color", np.concatenate([arr, np.ones((n, 1), np.float32)], 1).ravel())
        me.color_attributes.active_color = me.color_attributes["Col"]


def bake_grid(scene):
    """People's light, 1.5 m apart: the room is small and its lamps are close together."""
    def walkable(hs):
        return [h for h in hs if h < 0.5] or [h for h in hs if h < 4.6][-1:]
    bounds, step = (-22.5, -18.0, 22.5, 18.0), 1.5
    cols, nx, ny = light_grid.columns(bounds, step, 6.0, -0.5, walkable)
    light_grid.bake(os.path.join(OUT_DIR, "light_grid.tres"), cols, nx, ny, bounds, step, light_grid.lit_by(scene), log)


def export(path):
    bpy.ops.object.select_all(action="DESELECT")
    for o in bpy.data.objects:
        if o.type == "MESH" and o.name.startswith("ld_"):
            o.select_set(True)
            o.data.materials.clear()
            for name in ("BakeCol", "BakeEmit", "BakeShell"):
                if name in o.data.color_attributes:
                    o.data.color_attributes.remove(o.data.color_attributes[name])
            o.data.color_attributes.active_color = o.data.color_attributes["Col"]
            tri = o.modifiers.new("tri", "TRIANGULATE")
            tri.min_vertices = 5  # n-gons only (tangents need tris/quads)
    bpy.ops.export_scene.gltf(filepath=path, use_selection=True, export_format="GLTF_SEPARATE", export_materials="NONE",
                              export_tangents=True, export_vertex_color="ACTIVE", export_all_vertex_colors=False,
                              export_yup=True, export_apply=True, export_texcoords=True, export_normals=True)


def main():
    bpy.ops.wm.open_mainfile(filepath=BLEND)
    meta = json.load(open(MATS))
    layout = json.load(open(os.path.join(OUT_DIR, "layout.json")))
    objs = lit_objects()
    log("lit objects:", len(objs), "faces:", sum(len(o.data.polygons) for o in objs))
    objs = lightmap_uv.chart(objs)
    atlas = lightmap_uv.Atlas(objs, log)
    if NOBAKE:
        atlas.pack(SIZE)
    if not NOBAKE:
        allm = [o for o in bpy.data.objects if o.type == "MESH" and o.name.startswith("ld_")]
        bake_attributes(allm, meta)
        lamps = lightbake.lamps(layout["markers"], LIGHT_SCALE)
        sky = lightbake.night_sky((0.0, 0.0, 0.0), (0.0, 0.0, 0.0), 0.0)
        scene = lightbake.Scene(atlas, [o for o in allm if o not in objs], lamps, sky, THREADS, log)
        scene.bounce(SMALL, (6, 8, 16) if QUICK else (24, 32, 96))
        bake_grid(scene)
        if GRID_ONLY:
            return
        raw = scene.bake(SIZE, 4 if QUICK else 12)
        rgb = lightbake.clean(raw)
        log("denoised")
        enc = np.sqrt(np.clip(rgb / LM_MAX, 0, 1))
        from PIL import Image
        out = (enc[::-1] * 255 + 0.5).astype(np.uint8)  # Blender pixels start bottom-left
        Image.fromarray(out, "RGB").save(os.path.join(OUT_DIR, "lightmap.png"), optimize=True)
        log("lightmap written, mean light %.3f, p99 %.3f" % (float(rgb.mean()), float(np.percentile(rgb, 99))))
        atlas.drop(scene.buried & atlas.dark(raw[..., :3].max(-1), 1e-5))
    export(os.path.join(OUT_DIR, "laundry.gltf"))
    log("exported")
    # Re-cut the 12 chunks into small cells so the phone can cull them.
    sys.path.insert(0, os.path.join(HERE, "..", "chinatown"))
    import split_cells
    split_cells.split(os.path.join(OUT_DIR, "laundry.gltf"))
    log("split into cells")


if __name__ == "__main__":
    main()
