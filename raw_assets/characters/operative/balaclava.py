"""The operative's open-face wool balaclava for the main menu (owner, 2026-12-14).

The first hood (2026-12-14, procedural in GDScript) was a 23 cm black dome over the whole head with an eye
slot, the mouth covered. The owner: "way too big and round"; what he wanted covered was "the weird shit on
the neck, not the actual face", the parts of the bare head that don't read as a normal man: the neck
column, the jaw running straight into it, the ears and the hair. Wanted: "detailed with a gray or military
wool texture".

So this is a fitted, open-face issue balaclava in grey 1x1 rib-knit wool:
- The shell is the operative's own bare head (assets/characters/operative/operative.gltf, `operative_head`,
  skin only) as a signed distance field, grown by the wool (2.5 mm) and the hair flattened under it (up to
  4.5 mm on the crown), the ears smoothed into soft mounds, the neck bunched in a few horizontal folds, and
  ending inside the suit's neck seal. So it sits on the head like cloth, not a dome.
- The opening is placed from the owner's face landmarks (likeness/face_shape.npy): just above the brows,
  13 mm outside the eye corners, across the chin below the lower lip. Eyes, nose, cheeks and mouth show.
- The face inside the opening is a patch cut from the bare head mesh (same UVs: it keeps the head's
  texture), so the game hides the whole bare head and shows face + hood.
- A rolled, ribbed binding runs round the opening and covers the cut edges.
- Texture: a tileable 1x1 rib knit (V-stitch knit wales, recessed purl wales) with heathered grey fibres,
  1024 px: base colour, normal, ORM. Wales run up the head and gather at the crown like a real knit.
- Skinned like the bare head: the head bone, blending to the neck below the jaw.

Run:
  tools/blender.sh raw_assets/characters/operative/balaclava.py --out assets/characters/operative/balaclava.gltf \\
      --preview docs/previews/balaclava
"""
import argparse
import math
import os
import subprocess
import sys
import time

import bpy
import bmesh
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", "..", ".."))
sys.path.insert(0, os.path.join(HERE, "..", "..", "_lib"))
import sdf  # noqa: E402
from sdf import F32  # noqa: E402

V = Vector
argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
ap = argparse.ArgumentParser()
ap.add_argument("--out", default="")
ap.add_argument("--preview", default="")
ap.add_argument("--tex", type=int, default=1024)
ap.add_argument("--samples", type=int, default=48)
ap.add_argument("--h", type=float, default=0.002, help="shell field resolution (m)")
args = ap.parse_args(argv)
T0 = time.time()


def log(*a):
    print(f"[balaclava {time.time() - T0:6.1f}s]", *a, flush=True)


MODEL = os.path.join(ROOT, "assets", "characters", "operative", "operative.gltf")
LIKE = os.path.join(HERE, "likeness")
FACE_O = np.array((0.0, -0.082, 1.762))   # as in build.py: the landmark frame's origin (between the eyes)

# Wool
WOOL = 0.0025          # thickness over skin (m)
HAIR_FLAT = 0.0035     # curly hair pressed flat under it, on the crown
BOTTOM_Z = 1.565       # inside the suit's neck seal (front 1.60, back 1.64)

# Knit: 1x1 rib. One texture tile holds WALES wales x ROWS rows; TILES_AROUND tiles go round the head.
WALES, ROWS = 32, 40
TILES_AROUND = 6
TILE_H = 0.097         # m of head per tile vertically (about the tile's width round the cranium)

# ====================================================================== scene and the operative
bpy.ops.wm.read_factory_settings(use_empty=True)
for o in list(bpy.data.objects):
    bpy.data.objects.remove(o)
scene = bpy.context.scene
COL = scene.collection
bpy.ops.import_scene.gltf(filepath=MODEL)
RIG = next(o for o in bpy.data.objects if o.type == "ARMATURE")
SUIT = bpy.data.objects["operative"]
HELM = bpy.data.objects["operative_helmet"]
HEAD = bpy.data.objects["operative_head"]
HEAD_MAT = HEAD.data.materials[0]


def link(ob):
    COL.objects.link(ob)
    return ob


def world_verts(ob):
    a = np.empty(len(ob.data.vertices) * 3)
    ob.data.vertices.foreach_get("co", a)
    a = a.reshape(-1, 3)
    M = np.array(ob.matrix_world)
    return a @ M[:3, :3].T + M[:3, 3]


def landmarks():
    return np.load(os.path.join(LIKE, "face_shape.npy")).astype(float) + FACE_O


LM = landmarks()

# ====================================================================== the face opening
# A superellipse seen from the front: flat across the forehead, rounder round the chin.
EYE_X = 0.5 * (abs(LM[33][0]) + abs(LM[263][0]))
BROW_Z = 0.5 * (LM[105][2] + LM[334][2])
LIP_BOT_Z = LM[17][2]
CHIN_Z = LM[152][2]
OPEN_TOP = BROW_Z + 0.012
OPEN_BOT = LIP_BOT_Z - 0.55 * (LIP_BOT_Z - CHIN_Z)
OPEN_ZC = 0.5 * (OPEN_TOP + OPEN_BOT)
OPEN_B = 0.5 * (OPEN_TOP - OPEN_BOT)
OPEN_A_TOP = EYE_X + 0.0135
OPEN_A_BOT = EYE_X + 0.004
OPEN_FRONT_Y = -0.015  # only the front of the head is cut
log(f"opening: z {OPEN_BOT:.4f}..{OPEN_TOP:.4f}, half width {OPEN_A_TOP:.4f}/{OPEN_A_BOT:.4f}")


