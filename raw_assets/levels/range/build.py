"""Range 7. Rebuild from the repository root using Blender 5.2's bpy:

    python raw_assets/levels/range/build.py

Pillow, NumPy and DejaVu Sans Condensed Bold are used by atlas.py.
Only the rendering mesh is exported. TestRoom.BLOCKS remains the source of
truth for collisions, navigation and dimensions. Units and axes below are
Godot metres -X west, +Y up, +Z toward the firing line.
"""
from contextlib import contextmanager
from math import cos, sin, radians, tau
from pathlib import Path
import ast
import re
import sys

import numpy as np
from PIL import Image
import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).parent))
from atlas import atlas, uv

ROOT = Path(__file__).resolve().parents[3]
OUT = ROOT / 'assets/levels/range'
OUT.mkdir(exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)

points, faces, texcoords = [], [], []
transform = Matrix.Identity(4)


@contextmanager
def at(pos, yaw=0, pitch=0):
    global transform
    previous = transform
    transform = (transform @ Matrix.Translation(pos) @ Matrix.Rotation(radians(yaw), 4, 'Y')
                 @ Matrix.Rotation(radians(pitch), 4, 'X'))
    yield
    transform = previous


def polygon(coords, paint, uvs=((0, 0), (1, 0), (1, 1), (0, 1))):
    u, v, w, h = uv[paint]
    faces.append(tuple(range(len(points), len(points) + len(coords))))
    for vertex, (s, t) in zip(coords, uvs):
        x, y, z = transform @ Vector(vertex)
        points.append((x, -z, y))
        texcoords.append((u + w*s, v + h*t))


def panel(pos, w, h, paint, yaw=0, pitch=0):
    with at(pos, yaw, pitch):
        polygon([(-w/2, -h/2, 0), (w/2, -h/2, 0), (w/2, h/2, 0), (-w/2, h/2, 0)], paint)


def box(pos, dims, paint, front=None, side=None, top=None):
    w, h, d = dims
    with at(pos):
        panel((0, 0, d/2), w, h, front or paint)
        panel((0, 0, -d/2), w, h, front or paint, 180)
        panel((w/2, 0, 0), d, h, side or paint, 90)
        panel((-w/2, 0, 0), d, h, side or paint, -90)
        panel((0, h/2, 0), w, d, top or paint, 0, -90)
        panel((0, -h/2, 0), w, d, paint, 0, 90)


def complete(name):
    """One surface per rigid object. No material slots or embedded images."""
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(points, [], faces)
    tex = mesh.uv_layers.new(name='UVMap')
    tex.uv.foreach_set('vector', [c for st in texcoords for c in st])
    if name == 'Yard':
        # Only the yard floor samples the contact mask. Everything else maps
        # into a white border. No dependence on generated lightmap UVs.
        floor = mesh.uv_layers.new(name='Contact', do_init=False)
        samples = []
        for face in faces:
            grounded = all(-.001 <= points[idx][2] <= .006 for idx in face)
            # A zero-area UV island causes black streaks with anisotropic filtering.
            # Keep every unused island a small quad inside the white gutter.
            blank = ((.002, .002), (.009, .002), (.009, .009), (.002, .009))
            for idx, neutral in zip(face, blank, strict=True):
                x, z, _ = points[idx]
                samples.extend((.5 + x/34, .5 + z/34) if grounded else neutral)
        floor.uv.foreach_set('vector', samples)
        mesh.uv_layers.active_index = 0
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    print(name, sum(len(f) - 2 for f in faces), 'triangles')
    points.clear()
    faces.clear()
    texcoords.clear()


def blocks():
    # Accept only numeric literals. The two arithmetic expressions in the table
    # are evaluated explicitly so no GDScript has to run in the art pipeline.
    gd = (ROOT/'src/levels/test_room.gd').read_text()
    data = gd.split('const BLOCKS: Array = ')[1].split('\n]')[0] + '\n]'
    mezz = float(re.search(r'MEZZ_TOP: float = ([.\d]+)', gd)[1])
    data = re.sub(r'MEZZ_TOP ([-+]) ([.\d]+)', lambda m:str(mezz + float(''.join(m.groups()))), data)
    return ast.literal_eval(data.replace('Vector3', ''))


