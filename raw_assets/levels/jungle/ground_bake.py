"""Finish Red Teak's Cycles terrain bake in its existing UV2 atlas.

Bake small-scale occlusion and soil colour into RGB. Pack soil variation and
standing water into alpha. Keep fix_alpha_border off in Godot so dry texels retain their RGB.
No decals, shadow receivers or extra texture lookups at run time.
"""
import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter, maximum_filter

import clearing
from jkit import Noise2, sample, smoothstep


def contacts(lit, grid, size, breaks):
    """Project only the bottom 20 cm of the actual props onto the ground.
    Clip upright faces at that height to avoid shadows along a leaning tree
    or across a ramp. A narrow core with a wider falloff keeps feet readable.
    """
    world, uv = np.array(breaks).T
    mask = Image.new("L", (size, size))
    draw = ImageDraw.Draw(mask)
    for ob in lit:
        mesh = ob.data
        xyz = np.empty(len(mesh.vertices) * 3, np.float32)
        mesh.vertices.foreach_get("co", xyz)
        xyz = xyz.reshape(-1, 3)
        h = xyz[:, 2] - sample(grid, xyz[:, 0], xyz[:, 1])
        xy = np.interp(xyz[:, :2], world, uv) * size
        xy[:, 1] = size - xy[:, 1]
        for face in mesh.polygons:
            ids = list(face.vertices)
            low = min(h[ids])
            if low > .2 or max(h[ids]) < -.12:
                continue
            points = []
            i = ids[-1]
            for j in ids:
                if (h[i] <= .2) != (h[j] <= .2):
                    t = (.2 - h[i]) / (h[j] - h[i])
                    points.append(tuple(xy[i] + t * (xy[j] - xy[i])))
                if h[j] <= .2:
                    points.append(tuple(xy[j]))
                i = j
            if len(points) >= 3:
                draw.polygon(points, fill=255)
    core = maximum_filter(np.asarray(mask, np.float32) / 255, 3)
    return (1 - .62 * gaussian_filter(core, 1.55)) * (1 - .38 * gaussian_filter(core, 5.2))


def soil(x, y, height):
    """Return linear colour multipliers and pooled water at the texel centres."""
    fine = Noise2(57, .34, 3)(x, y)
    patch = clearing.ROUGH(x, y)
    foot, lane, distance = clearing.traffic(x, y)
    dry = foot * (.5 + .5 * smoothstep(-.4, .4, fine))
    # Two broken tracks with a shallow lip and individual chevron impressions.
    axle = distance - 1 + .065 * fine
    width = abs(axle)
    wear = smoothstep(7, 13, x) * np.clip(.87 + .52 * patch + .45 * fine, 0, 1)
    rut = (1 - smoothstep(.15, .32, width)) * wear
    lip = (1 - smoothstep(0, .14, abs(width - .32))) * wear
    tread = smoothstep(-.42, .3, np.sin((x + .63 * width + .12 * patch) * 21)) * rut

    # Puddles in low wheel ruts and individual depressions along paths.
    # The actual height grid breaks up the banks; fine noise frays the edges.
    pool = np.zeros_like(x)
    for cx, cy, rx, ry, tilt in (
        (-5.3, -2.55, 1.18, .55, -.47), (-6.6, -2.08, .55, .33, -.4),
        (-1, -1.38, .68, .33, .18), (-12, 1.66, .52, .91, .3),
        (-3.3, -8.5, .59, 1.23, .3), (5.2, -4.5, .54, .77, .25),
        (9, -3.3, 1.5, .68, .33), (13, -1.92, 1.3, .41, .43),
        (17.6, 1.12, 1.67, .57, .16), (23.4, .22, 1.2, .36, .21),
        (25.6, 2.9, 1.68, .37, .48), (33, 2.84, 1.77, .5, -.03),
        (37, 5.06, 1.6, .42, -.14), (44.9, 1.85, 1.28, .53, -.12),
    ):
        radius = ((x - cx) / rx)**2 + ((y - cy - (x - cx) * tilt) / ry)**2
        pool = np.maximum(pool, 1 - radius)
    bank = pool + .62 * fine + .35 * patch - height * 2.3
    damp = smoothstep(.02, .58, bank) * smoothstep(0, .21, pool)
    water = smoothstep(.39, .61, bank) * smoothstep(.04, .26, pool)
    water = np.maximum(water, rut * smoothstep(.44, .78, patch - fine * .35))
    # Wood dust at cut ends, and charcoal around the stone ring.
    dust = np.zeros_like(x)
    for cx, cy in ((17, 10), (26.5, 10), (30, .5), (15.2, -2.5), (22, -8.6), (32, 12)):
        dust = np.maximum(dust, 1 - smoothstep(.32, 2.05, np.hypot(x-cx, y-cy) + .63*fine + .47*patch))
    ash = 1 - smoothstep(.7, 1.63, np.hypot(x - 1.5, y + 6) + fine * .4)
    value = np.clip(1 + .44*patch + .28*fine + .48*lip + .25*dry + .38*lane, .56, 2.05)
    value *= (1 - .28*rut - (.5 + .2*fine)*tread) * (1 - .47*damp) * (1 - .74*ash)
    tint = 1 + dust[..., None] * [1.3, 1., .24] + dry[..., None] * [.07, .21, .23]
    return value[..., None] * tint, water, fine


def finish(encoded, lit, layout, breaks):
    """Finish a north-up, square-root encoded RGB lightmap and return RGBA."""
    light = encoded.astype(np.float32) / 255
    size = light.shape[0]
    hm = layout["heightmap"]
    grid = np.array(hm["data"]).reshape(hm["d"], hm["w"])[::-1]
    mask = np.full((size, size), .18, np.float32)
    # Work on just the clearing and feather back to the original bake outside.
    world, uv = np.array(breaks).T
    axis = np.interp((np.arange(size) + .5) / size, uv, world)
    rows = (axis[::-1] > -18) & (axis[::-1] < 20)
    cols = (axis > -24) & (axis < 58)
    x, y = np.meshgrid(axis[cols], axis[::-1][rows])
    colour, puddles, fine = soil(x, y, sample(grid, x, y))
    fade = smoothstep(-23, -17, x) * smoothstep(57, 49, x) * smoothstep(-17, -12, y) * smoothstep(19, 14, y)
    region = np.ix_(rows, cols)
    # Lift the deep shade under the canopy along the haul route before
    # applying the tread and contact masks, preserving their local contrast.
    lane = 1 - smoothstep(1.6, 4.2, clearing.distance(x, y, clearing.ROAD))
    fill = fade * lane * smoothstep(7, 16, x) * .036
    energy = light[region] ** 2
    energy += fill[..., None] / (1 + 32 * energy)
    light[region] = np.sqrt(energy * (1 + fade[..., None] * (colour - 1)))
    light *= np.sqrt(contacts(lit, grid, size, breaks))[..., None]
    # Dry texels use 0–.36 to break up the metre-wide terrain triangles.
    # Water takes .4–1 and tapers into the same dry soil at the banks.
    dry = np.clip(.18 + .31 * fine * fade, 0, .36)
    mask[region] = dry + (1 - dry) * puddles * fade
    rgba = np.dstack([light, mask])
    return (np.clip(rgba, 0, 1) * 255 + .5).astype(np.uint8)
