"""Guns modelled from photos, in the photo's own pixels (the Uzi and the Type 56; docs/design.md 5.6c).

A part is given by where it is in the side photo, (u, v) in pixels, and how wide the real one is, in millimetres.
One builder makes three meshes: HIGH (dense, only baked from), LOW (first person) and TP (what an enemy carries).

    import gunkit as g
    g.frame(432, 302, 2.244)                    # the photo's origin and scale, pixels a millimetre
    g.kinds({"Steel": ((.3, .3, .3), .35, 1)})
    def receiver(): g.slab([(84, 153), ...], 38, "Phosphate", .5)
    low = g.assemble([("body", [receiver]), ("slide", [bolt])], g.hs.LOW)

+X = muzzle, +Z = up, -Y = the gun's right side, metres.
"""
import math
import os
import subprocess
import sys

import bpy
import bmesh
import numpy as np
from mathutils import Matrix

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bakeutil as bake
import hardsurface as hs

TP = {"name": "tp", "seg": 1, "cyl": .36, "text": False}
MM = .001
SPREAD = .3          # moving parts stand this far apart (along Y) while they bake
FRAME = [0., 0., 1000.]
M = {}


def frame(ox, oy, px_per_mm):
    FRAME[:] = [ox, oy, px_per_mm * 1000.]


X = lambda u: (u - FRAME[0]) / FRAME[2]
Z = lambda v: (FRAME[1] - v) / FRAME[2]
L = lambda px: px / FRAME[2]
high = lambda: hs.D["name"] == "high"
tp = lambda: hs.D["name"] == "tp"


def kinds(table):
    """name: (linear colour, roughness, metal). Only previews show these; finish.py works by name."""
    for name, (colour, rough, metal) in table.items():
        M[name] = hs.material(name, colour, rough, metal)
    return list(M.values())


def fin(ob, kind, b=.4):
    """`b`: the edge break in mm. Small ones only exist on HIGH; the game meshes get them from the bake."""
    if not high() and b < .9:
        ob.data.shade_smooth()
        ob.data.set_sharp_from_angle(angle=math.radians(35))
        return hs.finish(ob, M[kind], 0, smooth=False)
    return hs.finish(ob, M[kind], b * MM, smooth=b > 0)


# ---------------------------------------------------------------- flat and turned parts
def corners(u0, v0, u1, v1, r, n=6):
    """A rectangle with round corners, pixels."""
    n = n if high() else 2 if not tp() else 1
    r = min(r, abs(u1 - u0) * .499, abs(v1 - v0) * .499)
    out = []
    for cu, cv, a0 in ((u1 - r, v0 + r, -90), (u1 - r, v1 - r, 0), (u0 + r, v1 - r, 90), (u0 + r, v0 + r, 180)):
        for i in range(n + 1):
            a = math.radians(a0 + 90 * i / n)
            out.append((cu + r * math.cos(a), cv + r * math.sin(a)))
    return out


def solid(pts, w, y=0.):
    """The bare solid, to cut with or finish later."""
    return hs.side_profile("slab", [(X(u), Z(v)) for u, v in pts], w * MM, y * MM)


def pocket(pts, y, depth, draft):
    """A cutter for a shallow milled pocket in the face at `y` mm: the floor is `draft` mm smaller all round than the
    mouth, over a rounded foot, as a ball-ended cutter leaves it."""
    s, p = 1 if y > 0 else -1, np.array(pts, float)
    c, half = (p.max(0) + p.min(0)) / 2, (p.max(0) - p.min(0)) / 2
    steps = [(-.2, 0), (-.03, 0), (.45, .10), (.75, .32), (.93, .65), (1., 1.)] if high() else [(-.2, 0), (-.03, 0), (.75, .25), (1., 1.)] if not tp() else \
        [(-.2, 0), (-.03, 0), (1., 1.)]
    bm = bmesh.new()
    rings = []
    for d, i in steps:
        q = c + (p - c) * (1 - i * draft * FRAME[2] * MM / half)
        rings.append([bm.verts.new((X(a), (y - s * d * depth) * MM, Z(b))) for a, b in q])
    for a, b in zip(rings[:-1], rings[1:]):
        for i in range(len(a)):
            j = (i + 1) % len(a)
            bm.faces.new((a[i], a[j], b[j], b[i]))
    bm.faces.new(rings[0][::-1])
    bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return hs.mesh_object("pocket", bm)