def wall():
    for i in range(-14, 16, 4):
        panel((i, 3, 0), 4, 6, 'wall')
        panel((i, 3, -.5), 4, 6, 'cast', 180)
    panel((0, 6, -.25), 32, .5, 'cast', 0, -90)
    box((0, 5.95, -.24), (32, .1, .52), 'rail')
    for x in (-12, -4, 4, 12):
        box((x, 3, -.008), (.20, 5.84, .04), 'rail')
        panel((x, 2.95, .014), .09, 5.7, 'zinc')
        panel((x, .8, .016), .09, 1.3, 'gold')
    for x in (-8, 0, 8):
        box((x, 5.77, .005), (2.2, .2, .05), 'steel')
        panel((x, 5.77, .032), 1.94, .08, 'light')


def deck(w, h, d):
    for i in range(int(w/4)):
        for j in range(int(d/4)):
            panel((2 + 4*i - w/2, h/2, 2 + 4*j - d/2), 4, 4, 'slab', 0, -90)
    if h == .4:
        for x in (-12, -4, 4, 12):
            panel((x, 0, d/2), 8, h, 'rail')
            panel((x, -h/2, 0), 8, d, 'ribs', 0, 90)
            panel((x, .12, d/2 + .004), 8, .09, 'gold')
        for x in (-7, 7):
            box((x, -.23, 0), (3, .06, .52), 'steel')
            for z in (-.13, .13):
                panel((x, -.263, z), 2.76, .10, 'light', 0, -90)
        for x in (-9, -6, -3, 0, 3, 6, 9):
            box((x, -.205, .1), (.18, .015, 7.8), 'rail')
        for x in (-11, -5, 1, 7):
            panel((x, .204, 3.88), 5.9, .16, 'hazard', 0, -90)


def ramp(w, h, d):
    box((0, -.005, 0), (w, h - .01, d), 'steel')
    for i in range(12):
        panel((0, h/2, i*d/12 - d/2 + d/24), w, d/12, 'tread', 0, -90)
    for s in (-1, 1):
        box((s*(w/2 - .11), .13, 0), (.21, .04, d), 'gold')
        panel((s*(w/2 - .29), .154, 0), .05, d, 'ivory', 0, -90)
        panel((s*(w/2 + .003), 0, 0), d, .08, 'gold', 90*s)


def packing_case(w, h, d, small=False):
    """Inset faces, timber battens and proud steel edge caps."""
    inset = .011 if small else .032
    wood = 'sage' if small else 'beam'
    face = 'case' if small else 'timber'
    box((0, 0, 0), (w - inset, h - inset, d - inset), wood, face, face, 'case' if small else 'oak')
    for angle in (0, 90, 180, 270):
        a, b = (w, d) if angle % 180 == 0 else (d, w)
        with at((0, 0, 0), angle):
            for k in (-1, 1):
                r = inset*1.35
                box((k*(a/2 - r), 0, (b - inset)/2), (2*r, h, inset), 'rail')
                box((0, k*(h/2 - r), (b - inset)/2), (a - r*4, 2*r, inset), wood)
                panel((k*(a/2 - r), h*.28, b/2 + .001), 1.6*r, h*.16, 'gold')
            if a > 1.5 and not small:
                box((0, 0, (b - inset)/2), (.045, h, inset), 'steel')
    for s in (-1, 1):
        box((s*(w/2 - inset*1.35), (h - inset)/2, 0), (2.7*inset, inset, d), 'rail')
        box((0, (h - inset)/2, s*(d/2 - inset*1.35)), (w - 5.4*inset, inset, 2.7*inset), wood)


