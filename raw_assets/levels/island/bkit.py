"""Modelling in Blender for Deep Water.

A `Model` is one thing built once at the origin, in metres, out of real Blender
meshes: beveled hardware, subdivided cushions, turned legs, cloth that was
dropped and left to settle, rock that was cut and worn. Each piece is evaluated
(modifiers, weighted normals), gets its texture laid on in metres and a little
of its own occlusion in the vertex tint, and is kept as arrays; `place` sets
copies down through the map's kit (ikit.Kit), which knows nothing of Blender.

Colliders and markers are never made here: they stay in props.py, house.py and
grounds.py where the layout is.
"""
import functools
import math

import bpy  # first: bmesh and mathutils come with it
import bmesh
import numpy as np
from mathutils import Matrix, Vector, noise
from mathutils.bvhtree import BVHTree

from ikit import rot_x, rot_y, rot_z

WHITE = (0.5, 0.5, 0.5)
_DIRS = None


def _dirs(n=40):
    global _DIRS
    if _DIRS is None:
        i = np.arange(n) + 0.5
        ph, z = i * 2.399963, 1 - 2 * i / n
        r = np.sqrt(1 - z * z)
        _DIRS = np.stack([np.cos(ph) * r, np.sin(ph) * r, z], 1)
    return _DIRS


# ====================================================================== pieces

class Piece:
    """A Blender object on its way to becoming part of a model."""

    def __init__(self, bm, smooth=35.0):
        self.me = bpy.data.meshes.new("p")
        bm.to_mesh(self.me)
        bm.free()
        self.ob = bpy.data.objects.new("p", self.me)
        bpy.context.scene.collection.objects.link(self.ob)
        self.smooth = smooth
        self.uv = None      # callable(points, normal of the face) -> uv in metres, or None for the box projection
        self.fuv = None     # or uvs in metres face by face, for pieces without modifiers
        self.wn = False

    def mod(self, kind, **kw):
        m = self.ob.modifiers.new(kind, kind)
        for k, v in kw.items():
            setattr(m, k, v)
        return self

    def bevel(self, w=0.01, seg=2, angle=32.0, profile=0.6):
        if w > 0:
            self.mod("BEVEL", width=w, segments=seg, limit_method="ANGLE", angle_limit=math.radians(angle), use_clamp_overlap=True, profile=profile, miter_outer="MITER_ARC")
            self.wn = True
        return self

    def subsurf(self, lv=1):
        return self.mod("SUBSURF", levels=lv, render_levels=lv)

    def solidify(self, t, offset=-1.0):
        return self.mod("SOLIDIFY", thickness=t, offset=offset)

    def decimate(self, ratio):
        return self.mod("DECIMATE", ratio=ratio, use_collapse_triangulate=True)

    def planar(self, deg=3.0):
        return self.mod("DECIMATE", decimate_type="DISSOLVE", angle_limit=math.radians(deg))

    def arrays(self):
        """Evaluated: vertices, faces, corner normals."""
        me = self.me
        me.polygons.foreach_set("use_smooth", np.ones(len(me.polygons), bool))
        if self.wn:
            self.mod("WEIGHTED_NORMAL", keep_sharp=True, weight=60)
        dg = bpy.context.evaluated_depsgraph_get()
        ev = self.ob.evaluated_get(dg)
        m = bpy.data.meshes.new_from_object(ev, depsgraph=dg)
        if not self.wn:
            m.set_sharp_from_angle(angle=math.radians(self.smooth))
        V = np.zeros(len(m.vertices) * 3, np.float32)
        m.vertices.foreach_get("co", V)
        N = np.zeros(len(m.loops) * 3, np.float32)
        m.corner_normals.foreach_get("vector", N)
        li = np.zeros(len(m.loops), np.int32)
        m.loops.foreach_get("vertex_index", li)
        st, ct = np.zeros(len(m.polygons), np.int32), np.zeros(len(m.polygons), np.int32)
        m.polygons.foreach_get("loop_start", st)
        m.polygons.foreach_get("loop_total", ct)
        bpy.data.meshes.remove(m)
        bpy.data.objects.remove(self.ob)
        bpy.data.meshes.remove(self.me)
        return V.reshape(-1, 3).astype(np.float64), li, st, ct, N.reshape(-1, 3).astype(np.float64)


