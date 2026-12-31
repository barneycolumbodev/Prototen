"""Rebuild the four Blender concept views from layout.json, outside the game.

Run with tools/blender.sh docs/spin-cycle/render_study.py from the project root.
Use a background process. This study starts from a new, empty Blender scene.
"""

import json
import math
from math import pi
from pathlib import Path

import bpy
from mathutils import Vector

if not bpy.app.background:
    raise RuntimeError("Run this study in background mode.")

here = Path(__file__).resolve().parent
root = here.parents[1]
out = root / "screenshots" / "spin-cycle"
out.mkdir(parents=True, exist_ok=True)
(out / ".gdignore").touch()
data = json.loads((here / "layout.json").read_text(encoding="utf-8"))
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.render.engine = 'CYCLES'
scene.cycles.samples = 9
scene.cycles.max_bounces = 4
scene.cycles.diffuse_bounces = 3
scene.cycles.use_denoising = True
scene.render.resolution_percentage = 100
scene.render.resolution_x = 1280
scene.render.resolution_y = 640
scene.render.image_settings.file_format = 'PNG'
scene.render.threads_mode = 'FIXED'
scene.render.threads = 4
scene.view_settings.view_transform = 'AgX'
scene.view_settings.look = 'AgX - Medium High Contrast'
scene.view_settings.exposure = 0


def mat(n, c, metal=0, rough=0.48, glow=0):
    color = [(int(c[i:i + 2], 16) / 255) ** 2.2 for i in range(0, 6, 2)] + [1]
    m = bpy.data.materials.new(n)
    m.use_nodes = True
    p = m.node_tree.nodes.get('Principled BSDF')
    p.inputs['Base Color'].default_value = color
    p.inputs['Roughness'].default_value = rough
    p.inputs['Metallic'].default_value = metal
    if glow:
        p.inputs['Emission Color'].default_value = color
        p.inputs['Emission Strength'].default_value = glow
    return m


# Enamel, timber carts, safety stripes and dark glass.
mint = mat('milk', 'DFE5D8', 0.08)
grey = mat('wall', '9BA8A6')
teal = mat('teal', '147577', 0.2, 0.38)
aqua = mat('panel', '5CAFA4', 0.4, 0.37)
yellow = mat('sun', 'FF9F24', 0.25, 0.37)
orange = mat('orange', 'E55118', 0.24)
red = mat('target', 'EA491E', 0, 0.45, 0.16)
dark = mat('black', '14252F', 0.3)
gr = mat('tire', '19242A')
steel = mat('chrome', 'C9DBDB', 0.86, 0.24)
steel2 = mat('dull', '687888', 0.55, 0.39)
lamp = mat('strip', 'FFF8E9', 0, 0.4, 10)
glow = mat('lamp', 'B0FFEB', 0, 0.4, 3)
glass = mat('glass', '102731', 0.39, 0.16)
ply = mat('birch', 'D69A52', 0, 0.67)
floor = mat('resin', '64797F', 0.13, 0.33)
ft = bpy.data.fonts.load(str(root / 'assets/ui/type/BarlowSemiCondensed-Bold.ttf'))
# Separate meshes by material so each instance shares the same material slot.
unit = {}


def add(me, m, pos=(0, 0, 0), sc=(1, 1, 1), rot=(0, 0, 0)):
    o = bpy.data.objects.new('element', me)
    scene.collection.objects.link(o)
    o.location = pos
    o.scale = sc
    o.rotation_euler = rot
    if not me.materials:
        me.materials.append(m)
    return o


def box(x, y, z, u, v, w, m, az=0):
    if ('b', m) not in unit:
        mesh = bpy.data.meshes.new('box')
        vertices = [(i, j, k) for i in (-0.5, 0.5) for j in (-0.5, 0.5) for k in (-0.5, 0.5)]
        faces = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6),
                 (0, 2, 6, 4), (1, 5, 7, 3)]
        mesh.from_pydata(vertices, [], faces)
        unit['b', m] = mesh
    return add(unit['b', m], m, (x, y, z), (u, v, w), (0, 0, az))