def circuit_wall(w, h, d):
    """Partition, wall-run stretch and the three deck pillars."""
    if d > 10:
        box((0, 0, 0), (w, h, d), 'cast')
        for s in (-1, 1):
            with at((s*w/2, 0, 0), s*90):
                for i in range(-6, 7, 2):
                    panel((i, 0, .002), 2, h, 'cast')
                    panel((i, -1.12, .005), 2, 2.76, 'blue')
                    panel((i, .34, .005), 2, .085, 'gold')
                for x in (-4.8, 4.8):
                    panel((x, -.69, .008), 4, 1.22, 'arrows')
                panel((0, 1.38, .005), 4.96, 1.12, '05')
        for s in (-1, 1):
            panel((0, 0, s*(d/2 + .003)), w, h, 'blue', 180 if s < 0 else 0)
            panel((0, 1.25, s*(d/2 + .006)), w, .25, 'gold', 180 if s < 0 else 0)
    elif w > .6:
        box((0, 0, 0), (w, h, d), 'cast')
        for s in (-1, 1):
            with at((0, 0, s*d/2), 180 if s < 0 else 0):
                panel((0, -1.3, .003), w, 1.40, 'blue')
                panel((0, -.52, .003), w, .08, 'gold')
                for x in (w/2 - .08, -w/2 + .08):
                    panel((x, 0, .007), .16, h, 'rail')
    else:
        box((0, 0, 0), (w, h, d), 'rail')
        for angle in (0, 90, 180, 270):
            with at((0, 0, 0), angle):
                panel((0, 0, .302), .40, h, 'zinc')
                panel((0, -.75, .304), .6, 1.55, 'blue')
                for y in (.08, .21):
                    panel((0, y, .304), .6, .065, 'gold')


def shell():
    for kind, dims, center, yaw, pitch in blocks():
        w, h, d = dims
        if kind == 'wall' and h == 6:
            continue  # made in wall()
        with at(center, yaw, pitch):
            if kind == 'floor':
                if pitch:
                    ramp(w, h, d)
                else:
                    deck(w, h, d)
            elif kind == 'wall':
                circuit_wall(w, h, d)
            elif d == .3:
                box((0, 0, 0), dims, 'rail', 'clad')
                panel((0, 0, .154), 4.38, .95, '01' if center[0] < 0 else '02')
                for x in (-2.57, 2.57):
                    panel((x, 0, .154), .72, .96, 'gold')
            else:
                packing_case(w, h, d)
                if center[0] == -15:
                    panel((w/2 + .004, 0, 0), 1.24, .56, '%.1f M' % h, 90)
    for a in range(0, 360, 90):
        with at((0, 0, 0), a):
            with at((0, 0, -16)):
                wall()
    panel((15.98, 3.54, .5), 6, 1.34, '03', -90)
    panel((-15.98, 3.58, -.5), 6, 1.34, '04', 90)
    panel((0, 3.95, 15.995), 5, 1.12, '07', 180)
    panel((0, 1.64, 15.994), 4.28, 3.28, 'shutter', 180)
    for s in (-1, 1):
        panel((s*2.26, 1.76, 15.99), .24, 3.52, 'rail', 180)
        panel((s*2.26, 1.07, 15.985), .16, .26, 'gold', 180)
    panel((-7.6, 5.06, -15.962), 5.1, 1.13, '08')


def markings():
    """Flush lane paint, drainage channels and standing boxes."""
    def line(x, z, w, d, paint='ivory'):
        panel((x, .003, z), w, d, paint, 0, -90)
    for x in (-14, -10, -6, -2, 2, 6, 10, 14):
        line(x, 11.24, 4, .086, 'gold')
        line(x, 11.45, 4, .037, 'ivory')
        line(x, -7.58, 4, .28, 'grate')
    for x in (-1.35, 1.35):
        line(x, 7.31, .058, 7.77, 'ivory')
        for i in range(1, 8):
            line(x*1.1, 11.24 - i, .18, .052, 'ivory')
    for x in (-7.75, -.25, 3.75, 7.25):
        for j in range(8):
            line(x, -6.8 + j, .05, .51)
    for pos in (-7, -5.5, -4, -2.5, -1):
        line(pos, -6.03, 1.18, .076, 'gold')
    for i in range(6):
        x = 6 + i*1.4
        line(x, 3.29, 1.04, .05, 'gold')
        for s in (-1, 1):
            line(x + s*.53, 3.10, .044, .42, 'gold')
    for x in (-12.75, -10.25):
        line(x, 6, .08, 14, 'gold')
    for z in (-14, -10, -6, -2, 2, 6, 10, 14):
        for x in (-15.70, 15.70):
            panel((x, .004, z), 4, .24, 'grate', 90, -90)


