"""The jet troopers' hardware (docs/design.md §8.8f, owner 2026-12-04): a backyard jetpack and a leg frame.

Owner: "a triad member ... our first augmented enemy. They basically have like a jetpack ... these kind of like
exoskeleton, like little wireframe bracer things on their legs ... still a grungy triad member, but just with that
new tech ... dingy ... a shape below the kind of technology made available to the player, but it still creates a
sense of threat and analog menace."

Reading: nothing here is military. Two model-aircraft turbojets (the kind hobbyists run on kerosene) clamped to a
welded square-tube frame with hose clamps and hazard-striped bands; a dented red fuel bottle between them with a
brass valve and a pressure gauge, "易燃" (flammable) brushed on it by hand; a control box held on with duct tape;
canvas harness straps and a webbing belt. A flight helmet plumbed into the pack by a ribbed hose (owner,
2026-12-04: "attached to the jet pack, more of a flight visor really. Vaguely avian in shape ... a polarized glass
viewport ... golden with maroon accents underneath" on the Hornet, "a cool brilliant blue" on the Kite): a raptor's
head, an egg shell with a heavy brow over a wrap-around visor, a hooked beak of a faceguard, a crest and side fins
swept back like feathers, a comms pod over each ear. The paint is applied in the game (vertex colour B: paint,
accent, glass), so one mesh serves both. The leg frame is bent flat bar and rod: C-cuffs round the thigh and the
shin, a hinge bolt at the knee, a car hatch's gas strut across it to take the landing, and a stirrup under the
heel. Olive primer chipped to bare steel and rust, soot under the nozzles.

One skinned mesh on the triad rig (raw_assets/characters/triad/common.py BONES), every vertex weighted wholly to
the bone its piece rides on: the pack and harness on `chest`, the belt on `hips`, cuffs and struts on `thigh.*`
and `shin.*`, the stirrups on `foot.*`. One draw per man; it follows the clips, the aim layer and the ragdoll. The
game hangs it on the man's skeleton (src/ai/jet/jet_hardware.gd); its weak points (the two engines and the bottle)
and the nozzles are at the rest positions printed below (also in jet_hardware.gd).

Built in the rig's rest space (Blender: Z up, the man faces -Y, his left is +X), baked (Cycles, CPU) from the
procedural grime materials into one 1024 atlas: basecolor, normal, ORM.

Run (about 3 minutes; preview about 2 more):
  tools/blender.sh raw_assets/characters/jet_rig/build.py --out assets/characters/jet_rig/jet_rig.gltf \
      --preview docs/previews/jet_rig
"""
import argparse
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
sys.path.insert(0, os.path.join(HERE, "..", "..", "_lib"))
sys.path.insert(0, os.path.join(HERE, "..", "triad"))

import bpy  # noqa: E402
import bmesh  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

V = Vector
argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
ap = argparse.ArgumentParser()
ap.add_argument("--out", default="")
ap.add_argument("--preview", default="", help="prefix for preview PNGs")
ap.add_argument("--tex", type=int, default=1024)
ap.add_argument("--samples", type=int, default=48)
ap.add_argument("--fast", action="store_true", help="no bake: flat colours")
args = ap.parse_args(argv)

bpy.ops.wm.read_factory_settings(use_empty=True)
import hardsurface as hs  # noqa: E402
import bakeutil  # noqa: E402
from common import BONES  # noqa: E402

hs.set_detail(hs.LOW)
scene = bpy.context.scene


