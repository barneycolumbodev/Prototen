"""Final surface pass on the GS-2 and every baked pair of prosthetic hands.

Run once AFTER the clean Blender bakes and support arm split, BEFORE building
region masks. The hood bake samples the head so finish both at the same time.

    python3 raw_assets/characters/finish_player.py
    python3 tools/colors/build_regions.py

Optionally give the names of only the rebuilt directories (operative,
fp_arms, fp_arms_mp5, ...). To iterate without rebaking, use --source DIR
pointing at a spare copy of the clean assets/characters. The original bakes
for these UVs are in 710b71af. Needs Python, NumPy, SciPy and Pillow.

    mkdir -p /tmp/gs2
    git archive 710b71af assets/characters/operative 'assets/characters/fp_arms*' | tar -x -C /tmp/gs2
    python3 raw_assets/characters/finish_player.py --source /tmp/gs2/assets/characters

Work in model millimetres. Project onto the exported triangles so cuts and
fasteners follow the armour across UV seams. Bake the result back into the
existing albedo, normal and ORM maps. Keep all roughness/metallic values
within the original paint class for tools/colors/build_regions.py.
"""
import argparse
from pathlib import Path
import sys

import numpy as np
from PIL import Image, PngImagePlugin
from scipy import ndimage
from scipy.sparse import coo_matrix, csgraph

ROOT = Path(__file__).resolve().parents[2]
ASSETS = ROOT / 'assets/characters'
sys.path.insert(0, str(ROOT / 'tools/colors'))
from build_regions import Gltf  # noqa: E402

F = np.float32
TAU = 2 * np.pi
STAMP = 'GS-2 finish'


def sat(t):
    return np.clip(t, 0., 1.)


def fill(d, blur=0.8):
    """Antialiased coverage inside a signed distance field."""
    return sat(.5 - d / blur)


def band(x, centre, radius, blur=.8):
    return fill(abs(x - centre) - radius, blur)


def plate(u, v, w, h, cut):
    """Chamfered rectangle. Width and height are half-extents."""
    a, b = abs(u) - w, abs(v) - h
    return np.maximum(np.maximum(a, b), (a + b + cut) * .7071)


def unit(x):
    return x / np.linalg.norm(x)


def raster(buf, coords, triangles, values):
    """Interpolate attributes at texel centres, batching by triangle count."""
    size = len(buf)
    p = coords[triangles] * size - .5
    for i in range(0, len(p), 200):
        a, b, c = p[i:i+200].transpose(1, 0, 2)
        lo = np.maximum(0, np.ceil(np.minimum(np.minimum(a, b), c))).astype(int)
        hi = np.minimum(size-1, np.floor(np.maximum(np.maximum(a, b), c))).astype(int)
        width, height = np.maximum(0, hi - lo + 1).T
        count = width * height
        t = np.repeat(np.arange(len(a)), count)
        j = np.arange(len(t)) - np.repeat(np.cumsum(count) - count, count)
        x = lo[t, 0] + j % width[t]
        y = lo[t, 1] + j // width[t]
        ab, ac = b - a, c - a
        det = ab[:, 0] * ac[:, 1] - ab[:, 1] * ac[:, 0]
        dx, dy = x - a[t, 0], y - a[t, 1]
        den = np.where(det == 0, np.nan, det)[t]
        u = (dx * ac[t, 1] - dy * ac[t, 0]) / den
        v = (dy * ab[t, 0] - dx * ab[t, 1]) / den
        use = (u >= 0) & (v >= 0) & (u + v <= 1)
        ia, ib, ic = triangles[i+t[use]].T
        buf[y[use], x[use]] = (values[ia] * (1-u-v)[use, None] +
                               values[ib] * u[use, None] + values[ic] * v[use, None])


