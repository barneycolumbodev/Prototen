"""Shop tools for the HK Mk 50: wire muscle, tiled armour and hard castings.

Millimetres in, metres out. Everything is authored for the left (+X) side and
mirrored in `add`. One call makes either the dense master (`hi`) or the game
mesh, so the two always agree.

Three attributes travel with every vertex and drive the finish:
  Rest  rest position in metres, for noise that sticks to the part when posed
  Plan  the maker's own 2D coordinates in mm: round and along a wire, or the
        flattened outline of a plate (stencils are placed in these)
  Tone  x: a random number per wire or tile, y: 1 on a broken edge
"""

from collections import defaultdict
from math import cos, pi, radians, sin

import bpy  # Provides bmesh and mathutils when using the standalone bpy wheel.

# isort: split
import bmesh
import numpy as np
from mathutils import Matrix
from mathutils import Vector as V
from mathutils.geometry import delaunay_2d_cdt
from shapely.geometry import Point, Polygon
from shapely.ops import unary_union

from cable import BRIGHT, FIBRE, STRANDS, TENDON

IDENTITY = Matrix.Identity(4)
X, Y, Z = V((1, 0, 0)), V((0, 1, 0)), V((0, 0, 1))

# The body is drawn standing on z = GROUND, then set down and enlarged.
GROUND, SCALE = 116.0, 1.1
hi = True
joints = {}
batches = {}
base = IDENTITY
part = ""
side = 1
rng = np.random.default_rng(50)


class Batch:
    def __init__(self):
        self.v, self.f, self.s, self.plan, self.tone, self.w = [], [], [], [], [], []
        self.n = 0


def begin(high):
    global hi, joints, batches, rng
    hi = high
    joints = {}
    batches = defaultdict(Batch)
    rng = np.random.default_rng(50)


def rot(deg, axis):
    return Matrix.Rotation(radians(deg), 4, axis)


def shift(x=0, y=0, z=0):
    return Matrix.Translation((x, y, z))


def limb(a, b, front=(0, -1, 0)):
    """A frame at `a` whose -Z runs to `b`, -Y towards `front`."""
    a, b = V(a), V(b)
    z = (a - b).normalized()
    x = z.cross(V(front)).normalized() * 1
    y = z.cross(x)
    m = Matrix((x, y, z)).transposed().to_4x4()
    m.translation = a
    return m


def hold(bone, mat=IDENTITY):
    """What follows is made in `mat` and carried by `bone`, or shared: {bone: weight}."""
    global base, part
    base, part = mat, bone


def joint(name, at, parent=None):
    p = V(at)
    joints[name] = (V((p.x * side, p.y, p.z - GROUND)) * 0.001 * SCALE, parent)


def add(vs, fs, mat, edge=0.0, smooth=True, plan=None, tone=None, weights=None, world=False):
    """`weights`: {bone: array over vs}. Defaults to the current part, rigid."""
    vs = np.asarray(vs, dtype=float).reshape(-1, 3)
    if not world:
        m = np.array(base)
        vs = vs @ m[:3, :3].T + m[:3, 3]
    if side < 0:
        vs = vs * (-1, 1, 1)
    b = batches[mat, edge if hi else 0.0]
    n = len(vs)
    b.v.append((vs - (0, 0, GROUND)) * 0.001 * SCALE)
    b.f.extend(tuple(b.n + i for i in f) for f in fs)
    if isinstance(smooth, bool):
        b.s.extend([smooth] * len(fs))
    else:
        b.s.extend(smooth)
    plan = np.zeros((n, 2)) if plan is None else np.asarray(plan, dtype=float).reshape(-1, 2) * (side, 1)
    b.plan.append(plan)
    if tone is None:
        tone = np.tile((rng.random(), 0.0), (n, 1))
    b.tone.append(np.asarray(tone, dtype=float).reshape(-1, 2))
    held = part if isinstance(part, dict) else {part: 1.0}
    b.w.append((n, weights or {k: np.full(n, x) for k, x in held.items()}))
    b.n += n


# ------------------------------------------------------------------ castings


def skin(rings, mat, edge=0, smooth=False, loop=False, **kw):
    k, n = len(rings), len(rings[0])
    fs = [
        (j * n + i, j * n + (i + 1) % n, ((j + 1) % k) * n + (i + 1) % n, ((j + 1) % k) * n + i)
        for j in range(k - 1 + loop)
        for i in range(n)
    ]
    sm = [smooth] * len(fs)
    if not loop:
        fs.extend([tuple(reversed(range(n))), tuple(range((k - 1) * n, k * n))])
        sm.extend([False, False])
    add([tuple(p) for row in rings for p in row], fs, mat, edge, sm, **kw)


def outline(w, d, c):
    a, b = w * 0.5, d * 0.5
    c = min(a * 0.95, b * 0.95, c)
    if not c:
        return [(-a, -b), (a, -b), (a, b), (-a, b)]
    return [(-a + c, -b), (a - c, -b), (a, -b + c), (a, b - c), (a - c, b), (-a + c, b), (-a, b - c), (-a, -b + c)]