def opening(x, z, grow=0.0):
    """< 1 inside the opening (front projection); `grow` widens it (m)."""
    up = z >= OPEN_ZC
    a = np.where(up, OPEN_A_TOP, OPEN_A_BOT) + grow
    n = np.where(up, 3.2, 2.3)
    b = OPEN_B + grow
    return np.abs(x / a) ** n + np.abs((z - OPEN_ZC) / b) ** n


def opening_point(t):
    """Point (x, z) on the opening's rim at parameter t (radians, 0 = top centre, clockwise from the front)."""
    s, c = math.sin(t), math.cos(t)
    up = c >= 0
    a = OPEN_A_TOP if up else OPEN_A_BOT
    n = 3.2 if up else 2.3
    x = a * math.copysign(abs(s) ** (2 / n), s)
    z = OPEN_ZC + OPEN_B * math.copysign(abs(c) ** (2 / n), c)
    return x, z


# ====================================================================== skin of the bare head
def connected(bm, start):
    """Vertices connected to `start`."""
    seen = {start}
    stack = [start]
    while stack:
        v = stack.pop()
        for e in v.link_edges:
            w = e.other_vert(v)
            if w not in seen:
                seen.add(w)
                stack.append(w)
    return seen


def skin_verts(bm):
    """The skin: the connected part of the welded head holding its lowest vertex (the neck). The hair is
    another part; three small loose bits sit inside the mouth corner and are left out."""
    bm.verts.ensure_lookup_table()
    return connected(bm, min(bm.verts, key=lambda v: v.co.z))


def hair_verts(bm):
    """The hair: the part holding the topmost vertex."""
    bm.verts.ensure_lookup_table()
    return connected(bm, max(bm.verts, key=lambda v: v.co.z))


def skin_part(ob):
    """A copy of the head mesh's skin (the hair removed)."""
    me = ob.data.copy()
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-6)   # the export splits it at UV seams
    skin = skin_verts(bm)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if v not in skin], context="VERTS")
    bm.to_mesh(me)
    bm.free()
    sk = link(bpy.data.objects.new("skin", me))
    sk.matrix_world = ob.matrix_world
    return sk


SKIN = skin_part(HEAD)
log("skin verts", len(SKIN.data.vertices), "of", len(HEAD.data.vertices))
SV = world_verts(SKIN)
STRI = []
for p in SKIN.data.polygons:
    vs = list(p.vertices)
    for i in range(1, len(vs) - 1):
        STRI.append((vs[0], vs[i], vs[i + 1]))
BVH_SKIN = BVHTree.FromPolygons([tuple(v) for v in SV], STRI)


def signed_dist(P, maxd=0.05):
    out = np.full(len(P), maxd)
    for i in range(len(P)):
        r = BVH_SKIN.find_nearest(V(P[i]), maxd)
        if r[0] is not None:
            out[i] = r[3] if (V(P[i]) - r[0]).dot(r[1]) >= 0 else -r[3]
    return out


SIGN = 1.0 if signed_dist(np.array([[0.0, 0.012, 1.75]]), 0.2)[0] < 0 else -1.0   # outward normals?
log("skin winding", "outward" if SIGN > 0 else "inward (flipped)")

# ====================================================================== the hood field
H = args.h
grid = sdf.Grid((-0.108, -0.142, BOTTOM_Z - 0.008), (0.108, 0.138, 1.912), H)
X, Y, Z = (np.broadcast_to(c, grid.shape).astype(np.float64) for c in grid.coords())
# Distance to the skin: exact in a band round the surface, coarse elsewhere (sign is all that matters there).
st = 3
Pc = np.stack([X[::st, ::st, ::st].ravel(), Y[::st, ::st, ::st].ravel(), Z[::st, ::st, ::st].ravel()], 1)
Dc = (SIGN * signed_dist(Pc, 0.06)).reshape(X[::st, ::st, ::st].shape)
D = np.repeat(np.repeat(np.repeat(Dc, st, 0), st, 1), st, 2)[:grid.shape[0], :grid.shape[1], :grid.shape[2]]
band = np.nonzero(np.abs(D) < 0.016)
Pb = np.stack([X[band], Y[band], Z[band]], 1)
log("band points", len(Pb))
D = D.astype(np.float64)
D[band] = SIGN * signed_dist(Pb, 0.03)
log("skin field done")


def hairline(x, y):   # build.py: where the hair starts on the skull
    h = np.interp(y, [-0.14, -0.085, -0.055, -0.02, 0.035, 0.07, 0.14], [1.8, 1.8, 1.792, 1.786, 1.78, 1.725, 1.69])
    temple = sdf.ss((np.abs(x) - 0.04) / 0.03) * sdf.ss((-y - 0.03) / 0.03) * 0.008
    return h + temple


F = D.copy()
# Ears: the wool bridges over them; a soft mound, not an ear.
for sx in (1.0, -1.0):
    Rear = sdf.rot((0, 0, 1), 22 * sx) @ sdf.rot((0, 1, 0), 8 * sx)
    cover = sdf.Ellipsoid((0.0745 * sx, 0.014, 1.748), (0.0105, 0.027, 0.036), Rear)(X, Y, Z)
    F = sdf.smin(F, cover, 0.012)
# Under the jaw the wool runs straight from the chin to the throat.
F = sdf.smin(F, sdf.RoundCone((0, -0.06, 1.652), (0, -0.026, 1.6), 0.012, 0.03)(X, Y, Z), 0.014)
for sx in (1.0, -1.0):   # and from the angle of the jaw down the side of the neck
    F = sdf.smin(F, sdf.RoundCone((0.05 * sx, -0.02, 1.672), (0.035 * sx, 0.0, 1.605), 0.008, 0.022)(X, Y, Z), 0.012)