def arm_coords(p, tri):
    """Recover the forearm frame from the 3 mm illuminated collar in
    prosthetic.forearm(). The different grip poses all share that fitting."""
    verts, inv = np.unique(p, axis=0, return_inverse=True)
    faces = inv.reshape(-1)[tri]
    a = faces.ravel()
    edges = coo_matrix((np.ones(len(a)), (a, np.roll(faces, 1, axis=1).ravel())),
                       shape=(len(verts), len(verts)))
    _, label = csgraph.connected_components(edges, directed=False)
    for k in np.flatnonzero(np.bincount(label) == 28):
        ring = verts[label == k]
        o = ring.mean(0)
        _, _, axes = np.linalg.svd(ring - o, full_matrices=False)
        if np.allclose(np.ptp((ring - o) @ axes.T, axis=0), [55.6, 46.7, 3.0], atol=.6):
            break
    else:
        raise ValueError('Missing wrist ring. Split the support arm before finishing.')
    # Aim axis from wrist to sleeve. Match the dorsal direction in GunArms.arm.
    x = axes[2]
    if x[0] > 0:
        x = -x
    z = axes[1]
    if z[1] + np.sign(o[2]) * z[2] < 0:
        z = -z
    y = np.cross(z, x)
    u, v, w = ((p - o) @ np.stack([x, y, z], axis=1)).T
    u += 13.7
    end = u[tri].max() - 102  # sleeve extends 30 mm past elbow and 72 past cuff
    # The LOW phalanx shell has 11 outer and 11 inner vertices at each
    # of 5 stations. Project grip details along its two principal axes.
    fingers = np.zeros((len(verts), 4), F)
    for k in np.flatnonzero(np.bincount(label) == 110):
        part = verts[label == k]
        part = part - part.mean(0)
        _, _, axes = np.linalg.svd(part, full_matrices=False)
        local = part @ axes.T
        length, width, _ = np.ptp(local, axis=0)
        if 25 < length < 65 and width < 24:
            fingers[label == k] = np.column_stack([local[:, :2],
                                                   np.tile([length/2, width/2], (len(part), 1))])
    return np.column_stack([u, v, w, np.full_like(u, end), fingers[inv.reshape(-1)]])


def positions(path, size, body):
    g = Gltf(path)
    buf = np.zeros((size, size, 4 if body else 8), F)
    for node in g.g['nodes']:
        if 'mesh' not in node or node['name'] == 'operative_head':
            continue
        prim = g.g['meshes'][node['mesh']]['primitives'][0]
        tri = g.acc(prim['indices']).reshape(-1, 3)
        uv = g.acc(prim['attributes']['TEXCOORD_0'])
        p = g.acc(prim['attributes']['POSITION']) * 1000
        if body:
            values = np.column_stack([p, np.full(len(p), 1 + (node['name'] == 'operative_helmet'), F)])
        else:
            values = arm_coords(p, tri)
        raster(buf, uv, tri, values)
    # Extend derivatives into the bake margin, including tiny islands.
    empty = buf[..., 3] == 0
    iy, ix = ndimage.distance_transform_edt(empty, return_distances=False, return_indices=True)
    buf[empty] = buf[iy[empty], ix[empty]]
    return buf


def maps(directory, name):
    images = []
    for kind in ('basecolor', 'orm', 'normal'):
        with Image.open(directory / f'{name}_{kind}.png') as im:
            if STAMP in im.info:
                raise ValueError(f'{name} was already finished. Supply a clean bake with --source.')
            images.append(np.array(im).astype(F))
    return images


def save(directory, name, images):
    info = PngImagePlugin.PngInfo()
    info.add_text(STAMP, 'raw_assets/characters/finish_player.py')
    directory.mkdir(parents=True, exist_ok=True)
    for kind, im in zip(('basecolor', 'orm', 'normal'), images):
        img = Image.fromarray(np.clip(np.rint(im), 0, 255).astype(np.uint8))
        # An open editor may see the change immediately. Publish complete files.
        path = directory / f'{name}_{kind}.png'
        tmp = path.with_suffix('.png.tmp')
        img.save(tmp, format='PNG', pnginfo=info)
        tmp.replace(path)