def loft(rows, mat, edge=4, smooth=False):
    """rows: height, x, y, width, depth, corner cut"""
    skin([[(x + i, y + j, z) for i, j in outline(w, d, c)] for z, x, y, w, d, c in rows], mat, edge, smooth)


def oval(rows, mat, n=28, edge=0):
    """rows: height, x, y, half width, half depth"""
    n = n if hi else max(8, n // 3)
    skin(
        [[(x + a * sin(2 * pi * i / n), y - b * cos(2 * pi * i / n), z) for i in range(n)] for z, x, y, a, b in rows],
        mat,
        edge,
        True,
    )


def box(p, size, mat, edge=2, r=IDENTITY, cut=0):
    w, d, h = size
    skin([[V(p) + r.to_3x3() @ V((x, y, z)) for x, y in outline(w, d, cut)] for z in [-h / 2, h / 2]], mat, edge)


def plate(points, depth, thick, mat, edge=4, spread=1, across=False):
    u, v = (sum(q[i] for q in points) / len(points) for i in (0, 1))

    def layer(t):
        row = []
        for x, z in points:
            y = depth(x, z) if callable(depth) else depth
            if t:
                x, z = u + (x - u) * spread, v + (z - v) * spread
            row.append((y - t, x, z) if across else (x, y + t, z))
        return row

    skin([layer(0), layer(thick)], mat, edge)


def flank(points, depth, thick, mat, edge=4, spread=1):
    plate(points, depth, thick, mat, edge, spread, True)


def beam(a, b, w, d, mat, edge=2, cut=0, hint=Y, end=1):
    axis = (V(b) - V(a)).normalized()
    u = V(hint).cross(axis).normalized()
    v = axis.cross(u)
    skin(
        [[V(p) + (u * x + v * y) * s for x, y in outline(w, d, cut)] for p, s in [(a, 1), (b, end)]],
        mat,
        edge,
    )


def basis(vec):
    w = V(vec).normalized()
    u = w.cross(Z if abs(w.z) < 0.95 else Y).normalized()
    return u, w.cross(u), w


def segments(r, n):
    if hi or n <= 4:
        return n
    if n <= 6:
        return 6
    return min(n, 14 if r >= 60 else 10 if r >= 34 else 8 if r >= 18 else 6 if r >= 8 else 5)


def turned(p, axis, profile, mat, edge=1, n=32, loop=False, exact=0):
    n = exact if exact and not hi else segments(max(r for t, r in profile), n)
    u, v, w = basis(axis)
    ring = [u * cos(2 * pi * i / n) + v * sin(2 * pi * i / n) for i in range(n)]
    skin([[V(p) + w * t + d * r for d in ring] for t, r in profile], mat, edge, n > 8 or not hi, loop)


def cyl(a, b, r, mat, edge=1, n=24, r2=None):
    axis = V(b) - V(a)
    turned(a, axis, [(0, r), (axis.length, r if r2 is None else r2)], mat, edge, n)


def ring(p, axis, r, inner, h, mat, edge=1, n=48):
    turned(p, axis, [(0, r), (h, r), (h, inner), (0, inner)], mat, edge, n, True)


def disk(p, axis, r, h, mat, edge=1, n=32):
    cyl(p, V(p) + V(axis).normalized() * h, r, mat, edge, n)


def bolt(p, axis, r=8):
    if not hi:
        return
    p, axis = V(p), V(axis).normalized()
    disk(p - axis * 1.5, axis, r * 1.25, 2, "void", 0.5, 16)
    disk(p, axis, r, 2.6, "nickel", 0.55, 20)
    disk(p + axis * 2.2, axis, r * 0.56, 0.6, "void", 0.2, 6)


def hinge(p, axis, r, cap="ablator", depth=1.0):
    p, axis = V(p), V(axis).normalized()
    d = depth
    disk(p - axis * 12 * d, axis, r, 18 * d, "joint", 2)
    disk(p + axis * 5 * d, axis, r * 0.84, 8 * d, "steel", 1.6)
    disk(p + axis * 12 * d, axis, r * 0.70, 5 * d, "void", 1)
    disk(p + axis * 15 * d, axis, r * 0.58, 8 * d, cap, 1.6, 24)
    if hi:
        ring(p + axis * 22 * d, axis, r * 0.40, r * 0.30, 2.5, "nickel", 0.6, 32)
        disk(p + axis * 22 * d, axis, r * 0.2, 4, "joint", 0.8, 6)
        u, v, _ = basis(axis)
        for i in range(8):
            a = i * pi / 4
            bolt(p + axis * 12.5 * d + (u * cos(a) + v * sin(a)) * r * 0.765, axis, r * 0.052)


def ram(a, b, r=22, body="steel"):
    """A hydraulic cylinder: barrel, gland nut, chrome rod, eyes at both ends."""
    a, b = V(a), V(b)
    d = b - a
    cyl(a, a + d * 0.60, r, body, 2)
    cyl(a + d * 0.57, a + d * 0.67, r * 1.14, "joint", 1.5)
    cyl(a + d * 0.66, b, r * 0.60, "chrome", 1)
    if hi:
        for t, m in [(0.06, "joint"), (0.12, "nickel"), (0.50, "brass"), (0.645, "steel")]:
            cyl(a + d * t, a + d * (t + 0.025), r * 1.12, m)


def coil(a, b, r, turns, wire=5.0, rod=0.42):
    """A preloaded spring over its rod: what throws the punch."""
    a, b = V(a), V(b)
    u, v, w = basis(b - a)
    d = b - a
    cyl(a, b, r * rod, "chrome", 0.5, 16)
    cyl(a - w * 3, a + w * 16, r * 1.12, "joint", 2)
    cyl(b - w * 16, b + w * 3, r * 1.12, "joint", 2)
    if not hi:
        cyl(a + w * 14, b - w * 14, r, "steel", 0, 8)
        return
    n = int(turns * 20)
    path = []
    for i in range(n + 1):
        t = i / n
        q = 2 * pi * turns * t
        path.append(a + d * (0.04 + 0.92 * t) + (u * cos(q) + v * sin(q)) * (r - wire))
    tube(path, wire, "steel", 8)


# ------------------------------------------------------------------ curves


def spline(ctrl, n):
    """n+1 points at even spacing along a centripetal-ish Catmull-Rom."""
    p = np.array([tuple(c) for c in ctrl], dtype=float)
    if len(p) == 2:
        return p[0] + (p[1] - p[0]) * np.linspace(0, 1, n + 1)[:, None]
    p = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]])
    out = []
    for a, b, c, d in zip(p, p[1:], p[2:], p[3:], strict=False):
        t = np.linspace(0, 1, 24, endpoint=False)[:, None]
        out.append(b + 0.5 * t * ((c - a) + t * ((2 * a - 5 * b + 4 * c - d) + t * (3 * b - a - 3 * c + d))))
    path = np.vstack([*out, p[-2:-1]])
    s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))])
    q = np.linspace(0, s[-1], n + 1)
    return np.stack([np.interp(q, s, path[:, i]) for i in range(3)], 1)


