"""Red Teak (紅柚木): the triad's illegal logging and tin-mining camp (map 3).

Owner brief (2026-12-01): "an illegal mining / logging site run by the triads in
some place in like Vietnam or Thailand ... that funky, edgy, criminal look ...
mixed with the naturalistic beauty of the region ... blood on rice paddies ...
cultivate artificially a sense of scale with the background and skybox ... very
important that this one is during the day ... a central camp structure with a
cabin ... you can enter and exit ... a campfire, food ... spawn points all over
the place, a lot of them in the woods, out of sight ... a navigable section of
the woods ... use trees as cover ... poke, disengage, run in, drop kick, throw,
shoot, disengage, come back, hunt another pack."

Run (Blender 5.2 / bpy):
    tools/blender.sh raw_assets/levels/jungle/build.py
    tools/blender.sh raw_assets/levels/jungle/bake.py --size 2048 --samples 16

Writes raw_assets/levels/jungle/_build/jungle.blend (for the bake),
assets/levels/jungle/layout.json (colliders, the ground heightmap, spawns,
lights, sounds, cameras) and a plan render, _build/plan.png.

The camp sits on a shelf on a hillside (Blender axes: +X east, +Y north, +Z up;
Godot: x, z, -y). Jungle climbs away to the north and west; the logging road
comes in from the east; the paddies step down to the south to a drop, and
below it a valley of rice terraces, a river and limestone karst towers in the
haze runs off for kilometres.

  y=44 ┌──────────── jungle (rising) ── spawns in the trees ──────────────┐
       │ jungle      ┌─longhouse─┐  water   ·  log stacks    sawmill      │
       │ (west)      │ verandah  │  tank       ·          truck ─ road ──── east
  y=0  │  generator  └───────────┘ cook tarp · log yard                    │
       │   ╲ mine pit   campfire                                          │
       │    ╲ pond ╱   ~~~ paddy terrace 1 ~~~~~~ field hut              │
  y=-40└─────────────── terraces 2, 3, the flooded strip ── drop ─────────┘
       x=-46                                                       x=48
"""
import json
import math
import os
import sys

import bpy
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "..", "_lib"))
sys.path.insert(0, HERE)
import clearing  # noqa: E402
from jkit import JKit, Noise2, sample, smoothstep  # noqa: E402

ROOT = os.path.normpath(os.path.join(HERE, "..", "..", ".."))
MATS = os.path.join(ROOT, "assets", "env", "jungle", "materials.json")
OUT_DIR = os.path.join(ROOT, "assets", "levels", "jungle")
BUILD_DIR = os.path.join(HERE, "_build")

# Sun: late morning, from the east-south-east, high (compass 110°, 50° up).
SUN_AZ, SUN_EL = 110.0, 50.0
TO_SUN = np.array([math.sin(math.radians(SUN_AZ)) * math.cos(math.radians(SUN_EL)),
                   math.cos(math.radians(SUN_AZ)) * math.cos(math.radians(SUN_EL)),
                   math.sin(math.radians(SUN_EL))])

# Play area (inside the clip walls) and the heightmap collider (1 m grid).
PLAY = (-46.0, -40.0, 48.0, 44.0)
HM_HALF = 60
RELIEF = clearing.relief(HM_HALF)

k = JKit(MATS, (-60, -60, 60, 60), chunks=(5, 5))
RNG = np.random.default_rng(1207)
N_LO = Noise2(11, 18.0, 3)
N_HI = Noise2(12, 4.0, 2)
N_PATCH = Noise2(13, 9.0, 3)


def rnd(a, b):
    return float(RNG.uniform(a, b))


# ====================================================================== ground

def terrace_coord(x, y):
    """Paddy coordinate: y bent along the contour, so the terraces curve."""
    return y + 2.4 * np.sin(np.asarray(x) / 11.0) + 1.3 * np.sin(np.asarray(x) / 5.3 + 1.0)


