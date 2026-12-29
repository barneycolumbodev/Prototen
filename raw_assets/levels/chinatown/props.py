"""Props for the Chinatown docks map, built on envkit.Kit.

Every function takes the kit, a base position (x, y, z; z = floor height) and
a yaw in degrees (0 = the prop's front faces -Y, i.e. south), plus options.
Sizes are real-world. Props that block movement or bullets add colliders with
a ballistic surface (data/surfaces). Props that light the scene add `light`
markers, which the bake turns into Blender lights (and Godot may use for
character lighting).
"""
import math

import numpy as np

from envkit import rot_z, rot_x, rot_y
from fittings import RUBBER, wheel  # noqa: F401 (build.py's forklift too)

RNG = np.random.default_rng(1977)
LOOK = np.random.default_rng(1911)  # for what only decorates: RNG's order decides the layout
BRASSY = "paint_metal"


def frame(pos, yaw):
    R = rot_z(yaw)
    P = np.asarray(pos, np.float64)
    return R, (lambda local: P + R @ np.asarray(local, np.float64))


def rnd(a, b):
    return float(RNG.uniform(a, b))


def look(a, b):
    return float(LOOK.uniform(a, b))


def pick(seq):
    return seq[int(RNG.integers(0, len(seq)))]


# ------------------------------------------------------------------ lights

def light(k, pos, color, energy, radius=0.05, kind="POINT", dyn=False, spot=None, direction=None, rng=8.0):
    """energy: watts for the bake. dyn: also a runtime light for characters (Godot)."""
    d = dict(color=[round(c, 3) for c in color], energy=energy, radius=radius, type=kind, dyn=dyn, range=rng)
    if spot:
        d["spot"] = spot
    if direction is not None:
        d["dir"] = [round(float(x), 3) for x in direction]
    k.marker("light", pos, **d)


# ------------------------------------------------------------------ crates, boxes, barrels

def crate(k, pos, yaw=0.0, size=(1.0, 0.8, 0.7), label=True, col=True):
    R, w = frame(pos, yaw)
    sx, sy, sz = size
    c = w((0, 0, sz / 2))
    tint = (rnd(0.42, 0.55), rnd(0.4, 0.5), rnd(0.36, 0.45))
    k.box(c, (sx - 0.04, sy - 0.04, sz - 0.04), "planks", tint, yaw=yaw, uv_scale=2.0)
    # corner posts and rim battens
    for ix in (-1, 1):
        for iy in (-1, 1):
            k.box(w((ix * (sx / 2 - 0.035), iy * (sy / 2 - 0.035), sz / 2)), (0.07, 0.07, sz), "darkwood", (0.75, 0.68, 0.6), yaw=yaw, chamfer=0.008)
    for z in (0.04, sz - 0.04):
        for iy in (-1, 1):
            k.box(w((0, iy * (sy / 2 - 0.01), z)), (sx, 0.03, 0.07), "darkwood", (0.75, 0.68, 0.6), yaw=yaw)
        for ix in (-1, 1):
            k.box(w((ix * (sx / 2 - 0.01), 0, z)), (0.03, sy, 0.07), "darkwood", (0.75, 0.68, 0.6), yaw=yaw)
    if label:
        n = R @ np.array([0, -1.0, 0])
        x = R @ np.array([1.0, 0, 0])
        f = w((0, -sy / 2 - 0.003, sz / 2))
        hw, hh = min(0.3, sx * 0.3), min(0.2, sz * 0.3)
        z = np.array([0, 0, 1.0])
        k.quad(f - x * hw - z * hh, f + x * hw - z * hh, f + x * hw + z * hh, f - x * hw + z * hh, "props", rect="crate")
    if col:
        k.collider(c, size, yaw, "crate")


def fish_crate(k, pos, yaw=0.0, tint=None, full=True, col=True):
    """Stackable plastic fish crate 0.6 x 0.4 x 0.25 with handle slots."""
    R, w = frame(pos, yaw)
    tint = tint or pick([(0.1, 0.25, 0.55), (0.55, 0.12, 0.1), (0.6, 0.5, 0.1), (0.15, 0.4, 0.3)])
    sx, sy, sz, t = 0.6, 0.4, 0.25, 0.025
    k.box(w((0, 0, 0.012)), (sx, sy, 0.024), "plastic", tint, yaw=yaw)
    for iy in (-1, 1):
        k.box(w((0, iy * (sy / 2 - t / 2), sz / 2)), (sx, t, sz), "plastic", tint, yaw=yaw, chamfer=0.006)
    for ix in (-1, 1):
        k.box(w((ix * (sx / 2 - t / 2), 0, sz / 2)), (t, sy - 2 * t, sz), "plastic", tint, yaw=yaw, chamfer=0.006)
        k.box(w((ix * (sx / 2 + 0.001), 0, sz - 0.06)), (0.004, 0.16, 0.04), "plastic", (0.02, 0.02, 0.02), yaw=yaw)
    if full:
        with k.atlas("props", "ice"):
            k.box(w((0, 0, sz - 0.05)), (sx - 2 * t, sy - 2 * t, 0.02), "props", (0.5, 0.5, 0.5), yaw=yaw)
    if col:
        k.collider(w((0, 0, sz / 2)), (sx, sy, sz), yaw, "crate")


def crate_stack(k, pos, yaw=0.0, rows=3, cols=1, tint=None):
    R, w = frame(pos, yaw)
    for c in range(cols):
        for r in range(rows):
            p = w((c * 0.62 - (cols - 1) * 0.31 + rnd(-0.02, 0.02), rnd(-0.02, 0.02), r * 0.25))
            fish_crate(k, p, yaw + rnd(-4, 4), tint=tint, full=(r == rows - 1), col=False)
    k.collider(w((0, 0, rows * 0.125)), (cols * 0.62, 0.42, rows * 0.25), yaw, "crate")


def styro_box(k, pos, yaw=0.0, lid=True, col=True):
    R, w = frame(pos, yaw)
    sx, sy, sz = 0.62, 0.42, 0.3
    k.box(w((0, 0, sz / 2)), (sx, sy, sz), "plastic", (0.47, 0.47, 0.46), yaw=yaw, chamfer=0.015)
    n = R @ np.array([0, -1.0, 0])
    x = R @ np.array([1.0, 0, 0])
    f = w((0, -sy / 2 - 0.003, sz / 2))
    z = np.array([0, 0, 1.0])
    k.quad(f - x * 0.24 - z * 0.12, f + x * 0.24 - z * 0.12, f + x * 0.24 + z * 0.12, f - x * 0.24 + z * 0.12, "props", uv=(0.56, 0.31, 0.72, 0.45))
    if lid:
        k.box(w((0, 0, sz + 0.02)), (sx + 0.02, sy + 0.02, 0.04), "plastic", (0.48, 0.48, 0.47), yaw=yaw + rnd(-3, 3), chamfer=0.01)
    if col:
        k.collider(w((0, 0, sz / 2)), (sx, sy, sz), yaw, "cardboard")


def styro_stack(k, pos, yaw=0.0, n=3):
    for i in range(n):
        styro_box(k, (pos[0] + rnd(-0.03, 0.03), pos[1] + rnd(-0.03, 0.03), pos[2] + i * 0.34), yaw + rnd(-5, 5), lid=True, col=False)
    k.collider((pos[0], pos[1], pos[2] + n * 0.17), (0.64, 0.44, n * 0.34), yaw, "cardboard")


def pallet(k, pos, yaw=0.0):
    R, w = frame(pos, yaw)
    for i in range(5):
        k.box(w((-0.48 + i * 0.24, 0, 0.13)), (0.1, 1.2, 0.022), "planks", (0.55, 0.5, 0.42), yaw=yaw, uv_scale=2)
    for i in range(3):
        k.box(w((0, -0.55 + i * 0.55, 0.06)), (1.0, 0.1, 0.1), "planks", (0.5, 0.45, 0.38), yaw=yaw, uv_scale=2)


def barrel(k, pos, tint=None, rust=False, col=True):
    tint = tint or pick([(0.1, 0.2, 0.45), (0.5, 0.1, 0.08), (0.12, 0.3, 0.15), (0.45, 0.45, 0.45)])
    mat = "rust" if rust else "paint_metal"
    prof = [(0.28, 0.0), (0.29, 0.02), (0.29, 0.28), (0.3, 0.29), (0.29, 0.3), (0.29, 0.58), (0.3, 0.59), (0.29, 0.6), (0.29, 0.86), (0.28, 0.88), (0.26, 0.88)]
    k.lathe(np.asarray(pos), prof, mat, tint if not rust else None, sides=16)
    k.cyl((pos[0] + 0.12, pos[1], pos[2] + 0.87), (pos[0] + 0.12, pos[1], pos[2] + 0.9), 0.03, "galv", sides=8)
    if col:
        k.collider((pos[0], pos[1], pos[2] + 0.44), (0.58, 0.58, 0.88), 0, "sheet_metal")


