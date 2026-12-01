"""First-person arms holding the Steyr AUG: right hand through the trigger
guard on the pistol grip, index finger on the big trigger, thumb along the
left of the grip under the stock; left hand round the folding vertical
foregrip under the barrel. Derived from raw_assets/characters/fp_arms_aug/
build.py: the AUG's pistol grip lies on the same Pistol 57 grip line but is
slimmer front to back (39 mm against 51), its trigger sits 10 mm further
back, and its foregrip is 74 mm closer to the body than the MP5's
(raw_assets/weapons/aug/build.py).

Same prosthetic hands (raw_assets/_lib/prosthetic.py, 2026-11-25) as
raw_assets/characters/fp_arms/build.py; HIGH is baked onto LOW. The difference is
that every hand is posed around a `Grip` frame, so one hand builder works on any
grip: the pistol grip uses the Pistol 57 grip frame, the foregrip is a
near-vertical cylinder.

Axes (same as the gun): +X = muzzle, +Z = up, -Y = the gun's RIGHT side.

Run:
  tools/blender.sh raw_assets/characters/fp_arms_aug/build.py \
      --out assets/characters/fp_arms_aug/fp_arms_aug.gltf --tex 2048 --preview docs/previews/fp_arms_aug.png
  Pose check only (no bake, fast): --pose /tmp/pose.png
"""
import argparse
import math
import os
import sys

import bpy  # first: the PyPI bpy module provides bmesh/mathutils
from mathutils import Vector

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "_lib"))
import bakeutil  # noqa: E402

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
ap = argparse.ArgumentParser()
ap.add_argument("--out", default="")
ap.add_argument("--tags", default="", help="write the LOW mesh's support-arm vertex tags (tools/split_support_arm.py)")
ap.add_argument("--tex", type=int, default=2048)
ap.add_argument("--preview", default="", help="first-person view of the hold")
ap.add_argument("--pose", default="", help="fast unbaked pose check (writes <stem>_fp/_side/_left/_under)")
ap.add_argument("--samples", type=int, default=96)
ap.add_argument("--res", default="1600x900")
ap.add_argument("--gun", default="assets/weapons/aug/aug.gltf")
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


# The AUG's pistol grip on the Pistol 57 grip line: 39 mm deep, 29 mm wide.
PISTOL_GRIP = Grip((-0.054, 0.0, -0.050), (-0.029, 0.0, -0.080), 0.0200, 0.0148)
# Folding vertical foregrip: 37 x 30 mm, from the hinge at z -0.034 down to -0.135, a slight forward rake.
FORE_GRIP = Grip((0.1300, 0.0, -0.046), (0.0010, 0.0, -0.094), 0.0186, 0.0152)
HOUSING_DROP = 0.004


# ---------------------------------------------------------------- builders (as fp_arms, grip-relative)
def link(ob):
    col.objects.link(ob)
    return ob


def wrap_fingers(prefix, g, spec, extra_base=0.0):
    """Fingers wrapped around grip g: spec = {name: (h, radii, thetas)}."""
    for name, (h, radii, thetas) in spec.items():
        joints = [g.at(h, t, extra_base + radii[0]) for t in thetas]
        finger(f"{prefix}_{name}", joints, radii)


# ---------------------------------------------------------------- prosthetic hands (owner, 2026-11-25)
# The hands are raw_assets/_lib/prosthetic.py's, built on the pose below (the joint chains and palm sheets
# the metaball gloves had).
import prosthetic  # noqa: E402

_hands = prosthetic.GunArms(globals())
finger, metaball, capsule, palm_shell, arm = _hands.finger, _hands.metaball, _hands.capsule, _hands.palm_shell, _hands.arm