# Terrace boundaries (in terrace_coord) and floor heights, top to bottom.
TERRACES = [(-15.0, -22.0, -0.55), (-22.0, -29.0, -1.15), (-29.0, -35.5, -1.75), (-35.5, -40.5, -2.3)]
PADDY_X = (-11.0, 44.0)
WATER_DEPTH = 0.16
PIT_C = np.array([-30.0, -22.0])
PIT_R = np.array([12.5, 9.5])
PIT_FLOOR = -3.8
POND_C = np.array([-33.0, -25.0])
RAMP = (np.array([-15.5, -11.0]), np.array([-25.0, -17.5]))  # top (z 0) -> floor
# Wide forest cut. The truck takes a narrower line inside the cut (clearing.ROAD).
ROAD = [(70.0, 6.0), (52.0, 4.5), (40.0, 3.0), (28.0, 1.0), (16.0, -1.5), (8.0, -4.0)]


def pit_rr(x, y):
    c, s = math.cos(0.5), math.sin(0.5)
    dx, dy = x - PIT_C[0], y - PIT_C[1]
    u = (dx * c + dy * s) / PIT_R[0]
    v = (-dx * s + dy * c) / PIT_R[1]
    return np.sqrt(u * u + v * v)


def masks(x, y):
    camp = 1 - smoothstep(0.8, 1.08, np.hypot((x - 2.0) / 26.0, (y - 3.0) / 18.0))
    yard = smoothstep(11.0, 15.0, x) * (1 - smoothstep(42.0, 47.0, x)) * smoothstep(-13.0, -9.0, y) * (1 - smoothstep(16.0, 20.0, y))
    road = 1 - smoothstep(2.6, 4.2, clearing.distance(x, y, ROAD))
    rr = pit_rr(x, y)
    pit = 1 - smoothstep(1.0, 1.18, rr)
    yt = terrace_coord(x, y)
    paddy = (1 - smoothstep(-15.5, -13.5, yt)) * smoothstep(PADDY_X[0] - 3, PADDY_X[0], x) * (1 - smoothstep(PADDY_X[1], PADDY_X[1] + 3, x))
    return dict(camp=camp, yard=yard, road=road, pit=pit, paddy=paddy, rr=rr, yt=yt)


def ramp_info(x, y):
    a, b = RAMP
    d = b - a
    L2 = float(d @ d)
    t = np.clip(((x - a[0]) * d[0] + (y - a[1]) * d[1]) / L2, -0.3, 1.2)
    off = np.hypot(x - (a[0] + t * d[0]), y - (a[1] + t * d[1]))
    return t, off


