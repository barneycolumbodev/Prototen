"""The HK-09's own forearms and hands, cut out of the finished game mesh for its pilot.

What a pilot sees of his machine is copies hung on the view (docs/design.md
8.8j), and the body is one skinned mesh. This takes the two forearms and the
two hands off it, puts each forearm in the frame the weapons are mounted in
(the elbow, the hand along +Z, up is up), and gives each hand a second shape:
shut. The maps are the body's own, so nothing is baked and nothing is copied.

    tools/blender.sh raw_assets/characters/hunter_killer_baseline/pilot_arms.py

Run it again whenever hk09.glb is exported again.
"""

import sys
from math import cos, sin
from pathlib import Path

import bpy  # first: it brings bmesh and mathutils
import bmesh
from mathutils import Matrix, Quaternion
from mathutils import Vector as V

ROOT = Path(__file__).resolve().parents[3]
BODY = ROOT / "assets/characters/hk09/hk09.glb"
OUT = ROOT / "assets/characters/hk09/pilot_arms.glb"

# The hand as body.py makes it, in millimetres from the wrist: each finger's
# root, its bend at the knuckle and the curl of each joint after it.
FINGERS = [(-53, -146, 0.94), (-18, -154, 1.0), (18, -152, 0.97), (53, -142, 0.86)]
CURL = {1: (0.24, 0.40, 0.44), -1: (0.36, 0.52, 0.50)}
# Shut: knuckle, then the two joints. The last blade lies along the palm.
SHUT = (1.30, 1.45, 0.95)


def chain(p, bend, curls, lengths, splay):
    """Each phalanx as (root, direction)."""
    out = []
    for c, n in zip(curls, lengths):
        q = p + V((-sin(bend) * n, splay * n, -cos(bend) * n))
        out.append((p, (q - p).normalized(), n))
        p, bend = q, bend + c
    return out


def frame(p, d):
    """Root and direction as a rigid frame; fingers bend about y."""
    x = V((0, 1, 0)).cross(d).normalized()
    y = d.cross(x).normalized()
    return Matrix.Translation(p) @ Matrix((x, y, d)).transposed().to_4x4()


def fingers(side):
    """[(open frame, shut frame, root, direction, length)] for every phalanx."""
    out = []
    for i, (y, z, k) in enumerate(FINGERS):
        lengths = [74 * k, 54 * k, 92 * k]
        was = chain(V((4, y, z)), 0.08 + 0.03 * i, [c + 0.05 * i for c in CURL[side]], lengths, y * 0.0014)
        now = chain(V((4, y * 0.94, z)), SHUT[0], (SHUT[1], SHUT[2], 0), lengths, -y * 0.0006)
        out.append(list(zip(was, now)))
    thumb = [V(t) for t in ((-12, -62, -66), (-34, -96, -104), (-56, -112, -156), (-84, -108, -232))]
    fold = [V(t) for t in ((-12, -62, -66), (-42, -84, -102), (-82, -70, -138), (-100, 4, -152))]
    out.append([((a, (b - a).normalized(), (b - a).length), (c, (d - c).normalized(), (d - c).length))
                for a, b, c, d in zip(thumb, thumb[1:], fold, fold[1:])])
    return out


def islands(bm):
    seen, out = set(), []
    for v in bm.verts:
        if v in seen:
            continue
        todo, part = [v], []
        seen.add(v)
        while todo:
            q = todo.pop()
            part.append(q)
            for e in q.link_edges:
                o = e.other_vert(q)
                if o not in seen:
                    seen.add(o)
                    todo.append(o)
        out.append(part)
    return out


def clench(ob, side, to_hand):
    """A shape key with the fingers closed. `to_hand`: mesh to body.py's hand frame, millimetres."""
    back = to_hand.inverted()
    plan = [p for f in fingers(side) for p in f]
    ob.shape_key_add(name="Open")
    key = ob.shape_key_add(name="Fist")
    key.value = 0.0
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    # Seams split the vertices. Weld a copy to find what hangs together
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    at = {}
    for part in islands(bm):
        pts = [to_hand @ v.co for v in part]
        mid = sum(pts, V()) / len(pts)
        if mid.z > -95 and not (mid.y < -72):
            continue  # wrist, palm, the plate on the back
        if max(p.y for p in pts) - min(p.y for p in pts) > 62:
            continue
        best = min(plan, key=lambda p: _off(mid, p[0]))
        m = frame(*best[1][:2]) @ frame(*best[0][:2]).inverted()
        for v, p in zip(part, pts):
            at[tuple(round(c, 4) for c in v.co)] = back @ (m @ p)
    bm.free()
    moved = 0
    for i, v in enumerate(ob.data.vertices):
        near = at.get(tuple(round(c, 4) for c in v.co))
        if near is not None:
            key.data[i].co = near
            moved += 1
    print("clench", side, moved, "of", len(ob.data.vertices), "vertices close")


