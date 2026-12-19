"""Common hardware finishes and glTF I/O. Geometry is in glTF rest space (+Z forward).

Every implant has one PBR atlas and one surface per bone. UV2.x protects machined
metal, seals and lamps from repainting. UV2.y carries the plate's reference
luminance in linear space, avoiding a texture readback on the phone.
"""
import json
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[3]
OUT = ROOT / 'assets/augments/passives'
PARTS = ROOT / 'data/body/parts'
MAPS = ('emission', 'normal', 'orm', 'basecolor')

# Shell, recognition stripe, indicator glass.
FINISHES = {
    'Ghost':      ('465349', 'b2c5ad', '8bffd0', 'af1 cm1 dg3 ft1 gp1 kd2 nw4'),
    'Handler':    ('305155', 'b48d58', '38f4da', 'cb4 dt2 fb1 hs5 km1 nl3 pc3 pc5 sb2 sv3'),
    'Juggernaut': ('575740', 'c69746', 'ffa446', 'ch2 ct7 dl1 ds2 fr2 hm5 lf8 tn9'),
    'Marksman':   ('475961', 'cad8d2', '6edcff', 'fc1 mr1 ob5 ql2 sa2 sr3 tg6 tl3 vs1'),
    'Reaper':     ('633d38', 'ce553b', 'ff5934', 'em2 er2 hn1 kd4 ks2 rp2 sp6 sr7 bw6 mw7'),
    'Wraith':     ('383d4d', '8797a9', '97baff', 'ab1 cb1 hp4 ir3 oc2 sb4'),
}
FAMILY = {code: name for name, (*_, codes) in FINISHES.items() for code in codes.split()}


def rgb(value):
    return np.array(list(bytes.fromhex(value)), dtype=np.float32)


def pigments(code):
    return [rgb(c) for c in FINISHES[FAMILY[code]][:3]]


def luminance(color):
    return np.power((color / 255 + .055) / 1.055, 2.4) @ np.array([.2126, .7152, .0722])


def array(gltf, data, index):
    field = gltf['accessors'][index]
    view = gltf['bufferViews'][field['bufferView']]
    dtype = {5126: '<f4', 5123: '<u2', 5125: '<u4'}[field['componentType']]
    dim = {'VEC2': 2, 'VEC3': 3, 'SCALAR': 1, 'MAT4': 16}[field['type']]
    pos = view.get('byteOffset', 0) + field.get('byteOffset', 0)
    return np.frombuffer(data, dtype=dtype, offset=pos, count=field['count'] * dim).reshape(-1, dim)


def append(gltf, data, values, kind='VEC2'):
    index = kind == 'SCALAR'
    array_data = np.ascontiguousarray(values, '<u2' if index else '<f4')
    field = dict(bufferView=len(gltf['bufferViews']), count=len(array_data),
                 componentType=5123 if index else 5126, type=kind)
    if kind == 'VEC3':
        field.update(min=array_data.min(0).tolist(), max=array_data.max(0).tolist())
    gltf['accessors'].append(field)
    gltf['bufferViews'].append(dict(buffer=0, byteOffset=len(data), byteLength=array_data.nbytes,
                                    target=34963 if index else 34962))
    data.extend(array_data.tobytes())
    data.extend(b'\x00' * (-len(data) % 4))
    return len(gltf['accessors']) - 1


def save(name, gltf, data, maps, output=OUT):
    folder = output / name
    (folder / 'textures').mkdir(parents=True, exist_ok=True)
    for suffix, im in zip(MAPS, maps):
        path = folder / 'textures' / f'{name}_{suffix}.png'
        Image.fromarray(np.rint(im).clip(0, 255).astype('uint8')).save(path)
    gltf['buffers'] = [dict(byteLength=len(data), uri=name + '.bin')]
    (folder / (name + '.bin')).write_bytes(data)
    (folder / (name + '.gltf')).write_text(json.dumps(gltf, indent='\t', separators=(',', ':')) + '\n')


# Atlas coordinates. Repeat the same finish on each face, with a six-pixel
# gutter around the chip line to keep the first mips clean.
TILES = ('plate', 'alloy', 'seal', 'steel', 'chrome', 'stripe', 'brass', 'weave',
         'lamp', 'label', 'vent', 'tread', 'glass', 'bolt', 'caution', 'gauge')
KEEP = dict(plate=0, alloy=.19, seal=.83, steel=.66, chrome=1, stripe=.38, brass=.89,
            weave=.08, lamp=1, label=.25, vent=.1, tread=.24, glass=.84, bolt=1, caution=.25, gauge=.9)