def H(x, y):
    """Ground height (Blender z) at x, y."""
    x = np.asarray(x, np.float64)
    y = np.asarray(y, np.float64)
    m = masks(x, y)
    # natural hillside: rising north and west, a fall to the east, folds of noise
    h = smoothstep(12.0, 46.0, y) * 4.6 + smoothstep(-24.0, -52.0, x) * smoothstep(-16.0, 4.0, y) * 3.6
    h += smoothstep(44.0, 72.0, y) * 16.0 + smoothstep(-46.0, -75.0, x) * 13.0
    h += smoothstep(48.0, 75.0, x) * (8.0 - 9.5 * (1 - smoothstep(2.0, 8.0, np.abs(y - 5.0))))
    h += N_LO(x, y) * 1.1 + N_HI(x, y) * 0.22
    # the shelf: camp and yard flattened, the road graded
    flat = np.maximum(m["camp"], m["yard"])
    h = h * (1 - flat) + (N_HI(x, y) * 0.06 + 0.02 * N_LO(x, y)) * flat
    h = h * (1 - m["road"]) + (np.minimum(h, 0.05) - 0.08) * m["road"] * (x < 50) + h * m["road"] * (x >= 50)
    h += sample(RELIEF, x, y)
    # paddies: terraces with dikes along their edges
    yt = m["yt"]
    inside = smoothstep(PADDY_X[0] - 4, PADDY_X[0] - 1, x) * (1 - smoothstep(PADDY_X[1] + 1, PADDY_X[1] + 4, x))
    hp = np.full(np.shape(h), np.nan)
    for top, bot, fz in TERRACES:
        sel = (yt <= top) & (yt > bot)
        hp = np.where(sel, fz, hp)
    hp = np.where(yt > TERRACES[0][0], h, hp)
    below = yt <= TERRACES[-1][1]
    drop = TERRACES[-1][2] - 2.2 * np.power(np.maximum(TERRACES[-1][1] - yt, 0) + 0.01, 1.25)
    drop = np.maximum(drop, -58.0 - 4.0 * smoothstep(-60.0, -150.0, y))
    # rice terraces step down the hillside below the drop
    q = drop / 1.6
    stepped = np.floor(q) * 1.6 + 1.6 * smoothstep(0.78, 1.0, q - np.floor(q))
    drop = np.where((drop > -55.0) & (drop < TERRACES[-1][2] - 0.8), stepped, drop)
    hp = np.where(below, drop, hp)
    # earth banks between terraces (sloped so the men can walk them) and dike crowns on top
    for i, (top, bot, fz) in enumerate(TERRACES):
        up = np.minimum(h, 0.0) if i == 0 else TERRACES[i - 1][2]
        d = yt - top  # >0 above this terrace's top edge
        bank = np.clip(1 - d / 1.4, 0, 1)
        z_bank = fz + (up - fz) * smoothstep(0.0, 1.0, np.clip((d + 0.2) / 1.2, 0, 1))
        hp = np.where((d > -0.2) & (d < 1.4), np.maximum(hp, z_bank), hp)
        crown = np.exp(-((d - 1.0) / 0.45) ** 2) * 0.28
        hp = hp + np.where(np.abs(d - 1.0) < 1.2, crown, 0.0)
    # cross-dikes splitting the terraces into fields
    for cx in (2.0, 15.0, 29.0):
        hp = hp + np.exp(-((x - cx - 1.5 * np.sin(y / 6.0)) / 0.45) ** 2) * 0.3 * (yt < -15.2)
    hp = hp + N_HI(x, y) * 0.03
    band = inside * (1 - smoothstep(-13.0, -11.0, yt))
    h = h * (1 - band) + np.where(np.isnan(hp), h, hp) * band
    # the whole hillside falls away to the valley south of the terraces
    h = np.where(below, np.minimum(h, drop + 0.6 * N_LO(x, y)), h)
    # mine pit: benched walls, a floor, a deeper pond, a haul ramp
    rr = m["rr"]
    wall = 1 - smoothstep(0.52, 1.0, rr)
    bench = 0.35 * np.exp(-((rr - 0.78) / 0.05) ** 2)
    hpit = h * (1 - wall) + (PIT_FLOOR + bench * 3.0) * wall
    pond = 1 - smoothstep(3.2, 5.6, np.hypot(x - POND_C[0], y - POND_C[1]))
    hpit = hpit - pond * 0.9
    h = np.where(rr < 1.2, hpit, h)
    # the haul ramp: a cut from camp level down to the floor, carved through the rim
    t, off = ramp_info(x, y)
    rz = 0.0 + (PIT_FLOOR - 0.0) * np.clip(t, 0, 1)
    rmask = (1 - smoothstep(1.7, 2.9, off)) * smoothstep(-0.3, -0.1, t) * (1 - smoothstep(1.0, 1.15, t))
    h = h * (1 - rmask) + np.minimum(rz, h) * rmask
    # spoil heaps west of the pit
    for cx, cy, hh, r in ((-45.0, -17.0, 2.6, 5.0), (-43.0, -28.0, 2.0, 4.5), (-37.0, -36.0, 1.6, 4.0)):
        h = h + hh * np.exp(-((x - cx) ** 2 + (y - cy) ** 2) / (r * r))
    return h


def water_level(i):
    return TERRACES[i][2] + WATER_DEPTH


