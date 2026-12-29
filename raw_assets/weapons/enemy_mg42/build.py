"""Enemy MG42 heavy-weapons team kit (third person):
1. mg42.gltf          Bare MG42 (no attached ammo box/belt), reduced from the
                      player's photo-traced MG42 (assets/weapons/mg42/mg42.gltf)
                      and shifted onto the enemy weapon socket (+X forward, +Z up,
                      origin = top of pistol grip). Carried by the Gunner and also
                      shown on the tripod when abandoned.
2. mg42_ammo_box.gltf Heavy olive-drab steel Patronenkasten 7.62mm ammo crate with
                      stamped ribs, carry handle, yellow stencil bands and a snug
                      draped brass 7.62x51mm belt over the top. Held in two hands
                      by the Ammo Bearer while moving (enemy weapon socket frame).
3. mg42_tripod.gltf   Grounded folding steel kneeling tripod mount + open ammo crate
                      resting on the left side (z = 0 ground, -Y forward -> Godot +Z,
                      +X left -> Godot +X, +Z up -> Godot +Y).

Run:
  tools/blender.sh raw_assets/weapons/enemy_mg42/build.py \\
      --out assets/weapons/enemy \\
      --preview docs/previews/enemy_mg42_kit.png
"""
import argparse
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
sys.path.insert(0, os.path.join(HERE, "..", "..", "_lib"))
import bakeutil  # noqa: E402
import hardsurface as hs  # noqa: E402

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
ap = argparse.ArgumentParser()
ap.add_argument("--out", default="assets/weapons/enemy")
ap.add_argument("--tex", type=int, default=1024)
ap.add_argument("--preview", default="")
ap.add_argument("--samples", type=int, default=48)
args = ap.parse_args(argv)

OUT_DIR = os.path.join(ROOT, args.out) if not os.path.isabs(args.out) else args.out
os.makedirs(OUT_DIR, exist_ok=True)
os.makedirs(os.path.join(OUT_DIR, "textures"), exist_ok=True)


def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    hs.set_detail(hs.LOW)


def tri(ob):
    ob.data.calc_loop_triangles()
    return len(ob.data.loop_triangles)


def apply_mods(ob):
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    for m in list(ob.modifiers):
        bpy.ops.object.modifier_apply(modifier=m.name)


def bake_loc(ob):
    """Bakes object location/rotation/scale into mesh vertices and resets matrix_world to identity."""
    bpy.context.view_layer.update()
    mw = ob.matrix_world.copy()
    ob.parent = None
    ob.matrix_world = Matrix.Identity(4)
    ob.data.transform(mw)
    return ob


def join_obs(obs, name):
    bpy.ops.object.select_all(action="DESELECT")
    for ob in obs:
        ob.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]
    bpy.ops.object.join()
    ob = bpy.context.active_object
    ob.name = ob.data.name = name
    return ob


def _downsample_image_file(src_path, dst_path, max_size):
    """Box-filters a PNG image to <= max_size x max_size using Blender + numpy."""
    img = bpy.data.images.load(src_path, check_existing=False)
    w, h = img.size[0], img.size[1]
    if max(w, h) > max_size:
        factor = max(w, h) // max_size
        if factor >= 2 and w % factor == 0 and h % factor == 0:
            px = np.empty(w * h * 4, dtype=np.float32)
            img.pixels.foreach_get(px)
            px = px.reshape((h, w, 4))
            nw, nh = w // factor, h // factor
            px = px.reshape((nh, factor, nw, factor, 4)).mean(axis=(1, 3))
            out_img = bpy.data.images.new(os.path.basename(dst_path), width=nw, height=nh, alpha=False)
            out_img.colorspace_settings.name = img.colorspace_settings.name
            out_img.pixels.foreach_set(px.ravel())
            out_img.filepath_raw = dst_path
            out_img.file_format = "PNG"
            out_img.save()
            bpy.data.images.remove(out_img)
            bpy.data.images.remove(img)
            return
        img.scale(min(w, max_size), min(h, max_size))
    img.filepath_raw = dst_path
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)


# ------------------------------------------------------------------ 1. Enemy bare MG42
MG42_OFFSET = (0.04, 0.0, 0.052)
MG42_DROP = ("magazine", "belt")
MG42_TRIS = 3800