def smooth(pts, step):
    """The same bends, with a point every `step` px (HIGH and LOW; far off the few given points do)."""
    if tp():
        return pts
    p = np.array(pts, float)
    s = np.concatenate(([0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))))
    t = np.linspace(0, s[-1], max(int(s[-1] / (step / 3 if high() else step)), 2))
    m = np.gradient(p, s, axis=0)
    k = np.clip(np.searchsorted(s, t, "right") - 1, 0, len(s) - 2)
    h = (s[k + 1] - s[k])[:, None]
    a = ((t - s[k]) / h[:, 0])[:, None]
    q = (2 * a ** 3 - 3 * a ** 2 + 1) * p[k] + (a ** 3 - 2 * a ** 2 + a) * h * m[k] + (3 * a ** 2 - 2 * a ** 3) * p[k + 1] + (a ** 3 - a ** 2) * h * m[k + 1]
    return [tuple(c) for c in q]


def slab(pts, w, kind, b=.4, y=0.):
    return fin(solid(pts, w, y), kind, b)


def across(yz, u0, u1, kind, b=.4):
    """A cross-section, (y mm, v px), run along the gun."""
    return fin(hs.section("across", [(y * MM, Z(v)) for y, v in yz], X(u0), X(u1)), kind, b)


def lathe(prof, v, kind, b=.3, verts=32, y=0.):
    """Turned about a line along the bore: [(u, radius in px), ...]."""
    ob = hs.lathe_x("turned", [(X(u), L(r)) for u, r in prof], verts)
    ob.data.transform(__import__("mathutils").Matrix.Translation((0, y * MM, Z(v))))
    return fin(ob, kind, b)


def pin(u, v, r, y, stand, kind, b=.25, verts=16):
    """A round head on a side face. `y` is the face (its sign is the side), `stand` how proud, mm."""
    s = 1 if y > 0 else -1
    return fin(hs.cyl_y("pin", L(r), (stand + 1.) * MM, (X(u), (y + s * (stand - 1.) / 2) * MM, Z(v)), verts), kind, b)


def screw(u, v, r, y, stand, kind, turn=.6):
    ob = pin(u, v, r, y, stand, kind)
    if high():
        s = 1 if y > 0 else -1
        slot = hs.box("slot", (L(r) * 2.4, .9 * MM, L(r) * .32), (0, 0, 0))
        slot.location, slot.rotation_euler = (X(u), (y + s * stand) * MM, Z(v)), (0, turn, 0)
        hs.cut(ob, slot)
    return ob


def turned(prof, kind, at=(0, 0, 0), axis="x", b=.25, verts=32, relief=None):
    """Turned about its own axis: prof = [(distance along it, radius), ...] in mm, standing at `at` (metres) along +x,
    +z or +y. With `relief(along mm, angle rad, radius mm)` -> mm, HIGH is dense enough to carry a knurl."""
    from mathutils import Matrix, Vector
    if relief and high():
        pr = np.array(prof, float)
        s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(pr, axis=0), axis=1))])
        fine = np.unique(np.concatenate([np.arange(0, s[-1], .22), s]))
        pr = np.stack([np.interp(fine, s, pr[:, i]) for i in (0, 1)], 1)
        n = 300
        t = np.linspace(0, 2 * math.pi, n, endpoint=False)
        rings = []
        for x, r in pr:
            k = r + np.asarray(relief(x, t, r)) * np.ones(n)
            rings.append(np.stack((np.full(n, x), k * np.cos(t), k * np.sin(t)), 1) * MM)
        bm = bmesh.new()
        vs = [[bm.verts.new(p) for p in ring_] for ring_ in rings]
        for a, c in zip(vs[:-1], vs[1:]):
            for i in range(n):
                j = (i + 1) % n
                bm.faces.new((a[i], a[j], c[j], c[i]))
        bm.faces.new(vs[0][::-1])
        bm.faces.new(vs[-1])
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        ob = hs.mesh_object("turned", bm)
        b = 0
    else:
        ob = hs.lathe_x("turned", [(x * MM, r * MM) for x, r in prof], verts)
    turn = {"x": Matrix(), "z": Matrix.Rotation(-math.pi / 2, 4, "Y"), "y": Matrix.Rotation(math.pi / 2, 4, "Z")}[axis]
    ob.data.transform(Matrix.Translation(Vector(at)) @ turn)
    return fin(ob, kind, b)