def splat(x, y, z):
    """Blend weights (laterite, grass, litter); mud is the rest."""
    m = masks(x, y)
    pn = N_PATCH(x, y)
    hi = N_HI(x * 1.7, y * 1.7)
    jungle = 1 - np.maximum.reduce([m["camp"], m["yard"], m["road"], m["pit"], m["paddy"]])
    lat = np.clip(m["camp"] * (0.8 + 0.3 * pn) + m["yard"] * 0.55 + m["pit"] * 0.35, 0, 1)
    grass = np.clip(m["paddy"] * 0.85 + (m["camp"] * (1 - m["camp"]) * 2.4) * (0.5 + pn) + jungle * smoothstep(0.2, 0.7, pn) * 0.35, 0, 1)
    litter = np.clip(jungle * (0.9 - 0.4 * smoothstep(0.2, 0.7, pn)), 0, 1)
    mud = np.clip(m["road"] * 1.2 + m["yard"] * (0.35 + 0.4 * hi) + m["pit"] * 0.8 + m["camp"] * smoothstep(0.35, 0.8, -pn) * 0.7, 0, 1.5)
    # Broken turf with pockets of wind-blown litter. Walking strips show
    # compacted clay, and the two damp furrows expose dark soil.
    foot, wheels, lane = clearing.traffic(x, y)
    bed = clearing.verge(x, y)
    use = np.maximum(foot, wheels)
    patch = np.clip(.32 + pn + .65 * hi + bed * .88, 0, 1)
    flat = np.maximum(m["camp"], m["yard"]) * (1 - m["paddy"])
    edge = flat * (1 - use)
    grass += edge * np.maximum(patch, bed) * 1.35
    litter += edge * (.26 + .65 * bed + .48 * (1 - patch))
    lat *= 1 - .8 * edge
    lat += foot * 1.4 + .68 * wheels
    mud += wheels * (1.1 - smoothstep(.16, .82, abs(lane - 1)))
    # under paddy water: mud; dike crowns: grass
    yt = m["yt"]
    for i, (top, bot, fz) in enumerate(TERRACES):
        wet = (z < water_level(i) + 0.03) & (yt <= top) & (yt > bot)
        mud = np.where(wet & (m["paddy"] > 0.5), 1.6, mud)
        grass = np.where(wet & (m["paddy"] > 0.5), 0.1, grass)
    # the pit floor and pond rim are wet mud, its walls raw laterite
    lat = np.where(m["pit"] > 0.5, 0.7 * (1 - smoothstep(-3.4, -2.0, -np.abs(z))) + 0.2, lat)
    # the terraced hillside below the drop: rice green
    south = smoothstep(-41.0, -43.5, yt)
    grass = grass * (1 - south) + south * 1.2
    litter = litter * (1 - south)
    tot = lat + grass + litter + mud + 1e-4
    return np.stack([lat / tot, grass / tot, litter / tot], -1)


def build_ground():
    xs = np.concatenate([np.arange(-150, -60, 6.0), np.arange(-60, 60, 1.0), np.arange(60, 150.1, 6.0)])
    ys = np.concatenate([np.arange(-150, -60, 6.0), np.arange(-60, 60, 1.0), np.arange(60, 150.1, 6.0)])
    X, Y = np.meshgrid(xs, ys)
    Z = H(X, Y)
    nx, ny = len(xs), len(ys)
    V = np.stack([X, Y, Z], -1).reshape(-1, 3)
    W = splat(X, Y, Z).reshape(-1, 3).astype(np.float32)
    faces, uvs = [], []
    for j in range(ny - 1):
        for i in range(nx - 1):
            a = j * nx + i
            f = [a, a + 1, a + 1 + nx, a + nx]
            faces.append(f)
            uvs.append(V[f, :2].copy())
    k.kind = "terrain"
    k.raw(V, faces, uvs, "laterite", vtint=W, smooth=True)
    k.kind = "main"
    # the heightmap collider: Godot rows by z (= -Blender y), columns by x
    g = np.arange(-HM_HALF, HM_HALF + 1, 1.0)
    GX, GZ = np.meshgrid(g, g)
    HG = H(GX, -GZ)
    return {"origin": [-HM_HALF, -HM_HALF], "step": 1.0, "w": len(g), "d": len(g),
            "data": [round(float(v), 3) for v in HG.ravel()]}


