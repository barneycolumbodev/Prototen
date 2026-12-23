"""The Ironstave's four arrows (raw_assets/weapons/ironstave, design §4.19), one 2K atlas between them.

    arrow_razor     three-blade broadhead, its rear barbs honed too: the bow's magnet tears it back out
    arrow_rhino     a square tungsten bodkin on a sleeved, heavier shaft
    arrow_breaker   a shaped-charge canister with a standoff probe and an arming ring
    arrow_winch     a harpoon grapnel, its flukes folded, on a motor and spool

All four share the tail (nock, vanes, rear shaft) and its texture. Millimetres in here; the exported
meshes are in metres with the origin at the NOCK (where the string sits) and +X to the point.

  tools/blender.sh raw_assets/weapons/arrows/build.py                      bake and export
  ... --shots DIR [--only razor,...] [--low] [--samples N]                 unbaked plates
  ... --shots DIR --baked                                                  plates of the exported gltf
"""
import math
import os
import sys

import bpy
import bmesh
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../_lib"))
import bakeutil as bake  # noqa: E402
import hardsurface as hs  # noqa: E402

ARGV = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []


def opt(name, default=""):
    return ARGV[ARGV.index(name) + 1] if name in ARGV else default


OUT = os.path.abspath(opt("--out", "assets/weapons/arrows/arrows.gltf"))
P = .001
PI = math.pi
KINDS = ("razor", "rhino", "breaker", "winch")
R = 4.6                     # shaft radius
NECK = 588.0                # where the shared shaft ends and the head's own parts begin

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene

carbon = hs.material("Shaft", (.0095, .0100, .0108), .42, .0, brushed=.10)
titan = hs.material("Titanium", (.20, .202, .207), .34, 1, wear=(.58, .58, .58), wear_rough=.22)
steel = hs.material("Blade", (.125, .13, .137), .38, 1, wear=(.40, .41, .42), wear_rough=.24, brushed=.06)
honed = hs.material("Honed", (.64, .65, .66), .30, 1, brushed=.08)
tung = hs.material("Tungsten", (.27, .267, .26), .40, 1, wear=(.52, .52, .51), wear_rough=.2, brushed=.07)
dark = hs.material("Blued", (.0145, .0158, .019), .26, .92, wear=(.20, .205, .215), wear_rough=.24, brushed=.03)
matte = hs.material("Ceramic", (.0135, .0140, .0148), .78, 0, wear=(.055, .057, .06), wear_rough=.6, bump_scale=1700, bump_strength=.12)
vane = hs.material("Vane", (.0150, .0158, .0168), .55, 0, bump_scale=1800, bump_strength=.08)
index = hs.material("Index", (.24, .25, .255), .55, 0)
cable = hs.material("Cable", (.17, .175, .18), .4, .9)
void = hs.material("Recess", (.004, .0045, .005), .8, .05)
etch = hs.material("Stencil", (.40, .415, .42), .6, 0)
lit = hs.material("Lit", (.05, .06, .065), .4, 0, emission=((.75, .90, 1.0), 1.0))
mats = [carbon, titan, steel, honed, tung, dark, matte, vane, index, cable, void, etch, lit]

high = False


def n_(hi, lo):
    return hi if high else lo


def fin(o, m, b=0.0, deg=40.0):
    """HIGH: bevelled, weighted normals. LOW: no bevel, smooth with every edge over `deg` hard."""
    o.data.materials.clear()
    if high and b:
        return hs.finish(o, m, b * P)
    hs.finish(o, m, 0, smooth=False)
    if o.modifiers:
        apply_mods(o)
    bm = bmesh.new()
    bm.from_mesh(o.data)
    for f in bm.faces:
        f.smooth = True
    for e in bm.edges:
        e.smooth = e.is_manifold and e.calc_face_angle(0) < math.radians(deg)
    bm.to_mesh(o.data)
    bm.free()
    return o


def apply_mods(o):
    mine = [m.object for m in o.modifiers if m.type == "BOOLEAN"]
    bpy.ops.object.select_all(action="DESELECT")
    o.select_set(True)
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.convert(target="MESH")
    for t in mine:
        hs.HELPERS.remove(t)
        bpy.data.objects.remove(t)