def disc(x, y, z, r, length, m, axis='x'):
    if ('d', m) not in unit:
        me = bpy.data.meshes.new('cyl')
        N = 48
        ring = [(math.cos(i * 2 * pi / N), math.sin(i * 2 * pi / N)) for i in range(N)]
        vertices = [(u, v, k) for k in (-0.5, 0.5) for u, v in ring]
        faces = [(i, (i + 1) % N, (i + 1) % N + N, i + N) for i in range(N)]
        faces.extend([tuple(reversed(range(N))), tuple(range(N, N * 2))])
        me.from_pydata(vertices, [], faces)
        unit['d', m] = me
    return add(unit['d', m], m, (x, y, z), (r, r, length), {'x': (0, pi / 2, 0), 'y': (pi / 2, 0, 0), 'z': (0, 0, 0)}[axis])


def label(t, x, y, z, size, m=mint, ang=0):
    me = bpy.data.curves.new('letter', 'FONT')
    me.body = t
    me.font = ft
    me.size = size
    me.align_x = 'CENTER'
    me.align_y = 'CENTER'
    add(me, m, (x, y, z), rot=(pi / 2, 0, ang))


def light(x, y, z, w, h, p, c):
    a = bpy.data.lights.new('area', 'AREA')
    a.shape = 'RECTANGLE'
    a.size = w
    a.size_y = h
    a.energy = p
    a.color = c
    obj = bpy.data.objects.new('lamp', a)
    scene.collection.objects.link(obj)
    obj.location = (x, y, z)


def machine(n, x, y, u, v):
    box(x, y, 1.7, u - 0.06, v - 0.06, 3.4, dark)
    accent = orange if n == '01' else teal if n == '02' else aqua
    for side in [-1, 1]:
        xx = x + side * (u / 2 - 0.026)
        for i in range(4):
            yy = y + v * ((i + 0.5) / 4 - 0.5)
            box(xx, yy, 1.72, 0.05, v * 0.25 - 0.038, 3.12, mint)
            box(xx + side * 0.028, yy, 2.79, 0.012, v * 0.25 - 0.04, 0.53, accent)
            box(xx + side * 0.028, yy, 0.39, 0.012, v * 0.25 - 0.04, 0.38, steel2)
            for k in range(4):
                box(xx + side * 0.04, yy, 0.3 + k * 0.055, 0.01, v * 0.18, 0.015, dark)
            for j, (r, ma) in enumerate([(0.825, steel2), (0.8, steel), (0.73, dark), (0.685, steel), (0.64, glass)]):
                disc(xx + side * (0.04 + 0.018 * j), yy, 1.55, r, 0.04, ma)
            box(xx + side * 0.08, yy + 0.68, 1.55, 0.16, 0.07, 0.45, steel)
            box(xx + side * 0.055, yy, 2.79, 0.048, 0.68, 0.32, dark)
            box(xx + side * 0.084, yy + 0.105, 2.79, 0.015, 0.28, 0.15, glow)
            for j in range(3):
                disc(xx + side * 0.1, yy - 0.225, 2.7 + 0.09 * j, 0.029, 0.02, [orange, glow, yellow][j])
            label(n + '-' + str(i + 1), xx + side * 0.05, yy - 0.64, 2.79, 0.145, mint, side * pi / 2)
        yy = y + side * (v / 2 - 0.025)
        box(x, yy, 1.72, u - 0.07, 0.05, 3.21, accent)
        box(x, yy + 0.027 * side, 0.77, u - 0.07, 0.008, 0.055, yellow)
        for j in range(8):
            box(x, yy + 0.04 * side, 0.205 + 0.055 * j, u * 0.7, 0.03, 0.022, dark)
        label(n, x, yy + 0.04 * side, 2.03, 1.35, mint, pi if side > 0 else 0)
        label('W A S H', x, yy + 0.04 * side, 2.77, 0.265, mint, pi if side > 0 else 0)
        box(x, yy + 0.04 * side, 3.1, u * 0.74, 0.04, 0.046, glow)
        box(x, yy + 0.04 * side, 1.265, u * 0.26, 0.025, 0.065, yellow)
        disc(x + side * 0.34, y, 3.54, 0.08, v - 0.6, steel, 'y')
        disc(x + side * 0.34, y + 2 * side, 4.66, 0.096, 2.25, orange if side == 1 else teal, 'z')
        disc(x + side * 0.34, y + 2 * side, 4.2, 0.13, 0.18, steel, 'z')
        box(x + side * (u / 2 + 0.3), y, 0.004, 0.075, v + 0.6, 0.006, yellow)
    box(x, y, 3.36, u, v, 0.08, steel2)


