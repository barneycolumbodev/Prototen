"""Final material pass for the 20 detailed Blender-baked implants.

Run on fresh glTF exports made by each <part>/build.py at its default 1024 px.
    python3 raw_assets/augments/passives/refinish.py --source /path/to/passives [code ...]

The source directory mirrors assets/augments/passives. For a byte-identical
rebuild from the original Cycles bakes, use that subtree of revision 710b71a.
Never stack weathering on a previously finished export. NumPy, Pillow, SciPy.
"""
import argparse
import json
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt, gaussian_filter

from finish import OUT, MAPS, append, array, save, pigments, rgb, luminance

BLENDER = sorted(p.parent.name[:3] for p in Path(__file__).parent.glob('*/build.py'))


def projection(xyz, uv, indices, field):
    """Barycentric rest position at each live texel, for continuous markings over UV seams."""
    n = len(field)
    uv = uv * n - .5
    for tri in indices.reshape(-1, 3):
        q = uv[tri]
        x0, y0 = np.maximum(0, np.ceil(q.min(0)).astype(int))
        x1, y1 = np.minimum(n, np.floor(q.max(0)).astype(int) + 1)
        if x1 <= x0 or y1 <= y0:
            continue
        a, b, c = q
        u, v = b - a, c - a
        d = u[0] * v[1] - u[1] * v[0]
        if abs(d) < 1e-6:
            continue
        x = np.arange(x0, x1, dtype='f')[None, :] - a[0]
        y = np.arange(y0, y1, dtype='f')[:, None] - a[1]
        s = (v[1] * x - v[0] * y) / d
        t = (u[0] * y - u[1] * x) / d
        good = (s >= 0) & (t >= 0) & (s + t <= 1)
        p, q, r = xyz[tri]
        field[y0:y1, x0:x1][good] = p + s[good, None] * (q - p) + t[good, None] * (r - p)


def bands(code, xyz):
    """Maintenance stripes, chevrons, ankle reflectors and small charge indicators (mm)."""
    x, y, z = xyz.transpose(2, 0, 1)
    x = abs(x)
    led = np.zeros_like(y, bool)
    if code == 'ct7':
        # A break in the stripes clears the original CLASS IV and serial stencils.
        shoulder = y + .60 * (x - 290)
        d = np.where(x > 184, shoulder - 1519, y - 1256 - .34 * x)
        d = np.where(y < 1192, abs(x - 72) - 14, d)
        mark = (((d >= 0) & (d < 11)) | ((d > 16) & (d < 20))) & ((x > 184) | ((x > 35) & (x < 141)))
        led = (x > 280) & (abs(d + 12) < 3.5) & (abs(z + 17) < 29)
    elif code == 'rp2':
        d = np.where(x > 150, y + .4 * (x - 230) - 1498, y - 1280 - .68 * x)
        mark = (abs(d) < 5) | (abs(d + 10) < 2)
        led = (abs(x) < 3) & (abs(y - 1390) < 58)
    elif code == 'tn9':
        d = np.where(y < 700, y - 393, y - 1151 - .37 * (x - 461))
        mark = (abs(d - 17) < 4) | (abs(d + 16) < 3)
        led = abs(d) < 3.6
    elif code == 'tl3':
        d = y - 1034 - .49 * (x - 512)
        mark = abs(d + 6) < 1.6
        led = (abs(d - 4) < 1.35) & (z > -12) & (z < 19)
    elif code == 'dl1':
        mark = ((z < -115) & (abs(y - 1010 - .31 * x) < 8)) | ((x > 110) & (abs(y - 1503) < 8))
    elif code in ('em2', 'hm5', 'ks2', 'kd2', 'sp6', 'hs5'):
        d = {
            'em2': np.where(y > 1250, y - 1360, y - 1112),
            'hm5': np.where(y > 1150, y - 1388, np.where(y > 960, y - 1022, y - 704)),
            'ks2': y - 1161, 'kd2': np.where(y < 275, y - 190, y - 385),
            'sp6': np.where(y < 400, y - 222, y - 458), 'hs5': y - 1118,
        }[code]
        mark = (abs(d) < 5) | (abs(d - 12) < 2)
    else:
        center = {'cm1': 1406, 'dg3': 1008, 'fc1': 1035, 'mr1': 1860,
                  'nl3': 1690, 'ob5': 1786, 'pc3': 1197, 'sa2': 1600, 'vs1': 1707}[code]
        d = y - center
        mark = (abs(d) < 1.7) | (abs(d - 5) < .8)
    return mark, led


def fit_shell(code, piece, positions):
    """Clear raised suit panels. Keep each bolt, inset and edge on its parent plate."""
    x, y, z = positions.T
    side = np.sign(x)
    if code == 'sa2':
        # The old lead caught on the pauldron when the arm came down.
        x[:] = side * np.minimum(abs(x), .067 + (abs(x) - .067) * .111)
    elif code == 'rp2' and 'upper_arm' in piece:
        # Clear the shoulder hardpoint and the leading edge of the shoulder cap.
        x += side * .013
        y += .008
        z += .004
    elif code == 'cm1':
        x += side * .006
        z += -.003 if 'chest' in piece else .001
    elif code == 'tl3' and 'forearm' in piece:
        # The two ends of the saddle used to overshoot the inside of the wrist.
        # Fold the hidden ends inside, leaving the hexagonal seat untouched.
        axis = np.array((.84 * side[0], .525, .15))
        transverse = np.array((-.20 * side[0], 0, .98))
        local = positions - [.516 * side[0], 1.015, .007]
        along = local @ axis
        across = local @ transverse
        inside = np.minimum(along, 0)
        positions -= .82 * inside[:, None] * axis
        positions -= .75 * ((across - np.clip(across, -.021, .021)) *
                             np.clip(-inside / .016, 0, 1))[:, None] * transverse