def lathe(profile, m, b=0.0, lo=12, hi=48, open_ends=False):
    """Turned part: [(x, r), ...] back to front. open_ends drops the caps (buried in a neighbour)."""
    n = n_(hi, lo)
    bm = bmesh.new()
    rings = []
    for x, r in profile:
        if r < 1e-6:
            rings.append([bm.verts.new((x * P, 0, 0))])
        else:
            rings.append([bm.verts.new((x * P, r * P * math.cos(2 * PI * (i + .5) / n), r * P * math.sin(2 * PI * (i + .5) / n))) for i in range(n)])
    for a, c in zip(rings[:-1], rings[1:]):
        for i in range(n):
            j = (i + 1) % n
            f = [a[i % len(a)], a[j % len(a)], c[j % len(c)], c[i % len(c)]]
            bm.faces.new(list(dict.fromkeys(f)))
    if not open_ends:
        for r in (rings[0][::-1], rings[-1]):
            if len(r) > 2:
                bm.faces.new(r)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if open_ends and sum(f.calc_center_median().dot(f.normal) - f.calc_center_median().x * f.normal.x for f in bm.faces) < 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    return fin(hs.mesh_object("turned", bm), m, b)


def spin(o, a):
    """Rotates the mesh about the shaft. 0 = the profile's own +Z side."""
    o.data.transform(Matrix.Rotation(math.radians(a), 4, "X"))
    return o


def fan(make, count=3, start=-90.0):
    """`make()` builds one piece on the +Z side; it is repeated round the shaft from `start` degrees."""
    for i in range(count):
        for o in make(i):
            if o:
                spin(o, start + 360.0 / count * i)


def plate(pts, w, m, b=.3, y=0.0):
    return fin(hs.side_profile("plate", [(x * P, z * P) for x, z in pts], w * P, y * P), m, b)


def around(msg, size, x, r, a, m=etch):
    """Lettering along the shaft, bent round its radius, at angle a."""
    ob = hs.text("stencil", msg, size * P, (0, 0, 0), (0, 0, 0), m, .00005)
    if not ob:
        return
    hs.PARTS.remove(ob)
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.convert(target="MESH")
    ob = bpy.context.active_object
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    for i in range(int(size / .35) + 2):        # sliced fine enough to follow the curve
        bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, (i * .35 - .3 * size) * P, 0),
                               plane_no=(0, 1, 0), dist=1e-7)
    bm.to_mesh(ob.data)
    bm.free()
    for v in ob.data.vertices:
        t = v.co.y / (r * P) + math.radians(a)
        rr = r * P + v.co.z + .00004
        v.co = Vector((x * P + v.co.x, -rr * math.cos(t), rr * math.sin(t)))
    hs.PARTS.append(ob)


# ---------------------------------------------------------------- the shared tail
def tail():
    # nock: two prongs either side of an upright string
    o = hs.lathe_x("nock", [(-6.5 * P, 3.4 * P), (-5 * P, 4.3 * P), (4 * P, 4.5 * P), (9 * P, 4.9 * P), (13 * P, 4.9 * P), (20 * P, 4.75 * P)], n_(48, 24))
    slot = [(-9, -2.5), (-6.5, -2.2), (-3.2, -1.45), (-1.2, -1.75), (0.2, -1.75), (1.3, -1.2), (1.75, 0),
            (1.3, 1.2), (.2, 1.75), (-1.2, 1.75), (-3.2, 1.45), (-6.5, 2.2), (-9, 2.5)]
    hs.cut(o, hs.prism("slot", [(x * P, y * P, -20 * P) for x, y in slot], (0, 0, 40 * P)))
    fin(o, dark, .35)
    lathe([(20, 5.3), (26, 5.3)], titan, .4)
    # shaft, in two lengths so neither is too long for the atlas; the ends are buried
    mid = 305.0
    lathe([(25, R), (mid, R)], carbon, lo=12, open_ends=True)
    lathe([(mid, R), (NECK + 1, R)], carbon, lo=12, open_ends=True)
    lathe([(109, 5.25), (113, 5.25)], titan, .4)
    # vanes: short, stiff, stepped off the shaft; the index vane is the pale one, away from the riser

    def one(i):
        pts = [(31, R - .6), (32, 13.4), (36, 16.2), (52, 16.2), (74, 11.4), (98, R + 1.0), (105, R - .6)]
        v = plate(pts, 1.5, vane, .45)
        foot = plate([(28.5, R - .8), (29.5, R + 1.1), (106, R + 1.1), (108, R - .8)], 3.0, vane, .5) if high else None
        lit_ = plate([(37, 13.0), (38.4, 14.9), (51.5, 14.9), (57, 13.0)], 1.62, index, 0) if i == 0 and high else None
        return v, foot, lit_
    fan(one, 3, start=-90 + 180)
    if high:
        for x in (118.5, 121.5, 582):
            lathe([(x, R + .05), (x + 1.2, R + .05)], etch)
    around("GRAFT  WB-4", 4.2, 128, R, 0)