def knurl(pitch, h):
    """A diamond knurl for `turned`."""
    def f(x, t, r):
        a = (t * r + x) / pitch
        c = (t * r - x) / pitch
        n = max(1, round(2 * math.pi * r / pitch)) / (2 * math.pi * r / pitch)      # closes round the part
        a, c = a + t * r * (n - 1) / pitch, c + t * r * (n - 1) / pitch
        return -h * np.maximum(np.abs(2 * (a % 1) - 1), np.abs(2 * (c % 1) - 1)) ** 2
    return f


def strip(path, thick, w, kind, b=.3, y=0., closed=False):
    """A flat bar bent along `path` (px): `thick` in the side view, `w` across, mm."""
    p = np.array(path, float)
    q = thick * FRAME[2] * MM / 2
    d = np.gradient(p, axis=0)
    d /= np.linalg.norm(d, axis=1)[:, None]
    n = np.stack((-d[:, 1], d[:, 0]), 1)
    return slab([tuple(c) for c in np.concatenate((p + n * q, (p - n * q)[::-1]))], w, kind, b, y)


def wire(points, r, kind, closed=False, sides=0):
    """Round bar through 3D points (metres), radius mm."""
    p = np.array(points, float)
    n = sides or (16 if high() else 6 if not tp() else 4)
    t = np.roll(p, -1, 0) - np.roll(p, 1, 0) if closed else np.gradient(p, axis=0)
    t /= np.linalg.norm(t, axis=1)[:, None]
    up = np.eye(3)[np.argmin(np.abs(t).max(0))]      # the axis the bar never runs along, or the section would flip
    bm = bmesh.new()
    rings = []
    for c, d in zip(p, t):
        e = np.cross(d, up)
        e /= np.linalg.norm(e)
        f = np.cross(e, d)
        rings.append([bm.verts.new(c + r * MM * (e * math.cos(a) + f * math.sin(a)))
                      for a in np.linspace(0, 2 * math.pi, n, endpoint=False)])
    for a, c in list(zip(rings[:-1], rings[1:])) + ([(rings[-1], rings[0])] if closed else []):
        for i in range(n):
            j = (i + 1) % n
            bm.faces.new((a[i], a[j], c[j], c[i]))
    if not closed:
        bm.faces.new(rings[0][::-1])
        bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return fin(hs.mesh_object("wire", bm), kind, 0)


def lettering(body, u, v, size, y, kind="Stamp", stand=.05, spacing=1.):
    """Letters centred on (u, v), `size` px high, on the face at `y` mm. Only HIGH has them; finish.py cuts them in."""
    if not high():
        return
    s = 1 if y > 0 else -1
    ob = hs.text("stamp", body, L(size) / .7, (X(u), (y + s * stand / 2) * MM, Z(v)),
                 (math.pi / 2, 0, math.pi if s > 0 else 0), M[kind], stand * MM)
    ob.data.align_x, ob.data.align_y, ob.data.space_character = "CENTER", "CENTER", spacing