# Hair pressed flat on the crown, the wool over everything.
hair = sdf.ss((Z - hairline(X, Y) + 0.006) / 0.03)
F = F - HAIR_FLAT * hair - WOOL
# The neck: a few soft horizontal folds where the wool bunches (not under the chin).
th = np.arctan2(X, -(Y - 0.015))
fold_w = sdf.ss((1.646 - Z) / 0.022) * sdf.ss((Z - 1.578) / 0.012) * (0.55 + 0.45 * sdf.ss((Y + 0.035) / 0.03))
F = F + 0.0007 * fold_w * np.sin(2 * math.pi * (Z - 1.57) / 0.0135 + 0.9 * np.sin(2 * th + 0.7) + 0.4 * np.sin(5 * th))
# A knit crown sits a little flatter than the skull's egg.
F = sdf.smax(F, Z - 1.882, 0.03)
# Open at the bottom, inside the suit.
F = np.maximum(F, BOTTOM_Z - Z)
log("hood field done")

me = sdf.to_mesh("balaclava", F.astype(F32), grid)
SHELL = link(bpy.data.objects.new("balaclava", me))
del X, Y, Z, D, F
log("shell quads", len(me.polygons))


def apply_mod(ob, kind, **kw):
    m = ob.modifiers.new(kind.lower(), kind)
    for k, v in kw.items():
        setattr(m, k, v)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.modifier_apply(modifier=m.name)


apply_mod(SHELL, "SMOOTH", factor=0.6, iterations=4)
# Ray-cast surface for the binding, before the opening is cut.
SHV = world_verts(SHELL)
BVH_SHELL = BVHTree.FromPolygons([tuple(v) for v in SHV], [tuple(p.vertices) for p in SHELL.data.polygons])

bm = bmesh.new()
bm.from_mesh(SHELL.data)
cut = []
for f in bm.faces:
    c = f.calc_center_median()
    if c.z < BOTTOM_Z + 0.0015 or (c.y < OPEN_FRONT_Y and opening(np.array(c.x), np.array(c.z)) < 1.0):
        cut.append(f)
bmesh.ops.delete(bm, geom=cut, context="FACES")
# Stray islands left by the cut.
bm.faces.ensure_lookup_table()
seen = set()
parts = []
for f in bm.faces:
    if f in seen:
        continue
    part, stack = [], [f]
    seen.add(f)
    while stack:
        g = stack.pop()
        part.append(g)
        for e in g.edges:
            for h in e.link_faces:
                if h not in seen:
                    seen.add(h)
                    stack.append(h)
    parts.append(part)
parts.sort(key=len, reverse=True)
for part in parts[1:]:
    bmesh.ops.delete(bm, geom=part, context="FACES")
bmesh.ops.triangulate(bm, faces=bm.faces[:])
bm.to_mesh(SHELL.data)
bm.free()
dec = SHELL.modifiers.new("dec", "DECIMATE")
dec.ratio = min(1.0, 14000 / max(1, len(SHELL.data.polygons)))
dec.use_collapse_triangulate = True
bpy.context.view_layer.objects.active = SHELL
bpy.ops.object.modifier_apply(modifier=dec.name)
log("shell tris", len(SHELL.data.polygons))


# ====================================================================== the binding round the opening
def binding():
    n = 220
    pts, nors = [], []
    for i in range(n):
        x, z = opening_point(2 * math.pi * i / n)
        hit = BVH_SHELL.ray_cast(V((x, -0.3, z)), V((0, 1, 0)), 0.5)
        if hit[0] is None:
            raise RuntimeError(f"binding ray missed at {x:.3f}, {z:.3f}")
        pts.append(np.array(hit[0][:]))
        nn = np.array(hit[1][:])
        nors.append(nn if nn[1] < 0 else -nn)   # out of the head
    P = np.array(pts)
    N = np.array(nors)
    for _ in range(3):   # smooth the rim and its normals
        P = 0.25 * np.roll(P, 1, 0) + 0.5 * P + 0.25 * np.roll(P, -1, 0)
        N = 0.25 * np.roll(N, 1, 0) + 0.5 * N + 0.25 * np.roll(N, -1, 0)
    N /= np.linalg.norm(N, axis=1)[:, None]
    T = np.roll(P, -1, 0) - np.roll(P, 1, 0)
    T /= np.linalg.norm(T, axis=1)[:, None]
    S = np.cross(N, T)
    S /= np.linalg.norm(S, axis=1)[:, None]
    ctr = np.array((0.0, -0.1, OPEN_ZC))
    flip = ((P - ctr) * S).sum(1) < 0           # S points away from the opening
    S[flip] *= -1
    seg = np.linalg.norm(np.roll(P, -1, 0) - P, axis=1)
    arc = np.concatenate([[0.0], np.cumsum(seg)])
    m = 16
    half_w, up, down = 0.0056, 0.0034, 0.0045   # across the band, above the wool, down to the skin
    shift = 0.0012                               # out over the cut edge
    wraps = max(1, round(arc[-1] / 0.07))           # whole tiles round the rim: no seam in the ribs
    verts, uvs = [], []
    for i in range(n + 1):
        k = i % n
        for j in range(m + 1):
            ph = 2 * math.pi * j / m
            c, s = math.cos(ph), math.sin(ph)
            h = up * s if s >= 0 else down * s
            # Rolled toward the face: the inner edge sits lower than the outer.
            w = half_w * c
            q = P[k] + N[k] * (h - 0.0012 * max(0.0, -c)) + S[k] * (w + shift)
            verts.append(q)
            uvs.append((arc[i] / arc[-1] * wraps, (j / m) * 0.032 / TILE_H))
    faces = []
    for i in range(n):
        for j in range(m):
            a = i * (m + 1) + j
            b = (i + 1) * (m + 1) + j
            faces.append((a, a + 1, b + 1, b))
    me = bpy.data.meshes.new("balaclava_binding")
    me.from_pydata([tuple(v) for v in verts], [], faces)
    uvl = me.uv_layers.new(name="UVMap")
    for poly in me.polygons:
        for li in poly.loop_indices:
            uvl.data[li].uv = uvs[me.loops[li].vertex_index]
    me.update()
    ob = link(bpy.data.objects.new("balaclava_binding", me))
    # Faces point out (the ring is traversed so that outward is consistent with the shell).
    bm = bmesh.new()
    bm.from_mesh(me)
    bm.normal_update()
    ctr_v = V((0, 0.012, 1.74))
    outward = sum(((f.calc_center_median() - ctr_v).normalized().dot(f.normal)) for f in bm.faces)
    if outward < 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces[:])
    bm.to_mesh(me)
    bm.free()
    return ob


