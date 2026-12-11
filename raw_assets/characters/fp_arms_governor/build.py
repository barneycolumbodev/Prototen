"""First-person arms holding the Governor (a Henry Big Boy X Model, raw_assets/weapons/governor):
right hand round the stock's wrist with the middle, ring and little fingers through the big loop of
the lever and the index finger in the bow on the trigger, thumb over the top of the wrist; left hand
round the synthetic fore-end, palm and thumb on the left, fingers under it and up its right side.

Two nodes: `fp_arms_governor` (the right arm) and `support_arm` (the left hand and arm), baked
together and split after. While the lever is thrown the game bends the right hand's fingers about the
lever pivot (suit_paint.gdshader bend_*, WeaponData.lever_hand_follow): the fingers sit below the
wrist's top line (z < -0.015) and forward of x -0.085 so they follow it, the thumb and the forearm
stay.

Positions come from the traced photo (raw_assets/weapons/governor/outline.json, 1.0445 px/mm,
x = (px - 389) / 1.0445 mm, z = (59 - row) / 1.0445 mm).

Same prosthetic hands as the other gun arms (raw_assets/_lib/prosthetic.py); HIGH is baked onto LOW.
Axes (same as the gun): +X = muzzle, +Z = up, -Y = the gun's RIGHT side.

Run:
  tools/blender.sh raw_assets/characters/fp_arms_governor/build.py \
      --out assets/characters/fp_arms_governor/fp_arms_governor.gltf --tex 2048 --preview docs/previews/fp_arms_governor.png
  Pose check only (no bake, fast): --pose /tmp/pose.png
"""
import argparse
import math
import os
import sys

import bpy  # first: the PyPI bpy module provides bmesh/mathutils
import bmesh
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "_lib"))
import bakeutil  # noqa: E402

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
ap = argparse.ArgumentParser()
ap.add_argument("--out", default="")
ap.add_argument("--tex", type=int, default=2048)
ap.add_argument("--preview", default="", help="first-person view of the hold")
ap.add_argument("--pose", default="", help="fast unbaked pose check (writes <stem>_fp/_side/_left/_under)")
ap.add_argument("--samples", type=int, default=96)
ap.add_argument("--res", default="1600x900")
ap.add_argument("--gun", default="assets/weapons/governor/governor.gltf")
args = ap.parse_args(argv)

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
col = scene.collection
V = Vector

HIGH = {"name": "high", "mb_res": 0.0008, "lines": True, "seg": 3, "cyl": 48}
LOW = {"name": "low", "mb_res": 0.0032, "lines": False, "seg": 1, "cyl": 20}
D = HIGH
PARTS = []


class Grip:
    """A grip as an elliptical cylinder: `top` centre, `axis` down the grip,
    `fwd` toward the front strap, `right` toward the gun's right side."""

    def __init__(self, top, axis, half_depth, half_width, right=V((0.0, -1.0, 0.0))):
        self.top = V(top)
        self.axis = V(axis).normalized()
        self.right = right
        self.fwd = V((-self.axis.z, 0.0, self.axis.x))
        self.hd, self.hw = half_depth, half_width

    def at(self, h, theta_deg, extra):
        """Point at height h down the grip, angle theta (0 = front, +90 = right,
        180 = back, -90 = left), `extra` metres off the surface."""
        t = math.radians(theta_deg)
        return (self.top + self.axis * h + self.fwd * ((self.hd + extra) * math.cos(t))
                + self.right * ((self.hw + extra) * math.sin(t)))

    def out(self, theta_deg):
        t = math.radians(theta_deg)
        return (self.fwd * math.cos(t) + self.right * math.sin(t)).normalized()


def P(px, py):
    """Photo pixel of the traced Henry -> (x, z) metres (raw_assets/weapons/governor/build.py P)."""
    return ((px - 389.0) / 1.0445 / 1000.0, (59.0 - py) / 1.0445 / 1000.0)