# ====================================================================== materials (procedural, baked)
def grime(name, paint, bare=(0.3, 0.29, 0.27), rust=(0.22, 0.09, 0.035), rough=0.62, bare_rough=0.38,
          metal=0.0, bare_metal=0.85, chip=1.0, rust_amt=0.5, soot=0.0, stripes=None, stripe_scale=28.0):
    """Paint over steel: edges chipped to bare metal (pointiness), patches and runs of rust (noise in object
    space, stretched down), optional soot toward the bottom and diagonal hazard stripes."""
    mat = bpy.data.materials.new(name)
    nt = mat.node_tree
    N, L = nt.nodes, nt.links
    bsdf = N["Principled BSDF"]
    tc = N.new("ShaderNodeTexCoord")
    # Paint colour (with stripes).
    col = N.new("ShaderNodeRGB")
    col.outputs[0].default_value = (*paint, 1)
    paint_sock = col.outputs[0]
    if stripes:
        sep = N.new("ShaderNodeSeparateXYZ")
        L.new(tc.outputs["Object"], sep.inputs[0])
        add = N.new("ShaderNodeMath")
        add.operation = "ADD"
        L.new(sep.outputs[0], add.inputs[0])
        L.new(sep.outputs[2], add.inputs[1])
        mul = N.new("ShaderNodeMath")
        mul.operation = "MULTIPLY"
        mul.inputs[1].default_value = stripe_scale
        L.new(add.outputs[0], mul.inputs[0])
        fr = N.new("ShaderNodeMath")
        fr.operation = "FRACT"
        L.new(mul.outputs[0], fr.inputs[0])
        st = N.new("ShaderNodeMath")
        st.operation = "GREATER_THAN"
        st.inputs[1].default_value = 0.5
        L.new(fr.outputs[0], st.inputs[0])
        mx = N.new("ShaderNodeMix")
        mx.data_type = "RGBA"
        mx.inputs["A"].default_value = (*paint, 1)
        mx.inputs["B"].default_value = (*stripes, 1)
        L.new(st.outputs[0], mx.inputs["Factor"])
        paint_sock = mx.outputs["Result"]
    # Mottled paint: a little value noise.
    mot = N.new("ShaderNodeTexNoise")
    mot.inputs["Scale"].default_value = 9.0
    mot.inputs["Detail"].default_value = 6.0
    L.new(tc.outputs["Object"], mot.inputs["Vector"])
    mot_r = N.new("ShaderNodeMapRange")
    mot_r.inputs["To Min"].default_value = 0.72
    mot_r.inputs["To Max"].default_value = 1.12
    L.new(mot.outputs["Fac"], mot_r.inputs["Value"])
    mott = N.new("ShaderNodeMix")
    mott.data_type = "RGBA"
    mott.blend_type = "MULTIPLY"
    mott.inputs["Factor"].default_value = 1.0
    L.new(paint_sock, mott.inputs["A"])
    L.new(mot_r.outputs["Result"], mott.inputs["B"])
    paint_sock = mott.outputs["Result"]
    # Chips on the edges.
    geo = N.new("ShaderNodeNewGeometry")
    ramp = N.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.555
    ramp.color_ramp.elements[1].position = 0.63
    L.new(geo.outputs["Pointiness"], ramp.inputs["Fac"])
    cn = N.new("ShaderNodeTexNoise")
    cn.inputs["Scale"].default_value = 140.0
    cn.inputs["Detail"].default_value = 4.0
    L.new(tc.outputs["Object"], cn.inputs["Vector"])
    cn_r = N.new("ShaderNodeMapRange")
    cn_r.inputs["From Min"].default_value = 0.45
    cn_r.inputs["From Max"].default_value = 0.6
    L.new(cn.outputs["Fac"], cn_r.inputs["Value"])
    chip_m = N.new("ShaderNodeMath")
    chip_m.operation = "MULTIPLY"
    L.new(ramp.outputs["Color"], chip_m.inputs[0])
    L.new(cn_r.outputs["Result"], chip_m.inputs[1])
    chip_s = N.new("ShaderNodeMath")
    chip_s.operation = "MULTIPLY"
    chip_s.use_clamp = True
    chip_s.inputs[1].default_value = chip
    L.new(chip_m.outputs[0], chip_s.inputs[0])
    # Rust: patches, stretched down the part (runs).
    mp = N.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (1.0, 1.0, 0.22)
    L.new(tc.outputs["Object"], mp.inputs["Vector"])
    rn = N.new("ShaderNodeTexNoise")
    rn.inputs["Scale"].default_value = 11.0
    rn.inputs["Detail"].default_value = 8.0
    rn.inputs["Roughness"].default_value = 0.65
    L.new(mp.outputs["Vector"], rn.inputs["Vector"])
    rn_r = N.new("ShaderNodeMapRange")
    rn_r.inputs["From Min"].default_value = 0.62 - 0.12 * rust_amt
    rn_r.inputs["From Max"].default_value = 0.7 - 0.1 * rust_amt
    L.new(rn.outputs["Fac"], rn_r.inputs["Value"])
    rust_f = N.new("ShaderNodeMath")
    rust_f.operation = "MULTIPLY"
    rust_f.use_clamp = True
    rust_f.inputs[1].default_value = 1.0 if rust_amt > 0 else 0.0
    L.new(rn_r.outputs["Result"], rust_f.inputs[0])
    c1 = N.new("ShaderNodeMix")
    c1.data_type = "RGBA"
    L.new(chip_s.outputs[0], c1.inputs["Factor"])
    L.new(paint_sock, c1.inputs["A"])
    c1.inputs["B"].default_value = (*bare, 1)
    c2 = N.new("ShaderNodeMix")
    c2.data_type = "RGBA"
    L.new(rust_f.outputs[0], c2.inputs["Factor"])
    L.new(c1.outputs["Result"], c2.inputs["A"])
    c2.inputs["B"].default_value = (*rust, 1)
    out_col = c2.outputs["Result"]
    if soot > 0:
        # Soot: darker toward the bottom of the part (object Z) and blotchy.
        sep2 = N.new("ShaderNodeSeparateXYZ")
        L.new(tc.outputs["Object"], sep2.inputs[0])
        sr = N.new("ShaderNodeMapRange")
        sr.inputs["From Min"].default_value = 1.06
        sr.inputs["From Max"].default_value = 0.94
        L.new(sep2.outputs[2], sr.inputs["Value"])
        sm = N.new("ShaderNodeMath")
        sm.operation = "MULTIPLY"
        sm.inputs[1].default_value = soot
        L.new(sr.outputs["Result"], sm.inputs[0])
        c3 = N.new("ShaderNodeMix")
        c3.data_type = "RGBA"
        L.new(sm.outputs[0], c3.inputs["Factor"])
        L.new(out_col, c3.inputs["A"])
        c3.inputs["B"].default_value = (0.02, 0.018, 0.016, 1)
        out_col = c3.outputs["Result"]
    L.new(out_col, bsdf.inputs["Base Color"])
    # Roughness and metalness follow the same masks.
    r1 = N.new("ShaderNodeMix")
    r1.data_type = "FLOAT"
    r1.inputs["A"].default_value = rough
    r1.inputs["B"].default_value = bare_rough
    L.new(chip_s.outputs[0], r1.inputs["Factor"])
    r2 = N.new("ShaderNodeMix")
    r2.data_type = "FLOAT"
    L.new(r1.outputs["Result"], r2.inputs["A"])
    r2.inputs["B"].default_value = 0.9
    L.new(rust_f.outputs[0], r2.inputs["Factor"])
    L.new(r2.outputs["Result"], bsdf.inputs["Roughness"])
    m1 = N.new("ShaderNodeMix")
    m1.data_type = "FLOAT"
    m1.inputs["A"].default_value = metal
    m1.inputs["B"].default_value = bare_metal
    L.new(chip_s.outputs[0], m1.inputs["Factor"])
    m2 = N.new("ShaderNodeMix")
    m2.data_type = "FLOAT"
    L.new(m1.outputs["Result"], m2.inputs["A"])
    m2.inputs["B"].default_value = 0.0
    L.new(rust_f.outputs[0], m2.inputs["Factor"])
    L.new(m2.outputs["Result"], bsdf.inputs["Metallic"])
    # Pitting.
    bn = N.new("ShaderNodeTexNoise")
    bn.inputs["Scale"].default_value = 260.0
    bn.inputs["Detail"].default_value = 3.0
    L.new(tc.outputs["Object"], bn.inputs["Vector"])
    bump = N.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.25
    bump.inputs["Distance"].default_value = 0.0004
    L.new(bn.outputs["Fac"], bump.inputs["Height"])
    L.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


M = {
    "olive": grime("jr_olive", (0.105, 0.115, 0.07), rust_amt=0.55),
    "frame": grime("jr_frame", (0.06, 0.065, 0.05), rust_amt=0.8, chip=1.4),
    "steel": grime("jr_steel", (0.115, 0.11, 0.1), bare=(0.26, 0.25, 0.23), metal=0.75, rough=0.58, chip=0.6,
                   rust_amt=0.35),
    "casing": grime("jr_casing", (0.1, 0.098, 0.09), bare=(0.24, 0.23, 0.21), metal=0.8, rough=0.5, chip=0.5,
                    rust_amt=0.2, soot=0.7),
    "nozzle": grime("jr_nozzle", (0.11, 0.085, 0.1), bare=(0.2, 0.14, 0.09), metal=1.0, rough=0.4, chip=0.6,
                    rust_amt=0.0, soot=0.9),
    "tank": grime("jr_tank", (0.24, 0.04, 0.03), rust=(0.16, 0.07, 0.03), rust_amt=0.3, chip=0.7),
    "hazard": grime("jr_hazard", (0.5, 0.35, 0.03), stripes=(0.025, 0.022, 0.02), rust_amt=0.25, chip=0.8),
    "rubber": hs.material("jr_rubber", (0.025, 0.024, 0.022), 0.85, 0.0),
    "webbing": grime("jr_webbing", (0.085, 0.085, 0.055), bare=(0.07, 0.07, 0.05), rough=0.95, bare_rough=0.95,
                     bare_metal=0.0, rust=(0.06, 0.05, 0.035), chip=0.0, rust_amt=0.5),
    "tape": hs.material("jr_tape", (0.32, 0.32, 0.31), 0.55, 0.25),
    "brass": grime("jr_brass", (0.42, 0.3, 0.12), bare=(0.6, 0.45, 0.2), metal=1.0, rough=0.42, bare_rough=0.28,
                   rust=(0.12, 0.16, 0.1), rust_amt=0.3, chip=0.5),
    "soot": hs.material("jr_soot", (0.012, 0.011, 0.01), 0.9, 0.0),
    "glass": hs.material("jr_glass", (0.55, 0.55, 0.5), 0.15, 0.0),
    "paint_white": hs.material("jr_paint_white", (0.6, 0.58, 0.52), 0.8, 0.0),
    # The helmet's paint: light and neutral here, the game tints it (gold, maroon, blue). Chipped at the edges.
    "paint": grime("jr_paint", (0.62, 0.6, 0.57), bare=(0.3, 0.29, 0.27), rough=0.4, chip=0.55, rust_amt=0.12),
    "visor": hs.material("jr_visor", (0.03, 0.03, 0.035), 0.08, 0.6),
}


# ====================================================================== the rig (same bones as the triad's)
def make_armature():
    arm_data = bpy.data.armatures.new("triad_rig")
    arm = bpy.data.objects.new("triad_rig", arm_data)
    scene.collection.objects.link(arm)
    bpy.context.view_layer.objects.active = arm
    arm.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    eb = arm_data.edit_bones
    for name, head, tail, parent, roll_vec in BONES:
        b = eb.new(name)
        b.head, b.tail = head, tail
        b.align_roll(roll_vec)
        if parent:
            b.parent = eb[parent]
            b.use_connect = False
    bpy.ops.object.mode_set(mode="OBJECT")
    return arm