def atlas(code):
    """Weathered composite, knurled grips, brushed steel, socket heads, service labels and glass."""
    shell, stripe, lamp = pigments(code)
    atlas = np.zeros((4, 256, 256, 3), np.float32)
    rng = np.random.default_rng(int(code, 36))
    j, i = np.mgrid[:64, :64]
    x, y = (i - 6) / 51, (j - 6) / 51
    d = np.minimum.reduce([x, 1 - x, y, 1 - y])
    r = np.hypot(x - .5, y - .5)
    pattern = np.mod((j + i) // 3, 2) ^ np.mod((j - i) // 6, 2)
    font = Image.new('1', (64, 64))
    pen = ImageDraw.Draw(font)
    pen.text((32, 32), code[:2].upper() + '-' + code[2], fill=1, anchor='mm', font_size=18)
    pen.rectangle((11, 42, 38, 44), 1)
    for k in range(43, 54, 4):
        pen.line((k, 42, k, 44), 1, 2)
    specs = [
        (shell, 122, 51), (rgb('3d4346'), 103, 176), (rgb('202327'), 186, 8), (rgb('889198'), 94, 218),
        (rgb('c6c9c5'), 62, 245), (stripe, 137, 35), (rgb('b78954'), 100, 215), (shell * .79, 163, 37),
        (lamp * .29, 48, 45), (shell, 129, 43), (shell, 141, 50), (shell * .65, 192, 8),
        (lamp * .24, 42, 142), (rgb('979790'), 90, 226), (shell, 137, 35), (rgb('151820'), 71, 110),
    ]
    for n, (mat, (base, rough, metal)) in enumerate(zip(TILES, specs)):
        u, v = n % 4 * 64, n // 4 * 64
        em, normal, orm, col = atlas[:, v:v + 64, u:u + 64]
        orm[:] = (246, rough, metal)
        col[:] = base
        grain = rng.normal(0, 1, i.shape)
        noise = np.asarray(Image.fromarray(rng.normal(0, 1, (12, 12)).astype('f')).resize((64, 64),
                           Image.Resampling.BICUBIC))
        ridge = d.clip(0, .06) * 10
        if mat in ('steel', 'brass', 'chrome', 'alloy'):
            col += rng.normal(0, 5, (64, 1, 1))
        if mat in ('weave', 'tread'):
            col += (pattern[..., None] - .5) * 14
            ridge += pattern * .12
        if mat == 'vent':
            slit = (abs(x - .5) < .39) & (abs(y - .5) < .39) & ((j + i // 9) % 10 < 5)
            col[slit] *= .36
            ridge[slit] -= .5
            orm[slit, 0] = 111
        if mat == 'bolt':
            head = np.maximum(abs(x - .5), .5 * abs(x - .5) + .866 * abs(y - .5))
            col[r > .4] *= .2
            col[head < .21] *= .21
            ridge[r < .4] += .5
            ridge[head < .21] -= .55
        if mat == 'caution':
            col[((i + j // 2) % 21 < 10) & (abs(y - .5) < .36)] = stripe
        if mat == 'label':
            col[np.asarray(font)] = rgb('d2cfba')
            col[(j > 15) & (j < 21)] = stripe
        if mat == 'gauge':
            k = (abs(x - .5) < .32) & (abs(y - .5) < .43) & (j % 7 < 4)
            em[k & (y > .34)] = lamp * .77
            col[k] = stripe * .61
        if mat == 'glass':
            col *= (1 + np.cos(r * 29) * .31)[..., None]
            col[np.hypot(x - .36, y - .28) < .073] = rgb('d4edf0')
            em[:] = (np.exp(-((r - .306) * 19) ** 2) * .76)[..., None] * lamp
        if mat == 'lamp':
            em[:] = lamp * .79
        col *= (1 + grain[..., None] * .037 + noise[..., None] * .048)
        orm[..., 1] += grain * 4 + noise * 9
        if mat not in ('lamp', 'glass', 'gauge', 'bolt'):
            # A dark rebate with a discontinuous exposed lip. Fine scuffs stop at its edge.
            col[d < .04] *= .61
            chips = (abs(d - .044) < .017) & (noise + grain * .36 > .1)
            col[chips] = col[chips] * .34 + rgb('777d7b')
            orm[chips] = (243, 92, 184)
        dy, dx = np.gradient(ridge + .018 * grain + .017 * noise)
        normal[:] = np.stack([-dx * 179 + 128, dy * 179 + 128, np.full_like(x, 250)], -1)
        # Clamp into gutters, including around gauges and labels.
        atlas[:, v:v + 64, u:u + 64] = atlas[:, v + j.clip(6, 57), u + i.clip(6, 57)]
    return atlas
