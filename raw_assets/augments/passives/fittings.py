"""Flat-shaded hard surface kit in millimetres, fitted to the GS-2 rest mesh."""
import json

import numpy as np

from finish import ROOT, OUT, TILES, KEEP, MAPS, pigments, array, append, save, luminance, atlas

X, Y, Z = np.eye(3)


def unit(v):
    return v / np.linalg.norm(v)


class Suit:
    def __init__(self):
        src = ROOT / 'assets/characters/operative/operative.gltf'
        g = json.loads(src.read_text())
        data = src.with_suffix('.bin').read_bytes()
        skin = g['skins'][0]
        binds = array(g, data, skin['inverseBindMatrices']).reshape(-1, 4, 4)
        joints = np.linalg.inv(binds)[:, 3, :3] * 1000
        self.bones = {g['nodes'][j]['name']: p for j, p in zip(skin['joints'], joints)}
        self.faces = {}
        for mesh in g['meshes']:
            p = mesh['primitives'][0]
            v = array(g, data, p['attributes']['POSITION']) * 1000
            self.faces[mesh['name']] = v[array(g, data, p['indices']).reshape(-1, 3)]

    def surface(self, center, outward, reach=175, helmet=False):
        # Project the fitting onto the triangle under its mounting pin.
        faces = self.faces['operative_helmet' if helmet else 'operative']
        a, b, c = faces[np.linalg.norm(faces[:, 0] - center, axis=1) < reach + 50].transpose(1, 0, 2)
        u, v = b - a, c - a
        h = center - a
        det = np.cross(u, v) @ outward
        det[abs(det) < 1e-6] = np.nan
        x = np.cross(h, v) @ outward / det
        y = np.cross(u, h) @ outward / det
        t = np.einsum('ij,ij->i', np.cross(u, v), -h) / det
        hits = t[(x >= 0) & (y >= 0) & (x + y <= 1) & (abs(t) <= reach)]
        if not hits.size:
            raise ValueError(f'No suit under {center} / {outward}')
        return center + outward * hits.max()


def mount(mesh, suit, bone, center, normal, up=Y, offset=0, reach=175):
    normal = unit(normal)
    u = unit(np.cross(up, normal))
    v = np.cross(normal, u)
    point = suit.surface(center, normal, reach, bone == 'head')
    return Bench(mesh[bone], point + normal * offset, np.array([u, v, normal]))


def limb(mesh, suit, bone, end, side, fraction, direction, offset=0):
    suffix = '.L' if side > 0 else '.R'
    a, b = suit.bones[bone + suffix], suit.bones[end + suffix]
    up = unit(a - b)
    n = direction - up * (direction @ up)
    return mount(mesh, suit, bone + suffix, a + fraction * (b - a), n, up, offset,
                 68 if bone == 'hand' else 117)