def build_water():
    """Paddy water: one strip per terrace following its curved edges; and the mine pond."""
    k.kind = "water"
    xs = np.arange(PADDY_X[0] - 1.0, PADDY_X[1] + 1.01, 1.0)
    for i, (top, bot, fz) in enumerate(TERRACES):
        wz = water_level(i)
        # top edge: under the bank above; bottom edge: under the next dike's crown
        bend = 2.4 * np.sin(xs / 11.0) + 1.3 * np.sin(xs / 5.3 + 1.0)
        y_top = top + 0.4 - bend
        y_bot = bot + (1.0 if i < len(TERRACES) - 1 else 0.15) - bend
        verts, faces, uvs = [], [], []
        for c, x in enumerate(xs):
            verts += [(x, y_bot[c], wz), (x, y_top[c], wz)]
        for c in range(len(xs) - 1):
            a = c * 2
            f = [a, a + 2, a + 3, a + 1]
            faces.append(f)
            uvs.append(np.array([verts[j][:2] for j in f]) / 4.0)
        k.raw(np.array(verts), faces, uvs, "wetmud", tint=(0.5, 0.5, 0.5), smooth=False)
    # the pond at the bottom of the pit
    n = 24
    ring = [(POND_C[0] + math.cos(a) * 5.4, POND_C[1] + math.sin(a) * 5.0, PIT_FLOOR - 0.25) for a in np.linspace(0, 2 * math.pi, n, endpoint=False)]
    verts = [(POND_C[0], POND_C[1], PIT_FLOOR - 0.25)] + ring
    faces = [[0, 1 + i, 1 + (i + 1) % n] for i in range(n)]
    uvs = [np.array([verts[j][:2] for j in f]) / 4.0 for f in faces]
    k.raw(np.array(verts), faces, uvs, "redmud", tint=(0.5, 0.5, 0.5), smooth=False)
    k.kind = "main"


# ====================================================================== layout helpers

def gz(x, y):
    return float(H(x, y))


def clip_wall(a, b, h=6.0, base=None):
    """An invisible wall from a to b (stops people, not bullets)."""
    a = np.asarray(a, np.float64)
    b = np.asarray(b, np.float64)
    c = (a + b) / 2
    L = float(np.linalg.norm(b - a))
    yaw = math.degrees(math.atan2(b[1] - a[1], b[0] - a[0]))
    z0 = min(gz(*a), gz(*b), gz(*c)) - 1.0 if base is None else base
    k.colliders.append({"c": [round(float(c[0]), 3), round(float(c[1]), 3), round(z0 + h / 2, 3)],
                        "s": [round(L + 0.6, 3), 0.6, h], "yaw": round(yaw, 2), "surface": "earth", "clip": True})


def cyl_col(p0, p1, r, surface="wood"):
    """A cylinder collider from p0 to p1 (trunks, logs, posts)."""
    p0 = np.asarray(p0, np.float64)
    p1 = np.asarray(p1, np.float64)
    d = p1 - p0
    L = float(np.linalg.norm(d))
    c = (p0 + p1) / 2
    # Godot cylinders stand on Y (= Blender Z): tilt to the axis by yaw then pitch
    horiz = math.hypot(d[0], d[1])
    yaw = math.degrees(math.atan2(d[1], d[0])) - 90.0
    tilt = math.degrees(math.atan2(horiz, d[2]))
    k.colliders.append({"c": [round(float(v), 3) for v in c], "s": [round(2 * r, 3), round(2 * r, 3), round(L, 3)],
                        "yaw": round(yaw, 2), "rx": round(-tilt, 2), "surface": surface, "shape": "cyl"})


def light(pos, color, energy, radius=0.05, kind="POINT", dyn=False, rng=8.0, direction=None, spot=None):
    d = dict(color=[round(c, 3) for c in color], energy=energy, radius=radius, type=kind, dyn=dyn, range=rng)
    if direction is not None:
        d["dir"] = [round(float(v), 3) for v in direction]
    if spot:
        d["spot"] = spot
    k.marker("light", pos, **d)