def gas_cylinder(k, pos):
    tint = pick([(0.5, 0.45, 0.1), (0.2, 0.35, 0.6), (0.6, 0.15, 0.1)])
    p = np.asarray(pos, np.float64)
    k.turned(p, [(0.15, 0.0), (0.165, 0.02), (0.165, 0.07), (0.155, 0.08)], "paint_metal", tuple(c * 0.6 for c in tint), sides=16)
    k.lathe(p, [(0.155, 0.08), (0.16, 0.12), (0.16, 0.93), (0.145, 1.02), (0.095, 1.09), (0.04, 1.12)], "paint_metal", tint, sides=16, cap_bottom=False)
    k.cyl(p + (0, 0, 1.12), p + (0, 0, 1.17), 0.028, "galv", sides=8, caps=False)
    k.box(p + (0, 0, 1.2), (0.05, 0.05, 0.07), BRASSY, (0.55, 0.42, 0.2), chamfer=0.008)
    k.cyl(p + (0.02, 0, 1.2), p + (0.075, 0, 1.2), 0.016, BRASSY, (0.55, 0.42, 0.2), sides=8)
    k.cyl(p + (0, 0, 1.235), p + (0, 0, 1.28), 0.032, "paint_metal", (0.5, 0.06, 0.04), sides=8)
    k.box(p + (0, -0.161, 0.72), (0.12, 0.004, 0.14), "plastic", (0.6, 0.58, 0.5))


def bollard(k, pos):
    prof = [(0.22, 0.03), (0.2, 0.06), (0.15, 0.1), (0.13, 0.35), (0.16, 0.42), (0.19, 0.5), (0.2, 0.56), (0.17, 0.6), (0.0, 0.62)]
    k.lathe(np.asarray(pos), prof, "paint_metal", (0.17, 0.17, 0.17), sides=18, cap_bottom=False)
    k.box((pos[0], pos[1], pos[2] + 0.015), (0.5, 0.5, 0.03), "rust")
    for sx in (-1, 1):
        for sy in (-1, 1):
            k.cyl((pos[0] + sx * 0.2, pos[1] + sy * 0.2, pos[2] + 0.03), (pos[0] + sx * 0.2, pos[1] + sy * 0.2, pos[2] + 0.055), 0.025, "rust", sides=6)
    k.collider((pos[0], pos[1], pos[2] + 0.3), (0.4, 0.4, 0.6), 0, "steel_post")


def tyre(k, centre, R, r=0.38, tube=0.11, sides=14):
    pts = [np.asarray(centre) + R @ np.array([math.cos(a) * r, 0, math.sin(a) * r]) for a in np.linspace(0, 2 * math.pi, sides, endpoint=False)]
    k.tube(pts, tube, "plastic", RUBBER, sides=8, closed=True)


def rope(k, pts, r=0.02, tint=(0.5, 0.45, 0.35)):
    with k.atlas("props", "rope"):
        k.tube(pts, r, "props", tint, sides=5)


def catenary(p0, p1, sag, n=12):
    p0, p1 = np.asarray(p0, np.float64), np.asarray(p1, np.float64)
    out = []
    for i in range(n + 1):
        t = i / n
        p = p0 * (1 - t) + p1 * t
        p[2] -= sag * 4 * t * (1 - t)
        out.append(p)
    return out