def _bm(V, F):
    bm = bmesh.new()
    vs = [bm.verts.new(Vector(map(float, v))) for v in V]
    for f in F:
        try:
            bm.faces.new([vs[i] for i in f])
        except ValueError:
            pass
    return bm


def raw(V, F, smooth=35.0, weld=0.0, fix=False):
    bm = _bm(V, F)
    if weld:
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=weld)
    if fix:
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return Piece(bm, smooth)


def _seg(b, seg):
    """Segments a bevel is worth: one catches the light, more only where the round itself shows."""
    return min(seg, 1 if b < 0.022 else (2 if b < 0.05 else 3))


def box(size, b=0.008, seg=2, cuts=0):
    x, y, z = [s / 2 for s in size]
    bm = _bm([(-x, -y, -z), (x, -y, -z), (x, y, -z), (-x, y, -z), (-x, -y, z), (x, -y, z), (x, y, z), (-x, y, z)],
             [[0, 3, 2, 1], [4, 5, 6, 7], [0, 1, 5, 4], [2, 3, 7, 6], [3, 0, 4, 7], [1, 2, 6, 5]])
    if cuts:
        bmesh.ops.subdivide_edges(bm, edges=bm.edges, cuts=cuts, use_grid_fill=True)
    p = Piece(bm)
    b = min(b, x * 0.6, y * 0.6, z * 0.6)
    if b < 0.0045 and min(size) < 0.05:  # nobody will ever see that edge
        b = 0
    return p.bevel(b, _seg(b, seg)) if b > 0 else p


def prism(poly, z0, z1, b=0.0, seg=2):
    n = len(poly)
    V = [(x, y, z0) for x, y in poly] + [(x, y, z1) for x, y in poly]
    F = [[i, (i + 1) % n, n + (i + 1) % n, n + i] for i in range(n)] + [list(range(n, 2 * n)), list(range(n))[::-1]]
    p = raw(V, F)
    return p.bevel(b, _seg(b, seg)) if b > 0 else p


def lathe(prof, n=16, smooth=40.0, flutes=0, depth=0.0, caps=True, arc=360.0):
    """Turned on a lathe: (radius, z) from the bottom up. flutes: grooves cut round it."""
    V, F, ring = [], [], []
    if not flutes:
        n = min(n, round(6 + 15 * math.sqrt(max(r for r, _ in prof))))
    cyc = arc >= 360
    m = n if cyc else n + 1
    for r, z in prof:
        if r < 1e-4:
            ring.append([len(V)])
            V.append((0, 0, z))
            continue
        ids = []
        for i in range(m):
            a = math.radians(arc) * i / n
            q = r * (1 - depth * (0.5 + 0.5 * math.cos(a * flutes)) if flutes else 1)
            ids.append(len(V))
            V.append((math.cos(a) * q, math.sin(a) * q, z))
        ring.append(ids)
    for a, b in zip(ring[:-1], ring[1:]):
        for i in range(n):
            j = (i + 1) % m
            f = [a[i % len(a)], a[j % len(a)], b[j % len(b)], b[i % len(b)]]
            g = [q for k, q in enumerate(f) if q not in f[:k]]
            if len(g) > 2:
                F.append(g)
    if caps and cyc:
        if len(ring[0]) > 1:
            F.append(ring[0][::-1])
        if len(ring[-1]) > 1:
            F.append(ring[-1])
    p = raw(V, F, smooth)
    rm = max(r for r, _ in prof)

    def uv(P, nm):  # round it, and up it; flat ends from above
        if abs(nm[2]) > 0.9:
            return P[:, :2]
        a = np.arctan2(P[:, 1], P[:, 0])
        a = np.where(a - a[0] > math.pi, a - 2 * math.pi, np.where(a - a[0] < -math.pi, a + 2 * math.pi, a))
        rr = np.hypot(P[:, 0], P[:, 1])
        if (rr < 1e-4).any():
            a = np.where(rr < 1e-4, a[rr >= 1e-4].mean(), a)
        return np.stack([a * rm, P[:, 2] + (rm - rr) * 0.7], 1)
    p.uv = uv
    return p


