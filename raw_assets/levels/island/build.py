"""Deep Water (深水): a private island off Hainan (map 4, owner 2026-12-24).

Owner brief: "a small private island used by the triads or by international crime
syndicates ... it's like a party island ... draw some inspiration from [Little St.
James] ... more navigatable interiors ... use surfaces and areas to deliver stealth,
like being able to lose your enemies and go inside and then kick the door open as
they're gathered outside the door looking for you ... shooting through windows,
walls ... enemies can spawn in from either a speedboat docked on the island, a trap
door on the other side ... don't have anyone spawn inside the house."

Blender models the parts (bkit.py: arch, furniture, garden_, machines) and Cycles lights them:
    tools/blender.sh raw_assets/levels/island/build.py    geometry, layout.json, _build/soup.pkl
    tools/blender.sh raw_assets/levels/island/bake.py     lightmaps, leaf light, island.gltf
    tools/blender.sh raw_assets/levels/island/cyc.py cam_house ...    preview shots into _build/
"""
import json
import math
import os
import pickle
import sys
import time

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import ikit  # noqa: E402
import plan  # noqa: E402
from plan import H, HM, SUN_AZ, SUN_EL, TO_SUN, coast, covered, gz, splat  # noqa: E402

ROOT = os.path.normpath(os.path.join(HERE, "..", "..", ".."))
MATS = os.path.join(ROOT, "assets", "env", "island", "materials.json")
OUT = os.path.join(ROOT, "assets", "levels", "island")
BUILD = os.path.join(HERE, "_build")


class Ctx:
    def __init__(self):
        self.k = ikit.Kit(MATS, (-70, -70, 70, 70))
        self.rng = np.random.default_rng(1224)
        self.trees, self.plants, self.boug = [], [], []
        self.ops = []  # every opening in a wall, for the mouldings

    def light(self, pos, color, energy, rng=7.0, dyn=True):
        self.k.marker("light", pos, color=[round(c, 3) for c in color], energy=energy, radius=0.06, type="POINT", dyn=dyn, range=rng)


def ground(k):
    """The mesh, 1 m squares, nothing under the floors or out at sea."""
    n = 2 * HM + 1
    xs = np.arange(-HM, HM + 1.0)
    X, Y = np.meshgrid(xs, xs)
    Z = H(X, Y)
    keep = np.zeros((n - 1, n - 1), bool)
    hi = np.maximum.reduce([Z[:-1, :-1], Z[1:, :-1], Z[:-1, 1:], Z[1:, 1:]])
    keep = hi > -0.35
    cov = covered(X, Y)
    keep &= ~(cov[:-1, :-1] & cov[1:, :-1] & cov[:-1, 1:] & cov[1:, 1:])
    W = splat(X, Y, Z).reshape(-1, 3).astype(np.float32)
    V = np.stack([X, Y, Z], -1).reshape(-1, 3)
    faces, uvs = [], []
    for j, i in zip(*np.nonzero(keep)):
        a = j * n + i
        f = [a, a + 1, a + 1 + n, a + n]
        faces.append(f)
        uvs.append(V[f, :2].copy())
    k.kind = "terrain"
    k.raw(V, faces, uvs, "sand", vtint=W, smooth=True)
    k.kind = "main"
    HG = H(X, -Y)  # rows by Godot z = -y
    return {"origin": [-HM, -HM], "step": 1.0, "w": n, "d": n, "data": [round(float(v), 3) for v in HG.ravel()]}, Z


