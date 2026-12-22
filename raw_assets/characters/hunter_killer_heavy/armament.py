"""HK-12 weapons: the impact hammer and the shoulder autocannon.

Vertex-painted GLBs like the HK-09's, in millimetres at the size they are used:
x to the robot's left, f forward, h up. On the hammer h runs up the haft and f
is the way it strikes; its origin is the left hand's grip.

    tools/blender.sh raw_assets/characters/hunter_killer_heavy/armament.py
"""

from math import cos, pi, sin
from pathlib import Path

import bpy  # Provides bmesh and mathutils when using the standalone bpy wheel.

# isort: split
import bmesh
from mathutils import Matrix, Vector

ROOT = Path(__file__).resolve().parents[3]
OUT = ROOT / "assets/characters/hk12"
BLACK, FRAME, ARMOR, STEEL, BRIGHT = "0d1013", "1c2126", "363d43", "8a9298", "c2c8ca"
RUBBER, COPPER, BRASS, HAZARD, OXIDE, WHITE = "121315", "8a4c2a", "a5803f", "b98a2c", "7a2a16", "c4c3b8"
NEON = (0.10, 0.86, 1.0)
# Gun trunnion on the enlarged chassis, relative to the Thorax joint
MOUNT = Vector((0.402, 0.150, 2.394 - 1.660)) * 1.07
parts = []
edge_tone = 1.28


def xyz(x, f, h):
    return Vector((x, -f, h)) * 0.001


def finish(obj, paint, bevel=0, segments=1):
    if bevel:
        mod = obj.modifiers.new("Milled edge", "BEVEL")
        mod.width = bevel * 0.001
        mod.segments = segments
        mod.limit_method = "ANGLE"
        mod.angle_limit = 0.5
        mod.material = 1
        obj.data.materials.append(None)
        obj.data.materials.append(None)
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.modifier_apply(modifier=mod.name)
    mesh = obj.data
    colors = mesh.color_attributes.new(name="Finish", type="BYTE_COLOR", domain="CORNER")
    rgb = [int(paint[i : i + 2], 16) / 255 for i in (0, 2, 4)]
    for poly in mesh.polygons:
        # Worn, bare edges
        tone = [min(1, c * edge_tone + 0.10) for c in rgb] if poly.material_index else rgb
        for i in poly.loop_indices:
            colors.data[i].color_srgb = (*tone, 1)
    mesh.materials.clear()
    parts.append(obj)
    return obj


def mesh_of(verts, faces, paint, bevel, name="Casting"):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    return finish(obj, paint, bevel)


def prism(rings, paint, bevel=2):
    """Rings of (x, f, h) points, capped at both ends."""
    n = len(rings[0])
    verts = [xyz(*p) for ring in rings for p in ring]
    faces = [tuple(range(n)), tuple(range((len(rings) - 1) * n, len(rings) * n))]
    for k in range(len(rings) - 1):
        faces += [(k * n + i, k * n + (i + 1) % n, (k + 1) * n + (i + 1) % n, (k + 1) * n + i) for i in range(n)]
    return mesh_of(verts, faces, paint, bevel)


