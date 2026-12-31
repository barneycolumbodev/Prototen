"""Cloth for a machine: cut as flat pattern pieces, dropped on to the body in
Blender's cloth solver, and kept as points. The master gets the drape with its
thickness and hem; the game mesh is the same drape, reduced, with both faces.
"""

import time
from math import cos, pi, sin
from pathlib import Path

import bpy  # first: it brings bmesh and mathutils with it
import bmesh
import numpy as np
from mathutils import Vector as V
from mathutils.bvhtree import BVHTree

import shop as s
from shop import f


def objects(vs, fs, name):
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(v) for v in vs], [], [tuple(q) for q in fs])
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def apply(ob, kind, **kw):
    m = ob.modifiers.new(kind, kind)
    for k, v in kw.items():
        setattr(m, k, v)
    bpy.context.view_layer.objects.active = ob
    ob.select_set(True)
    bpy.ops.object.modifier_apply(modifier=m.name)


def form(obs, swell=0.006, voxel=0.014):
    """A tailor's dummy: the machine closed up into one smooth skin."""
    vs, fs, k = [], [], 0
    for o in obs:
        vs += [tuple(v.co) for v in o.data.vertices]
        fs += [tuple(k + i for i in p.vertices) for p in o.data.polygons]
        k = len(vs)
    ob = objects(vs, fs, "Form")
    apply(ob, "REMESH", mode="VOXEL", voxel_size=voxel)
    apply(ob, "SMOOTH", iterations=4, factor=0.5)
    apply(ob, "DISPLACE", strength=swell, mid_level=0.0)
    m = ob.modifiers.new("Collide", "COLLISION")
    ob.collision.thickness_outer = 0.004
    ob.collision.cloth_friction = 12
    ob.collision.damping = 0.6
    del m
    return ob


def drape(vs, fs, pins, frames=80, stiff=25.0, bend=2.5, mass=0.35, shrink=0.0, self_hit=True, wind=None):
    """vs in metres, `pins` a weight per vertex. Returns where it settles."""
    ob = objects(vs, fs, "Cloth")
    g = ob.vertex_groups.new(name="Pin")
    for i, w in enumerate(pins):
        if w > 0:
            g.add([i], float(w), "REPLACE")
    m = ob.modifiers.new("Cloth", "CLOTH")
    c = m.settings
    c.quality = 7
    c.mass = mass
    c.tension_stiffness = c.compression_stiffness = stiff
    c.shear_stiffness = stiff * 0.35
    c.bending_stiffness = bend
    c.tension_damping = c.compression_damping = 12
    c.bending_damping = 1.0
    c.air_damping = 3.0
    c.vertex_group_mass = "Pin"
    c.shrink_min = shrink
    m.collision_settings.distance_min = 0.004
    m.collision_settings.collision_quality = 3
    m.collision_settings.use_self_collision = self_hit
    m.collision_settings.self_distance_min = 0.004
    m.point_cache.frame_start, m.point_cache.frame_end = 1, frames
    sc = bpy.context.scene
    sc.frame_start, sc.frame_end = 1, frames
    t0 = time.monotonic()
    for i in range(1, frames + 1):
        sc.frame_set(i)
        if i % 10 == 0:
            print(i, round(time.monotonic() - t0), 's', flush=True)
    ev = ob.evaluated_get(bpy.context.evaluated_depsgraph_get())
    out = np.array([tuple(v.co) for v in ev.data.vertices])
    sc.frame_set(1)
    bpy.data.objects.remove(ob, do_unlink=True)
    return out


def grid(rows, cols, closed=False, hole=None):
    """Quads of a rows x cols sheet. `hole(r, c)`: true where there's no cloth."""
    fs = []
    for r in range(rows - 1):
        for c in range(cols if closed else cols - 1):
            if hole and hole(r, c):
                continue
            d = (c + 1) % cols
            fs.append((r * cols + c, r * cols + d, (r + 1) * cols + d, (r + 1) * cols + c))
    return fs


class Cloth:
    """A draped piece: points, faces, pattern coordinates in mm, hem wear."""

    def __init__(self, vs, fs, plan, hem):
        self.vs, self.fs, self.plan, self.hem = np.asarray(vs, float), [tuple(int(i) for i in q) for q in fs], np.asarray(plan, float), np.asarray(hem, float)

    def mesh(self):
        ob = objects(self.vs, self.fs, "Drape")
        for name, kind, data in (("Plan", "FLOAT2", self.plan), ("Hem", "FLOAT", self.hem)):
            ob.data.attributes.new(name, kind, "POINT").data.foreach_set("vector" if kind == "FLOAT2" else "value", data.astype("f").ravel())
        return ob


def unseam(c, cols, turn):
    """A sheet simulated as a closed ring, given back the seam it was sewn up
    with, so its pattern lies flat."""
    first = np.arange(0, len(c.vs), cols)
    n = len(c.vs)
    new = {int(v): n + i for i, v in enumerate(first)}
    fs = [tuple(new.get(v, v) for v in q) if max(v % cols for v in q) == cols - 1 and min(v % cols for v in q) == 0 else q for q in c.fs]
    return Cloth(np.vstack([c.vs, c.vs[first]]), fs, np.vstack([c.plan, c.plan[first] + (turn, 0)]), np.concatenate([c.hem, c.hem[first]]))


