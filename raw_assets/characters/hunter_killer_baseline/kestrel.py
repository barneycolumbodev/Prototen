"""HK-09K conversion kit. Run with Blender 5.2 bpy from the project root.
Dimensions are mm in the chassis bind pose, +X left, +Y up, +Z forward in
Godot. Each articulation is a single faceted, vertex-painted alloy casting.
"""
from math import cos, pi, sin, tau
from pathlib import Path

import bpy
import bmesh
from mathutils import Vector

OUT = Path("assets/characters/hk09").resolve()
bpy.ops.wm.read_factory_settings(use_empty=True)
ink, carbon, frame, armor, alloy, chrome = "090e13", "1b2026", "313842", "505963", "878f95", "ccd3d2"
hazard, copper, ceramic, lamp = "f96717", "a0441a", "d2cfc0", "ffbd01"
vertices, faces, colors = [], [], []


def skin(rows, paint):
    """Join successive cross-sections, with a separate finish on each bevel."""
    start, n = len(vertices), len(rows[0])
    for row in rows:
        vertices.extend(Vector((x, -z, y)) * .001 for x, y, z in row)
    if isinstance(paint, str):
        paint = [paint] * (len(rows)-1)
    for i, tint in enumerate(paint):
        a = start + n*i
        for j in range(n):
            b, c = a+j, a+(j+1) % n
            faces.append((b, c, c+n, b+n))
            colors.append(tint)
    end = start + (len(rows)-1)*n
    faces.extend([tuple(range(a, a+n)) for a in (start, end)])
    colors.extend((paint[0], paint[-1]))


def tube(x, y, z, profile, paint, vertical=False, n=16):
    rows = []
    for length, r in profile:
        row = []
        for i in range(n):
            angle = tau*(i+.5)/n
            p, q = r*cos(angle), r*sin(angle)
            row.append((x+p, y+length, z+q) if vertical else (x+p, y+q, z+length))
        rows.append(row)
    skin(rows, paint)


def slab(x, y, z, w, h, d, paint, cut=0):
    u, v, k = w/2, h/2, cut
    outline = [(-u+k, v), (u-k, v), (u, v-k), (u, -v+k),
               (u-k, -v), (-u+k, -v), (-u, -v+k), (-u, v-k)]
    if not cut:
        outline = outline[::2]
    skin([[(x+a, y+b, z+c) for a, b in outline] for c in (-d/2, d/2)], paint)


def panel(side, sections, paint):
    """Cranked airfoil. Rows specify span, height, chord limits and thickness."""
    rows = []
    for x, y, front, rear, thick in sections:
        b = min((front-rear)*.2, thick*.6)
        rows.append([(side*x, y+t*thick, z) for t, z in
                     [(.08, front), (.5, front-b), (.5, rear+b), (.07, rear),
                      (-.07, rear), (-.5, rear+b), (-.5, front-b), (-.08, front)]])
    skin(rows, paint)


def part(name, pivot=(0, 0, 0), parent=None):
    mesh = bpy.data.meshes.new(name)
    x, y, z = pivot
    at = Vector((x, -z, y)) * .001
    mesh.from_pydata([v-at for v in vertices], [], faces)
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bm.to_mesh(mesh)
    bm.free()
    attr = mesh.color_attributes.new(name="Finish", type="BYTE_COLOR", domain="CORNER")
    for poly, color in zip(mesh.polygons, colors):
        rgb = [int(color[i:i+2], 16)/255 for i in (0, 2, 4)]
        for i in poly.loop_indices:
            attr.data[i].color_srgb = (*rgb, 1)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj.parent = parent
    obj.location = at - parent.matrix_world.translation if parent else at
    bpy.context.view_layer.update()
    vertices.clear()
    faces.clear()
    colors.clear()
    mesh.calc_loop_triangles()
    print(name, len(mesh.loop_triangles), "triangles")
    return obj


def export(name):
    bpy.ops.export_scene.gltf(filepath=str(OUT / (name + ".glb")), export_format="GLB",
                              export_vertex_color="ACTIVE", export_animations=False)
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete()


# Dorsal fuel spine, bus bars and titanium shoulder trunnions.
slab(0, 2130, -302, 473, 636, 310, frame, 75)
slab(0, 2110, -464, 282, 528, 46, ink, 47)
for y in range(1930, 2340, 50):
    slab(0, y, -492, 218, 18, 43, armor, 6)
for s in (-1, 1):
    tube(s*167, 2100, -455, [(-218, 28), (219, 28)], copper, True, 8)
    slab(s*324, 2270, -321, 307, 184, 267, carbon, 49)
    tube(s*382, 2270, -321, [(-146, 101), (-130, 117), (129, 117), (145, 101)],
         [alloy, frame, alloy], True, 12)
part("Yoke")