def cart(x, y, u, v):
    box(x, y, 0.57, u - 0.03, v - 0.03, 0.84, ply)
    box(x, y, 0.18, u, v, 0.08, teal)
    box(x, y, 0.98, u, v, 0.075, teal)
    for a in [-1, 1]:
        for c in [-1, 1]:
            box(x + a * (u / 2 - 0.034), y + c * (v / 2 - 0.034), 0.59, 0.09, 0.09, 0.85, steel2)
            disc(x + a * (u / 2 - 0.14), y + c * (v / 2 - 0.14), 0.1, 0.103, 0.085, dark)
    for j in range(3):
        box(x, y, 1.01 + j * 0.043, u - 0.2, v - 0.16, 0.043, mint if j != 1 else grey)
    for side in [-1, 1]:
        if u > v:
            label('GD   /   LINEN', x, y + side * v * 0.5, 0.57, 0.24, dark, pi if side > 0 else 0)
        else:
            label('GD   /   LINEN', x + side * u * 0.5, y, 0.57, 0.24, dark, side * pi / 2)


# Geometry follows the draft's axis-aligned boxes. Details are visual only.
for q in data['colliders']:
    x, y, z = q['c']
    u, v, h = q['s']
    kind = q['kind']
    block_id = q['id']
    if kind == 'washer':
        machine(block_id[-2:], x, y, u, v)
        continue
    if kind == 'cart':
        cart(x, y, u, v)
        continue
    if kind == 'shell':
        box(x, y, z, u, v, h, floor if block_id == 'deck' else grey)
        if block_id in ['W', 'E', 'N', 'S']:
            box(x, y, 1.45, u + 0.05, v + 0.05, 2.9, teal)
            box(x, y, 2.89, u + 0.06, v + 0.06, 0.055, orange)
        continue
    box(x, y, z, u, v, h, mint)
    box(x, y, 0.22, u + 0.02, v + 0.02, 0.44, dark)
    box(x, y, h - 0.44, u + 0.04, v + 0.04, 0.8, orange if x < -3 else teal)
    for dy in [-1, 1]:
        yy = y + dy * (v / 2 + 0.03)
        if u >= 3:
            title = 'GOLDEN DRAGON' if kind == 'truck' else block_id.upper()
            label(title, x, yy, h - 0.44, min(0.65, u * 0.145), mint, pi if dy > 0 else 0)
        for dx in [-1, 1]:
            xx = x + dx * (u / 2 - 0.12)
            disc(xx, yy, 0.95, 0.067, 1.9, yellow, 'z')
            disc(xx, yy, 1.48, 0.068, 0.19, dark, 'z')
    if kind == 'plant' or kind == 'screen':
        for k in range(1, int(u) + 1):
            box(x - u * 0.5 + k * u / (int(u) + 1), y, h * 0.45, 0.022, v + 0.02, h * 0.75, steel2)

# Painted paths and overhead services.
for x in range(-20, 21, 2):
    box(x, 0, 0.001, 0.014, 36, 0.002, steel2)
for y in range(-16, 17, 2):
    box(0, y, 0.001, 44, 0.014, 0.002, steel2)
for x in [-3.5, 3.5, -15.8, 15.8]:
    for y in range(-11, 12, 2):
        box(x, y, 0.004, 0.09, 1.4, 0.005, mint)
