"""WB-4 "Ironstave", the folding warbow (owner, 2026-12-23; design §4.19). Original design.

A hand-held ballista: the limbs are rigid, and the spring is a skein of carbon cord wound round each
limb's root inside a drum, tensioned by a ratcheted washer with a bar across it, like a Roman ballista's.
Drawing turns the whole limb about its drum. Folded, both limbs lie along the front of the riser with
their recurved tips nested in the channel between the rails, and it is a 0.59 m staff.

All design coordinates in mm, side view (x, z): +X = the arrow's way, +Z = up, -Y = the archer's right.
Origin = the arrow's axis over the grip. The numbers the game needs are at the top; --print-data prints them.

From the project root:
  tools/blender.sh raw_assets/weapons/ironstave/build.py                       bake and export
  ... -- --blockout            export unbaked (fast), same nodes
  ... -- --shots DIR --only side,beauty,...   unbaked plates (add --baked to render the exported gltf)
  ... -- --print-data
  ... -- --check               does anything cross anything through the swing, the tips' flick and the draw?
"""
import json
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


OUT = os.path.abspath(opt("--out", "assets/weapons/ironstave/ironstave.gltf"))
P = .001
PI = math.pi

# ---------------------------------------------------------------- the mechanism (mm)
H = (55.0, 262.0)                    # drum axis (top; the bottom is the mirror in z)
E = (-87.0, 463.0)                   # tip hinge
S = (-175.0, 620.0)                  # where the string leaves the tip sheave
LIMB_L = math.hypot(E[0] - H[0], E[1] - H[1])
LIMB_A = math.atan2(E[1] - H[1], E[0] - H[0])       # direction of the top limb, deployed
LIMB_FOLD = -(LIMB_A + PI / 2)                       # through the front, to straight down
TIP_A = math.atan2(S[1] - E[1], S[0] - E[0])
TIP_FOLD = math.radians(180.0)                       # through the belly, back into the channel
NOCK = (-175.0, 0.0)
SIGHT = (4.0, 105.0)
GRIP_TOP, GRIP_AXIS = Vector((-17.0, 0, -30.0)), Vector((-0.105, 0, -0.9945))
GAP = 10.5                           # half the channel between the rails

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene

# ---------------------------------------------------------------- materials


def forged(name, darkc, light, rough, scale=70.0):
    """Forged carbon: chopped tow pressed in at random angles. Three layers of long shards lie over each
    other, each shard with its own tone and sheen."""
    mat = hs.material(name, darkc, rough, .0)
    nt = mat.node_tree
    N, L = nt.nodes, nt.links
    b = N["Principled BSDF"]
    tc = N.new("ShaderNodeTexCoord")
    tone = sheen = None
    layers = (((.3, .9, 1.2), 0), ((1.1, .2, 2.4), .42), ((2.0, 1.5, .4), .5), ((.7, 2.3, 1.9), .6))
    for i, (rot, cover) in enumerate(layers):
        mp = N.new("ShaderNodeMapping")
        mp.inputs["Rotation"].default_value = rot
        mp.inputs["Location"].default_value = (.31 * i, .17 * i, .05 * i)
        mp.inputs["Scale"].default_value = (1.0, 1.15, .24)
        v = N.new("ShaderNodeTexVoronoi")
        v.distance = "MANHATTAN"
        v.inputs["Scale"].default_value = scale * (1.0 + .18 * i)
        L.new(tc.outputs["Object"], mp.inputs["Vector"])
        L.new(mp.outputs[0], v.inputs["Vector"])
        sep = N.new("ShaderNodeSeparateColor")
        L.new(v.outputs["Color"], sep.inputs[0])
        if tone is None:
            tone, sheen = sep.outputs[0], sep.outputs[2]
            continue
        on = N.new("ShaderNodeMath")
        on.operation = "GREATER_THAN"
        on.inputs[1].default_value = cover
        L.new(sep.outputs[1], on.inputs[0])
        new = []
        for old, src in ((tone, sep.outputs[0]), (sheen, sep.outputs[2])):
            m = N.new("ShaderNodeMix")
            L.new(on.outputs[0], m.inputs["Factor"])
            L.new(old, m.inputs["A"])
            L.new(src, m.inputs["B"])
            new.append(m.outputs["Result"])
        tone, sheen = new
    pw = N.new("ShaderNodeMath")
    pw.operation = "POWER"
    pw.inputs[1].default_value = 2.6
    L.new(tone, pw.inputs[0])
    mix = N.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    mix.inputs["A"].default_value = (*darkc, 1)
    mix.inputs["B"].default_value = (*light, 1)
    L.new(pw.outputs[0], mix.inputs["Factor"])
    L.new(mix.outputs["Result"], b.inputs["Base Color"])
    r = N.new("ShaderNodeMapRange")
    r.inputs["To Min"].default_value = rough - .06
    r.inputs["To Max"].default_value = rough + .11
    L.new(sheen, r.inputs["Value"])
    L.new(r.outputs["Result"], b.inputs["Roughness"])
    return mat


# Black throughout (owner, 2026-12-23: "the vibe is black not olive"). The blacks part by finish: matte
# ceramic and rubber, satin anodising, gloss bluing, forged carbon; bare metal only at hinges and edges.
gun = hs.material("Anodised", (.0225, .0240, .0265), .40, .80, wear=(.27, .275, .285), wear_rough=.27,
                  bump_scale=1500, bump_strength=.02)
dark = hs.material("Blued", (.0135, .0148, .0180), .24, .92, wear=(.20, .205, .215), wear_rough=.22, brushed=.03)
carbon = forged("Forged", (.0058, .0061, .0067), (.0135, .0145, .0158), .33, 190.0)
titan = hs.material("Titanium", (.165, .167, .172), .34, 1, wear=(.56, .56, .56), wear_rough=.22, bump_scale=2200, bump_strength=.02)
chrome = hs.material("Chrome", (.44, .45, .46), .20, 1, brushed=.02)
matte = hs.material("Ceramic", (.0135, .0140, .0148), .80, 0, wear=(.050, .052, .055), wear_rough=.62,
                    bump_scale=1700, bump_strength=.16)
cord = hs.material("Cord", (.016, .0165, .0175), .58, 0, bump_scale=2600, bump_strength=.25)
void = hs.material("Recess", (.003, .0033, .0037), .85, .05)
etch = hs.material("Stencil", (.36, .375, .38), .6, 0)
mats = [gun, dark, carbon, titan, chrome, matte, cord, void, etch]
lamp = hs.material("glow", (.02, .03, .035), .4, 0, emission=((.75, .90, 1.0), 1.6))
glass = hs.material("lens", (.03, .07, .08), .1, 0)
dot = hs.material("reticle", (.1, .9, .7), .4, 0, emission=((.3, 1, .8), 6))