def emboss(normal, height):
    """Compose a shallow relief with the original tangent normal. Rows run down."""
    gy, gx = np.gradient(height)
    n = normal - 127.5
    n[..., 0] -= gx * n[..., 2]
    n[..., 1] += gy * n[..., 2]
    return n * (127.5 / np.maximum(.1, np.linalg.norm(n, axis=-1)))[..., None] + 127.5


def noise(rng, size, scale):
    n = max(2, round(size / scale))
    f = rng.standard_normal((n, n), dtype=F)
    return np.asarray(Image.fromarray(f).resize((size, size), Image.Resampling.BICUBIC))


class Relief:
    """Coverage maps for pressed lines, polished edges and worn markings."""
    def __init__(self, points, aa):
        self.aa = aa
        self.recess, self.edge, self.panel, self.ink, self.brass = np.zeros((5, len(points)), F)

    def cut(self, d, a=1., w=1.2):
        self.recess[:] = np.maximum(self.recess, a * band(d, 0, w * .5, self.aa))
        self.edge[:] = np.maximum(self.edge, a * band(d, w * .86, w * .32, self.aa))

    def port(self, u, v, radius, a=1.):
        r = np.hypot(u, v)
        self.cut(r - radius, a, radius * .29)
        self.edge[:] = np.maximum(self.edge, a * fill(r - .74 * radius, self.aa) * .86)
        hexagon = np.maximum(abs(v), abs(v) * .5 + abs(u) * .866)
        self.recess[:] = np.maximum(self.recess, a * fill(hexagon - radius * .34, self.aa))

    def label(self, u, v, scale):
        """GS-2 identifier, cut as a stencil with a narrow bridge on the S."""
        x, y = u / scale + 10, v / scale + 3
        # Seven rows of 20 cells, bottom row first in object space.
        glyph = np.array([[int(c) for c in row] for row in (
            '11111011111000011111', '10000010000000000001',
            '10000010000000000001', '10111011101011011111',
            '10001000001000010000', '10001000001000010000',
            '11111011111000011111')][::-1], dtype=F)
        mask = ndimage.map_coordinates(glyph, [y - .5, x - .5], order=1, mode='grid-constant')
        self.ink[:] = np.maximum(self.ink, mask)


def helmet(p):
    x, y, z, _ = p.T
    u = abs(x)
    r = Relief(p, .84)
    # Stepped brow, twin running seals on the crown and two inset cheek intakes.
    brow = y - 1761 - .3 * u - .32 * np.maximum(u - 52, 0)
    front = (z > 8) & (u > 8)
    r.cut(brow, front, 1.6)
    r.panel += .94 * front * fill(brow)
    r.cut(u - 16 - sat((47-z) / 65) * 20, (y > 1798 + .45 * z), 1.6)
    r.cut(u - 9, (y > 1803 + .43 * z), .86)
    r.port(u - 61, brow - 7, 3.65, z > 18)
    cheek = (z > -7) & (u > 61)
    v = y - 1693 + .20 * (z - 37)
    panel = plate(z - 38, v, 34, 19, 9)
    r.cut(panel, cheek, 1.75)
    r.panel += .5 * cheek * fill(panel)
    r.port(z - 15, v, 6, cheek)
    slots = (z > 26) & (z < 57) & cheek
    for centre in (32, 40, 48):
        r.cut(plate(z + .28 * v - centre, v, 1.3, 9, 1), slots, 2.2)
    # Temporal sensor unit and nape access hatch.
    side = u > 81
    r.port(z + 39, y - 1752, 7, side)
    r.port(z - 3, y - 1749, 3.8, side)
    r.brass += side * band(y, 1749, 1.1) * band(z, -11, 5)
    r.cut(plate(u, y - 1758, 55, 49, 18), z < -71, 1.7)
    r.port(u - 41, y - 1734, 4.7, z < -67)
    r.ink += (z < -96) * band(y, 1777, 3) * band(u, 13, 8)
    return r