def tube(pts, r, sides=8, smooth_path=0, closed=False, r1=None, caps=True, flat=1.0):
    """A bar, pipe or rope along a path. smooth_path: points put in between, on a spline. r may be a list."""
    P = np.asarray(pts, float)
    R = np.full(len(P), r, float) if np.isscalar(r) else np.asarray(r, float)
    sides = min(sides, 4 if R.max() < 0.0125 else (5 if R.max() < 0.021 else (6 if R.max() < 0.032 else 99)))
    if r1 is not None:
        R = np.linspace(r, r1, len(P))
    if smooth_path:
        Q = np.concatenate([[P[-1]], P, P[:2]]) if closed else np.concatenate([[2 * P[0] - P[1]], P, [2 * P[-1] - P[-2]]])
        RR = np.concatenate([[R[-1]], R, R[:2]]) if closed else np.concatenate([[R[0]], R, [R[-1]]])
        out, ro = [], []
        for i in range(1, len(Q) - 2):
            for t in np.arange(smooth_path) / smooth_path:
                a, b, c, d = Q[i - 1], Q[i], Q[i + 1], Q[i + 2]
                out.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
                ro.append(RR[i] + (RR[i + 1] - RR[i]) * t)
        if not closed:
            out.append(P[-1])
            ro.append(R[-1])
        P, R = np.array(out), np.array(ro)
    n = len(P)
    d = np.roll(P, -1, 0) - np.roll(P, 1, 0)
    if not closed:
        d[0], d[-1] = P[1] - P[0], P[-1] - P[-2]
    d /= np.maximum(np.linalg.norm(d, axis=1, keepdims=True), 1e-9)
    # a frame carried along the path, so nothing twists
    u = np.cross(d[0], [0, 0, 1.0]) if abs(d[0][2]) < 0.9 else np.cross(d[0], [0, 1.0, 0])
    V, acc = [], [0.0]
    a = np.arange(sides) / sides * 2 * math.pi + math.pi / sides
    for i in range(n):
        u = u - d[i] * (u @ d[i])
        if np.linalg.norm(u) < 0.2 and i:  # a corner as sharp as a square's
            u = np.cross(w, d[i])
        u /= np.linalg.norm(u)
        w = np.cross(d[i], u)
        # a mitre keeps its width at a sharp corner
        k = 1.0
        if 0 < i < n - 1:
            e = (P[i + 1] - P[i]) / np.linalg.norm(P[i + 1] - P[i])
            k = 1 / max(0.6, abs(e @ d[i]))
        V += [P[i] + (u * math.cos(q) * k + w * math.sin(q) * flat) * R[i] for q in a]
        if i:
            acc.append(acc[-1] + np.linalg.norm(P[i] - P[i - 1]))
    F = []
    for i in range(n if closed else n - 1):
        for j in range(sides):
            A, B = i * sides, ((i + 1) % n) * sides
            F.append([A + j, A + (j + 1) % sides, B + (j + 1) % sides, B + j])
    if caps and not closed:
        F += [list(range(sides))[::-1], [(n - 1) * sides + j for j in range(sides)]]
    p = raw(V, F, 50.0 if sides > 5 else 30.0)
    PP, D, A = P, d, np.array(acc)

    def uv(X, nm):  # along it, and round it
        i = np.argmin(((X[:, None] - PP[None]) ** 2).sum(-1), 1)
        s = A[np.minimum(i, len(A) - 1)] + ((X - PP[i]) * D[i]).sum(-1)
        o = X - PP[i]
        ref = np.cross(D[i[0]], [0.3, 0.5, 0.81])
        ref /= np.linalg.norm(ref) + 1e-9
        g = np.arctan2((o * np.cross(D[i[0]], ref)).sum(-1), (o * ref).sum(-1))
        g = np.where(g - g[0] > math.pi, g - 2 * math.pi, np.where(g - g[0] < -math.pi, g + 2 * math.pi, g))
        return np.stack([s, g * float(R.mean())], 1)
    p.uv = uv
    return p