for y in [-7.4, 7.55]:
    for x in [-2.3, 2.3]:
        for i in range(8):
            box(x + (i - 3.5) * 0.26, y, 0.006, 0.135, 0.45, 0.006, yellow, -0.38)
for x in range(-20, 21, 5):
    box(x, 0, 8.6, 0.22, 36, 0.75, steel2)
    for y in [-12, -6, 0, 6, 12]:
        box(x, y, 7.9, 3, 0.7, 0.15, dark)
        box(x, y, 7.81, 2.97, 0.65, 0.035, lamp)
        light(x, y, 7.73, 3.6, 1, 490, (0.76, 0.89, 1) if x > 0 else (1, 0.8, 0.62))
for y in range(-16, 17, 4):
    box(0, y, 7.13, 44, 0.25, 0.39, steel2)
    for i in range(3):
        disc(0, y + 0.24 * i, 6.73, 0.105, 44, [orange, steel, teal][i])
    for x in range(-20, 21, 4):
        box(x, y + 0.24, 6.59, 0.1, 1, 0.07, steel2)
for x in [-2.45, 2.45, -9, 9]:
    for y in [-8, -3, 2, 7]:
        box(x, y, 4.88, 0.31, 3.4, 0.12, steel2)
        box(x, y, 4.81, 0.27, 3.32, 0.05, lamp)
        for t in [-1.25, 1.25]:
            disc(x, y + t, 6.44, 0.014, 3.05, steel2, 'z')
        light(x, y, 4.7, 0.65, 3.3, 310, (0.83, 0.95, 1))
for x, y, t, m in [(-10, 1, '01   /   PRESS', orange), (0, 8, '02   /   WASH', teal), (11, 10, '03   /   DISPATCH', teal)]:
    box(x, y, 5.43, 5, 0.13, 1, m)
    label(t, x, y - 0.08, 5.45, 0.66)
    label(t, x, y + 0.08, 5.45, 0.66, mint, pi)
    for k in [-2, 2]:
        disc(x + k, y, 6.86, 0.025, 1.95, steel2, 'z')

# Fixed orange sightline target. Exclude it from the playable map.
x = 1.6
y = 6
box(x, y, 0.46, 0.065, 0.085, 0.92, gr)
box(x, y, 0.04, 0.53, 0.5, 0.08, gr)
corners = [
    (-0.16, 0.54), (0.16, 0.54), (0.29, 1.37), (0.21, 1.53),
    (0.115, 1.58), (0.115, 1.82), (0.08, 1.9), (-0.08, 1.9),
    (-0.115, 1.82), (-0.115, 1.58), (-0.21, 1.53), (-0.29, 1.37),
]
me = bpy.data.meshes.new('target')
me.from_pydata([(u, 0, v) for u, v in corners], [], [tuple(range(len(corners)))])
add(me, red, (x, y, 0))
for j, r in enumerate([0.17, 0.146, 0.105, 0.065, 0.032]):
    disc(x, y - 0.002 * j - 0.005, 1.33, r, 0.002, [mint, dark, mint, dark, red][j], 'y')


def shot(name, pos, tar, fov):
    cam = bpy.data.cameras.new(name)
    obj = bpy.data.objects.new(name, cam)
    scene.collection.objects.link(obj)
    obj.location = pos
    obj.rotation_euler = (Vector(tar) - Vector(pos)).to_track_quat('-Z', 'Y').to_euler()
    cam.angle = math.radians(fov)
    scene.camera = obj
    scene.render.filepath = str(out / (name + '.png'))
    bpy.ops.render.render(write_still=True)


shot('approach', (1.6, -9, 1.65), (0.5, 3, 1.72), 91)
shot('exit', (-1.6, 4, 1.65), (1.6, 6, 1.37), 92)
shot('dispatch', (7.5, -2.9, 1.65), (9.7, 3, 1.56), 86)
shot('wash', (-1.6, -0.2, 1.65), (-0.4, 4.5, 1.65), 94)
