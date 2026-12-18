"""Blender 5.2. Run from the project root with bpy. Forearm coordinates in mm
(out to the robot's left, along the wrist, up). The elbow is the origin.
The lift frame uses chest coordinates with the same axes.
Each moving part exports as one vertex-painted mesh with its own pivot.
"""
from math import cos, pi, sin
from pathlib import Path

import bpy
import bmesh
from mathutils import Vector

OUT = Path("assets/characters/hk09").resolve()
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
parts = []
black, frame, armor, steel = "101418", "222931", "485059", "9ea8af"
copper, amber, white = "aa5830", "eb6f22", "cdd1cb"


def xyz(x, f, h):
    return Vector((x, -f, h)) * 0.001


def finish(obj, paint, bevel=0):
    if bevel:
        mod = obj.modifiers.new("Milled edge", "BEVEL")
        mod.width = bevel * 0.001
        mod.segments = 1
        mod.limit_method = "ANGLE"
        mod.angle_limit = 0.58
        mod.material = 1
        obj.data.materials.append(None)
        obj.data.materials.append(None)
        bpy.ops.object.modifier_apply(modifier=mod.name)
    mesh = obj.data
    colors = mesh.color_attributes.new(name="Finish", type="BYTE_COLOR", domain="CORNER")
    rgb = [int(paint[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    for poly in mesh.polygons:
        # A narrow polished facet catches rim light even on the blackened plates.
        tone = [min(1, c * 1.3 + 0.07) for c in rgb] if poly.material_index else rgb
        for i in poly.loop_indices:
            colors.data[i].color_srgb = (*tone, 1)
    mesh.materials.clear()
    parts.append(obj)


def box(x, f, h, w, length, height, paint, bevel=2, angle=0):
    bpy.ops.mesh.primitive_cube_add(size=1, location=xyz(x, f, h))
    obj = bpy.context.object
    obj.dimensions = xyz(w, -length, height)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.rotation_euler.x = angle
    finish(obj, paint, bevel)


def roundel(x, f, h, radius, depth, paint, side=False, segments=16, bevel=1):
    bpy.ops.mesh.primitive_cylinder_add(vertices=segments, radius=radius / 1000,
        depth=depth / 1000, location=xyz(x, f, h),
        rotation=(0, pi/2, 0) if side else (pi/2, 0, 0))
    finish(bpy.context.object, paint, bevel)


def plate(x, width, profile, paint, bevel=3):
    verts = [xyz(x + edge * width/2, f, h) for edge in [-1, 1] for f, h in profile]
    n = len(profile)
    faces = [list(range(n)), list(range(n, 2*n))]
    for i in range(n):
        j = (i + 1) % n
        faces.append((i, j, j+n, i+n))
    mesh = bpy.data.meshes.new("Plate")
    mesh.from_pydata(verts, [], faces)
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new("Plate", mesh)
    scene.collection.objects.link(obj)
    bpy.context.view_layer.objects.active = obj
    finish(obj, paint, bevel)


def assembly(name, pivot=(0, 0, 0), parent=None, rough=0.34):
    bpy.ops.object.select_all(action="DESELECT")
    for child in parts:
        child.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    obj = bpy.context.object
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    scene.cursor.location = xyz(*pivot)
    bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
    obj.name = obj.data.name = name
    if parent:
        obj.location -= parent.matrix_world.translation
        obj.parent = parent
    mat = bpy.data.materials.new(name + " Alloy")
    mat.use_nodes = True
    mat.use_backface_culling = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    color = mat.node_tree.nodes.new("ShaderNodeVertexColor")
    color.layer_name = "Finish"
    mat.node_tree.links.new(color.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = 0.64
    obj.data.materials.append(mat)
    parts.clear()
    bpy.context.view_layer.update()
    return obj


def export(name):
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=str(OUT / (name + ".glb")), export_format="GLB",
        use_selection=True, export_vertex_color="ACTIVE", export_animations=False)
    bpy.ops.object.delete()


# Reciprocating breech, two saddle clamps and parallel insulated conductors.
for f in [94, 345]:
    box(107, f, 0, 110, 58, 116, frame, 9)
    for h in [-54, 54]:
        box(122, f, h, 134, 46, 19, steel, 4)
box(187, 182, 0, 151, 358, 174, frame, 20)
plate(208, 138, [(3, 76), (36, 109), (238, 109), (341, 65),
                 (320, -68), (242, -96), (27, -96), (3, -66)], armor, 7)
plate(277, 14, [(43, 77), (210, 77), (298, 41), (264, -48), (53, -48)], black)
for f in range(77, 213, 25):
    box(288, f, 12, 12, 13, 99, armor, 2, -0.24)
for f, h in [(30, 63), (240, 85), (61, -64), (243, -66)]:
    roundel(281, f, h, 10, 10, steel, True, 6)
    roundel(287, f, h, 4, 2, black, True, 6, 0)
for h in [-1, 1]:
    roundel(190, 190, h * 102, 14, 314, black)
    roundel(190, 213, h * 103, 11, 322, copper)
    for f in [95, 262]:
        box(190, f, h * 104, 44, 24, 35, frame, 5)
# Six exposed copper coil packs, armoured guide rails, split muzzle brake.
roundel(205, 503, 0, 51, 363, black, segments=24)
for i in range(6):
    f = 344 + i * 49
    roundel(205, f, 0, 76, 16, armor, segments=16, bevel=3)
    for j in range(3):
        roundel(205, f + 14 + 10*j, 0, 68, 9, copper, segments=20)
for sign in [-1, 1]:
    box(205, 494, sign*73, 98, 390, 40, frame, 7)
    box(205, 478, sign*94, 68, 317, 9, steel)
    box(205, 533, sign*99, 36, 190, 7, black)
    for i in range(3):
        box(205, 347 + i*26, sign*99, 57, 15, 6, amber)
    box(205 + sign*69, 490, 0, 18, 338, 26, frame, 4)
roundel(205, 640, 0, 83, 56, armor, segments=12, bevel=5)
roundel(205, 666, 0, 74, 20, black, segments=12)
roundel(205, 681, 0, 62, 15, steel, segments=12)
roundel(205, 689, 0, 48, 5, black, segments=24)
for sign in [-1, 1]:
    plate(205, 130, [(650, 46*sign), (744, 43*sign), (721, 95*sign), (630, 95*sign)], frame, 5)
    for i in range(3):
        box(205, 663 + i*20, sign*94, 86, 12, 8, black)
    box(205, 728, sign*64, 105, 7, 15, amber, 1, -sign*0.43)
gun = assembly("Rail")
for i in range(6):
    for sign in [-1, 1]:
        box(205 + sign*79, 364 + 49*i, 0, 4, 36, 9, white, 1)
for h in [-1, 1]:
    box(205, 723, h*43, 85, 28, 4, white, 1)
# Recessed emitter on the breech face reads even looking straight down the bore.
roundel(205, 693, 0, 29, 3, white, segments=24)
assembly("Induction", parent=gun)
export("rail_cannon")

# The articulated carrier folds between the two cheeks of a sealed cassette.
for f in [95, 326]:
    box(-104, f, 0, 85, 58, 117, frame, 8)
for x in [-112, -196]:
    plate(x, 25, [(37, -74), (29, 73), (105, 149), (259, 154),
                 (379, 83), (433, 19), (417, -54), (265, -150), (105, -150)], armor, 6)
plate(-212, 16, [(59, -50), (56, 56), (129, 126), (245, 126),
                 (362, 52), (303, -68), (231, -114), (117, -111)], frame, 4)
roundel(-225, 190, 0, 97, 13, black, True, 24)
roundel(-232, 190, 0, 75, 10, armor, True, 24)
roundel(-239, 190, 0, 53, 10, frame, True, 24)
for i in range(6):
    angle = i*pi/3
    roundel(-241, 190+cos(angle)*64, sin(angle)*64, 6, 9, steel, True, 6)
for j in range(3):
    box(-224, 296+j*17, 43, 7, 10, 55, amber, 1, -0.45)
for x in [-199, -108]:
    roundel(x, 411, 0, 43, 34, frame, True)
    roundel(x-17, 411, 0, 28, 9, steel, True)
    roundel(x-22, 411, 0, 17, 9, black, True, 8)
housing = assembly("Cassette")
for x in [-174, -134]:
    plate(x, 11, [(392, 0), (422, 35), (636, 24), (663, 0),
                  (636, -26), (489, -19), (432, -35)], frame)
    box(x-5, 522, 5, 7, 145, 11, steel)
roundel(-154, 411, 0, 21, 69, copper, True)
roundel(-154, 631, 0, 41, 61, armor, True, 24)
arm = assembly("Hinge", (-154, 411, 0), housing)
# Continuous ground edge, no teeth. Slightly asymmetric spindle marks read in motion.
roundel(-154, 631, 0, 154, 1.2, steel, True, 96, 0)
roundel(-154, 631, 0, 152, 6, "090b0f", True, 96, 2.8)
roundel(-154, 631, 0, 121, 7, "14171d", True, 96, 0.45)
roundel(-154, 631, 0, 117, 8, "08090c", True, 96, 0.45)
for x in [-189, -119]:
    roundel(x, 631, 0, 32, 12, black, True, 32)
    roundel(x, 631, 0, 18, 14, steel, True, 8)
    for f in [1, -1]:
        box(x, 631+f*25, 0, 14, 11, 5, amber, 0.6)
for x in [-158, -150]:
    for i in range(3):
        box(x, 699+i*9, 28, 1, 4, 18, "545960", 0, -0.45)
assembly("Disc", (-154, 631, 0), arm, 0.21)
export("folding_saw")

# HK-09F. The spine bolts to Thorax, just behind the shoulder sockets.
# The twin turbine cradles pitch independently about the cross-shaft.
box(0, -247, 222, 302, 224, 564, frame, 28)
plate(0, 217, [(-340, -8), (-420, 86), (-420, 409), (-353, 532),
               (-297, 501), (-290, 4)], armor, 9)
for i in range(6):
    box(0, -424, 150+42*i, 168, 28, 23, black, 3, -0.35)
for sign in [-1, 1]:
    box(sign*117, -372, 212, 24, 59, 419, steel, 4)
    box(sign*171, -302, 217, 37, 110, 541, black, 5)
    for z in (44, 381):
        box(sign*171, -311, z, 51, 125, 32, copper, 3)
    box(sign*306, -334, 331, 315, 173, 172, frame, 15)
    roundel(sign*347, -355, 327, 63, 382, steel, True)
    for x in [223, 397]:
        box(sign*x, -342, 332, 60, 210, 210, armor, 8)
    for z in [219, 451]:
        roundel(sign*316, -343, z, 19, 278, copper, True, 10)
    # Canted stabilizers with clipped tips, a dark inset and a safety band.
    for x, length, z, w, h, color, roll in [
            (346, 184, 615, 96, 695, frame, 0.29),
            (350, 198, 609, 55, 624, armor, 0.29),
            (414, 210, 813, 66, 54, amber, 0.29),
            (438, 195, 895, 99, 59, black, 0.29)]:
        box(sign*x, -445, z, w, length, h, color, 6)
        parts[-1].rotation_euler.y = sign*roll
spine = assembly("Spine")

for sign, side in [(1, "L"), (-1, "R")]:
    x = sign*598
    # Annular variable-area exhaust with bronze cooling rings and shroud.
    for z, radius, height, color in [
            (201, 137, 590, black), (145, 155, 224, frame),
            (85, 158, 22, steel), (20, 144, 42, copper),
            (-7, 153, 21, black), (-31, 148, 28, armor),
            (-54, 134, 15, amber), (-93, 142, 60, frame),
            (-133, 136, 18, steel), (-145, 126, 12, black)]:
        bpy.ops.mesh.primitive_cylinder_add(vertices=16, radius=radius/1000,
            depth=height/1000, location=xyz(x, -355, z))
        finish(bpy.context.object, color, 3)
    # Overlapping petals of the hot section catch the light as it vectors.
    for i in range(12):
        a = i*pi/6
        box(x + 141*cos(a), -355 + 141*sin(a), -94, 11, 53, 64, armor, 2)
        parts[-1].rotation_euler.z = -a
    profile = [(-536, 142), (-535, 483), (-432, 670), (-241, 624),
               (-169, 561), (-169, 292), (-205, 175), (-442, 114)]
    plate(x, 284, profile, armor, 18)
    plate(x+sign*135, 27, [(-510, 235), (-505, 451), (-429, 591),
                           (-227, 534), (-219, 296), (-251, 195)], frame, 5)
    for r, depth, color in [(109, 43, black), (86, 55, steel), (71, 66, frame),
                            (39, 77, copper), (25, 84, black)]:
        roundel(x+sign*139, -355, 327, r, depth, color, True, bevel=2)
    # Two reinforced rails over a raked intake.
    for edge in [-1, 1]:
        plate(x+edge*114, 23, [(-488, 546), (-434, 688), (-231, 642),
                              (-159, 570), (-159, 538), (-416, 588)], frame, 3)
        box(x+edge*114, -275, 638, 19, 67, 11, steel, 1, 0.22)
        roundel(x+edge*117, -174, 325, 11, 18, steel, segments=6)
    for i in range(4):
        box(x, -399+i*34, 665-i*8, 144, 20, 12, black, 1, 0.22)
    # A recessed, louvred intake on each shoulder. Three service marks.
    box(x, -173, 442, 225, 36, 219, black, 9)
    for i in range(5):
        box(x, -148, 365+38*i, 195, 43, 16, frame if i%2 else armor, 2, -0.39)
    box(x, -170, 301, 214, 21, 26, amber, 3)
    for i in range(3):
        box(x+sign*(73-i*32), -169, 249, 16, 23, 41, white, 1, 0.32)
    for z in [286, 312, 338, 364, 390, 416]:
        box(x, -534, z, 181, 24, 15, black, 2, -0.3)
    box(x, -529, 450, 195, 29, 19, amber)
    assembly("Vector"+side, (x, -355, 327), spine)

export("lift_frame")
