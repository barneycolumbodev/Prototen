"""First-person Fire Axe and Chinese Cleaver in the operative's GS-2 prosthetic right hand
(docs/design.md §5.7d, Snatch mechanic).

Uses the same GS-2 prosthetic forearm + hand kit as raw_assets/weapons/knife/build.py so
BodyColors repaints the arm, plates and lit collar live. Each blade's cutting head uses
`blade_*` material names so the dynamic wet/dried blood-coating shader coats the head/blade
with every hit, chop and wrench-out.

Hand space (Blender): +X forward along forearm (and cutting edge out the front of the knuckles),
+Y up out the thumb side (shaft/blade direction), +Z back of hand / -Z palm.
Origin sits at the centre of the grip inside the fist.
Empties: `blade_base`, `blade_tip` (motion trail along cutting edge), `embed_point` (bit centre).

Run:
  tools/blender.sh raw_assets/weapons/snatched/build_melee_fp.py --weapon axe \
      --out assets/weapons/snatched/fire_axe_fp.gltf --preview /tmp/triad_up/fp_axe.png
  tools/blender.sh raw_assets/weapons/snatched/build_melee_fp.py --weapon cleaver \
      --out assets/weapons/snatched/cleaver_fp.gltf --preview /tmp/triad_up/fp_cleaver.png
"""
import argparse
import math
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "augments", "actives"))
import _kit as K  # noqa: E402
from _kit import V, hs  # noqa: E402

import bpy  # noqa: E402
import bmesh  # noqa: E402
from mathutils import Matrix  # noqa: E402

# Parse --weapon before K.init consumes standard args.
argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
w_ap = argparse.ArgumentParser(add_help=False)
w_ap.add_argument("--weapon", choices=("axe", "cleaver"), default="axe")
w_args, rest = w_ap.parse_known_args(argv)
if "--" in sys.argv:
    sys.argv = sys.argv[:sys.argv.index("--") + 1] + rest

args = K.init(f"fp_{w_args.weapon}", 0, "0", views_default="fp,hero")

# Blade materials start with `blade_` so the dynamic blood shader wraps them in Godot.
K.mat("blade_axe_red", (0.42, 0.024, 0.018), 0.34, 0.14, coat=0.25)
K.mat("blade_axe_poll", (0.14, 0.14, 0.15), 0.38, 0.88)
K.mat("blade_axe_edge", (0.76, 0.77, 0.80), 0.24, 0.92)
K.mat("blade_cleaver_dark", (0.10, 0.098, 0.095), 0.48, 0.85)
K.mat("blade_cleaver_mid", (0.42, 0.43, 0.45), 0.30, 0.92)
K.mat("blade_cleaver_edge", (0.78, 0.79, 0.82), 0.22, 0.94)

# Handle materials (excluded from blood pass so wood/tape stays readable).
K.mat("hickory_shaft", (0.30, 0.16, 0.062), 0.46, 0.0)
K.mat("hickory_dark", (0.18, 0.092, 0.034), 0.52, 0.0)
K.mat("cleaver_wood", (0.48, 0.30, 0.14), 0.50, 0.0)
K.mat("grip_tape", (0.024, 0.024, 0.027), 0.82, 0.0)
K.mat("ferrule_steel", (0.62, 0.63, 0.66), 0.24, 0.95)
K.mat("brass_cap", (0.84, 0.60, 0.24), 0.26, 0.95)

YAW = -14.0 if w_args.weapon == "axe" else -16.0
HX, HZ = 0.090, -0.034

# ---------------------------------------------------------------- forearm and prosthetic hand
arm = K.part("forearm", K.forearm(side=1))
wrist, palm, fingers, tsegs = K.hand(side=1)
# Slightly wider finger wrap for an axe haft / thick cleaver handle.
CURL = {"index": (50, 86, 58), "middle": (54, 88, 58), "ring": (58, 90, 60), "little": (62, 92, 62)}
for fname, segs in fingers.items():
    for seg, a in zip(segs, CURL[fname]):
        seg.rotation_euler = (0.0, math.radians(a), 0.0)