def build_enemy_mg42():
    reset_scene()
    src = os.path.join(ROOT, "assets", "weapons", "mg42", "mg42.gltf")
    bpy.ops.import_scene.gltf(filepath=src)
    obs = [o for o in bpy.data.objects if o.type == "MESH"]
    for o in list(obs):
        base = o.name.split(".")[0].lower()
        if base in MG42_DROP:
            bpy.data.objects.remove(o)
            obs.remove(o)
    for o in obs:
        o.data = o.data.copy()
        bake_loc(o)
    for o in [o for o in bpy.data.objects if o.type != "MESH"]:
        bpy.data.objects.remove(o)

    low = join_obs(obs, "mg42")
    n_in = tri(low)
    bakeutil.weld_for_reduction(low)
    # The six tiny strips on the left readout collapse to double-sided
    # triangles at this ratio. Lock just those vertices in gun space.
    free = low.vertex_groups.new(name="reducible")
    free.add([v.index for v in low.data.vertices if not
              (-.076 < v.co.x < -.039 and v.co.y > .0255 and -.017 < v.co.z < -.010)], 1., 'REPLACE')
    dec = low.modifiers.new("decimate", "DECIMATE")
    dec.ratio = min(1.0, MG42_TRIS / max(n_in, 1))
    dec.vertex_group = free.name
    apply_mods(low)
    low.vertex_groups.clear()
    low.data.shade_smooth()
    low.data.set_sharp_from_angle(angle=math.radians(38))
    low.data.transform(Matrix.Translation(MG42_OFFSET))
    low.modifiers.new("tri", "TRIANGULATE")
    apply_mods(low)

    tex_src_dir = os.path.join(ROOT, "assets", "weapons", "mg42", "textures")
    tex_dst_dir = os.path.join(OUT_DIR, "textures")
    for key in ("basecolor", "orm", "normal"):
        src_png = os.path.join(tex_src_dir, f"mg42_{key}.png")
        dst_png = os.path.join(tex_dst_dir, f"mg42_tp_{key}.png")
        _downsample_image_file(src_png, dst_png, args.tex)

    for m in low.data.materials:
        bsdf = m.node_tree.nodes.get("Principled BSDF")
        if bsdf and "Emission Strength" in bsdf.inputs:
            bsdf.inputs["Emission Strength"].default_value = 0.0
        for nd in list(m.node_tree.nodes):
            if nd.type != "TEX_IMAGE" or nd.image is None:
                continue
            nm = nd.image.name.lower()
            if "emission" in nm:
                m.node_tree.nodes.remove(nd)
                continue
            # "normal" also contains "orm". Match the channel suffix exactly.
            key = nm.rsplit("_", 1)[-1].split(".")[0]
            if key not in ("basecolor", "orm", "normal"):
                raise ValueError(f"Unexpected MG42 texture: {nm}")
            dst_png = os.path.join(tex_dst_dir, f"mg42_tp_{key}.png")
            new_img = bpy.data.images.load(dst_png, check_existing=True)
            if key != "basecolor":
                new_img.colorspace_settings.name = "Non-Color"
            nd.image = new_img

    out_path = os.path.join(OUT_DIR, "mg42.gltf")
    bakeutil.export_gltf(low, out_path)
    xs = [v.co.x for v in low.data.vertices]
    zs = [v.co.z for v in low.data.vertices]
    print(f"mg42: reduced {n_in} -> {tri(low)} tris, X=[{min(xs):.3f}, {max(xs):.3f}], Z=[{min(zs):.3f}, {max(zs):.3f}] -> {out_path}")
    return out_path


# ------------------------------------------------------------------ shared helpers for PBR props
def make_props_materials():
    return {
        "olive": hs.material("mg_olive", (0.145, 0.165, 0.105), 0.54, 0.25),
        "olive_dark": hs.material("mg_olive_dark", (0.092, 0.106, 0.068), 0.58, 0.30),
        "steel": hs.material("mg_steel", (0.140, 0.145, 0.155), 0.42, 0.85),
        "steel_dark": hs.material("mg_steel_dark", (0.055, 0.058, 0.064), 0.48, 0.78),
        "steel_bright": hs.material("mg_steel_bright", (0.44, 0.45, 0.48), 0.26, 0.94),
        "stencil": hs.material("mg_stencil", (0.84, 0.66, 0.14), 0.62, 0.0),
        "brass": hs.material("mg_brass", (0.82, 0.60, 0.22), 0.24, 0.96),
        "copper": hs.material("mg_copper", (0.74, 0.38, 0.18), 0.28, 0.94),
    }