def main():
    os.makedirs(BUILD_DIR, exist_ok=True)
    os.makedirs(OUT_DIR, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    hm = build_ground()
    print("ground", k.stats(), flush=True)
    build_water()
    import props
    import flora
    import vista
    ctx = dict(k=k, H=H, gz=gz, rnd=rnd, RNG=RNG, cyl_col=cyl_col, light=light, masks=masks,
               terrace_coord=terrace_coord, TERRACES=TERRACES, PADDY_X=PADDY_X, PIT_C=PIT_C, PIT_FLOOR=PIT_FLOOR,
               POND_C=POND_C, water_level=water_level, pit_rr=pit_rr, PLAY=PLAY)
    props.build(ctx)
    print("props", k.stats(), flush=True)
    flora.build(ctx)
    print("flora", k.stats(), flush=True)
    ground = np.array(hm["data"]).reshape(hm["d"], hm["w"])[::-1]
    clearing.dress(ctx, ground)
    print("clearing", k.stats(), flush=True)
    vista.build(ctx)
    print("vista", k.stats(), flush=True)
    bounds()
    markers()
    objs = k.build_objects("jg", ground)
    tris = {}
    for key, ob in objs.items():
        kind = key.rsplit("_", 1)[1]
        tris[kind] = tris.get(kind, 0) + sum(len(p.vertices) - 2 for p in ob.data.polygons)
    print("objects", len(objs), "tris by kind", tris, flush=True)
    layout = {"colliders": k.colliders, "markers": k.markers, "heightmap": hm,
              "sun": {"dir": [round(float(v), 4) for v in TO_SUN], "az": SUN_AZ, "el": SUN_EL},
              "water": [{"z": round(water_level(i), 3)} for i in range(len(TERRACES))] + [{"z": PIT_FLOOR - 0.25}],
              "play": list(PLAY)}
    with open(os.path.join(OUT_DIR, "layout.json"), "w") as f:
        json.dump(layout, f, separators=(",", ":"))
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(BUILD_DIR, "jungle.blend"))
    plan()
    print("done", k.stats())


def bounds():
    """Clip walls round the play area: dense jungle, the drop past the paddies, the road east."""
    x0, y0, x1, y1 = PLAY
    pts = [(x0, y1), (x1, y1), (x1, -14.0), (x1 - 2, -24.0), (x1 - 4, y0 + 2)]
    # south edge: follow the last terrace's outer dike
    xs = np.arange(x1 - 6, PADDY_X[0] - 2, -4.0)
    for x in xs:
        yb = TERRACES[-1][1] + 0.6 - 2.4 * math.sin(x / 11.0) - 1.3 * math.sin(x / 5.3 + 1.0)
        pts.append((x, yb))
    pts += [(PADDY_X[0] - 4, -38.0), (-22.0, -36.5), (-34.0, -40.0), (x0, -38.0), (x0, y1)]
    for a, b in zip(pts[:-1], pts[1:]):
        clip_wall(a, b, h=8.0)


def markers():
    # where the operative starts: on the longhouse verandah, looking south over the camp and the drop
    k.marker("player_start", (-6.0, 4.2, 0.85), yaw=180.0)
    spawns = [
        # north jungle, behind the trees
        (-30, 38), (-18, 41), (-6, 40), (6, 42), (18, 40), (30, 39), (40, 34), (-38, 30), (-24, 28), (12, 31), (34, 27),
        # west jungle
        (-42, 18), (-42, 6), (-40, -6), (-36, 12),
        # the mine's far side and the spoil heaps
        (-42, -24), (-30, -34),
        # east: the road out, behind the log stacks and the mill
        (46, 6), (44, 16), (40, -10),
        # the paddies' far ends (a trail up from the valley)
        (42, -30), (-8, -38),
    ]
    for x, y in spawns:
        k.marker("spawn", (x, y, gz(x, y) + 0.1))
    # capture cameras (fixed views for screenshots)
    cams = {
        "cam_start": ((-6.0, 4.2, 2.5), (-2.0, -30.0, -2.0)),
        "cam_camp": ((14.0, -12.0, 2.2), (-6.0, 8.0, 2.0)),
        "cam_paddies": ((20.0, -33.0, 0.2), (-2.0, -6.0, 1.0)),
        "cam_vista": ((6.0, -16.5, 1.4), (10.0, -200.0, -40.0)),
        "cam_jungle": ((-14.0, 34.0, 4.8), (-26.0, 18.0, 3.0)),
        "cam_woods": ((8.0, 28.0, 3.6), (-8.0, 36.0, 4.5)),
        "cam_mine": ((-16.0, -10.0, 2.6), (-32.0, -25.0, -3.5)),
        "cam_logyard": ((10.0, 12.0, 2.0), (34.0, 4.0, 2.0)),
        "cam_cabin": ((-11.5, 7.5, 2.4), (0.0, 9.0, 1.6)),
        "cam_aerial": ((40.0, -60.0, 38.0), (-4.0, 6.0, 0.0)),
    }
    for name, (p, t) in cams.items():
        k.marker("camera", p, name=name, target=list(t))
    # ambient sound
    for snd, p, vol in (("jungle_birds", (-20, 34, 6), -8.0), ("jungle_birds", (24, 36, 7), -10.0),
                        ("generator", (-14.0, -1.0, 0.8), -7.0), ("campfire", (1.0, -7.0, 0.5), -6.0),
                        ("radio_vn", (-9.0, 9.0, 1.8), -12.0), ("frogs", (16, -30, 0), -9.0), ("frogs", (-2, -26, 0), -11.0),
                        ("pump", (-28.0, -14.5, -1.0), -9.0)):
        k.marker("audio", p, sound=snd, volume=vol)