def tower(x, z, angle):
    """An observation booth set back from the rim, out of the playable yard."""
    with at((x, 0, z), angle):
        box((0, 4, 0), (8, 8, 5.5), 'ribs')
        box((0, 8, 0), (9, .56, 6.25), 'rail')
        box((0, 9.55, 0), (8.45, 2.6, 5.95), 'steel')
        for s in (-1, 1):
            with at((0, 0, 0), 0 if s > 0 else 180):
                for i in range(-3, 4):
                    panel((i*1.19, 9.58, 2.983), 1.16, 1.96, 'glass')
                panel((0, 8.43, 2.986), 8.40, .24, 'gold')
            with at((0, 0, 0), 90*s):
                for i in range(-2, 3):
                    panel((i*1.17, 9.58, 4.235), 1.14, 1.96, 'glass')
                panel((0, 8.43, 4.239), 5.85, .24, 'gold')
        box((0, 10.86, 0), (9.38, .32, 6.96), 'rail')
        box((0, 11.03, 0), (9.42, .10, 7), 'zinc')
        box((-1.5, 11.6, -.62), (3.35, 1.08, 2.3), 'zinc', 'vent')
        box((5.8, 5.97, 0), (3.62, 11.94, 5.5), 'clad')
        box((5.85, 10.0, 2.99), (3.16, .78, .16), 'steel', front='06')
        box((5.8, 12, 0), (3.87, .28, 5.94), 'rail')
        for x0 in (-3.94, 3.94):
            box((x0, 6.7, 2.76), (.25, 2.55, .27), 'steel')
        for x0 in (-3, -2, -1, 0, 1, 2, 3):
            box((x0, 10.65, 3.15), (.08, .1, .62), 'steel')
        panel((0, 7.37, 2.76), 6.35, .63, 'vent')
        for y0 in (7.1, 8.34, 11.4):
            box((5.8, y0, 2.78), (3.65, .12, .12), 'rail')
        for x0 in (4.52, 7.16):
            box((x0, 8.84, 2.85), (.09, 5.8, .12), 'rail')
        for j in range(4):
            box((5.8, 12.92 + j*1.54, -.68), (.18, 1.54, .18), 'red' if j % 2 else 'ivory')
        for y in (13.3, 15.3):
            box((5.8, y, -.68), (1.7, .12, .12), 'rail')
            for s in (-1, 1):
                box((5.8 + s*.85, y + .24, -.68), (.14, 1.25, .12), 'ivory')
        box((-3.18, 12.33, .20), (.10, 2.5, .10), 'steel')


def floodlight(x, z, angle, height):
    with at((x, 0, z), angle):
        box((0, height/2, 0), (.24, height, .24), 'rail')
        box((0, height, 0), (3.62, .19, .23), 'steel')
        with at((0, height, 0), 0, 27):
            for col in range(-2, 3):
                for row in (0, 1):
                    box((col*.70, row*.62, .22), (.65, .58, .27), 'steel')
                    panel((col*.70, row*.62, .36), .52, .42, 'light')


def perimeter():
    tower(-4, -21, 0)
    tower(18, 27, 180)
    for x, z, a, h in [(-19, -15, 55, 11.3), (18, -20, -39, 12.6), (21, 9, -122, 10), (-21, 14, 125, 12)]:
        floodlight(x, z, a, h)
    # Utilities in the middle distance, deliberately simple silhouettes.
    for i in range(4):
        with at((0, 0, 0), i*90):
            for k in range(4):
                h = 7 + (i*3 + k*7) % 5*1.3
                x = 15*k - 23
                z = -42 - ((i + k) % 3)*6
                box((x, h*.5, z), (13, h, 18), 'ribs' if k % 2 else 'clad')
                box((x, h, z), (13.5, .38, 18.5), 'rail')
                for row in range(2):
                    for col in range(-2, 3):
                        panel((x + 2.45*col, h - 1.59 - 2.66*row, z + 9.01), 2.23, 1.54, 'glass')
                for sx in (-6, 6):
                    box((x + sx, h/2, z + 9.05), (.3, h, .26), 'rail')
                box((x - 1, h + .86, z), (7, 1.49, 3.2), 'roof', 'vent')
                if k == (i + 2) % 4:
                    for j in range(5):
                        box((x + 3, h + j*2.2, z), (1.25, 2.2, 1.25), 'ivory' if j % 2 else 'red')