def add_cartridge(name, loc, rot_euler, mats):
    """One 7.62x51mm belted round (axis along -Y before rot_euler, 71 mm long)."""
    m = (Matrix.Translation(loc)
         @ Matrix.Rotation(rot_euler[2], 4, "Z")
         @ Matrix.Rotation(rot_euler[1], 4, "Y")
         @ Matrix.Rotation(rot_euler[0], 4, "X"))
    # Brass case (48 mm, centered at y = +0.008)
    c = bake_loc(hs.cyl_y(name + "_case", 0.0058, 0.048, (0, 0.008, 0), verts=10))
    c.data.transform(m)
    hs.finish(c, mats["brass"], bevel=0.0, angle=35.0, smooth=True)
    # Spitzer copper bullet (23 mm, tip pointing -Y)
    p = bake_loc(hs.cyl_y(name + "_tip", 0.0042, 0.023, (0, -0.026, 0), verts=10))
    for v in p.data.vertices:
        if v.co.y < -0.032:
            v.co.x *= 0.22
            v.co.z *= 0.22
    p.data.transform(m)
    hs.finish(p, mats["copper"], bevel=0.0, angle=35.0, smooth=True)
    # Dark steel belt link clip around waist
    lk = bake_loc(hs.box(name + "_link", (0.014, 0.014, 0.014), (0, 0.006, 0)))
    lk.data.transform(m)
    hs.finish(lk, mats["steel_dark"], bevel=0.0004, angle=35.0, smooth=False)
    return [c, p, lk]