ARM = make_armature()
REST = {b.name: b.matrix_local.copy() for b in ARM.data.bones}
J = {name: V(head) for name, head, _t, _p, _r in BONES}
TAIL = {name: V(tail) for name, _h, tail, _p, _r in BONES}


# ====================================================================== geometry helpers
PIECES = []  # (object, bone)


def fin(ob, mat, bone, bevel=0.0015, smooth=True):
    hs.finish(ob, M[mat], bevel=bevel, segments=1, angle=40.0, smooth=smooth)
    hs.PARTS.remove(ob)
    PIECES.append((ob, bone))
    return ob


def lathe_z(name, profile, verts=20, centre=(0, 0, 0), axis=(0, 0, 1), cap_bottom=False, cap_top=False):
    """Surface of revolution: profile [(r, h)] around `axis` through `centre` (h along the axis)."""
    bm = bmesh.new()
    rings = []
    for r, h in profile:
        ring = []
        for i in range(verts):
            a = 2 * math.pi * i / verts
            ring.append(bm.verts.new((r * math.cos(a), r * math.sin(a), h)))
        rings.append(ring)
    for k in range(len(rings) - 1):
        a, b = rings[k], rings[k + 1]
        for i in range(verts):
            j = (i + 1) % verts
            bm.faces.new((a[i], a[j], b[j], b[i]))
    if cap_bottom:
        bm.faces.new(list(reversed(rings[0])))
    if cap_top:
        bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    ob = hs.mesh_object(name, bm)
    q = V((0, 0, 1)).rotation_difference(V(axis).normalized())
    ob.data.transform(Matrix.Translation(centre) @ q.to_matrix().to_4x4())
    return ob


def ring_band(name, centre, axis, r_out, r_in, half_h, verts=20, arc=(0.0, 360.0), ref=None):
    """A band (thick ring segment) round `axis`. arc: degrees from `ref` (a vector across the axis)."""
    ax = V(axis).normalized()
    u = (V(ref) - ax * V(ref).dot(ax)).normalized() if ref else ax.orthogonal().normalized()
    w = ax.cross(u)
    full = abs(arc[1] - arc[0]) >= 359.9
    n = verts if full else max(3, int(verts * abs(arc[1] - arc[0]) / 360.0) + 1)
    bm = bmesh.new()
    rings = []
    for r, h in ((r_out, -half_h), (r_out, half_h), (r_in, half_h), (r_in, -half_h)):
        ring = []
        for i in range(n):
            t = i / (n if full else n - 1)
            a = math.radians(arc[0] + (arc[1] - arc[0]) * t)
            p = V(centre) + (u * math.cos(a) + w * math.sin(a)) * r + ax * h
            ring.append(bm.verts.new(p))
        rings.append(ring)
    m = n if full else n - 1
    for k in range(4):
        a, b = rings[k], rings[(k + 1) % 4]
        for i in range(m):
            j = (i + 1) % n
            bm.faces.new((a[i], a[j], b[j], b[i]))
    if not full:
        bm.faces.new([rings[k][0] for k in range(4)])
        bm.faces.new([rings[k][n - 1] for k in reversed(range(4))])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return hs.mesh_object(name, bm)


def catmull(pts, steps=6):
    pts = [V(p) for p in pts]
    out = []
    ext = [pts[0] * 2 - pts[1]] + pts + [pts[-1] * 2 - pts[-2]]
    for i in range(1, len(ext) - 2):
        p0, p1, p2, p3 = ext[i - 1], ext[i], ext[i + 1], ext[i + 2]
        for s in range(steps):
            t = s / steps
            t2, t3 = t * t, t * t * t
            out.append(0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 +
                              (-p0 + 3 * p1 - 3 * p2 + p3) * t3))
    out.append(pts[-1])
    return out


