"""First-person arms holding the Type 1-1 flame gun (raw_assets/weapons/flamethrower, design §4.18): the
right hand round the rear grip with all four fingers on the valve lever and the web of the hand on the
grip safety, the left hand round the front grip the same way with its fingers on the igniter lever. The
positions are the gun's (its build.py --print-data): each hold is the grip, the lever in front of it a
third of the way squeezed, and (rear) the safety behind it, about 70 x 24 mm.

Same prosthetic hands (raw_assets/_lib/prosthetic.py, 2026-11-25) as
raw_assets/characters/fp_arms/build.py; HIGH is baked onto LOW. Every hand is posed around a `Grip`
frame (an elliptical cylinder), as in fp_arms_bolter.

Axes (same as the gun): +X = muzzle, +Z = up, -Y = the gun's RIGHT side.

Run:
  tools/blender.sh raw_assets/characters/fp_arms_flamethrower/build.py \
      --out assets/characters/fp_arms_flamethrower/fp_arms_flamethrower.gltf --tex 2048 \
      --preview docs/previews/fp_arms_flamethrower.png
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
ap.add_argument("--gun", default="assets/weapons/flamethrower/flamethrower.gltf")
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


# The rear hold: the ribbed grip, the valve lever ahead of it and the safety behind it, 13.5 degrees of rake.
REAR = Grip((0.0070, 0.0, -0.0600), (-0.233, 0.0, -0.972), 0.0345, 0.0130)
# The front hold: the chequered grip and the igniter lever; `right` is +Y, so the same angles make a left hand.
FRONT = Grip((0.3854, 0.0, -0.0560), (-0.235, 0.0, -0.972), 0.0340, 0.0130, right=V((0.0, 1.0, 0.0)))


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
def hold(side, g, wrist, elbow):
    """Four fingers round the lever, the thumb across the other side of the grip."""
    wrap_fingers(side, g, {
        "index": (0.012, (0.0090, 0.0085, 0.0078), (112, 40, -30, -72)),
        "middle": (0.036, (0.0094, 0.0089, 0.0082), (114, 42, -32, -78)),
        "ring": (0.060, (0.0090, 0.0085, 0.0078), (112, 42, -30, -74)),
        "pinky": (0.083, (0.0080, 0.0075, 0.0069), (108, 44, -24, -64)),
    })
    thumb = [g.at(0.014, 174, 0.012), g.at(0.004, -138, 0.0115), g.at(0.010, -98, 0.0108), g.at(0.017, -62, 0.0100)]
    finger(f"{side}_thumb", thumb, (0.0115, 0.0102, 0.0094))
    palm_shell(f"{side}_palm", g, -0.002, 0.092, 104, 192, 0.018, 0.016)
    arm(side, wrist, elbow, g.at(0.055, 160, 0.02))


def build_hands():
    hold("R", REAR, V((-0.092, -0.040, -0.124)), V((-0.380, -0.230, -0.322)))
    hold("L", FRONT, V((0.286, 0.044, -0.120)), V((0.040, 0.250, -0.330)))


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
    joined.name = "fp_arms_flamethrower" if detail is LOW else "fp_arms_flamethrower_high"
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
    print(f"fp_arms_flamethrower: rendered {path}")


# The in-game hip hold (data/player/viewmodel_flamethrower.tres), in Blender axes (glTF z = -Blender y).
FP_CAM = ((-0.44, 0.22, 0.20), (0.9, 0.0, -0.02))     # data/player/viewmodel_flamethrower.tres
SIDE_CAM = ((0.18, -1.3, -0.09), (0.18, 0.0, -0.09))
LEFT_CAM = ((0.18, 1.3, -0.07), (0.18, 0.0, -0.09))
UNDER_CAM = ((0.60, -0.50, -0.38), (0.18, 0.0, -0.09))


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
    print(f"fp_arms_flamethrower: high {bakeutil.tri_count(high)} tris, low {bakeutil.tri_count(low)} tris")
    bakeutil.unwrap(low, boost=prosthetic.UV_BOOST)
    tex_dir = os.path.join(os.path.dirname(os.path.abspath(args.out)), "textures")
    tex = bakeutil.bake_textures(high, low, _hands.materials, args.tex, tex_dir, "fp_arms_flamethrower", cage=0.0015, ray=0.005,
                                 log=print)
    bpy.data.objects.remove(high)
    bakeutil.apply_baked_material(low, tex, "fp_arms_flamethrower", emission_strength=1.5)
    support = bakeutil.split_support(low, "support_arm")
    bakeutil.export_gltf_many([low, support], args.out)
    print(f"fp_arms_flamethrower: exported {args.out} ({bakeutil.tri_count(low)} tris)")
    if args.preview:
        import_gun()
        cam = setup_render(args.samples, args.res)
        shoot(cam, args.preview, FP_CAM[0], FP_CAM[1], fov_deg=60)