def bounds(k):
    """People stop a few steps into the surf, and at the edge of the pier. Rounds don't."""
    a = np.radians(np.arange(0, 360, 6.0))
    r = coast(a) + 3.4
    pts = [(math.cos(t) * q, math.sin(t) * q) for t, q in zip(a, r)]
    # the pier sticks out: open the ring and go round it
    x0, x1 = -31.5, -28.5
    ring = [p for p in pts if not (p[1] > 45 and x0 - 1.5 < p[0] < -22.5)]
    i = max(range(len(ring)), key=lambda q: (ring[q][0] - ring[(q + 1) % len(ring)][0]) if ring[q][1] > 45 and ring[q][0] > -29 else -99)
    y = float(coast(math.atan2(52, -26))) * math.sin(math.atan2(52, -26))
    det = [(-24.6, y - 0.6), (-24.6, 57.8), (-23.9, 58.2), (-23.9, 61.7), (-36.5, 61.7), (-36.5, 58.1), (x0, 58.1), (x0, y - 2.0)]
    ring = ring[:i + 1] + det + ring[i + 1:]
    for p, q in zip(ring, ring[1:] + ring[:1]):
        p, q = np.array(p), np.array(q)
        L = float(np.linalg.norm(q - p))
        m = (p + q) / 2
        k.col((m[0], m[1], 3.0), (L + 0.5, 0.5, 14.0), "earth", math.degrees(math.atan2(q[1] - p[1], q[0] - p[0])), clip=True)
    return ring


def markers(k):
    # You come ashore on foot, wet, from the west beach: the House over you, the Pavilion off to the right.
    k.marker("player_start", (-26.6, 24.4, gz(-26.6, 24.4) + 0.1), yaw=-168.0)
    spawns = [
        # the speedboat and the pier
        (-26.85, 50.2, 0.6), (-26.4, 59.6, 0.98), (-34.6, 59.4, 0.98),
        # the trap door: three in the tunnel
        (36.0, 36.6, -0.3), (36.0, 37.9, -0.3), (36.0, 39.2, -0.3),
        # behind the boathouse and up the west shore
        (-50.4, 36.4, None), (-51.4, 20.4, None), (-54.8, 3.4, None),
        # off the sea, behind the cabanas
        (-17.8, 45.6, None), (6.8, 48.2, None), (21.6, 44.0, None),
        # the ledge under the Pavilion
        (-48.6, -41.4, None), (-36.6, -44.6, None),
        # the cove: the rubber boat, the rocks at either end
        (21.8, -42.0, None), (17.0, -43.6, None), (-21.6, -43.8, None), (30.8, -35.8, None),
        # the east shore, below the yard and the helipad
        (54.0, 13.0, None), (53.2, -4.0, None), (47.6, -22.6, None), (49.8, 26.4, None),
        # the yard: behind the containers and the generator
        (44.6, 21.5, plan.YARD_Z), (45.2, 11.0, plan.YARD_Z), (23.4, 26.9, plan.YARD_Z),
    ]
    for x, y, z in spawns:
        k.marker("spawn", (x, y, (gz(x, y) if z is None else z) + 0.08))
    # where men find cover: one sheet per level
    for x, y, z, r in ((0, 14.5, 4.0, 16.5), (0, -11.8, 3.0, 17.0), (-43, -25, 6.0, 11.0), (34.5, 15.5, 3.05, 12.5), (36, -13, 3.05, 9.0), (-25.5, 14.5, 3.6, 7.0),
                       (-27, -6, 4.2, 6.0), (0, 40, 1.7, 5.5), (15, 40, 1.7, 5.5), (-14, 40, 1.7, 5.5), (-43, 37, 1.15, 5.0), (0, -33, 1.2, 12.0), (0, 2, 7.8, 9.0), (-30, 52, 0.95, 9.0)):
        k.marker("cover", (x, y, z), half=r)
    cams = {
        "cam_start": ((-27.2, 27.6, 4.6), (-20.0, 6.0, 4.6)), "cam_pavilion": ((-27.6, -15.6, 7.3), (-43.5, -25.0, 8.6)),
        "cam_aerial": ((-74, -86, 46), (-4, 2, 0)), "cam_house": ((-29.6, 5.6, 5.6), (-10, 15, 5.6)), "cam_pool": ((-15.2, -17.8, 4.7), (4, 0, 5.4)),
        "cam_court": ((-5.2, 9.9, 5.6), (4.0, 20.0, 5.2)), "cam_great": ((-7.8, 0.9, 5.7), (6.5, 6.5, 5.0)), "cam_karaoke": ((-9.1, 0.8, 5.7), (-14.4, 6.2, 5.0)),
        "cam_watch": ((13.4, 21.6, 5.8), (9.0, 17.4, 5.2)), "cam_passage": ((-2.2, 27.9, 5.6), (-14.0, 27.8, 5.2)), "cam_study": ((9.2, 7.9, 5.8), (13.8, 11.8, 5.0)),
        "cam_bedroom": ((-8.0, 22.9, 5.7), (-2.4, 27.0, 5.0)), "cam_roof": ((13.6, -2.2, 9.7), (-10.0, 12.0, 8.4)), "cam_dock": ((-33.4, 59.0, 2.7), (-22.0, 40.0, 3.0)),
        "cam_cabana": ((-2.4, 34.4, 3.5), (6.0, 45.0, 3.0)), "cam_yard": ((24.0, 14.6, 4.8), (42.0, 18.0, 4.2)), "cam_hatch": ((33.2, 28.9, 4.9), (37.2, 36.0, 1.4)),
        "cam_heli": ((24.6, -20.4, 5.2), (38.0, -11.0, 4.2)), "cam_cove": ((24.6, -37.4, 3.0), (-8.0, -24.0, 3.6)), "cam_temple_in": ((-39.4, -21.0, 7.9), (-46.4, -27.4, 7.4)),
        "cam_cliff": ((-31.0, -46.6, 2.3), (-46.0, -30.0, 9.0)), "cam_boathouse": ((-39.2, 34.0, 2.9), (-46.4, 40.6, 2.0)),
    }
    for n, (p, t) in cams.items():
        k.marker("camera", p, name=n, target=list(t))
    for s, p, v in (("surf", (0, -46, 1), -7), ("surf", (-60, -10, 1), -8), ("surf", (6, 52, 1), -8), ("surf", (58, 4, 1), -8), ("party", (0, -16.4, 4.2), -11), ("party", (-11.8, 5.6, 5.8), -15),
                    ("generator", (41.2, 6.4, 4.2), -6), ("palms", (-28, 26, 9), -9), ("palms", (12, -24, 8), -9), ("palms", (22, 30, 9), -10), ("fountain", (0, 14.7, 4.6), -12),
                    ("hum", (13.6, 19.2, 5.2), -12), ("rigging", (-26.8, 53, 1.5), -9)):
        k.marker("audio", p, sound=s, volume=v)