# ---------------------------------------------------------------- the pose
def build_hands():
    # ---- Firing (right) hand on the pistol grip: the Pistol 57 hold, thumb down the grip's left side
    # (the receiver sits where the pistol's thumb rested along the frame).
    g = PISTOL_GRIP
    wrap_fingers("R", g, {
        "middle": (0.031, (0.0094, 0.0089, 0.0082), (114, 40, -36, -82)),
        "ring": (0.050, (0.0090, 0.0085, 0.0078), (112, 40, -34, -78)),
        "pinky": (0.068, (0.0080, 0.0075, 0.0069), (108, 42, -28, -68)),
    })
    dz = V((0, 0, -HOUSING_DROP))
    # The AUG trigger blade's front face is at x -0.003, 40 to 60 mm under the bore.
    idx = [V((-0.052, -0.0250, -0.044)) + dz, V((-0.022, -0.0225, -0.046)) + dz, V((-0.007, -0.0125, -0.048)) + dz,
           V((-0.0015, -0.0010, -0.050)) + dz]
    idx_r = (0.0088, 0.0082, 0.0076)
    finger("R_index", idx, idx_r)
    # Thumb along the left of the grip top, just under the stock's rounded bottom edge.
    r_thumb = [g.at(0.016, 172, 0.012), g.at(0.005, -140, 0.0112), V((-0.060, 0.0262, -0.0470)) + dz,
               V((-0.036, 0.0262, -0.0490)) + dz]
    r_thumb_r = (0.0115, 0.0102, 0.0094)
    finger("R_thumb", r_thumb, r_thumb_r)
    palm_shell("R_palm", g, -0.004, 0.084, 104, 192, 0.018, 0.016)
    arm("R", V((-0.127, -0.033, -0.097)), V((-0.42, -0.21, -0.27)), g.at(0.05, 160, 0.02))

    # ---- Support (left) hand around the foregrip: the firing hand mirrored, fingers wrapping from
    # the left side round the front to the right, thumb round the back.
    f = FORE_GRIP
    wrap_fingers("L", f, {
        "index": (0.012, (0.0090, 0.0085, 0.0078), (-112, -40, 36, 84)),
        "middle": (0.031, (0.0094, 0.0089, 0.0082), (-114, -40, 36, 82)),
        "ring": (0.050, (0.0090, 0.0085, 0.0078), (-112, -40, 34, 78)),
        "pinky": (0.068, (0.0080, 0.0075, 0.0069), (-108, -42, 28, 68)),
    })
    l_thumb = [f.at(0.020, -168, 0.013), f.at(0.002, 172, 0.0112), f.at(-0.001, 130, 0.0102),
               f.at(0.003, 98, 0.0098)]
    l_thumb_r = (0.0118, 0.0104, 0.0094)
    finger("L_thumb", l_thumb, l_thumb_r)
    palm_shell("L_palm", f, -0.004, 0.082, -104, -192, 0.018, 0.016)
    thenar = metaball("L_thenar")
    capsule(thenar, f.at(0.03, -140, 0.022), l_thumb[0], 0.0125)
    l_wrist = f.top + V((-0.068, 0.036, -0.072))
    arm("L", l_wrist, V((-0.13, 0.20, -0.31)), f.at(0.055, -160, 0.02))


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
    # Tag every piece: 1 = the support (left) hand and arm, 0 = the firing arm (docs/design.md §5.7c).
    bakeutil.tag_support(meshes, lambda ob: ob.name.startswith("L_"))
    bpy.ops.object.select_all(action="DESELECT")
    for ob in meshes:
        ob.select_set(True)
    bpy.context.view_layer.objects.active = meshes[0]
    bpy.ops.object.join()
    joined = bpy.context.active_object
    joined.name = "fp_arms_aug" if detail is LOW else "fp_arms_aug_high"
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
    print(f"fp_arms_aug: rendered {path}")


# The in-game hip hold (data/player/viewmodel_aug.tres), in Blender axes (glTF z = -Blender y).
FP_CAM = ((-0.50, 0.17, 0.16), (0.75, 0.12, 0.08))
SIDE_CAM = ((0.0, -1.1, -0.06), (0.0, 0.0, -0.06))
LEFT_CAM = ((0.05, 0.9, -0.02), (0.05, 0.0, -0.07))
UNDER_CAM = ((0.15, -0.45, -0.40), (0.05, 0.0, -0.07))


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
elif args.tags:
    bakeutil.write_vertex_tags(build(LOW), args.tags)
elif args.out:
    high = build(HIGH)
    low = build(LOW)
    print(f"fp_arms_aug: high {bakeutil.tri_count(high)} tris, low {bakeutil.tri_count(low)} tris")
    bakeutil.unwrap(low, boost=prosthetic.UV_BOOST)
    tex_dir = os.path.join(os.path.dirname(os.path.abspath(args.out)), "textures")
    tex = bakeutil.bake_textures(high, low, _hands.materials, args.tex, tex_dir, "fp_arms_aug", cage=0.0015, ray=0.005,
                                 log=print)
    bpy.data.objects.remove(high)
    bakeutil.apply_baked_material(low, tex, "fp_arms_aug", emission_strength=1.5)
    support = bakeutil.split_support(low, "support_arm")
    bakeutil.export_gltf_many([low, support], args.out)
    print(f"fp_arms_aug: exported {args.out} ({bakeutil.tri_count(low)} tris)")
    if args.preview:
        import_gun()
        cam = setup_render(args.samples, args.res)
        shoot(cam, args.preview, FP_CAM[0], FP_CAM[1], fov_deg=60)
