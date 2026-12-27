"""The AUG's 1-8x28 scope as the shooter sees it: the eye at true eye relief, focused far away, so the housing round
the image is soft. A still, lit evenly; the game tints it with the light round the player and lays it over the blurred
world (src/ui/rifle_scope.gdshader, docs/design.md 4.10).

  tools/blender.sh raw_assets/weapons/aug/sight_view.py [--samples 256] [--res 1600]

Works from the baked gun, so run it after build.py. Straight alpha, solid behind the glass. The picture is `HEIGHT`
high and twice as wide, the glass `GLASS` in radius: just over an image 0.365 in radius. The game scales the lot
(RifleScopeConfig.art_height, image_radius).
"""
import argparse
import math
import os
import sys

import bpy
from mathutils import Vector

ap = argparse.ArgumentParser()
ap.add_argument("--gun", default="assets/weapons/aug/aug.gltf")
ap.add_argument("--out", default="assets/ui/scope/scope_1_8x28_eye.png")
ap.add_argument("--samples", type=int, default=256)
ap.add_argument("--res", type=int, default=1600)
args = ap.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])

HEIGHT, GLASS = 1.25, 0.374
OCULAR_X, OCULAR_R, SCOPE_Z = -0.1494, 0.0168, 0.0766    # build.py
RELIEF = 0.092
PUPIL = 0.0024                                            # an eye in daylight

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
bpy.ops.import_scene.gltf(filepath=os.path.abspath(args.gun))
# The glass is where the image goes: a black disc a little way in keeps the light out.
bpy.ops.mesh.primitive_circle_add(vertices=96, radius=OCULAR_R + 0.0004, fill_type="NGON",
                                  location=(OCULAR_X - 0.0006, 0, SCOPE_Z), rotation=(0, math.pi / 2, 0))
black = bpy.data.materials.new("black")
black.use_nodes = True
n = black.node_tree.nodes["Principled BSDF"]
n.inputs["Base Color"].default_value = (0, 0, 0, 1)
n.inputs["Specular IOR Level"].default_value = 0.0
bpy.context.object.data.materials.append(black)

world = bpy.data.worlds.new("overcast")
world.use_nodes = True
nt = world.node_tree
bg = nt.nodes["Background"]
geo, sep = nt.nodes.new("ShaderNodeNewGeometry"), nt.nodes.new("ShaderNodeSeparateXYZ")
ramp = nt.nodes.new("ShaderNodeMapRange")
nt.links.new(geo.outputs["Incoming"], sep.inputs[0])
nt.links.new(sep.outputs["Z"], ramp.inputs["Value"])
ramp.inputs["From Min"].default_value, ramp.inputs["From Max"].default_value = 0.6, -1.0     # incoming points at us
ramp.inputs["To Min"].default_value, ramp.inputs["To Max"].default_value = 0.35, 2.6
nt.links.new(ramp.outputs[0], bg.inputs["Strength"])
bg.inputs["Color"].default_value = (1, 1, 1, 1)
scene.world = world

data = bpy.data.cameras.new("eye")
cam = bpy.data.objects.new("eye", data)
scene.collection.objects.link(cam)
scene.camera = cam
cam.location = (OCULAR_X - RELIEF, 0, SCOPE_Z)
cam.rotation_euler = Vector((1, 0, 0)).to_track_quat("-Z", "Y").to_euler()
data.clip_start = 0.002
data.sensor_fit = "VERTICAL"
data.angle_y = 2 * math.atan(OCULAR_R / RELIEF / GLASS * 0.5 * HEIGHT)
data.dof.use_dof = True
data.dof.focus_distance = 30.0
data.dof.aperture_fstop = (data.lens / 1000.0) / PUPIL

scene.render.engine = "CYCLES"
scene.cycles.device = "CPU"
scene.cycles.samples = args.samples
scene.cycles.use_denoising = True
scene.render.film_transparent = True
scene.render.resolution_x, scene.render.resolution_y = args.res, args.res // 2
scene.render.image_settings.color_mode = "RGBA"
scene.view_settings.view_transform = "Standard"
os.makedirs(os.path.dirname(os.path.abspath(args.out)), exist_ok=True)
scene.render.filepath = os.path.abspath(args.out)
bpy.ops.render.render(write_still=True)
print(f"aug: the view past the scope -> {args.out}")