# The wrist with the lever's loop bar under it, as one grip: its top at the tang (px 364, the middle
# of rows 66-105), running back and down along the wrist; `fwd` points down through the loop.
_wx, _wz = P(364.0, 85.5)
WRIST = Grip((_wx, 0.0, _wz), (-0.914, 0.0, -0.405), 0.0235, 0.0160)
# The fore-end below the barrel, horizontal (axis +X, `fwd` up): rows 55-95 at px 560-660, 34 mm wide.
FORE = Grip((P(551.0, 0)[0], 0.0, -0.0155), (1.0, 0.0, 0.0), 0.0195, 0.0170)
SUPPORT_X = 0.08          # fallback split: parts whose centre lies forward of this are the support arm


# ---------------------------------------------------------------- builders (as fp_arms, grip-relative)
def link(ob):
    col.objects.link(ob)
    return ob


def wrap_fingers(prefix, g, spec, extra_base=0.0):
    """Fingers wrapped around grip g: spec = {name: (h, radii, thetas)}."""
    for name, (h, radii, thetas) in spec.items():
        joints = [g.at(h, t, extra_base + radii[0]) for t in thetas]
        finger(f"{prefix}_{name}", joints, radii)


import prosthetic  # noqa: E402

_hands = prosthetic.GunArms(globals())
finger, metaball, capsule, palm_shell, arm = _hands.finger, _hands.metaball, _hands.capsule, _hands.palm_shell, _hands.arm


# ---------------------------------------------------------------- the pose
def build_hands():
    # ---- Firing (right) hand round the wrist: palm on the upper right, the three lower fingers down
    # through the loop and round the bar and the wrist's belly to the left side, thumb over the top.
    g = WRIST
    wrap_fingers("R", g, {
        "middle": (0.012, (0.0094, 0.0089, 0.0082), (122, 52, -20, -66)),
        "ring": (0.032, (0.0090, 0.0085, 0.0078), (120, 52, -18, -62)),
        "pinky": (0.051, (0.0080, 0.0075, 0.0069), (116, 54, -12, -54)),
    })
    r_thumb = [g.at(0.050, 150, 0.012), g.at(0.034, 176, 0.0112), g.at(0.018, -158, 0.0102),
               g.at(0.005, -136, 0.0096)]
    finger("R_thumb", r_thumb, (0.0115, 0.0102, 0.0094))
    palm_shell("R_palm", g, -0.006, 0.068, 112, 170, 0.018, 0.016)
    thenar = metaball("R_thenar")
    capsule(thenar, g.at(0.058, 158, 0.020), r_thumb[0], 0.0125)
    arm("R", V((-0.118, -0.034, -0.076)), V((-0.42, -0.20, -0.25)), g.at(0.060, 140, 0.02))
    # Index finger: from the knuckle on the right of the wrist, forward along the receiver's lower edge
    # into the bow, the pad on the trigger blade (px 392-398, rows 108-122).
    tx, tz = P(397.0, 116.0)
    kn = g.at(-0.004, 108, 0.0095)
    idx = [kn, V((kn.x + 0.020, -0.0225, P(0, 104.0)[1])), V((tx - 0.004, -0.0120, tz + 0.002)),
           V((tx + 0.0015, -0.0015, tz - 0.003))]
    finger("R_index", idx, (0.0088, 0.0082, 0.0076))

    # ---- Support (left) hand round the fore-end: palm and thumb on the left, fingers under and up the
    # right side.
    f = FORE
    wrap_fingers("L", f, {
        "pinky": (0.012, (0.0080, 0.0075, 0.0069), (-128, -174, 146, 104)),
        "ring": (0.031, (0.0090, 0.0085, 0.0078), (-130, -176, 142, 98)),
        "middle": (0.050, (0.0094, 0.0089, 0.0082), (-132, -178, 140, 94)),
        "index": (0.069, (0.0090, 0.0085, 0.0078), (-130, -176, 142, 100)),
    })
    l_thumb = [f.at(0.020, -112, 0.012), f.at(0.046, -80, 0.0104), f.at(0.068, -64, 0.0096),
               f.at(0.088, -56, 0.0092)]
    finger("L_thumb", l_thumb, (0.0118, 0.0104, 0.0094))
    palm_shell("L_palm", f, -0.002, 0.082, -96, -150, 0.017, 0.016)
    thenar = metaball("L_thenar")
    capsule(thenar, f.at(0.016, -130, 0.022), l_thumb[0], 0.0125)
    arm("L", V((f.top.x - 0.026, 0.046, -0.058)), V((-0.06, 0.22, -0.29)), f.at(0.010, -140, 0.02))