def refinish(path):
    name = path.stem
    code = name[:3]
    g = json.loads(path.read_text())
    data = bytearray(path.with_suffix('.bin').read_bytes())
    maps = {Path(i['uri']).stem.split('_')[-1]: path.parent / i['uri'] for i in g['images']}
    # Only the broad wrapped carapace and the whole-body load frame justify a 1k set.
    n = 1024 if code in ('ct7', 'dl1') else 512
    em, normal, orm, color = [np.asarray(Image.open(maps[k]).convert('RGB').resize((n, n),
                              Image.Resampling.LANCZOS), dtype='f') for k in MAPS]
    xyz = np.zeros_like(color)
    attrs = []
    for mesh in g['meshes']:
        assert len(mesh['primitives']) == 1
        p = mesh['primitives'][0]
        a = p['attributes']
        if 'TEXCOORD_1' in a:
            raise ValueError(f'Expected a fresh Blender bake for {name}')
        positions = array(g, data, a['POSITION'])
        fit_shell(code, mesh['name'], positions)
        field = g['accessors'][a['POSITION']]
        field.update(min=positions.min(0).tolist(), max=positions.max(0).tolist())
        uv = array(g, data, a['TEXCOORD_0'])
        projection(positions * 1000, uv, array(g, data, p['indices']), xyz)
        attrs.append((a, uv.copy()))
    del positions, uv
    # Extend the new markings a few texels outside UV islands into the bake margin.
    dist, close = distance_transform_edt(xyz[..., 1] == 0, return_indices=True)
    mark, led = bands(code, xyz[tuple(close)])
    mark &= dist <= 4
    led &= dist <= 4
    shell, stripe, lamp = pigments(code)
    rng = np.random.default_rng(int(code, 36))
    noise = rng.standard_normal((n, n), dtype=np.float32)
    patch = gaussian_filter(noise, 4) * 14
    ao, rough, metal = orm.transpose(2, 0, 1)
    if code in ('cm1', 'rp2'):
        # Baked before the plates cleared the suit. Remove the old contact
        # shadow at these two mounts, retaining cell and tile separation.
        obscured = (1 - ao / 255) * (np.abs(xyz[tuple(close)][..., 0]) > 120)
        color *= (1 + obscured[..., None] * .83)
        ao += obscured * 198
    gray = color.mean(2)
    # Separate bright nickel, anodised hardware, dark seals and fired ceramic.
    top = 190 if code in ('tl3', 'tn9') else 153
    enamel = ((top - gray) / 45).clip(0, 1) * ((gray - 20) / 23).clip(0, 1)
    enamel *= (1 - np.ptp(color, 2) / 94).clip(0, 1)
    if code == 'hs5':
        enamel *= .39  # preserve tempered copper
    # Keep signatures from the original bakes (warning bands, gold bolts, tritium).
    coat = shell * (.28 + gray[..., None] / 106)
    amount = enamel[..., None] * .86
    color = color * (1 - amount) + coat * amount
    metal *= 1 - enamel * .53
    rough[:] += 11 * enamel + 4 * noise + 5 * patch
    ao[:] = 255 - (255 - ao) * .91
    grain = 1 + noise * .036 + patch * .029
    color *= (grain * (.84 + ao * .00082))[..., None]
    edge = np.hypot(normal[..., 0] - 128, normal[..., 1] - 128)
    scratches = (edge > 32) & (noise + patch > 1.52) & (gray > 34) & (ao > 100)
    color[scratches] = color[scratches] * .51 + rgb('646969')
    metal[scratches] = 196
    rough[scratches] = 94
    mark &= (gray > 29) & (ao > 81) & (noise + patch < 2.2)
    color[mark] = color[mark] * .18 + stripe * (.56 + gray[mark, None] / 545)
    metal[mark] = 43
    rough[mark] = 141
    # The fin stack keeps its hot core, the sealed tritium cell its green window.
    if code not in ('hs5', 'pc3', 'ob5'):
        em[:] = em.max(2)[..., None] / 255 * lamp * .87
    em[led] = lamp * .78
    # Measure the usable plate, excluding void and hardware, before packing UV2.
    keep = (1 - enamel) * .75
    keep[mark] = .36
    keep[em.max(2) > 39] = 1
    active = (dist == 0) & (keep < .52)
    ref = np.median(luminance(color[active].clip(0, 255)))
    assert np.isfinite(ref) and ref > .002 and em.max() > 75
    soft = gaussian_filter(keep, 1.3)
    for a, uv in attrs:
        x, y = (uv * n).astype(int).clip(0, n - 1).T
        protect = soft[y, x]
        a['TEXCOORD_1'] = append(g, data, np.column_stack((protect, np.full(len(x), ref))))
    save(name, g, data, (em, normal, orm, color))
    print(f'{name}  {n}px  plate Y={ref:.4f}  painted={active.sum() / (dist == 0).sum():.0%}', flush=True)


if __name__ == '__main__':
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument('--source', type=Path, default=OUT)
    ap.add_argument('short_code', nargs='*')
    args = ap.parse_args()
    for code in args.short_code or BLENDER:
        if code not in BLENDER:
            raise ValueError(code)
        refinish(next(args.source.glob(code + '_*/*.gltf')))