# ---------------------------------------------------------------- lofted and pressed parts
def ring(plane, at, a0, a1, half, r0, r1, n, mid=0.):
    """A round-cornered section as n points. plane "x": across the bore at x = `at`, a = z. "z": level at z = `at`,
    a = x. a0..a1 is its extent, `half` its half width, r0 and r1 the corner radii at each end. Metres."""
    pts = []
    for a, b, r, t0 in ((a1, half, r1, 0), (a0, half, r0, 90), (a0, -half, r0, 180), (a1, -half, r1, 270)):
        r = min(r, half * .999, abs(a1 - a0) * .499)
        ca, cb = a + (r if a == a0 else -r), b - math.copysign(r, b)
        for i in range(9):
            t = math.radians(t0 + 90 * i / 8)
            pts.append((ca + r * math.cos(t), cb + r * math.sin(t)))
    p = np.array(pts + pts[:1])
    s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])
    if n < 60:      # few points: put them on the corners, not halfway along a side
        k = max(2, n // 4)
        idx = np.concatenate([np.round(np.linspace(q * 9, q * 9 + 8, k)).astype(int) for q in range(4)])
        p = p[idx]
    else:
        at_s = np.linspace(0, s[-1], n, endpoint=False)
        p = np.stack([np.interp(at_s, s, p[:, i]) for i in (0, 1)], 1)
    a, b = p.T
    c = np.full(len(a), at)
    return np.stack((c, b + mid, a), 1) if plane == "x" else np.stack((a, b + mid, c), 1)


def between(stations, step):
    """Stations (position first) with more put in between, on HIGH."""
    st = np.array(stations, float)
    if not high():
        return st
    n = max(2, int(abs(st[-1, 0] - st[0, 0]) / step))
    at = np.linspace(st[0, 0], st[-1, 0], n)
    order = np.argsort(st[:, 0])
    return np.stack([np.interp(at, st[order, 0], st[order, i]) for i in range(st.shape[1])], 1)


def curve(t, xs, ys):
    """A smooth line through the points that never overshoots them (monotone cubic)."""
    xs, ys, t = (np.asarray(a, float) for a in (xs, ys, t))
    h, d = np.diff(xs), np.diff(ys) / np.diff(xs)
    m = np.concatenate(([d[0]], np.where(d[1:] * d[:-1] > 0, 2 * d[1:] * d[:-1] / np.where(d[1:] + d[:-1] == 0, 1, d[1:] + d[:-1]), 0),
                        [d[-1]]))
    i = np.clip(np.searchsorted(xs, t, "right") - 1, 0, len(h) - 1)
    q = np.clip((t - xs[i]) / h[i], 0, 1)
    return ((2 * q ** 3 - 3 * q ** 2 + 1) * ys[i] + (q ** 3 - 2 * q ** 2 + q) * h[i] * m[i]
            + (3 * q ** 2 - 2 * q ** 3) * ys[i + 1] + (q ** 3 - q ** 2) * h[i] * m[i + 1])


def loft(rings, kind, b=0., relief=None):
    """Skins the rings. `relief(p, normal)` gives a height in metres for each vertex, on HIGH only."""
    bm = bmesh.new()
    vs = [[bm.verts.new(p) for p in r] for r in rings]
    for r, q in zip(vs[:-1], vs[1:]):
        for i in range(len(r)):
            j = (i + 1) % len(r)
            bm.faces.new((r[i], r[j], q[j], q[i]))
    bm.faces.new(vs[0][::-1])
    bm.faces.new(vs[-1])
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=2e-6 if high() else 1.2e-4)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    ob = hs.mesh_object("loft", bm)
    if relief and high():
        emboss(ob, relief)
    return fin(ob, kind, b)


def emboss(ob, relief):
    """Moves each vertex out along its normal by relief(p, normal) metres."""
    me = ob.data
    p, n = np.empty(len(me.vertices) * 3), np.empty(len(me.vertices) * 3)
    me.vertices.foreach_get("co", p)
    me.vertex_normals.foreach_get("vector", n)
    p, n = p.reshape(-1, 3), n.reshape(-1, 3)
    me.vertices.foreach_set("co", (p + n * np.asarray(relief(p, n))[:, None]).ravel())
    me.update()