def suit(p):
    x, y, z, _ = p.T
    u = abs(x)
    r = Relief(p, 1.46)
    # Split sternum, lower impact face, recessed captive bolts and lot marking.
    chest = (z > 20) & (u < 166)
    seam = y - 1355 - np.maximum(u - 80, 0) * .7
    r.cut(seam, chest, 2.3)
    r.panel += .74 * chest * fill(seam) * (y > 1317)
    r.cut(u - 26, chest * band(y, 1407, 29), 1.8)
    r.port(u - 28, y - 1341, 5.4, chest)
    r.port(u - 121, y - 1440, 5.4, chest)
    r.port(u - 39, y - 1484, 4.3, chest)
    r.label(x - 71, y - 1415 - x * .075, 2.75)
    r.ink *= chest
    r.brass += chest * band(y - .075 * u, 1399, 1.7) * band(x, 52, 8)
    r.ink += chest * band(y - .075 * u, 1399, 1.3) * band(x, 81, 18) * band(x % 5, 2, 1.1)
    # Spine couplings, scapulae and dorsal retention slots.
    back = (z < -19) & (u < 169)
    r.cut(plate(u - 68, y - 1408, 31, 26, 11), back, 2.1)
    r.port(u - 47, y - 1421, 5, back)
    r.port(u - 113, y - 1379, 5, back)
    spine = (u < 20) & (y > 1100) & (y < 1461) & back
    r.port(u, (y - 1120 + 29) % 64 - 29, 7, spine)
    r.panel += .62 * spine
    # Mirror the forearm and upper-arm frames in operative/build.py.
    arm = np.column_stack([u - 183.18, y - 1510.17, z + 19.17])
    upper = unit(np.array([.6, -.8, -.06], F))
    lower = unit(np.array([.5, -.85, .16], F))
    for axis, length in ((upper, 319.5), (lower, 282.2)):
        front = unit(np.cross(axis, [1., 0., 0.])).astype(F)
        a, b = arm @ axis, arm @ front
        outside = (u > 155) & (arm @ np.cross(front, axis) > 0) & (a < length)
        if axis is upper:
            r.port(b, a - 40, 10.5, outside)
            r.cut(plate(b, a - 30, 46, 32, 16), outside, 2.5)
            r.port(abs(b) - 36, a - 32, 4.8, outside)
            r.ink += outside * band(a - .35 * b, 189, 4) * band(b, 0, 17)
            r.ink += outside * band(a - .35 * b, 203, 2) * band(b, 0, 17)
        else:
            r.cut(plate(b, a - 144, 23, 76, 15), outside, 2.5)
            r.port(b, a - 140, 8.5, outside)
            r.port(b, abs(a - 144) - 62, 5, outside)
        arm -= axis * length
    # Segmented shin guards and sole edges. Keep the knee free of a central fixing.
    side = u - 111
    r.port(abs(side) - 29, y - 662, 5.2, z > 15)
    r.port(abs(side) - 37, y - 814, 5, z > 15)
    thigh = (z > 22) & (u < 175)
    r.cut(plate(side-28, y-741, 13, 55, 8), thigh, 1.9)
    for h in (716, 728, 740):
        r.cut(plate(side-28, y-h+.28*side, 8, 1.8, 1), thigh, 2.)
    r.brass += thigh * band(side, 28, 5) * band(y, 776, 3.4)
    r.ink += thigh * band(side, -16, 9) * band(y + .42*side, 757, 3.5)
    shin = (z > 14) & (u < 178)
    r.cut(plate(side, y - 316, 18 + (y - 316) * .035, 124, 15), shin, 2.2)
    r.port(side, abs(y - 316) - 107, 4.8, shin)
    for h in (81, 99, 117):
        r.cut(plate(side, z-h, 29, 4, 3), y < 140, 1.9)
    r.cut(z - 128, y < 130, 2.4)
    r.cut(147 - z + .55 * abs(side), y < 115, 2.1)
    r.port(abs(side) - 27, z - 145, 4, y < 118)
    r.panel += .56 * (z > 128) * (y < 130)
    return r