def bench():
    box((0, .875, 0), (1.6, .05, .7), 'beam', top='oak')
    for x in (-.72, .72):
        for z in (-.28, .28):
            box((x, .425, z), (.06, .85, .06), 'rail')
            box((x, .80, z), (.061, .06, .061), 'gold')
            box((x, .042, z), (.063, .084, .063), 'steel')
    complete('Bench')


def vessel(name, profile):
    segments = 14
    def ring(radius, height, i):
        a = tau*(i/segments - .25)
        return (radius*sin(a), height, radius*cos(a))
    for i in range(segments):
        for (h1, r1, _), (h2, r2, paint) in zip(profile, profile[1:]):
            if paint == name.lower():
                u, t = i/segments, (i + 1)/segments
            else:
                u, t = .1, .9
            polygon([ring(r1, h1, i), ring(r1, h1, i + 1), ring(r2, h2, i + 1), ring(r2, h2, i)],
                    paint, [(u, 0), (t, 0), (t, 1), (u, 1)])
    for row, side in [(profile[0], -1), (profile[-1], 1)]:
        polygon([ring(row[1], row[0], side*i) for i in range(segments)], row[2],
                [(.5 + .45*sin(tau*i/segments), .5 + .45*cos(tau*i/segments)) for i in range(segments)])
    if name == 'Can':
        box((0, .0593, -.003), (.012, .001, .023), 'steel')
        box((0, .0596, -.006), (.008, .0007, .013), 'foil')
    complete(name)


def occlusion():
    """Small single-channel contact mask, softening the cheap hard sun shadows.
    The plate feet and frames are static. Leave the destructible spans clear.
    """
    z, x = np.mgrid[:512, :512] * (34./512) - 17.
    ao = np.ones_like(z)
    def contact(cx, cz, w, d, yaw=0, weight=1.):
        a = radians(yaw)
        dx = abs((x - cx)*cos(a) - (z - cz)*sin(a)) - w/2
        dz = abs((x - cx)*sin(a) + (z - cz)*cos(a)) - d/2
        distance = np.hypot(dx.clip(0), dz.clip(0))
        ao[:] *= 1. - weight*(.63*np.exp(-distance/.14) + .25*np.exp(-distance/.64))
    for kind, (w, h, d), (cx, cy, cz), yaw, pitch in blocks():
        if kind != 'floor' and cy - h/2 < .01:
            contact(cx, cz, w, d, yaw)
    for cx in (-7, -5.5, -4, -2.5, -1):
        contact(cx, -6.56, .5, .4, weight=.66)
    for cx in (4., 7., -8.7, -6.3):
        contact(cx, 1. if cx < 0 else - 5.6, .12, .12, weight=.72)
    for cx in range(6):
        contact(6 + cx*1.4, 2.95, 1.08, .18, weight=.57)
    contact(-2.5, 6, 1.6, .7, weight=.28)
    ao *= .72 + .28/(1 + np.exp(-(z + 8)*2.2))
    ao[(abs(x) > 16.6)|(abs(z) > 16.6)] = 1.
    Image.fromarray((255*ao).astype(np.uint8)).save(OUT/'contact.png')


occlusion()
shell()
markings()
perimeter()
complete('Yard')
packing_case(.45, .45, .45, True)
complete('Case')
bench()
vessel('Can', [(-.06, .027, 'foil'), (-.056, .033, 'foil'), (-.049, .033, 'red'),
              (.048, .033, 'can'), (.055, .028, 'red'), (.058, .029, 'foil'),
              (.060, .028, 'foil'), (.059, .026, 'zinc')])
vessel('Bottle', [(-.13, .030, 'green'), (-.124, .035, 'green'), (-.098, .035, 'green'),
                 (.008, .035, 'bottle'), (.038, .035, 'green'), (.057, .031, 'green'),
                 (.076, .015, 'green'), (.112, .013, 'green'), (.117, .016, 'green'),
                 (.120, .017, 'gold'), (.130, .017, 'cap')])

atlas.save(OUT/'finishes.webp', quality=92, method=5)
bpy.ops.export_scene.gltf(filepath=str(OUT/'range.glb'), export_format='GLB',
                          export_materials='NONE', export_yup=True, export_animations=False)