def loft(rings, closed=True, cap0=True, cap1=True, smooth=40.0):
    """Skin over rings of equally many points."""
    m = len(rings[0])
    V = [v for r in rings for v in r]
    F = []
    for i in range(len(rings) - 1):
        for j in range(m if closed else m - 1):
            q = (j + 1) % m
            F.append([i * m + j, i * m + q, (i + 1) * m + q, (i + 1) * m + j])
    if closed and cap0:
        F.append(list(range(m))[::-1])
    if closed and cap1:
        F.append([(len(rings) - 1) * m + j for j in range(m)])
    return raw(V, F, smooth, weld=1e-5)


def boxes(items, b=0.0):
    """Many boxes as one piece: (centre, size) or (centre, size, yaw)."""
    V, F = [], []
    q = [(-1, -1, -1), (1, -1, -1), (1, 1, -1), (-1, 1, -1), (-1, -1, 1), (1, -1, 1), (1, 1, 1), (-1, 1, 1)]
    for it in items:
        n = len(V)
        R = rot_z(it[2]) if len(it) > 2 else np.eye(3)
        V += [np.asarray(it[0], float) + R @ (np.array(p) * np.asarray(it[1], float) / 2) for p in q]
        F += [[n + i for i in f] for f in ([0, 3, 2, 1], [4, 5, 6, 7], [0, 1, 5, 4], [2, 3, 7, 6], [3, 0, 4, 7], [1, 2, 6, 5])]
    p = raw(V, F)
    return p.bevel(b, 1) if b else p


def sweep(path, nrm, prof, closed=False, caps=False, smooth=28.0, along="v"):
    """A moulding run along a path that lies in the plane of `nrm`, mitred at the corners. The profile is
    (a, b): a to the left of the way as seen looking down on the plane, b out along nrm. Walk the profile
    so that a grows across the face that looks along nrm. along: which way the texture runs."""
    P, n = np.asarray(path, float), np.asarray(nrm, float)
    n = n / np.linalg.norm(n)
    m = len(P)
    d = np.roll(P, -1, 0) - P
    if not closed:
        d = d[:-1]
    L = np.linalg.norm(d, axis=1)
    d = d / L[:, None]
    u = np.cross(n, d)
    if closed:
        u0, u1 = np.roll(u, 1, 0), u
    else:
        u0, u1 = np.concatenate([u[:1], u]), np.concatenate([u, u[-1:]])
    mt = (u0 + u1) / np.maximum(1 + (u0 * u1).sum(1, keepdims=True), 0.2)
    q = np.asarray(prof, float)
    V = [P[i] + mt[i] * a + n * b for i in range(m) for a, b in q]
    acc = np.concatenate([[0], np.cumsum(L)])
    w = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(q, axis=0), axis=1))])
    c = len(q)
    F, U = [], []
    for i in range(m if closed else m - 1):
        for j in range(c - 1):
            if np.linalg.norm(q[j + 1] - q[j]) < 1e-9:
                continue
            A, B = i * c, ((i + 1) % m) * c
            F.append([A + j, B + j, B + j + 1, A + j + 1])
            t = [(w[j], acc[i]), (w[j], acc[i + 1]), (w[j + 1], acc[i + 1]), (w[j + 1], acc[i])]
            U.append(np.array(t if along == "v" else [(y, x) for x, y in t]))
    if caps and not closed:
        F += [list(range(c))[::-1], [(m - 1) * c + j for j in range(c)]]
        U += [np.array(q[::-1]), np.array(q)]
    p = raw(V, F, smooth)
    p.fuv = U
    return p


