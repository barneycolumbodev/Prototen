"""First-person arms holding the bolter (the stockless boltgun traced from the owner's photo,
docs/design.md §4.15), two hands as the owner asked: the right hand round its heavy raked grip, the
index finger through the guard on the trigger, the middle, ring and little fingers between the grip's
two finger ridges, the thumb along the frame's lower left side; the left hand under the slotted
handguard, palm and thumb on its left, fingers under it (in the notches) and up its right side. The
positions are the gun's (raw_assets/weapons/bolter/build.py --print-data): the grip is raked 27
degrees, about 70 mm deep across its axis and 34 mm wide, its top 112 mm under the bore; the trigger
blade's front face at x 0.025; the handguard 66 mm wide, its bottom 111 mm under the bore,
x 0.191-0.430.

Same prosthetic hands (raw_assets/_lib/prosthetic.py, 2026-11-25) as
raw_assets/characters/fp_arms/build.py; HIGH is baked onto LOW. Every hand is posed around a `Grip`
frame (an elliptical cylinder), as in fp_arms_bolter.

Axes (same as the gun): +X = muzzle, +Z = up, -Y = the gun's RIGHT side.

Run:
  tools/blender.sh raw_assets/characters/fp_arms_bolter/build.py \
      --out assets/characters/fp_arms_bolter/fp_arms_bolter.gltf --tex 2048 --preview docs/previews/fp_arms_bolter.png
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
ap.add_argument("--gun", default="assets/weapons/bolter/bolter.gltf")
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


# The bolter's grip: top centre under the frame, raked 27 degrees back, ~70 x 34 mm across its axis.
AK_GRIP = Grip((-0.0540, 0.0, -0.1120), (-0.454, 0.0, -0.891), 0.0330, 0.0175)
# The handguard's lower half as a horizontal grip (axis +X, `fwd` up): centre 92 mm under the bore,
# the bottom at -0.111, 66 mm wide.
HANDGUARD = Grip((0.248, 0.0, -0.0920), (1.0, 0.0, 0.0), 0.0195, 0.0330)
REC_HW = 0.0290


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
    # ---- Firing (right) hand on the pistol grip, thumb along the receiver's lower left side.
    g = AK_GRIP
    wrap_fingers("R", g, {
        "middle": (0.016, (0.0094, 0.0089, 0.0082), (116, 42, -34, -80)),
        "ring": (0.045, (0.0090, 0.0085, 0.0078), (114, 42, -32, -76)),
        "pinky": (0.073, (0.0080, 0.0075, 0.0069), (110, 44, -26, -66)),
    })
    # Index finger: knuckle on the grip's upper right, forward along the guard's right side, then in
    # through the opening, the pad on the trigger blade's front face (x 0.025, z -0.100).
    idx = [g.at(-0.004, 96, 0.0094), V((0.000, -0.0205, -0.1010)), V((0.0190, -0.0120, -0.1020)),
           V((0.0315, -0.0010, -0.1000))]
    finger("R_index", idx, (0.0088, 0.0082, 0.0076))
    y_th = REC_HW + 0.0105
    r_thumb = [g.at(0.012, 172, 0.012), g.at(0.000, -140, 0.0112), V((-0.080, y_th, -0.0790)),
               V((-0.054, y_th, -0.0775))]
    finger("R_thumb", r_thumb, (0.0115, 0.0102, 0.0094))
    palm_shell("R_palm", g, -0.006, 0.090, 104, 192, 0.018, 0.016)
    arm("R", V((-0.152, -0.040, -0.172)), V((-0.44, -0.23, -0.37)), g.at(0.055, 160, 0.02))

    # ---- Support (left) hand under the lower handguard: palm and thumb on the left, fingers under
    # it and up the right side.
    f = HANDGUARD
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
    arm("L", V((f.top.x - 0.026, 0.062, -0.136)), V((-0.03, 0.27, -0.41)), f.at(0.010, -140, 0.02))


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
    joined.name = "fp_arms_bolter" if detail is LOW else "fp_arms_bolter_high"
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
    print(f"fp_arms_bolter: rendered {path}")


# The in-game hip hold (data/player/viewmodel_bolter.tres), in Blender axes (glTF z = -Blender y).
FP_CAM = ((-0.42, 0.25, 0.18), (0.85, 0.0, 0.0))     # data/player/viewmodel_bolter.tres
SIDE_CAM = ((0.10, -1.3, -0.09), (0.10, 0.0, -0.09))
LEFT_CAM = ((0.10, 1.3, -0.07), (0.10, 0.0, -0.09))
UNDER_CAM = ((0.15, -0.50, -0.48), (0.05, 0.0, -0.11))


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
    print(f"fp_arms_bolter: high {bakeutil.tri_count(high)} tris, low {bakeutil.tri_count(low)} tris")
    bakeutil.unwrap(low, boost=prosthetic.UV_BOOST)
    tex_dir = os.path.join(os.path.dirname(os.path.abspath(args.out)), "textures")
    tex = bakeutil.bake_textures(high, low, _hands.materials, args.tex, tex_dir, "fp_arms_bolter", cage=0.0015, ray=0.005,
                                 log=print)
    bpy.data.objects.remove(high)
    bakeutil.apply_baked_material(low, tex, "fp_arms_bolter", emission_strength=1.5)
    support = bakeutil.split_support(low, "support_arm")
    bakeutil.export_gltf_many([low, support], args.out)
    print(f"fp_arms_bolter: exported {args.out} ({bakeutil.tri_count(low)} tris)")
    if args.preview:
        import_gun()
        cam = setup_render(args.samples, args.res)
        shoot(cam, args.preview, FP_CAM[0], FP_CAM[1], fov_deg=60)
