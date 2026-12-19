"""GS-2 cross-draw harness. Run with Blender 5.2's bpy Python + Pillow.

Dimensions below are millimetres, looking at the operative (+Z towards us).
The harness, interchangeable liners and pistols are rigid in the chest bone's
rest space. The four sidearms share an atlas, and the harness and its three
shells share a trim sheet. Each gun is the in-game model simplified in its
closed, holstered pose, without arms or a speedloader.
"""
import math
from pathlib import Path
import sys

import bpy
import bmesh
from mathutils import Matrix
import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[3]
sys.path[:0] = [str(ROOT / "raw_assets" / "_lib"), str(ROOT / "tools" / "colors")]
import bakeutil
import build_regions as regions

OUT = ROOT / "assets" / "characters" / "operative"
TEX = OUT / "textures"
GUNS = ("pistol_57", "glock22", "magnum44", "slagger")
# Bore axis leans left, so the firing grip clears the operative's right arm.
ANGLE = math.radians(-61)
C, S = math.cos(ANGLE), math.sin(ANGLE)
ORIGIN = (60, 1269)
# At the chest, 20/26/40 mm clearance behind the action.
DEPTH = (164, 164, 170, 184)


def material(name, images, energy):
    tex = {}
    for key, im in images.items():
        path = TEX / (name + "_" + key + ".png")
        im.save(path)
        img = bpy.data.images.load(str(path))
        if key in ("orm", "normal"):
            img.colorspace_settings.name = "Non-Color"
        tex[key] = img
    temp = bpy.data.objects.new("tmp", bpy.data.meshes.new("tmp"))
    m = bakeutil.apply_baked_material(temp, tex, name, emission_strength=energy)
    bpy.data.objects.remove(temp)
    return m


# sRGB albedo, roughness, metallic, BodyColors channel. The raised edges
# sample a lighter tile than their flats, so they catch light in the shade.
RUBBER, PLATE, EDGE, STEEL, NICKEL, COAT, INNER, LAMP, WEB, BIND, PAD, CAUTION, BAR, TYPE, RIB, SEAL = range(16)
TRIMS = [
    ("191c1d", .77, .05, 0), ("242a2b", .39, .33, regions.TORSO),
    ("485052", .34, .49, regions.TRIM), ("535e61", .40, .65, regions.TRIM),
    ("969999", .32, .83, regions.TRIM), ("393d38", .54, .12, regions.TORSO),
    ("0d1012", .86, .03, 0), ("67cabc", .36, .13, regions.LIGHTS),
    ("413f35", .84, .02, regions.UNDERSUIT), ("383a32", .92, .03, regions.UNDERSUIT),
    ("252926", .87, .02, regions.UNDERSUIT), ("b48143", .56, .21, 0),
    ("676957", .85, .02, regions.UNDERSUIT), ("353936", .44, .32, 0),
    ("292d2d", .74, .10, 0), ("383f42", .43, .24, regions.TORSO),
]


def trim_sheet():
    size = 128
    maps = {key: Image.new("RGB", (size*4, size*4)) for key in ("basecolor", "orm", "normal", "emission")}
    mask = np.zeros((16, 16), np.uint8)
    rng = np.random.default_rng(23)
    y, x = np.mgrid[:size, :size]
    u, v = (x - 12) / 104, (y - 12) / 104
    for i, (hexcol, roughness, metal, region) in enumerate(TRIMS):
        row, col = divmod(i, 4)
        mask[row*4:row*4+4, col*4:col*4+4] = region
        fine = rng.standard_normal(x.shape)
        grain = .052 * fine
        height = fine * .06
        if i in (WEB, BIND, PAD, BAR):
            # Nylon warp, transverse ribs and a pair of box-stitched selvages.
            weave = np.sin(x * 1.77) * np.sin(y * 1.53)
            warp = np.cos(y * .67) + .54*np.cos(x * 1.38)
            thread = ((abs(abs(v-.5)-.43) < .014) & (u*13 % 1 < .75))
            if i == WEB:
                thread |= ((abs(abs(u-.5)-.457) < .017) & (v*9 % 1 < .7))
            grain += .13*weave + .08*warp + .45*thread
            if i != BAR:
                grain -= .31 * (abs(v-.5) > .462)
            height += .34*weave + .19*warp + .57*thread
        elif i in (STEEL, NICKEL, EDGE, COAT):
            grain += .04*rng.standard_normal((size, 1)) + .39*(fine > 2.3)
        elif i == RIB:
            rib = (v * 11 % 1 < .4)
            grain -= .42*rib
            height += .83*rib
        color = np.array(list(bytes.fromhex(hexcol)))
        rgb = (1 + grain[..., None]) * color
        if i == TYPE:
            # Stencil block on the retention lever. Draw glyphs on a grid so
            # rebuilding needs neither a system font nor a third-party asset.
            rgb = Image.fromarray(np.uint8(np.clip(rgb, 0, 255)))
            draw = ImageDraw.Draw(rgb)
            for k, code in enumerate(("111101100101111", "111100111001111", "000000111000000", "111001111100111")):
                for j, ink in enumerate(code):
                    if int(ink):
                        a, b = 18 + k*24 + j%3*6, 31 + j//3*10
                        draw.rectangle((a, b, a+5, b+9), fill=(194, 195, 167))
            for k in range(28):
                if rng.integers(2):
                    draw.rectangle((18+k*3, 91, 19+k*3, 100), fill=(181, 184, 171))
            rgb = np.array(rgb)
        dy, dx = np.gradient(height)
        normal = np.dstack((-dx, dy, np.ones_like(dx)))
        normal /= np.linalg.norm(normal, axis=2, keepdims=True)
        orm = np.dstack((np.ones_like(x), roughness - .41*grain, np.full_like(u, metal)))
        for key, tile in (("basecolor", rgb), ("normal", (normal+1)*127.5), ("orm", orm*255),
                          ("emission", rgb if i == LAMP else np.zeros_like(rgb))):
            maps[key].paste(Image.fromarray(np.uint8(np.clip(tile, 0, 255))), (col*size, row*size))
    regions.write("carrier", mask, str(TEX))
    return material("carrier", maps, 1.5)