high = False
LOW = dict(hs.LOW, cyl=.72)


def xz(pts):
    return [(x * P, z * P) for x, z in pts]


def by_angle(o, deg=40.0):
    """Smooth, with every edge over `deg` hard: the LOW's small parts, which carry no bevel."""
    if o.modifiers:
        apply_mods(o)
    bm = bmesh.new()
    bm.from_mesh(o.data)
    bmesh.ops.dissolve_degenerate(bm, dist=1e-7, edges=bm.edges)
    for f in bm.faces:
        f.smooth = True
    for e in bm.edges:
        e.smooth = e.is_manifold and e.calc_face_angle(0) < math.radians(deg)
    bm.to_mesh(o.data)
    bm.free()
    return o


def fin(o, m, b, seg=3):
    o.data.materials.clear()
    if not high and b <= .62:
        return by_angle(hs.finish(o, m, 0, smooth=False))
    return hs.finish(o, m, b * P, segments=seg, smooth=b > 0)


def apply_mods(o):
    mine = [m.object for m in o.modifiers if m.type == "BOOLEAN"]    # others' cutters are still pending
    bpy.ops.object.select_all(action="DESELECT")
    o.select_set(True)
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.convert(target="MESH")
    for t in mine:
        hs.HELPERS.remove(t)
        bpy.data.objects.remove(t)
    return o


def shaped(name, outline, stations, holes=(), axis=2):
    """A machined slab: the side outline (minus `holes`), its two faces following `stations` along Z:
    (z, y_low, y_high), straight between them, so every facet is a plane."""
    o = hs.side_profile(name, xz(outline), .2)
    for i, h in enumerate(holes):
        hs.cut(o, hs.side_profile(f"{name}_h{i}", xz(h), .4))
    apply_mods(o)
    bm = bmesh.new()
    bm.from_mesh(o.data)
    for z, *_ in stations:
        bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, z * P),
                               plane_no=(0, 0, 1), dist=1e-6)
    st = sorted(stations)

    def at(z, k):
        if z <= st[0][0]:
            return st[0][k]
        for a, b in zip(st[:-1], st[1:]):
            if z <= b[0]:
                t = (z - a[0]) / (b[0] - a[0])
                return a[k] + (b[k] - a[k]) * t
        return st[-1][k]

    for v in bm.verts:
        v.co.y = P * at(v.co.z / P, 1 if v.co.y < 0 else 2)
    bm.to_mesh(o.data)
    bm.free()
    return o


def arc(cx, cz, r, a0, a1, n):
    return [(cx + r * math.cos(math.radians(a0 + (a1 - a0) * i / n)),
             cz + r * math.sin(math.radians(a0 + (a1 - a0) * i / n))) for i in range(n + 1)]


def n_(hi, lo):
    return hi if high else lo


def plate(pts, y0, y1, m, b=1, holes=()):
    o = hs.side_profile("plate", xz(pts), abs(y1 - y0) * P, (y0 + y1) / 2 * P)
    for i, h in enumerate(holes):
        hs.cut(o, hs.side_profile("hole", xz(h), .4))
    return fin(o, m, b)


def boss(x, z, y0, y1, r, m, b=.5, n=28):
    return fin(hs.cyl_y("boss", r * P, abs(y1 - y0) * P, (x * P, (y0 + y1) / 2 * P, z * P), n), m, b)


def bolt(x, z, y, s, r=4.2, m=None):
    """A hex socket head standing a hair proud of the face at y, facing s (+1 left, -1 right). HIGH only."""
    if not high:
        return
    boss(x, z, y - s * .5, y + s * .9, r, m or titan, .3)
    boss(x, z, y + s * .85, y + s * 1.0, r * .56, void, 0, 6)


def rod(p0, p1, r, m, b=.5, n=20, r2=None):
    return fin(hs.cyl_between("rod", [c * P for c in p0], [c * P for c in p1], r * P, n,
                              None if r2 is None else r2 * P), m, b)


def write(msg, size, loc, side, up=False):
    """Stencil on a flank: side -1 = the archer's right face, +1 = the left one; up = reads up the riser."""
    ob = hs.text("stencil", msg, size * P, (0, 0, 0), (0, 0, 0), etch, .00008)
    if ob is None:
        return
    r = Matrix.Rotation(PI / 2, 4, "X")
    if side > 0:
        r = Matrix.Rotation(PI, 4, "Z") @ r
    if up:
        r = Matrix.Rotation(PI / 2 if side > 0 else -PI / 2, 4, "Y") @ r
    ob.matrix_world = Matrix.Translation([c * P for c in loc]) @ r


def back(msg, size, loc):
    """Stencil facing the archer, reading up."""
    ob = hs.text("stencil", msg, size * P, (0, 0, 0), (0, 0, 0), etch, .00008)
    if ob:
        ob.matrix_world = Matrix.Translation([c * P for c in loc]) @ Matrix((
            (0, 0, -1, 0), (0, 1, 0, 0), (1, 0, 0, 0), (0, 0, 0, 1)))


# ---------------------------------------------------------------- the riser
def flip(pts):
    return [(x, -z) for x, z in pts]