def build_patronenkasten(prefix, center, yaw_rad, mats, lid_open=False, draped_belt=True):
    """Wehrmacht/NATO Patronenkasten steel 7.62mm ammo crate (~35 x 10.5 x 17.5 cm)."""
    L, W, H = 0.35, 0.105, 0.175
    xf = Matrix.Translation(center) @ Matrix.Rotation(yaw_rad, 4, "Z")
    obs = []

    def emit(ob, mat, bevel=0.0012, smooth=False):
        bake_loc(ob)
        ob.data.transform(xf)
        hs.finish(ob, mat, bevel=bevel, angle=35.0, smooth=smooth)
        obs.append(ob)
        return ob

    if lid_open:
        t = 0.008
        emit(hs.box(f"{prefix}_bot", (L, W, t), (0, 0, t * 0.5)), mats["olive"])
        emit(hs.box(f"{prefix}_w_l", (L, t, H), (0, (W - t) * 0.5, H * 0.5)), mats["olive"])
        emit(hs.box(f"{prefix}_w_r", (L, t, H), (0, -(W - t) * 0.5, H * 0.5)), mats["olive"])
        emit(hs.box(f"{prefix}_w_f", (t, W - 2 * t, H), ((L - t) * 0.5, 0, H * 0.5)), mats["olive"])
        emit(hs.box(f"{prefix}_w_b", (t, W - 2 * t, H), (-(L - t) * 0.5, 0, H * 0.5)), mats["olive"])
        # Open steel lid swung 115 deg backward onto outer side (+Y)
        lid = bake_loc(hs.box(f"{prefix}_lid", (L + 0.006, W + 0.006, 0.014), (0, -W * 0.5, 0.007)))
        lid_pivot = Matrix.Translation((0, W * 0.5, H)) @ Matrix.Rotation(math.radians(115.0), 4, "X")
        lid.data.transform(lid_pivot)
        emit(lid, mats["olive_dark"], bevel=0.001)
        # Rows of gleaming brass 7.62mm cartridges nested visibly inside the open crate
        for i in range(13):
            cx = -L * 0.38 + i * 0.022
            for row_z in (H - 0.032, H - 0.016):
                obs.extend(add_cartridge(
                    f"{prefix}_in_{i}_{int(row_z*1000)}",
                    xf @ Vector((cx, 0.0, row_z)),
                    (0.0, 0.0, yaw_rad),
                    mats,
                ))
    else:
        emit(hs.box(f"{prefix}_body", (L, W, H - 0.012), (0, 0, (H - 0.012) * 0.5)), mats["olive"])
        emit(hs.box(f"{prefix}_lid", (L + 0.008, W + 0.008, 0.018), (0, 0, H - 0.006)), mats["olive_dark"])

    # Stamped horizontal stiffening ribs + yellow military stencil markings
    for sy in (-1.0, 1.0):
        for rz in (0.042, 0.088, 0.132):
            emit(hs.box(f"{prefix}_rib_{int(sy)}_{int(rz*1000)}", (L - 0.045, 0.005, 0.011),
                        (0, sy * (W * 0.5 + 0.002), rz)), mats["olive_dark"], bevel=0.0008)
        emit(hs.box(f"{prefix}_band_{int(sy)}", (0.11, 0.0025, 0.022),
                    (0.045, sy * (W * 0.5 + 0.0045), 0.110)), mats["stencil"], bevel=0.0)
        emit(hs.box(f"{prefix}_band2_{int(sy)}", (0.065, 0.0025, 0.009),
                    (0.045, sy * (W * 0.5 + 0.0045), 0.072)), mats["stencil"], bevel=0.0)

    # Reinforced steel end clasps & end U-handles
    for sx in (-1.0, 1.0):
        emit(hs.box(f"{prefix}_latch_{int(sx)}", (0.012, 0.032, 0.046),
                    (sx * (L * 0.5 + 0.005), 0, H - 0.030)), mats["steel_dark"], bevel=0.0008)
        hx = sx * (L * 0.5 + 0.014)
        emit(hs.cyl_between(f"{prefix}_eh_{int(sx)}", (hx, -0.028, 0.105), (hx, 0.028, 0.105), 0.0055, verts=8),
             mats["steel"], bevel=0.0, smooth=True)
        for hy in (-0.028, 0.028):
            emit(hs.cyl_between(f"{prefix}_ehp_{int(sx)}_{int(hy*1000)}", (sx * L * 0.5, hy, 0.105), (hx, hy, 0.105), 0.0045, verts=8),
                 mats["steel_dark"], bevel=0.0, smooth=True)

    # Top steel carry handle arch (closed box)
    if not lid_open:
        emit(hs.cyl_between(f"{prefix}_th_top", (-0.080, 0, H + 0.038), (0.080, 0, H + 0.038), 0.0065, verts=10),
             mats["steel"], bevel=0.0, smooth=True)
        for hx in (-0.080, 0.080):
            emit(hs.cyl_between(f"{prefix}_th_leg_{int(hx*1000)}", (hx, 0, H + 0.003), (hx, 0, H + 0.038), 0.0055, verts=8),
                 mats["steel_dark"], bevel=0.0, smooth=True)

    # Snug draped 7.62x51mm brass belt hanging vertically over the crate's mid-rear section!
    # Rounds sit perpendicular to the drape curve (axis along +X) so they form a tight golden bandoleer strip.
    if draped_belt:
        drape_yz = [
            (-0.062, 0.082), (-0.062, 0.098), (-0.062, 0.114), (-0.062, 0.130),
            (-0.062, 0.146), (-0.060, 0.162), (-0.052, 0.178), (-0.034, 0.186),
            (-0.012, 0.188), (0.012, 0.188), (0.034, 0.186), (0.052, 0.178),
            (0.060, 0.162), (0.062, 0.146), (0.062, 0.130), (0.062, 0.114),
        ]
        bx = -0.055
        prev = None
        for i, (by, bz) in enumerate(drape_yz):
            p_local = Vector((bx, by, bz))
            p_world = xf @ p_local
            obs.extend(add_cartridge(f"{prefix}_belt_{i}", p_world, (0.0, 0.0, yaw_rad + math.pi * 0.5), mats))
            if prev is not None:
                emit(hs.cyl_between(f"{prefix}_strap_{i}", prev, p_local, 0.0024, verts=6),
                     mats["steel_dark"], bevel=0.0, smooth=False)
            prev = p_local

    return obs


# ------------------------------------------------------------------ 2. Carried ammo box (Loader)
def build_ammo_box():
    reset_scene()
    mats = make_props_materials()
    obs = build_patronenkasten("carry_ammo", Vector((0.125, 0.025, -0.095)), 0.0, mats, lid_open=False, draped_belt=True)
    for ob in obs:
        apply_mods(ob)
        ob.modifiers.new("tri", "TRIANGULATE")
        apply_mods(ob)
    joined = join_obs(obs, "mg42_ammo_box")
    out_path = os.path.join(OUT_DIR, "mg42_ammo_box.gltf")
    bakeutil.export_gltf(joined, out_path)
    print(f"mg42_ammo_box: {tri(joined)} tris -> {out_path}")
    return out_path


