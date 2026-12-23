"""First-person arms drawing the WB-4 Ironstave (raw_assets/weapons/ironstave, design §4.19).

The right hand (the main mesh) hooks the BRACED string at the nock, (-0.175, 0, 0): index finger over the
arrow, middle and ring under it, thumb tucked into the palm, the back of the hand to the archer's right and
the forearm running back. The game carries this mesh with the string, 0.42 m back at full draw. The left
hand (`support_arm`) is round the grip and stays with the riser.

Same prosthetic hands (raw_assets/_lib/prosthetic.py, 2026-11-25) as raw_assets/characters/fp_arms/build.py;
HIGH is baked onto LOW. Every hand is posed around a `Grip` frame (an elliptical cylinder), as in fp_arms_bolter.

Axes (same as the bow): +X = the arrow's way, +Z = up, -Y = the archer's RIGHT side.

Run:
  tools/blender.sh raw_assets/characters/fp_arms_ironstave/build.py \
      --out assets/characters/fp_arms_ironstave/fp_arms_ironstave.gltf --tex 2048
  Pose check only (no bake, fast): --pose DIR [--only hip,hand,...]
  Plates of the exported arms: --plates DIR [--only ...]
"""
import argparse
import math
import os
import sys
import tempfile

import bpy  # first: the PyPI bpy module provides bmesh/mathutils
import numpy as np
from mathutils import Vector

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "_lib"))
import bakeutil  # noqa: E402

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
ap = argparse.ArgumentParser()
ap.add_argument("--out", default="")
ap.add_argument("--tags", default="", help="write the LOW mesh's support-arm vertex tags (tools/split_support_arm.py)")
ap.add_argument("--tex", type=int, default=2048)
ap.add_argument("--pose", default="", help="fast unbaked pose check: a folder")
ap.add_argument("--plates", default="", help="pictures of the exported arms: a folder")
ap.add_argument("--specks", action="store_true", help="repair the exported maps (patch_specks) without baking")
ap.add_argument("--only", default="hip,hand,ads,side,palm,left")
ap.add_argument("--samples", type=int, default=16)
ap.add_argument("--gun", default="assets/weapons/ironstave/ironstave.gltf")
ap.add_argument("--arrow", default="assets/weapons/arrows/arrows.gltf")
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


class Palm(Grip):
    """The drawing hand's palm, nearly flat: a wide drum to its left, narrowing toward the wrist."""

    def at(self, h, theta_deg, extra):
        t = min(max((theta_deg - 74.0) / 34.0, 0.0), 1.0)
        return super().at(0.044 + (h - 0.044) * (1.0 - 0.36 * t * t * (3.0 - 2.0 * t)), theta_deg, extra)


STRING = V((-0.175, 0.0, 0.0))
# The bow's grip (ironstave build.py --print-data); `right` is +Y, so a right hand's angles make a left hand.
GRIP = Grip((-0.0190, 0.0, -0.0300), (-0.105, 0.0, -0.9945), 0.0205, 0.0165, right=V((0.0, 1.0, 0.0)))
PALM = Palm(STRING + V((-0.082, 0.052, 0.024)), (0.0, 0.0, -1.0), 0.0826, 0.0826)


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
def draw_hand():
    """Three fingers hooked on the string in the last joint. Points are off the string: (x, y, z)."""
    def f(name, radii, *pts):
        finger(f"R_{name}", [STRING + V(p) for p in pts], radii)
    f("index", (0.0090, 0.0085, 0.0078), (-0.0400, -0.0300, 0.0105), (0.0010, -0.0250, 0.0165), (0.0132, -0.0030, 0.0162), (-0.0035, 0.0140, 0.0152))
    f("middle", (0.0094, 0.0089, 0.0082), (-0.0385, -0.0305, -0.0110), (0.0040, -0.0255, -0.0145), (0.0140, -0.0010, -0.0150), (-0.0050, 0.0165, -0.0150))
    f("ring", (0.0090, 0.0085, 0.0078), (-0.0400, -0.0300, -0.0320), (0.0005, -0.0250, -0.0345), (0.0132, -0.0025, -0.0345), (-0.0040, 0.0145, -0.0340))
    f("pinky", (0.0080, 0.0075, 0.0069), (-0.0440, -0.0290, -0.0510), (-0.0120, -0.0230, -0.0535), (-0.0040, -0.0030, -0.0530), (-0.0200, 0.0070, -0.0520))
    thumb = [STRING + V(p) for p in ((-0.0980, -0.0140, 0.0080), (-0.0720, 0.0040, 0.0060), (-0.0450, 0.0060, -0.0060), (-0.0290, 0.0010, -0.0200))]
    finger("R_thumb", thumb, (0.0115, 0.0102, 0.0094))
    palm_shell("R_palm", PALM, 0.004, 0.083, 57, 110, 0.018, 0.021)
    thenar = metaball("R_thenar")
    capsule(thenar, STRING + V((-0.116, -0.026, -0.006)), thumb[0], 0.0135)
    # the heel and the little finger's side of the palm, so it isn't an empty sheet from the left
    capsule(metaball("R_heel"), STRING + V((-0.112, -0.024, -0.030)), STRING + V((-0.062, -0.019, -0.040)), 0.0125)
    arm("R", STRING + V((-0.139, -0.034, -0.020)), STRING + V((-0.405, -0.125, 0.004)), PALM.at(0.044, 106, 0.008))