def plan():
    """Top-down plan render of the play area (layer mean colours, colliders, spawns)."""
    from PIL import Image, ImageDraw
    meta = json.load(open(MATS))
    by_index = {v["index"]: v for v in meta["layers"].values()}
    S = 1400
    x0, y0, x1, y1 = -62, -62, 62, 62
    sc = S / (x1 - x0)
    img = Image.new("RGB", (S, S), (20, 24, 20))
    d = ImageDraw.Draw(img, "RGBA")
    V = np.concatenate(k.V)
    VT = np.concatenate(k.VT)
    order = []
    for verts, uv, attrs in k.F:
        kind = attrs[8]
        if kind == "far":
            continue
        p = V[verts]
        order.append((p[:, 2].max() + (0.5 if kind in ("foliage",) else 0), verts, attrs))
    order.sort(key=lambda t: t[0])
    lay = [by_index[i] for i in range(len(by_index))]
    for _, verts, attrs in order:
        p = V[verts]
        kind = attrs[8]
        if kind == "terrain":
            w = VT[verts].mean(0)
            ws = [w[0], w[1], w[2], max(0, 1 - w.sum())]
            names = ["laterite", "grass", "litter", "mud"]
            c = sum(np.array(meta["layers"][n]["mean_linear"]) ** (1 / 2.2) * wi for n, wi in zip(names, ws))
            shade = 0.75 + 0.25 * np.clip((p[:, 2].mean() + 4) / 10, 0, 1)
            col = tuple(int(v) for v in np.clip(c * shade * 255, 0, 255)) + (255,)
        elif kind == "water":
            col = (96, 120, 130, 210)
        else:
            L = lay[attrs[0]]
            c = np.array(L["mean_linear"]) ** (1 / 2.2) * np.asarray(attrs[1]) * 2
            a = 170 if kind in ("foliage", "grass") else 255
            col = tuple(int(v) for v in np.clip(c * 255, 0, 255)) + (a,)
        pts = [((q[0] - x0) * sc, (y1 - q[1]) * sc) for q in p]
        d.polygon(pts, fill=col)
    for c in k.colliders:
        if c.get("clip"):
            cx, cy = c["c"][0], c["c"][1]
            L = c["s"][0] / 2
            a = math.radians(c["yaw"])
            d.line([((cx - math.cos(a) * L - x0) * sc, (y1 - cy + math.sin(a) * L) * sc),
                    ((cx + math.cos(a) * L - x0) * sc, (y1 - cy - math.sin(a) * L) * sc)], fill=(255, 60, 200, 255), width=3)
    for m in k.markers:
        x, y = m["p"][0], m["p"][1]
        px, py = (x - x0) * sc, (y1 - y) * sc
        if m["kind"] == "spawn":
            d.ellipse([px - 7, py - 7, px + 7, py + 7], outline=(255, 40, 40, 255), width=3)
        elif m["kind"] == "player_start":
            d.ellipse([px - 9, py - 9, px + 9, py + 9], fill=(60, 160, 255, 255))
    for gx in range(-60, 61, 10):
        d.line([((gx - x0) * sc, 0), ((gx - x0) * sc, S)], fill=(255, 255, 255, 30))
        d.line([(0, (y1 - gx) * sc), (S, (y1 - gx) * sc)], fill=(255, 255, 255, 30))
    img.save(os.path.join(BUILD_DIR, "plan.png"))


if __name__ == "__main__":
    main()