def gun_sheet():
    maps = {}
    for key in ("basecolor", "normal", "orm", "emission"):
        size = 256 if key in ("normal", "emission") else 512
        atlas = Image.new("RGB", (size*2, size*2))
        for i, gun in enumerate(GUNS):
            path = ROOT / "assets" / "weapons" / gun / "textures" / (gun + "_" + key + ".png")
            with Image.open(path) as src:
                tile = src.convert("RGB").resize((size, size), Image.Resampling.LANCZOS)
                if key == "orm":
                    # Keep polished actions legible even without a reflection probe.
                    px = np.array(tile)
                    px[..., 2] = np.minimum(px[..., 2], 182)
                    tile = Image.fromarray(px)
                atlas.paste(tile, (i%2 * size, i//2 * size))
        maps[key] = atlas
    return material("carried", maps, 2.0)


def gun_point(x, y, z):
    return ORIGIN[0] + C*x - S*y, ORIGIN[1] + S*x + C*y, z


class Part:
    def __init__(self, mount=lambda x, y, z: (x, y, z)):
        self.vertices, self.faces, self.uv = [], [], []
        self.mount = mount

    def ring(self, coords):
        out = []
        for p in coords:
            x, y, z = self.mount(*p)
            out.append(len(self.vertices))
            self.vertices.append((x*.001, -z*.001, y*.001))
        return out

    def face(self, indices, trim, coords=None):
        self.faces.append(indices)
        if coords is None:
            coords = [(0, 0), (1, 0), (1, 1), (0, 1)]
        row, col = divmod(trim, 4)
        self.uv.extend(((col + .094 + u*.812)/4, 1 - (row + .906 - v*.812)/4) for u, v in coords)

    def link(self, a, b, trim):
        for i in range(len(a)):
            self.face([a[i-1], a[i], b[i], b[i-1]], trim)

    def plate(self, profile, z, h, trim, bevel=0, lip=EDGE, back=RUBBER):
        xy = np.asarray(profile)
        low = self.ring([(x, y, z) for x, y in xy])
        high = self.ring([(x, y, z+h-bevel) for x, y in xy])
        uv = (xy-xy.min(0)) / np.ptp(xy, axis=0)
        self.face(low, back, uv)
        self.link(low, high, back)
        if bevel:
            offset = xy - xy.mean(0)
            inner = xy - bevel * offset / np.maximum(np.abs(offset).max(0), 1)
            rim = self.ring([(x, y, z+h) for x, y in inner])
            self.link(high, rim, lip)
            high = rim
        self.face(high, trim, uv)

    def block(self, x, y, z, w, h, d, trim, cut=0, bevel=0, lip=EDGE, back=RUBBER):
        a, b, c, e = x-w/2, x+w/2, y-h/2, y+h/2
        p = [(a, c), (b, c), (b, e), (a, e)]
        if cut:
            p = [(a+cut, c), (b-cut, c), (b, c+cut), (b, e-cut), (b-cut, e), (a+cut, e), (a, e-cut), (a, c+cut)]
        self.plate(p, z, d, trim, bevel, lip, back)

    def screw(self, x, y, z, r):
        def hexagon(rad):
            return [(x + rad*math.cos(i*math.pi/3), y + rad*math.sin(i*math.pi/3)) for i in range(6)]

        self.plate(hexagon(r), z-.6, 1.5, STEEL, .42, NICKEL)
        self.plate(hexagon(r*.48), z+.85, .18, INNER)

    def finish(self, name, shader):
        me = bpy.data.meshes.new(name)
        me.from_pydata(self.vertices, [], self.faces)
        me.materials.append(shader)
        me.uv_layers.new(name="UVMap").data.foreach_set("uv", np.array(self.uv, dtype=np.float32).ravel())
        bm = bmesh.new()
        bm.from_mesh(me)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        bmesh.ops.triangulate(bm, faces=bm.faces[:])
        bm.to_mesh(me)
        bm.free()
        ob = bpy.data.objects.new(name, me)
        bpy.context.collection.objects.link(ob)
        return ob


def harness(shader):
    # Negative space between the upper lugs leaves the suit's sternum free.
    def curve(x, y, z):
        return x, y, z - max(0, abs(x)-63)**2 * .008

    p = Part(curve)
    p.block(0, 1246, 88, 160, 146, 25, PAD, 13, 3, BIND)
    p.block(0, 1246, 109, 151, 139, 7, PAD, 10, 2, RUBBER)
    for s in (-1, 1):
        p.block(s*95, 1246, 84, 54, 142, 29, PAD, 11, 2, BIND)
    for s in (-1, 1):
        # A separate hardpoint per side. Buckles trap turned-back strap ends.
        x = s*91
        p.block(x, 1305, 99, 35, 96, 15, BIND, 6, 2, PAD)
        p.block(x, 1335, 106, 42, 36, 12, PLATE, 7, 2, STEEL)
        p.block(x, 1323, 117, 25, 26, 4, WEB)
        p.block(x, 1318, 115, 39, 25, 8, RUBBER, 4, 1.5)
        p.block(x, 1318, 122, 25, 17, 3, BIND)
        p.block(x, 1319, 124, 32, 7, 4, STEEL, 1, 1, NICKEL)
        for j in (-1, 1):
            p.screw(x+10*j, 1343, 118, 3.4)
        p.block(x, 1344, 117.5, 8, 2, 1, LAMP)
        # Rib wrap straps disappear into the flanks, under the arms.
        for y in (1212, 1273):
            for j in range(2):
                p.block(s*(119+27*j), y, 81, 27, 29, 29, WEB, back=BIND)
            p.block(s*128, y, 97, 11, 35, 15, PLATE, 2, 1)
    # Three rows of raised MOLLE loops. Curved across each span.
    for y in (1203, 1245, 1287):
        for x in (-90, -54, -18, 18, 54, 90):
            p.block(x, y, 114, 35, 24, 8, WEB, bevel=2, lip=BIND, back=PAD)
    # Bolted rotation plate under the polymer sleeve.
    p.mount = lambda x, y, z: gun_point(x-9, y-20, z)
    p.block(40, -19, 116, 123, 110, 11, PLATE, 18, 2)
    p.block(40, -19, 126, 101, 89, 11, RUBBER, 17, 2)
    for x in (-7, 87):
        for y in (-59, 21):
            p.screw(x, y, 127, 5)
    return p.finish("harness", shader)


def shell(shader, name, z, trigger, top, rear, front, barrel):
    """Flared, hollow draw channel. Lower throat stays open to let a
    suppressor pass through. The inner wall turns back around both lips."""
    p = Part(gun_point)
    prev = None

    def band(x, lo, hi, a, b, trim):
        nonlocal prev
        # octagonal section, looking down the bore
        edge = 7
        loop = p.ring([(x, y, z+d) for y, d in (
            (lo+edge, -a), (hi-edge, -a), (hi, -a+edge), (hi, b-edge),
            (hi-edge, b), (lo+edge, b), (lo, b-edge), (lo, -a+edge))])
        if prev:
            p.link(prev, loop, trim)
        prev = loop
        return loop

    upper = -28
    # Reinforced rims and dark inner lining.
    mouth = band(upper, trigger-4, top+4, rear+4, front+4, INNER)
    band(upper, trigger-9, top+9, rear+9, front+9, STEEL)
    band(upper+2, trigger-10, top+10, rear+10, front+10, EDGE)
    band(upper+10, trigger-7, top+7, rear+7, front+7, PLATE)
    band(35, trigger-6, top+6, rear+6, front+6, COAT)
    band(65, barrel-6, top+6, rear+6, front+6, COAT)
    band(101, barrel-6, top+6, rear+6, front+6, PLATE)
    band(103, barrel-7, top+7, rear+7, front+7, EDGE)
    band(109, barrel-7, top+7, rear+7, front+7, RUBBER)
    band(109, barrel, top, rear, front, STEEL)
    band(65, barrel, top, rear, front, INNER)
    band(35, trigger, top, rear, front, INNER)
    band(upper+11, trigger, top, rear, front, INNER)
    p.link(prev, mouth, RUBBER)
    # Moulded flutes follow the slide. A wide locking tab covers the trigger.
    f = z+front+5
    p.block(44, top-10, f, 106, 20, 5, PLATE, 6, 1.5)
    p.block(42, top-10, f+5, 79, 5, 1.3, RUBBER)
    for x in (11, 18):
        p.block(x, top-10, f+6, 3, 5, .8, CAUTION)
    q = trigger+24
    p.block(11, q, f, 54, 43, 6, PLATE, 9, 2)
    p.block(8, q, f+5, 40, 26, 4, RIB, 5, 1.5, STEEL)
    p.block(-3, q, f+9, 7, 20, 1, CAUTION)
    p.screw(29, q+15, f+6, 3)
    p.screw(29, q-15, f+6, 3)
    p.block(79, barrel+9, f, 32, 14, 4, TYPE, 1, 1)
    # Serrated thumb release wrapping over the back edge of the mouth.
    p.block(-33, trigger+15, z-rear-6, 38, 22, 6, RIB, 4, 1.5)
    p.block(16, -22, 132, 80, 55, 11, PLATE, 6)
    # The slide rail and release face the first-person camera.
    p.mount = lambda x, y, t: gun_point(x, top+t, z-y)
    p.block(41, 0, 5, 108, 27, 5, PLATE, 6, 1.5, STEEL)
    p.block(39, 0, 9, 71, 16, 2, INNER, 3)
    p.block(34, 0, 10, 53, 9, 3, STEEL, 2, 1)
    p.block(68, 0, 10, 5, 9, 2, LAMP)
    p.screw(-4, 0, 10, 4)
    p.screw(84, 0, 10, 4)
    for x in range(14, 56, 7):
        p.block(x, 0, 12, 3, 12, 2, RUBBER)
    # Wear strip and indexing mark on the outboard lip.
    p.mount = lambda y, d, t: gun_point(-28-t, y, z+d)
    p.block((top+trigger)*.5, front+6, -1, top-trigger-10, 6, 2, STEEL, 1)
    p.block(top-13, front+6, .8, 12, 4, 1, CAUTION)
    return p.finish("shell_" + name, shader)


def pistol(index, name):
    bpy.ops.object.select_all(action="DESELECT")
    bpy.ops.import_scene.gltf(filepath=str(ROOT / "assets" / "weapons" / name / (name + ".gltf")), merge_vertices=True)
    meshes = [ob for ob in bpy.context.selected_objects if ob.type == "MESH" and ob.name != "speedloader"]
    bpy.ops.object.select_all(action="DESELECT")
    for ob in meshes:
        ob.select_set(True)
    gun = meshes[0]
    bpy.context.view_layer.objects.active = gun
    bpy.ops.object.join()
    gun.name = gun.data.name = "gun_" + name
    gun.data.materials.clear()
    mod = gun.modifiers.new("carry", "DECIMATE")
    mod.ratio = min(1, 2850 / bakeutil.tri_count(gun))
    bpy.ops.object.modifier_apply(modifier=mod.name)
    gun.data.validate(clean_customdata=False)
    gun.data.transform(Matrix.Translation((ORIGIN[0]*.001, -DEPTH[index]*.001, ORIGIN[1]*.001))
                       @ Matrix.Rotation(-ANGLE, 4, 'Y'))
    for loop in gun.data.uv_layers.active.data:
        loop.uv.x = (loop.uv.x + index%2)/2
        loop.uv.y = (loop.uv.y + 1-index//2)/2
    return gun


def build():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sidearms = [pistol(i, g) for i, g in enumerate(GUNS)]
    trim, guns = trim_sheet(), gun_sheet()
    for weapon in sidearms:
        weapon.data.materials.append(guns)
    parts = [harness(trim),
             shell(trim, "standard", DEPTH[0], -68, 20, 18, 18, -35),
             shell(trim, "magnum44", DEPTH[2], -84, 24, 24, 24, -47),
             shell(trim, "slagger", DEPTH[3], -67, 54, 42, 34, -31)]
    parts += sidearms
    for ob in parts:
        print(ob.name, bakeutil.tri_count(ob))
    bakeutil.export_gltf_many(parts, str(OUT / "carrier.gltf"))


if __name__ == "__main__":
    build()