BIND = binding()
log("binding tris", 2 * len(BIND.data.polygons))


# ====================================================================== UVs on the shell
def shell_uvs(ob):
    """Wales up the head (u round it, seam at the back), rows by arc length up the meridian."""
    me = ob.data
    P = world_verts(ob)
    th = np.arctan2(P[:, 0], -(P[:, 1] - 0.012))
    u = (th / (2 * math.pi) + 0.5) * TILES_AROUND
    c = np.array((0.0, 0.012, 1.745))
    d = P - c
    el = np.arctan2(d[:, 2], np.hypot(d[:, 0], d[:, 1]))
    s = np.where(d[:, 2] > 0, 0.092 * el, d[:, 2])
    v = s / TILE_H
    uvl = me.uv_layers.new(name="UVMap") if not me.uv_layers else me.uv_layers[0]
    for poly in me.polygons:
        idx = [me.loops[li].vertex_index for li in poly.loop_indices]
        us = u[idx].copy()
        if us.max() - us.min() > TILES_AROUND / 2:    # across the seam: the texture repeats every 1
            us[us < TILES_AROUND / 2] += TILES_AROUND
        for li, uu, vi in zip(poly.loop_indices, us, idx):
            uvl.data[li].uv = (uu, v[vi])


shell_uvs(SHELL)


# ====================================================================== the face patch
def face_patch():
    me = HEAD.data.copy()
    me.name = "balaclava_face"
    ob = link(bpy.data.objects.new("balaclava_face", me))
    ob.matrix_world = HEAD.matrix_world
    if not ob.vertex_groups:   # older Blender keeps the group names on the object
        for vg in HEAD.vertex_groups:
            ob.vertex_groups.new(name=vg.name)
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-6)
    bm.verts.ensure_lookup_table()
    bm.verts.index_update()
    M = np.array(ob.matrix_world)
    P = np.array([v.co[:] for v in bm.verts]) @ M[:3, :3].T + M[:3, 3]
    # The skin only, the faces inside the opening plus a margin under the wool.
    inside = (P[:, 1] < OPEN_FRONT_Y + 0.006) & (opening(P[:, 0], P[:, 2], 0.009) < 1.0)
    keep = np.zeros(len(P), bool)
    for v in skin_verts(bm):
        keep[v.index] = inside[v.index]
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if not all(keep[v.index] for v in f.verts)], context="FACES")
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    bm.to_mesh(me)
    bm.free()
    return ob


FACE = face_patch()
log("face patch tris", sum(len(p.vertices) - 2 for p in FACE.data.polygons))


# ---------------------------------------------------------------- the face's own texture
# The bare head's bake caught the hanging forelock on the forehead skin (it shows as a brown drip once the
# hair is gone). The patch gets its own 1024 texture: baked from the bare head's material onto one
# conformal island, then the skin under the forelock is cloned over from the forehead beside it.
FACE_TEX = 1024


def hair_points():
    bm = bmesh.new()
    bm.from_mesh(HEAD.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-6)
    M = np.array(HEAD.matrix_world)
    P = np.array([v.co[:] for v in hair_verts(bm)])
    bm.free()
    return P @ M[:3, :3].T + M[:3, 3]


def unwrap_one_island(ob):
    me = ob.data
    while me.uv_layers:
        me.uv_layers.remove(me.uv_layers[0])
    me.uv_layers.new(name="UVMap")
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.mark_seam(clear=True)
    bpy.ops.uv.unwrap(method="CONFORMAL", margin=0.02)
    bpy.ops.object.mode_set(mode="OBJECT")


def new_image(name, size, non_color):
    img = bpy.data.images.new(name, size, size, alpha=False)
    img.colorspace_settings.name = "Non-Color" if non_color else "sRGB"
    return img


def pixels(img):
    a = np.empty(img.size[0] * img.size[1] * 4, np.float32)
    img.pixels.foreach_get(a)
    return a.reshape(img.size[1], img.size[0], 4)