def unit(a):
    return a / np.maximum(np.linalg.norm(a, axis=-1, keepdims=True), 1e-9)


def sweep(path, hint=None):
    """Tangent, side and up vectors along a path, twist free or held to a hint."""
    path = np.asarray(path, dtype=float)
    t = unit(np.gradient(path, axis=0))
    if hint is not None:
        h = np.asarray(tuple(hint), dtype=float)
        u = unit(h - t * (t @ h)[:, None])
    else:
        first = np.array(tuple(basis(t[0])[0]))
        u = np.empty_like(t)
        for i, d in enumerate(t):
            first = first - d * (first @ d)
            first = first / np.linalg.norm(first)
            u[i] = first
    return t, u, np.cross(t, u)


def tube_faces(m, k):
    fs = [
        (j * k + i, j * k + (i + 1) % k, (j + 1) * k + (i + 1) % k, (j + 1) * k + i)
        for j in range(m - 1)
        for i in range(k)
    ]
    return fs, [tuple(reversed(range(k))), tuple(range((m - 1) * k, m * k))]


def tube(path, r, mat, k=12, world=False, weights=None, tone=None, hint=None):
    """r: one radius or one per point."""
    path = np.array([tuple(p) for p in path], dtype=float)
    m = len(path)
    k = k if hi else min(k, 5)
    r = np.broadcast_to(np.asarray(r, dtype=float), (m,))
    _, u, v = sweep(path, hint)
    a = 2 * pi * np.arange(k) / k
    off = u[:, None] * np.cos(a)[None, :, None] + v[:, None] * np.sin(a)[None, :, None]
    vs = (path[:, None] + off * r[:, None, None]).reshape(-1, 3)
    s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))])
    plan = np.stack(np.broadcast_arrays(np.arange(k)[None] / k * 100, s[:, None]), -1)
    fs, caps = tube_faces(m, k)
    w = None if weights is None else {b: np.repeat(q, k) for b, q in weights.items()}
    t = None if tone is None else np.tile((tone, 0.0), (m * k, 1))
    add(vs, fs + caps, mat, 0, [True] * len(fs) + [False, False], plan.reshape(-1, 2), t, w, world)


def hose(ctrl, r, mat="rubber", ribs=0, weights=None, world=False):
    n = max(3, 8 * (len(ctrl) - 1)) if hi else 2 * (len(ctrl) - 1)
    path = spline(ctrl, n)
    tube(path, r, mat, 12, world, None if weights is None else blend(weights, np.linspace(0, 1, n + 1)))
    if hi and ribs:
        length = np.linalg.norm(np.diff(path, axis=0), axis=1).sum()
        rib = spline(ctrl, max(2, int(length / ribs)))
        for i in range(len(rib) - 1):
            a, b = V(rib[i]), V(rib[i + 1])
            if world or weights is not None:
                w = blend(weights, np.full(2, i / (len(rib) - 1))) if weights is not None else None
                tube([a, a.lerp(b, 0.42)], r * 1.13, "joint", 12, world, w)
            else:
                cyl(a, a.lerp(b, 0.42), r * 1.13, "joint", 0.4, 14)


