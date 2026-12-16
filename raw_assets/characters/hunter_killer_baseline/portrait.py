"""Alternate lighting study for the editable baseline. Never saves over the master."""

import sys
from math import radians
from pathlib import Path

import bpy
from mathutils import Vector as V

root = Path.cwd()
sys.path.insert(0, str(root))
import finish

bpy.ops.wm.open_mainfile(filepath=str(root / "HK-09_Baseline.blend"))
sc = bpy.context.scene
finish.camera(sc, "face", int(sys.argv[1]), int(sys.argv[2]))
cam = sc.camera
sc.render.resolution_x = round(sc.render.resolution_y * 0.91)
cam.location = (-0.215, -1.97, 1.989)
lens = V((0.041, -0.304, 2.52))
target = V((0.013, -0.164, 2.421))
cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()
cam.rotation_euler.rotate_axis("Z", radians(-4.5))
cam.data.lens = cam.data.sensor_height * (target - cam.location).length / 0.793
dof = cam.data.dof
dof.use_dof = True
dof.focus_distance = (lens - cam.location).dot((target - cam.location).normalized()) + 0.012
dof.aperture_fstop = 0.95
dof.aperture_blades = 7
# Suppress the booth's wrap and let two strips describe the cast edges.
sc.world.node_tree.nodes["Background"].inputs[1].default_value = 0.145
sc.view_settings.look = "AgX - Medium High Contrast"
for ob in sc.objects:
    if ob.type == "LIGHT":
        ob.hide_render = True
sc.objects["Sweep"].hide_render = True


def soft(name, at, color, power, w, h, aim=(0.04, -0.20, 2.49)):
    d = bpy.data.lights.new(name, "AREA")
    d.shape = "RECTANGLE"
    d.energy = power
    d.color = color
    d.size = w
    d.size_y = h
    ob = bpy.data.objects.new(name, d)
    sc.collection.objects.link(ob)
    ob.location = at
    ob.rotation_euler = (V(aim) - V(at)).to_track_quat("-Z", "Y").to_euler()


soft("cold edge", (-1.06, 0.68, 2.79), (0.36, 0.75, 1), 156, 0.105, 1.63)
soft("work strip", (0.91, 0.16, 2.94), (1, 0.36, 0.118), 138, 0.084, 2.3)
soft("overhead", (-0.79, -0.79, 3.8), (0.54, 0.83, 0.92), 131, 0.62, 0.19)
soft("grille", (0.96, -1.43, 2.08), (0.64, 0.80, 1), 18, 0.088, 1.15)
soft("contact", (0.044, -0.42, 2.52), (1, 0.018, 0.004), 0.46, 0.043, 0.043)
soft("under", (-0.99, -1.46, 1.46), (0.29, 0.45, 0.57), 23, 0.69, 0.42)
soft("reflection", (-0.44, -1.57, 2.31), (1, 0.63, 0.35), 4, 0.055, 0.95)


# Defocused light banks behind the part, visible only to the camera.
def card(x, y, z, w, h, rgb, power):
    me = bpy.data.meshes.new("Softbox")
    me.from_pydata(
        [(x + a * w / 2, y, z + b * h / 2) for a, b in [(-1, -1), (1, -1), (1, 1), (-1, 1)]],
        [],
        [(0, 1, 2, 3)],
    )
    ob = bpy.data.objects.new("Softbox", me)
    sc.collection.objects.link(ob)
    for attr in ["shadow", "diffuse", "glossy", "transmission", "volume_scatter"]:
        setattr(ob, "visible_" + attr, False)
    mat = bpy.data.materials.new("Screen")
    emit = mat.node_tree.nodes.new("ShaderNodeEmission")
    emit.inputs[0].default_value = (*rgb, 1)
    emit.inputs[1].default_value = power
    mat.node_tree.links.new(emit.outputs[0], mat.node_tree.nodes["Material Output"].inputs[0])
    me.materials.append(mat)


card(0, 3.9, 3.5, 5, 5, (0.17, 0.34, 0.43), 0.035)
for x, y, z, w, h, l in [
    (-0.64, 3, 3.54, 0.41, 2, 0.19),
    (-0.57, 2.56, 3.41, 0.08, 2.3, 0.52),
    (-0.398, 2.2, 3.2, 0.027, 0.9, 0.68),
    (-0.41, 2.2, 3.62, 0.023, 0.106, 2.5),
    (0.72, 3.3, 3.9, 2, 0.39, 0.19),
    (0.68, 3.25, 3.76, 1.52, 0.037, 0.31),
    (0.391, 2.71, 3.6, 0.16, 1.9, 0.05),
]:
    card(x, y, z, w, h, (0.13, 0.37, 0.47), l)
for j in range(3):
    card(0.92, 2.16, 3.13 + j * 0.062, 0.33, 0.019, (1, 0.22, 0.041), 1.2 if j == 1 else 0.4)
for j in range(4):
    card(0.70 + j * 0.04, 1.68, 3.33, 0.014, 0.043, (1, 0.36, 0.132), 2.3)
sc.render.filepath = str(Path(sys.argv[3]).resolve())
bpy.ops.render.render(write_still=True)
