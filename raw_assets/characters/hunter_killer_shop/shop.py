"""Parts bin for the HK-09, HK-09F and HK-12, on top of the Ravager's forge.

`forge.py` (hunter_killer_ravager) lays everything out in millimetres and makes
the dense master and the game mesh from the same calls. This adds the parts a
soldier's armour, an aircraft and a tank are made of. Nothing here is a
decoration: each one is a way of holding, turning, sealing or feeding something.
"""

import sys
from math import cos, pi, radians, sin
from pathlib import Path

import numpy as np
from mathutils import Matrix
from mathutils import Vector as V

HERE = Path(__file__).resolve().parent
sys.path.append(str(HERE.parent / "hunter_killer_ravager"))
import forge as f
from forge import (  # noqa: F401  (the machines import the forge through here)
    IDENTITY, W, X, Y, Z, add, at, basis, beam, blend, bolt, box, bricks, coil, cyl, disk, flank, hexes, hinge,
    hold, hose, inset, joint, limb, loft, outline, oval, plate, ram, resample, ring, rot, rounded, segments, shell,
    shift, skin, spline, sweep, tendon, tube, turned, unit,
)
from shapely.geometry import LineString, Polygon
from shapely.ops import unary_union


def start(high, scale=1.0, seed=9):
    f.GROUND, f.SCALE = 0.0, scale
    f.begin(high)
    f.rng = np.random.default_rng(seed)


def on(side):
    """What follows is written for the left and mirrored when `side` is -1."""
    f.side = side


def twin(m):
    """A frame that isn't square to the machine (a turned head), as `on(-1)`
    needs it: the forge mirrors in the machine's axes, not the frame's."""
    if f.side > 0:
        return m
    flip = Matrix.Diagonal((-1, 1, 1, 1))
    return flip @ m @ flip


# ------------------------------------------------------------------ sections


def ibeam(w, d, web, flange, r=0.0):
    """Outline of an I-section: `w` across the flanges, `d` deep. Cut like the
    shank of a connecting rod, with drafted flanks."""
    a, b, t, k = w / 2, d / 2, web / 2, flange
    return [(-a, -b), (a, -b), (a, -b + k), (t, -b + k * 1.7), (t, b - k * 1.7), (a, b - k), (a, b), (-a, b), (-a, b - k), (-t, b - k * 1.7), (-t, -b + k * 1.7), (-a, -b + k)]


def rod(rows, mat, edge=1.6):
    """Forged I-section shank. rows: z, x, y, width, depth, web, flange"""
    skin([[(x + i, y + j, z) for i, j in ibeam(w, d, t, k)] for z, x, y, w, d, t, k in rows], mat, edge)


def spar(rows, mat, edge=2.0, smooth=False):
    """A blade in section: a long keel in front, flat flanks, a narrow back.
    rows: z, x, y of the keel, half width, depth, how far back the widest is"""
    out = []
    for z, x, y, w, d, k in rows:
        out.append([(x, y, z), (x + w, y + d * k, z), (x + w * 0.62, y + d, z), (x - w * 0.62, y + d, z), (x - w, y + d * k, z)])
    skin(out, mat, edge, smooth)


