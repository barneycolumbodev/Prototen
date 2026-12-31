"""Bones as sticks, in a second: is there weight in it? Side view over front.

    python sketch.py out.png Gallop[:from-to] [columns] [frames]
"""
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE), str(HERE.parents[1] / "_lib")]
import json
import tempfile

import bpy
import motion
from mathutils import Vector as V
from PIL import Image, ImageDraw

CACHE = Path(tempfile.gettempdir()) / f"hk50_joints_{int((HERE / 'anatomy.py').stat().st_mtime)}.json"


def joints():
    if CACHE.exists():
        return {k: (V(a), b) for k, (a, b) in json.loads(CACHE.read_text()).items()}
    import anatomy
    import forge

    bpy.ops.wm.read_factory_settings(use_empty=True)
    forge.begin(False)
    anatomy.body()
    CACHE.write_text(json.dumps({k: (list(a), b) for k, (a, b) in forge.joints.items()}))
    return dict(forge.joints)


THICK = {"Thorax": 26, "Lumbar": 20, "Pelvis": 18, "Mantle": 14, "Biceps": 15, "Forearm": 13, "Thigh": 14, "Shin": 10, "Spring": 9, "Cervical": 14, "Scanner": 16, "Claw": 11}


def world(rest, p):
    return motion.solve(rest, p, True)


def draw(d, G, P, rest, ox, oy, k, view):
    def at(v):
        return (ox + (-v.y if view == "side" else v.x) * k, oy - v.z * k)

    order = sorted(P, key=lambda n: (P[n].x if view == "side" else -P[n].y))
    for n in order:
        up = rest.parent[n]
        if not up or "Grip" in n:
            continue
        kind = up.split(".")[0]
        a, b = at(P[up]), at(P[n])
        shade = (70, 74, 82) if n.endswith(".R") else (190, 80, 50) if n.endswith(".L") else (120, 124, 130)
        w = THICK.get(kind, 4)
        d.line([a, b], fill=shade, width=max(2, int(w * k / 130)))
    head = P["Scanner"]
    nose = head + G["Scanner"] @ V((0, -0.24, 0.02))
    d.line([at(head), at(nose)], fill=(230, 40, 30), width=int(16 * k / 130))
    for tag in (".L", ".R"):
        w = P["Claw" + tag]
        d.line([at(w), at(w + G["Claw" + tag] @ V((0, 0, -0.22)))], fill=(240, 160, 90) if tag == ".L" else (150, 150, 160), width=int(12 * k / 130))


def rows(out, names, n=10):
    """One clip a row, seen from its side."""
    import clips

    rest = motion.Rest(joints())
    w, h, k = 196, 232, 62
    im = Image.new("RGB", (n * w, len(names) * h), (232, 234, 236))
    d = ImageDraw.Draw(im)
    for j, name in enumerate(names):
        clip = clips.LIBRARY[name]
        for i in range(n):
            s = i / (n if clip.loop else n - 1)
            G, P = world(rest, clip.pose(s))
            x, y = i * w, (j + 1) * h - 16
            d.line([(x, y), (x + w, y)], fill=(150, 150, 150))
            draw(d, G, P, rest, x + w * 0.5, y, k, "side")
            d.text((x + 4, y - h + 20), f"{name if i == 0 else ''} {s * clip.length:.2f}", fill=(0, 0, 0))
    im.save(out)


def main():
    import clips

    if "," in sys.argv[2]:
        rows(sys.argv[1], sys.argv[2].split(","))
        return

    out, spec = sys.argv[1], sys.argv[2]
    cols = int(sys.argv[3]) if len(sys.argv) > 3 else 8
    n = int(sys.argv[4]) if len(sys.argv) > 4 else 16
    name, _, span = spec.partition(":")
    a, b = map(float, span.split("-")) if span else (0, 1)
    rest = motion.Rest(joints())
    clip = clips.LIBRARY[name]
    w, h, k = 250, 330, 82
    views = ("side", "front")
    im = Image.new("RGB", (cols * w, ((n + cols - 1) // cols) * h * 2), (232, 234, 236))
    d = ImageDraw.Draw(im)
    for i in range(n):
        s = a + (b - a) * i / (n if clip.loop else n - 1)
        G, P = world(rest, clip.pose(s))
        x, y = (i % cols) * w, (i // cols) * h * 2
        for j, view in enumerate(views):
            oy = y + h * j + h - 26
            d.line([(x, oy), (x + w, oy)], fill=(150, 150, 150))
            draw(d, G, P, rest, x + w * (0.55 if view == "side" else 0.5), oy, k, view)
        d.text((x + 4, y + 4), f"{s * clip.length:.2f}s", fill=(0, 0, 0))
    im.save(out)


if __name__ == "__main__":
    main()