def bake_face(src, dst, size):
    """HEAD_MAT on `src` (the bare head's UVs) -> images on `dst` (its own UVs)."""
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    if sc.world is None:
        sc.world = bpy.data.worlds.new("bake_world")
    tmat = bpy.data.materials.new("face_bake_target")
    tnode = tmat.node_tree.nodes.new("ShaderNodeTexImage")
    tmat.node_tree.nodes.active = tnode
    dst.data.materials.clear()
    dst.data.materials.append(tmat)
    bpy.ops.object.select_all(action="DESELECT")
    src.select_set(True)
    dst.select_set(True)
    bpy.context.view_layer.objects.active = dst

    def bake(kind, img, samples):
        tnode.image = img
        sc.cycles.samples = samples
        bpy.ops.object.bake(type=kind, use_selected_to_active=True, cage_extrusion=0.002,
                            max_ray_distance=0.005, margin=16, use_clear=True)

    nt = HEAD_MAT.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    out = next(n for n in nt.nodes if n.type == "OUTPUT_MATERIAL")
    surf = out.inputs["Surface"]
    occl = next((n.inputs["Occlusion"] for n in nt.nodes if n.type == "GROUP" and "Occlusion" in n.inputs), None)
    imgs = {}
    for key, sock, non_color in (("base", bsdf.inputs["Base Color"], False), ("rough", bsdf.inputs["Roughness"], True),
                                 ("ao", occl, True)):
        emit = nt.nodes.new("ShaderNodeEmission")
        if sock is not None and sock.is_linked:
            nt.links.new(sock.links[0].from_socket, emit.inputs["Color"])
        else:
            v = 1.0 if sock is None else sock.default_value
            emit.inputs["Color"].default_value = tuple(v) if hasattr(v, "__len__") else (v, v, v, 1)
        nt.links.new(emit.outputs["Emission"], surf)
        imgs[key] = new_image(f"face_{key}", size, non_color)
        bake("EMIT", imgs[key], 1)
        nt.nodes.remove(emit)
        nt.links.new(bsdf.outputs["BSDF"], surf)
        log("baked face", key)
    imgs["normal"] = new_image("face_normal_raw", size, True)
    bake("NORMAL", imgs["normal"], 4)
    log("baked face normal")
    return imgs


def texel_positions(ob, size):
    """3D point under each texel of `ob`'s UVs ((size, size, 3), NaN where nothing is mapped)."""
    me = ob.data
    me.calc_loop_triangles()
    uvl = me.uv_layers.active.data
    Pv = world_verts(ob)
    out = np.full((size, size, 3), np.nan)
    for lt in me.loop_triangles:
        uv = np.array([uvl[li].uv[:] for li in lt.loops]) * size - 0.5
        p = Pv[list(lt.vertices)]
        x0, y0 = np.floor(uv.min(0)).astype(int)
        x1, y1 = np.ceil(uv.max(0)).astype(int)
        xs, ys = np.meshgrid(np.arange(max(x0, 0), min(x1, size - 1) + 1), np.arange(max(y0, 0), min(y1, size - 1) + 1))
        if xs.size == 0:
            continue
        a, b, c = uv
        den = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
        if abs(den) < 1e-12:
            continue
        w0 = ((b[1] - c[1]) * (xs - c[0]) + (c[0] - b[0]) * (ys - c[1])) / den
        w1 = ((c[1] - a[1]) * (xs - c[0]) + (a[0] - c[0]) * (ys - c[1])) / den
        w2 = 1 - w0 - w1
        m = (w0 >= -0.02) & (w1 >= -0.02) & (w2 >= -0.02)
        out[ys[m], xs[m]] = w0[m, None] * p[0] + w1[m, None] * p[1] + w2[m, None] * p[2]
    return out


def uv_at(ob, bvh, tris_uv, tris_v, Pv, q):
    r = bvh.find_nearest(V(q), 0.03)
    if r[0] is None:
        return None
    i = r[2]
    a, b, c = Pv[tris_v[i]]
    p = np.array(r[0][:])
    e0, e1, ep = b - a, c - a, p - a
    d00, d01, d11, d20, d21 = e0 @ e0, e0 @ e1, e1 @ e1, ep @ e0, ep @ e1
    den = max(d00 * d11 - d01 * d01, 1e-18)
    w1 = (d11 * d20 - d01 * d21) / den
    w2 = (d00 * d21 - d01 * d20) / den
    return tris_uv[i][0] * (1 - w1 - w2) + tris_uv[i][1] * w1 + tris_uv[i][2] * w2


def sample(img_px, uv):
    h, w = img_px.shape[:2]
    x = np.clip(uv[0] * w - 0.5, 0, w - 1.001)
    y = np.clip(uv[1] * h - 0.5, 0, h - 1.001)
    x0, y0 = int(x), int(y)
    fx, fy = x - x0, y - y0
    return ((img_px[y0, x0] * (1 - fx) + img_px[y0, x0 + 1] * fx) * (1 - fy)
            + (img_px[y0 + 1, x0] * (1 - fx) + img_px[y0 + 1, x0 + 1] * fx) * fy)