def gauntlet(p):
    x, y, z, end = p[:, :4].T
    # Unroll the upper and lower shells round the shaft. Span stays constant
    # across poses while the two telescoping sections vary with elbow reach.
    t = np.arctan2(y, abs(z)) * 28
    u = abs(t)
    split = .44 * end - 6
    aft = x >= split
    a = np.where(aft, x - split, x - 15.6)
    b = np.where(aft, end - x, split - x)
    r = Relief(p, .53)
    # Double perimeter seal, head and tail fixings, recessed driver strip.
    d = np.maximum.reduce((u - 28, 6-a, 6-b,
                           (u - 13 - a) * .72, (u - 13 - b) * .72))
    r.cut(d, w=1.2)
    r.panel += .80 * fill(-d)
    r.cut(d - 3.3, (u > 21) & (a > 9) & (b > 9), .58)
    r.port(u - 19, np.minimum(a, b) - 12.5, 2.8)
    rail = plate(t, a - 24, 8, 17, 4.5)
    r.cut(rail, w=.9)
    r.panel += fill(rail)
    r.port(t, a - 15, 3.9)
    r.cut(plate(t, a - 31, 3, 7, 1.9), w=1.2)
    r.brass += band(t, 0, 1.2) * band(a, 31, 4.9)
    # Damping vents on the long section, service markings on the distal shell.
    for distance in (38, 44, 50, 56):
        r.cut(plate(u - 14, b + .3*u - distance, 7.3, .76, 1), aft, 1.25)
    r.label(a - 61, t - 12, 1.14)
    r.ink += band(a, 61, 11.3) * band(t, 5.4, .5)
    r.ink += band(a, 61, 11.3) * band(t, 2.5, 1.2) * band(a % 1.8, .8, .4)
    r.brass += band(a + .32 * t, 60, 4) * band(t, -19, 2)
    r.ink += band(a + .32 * t, 67, 1.6) * band(t, -19, 2)
    r.ink *= ~aft
    r.brass += aft * band(u, 17, 1.2) * band(a, 60, 8) * band((a + .3*u) % 4, 2, .83)
    r.cut(plate(t, a - 69, 8, 18, 5), aft, .9)
    r.cut(plate(t, a - 69, 3, 10, 1), aft, .6)
    return r


def fingers(p):
    u, v, a, b = p[:, 4:].T
    r = Relief(p, .44)
    r.cut(plate(u, v, a - 2.4, b * .49, 2.3), w=.67)
    r.port(abs(u) - a + 5.4, v, 1.58)
    r.panel += .7 * fill(b*.49 - abs(v))
    return r


def collar(p):
    x, y, z = p[:, :3].T
    r = Relief(p, .5)
    # Twelve index positions and six retention screws around the lock ring.
    v = np.arctan2(y, z) * 6 / np.pi
    r.port(x - 7.7, ((v+1) % 2 - 1) * 14, 2.3)
    r.cut(plate(x - 7.7, (v % 2 - 1)*14, 2.1, 3.4, 1.2), w=.82)
    r.brass += band(x, 7.7, 1.) * band(v % 2, 1., .14, .05)
    return r