def build(detail):
    global D
    D = detail
    PARTS.clear()
    build_hands()
    bpy.ops.object.select_all(action="DESELECT")
    for ob in PARTS:
        ob.select_set(True)
    bpy.context.view_layer.objects.active = PARTS[0]
    bpy.ops.object.convert(target="MESH")
    meshes = [ob for ob in bpy.context.selected_objects if ob.type == "MESH" and len(ob.data.polygons) > 0]
    for ob in list(bpy.context.selected_objects):
        if ob not in meshes:
            bpy.data.objects.remove(ob)
    # Tag every piece: 1 = the support (left) arm, 0 = the firing arm.
    for ob in meshes:
        bpy.context.view_layer.objects.active = ob
        ob.select_set(True)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    for ob in meshes:
        c = sum((ob.matrix_world @ v.co for v in ob.data.vertices), V()) / len(ob.data.vertices)
        side = ob.name[:2]
        sup = side == "L_" or (side != "R_" and c.x > SUPPORT_X)
        attr = ob.data.attributes.new("part_id", "INT", "FACE")
        attr.data.foreach_set("value", [1 if sup else 0] * len(ob.data.polygons))
    bpy.ops.object.select_all(action="DESELECT")
    for ob in meshes:
        ob.select_set(True)
    bpy.context.view_layer.objects.active = meshes[0]
    bpy.ops.object.join()
    joined = bpy.context.active_object
    joined.name = "fp_arms_governor" if detail is LOW else "fp_arms_governor_high"
    joined.data.shade_smooth()
    return joined


# ---------------------------------------------------------------- rendering
def setup_render(samples, res):
    w, h = (int(x) for x in res.split("x"))
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = samples
    scene.cycles.use_denoising = True
    scene.render.resolution_x, scene.render.resolution_y = w, h
    scene.view_settings.view_transform = "AgX"
    scene.view_settings.look = "AgX - Medium High Contrast"
    world = bpy.data.worlds.new("studio")
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.03, 0.032, 0.036, 1)
    scene.world = world

    def area(name, loc, energy, size, color=(1, 1, 1), aim=(0.0, 0, -0.06)):
        ld = bpy.data.lights.new(name, "AREA")
        ld.energy, ld.size, ld.color = energy, size, color
        ob = link(bpy.data.objects.new(name, ld))
        ob.location = loc
        ob.rotation_euler = (V(aim) - V(loc)).to_track_quat("-Z", "Y").to_euler()

    area("key", (-0.30, -0.55, 0.7), 25, 0.9)
    area("fill", (-0.5, 0.6, 0.2), 8, 1.0, (0.75, 0.85, 1.0))
    area("rim", (0.6, 0.3, 0.45), 14, 0.6, (1.0, 0.82, 0.62))
    area("under", (0.1, -0.2, -0.5), 3, 0.8, (0.9, 0.9, 1.0))
    cam_data = bpy.data.cameras.new("cam")
    cam = link(bpy.data.objects.new("cam", cam_data))
    scene.camera = cam
    return cam