def cushion(size, puff=0.35, seg=2, sag=0.0, seed=0, crease=0.0):
    """A stuffed cushion: full in the middle, thin at the seam, a few creases."""
    x, y, z = [s / 2 for s in size]
    nx = ny = 5 if max(size) > 0.9 else (4 if max(size) > 0.2 else 3)
    V, ids, F = [], {}, []
    for s in (1, -1):
        for i in range(nx + 1):
            for j in range(ny + 1):
                u, v = i / nx * 2 - 1, j / ny * 2 - 1
                edge = max(abs(u), abs(v))
                if s < 0 and edge == 1:
                    ids[s, i, j] = ids[1, i, j]
                    continue
                u, v = [math.copysign(abs(q) ** 0.8, q) for q in (u, v)]
                f = (1 - abs(u) ** 3.2) ** 0.5 * (1 - abs(v) ** 3.2) ** 0.5
                k = 1 - 0.10 * (1 - abs(v)) * abs(u) ** 6 - 0.0
                k2 = 1 - 0.10 * (1 - abs(u)) * abs(v) ** 6
                h = z * (1 - puff) * min(1.0, (1 - edge) * 5) + z * puff * f
                h *= 1 - sag * math.exp(-((u + 0.1) ** 2 + v * v) * 2.4)
                h += 0.05 * z * noise.noise(Vector((u * 2.1 + seed * 3.7, v * 2.1, s * 4.0 + seed))) * (1 - edge)
                ids[s, i, j] = len(V)
                V.append((u * x * k, v * y * k2, s * h))
    for s in (1, -1):
        for i in range(nx):
            for j in range(ny):
                f = [ids[s, i, j], ids[s, i + 1, j], ids[s, i + 1, j + 1], ids[s, i, j + 1]]
                F.append(f if s > 0 else f[::-1])
    return raw(V, F, 70.0)


def rock(seed, cuts=9, wear=0.35, sub=4, tris=420, squash=(1, 1, 1)):
    """A granite boulder about 1 m in radius: a ball split along joints, worn round, pitted, then reduced."""
    rng = np.random.default_rng(seed)
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=1.0)
    pl = []
    for i in range(cuts):
        d = rng.normal(0, 1, 3)
        d[2] *= 0.75
        d /= np.linalg.norm(d)
        pl.append((d, rng.uniform(0.60, 0.90)))
    o = Vector(rng.uniform(-50, 50, 3))
    for v in bm.verts:
        d = np.array(v.co)
        r = 1.0
        for n, q in pl:  # a smooth minimum over the joint planes keeps the edges worn
            c = d @ n
            if c > 0.05:
                t = q / c
                h = max(0.0, wear - abs(r - t)) / wear
                r = min(r, t) - h * h * wear * 0.25
        p = v.co * r
        a = noise.fractal(p * 1.1 + o, 1.0, 2.0, 5) * 0.085
        b = noise.noise(p * 3.1 + o)
        crack = max(0.0, 1 - abs(noise.noise(Vector((p.x * 1.1, p.y * 1.1, p.z * 2.3)) + o * 1.7)) / 0.07) * 0.06
        k = r + a + b * 0.018 - crack
        v.co = Vector((d[0] * k * squash[0], d[1] * k * squash[1], d[2] * k * squash[2]))
    p = Piece(bm, 48.0)
    return p.decimate(tris / (20 * 4 ** (sub - 1)))