def repair_forelock(ob, imgs, size):
    """Clones forehead skin over the texels the forelock hung in front of."""
    hp = hair_points()
    Pt = texel_positions(ob, size)
    valid = ~np.isnan(Pt[..., 0])
    # The forelock: the curl hanging below the hairline in the middle of the forehead (the rest of the
    # fringe is under the binding).
    front = hp[(np.abs(hp[:, 0] + 0.004) < 0.008) & (hp[:, 1] < -0.075) & (hp[:, 2] < 1.7865)
               & (hp[:, 2] > BROW_Z - 0.012)]
    log("forelock hair points", len(front), "x", front[:, 0].min().round(4) if len(front) else "-",
        front[:, 0].max().round(4) if len(front) else "-", "z", front[:, 2].min().round(4) if len(front) else "-")
    if len(front) == 0:
        return
    from mathutils.kdtree import KDTree
    # The curl hangs from the hairline: mask from its tip up under the binding.
    lift = np.arange(0.0, OPEN_TOP - front[:, 2].min() + 0.002, 0.002)
    marks = [(p[0], p[2] + dz) for p in front for dz in lift]
    kd = KDTree(len(marks))
    for i, (mx_, mz) in enumerate(marks):
        kd.insert(V((mx_, 0.0, mz)), i)
    kd.balance()
    mask = np.zeros((size, size))
    ys, xs = np.nonzero(valid)
    for y, x in zip(ys, xs):
        p = Pt[y, x]
        d = kd.find(V((p[0], 0.0, p[2])))[2]
        mask[y, x] = sdf.ss((0.0055 - d) / 0.004)
    me = ob.data
    me.calc_loop_triangles()
    uvl = me.uv_layers.active.data
    Pv = world_verts(ob)
    tris_v = [list(lt.vertices) for lt in me.loop_triangles]
    tris_uv = [np.array([uvl[li].uv[:] for li in lt.loops]) for lt in me.loop_triangles]
    bvh = BVHTree.FromPolygons([tuple(v) for v in Pv], tris_v)
    px = {k: pixels(v) for k, v in imgs.items()}
    ys, xs = np.nonzero(mask > 0)
    log("forelock texels", len(ys))
    src = {k: v.copy() for k, v in px.items()}
    for y, x in zip(ys, xs):
        # Forehead skin from both sides at the same height, averaged.
        uvs = [uv_at(ob, bvh, tris_uv, tris_v, Pv, Pt[y, x] + np.array((dx, 0.0, 0.0))) for dx in (-0.024, 0.024)]
        uvs = [u for u in uvs if u is not None]
        if not uvs:
            continue
        w = mask[y, x]
        for k in px:
            fill = sum(sample(src[k], u) for u in uvs) / len(uvs)
            px[k][y, x] = src[k][y, x] * (1 - w) + fill * w
    for k, img in imgs.items():
        img.pixels.foreach_set(px[k].ravel())


FACE_SRC = link(bpy.data.objects.new("balaclava_face_src", FACE.data.copy()))
FACE_SRC.matrix_world = FACE.matrix_world
FACE_SRC.data.materials.clear()
FACE_SRC.data.materials.append(HEAD_MAT)
unwrap_one_island(FACE)
FIMG = bake_face(FACE_SRC, FACE, FACE_TEX)
repair_forelock(FACE, FIMG, FACE_TEX)
FACE_SRC.hide_render = True


# ====================================================================== knit texture
def periodic_noise(rng, size, sx, sy, angle=0.0):
    """Tileable smooth noise (zero mean, unit std): white noise low-passed by an (anisotropic) Gaussian."""
    w = rng.standard_normal((size, size))
    fx = np.fft.fftfreq(size)[None, :]
    fy = np.fft.fftfreq(size)[:, None]
    ca, sa = math.cos(angle), math.sin(angle)
    a = fx * ca + fy * sa
    b = -fx * sa + fy * ca
    g = np.exp(-0.5 * ((a * sx) ** 2 + (b * sy) ** 2) * (2 * math.pi) ** 2)
    n = np.real(np.fft.ifft2(np.fft.fft2(w) * g))
    return (n - n.mean()) / (n.std() + 1e-9)


def blur(a, sigma):
    size = a.shape[0]
    fx = np.fft.fftfreq(size)[None, :]
    fy = np.fft.fftfreq(size)[:, None]
    g = np.exp(-0.5 * (fx ** 2 + fy ** 2) * (2 * math.pi * sigma) ** 2)
    return np.real(np.fft.ifft2(np.fft.fft2(a) * g))