def blend(w, t):
    """{bone: weight along t} from a bone name or [(t, bone), ...]"""
    if isinstance(w, str):
        return {w: np.ones(len(t))}
    out = defaultdict(lambda: np.zeros(len(t)))
    names = [b for _, b in w]
    knots = [q for q, _ in w]
    for i, b in enumerate(names):
        hat = np.zeros(len(t))
        for j, q in enumerate(t):
            if q <= knots[0]:
                hat[j] = i == 0
            elif q >= knots[-1]:
                hat[j] = i == len(names) - 1
            else:
                k = max(n for n in range(len(knots) - 1) if knots[n] <= q)
                u = (q - knots[k]) / (knots[k + 1] - knots[k])
                u = u * u * (3 - 2 * u)
                hat[j] = (1 - u) if i == k else u if i == k + 1 else 0
        out[b] = out[b] + hat
    return dict(out)


# ------------------------------------------------------------------ wire muscle


def strand_batch(paths, radii, tones, w, mat="fibre", k=6):
    """paths (n, m, 3), radii (n, m): n wires in one go."""
    n, m, _ = paths.shape
    t = unit(np.gradient(paths, axis=1))
    ref = np.where(np.abs(t[..., 2:3]) < 0.9, np.array([[[0, 0, 1.0]]]), np.array([[[0, 1.0, 0]]]))
    # one reference for the whole wire, or it would twist where the rule flips
    ref = np.broadcast_to(ref[:, m // 2 : m // 2 + 1], t.shape)
    u = unit(ref - t * (t * ref).sum(-1, keepdims=True))
    v = np.cross(t, u)
    a = 2 * pi * np.arange(k) / k
    off = u[:, :, None] * np.cos(a)[None, None, :, None] + v[:, :, None] * np.sin(a)[None, None, :, None]
    vs = paths[:, :, None] + off * radii[:, :, None, None]
    s = np.concatenate(
        [np.zeros((n, 1)), np.cumsum(np.linalg.norm(np.diff(paths, axis=1), axis=-1), axis=1)], axis=1
    )
    plan = np.stack(np.broadcast_arrays((np.arange(k) / k * 100)[None, None], s[:, :, None]), -1)
    quads, _ = tube_faces(m, k)
    q = np.array(quads)
    fs = (q[None] + (np.arange(n) * m * k)[:, None, None]).reshape(-1, 4)
    tone = np.zeros((n, m, k, 2))
    tone[..., 0] = tones[:, None, None]
    along = blend(w, np.linspace(0, 1, m))
    weights = {b: np.broadcast_to(x[None, :, None], (n, m, k)).reshape(-1) for b, x in along.items()}
    add(vs.reshape(-1, 3), [tuple(f) for f in fs.tolist()], mat, 0, True, plan.reshape(-1, 2), tone.reshape(-1, 2), weights, True)


def roped(vs, m, k, u, v, tint, weights, round_=0):
    """Game mesh of a muscle: m rows of k points with the cable tile laid on it.
    `round_`: how many tiles go round, for one that closes on itself."""
    fs = [(j * k + i, j * k + (i + 1) % k, (j + 1) * k + (i + 1) % k, (j + 1) * k + i) for j in range(m - 1) for i in range(k if round_ else k - 1)]
    plan = np.stack(np.broadcast_arrays(np.asarray(u)[None], np.asarray(v)[:, None]), -1).reshape(-1, 2) * (side, 1)
    add(vs.reshape(-1, 3), fs, "fibre", 0, True, plan, np.tile((tint, float(round_)), (m * k, 1)), weights, True)


def run(path):
    return np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))])