def cloth(nx, ny, w, d, start, pins=(), solids=(), frames=45, quality=6, bend=0.5, mass=0.3, thick=0.012, gravity=1.0, shrink=0.0, wind=None):
    """A sheet w x d m, nx x ny squares, laid out by start(u, v) -> point, dropped and left to settle on
    `solids` (Pieces' (V, F)). pins: pins(u, v) -> bool. Returns the points as an (nx+1, ny+1, 3) array."""
    sc = bpy.context.scene
    V = [start(i / nx, j / ny) for i in range(nx + 1) for j in range(ny + 1)]
    F = [[i * (ny + 1) + j, (i + 1) * (ny + 1) + j, (i + 1) * (ny + 1) + j + 1, i * (ny + 1) + j + 1] for i in range(nx) for j in range(ny)]
    me = bpy.data.meshes.new("cloth")
    me.from_pydata([tuple(map(float, v)) for v in V], [], F)
    ob = bpy.data.objects.new("cloth", me)
    sc.collection.objects.link(ob)
    extra = []
    for sv, sf in solids:
        m = bpy.data.meshes.new("solid")
        m.from_pydata([tuple(map(float, v)) for v in sv], [], [list(map(int, f)) for f in sf])
        o = bpy.data.objects.new("solid", m)
        sc.collection.objects.link(o)
        c = o.modifiers.new("c", "COLLISION")
        o.collision.thickness_outer = thick * 0.6
        o.collision.cloth_friction = 25.0
        extra.append(o)
    md = ob.modifiers.new("cloth", "CLOTH")
    s = md.settings
    s.quality = quality
    s.mass = mass
    s.bending_stiffness = bend
    s.tension_stiffness = s.compression_stiffness = 18
    s.shear_stiffness = 6
    s.air_damping = 2.0
    s.effector_weights.gravity = gravity
    s.shrink_min = shrink
    if pins:
        g = ob.vertex_groups.new(name="pin")
        g.add([i * (ny + 1) + j for i in range(nx + 1) for j in range(ny + 1) if pins(i / nx, j / ny)], 1.0, "REPLACE")
        s.vertex_group_mass = "pin"
    md.collision_settings.distance_min = thick
    md.collision_settings.collision_quality = 3
    md.point_cache.frame_start, md.point_cache.frame_end = 1, frames
    fx = None
    if wind is not None:
        fx = bpy.data.objects.new("wind", None)
        sc.collection.objects.link(fx)
        bpy.context.view_layer.objects.active = fx
        fx.select_set(True)
        bpy.ops.object.forcefield_toggle()
        fx.field.type = "WIND"
        fx.field.strength = wind[1]
        fx.field.noise = 2.0
        fx.rotation_euler = Vector(wind[0]).to_track_quat("Z", "Y").to_euler()
    sc.frame_start, sc.frame_end = 1, frames
    for f in range(1, frames + 1):
        sc.frame_set(f)
    dg = bpy.context.evaluated_depsgraph_get()
    m = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
    P = np.zeros(len(m.vertices) * 3, np.float32)
    m.vertices.foreach_get("co", P)
    bpy.data.meshes.remove(m)
    for o in [ob] + extra + ([fx] if fx else []):
        data = o.data
        bpy.data.objects.remove(o)
        if data is not None:
            bpy.data.meshes.remove(data)
    sc.frame_set(1)
    return P.reshape(nx + 1, ny + 1, 3).astype(np.float64)


def sheet(P, t=0.012, sub=0):
    """A grid of points as cloth with a thickness."""
    nx, ny = P.shape[0] - 1, P.shape[1] - 1
    F = [[i * (ny + 1) + j, (i + 1) * (ny + 1) + j, (i + 1) * (ny + 1) + j + 1, i * (ny + 1) + j + 1] for i in range(nx) for j in range(ny)]
    p = raw(P.reshape(-1, 3), F, 60.0)
    if t:
        p.solidify(t, 0.0)
    if sub:
        p.subsurf(sub)
    U = np.stack(np.meshgrid(np.linspace(0, 1, nx + 1), np.linspace(0, 1, ny + 1), indexing="ij"), -1).reshape(-1, 2)
    X = P.reshape(-1, 3)
    wx = np.linalg.norm(np.diff(P, axis=0), axis=2).sum(0).mean()
    wy = np.linalg.norm(np.diff(P, axis=1), axis=2).sum(1).mean()

    def uv(Q, nm):
        i = np.argmin(((Q[:, None] - X[None]) ** 2).sum(-1), 1)
        return U[i] * [wx, wy]
    p.uv = uv
    p.uv01 = lambda Q: U[np.argmin(((Q[:, None] - X[None]) ** 2).sum(-1), 1)]
    return p


# ====================================================================== models