def foil(rows, mat, edge=0, n=18, thick=0.12, camber=0.02):
    """A wing or a fin, station by station.
    rows: leading edge point, chord vector, up vector, thickness ratio (or None)"""
    n = n if f.hi else max(4, n // 3)
    t = 0.5 - 0.5 * np.cos(np.linspace(0, pi, n + 1))
    half = 5 * (0.2969 * np.sqrt(t) - 0.126 * t - 0.3516 * t**2 + 0.2843 * t**3 - 0.1036 * t**4)
    line = 4 * camber * t * (1 - t)
    loop = [(a, c + b) for a, b, c in zip(t, half, line)] + [(a, c - b) for a, b, c in list(zip(t, half, line))[-2:0:-1]]
    rings = []
    for le, chord, up, ratio in rows:
        le, chord, up = V(le), V(chord), V(up).normalized()
        k = thick if ratio is None else ratio
        c = chord.length
        mid = 0.0
        rings.append([le + chord * a + up * (c * (mid + b * k if True else 0)) for a, b in loop])
    skin(rings, mat, edge, True)


def tubeform(rows, mat, n=36, edge=0, power=2.0, cap=True):
    """A fuselage: superelliptic hoops. rows: z, x, y, half width, half depth[, power]"""
    k = n if f.hi else max(8, round(n / 3))
    out = []
    for row in rows:
        z, x, y, a, b = row[:5]
        p = row[5] if len(row) > 5 else power
        hoop = []
        for i in range(k):
            q = 2 * pi * i / k
            s, c = sin(q), -cos(q)
            hoop.append((x + a * np.sign(s) * abs(s) ** (2 / p), y + b * np.sign(c) * abs(c) ** (2 / p), z))
        out.append(hoop)
    skin(out, mat, edge, True)


# ------------------------------------------------------------------ fixings


def dome(p, n, r, h, mat, k=10):
    """A pressed rivet head."""
    if not f.hi:
        return
    p, n = V(p), V(n).normalized()
    turned(p - n * 0.5, n, [(0, r), (h * 0.55 + 0.5, r * 0.86), (h + 0.5, r * 0.42)], mat, 0, k)


def rivets(path, step, r, mat, normal=None, h=None, surf=None, away=(0, 0, 0), lift=0.0):
    """A row of rivets at an even pitch. `path` in the current frame, or in a
    plate's own coordinates when `surf` is given."""
    if not f.hi:
        return
    p = np.array([tuple(q) for q in path], float)
    s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])
    n = max(1, round(s[-1] / step))
    q = np.linspace(0, s[-1], n + 1)
    pts = np.stack([np.interp(q, s, p[:, i]) for i in range(p.shape[1])], 1)
    for i, x in enumerate(pts):
        if surf is not None:
            w, d = at(surf, x[0], x[1], lift, away)
            keep, f.base = f.base, IDENTITY
            dome(w, d, r, h or r * 0.55, mat)
            f.base = keep
        else:
            d = normal(V(x)) if callable(normal) else normal
            dome(x, d, r, h or r * 0.55, mat)


def bead(path, r, mat="weld", pitch=5.0):
    """A weld: overlapping coins of metal laid down by hand, never quite even."""
    p = np.array([tuple(q) for q in path], float)
    length = np.linalg.norm(np.diff(p, axis=0), axis=1).sum()
    if not f.hi:
        return
    n = max(4, int(length / pitch * 4))
    line = spline(p, n)
    s = np.linspace(0, length, n + 1)
    saw = (s / pitch) % 1.0
    radius = r * (0.80 + 0.28 * np.sin(pi * saw) ** 0.6) * (1 + f.rng.uniform(-0.05, 0.05, n + 1))
    tube(line, radius, mat, 10)


def rim(poly_points, surf, away, r, mat="weld", height=0.0, pitch=5.0, closed=True, part=(0, 1)):
    """A weld run round the outline of a plate."""
    if not f.hi:
        return
    pts = np.array([tuple(q) for q in poly_points], float)
    if closed:
        pts = np.vstack([pts, pts[:1]])
    line = LineString(pts)
    n = max(8, int(line.length / 12))
    out = []
    for i in range(int(n * part[0]), int(n * part[1]) + 1):
        q = line.interpolate(i / n, normalized=True)
        out.append(at(surf, q.x, q.y, height, away)[0])
    keep, f.base = f.base, IDENTITY
    bead(out, r, mat, pitch)
    f.base = keep


def nut(p, axis, r, h=None, mat="steel", washer="joint"):
    """A hexagon nut on its washer, with the stud through it. Kept in the game
    mesh when it's big enough to break an outline."""
    p, axis = V(p), V(axis).normalized()
    h = h or r * 0.9
    if f.hi:
        disk(p - axis, axis, r * 1.45, 2.4 + 1, washer, 0.6, 24)
        turned(p + axis * 1.4, axis, [(0, r), (h, r)], mat, 1.0, 6)
        disk(p + axis * h, axis, r * 0.52, h * 0.45, "steel", 0.6, 14)
    elif r >= 11:
        turned(p, axis, [(0, r), (h * 1.2, r)], mat, 0, 6)


def clamp(p, axis, r, w, mat="joint", ear=None):
    """A split collar with its ear and screw."""
    p, axis = V(p), V(axis).normalized()
    turned(p - axis * w / 2, axis, [(0, r), (w, r)], mat, 1.5, 32)
    if ear is not None and f.hi:
        e = V(ear).normalized()
        box(p + e * (r + 4), (w * 0.9, 14, 14), mat, 1.2, e.to_track_quat("Z", "X").to_matrix().to_4x4())