# ------------------------------------------------------------------ 3. Deployed kneeling tripod + open ammo crate
def build_tripod():
    reset_scene()
    mats = make_props_materials()
    obs = []

    def emit(ob, mat, bevel=0.001, smooth=True):
        bake_loc(ob)
        hs.finish(ob, mat, bevel=bevel, angle=35.0, smooth=smooth)
        obs.append(ob)
        return ob

    # Ground at z = 0.0, firing forward = -Y (Godot +Z), Gunner's left = +X (Godot +X).
    hub_z = 0.72
    top_z = 1.00

    # Central heavy steel hub collar & elevation housing
    emit(hs.cyl_z("hub_body", 0.044, 0.115, (0, 0, hub_z), verts=16), mats["steel_dark"], bevel=0.0)
    emit(hs.cyl_z("hub_flange_hi", 0.058, 0.020, (0, 0, hub_z + 0.050), verts=16), mats["olive_dark"], bevel=0.0)
    emit(hs.cyl_z("hub_flange_lo", 0.058, 0.020, (0, 0, hub_z - 0.050), verts=16), mats["olive_dark"], bevel=0.0)
    # Telescoping center column & elevation locking handle
    emit(hs.cyl_z("post_outer", 0.026, 0.24, (0, 0, hub_z + 0.14), verts=14), mats["steel"], bevel=0.0)
    emit(hs.cyl_z("post_inner", 0.018, 0.14, (0, 0, top_z - 0.05), verts=12), mats["steel_bright"], bevel=0.0)
    emit(hs.cyl_between("lock_lever", (0.026, 0.0, hub_z + 0.045), (0.108, 0.028, hub_z + 0.068), 0.007, verts=8),
         mats["steel_dark"], bevel=0.0)
    # Traversing pintle U-cradle at top_z
    emit(hs.box("cradle_base", (0.068, 0.105, 0.020), (0, 0, top_z)), mats["steel_dark"], bevel=0.001, smooth=False)
    for sx in (-1.0, 1.0):
        emit(hs.box(f"cradle_arm_{int(sx)}", (0.012, 0.090, 0.060), (sx * 0.032, 0, top_z + 0.032)),
             mats["steel"], bevel=0.001, smooth=False)
    # Rear traversing arc bar
    emit(hs.box("traverse_bar", (0.28, 0.018, 0.016), (0, 0.16, hub_z - 0.08)), mats["steel"], bevel=0.001, smooth=False)

    # Three heavy splayed folding steel legs + cross-struts + spade feet resting flush on z = 0
    legs = [
        ("front", Vector((0.0, -0.048, hub_z - 0.02)), Vector((0.0, -0.58, 0.016))),
        ("rear_l", Vector((0.042, 0.032, hub_z - 0.02)), Vector((0.46, 0.44, 0.016))),
        ("rear_r", Vector((-0.042, 0.032, hub_z - 0.02)), Vector((-0.46, 0.44, 0.016))),
    ]
    for lname, p0, p1 in legs:
        mid = p0.lerp(p1, 0.56)
        emit(hs.cyl_between(f"leg_hi_{lname}", p0, mid, 0.020, verts=12), mats["olive_dark"], bevel=0.0)
        emit(hs.cyl_between(f"leg_lo_{lname}", mid, p1, 0.014, verts=10), mats["steel"], bevel=0.0)
        emit(hs.cyl_between(f"leg_cl_{lname}", p0.lerp(p1, 0.52), p0.lerp(p1, 0.60), 0.025, verts=12),
             mats["steel_dark"], bevel=0.0)
        emit(hs.box(f"leg_knuckle_{lname}", (0.038, 0.038, 0.044), p0), mats["steel_dark"], bevel=0.001, smooth=False)
        emit(hs.cyl_between(f"strut_{lname}", Vector((0.0, 0.0, 0.34)), mid, 0.009, verts=8), mats["steel_dark"], bevel=0.0)
        emit(hs.box(f"foot_{lname}", (0.078, 0.090, 0.018), (p1.x, p1.y, 0.009)),
             mats["steel_dark"], bevel=0.001, smooth=False)
        emit(hs.box(f"spade_{lname}", (0.070, 0.012, 0.034), (p1.x, p1.y, 0.018)),
             mats["steel"], bevel=0.0008, smooth=False)

    # Lower central strut collar + center stabilizer stem
    emit(hs.cyl_z("lower_collar", 0.032, 0.058, (0, 0, 0.34), verts=12), mats["steel_dark"], bevel=0.0)
    emit(hs.cyl_z("lower_stem", 0.018, 0.38, (0, 0, 0.53), verts=10), mats["steel"], bevel=0.0)

    # Open Patronenkasten ammo crate planted flat on the ground on the Gunner's LEFT (+X) side
    obs.extend(build_patronenkasten("open_ammo", Vector((0.36, 0.08, 0.0)), math.radians(18.0), mats,
                                    lid_open=True, draped_belt=False))

    for ob in obs:
        apply_mods(ob)
        ob.modifiers.new("tri", "TRIANGULATE")
        apply_mods(ob)
    joined = join_obs(obs, "mg42_tripod")
    out_path = os.path.join(OUT_DIR, "mg42_tripod.gltf")
    bakeutil.export_gltf(joined, out_path)
    print(f"mg42_tripod: {tri(joined)} tris -> {out_path}")
    return out_path