class Bench:
    """Front is +local Z. Each shell has a dark back, sidewall, exposed bevel and planar cap."""
    def __init__(self, dest, point, axes):
        self.dest, self.point, self.axes = dest, point, axes

    def rotated(self, degrees):
        a = np.deg2rad(degrees)
        c, s = np.cos(a), np.sin(a)
        return Bench(self.dest, self.point, np.array([[c, s, 0], [-s, c, 0], [0, 0, 1]]) @ self.axes)

    def face(self, vertices, mat, uv=None):
        p = (np.array(vertices) @ self.axes + self.point) * .001
        if uv is None:
            uv = np.array([[0, 1], [1, 1], [1, 0], [0, 0]])
        tile = TILES.index(mat)
        uv = (uv * 51 + 6.5 + 64 * np.array([tile % 4, tile // 4])) / 256
        self.dest.append((p, uv, KEEP[mat]))

    def solid(self, path, center, depth, mat, bevel=0, tube=False):
        xy = np.array(path)
        uv = (xy - xy.min(0)) / np.ptp(xy, axis=0)
        uv[:, 1] = 1 - uv[:, 1]
        z = depth / 2
        bevel = min(bevel, z, np.ptp(xy, axis=0).min() * .2)
        rows = [(-z, xy), (z - bevel, xy)]
        if bevel:
            rows.append((z, xy * (1 - 2 * bevel / np.ptp(xy, axis=0))))
        rings = []
        for height, section in rows:
            p = np.column_stack([section, np.full(len(path), height)])
            if tube:
                p = p[:, (0, 2, 1)] * (1, 1, -1)
            rings.append(p + np.asarray(center))
        self.face(rings[0][::-1], 'seal', uv[::-1])
        self.face(rings[-1], mat, uv)
        for j, (low, high) in enumerate(zip(rings, rings[1:])):
            side = mat if tube or mat in ('lamp', 'stripe', 'brass', 'chrome', 'steel', 'seal') else 'alloy'
            if j:
                side = 'steel' if mat not in ('seal', 'weave') else 'alloy'
            for k in range(len(path)):
                self.face([low[k - 1], low[k], high[k], high[k - 1]], side)

    def box(self, x, y, z, w, h, depth, mat='plate', cut=0, lip=0):
        a, b = w / 2, h / 2
        d = min(cut, a * .8, b * .8)
        path = [(-a, -b), (a, -b), (a, b), (-a, b)]
        if d:
            path = [(-a+d, -b), (a-d, -b), (a, -b+d), (a, b-d), (a-d, b), (-a+d, b), (-a, b-d), (-a, -b+d)]
        self.solid(path, (x, y, z), depth, mat, lip)

    def disk(self, x, y, z, radius, depth, mat='plate', sides=12, tube=False):
        a = np.arange(sides) * np.pi * 2 / sides + np.pi / sides
        self.solid(np.column_stack([np.cos(a), np.sin(a)]) * radius, (x, y, z), depth, mat, tube=tube)

    def rod(self, x, y, z, radius, length, mat):
        self.disk(x, y, z, radius, length, mat, 10, True)

    def bolts(self, x, y, z, diameter=9):
        for side in (-1, 1):
            self.box(x * side, y, z, diameter, diameter, 1.2, 'bolt')

    def light(self, x, y, z, w, h):
        self.box(x, y, z, w + 3, h + 3, 2, 'seal')
        self.box(x, y, z + 1.5, w, h, 1.5, 'lamp')


def export(name, meshes, output=OUT):
    code = name[:3]
    tex = [dict(mimeType='image/png', name=name + '_' + m, uri=f'textures/{name}_{m}.png') for m in MAPS]
    material = dict(name=name, emissiveFactor=[1, 1, 1], emissiveTexture=dict(index=0),
                    extensions={'KHR_materials_emissive_strength': {'emissiveStrength': 2.8}},
                    normalTexture=dict(index=1), occlusionTexture=dict(index=2),
                    pbrMetallicRoughness=dict(baseColorTexture=dict(index=3), metallicRoughnessTexture=dict(index=2)))
    g = dict(asset=dict(version='2.0', generator='GRAFT fittings.py'), scene=0, nodes=[], meshes=[],
             extensionsUsed=['KHR_materials_emissive_strength'], materials=[material], images=tex,
             textures=[dict(source=k) for k in range(4)], bufferViews=[], accessors=[])
    data = bytearray()
    ref = luminance(pigments(code)[0])
    total = 0
    for bone, faces in meshes.items():
        coords, normals, uv, uv2, indices = [], [], [], [], []
        for p, t, keep in faces:
            first = len(coords)
            n = unit(np.cross(p[1] - p[0], p[2] - p[0]))
            for i in range(2, len(p)):
                indices.extend([first, first + i - 1, first + i])
            coords.extend(p)
            normals.extend([n] * len(p))
            uv.extend(t)
            uv2.extend([[keep, ref]] * len(p))
        assert len(coords) < 65535 and np.isfinite(normals).all()
        attrib = dict(POSITION=append(g, data, coords, 'VEC3'), NORMAL=append(g, data, normals, 'VEC3'),
                      TEXCOORD_0=append(g, data, uv), TEXCOORD_1=append(g, data, uv2))
        primitive = dict(attributes=attrib, material=0, indices=append(g, data, indices, 'SCALAR'))
        label = 'B_' + bone.replace('.', '_') + '__' + name
        g['nodes'].append(dict(mesh=len(g['meshes']), name=label))
        g['meshes'].append(dict(name=label, primitives=[primitive]))
        total += len(indices) // 3
    g['scenes'] = [dict(name='Scene', nodes=list(range(len(meshes))))]
    print(name, len(meshes), total)
    assert 300 <= total <= 6000
    save(name, g, data, atlas(code), output)