r0 = tsegs[0].rotation_euler
tsegs[0].rotation_euler = (r0[0] + math.radians(14), r0[1] + math.radians(10), r0[2] - math.radians(42))
tsegs[1].rotation_euler = (0.0, math.radians(34), 0.0)
tsegs[2].rotation_euler = (0.0, math.radians(28), 0.0)


def build_fire_axe():
    """Plumb-style fire hatchet: curved oval hickory haft, taped lower grip, crimson forged head,
    steel eye wedge, forged poll, gleaming curved flared cutting bit."""
    pieces = []

    # 1. Curved ergonomic hickory handle running along +Y (from pommel -0.072 to eye top +0.325).
    bm = bmesh.new()
    rings = []
    segs_y = 26
    segs_r = 20
    for i in range(segs_y + 1):
        t = i / segs_y
        y = -0.072 + 0.397 * t
        # Traditional S-curve along Z (palm swell, slender throat, broad eye seat).
        z_off = 0.010 * math.sin(t * math.pi * 1.45 - 0.3) - 0.009 * (1.0 - t) ** 2
        rx = 0.0114 + 0.0024 * math.exp(-((t - 0.92) / 0.16) ** 2) + 0.0020 * (1.0 - t) ** 3
        rz = 0.0178 + 0.0048 * math.exp(-((t - 0.90) / 0.18) ** 2) + 0.0048 * (1.0 - t) ** 3
        if i == 0:
            rx *= 0.80
            rz *= 0.80
        ring = []
        for k in range(segs_r):
            a = 2.0 * math.pi * k / segs_r
            ring.append(bm.verts.new((HX + rx * math.cos(a), y, HZ + z_off + rz * math.sin(a))))
        rings.append(ring)
    mats = []
    for i, (a, b) in enumerate(zip(rings[:-1], rings[1:])):
        t_mid = (i + 0.5) / segs_y
        for k in range(segs_r):
            j = (k + 1) % segs_r
            bm.faces.new((a[k], a[j], b[j], b[k]))
            # Lengthwise wood-grain streaks along k (never horizontal rings!), plus grip tape & worn neck.
            if 0.09 <= t_mid <= 0.34:
                mi = 2
            elif t_mid > 0.80 or (k % 5 == 0):
                mi = 1
            else:
                mi = 0
            mats.append(mi)
    bm.faces.new(rings[0][::-1])
    mats.append(1)
    bm.faces.new(rings[-1])
    mats.append(1)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    shaft = hs.mesh_object("axe_shaft", bm)
    K.piece(shaft, "hickory_shaft", bevel=0.0, smooth=True)
    shaft.data.materials.append(K.M["hickory_dark"])
    shaft.data.materials.append(K.M["grip_tape"])
    for p, m in zip(shaft.data.polygons, mats):
        p.material_index = m
    pieces.append(shaft)

    # Raised grip-tape wrap ridges around lower grip for tactile silhouette.
    for k in range(5):
        ty = -0.036 + k * 0.020
        wrap = hs.cyl_y(f"tape_band_{k}", 0.0150, 0.0048, (HX, ty, HZ - 0.004), verts=20)
        wrap.data.transform(Matrix.Translation((HX, ty, HZ - 0.004))
                            @ Matrix.Diagonal((0.86, 1.0, 1.32, 1.0))
                            @ Matrix.Translation((-HX, -ty, -(HZ - 0.004))))
        pieces.append(K.piece(wrap, "grip_tape", bevel=0.0005, smooth=True))

    # 2. Forged fire-axe head lofted from hammer poll (+Z) through eye to sweeping curved cutting edge (-Z).
    # Profile stations: (z_rel, y_bot, y_top, half_thick_x, mat_id) 0=fire_red, 1=forged poll, 2=satin edge
    stations = [
        (+0.062, 0.274, 0.308, 0.0124, 1),  # hardened poll face
        (+0.048, 0.272, 0.312, 0.0132, 1),  # poll bevel
        (+0.028, 0.264, 0.316, 0.0150, 1),  # rear eye shoulder
        (+0.004, 0.252, 0.322, 0.0176, 0),  # eye cheeks (widest)
        (-0.022, 0.248, 0.322, 0.0158, 0),  # front eye taper
        (-0.042, 0.236, 0.324, 0.0114, 0),  # beard curve starts
        (-0.068, 0.222, 0.330, 0.0084, 0),  # crimson blade cheek
        (-0.092, 0.210, 0.338, 0.0056, 2),  # satin ground bevel shoulder
        (-0.114, 0.204, 0.344, 0.0022, 2),  # flared primary bevel
        (-0.126, 0.212, 0.339, 0.0004, 2),  # curved razor cutting bit
    ]
    bm2 = bmesh.new()
    h_rings = []
    h_mats = []
    for z_rel, yb, yt, hx_w, _mid in stations:
        z = HZ + z_rel
        dy = 0.5 * (yt - yb)
        ch = min(hx_w * 0.45, dy * 0.22)
        pts = [
            (HX - hx_w * 0.55, yt),
            (HX + hx_w * 0.55, yt),
            (HX + hx_w, yt - ch),
            (HX + hx_w, yb + ch),
            (HX + hx_w * 0.55, yb),
            (HX - hx_w * 0.55, yb),
            (HX - hx_w, yb + ch),
            (HX - hx_w, yt - ch),
        ]
        h_rings.append([bm2.verts.new((px, py, z)) for px, py in pts])
    for i, (a, b) in enumerate(zip(h_rings[:-1], h_rings[1:])):
        mi = stations[i + 1][4]
        for k in range(8):
            j = (k + 1) % 8
            bm2.faces.new((a[k], a[j], b[j], b[k]))
            h_mats.append(mi)
    bm2.faces.new(h_rings[0][::-1])
    h_mats.append(1)
    bm2.faces.new(h_rings[-1])
    h_mats.append(2)
    bmesh.ops.recalc_face_normals(bm2, faces=bm2.faces)
    head = hs.mesh_object("axe_head", bm2)
    K.piece(head, "blade_axe_red", bevel=0.0, smooth=False)
    head.data.materials.append(K.M["blade_axe_poll"])
    head.data.materials.append(K.M["blade_axe_edge"])
    for p, m in zip(head.data.polygons, h_mats):
        p.material_index = m
    pieces.append(head)

    # 3. Steel eye wedge seated into top of handle + forged collar guard under eye.
    wedge = hs.box("axe_wedge", (0.005, 0.006, 0.028), (HX, 0.326, HZ + 0.002))
    pieces.append(K.piece(wedge, "ferrule_steel", bevel=0.0006, smooth=False))
    collar = hs.box("axe_collar", (0.032, 0.011, 0.048), (HX, 0.250, HZ - 0.002))
    pieces.append(K.piece(collar, "blade_axe_poll", bevel=0.0022, smooth=True))

    weapon = K.part("fire_axe", pieces, pivot=(HX, 0.0, HZ))
    weapon.rotation_euler = (0.0, math.radians(-90.0), 0.0)
    K.parent(weapon, palm)
    base = K.empty("blade_base", (HX + 0.126, 0.212, HZ))
    tip = K.empty("blade_tip", (HX + 0.126, 0.339, HZ))
    embed = K.empty("embed_point", (HX + 0.126, 0.280, HZ))
    for em in (base, tip, embed):
        K.parent(em, palm)


