"""One command line for all three machines: look at the master, look at the
game mesh, bake, look at what was exported. Each machine's build.py calls it."""

import argparse
import sys
import time
from pathlib import Path

import bpy

import shop
import studio

clock = time.monotonic()


def log(*a):
    print(round(time.monotonic() - clock, 1), *a, flush=True)


def scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.world = bpy.data.worlds.new("Studio")
    bpy.context.preferences.filepaths.save_version = 0
    return sc


def generate(sc, title, body, look, high, scale=1.0):
    shop.start(high, scale)
    body()
    obs = shop.f.assemble(title + ("  |  Master" if high else "  |  Game mesh"), sc, look)
    return obs, dict(shop.f.joints)


def triangles(obs):
    return sum(len(p.vertices) - 2 for o in obs for p in o.data.polygons)


def shoot(sc, views, out, size, samples, mood="shop", table=None):
    studio.light(sc, mood)
    for view in views:
        studio.aim(sc, *(table or studio.VIEWS)[view], size, samples)
        sc.render.filepath = str(Path(out) / (view + ".png"))
        bpy.ops.render.render(write_still=True)
        log(view)


def options(doc, here):
    ap = argparse.ArgumentParser(description=doc)
    ap.add_argument("--out", type=Path, default=here / "previews")
    ap.add_argument("--view", nargs="+", default=[], help="Names from studio.VIEWS")
    ap.add_argument("--low", action="store_true", help="Look at the game mesh, unbaked")
    ap.add_argument("--only", nargs="+", default=[], help="Just these parts of the body")
    ap.add_argument("--mood", default="shop")
    ap.add_argument("--size", type=int, default=1000)
    ap.add_argument("--samples", type=int, default=10)
    ap.add_argument("--bake", type=int, default=0, metavar="PIXELS")
    ap.add_argument("--maps", type=Path, help="Where the raw bake is kept, outside the repository")
    ap.add_argument("--finish", action="store_true", help="Grade the kept bake again and export; no baking")
    ap.add_argument("--weapons", nargs="*", default=None, help="Bake the weapons too, or only the ones named")
    ap.add_argument("--bare", action="store_true")
    ap.add_argument("--resim", action="store_true")
    ap.add_argument("--load", type=Path, help="Inspect an exported GLB with --view")
    return ap.parse_args(sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else sys.argv[1:])