def main():
    t0 = time.time()
    os.makedirs(BUILD, exist_ok=True)
    os.makedirs(OUT, exist_ok=True)
    c = Ctx()
    k = c.k
    hm, Z = ground(k)
    import flora
    import grounds
    import house
    import vista
    for m in (house, grounds, flora, vista):
        m.build(c)
        print("%-8s %5.1f s" % (m.__name__, time.time() - t0), k.stats(), flush=True)
    bounds(k)
    markers(k)
    s = ikit.Soup(k, Z)
    s.sift()
    print("settled: %d buried triangles gone, %d faces stepped back" % s.settle(), "%.1f s" % (time.time() - t0))
    by = {kn: int((s.kind == i).sum()) for i, kn in enumerate(s.kinds)}
    print("triangles", by, "total", s.n)
    d = s.unwrap(4096)
    print("lightmap: %d charts, %.1f texels a metre, %.1f s" % (s.charts, d, time.time() - t0))
    lp = os.path.join(OUT, "layout.json")
    if os.path.exists(lp):  # the doors keep their light until the next bake
        old = {tuple(m["p"]): m["lit"] for m in json.load(open(lp))["markers"] if m["kind"] == "door" and "lit" in m}
        for m in k.markers:
            if m["kind"] == "door" and tuple(m["p"]) in old:
                m["lit"] = old[tuple(m["p"])]
    lay = {"colliders": k.colliders, "markers": k.markers, "heightmap": hm, "sun": {"dir": [round(float(v), 4) for v in TO_SUN], "az": SUN_AZ, "el": SUN_EL},
           "water": [{"z": 0.0}], "play": [-62, -56, 62, 66]}
    json.dump(lay, open(lp, "w"), separators=(",", ":"))
    pickle.dump(s, open(os.path.join(BUILD, "soup.pkl"), "wb"), protocol=4)
    print("colliders", len(k.colliders), "doors", sum(m["kind"] == "door" for m in k.markers), "panes", sum(m["kind"] == "pane" for m in k.markers),
          "spawns", sum(m["kind"] == "spawn" for m in k.markers), "%.1f s" % (time.time() - t0))


if __name__ == "__main__":
    main()