class Model:
    """Pieces with their textures on, ready to place."""

    def __init__(self, k):
        self.k = k
        self.parts = []
        self._occ = []

    def add(self, piece, mat, tint=WHITE, at=(0, 0, 0), R=None, emit=0.0, grain=None, rect=None, uvs=1.0, scale=None, lm=1.0, drop=None, group=0, lump=None):
        """grain: the local axis ("x", "y", "z") the texture's long direction runs along (wood)."""
        V, li, st, ct, N = piece.arrays()
        k = self.k
        if mat == "teakwood":  # solid teak: the dark wood's grain, sun-bleached
            mat, tint = "darkwood", np.minimum(np.asarray(tint, float) * (1.15, 1.80, 1.75), 1.0)
        tile = k.tile(mat) / uvs
        ends = st + ct
        P0 = V[li]
        fid = np.repeat(np.arange(len(st)), ct)
        # face normals (Newell)
        nx = np.arange(len(li)) + 1
        nx[ends - 1] = st
        b0 = P0[st][fid]
        fn = np.zeros((len(st), 3))
        np.add.at(fn, fid, np.cross(P0 - b0, P0[nx] - b0))
        fn /= np.maximum(np.linalg.norm(fn, axis=1, keepdims=True), 1e-12)
        uv = np.zeros((len(li), 2))
        if rect is not None:
            u0, v0, u1, v1 = k.rect(mat, rect)
            if hasattr(piece, "uv01"):
                q = np.concatenate([piece.uv01(P0[s:e]) for s, e in zip(st, ends)])
            else:
                ax = np.argmax(np.abs(fn), 1)
                lo, hi = V.min(0), V.max(0)
                T = (P0 - lo) / np.maximum(hi - lo, 1e-6)
                a = ax[fid]
                q = np.where((a == 0)[:, None], T[:, [1, 2]], np.where((a == 1)[:, None], T[:, [0, 2]], T[:, [0, 1]]))
                q[:, 0] = np.where((a == 1) & (fn[fid][:, 1] > 0) | (a == 0) & (fn[fid][:, 0] < 0), 1 - q[:, 0], q[:, 0])
            uv = np.stack([u0 + q[:, 0] * (u1 - u0), 1 - (v1 - q[:, 1] * (v1 - v0))], 1)
        elif piece.fuv is not None:
            uv = np.concatenate(piece.fuv) / tile
        elif piece.uv is not None:
            uv = np.concatenate([piece.uv(P0[s:e], fn[i]) for i, (s, e) in enumerate(zip(st, ends))]) / tile
            if grain == "swap":
                uv = uv[:, ::-1]
        else:
            ax = np.argmax(np.abs(fn), 1)[fid]
            g = {"x": 0, "y": 1, "z": 2, None: None}[grain]
            for a in range(3):
                m = ax == a
                o = [q for q in range(3) if q != a]
                if g is not None and g in o:
                    o = [q for q in o if q != g] + [g]     # the grain runs up the image
                sg = 1.0
                uv[m] = P0[m][:, o] * [sg, 1] / tile
        if scale is not None:
            V = V * np.asarray(scale, float)
            N = N / np.asarray(scale, float)
            N /= np.linalg.norm(N, axis=1, keepdims=True)
        if R is not None:
            V, N, fn = V @ np.asarray(R).T, N @ np.asarray(R).T, fn @ np.asarray(R).T
        V = V + np.asarray(at, float)
        if drop is not None:  # leave out faces nobody sees
            keep = ~np.array([drop(V[li[s:e]].mean(0), fn[i]) for i, (s, e) in enumerate(zip(st, ends))])
        else:
            keep = np.ones(len(st), bool)
        self.parts.append(dict(V=V, li=li, st=st, ct=ct, N=N, uv=uv, fn=fn, keep=keep, mat=mat, tint=np.asarray(tint, float), emit=emit, lm=lm, atlas=rect is not None, group=group, lump=lump))
        return self

    def done(self, occ=0.55, reach=0.35, floor=False):
        """Occlusion of the model on itself, per corner, into the tint; shared corners joined."""
        VV, TT, base = [], [], 0
        for p in self.parts:
            for s, c in zip(p["st"], p["ct"]):
                f = p["li"][s:s + c] + base
                TT += [(int(f[0]), int(f[q]), int(f[q + 1])) for q in range(1, c - 1)]
            VV.append(p["V"])
            base += len(p["V"])
        VV = np.concatenate(VV)
        if floor:
            lo, hi = VV.min(0) - 1, VV.max(0) + 1
            z = VV[:, 2].min() - 0.002
            VV = np.concatenate([VV, [(lo[0], lo[1], z), (hi[0], lo[1], z), (hi[0], hi[1], z), (lo[0], hi[1], z)]])
            TT += [(base, base + 1, base + 2), (base, base + 2, base + 3)]
        tree = BVHTree.FromPolygons([Vector(v) for v in VV], TT, all_triangles=True) if occ > 0 else None
        D = _dirs()
        out = []
        for p in self.parts:
            key = np.concatenate([p["li"][:, None], np.round(p["N"] * 40)], 1).astype(np.int64)
            _, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True)
            inv = inv.reshape(-1)
            V, N = p["V"][p["li"][first]], p["N"][first]
            o = np.ones(len(V))
            if tree is not None:
                for i, (v, n) in enumerate(zip(V, N)):
                    q = Vector(v + n * 0.004)
                    hit = tot = 0.0
                    for d, c in zip(D, D @ n):
                        if c > 0.08:
                            tot += c
                            r = tree.ray_cast(q, Vector(d), reach)
                            if r[0] is not None:
                                hit += c * (1 - r[3] / reach)
                    o[i] = 1 - occ * hit / tot
            F, U = [], []
            for i, (s, c) in enumerate(zip(p["st"], p["ct"])):
                if p["keep"][i]:
                    F.append(inv[s:s + c].tolist())
                    U.append(p["uv"][s:s + c])
            out.append(dict(V=V, N=N, F=F, U=U, occ=o, mat=p["mat"], tint=p["tint"], emit=p["emit"], lm=p["lm"], atlas=p["atlas"], group=p["group"], lump=p["lump"]))
        self.parts = out
        return self

    def tris(self):
        return sum(len(f) - 2 for p in self.parts for f in p["F"])

    def place(self, pos, R=None, scale=1.0, tints=None, k=None, shift=True):
        """Set a copy down. tints: {group: tint} repaints pieces added with that group."""
        k = k or self.k
        pos = np.asarray(pos, float)
        R = np.eye(3) if R is None else np.asarray(R, float)
        s = np.broadcast_to(np.asarray(scale, float), 3)
        off = np.array([(pos[0] * 0.37 + pos[2] * 0.21) % 1.0, (pos[1] * 0.29 + pos[0] * 0.13) % 1.0]) if shift else np.zeros(2)
        lm, lumps = k.lm, {}
        for i, p in enumerate(self.parts):
            q = p["lump"]
            if q is None and np.ptp(p["V"] * s, axis=0).max() < 0.16:
                q = i
            if q is None:
                k.lump = 0
            else:
                if q not in lumps:
                    k.lumps = getattr(k, "lumps", 0) + 1
                    lumps[q] = k.lumps
                k.lump = lumps[q]
            t = p["tint"] if not tints or p["group"] not in tints else np.asarray(tints[p["group"]], float)
            N = p["N"] / s
            N = N / np.linalg.norm(N, axis=1, keepdims=True)
            k.lm = lm * p["lm"]
            U = p["U"] if p["atlas"] else [u + off for u in p["U"]]
            k.raw((p["V"] * s) @ R.T + pos, p["F"], U, p["mat"], vtint=(t[None] * p["occ"][:, None]).astype(np.float32), vnorm=N @ R.T, tint=tuple(t), emit=p["emit"], smooth=True)
        k.lm, k.lump = lm, 0


def model(fn):
    """Built once for each set of arguments."""
    @functools.lru_cache(maxsize=None)
    def go(k, *a, **kw):
        return fn(k, *a, **kw)
    return go


def spline(P, n):
    P = np.asarray(P, float)
    Q = np.concatenate([[2 * P[0] - P[1]], P, [2 * P[-1] - P[-2]]])
    out = []
    for i in range(1, len(Q) - 2):
        a, b, c, d = Q[i - 1:i + 3]
        for t in np.arange(n) / n:
            out.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return np.array(out + [P[-1]])


def solid_of(size, at=(0, 0, 0), b=0.03):
    """A plain box as (V, F), for cloth to land on."""
    p = box(size, b, 2)
    V, li, st, ct, _ = p.arrays()
    return V + np.asarray(at, float), [li[s:s + c].tolist() for s, c in zip(st, ct)]


def new_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
