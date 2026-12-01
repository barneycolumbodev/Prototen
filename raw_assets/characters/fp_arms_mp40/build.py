"""First-person arms holding the MP40: right hand on the raked pistol grip, index
finger through the guard on the trigger, thumb along the left of the lower
housing under the folded stock's strut; left hand round the magazine housing
(the MP40's classic hold: fingers round its front, palm on its left side, the
little finger on the magazine).

The grip frames come from the gun (raw_assets/weapons/mp40/build.py
--print-data): the MP40's grip is raked like the Five-seveN's (the same axis),
40 mm deep and 30 mm wide, with its top 62.6 mm under the bore; the magazine
housing is 42 mm deep and 33 mm wide.

Same prosthetic hands (raw_assets/_lib/prosthetic.py, 2026-11-25) as
raw_assets/characters/fp_arms/build.py; HIGH is baked onto LOW. Every hand is
posed around a `Grip` frame (an elliptical cylinder), as in fp_arms_mp5.

Axes (same as the gun): +X = muzzle, +Z = up, -Y = the gun's RIGHT side.

Run:
  tools/blender.sh raw_assets/characters/fp_arms_mp40/build.py \
      --out assets/characters/fp_arms_mp40/fp_arms_mp40.gltf --tex 2048 --preview docs/previews/fp_arms_mp40.png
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
ap.add_argument("--gun", default="assets/weapons/mp40/mp40.gltf")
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


# The MP40's grip (raw_assets/weapons/mp40/build.py --print-data: top centre and axis; 40 x 30 mm).
PISTOL_GRIP = Grip((-0.054, 0.0, -0.0626), (-0.3423, 0.0, -0.9396), 0.0205, 0.0150)
# The magazine housing as a grip: front 0.257, back 0.215, 33 mm wide with its ribs, the top of the hand's
# reach 18 mm under the bore (the housing's top is the receiver; its bottom collar is at -0.076).
MAG_GRIP = Grip((0.2360, 0.0, -0.0180), (0.0, 0.0, -1.0), 0.0212, 0.0168)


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
    # ---- Firing (right) hand on the pistol grip: the Five-seveN hold on the MP40's raked grip, the
    # thumb along the left of the lower housing, under the folded stock's strut.
    g = PISTOL_GRIP
    wrap_fingers("R", g, {
        "middle": (0.031, (0.0094, 0.0089, 0.0082), (114, 40, -36, -82)),
        "ring": (0.050, (0.0090, 0.0085, 0.0078), (112, 40, -34, -78)),
        "pinky": (0.068, (0.0080, 0.0075, 0.0069), (108, 42, -28, -68)),
    })
    # Index finger: from the knuckle beside the grip's top, through the guard, the pad on the trigger's
    # face (its front at x -0.0119, 14 mm under the grip's top).
    idx = [V((-0.050, -0.0262, -0.0655)), V((-0.026, -0.0262, -0.0715)), V((-0.0085, -0.0150, -0.0765)),
           V((-0.0035, -0.0012, -0.0790))]
    idx_r = (0.0088, 0.0082, 0.0076)
    finger("R_index", idx, idx_r)
    r_thumb = [g.at(0.016, 172, 0.012), g.at(0.004, -140, 0.0112), V((-0.064, 0.0292, -0.0560)),
               V((-0.038, 0.0292, -0.0570))]
    r_thumb_r = (0.0115, 0.0102, 0.0094)
    finger("R_thumb", r_thumb, r_thumb_r)
    palm_shell("R_palm", g, -0.004, 0.084, 104, 192, 0.018, 0.016)
    arm("R", V((-0.130, -0.034, -0.110)), V((-0.42, -0.21, -0.29)), g.at(0.05, 160, 0.02))

    # ---- Support (left) hand round the magazine housing: palm on its left side, fingers round the
    # front to the right side, the little finger on the magazine below the collar, thumb along the left.
    f = MAG_GRIP
    wrap_fingers("L", f, {
        "index": (0.014, (0.0090, 0.0085, 0.0078), (-70, -10, 50, 100)),
        "middle": (0.033, (0.0094, 0.0089, 0.0082), (-72, -10, 50, 100)),
        "ring": (0.052, (0.0090, 0.0085, 0.0078), (-74, -12, 46, 96)),
        "pinky": (0.071, (0.0080, 0.0075, 0.0069), (-76, -14, 40, 88)),
    }, extra_base=0.0)
    l_thumb = [f.at(0.040, -128, 0.013), f.at(0.024, -112, 0.0112), f.at(0.012, -86, 0.0102),
               f.at(0.006, -60, 0.0098)]
    l_thumb_r = (0.0118, 0.0104, 0.0094)
    finger("L_thumb", l_thumb, l_thumb_r)
    palm_shell("L_palm", f, 0.000, 0.080, -66, -150, 0.018, 0.016)
    thenar = metaball("L_thenar")
    capsule(thenar, f.at(0.035, -124, 0.020), l_thumb[0], 0.0125)
    l_wrist = f.top + V((-0.062, 0.050, -0.060))
    arm("L", l_wrist, V((-0.07, 0.22, -0.31)), f.at(0.050, -130, 0.02))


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
    joined.name = "fp_arms_mp40" if detail is LOW else "fp_arms_mp40_high"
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
    print(f"fp_arms_mp40: rendered {path}")


# The in-game hip hold (data/player/viewmodel_mp5.tres), in Blender axes (glTF z = -Blender y).
FP_CAM = ((-0.47, 0.19, 0.17), (0.75, 0.14, 0.09))
SIDE_CAM = ((0.05, -1.1, -0.07), (0.05, 0.0, -0.07))
LEFT_CAM = ((0.08, 0.9, -0.03), (0.08, 0.0, -0.08))
UNDER_CAM = ((0.15, -0.45, -0.40), (0.08, 0.0, -0.08))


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
    print(f"fp_arms_mp40: high {bakeutil.tri_count(high)} tris, low {bakeutil.tri_count(low)} tris")
    bakeutil.unwrap(low, boost=prosthetic.UV_BOOST)
    tex_dir = os.path.join(os.path.dirname(os.path.abspath(args.out)), "textures")
    tex = bakeutil.bake_textures(high, low, _hands.materials, args.tex, tex_dir, "fp_arms_mp40", cage=0.0015, ray=0.005,
                                 log=print)
    bpy.data.objects.remove(high)
    bakeutil.apply_baked_material(low, tex, "fp_arms_mp40", emission_strength=1.5)
    support = bakeutil.split_support(low, "support_arm")
    bakeutil.export_gltf_many([low, support], args.out)
    print(f"fp_arms_mp40: exported {args.out} ({bakeutil.tri_count(low)} tris)")
    if args.preview:
        import_gun()
        cam = setup_render(args.samples, args.res)
        shoot(cam, args.preview, FP_CAM[0], FP_CAM[1], fov_deg=60)