def drum(s):
    """The torsion housing at (H.x, s*H.z): two cheeks off the riser, and on each a ratcheted washer with the
    bar across it that the skein loops over."""
    cx, cz = H[0], H[1]
    f = (lambda q: q) if s > 0 else flip
    # cheek: a ring round the drum running back into the riser
    out = [(-13, 187), (24, 187), (35, 222), (47, 231.5)] + arc(cx, cz, 31.5, -98, 168, n_(48, 32))[1:] + [(14, 247), (-6, 228)]
    hole = arc(cx, cz, 21, 0, 360 - 360 / n_(48, 32), n_(47, 31))
    for side in (-1, 1):
        plate(f(out), side * 18.6, side * 25.6, gun, 1.1, [f(hole)])
        # washer, ratchet ring, bar, skein
        y0, y1 = side * 17.5, side * 29.0
        z0 = s * cz
        rim = arc(cx, z0, 20.6, 0, 360 - 360 / n_(48, 32), n_(47, 31))
        eye = arc(cx, z0, 13.2, 0, 360 - 360 / n_(40, 22), n_(39, 21))
        plate(rim, y0, y1, titan, .9, [eye])
        teeth = []
        k = 30
        if not high:
            teeth = arc(cx, z0, 24.3, 0, 360 - 360 / 32, 31)
        for i in range(k if high else 0):
            a = 360 * i / k
            teeth += arc(cx, z0, 24.6, a, a + 360 / k * .18, 1) + arc(cx, z0, 21.8, a + 360 / k * .95, a + 360 / k * .96, 1)[:1]
        plate(teeth, side * 25.0, side * 27.4, dark, .35)
        boss(cx, z0, side * 16.5, side * 18.5, 14.5, void, 0, 20)
        # the bar lies along the limb's rest line so the load reads
        a = LIMB_A * s
        d = Vector((math.cos(a), 0, math.sin(a)))
        c = Vector((cx, 0, z0))
        w = Vector((-d.z, 0, d.x))
        bar = [c + d * 19.6 + w * 3.4, c - d * 19.6 + w * 3.4, c - d * 19.6 - w * 3.4, c + d * 19.6 - w * 3.4]
        plate([(q.x, q.z) for q in bar], side * 26.2, side * 31.4, dark, .8)
        for i in range(n_(5, 0)):
            t = (i - 2) * 4.6
            pts = []
            for q, y in ((-10.4, 19.5), (-6.4, 28.8), (-2.6, 33.2), (2.6, 33.2), (6.4, 28.8), (10.4, 19.5)):
                g = c + d * t + w * q
                pts.append((g.x * P, side * y * P, g.z * P))
            fin(hs.tube_path("skein", pts, 2.15 * P), cord, 0)
        if not high:
            pts = [(-11.5, 20), (-5, 32), (0, 35), (5, 32), (11.5, 20)]
            bm = bmesh.new()
            rows = []
            for t in (-11.4, 11.4):
                rows.append([bm.verts.new([co * P for co in (c + d * t + w * q + Vector((0, side * y, 0)))]) for q, y in pts])
            for i in range(4):
                bm.faces.new((rows[0][i], rows[0][i + 1], rows[1][i + 1], rows[1][i]))
            for r in rows:
                bm.faces.new(r)
            bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
            fin(hs.mesh_object("skein", bm), cord, 0)
        # the pawl that holds the washer
        px, pz = 26.5, s * 236.0
        plate([(px - 5, pz - s * 6), (px + 4, pz - s * 5), (px + 9, pz + s * 6), (px + 6, pz + s * 9), (px - 4, pz + s * 4)][::s],
              side * 25.4, side * 28.2, titan, .5)
        bolt(px - .5, pz - s * 1.0, side * 28.2, side, 2.9, dark)
        for x, z in ((-3, 195), (18, 195), (1, 217)):
            bolt(x, s * z, side * 25.6, side, 4.2)


def riser():
    for s in (1, -1):
        drum(s)
    # Above the shelf: cut past centre, everything on the archer's right of the arrow.
    upper = [(34, 233), (30, 237), (13, 244), (-6, 228), (-17, 194), (-20, 170), (-20, 60), (-22, 24), (-26, 2), (-30, -8),
             (-28, -22), (30, -22), (36, -14), (36, 18), (32, 34), (32, 132), (36, 150), (36, 224)]
    truss = [
        [(-1, 180), (24, 180), (24, 149)],
        [(-8, 171), (18, 138), (-8, 138)],
        [(-4, 73), (22, 73), (22, 40)],
        [(-8, 61), (17, 29), (-10, 29)],
    ]
    o = shaped("riser_top", upper, [(-22, -16, -4), (-9, -31, -14), (6, -42, -19), (146, -42, -19), (164, -40, -18),
                                    (200, -18.6, 18.6), (212, -18.6, 18.6)], truss)
    pocket(o, (-26, 46, -17.6, 130), -36.5, -24.5)
    pocket(o, (29.8, 44, 40, 126), -36.5, -24.5)
    fin(o, gun, 1.6)
    # Below: grip column, knuckle guard and the lower truss, on the centre line.
    lower = [(36, -14), (36, -224), (34, -233), (30, -237), (13, -244), (-6, -228), (-19, -192), (-31, -160), (-39, -147),
             (-43, -138), (-41, -128), (-34, -128), (-24, -30), (-33, -22), (-31, -13), (-24, -11.5), (30, -11.5)]
    holes = [
        [(4, -27), (24.5, -27), (26, -31), (26, -126), (20, -136), (-8, -136), (-12, -131)],
        [(-22, -150), (24, -150), (24, -166), (-13, -178)],
        [(-6, -190), (24, -178), (24, -203), (-1, -203)],
    ]
    o = shaped("riser_low", lower, [(-243, -18.6, 18.6), (-208, -18.6, 18.6), (-190, -17, 17), (-150, -16.5, 16.5),
                                    (-128, -14, 14), (-30, -14, 14), (-11.5, -16, 15)], holes)
    fin(o, gun, 1.6)
    grip()
    rest()
    module()
    struts()
    if high:
        for x, z in ((28, 142), (27, 78), (28, 22), (-4, 82)):
            bolt(x, z, -42, -1, 3.4)
            bolt(x, z, -19, 1, 3.4)
        for x, z, y in ((30, -140, 15.4), (-30, -147, 16.0), (30, -172, 16.7), (-12, -186, 16.9)):
            for side in (-1, 1):
                bolt(x, z, side * y, side, 3.4)
    write("WB-4", 9.0, (-9.5, -42.05, 17.5), -1)
    write("IRONSTAVE", 4.6, (-9.5, -42.05, 11.8), -1)
    write("2.4 kN", 4.6, (18.6, -42.05, 11.8), -1)
    back("KEEP CLEAR", 5.2, (-17.66, -32.4, 51.0))


def pocket(o, box, y0, y1):
    """A milled pocket: box = (x0, z0, x1, z1)."""
    x0, z0, x1, z1 = box
    c = 2.5
    hs.cut(o, hs.prism("pocket", [(x0 * P, y * P, z * P) for y, z in
                                  ((y0 + c, z0), (y1 - c, z0), (y1, z0 + c), (y1, z1 - c), (y1 - c, z1), (y0 + c, z1), (y0, z1 - c), (y0, z0 + c))],
                       ((x1 - x0) * P, 0, 0)))


def grip():
    """Moulded rubber over the tang: palm swell, a flat thumb shelf, ribs that read as a wrap."""
    st = []
    axis = GRIP_AXIS.normalized()
    fwd = Vector((-axis.z, 0, axis.x))
    #        h    fore  back  half width
    prof = [(-6, 17, 19, 14.5), (2, 18, 19, 15.2), (22, 17.5, 20, 15.8), (45, 18, 23, 16.8), (68, 18.5, 23.5, 16.6),
            (88, 18, 21, 15.6), (101, 19, 20, 15.2), (105, 18, 18.5, 14)]
    ribs = []
    if high:
        # resample with shallow ribs
        import numpy as np
        hs_ = np.linspace(-6, 105, 260)
        cols = [np.interp(hs_, [q[0] for q in prof], [q[k] for q in prof]) for k in range(1, 4)]
        for i, h in enumerate(hs_):
            inside = 8 < h < 97
            groove = max(0.0, math.cos(2 * PI * h / 6.6)) ** 6 * .75 if inside else 0
            ribs.append((h, cols[0][i] - groove, cols[1][i] - groove, cols[2][i] - groove))
        prof = ribs
    for h, fo, ba, hw in prof:
        c = GRIP_TOP + axis * h + fwd * ((fo - ba) / 2)
        st.append((c * P, fwd, Vector((0, 1, 0)), (fo + ba) / 2 * P, hw * P))
    o = hs.loft("grip", st, n=n_(72, 18), power=2.7)
    fin(o, matte, 0)
    # end plates
    c = GRIP_TOP + axis * 105