def finish(source, target, name):
    body = name == 'operative'
    tex = source / 'textures'
    color, orm, normal = maps(tex, name)
    light = np.array(Image.open(tex / f'{name}_emission.png')).max(-1) > 20
    n = len(orm)
    p = positions(source / f'{name}.gltf', n, body)
    ao = orm[..., 0] / 255
    rough = orm[..., 1].copy()
    metal = orm[..., 2] >= 128
    used = (rough > 5) & ~light
    coat = used & ~metal & (rough < (108 if body else 115))
    weave = used & ~metal & ((rough > 140) & (rough < 185) if body else rough > 191)
    grip = used & ~metal & (rough >= 192 if body else (rough >= 115) & (rough < 192))

    rng = np.random.default_rng(137)
    fleck = noise(rng, n, 1)
    clump = noise(rng, n, 4)
    stain = noise(rng, n, 15)
    # Ridges catch abrasion. Use the baked bevel normal, gated by exposure.
    # Long shallow scratches split into dotted runs as they cross the grain.
    bevel = sat((253 - normal[..., 2]) / 42)
    scuff = sat((.92 * bevel + .16 * clump + .17 * fleck - .45) * 1.85)
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    stride = 99 if body else 37
    line = y + .39 * x + .73 * z + .045 * clump
    scratch = band(line % stride, 11, .35 if body else .19, .8 if body else .4)
    scratch *= sat(.36 + .92 * stain + .38 * clump + .22 * fleck)
    wear = (scuff + scratch * .78) * (coat | metal) * used * ao ** .7
    print(name, 'decorating', flush=True)
    if body:
        # Bring the black ceramic clear of the darker textile in scene lighting.
        color[coat] *= np.array([1.86, 1.93, 1.91], F)
        color[weave] *= np.array([.91, .90, .90], F)
        # The rest-pose bake shadowed the fabric all the way to black under
        # plates. Shoulders and knees uncover those spots in the live poses.
        # Keep a soft contact shadow and undo the matching grime in bakeutil.
        suit_mask = used & (p[..., 3] < 1.5)
        joints = np.maximum(sat((y-1330)/90), band(y, 535, 100, 90))
        floor = (.34 + .36 * joints) * suit_mask
        exposed = np.hypot(ao, floor * np.sqrt(1 - ao * ao))
        color *= np.sqrt((1 + exposed) / (1 + ao))[..., None]
        orm[..., 0] = 255 * exposed
        ao = exposed
        # A few tiny folded triangles (notably just above the abdomen)
        # baked backwards. Keep tangent normals in the upper hemisphere.
        normal[suit_mask, 2] = 127.5 + abs(normal[suit_mask, 2] - 127.5)
        visor = used & metal & (rough < 39)
        color[visor] *= np.array([.75, 1.19, 1.26], F)
        wear[visor] *= .04
        areas = [(used & (p[..., 3] > 1.5) & ~visor, helmet),
                 (used & (p[..., 3] < 1.5) & (coat | metal), suit)]
    else:
        color[coat] *= np.array([.86, .92, .92], F)
        color[weave] *= np.array([.76, .76, .78], F)
        areas = [(coat & (rough >= 69) & (x > 14), gauntlet),
                 (coat & (rough < 69) & (p[..., 6] > 0), fingers),
                 (used & metal & (rough >= 97) & (x > 4) & (x < 12), collar)]
    # Nylon diagonal yarn crossovers and a coarser, vulcanised grip tread.
    u, v, w = p[weave, :3].T
    pitch = 6.8 if body else 3.6
    thread = np.cos(TAU * (u + .64*w + v) / pitch) * np.cos(TAU * (u - v + .64*w) / pitch)
    diamond = np.sin((x+y+z) * (1.2 if body else 3.2)) * np.sin((x-y-z) * (1.2 if body else 3.2))
    height = .025 * fleck * coat + .044 * fleck * grip - .14 * wear
    height[weave] = .16 * thread + .054 * fleck[weave]
    height[grip] += .19 * diamond[grip]
    tooth = (1.95 * fleck + 2.1 * clump + 2.95 * stain) * used
    tooth[weave] += 6.8 * thread
    tooth[grip] += 4.5 * diamond[grip]
    tooth[metal] += 2 * np.sin(TAU * x[metal] * .72)
    color += ((tooth + 55 * wear) * ao)[..., None]
    orm[..., 1] += used * (5.1 * fleck + 6 * clump + 8.5 * stain + 7 - 21 * wear)
    orm[..., 2] += 93 * wear * coat
    for mask, draw in areas:
        r = draw(p[mask])
        edge = r.edge * (.89 + .24 * clump[mask])
        dry = sat(1 - .28 * clump[mask] - .22 * fleck[mask])
        pigment = (r.ink[:, None] * [121, 120, 102] + r.brass[:, None] * [138, 85, 29])
        shadow = sat(1 - .76 * r.recess - .29 * r.panel)
        color[mask] = ((color[mask] + (57 * edge)[:, None] + pigment * dry[:, None]) *
                       shadow[:, None])
        height[mask] += .38 * edge - .82 * r.recess - .26 * r.panel
        orm[mask, 0] *= 1 - r.recess * .48
        orm[mask, 1] += 13 * r.panel - 41 * edge + 11 * r.recess + 9 * r.ink
        orm[mask, 2] += 90 * edge + 33 * r.panel
    # Retain exactly the same material IDs when the paint classifier reruns.
    limits = [6, 39, 108, 192, 256] if body else [6, 69, 97, 115, 192, 256]
    for low, high in zip(limits, limits[1:]):
        mask = (rough >= low) & (rough < high)
        orm[mask, 1] = np.clip(orm[mask, 1], low, high - 1)
    orm[~metal, 2] = np.minimum(orm[~metal, 2], 127)
    save(target / 'textures', name, [color, orm, emboss(normal, height)])