def bow_hand():
    """The web of the hand in the grip's throat, fingers round the front, thumb across the right side."""
    g = GRIP
    wrap_fingers("L", g, {
        "index": (0.010, (0.0090, 0.0085, 0.0078), (118, 40, -36, -92)),
        "middle": (0.031, (0.0094, 0.0089, 0.0082), (120, 42, -38, -96)),
        "ring": (0.052, (0.0090, 0.0085, 0.0078), (118, 42, -36, -90)),
        "pinky": (0.072, (0.0080, 0.0075, 0.0069), (114, 44, -28, -78)),
    })
    thumb = [g.at(0.016, 178, 0.012), g.at(0.003, -138, 0.0115), g.at(0.006, -92, 0.0108), g.at(0.012, -46, 0.0100)]
    finger("L_thumb", thumb, (0.0115, 0.0102, 0.0094))
    palm_shell("L_palm", g, -0.003, 0.082, 110, 196, 0.018, 0.016)
    arm("L", V((-0.118, 0.036, -0.094)), V((-0.385, 0.150, -0.215)), g.at(0.046, 164, 0.02))


def build_hands():
    draw_hand()
    bow_hand()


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
    joined.name = "fp_arms_ironstave" if detail is LOW else "fp_arms_ironstave_high"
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
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.075, 0.085, 0.097, 1)
    scene.world = world

    def area(name, loc, energy, size, color=(1, 1, 1), aim=(0.0, 0, -0.06)):
        ld = bpy.data.lights.new(name, "AREA")
        ld.energy, ld.size, ld.color = energy, size, color
        ob = link(bpy.data.objects.new(name, ld))
        ob.location = loc
        ob.rotation_euler = (V(aim) - V(loc)).to_track_quat("-Z", "Y").to_euler()

    area("key", (-0.55, -0.45, 0.8), 22, 0.8, aim=(-0.1, 0, 0))
    area("fill", (-0.7, 0.8, 0.3), 14, 1.0, (0.80, 0.90, 1.0), aim=(-0.1, 0, 0))
    area("rim", (0.9, -0.5, 0.6), 22, 0.6, (1.0, 0.93, 0.85), aim=(-0.1, 0, 0))
    area("under", (0.1, 0.1, -0.8), 4, 0.8, (0.85, 0.92, 1.0), aim=(-0.1, 0, 0))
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
    print(f"fp_arms_ironstave: rendered {path}")