def build_cleaver():
    """Heavy Chinese butcher's cleaver: turned hardwood handle with grip grooves, brushed steel
    ferrule, brass end-cap, hammered kurouchi dark forged upper blade with hanging hole, and a
    gleaming mirror-ground 22 cm chopping edge."""
    pieces = []

    # 1. Turned wooden handle with finger rings along Y (-0.062 .. +0.062).
    prof = [
        (-0.060, 0.006), (-0.056, 0.0135), (-0.044, 0.0155),
        (-0.030, 0.0160), (-0.028, 0.0148), (-0.026, 0.0160),
        (+0.002, 0.0162), (+0.004, 0.0150), (+0.006, 0.0162),
        (+0.034, 0.0164), (+0.036, 0.0152), (+0.038, 0.0164),
        (+0.054, 0.0156), (+0.060, 0.0132),
    ]
    bm = bmesh.new()
    rings = []
    n_seg = 22
    for y, r in prof:
        rings.append([bm.verts.new((HX + r * math.cos(2 * math.pi * i / n_seg), y,
                                    HZ + r * math.sin(2 * math.pi * i / n_seg))) for i in range(n_seg)])
    for a, b in zip(rings[:-1], rings[1:]):
        for i in range(n_seg):
            j = (i + 1) % n_seg
            bm.faces.new((a[i], a[j], b[j], b[i]))
    bm.faces.new(rings[0][::-1])
    bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    handle = hs.mesh_object("cleaver_handle", bm)
    pieces.append(K.piece(handle, "cleaver_wood", bevel=0.0, smooth=True))

    # Brushed steel ferrule & brass pommel washer + tang pin.
    ferrule = hs.cyl_y("cleaver_ferrule", 0.0124, 0.020, (HX, 0.068, HZ), verts=22)
    pieces.append(K.piece(ferrule, "ferrule_steel", bevel=0.0012, smooth=True))
    washer = hs.cyl_y("cleaver_washer", 0.0082, 0.003, (HX, -0.061, HZ), verts=16)
    pieces.append(K.piece(washer, "brass_cap", bevel=0.0004, smooth=True))
    pin = hs.cyl_y("cleaver_pin", 0.0045, 0.004, (HX, -0.063, HZ), verts=12)
    pieces.append(K.piece(pin, "ferrule_steel", bevel=0.0005, smooth=True))

    # 2. Broad rectangular Chinese cleaver blade (230 mm long: Y = 0.078..0.308, 86 mm deep: Z = HZ+0.018 down to HZ-0.068).
    # Lofted along Z from thick spine (+0.018) through hammered flats to razor bevel (-0.068),
    # with subtle belly sweep along the edge and chamfered nose.
    bm2 = bmesh.new()
    ny = 16
    # Z stations from spine down to edge: (z_rel, half_thick_x, mat_id)
    z_st = [
        (+0.018, 0.0020, 0),  # thick forged spine
        (+0.014, 0.0020, 0),
        (-0.016, 0.0018, 0),  # kurouchi dark hammered upper flat
        (-0.042, 0.0014, 1),  # satin carbon mid-flat
        (-0.056, 0.0009, 2),  # bright mirror-ground bevel shoulder
        (-0.068, 0.00025, 2), # razor cutting edge
    ]
    # Build two side faces + spine/heel/nose/edge strips so shading is razor sharp.
    y0, y1 = 0.078, 0.308
    grid_l = []
    grid_r = []
    for iz, (zr, hx_w, _mid) in enumerate(z_st):
        row_l, row_r = [], []
        for iy in range(ny + 1):
            ty = iy / ny
            y = y0 + (y1 - y0) * ty
            # Gentle traditional Chinese cleaver belly curve near the nose.
            belly = 0.0055 * (ty ** 2.6) if iz >= 4 else 0.0
            # Slight backward rake at the heel corner.
            y_adj = y - (0.004 * (1.0 - iz / (len(z_st) - 1)) if iy == 0 else 0.0)
            z = HZ + zr + belly
            row_l.append(bm2.verts.new((HX - hx_w, y_adj, z)))
            row_r.append(bm2.verts.new((HX + hx_w, y_adj, z)))
        grid_l.append(row_l)
        grid_r.append(row_r)
    b_mats = []
    # Left and right blade faces.
    for iz in range(len(z_st) - 1):
        mi = z_st[iz + 1][2]
        for iy in range(ny):
            bm2.faces.new((grid_l[iz][iy], grid_l[iz + 1][iy], grid_l[iz + 1][iy + 1], grid_l[iz][iy + 1]))
            b_mats.append(mi)
            bm2.faces.new((grid_r[iz][iy], grid_r[iz][iy + 1], grid_r[iz + 1][iy + 1], grid_r[iz + 1][iy]))
            b_mats.append(mi)
    # Spine (top), cutting edge (bottom), heel (iy=0), nose (iy=ny).
    for iy in range(ny):
        bm2.faces.new((grid_l[0][iy], grid_l[0][iy + 1], grid_r[0][iy + 1], grid_r[0][iy]))
        b_mats.append(0)
        bm2.faces.new((grid_l[-1][iy], grid_r[-1][iy], grid_r[-1][iy + 1], grid_l[-1][iy + 1]))
        b_mats.append(2)
    for iz in range(len(z_st) - 1):
        mi = z_st[iz + 1][2]
        bm2.faces.new((grid_l[iz][0], grid_r[iz][0], grid_r[iz + 1][0], grid_l[iz + 1][0]))
        b_mats.append(mi)
        bm2.faces.new((grid_l[iz][ny], grid_l[iz + 1][ny], grid_r[iz + 1][ny], grid_r[iz][ny]))
        b_mats.append(mi)
    bmesh.ops.recalc_face_normals(bm2, faces=bm2.faces)
    blade = hs.mesh_object("cleaver_blade", bm2)
    K.piece(blade, "blade_cleaver_dark", bevel=0.0, smooth=False)
    blade.data.materials.append(K.M["blade_cleaver_mid"])
    blade.data.materials.append(K.M["blade_cleaver_edge"])
    for p, m in zip(blade.data.polygons, b_mats):
        p.material_index = m
    # Punch the iconic circular butcher's hanging hole near the top-front corner using a boolean cylinder.
    hole_cyl = hs.cyl_x("cleaver_hole_cut", 0.0052, HX - 0.012, HX + 0.012, verts=18, y=0.285, z=HZ + 0.002)
    hs.cut(blade, hole_cyl)
    pieces.append(blade)

    weapon = K.part("cleaver", pieces, pivot=(HX, 0.0, HZ))
    weapon.rotation_euler = (0.0, math.radians(-90.0), 0.0)
    K.parent(weapon, palm)
    base = K.empty("blade_base", (HX + 0.068, 0.082, HZ))
    tip = K.empty("blade_tip", (HX + 0.062, 0.304, HZ))
    embed = K.empty("embed_point", (HX + 0.066, 0.210, HZ))
    for em in (base, tip, embed):
        K.parent(em, palm)


if w_args.weapon == "axe":
    build_fire_axe()
else:
    build_cleaver()

# ---------------------------------------------------------------- wrist & origin (matches knife_fp)
wrist.rotation_euler = (0.0, 0.0, math.radians(YAW))
root = K.empty(f"{w_args.weapon}_root")
K.parent(arm, root)
K.parent(wrist, root)
h = Matrix.Rotation(math.radians(YAW), 4, "Z") @ V((HX, 0.0, HZ))
root.location = -h
outer = K.empty(f"{w_args.weapon}_fp")
K.parent(root, outer)

VIEWS = {
    "fp": ((-0.36, -0.34, 0.22), (0.18, 0.16, -0.02), 60),
    "hero": ((0.14, 0.12, 0.56), (0.06, 0.12, 0.0), 0),
}
print(f"{w_args.weapon}_fp: {K.tri_count()} triangles")
if args.preview:
    K.render_previews(args.preview.rsplit(".", 1)[0], VIEWS, aim=(0.06, 0.12, 0.0))
if args.out:
    K.export(args.out, animated=False)
