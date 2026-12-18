"""Kite and Hornet flight equipment (docs/design.md §8.8g).
The two pilots share the pressure hood, polarised lens, mask, oxygen hose,
landing frame and twin turbines. Tint masks identify the small unit markings.
The pilot's jacket, cuffs, pouches and gloves are part of the cuttable body
in ../triad_tripo. Keep the fuel and engine cores aligned with JetHardware.

One skinned mesh on the triad rig (raw_assets/characters/triad/common.py BONES).
The pack and harness ride on chest, the belt on hips, the cuffs and struts
on the thighs and shins, the stirrups on the feet. The oxygen hose blends
from head to chest. JetHardware fits the rig, nozzles and four weak points
to the same skeleton in one extra draw per pilot.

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
    chip_s.inputs[1].default_value = chip * .42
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
    "leather": grime("jr_leather", (.094, .042, .022), bare=(.16, .09, .056),
                     rough=.51, bare_rough=.64, metal=0, bare_metal=0, chip=.72, rust_amt=0),
    "olive": grime("jr_olive", (0.067, 0.081, 0.071), rust_amt=0.28),
    "frame": grime("jr_frame", (0.028, 0.036, 0.040), rust_amt=0.22, chip=.44),
    "steel": grime("jr_steel", (0.115, 0.11, 0.1), bare=(0.26, 0.25, 0.23), metal=0.75, rough=0.58, chip=0.6,
                   rust_amt=0.35),
    "casing": grime("jr_casing", (0.1, 0.098, 0.09), bare=(0.24, 0.23, 0.21), metal=0.8, rough=0.5, chip=0.5,
                    rust_amt=0.2, soot=0.7),
    "nozzle": grime("jr_nozzle", (0.11, 0.085, 0.1), bare=(0.2, 0.14, 0.09), metal=1.0, rough=0.4, chip=0.6,
                    rust_amt=0.0, soot=0.9),
    "tank": grime("jr_tank", (0.185, 0.034, 0.019), rust=(0.16, 0.07, 0.03), rust_amt=0.3, chip=0.7),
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
    # Small unit markings take their paint from JetConfig.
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
    # Stepped heat shields around the turbine cores, with open vents.
    # Leave the exposed fuel bottle and both nozzle exits clear.
    for i, (h0, h1, r) in enumerate([(.096, .185, .077), (.19, .416, .082), (.423, .54, .083)]):
        prof = [(r-.015, h0), (r, h0+.014), (r, h1-.018), (r-.014, h1)]
        fin(lathe_z("shroud", prof, 12, base, ax), "frame" if i != 1 else "olive", "chest", 0, False)
    for height, w, name, mat in [(.223, .012, "unit_band", "paint"), (.246, .005, "unit_trim", "paint"),
                                  (.463, .009, "intake_lip", "steel")]:
        fin(ring_band(name, base+ax*height, ax, .084, .076, w, 12), mat, "chest", 0, False)
    # Ceramic cooling ribs and a small swept stabilizer.
    for k in range(5):
        at = base+ax*(.283+.022*k)+V((0, .081, 0))
        fin(box("louvre", (.081, .017, .013), at, (.29, 0, 0)), "soot", "chest", .002, False)
    for j in (-1, 1):
        c = base+ax*.32+V((j*.044, .078, 0))
        fin(box("vent_surround", (.011, .014, .137), c, (-.05, -.087*sx, 0)), "steel", "chest", .002)
    tab = base+ax*.368+V((sx*.089, 0, 0))
    fin(box("fairing", (.038, .085, .28), tab, (0, -.085*sx, 0)), "casing", "chest", .014, False)
    fin(box("skeg", (.018, .097, .147), tab+V((sx*.006, .032, .127)),
            (-.42, -.085*sx, 0)), "frame", "chest", .007, False)
    fin(box("unit_band", (.024, .098, .019), tab+V((sx*.002, .052, .167)),
            (-.42, -.085*sx, 0)), "paint", "chest", .002, False)
    fin(lathe_z("exhaust_collar", [(.046, .006), (.06, .022), (.068, .081), (.066, .098)],
                12, base, ax), "casing", "chest", 0, False)
    for k in range(3):
        fin(ring_band("heat_fin", base+ax*(.045+.016*k), ax, .071, .059, .004, 12),
            "steel", "chest", 0, False)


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
    # Ribbed protective spine between the pods, open over the red tank.
    for sx in (-1, 1):
        fin(box("rail", (.049, .092, .37), (sx*.092, .268, 1.227)), "frame", "chest", .009, False)
        for z in (1.11, 1.35):
            fin(box("lug", (.073, .021, .035), (sx*.10, .312, z)), "steel", "chest", .003)
            fin(cyl("bolt", (sx*.10, .311, z), (sx*.10, .332, z), .013, 6), "brass", "chest", 0)
        fin(box("shoulder_stop", (.10, .102, .106), (sx*.094, .187, 1.464)), "olive", "chest", .019, False)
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
        fin(strap("shoulder", [V((sx * 0.1, 0.168, 1.42)), V((sx * 0.112, 0.13, 1.515)), V((sx * 0.118, 0.04, 1.536)),
                               V((sx * 0.118, -0.06, 1.515)), V((sx * 0.112, -0.138, 1.43)), V((sx * 0.107, -0.138, 1.3)),
                               V((sx * 0.105, -0.132, 1.12))], 0.061, 0.014, (1, 0, 0)), "webbing", "chest", 0.0)
    fin(strap("chest_strap", [V((-0.11, -0.142, 1.33)), V((0.0, -0.152, 1.33)), V((0.11, -0.142, 1.33))], 0.042, 0.011,
              (0, 0, 1)), "webbing", "chest", 0.0)
    fin(box("buckle", (0.067, 0.018, 0.053), (0.0, -0.16, 1.33)), "steel", "chest", 0.002)


# ====================================================================== the flight helmet (head)
HC = V((0, -.009, 1.66))
HR = V((.107, .131, .147))
PAINT_PIECES = ("roundel", "tick", "unit_band", "shin_mark")
ACCENT_PIECES = ("unit_trim",)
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


def build_helmet():
    """A stitched leather flying hood under a segmented brow and headset.
    The pressure seal and chin cup meet under the polarised lens."""
    rad = math.radians
    phis = [rad(-180 + 360 * i / 32) for i in range(32)]
    def bottom(a):
        return 1.536 + .031*abs(math.sin(a))
    shell = ellip_patch("hood", HC, HR, phis, bottom, lambda a: 1.805, 12, True, True)
    fin(shell, "leather", "head", 0)
    # Leather crown seams over both temples, bound by the nape band.
    for side in (-1, 1):
        pts = [V((side*.057, -.009-.111*math.cos(rad(d)), 1.66+.125*math.sin(rad(d))))
               for d in range(12, 203, 12)]
        fin(strap("seam", pts, .011, .006, (1, 0, 0), steps=2), "rubber", "head", 0)
    # Crown reinforcement with two recessed transverse vents.
    bridge = [V((0, -.009-.133*math.cos(rad(d)), 1.66+.15*math.sin(rad(d))))
              for d in range(34, 153, 10)]
    fin(strap("crown", bridge, .062, .008, (1, 0, 0), steps=2), "frame", "head", .001)
    for d in (51, 61):
        at = V((0, -.009-.138*math.cos(rad(d)), 1.66+.155*math.sin(rad(d))))
        fin(box("inset", (.044, .008, .009), at, (-rad(d), 0, 0)), "soot", "head", .001)
    def lip(ph):
        return 1.70 + .014*abs(math.cos(ph))
    def sill(ph):
        return 1.607 + .041*abs(math.sin(ph))**3 + .025*math.exp(-ph*ph*24)
    arc = [rad(i*8) for i in range(-10, 11)]
    vc, vr = V((0, -.011, 1.659)), V((.115, .145, .141))
    vi = ellip_patch("visor", vc, vr, arc, sill, lip, 5)
    fin(vi, "visor", "head", 0)
    for edge, name, thick in [(lip, "brow", .021), (sill, "rim", .011)]:
        pts = [ellip_point(vc, vr, ph, edge(ph)) for ph in arc]
        fin(strap(name, pts, thick, .014, (0, 0, 1), steps=2), "rubber", "head", .001)
    # A short ballistic brow, with two narrow coloured recognition ticks.
    guard = [rad(i*8) for i in range(-9, 10)]
    shell = ellip_patch("brow_plate", vc, vr, guard, lambda a: lip(a)+.005,
                        lambda a: lip(a)+.017+.022*math.cos(a), 3)
    fin(solid(shell, .008, 1), "frame", "head", .001)
    for d in (-44, -33):
        stripe = [rad(d+i) for i in (-3, 0, 3)]
        sh = ellip_patch("tick", vc, vr, stripe, lambda a: lip(a)+.006, lambda a: lip(a)+.032, 2)
        fin(solid(sh, .011, 1), "paint", "head", 0)
    # Leather oxygen mask. The nose bridge runs under the lower gasket.
    bm = bmesh.new()
    for j, (width, y, z) in enumerate([
            (.039, -.096, 1.514), (.063, -.144, 1.528), (.085, -.162, 1.573),
            (.096, -.150, 1.601), (.090, -.138, 1.618)]):
        row = []
        for i in range(-6, 7):
            t = i/6
            h = z + (.028 if j < 3 else .01)*t*t
            if j == 4:
                h += .018 * math.exp(-t*t*10)
            row.append(bm.verts.new((t*width, y+.069*t*t, h)))
        if j:
            for i in range(12):
                bm.faces.new((prev[i], prev[i+1], row[i+1], row[i]))
        prev = row
    fin(solid(hs.mesh_object("mask", bm), .009), "leather", "head", .001)
    for side in (-1, 1):
        axis = V((side, 0, 0))
        at = V((side*.088, -.001, 1.653))
        for name, r, a, b, mat in [
                ("pad", .059, -.012, .021, "rubber"), ("receiver", .051, .018, .032, "frame"),
                ("roundel", .040, .031, .035, "paint"), ("cap", .034, .034, .038, "casing"),
                ("screw", .012, .037, .043, "brass")]:
            fin(cyl(name, at+axis*a, at+axis*b, r, 14 if name != "screw" else 6), mat, "head", .001)
        # Elastic goggle strap and anodised keeper behind the ear.
        pts = [ellip_point(HC, HR*1.025, rad(side*d), 1.655) for d in range(70, 181, 10)]
        fin(strap("goggle_band", pts, .036, .008, (0, 0, 1), steps=2), "rubber", "head", 0)
        fin(box("keeper", (.012, .041, .044), (side*.088, .069, 1.655),
                (0, 0, side*.47)), "steel", "head", .003)
        for dz in (0, .032):
            pts = [V((side*.030, -.154, 1.550+dz)), V((side*.072, -.122, 1.555+dz)),
                   V((side*.094, -.065, 1.58+dz)), V((side*.099, -.021, 1.64+dz))]
            fin(strap("mask_band", pts, .013, .009, (0, 0, 1), steps=3), "rubber", "head", 0)
        q = V((side*.078, -.11, 1.572))
        direction = V((side*.82, -.57, 0))
        fin(cyl("mask_lock", q-direction*.009, q+direction*.009, .017, 10), "steel", "head", .001)
        fin(cyl("fastener", q+direction*.008, q+direction*.012, .010, 6), "brass", "head", 0)
    # Oxygen regulator with raised flange and three valve slots.
    axis = V((0, -1, -.18)).normalized()
    at = V((0, -.148, 1.568))
    for depth, r, mat in [(0, .043, "rubber"), (.012, .037, "steel"),
                          (.018, .031, "brass"), (.021, .027, "soot")]:
        fin(cyl("regulator", at+axis*depth, at+axis*(depth+.014), r, 12), mat, "head", .001)
    for i in (-1, 0, 1):
        fin(box("slat", (.041, .007, .004), at+axis*.036+V((0, -.002*i, .011*i))), "steel", "head", 0)
    fin(cyl("antenna", (.11, .029, 1.666), (.119, .078, 1.787), .004, 6, r2=.002), "rubber", "head", 0)
    # Flexible oxygen supply to the harness, away from the rifle stock.
    hpts = [V(q) for q in [(0, -.166, 1.542), (.022, -.207, 1.502), (.096, -.209, 1.46),
                           (.127, -.175, 1.437), (.119, -.140, 1.42)]]
    fin(hs.tube_path("hose", hpts, .017), "rubber", "chest", 0)
    path = catmull(hpts, 10)
    for i in range(1, len(path)-1, 2):
        d = (path[i+1]-path[i-1]).normalized()
        fin(cyl("hose_rib", path[i]-d*.003, path[i]+d*.003, .020, 8),
            "steel" if i in (1, 3, 35, 37) else "frame", "chest", 0)
    fin(box("hose_clamp", (.063, .051, .079), hpts[-1]), "frame", "chest", .007)


# ====================================================================== the belt (hips)
def build_belt():
    pts = []
    for k in range(16):
        a = 2 * math.pi * k / 16
        pts.append(V((math.sin(a) * 0.165, -math.cos(a) * 0.135 + 0.007, 0.985)))
    fin(strap("belt", pts, 0.072, 0.014, (0, 0, 1), steps=3, closed=True), "webbing", "hips", 0.0)
    fin(box("belt_buckle", (0.082, 0.028, 0.057), (0.0, -0.135, 0.985)), "steel", "hips", 0.002)
    fin(box("catch", (.052, .009, .026), (0, -.15, .985)), "rubber", "hips", .002)
    for sx in (1, -1):
        # Side plate and the hip pivot the leg frame hangs from.
        fin(box("hip_plate", (0.042, 0.09, 0.11), (sx * 0.172, 0.0, 0.96)), "olive", "hips", 0.003)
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
    fin(strap("thigh_bar", [hip, hip.lerp(knee, 0.5) + out * 0.006, knee + V((0, 0, 0.03))], 0.049, 0.021,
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
    # Shin bar and retention cuff.
    ankle = V((sx * 0.168, 0.022, 0.125))
    fin(strap("shin_bar", [knee + V((0, 0, -0.02)), knee.lerp(ankle, 0.5) + out * 0.005, ankle], 0.046, 0.019,
              (0, 1, 0)), "frame", shin, 0.0015)
    sax = (TAIL[shin] - J[shin]).normalized()
    c = axis_point(shin, 0.38)
    fin(ring_band("shin_cuff", c, sax, 0.084, 0.076, 0.016, 20, arc=(-135, 135), ref=out), "olive", shin, 0.001)
    fin(ring_band("shin_tape", axis_point(shin, 0.6) + out * 0.0, sax, 0.079, 0.072, 0.02, 18, arc=(-30, 70), ref=out),
        "tape", shin, 0.0)
    # Floating knee cup, shin skid and double telescoping landing struts.
    # Each strut terminates at the anatomical pivot so neither end swings
    # through the other side of the leg in the compressed landing pose.
    joint = J[shin] + out*.095
    for j in (-1, 1):
        y = V((0, j*.029, 0))
        for bone, here, end in [(thigh, joint+y, up+out*.107+y), (shin, joint+y, ankle+out*.01+y)]:
            mid = here.lerp(end, .46)
            fin(cyl("ram", here, end, .010, 8), "steel", bone, 0)
            fin(cyl("sleeve", mid, end, .016, 8, r2=.014), "frame", bone, 0)
            fin(cyl("seal", mid, mid.lerp(end, .078), .017, 8), "brass", bone, 0)
    fin(cyl("bearing", joint-out*.018, joint+out*.019, .049, 14), "casing", shin, .002)
    fin(cyl("boss", joint+out*.019, joint+out*.026, .031, 12), "steel", shin, .001)
    fin(cyl("pivot", joint+out*.025, joint+out*.032, .017, 6), "frame", shin, .001)
    c = J[shin]+V((0, -.078, -.012))
    fin(box("knee", (.152, .091, .145), c, (.12, 0, 0)), "rubber", shin, .028, False)
    fin(box("patella", (.135, .062, .127), c+V((0, -.030, 0)), (.12, 0, 0)), "olive", shin, .023, False)
    fin(box("shin_mark", (.074, .009, .012), c+V((0, -.060, .018)), (.12, 0, 0)), "paint", shin, .002)
    c = axis_point(shin, .52)+V((0, -.078, 0))
    fin(box("greave", (.105, .053, .234), c, (-.125, 0, 0)), "frame", shin, .017, False)
    for j in (-1, 1):
        fin(box("skid", (.014, .012, .179), c+V((j*.030, -.026, .01)), (-.125, 0, 0)), "steel", shin, .003)
    fin(box("boot", (.132, .123, .062), J[foot]+V((0, -.141, -.043))), "frame", foot, .02, False)
    fin(box("buffer", (.124, .117, .025), (sx*.105, .064, .012)), "rubber", foot, .009, False)
    for j in range(4):
        fin(box("tread", (.108, .013, .009), (sx*.105, .022+.027*j, .003)), "frame", foot, .002)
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
        wat.data[i].value = (1.0 - smooth01((1.542 - v.co.z) / .109)) if base in ("hose", "hose_rib") else -1.0
    # Per corner: R the part ((index + 0.5) / 16); G 1 where the exhaust heats the metal (the nozzles glow);
    # B the unit markings (1/3 paint, 2/3 pod trim, 1 the visor glass).
    col = ob.data.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
    me = ob.data
    for poly in me.polygons:
        b = 0.0
        if base in GLASS_PIECES:
            b = 1.0
        elif base in ACCENT_PIECES:
            b = 2.0 / 3.0
        elif base in PAINT_PIECES:
            b = 1.0 / 3.0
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
    bakeutil.unwrap(LOW, boost={"jr_leather": 1.5, "jr_tank": 1.85, "jr_hazard": 1.3,
                               "jr_paint": 1.4, "jr_visor": 1.2}, angle_deg=55.0, margin=0.002)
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
    bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, "assets/characters/triad_tripo/jet_pilot/jet_pilot.gltf"))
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