def knit_maps(size):
    """Height (mm), colour (sRGB 0-1) and roughness for one tile; row 0 = v 0 (bottom), v up the head."""
    rng = np.random.default_rng(14)
    px = np.arange(size) + 0.5
    Xw = (px[None, :] / size) * WALES      # wale coordinate
    Yr = (px[:, None] / size) * ROWS       # row coordinate (up)
    Xw, Yr = np.broadcast_arrays(Xw, Yr)
    pair = Xw / 2.0
    pf = pair - np.floor(pair)
    KNIT = 0.64                            # knit wales stand forward and take most of the width
    knit = pf < KNIT
    fxk = np.clip(pf / KNIT, 0, 1)
    fxp = np.clip((pf - KNIT) / (1 - KNIT), 0, 1)
    fy = Yr - np.floor(Yr)
    Hk = np.full(Xw.shape, -1.0)
    side = np.zeros(Xw.shape)
    # V stitches pointing down: two tilted legs per stitch, overlapping the rows above and below.
    for dy in (-1.0, 0.0, 1.0):
        yy = fy - dy
        for sgn in (-1.0, 1.0):
            cx, cy = 0.5 + sgn * 0.2, 0.52
            ang = math.radians(-sgn * 24.0)
            ca, sa = math.cos(ang), math.sin(ang)
            dx, dyy = fxk - cx, (yy - cy) * 0.82
            a = dx * ca - dyy * sa          # across the leg
            b = dx * sa + dyy * ca          # along the leg
            r2 = (a / 0.2) ** 2 + (b / 0.56) ** 2
            h = np.sqrt(np.clip(1 - r2, 0, 1))
            better = h > Hk
            side = np.where(better, sgn, side)
            Hk = np.maximum(Hk, h)
    Hk = np.clip(Hk, 0, 1)
    knit_h = 0.18 * np.sin(math.pi * fxk) + 0.5 * Hk
    # Purl wales: recessed, with horizontal purl bumps.
    pb = np.zeros(Xw.shape)
    for dy in (-1.0, 0.0, 1.0):
        yy = fy - dy
        r2 = ((fxp - 0.5) / 0.55) ** 2 + ((yy - 0.5) / 0.26) ** 2
        pb = np.maximum(pb, np.sqrt(np.clip(1 - r2, 0, 1)))
    purl_h = -0.62 + 0.22 * pb
    Hm = np.where(knit, knit_h, purl_h)
    # Yarn: plies and fuzz along each leg.
    ply_l = periodic_noise(rng, size, 1.4, 9.0, math.radians(24))
    ply_r = periodic_noise(rng, size, 1.4, 9.0, math.radians(-24))
    ply_p = periodic_noise(rng, size, 9.0, 1.4)
    ply = np.where(knit, np.where(side < 0, ply_l, ply_r), ply_p)
    fuzz = periodic_noise(rng, size, 0.9, 0.9)
    Hm = blur(Hm, 1.3) + 0.035 * ply + 0.012 * fuzz
    # Heathered grey: dark, mid and light fibres, the mix varying slowly over the cloth.
    heather = periodic_noise(rng, size, 3.0, 3.0)
    slow = periodic_noise(rng, size, 60.0, 60.0)
    t = np.clip(0.5 + 0.22 * ply + 0.16 * heather + 0.08 * slow, 0, 1)
    dark = np.array((0.3, 0.3, 0.285))        # mid heather grey: it has to read as grey under the menu's
    light = np.array((0.64, 0.635, 0.6))      # dim neon, next to pale skin
    col = dark[None, None, :] + (light - dark)[None, None, :] * t[..., None]
    fleck = periodic_noise(rng, size, 1.0, 1.0)
    col = col + 0.05 * (fleck > 2.2)[..., None]          # a few pale fibres
    cav = np.clip((Hm + 0.62) / 0.95, 0, 1)
    ao = 0.5 + 0.5 * cav ** 0.8
    col = col * (0.7 + 0.3 * cav[..., None])
    rough = np.clip(0.9 + 0.05 * fuzz - 0.04 * cav, 0.8, 1.0)
    return Hm, np.clip(col, 0, 1), rough, ao


def write_png(name, rgb, path, non_color):
    h, w = rgb.shape[:2]
    img = bpy.data.images.new(name, w, h, alpha=False)
    img.colorspace_settings.name = "Non-Color" if non_color else "sRGB"
    px = np.ones((h, w, 4), np.float32)
    px[..., :3] = rgb
    img.pixels.foreach_set(px.ravel())
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    img.filepath = path
    return img


TEX_DIR = os.path.join(ROOT, "assets", "characters", "operative", "textures")
os.makedirs(TEX_DIR, exist_ok=True)
Hm, COLOR, ROUGH, AO = knit_maps(args.tex)
tile_mm = TILE_H * 1000.0
pxmm = tile_mm / args.tex
gx = (np.roll(Hm, -1, 1) - np.roll(Hm, 1, 1)) / (2 * pxmm)
gy = (np.roll(Hm, -1, 0) - np.roll(Hm, 1, 0)) / (2 * pxmm)
NS = 0.55
nrm = np.stack([-gx * NS, -gy * NS, np.ones_like(gx)], -1)
nrm /= np.linalg.norm(nrm, axis=-1)[..., None]
TEX = {
    "basecolor": write_png("balaclava_basecolor", COLOR ** 2.2, os.path.join(TEX_DIR, "balaclava_basecolor.png"), False),
    "normal": write_png("balaclava_normal", nrm * 0.5 + 0.5, os.path.join(TEX_DIR, "balaclava_normal.png"), True),
    "orm": write_png("balaclava_orm", np.stack([AO, ROUGH, np.zeros_like(AO)], -1),
                     os.path.join(TEX_DIR, "balaclava_orm.png"), True),
}
log("textures", args.tex)


def gltf_output_group():
    g = bpy.data.node_groups.get("glTF Material Output")
    if g is None:
        g = bpy.data.node_groups.new("glTF Material Output", "ShaderNodeTree")
        g.interface.new_socket("Occlusion", in_out="INPUT", socket_type="NodeSocketFloat")
    return g


FP = {k: pixels(v) for k, v in FIMG.items()}
FTEX = {
    "basecolor": write_png("balaclava_face_basecolor", FP["base"][..., :3],
                           os.path.join(TEX_DIR, "balaclava_face_basecolor.png"), False),
    "normal": write_png("balaclava_face_normal", FP["normal"][..., :3], os.path.join(TEX_DIR, "balaclava_face_normal.png"), True),
    "orm": write_png("balaclava_face_orm", np.stack([FP["ao"][..., 0], FP["rough"][..., 0], np.zeros(FP["ao"].shape[:2])], -1),
                     os.path.join(TEX_DIR, "balaclava_face_orm.png"), True),
}


def textured_material(name, tex, sheen=0.0):
    mat = bpy.data.materials.new(name)
    nt = mat.node_tree
    N, L = nt.nodes, nt.links
    bsdf = N["Principled BSDF"]

    def img(i):
        n = N.new("ShaderNodeTexImage")
        n.image = i
        return n

    L.new(img(tex["basecolor"]).outputs["Color"], bsdf.inputs["Base Color"])
    sep = N.new("ShaderNodeSeparateColor")
    L.new(img(tex["orm"]).outputs["Color"], sep.inputs["Color"])
    L.new(sep.outputs["Green"], bsdf.inputs["Roughness"])
    L.new(sep.outputs["Blue"], bsdf.inputs["Metallic"])
    occl = N.new("ShaderNodeGroup")
    occl.node_tree = gltf_output_group()
    L.new(sep.outputs["Red"], occl.inputs["Occlusion"])
    nmap = N.new("ShaderNodeNormalMap")
    L.new(img(tex["normal"]).outputs["Color"], nmap.inputs["Color"])
    L.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])
    if sheen > 0:   # wool fuzz (preview only; the game adds rim light)
        bsdf.inputs["Sheen Weight"].default_value = sheen
        bsdf.inputs["Sheen Roughness"].default_value = 0.45
    mat.use_backface_culling = False
    return mat


