"""The wire the muscles are made of, as one small tile.

Sixteen laid ropes side by side. Baked into the body's atlas they would be two
pixels wide each; tiled they stay sharp from across the street to the pilot's
own forearms. The mesh's vertex colours say how bright a muscle is.
"""

import numpy as np

SIZE, STRANDS = 512, 16
WIDE = SIZE * 2
BRIGHT = 6  # A tendon wraps this one rope round itself
TONES = (0.060, 0.110, 0.080, 0.24, 0.120, 0.065, 0.46, 0.090, 0.075, 0.140, 0.20, 0.36, 0.070, 0.095, 0.055, 0.17)
SINK = (0.30, 0.10, 0.02, 0.08, 0.34, 0.12, 0.0, 0.05, 0.16, 0.40, 0.08, 0.0, 0.10, 0.06, 0.36, 0.14)
FIBRE, TENDON = 0.26, 0.80


def maps():
    rng = np.random.default_rng(9)
    w = WIDE // STRANDS
    y, x = np.mgrid[0:SIZE, 0:WIDE]
    i = x // w
    q = ((x % w) + 0.5) / w * 2 - 1
    round_ = np.sqrt(np.clip(1 - (q * 0.985) ** 2, 0, 1))
    # The lay: threads at a slant, a few pixels deep in a rope's radius
    turns = rng.integers(10, 14, STRANDS)[i]
    hand = rng.choice([1, 1, 1, -1], STRANDS)[i]
    phase = y / SIZE * turns + hand * np.arcsin(np.clip(q, -1, 1)) / np.pi * 1.7 + rng.random(STRANDS)[i]
    thread = np.abs(np.sin(np.pi * phase))
    sink = np.array(SINK)[i]
    h = (round_ - sink * 1.6 + 0.13 * thread * round_) * w * 0.5
    gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) / 2
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) / 2
    n = np.stack([-gx * 0.62, gy * 0.9, np.ones_like(h)], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    groove = np.clip(thread * 1.9, 0, 1)
    gap = np.clip(round_ * 1.35, 0, 1) * (1 - sink * 1.5)
    # Wear in long patches, tiling
    f = np.fft.fft2(rng.normal(size=(SIZE, WIDE)))
    ky, kx = np.meshgrid(np.fft.fftfreq(SIZE), np.fft.fftfreq(WIDE), indexing="ij")
    cloud = np.fft.ifft2(f * np.exp(-((ky * 90) ** 2) - (kx * 26) ** 2)).real
    cloud = cloud / cloud.std()
    tone = np.array(TONES)[i] * np.exp(0.30 * cloud)
    colour = tone * (0.35 + 0.65 * groove) * (0.2 + 0.8 * gap)
    albedo = colour[..., None] * np.array([0.96, 0.99, 1.03])
    srgb = np.where(albedo <= 0.0031308, albedo * 12.92, 1.055 * np.clip(albedo, 0, None) ** (1 / 2.4) - 0.055)
    bare = np.clip((tone - 0.12) / 0.2, 0, 1)
    rough = 0.44 - 0.12 * bare - 0.05 * cloud + 0.18 * (1 - groove)
    metal = 0.55 + 0.45 * bare
    orm = np.stack([0.2 + 0.8 * gap * (0.6 + 0.4 * groove), rough, metal], -1)
    return {"basecolor": srgb, "orm": orm, "normal": n * 0.5 + 0.5}


def images(out):
    """Three Blender images, saved beside the body's own maps."""
    import bpy

    made = {}
    for name, a in maps().items():
        img = bpy.data.images.new("hk50_wire_" + name, WIDE, SIZE, alpha=False)
        if name != "basecolor":
            img.colorspace_settings.name = "Non-Color"
        px = np.ones((SIZE, WIDE, 4), "f")
        px[..., :3] = np.clip(a, 0, 1)
        img.pixels.foreach_set(px.ravel())
        img.filepath_raw = str(out / (img.name + ".png"))
        img.file_format = "PNG"
        img.save()
        made[name] = img
    return made


def material(maps_):
    """Rope times vertex colour, in a shape the glTF exporter can read."""
    import bpy

    mat = bpy.data.materials.new("HK-50 wire")
    mat.use_nodes = True
    nt = mat.node_tree
    bs = nt.nodes["Principled BSDF"]
    pic = {}
    for k, img in maps_.items():
        pic[k] = nt.nodes.new("ShaderNodeTexImage")
        pic[k].image = img
    paint = nt.nodes.new("ShaderNodeVertexColor")
    paint.layer_name = "Color"
    mix = nt.nodes.new("ShaderNodeMix")
    mix.data_type, mix.blend_type = "RGBA", "MULTIPLY"
    mix.inputs[0].default_value = 1
    nt.links.new(pic["basecolor"].outputs[0], mix.inputs[6])
    nt.links.new(paint.outputs[0], mix.inputs[7])
    nt.links.new(mix.outputs[2], bs.inputs["Base Color"])
    split = nt.nodes.new("ShaderNodeSeparateColor")
    nt.links.new(pic["orm"].outputs[0], split.inputs[0])
    nt.links.new(split.outputs[1], bs.inputs["Roughness"])
    nt.links.new(split.outputs[2], bs.inputs["Metallic"])
    bump = nt.nodes.new("ShaderNodeNormalMap")
    nt.links.new(pic["normal"].outputs[0], bump.inputs["Color"])
    nt.links.new(bump.outputs[0], bs.inputs["Normal"])
    mat.use_backface_culling = True
    return mat