for s, suffix in ((1, "L"), (-1, "R")):
    # Separated leading slat, load spar, elevon and tip fence.
    panel(s, [(338, 2280, -135, -525, 154), (812, 2450, 102, -680, 182),
              (1230, 2570, -60, -816, 146), (2170, 2830, -745, -1000, 52)],
          [frame, armor, frame])
    panel(s, [(465, 2378, -76, -528, 32), (820, 2550, 59, -621, 46),
              (1165, 2644, -65, -541, 34)], [carbon, frame])
    panel(s, [(545, 2345, -33, -139, 135), (820, 2457, 163, 76, 151),
              (1230, 2579, -6, -93, 112), (2160, 2833, -685, -765, 49)],
          [alloy, alloy, carbon])
    panel(s, [(1210, 2554, -819, -1026, 82), (1700, 2695, -919, -1083, 63),
              (2008, 2780, -989, -1080, 39)], [carbon, frame])
    panel(s, [(1300, 2599, -61, -239, 128), (1740, 2721, -371, -562, 99),
              (1962, 2782, -530, -626, 71)], [frame, armor])
    for x, width, shade in [(1510, 112, hazard), (1640, 32, ceramic), (1691, 32, ceramic)]:
        panel(s, [(a, 2576+(a-1230)*.276, 1-(a-1230)*.723, -845-(a-1230)*.19,
                   160-(a-1230)*.104) for a in (x, x+width)], shade)
    panel(s, [(2070, 2795, -653, -1015, 86), (2195, 2850, -711, -1041, 81),
              (2285, 3098, -1004, -1198, 47), (2294, 3124, -1034, -1215, 39)],
          [carbon, frame, hazard])
    slab(s*2161, 2830, -676, 74, 28, 39, lamp, 9)
    for x in [780, 1180]:
        slab(s*x, 2342, -291, 128, 252, 378, frame, 36)
        tube(s*x, 2325, -291, [(-218, 69), (220, 69), (234, 54), (238, 32)],
             [carbon, alloy, ink], n=12)
    wing = part("Wing"+suffix, (s*382, 2270, -321))

    # Vectoring turbines. Tapered ceramic petals, hot lip and dark intake.
    x, y, z = s*1020, 2250, -291
    tube(x, y, z, [(-434, 164), (-405, 168), (-315, 207), (-302, 207), (-278, 175),
                   (-238, 175), (-199, 213), (138, 213), (162, 221), (320, 221),
                   (359, 194), (370, 176), (371, 162)],
         [alloy, carbon, chrome, armor, copper, ink, frame, alloy, carbon, frame, alloy, ink], True, 20)
    for i in range(12):
        a = tau*i/12
        def section(height, radius, length):
            return [(x+r*cos(b), y+height, z+r*sin(b))
                    for b, r in [(a-.20, radius), (a+.20, radius),
                                 (a+.20, radius+length), (a-.20, radius+length)]]
        skin([section(-466, 154, 13), section(-322, 198, 20)], armor if i % 2 else frame)
        skin([section(-194, 205, 17), section(114, 205, 17)], armor if i % 3 else carbon)
    tube(x, y, z, [(-465, 148), (-449, 155)], lamp, True)
    tube(x, y, z, [(-477, 119), (-467, 129)], ink, True)
    tube(x, y, z, [(-483, 78), (-479, 94)], lamp, True)
    for h, r, tint in [(-252, 182, hazard), (35, 226, hazard), (74, 226, ceramic)]:
        tube(x, y, z, [(h, r), (h+19, r)], tint, True, 20)
    part("Engine"+suffix, (x, y, z), wing)

    # Outboard tri-cell revolver behind an octagonal blast skirt.
    x, y, z = s*1425, 2390, -350
    slab(x, 2568, -433, 163, 234, 327, carbon, 33)
    slab(x, y, z-38, 360, 340, 720, frame, 94)
    slab(x, y, z+290, 398, 378, 92, alloy, 113)
    slab(x, y, z+335, 376, 356, 31, ink, 104)
    for offset in (-322, 166):
        slab(x, y, z+offset, 385, 365, 46, carbon, 99)
        slab(x, y, z+offset+16, 389, 369, 11, hazard, 100)
    for dx, dy in [(0, 83), (-89, -65), (89, -65)]:
        tube(x+dx, y+dy, z, [(340, 88), (376, 88), (386, 80), (388, 73),
                              (390, 66), (395, 56), (416, 49), (459, 21), (465, 15)],
             [armor, chrome, hazard, ink, ink, copper, ceramic, lamp], n=12)
    part("Pod"+suffix, (x, y, z), wing)

export("kestrel")

# Origin at the centre of the projectile. Ceramic nose and four swept fins.
tube(0, 0, 0, [(-405, 55), (-344, 74), (-294, 74), (-278, 72), (87, 72), (126, 72),
               (180, 72), (203, 72), (258, 64), (398, 28), (422, 17)],
     [ink, armor, alloy, ceramic, hazard, frame, hazard, carbon, ceramic, lamp], n=12)
for s in (-1, 1):
    panel(s, [(54, 0, -85, -345, 24), (177, 0, -300, -371, 10)], frame)
    skin([[(-9, s*y, front), (9, s*y, front), (9, s*y, back), (-9, s*y, back)]
          for y, front, back in [(54, -85, -345), (177, -300, -371)]], frame)
part("Missile")
export("kestrel_missile")