def rest():
    """The launcher: two sprung prongs under the arrow, on a block bolted to the window's face."""
    plate([(-4, -9), (18, -9), (18, 8), (12, 13), (-4, 13)], -19.6, -14.4, dark, .7)
    bolt(0, 7, -14.4, 1, 2.6)
    bolt(14, 6, -14.4, 1, 2.6)
    plate([(1, -14), (11, -14), (11, -9.5), (1, -9.5)], -19, 6.5, dark, .5)
    for y0, y1 in ((-4.6, -2.6), (2.6, 4.6)):
        plate([(3, -12), (9, -12), (14, -4.2), (11, -3.7)], y0, y1, chrome, .3)
    # the plunger, through the riser at the arrow's height
    boss(8, 0, -46, -36, 5.4, dark, .6, 20)
    boss(8, 0, -48.5, -46, 3.8, titan, .4, 16)
    boss(8, 0, -14.6, -5.2, 2.2, chrome, .3, 12)


def ring_xy(k=1.0, kz=1.0):
    return [(a * k, b * kz) for a, b in ((-13, -25), (13, -25), (21, -16), (21, 16), (13, 25), (-13, 25), (-21, 16), (-21, -16))]


def module():
    """Sight: an open frame on the window's face; its computer and battery on the other side."""
    x, z = SIGHT
    out, inn = ring_xy(), ring_xy(18.2 / 21, 22.2 / 25)
    bm = bmesh.new()
    x0, x1 = (x - 6) * P, (x + 6) * P
    ro = [[bm.verts.new((xx, a * P, (z + b) * P)) for a, b in out] for xx in (x0, x1)]
    ri = [[bm.verts.new((xx, a * P, (z + b) * P)) for a, b in inn] for xx in (x0, x1)]
    for i in range(8):
        j = (i + 1) % 8
        bm.faces.new((ro[0][i], ro[0][j], ro[1][j], ro[1][i]))
        bm.faces.new((ri[0][i], ri[1][i], ri[1][j], ri[0][j]))
        bm.faces.new((ro[0][i], ri[0][i], ri[0][j], ro[0][j]))
        bm.faces.new((ro[1][i], ro[1][j], ri[1][j], ri[1][i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    fin(hs.mesh_object("ring", bm), dark, .7)
    # its foot on the riser, and the projector under the glass
    plate([(x - 10, z - 32), (x + 13, z - 32), (x + 13, z - 20), (x + 8, z - 15), (x - 6, z - 15), (x - 10, z - 20)], -21, -11, dark, .9)
    plate([(x - 5, z - 27), (x + 9, z - 27), (x + 9, z - 24), (x - 5, z - 24)], -12, 4, dark, .5)
    bolt(x - 4, z - 25, -11, 1, 2.4)
    # the computer on the right flank
    box = [(-7, 82), (24, 82), (29, 88), (29, 122), (24, 128), (-3, 128), (-8, 123), (-8, 86)]
    plate(box, -41, -52, dark, 1.6)
    plate([(-3, 88), (20, 88), (23, 91), (23, 119), (20, 122), (0, 122), (-3, 119)], -51.4, -54, matte, 1.0)
    boss(12, 134.5, -30, -48, 7.5, dark, .9, 24)
    boss(12, 134.5, -48, -50, 6.0, titan, .5, 20)
    if high:
        for i in range(5):
            fin(hs.box("fin", (14 * P, .8 * P, 1.6 * P), (10 * P, -54.0 * P, (98 + i * 4.4) * P)), void, 0)
    for a, b in ((-4.5, 85.5), (25.5, 124.5)):
        bolt(a, b, -52, -1, 2.2)


def struts():
    """The deployment rams: a gas bottle at each end, its bright rod running up to the drum."""
    for s in (1, -1):
        y = -5 if s > 0 else 0
        a, b, c = Vector((4, y, s * 150)), Vector((13, y * .6, s * 206)), Vector((25, 0, s * 240))
        d = (b - a).normalized()
        rod(a, b, 7.0, dark, .8, 20)
        rod(b, c, 3.0, chrome, .2, 12)
        rod(b - d * 2, b + d * 4, 8.0, titan, .6, 20)
        rod(a - d * 3, a + d * 4, 7.8, titan, .6, 20)
        if high:
            for i in range(3):
                q = a + d * (38 + i * 3.2)
                rod(q, q + d * 1.1, 7.5, void, 0, 28)
        if s > 0:
            plate([(-4, 156), (14, 156), (17, 168), (0, 168)], -20, -8, dark, .8)
            bolt(6, 162, -8.4, 1, 2.6)


def riser_glow():
    """Index arcs on the drums and a telltale up the back of the window."""
    for s in (1, -1):
        for side in (-1, 1):
            a0, a1 = 112, 206
            pts = arc(H[0], H[1], 29.6, a0, a1, 14) + arc(H[0], H[1], 27.6, a1, a0, 14)
            plate(pts if s > 0 else flip(pts), side * 25.2, side * 25.95, lamp, 0)
    fin(hs.box("tell", (.8 * P, 2.2 * P, 34 * P), (-17.4 * P, -30.5 * P, 110 * P)), lamp, 0)


# ---------------------------------------------------------------- a limb (u along it from the drum, v = belly)
# The limb's half width and its belly line, by distance from the drum: heavy at the root, where the skein
# drives it, and down to the tip hinge's own size. Up to u = 42 it runs between the cheeks.
WIDE = [(0, 17.6), (42, 17.6), (56, 29.0), (105, 26.6), (165, 21.8), (LIMB_L - 26, 17.5), (LIMB_L + 14, 17.0)]
BELLY = [(0, 20), (14, 27), (32, 38), (54, 45), (80, 44.5), (110, 38.5), (145, 30), (185, 21), (LIMB_L - 6, 13)]


def along(table, u):
    for (a, x), (b, y) in zip(table[:-1], table[1:]):
        if u <= b:
            return x + (y - x) * max(u - a, 0) / (b - a)
    return table[-1][1]


def flank(side, off0, off1):
    """Stations for shaped_u between two offsets from the limb's face."""
    return [(u, side * (w + off0), side * (w + off1)) for u, w in WIDE]


def limb():
    L = LIMB_L
    prof = [(0, -15), (30, -17), (160, -17), (L - 40, -14.5), (L - 6, -12.6)] + arc(L, 0, 13, -80, 80, n_(14, 8)) + BELLY[::-1]
    # rails and web, forged in one
    o = shaped_u("rails", prof, [(u, -w, w) for u, w in WIDE])
    hs.cut(o, hs.side_profile("channel", xz([(28.5, -14.2), (158, -14.2), (158, -40), (300, -40), (300, 80), (28.5, 80)]), 2 * GAP * P))
    for a, b in ((82, 110), (120, 147)):
        hs.cut(o, hs.side_profile("web", xz([(a, -30), (b, -30), (b, -9), (a, -9)]), 13 * P))
    for side in (-1, 1):
        g = [(90, 21), (90, 3), (128, -5), (L - 42, -5.5), (L - 42, 2.5), (152, 13), (114, 21)]
        hs.cut(o, shaped_u("groove", g, flank(side, -2.6, 20)))
    fin(o, carbon, 1.5)
    for side in (-1, 1):
        def on(u, v, off):
            return (u, side * (along(WIDE, u) + off), v)
        # the tension rod in its groove, turnbuckled near the root
        rod(on(80, 13, -1.6), on(L - 34, -1.0, -.2), 2.3, chrome, .2, 14)
        rod(on(98, 10.7, -1.4), on(116, 8.6, -1.2), 3.7, titan, .5, 14)
        # an anodised strip along the front edge
        e = [(66, -18.6), (L - 42, -18.6), (L - 36, -16), (L - 48, -13.2), (80, -13.2), (66, -16)]
        fin(shaped_u("edge", e, [(u, side * 13, side * (w + .7)) for u, w in WIDE]), gun, .6)
    # hub between the cheeks
    boss(0, 0, -17.6, 17.6, 25, dark, 1.0, 40)
    for i in range(n_(9, 0)):
        o = hs.cyl_y("ring", 25.4 * P, 1.5 * P, (0, (-14 + 3.5 * i) * P, 0), 48)
        fin(o, cord, .4)
    # root block: a machined cap over each rail's heel
    for side in (-1, 1):
        capo = [(43, -17.9), (64, -17.9), (86, -5), (86, 14), (72, 30), (72, 45.8), (54, 46), (38, 41.4), (34, 34), (38, 20), (43, 8)]
        fin(shaped_u("cap", capo, [(u, side * 14, side * (w + 1.6)) for u, w in WIDE]), gun, 1.2)
        for u, v in ((60, 34), (72, 8), (58, -7)):
            bolt_uv(u, v, side * (along(WIDE, u) + 1.4), side, 4.8)
        # end clevis
        clev = [(L - 38, -15), (L - 6, -13.4)] + arc(L, 0, 13.8, -75, 75, n_(16, 9)) + [(L - 6, 13.6), (L - 26, 15.6), (L - 32, 6)]
        o = shaped_u("clevis", clev, [(L - 40, side * 13.5, side * 19.2), (L - 26, side * 13.5, side * 18.8), (L + 14, side * 13.5, side * 18.6)])
        fin(o, titan, .9)
        boss(L, 0, side * 18, side * 20.4, 7.2, dark, .7, 24)
        bolt_uv(L, 0, side * 20.4, side, 4.4)
    boss(L, 0, -19, 19, 4.2, chrome, .3, 12)


def shaped_u(name, outline, stations):
    """`shaped` with the stations along u (X)."""
    o = hs.side_profile(name, xz(outline), .2)
    apply_mods(o)
    bm = bmesh.new()
    bm.from_mesh(o.data)
    for u, *_ in stations:
        bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(u * P, 0, 0),
                               plane_no=(1, 0, 0), dist=1e-6)
    st = sorted(stations)

    def at(u, lo):
        for a, b in zip(st[:-1], st[1:]):
            if u <= b[0]:
                t = min(max((u - a[0]) / (b[0] - a[0]), 0), 1)
                break
        else:
            a, b, t = st[-1], st[-1], 0
        q = sorted((a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t))
        return q[0] if lo else q[1]

    for v in bm.verts:
        v.co.y = P * at(v.co.x / P, v.co.y < 0)
    bm.to_mesh(o.data)
    bm.free()
    return o


def bolt_uv(u, v, y, s, r):
    bolt(u, v, y, s, r)


def limb_glow():
    """A hairline up each rail's belly."""
    us = (80, 110, 145, 185, 205)
    for side in (-1, 1):
        pts = [(u, along(BELLY, u) + .5) for u in us] + [(u, along(BELLY, u) - .5) for u in us[::-1]]
        o = shaped_u("line", pts, [(80, side * 18.4, side * 20.2), (205, side * 13.8, side * 15.4)])
        fin(o, lamp, 0)




# ---------------------------------------------------------------- a tip (relative to E, deployed)
def tip():
    sx, sz = S[0] - E[0], S[1] - E[1]
    c0 = Vector((sx, sz)).normalized()
    n0 = Vector((-c0.y, c0.x))
    # (along the chord from hinge to string, off it toward the archer): the recurve
    mid = [tuple(c0 * a + n0 * b) for a, b in ((0, 0), (45, 9), (90, 13.5), (135, 10.5), (180, 0), (198, -4.5), (214, -10))]
    half = [12, 10.8, 9.2, 7.8, 6.4, 3.7, .8]
    c = smooth(mid, n_(40, 18))
    hw = smooth([(i, h) for i, h in enumerate(half)], n_(40, 18), scalar=True)
    left, right = [], []
    for i, q in enumerate(c):
        a, b = c[max(i - 1, 0)], c[min(i + 1, len(c) - 1)]
        d = Vector((b[0] - a[0], b[1] - a[1])).normalized()
        nn = Vector((-d.y, d.x))
        left.append((q[0] + nn.x * hw[i], q[1] + nn.y * hw[i]))
        right.append((q[0] - nn.x * hw[i], q[1] - nn.y * hw[i]))
    cut_i = int(len(c) * .72)
    st = [(0, -9.4, 9.4), (60, -9.0, 9.0), (150, -7.0, 7.0), (172, -5.0, 5.0), (198, -1.9, 1.9)]
    blade = left[:cut_i + 1] + right[:cut_i + 1][::-1]
    o = shaped("blade", blade, st)
    fin(o, carbon, 1.4)
    horn = left[cut_i - 1:] + right[cut_i - 1:][::-1]
    o = shaped("horn", horn, [(z, a - .7, b + .7) for z, a, b in st])
    # the string's groove round the sheave
    fin(o, gun, .8)
    boss(0, 0, -9.6, 9.6, 12.2, titan, .8, 28)
    # sheave with its groove
    for side in (-1, 1):
        boss(sx, sz, side * 2.0, side * 8.4, 9.5, titan, .8, 26)
        bolt(sx, sz, side * 8.4, side, 4.0, dark)
    boss(sx, sz, -2.2, 2.2, 7.0, dark, 0, 20)


def smooth(pts, n, scalar=False):
    """Catmull-Rom through the points, n+1 samples."""
    out = []
    k = len(pts) - 1
    for i in range(n + 1):
        t = i / n * k
        j = min(int(t), k - 1)
        f = t - j
        p = [Vector(pts[min(max(j + o, 0), k)]) for o in (-1, 0, 1, 2)]
        v = .5 * ((2 * p[1]) + (p[2] - p[0]) * f + (2 * p[0] - 5 * p[1] + 4 * p[2] - p[3]) * f * f + (3 * p[1] - p[0] - 3 * p[2] + p[3]) * f ** 3)
        out.append(v.y if scalar else (v.x, v.y))
    return out


# ---------------------------------------------------------------- assembly
def sight_glass():
    x, z = SIGHT
    pts = ring_xy(18.0 / 21, 22.0 / 25)
    me = bpy.data.meshes.new("lens")
    me.from_pydata([((x + 1) * P, a * P, (z + b) * P) for a, b in pts], [], [list(range(8))])
    ob = hs.link(bpy.data.objects.new("lens", me))
    ob.data.materials.append(glass)
    bm = bmesh.new()
    xr = (x + .4) * P

    def quad(a0, b0, a1, b1):
        bm.faces.new([bm.verts.new((xr, a * P, (z + b) * P)) for a, b in ((a0, b0), (a0, b1), (a1, b1), (a1, b0))])

    bm.faces.new([bm.verts.new((xr, .55 * P * math.cos(2 * PI * i / 12), (z + .55 * math.sin(2 * PI * i / 12)) * P)) for i in range(12)][::-1])
    quad(-.16, -7.6, .16, -1.7)
    for i, w in ((-3.4, 1.0), (-5.4, .75), (-7.4, .5)):
        quad(-w, i - .15, w, i + .15)
    r = hs.mesh_object("reticle", bm)
    r.data.materials.append(dot)
    return ob, r


def join(name):
    o = hs.join_parts(name)
    o.data.name = name
    return o


def turn(o, a):
    """Mesh from the (u, v) frame into the deployed pose."""
    c, s = math.cos(a), math.sin(a)
    o.data.transform(Matrix(((c, 0, -s, 0), (0, 1, 0, 0), (s, 0, c, 0), (0, 0, 0, 1))))
    return o


def groups(detail):
    """{name: mesh object at the origin of its own node}; the bottom limb is the top one mirrored."""
    global high
    high = detail is hs.HIGH
    hs.set_detail(detail)
    g = {}
    riser()
    g["ironstave"] = join("ironstave")
    limb()
    g["limb_top"] = turn(join("limb_top"), LIMB_A)
    tip()
    g["tip_top"] = join("tip_top")
    return g


def glows():
    global high
    high = False
    hs.set_detail(LOW)
    g = {}
    riser_glow()
    g["glow"] = join("glow")
    limb_glow()
    g["glow_top"] = turn(join("glow_top"), LIMB_A)
    return g


def mirrored(o, name):
    m = o.copy()
    m.data = o.data.copy()
    m.name = m.data.name = name
    hs.link(m)
    src = o.data
    nrm = {}
    for poly in src.polygons:
        for li in poly.loop_indices:
            n = src.corner_normals[li].vector
            nrm[(poly.index, src.loops[li].vertex_index)] = (n.x, n.y, -n.z)
    bm = bmesh.new()
    bm.from_mesh(m.data)
    for v in bm.verts:
        v.co.z = -v.co.z
    bmesh.ops.reverse_faces(bm, faces=bm.faces)
    bm.to_mesh(m.data)
    bm.free()
    out = [None] * len(m.data.loops)
    for poly in m.data.polygons:
        for li in poly.loop_indices:
            out[li] = nrm[(poly.index, m.data.loops[li].vertex_index)]
    m.data.normals_split_custom_set(out)
    return m


def assemble(g):
    """Node tree of the glTF contract."""
    g["limb_bottom"] = mirrored(g["limb_top"], "limb_bottom")
    g["tip_bottom"] = mirrored(g["tip_top"], "tip_bottom")
    g["glow_bottom"] = mirrored(g["glow_top"], "glow_bottom")
    g["lens"], g["reticle"] = sight_glass()
    for s, side in ((1, "top"), (-1, "bottom")):
        l, t = g[f"limb_{side}"], g[f"tip_{side}"]
        l.location = (H[0] * P, 0, s * H[1] * P)
        t.parent = l
        t.location = ((E[0] - H[0]) * P, 0, s * (E[1] - H[1]) * P)
        g[f"glow_{side}"].parent = l
    return g


def pose(g, fold=0.0, tips=0.0, draw=0.0):
    """fold / tips 0 deployed .. 1 folded; draw 0..1."""
    for s, side in ((1, "top"), (-1, "bottom")):
        a = (LIMB_FOLD * fold + math.radians(18) * draw) * s
        g[f"limb_{side}"].rotation_euler = (0, -a, 0)
        g[f"tip_{side}"].rotation_euler = (0, -TIP_FOLD * tips * s, 0)


def data():
    q = lambda v: [round(c * P, 4) for c in v]
    a = LIMB_A + math.radians(18)
    r = Vector((S[0] - H[0], S[1] - H[1]))
    c, s = math.cos(math.radians(18)), math.sin(math.radians(18))
    drawn = (H[0] + r.x * c - r.y * s, H[1] + r.x * s + r.y * c)
    reach = math.sqrt(S[1] ** 2 - drawn[1] ** 2)
    return {
        "drum_hinge_top": q((H[0], H[1], 0)), "tip_hinge_top": q((E[0], E[1], 0)), "string_top": q((S[0], S[1], 0)),
        "nock_brace": q((NOCK[0], 0, 0)), "nock_full_draw_at_18deg": q((drawn[0] - reach, 0, 0)),
        "string_half_length": round(S[1] * P, 4),
        "limb_fold_deg": round(math.degrees(LIMB_FOLD), 2), "tip_fold_deg": round(math.degrees(TIP_FOLD), 2),
        "grip_top": q((GRIP_TOP.x, GRIP_TOP.z, 0)), "grip_axis": [round(GRIP_AXIS.x, 4), round(GRIP_AXIS.z, 4), 0],
        "grip_centre": q((GRIP_TOP.x + GRIP_AXIS.x * 50, GRIP_TOP.z + GRIP_AXIS.z * 50, 0)),
        "sight_centre": q((SIGHT[0], SIGHT[1], 0)),
        "staff_length": round(2 * (H[1] + 31.5) * P, 3),
    }


# ---------------------------------------------------------------- plates
def string(draw=0.0):
    """Stand-in string for the pictures."""
    c, s = math.cos(math.radians(18 * draw)), math.sin(math.radians(18 * draw))
    r = Vector((S[0] - H[0], S[1] - H[1]))
    t = Vector((H[0] + r.x * c - r.y * s, H[1] + r.x * s + r.y * c))
    nx = t.x - math.sqrt(max(S[1] ** 2 - t.y ** 2, 0))
    m = hs.material("string", (.02, .02, .022), .5, 0)
    obs = []
    for sg in (1, -1):
        o = hs.cyl_between("string", (t.x * P, 0, sg * t.y * P), (nx * P, 0, 0), 1.6 * P, 16)
        o.data.materials.append(m)
        obs.append(o)
    return obs, nx


def studio(samples=48):
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = samples
    scene.cycles.use_denoising = True
    scene.view_settings.view_transform = "AgX"
    scene.view_settings.look = "AgX - Medium High Contrast"
    w = bpy.data.worlds.new("studio")
    w.node_tree.nodes["Background"].inputs["Color"].default_value = (.075, .085, .097, 1)
    scene.world = w

    def area(loc, e, size, color=(1, 1, 1), aim=(-.05, 0, 0)):
        ld = bpy.data.lights.new("a", "AREA")
        ld.energy, ld.size, ld.color = e, size, color
        o = hs.link(bpy.data.objects.new("a", ld))
        o.location = loc
        o.rotation_euler = (Vector(aim) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()

    area((-.6, -1.6, 1.5), 70, 1.0)
    area((-.8, 1.6, .9), 55, 1.2, (.80, .90, 1))
    area((1.5, .5, .4), 45, .5, (1, .93, .85))
    area((1.3, -1.0, -.6), 26, .8, (.85, .92, 1))
    area((.1, .9, 1.6), 32, .5)
    area((-1.6, 0, .1), 14, .6)
    cam = hs.link(bpy.data.objects.new("cam", bpy.data.cameras.new("cam")))
    cam.data.clip_start = .01
    scene.camera = cam
    return cam


def shoot(cam, path, loc, target, w=960, h=960, ortho=0, lens=0, fov=0, roll=0):
    cam.data.type = "ORTHO" if ortho else "PERSP"
    if ortho:
        cam.data.ortho_scale = ortho
    if lens:
        cam.data.sensor_fit = "AUTO"
        cam.data.lens = lens
    if fov:
        cam.data.sensor_fit = "VERTICAL"
        cam.data.angle = math.radians(fov)
    cam.location = loc
    q = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y")
    cam.rotation_mode = "QUATERNION"
    cam.rotation_quaternion = q @ Matrix.Rotation(math.radians(roll), 4, "Z").to_quaternion()
    scene.render.resolution_x, scene.render.resolution_y = w, h
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    print("shot", path)


VIEWS = {
    "plate": dict(loc=(.86, -1.02, .50), target=(-.03, 0, .035), lens=41, w=1600, h=1200, roll=-38, draw=.35, arrow=1),
    "unfold1": dict(loc=(.9, -2.2, .35), target=(-.02, 0, 0), ortho=1.42, w=440, h=900, fold=1),
    "unfold2": dict(loc=(.9, -2.2, .35), target=(-.02, 0, 0), ortho=1.42, w=440, h=900, fold=.5, tips=1),
    "unfold3": dict(loc=(.9, -2.2, .35), target=(-.02, 0, 0), ortho=1.42, w=440, h=900, fold=0, tips=.45),
    "unfold4": dict(loc=(.9, -2.2, .35), target=(-.02, 0, 0), ortho=1.42, w=440, h=900),
    "unfold5": dict(loc=(.9, -2.2, .35), target=(-.10, 0, 0), ortho=1.42, w=560, h=900, draw=1, arrow=1),
    "side": dict(loc=(-.06, -3, 0), target=(-.06, 0, 0), ortho=1.42, w=760, h=1300),
    "left": dict(loc=(-.06, 3, 0), target=(-.06, 0, 0), ortho=1.42, w=760, h=1300),
    "beauty": dict(loc=(1.25, -1.25, .42), target=(-.06, 0, .02), lens=46, w=1000, h=1300),
    "rear": dict(loc=(-1.35, .85, .30), target=(-.02, 0, .03), lens=46, w=1000, h=1300),
    "riser": dict(loc=(-.35, -.75, .22), target=(.01, 0, .06), lens=50, w=1100, h=900),
    "back": dict(loc=(-.42, .10, .16), target=(.0, -.01, .06), lens=50, w=900, h=1100),
    "flank": dict(loc=(-.02, -.42, .05), target=(.005, 0, .03), lens=50, w=900, h=1100),
    "drum": dict(loc=(.30, -.42, .40), target=(.03, 0, .27), lens=50, w=1100, h=900),
    "drum_back": dict(loc=(-.42, .30, .34), target=(.02, 0, .27), lens=50, w=1100, h=900),
    "tipv": dict(loc=(-.55, -.42, .62), target=(-.13, 0, .52), lens=55, w=900, h=900),
    "staff": dict(loc=(1.1, -.95, .20), target=(.03, 0, 0), lens=60, w=700, h=1200, fold=1),
    "staff_side": dict(loc=(.02, -3, 0), target=(.02, 0, 0), ortho=.66, w=560, h=1200, fold=1),
    "staff_left": dict(loc=(.02, 3, 0), target=(.02, 0, 0), ortho=.66, w=560, h=1200, fold=1),
    "half": dict(loc=(1.25, -1.25, .42), target=(.1, 0, .02), lens=42, w=1000, h=1200, fold=.45, tips=.7),
    "drawn": dict(loc=(-.15, -3, 0), target=(-.15, 0, 0), ortho=1.42, w=1000, h=1300, draw=1),
    "hip": dict(loc=(-.66, .04, .16), target=(.40, -.02, .02), fov=62, w=1300, h=590),
    "ads": dict(loc=(-.50, 0, .105), target=(1, 0, .105), fov=52, w=1300, h=590),
}


def plates(g, folder, names, samples):
    os.makedirs(folder, exist_ok=True)
    cam = studio(samples)
    shaft = None
    if any("arrow" in VIEWS[n] for n in names):
        old = set(scene.objects)
        bpy.ops.import_scene.gltf(filepath="assets/weapons/arrows/arrows.gltf")
        for o in set(scene.objects) - old:
            if o.name == "arrow_razor":
                shaft = o
            else:
                bpy.data.objects.remove(o)
    for n in names:
        v = dict(VIEWS[n])
        f, t, d = v.pop("fold", 0), v.pop("tips", None), v.pop("draw", 0)
        pose(g, f, f if t is None else t, d)
        obs, nock = string(d) if f == 0 and not t else ([], 0)
        if shaft:
            shaft.hide_render = not v.pop("arrow", 0)
            shaft.location = (nock * P, 0, 0)
        shoot(cam, os.path.join(folder, n + ".png"), **v)
        for o in obs:
            bpy.data.objects.remove(o)


def export(g):
    pose(g)
    order = ["ironstave", "limb_top", "tip_top", "glow_top", "limb_bottom", "tip_bottom", "glow_bottom", "glow", "lens", "reticle"]
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    bake.export_gltf_many([g[k] for k in order], OUT)
    total = 0
    for k in order:
        c = bake.tri_count(g[k])
        total += c
        print(f"  {k}: {c} tris")
    print(f"ironstave: {total} tris -> {OUT}")


def check(g):
    """Faces that cross between the parts, pose by pose. The hub turns inside its housing, so faces within
    33 mm of the drum axis (and 16 mm of the tip hinge) don't count."""
    from mathutils.bvhtree import BVHTree

    def tree(o, keep):
        bpy.context.view_layer.update()
        me, m = o.data, o.matrix_world
        co = [m @ v.co for v in me.vertices]
        me.calc_loop_triangles()
        tri = [t.vertices[:] for t in me.loop_triangles if keep(sum((co[i] for i in t.vertices), Vector()) / 3)]
        return co, tri, BVHTree.FromPolygons(co, tri)

    def far(c, r):
        return lambda q: math.hypot(q.x - c[0] * P, q.z - c[1] * P) > r * P

    worst = 0
    poses = [(f / 12, 1.0, 0.0) for f in range(12, -1, -1)] + [(0.0, t / 8, 0.0) for t in range(7, -1, -1)] + [(0, 0, d / 4) for d in range(1, 5)]
    for f, t, d in poses:
        pose(g, f, t, d)
        bpy.context.view_layer.update()
        hinge = g["tip_top"].matrix_world.translation / P
        hit = {}
        for a, b, keep in (("ironstave", "limb_top", far(H, 33)), ("ironstave", "tip_top", far(H, 33)),
                           ("limb_top", "tip_top", far((hinge.x, hinge.z), 16)), ("limb_top", "limb_bottom", far(H, 0)), ("tip_top", "tip_bottom", far(H, 0))):
            ca, ta, A = tree(g[a], keep)
            _cb, _tb, B = tree(g[b], keep)
            pairs = A.overlap(B)
            if pairs:
                q = sum((ca[ta[i][0]] for i, _ in pairs), Vector()) / len(pairs) / P
                hit[f"{a} x {b}"] = f"{len(pairs)} near ({q.x:.0f}, {q.y:.0f}, {q.z:.0f})"
                worst += 1
        print(f"fold {f:.2f} tips {t:.2f} draw {d:.2f}: {hit or 'clear'}")
    print("check:", "clear" if not worst else f"{worst} crossings")


if "--print-data" in ARGV:
    print(json.dumps(data(), indent=1))

if "--shots" in ARGV:
    names = (opt("--only") or ",".join(VIEWS)).split(",")
    if "--baked" in ARGV:
        bpy.ops.import_scene.gltf(filepath=OUT)
        g = {o.name: o for o in scene.objects}
        for o in g.values():
            o.rotation_mode = "XYZ"
        for o in g.values():
            if o.name.startswith("glow") and o.type == "MESH":
                o.data.materials.clear()
                o.data.materials.append(lamp)
        g["lens"].hide_render = True
    else:
        d = LOW if "--low" in ARGV else hs.HIGH
        g = groups(d)
        g.update(glows())
        assemble(g)
        g["lens"].hide_render = True
        print({k: bake.tri_count(v) for k, v in g.items()})
    plates(g, opt("--shots"), names, int(opt("--samples", "24")))
elif "--check" in ARGV:
    g = groups(LOW)
    g.update(glows())
    check(assemble(g))
elif "--blockout" in ARGV:
    g = groups(LOW)
    g.update(glows())
    export(assemble(g))
elif "--print-data" not in ARGV:
    size = int(opt("--tex", "4096"))
    apart = {"ironstave": 0.0, "limb_top": .5, "tip_top": 1.0}      # metres along Y while baking

    def merged(g, name, tag):
        for i, (k, y) in enumerate(apart.items()):
            g[k].data.transform(Matrix.Translation((0, y, 0)))
            if tag:
                at = g[k].data.attributes.new("node", "INT", "FACE")
                at.data.foreach_set("value", [i] * len(g[k].data.polygons))
        bpy.ops.object.select_all(action="DESELECT")
        for k in apart:
            g[k].select_set(True)
        bpy.context.view_layer.objects.active = g["ironstave"]
        bpy.ops.object.join()
        g["ironstave"].name = name
        return g["ironstave"]

    hi = merged(groups(hs.HIGH), "hi", False)
    lo = merged(groups(LOW), "lo", True)
    print("high", bake.tri_count(hi), "low", bake.tri_count(lo))
    bake.unwrap(lo, boost={"Anodised": 1.12, "Ceramic": .8, "Recess": .4, "Cord": .8, "Chrome": .8}, angle_deg=38, margin=.0012)
    tex_dir = os.path.join(os.path.dirname(OUT), "textures")
    tex = bake.bake_textures(hi, lo, mats, size, tex_dir, "ironstave", cage=.0013, ray=.0045, grime=.42)
    if size > 2048:
        for img in tex.values():
            img.scale(2048, 2048)       # baked at twice the size: clean lettering and edges
            img.save()
    bpy.data.objects.remove(hi, do_unlink=True)
    bake.apply_baked_material(lo, tex, "ironstave")
    g = {}
    for i, (k, y) in enumerate(apart.items()):
        o = lo.copy()
        o.data = lo.data.copy()
        hs.link(o)
        bm = bmesh.new()
        bm.from_mesh(o.data)
        layer = bm.faces.layers.int["node"]
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if f[layer] != i], context="FACES")
        bm.to_mesh(o.data)
        bm.free()
        o.data.attributes.remove(o.data.attributes["node"])
        o.data.transform(Matrix.Translation((0, -y, 0)))
        o.name = o.data.name = k
        g[k] = o
    bpy.data.objects.remove(lo, do_unlink=True)
    for o in g.values():
        o.modifiers.new("export_faces", "TRIANGULATE").keep_custom_normals = True
    g.update(glows())
    export(assemble(g))