# (eye, target, vertical fov, draw 0..1), Blender axes (glTF z = -Blender y)
CAMS = {
    "hip": ((-0.66, 0.04, 0.16), (0.40, -0.02, 0.02), 62, 0.0),
    "hip_drawn": ((-0.66, 0.04, 0.16), (0.40, -0.02, 0.02), 62, 1.0),
    "ads": ((-0.50, 0.0, 0.105), (1.0, 0.0, 0.105), 52, 0.0),
    "ads_drawn": ((-0.50, 0.0, 0.105), (1.0, 0.0, 0.105), 52, 1.0),
    "side": ((-0.20, -1.7, 0.02), (-0.20, 0.0, 0.0), 32, 0.0),
    "side_drawn": ((-0.42, -1.9, 0.02), (-0.42, 0.0, 0.0), 34, 1.0),
    "hand": ((-0.42, -0.30, 0.20), (-0.20, -0.02, -0.01), 34, 0.0),
    "palm": ((-0.36, 0.36, 0.12), (-0.20, -0.01, -0.01), 34, 0.0),
    "left": ((-0.25, 0.50, 0.05), (-0.05, 0.02, -0.08), 36, 0.0),
    "grip": ((-0.12, -0.45, 0.02), (-0.03, 0.0, -0.08), 34, 0.0),
}
H, S = V((0.055, 0.0, 0.262)), V((-0.175, 0.0, 0.620))


def import_gun():
    """The bow, a razor arrow and a stand-in string; returns a function that draws them (0..1)."""
    group = bpy.data.node_groups.get("glTF Material Output")
    if group is not None:
        bpy.data.node_groups.remove(group)
    bpy.ops.import_scene.gltf(filepath=args.gun)
    if os.path.exists(args.arrow):
        bpy.ops.import_scene.gltf(filepath=args.arrow)
    ob = scene.objects
    for k in ("rhino", "breaker", "winch"):
        if f"arrow_{k}" in ob:
            bpy.data.objects.remove(ob[f"arrow_{k}"], do_unlink=True)
    ob["lens"].hide_render = True
    right = next(o for o in ob if o.name.startswith("fp_arms_ironstave"))
    line = bpy.data.materials.new("string")
    line.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (.02, .02, .022, 1)
    made = []

    def draw(t):
        while made:
            bpy.data.objects.remove(made.pop(), do_unlink=True)
        a = math.radians(18.0) * t
        r = S - H
        tip = H + V((r.x * math.cos(a) - r.z * math.sin(a), 0, r.x * math.sin(a) + r.z * math.cos(a)))
        nock = tip.x - math.sqrt(max(S.z ** 2 - tip.z ** 2, 0.0))
        for s, side in ((1, "top"), (-1, "bottom")):
            ob[f"limb_{side}"].rotation_mode = "XYZ"
            ob[f"limb_{side}"].rotation_euler = (0, -a * s, 0)
            p0, p1 = V((tip.x, 0, tip.z * s)), V((nock, 0, 0))
            bpy.ops.mesh.primitive_cylinder_add(vertices=16, radius=.0016, depth=(p1 - p0).length, location=(p0 + p1) / 2)
            o = bpy.context.active_object
            o.rotation_mode = "QUATERNION"
            o.rotation_quaternion = V((0, 0, 1)).rotation_difference((p1 - p0).normalized())
            o.data.materials.append(line)
            made.append(o)
        right.location.x = nock - STRING.x
        if "arrow_razor" in ob:
            ob["arrow_razor"].location = (nock, 0, 0)
    return draw


def plates(folder):
    draw = import_gun()
    cam = setup_render(args.samples, "1300x730")
    os.makedirs(folder, exist_ok=True)
    for n in args.only.split(","):
        eye, target, fov, t = CAMS[n]
        draw(t)
        shoot(cam, os.path.join(folder, n + ".png"), eye, target, fov_deg=fov)


def patch_specks(px, size, most=260):
    """Black dots on the forearm shells: rays that slipped between two shells and met the frame under them. Their
    normal points away from the surface (blue near 0), which nothing the eye can see does. Each small patch of such
    texels takes the maps of the clean shell round it, ring by ring; the long bands along the seams stay."""
    bad = (px["normal"][:, 2] < 0.02) & (px["orm"][:, 1] >= 0.004)
    left = set(np.flatnonzero(bad).tolist())
    specks = texels = 0
    while left:
        patch, todo = [], [left.pop()]
        while todo:
            i = todo.pop()
            patch.append(i)
            for j in (i - 1, i + 1, i - size, i + size, i - size - 1, i - size + 1, i + size - 1, i + size + 1):
                if j in left:
                    left.remove(j)
                    todo.append(j)
        if len(patch) > most:
            continue
        # Its soft edge is off too: two texels more all round.
        hole = set(patch)
        for _ in range(2):
            hole |= {j for i in hole for j in (i - 1, i + 1, i - size, i + size) if 0 <= j < bad.size}
        specks += 1
        texels += len(hole)
        while hole:
            ring = {i: [j for j in (i - 1, i + 1, i - size, i + size)
                        if 0 <= j < bad.size and j not in hole and px["orm"][j, 1] >= 0.004 and px["normal"][j, 2] >= 0.02]
                    for i in hole}
            ring = {i: n for i, n in ring.items() if n}
            if not ring:
                break
            for k in px:
                new = {i: px[k][n].mean(axis=0) for i, n in ring.items()}
                for i, v in new.items():
                    px[k][i] = v
            hole -= ring.keys()
    print(f"fp_arms_ironstave: patched {specks} specks ({texels} texels)")