def pressed(lines, r, h, y, kind, slope=1.):
    """Beads pressed out of sheet steel: `lines` are (u0, v0, u1, v1) spines in px, `r` the half width in px, `h` how
    far they stand off the face at `y`, both mm. They run into the sheet over a fillet, as a press leaves them."""
    s = 1 if y > 0 else -1
    r_mm = L(r) / MM
    if high():
        A = np.array(lines, float)
        pad = L(1) and (r_mm + slope + .6) * FRAME[2] * MM
        u = np.arange(A[:, [0, 2]].min() - pad, A[:, [0, 2]].max() + pad, .35 * FRAME[2] * MM)
        v = np.arange(A[:, [1, 3]].min() - pad, A[:, [1, 3]].max() + pad, .35 * FRAME[2] * MM)
        U, V = np.meshgrid(u, v, indexing="ij")
        d = np.full(U.shape, 1e9)
        for u0, v0, u1, v1 in lines:
            e = np.array((u1 - u0, v1 - v0), float)
            t = np.clip(((U - u0) * e[0] + (V - v0) * e[1]) / max(e @ e, 1e-9), 0, 1)
            q = np.hypot(U - u0 - t * e[0], V - v0 - t * e[1]) / (FRAME[2] * MM) - r_mm
            k = np.clip(.5 + .5 * (q - d) / 1.2, 0, 1)
            d = np.where(d > 1e8, q, q + (d - q) * k - 1.2 * k * (1 - k))
        t = np.clip((slope - d) / (2 * slope), 0, 1)
        out = (y + s * (.01 + h * t * t * (3 - 2 * t))) * MM
        bm = bmesh.new()
        ids = {}

        def vert(i, j):
            if (i, j) not in ids:
                ids[i, j] = bm.verts.new((X(U[i, j]), out[i, j], Z(V[i, j])))
            return ids[i, j]
        near = d < slope + .3
        for i, j in zip(*np.nonzero(near[:-1, :-1] & near[1:, :-1] & near[:-1, 1:] & near[1:, 1:])):
            q = (vert(i, j), vert(i, j + 1), vert(i + 1, j + 1), vert(i + 1, j))
            bm.faces.new(q if s < 0 else q[::-1])
        ob = hs.mesh_object("pressed", bm)
        ob.data.shade_smooth()
        return hs.finish(ob, M[kind], 0, smooth=False)
    ob = None
    k = 2 if tp() else 4
    for i_line, (u0, v0, u1, v1) in enumerate(lines):
        a = math.atan2(v1 - v0, u1 - u0)
        rows = []
        for grow, stand in ((slope * .6, -.05), (-slope * .55, h - .03 * i_line)):      # no two faces in one plane
            q = (r_mm + grow) * FRAME[2] * MM
            rows.append([(X(cu + q * math.cos(a + t0 + math.pi * i / k)), (y + s * stand) * MM,
                          Z(cv + q * math.sin(a + t0 + math.pi * i / k)))
                         for cu, cv, t0 in ((u1, v1, -math.pi / 2), (u0, v0, math.pi / 2)) for i in range(k + 1)])
        bm = bmesh.new()
        lo, up = ([bm.verts.new(p) for p in row] for row in rows)
        for i in range(len(lo)):
            j = (i + 1) % len(lo)
            bm.faces.new((lo[i], lo[j], up[j], up[i]))
        bm.faces.new(up)
        bm.normal_update()
        if up[0].link_faces and bm.faces[:] and sum(f.normal.y for f in bm.faces) * s < 0:
            bmesh.ops.reverse_faces(bm, faces=bm.faces)
        ob = fin(hs.mesh_object("pressed", bm), kind, 0)
    return ob


# ---------------------------------------------------------------- putting it together
def assemble(groups, detail):
    """groups: [(part name, [builders]), ...]. One mesh; `part_id` says which part a face belongs to."""
    hs.set_detail(detail)
    pieces = []
    for i, (_, builders) in enumerate(groups):
        for build in builders:
            build()
        ob = hs.join_parts("piece")
        tag = ob.data.attributes.new("part_id", "INT", "FACE")
        tag.data.foreach_set("value", [i] * len(ob.data.polygons))
        ob.location.y += i * SPREAD
        pieces.append(ob)
        print(detail["name"], groups[i][0], bake.tri_count(ob), "tris", flush=True)
    hs.PARTS.extend(pieces)
    ob = hs.join_parts(detail["name"])
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    print(detail["name"], "total", bake.tri_count(ob), "tris", flush=True)
    return ob