WOOL_MAT = textured_material("balaclava_wool", TEX, sheen=0.6)
FACE_MAT = textured_material("balaclava_face", FTEX)
for ob in (SHELL, BIND):
    ob.data.materials.clear()
    ob.data.materials.append(WOOL_MAT)
    for p in ob.data.polygons:
        p.use_smooth = True
FACE.data.materials.clear()
FACE.data.materials.append(FACE_MAT)


# ====================================================================== skinning
def skin_head_neck(ob):
    ob.vertex_groups.clear()
    P = world_verts(ob)
    hw = sdf.ss((P[:, 2] - 1.6) / 0.06)
    gh = ob.vertex_groups.new(name="head")
    gn = ob.vertex_groups.new(name="neck")
    for i, w in enumerate(hw):
        if w > 0:
            gh.add([i], float(w), "REPLACE")
        if w < 1:
            gn.add([i], float(1 - w), "REPLACE")


for ob in (SHELL, BIND):
    skin_head_neck(ob)
for ob in (SHELL, BIND, FACE):
    mw = ob.matrix_world.copy()
    ob.parent = RIG
    ob.matrix_world = mw
    mod = ob.modifiers.new("arm", "ARMATURE")
    mod.object = RIG
HOOD = [SHELL, BIND]

# Joined: one wool mesh.
bpy.ops.object.select_all(action="DESELECT")
for o in HOOD:
    o.select_set(True)
bpy.context.view_layer.objects.active = SHELL
bpy.ops.object.join()
SHELL.name = SHELL.data.name = "balaclava"
log("balaclava tris", sum(len(p.vertices) - 2 for p in SHELL.data.polygons))


# ====================================================================== preview
def look(cam, loc, target):
    cam.location = V(loc)
    cam.rotation_euler = (V(target) - V(loc)).to_track_quat("-Z", "Y").to_euler()


def render_views(prefix):
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = args.samples
    try:
        sc.cycles.use_denoising = True
        sc.cycles.denoiser = "OPENIMAGEDENOISE"
    except Exception:  # noqa: BLE001
        sc.cycles.use_denoising = False
    sc.render.resolution_x = 800
    sc.render.resolution_y = 1000
    sc.view_settings.view_transform = "AgX"
    sc.view_settings.look = "AgX - Medium High Contrast"
    sc.view_settings.exposure = 0.4
    world = bpy.data.worlds.new("w")
    sc.world = world
    bg = world.node_tree.nodes["Background"]
    bg.inputs[0].default_value = (0.012, 0.014, 0.018, 1)
    for name, loc, energy, size, colr in (("key", (0.9, -1.2, 2.1), 60, 0.7, (1.0, 0.94, 0.88)),
                                          ("rim", (-0.9, 0.9, 2.0), 50, 0.5, (0.6, 0.85, 1.0)),
                                          ("fill", (-1.2, -1.0, 1.6), 12, 1.5, (0.8, 0.85, 1.0))):
        ld = bpy.data.lights.new(name, "AREA")
        ld.energy, ld.size, ld.color = energy, size, colr
        lo = link(bpy.data.objects.new(name, ld))
        look(lo, loc, (0, 0, 1.72))
    cd = bpy.data.cameras.new("cam")
    cam = link(bpy.data.objects.new("cam", cd))
    sc.camera = cam
    cam.data.lens = 90
    for o in bpy.data.objects:
        if o.type == "MESH":
            o.hide_render = o not in (SUIT, SHELL, FACE)
    paths = []
    for name, ang, h in (("three_quarter", -28, 1.76), ("front", -2, 1.74), ("side", 82, 1.75), ("back", 165, 1.78)):
        a = math.radians(ang)
        look(cam, (math.sin(a) * 1.0, -math.cos(a) * 1.0, h), (0, 0, 1.735))
        path = os.path.abspath(f"{prefix}_{name}.png")
        sc.render.filepath = path
        bpy.ops.render.render(write_still=True)
        paths.append(path)
        log("rendered", path)
    sheet = os.path.abspath(f"{prefix}.png")
    try:
        subprocess.run(["convert", *paths, "+append", "-resize", "x700", sheet], check=True)
        log("sheet", sheet)
    except Exception as e:  # noqa: BLE001
        log("no sheet:", e)


if args.preview:
    os.makedirs(os.path.dirname(os.path.abspath(args.preview)) or ".", exist_ok=True)
    render_views(args.preview)

# ====================================================================== export
if args.out:
    bpy.ops.object.select_all(action="DESELECT")
    for o in (RIG, SHELL, FACE):
        o.select_set(True)
    bpy.context.view_layer.objects.active = RIG
    bpy.ops.export_scene.gltf(filepath=os.path.abspath(args.out), export_format="GLTF_SEPARATE",
                              export_texture_dir="textures", use_selection=True, export_apply=False,
                              export_skins=True, export_animations=False, export_tangents=True,
                              export_image_format="AUTO", export_yup=True)
    log("exported", args.out)
log("done")
