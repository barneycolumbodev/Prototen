"""PBR finishes for the three first-person edged tools. No external bitmaps.

Side projection in the grip's local Y/-Z plane, in mm, before posing the wrist.
Both cheeks use the same die. A strip along the bottom carries the wood grain.
The blade and handle share all three maps but keep separate Godot materials so
the blood pass covers only the cutting head. Works in stock Blender with NumPy.
"""
import bpy
import numpy as np
from field2d import polyline_dist, ss

# Atlas height, side projection height, side extents in millimetres.
LAYOUT = {
    "kb1": (128, 128, (53, 240, -17, 27)),
    "axe": (512, 384, (197, 351, -68, 132)),
    "cleaver": (256, 192, (69, 313, -22, 72)),
}


def finish(obj, name):
    h, split, (l, r, top, bottom) = LAYOUT[name]
    w = 512
    rng = np.random.default_rng(2470)
    x, y = np.meshgrid(np.linspace(l, r, w, dtype=np.float32),
                       np.linspace(top, bottom, split, dtype=np.float32))

    def noise(cols, rows):
        # Interpolated value noise. Different aspect ratios for forging scale,
        # grinding marks, lacquer chips and lengthwise grain in the timber.
        u, v = np.meshgrid(np.linspace(0, cols, w, endpoint=False),
                           np.linspace(0, rows, split, endpoint=False))
        i, j = u.astype(int), v.astype(int)
        a, b = ss(0, 1, u - i), ss(0, 1, v - j)
        grid = rng.uniform(-1, 1, (rows + 1, cols + 1))
        return ((grid[j, i] * (1 - a) + grid[j, i + 1] * a) * (1 - b) +
                (grid[j + 1, i] * (1 - a) + grid[j + 1, i + 1] * a) * b)

    def line(points, width):
        return ss(width + 0.25, width - 0.25, polyline_dist(x, y, points))

    dust = noise(w, split)
    tarnish = noise(14, 8) * 0.5 + noise(56, 35) * 0.3 + 0.2 * dust
    grind = noise(370, 9)
    # A few longer scores from use. Do not bake highlights or cast shadows.
    scars = np.zeros_like(x)
    for _ in range(48):
        cx, cy = rng.uniform(l, r), rng.uniform(top, bottom)
        dx, dy = rng.uniform(2, 16), rng.uniform(-5, 6)
        scars += line([(cx, cy), (cx + dx, cy + dy)], 0.18)
    scars = np.clip(scars * (0.75 + 0.5 * dust), 0, 1)
    rough = 0.33 + 0.14 * tarnish + 0.08 * grind - 0.13 * scars
    metal = np.full(x.shape, 0.9)
    relief = dust * 0.035 - scars * 0.17 + grind * 0.05
    color = np.zeros((*x.shape, 3))

    def coat(mask, tint):
        color[:] = color + (np.array(tint) - color) * mask[..., None]

    if name == "kb1":
        clip = np.maximum((x - 168) / 67, 0)
        belly = np.maximum((x - 150) / 85, 0)
        spine = -13 + 12 * clip ** 1.25
        edge = 23 - 24 * belly ** 2.2
        primary = ss(-0.2, 0.2, y - (edge * 0.60 + spine * 0.40) + tarnish * 0.25)
        color[:] = (0.18, 0.21, 0.235)
        coat(primary, (0.52, 0.56, 0.60))
        coat(ss(1.7, 1.2, edge - y), (0.91, 0.92, 0.94))
        coat(ss(0.7, 0.1, y - spine + tarnish), (0.59, 0.63, 0.66))
        rough += 0.08 - 0.16 * primary
        # Shallow milled fuller with an angled run-out, proof marks at the ricasso.
        groove = line([(91, -5), (167, -5), (188, -4)], 2.4)
        lip = line([(91, -5), (167, -5), (188, -4)], 3.0)
        coat(lip, (0.38, 0.40, 0.42))
        coat(groove, (0.075, 0.095, 0.13))
        relief -= 0.6 * groove + 0.35 * lip
        mark = line([(66, -7), (71, -2), (76, -7)], 0.85)
        mark += line([(66, -3), (71, 2), (76, -3)], 0.85)
        for i in range(3):
            mark += line([(80 + i * 2, -6), (80 + i * 2, -2)], 0.46)
        coat(mark.clip(0, 1), (0.80, 0.71, 0.48))
        metal -= 0.52 * mark.clip(0, 1)
    elif name == "axe":
        # Hammer poll, chipped red enamel and two bands of reflective rescue paint.
        color[:] = (0.33, 0.35, 0.36)
        bite = 83 + 1.6 * tarnish - 0.0028 * (x - 276) ** 2
        cheek = ss(0.4, -0.4, y - bite) * ss(-31, -30, y + tarnish)
        chips = ss(0.5, 0.68, tarnish + dust * 0.29 + 0.22 * np.exp(-abs(y - bite) * 0.33))
        paint = cheek * (1 - chips)
        coat(paint, (0.67, 0.122, 0.078))
        metal -= paint * 0.78
        relief += paint * 0.32
        stripe = abs(y + (x - 273) * 0.25 - 49)
        flash = paint * ((stripe < 5) | ((stripe > 8) & (stripe < 10)))
        coat(flash, (0.96, 0.72, 0.34))
        rough += 0.10 * paint
        # Forging mark on the cheek. No lettering to reflect on the reverse.
        seal = line([(276, -18), (294, 0), (276, 18), (258, 0), (276, -18)], 1.1)
        seal += line([(267, -2), (276, 6), (285, -2)], 1.7)
        seal += line([(272, -6), (276, -2), (280, -6)], 1.1)
        seal = np.minimum(1, seal) * paint
        coat(seal, (0.32, 0.045, 0.022))
        relief -= seal * 0.48
        coat(ss(81, 108, y), (0.67, 0.69, 0.71))
        coat(ss(118, 119, y), (0.91, 0.93, 0.96))
    else:
        # Black forged skin and irregular hammer dimples above a brushed carbon-steel grind.
        color[:] = (0.58, 0.59, 0.58)
        black = ss(20, 14, y - 3 * tarnish)
        coat(black, (0.205, 0.204, 0.196))
        dimples = np.zeros_like(x)
        for i in range(4):
            for j in range(22):
                u = 90 + j * 10 + (i % 2) * 5 + rng.normal()
                v = -13 + i * 7 + rng.normal()
                d = np.hypot((x - u) / 5, (y - v) / 3.5)
                dimples += np.maximum(0, 1 - d * d) ** 2
        relief -= dimples * black * 0.54
        coat(dimples * black * 0.56, (0.095, 0.104, 0.111))
        rough += 0.16 * black
        # Guild stamp and the bright wear around the hanging hole.
        seal = line([(91, -12), (112, -12), (112, 9), (91, 9), (91, -12)], 1.15)
        seal += line([(95, -5), (95, 4), (108, 4), (108, -5)], 1.2)
        seal += line([(101.5, 4), (101.5, -8)], 1.2)
        seal = seal.clip(0, 1)
        coat(seal, (0.82, 0.68, 0.40))
        relief -= seal * 0.46
        metal -= 0.5 * seal
        coat(ss(7.0, 5.7, np.hypot(x - 285, y + 2) + tarnish * 0.5), (0.68, 0.70, 0.72))
        lower = y + 5.5 * np.maximum(0, (x - 78) / 230) ** 2.6
        coat(ss(50, 56, lower), (0.75, 0.77, 0.80))
        coat(ss(64, 65, lower), (0.94, 0.95, 0.96))
        rough -= 0.10 * ss(46, 56, lower)

    color *= (1.0 + 0.20 * tarnish + 0.04 * grind + 0.05 * dust)[..., None]
    coat(scars * 0.36, (0.72, 0.72, 0.73))
    if h > split:
        # Project timber on each side of the shaft. Streaks run the full length.
        rows = h - split
        grain = np.arange(rows)[:, None] * 0.79 + noise(4, 8)[:rows] * 3.9 + dust[:rows] * 0.28
        growth = np.sin(grain) * 0.13 - np.maximum(0, np.sin(grain * 1.64)) ** 8 * 0.22
        brightness = 1 + growth + tarnish[:rows] * 0.34 + dust[:rows] * 0.12
        wood = (0.64, 0.43, 0.25) if name == "axe" else (0.64, 0.46, 0.32)
        color = np.vstack((color, np.array(wood) * brightness[..., None]))
        rough = np.vstack((rough, 0.52 - growth * 0.32))
        metal = np.vstack((metal, np.zeros_like(growth)))
        relief = np.vstack((relief, growth * 0.21))
    dy, dx = np.gradient(relief)
    normal = np.stack((-dx, dy, np.ones_like(dx)), axis=-1)
    normal /= np.linalg.norm(normal, axis=-1, keepdims=True)
    orm = np.stack((np.ones_like(rough), rough, metal), axis=-1)
    images = {}
    for channel, pixels in (("basecolor", color), ("normal", 0.5 + normal * 0.5), ("orm", orm)):
        img = bpy.data.images.new(f"{name}_fp_{channel}", w, h, alpha=False)
        srgb = channel == "basecolor"
        img.colorspace_settings.name = "sRGB" if srgb else "Non-Color"
        rgba = np.ones((h, w, 4), dtype=np.float32)
        rgb = pixels[::-1].clip(0, 1)
        # Blender packs generated byte images as authored, with no view transform.
        rgba[..., :3] = rgb
        img.pixels.foreach_set(rgba.ravel())
        img.pack()
        images[channel] = img

    # Collapse the blade into one surface. Its Godot material name must begin with
    # "blade_" for the dynamic blood coating, and the timber must remain separate.
    mesh = obj.data
    # Joining primitives can leave the active layer on TEXCOORD_1. Keep the
    # atlas on UV0 for the mobile importer and RigidMerge.
    while mesh.uv_layers:
        mesh.uv_layers.remove(mesh.uv_layers[0])
    uv = mesh.uv_layers.new()
    blade = next(i for i, m in enumerate(mesh.materials) if m.name.startswith("blade_"))
    textured = {blade}
    for face in mesh.polygons:
        mat = mesh.materials[face.material_index].name
        is_wood = mat in ("hickory_shaft", "cleaver_wood")
        if mat.startswith("blade_"):
            face.material_index = blade
        elif is_wood:
            textured.add(face.material_index)
        else:
            continue
        for li in face.loop_indices:
            _, u, v = mesh.vertices[mesh.loops[li].vertex_index].co * 1000
            if mat == "blade_axe_poll":
                # Reuse the unpainted poll for the steel collar under the eye.
                u, v = u + 40, 48 + v * 0.5
            if is_wood:
                reach = 405 if name == "axe" else 143
                z_scale = 68 if name == "axe" else 50
                px = (u + 75) / reach
                py = (split + (h - split) * (0.5 - v / z_scale)) / h
            else:
                px = (u - l) / (r - l)
                py = (top + v) / (top - bottom) * split / h
            uv.data[li].uv = (px, 1 - py)
    for slot in textured:
        material = mesh.materials[slot]
        material.use_backface_culling = True
        graph = material.node_tree
        bsdf = graph.nodes["Principled BSDF"]
        tex = {}
        for channel, image in images.items():
            node = graph.nodes.new("ShaderNodeTexImage")
            node.image = image
            tex[channel] = node.outputs["Color"]
        graph.links.new(tex["basecolor"], bsdf.inputs["Base Color"])
        split_rgb = graph.nodes.new("ShaderNodeSeparateColor")
        graph.links.new(tex["orm"], split_rgb.inputs["Color"])
        graph.links.new(split_rgb.outputs["Green"], bsdf.inputs["Roughness"])
        graph.links.new(split_rgb.outputs["Blue"], bsdf.inputs["Metallic"])
        bump = graph.nodes.new("ShaderNodeNormalMap")
        graph.links.new(tex["normal"], bump.inputs["Color"])
        graph.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