def _off(p, seg):
    a, d, n = seg
    t = max(0.0, min(n, (p - a).dot(d)))
    return (p - (a + d * t)).length


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(BODY))
    rig = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    body = max((o for o in bpy.data.objects if o.type == "MESH"), key=lambda o: len(o.data.vertices))
    rig.data.pose_position = "REST"
    bpy.context.view_layer.update()
    print("body", body.name, len(body.data.polygons), "triangles")
    world = body.matrix_world
    names = {g.index: g.name for g in body.vertex_groups}
    bone = [max(v.groups, key=lambda g: g.weight) and names[max(v.groups, key=lambda g: g.weight).group] for v in body.data.vertices]
    made = []
    plain = bpy.data.materials.new("HK-09 plate")
    for tag, side in ((".L", 1), (".R", -1)):
        head = lambda b: rig.matrix_world @ rig.data.bones[b + tag].head_local
        elbow, wrist = head("Forearm"), head("Claw")
        # What HK09Armament.Arm does: the shortest turn from straight ahead to the forearm
        turn = V((0, -1, 0)).rotation_difference(wrist - elbow)
        kit = (Matrix.Translation(elbow) @ turn.to_matrix().to_4x4()).inverted()
        for part, pivot in (("Forearm", elbow), ("Claw", wrist)):
            ob = body.copy()
            ob.data = body.data.copy()
            ob.modifiers.clear()
            ob.parent = None
            ob.matrix_world = Matrix.Identity(4)
            bpy.context.scene.collection.objects.link(ob)
            bm = bmesh.new()
            bm.from_mesh(ob.data)
            bm.verts.ensure_lookup_table()
            bmesh.ops.delete(bm, geom=[v for v in bm.verts if bone[v.index] != part + tag], context="VERTS")
            bm.to_mesh(ob.data)
            bm.free()
            ob.vertex_groups.clear()
            place = Matrix.Translation(kit @ pivot).inverted() @ kit @ world
            ob.data.transform(place)
            ob.data.materials.clear()
            ob.data.materials.append(plain)
            ob.name = ob.data.name = part.replace("Claw", "Hand") + tag.replace(".", "_")
            ob.location = kit @ pivot
            if part == "Claw":
                # body.py's hand: z back up the forearm, y toward the front of a hanging arm, and the right one mirrored
                away = Matrix(((side, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))
                clench(ob, side, Matrix.Scale(1000, 4) @ away)
                ob.parent = made[-1]
            made.append(ob)
            print(ob.name, len(ob.data.polygons), "triangles at", tuple(round(c, 3) for c in ob.location))
    bpy.ops.object.select_all(action="DESELECT")
    for ob in made:
        ob.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(OUT), export_format="GLB", use_selection=True, export_tangents=True, export_animations=False,
                              export_materials="PLACEHOLDER", export_vertex_color="ACTIVE", export_morph=True, export_morph_normal=True)
    if "--look" in sys.argv:
        look(made, Path(sys.argv[sys.argv.index("--look") + 1]))


def look(made, out):
    sys.path.insert(0, str(ROOT / "raw_assets/characters/hunter_killer_shop"))
    import studio

    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    for o in list(bpy.data.objects):
        if o not in made:
            o.hide_render = True
    sc.world = bpy.data.worlds.new("Studio")
    studio.light(sc)
    for ob in made:
        if ob.data.shape_keys:
            ob.data.shape_keys.key_blocks["Fist"].value = 1.0
        if ob.parent is None:
            ob.location += V((0.25 if ob.name.endswith("L") else -0.25, 0.3, 1.2))
    studio.aim(sc, (1.4, -2.4, 2.1), (0, -0.25, 1.2), 1.1, 1.4, 500, 8)
    sc.render.filepath = str(out)
    bpy.ops.render.render(write_still=True)


main()