def fascicles(n, group):
    """Tone per wire: mostly black, with grey steel run in singly and in pairs.
    Never evenly, or a sheet of it looks like a pinstripe."""
    out = rng.uniform(0.0, 0.42, n)
    i = int(rng.integers(0, group))
    while i < n:
        for k in range(int(rng.choice([1, 1, 2, 3]))):
            if i + k < n:
                out[i + k] = rng.choice([rng.uniform(0.60, 0.76), rng.uniform(0.76, 1.0)], p=[0.62, 0.38])
        i += int(rng.integers(max(2, group // 2), group * 2))
    return out


def W(p):
    """World point from the current frame."""
    return base @ V(p)


def muscle(ctrl, r, ends, n=30, hint=X, flat=1.0, at=0.5, power=1.1, twist=0.5, w=None, group=5, bulge=0.055, seg=34, low=(8, 6)):
    """A spindle of wires. ctrl in world space. r: belly radius along the hint
    is r*flat, across it r. ends: radius at either end."""
    w = w or part
    m = seg if hi else low[1]
    path = spline(ctrl, m)
    t = np.linspace(0, 1, m + 1)
    _, u, v = sweep(path, hint)
    g = np.where(t < at, 0.5 * t / at, 0.5 + 0.5 * (t - at) / (1 - at))
    belly = np.sin(pi * g) ** power
    tip = ends[0] + (ends[1] - ends[0]) * t
    rv = tip + (r - tip) * belly
    ru = tip + (r * flat - tip) * belly
    wire = pi * (ru + rv) * 0.5 / n * 1.10
    if not hi:
        k = low[0]
        a = 2 * pi * np.arange(k) / k
        grow = 1 / cos(pi / k) ** 0.5
        vs = path[:, None] + u[:, None] * (np.cos(a)[None] * (ru + wire * 0.7)[:, None] * grow)[..., None]
        vs = vs + v[:, None] * (np.sin(a)[None] * (rv + wire * 0.7)[:, None] * grow)[..., None]
        weights = {b: np.repeat(x, k) for b, x in blend(w, t).items()}
        tiles = max(1, round(n / STRANDS))
        roped(vs, m + 1, k, np.arange(k) / k * tiles, run(path) / (2 * wire.mean() / 1.1 * 8 * (n / STRANDS / tiles)) + rng.random(), FIBRE, weights, tiles)
        return path
    phi = 2 * pi * np.arange(n)[:, None] / n + twist * (t[None] - 0.5)
    lobes = max(3, round(n / group))
    puff = 1 + bulge * np.cos(lobes * 2 * pi * np.arange(n)[:, None] / n) * belly[None]
    puff = puff * (1 + rng.uniform(-0.012, 0.012, (n, 1)) * belly[None])
    paths = path[None] + u[None] * (np.cos(phi) * ru[None] * puff)[..., None] + v[None] * (np.sin(phi) * rv[None] * puff)[..., None]
    strand_batch(paths, np.broadcast_to(wire[None], (n, m + 1)), fascicles(n, group), w)
    core(path, u, v, ru - wire * 0.9, rv - wire * 0.9, w)
    return path


def core(path, u, v, ru, rv, w, mat="void", k=12):
    a = 2 * pi * np.arange(k) / k
    vs = path[:, None] + u[:, None] * (np.cos(a)[None] * ru[:, None])[..., None] + v[:, None] * (np.sin(a)[None] * rv[:, None])[..., None]
    fs, caps = tube_faces(len(path), k)
    weights = {b: np.repeat(x, k) for b, x in blend(w, np.linspace(0, 1, len(path))).items()}
    add(vs.reshape(-1, 3), fs + caps, mat, 0, True, None, None, weights, True)


def ferrule(a, b, r, w=None):
    """The crimped steel collar a bundle disappears into. World points."""
    a, b = np.array(tuple(a), float), np.array(tuple(b), float)
    d = b - a
    ws = None if w is None else {w: np.ones(2)}
    if not hi:
        tube([a, b], r * 1.08, "steel", 6, True, ws)
        return
    tube([a, a + d * 0.72], [r * 1.10, r * 1.05], "steel", 20, True, ws)
    for t in (0.10, 0.36, 0.60):
        tube([a + d * t, a + d * (t + 0.10)], r * 1.17, "joint", 20, True, ws)
    tube([a + d * 0.70, b], [r * 1.0, r * 0.62], "nickel", 20, True, ws)


def tendon(ctrl, r, w=None, strands=7, lay=2.2, mat="chrome"):
    """Bright rope laid round a core. World points."""
    w = w or part
    length = np.linalg.norm(np.diff(spline(ctrl, 12), axis=0), axis=1).sum()
    m = max(8, int(length / 6)) if hi else max(2, 2 * (len(ctrl) - 1))
    path = spline(ctrl, m)
    t = np.linspace(0, 1, m + 1)
    if not hi:
        k = 4
        _, u, v = sweep(path)
        a = 2 * pi * np.arange(k) / k
        vs = path[:, None] + (u[:, None] * np.cos(a)[None, :, None] + v[:, None] * np.sin(a)[None, :, None]) * r * 1.12
        across = (BRIGHT + 0.03 + 0.94 * np.array([0, 0.5, 1, 0.5])) / STRANDS
        roped(vs, m + 1, k, across, run(path) / (r * 2 * 8), TENDON, {b: np.repeat(x, k) for b, x in blend(w, t).items()}, 1)
        return
    _, u, v = sweep(path)
    wire = r * sin(pi / strands) / (1 + sin(pi / strands)) * 1.06
    phi = 2 * pi * np.arange(strands)[:, None] / strands + lay * length / (r * 9) * t[None]
    paths = path[None] + (u[None] * np.cos(phi)[..., None] + v[None] * np.sin(phi)[..., None]) * (r - wire)
    strand_batch(paths, np.full((strands, m + 1), wire), rng.uniform(0.5, 1, strands), w, mat, 8)
    core(path, u, v, np.full(m + 1, r - wire * 1.5), np.full(m + 1, r - wire * 1.5), w)


def fan(origin, belly, insertion, n=40, away=(0, 0, 0), w=None, group=5, thick=16, lift=5.0, seg=30, low=(5, 5), wire=1.08, limit=8.5):
    """A sheet of wires from one line to another, over a third. `away`: a point
    inside the body, so the sheet knows which way is out."""
    w = w or part
    m = seg if hi else low[1]
    t = np.linspace(0, 1, m + 1)

    def sheet(count):
        o, b, i = (spline(c, count - 1) if len(c) > 1 else np.repeat(np.array([tuple(c[0])], float), count, 0) for c in (origin, belly, insertion))
        c = 2 * b - 0.5 * (o + i)
        q = t[None, :, None]
        return o[:, None] * (1 - q) ** 2 + 2 * c[:, None] * q * (1 - q) + i[:, None] * q**2

    def outward(p):
        nrm = unit(np.cross(np.gradient(p, axis=0), np.gradient(p, axis=1)))
        mid = p[len(p) // 2, m // 2]
        return nrm if nrm[len(p) // 2, m // 2] @ (mid - np.array(away, float)) > 0 else -nrm

    if not hi:
        count = low[0] + 1
        p = sheet(count)
        nrm = outward(p)
        # Rows run along the wires; the sheet, then its back and its edges
        out, back = p + nrm * (lift + 4), p - nrm * thick
        gap = np.linalg.norm(np.diff(sheet(n), axis=0), axis=-1).mean()
        loop = np.concatenate([out, back[::-1]])
        across = np.concatenate([np.linspace(0, 1, count) * max(1, round(n / STRANDS)), np.linspace(1, 0, count) * max(1, round(n / STRANDS)) + max(1, round(n / STRANDS)) + 0.25])
        along = np.linalg.norm(np.diff(p.mean(0), axis=0), axis=1).sum() * t / (gap * 8)
        turn = across[-1] + 0.25
        weights = {b: np.repeat(x, 2 * count) for b, x in blend(w, t).items()}
        roped(np.swapaxes(loop, 0, 1).copy(), m + 1, 2 * count, across[::1], along + rng.random(), FIBRE, weights, -turn)
        return
    p = sheet(n)
    nrm = outward(p)
    gap = np.linalg.norm(np.gradient(p, axis=0), axis=-1)
    r = np.clip(gap * 0.5 * wire, 1.2, limit)
    s = np.arange(n) / group
    ridge = np.abs(np.sin(pi * (s + 0.5)))[:, None] * np.sin(pi * t)[None] * lift
    paths = p + nrm * (ridge + rng.uniform(-0.5, 0.5, (n, 1)))[..., None]
    strand_batch(paths, r, fascicles(n, group), w)
    back = np.concatenate([(p - nrm * (r * 0.5)[..., None]).reshape(-1, 3), (p - nrm * thick).reshape(-1, 3)])
    slab(back, n, m + 1, w, t, "void")


def slab(vs, a, b, w, t, mat):
    """Closes two a x b grids of points into a solid sheet."""
    k = a * b
    fs = []
    for i in range(a - 1):
        for j in range(b - 1):
            q = (i * b + j, i * b + j + 1, (i + 1) * b + j + 1, (i + 1) * b + j)
            fs += [q, tuple(k + x for x in reversed(q))]
    rim = [i * b for i in range(a)] + [(a - 1) * b + j for j in range(1, b)]
    rim += [i * b + b - 1 for i in range(a - 2, -1, -1)] + [j for j in range(b - 2, 0, -1)]
    for i, x in enumerate(rim):
        y = rim[(i + 1) % len(rim)]
        fs.append((x, y, k + y, k + x))
    weights = {q: np.tile(np.tile(x, a), 2) for q, x in blend(w, t).items()}
    add(vs, fs, mat, 0, True, None, None, weights, True)


# ------------------------------------------------------------------ armour


def rounded(points, r):
    """Break the corners of an outline."""
    p = Polygon(points)
    if r <= 0:
        return p
    return p.buffer(-r, join_style="mitre").buffer(r, quad_segs=4 if hi else 1).buffer(0)


def resample(ringline, step):
    pts = np.array(ringline.coords)[:-1]
    out = []
    for i, a in enumerate(pts):
        b = pts[(i + 1) % len(pts)]
        k = max(1, int(np.ceil(np.linalg.norm(b - a) / step)))
        out += [a + (b - a) * j / k for j in range(k)]
    return np.array(out)


def inset(poly, d):
    q = poly.buffer(-d, join_style="mitre", mitre_limit=3)
    if q.is_empty:
        return None
    if q.geom_type != "Polygon":
        q = max(q.geoms, key=lambda g: g.area)
    return q


def normals(surf, ab):
    e = 1.5
    a, b = ab[:, 0], ab[:, 1]
    pu = surf(a + e, b) - surf(a - e, b)
    pv = surf(a, b + e) - surf(a, b - e)
    return unit(np.cross(pu, pv))


def facing(surf, ab, away):
    """+1 when a x b already points away from the inside of the body."""
    mid = ab.mean(0, keepdims=True)
    return np.sign((normals(surf, mid)[0] @ (surf(mid[:, 0], mid[:, 1])[0] - np.asarray(tuple(away), float))) or 1)


def panel(poly, surf, sign, low, high, rim, mat, weights, grid, step, tone):
    """One closed plate on `surf`, from height `low` to `high`, its edge broken."""
    if poly is None or poly.is_empty or poly.area < 30:
        return
    top = inset(poly, rim) if rim else poly
    if top is None or top.area < 12:
        top, rim = poly, 0
    # The wall follows the top outline, so both have the same count of points.
    crown = resample(top.exterior, step)
    n = len(crown)
    prev, nxt = np.roll(crown, 1, 0), np.roll(crown, -1, 0)
    d = unit(nxt - prev)
    ccw = 1 if Polygon(crown).exterior.is_ccw else -1
    out = np.stack([d[:, 1], -d[:, 0]], 1) * ccw
    corner = np.clip(np.abs((unit(crown - prev) * d).sum(1)), 0.5, 1)
    out = out / corner[:, None]
    layers = [(rim, low, 0.0), (rim, high - rim, 0.35)]
    if rim:
        if hi:
            layers += [(rim * 0.72, high - rim * 0.30, 1.0)]
        layers += [(0.0, high, 0.8)]
    ab = [crown + out * o for o, _, _ in layers]
    hs = [np.full(n, h) for _, h, _ in layers]
    es = [np.full(n, e) for _, _, e in layers]
    body = top.buffer(-grid * 0.45)
    inner = []
    if not body.is_empty:
        x0, y0, x1, y1 = body.bounds
        xs = np.arange(x0 + grid * 0.25, x1, grid)
        ys = np.arange(y0 + grid * 0.25, y1, grid)
        inner = [(x + (grid * 0.5 if j % 2 else 0), y) for j, y in enumerate(ys) for x in xs]
        inner = [q for q in inner if body.contains(Point(q))]
    flat = np.vstack([crown, np.array(inner).reshape(-1, 2)])
    co, _, tri, *_ = delaunay_2d_cdt([V(q) for q in flat], [(i, (i + 1) % n) for i in range(n)], [], 1, 1e-4)
    if len(co) != len(flat):
        flat = np.array([tuple(c) for c in co])
        if len(flat) < n:
            return
    ab.append(flat[n:])
    hs.append(np.full(len(flat) - n, high))
    es.append(np.zeros(len(flat) - n))
    ab, hs, es = np.vstack(ab), np.concatenate(hs), np.concatenate(es)
    vs = surf(ab[:, 0], ab[:, 1]) + normals(surf, ab) * sign * hs[:, None]
    fs, sm = [], []
    rows = len(layers)
    for j in range(rows - 1):
        for i in range(n):
            k = (i + 1) % n
            fs.append((j * n + i, j * n + k, (j + 1) * n + k, (j + 1) * n + i))
            sm.append(j > 0)
    crownrow = (rows - 1) * n
    fs += [tuple(crownrow + i if i < n else crownrow + i for i in f) for f in tri]
    sm += [True] * len(tri)
    # The underside only needs its outline.
    under = delaunay_2d_cdt([V(q) for q in ab[:n]], [(i, (i + 1) % n) for i in range(n)], [], 1, 1e-4)
    if len(under[0]) == n:
        fs += [tuple(reversed(f)) for f in under[2]]
        sm += [False] * len(under[2])
    tn = np.stack([np.full(len(ab), tone), es], 1)
    w = weights or {part: 1.0}
    add(vs, fs, mat, 0, sm, ab, tn, {b: np.full(len(ab), float(x)) for b, x in w.items()}, True)


def hexes(poly, size, angle=0.0, stretch=1.0):
    """Heat tiles: staggered hexagons, `size` across the flats, cut to an outline."""
    r = size / 3**0.5
    x0, y0, x1, y1 = poly.bounds
    c = np.array([(x0 + x1) / 2, (y0 + y1) / 2])
    span = np.hypot(x1 - x0, y1 - y0) / 2 + size
    m = np.array([[cos(angle), -sin(angle)], [sin(angle), cos(angle)]])
    out = []
    ny, nx = int(span / (1.5 * r * stretch)) + 1, int(span / size) + 1
    for j in range(-ny, ny + 1):
        for i in range(-nx, nx + 1):
            o = np.array([(i + 0.5 * (j % 2)) * size, j * 1.5 * r * stretch])
            pts = [(o + (r * sin(k * pi / 3), r * stretch * cos(k * pi / 3))) @ m.T + c for k in range(6)]
            q = Polygon(pts)
            if q.intersects(poly):
                out.append(q)
    return out


def bricks(poly, w, h, angle=0.0, slant=0.0):
    x0, y0, x1, y1 = poly.bounds
    c = np.array([(x0 + x1) / 2, (y0 + y1) / 2])
    span = np.hypot(x1 - x0, y1 - y0) / 2 + max(w, h)
    m = np.array([[cos(angle), -sin(angle)], [sin(angle), cos(angle)]])
    out = []
    for j in range(-int(span / h) - 1, int(span / h) + 2):
        for i in range(-int(span / w) - 1, int(span / w) + 2):
            x, y = (i + 0.5 * (j % 2)) * w, j * h
            pts = [(x, y), (x + w, y), (x + w + slant, y + h), (x + slant, y + h)]
            q = Polygon([np.array(p) @ m.T + c for p in pts])
            if q.intersects(poly):
                out.append(q)
    return out


def shell(points, surf, thick, mat, away=(0, 0, 0), corner=8, rim=3.0, tile=None, gap=2.6, weights=None, grid=None, step=None, seat=0.0, cuts=(), ragged=0.8):
    """Armour laid over a surface. surf(a, b) -> points in world space.

    tile: a function (poly) -> polygons. Each becomes a real tile, a little
    proud or shy of its neighbours, over a dark backing. cuts: polygons taken
    out of the plate, which leave the backing bare."""
    poly = rounded(points, corner)
    ab = np.array(poly.exterior.coords)
    sign = facing(surf, ab, away)
    if not hi:
        panel(poly, surf, sign, seat, seat + thick, min(rim, 3.5), mat, weights, 36 if step else 62, 30 if step else 62, 0.5)
        return poly
    fine = grid or 11
    line = step or 7
    if tile is None and not cuts:
        panel(poly, surf, sign, seat, seat + thick, rim, mat, weights, fine, line, rng.random())
        return poly
    panel(poly, surf, sign, seat, seat + thick - 4.5, 1.2, "void", weights, fine, line, 0.5)
    face = poly.difference(unary_union(list(cuts)).buffer(1.5)) if cuts else poly
    pieces = tile(poly) if tile else [poly]
    for q in pieces:
        q = q.intersection(face)
        for g in getattr(q, "geoms", [q]):
            if g.geom_type != "Polygon" or g.area < 90:
                continue
            g = inset(g, gap / 2)
            if g is None or g.area < 60:
                continue
            proud = rng.uniform(-ragged, ragged)
            panel(g, surf, sign, seat + thick - 9, seat + thick + proud, min(rim, 1.7 if tile else rim), mat, weights, fine, line, rng.random())
    return poly


def at(surf, a, b, height=0.0, away=(0, 0, 0)):
    """A point on a plate, and the direction out of it."""
    ab = np.array([[a, b]], float)
    sign = facing(surf, ab, away)
    n = normals(surf, ab)[0] * sign
    return V(surf(ab[:, 0], ab[:, 1])[0] + n * height), V(n)


def world_bolt(surf, a, b, height, r, away=(0, 0, 0)):
    global base
    keep, base_now = base, IDENTITY
    base = base_now
    p, n = at(surf, a, b, height, away)
    bolt(p, n, r)
    base = keep


# ------------------------------------------------------------------ assembly


def assemble(name, sc, material):
    """Batches to objects. Every vertex keeps its bone weights as groups."""
    col = bpy.data.collections.new(name)
    sc.collection.children.link(col)
    obs = []
    for (key, width), b in batches.items():
        me = bpy.data.meshes.new(key)
        vs = np.vstack(b.v)
        me.from_pydata(vs, [], b.f)
        me.polygons.foreach_set("use_smooth", np.array(b.s, dtype=bool))
        for label, kind, data in [("Rest", "FLOAT_VECTOR", vs), ("Plan", "FLOAT2", np.vstack(b.plan)), ("Tone", "FLOAT2", np.vstack(b.tone))]:
            me.attributes.new(label, kind, "POINT").data.foreach_set("vector", data.astype("f").ravel())
        bm = bmesh.new()
        bm.from_mesh(me)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        for e in bm.edges:
            if len(e.link_faces) == 2:
                p, q = e.link_faces
                if p.smooth != q.smooth or (p.smooth and p.normal.dot(q.normal) < 0.72):
                    e.smooth = False
        bm.to_mesh(me)
        bm.free()
        me.update()
        ob = bpy.data.objects.new(key, me)
        col.objects.link(ob)
        groups = defaultdict(list)
        n = 0
        for count, w in b.w:
            for bone, x in w.items():
                if x.min() == x.max():
                    if x[0] > 0:
                        groups[bone].append((float(x[0]), np.arange(n, n + count)))
                else:
                    q = np.round(x, 2)
                    for value in np.unique(q):
                        if value > 0:
                            groups[bone].append((float(value), n + np.flatnonzero(q == value)))
            n += count
        for bone, runs in groups.items():
            g = ob.vertex_groups.new(name=bone)
            for value, idx in runs:
                g.add(idx.tolist(), value, "REPLACE")
        me.materials.append(material(key))
        if width > 0 and hi:
            bevel = ob.modifiers.new("Cast edge", "BEVEL")
            bevel.width = width * 0.00076
            bevel.segments = 3 if width > 2 else 2
            bevel.limit_method = "ANGLE"
            bevel.angle_limit = radians(28)
            bevel.harden_normals = True
            worn = material.worn(key)
            if worn:
                me.materials.append(worn)
                bevel.material = 1
            wn = ob.modifiers.new("Face weighting", "WEIGHTED_NORMAL")
            wn.keep_sharp = True
        obs.append(ob)
    bpy.context.view_layer.update()
    dense = sum(len(o.data.polygons) for o in obs)
    print(name, len(obs), "objects", dense, "faces", flush=True)
    return obs