def reduce(ob, faces):
    n = sum(len(p.vertices) - 2 for p in ob.data.polygons)
    if n > faces:
        apply(ob, "DECIMATE", ratio=faces / n, use_collapse_triangulate=True)
    return ob


def weights_near(points, obs, tag, smooth=30, faces=None, keep=lambda b: True):
    """Bone shares from the nearest metal, then evened out through the cloth."""
    vs, fs, bones, k = [], [], [], 0
    for o in obs:
        names = {g.index: g.name for g in o.vertex_groups}
        for v in o.data.vertices:
            vs.append(v.co)
            bones.append(names[max(v.groups, key=lambda g: g.weight).group])
        fs += [tuple(k + i for i in p.vertices) for p in o.data.polygons]
        k = len(vs)
    tree = BVHTree.FromPolygons([tuple(v) for v in vs], fs)
    out = {}
    for i, p in enumerate(points):
        near = tree.find_nearest(V(p))
        b = bones[fs[near[2]][0]] if near[2] is not None else tag
        if not keep(b):
            b = tag
        out.setdefault(b, np.zeros(len(points)))[i] = 1
    if faces is not None and smooth:
        edges = {tuple(sorted((q[i], q[(i + 1) % len(q)]))) for q in faces for i in range(len(q))}
        e = np.array(sorted(edges))
        deg = np.bincount(e.ravel(), minlength=len(points)).astype(float)
        for b, w in out.items():
            for _ in range(smooth):
                acc = np.bincount(e[:, 0], w[e[:, 1]], len(points)) + np.bincount(e[:, 1], w[e[:, 0]], len(points))
                w = 0.4 * w + 0.6 * acc / np.maximum(deg, 1)
            out[b] = w
    total = sum(out.values())
    return {b: w / total for b, w in out.items() if w.max() > 0.02}


def fold(vs, nr, me, rounds=26, deep=0.0055):
    """0 in the bottom of a fold, 1 along the crest of one."""
    e = np.empty(len(me.edges) * 2, "i4")
    me.edges.foreach_get("vertices", e)
    e = e.reshape(-1, 2)
    n = len(vs)
    deg = np.maximum(np.bincount(e.ravel(), minlength=n), 1)[:, None]
    q = vs.copy()
    for _ in range(rounds):
        q = 0.35 * q + 0.65 * np.stack([np.bincount(e[:, 0], q[e[:, 1], i], n) + np.bincount(e[:, 1], q[e[:, 0], i], n) for i in range(3)], 1) / deg
    k = ((vs - q) * nr).sum(1) / deep
    return np.clip(0.5 + 0.5 * k, 0, 1)


def lay(cloth, weigh, face, back, budget, thick=0.0042, subdivide=1):
    """Into the forge's batches: the outside, the lining, and the edge between."""
    ob = cloth.mesh()
    if f.hi:
        if subdivide:
            apply(ob, "SUBSURF", levels=subdivide, render_levels=subdivide)
    else:
        reduce(ob, budget)
    me = ob.data
    me.update()
    n = len(me.vertices)
    vs = np.array([tuple(v.co) for v in me.vertices])
    nr = np.array([tuple(v.normal) for v in me.vertices])
    # Sewn edges lie on each other: share a normal, so the seam stays shut
    _, same = np.unique(np.round(vs / 0.0004).astype(int), axis=0, return_inverse=True)
    same = same.ravel()
    nr = np.stack([np.bincount(same, nr[:, i]) for i in range(3)], 1)[same]
    nr /= np.maximum(np.linalg.norm(nr, axis=1, keepdims=True), 1e-9)
    plan, hem = np.empty(n * 2, "f"), np.empty(n, "f")
    me.attributes["Plan"].data.foreach_get("vector", plan)
    me.attributes["Hem"].data.foreach_get("value", hem)
    plan = plan.reshape(-1, 2)
    fs = [tuple(p.vertices) for p in me.polygons]
    bm = bmesh.new()
    bm.from_mesh(me)
    rim = [tuple(v.index for v in e.verts) for e in bm.edges if e.is_boundary]
    bm.free()
    bpy.data.objects.remove(ob, do_unlink=True)
    w = weigh(vs, fs)
    out, inn = vs + nr * thick / 2, vs - nr * thick / 2
    t = np.stack([fold(vs, nr, me), hem], 1)
    mm = lambda q: q / (0.001 * f.SCALE) + (0, 0, f.GROUND)
    side, f.side = f.side, 1
    s.add(mm(out), fs, face, 0, True, plan, t, w, True)
    s.add(mm(inn), [tuple(reversed(q)) for q in fs], back, 0, True, plan, t, w, True)
    if f.hi:
        both = np.vstack([out, inn])
        s.add(mm(both), [(a, b, n + b, n + a) for a, b in rim], face, 0, False, np.vstack([plan, plan]), np.vstack([np.stack([t[:, 0], np.ones(n)], 1)] * 2), {b: np.tile(q, 2) for b, q in w.items()}, True)
    f.side = side
    return n


def save(path, c):
    """Draped once and stored: the solver isn't quite repeatable."""
    np.savez_compressed(path, vs=c.vs.astype("f4"), fs=np.array(c.fs, "i4"), plan=c.plan.astype("f4"), hem=c.hem.astype("f2"))


def load(path):
    z = np.load(path)
    return Cloth(z["vs"], z["fs"], z["plan"], z["hem"])


__all__ = ["Cloth", "cos", "drape", "form", "grid", "lay", "load", "save", "unseam", "pi", "sin", "weights_near"]