# ------------------------------------------------------------------ 4. Preview render
def render_preview(mg_path, box_path, tripod_path, preview_path):
    reset_scene()
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = args.samples
    scene.cycles.use_denoising = True
    scene.render.resolution_x = 1280
    scene.render.resolution_y = 640
    scene.render.image_settings.file_format = "PNG"
    scene.world = bpy.data.worlds.new("w")
    scene.world.use_nodes = True
    bg = scene.world.node_tree.nodes["Background"]
    bg.inputs[0].default_value = (0.14, 0.15, 0.17, 1.0)
    bg.inputs[1].default_value = 0.7

    def load_at(path, offset, rot=(0, 0, 0)):
        before = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=path)
        new_obs = [o for o in bpy.data.objects if o not in before and o.type == "MESH"]
        for o in new_obs:
            o.location = Vector(offset)
            o.rotation_euler = rot
        return new_obs

    # Left: carried bare MG42; Center: deployed tripod + mounted MG42 + open ammo box; Right: carried ammo crate
    load_at(mg_path, (-1.15, 0.0, 0.62), (0, 0, math.radians(-12)))
    load_at(tripod_path, (0.05, 0.0, 0.0), (0, 0, math.radians(-24)))
    load_at(mg_path, (0.15, 0.22, 1.01), (0, 0, math.radians(-114)))
    load_at(box_path, (0.98, 0.0, 0.52), (0, 0, math.radians(22)))

    bpy.ops.mesh.primitive_plane_add(size=8.0, location=(0, 0, 0))
    fl = bpy.context.active_object
    fl.data.materials.append(hs.material("floor", (0.12, 0.125, 0.135), 0.85, 0.0))

    for nm, loc, energy, size in (
        ("key", (2.8, -3.2, 3.0), 320, 2.0),
        ("fill", (-3.0, -2.2, 1.8), 120, 2.4),
        ("rim", (0.2, 3.2, 2.4), 160, 1.6),
    ):
        ld = bpy.data.lights.new(nm, "AREA")
        ld.energy = energy
        ld.size = size
        lo = bpy.data.objects.new(nm, ld)
        bpy.context.collection.objects.link(lo)
        lo.location = loc
        lo.rotation_euler = (Vector((0, 0, 0.58)) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()

    cd = bpy.data.cameras.new("cam")
    cd.lens = 38
    co = bpy.data.objects.new("cam", cd)
    bpy.context.collection.objects.link(co)
    co.location = (0.0, -3.35, 1.32)
    co.rotation_euler = (Vector((0.0, 0.0, 0.58)) - co.location).to_track_quat("-Z", "Y").to_euler()
    scene.camera = co

    os.makedirs(os.path.dirname(os.path.abspath(preview_path)), exist_ok=True)
    scene.render.filepath = preview_path
    bpy.ops.render.render(write_still=True)
    print(f"preview -> {preview_path}")


if __name__ == "__main__":
    p_mg = build_enemy_mg42()
    p_box = build_ammo_box()
    p_tri = build_tripod()
    if args.preview:
        prev = os.path.join(ROOT, args.preview) if not os.path.isabs(args.preview) else args.preview
        render_preview(p_mg, p_box, p_tri, prev)