def strap(name, pts, width, thick, across, steps=6, closed=False):
    """A flat strap along a smooth path: `width` along `across` (kept square to the path), `thick` the other way."""
    path = catmull(pts + ([pts[0], pts[1]] if closed else []), steps)
    if closed:
        path = path[:-(steps + 1)]
    bm = bmesh.new()
    rings = []
    n = len(path)
    for i, p in enumerate(path):
        t = (path[(i + 1) % n] - path[i - 1]) if closed else (path[min(i + 1, n - 1)] - path[max(i - 1, 0)])
        t.normalize()
        a = V(across) - t * V(across).dot(t)
        a.normalize()
        b = t.cross(a)
        ring = [bm.verts.new(p + a * sa * width / 2 + b * sb * thick / 2)
                for sa, sb in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        rings.append(ring)
    for k in range(n if closed else n - 1):
        a, b = rings[k], rings[(k + 1) % n]
        for i in range(4):
            j = (i + 1) % 4
            bm.faces.new((a[i], a[j], b[j], b[i]))
    if not closed:
        bm.faces.new(list(reversed(rings[0])))
        bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return hs.mesh_object(name, bm)


def sq_tube(name, p0, p1, size, roll=(0, 0, 1)):
    """Square tube (box section) from p0 to p1."""
    return strap(name, [V(p0), V(p0).lerp(V(p1), 0.5), V(p1)], size, size, roll, steps=1)


def box(name, size, loc, rot=(0, 0, 0)):
    return hs.box(name, size, loc, rot)


def cyl(name, p0, p1, r, verts=12, r2=None):
    return hs.cyl_between(name, p0, p1, r, verts=verts, radius2=r2)


# ====================================================================== the pack (chest)
ENGINE_TOP_Z, ENGINE_BOTTOM_Z = 1.475, 0.965
ENGINE_X, ENGINE_Y = 0.205, 0.25
ENGINE_TILT = math.radians(5.0)
TANK_C = V((0.0, 0.262, 0.0))
TANK_Z0, TANK_Z1, TANK_R = 1.035, 1.415, 0.074
FRAME_Y = 0.178


def engine_axis(sx):
    """Engine axis: from the nozzle up to the intake (unit), tilted so the nozzle sits out and back a little."""
    return V((-sx * math.sin(ENGINE_TILT), -0.05, math.cos(ENGINE_TILT))).normalized()


def engine_base(sx):
    return V((sx * ENGINE_X, ENGINE_Y, ENGINE_BOTTOM_Z))


def build_engine(sx):
    base, ax = engine_base(sx), engine_axis(sx)
    L = ENGINE_TOP_Z - ENGINE_BOTTOM_Z
    # Heat-blued nozzle cone, the casing, the intake bellmouth.
    fin(lathe_z("nozzle", [(0.041, 0.0), (0.044, 0.004), (0.05, 0.035), (0.056, 0.075), (0.058, 0.09)], 20, base, ax),
        "nozzle", "chest", 0.0)
    fin(lathe_z("nozzle_in", [(0.038, 0.002), (0.041, 0.0), (0.0, 0.0)], 20, base + ax * 0.03, ax), "soot", "chest", 0.0)
    fin(lathe_z("casing", [(0.06, 0.088), (0.062, 0.1), (0.062, L - 0.075), (0.066, L - 0.05), (0.069, L - 0.02),
                           (0.068, L - 0.004), (0.062, L), (0.055, L - 0.012)], 20, base, ax), "casing", "chest", 0.0)
    # Perforated intake ring and three external fuel/oil lines down the casing.
    fin(ring_band("intake_mesh", base + ax * (L - 0.1), ax, 0.0645, 0.0615, 0.018, 20), "soot", "chest", 0.0)
    for k in range(3):
        a = 2 * math.pi * k / 3 + (0.9 if sx > 0 else 2.2)
        uu = V((1, 0, 0))
        uu = (uu - ax * uu.dot(ax)).normalized()
        ww = ax.cross(uu)
        d = uu * math.cos(a) + ww * math.sin(a)
        fin(cyl("line", base + ax * 0.11 + d * 0.066, base + ax * (L - 0.07) + d * 0.066, 0.0035, 5), "steel",
            "chest", 0.0)
    fin(lathe_z("intake_face", [(0.055, L - 0.012), (0.0, L - 0.03)], 20, base, ax), "soot", "chest", 0.0)
    fin(lathe_z("spinner", [(0.018, L - 0.03), (0.012, L - 0.012), (0.0, L - 0.004)], 10, base, ax), "steel", "chest", 0.0)
    u = V((1, 0, 0))
    u = (u - ax * u.dot(ax)).normalized()
    w = ax.cross(u)
    for k in range(6):
        a = 2 * math.pi * k / 6 + 0.25
        d = u * math.cos(a) + w * math.sin(a)
        c = base + ax * (L - 0.016)
        fin(cyl(f"vane{k}", c + d * 0.016, c + d * 0.054, 0.004, 4), "steel", "chest", 0.0)
    # Hazard-striped clamp bands with a lug and a bolt.
    for h in (0.16, L - 0.12):
        c = base + ax * h
        fin(ring_band("clamp", c, ax, 0.069, 0.061, 0.011, 20), "hazard", "chest", 0.0008)
        lug = c + (V((0, 1, 0)) - ax * ax.y).normalized() * 0.074
        fin(box("lug", (0.018, 0.016, 0.022), lug), "steel", "chest", 0.001)
        fin(cyl("bolt", lug + V((-0.014, 0, 0)), lug + V((0.014, 0, 0)), 0.0045, 6), "steel", "chest", 0.0)
    # Mount arms back to the frame.
    for h in (0.16, L - 0.12):
        c = base + ax * h
        inner = c + V((-sx, 0, 0)) * 0.066
        fin(sq_tube("mount", V((sx * 0.11, FRAME_Y + 0.004, inner.z)), inner + V((0, -0.01, 0)), 0.022), "frame",
            "chest", 0.0012)
    # Fuel line from the bottle into the engine's bottom, a wire loom up to the control box.
    fin(hs.tube_path("fuel_line", [TANK_C + V((sx * 0.03, 0.03, TANK_Z0 + 0.005)),
                                   V((sx * 0.08, 0.3, 1.02)), base + ax * 0.12 + V((-sx * 0.058, 0.025, 0))], 0.0065),
        "rubber", "chest", 0.0)
    fin(hs.tube_path("loom", [base + ax * (L - 0.06) + V((-sx * 0.06, 0.03, 0)), V((sx * 0.1, 0.31, 1.45)),
                              V((sx * 0.03, 0.31, 1.47))], 0.005), "rubber", "chest", 0.0)
    # Duct tape where the loom meets the casing.
    fin(ring_band("tape", base + ax * (L - 0.06), ax, 0.0655, 0.0615, 0.014, 16), "tape", "chest", 0.0)


def build_pack():
    # Back plate: riveted sheet, olive primer.
    fin(box("plate", (0.29, 0.012, 0.45), (0.0, 0.16, 1.235)), "olive", "chest", 0.004)
    for x in (-0.13, 0.13):
        for z in (1.03, 1.135, 1.24, 1.345, 1.44):
            fin(cyl("rivet", V((x, 0.166, z)), V((x, 0.17, z)), 0.0055, 6), "steel", "chest", 0.0)
    # Welded square-tube frame: two uprights, crossbars out to the engines.
    for sx in (1, -1):
        fin(sq_tube("upright", V((sx * 0.11, FRAME_Y, 0.95)), V((sx * 0.11, FRAME_Y, 1.5)), 0.024), "frame", "chest", 0.0012)
    for z in (0.975, 1.2, 1.47):
        fin(sq_tube("cross", V((-0.115, FRAME_Y + 0.004, z)), V((0.115, FRAME_Y + 0.004, z)), 0.022), "frame",
            "chest", 0.0012)
    # Weld beads at the joints.
    for sx in (1, -1):
        for z in (0.975, 1.2, 1.47):
            fin(cyl("weld", V((sx * 0.098, FRAME_Y + 0.004, z)), V((sx * 0.122, FRAME_Y + 0.004, z)), 0.015, 6),
                "steel", "chest", 0.0)
    for sx in (1, -1):
        build_engine(sx)
    # The fuel bottle: dented red, a foot ring, two straps, the valve, a gauge, the hand-painted warning.
    prof = [(0.0, TANK_Z0), (0.035, TANK_Z0 + 0.004), (0.06, TANK_Z0 + 0.018), (TANK_R, TANK_Z0 + 0.045),
            (TANK_R, TANK_Z1 - 0.05), (0.064, TANK_Z1 - 0.022), (0.038, TANK_Z1 - 0.006), (0.016, TANK_Z1)]
    tank = lathe_z("tank", prof, 22, TANK_C)
    # A dent on the outward face.
    for v in tank.data.vertices:
        d = (v.co - V((0.035, TANK_C.y + 0.06, 1.3))).length
        if d < 0.05:
            v.co -= (v.co - V((TANK_C.x, TANK_C.y, v.co.z))).normalized() * 0.012 * (1 - d / 0.05) ** 2
    fin(tank, "tank", "chest", 0.0)
    fin(ring_band("foot", TANK_C + V((0, 0, TANK_Z0 + 0.012)), (0, 0, 1), 0.063, 0.056, 0.014, 20), "steel", "chest", 0.0)
    for z in (1.12, 1.33):
        fin(ring_band("strap", TANK_C + V((0, 0, z)), (0, 0, 1), TANK_R + 0.006, TANK_R + 0.001, 0.012, 22),
            "hazard", "chest", 0.0)
        fin(sq_tube("strap_tab", V((0.0, FRAME_Y + 0.01, z)), V((0.0, TANK_C.y - TANK_R, z)), 0.016), "frame",
            "chest", 0.001)
    top = V((TANK_C.x, TANK_C.y, TANK_Z1))
    fin(cyl("valve", top, top + V((0, 0, 0.04)), 0.013, 10), "brass", "chest", 0.0008)
    fin(ring_band("handwheel", top + V((0, 0, 0.046)), (0, 0, 1), 0.026, 0.02, 0.004, 14), "brass", "chest", 0.0)
    for k in range(3):
        a = 2 * math.pi * k / 3
        fin(cyl("spoke", top + V((0, 0, 0.046)), top + V((math.cos(a) * 0.022, math.sin(a) * 0.022, 0.046)), 0.0025, 4),
            "brass", "chest", 0.0)
    g = top + V((0.0, 0.03, 0.024))
    fin(cyl("gauge_stem", top + V((0, 0.008, 0.02)), g, 0.005, 6), "brass", "chest", 0.0)
    fin(cyl("gauge", g, g + V((0, 0.016, 0)), 0.022, 14), "steel", "chest", 0.0006)
    fin(cyl("gauge_face", g + V((0, 0.016, 0)), g + V((0, 0.0175, 0)), 0.018, 14), "paint_white", "chest", 0.0)
    fin(box("needle", (0.002, 0.002, 0.014), g + V((0.004, 0.019, 0.003)), (0, math.radians(30), 0)), "soot", "chest", 0.0)
    # The control box, taped to the bottom crossbar; a toggle; its cable.
    fin(box("ctrl", (0.11, 0.055, 0.06), (0.0, FRAME_Y + 0.04, 0.93)), "olive", "chest", 0.004)
    fin(cyl("toggle", V((0.03, FRAME_Y + 0.067, 0.94)), V((0.03, FRAME_Y + 0.09, 0.955)), 0.003, 6), "steel", "chest", 0.0)
    for x in (-0.035, 0.035):
        fin(ring_band("ctrl_tape", V((x, FRAME_Y + 0.025, 0.935)), (1, 0, 0), 0.048, 0.042, 0.014, 10,
                      ref=(0, 1, 0)), "tape", "chest", 0.0)
    fin(hs.tube_path("throttle", [V((-0.05, FRAME_Y + 0.04, 0.9)), V((-0.14, 0.12, 0.92)), V((-0.19, 0.0, 0.98))],
                     0.0045), "rubber", "chest", 0.0)
    # Harness: canvas straps over the shoulders and down the front, a chest strap with a steel buckle.
    for sx in (1, -1):
        fin(strap("shoulder", [V((sx * 0.1, 0.168, 1.42)), V((sx * 0.112, 0.13, 1.515)), V((sx * 0.118, 0.04, 1.545)),
                               V((sx * 0.118, -0.06, 1.515)), V((sx * 0.112, -0.138, 1.43)), V((sx * 0.107, -0.158, 1.3)),
                               V((sx * 0.105, -0.152, 1.12))], 0.045, 0.007, (1, 0, 0)), "webbing", "chest", 0.0)
    fin(strap("chest_strap", [V((-0.11, -0.165, 1.33)), V((0.0, -0.176, 1.33)), V((0.11, -0.165, 1.33))], 0.03, 0.006,
              (0, 0, 1)), "webbing", "chest", 0.0)
    fin(box("buckle", (0.05, 0.01, 0.036), (0.0, -0.18, 1.33)), "steel", "chest", 0.002)


# ====================================================================== the flight helmet (head)
# Rest-space head: the Tripo men's heads fit inside x ±0.12, y -0.15 (face) .. 0.155 (back), z 1.6 .. 1.81.
HC = V((0.0, 0.012, 1.702))
HR = V((0.148, 0.182, 0.155))
# Tint regions (vertex colour B, set per face after the bevels): by piece name.
PAINT_PIECES = ("shell", "brow", "crest", "fin", "beak")
ACCENT_PIECES = ("beak_in", "trim")
GLASS_PIECES = ("visor",)


def ellip_point(c, r, phi, z):
    """On the ellipsoid (c, r) at azimuth `phi` (0 = straight ahead, -Y; + toward his left, +X) and height z."""
    el = math.asin(max(-0.999, min(0.999, (z - c.z) / r.z)))
    return V((c.x + r.x * math.sin(phi) * math.cos(el), c.y - r.y * math.cos(phi) * math.cos(el), z))


def ellip_patch(name, c, r, phis, z_lo, z_hi, nv, closed=False, cap=False):
    """Grid on the ellipsoid: columns at azimuths `phis`, each from z_lo(phi) to z_hi(phi) in nv steps."""
    bm = bmesh.new()
    cols = []
    for ph in phis:
        lo, hi = z_lo(ph), z_hi(ph)
        col = []
        for k in range(nv + 1):
            t = k / nv
            # More rows near the top (the curve tightens there).
            z = lo + (hi - lo) * (1 - (1 - t) ** 1.4)
            col.append(bm.verts.new(ellip_point(c, r, ph, z)))
        cols.append(col)
    n = len(cols)
    for i in range(n if closed else n - 1):
        a, b = cols[i], cols[(i + 1) % n]
        for k in range(nv):
            bm.faces.new((a[k], b[k], b[k + 1], a[k + 1]))
    if cap:
        top = bm.verts.new(V((c.x, c.y, c.z + r.z)))
        for i in range(n if closed else n - 1):
            bm.faces.new((cols[i][nv], cols[(i + 1) % n][nv], top))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return hs.mesh_object(name, bm)


def solid(ob, thick, offset=-1.0):
    m = ob.modifiers.new("solid", "SOLIDIFY")
    m.thickness = thick
    m.offset = offset
    m.use_even_offset = True
    return ob


def smooth01(x):
    x = max(0.0, min(1.0, x))
    return x * x * (3 - 2 * x)


def shell_lo(ph):
    """Bottom edge of the shell: above the brow in front, down over the ears at the sides, to the nape behind."""
    a = abs(math.degrees(ph))
    front = 1.757 - 0.022 * (1 - min(a, 55) / 55) ** 1.5
    side = 1.615
    back = 1.6
    if a < 55:
        return front
    if a < 105:
        return front + (side - front) * smooth01((a - 55) / 50)
    return side + (back - side) * smooth01((a - 105) / 60)


def visor_hi(ph):
    a = min(abs(math.degrees(ph)), 72) / 72
    return 1.754 - 0.024 * (1 - a) ** 1.5


def visor_lo(ph):
    a = min(abs(math.degrees(ph)), 72) / 72
    return 1.652 + 0.018 * (1 - a) ** 2


def build_helmet():
    rad = math.radians
    # The shell: an egg over the head, open at the face and the neck.
    phis = [rad(-180 + 360 * i / 36) for i in range(36)]
    sh = ellip_patch("shell", HC, HR, phis, shell_lo, lambda ph: HC.z + HR.z * 0.985, 9, closed=True, cap=True)
    fin(solid(sh, 0.007), "paint", "head", 0.0015)
    # The brow: a heavy ridge along the shell's front edge, out over the visor, dipping to a point at the middle.
    pts = []
    for d in range(-64, 65, 8):
        ph = rad(d)
        z = shell_lo(ph) + 0.004
        q = ellip_point(HC, HR, ph, z)
        out = (q - V((HC.x, HC.y, q.z))).normalized()
        pts.append(q + out * (0.016 * (1 - abs(d) / 80)) + V((0, 0, -0.004)))
    fin(strap("brow", pts, 0.022, 0.014, (0, 0, 1)), "paint", "head", 0.003)
    # The visor: polarised glass wrapped across the eyes under the brow.
    vc, vr = V((0.0, 0.0, 1.698)), V((0.141, 0.19, 0.15))
    vphis = [rad(-74 + 148 * i / 16) for i in range(17)]
    vi = ellip_patch("visor", vc, vr, vphis, visor_lo, visor_hi, 4)
    fin(solid(vi, 0.004), "visor", "head", 0.0008)
    # Its frame along the bottom edge (the beak's top) and the ends.
    fpts = [ellip_point(vc, vr, rad(d), visor_lo(rad(d)) - 0.004) for d in range(-74, 75, 10)]
    fin(strap("trim", fpts, 0.012, 0.01, (0, 0, 1)), "paint", "head", 0.002)
    # The beak: a faceguard from under the visor down to a hooked point; the jaw lines run back to the cheeks.
    top = [ellip_point(vc, vr, rad(d), visor_lo(rad(d)) - 0.008) for d in (-74, -40, -14, 0, 14, 40, 74)]
    top[3] = top[3] + V((0.0, -0.012, 0.0))
    bot = [V((-0.118, -0.06, 1.612)), V((-0.08, -0.15, 1.598)), V((-0.032, -0.22, 1.592)), V((0.0, -0.258, 1.598)),
           V((0.032, -0.22, 1.592)), V((0.08, -0.15, 1.598)), V((0.118, -0.06, 1.612))]
    # Hook: the tip curls down and back a little below the bottom row.
    tip = V((0.0, -0.24, 1.562))
    bm = bmesh.new()
    vt = [bm.verts.new(p) for p in top]
    # The middle row bulges forward along the centre: the beak's ridge.
    vm = [bm.verts.new(a.lerp(b, 0.5) + V((0, -0.032 * (1 - abs(i - 3) / 3) ** 2, 0))) for i, (a, b) in enumerate(zip(top, bot))]
    vb = [bm.verts.new(p) for p in bot]
    vtip = bm.verts.new(tip)
    for i in range(6):
        bm.faces.new((vt[i], vt[i + 1], vm[i + 1], vm[i]))
        bm.faces.new((vm[i], vm[i + 1], vb[i + 1], vb[i]))
    bm.faces.new((vb[2], vb[3], vtip))
    bm.faces.new((vb[3], vb[4], vtip))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bk = hs.mesh_object("beak", bm)
    # Normals out (forward): flip if the solve made them face the head.
    bk.data.update()
    if bk.data.polygons[2].normal.y > 0:
        for poly in bk.data.polygons:
            poly.flip()
    fin(solid(bk, 0.008), "paint", "head", 0.0018)
    # Breathing slots down each side of the beak.
    for sx in (1, -1):
        for k in range(3):
            q = V((sx * (0.06 + 0.012 * k), -0.18 + 0.03 * k, 1.615 + 0.004 * k))
            fin(box("slot", (0.004, 0.026, 0.006), q, (0, 0, rad(sx * (35 + 6 * k)))), "soot", "head", 0.0)
    # The crest: a blade along the crown, low at the brow, rising, and swept out past the back of the shell.
    prof = []
    for k in range(9):
        y = -0.15 + 0.33 * k / 8
        zs = HC.z + HR.z * math.sqrt(max(0.0, 1 - ((y - HC.y) / HR.y) ** 2)) - 0.004
        prof.append((y, zs))
    bm = bmesh.new()
    lowv = [bm.verts.new((0.0, y, z)) for y, z in prof]
    highv = []
    for k, (y, z) in enumerate(prof):
        h = 0.006 + 0.04 * smooth01(k / 6.0)
        highv.append(bm.verts.new((0.0, y + 0.012 * k / 8, z + h)))
    tail = bm.verts.new((0.0, 0.265, 1.75))
    for k in range(8):
        bm.faces.new((lowv[k], lowv[k + 1], highv[k + 1], highv[k]))
    bm.faces.new((lowv[8], tail, highv[8]))
    cr = hs.mesh_object("crest", bm)
    fin(solid(cr, 0.012, 0.0), "paint", "head", 0.002)
    # Feathers: three plates a side, lying back along the shell from behind the ear, layered like a bird's
    # head; each lifts off the shell a little toward its tip.
    for sx in (1, -1):
        for k in range(3):
            z0 = 1.762 - 0.036 * k
            bm = bmesh.new()
            top, bot = [], []
            n = 6
            for i in range(n + 1):
                t = i / n
                ph = sx * rad(92 + 72 * t + 6 * k)
                z = z0 - 0.018 * t
                lift = 1.035 + 0.06 * t ** 2
                c = ellip_point(HC, V((HR.x * lift, HR.y * lift, HR.z * lift)), ph, z)
                w = 0.03 * (1 - t) ** 0.8 + 0.002
                top.append(bm.verts.new(c + V((0, 0, w * 0.5))))
                bot.append(bm.verts.new(c - V((0, 0, w * 0.5))))
            for i in range(n):
                bm.faces.new((top[i], top[i + 1], bot[i + 1], bot[i]))
            bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
            fin(solid(hs.mesh_object("fin", bm), 0.005, 0.0), "paint", "head", 0.0012)
    # Comms pods over the ears (bolted on), a stub antenna on the left.
    for sx in (1, -1):
        c0 = V((sx * 0.145, 0.025, 1.668))
        fin(cyl("pod", c0, c0 + V((sx * 0.024, 0, 0)), 0.034, 16), "steel", "head", 0.002)
        fin(cyl("pod_cap", c0 + V((sx * 0.024, 0, 0)), c0 + V((sx * 0.03, 0, 0)), 0.024, 12), "rubber", "head", 0.001)
    fin(cyl("antenna", V((0.17, 0.04, 1.69)), V((0.185, 0.09, 1.86)), 0.003, 6, r2=0.0015), "steel", "head", 0.0)
    # The hose from the back of the helmet down into the pack (blended from the head to the chest).
    hpts = [V((0.0, 0.178, 1.63)), V((0.0, 0.215, 1.585)), V((0.02, 0.235, 1.53)), V((0.045, 0.235, 1.49))]
    fin(hs.tube_path("hose", hpts, 0.017), "rubber", "chest", 0.0)
    for k, t in enumerate((0.0, 1.0)):
        q = hpts[0] if k == 0 else hpts[-1]
        nxt = hpts[1] if k == 0 else hpts[-2]
        d = (q - nxt).normalized()
        fin(cyl("hose_clamp", q - d * 0.006, q + d * 0.012, 0.021, 12), "steel", "chest" if k else "head", 0.0)
    # Ribs on the hose.
    path = catmull(hpts, 8)
    for i in range(2, len(path) - 2, 2):
        d = (path[i + 1] - path[i - 1]).normalized()
        fin(cyl("hose_rib", path[i] - d * 0.002, path[i] + d * 0.002, 0.0195, 10), "rubber", "chest", 0.0)


# ====================================================================== the belt (hips)
def build_belt():
    pts = []
    for k in range(16):
        a = 2 * math.pi * k / 16
        pts.append(V((math.sin(a) * 0.178, -math.cos(a) * 0.15 + 0.01, 0.985)))
    fin(strap("belt", pts, 0.05, 0.008, (0, 0, 1), steps=3, closed=True), "webbing", "hips", 0.0)
    fin(box("belt_buckle", (0.065, 0.012, 0.05), (0.0, -0.145, 0.985)), "steel", "hips", 0.002)
    for sx in (1, -1):
        # Side plate and the hip pivot the leg frame hangs from.
        fin(box("hip_plate", (0.012, 0.09, 0.11), (sx * 0.185, 0.0, 0.96)), "olive", "hips", 0.003)
        fin(cyl("hip_pivot", V((sx * 0.19, 0.0, 0.925)), V((sx * 0.205, 0.0, 0.925)), 0.028, 14), "hazard", "hips", 0.001)
        fin(cyl("hip_bolt", V((sx * 0.205, 0.0, 0.925)), V((sx * 0.212, 0.0, 0.925)), 0.009, 6), "steel", "hips", 0.0)


# ====================================================================== the leg frame
def axis_point(bone, t):
    return J[bone].lerp(TAIL[bone], t)


def build_leg(s, sx):
    thigh, shin, foot = f"thigh.{s}", f"shin.{s}", f"foot.{s}"
    out = V((sx, 0, 0))
    # Outer flat bar from the hip pivot to the knee hinge.
    hip = V((sx * 0.198, 0.0, 0.905))
    knee = V((sx * 0.178, -0.012, 0.505))
    fin(strap("thigh_bar", [hip, hip.lerp(knee, 0.5) + out * 0.006, knee + V((0, 0, 0.03))], 0.034, 0.01,
              (0, 1, 0)), "frame", thigh, 0.0015)
    # C-cuffs, open on the inside, and the wire between them.
    ax = (TAIL[thigh] - J[thigh]).normalized()
    for t, r in ((0.3, 0.103), (0.78, 0.086)):
        c = axis_point(thigh, t)
        fin(ring_band("thigh_cuff", c, ax, r + 0.008, r, 0.016, 22, arc=(-140, 140), ref=out), "olive", thigh, 0.001)
    up = axis_point(thigh, 0.3)
    lo = axis_point(thigh, 0.78)
    for a in (-60, 60):
        d0 = (out * math.cos(math.radians(a)) + V((0, -1, 0)) * math.sin(math.radians(abs(a)))).normalized()
        d0.y = -abs(d0.y) if a > 0 else abs(d0.y)
        fin(cyl("thigh_rod", up + d0 * 0.11, lo + d0 * 0.093, 0.0075, 6), "frame", thigh, 0.0)
    # The gas strut's body behind the thigh (its rod rides on the shin).
    g0 = V((sx * 0.15, 0.085, 0.84))
    g1 = V((sx * 0.155, 0.07, 0.62))
    fin(cyl("strut_body", g0, g1, 0.015, 12), "steel", thigh, 0.001)
    fin(cyl("strut_eye", g0 + V((0, 0, 0.02)), g0 + V((0, 0, -0.005)), 0.009, 8), "steel", thigh, 0.0)
    fin(ring_band("strut_label", g0.lerp(g1, 0.4), (g1 - g0), 0.0158, 0.0149, 0.022, 12), "hazard", thigh, 0.0)
    # Knee hinge (rides on the shin), the shin bar, the cuff, the strut's rod.
    fin(cyl("knee_disc", knee - out * 0.0, knee + out * 0.022, 0.034, 16), "hazard", shin, 0.0012)
    fin(cyl("knee_bolt", knee + out * 0.022, knee + out * 0.031, 0.011, 6), "steel", shin, 0.0)
    ankle = V((sx * 0.168, 0.022, 0.125))
    fin(strap("shin_bar", [knee + V((0, 0, -0.02)), knee.lerp(ankle, 0.5) + out * 0.005, ankle], 0.03, 0.01,
              (0, 1, 0)), "frame", shin, 0.0015)
    sax = (TAIL[shin] - J[shin]).normalized()
    c = axis_point(shin, 0.38)
    fin(ring_band("shin_cuff", c, sax, 0.084, 0.076, 0.016, 20, arc=(-135, 135), ref=out), "olive", shin, 0.001)
    fin(ring_band("shin_tape", axis_point(shin, 0.6) + out * 0.0, sax, 0.079, 0.072, 0.02, 18, arc=(-30, 70), ref=out),
        "tape", shin, 0.0)
    fin(cyl("strut_rod", V((sx * 0.155, 0.072, 0.64)), V((sx * 0.158, 0.075, 0.37)), 0.0065, 8), "steel", shin, 0.0)
    fin(cyl("strut_foot", V((sx * 0.158, 0.075, 0.385)), V((sx * 0.158, 0.075, 0.36)), 0.01, 8), "steel", shin, 0.0)
    # Stirrup: side bars down to a plate under the heel (on the foot).
    fin(strap("stirrup_out", [ankle + V((0, 0, 0.01)), V((sx * 0.162, 0.045, 0.06)), V((sx * 0.155, 0.06, 0.008))],
              0.022, 0.007, (0, 1, 0)), "frame", foot, 0.001)
    fin(strap("stirrup_in", [V((sx * 0.052, 0.03, 0.11)), V((sx * 0.05, 0.05, 0.06)), V((sx * 0.055, 0.06, 0.008))],
              0.02, 0.007, (0, 1, 0)), "frame", foot, 0.001)
    fin(box("heel_plate", (0.11, 0.075, 0.008), (sx * 0.105, 0.055, 0.004)), "frame", foot, 0.002)
    fin(cyl("ankle_pin", ankle, ankle + out * 0.012, 0.014, 10), "hazard", foot, 0.0)


build_pack()
build_helmet()
build_belt()
build_leg("L", 1.0)
build_leg("R", -1.0)


# ====================================================================== join, bake, skin
def apply_all(ob):
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    if ob.type != "MESH":
        bpy.ops.object.convert(target="MESH")
    for m in list(ob.modifiers):
        bpy.ops.object.modifier_apply(modifier=m.name)


# Part order: the game hides a part by its index (floor(COLOR.r * 16)) when the limb under it is cut off.
BONE_ORDER = ["chest", "hips", "thigh.L", "shin.L", "foot.L", "thigh.R", "shin.R", "foot.R", "head"]
BONE_IDS = {b: i for i, b in enumerate(BONE_ORDER)}
HOT = ("nozzle", "nozzle_in")
# The hose and its clamps go with the head (hidden when it comes off); the hose is skinned head to chest.
HEAD_PART = ("hose", "hose_rib", "hose_clamp")
for ob, bone in PIECES:
    base = ob.name.split(".")[0]
    hot = base in HOT
    apply_all(ob)
    bid = BONE_IDS[bone]
    part = BONE_IDS["head"] if base in HEAD_PART else bid
    att = ob.data.attributes.new("bone_id", "INT", "POINT")
    wat = ob.data.attributes.new("head_w", "FLOAT", "POINT")
    for i, v in enumerate(ob.data.vertices):
        att.data[i].value = bid
        # The hose bends with the neck: all head at the helmet, all chest at the pack.
        wat.data[i].value = (1.0 - smooth01((1.62 - v.co.z) / 0.1)) if base in ("hose", "hose_rib") else -1.0
    # Per corner: R the part ((index + 0.5) / 16); G 1 where the exhaust heats the metal (the nozzles glow);
    # B the helmet's tint (1/3 paint, 2/3 accent: the undersides, 1 the visor glass).
    col = ob.data.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
    me = ob.data
    for poly in me.polygons:
        b = 0.0
        if base in GLASS_PIECES:
            b = 1.0
        elif base in ACCENT_PIECES:
            b = 2.0 / 3.0
        elif base in PAINT_PIECES:
            # Underneath: faces looking down, and the insides (toward the head).
            c = poly.center
            inward = (c - HC).normalized().dot(poly.normal) < -0.2
            b = 2.0 / 3.0 if (poly.normal.z < -0.3 or inward) else 1.0 / 3.0
        for li in poly.loop_indices:
            col.data[li].color = ((part + 0.5) / 16.0, 1.0 if hot else 0.0, b, 1.0)

bpy.ops.object.select_all(action="DESELECT")
for ob, _b in PIECES:
    ob.select_set(True)
bpy.context.view_layer.objects.active = PIECES[0][0]
bpy.ops.object.join()
LOW = bpy.context.active_object
LOW.name = "jet_rig"
LOW.data.name = "jet_rig"
LOW.data.color_attributes.active_color = LOW.data.color_attributes["Col"]
LOW.data.color_attributes.render_color_index = LOW.data.color_attributes.find("Col")
for h in hs.HELPERS:
    bpy.data.objects.remove(h)
hs.HELPERS.clear()
bpy.ops.object.select_all(action="DESELECT")
LOW.select_set(True)
bpy.context.view_layer.objects.active = LOW
bpy.ops.object.modifier_add(type="TRIANGULATE")
bpy.ops.object.modifier_apply(modifier=LOW.modifiers[-1].name)
LOW.data.calc_loop_triangles()
print(f"jet_rig: {len(LOW.data.loop_triangles)} triangles, {len(BONE_IDS)} bones: {list(BONE_IDS)}")

MATS = list(M.values())
if not args.fast:
    bakeutil.unwrap(LOW, boost={"jr_tank": 1.6, "jr_hazard": 1.3, "jr_paint": 1.6, "jr_visor": 1.2}, angle_deg=55.0, margin=0.004)
    HIGH = LOW.copy()
    HIGH.data = LOW.data.copy()
    scene.collection.objects.link(HIGH)
    HIGH.name = "jet_rig_high"
    # The hand-painted warning on the bottle's back (HIGH only, baked into the colour).
    # Vertical, top to bottom, like a hand-brushed warning; glyphs from the vendored Noto Serif TC chunks
    # (raw_assets/env/fonts, SIL OFL), converted to TTF for Blender. Needs fontTools + brotli in the bpy venv.
    try:
        import tempfile
        import cjk
        from fontTools.ttLib import TTFont
        fs = cjk.FontSet("serif")
        tmp = tempfile.mkdtemp()
        for i, ch in enumerate("易燃"):
            f = TTFont(fs.cmap[ord(ch)])
            f.flavor = None
            ttf = os.path.join(tmp, f"g{i}.ttf")
            f.save(ttf)
            cu = bpy.data.curves.new(f"warn{i}", "FONT")
            cu.body = ch
            cu.font = bpy.data.fonts.load(ttf)
            cu.size = 0.062
            cu.extrude = 0.0003
            cu.align_x = "CENTER"
            ob = bpy.data.objects.new(f"warn{i}", cu)
            scene.collection.objects.link(ob)
            # On the bottle's back (+Y), read from behind the man.
            ob.location = (0.0, TANK_C.y + TANK_R + 0.0011, 1.27 - i * 0.068)
            ob.rotation_euler = (math.radians(90), 0, math.radians(180))
            ob.data.materials.append(M["paint_white"])
            bpy.ops.object.select_all(action="DESELECT")
            ob.select_set(True)
            bpy.context.view_layer.objects.active = ob
            bpy.ops.object.convert(target="MESH")
            bpy.ops.object.select_all(action="DESELECT")
            ob.select_set(True)
            HIGH.select_set(True)
            bpy.context.view_layer.objects.active = HIGH
            bpy.ops.object.join()
    except Exception as ex:  # no fontTools or fonts: no lettering
        print("warning lettering skipped:", ex)
    tex_dir = os.path.join(os.path.dirname(os.path.abspath(args.out or os.path.join(ROOT, "x"))), "textures")
    tex = bakeutil.bake_textures(HIGH, LOW, MATS, args.tex, tex_dir, "jet_rig", cage=0.0015, ray=0.004,
                                 ao_distance=0.03, grime=0.5)
    bpy.data.objects.remove(HIGH)
    bakeutil.apply_baked_material(LOW, tex, "jet_rig", emission_strength=0.0)

# Skin: every vertex wholly on its bone.
inv = {v: k for k, v in BONE_IDS.items()}
groups = {b: LOW.vertex_groups.new(name=b) for b in BONE_IDS}
att = LOW.data.attributes["bone_id"]
by_bone = {b: [] for b in BONE_IDS}
for i in range(len(LOW.data.vertices)):
    by_bone[inv[att.data[i].value]].append(i)
hw_att = LOW.data.attributes["head_w"]
for b, idx in by_bone.items():
    for i in idx:
        w = hw_att.data[i].value
        if w >= 0.0:
            groups["head"].add([i], w, "REPLACE")
            groups["chest"].add([i], 1.0 - w, "REPLACE")
        else:
            groups[b].add([i], 1.0, "REPLACE")
LOW.data.attributes.remove(LOW.data.attributes["bone_id"])
LOW.data.attributes.remove(LOW.data.attributes["head_w"])
LOW.parent = ARM
mod = LOW.modifiers.new("rig", "ARMATURE")
mod.object = ARM

# Rest positions the game needs (Blender rest space; Godot: (x, z, -y)).
for sx, s in ((1, "L"), (-1, "R")):
    base, ax = engine_base(sx), engine_axis(sx)
    mid = base + ax * ((ENGINE_TOP_Z - ENGINE_BOTTOM_Z) * 0.5)
    print(f"engine {s}: centre {tuple(round(c, 4) for c in mid)}, nozzle {tuple(round(c, 4) for c in base)}, "
          f"axis {tuple(round(c, 4) for c in ax)}")
print(f"tank: centre {(TANK_C.x, TANK_C.y, round((TANK_Z0 + TANK_Z1) / 2, 4))}, radius {TANK_R}, "
      f"height {round(TANK_Z1 - TANK_Z0, 3)}")


# ====================================================================== preview: on the triad man
def render_preview(prefix):
    bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, "assets/characters/triad_tripo/gun_older/gun_older.gltf"))
    man = [o for o in bpy.context.selected_objects]
    for o in man:
        if o.type == "ARMATURE":
            o.hide_render = True
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = args.samples
    scene.cycles.use_denoising = True
    scene.render.resolution_x, scene.render.resolution_y = 900, 1100
    scene.view_settings.view_transform = "AgX"
    scene.view_settings.look = "AgX - Medium High Contrast"
    world = bpy.data.worlds.new("dusk")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.03, 0.033, 0.04, 1)
    scene.world = world
    aim = V((0.0, 0.0, 1.0))

    def area(name, loc, energy, size, color=(1, 1, 1)):
        ld = bpy.data.lights.new(name, "AREA")
        ld.energy, ld.color, ld.size = energy, color, size
        ob = hs.link(bpy.data.objects.new(name, ld))
        ob.location = loc
        ob.rotation_euler = (aim - V(loc)).to_track_quat("-Z", "Y").to_euler()

    area("key", (-1.6, -2.0, 2.4), 420, 2.0, (1.0, 0.92, 0.82))
    area("rim", (1.8, 2.2, 1.8), 380, 1.5, (0.55, 0.7, 1.0))
    area("fill", (2.0, -1.5, 0.6), 120, 2.0, (1.0, 0.55, 0.35))
    cam = hs.link(bpy.data.objects.new("cam", bpy.data.cameras.new("cam")))
    cam.data.lens = 50
    scene.camera = cam
    for name, loc, tgt in (("back", (1.6, 3.2, 1.75), (0, 0.1, 1.0)), ("front", (-1.3, -3.3, 1.5), (0, 0, 0.95)),
                           ("pack", (0.85, 1.25, 1.55), (0.0, 0.22, 1.2)), ("helmet", (-0.55, -0.75, 1.82), (0.0, 0.0, 1.68)),
                           ("helmet_back", (0.6, 0.7, 1.85), (0.0, 0.05, 1.66))):
        cam.location = loc
        cam.rotation_euler = (V(tgt) - V(loc)).to_track_quat("-Z", "Y").to_euler()
        cam.data.lens = 42 if name == "pack" else (55 if name.startswith("helmet") else 50)
        scene.render.filepath = f"{prefix}_{name}.png"
        bpy.ops.render.render(write_still=True)
        print("preview", scene.render.filepath)
    for o in man:
        bpy.data.objects.remove(o)


if args.out:
    os.makedirs(os.path.dirname(os.path.abspath(args.out)), exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    LOW.select_set(True)
    ARM.select_set(True)
    bpy.context.view_layer.objects.active = ARM
    bpy.ops.export_scene.gltf(filepath=os.path.abspath(args.out), export_format="GLTF_SEPARATE",
                              export_texture_dir="textures", use_selection=True, export_skins=True,
                              export_animations=False, export_apply=False, export_tangents=True,
                              export_yup=True, export_image_format="AUTO", export_def_bones=False,
                              export_vertex_color="ACTIVE")
    print("exported", args.out)

if args.preview:
    render_preview(args.preview)