if args.pose:
    ob = build(HIGH)
    part = [d.value for d in ob.data.attributes["part_id"].data]
    if "drawn" in args.only:
        # the drawing arm moves with the string, so take the bow hand off it
        ob.select_set(True)
        bpy.context.view_layer.objects.active = ob
        for p, v in zip(ob.data.polygons, part):
            p.select = v == 1
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.separate(type="SELECTED")
        bpy.ops.object.mode_set(mode="OBJECT")
        for o in scene.objects:
            if o is not ob:
                o.name = "support_arm"
    plates(args.pose)
elif args.plates:
    bpy.ops.import_scene.gltf(filepath="assets/characters/fp_arms_ironstave/fp_arms_ironstave.gltf")
    plates(args.plates)
elif args.specks:
    # The same repair on the maps as they are, without baking again.
    d = os.path.abspath("assets/characters/fp_arms_ironstave/textures")
    tex = {k: bpy.data.images.load(f"{d}/fp_arms_ironstave_{k}.png") for k in ("basecolor", "orm", "normal", "emission")}
    px = {k: np.array(t.pixels[:], dtype=np.float32).reshape(-1, 4) for k, t in tex.items()}
    patch_specks(px, tex["orm"].size[0])
    for k, t in tex.items():
        t.pixels.foreach_set(px[k].ravel())
        t.save()
elif args.tags:
    bakeutil.write_vertex_tags(build(LOW), args.tags)
elif args.out:
    high = build(HIGH)
    low = build(LOW)
    print(f"fp_arms_ironstave: high {bakeutil.tri_count(high)} tris, low {bakeutil.tri_count(low)} tris")
    bakeutil.unwrap(low, boost=prosthetic.UV_BOOST)
    tex_dir = os.path.join(os.path.dirname(os.path.abspath(args.out)), "textures")
    tex = bakeutil.bake_textures(high, low, _hands.materials, args.tex, tex_dir, "fp_arms_ironstave", cage=0.0015, ray=0.005,
                                 log=print)
    # The long forearms bow a little off the LOW, and the short rays above miss there and leave black specks:
    # a second bake with a wider cage fills exactly those texels.
    with tempfile.TemporaryDirectory() as tmp:
        wide = bakeutil.bake_textures(high, low, _hands.materials, args.tex, tmp, "fill", cage=0.004, ray=0.012, log=print)
        px = {k: [np.array(t[k].pixels[:], dtype=np.float32).reshape(-1, 4) for t in (tex, wide)] for k in tex}
        gap = (px["orm"][0][:, 1] < 0.004) & (px["orm"][1][:, 1] >= 0.004)
        print(f"fp_arms_ironstave: filled {gap.sum()} texels")
        for k, (a, b) in px.items():
            a[gap] = b[gap]
        patch_specks({k: a for k, (a, b) in px.items()}, args.tex)
        for k, (a, b) in px.items():
            tex[k].pixels.foreach_set(a.ravel())
            tex[k].save()
    bpy.data.objects.remove(high)
    bakeutil.apply_baked_material(low, tex, "fp_arms_ironstave", emission_strength=1.5)
    support = bakeutil.split_support(low, "support_arm")
    bakeutil.export_gltf_many([low, support], args.out)
    print(f"fp_arms_ironstave: exported {args.out} ({bakeutil.tri_count(low)} + {bakeutil.tri_count(support)} tris)")