def cull(ob, log=print):
    """Drops the faces nobody can ever see (inside another part of the same piece): their texture goes to the rest."""
    from mathutils import Vector
    from mathutils.bvhtree import BVHTree
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bm.normal_update()
    layer = bm.faces.layers.int["part_id"]
    n = 40
    k = np.arange(n) + .5
    phi, zz = k * math.pi * (3 - 5 ** .5), 1 - 2 * k / n
    dirs = [Vector((math.sqrt(1 - c * c) * math.cos(a), math.sqrt(1 - c * c) * math.sin(a), c)) for a, c in zip(phi, zz)]
    gone = []
    for part in {f[layer] for f in bm.faces}:
        faces = [f for f in bm.faces if f[layer] == part]
        index = {v: i for i, v in enumerate({v for f in faces for v in f.verts})}
        order = sorted(index, key=index.get)
        tree = BVHTree.FromPolygons([v.co for v in order], [[index[v] for v in f.verts] for f in faces])
        for f in faces:
            c, out = f.calc_center_median(), f.normal * (2e-5 if len(f.verts) == 3 else 2.5e-4)      # a twisted quad's middle lies off its face
            spots = [c] + [c.lerp(v.co, t) for v in f.verts for t in (.55, .93)]
            rays = [d for d in dirs if d.dot(f.normal) > .08]
            if not any(tree.ray_cast(p + out, d)[0] is None for p in spots for d in rays):
                gone.append(f)
    before = sum(len(f.verts) - 2 for f in bm.faces)
    bmesh.ops.delete(bm, geom=gone, context="FACES")
    log("culled", before - sum(len(f.verts) - 2 for f in bm.faces), "of", before, "tris", flush=True)
    bm.to_mesh(ob.data)
    bm.free()


def settle(low, shift=(0, 0, 0)):
    """The parts back in their places after the bake, and the gun moved to the frame its hands expect."""
    me = low.data
    part = me.attributes["part_id"].data
    of = np.zeros(len(me.vertices))
    for p in me.polygons:
        of[list(p.vertices)] = part[p.index].value
    co = np.empty(len(of) * 3)
    me.vertices.foreach_get("co", co)
    co = co.reshape(-1, 3)
    co[:, 1] -= of * SPREAD
    me.vertices.foreach_set("co", (co + np.array(shift)).ravel())
    me.update()


def split(low, names):
    out = []
    for i, name in enumerate(names):
        ob = low.copy()
        ob.data = low.data.copy()
        ob.name = ob.data.name = name
        hs.link(ob)
        bm = bmesh.new()
        bm.from_mesh(ob.data)
        layer = bm.faces.layers.int["part_id"]
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if f[layer] != i], context="FACES")
        bm.to_mesh(ob.data)
        bm.free()
        ob.data.attributes.remove(ob.data.attributes["part_id"])
        out.append(ob)
    bpy.data.objects.remove(low, do_unlink=True)
    return out