def rope_coil(k, pos, r=0.35, turns=5):
    pts = []
    for i in range(turns * 14):
        a = i / 14 * 2 * math.pi
        rr = r - (i // 14) * 0.035
        pts.append((pos[0] + math.cos(a) * rr, pos[1] + math.sin(a) * rr, pos[2] + 0.03 + (i // 14) * 0.03))
    rope(k, pts, 0.028)


def net_pile(k, pos, size=1.2, tint=(0.3, 0.55, 0.45)):
    """Lumpy heap of netting with floats."""
    pts = []
    a = np.linspace(0, 2 * math.pi, 13)[:-1]
    prof = [(size * 0.5, 0.0), (size * 0.55, 0.08), (size * 0.45, 0.22), (size * 0.28, 0.36), (0.0, 0.42)]
    with k.atlas("props", "net"):
        k.lathe(np.asarray(pos), prof, "props", tint, sides=12, R=rot_z(rnd(0, 90)))
    for i in range(7):
        ang = rnd(0, 6.28)
        rr = rnd(0.1, size * 0.45)
        p = (pos[0] + math.cos(ang) * rr, pos[1] + math.sin(ang) * rr, pos[2] + 0.42 * (1 - rr / (size * 0.55)) + 0.04)
        k.lathe(np.asarray(p), [(0.0, -0.05), (0.06, -0.03), (0.06, 0.03), (0.0, 0.05)], "plastic", pick([(0.6, 0.35, 0.05), (0.6, 0.6, 0.6), (0.55, 0.1, 0.05)]), sides=8)
    k.collider((pos[0], pos[1], pos[2] + 0.2), (size, size, 0.4), 0, "sandbag")


# ------------------------------------------------------------------ lamps and lanterns

def lantern(k, pos, r=0.22, tint=(0.75, 0.08, 0.05), energy=18.0, tassel=True, dyn=False):
    """Red paper lantern hanging from `pos` (its top)."""
    h = r * 1.9
    cx, cy, cz = pos
    base = np.array((cx, cy, cz - 0.08 - h))
    prof = [(r * 0.55, 0.0)] + [(r * math.sin(math.pi * (0.12 + 0.76 * t)), h * t) for t in (0.05, 0.2, 0.38, 0.62, 0.8, 0.95)] + [(r * 0.55, h)]
    k.lathe(base, prof, "lantern", tint, sides=14, emit=2.6, cap_top=False, cap_bottom=False)
    gold = (0.55, 0.42, 0.18)
    with k.atlas("props", "gold_pad"):
        k.lathe(base + (0, 0, h - 0.005), [(r * 0.58, 0.0), (r * 0.58, 0.045)], "props", gold, sides=10, cap_bottom=False)
        k.lathe(base + (0, 0, -0.04), [(r * 0.58, 0.0), (r * 0.58, 0.045)], "props", gold, sides=10, cap_top=False)
    k.cyl(base + (0, 0, h + 0.04), (cx, cy, cz), 0.006, "galv", sides=3, caps=False)
    if tassel:
        k.cyl(base + (0, 0, -0.06 - r * 0.9), base + (0, 0, -0.04), 0.04, "lantern", tint, sides=6, emit=0.4, r1=0.02, caps=False)
    light(k, base + (0, 0, h * 0.5), (1.0, 0.32, 0.16), energy, radius=r * 0.8, dyn=dyn, rng=5.0)


def lantern_string(k, p0, p1, n=5, sag=0.6, r=0.2, tint=(0.75, 0.08, 0.05), energy=10.0):
    pts = catenary(p0, p1, sag, 16)
    k.tube(pts, 0.008, "galv", (0.2, 0.2, 0.2), sides=4)
    for i in range(n):
        t = (i + 1) / (n + 1)
        idx = t * 16
        a = pts[int(idx)]
        b = pts[min(int(idx) + 1, 16)]
        p = a + (b - a) * (idx - int(idx))
        lantern(k, p, r * rnd(0.9, 1.1), tint, energy=energy, tassel=True)


def street_lamp(k, pos, yaw=0.0, height=6.5, reach=1.6):
    """Hooked sodium street lamp, arm toward local -Y."""
    R, w = frame(pos, yaw)
    k.lathe(np.asarray(pos), [(0.16, 0), (0.15, 0.3), (0.1, 0.4), (0.08, 0.5)], "paint_metal", (0.16, 0.2, 0.18), sides=10)
    k.cyl(w((0, 0, 0.4)), w((0, 0, height)), 0.07, "paint_metal", (0.16, 0.2, 0.18), sides=10, r1=0.055)
    arm = [w((0, 0, height - 0.3)), w((0, -0.4, height + 0.05)), w((0, -reach * 0.7, height + 0.15)), w((0, -reach, height + 0.1))]
    k.tube(arm, 0.045, "paint_metal", (0.16, 0.2, 0.18), sides=8)
    head = w((0, -reach - 0.25, height))
    k.box(head + (0, 0, 0.06), (0.32, 0.6, 0.14), "paint_metal", (0.16, 0.2, 0.18), yaw=yaw, chamfer=0.03)
    k.box(head - (0, 0, 0.02), (0.26, 0.5, 0.03), "emissive", (1.0, 0.55, 0.2), yaw=yaw, emit=7.0)
    light(k, head - (0, 0, 0.25), (1.0, 0.62, 0.3), 260.0, radius=0.15, kind="SPOT", spot=120, direction=(0, 0, -1), dyn=True, rng=14.0)
    k.collider(w((0, 0, 1.5)), (0.25, 0.25, 3.0), yaw, "steel_post")


def bulb(k, pos, color=(1.0, 0.75, 0.45), energy=25.0, cord=0.4, shade=None, dyn=False):
    x, y, z = pos
    k.cyl((x, y, z), (x, y, z - cord), 0.005, "plastic", (0.05, 0.05, 0.05), sides=4, caps=False)
    if shade is not None:
        k.lathe(np.array((x, y, z - cord - 0.2)), [(0.25, 0.0), (0.24, 0.02), (0.1, 0.17), (0.04, 0.2)], "paint_metal", shade, sides=14, cap_bottom=False)
    k.lathe(np.array((x, y, z - cord - 0.12)), [(0.0, -0.06), (0.035, -0.04), (0.035, 0.0), (0.015, 0.03)], "emissive", tuple(c * 0.5 for c in color), sides=8, emit=12.0)
    light(k, (x, y, z - cord - 0.14), color, energy, radius=0.04, dyn=dyn, rng=6.0)


def fluoro(k, pos, yaw=0.0, length=1.2, energy=40.0, color=(0.85, 1.0, 0.92), dyn=False, hang=0.0):
    R, w = frame(pos, yaw)
    if hang > 0:
        for s in (-1, 1):
            k.cyl(w((s * length * 0.4, 0, 0)), w((s * length * 0.4, 0, -hang)), 0.004, "galv", sides=4, caps=False)
    c = w((0, 0, -hang - 0.03))
    k.box(c, (length + 0.06, 0.12, 0.05), "galv", yaw=yaw)
    k.cyl(w((-length / 2, 0, -hang - 0.075)), w((length / 2, 0, -hang - 0.075)), 0.016, "emissive", tuple(x * 0.5 for x in color), sides=6, emit=9.0)
    light(k, w((0, 0, -hang - 0.15)), color, energy, kind="AREA", radius=length, dyn=dyn, rng=6.0)


# ------------------------------------------------------------------ building furniture

def ac_unit(k, pos, yaw=0.0, drip=True):
    """Window/split AC condenser on a bracket; pos = centre of its back face on the wall."""
    R, w = frame(pos, yaw)
    sx, sy, sz = 0.78, 0.3, 0.55
    c = w((0, -sy / 2, 0))
    k.box(c, (sx, sy, sz), "plastic", (0.45, 0.45, 0.43), yaw=yaw, chamfer=0.02)
    n = R @ np.array([0, -1.0, 0])
    x = R @ np.array([1.0, 0, 0])
    f = w((0, -sy - 0.003, 0))
    z = np.array([0, 0, 1.0])
    k.quad(f - x * sx / 2 * 0.96 - z * sz / 2 * 0.94, f + x * sx / 2 * 0.96 - z * sz / 2 * 0.94, f + x * sx / 2 * 0.96 + z * sz / 2 * 0.94, f - x * sx / 2 * 0.96 + z * sz / 2 * 0.94, "props", rect="ac_front")
    for s in (-1, 1):
        k.extrude([(-0.02, 0), (0.02, 0), (0.02, 0.03), (-0.02, 0.03)], w((s * 0.3, 0, -sz / 2 - 0.03)), w((s * 0.3, -sy - 0.05, -sz / 2 - 0.03)), "rust")
        k.tube([w((s * 0.3, 0, -sz / 2 - 0.35)), w((s * 0.3, -sy, -sz / 2 - 0.02))], 0.012, "rust", sides=4)
    if drip:
        k.tube([w((sx / 2 - 0.05, -0.1, -sz / 2)), w((sx / 2 - 0.05, -0.05, -sz / 2 - 0.4)), w((sx / 2 + 0.1, 0.0, -sz / 2 - 1.2))], 0.008, "plastic", (0.4, 0.4, 0.4), sides=4)


def drainpipe(k, x, y, z0, z1, r=0.05):
    k.cyl((x, y, z0), (x, y, z1), r, "paint_metal", (0.25, 0.25, 0.24), sides=8)
    z = z0 + 0.8
    while z < z1:
        k.cyl((x, y, z - 0.03), (x, y, z + 0.03), r + 0.012, "rust", sides=8)
        z += 2.0
    k.tube([(x, y, z0), (x, y - 0.15, z0 - 0.05), (x, y - 0.25, z0 - 0.12)], r, "paint_metal", (0.25, 0.25, 0.24), sides=8)


def awning(k, x0, x1, y, z, depth=1.4, drop=0.45, tint=(0.6, 0.12, 0.08), facing=-1, stripes=False):
    """Sloped canvas awning along x on a facade at y, projecting toward `facing` (-1 = south)."""
    yo = y + facing * depth
    zl = z - drop
    if facing < 0:
        k.quad((x0, yo, zl), (x1, yo, zl), (x1, y, z), (x0, y, z), "canvas" if not stripes else "props", tint, uv=None if not stripes else (0.5, 0.82, 1.0, 1.0))
        k.quad((x1, yo, zl), (x0, yo, zl), (x0, y, z), (x1, y, z), "canvas", tuple(c * 0.6 for c in tint))
        k.quad((x0, yo, zl - 0.25), (x1, yo, zl - 0.25), (x1, yo, zl), (x0, yo, zl), "canvas", tint, double=True)
    else:
        k.quad((x1, yo, zl), (x0, yo, zl), (x0, y, z), (x1, y, z), "canvas", tint)
        k.quad((x0, yo, zl), (x1, yo, zl), (x1, y, z), (x0, y, z), "canvas", tuple(c * 0.6 for c in tint))
        k.quad((x1, yo, zl - 0.25), (x0, yo, zl - 0.25), (x0, yo, zl), (x1, yo, zl), "canvas", tint, double=True)
    for xx in (x0 + 0.05, x1 - 0.05):
        k.tube([(xx, y, z), (xx, yo, zl)], 0.015, "galv", sides=4)
        k.tube([(xx, y, z - 0.7), (xx, yo, zl)], 0.012, "galv", sides=4)


def laundry(k, p0, p1, sag=0.15):
    pts = catenary(p0, p1, sag, 8)
    k.tube(pts, 0.006, "plastic", (0.6, 0.6, 0.6), sides=3)
    L = np.linalg.norm(np.asarray(p1) - np.asarray(p0))
    d = (np.asarray(p1) - np.asarray(p0)) / L
    t = 0.15
    while t < L - 0.4:
        w_ = rnd(0.3, 0.6)
        hgt = rnd(0.4, 0.8)
        frac = (t + w_ / 2) / L
        p = np.asarray(p0) + d * t
        p[2] -= sag * 4 * frac * (1 - frac)
        q = p + d * w_
        tint = pick([(0.7, 0.7, 0.68), (0.2, 0.3, 0.55), (0.6, 0.15, 0.12), (0.55, 0.5, 0.2), (0.25, 0.45, 0.3), (0.65, 0.4, 0.5)])
        k.quad(p - (0, 0, hgt), q - (0, 0, hgt), q, p, "canvas", tint, double=True)
        t += w_ + rnd(0.05, 0.25)


def window_cage(k, x0, x1, y, z0, z1, facing=-1):
    """Hong Kong style window cage: a steel grille box bolted over a window."""
    d = 0.45 * facing
    tint = (0.22, 0.24, 0.22)
    for xx in np.linspace(x0, x1, int((x1 - x0) / 0.15) + 1):
        k.cyl((xx, y + d, z0), (xx, y + d, z1), 0.008, "paint_metal", tint, sides=4, caps=False)
    for zz in (z0, z1, (z0 + z1) / 2):
        k.cyl((x0, y + d, zz), (x1, y + d, zz), 0.012, "paint_metal", tint, sides=4, caps=False)
        for xx in (x0, x1):
            k.cyl((xx, y, zz), (xx, y + d, zz), 0.012, "paint_metal", tint, sides=4, caps=False)
    k.box(((x0 + x1) / 2, y + d / 2, z0 - 0.02), (x1 - x0, abs(d), 0.03), "paint_metal", tint)
    # pots and boxes on the cage floor
    for i in range(int(RNG.integers(0, 3))):
        xx = rnd(x0 + 0.2, x1 - 0.2)
        k.lathe(np.array((xx, y + d / 2, z0)), [(0.08, 0), (0.11, 0.18), (0.0, 0.18)], "plastic", pick([(0.5, 0.25, 0.15), (0.4, 0.4, 0.4)]), sides=8)
        k.lathe(np.array((xx, y + d / 2, z0 + 0.18)), [(0.0, 0), (0.18, 0.1), (0.12, 0.28), (0.0, 0.32)], "canvas", (0.12, 0.28, 0.1), sides=7)


# ------------------------------------------------------------------ street furniture

def hydrant(k, pos):
    paint = (0.6, 0.55, 0.08)
    p = np.asarray(pos, np.float64)
    k.turned(p, [(0.17, 0.0), (0.17, 0.03), (0.12, 0.04), (0.11, 0.5), (0.145, 0.51), (0.145, 0.55), (0.12, 0.56)], "paint_metal", paint, sides=16)
    k.lathe(p + (0, 0, 0.56), [(0.12, 0.0), (0.115, 0.05), (0.085, 0.11), (0.03, 0.14)], "paint_metal", paint, sides=16)
    k.cyl(p + (0, 0, 0.7), p + (0, 0, 0.76), 0.035, "paint_metal", paint, sides=5)
    for i in range(8):
        a = i / 8 * math.tau
        k.cyl(p + (math.cos(a) * 0.13, math.sin(a) * 0.13, 0.55), p + (math.cos(a) * 0.13, math.sin(a) * 0.13, 0.572), 0.012, "rust", sides=5)
    for yaw, r in ((0, 0.045), (180, 0.045), (270, 0.06)):
        d = rot_z(yaw) @ np.array([1.0, 0, 0])
        c = p + (0, 0, 0.4)
        k.cyl(c + d * 0.09, c + d * 0.17, r, "paint_metal", paint, sides=12, caps=False)
        k.cyl(c + d * 0.17, c + d * 0.205, r + 0.014, "paint_metal", paint, sides=12)
        k.cyl(c + d * 0.205, c + d * 0.225, 0.018, "paint_metal", paint, sides=5)
    k.collider((pos[0], pos[1], pos[2] + 0.38), (0.3, 0.3, 0.76), 0, "steel_post")


def trash_bin(k, pos, tint=(0.15, 0.3, 0.18)):
    prof = [(0.24, 0), (0.27, 0.9), (0.29, 0.92), (0.29, 0.98), (0.0, 1.0)]
    k.lathe(np.asarray(pos), prof, "plastic", tint, sides=12)
    k.collider((pos[0], pos[1], pos[2] + 0.5), (0.56, 0.56, 1.0), 0, "thin_metal")


def trash_bags(k, pos, n=4):
    for i in range(n):
        p = (pos[0] + rnd(-0.5, 0.5), pos[1] + rnd(-0.4, 0.4), pos[2])
        s = rnd(0.25, 0.38)
        tint = pick([(0.1, 0.1, 0.11), (0.13, 0.13, 0.15), (0.3, 0.28, 0.1)])
        R = rot_z(rnd(0, 360)) @ rot_x(rnd(-12, 12))
        # Creased, slumped, tied at the neck.
        rows, sides = [(s * 0.75, 0.0), (s, s * 0.35), (s * 0.92, s * 0.8), (s * 0.45, s * 1.15), (s * 0.1, s * 1.28), (s * 0.2, s * 1.48)], 12
        verts, faces = [], []
        for j, (r, z) in enumerate(rows):
            for a in range(sides):
                f = r * (1.0 + (0.09 if a % 2 else -0.07) * (1 if 0 < j < 4 else 2.0) + look(-0.03, 0.03))
                verts.append((math.cos(a / sides * math.tau) * f, math.sin(a / sides * math.tau) * f, max(z + look(-0.02, 0.02) * (j > 0), 0.0)))
        for j in range(len(rows) - 1):
            for a in range(sides):
                b = (a + 1) % sides
                faces.append([j * sides + a, j * sides + b, (j + 1) * sides + b, (j + 1) * sides + a])
        k.mesh(np.array(verts), faces, R, np.asarray(p), "plastic", tint, smooth=True)
    k.collider((pos[0], pos[1], pos[2] + 0.25), (1.3, 1.1, 0.5), 0, "sandbag")


def dumpster(k, pos, yaw=0.0, tint=(0.12, 0.28, 0.16)):
    R, w = frame(pos, yaw)
    sx, sy, sz = 1.9, 1.1, 1.15
    k.box(w((0, 0, 0.2 + sz / 2)), (sx, sy, sz), "paint_metal", tint, yaw=yaw, chamfer=0.03)
    k.box(w((0, -0.05, 0.2 + sz + 0.04)), (sx + 0.06, sy + 0.1, 0.06), "plastic", RUBBER, yaw=yaw)
    for i in (-1, 0, 1):
        k.box(w((i * 0.6, -sy / 2 - 0.02, 0.2 + sz * 0.55)), (0.06, 0.05, sz * 0.8), "paint_metal", tint, yaw=yaw)
    k.box(w((0, -sy / 2 - 0.03, 0.2 + sz - 0.08)), (sx, 0.06, 0.1), "paint_metal", tint, yaw=yaw)
    for ix in (-1, 1):
        for iy in (-1, 1):
            c = w((ix * (sx / 2 - 0.15), iy * (sy / 2 - 0.15), 0.09))
            k.cyl(c - R @ np.array([0.03, 0, 0]), c + R @ np.array([0.03, 0, 0]), 0.09, "plastic", RUBBER, sides=10)
    k.collider(w((0, 0, 0.2 + sz / 2)), (sx, sy, sz + 0.2), yaw, "sheet_metal")


def jersey(k, pos, yaw=0.0, tint=(0.5, 0.5, 0.5)):
    R, w = frame(pos, yaw)
    prof = [(-0.3, 0), (0.3, 0), (0.3, 0.08), (0.15, 0.3), (0.1, 0.81), (-0.1, 0.81), (-0.15, 0.3), (-0.3, 0.08)]
    k.extrude(prof, w((-1.0, 0, 0)), w((1.0, 0, 0)), "concrete", tint, up=(0, 0, 1))
    k.collider(w((0, 0, 0.4)), (2.0, 0.6, 0.81), yaw, "concrete")


def cone(k, pos):
    k.box((pos[0], pos[1], pos[2] + 0.015), (0.36, 0.36, 0.03), "plastic", RUBBER, chamfer=0.01)
    r = lambda z: 0.14 - 0.11 * (z - 0.03) / 0.67
    for z0, z1, tint in ((0.03, 0.26, (0.7, 0.22, 0.04)), (0.26, 0.38, (0.6, 0.6, 0.58)), (0.38, 0.5, (0.7, 0.22, 0.04)), (0.5, 0.58, (0.6, 0.6, 0.58)), (0.58, 0.7, (0.7, 0.22, 0.04))):
        k.lathe(np.asarray(pos), [(r(z0), z0), (r(z1), z1)], "plastic", tint, sides=14, cap_bottom=False, cap_top=z1 == 0.7)


def produce_stand(k, pos, yaw=0.0):
    """Sloped stand of crates of oranges, cabbages and lychees outside the grocery."""
    R, w = frame(pos, yaw)
    k.box(w((0, 0, 0.35)), (2.2, 0.9, 0.7), "darkwood", (0.6, 0.55, 0.5), yaw=yaw, col="wood")
    fruit = [((0.6, 0.27, 0.04), 0.04), ((0.3, 0.45, 0.15), 0.07), ((0.45, 0.08, 0.06), 0.025), ((0.62, 0.55, 0.1), 0.035)]
    for i in range(4):
        cx = -0.82 + i * 0.55
        for row in range(2):
            base = w((cx, -0.2 + row * 0.38, 0.7 + row * 0.12))
            k.box(base + (0, 0, 0.06), (0.5, 0.36, 0.12), "planks", (0.55, 0.48, 0.38), yaw=yaw)
            tint, r = fruit[(i + row) % 4]
            nx, ny = int(0.42 / (r * 2)), int(0.28 / (r * 2))
            for a in range(nx):
                for b in range(ny):
                    p = base + R @ np.array([-0.21 + r + a * r * 2, -0.14 + r + b * r * 2, 0.12 + r * 0.8])
                    k.lathe(p - (0, 0, r), [(r, r * 0.8), (r * 0.8, r * 1.65), (0.0, r * 2)], "plastic", tuple(c * rnd(0.85, 1.1) for c in tint), sides=7, cap_bottom=False)


def bicycle(k, pos, yaw=0.0):
    R, w = frame(pos, yaw)
    t = (0.08, 0.08, 0.08)
    for x in (-0.52, 0.52):
        pts = [w((x + math.cos(a) * 0.33, 0, 0.34 + math.sin(a) * 0.33)) for a in np.linspace(0, 2 * math.pi, 16, endpoint=False)]
        k.tube(pts, 0.02, "plastic", RUBBER, sides=5, closed=True)
    fr = [w((-0.52, 0, 0.34)), w((-0.05, 0, 0.36)), w((0.42, 0, 0.82)), w((0.52, 0, 0.34))]
    k.tube(fr, 0.016, "paint_metal", (0.12, 0.3, 0.45), sides=5)
    k.tube([w((-0.05, 0, 0.36)), w((-0.2, 0, 0.82)), w((0.42, 0, 0.82))], 0.016, "paint_metal", (0.12, 0.3, 0.45), sides=5)
    k.tube([w((-0.52, 0, 0.34)), w((-0.2, 0, 0.82))], 0.012, "paint_metal", (0.12, 0.3, 0.45), sides=5)
    k.box(w((-0.22, 0, 0.88)), (0.22, 0.09, 0.05), "plastic", t, yaw=yaw)
    k.tube([w((0.42, -0.25, 0.98)), w((0.42, 0, 0.95)), w((0.42, 0.25, 0.98))], 0.012, "galv", sides=5)
    k.box(w((0.62, 0, 0.75)), (0.3, 0.32, 0.22), "plastic", (0.45, 0.42, 0.3), yaw=yaw)  # basket


def newspaper_stand(k, pos, yaw=0.0):
    R, w = frame(pos, yaw)
    k.box(w((0, 0, 0.6)), (1.2, 0.5, 1.2), "paint_metal", (0.12, 0.25, 0.12), yaw=yaw, col="thin_metal")
    for i in range(4):
        p = w((-0.42 + i * 0.28, -0.26, 0.9))
        x = R @ np.array([1.0, 0, 0])
        k.quad(p - x * 0.12 + (0, 0, -0.17) + R @ np.array([0, 0, 0]), p + x * 0.12 + (0, 0, -0.17), p + x * 0.12 + (0, 0, 0.17), p - x * 0.12 + (0, 0, 0.17), "props", rect="newspaper")
    k.box(w((0, 0.05, 1.25)), (1.4, 0.75, 0.05), "paint_metal", (0.12, 0.25, 0.12), yaw=yaw)


# ------------------------------------------------------------------ market

def fish(k, pos, yaw, length, species, lying=True):
    """A fish. Lying: on its side at `pos`, only the half you can see. Swimming: whole, flat-sided."""
    R, w = frame(pos, yaw)
    u0, v0, u1, v1 = k.rect("props", species)
    L = length
    body = L * (0.4 if species == "fish_pomfret" else 0.26)
    thick = L * 0.075
    n_len, ring = 5, 4
    arc = [math.pi * j / ring for j in range(ring + 1)]
    rows = []
    for i in range(n_len + 1):
        t = i / n_len
        prof = math.sin(math.pi * (t * 0.88 + 0.045)) ** 0.75
        rows.append((-L / 2 + t * L * 0.82, body * prof / 2, thick * prof))
    verts, faces, uvs = [], [], []

    def uv(x, z):
        return (u0 + (x + L / 2) / L * (u1 - u0) * 0.98 + 0.004, 1.0 - (v0 + (0.5 - z / (body * 1.12)) * (v1 - v0)))
    for side in ((1,) if lying else (1, -1)):
        base = len(verts)
        for x, hh, ww in rows:
            verts += [(x, side * math.sin(a) * ww, math.cos(a) * hh) for a in arc]
        for i in range(n_len):
            for j in range(ring):
                a, b = base + i * (ring + 1) + j, base + i * (ring + 1) + j + 1
                c, d = b + ring + 1, a + ring + 1
                f = [a, b, c, d][::-1 if side > 0 else 1]
                faces.append(f)
                uvs.append([uv(verts[v][0], verts[v][2]) for v in f])
        xt = rows[-1][0]
        tail = len(verts)
        verts += [(xt - L * 0.04, side * thick * 0.25, 0.0), (L / 2, side * 0.002, body * 0.42), (L * 0.42, side * 0.002, 0.0), (L / 2, side * 0.002, -body * 0.42)]
        for f in ([tail, tail + 1, tail + 2], [tail, tail + 2, tail + 3]):
            f = f[::-1 if side > 0 else 1]
            faces.append(f)
            uvs.append([(u0 + (0.86 + 0.1 * (verts[v][0] > xt)) * (u1 - u0), 1.0 - (v0 + (0.45 - 0.3 * np.sign(verts[v][2])) * (v1 - v0))) for v in f])
    Rl = R @ rot_x(90) @ rot_z(0) if lying else R
    k.mesh(np.array(verts), faces, Rl, np.asarray(pos, np.float64), "props", (0.4, 0.4, 0.4), uvs=[np.array(u) for u in uvs], smooth=True)


def ice_bed(k, w, R, length, depth, z):
    """Crushed ice heaped in a tray: a lumpy mound, 10 cm high."""
    nx, ny = max(int(length / 0.3), 3), 5
    verts, faces, uvs = [], [], []
    u0, v0, u1, v1 = k.rect("props", "ice")
    for j in range(ny + 1):
        for i in range(nx + 1):
            rim = min(i, j, nx - i, ny - j) == 0
            verts.append((-length / 2 + length * i / nx, -depth / 2 + depth * j / ny, 0.0 if rim else 0.075 + look(-0.014, 0.014)))
    for j in range(ny):
        for i in range(nx):
            a = j * (nx + 1) + i
            faces.append([a, a + 1, a + nx + 2, a + nx + 1])
            du, dv = (u1 - u0) * 0.25, (v1 - v0) * 0.5
            su, sv = u0 + 0.005 + (i % 3) * du, 1 - v1 + 0.005 + (j % 2) * dv * 0.9
            uvs.append(np.array([(su, sv), (su + du, sv), (su + du, sv + dv * 0.9), (su, sv + dv * 0.9)]))
    k.mesh(np.array(verts), faces, R, w((0, 0, z)), "props", (0.2, 0.215, 0.23), uvs=uvs, smooth=True)


def stall(k, pos, yaw=0.0, length=3.0, depth=1.2, species=None):
    """Market stall: stainless table, ice bed with fish in rows, price tags, boxes under."""
    R, w = frame(pos, yaw)
    top = 0.88
    k.box(w((0, 0, top - 0.02)), (length, depth, 0.04), "galv", yaw=yaw, chamfer=0.01)
    k.box(w((0, -depth / 2 + 0.02, top + 0.05)), (length, 0.03, 0.14), "galv", yaw=yaw)
    k.box(w((0, depth / 2 - 0.02, top + 0.05)), (length, 0.03, 0.14), "galv", yaw=yaw)
    for ix in (-1, 1):
        for iy in (-1, 1):
            k.cyl(w((ix * (length / 2 - 0.08), iy * (depth / 2 - 0.08), 0)), w((ix * (length / 2 - 0.08), iy * (depth / 2 - 0.08), top - 0.04)), 0.025, "galv", sides=8)
    k.box(w((0, 0, 0.18)), (length - 0.1, depth - 0.1, 0.02), "galv", yaw=yaw)  # shelf
    # Crushed ice, heaped, with the catch laid out on it in overlapping rows.
    ice_bed(k, w, R, length - 0.08, depth - 0.1, top + 0.04)
    species = species or ["fish_mackerel", "fish_snapper", "fish_grouper", "fish_pomfret"]
    nsec = max(1, int(length / 0.75))
    for s in range(nsec):
        sp = species[s % len(species)]
        x0 = -length / 2 + (s + 0.5) * length / nsec
        size = {"fish_mackerel": 0.32, "fish_snapper": 0.36, "fish_grouper": 0.44, "fish_pomfret": 0.26}[sp]
        RNG.uniform(size=30)  # what the old catch drew: the layout's sequence goes on from here
        n = {"fish_mackerel": 6, "fish_snapper": 5, "fish_grouper": 4, "fish_pomfret": 5}[sp]
        for r in range(3 if size < 0.4 else 2):
            y = -depth / 2 + 0.29 + r * (depth - 0.58) / (2 if size < 0.4 else 1)
            for c in range(n):
                p = w((x0 + ((c + 0.5) / n - 0.5) * (length / nsec - 0.1), y + look(-0.015, 0.015), top + 0.125 + 0.008 * (c % 2)))
                fish(k, p, yaw + 90 + look(-6, 6) + (180 if r % 2 else 0) + 12, size * look(0.88, 1.08), sp)
        # price tag on a stick
        tag = w((x0, -depth / 2 + 0.05, top + 0.28))
        x = R @ np.array([1.0, 0, 0])
        z = np.array([0, 0, 1.0])
        k.quad(tag - x * 0.08 - z * 0.08, tag + x * 0.08 - z * 0.08, tag + x * 0.08 + z * 0.08, tag - x * 0.08 + z * 0.08, "signs_b", rect="tag%d" % int(RNG.integers(0, 8)), double=True)
        k.cyl(tag - z * 0.08, tag - z * 0.2, 0.004, "darkwood", sides=3, caps=False)
    for i in range(int(length / 0.7)):
        styro_box(k, w((-length / 2 + 0.4 + i * 0.68, 0, 0.2)), yaw + rnd(-4, 4), lid=bool(RNG.integers(0, 2)), col=False)
    k.collider(w((0, 0, top / 2 + 0.05)), (length, depth, top + 0.1), yaw, "thin_metal")


def seafood_tank(k, pos, yaw=0.0, length=1.6):
    """Aerated tank of live seafood: glass box glowing blue, bubbles, crabs as lumps."""
    R, w = frame(pos, yaw)
    h = 0.7
    k.box(w((0, 0, 0.3)), (length, 0.7, 0.6), "galv", yaw=yaw, col="thin_metal")
    k.box(w((0, 0, 0.6 + h / 2)), (length - 0.04, 0.66, h - 0.06), "emissive", (0.12, 0.35, 0.5), yaw=yaw, emit=1.6)
    k.box(w((0, 0, 0.6 + h - 0.02)), (length, 0.7, 0.04), "galv", yaw=yaw)
    for i in range(6):
        p = w((rnd(-length / 2 + 0.15, length / 2 - 0.15), rnd(-0.25, 0.25), 0.62))
        k.lathe(np.asarray(p), [(0.0, 0), (0.09, 0.02), (0.07, 0.06), (0.0, 0.07)], "plastic", (0.45, 0.12, 0.05), sides=7)
    k.tube([w((length / 2 - 0.1, 0.2, 0.6 + h)), w((length / 2 - 0.1, 0.2, 0.6 + h + 0.3)), w((length / 2 + 0.1, 0.25, 0.6 + h + 0.35))], 0.008, "plastic", (0.6, 0.6, 0.6), sides=4)
    light(k, w((0, -0.5, 0.9)), (0.3, 0.7, 1.0), 5.0, radius=0.3)


def hand_trolley(k, pos, yaw=0.0):
    R, w = frame(pos, yaw)
    k.tube([w((-0.2, 0, 0.1)), w((-0.2, 0.15, 1.2)), w((0.2, 0.15, 1.2)), w((0.2, 0, 0.1))], 0.016, "paint_metal", (0.5, 0.12, 0.08), sides=5)
    k.box(w((0, -0.12, 0.03)), (0.45, 0.25, 0.02), "paint_metal", (0.5, 0.12, 0.08), yaw=yaw)
    for s in (-1, 1):
        c = w((s * 0.25, 0.05, 0.12))
        k.cyl(c - R @ np.array([0.03, 0, 0]), c + R @ np.array([0.03, 0, 0]), 0.12, "plastic", RUBBER, sides=12)


def hose(k, pts):
    k.tube(pts, 0.022, "plastic", (0.08, 0.3, 0.14), sides=5)


def scale_hanging(k, pos):
    x, y, z = pos
    k.cyl((x, y, z), (x, y, z - 0.4), 0.004, "galv", sides=3, caps=False)
    k.lathe(np.array((x, y, z - 0.62)), [(0.0, 0.0), (0.12, 0.0), (0.12, 0.03), (0.13, 0.2), (0.0, 0.22)], "paint_metal", (0.55, 0.12, 0.1), sides=12, R=rot_x(90))
    k.lathe(np.array((x, y, z - 0.95)), [(0.0, 0.0), (0.2, 0.02), (0.22, 0.06)], "galv", sides=12, cap_top=False)


# ------------------------------------------------------------------ vehicles

def shell(k, w, R, profile, width, bevel, mat, tint):
    """A vehicle body: a side profile [(x, z)] (nose to tail, seen from -y) drawn out sideways, its edges eased."""
    P2 = np.asarray(profile, np.float64)
    mid = P2.mean(0)
    n = len(P2)
    inner = mid + (P2 - mid) * (1 - bevel * 1.6 / np.abs(P2 - mid).max(0))
    ys = ((-width / 2, inner), (-width / 2 + bevel * 0.35, mid + (P2 - mid) * (1 - bevel * 0.45 / np.abs(P2 - mid).max(0))), (-width / 2 + bevel, P2),
          (width / 2 - bevel, P2), (width / 2 - bevel * 0.35, mid + (P2 - mid) * (1 - bevel * 0.45 / np.abs(P2 - mid).max(0))), (width / 2, inner))
    verts = [(x, y, z) for y, pr in ys for x, z in pr]
    faces = []
    area = sum(P2[i][0] * P2[(i + 1) % n][1] - P2[(i + 1) % n][0] * P2[i][1] for i in range(n))
    ccw = area > 0  # seen from -y with x to the right
    for r in range(len(ys) - 1):
        for i in range(n):
            j = (i + 1) % n
            f = [r * n + i, (r + 1) * n + i, (r + 1) * n + j, r * n + j]
            faces.append(f if not ccw else f[::-1])
    a, b = list(range(n)), [(len(ys) - 1) * n + i for i in range(n)]
    k.mesh(np.array(verts), faces, R, w((0, 0, 0)), mat, tint, smooth=False)
    k.mesh(np.array(verts), [a if ccw else a[::-1], b[::-1] if ccw else b], R, w((0, 0, 0)), mat, tint)

def van(k, pos, yaw=0.0, tint=(0.62, 0.62, 0.6)):
    """Small delivery van (Toyota HiAce-ish proportions, unbranded)."""
    R, w = frame(pos, yaw)
    L, W, H = 4.7, 1.7, 1.95
    shell(k, w, R, [(-2.3, 0.3), (-2.35, 0.5), (-2.34, 0.82), (-2.24, 1.0), (-1.72, 1.78), (-1.5, 1.92), (-0.4, 1.95), (2.15, 1.93), (2.29, 1.82), (2.35, 1.1), (2.35, 0.4), (2.3, 0.3)],
          W, 0.07, "paint_metal", tint)
    seam = tuple(c * 0.35 for c in tint)
    black = (0.09, 0.09, 0.09)
    # windscreen on its slope, wipers, grille
    sl = math.degrees(math.atan2(0.52, 0.78))
    Rw = R @ rot_y(sl)
    k.box(w((-1.985, 0, 1.4)), (0.014, W - 0.24, 0.82), "glass", R=Rw)
    for s in (-1, 1):
        k.box(w((-2.16, s * 0.3, 1.15)), (0.012, 0.5, 0.018), "plastic", black, R=Rw)
    k.box(w((-2.35, 0, 0.72)), (0.02, 0.8, 0.12), "plastic", black, yaw=yaw)
    for i in range(3):
        k.box(w((-2.362, 0, 0.685 + i * 0.035)), (0.01, 0.76, 0.01), "galv", yaw=yaw)
    for s in (-1, 1):
        o = s * (W / 2 + 0.004)
        k.box(w((-1.28, o, 1.42)), (0.72, 0.012, 0.52), "glass", yaw=yaw)
        k.box(w((0.75, o, 1.46)), (2.3, 0.012, 0.42), "glass", yaw=yaw)
        for x, z0, z1 in ((-1.72, 0.45, 1.7), (-0.82, 0.4, 1.8), (0.55, 0.4, 1.8)):
            k.box(w((x, o, (z0 + z1) / 2)), (0.014, 0.006, z1 - z0), "plastic", seam, yaw=yaw)
        k.box(w((1.35, o + s * 0.01, 1.1)), (2.2, 0.03, 0.03), "plastic", black, yaw=yaw)   # sliding-door rail
        for x in (-0.95, -0.68):
            k.box(w((x, o + s * 0.012, 1.05)), (0.14, 0.025, 0.035), "plastic", black, yaw=yaw)
        k.box(w((0.1, o, 0.52)), (4.0, 0.02, 0.1), "plastic", black, yaw=yaw)
        k.tube([w((-1.72, s * W / 2, 1.3)), w((-1.8, s * (W / 2 + 0.12), 1.34))], 0.014, "plastic", black, sides=5)
        k.box(w((-1.83, s * (W / 2 + 0.17), 1.36)), (0.07, 0.17, 0.24), "plastic", black, yaw=yaw, chamfer=0.02)
        for x in (-L / 2 + 0.8, L / 2 - 0.75):
            k.cyl(w((x, s * (W / 2 - 0.02), 0.34)), w((x, s * (W / 2 + 0.006), 0.34)), 0.39, "plastic", (0.05, 0.05, 0.05), sides=18)  # arch
            wheel(k, w((x, s * (W / 2 - 0.05), 0.32)), R @ np.array([0, float(s), 0]), 0.32, 0.2)
        k.box(w((-L / 2 - 0.0, s * 0.62, 0.8)), (0.03, 0.26, 0.17), "galv", yaw=yaw)
        k.box(w((-L / 2 - 0.018, s * 0.62, 0.8)), (0.012, 0.21, 0.12), "emissive", (0.9, 0.85, 0.7), yaw=yaw, emit=1.2)
        k.box(w((L / 2 + 0.0, s * 0.72, 0.95)), (0.03, 0.12, 0.34), "emissive", (0.6, 0.05, 0.03), yaw=yaw, emit=0.8)
    for x in (-L / 2 - 0.03, L / 2 + 0.03):
        k.box(w((x, 0, 0.45)), (0.1, W + 0.04, 0.18), "plastic", black, yaw=yaw, chamfer=0.03)
        k.box(w((x + math.copysign(0.052, x), 0, 0.46)), (0.004, 0.4, 0.11), "plastic", (0.6, 0.6, 0.55) if x < 0 else (0.6, 0.5, 0.05), yaw=yaw)
    k.box(w((L / 2 + 0.002, 0, 1.4)), (0.012, W - 0.3, 0.5), "glass", yaw=yaw)
    k.box(w((L / 2 + 0.004, 0, 0.98)), (0.01, 0.4, 0.05), "plastic", black, yaw=yaw)
    k.collider(w((0, 0, 1.0)), (L, W, H - 0.1), yaw, "sheet_metal")


def box_truck(k, pos, yaw=0.0, tint=(0.62, 0.62, 0.6), box_tint=(0.6, 0.58, 0.55)):
    R, w = frame(pos, yaw)
    k.box(w((-2.4, 0, 1.25)), (1.6, 2.1, 1.7), "paint_metal", tint, yaw=yaw, chamfer=0.08)
    k.box(w((-3.22, 0, 1.45)), (0.04, 1.9, 0.75), "glass", yaw=yaw)
    for s in (-1, 1):
        k.box(w((-2.5, s * 1.052, 1.65)), (0.9, 0.01, 0.6), "glass", yaw=yaw)
    k.box(w((1.0, 0, 1.9)), (5.0, 2.3, 2.6), "corrugated", box_tint, yaw=yaw, uv_scale=1.0)
    k.box(w((0.0, 0, 0.55)), (6.6, 1.0, 0.25), "paint_metal", (0.08, 0.08, 0.08), yaw=yaw)
    for x in (-2.4, 0.9, 2.1):
        for s in (-1, 1):
            wheel(k, w((x, s * 0.92, 0.45)), R @ np.array([0, float(s), 0]), 0.45, 0.3)
    k.collider(w((1.0, 0, 1.9)), (5.0, 2.3, 2.6), yaw, "sheet_metal")
    k.collider(w((-2.4, 0, 1.2)), (1.7, 2.1, 1.9), yaw, "sheet_metal")


def container(k, pos, yaw=0.0, tint=(0.45, 0.12, 0.08), length=6.06):
    R, w = frame(pos, yaw)
    W, H = 2.44, 2.59
    k.box(w((0, 0, H / 2)), (length - 0.1, W - 0.06, H - 0.12), "corrugated", tint, yaw=yaw, R=R @ rot_x(90) if False else None)
    # frame: corner posts and rails
    for ix in (-1, 1):
        for iy in (-1, 1):
            k.box(w((ix * (length / 2 - 0.08), iy * (W / 2 - 0.08), H / 2)), (0.16, 0.16, H), "paint_metal", tint, yaw=yaw)
            k.box(w((ix * (length / 2 - 0.09), iy * (W / 2 - 0.09), 0.06)), (0.18, 0.18, 0.12), "rust", yaw=yaw)
            k.box(w((ix * (length / 2 - 0.09), iy * (W / 2 - 0.09), H - 0.06)), (0.18, 0.18, 0.12), "rust", yaw=yaw)
    for z in (0.06, H - 0.06):
        for iy in (-1, 1):
            k.box(w((0, iy * (W / 2 - 0.05), z)), (length, 0.1, 0.12), "paint_metal", tint, yaw=yaw)
    # door end: bars and handles
    for iy in (-0.75, -0.3, 0.3, 0.75):
        k.cyl(w((length / 2 + 0.02, iy, 0.15)), w((length / 2 + 0.02, iy, H - 0.15)), 0.02, "galv", sides=6)
    k.collider(w((0, 0, H / 2)), (length, W, H), yaw, "sheet_metal")


# ------------------------------------------------------------------ interiors

def round_table(k, pos, seats=6, cloth=(0.55, 0.06, 0.05)):
    x, y, z = pos
    k.lathe(np.array(pos), [(0.25, 0), (0.06, 0.05), (0.04, 0.72)], "darkwood", sides=10)
    # The cloth: flat on top, hanging in folds.
    n, verts, faces, uvs = 40, [], [], []
    for r, dz, fold in ((0.0, 0.04, 0.0), (0.735, 0.04, 0.0), (0.755, 0.02, 0.0), (0.765, -0.1, 0.012), (0.775, -0.27, 0.03)):
        verts += [(math.cos(i / n * math.tau) * (r + fold * math.cos(i * math.pi / 2)), math.sin(i / n * math.tau) * (r + fold * math.cos(i * math.pi / 2)), dz) for i in range(n)]
    for ring in range(4):
        for i in range(n):
            j = (i + 1) % n
            faces.append([(ring + 1) * n + i, (ring + 1) * n + j, ring * n + j, ring * n + i] if ring else [n + i, n + j, i])
    k.mesh(np.array(verts), faces, np.eye(3), (x, y, z + 0.72), "canvas", cloth, smooth=True, uv_scale=2.0)
    k.lathe(np.array((x, y, z + 0.76)), [(0.0, 0.0), (0.4, 0.0), (0.4, 0.02), (0.0, 0.025)], "glass", sides=16)  # lazy susan
    for i in range(seats):
        a = i / seats * 2 * math.pi + rnd(-0.1, 0.1)
        cp = (x + math.cos(a) * 1.0, y + math.sin(a) * 1.0, z)
        chair(k, cp, math.degrees(a) + 90 + rnd(-8, 8))
        # bowl and chopsticks
        bp = np.array((x + math.cos(a) * 0.55, y + math.sin(a) * 0.55, z + 0.76))
        k.lathe(bp, [(0.0, 0), (0.035, 0.0), (0.06, 0.05), (0.055, 0.052), (0.0, 0.01)], "plastic", (0.62, 0.62, 0.6), sides=8, cap_top=False)
    for i in range(3):
        a = rnd(0, 6.28)
        k.lathe(np.array((x + math.cos(a) * 0.2, y + math.sin(a) * 0.2, z + 0.785)), [(0.0, 0), (0.14, 0.0), (0.16, 0.03), (0.0, 0.01)], "plastic", (0.62, 0.62, 0.6), sides=12)
    k.collider((x, y, z + 0.38), (1.4, 1.4, 0.76), 0, "wood")


def chair(k, pos, yaw):
    """A lacquered dining chair: raked back posts, a splat, a padded seat."""
    R, w = frame(pos, yaw)
    t, red = (0.5, 0.42, 0.4), (0.5, 0.08, 0.06)
    k.box(w((0, 0, 0.43)), (0.43, 0.42, 0.045), "darkwood", t, yaw=yaw)
    k.box(w((0, -0.005, 0.468)), (0.41, 0.4, 0.045), "canvas", red, yaw=yaw, chamfer=0.018)
    for ix in (-1, 1):
        k.cyl(w((ix * 0.185, -0.175, 0.0)), w((ix * 0.18, -0.17, 0.42)), 0.017, "darkwood", t, sides=7, r1=0.023, caps=False)
        k.tube([w((ix * 0.18, 0.2, 0.0)), w((ix * 0.18, 0.18, 0.45)), w((ix * 0.18, 0.215, 0.98))], 0.02, "darkwood", t, sides=6)
        k.box(w((ix * 0.183, 0.0, 0.2)), (0.016, 0.36, 0.024), "darkwood", t, yaw=yaw)
    k.tube([w((-0.2, 0.215, 0.95)), w((-0.08, 0.235, 0.97)), w((0.08, 0.235, 0.97)), w((0.2, 0.215, 0.95))], 0.026, "darkwood", t, sides=6)
    k.box(w((0, 0.205, 0.7)), (0.13, 0.014, 0.5), "darkwood", t, yaw=yaw, R=R @ rot_x(-4))


def roast_rack(k, x0, x1, y, z, n=5):
    k.cyl((x0, y, z), (x1, y, z), 0.012, "galv", sides=6)
    for i in range(n):
        x = x0 + (i + 0.5) * (x1 - x0) / n
        k.cyl((x, y, z), (x, y, z - 0.12), 0.003, "galv", sides=3, caps=False)
        if i % 2 == 0:
            prof = [(0.0, 0.0), (0.06, 0.04), (0.12, 0.16), (0.13, 0.3), (0.09, 0.42), (0.03, 0.5), (0.0, 0.52)]
            with k.atlas("props", "duck"):
                k.lathe(np.array((x, y, z - 0.64)), prof, "props", (0.5, 0.5, 0.5), sides=9, R=rot_z(rnd(0, 360)))
        else:
            with k.atlas("props", "charsiu"):
                k.box((x, y, z - 0.3), (0.06, 0.08, 0.32), "props", (0.5, 0.5, 0.5))


def fish_tank_wall(k, x0, x1, y, z0, facing=-1):
    """Restaurant display tanks: stacked glowing tanks with fish."""
    L = x1 - x0
    yf = y + facing * 0.3
    for row in range(2):
        zc = z0 + 0.45 + row * 0.62
        k.box(((x0 + x1) / 2, y, zc), (L, 0.6, 0.55), "emissive", (0.06, 0.24, 0.34), emit=1.1)
        k.box(((x0 + x1) / 2, yf + facing * 0.004, zc + 0.255), (L - 0.02, 0.008, 0.03), "emissive", (0.5, 0.85, 0.95), emit=5.0)
        k.box(((x0 + x1) / 2, yf + facing * 0.004, zc - 0.25), (L - 0.02, 0.012, 0.05), "canvas", (0.42, 0.36, 0.26))
        k.box(((x0 + x1) / 2, y, zc + 0.3), (L + 0.04, 0.64, 0.05), "galv")
        n = int(L / 0.5)
        for i in range(n + 1):
            k.box((x0 + L * i / n, yf + facing * 0.006, zc), (0.02, 0.014, 0.55), "galv", (0.4, 0.4, 0.4))
        for i in range(n):
            RNG.uniform(size=4)
            RNG.integers(0, 2)
        for i in range(int(L / 0.24)):
            p = (x0 + 0.2 + i * (L - 0.4) / (int(L / 0.24) - 1), yf + facing * 0.012, zc + look(-0.15, 0.17))
            fish(k, p, (0 if LOOK.random() < 0.5 else 180) + look(-8, 8), look(0.18, 0.3), ("fish_grouper", "fish_snapper", "fish_pomfret")[int(LOOK.integers(0, 3))], lying=False)
    k.box(((x0 + x1) / 2, y, z0 + 0.1), (L + 0.04, 0.64, 0.2), "galv")
    light(k, ((x0 + x1) / 2, y + facing * 0.8, z0 + 0.9), (0.3, 0.75, 1.0), 10.0, radius=0.4)
    k.collider(((x0 + x1) / 2, y, z0 + 0.7), (L, 0.64, 1.4), 0, "glass")


def counter(k, x0, x1, y, depth=0.6, height=1.05, front=(0.5, 0.12, 0.08)):
    k.box(((x0 + x1) / 2, y, height / 2), (x1 - x0, depth, height), "lacquer", front, col="wood")
    k.box(((x0 + x1) / 2, y, height + 0.02), (x1 - x0 + 0.06, depth + 0.06, 0.04), "stone", (0.4, 0.38, 0.36))


def wok_station(k, pos, yaw=0.0, length=2.4):
    R, w = frame(pos, yaw)
    k.box(w((0, 0, 0.45)), (length, 0.8, 0.9), "galv", yaw=yaw, col="thin_metal")
    for i in range(int(length / 0.8)):
        c = w((-length / 2 + 0.4 + i * 0.8, 0, 0.9))
        k.lathe(c, [(0.0, 0.02), (0.18, 0.08), (0.24, 0.16), (0.25, 0.17)], "rust", sides=14, cap_top=False)
        k.cyl(c + R @ np.array([0.25, 0, 0.15]), c + R @ np.array([0.45, 0, 0.2]), 0.012, "darkwood", sides=4)
        k.lathe(c - (0, 0, 0.0), [(0.12, -0.02), (0.15, 0.0)], "emissive", (0.2, 0.4, 0.9), sides=10, emit=2.0, cap_top=False)
    # extraction hood
    k.box(w((0, 0.1, 2.1)), (length + 0.2, 1.0, 0.5), "galv", yaw=yaw)
    k.box(w((0, 0.3, 2.8)), (0.5, 0.5, 0.9), "galv", yaw=yaw)


def shelf_unit(k, pos, yaw=0.0, w_=1.2, h=2.0, d=0.4, goods=True, mat="darkwood"):
    R, w = frame(pos, yaw)
    for s in (-1, 1):
        k.box(w((s * w_ / 2, 0, h / 2)), (0.03, d, h), mat, yaw=yaw)
    for i in range(5):
        z = 0.1 + i * (h - 0.15) / 4
        k.box(w((0, 0, z)), (w_, d, 0.025), mat, yaw=yaw)
        if goods and i < 4:
            x = -w_ / 2 + 0.06
            while x < w_ / 2 - 0.1:
                kind = int(RNG.integers(0, 4))
                if kind == 0:  # jars
                    r = rnd(0.04, 0.06)
                    k.lathe(w((x + r, 0, z + 0.013)), [(r, 0), (r, r * 3), (r * 0.6, r * 3.5)], "glass", sides=8, cap_bottom=False, cap_top=False)
                    k.lathe(w((x + r, 0, z + 0.013 + r * 3.5)), [(r * 0.66, 0), (r * 0.66, 0.03)], "plastic", pick([(0.6, 0.1, 0.08), (0.6, 0.5, 0.1)]), sides=8, cap_bottom=False)
                    x += r * 2 + 0.02
                elif kind == 1:  # boxes
                    bw = rnd(0.12, 0.25)
                    bh = rnd(0.12, (h - 0.15) / 4 - 0.05)
                    with k.atlas("props", pick(["posters", "styro", "crate", "newspaper", "red_pad"])):
                        k.box(w((x + bw / 2, 0, z + 0.013 + bh / 2)), (bw, d * 0.8, bh), "props", (0.5, 0.5, 0.5), yaw=yaw, faces=["+z", "-y", "+y", "-x", "+x"])
                    x += bw + 0.02
                elif kind == 2:  # tins
                    r = 0.04
                    for j in range(2):
                        k.lathe(w((x + r, 0, z + 0.013 + j * 0.11)), [(r, 0.0), (r, 0.1)], "plastic", pick([(0.6, 0.15, 0.1), (0.15, 0.3, 0.5), (0.6, 0.55, 0.2)]), sides=8, cap_bottom=False)
                    x += r * 2 + 0.02
                else:  # bags of dried goods
                    bw = rnd(0.15, 0.25)
                    k.lathe(w((x + bw / 2, 0, z + 0.013)), [(bw / 2, 0), (bw / 2 * 1.05, 0.08), (bw / 2 * 0.7, 0.18), (0.02, 0.22)], "canvas", pick([(0.6, 0.5, 0.35), (0.5, 0.15, 0.1), (0.55, 0.55, 0.5)]), sides=7, cap_bottom=False)
                    x += bw + 0.02
    k.collider(w((0, 0, h / 2)), (w_, d, h), yaw, "wood")


def fire_escape(k, x0, x1, y, floors, z_first=4.0, floor_h=3.0, facing=1, ladder_to_ground=False):
    """Steel balconies with grating floors and stairs between them on a back facade."""
    d = 1.2 * facing
    tint = (0.18, 0.18, 0.17)
    for f in range(floors):
        z = z_first + f * floor_h
        k.box(((x0 + x1) / 2, y + d / 2, z), (x1 - x0, abs(d), 0.05), "grate", uv_scale=1.0)
        for xx in np.arange(x0, x1 + 0.01, 0.12):
            k.cyl((xx, y + d, z), (xx, y + d, z + 1.0), 0.008, "paint_metal", tint, sides=3, caps=False)
        k.cyl((x0, y + d, z + 1.0), (x1, y + d, z + 1.0), 0.025, "paint_metal", tint, sides=6)
        k.cyl((x0, y + d, z + 0.05), (x1, y + d, z + 0.05), 0.02, "paint_metal", tint, sides=6)
        for xx in (x0, x1):
            k.cyl((xx, y, z + 1.0), (xx, y + d, z + 1.0), 0.025, "paint_metal", tint, sides=6)
            k.tube([(xx, y, z - 0.9), (xx, y + d, z - 0.02)], 0.02, "paint_metal", tint, sides=5)
        if f < floors - 1:
            # stair to the next floor, along x
            sx0, sx1 = x0 + 0.3, x0 + 0.3 + floor_h * 0.9
            k.tube([(sx0, y + d * 0.5, z), (sx1, y + d * 0.5, z + floor_h)], 0.02, "paint_metal", tint, sides=5)
            for i in range(12):
                t = (i + 0.5) / 12
                k.box((sx0 + (sx1 - sx0) * t, y + d * 0.5, z + floor_h * t), (0.22, abs(d) * 0.7, 0.03), "grate")
    if ladder_to_ground:
        xl = x1 - 0.4
        for s in (-0.2, 0.2):
            k.cyl((xl + s, y + d * 0.8, 1.8), (xl + s, y + d * 0.8, z_first), 0.02, "paint_metal", tint, sides=5)
        for zz in np.arange(1.9, z_first, 0.3):
            k.cyl((xl - 0.2, y + d * 0.8, zz), (xl + 0.2, y + d * 0.8, zz), 0.012, "paint_metal", tint, sides=4)


def water_tank(k, pos):
    x, y, z = pos
    for dx in (-0.6, 0.6):
        for dy in (-0.6, 0.6):
            k.box((x + dx, y + dy, z + 0.5), (0.1, 0.1, 1.0), "rust")
    k.box((x, y, z + 1.02), (1.5, 1.5, 0.05), "rust")
    k.lathe(np.array((x, y, z + 1.05)), [(0.8, 0), (0.8, 1.6), (0.6, 1.8), (0.0, 1.9)], "rust", sides=16)


def antenna(k, pos, h=3.0):
    x, y, z = pos
    k.cyl((x, y, z), (x, y, z + h), 0.02, "galv", sides=4)
    for i in range(5):
        zz = z + h * 0.5 + i * 0.25
        w_ = 0.8 - i * 0.12
        k.cyl((x - w_, y, zz), (x + w_, y, zz), 0.008, "galv", sides=3, caps=False)
    k.tube([(x, y, z + h * 0.8), (x + 2.0, y + 1.0, z)], 0.004, "galv", sides=3)


def potted_plant(k, pos, size=1.0):
    x, y, z = pos
    k.lathe(np.array(pos), [(0.14 * size, 0), (0.2 * size, 0.35 * size), (0.22 * size, 0.38 * size), (0.0, 0.36 * size)], "plastic", (0.45, 0.2, 0.12), sides=10)
    for i in range(7):
        a = i / 7 * 6.28 + rnd(-0.3, 0.3)
        tip = (x + math.cos(a) * 0.45 * size, y + math.sin(a) * 0.45 * size, z + rnd(0.7, 1.1) * size)
        mid = (x + math.cos(a) * 0.2 * size, y + math.sin(a) * 0.2 * size, z + 0.7 * size)
        k.tube([(x, y, z + 0.35 * size), mid, tip], 0.03 * size, "canvas", (0.15, 0.3, 0.12), sides=4)


def mahjong_table(k, pos):
    x, y, z = pos
    k.box((x, y, z + 0.72), (0.9, 0.9, 0.06), "canvas", (0.1, 0.35, 0.2))
    for dx in (-0.4, 0.4):
        for dy in (-0.4, 0.4):
            k.box((x + dx, y + dy, z + 0.35), (0.05, 0.05, 0.7), "darkwood")
    for side in range(4):
        R = rot_z(side * 90)
        for i in range(10):
            p = np.array((x, y, z + 0.765)) + R @ np.array([-0.3 + i * 0.065, -0.32, 0])
            k.box(p, (0.03, 0.022, 0.04), "plastic", (0.6, 0.6, 0.55), R=R)
        chair(k, np.array((x, y, z)) + R @ np.array([0, -0.75, 0]), side * 90 + 180)