def louvres(c, w, h, n, mat="joint", back="void", r=IDENTITY, lean=34, depth=9, thick=2.4):
    """Slats over a dark hole, in the current frame, facing -Y before `r`."""
    m = Matrix.Translation(V(c)) @ r
    keep = f.base
    f.base = keep @ m
    box((0, depth * 0.6, 0), (w, depth, h), back, 0)
    k = n if f.hi else max(2, n // 2)
    for i in range(k):
        z = (i + 0.5) / k * h - h / 2
        box((0, 0, z), (w * 0.985, depth * 1.35, thick), mat, 0.6, rot(-lean, "X"))
    f.base = keep


def wheel(p, axis, r, w, tyre="rubber", disc="olive", hub="steel", bolts=10, dish=0.35):
    """A road wheel: rubber tyre bonded to a dished steel disc, greased hub."""
    p, axis = V(p), V(axis).normalized()
    turned(p - axis * w / 2, axis, [(0, r * 0.93), (w * 0.10, r), (w * 0.90, r), (w, r * 0.93), (w, r * 0.79), (0, r * 0.79)], tyre, 1.2, 56, True)
    d = w * dish
    turned(p - axis * w / 2, axis, [(0, r * 0.80), (w * 0.94, r * 0.80), (w * 0.94, r * 0.70), (w - d, r * 0.62), (w - d, r * 0.40), (w * 0.98, r * 0.33), (w * 0.98, 0.5)], disc, 1.6, 48)
    turned(p + axis * (w * 0.46), axis, [(0, r * 0.30), (w * 0.16, r * 0.30), (w * 0.22, r * 0.24), (w * 0.22, 0.5)], hub, 1.2, 32)
    if f.hi:
        u, v, _ = basis(axis)
        for i in range(bolts):
            q = 2 * pi * i / bolts
            nut(p + axis * (w * 0.5 - d) + (u * cos(q) + v * sin(q)) * r * 0.51, axis, r * 0.055, None, hub)
        disk(p + axis * (w * 0.68), axis, r * 0.09, 4, "brass", 0.8, 6)


def bellows(a, b, r, folds, mat="rubber", bite=0.13):
    """A gaiter over a joint that has to bend."""
    a, b = V(a), V(b)
    d = b - a
    n = folds * 2 if f.hi else 2
    rows = [(d.length * i / n, r * (1 if i % 2 else 1 - bite) if f.hi else r * 0.97) for i in range(n + 1)]
    turned(a, d, rows, mat, 0 if not f.hi else 1.4, 40)


def grab(a, b, out, r=6.0, mat="joint"):
    """A bent-rod handle."""
    a, b, o = V(a), V(b), V(out)
    d = (b - a) * 0.12
    path = [a, a + o * 0.75, a + o + d * 0.7, b + o - d * 0.7, b + o * 0.75, b]
    hose(path, r, mat)


def lens(p, axis, r, eye="ember", housing="joint", depth=22, rings=3, glow="core", stand=0.0):
    """Camera glass: a stepped barrel, a deep iris and a small hot centre."""
    p, axis = V(p), V(axis).normalized()
    turned(p - axis * depth, axis, [(0, r * 1.28), (depth + 3 + stand, r * 1.28), (depth + 5 + stand, r * 1.20), (depth + 5 + stand, r), (depth - 2, r * 0.94), (depth - 6, r * 0.5), (depth - 6, 0.4)], housing, 0.8, 48)
    if f.hi:
        for i in range(rings):
            k = r * (0.94 - i * 0.16)
            turned(p + axis * (-3 - i * 2.4), axis, [(0, k), (1.6, k), (1.6, k - r * 0.06), (0, k - r * 0.06)], "joint" if i % 2 else "lens", 0.3, 48, True)
    disk(p - axis * 5, axis, r * 0.72, 2.0, "lens", 0.3, 40)
    disk(p - axis * 3.4, axis, r * 0.46, 1.6, eye, 0.3, 32)
    disk(p - axis * 2.2, axis, r * 0.20, 1.6, glow, 0.2, 20)


def bank(polys):
    """Union of outlines, for cutting vents and hatches out of a plate."""
    return unary_union([Polygon(p) for p in polys])


def field(fn):
    """A surface (a, b) -> world points, from a scalar function on the current frame."""
    m = np.array(f.base)

    def surf(a, b):
        a, b = np.asarray(a, float), np.asarray(b, float)
        p = fn(a, b)
        p = np.stack(np.broadcast_arrays(*p), -1)
        return p @ m[:3, :3].T + m[:3, 3]

    return surf


def inside(p=(0, 0, 0)):
    return tuple(f.base @ V(p))


def fasten(surf, points, r, away, lift, kind=None):
    """Screws, set into a plate at its own coordinates."""
    if not f.hi:
        return
    keep, f.base = f.base, IDENTITY
    for a, b in points:
        p, n = at(surf, a, b, lift, away)
        (kind or bolt)(p, n, r)
    f.base = keep


def rad(d):
    return radians(d)


# ------------------------------------------------------------------ honed plate


def honed(points, surf, thick, bevel, mat, away=(0, 0, 0), edge="ground", lip=2.5, seat=0.0, weights=None, corner=0, keen=None, cuts=(), grid=None, step=None, nick=0.35):
    """A plate brought to an edge on a wheel: flat face, a wide bright bevel
    down to a thin lip. `keen(a, b)` says where the outline is honed; elsewhere
    the bevel is there but black. The bevel is in the game mesh too, because
    that's the part that catches the light."""
    poly = rounded(points, corner)
    ab0 = np.array(poly.exterior.coords)
    sign = f.facing(surf, ab0, away)
    top = inset(poly, bevel)
    fine, line = (grid or 11, step or 7) if f.hi else (grid and grid * 5 or 62, step and step * 5 or 62)
    crown = resample(top.exterior, line)
    n = len(crown)
    prev, nxt = np.roll(crown, 1, 0), np.roll(crown, -1, 0)
    d = unit(nxt - prev)
    ccw = 1 if Polygon(crown).exterior.is_ccw else -1
    out = np.stack([d[:, 1], -d[:, 0]], 1) * ccw
    corner_ = np.clip(np.abs((unit(crown - prev) * d).sum(1)), 0.42, 1)
    out = out / corner_[:, None]
    brim = crown + out * bevel
    if f.hi and nick:
        # Used edges: a chip here and there, never a pattern
        hurt = (f.rng.random(n) < 0.05 * nick / 0.35) * f.rng.uniform(0.10, nick, n)
        brim = crown + out * bevel * (1 - hurt)[:, None]
    nr = lambda q: f.normals(surf, q) * sign
    ring_ = lambda q, h: surf(q[:, 0], q[:, 1]) + nr(q) * h
    w = weights or (f.part if isinstance(f.part, dict) else {f.part: 1.0})
    tone = f.rng.random()

    def put(vs, fs, m, sm, ab, e):
        t = np.stack([np.full(len(vs), tone), np.full(len(vs), e)], 1)
        add(vs, fs, m, 0, sm, ab, t, {b: np.full(len(vs), float(x)) for b, x in w.items()}, True)

    # The face
    body = top.buffer(-fine * 0.45)
    inner = []
    if not body.is_empty:
        x0, y0, x1, y1 = body.bounds
        for j, y in enumerate(np.arange(y0 + fine * 0.25, y1, fine)):
            for x in np.arange(x0 + fine * 0.25, x1, fine):
                q = (x + (fine * 0.5 if j % 2 else 0), y)
                if body.contains(f.Point(q)):
                    inner.append(q)
    flat = np.vstack([crown, np.array(inner).reshape(-1, 2)])
    co, _, tri, *_ = f.delaunay_2d_cdt([V(q) for q in flat], [(i, (i + 1) % n) for i in range(n)], [], 1, 1e-4)
    flat = np.array([tuple(c) for c in co])
    put(ring_(flat, seat + thick), [tuple(t) for t in tri], mat, True, flat, 0.0)
    # The bevel, side by side with its neighbours but not sharing their shading
    a, b = ring_(crown, seat + thick), ring_(brim, seat + lip)
    sharp, dull = [], []
    for i in range(n):
        k = (i + 1) % n
        mid = (brim[i] + brim[k]) / 2
        (sharp if keen is None or keen(*mid) else dull).append((i, k, n + k, n + i))
    for fs, m in ((sharp, edge), (dull, mat)):
        if fs:
            put(np.vstack([a, b]), fs, m, True, np.vstack([crown, brim]), 0.6)
    # The wall under the lip, and the back
    c = ring_(brim, seat)
    put(np.vstack([b, c]), [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)], mat, False, np.vstack([brim, brim]), 0.0)
    if f.hi:
        back = f.delaunay_2d_cdt([V(q) for q in brim], [(i, (i + 1) % n) for i in range(n)], [], 1, 1e-4)
        if len(back[0]) == n:
            put(c, [tuple(reversed(t)) for t in back[2]], "void", False, brim, 0.0)
    return poly