def shoot(cam, path, loc, target, fov_deg=None, lens=None):
    data = cam.data
    if fov_deg:
        data.sensor_fit = "VERTICAL"
        data.angle = math.radians(fov_deg)
    if lens:
        data.sensor_fit = "AUTO"
        data.lens = lens
    cam.location = loc
    cam.rotation_euler = (V(target) - V(loc)).to_track_quat("-Z", "Y").to_euler()
    data.clip_start = 0.01
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    print(f"fp_arms_governor: rendered {path}")


# The in-game hip hold (data/player/viewmodel_governor.tres), in Blender axes (glTF z = -Blender y).
FP_CAM = ((-0.50, 0.15, 0.14), (0.85, 0.05, 0.03))
SIDE_CAM = ((0.02, -0.75, -0.05), (0.02, 0.0, -0.05))
LEFT_CAM = ((0.05, 0.9, -0.02), (0.05, 0.0, -0.07))
UNDER_CAM = ((-0.05, -0.40, -0.30), (-0.02, 0.0, -0.05))


def split_support(low):
    """Moves the support arm's faces (part_id 1) into their own object, `support_arm`."""
    sup = low.copy()
    sup.data = low.data.copy()
    sup.name = sup.data.name = "support_arm"
    col.objects.link(sup)
    for ob, keep in ((low, 0), (sup, 1)):
        bm = bmesh.new()
        bm.from_mesh(ob.data)
        layer = bm.faces.layers.int.get("part_id")
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if f[layer] != keep], context="FACES")
        bm.to_mesh(ob.data)
        bm.free()
        ob.data.attributes.remove(ob.data.attributes["part_id"])
        print(f"fp_arms_governor: {ob.name}: {bakeutil.tri_count(ob)} tris")
    return sup


def export_both(low, sup, path):
    bpy.ops.object.select_all(action="DESELECT")
    low.select_set(True)
    sup.select_set(True)
    bpy.context.view_layer.objects.active = low
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLTF_SEPARATE", export_texture_dir="textures",
                              use_selection=True, export_apply=True, export_tangents=True,
                              export_image_format="AUTO", export_attributes=False)


def import_gun():
    group = bpy.data.node_groups.get("glTF Material Output")
    if group is not None:
        bpy.data.node_groups.remove(group)
    bpy.ops.import_scene.gltf(filepath=args.gun)


if args.pose:
    build(HIGH)
    import_gun()
    cam = setup_render(16, "960x540")
    stem = args.pose.rsplit(".", 1)[0]
    shoot(cam, stem + "_fp.png", FP_CAM[0], FP_CAM[1], fov_deg=60)
    shoot(cam, stem + "_side.png", SIDE_CAM[0], SIDE_CAM[1], lens=40)
    shoot(cam, stem + "_left.png", LEFT_CAM[0], LEFT_CAM[1], lens=40)
    shoot(cam, stem + "_under.png", UNDER_CAM[0], UNDER_CAM[1], lens=40)
elif args.out:
    high = build(HIGH)
    low = build(LOW)
    print(f"fp_arms_governor: high {bakeutil.tri_count(high)} tris, low {bakeutil.tri_count(low)} tris")
    bakeutil.unwrap(low, boost=prosthetic.UV_BOOST)
    tex_dir = os.path.join(os.path.dirname(os.path.abspath(args.out)), "textures")
    tex = bakeutil.bake_textures(high, low, _hands.materials, args.tex, tex_dir, "fp_arms_governor", cage=0.0015, ray=0.005,
                                 log=print)
    bpy.data.objects.remove(high)
    bakeutil.apply_baked_material(low, tex, "fp_arms_governor", emission_strength=1.5)
    support = split_support(low)
    export_both(low, support, args.out)
    print(f"fp_arms_governor: exported {args.out} ({bakeutil.tri_count(low)} tris)")
    if args.preview:
        import_gun()
        cam = setup_render(args.samples, args.res)
        shoot(cam, args.preview, FP_CAM[0], FP_CAM[1], fov_deg=60)