def produce(groups, detail, stem, path, finish_py, maps, bake_size, tex_size, shift=(0, 0, 0), one_mesh="",
            boost=None, closeup=None, cage=.0009, ray=.0032, margin=.0014, lamps=0., pivots=None, parents=None):
    """Builds, bakes, finishes and exports one version. `stem` names the maps and the material; `one_mesh` joins the
    parts under that name (an enemy's gun is one draw); `lamps` is how bright its emission map shines, if it has one; `pivots` gives a part its
    own origin, {name: (x, y, z)} in metres, for the game to turn it about; `parents` hangs a part on another, {child:
    parent}, so they move as one."""
    hi, lo = assemble(groups, hs.HIGH), assemble(groups, detail)
    cull(lo)
    bake.unwrap(lo, boost=boost, angle_deg=38, margin=margin, closeup=closeup)
    bake.bake_maps(hi, lo, list(M.values()), bake_size, maps, SPREAD, cage=cage, ray=ray)
    bpy.data.objects.remove(hi, do_unlink=True)
    tex_dir = os.path.join(os.path.dirname(os.path.abspath(path)), "textures")
    subprocess.run(["python3", finish_py, "--maps", maps, "--out", tex_dir, "--name", stem, "--size", str(tex_size)],
                   check=True)
    tex = {k: bpy.data.images.load(os.path.join(tex_dir, f"{stem}_{k}.png")) for k in ("basecolor", "orm", "normal") + (("emission",) if lamps else ())}
    for k in ("orm", "normal"):
        tex[k].colorspace_settings.name = "Non-Color"
    bake.apply_baked_material(lo, tex, stem, emission_strength=lamps)
    settle(lo, shift)
    if one_mesh:
        lo.name = lo.data.name = one_mesh
        lo.data.attributes.remove(lo.data.attributes["part_id"])
        out = [lo]
    else:
        out = split(lo, [n for n, _ in groups])
    for ob in out:
        at = (pivots or {}).get(ob.name)
        if at:
            ob.data.transform(Matrix.Translation([-c for c in at]))
            ob.location = at
        ob.modifiers.new("export_faces", "TRIANGULATE")
    by_name = {ob.name: ob for ob in out}
    for child, parent in (parents or {}).items():
        by_name[child].parent = by_name[parent]
        by_name[child].location -= by_name[parent].location
    bake.export_gltf_many(out, path)
    return out


# ---------------------------------------------------------------- quick pictures
def snapshots(obs, out, views, tag):
    """Studio renders in flat materials: is the shape right? (The finish is judged in the game, not here.)"""
    from mathutils import Vector
    sc = bpy.context.scene
    sc.render.engine, sc.cycles.device, sc.cycles.samples = "CYCLES", "CPU", 24
    sc.view_settings.view_transform = "AgX"
    sc.world = sc.world or bpy.data.worlds.new("w")
    sc.world.color = (.25, .26, .28)
    pts = [ob.matrix_world @ Vector(c) for ob in obs for c in ob.bound_box]
    lo, hi = (Vector([f(p[i] for p in pts) for i in range(3)]) for f in (min, max))
    c, size = (lo + hi) / 2, (hi - lo).length
    for loc, energy, s in (((c.x - .3, .9, .9), 30, .8), ((c.x + .4, -.9, .8), 30, .8), ((c.x - .8, .3, .2), 8, .5)):
        light = bpy.data.lights.new("l", "AREA")
        light.energy, light.size = energy, s
        ob = hs.link(bpy.data.objects.new("l", light))
        ob.location = loc
        ob.rotation_euler = (c - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    cam = sc.camera = hs.link(bpy.data.objects.new("cam", bpy.data.cameras.new("cam")))
    cam.data.clip_start = .005
    os.makedirs(out, exist_ok=True)
    for v in views:
        flat = v in ("side", "left")
        at, to = {"side": ((c.x, -2, c.z), c), "left": ((c.x, 2, c.z), c),
                  "eye": ((lo.x - .16, .2, hi.z + .1), Vector((c.x - .02, 0, c.z + .03))),
                  "rear": ((lo.x - .05, .26, hi.z + .08), Vector((lo.x + .14, 0, hi.z - .06))),
                  "front": ((hi.x + .16, .3, hi.z + .06), Vector((c.x + .08, 0, c.z + .03))),
                  "right": ((c.x + .1, -.42, hi.z + .06), Vector((c.x, 0, c.z + .02))),
                  "aim": ((lo.x - .02, 0, hi.z), Vector((c.x, 0, hi.z)))}[v]
        cam.data.type = "ORTHO" if flat else "PERSP"
        cam.data.ortho_scale = max(hi.x - lo.x, (hi.z - lo.z) * 1.7) * 1.04
        cam.data.lens = 34
        cam.location = at
        cam.rotation_euler = (Vector(to) - Vector(at)).to_track_quat("-Z", "Y").to_euler()
        sc.render.resolution_x, sc.render.resolution_y = 1100, 650
        sc.render.filepath = os.path.join(out, f"{tag}_{v}.png")
        bpy.ops.render.render(write_still=True)