def seam(surf, path, away, r=1.6, height=0.0, mat="void"):
    """A scribed line or the shadow gap between two plates."""
    if not f.hi:
        return
    line = LineString(path)
    n = max(2, int(line.length / 9))
    pts = [at(surf, *line.interpolate(i / n, normalized=True).coords[0], height, away)[0] for i in range(n + 1)]
    keep, f.base = f.base, IDENTITY
    tube(pts, r, mat, 6)
    f.base = keep


def held():
    return f.part if isinstance(f.part, dict) else {f.part: 1.0}


def cover(points, surf, thick, mat, away=(0, 0, 0), corner=8, rim=3.0, **kw):
    """shell(), for something two bones share."""
    kw.setdefault("weights", held())
    return shell(points, surf, thick, mat, away, corner, rim, **kw)


def scythe(ctrl, up, height, thick, mat="black", edge="ground", hone=0.42, taper=(1.0, 0.12), n=26, low=6, bow=1.0):
    """A blade swept along a curve: spine at the top, honed along the bottom.
    `height` and `thick` in mm, `taper` how much is left at either end."""
    m = n if f.hi else low
    p = spline(ctrl, m)
    t, u, v = sweep(p, up)
    k = np.linspace(0, 1, m + 1)
    grow = np.interp(k, [0, 0.18, 0.5, 1], [taper[0], 1, 1 - (1 - taper[1]) * 0.22, taper[1]])
    hs = height * grow
    ts = thick * np.maximum(grow, 0.35)
    # v is out of the body or into it; make it out
    mid = p.mean(0)
    if v[m // 2] @ (p[m // 2] - mid) < 0:
        v = -v
    row = lambda a, b: p + u * (hs * a)[:, None] + v * (ts * b)[:, None]
    ridge, shoulder, brim = row(0.5, 0.18), row(-0.5 + hone, 0.5), row(-0.5, 0.0)
    if f.hi:
        nicked = (f.rng.random(m + 1) < 0.10) * f.rng.uniform(0.02, 0.07, m + 1)
        brim = brim + u * (hs * nicked)[:, None]
    behind, back = row(-0.5 + hone * 0.8, -0.5), row(0.5, -0.35)
    # In three skins, so the hone stays crisp against the face
    def strip(rows, m_, smooth=True):
        c = len(rows)
        vs = np.stack(rows, 1).reshape(-1, 3)
        fs = [(i * c + j, i * c + j + 1, (i + 1) * c + j + 1, (i + 1) * c + j) for i in range(m) for j in range(c - 1)]
        add(vs, fs, m_, 0, smooth)
    strip([back, ridge, shoulder], mat, False)
    strip([shoulder, brim], edge)
    strip([brim, behind, back], mat, False)
    for i in (0, -1):
        add(np.stack([ridge[i], shoulder[i], brim[i], behind[i], back[i]]), [(0, 1, 2, 3, 4)], mat, 0, False)
    return p


def chain(ctrl, r, wire, mat="steel"):
    """Welded links, each turned a quarter from the last."""
    pitch = r * 2 - wire * 0.6
    length = np.linalg.norm(np.diff(spline(ctrl, 24), axis=0), axis=1).sum()
    n = max(2, round(length / pitch))
    p = spline(ctrl, n)
    if not f.hi:
        tube(p[:: max(1, n // 4)], wire * 1.6, mat, 4)
        return
    t, u, v = sweep(p)
    for i in range(n):
        c = (p[i] + p[i + 1]) / 2
        a = u[i] if i % 2 else v[i]
        link = [c + t[i] * cos(q) * r + a * sin(q) * r * 0.62 for q in np.linspace(0, 2 * pi, 17)]
        tube(link, wire, mat, 8)