def box(x, f, h, w, length, height, paint, bevel=2, pitch=0.0, yaw=0.0):
    obj = prism(
        [
            [(sx * w / 2, sf * length / 2, sh * height / 2) for sx, sf in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
            for sh in (-1, 1)
        ],
        paint,
        bevel,
    )
    obj.data.transform(Matrix.Translation(xyz(x, f, h)) @ Matrix.Rotation(yaw, 4, "Z") @ Matrix.Rotation(pitch, 4, "X"))
    return obj


def plate(x, width, profile, paint, bevel=3):
    """A profile in (f, h), extruded sideways."""
    return prism([[(x + s * width / 2, f, h) for f, h in profile] for s in (-1, 1)], paint, bevel)


AXES = {"x": ((0, 1, 0), (0, 0, 1), (1, 0, 0)), "f": ((1, 0, 0), (0, 0, 1), (0, 1, 0)), "h": ((1, 0, 0), (0, 1, 0), (0, 0, 1))}


def turned(x, f, h, profile, paint, axis="f", segments=16, bevel=1.5, twist=0.0, squash=1.0):
    """A lathe profile of (along, radius) about one axis."""
    u, v, w = (Vector(a) for a in AXES[axis])
    at = Vector((x, f, h))
    rings = [
        [
            at + w * t + (u * cos(a) + v * sin(a) * squash) * r
            for a in (twist + 2 * pi * i / segments for i in range(segments))
        ]
        for t, r in profile
    ]
    return prism(rings, paint, bevel)


def rod(x, f, h, radius, depth, paint, axis="f", segments=16, bevel=1.5, twist=0.0):
    return turned(x, f, h, [(-depth / 2, radius), (depth / 2, radius)], paint, axis, segments, bevel, twist)


def pipe(points, radius, paint, sides=6):
    pts = [Vector(p) for p in points]
    rings = []
    for i, p in enumerate(pts):
        w = (pts[min(i + 1, len(pts) - 1)] - pts[max(0, i - 1)]).normalized()
        u = w.cross(Vector((0.3, 0.1, 1) if abs(w.z) < 0.9 else (1, 0.2, 0))).normalized()
        v = w.cross(u)
        rings.append([p + (u * cos(2 * pi * k / sides) + v * sin(2 * pi * k / sides)) * radius for k in range(sides)])
    return prism(rings, paint, 0)


def assembly(name, pivot=(0, 0, 0), parent=None, rough=0.36, metal=0.72, glow=False):
    bpy.ops.object.select_all(action="DESELECT")
    for child in parts:
        child.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    if len(parts) > 1:
        bpy.ops.object.join()
    obj = bpy.context.view_layer.objects.active
    obj.data.transform(Matrix.Translation(-xyz(*pivot)))
    obj.name = obj.data.name = name
    obj.location = xyz(*pivot)
    if parent:
        obj.location -= parent.matrix_world.translation
        obj.parent = parent
    mat = bpy.data.materials.new(name + " Alloy")
    mat.use_backface_culling = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if glow:
        bsdf.inputs["Base Color"].default_value = (*[c * 0.2 for c in NEON], 1)
        bsdf.inputs["Emission Color"].default_value = (*NEON, 1)
        bsdf.inputs["Emission Strength"].default_value = 7
    else:
        color = mat.node_tree.nodes.new("ShaderNodeVertexColor")
        color.layer_name = "Finish"
        mat.node_tree.links.new(color.outputs["Color"], bsdf.inputs["Base Color"])
        bsdf.inputs["Roughness"].default_value = rough
        bsdf.inputs["Metallic"].default_value = metal
    obj.data.materials.append(mat)
    parts.clear()
    bpy.context.view_layer.update()
    print(name, sum(len(p.vertices) - 2 for p in obj.data.polygons), "triangles")
    return obj


def octagon(w, d, c):
    a, b = w / 2, d / 2
    return [(-a + c, -b), (a - c, -b), (a, -b + c), (a, b - c), (a - c, b), (-a + c, b), (-a, b - c), (-a, -b + c)]


def hammer():
    """1.75 m of haft and a 0.66 m head: a rock-breaker's impact block with a
    capacitor bank and two thrusters on the back of it."""
    top = 1306
    # Haft: a flanged tube between two rubber grips, armoured below the head
    rod(0, 0, 420, 33, 1420, FRAME, "h", 12, 2)
    for h, length in [(-20, 300), (640, 330)]:
        rod(0, 0, h, 40, length, RUBBER, "h", 12, 2)
        for i in range(int(length / 30) - 1):
            rod(0, 0, h - length / 2 + 30 * (i + 1), 42.5, 13, BLACK, "h", 12, 1)
        for end in (-1, 1):
            rod(0, 0, h + end * (length / 2 + 14), 47, 27, STEEL, "h", 12, 3)
            rod(0, 0, h + end * (length / 2 + 33), 41, 12, BLACK, "h", 12, 1)
    # Counterweight and a breaching spike under it
    turned(0, 0, -300, [(0, 44), (26, 58), (84, 58), (104, 44)], ARMOR, "h", 8, 4, pi / 8)
    rod(0, 0, -250, 60, 14, STEEL, "h", 8, 2, pi / 8)
    turned(0, 0, -398, [(0, 7), (70, 28), (100, 38)], BRIGHT, "h", 8, 1.5, pi / 8)
    # Power conduits, clamped at three points
    for side in (-1, 1):
        pipe([(side * 22, -34, 182), (side * 27, -45, 236), (side * 27, -45, 402), (side * 22, -34, 460)], 9, BLACK)
        pipe([(side * 24, -38, 836), (side * 33, -56, 900), (side * 47, -74, 1010), (side * 52, -96, 1130)], 11, BLACK)
    for h in (250, 325, 395):
        box(0, -20, h, 84, 78, 20, STEEL, 3)
    plate(0, 62, [(28, 214), (46, 250), (46, 392), (28, 430), (12, 430), (12, 214)], ARMOR, 4)
    # Socket: gusset plates tie the haft into the block
    prism([[(x, f, 838) for x, f in octagon(92, 92, 22)], [(x, f, 1000) for x, f in octagon(112, 130, 26)],
           [(x, f, 1140) for x, f in octagon(168, 236, 36)]], ARMOR, 5)
    for side in (-1, 1):
        plate(side * 76, 17, [(-34, 902), (34, 902), (112, 1100), (112, 1152), (-122, 1152), (-122, 1100)], STEEL, 3)
        for f, h in [(0, 948), (62, 1108), (-70, 1108)]:
            rod(side * 87, f, h, 10, 9, BRIGHT, "x", 6, 1)
    # Block. Everything on it is mirrored about the haft
    body = [(-168, 1168), (-134, 1134), (120, 1134), (156, 1170), (156, 1442), (120, 1478), (-134, 1478), (-168, 1444)]
    plate(0, 214, body, FRAME, 7)
    for side in (-1, 1):
        cheek = [(-146, 1196), (-112, 1160), (96, 1160), (132, 1196), (132, 1416), (96, 1452), (-112, 1452), (-146, 1416)]
        plate(side * 122, 40, cheek, ARMOR, 6)
        # Capacitor window, framed. The neon sits inside this recess
        for dh in (-1, 1):
            box(side * 145, -8, top + dh * 78, 20, 190, 26, STEEL, 4)
        for f in (-112, 96):
            box(side * 145, f, top, 20, 26, 178, STEEL, 4)
        for k in range(4):
            box(side * 146, -80 + k * 48, top, 9, 9, 122, BLACK, 1.5, 0.5)
        for f, h in [(-118, 1186), (104, 1186), (-118, 1426), (104, 1426)]:
            rod(side * 144, f, h, 11, 11, BRIGHT, "x", 6, 1.5)
        # Hazard flashes on the lower corner
        for k in range(3):
            box(side * 143, -44 + k * 34, 1186, 4, 15, 34, HAZARD, 0.6, 0.55)
    plate(0, 150, [(-120, 1470), (-96, 1508), (84, 1508), (108, 1470)], ARMOR, 6)
    for k in range(5):
        box(0, -72 + k * 34, 1509, 104, 13, 13, BLACK, 2)
    # Anvil: stepped collar, hex tungsten face with a waffle of studs
    turned(0, 150, top, [(0, 158), (34, 170), (72, 170), (92, 146)], STEEL, "f", 8, 5, pi / 8)
    turned(0, 236, top, [(0, 122), (46, 122)], BLACK, "f", 12, 2)
    turned(0, 268, top, [(0, 150), (22, 184), (104, 184), (132, 158)], ARMOR, "f", 6, 8, pi / 6)
    turned(0, 392, top, [(0, 152), (30, 146), (40, 132)], BRIGHT, "f", 6, 4, pi / 6)
    for i in range(-2, 3):
        for j in range(-2, 3):
            x, h = j * 46 + (23 if i % 2 else 0), i * 40
            if abs(h) * 0.58 + abs(x) < 118 and abs(h) < 100:
                turned(x, 430, top + h, [(0, 21), (17, 9)], STEEL, "f", 4, 1.5, pi / 4)
    for k in range(6):
        a = pi / 6 + k * pi / 3
        box(172 * cos(a) * 0.97, 320, top + 172 * sin(a) * 0.97, 30, 62, 30, STEEL, 4)
    # Thrusters: twin bells and a stack of cooling fins
    box(0, -190, top, 196, 56, 250, FRAME, 8)
    for k in range(5):
        box(0, -196, top - 104 + k * 52, 236, 46, 15, STEEL, 3)
    for dh in (-1, 1):
        at = top + dh * 78
        turned(0, -212, at, [(0, 62), (-28, 72), (-62, 58), (-84, 62), (-140, 84), (-148, 80), (-120, 52)], ARMOR, "f", 14, 2)
        rod(0, -248, at, 76, 16, COPPER, "f", 14, 3)
        rod(0, -338, at, 85, 13, STEEL, "f", 14, 3)
        for side in (-1, 1):
            pipe([(side * 92, -150, at + dh * 40), (side * 108, -214, at + dh * 34), (side * 78, -270, at + dh * 8)], 10, COPPER)
    # A back-spike between the bells, for the return stroke
    prism([[(-36, -210, top - 30), (36, -210, top - 30), (36, -210, top + 30), (-36, -210, top + 30)],
           [(-24, -300, top - 18), (24, -300, top - 18), (24, -300, top + 18), (-24, -300, top + 18)],
           [(-3, -392, top - 3), (3, -392, top - 3), (3, -392, top + 3), (-3, -392, top + 3)]], BRIGHT, 2)
    block = assembly("Hammer")
    # Neon, one mesh with its own material: windows, anvil ring, haft and bells
    for side in (-1, 1):
        box(side * 141, -8, top, 6, 184, 130, WHITE, 0)
        box(side * 145, 118, top, 6, 7, 214, WHITE, 0)
        box(side * 145, -134, top, 6, 7, 214, WHITE, 0)
        box(side * 32.5, 27, 322, 5, 41, 172, WHITE, 0)
    turned(0, 250, top, [(0, 126), (12, 126)], WHITE, "f", 12, 0)
    for h in (150, 458, 822):
        rod(0, 0, h, 37, 7, WHITE, "h", 12, 0)
    for dh in (-1, 1):
        turned(0, -300, top + dh * 78, [(0, 48), (-6, 48)], WHITE, "f", 14, 0)
    assembly("Core", parent=block, glow=True)
    return block


def cannon():
    """20 mm chain gun on a two-axis mount. The turret ring is the origin."""
    # Slew ring, yoke and feed chute
    turned(0, 0, 0, [(0, 100), (22, 100), (30, 90)], STEEL, "h", 20, 2)
    turned(0, 0, 26, [(0, 84), (34, 78)], FRAME, "h", 12, 3)
    for k in range(10):
        a = k * pi / 5
        rod(88 * cos(a), 88 * sin(a), 30, 7, 10, BRIGHT, "h", 6, 1)
    for side in (-1, 1):
        plate(side * 88, 24, [(-72, 34), (70, 34), (62, 126), (34, 222), (-34, 222), (-66, 126)], ARMOR, 6)
        plate(side * 101, 10, [(-44, 56), (44, 56), (38, 120), (-40, 120)], BLACK, 3)
        rod(side * 100, 0, 176, 38, 26, STEEL, "x", 14, 3)
        rod(side * 113, 0, 176, 22, 12, BLACK, "x", 8, 2)
    box(0, 0, 52, 158, 120, 22, FRAME, 4)
    pipe([(26, -196, -70), (28, -200, 24), (34, -176, 104), (40, -112, 158), (40, -40, 172)], 44, BLACK, 8)
    chute = [(26, -196, -60), (27, -202, -14), (29, -201, 32), (32, -188, 76), (36, -160, 116), (39, -122, 148)]
    for x, f, h in chute:
        box(x, f, h, 104, 66, 15, STEEL, 3, 0.1 + max(0, h - 20) * 0.007)
    yoke = assembly("Turret")
    # Receiver. h is measured from the trunnion axis at 176
    z = 176
    plate(0, 122, [(-250, z - 46), (-262, z + 30), (-214, z + 74), (150, z + 74), (212, z + 44), (212, z - 58), (120, z - 74), (-190, z - 74)], FRAME, 8)
    for side in (-1, 1):
        plate(side * 66, 18, [(-206, z - 30), (-214, z + 24), (-180, z + 54), (118, z + 54), (170, z + 26), (170, z - 40), (92, z - 54), (-160, z - 54)], ARMOR, 5)
        for k in range(4):
            box(side * 76, -168 + k * 24, z + 10, 7, 11, 46, BLACK, 1.5, -0.35)
        for f, h in [(144, 14), (144, -32), (-30, 42), (78, 42)]:
            rod(side * 77, f, z + h, 7, 7, BRIGHT, "x", 6, 1)
    box(77, 98, z + 4, 8, 58, 14, HAZARD, 1)
    # Chain drive motor, ejection port, top cover and carrying lugs
    rod(-96, -150, z - 12, 42, 176, ARMOR, "f", 12, 5)
    rod(-96, -246, z - 12, 33, 20, STEEL, "f", 12, 3)
    for k in range(5):
        rod(-96, -206 + k * 27, z - 12, 44.5, 8, BLACK, "f", 12, 1)
    plate(0, 96, [(-196, z + 70), (-178, z + 98), (96, z + 98), (130, z + 70)], ARMOR, 5)
    for k in range(6):
        box(0, -150 + k * 26, z + 99, 62, 11, 7, BLACK, 1)
    box(-68, 40, z + 26, 12, 92, 40, BLACK, 2)
    # Fire-control box: a day lens, a rangefinder and a shade over both
    box(-20, 118, z + 128, 128, 132, 62, FRAME, 8)
    box(-20, 116, z + 163, 142, 156, 13, ARMOR, 4)
    for x, r in [(-46, 25), (16, 17)]:
        turned(x, 180, z + 126, [(0, r + 7), (18, r + 7), (18, r), (6, r)], STEEL, "f", 16, 1.5)
        rod(x, 184, z + 126, r - 1, 6, BLACK, "f", 16, 0)
    # Cooling jacket, fixed: the barrel slides inside it
    turned(0, 206, z, [(0, 70), (24, 70), (40, 58)], STEEL, "f", 12, 3)
    for k in range(4):
        a = pi / 4 + k * pi / 2
        rod(52 * cos(a), 386, z + 52 * sin(a), 9, 316, FRAME, "f", 6, 1.5)
    for f in (284, 372, 460, 540):
        turned(0, f, z, [(-11, 66), (11, 66)], ARMOR, "f", 12, 3)
    # Recuperators
    for side in (-1, 1):
        rod(side * 40, 268, z - 72, 17, 196, BLACK, "f", 10, 3)
        rod(side * 40, 392, z - 72, 10, 70, BRIGHT, "f", 10, 1.5)
        box(side * 40, 424, z - 60, 26, 20, 46, STEEL, 3)
    cradle = assembly("Cradle", (0, 0, z), yoke)
    turned(0, 214, z, [(0, 44), (240, 42), (252, 30), (640, 27)], BLACK, "f", 16, 2)
    for k in range(7):
        rod(0, 560 + k * 17, z, 34, 8, FRAME, "f", 12, 1.5)
    # Slotted double-baffle brake
    turned(0, 800, z, [(0, 32), (12, 44), (52, 44), (60, 33)], STEEL, "f", 8, 3, pi / 8)
    turned(0, 872, z, [(0, 33), (10, 48), (58, 48), (70, 40)], STEEL, "f", 8, 3, pi / 8)
    rod(0, 866, z, 31, 30, BLACK, "f", 12, 1)
    for f in (832, 906):
        for side in (-1, 1):
            box(side * 40, f, z, 20, 22, 42, BLACK, 2)
    rod(0, 944, z, 19, 6, "020202", "f", 14, 0)
    assembly("Barrel", (0, 214, z), cradle)
    # Lens glass: red like the optic, dead when the power goes
    for x, r in [(-46, 22), (16, 14)]:
        turned(x, 189, z + 126, [(0, r), (5, r * 0.6)], WHITE, "f", 16, 0)
    lens = assembly("Lens", (0, 0, z), cradle, glow=True)
    bsdf = lens.data.materials[0].node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Emission Color"].default_value = (1, 0.05, 0.01, 1)
    bsdf.inputs["Base Color"].default_value = (0.3, 0.01, 0, 1)
    return yoke


def export(name, build):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    build()
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=str(OUT / (name + ".glb")), export_format="GLB",
        use_selection=True, export_vertex_color="ACTIVE", export_animations=False)


def stage(sc):
    """Preview: hang both weapons on the posed rig."""
    rig = bpy.data.objects["Chassis"]
    for build, bone, offset in [(hammer, "Hammer", Vector()), (cannon, "Thorax", MOUNT)]:
        carrier = bpy.data.objects.new(bone + " mount", None)
        sc.collection.objects.link(carrier)
        follow = carrier.constraints.new("COPY_TRANSFORMS")
        follow.target, follow.subtarget = rig, bone
        weapon = build()
        weapon.parent = carrier
        weapon.location = offset


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    export("impact_hammer", hammer)
    export("autocannon", cannon)