def finish_head(source, target, name):
    """Use the original likeness. Eyes and lips keep their photographed colour.
    The hood uses a repeating knit tile, so fibre drift must wrap both ways."""
    color, orm, normal = maps(source / 'textures', name)
    size = len(orm)
    rng = np.random.default_rng(172)
    fleck = noise(rng, size, 1)
    if name == 'balaclava':
        fibre = ndimage.gaussian_filter(fleck, (4., .85), mode='wrap')
        purl = sat((230 - orm[..., 0]) / 90)
        color *= np.array([.96, .98, 1.035], F)
        color += (fibre * 22 - 6 * purl)[..., None]
        orm[..., 1] += 24 * fibre
        height = .09 * fibre + .043 * fleck
    else:
        # The hair has its own baked material (roughness .60 vs .62 skin).
        skin = orm[..., 1] == 158
        hair = orm[..., 1] == 153
        lightness = color[..., 1]
        mid = ndimage.gaussian_filter(lightness, 3)
        local = np.clip(lightness - mid, -18, 18)
        pores = ndimage.gaussian_filter(fleck, .63)
        height = (.10 * pores + .005 * local) * skin
        color[skin] += (.34 * local[skin] + 2.8 * pores[skin])[:, None]
        orm[skin, 1] += (-5 + 12 * pores - .6 * local + 4 * noise(rng, size, 21))[skin]
        if name == 'operative_head':
            strand = ndimage.gaussian_filter(fleck, (3., .53))
            color[hair] *= (.89 + .19 * strand[hair])[:, None]
            height[hair] += .39 * strand[hair]
            orm[hair, 1] += 18 + 43 * strand[hair]
        else:
            # Darken only the edge of the face patch tucked under the binding.
            distance = ndimage.distance_transform_edt(orm[..., 1] > 0)
            contact = sat(1 - distance / (size * .152)) ** 2
            color[skin] *= (1 - .30 * contact[skin])[:, None]
            orm[skin, 0] *= 1 - .55 * contact[skin]
    save(target / 'textures', name, [color, orm, emboss(normal, height)])


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument('names', nargs='*', help='Rebuilt models. Defaults to all.')
    parser.add_argument('--source', type=Path, default=ASSETS, help='Clean character bake directory')
    args = parser.parse_args()
    names = ['operative'] + sorted(d.name for d in ASSETS.glob('fp_arms*') if d.is_dir())
    for name in args.names or names:
        if name not in names:
            parser.error(f'Unknown character {name}. Select from {names}')
        source = args.source / name
        target = ASSETS / name
        finish(source, target, name)
        if name == 'operative':
            for detail in ('operative_head', 'balaclava', 'balaclava_face'):
                finish_head(source, target, detail)


if __name__ == '__main__':
    main()