# ---------------------------------------------------------------- heads
def blade(outer, inner, window, w):
    """One blade on the +Z side: honed from `inner` out to a knife edge at `outer`, a window cut through the
    flat. The three outlines go round together, point for point."""
    k = len(outer)
    obs = []
    bm = bmesh.new()
    e = .07 * P
    rim = [[bm.verts.new((x * P, s * e, z * P)) for x, z in outer] for s in (-1, 1)]
    flat = [[bm.verts.new((x * P, s * w / 2 * P, z * P)) for x, z in inner] for s in (-1, 1)]
    for s in (0, 1):
        for i in range(k):
            j = (i + 1) % k
            bm.faces.new((rim[s][i], rim[s][j], flat[s][j], flat[s][i]))
    for i in range(k):
        j = (i + 1) % k
        bm.faces.new((rim[0][i], rim[0][j], rim[1][j], rim[1][i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    obs.append(fin(hs.mesh_object("honed", bm), honed, 0, 20))
    bm = bmesh.new()
    flat = [[bm.verts.new((x * P, s * w / 2 * P, z * P)) for x, z in inner] for s in (-1, 1)]
    win = [[bm.verts.new((x * P, s * w / 2 * P, z * P)) for x, z in window] for s in (-1, 1)]
    for i in range(k):
        j = (i + 1) % k
        for s in (0, 1):
            bm.faces.new((flat[s][i], flat[s][j], win[s][j], win[s][i]))
        bm.faces.new((win[0][i], win[0][j], win[1][j], win[1][i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    # an open band has no inside: face the flats outward by hand
    for f in bm.faces:
        c = f.calc_center_median()
        if abs(f.normal.y) > .5:
            if f.normal.y * c.y < 0:
                f.normal_flip()
        else:
            m = Vector((sum(p[0] for p in window) / k * P, 0, sum(p[1] for p in window) / k * P))
            if f.normal.dot(m - c) < 0:
                f.normal_flip()
    obs.append(fin(hs.mesh_object("flat", bm), steel, 0, 20))
    return obs


def razor():
    lathe([(NECK - 8, 5.6), (NECK + 14, 5.6), (NECK + 20, 6.4), (NECK + 34, 6.4), (NECK + 40, 5.2)], titan, .5, lo=12)
    if high:
        for i in range(5):
            lathe([(NECK - 5 + i * 3.4, 5.72), (NECK - 5 + i * 3.4 + 1.2, 5.72)], void)
    # ferrule, ground to a three-sided chisel point
    lathe([(NECK + 38, 5.6), (NECK + 70, 5.0), (NECK + 104, 3.4), (706, 2.6)], steel, 0, lo=12)
    o = hs.loft("point", [((x * P, 0, 0), (0, 1, 0), (0, 0, 1), r * P, r * P) for x, r in ((698, 5.4), (704, 4.4), (720, .15))], n=3, power=2)
    spin(fin(o, honed, 0, 10), 0)

    def one(_i):
        # tip, sweep, shoulder, barb point, barb root, foot
        outer = [(711, 1.5), (688, 11.2), (664, 21.4), (634, 27.5), (646, 13.5), (650, 2.5)]
        inner = [(703, 2.5), (685.5, 9.0), (665, 17.4), (645.5, 21.4), (651.5, 12.2), (654.5, 2.5)]
        window = [(690, 5.2), (683.5, 7.4), (668, 13.4), (657.5, 15.8), (659.5, 11.0), (661, 5.2)]
        return blade(outer, inner, window, 1.9)
    fan(one, 3, start=90)


def square(st, m, b, turn=45.0):
    """Four-sided bar along the shaft: (x, half diagonal)."""
    o = hs.loft("bar", [((x * P, 0, 0), (0, 1, 0), (0, 0, 1), r * P, r * P) for x, r in st], n=4, power=2)
    return spin(fin(o, m, b, 15), turn)


def rhino():
    # the sleeve: a heavier shaft from the middle forward
    lathe([(318, R + .4), (326, 6.3), (560, 6.3)], carbon, .3, lo=12)
    lathe([(556, 7.2), (566, 7.2)], titan, .5)
    lathe([(560, 6.6), (584, 6.6), (586, 8.6), (596, 8.6), (598, 10.4), (610, 10.4), (613, 8.8), (616, 8.8)], tung, .5, lo=14)
    square([(612, 9.4), (622, 11.0), (640, 9.9), (694, 6.6), (722, .3)], tung, .35)
    if high:
        # ground flats toward the point, a grip knurl, turned grooves
        square([(694.2, 6.68), (722.1, .36)], honed, 0)
        for i in range(24):
            spin(fin(hs.box("knurl", (9 * P, .9 * P, .6 * P), (604 * P, 0, 10.45 * P)), void, 0), i * 15)
        for x in (569, 573, 577):
            lathe([(x, 6.7), (x + 1.4, 6.7)], void)
        for x in (334, 338):
            lathe([(x, 6.36), (x + 1.6, 6.36)], etch)
    around("M2 RHINO  W-Ni-Fe  88 g", 4.6, 470, 6.3, 0)


def breaker():
    lathe([(NECK - 10, 5.7), (NECK + 6, 5.7), (NECK + 10, 8.5), (NECK + 20, 15.6), (NECK + 26, 17.0), (NECK + 32, 17.0)], dark, .7, lo=16)
    lathe([(619, 16.3), (623.6, 16.3)], lit, 0, lo=16)
    lathe([(623, 17.0), (667, 17.0)], matte, .7, lo=16)
    lathe([(666.5, 17.7), (674, 17.7), (677, 16.4), (690, 9.0), (693, 6.4), (697, 6.4)], dark, .7, lo=16)
    # standoff probe
    lathe([(696, 3.4), (704, 3.2), (705, 4.6), (708.5, 4.6), (709.5, 3.0), (722, .15)], honed, .2, lo=8)

    def rib(_i):
        return (plate([(596, 5.0), (603, 13.0), (612, 18.6), (620, 18.6), (620, 12), (606, 5.0)], 2.6, titan, .5),)
    fan(rib, 3, start=30)
    if high:
        for i in range(6):
            spin(fin(hs.cyl_z("screw", 1.5 * P, .8 * P, (670.3 * P, 0, 17.7 * P), 16), titan, .15), i * 60)
            spin(fin(hs.cyl_z("hex", .8 * P, .8 * P, (670.3 * P, 0, 17.85 * P), 6), void), i * 60)
        for x in (627.5, 661):
            lathe([(x, 17.06), (x + 1.2, 17.06)], void)
    for a in (0, 180):
        around("M3 BREAKER", 5.2, 631.5, 17.0, a + 6)
        around("HEAT  ARM 6 m", 2.9, 631.5, 17.0, a - 12)


def winch():
    # motor, spool of line between two flanges, then the harpoon with its flukes laid back
    lathe([(NECK - 32, 5.6), (NECK - 26, 5.6), (NECK - 21, 9.6), (NECK + 8, 9.6), (NECK + 10, 8.6)], dark, .6, lo=12)
    lathe([(597, 13.2), (600.4, 13.2)], titan, .5, lo=16)
    lathe([(600, 10.8), (625, 10.8)], cable, 0, lo=12, open_ends=True)
    lathe([(624.6, 13.2), (628, 13.2), (631, 9.0), (642, 8.0), (646, 6.8), (672, 6.4)], titan, .5, lo=12)
    if high:
        for i in range(17):
            c, r = 601.3 + i * 1.42, .7
            lathe([(c - r + .01, 10.8), (c - r * .5, 10.8 + r * .85), (c, 10.8 + r), (c + r * .5, 10.8 + r * .85), (c + r - .01, 10.8)], cable, open_ends=True)
        for i in range(10):
            spin(fin(hs.box("fin", (18 * P, 1.3 * P, .8 * P), (582 * P, 0, 9.55 * P)), void, 0), i * 36)
        lathe([(594.6, 9.72), (595.8, 9.72)], etch)
    # head: a hard cone with a shoulder
    lathe([(670, 6.4), (672, 9.2), (684, 9.6), (690, 7.4), (707, 4.4), (720, .2)], steel, .5, lo=12)
    if high:
        lathe([(706.5, 4.55), (720.1, .28)], honed)

    def fluke(_i):
        # hinged in the shoulder, lying back; a hooked, honed point standing off the body
        arm_ = [(684, 7.6), (681, 11.6), (672, 12.6), (654, 12.4), (643, 14.6), (631, 21.5), (636, 13.6), (645, 9.6), (656, 8.4), (672, 7.4)]
        a = plate(arm_, 4.2, steel, .7)
        e = plate([(645.5, 13.6), (642.6, 15.2), (630.2, 22.4), (634.2, 15.4)], 2.0, honed, 0)
        p = fin(hs.cyl_y("pin", 2.0 * P, 6.4 * P, (677.5 * P, 0, 9.6 * P), n_(20, 8)), titan, .3)
        return a, e, p
    fan(fluke, 3, start=90)
    around("LINE 40 m", 2.6, 570, 9.6, 0)


# ---------------------------------------------------------------- assembly
def groups(detail):
    global high
    high = detail is hs.HIGH
    hs.set_detail(detail)
    out = {}
    for k, f in (("tail", tail), ("razor", razor), ("rhino", rhino), ("breaker", breaker), ("winch", winch)):
        f()
        out[k] = hs.join_parts(k)
        out[k].data.name = k
    return out


def merge(obs, name):
    bpy.ops.object.select_all(action="DESELECT")
    for o in obs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]
    if len(obs) > 1:
        bpy.ops.object.join()
    obs[0].name = obs[0].data.name = name
    return obs[0]


def copy(o):
    c = o.copy()
    c.data = o.data.copy()
    return hs.link(c)


def arrows(g):
    """Each arrow = a copy of the tail + its head."""
    out = {k: merge([copy(g["tail"]), g[k]], "arrow_" + k) for k in KINDS}
    bpy.data.objects.remove(g["tail"], do_unlink=True)
    return out


def studio(samples):
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = samples
    scene.cycles.use_denoising = True
    scene.view_settings.view_transform = "AgX"
    scene.view_settings.look = "AgX - Medium High Contrast"
    w = bpy.data.worlds.new("studio")
    w.node_tree.nodes["Background"].inputs["Color"].default_value = (.075, .085, .097, 1)
    scene.world = w

    def area(loc, e, size, color=(1, 1, 1), aim=(.5, 0, 0)):
        ld = bpy.data.lights.new("a", "AREA")
        ld.energy, ld.size, ld.color = e, size, color
        o = hs.link(bpy.data.objects.new("a", ld))
        o.location = loc
        o.rotation_euler = (Vector(aim) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()

    area((.1, -.8, 1.0), 16, .7)
    area((1.3, -.5, .5), 9, .4, (1, .94, .86))
    area((.6, .7, .7), 12, .8, (.80, .90, 1))
    area((.4, -.7, -.5), 4, .6, (.85, .92, 1))
    cam = hs.link(bpy.data.objects.new("cam", bpy.data.cameras.new("cam")))
    cam.data.clip_start = .01
    scene.camera = cam
    return cam


def shoot(cam, path, loc, target, w, h, ortho=0, lens=50):
    cam.data.type = "ORTHO" if ortho else "PERSP"
    cam.data.ortho_scale = ortho or 1
    cam.data.lens = lens
    cam.location = loc
    cam.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    scene.render.resolution_x, scene.render.resolution_y = w, h
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    print("shot", path)


def plates(a, folder, names, samples):
    os.makedirs(folder, exist_ok=True)
    cam = studio(samples)
    for i, k in enumerate(KINDS):
        a[k].location = (0, 0, (1.5 - i) * .058)
    if "all" in names:
        shoot(cam, os.path.join(folder, "all.png"), (.36, -2, 0), (.36, 0, 0), 1600, 560, ortho=.76)
    if "heads" in names:
        shoot(cam, os.path.join(folder, "heads.png"), (1.02, -.46, .12), (.63, 0, -.004), 1600, 1100, lens=60)
    if "nocks" in names:
        shoot(cam, os.path.join(folder, "nocks.png"), (-.22, -.25, .16), (.07, 0, .06), 1200, 900, lens=60)
    for k in KINDS:
        if k in names:
            for o in a.values():
                o.hide_render = o is not a[k]
            z = a[k].location.z
            shoot(cam, os.path.join(folder, k + ".png"), (.80, -.27, z + .10), (.645, 0, z), 1200, 800, lens=60)
    for o in a.values():
        o.hide_render = False


if "--shots" in ARGV:
    names = (opt("--only") or "all,heads,nocks").split(",")
    if "--baked" in ARGV:
        bpy.ops.import_scene.gltf(filepath=OUT)
        a = {k: scene.objects["arrow_" + k] for k in KINDS}
    else:
        a = arrows(groups(hs.LOW if "--low" in ARGV else hs.HIGH))
        print({k: bake.tri_count(o) for k, o in a.items()})
    plates(a, opt("--shots"), names, int(opt("--samples", "24")))
else:
    size = int(opt("--tex", "4096"))
    order = ("tail",) + KINDS

    def spread(g, tag):
        for i, k in enumerate(order):
            g[k].data.transform(Matrix.Translation((0, .15 * i, 0)))
            if tag:
                at = g[k].data.attributes.new("part", "INT", "FACE")
                at.data.foreach_set("value", [i] * len(g[k].data.polygons))
        return merge([g[k] for k in order], "lo" if tag else "hi")

    hi, lo = spread(groups(hs.HIGH), False), spread(groups(hs.LOW), True)
    bake.unwrap(lo, boost={"Shaft": .72, "Recess": .5, "Honed": 1.15, "Ceramic": 1.1}, angle_deg=50, margin=.0015)
    tex_dir = os.path.join(os.path.dirname(OUT), "textures")
    tex = bake.bake_textures(hi, lo, mats, size, tex_dir, "arrows", cage=.0009, ray=.0032, ao_distance=.012, grime=.42)
    if size > 2048:
        for img in tex.values():
            img.scale(2048, 2048)
            img.save()
    bpy.data.objects.remove(hi, do_unlink=True)
    bake.apply_baked_material(lo, tex, "arrows", emission_strength=1.5)
    g = {}
    for i, k in enumerate(order):
        o = copy(lo)
        bm = bmesh.new()
        bm.from_mesh(o.data)
        layer = bm.faces.layers.int["part"]
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if f[layer] != i], context="FACES")
        bm.to_mesh(o.data)
        bm.free()
        o.data.attributes.remove(o.data.attributes["part"])
        o.data.transform(Matrix.Translation((0, -.15 * i, 0)))
        g[k] = o
    bpy.data.objects.remove(lo, do_unlink=True)
    a = arrows(g)
    for o in a.values():
        o.modifiers.new("export_faces", "TRIANGULATE").keep_custom_normals = True
    bake.export_gltf_many(list(a.values()), OUT)
    for k, o in a.items():
        print(f"  arrow_{k}: {bake.tri_count(o)} tris")
