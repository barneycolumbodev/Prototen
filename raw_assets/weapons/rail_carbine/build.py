"""RC-6 "Lance" personal rail carbine: a bullpup electromagnetic railgun.

The six pressure frames, exposed bus and armoured capacitor packs
surround the existing bore, hand poses and sight line. Body, magazine,
vent and glow (status windows) share one baked atlas. The trunnion itself
protects an open combiner. The game projects one red dot on its clear pane.

Axes: +X = muzzle, +Z = up, -Y = the gun's RIGHT side. Origin = bore axis
above the grip. Units: metres.

Run:
  tools/blender.sh raw_assets/weapons/rail_carbine/build.py \
      --out assets/weapons/rail_carbine/rail_carbine.gltf --tex 4096 --preview docs/previews/rail_carbine.png
  Fast look at the procedural HIGH model (no bake): --preview /tmp/rail.png
"""
import argparse
import math
import os
import sys

import bpy  # first: the PyPI bpy module provides bmesh/mathutils
import bmesh
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "..", "_lib"))
import bakeutil  # noqa: E402
import hardsurface as hs  # noqa: E402

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
ap = argparse.ArgumentParser()
ap.add_argument("--out", default="", help=".gltf path; enables bake + export")
ap.add_argument("--tex", type=int, default=4096)
ap.add_argument("--maps", default="/tmp/rail_carbine_maps", help="scratch maps for finish.py")
ap.add_argument("--preview", default="", help="preview stem; renders <stem>_side/_beauty/_left/_detail/_fp.png")
ap.add_argument("--samples", type=int, default=96)
ap.add_argument("--res", default="1600x900")
ap.add_argument("--only", default="", help="comma list of preview shots to render")
args = ap.parse_args(argv)

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
V = Vector
mat = hs.material

# ---------------------------------------------------------------- materials
M_CER = mat("field_grey", (.054, .071, .063), .49, .23, wear=(.48,.48,.44), wear_rough=.29,
            bump_scale=1200, bump_strength=.15)
M_CER2 = mat("phosphate", (.043,.054,.060), .44, .45, wear=(.35,.37,.38), brushed=.08)
M_GRAPH = mat("gunmetal", (.049,.056,.066), .34, .80, wear=(.55,.57,.6), wear_rough=.24,
              brushed=.09, bump_scale=900, bump_strength=.04)
M_POLY = mat("polymer", (.021,.024,.025), .6, 0, bump_scale=1600, bump_strength=.25)
M_SABOT = mat("ceramic", (.24,.225,.19), .48, .12)
M_TUNG = mat("tungsten", (.35,.345,.32), .31, .87, brushed=.11)
M_GLOW = mat("status", (.18,.3,.31), .3, 0, emission=((.55,.82,.85), 1.65))
M_GLASS = mat("glass", (.007,.01,.012), .24, .35)
M_PAINT = mat("ochre", (.64,.34,.06), .58, 0)
M_MARK = mat("stencil", (.68,.67,.55), .52, 0)
M_RUBBER = mat("rubber", (.014,.015,.016), .85, 0, bump_scale=600, bump_strength=.3)


def rail_material():
    """Copper-tungsten rail that heat-tints straw -> purple -> blue toward the muzzle."""
    m = mat("rail_copper", (0.55, 0.205, 0.085), 0.24, 1.0, wear=(0.95, 0.72, 0.55), wear_rough=0.15)
    nt = m.node_tree
    N, L = nt.nodes, nt.links
    bsdf = N["Principled BSDF"]
    src = bsdf.inputs["Base Color"].links[0].from_socket
    tc = N.new("ShaderNodeTexCoord")
    sep = N.new("ShaderNodeSeparateXYZ")
    L.new(tc.outputs["Object"], sep.inputs["Vector"])
    noise = N.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = 120.0
    add = N.new("ShaderNodeMath")
    add.operation = "MULTIPLY_ADD"
    add.inputs[1].default_value = 0.012
    L.new(noise.outputs["Fac"], add.inputs[0])
    L.new(sep.outputs["X"], add.inputs[2])
    mr = N.new("ShaderNodeMapRange")
    mr.inputs["From Min"].default_value = 0.315
    mr.inputs["From Max"].default_value = 0.404
    L.new(add.outputs[0], mr.inputs["Value"])
    ramp = N.new("ShaderNodeValToRGB")
    els = ramp.color_ramp.elements
    els[0].position, els[0].color = 0.0, (0.55, 0.205, 0.085, 1)
    els[1].position, els[1].color = 1.0, (0.13, 0.16, 0.22, 1)
    for pos, c in ((0.35, (0.44, 0.29, 0.14)), (0.62, (0.23, 0.14, 0.16))):
        e = els.new(pos)
        e.color = (*c, 1)
    L.new(mr.outputs["Result"], ramp.inputs["Fac"])
    mix = N.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    mix.inputs["Factor"].default_value = 1.0
    L.new(src, mix.inputs["A"])
    L.new(ramp.outputs["Color"], mix.inputs["B"])
    gate = N.new("ShaderNodeMath")
    gate.operation = "GREATER_THAN"
    gate.inputs[1].default_value = 0.0
    L.new(mr.outputs["Result"], gate.inputs[0])
    L.new(gate.outputs[0], mix.inputs["Factor"])
    L.new(mix.outputs["Result"], bsdf.inputs["Base Color"])
    return m


M_RAIL = rail_material()
MATERIALS = [M_CER, M_CER2, M_GRAPH, M_POLY, M_SABOT, M_TUNG, M_GLOW, M_GLASS, M_PAINT, M_MARK,
             M_RUBBER, M_RAIL]

PART_IDS = {"body": 0, "magazine": 1, "vent": 2, "glow": 3}
CURRENT = ["body"]
PART_OF = {}

SIGHT_Z = 0.088  # optic axis (reticle centre) above the bore


def part(name):
    CURRENT[0] = name


def finish(ob, m, lb=True, **kw):
    """lb=False: no bevel on the LOW mesh (small repeated parts; the bake carries the bevel)."""
    PART_OF[ob.name] = CURRENT[0]
    if not lb and not high():
        kw["bevel"] = 0
    return hs.finish(ob, m, **kw)


def text(name, body, size, loc, rot, m):
    ob = hs.text(name, body, size, loc, rot, m)
    if ob:
        PART_OF[ob.name] = CURRENT[0]
    return ob


def high():
    return hs.D["name"] == "high"


# ---------------------------------------------------------------- shape helpers
def se_point(a_deg, hw, zt, zb, off=0.0, power=3.5):
    """Point on a superellipse section at angle a (0 = left/+Y, 90 = top, 180 = right, 270 = bottom)."""
    a = math.radians(a_deg)
    c, s = math.cos(a), math.sin(a)
    hh = (zt - zb) / 2
    zc = (zt + zb) / 2
    y = (hw + off) * math.copysign(abs(c) ** (2 / power), c)
    z = zc + (hh + off) * math.copysign(abs(s) ** (2 / power), s)
    return y, z


def loft_rings(name, rings, cap=True):
    """Bridges a list of rings (each a list of 3D points, same count) into a closed solid."""
    bm = bmesh.new()
    vr = [[bm.verts.new(p) for p in ring] for ring in rings]
    n = len(vr[0])
    for r0, r1 in zip(vr[:-1], vr[1:]):
        for i in range(n):
            j = (i + 1) % n
            bm.faces.new((r0[i], r0[j], r1[j], r1[i]))
    if cap:
        bm.faces.new(list(reversed(vr[0])))
        bm.faces.new(vr[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return hs.mesh_object(name, bm)


def shell(name, stations, power=3.5, n=None):
    n = n or hs.nverts(44)
    rings = []
    for x, zt, zb, hw in stations:
        rings.append([(x, *se_point(360 * i / n, hw, zt, zb, 0, power)) for i in range(n)])
    return loft_rings(name, rings)


def ring_loft(name, stations, n=None, power=3.5):
    """Tube along X: stations (x, cz, outer hw, outer hh, inner hw, inner hh)."""
    n = n or hs.nverts(40)
    bm = bmesh.new()
    outer, inner = [], []
    for x, cz, ao, bo, ai, bi in stations:
        outer.append([bm.verts.new((x, *se_point(360 * i / n, ao, cz + bo, cz - bo, 0, power))) for i in range(n)])
        inner.append([bm.verts.new((x, *se_point(360 * i / n, ai, cz + bi, cz - bi, 0, power))) for i in range(n)])
    for rings, flip in ((outer, False), (inner, True)):
        for r0, r1 in zip(rings[:-1], rings[1:]):
            for i in range(n):
                j = (i + 1) % n
                f = (r0[i], r0[j], r1[j], r1[i])
                bm.faces.new(tuple(reversed(f)) if flip else f)
    for k, flip in ((0, True), (-1, False)):
        for i in range(n):
            j = (i + 1) % n
            f = (outer[k][i], outer[k][j], inner[k][j], inner[k][i])
            bm.faces.new(tuple(reversed(f)) if flip else f)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return hs.mesh_object(name, bm)


def bar_xz(name, pts, thick, width, y=0.0):
    """Bar of `thick` along a polyline in the XZ plane, `width` across Y."""
    pts = [V((p[0], p[1])) for p in pts]
    normals = []
    for i in range(len(pts)):
        a = pts[max(i - 1, 0)]
        b = pts[min(i + 1, len(pts) - 1)]
        d = (b - a).normalized()
        normals.append(V((-d.y, d.x)))
    upper = [p + n * thick / 2 for p, n in zip(pts, normals)]
    lower = [p - n * thick / 2 for p, n in zip(pts, normals)]
    outline = [(p.x, p.y) for p in upper] + [(p.x, p.y) for p in reversed(lower)]
    return hs.side_profile(name, outline, width, y)


# ---------------------------------------------------------------- receiver
# Dimensioned in mm here. The extrusion follows the bore, with clipped
# shoulders to catch the light on the otherwise very dark steel.
def block(name, x0, x1, w, bottom, top, m, corner=3, y=0, edge=0.0006, lb=True):
    a, b = y - w/2, y + w/2
    r = min(corner, w*.45, (top-bottom)*.45)
    section = [(a+r, bottom), (b-r, bottom), (b, bottom+r), (b, top-r),
               (b-r, top), (a+r, top), (a, top-r), (a, bottom+r)]
    ob = hs.section(name, [(u*.001, v*.001) for u, v in section], x0*.001, x1*.001)
    finish(ob, m, bevel=edge, lb=lb)


def slab(name, loc, size, m, bevel=0.00035, lb=False):
    finish(hs.box(name, V(size)*.001, V(loc)*.001), m, bevel=bevel, lb=lb)


def bolt(x, y, z, radius=3.1):
    side = 1 if y > 0 else -1
    finish(hs.cyl_y("seat", radius*.001, .0014, (x*.001, y*.001, z*.001), verts=20),
           M_TUNG, bevel=.00025, lb=False)
    finish(hs.cyl_y("socket", radius*.00053, .0004, (x*.001, (y+side*.8)*.001, z*.001), verts=6),
           M_GLASS, bevel=0, smooth=False)


def build_shell():
    # A sloping stock clears the wrist. Its lower cavity carries three
    # armoured capacitor packs with separate end caps and cooling ribs.
    finish(hs.side_profile("chassis", [(-.435, .029), (.107, .029), (.110, -.033),
                  (-.119, -.033), (-.247, -.093), (-.435, -.093)], .052), M_GRAPH, bevel=.003)
    block("butt", -448, -433, 56, -99, 32, M_RUBBER, 7, edge=.002)
    block("cheek", -428, -345, 61, -8, 36, M_CER, 9, edge=.002)
    block("comb", -423, -346, 48, 34, 39, M_RUBBER)
    block("keel", -431, -244, 52, -100, -87, M_CER, 4)
    block("feed_bed", -344, 43, 62, 18, 34, M_GRAPH)
    build_trunnion()
    for s in (-1, 1):
        for i in range(3):
            x = -424 + 61*i
            block("pack", x, x+58, 11, -86, -11, M_CER2, y=s*28, lb=False)
            slab("cap_band", (x+29, s*33, -20), (47, 3, 10), M_GRAPH)
            for k in range(6):
                slab("radiator", (x+29, s*34, -32-k*8), (46, 4, 3.8), M_GRAPH)
            bolt(x+10, s*34.5, -20)
            bolt(x+48, s*34.5, -20)
        # Insulated feeder pipe and couplings under the magazine.
        finish(hs.cyl_x("line", .005, -.393, .046, y=s*.032, z=.009, verts=20), M_POLY, bevel=.0003)
        for x in (-.347, -.245, -.131, -.018, .03):
            finish(hs.cyl_x("union", .0065, x, x+.010, y=s*.032, z=.009, verts=12),
                   M_TUNG, bevel=.00045, lb=False)
        plate = [(-.237,.001), (.034,.001), (.034,-.020), (.025,-.029), (-.122,-.029),
                 (-.223,-.076), (-.237,-.076)]
        finish(hs.side_profile("lock_plate", plate, .007, s*.028), M_CER, bevel=.0012)
        for x, z in ((-227,-63), (-227,-9), (-119,-18), (21,-11), (49,25), (96,-22)):
            bolt(x, s*(33 if x > 35 else 31.5), z)
        for i in range(6):
            slab("flute", (-210+i*10, s*31.5, -19), (4, 1.3, 26), M_GRAPH)
        slab("jumper", (70,s*33,9), (62,4,9), M_RAIL)
        for x in (47,94):
            slab("terminal", (x,s*35,8), (12,7,18), M_GRAPH, .001, True)
            bolt(x,s*38.5,8)
        # Recessed plate and faded electrical hazard marking on the trunnion.
        slab("warning", (70,s*33,-13), (32,1.5,15), M_CER2)
        text("warning_text", "18 kV", .009, (.059 if s < 0 else .081, s*.03385, -.016),
             (math.pi/2, 0, math.pi if s > 0 else 0), M_PAINT)
        for x in (40,100):
            slab("witness", (x,s*33,9), (2,4.5,9), M_PAINT)
        slab("id_plate", (-72, s*32, -14), (78, 1.7, 20), M_GRAPH)
        text("plate", "RC-6   /   LANCE", .009, (-.103 if s < 0 else -.041, s*.03295, -.014),
             (math.pi/2, 0, math.pi if s > 0 else 0), M_MARK)
        text("serial", "W   7G     06 - 3178", .005, (-.103 if s < 0 else -.041, s*.03295, -.021),
             (math.pi/2, 0, math.pi if s > 0 else 0), M_MARK)


# ---------------------------------------------------------------- accelerator
def build_rails():
    # The clear slot continues all the way through the muzzle. Opposed
    # contact strips, insulating shoes and replaceable, heat-blued tips.
    for s in (-1, 1):
        block("contact", 104, 400, 20, 8*s-4.5, 8*s+4.5, M_RAIL, 1)
        block("insulator", 105, 389, 26, 15*s-3, 15*s+3, M_SABOT, 1)
        block("backing", 105, 353, 36, 23*s-6, 23*s+6, M_GRAPH)
        shoe = [(352,13), (402,13), (402,22), (395,29), (362,32), (352,29)]
        finish(hs.side_profile("shoe", [(x*.001, z*s*.001) for x,z in shoe], .036), M_GRAPH, bevel=.001)
        for side in (-1, 1):
            for x in (364,390):
                bolt(x, side*18, s*22)
    block("hand_stop", 107, 219, 44, -39, -26, M_POLY, 5)
    for s in (-1, 1):
        finish(hs.cyl_x("coolant", .0045, .094, .35, y=s*.025, z=-.021, verts=16), M_TUNG, bevel=.0005)
        finish(hs.cyl_x("bus", .0055, .104, .35, y=s*.025, z=.021, verts=16), M_RAIL, bevel=.0005)

    # A steel pressure frame straddles each pair of opposing shoes.
    # Gaps expose the contact rails, coolant return and two copper buses.
    for i in range(6):
        x = 128 + 40*i
        hw = 36 if i in (0,5) else 33
        block("yoke", x-11, x+11, hw*2, -32, 33, M_GRAPH, 9, edge=.0011)
        for s in (-1,1):
            block("cheek", x-9, x+9, 7, -23, 23, M_CER, 2, y=s*hw, lb=False)
            for z in (-15,15):
                bolt(x, s*(hw+3.5), z, 3.6)
            text("stage", "0%d" % (i+1), .0065,
                 ((x-4 if s < 0 else x+4)*.001, s*(hw+3.6)*.001, .005),
                 (math.pi/2,0,math.pi if s > 0 else 0), M_MARK)
            slab("key", (x,s*(hw+3.5),0), (13,1.5,7), M_CER2)
            # One protected window on each side of each station.
            part("glow")
            slab("lamp", (x,s*(hw+4.3),0), (8,1,2.8), M_GLOW, 0)
            part("body")
        # The six vent covers lift together on their guide pins.
        for s in (-1,1):
            finish(hs.cyl_z("ram", .0032, .018, (x*.001,s*.015,.034), verts=16), M_TUNG, bevel=0)
        part("vent")
        block("cap", x-15, x+15, 46, 33, 45, M_CER, 4, edge=.001)
        for j in (-1,0,1):
            slab("slot", (x+j*6,0,45), (3,28,.65), M_GLASS, .0002)
        part("body")
        if i < 5:
            for j in (-1,1):
                slab("fin", (x+20+j*2.7,0,32), (2.7,34,14), M_TUNG)
    part("vent")
    for s in (-1,1):
        slab("tie", (228,s*21,36), (232,5,5), M_GRAPH, .0007, True)
    part("body")


# ---------------------------------------------------------------- top feed
def build_magazine():
    part("magazine")
    block("tray", -335, 36, 52, 33, 42, M_GRAPH)
    block("feed", -336, 37, 38, 40, 63, M_CER2)
    block("lid", -336, 36, 53, 56, 66, M_CER, 3, edge=.001)
    block("catch", -343, -304, 57, 33, 67, M_POLY, 5, edge=.0013)
    block("nose", -35, 37, 56, 33, 63, M_GRAPH, 4, edge=.001)
    for s in (-1,1):
        # A short inspection window shows the cross-fed W-core slugs.
        for x in (-285,-218,-151,-84):
            block("shield", x-17, x+17, 9, 39, 61, M_CER, 2, y=s*23, lb=False)
            bolt(x,s*27.5,49,2.8)
            for j in range(3):
                cx = (x+23+j*10)*.001
                finish(hs.cyl_y("sabot", .0047, .007, (cx,s*.022,.049), verts=16),
                       M_SABOT, bevel=.0004, lb=False)
                finish(hs.cyl_y("slug", .0025, .0016, (cx,s*.0256,.049), verts=14),
                       M_TUNG, bevel=.0003, lb=False)
        for x in (-328,-319,-310,-26,-17,-8,1,10,19):
            slab("grip_rib", (x,s*28,50), (4,3,17), M_POLY)
        slab("skid", (-167,s*17,66), (256,4,3), M_GRAPH, .0005, True)
    part("body")
    for x in (-414,-359):
        slab("cheek_groove", (x,0,39), (3,36,1.6), M_POLY)
    part("magazine")
    slab("latch", (-344,0,51), (6,31,14), M_GRAPH, .001, True)
    for i in range(3):
        slab("latch_rib", (-347,0,47+i*4), (2,28,1.8), M_TUNG)
    # Read from the butt, visible as the player lowers the carbine.
    slab("placard", (-226,0,66), (92,25,1.2), M_CER2)
    slab("bar", (-265,0,66.7), (4,22,.4), M_PAINT)
    text("count", "40", .020, (-.256,-.007,.0668), (0,0,0), M_MARK)
    text("class", "W CORE    7 G", .007, (-.228,-.002,.0668), (0,0,0), M_MARK)
    text("feed", "FEED  >>>", .007, (-.228,-.011,.0668), (0,0,0), M_PAINT)
    for j in range(7):
        slab("top_rib", (-154+j*17,0,66), (5,27,2.8), M_CER)
    part("body")


# ---------------------------------------------------------------- open reflex
# The magazine ends at X=37, the vent starts at 112. The two rising arms
# of the trunnion carry the glass, leaving the entire upper arc unobstructed.
# They sweep forward above the six charge windows, away from the shooter.
def build_trunnion():
    right = [(25, -36), (33, -28), (33, 58), (34.6, 72), (34.6, 104),
             (31, 112), (28, 112), (25, 103), (22.5, 79), (18.5, 73)]
    section = right + [(-y, z) for y, z in reversed(right)]
    casting = hs.section("trunnion", [(u * .001, z * .001) for u, z in section], .038, .108)
    for v in casting.data.vertices:
        # A sloping rear cheek and a short, swept leading edge.
        rise = max(v.co.z - .058, 0.)
        v.co.x += (.63 if v.co.x < .065 else -.082) * rise
    casting.data.update()
    finish(casting, M_CER, bevel=.00124, angle=25)
    # Steel inserts run down both shoulders into the ceramic insulator.
    # The polished bevel and the narrow copper return pick up separate
    # highlights when the gun rolls. Leave room for the lifting shroud.
    def cheek(name, points, y, width, m, bevel, side):
        shape = [(x * .001, z * .001) for x, z in points]
        finish(hs.side_profile(name, shape, width * .001, y=side * y * .001),
               m, bevel=bevel, angle=24)
    for s in (-1, 1):
        cheek("web", [(44, 51), (51, 65), (77, 105), (91, 107), (101, 98),
                      (101, 42), (92, 33), (55, 33)], 33.4, 5.8, M_GRAPH, .0012, s)
        cheek("inlay", [(51, 50), (80, 96), (93, 96), (93, 63), (77, 41), (59, 41)],
              36.35, 1.06, M_RUBBER, .00032, s)
        cheek("return", [(56, 53), (80, 91), (85, 91), (61, 53)], 36.9, 1.24, M_RAIL, .00035, s)
        cheek("return_shoe", [(67, 53), (81, 75), (89, 75), (89, 65), (80, 53)],
              36.98, 1.55, M_CER2, .00046, s)
        for x, z, r in ((65, 45, 3.6), (94, 86, 2.85), (92, 47, 3.1)):
            bolt(x, s * 36.45, z, r)
        # Chamfered black face inside each wing, visible from the eye.
        seal = [(s*y*.001, h*.001) for y, h in
                ((21.1, 76.), (23.5, 77.), (26.5, 102.), (25., 103.), (22.6, 90.))]
        finish(hs.section("lens_gasket", seal, .071, .091), M_RUBBER, bevel=.00031)
        # Recessed stripes in the rear faces taper with the casting. The
        # paint stops short of the tips so the metal catches a clean edge.
        for i, material in enumerate((M_GRAPH, M_TUNG, M_PAINT)):
            h0, h1 = [(76., 102.), (77., 99.), (77., 83.)][i]
            x = 38 + .63 * (h0 - 58)
            y = 25.7 + .099 * (h0 - 76) + i * .105
            w = (7.4, 2.15, 1.68)[i]
            path = [(x - .42 - i*.37, y - w*.5, h0), (x - .42 - i*.37, y + w*.5, h0)]
            vector = (.63 * (h1 - h0), .099 * (h1 - h0), h1 - h0)
            path += [tuple(a+b for a,b in zip(v, vector)) for v in reversed(path)]
            face = [(.001*u, .001*s*v, .001*h) for u,v,h in path]
            finish(hs.prism("witness", face, (.001, 0, 0)), material, bevel=.00016)
    # The emitter is buried in the bridge between the ears. Its cable
    # disappears into the receiver. No pedestal, rings or upper crossbar.
    block("emitter_recess", 54, 72, 18.0, 72.1, 74.6, M_GRAPH, 1.2, edge=.0004)
    block("emitter", 63, 71, 8., 73., 75.1, M_GLASS, .65, edge=.00023)
    # Keep the same six electrical stages. They now light from left to
    # right at the foot of the window, just above the moving magazine.
    block("charge_housing", 38.65, 50., 41., 66.5, 73.65, M_GRAPH, 2., edge=.00049)
    block("charge_bezel", 38.12, 39.4, 33.6, 67.5, 72.4, M_GLASS, 1., edge=.00019)
    part("glow")
    for i in range(6):
        slab("charge", (37.98, 12.5 - 5*i, 70.05), (.7, 3.44, 2.32), M_GLOW, 0)
    part("body")


def open_glass(body):
    # The cut corners nest inside the two gaskets. Upper edge left clear.
    outline = [(-19, 72), (19, 72), (22.8, 78), (25.5, 102), (22.7, 106),
               (-22.7, 106), (-25.5, 102), (-22.8, 78)]
    return hs.reflex_lens(body, [(y*.001, z*.001) for y,z in outline], .075, .208, (.03, .095, .155))


def closeup(p, normal, name):
    if .037 < p.x < .11 and p.z > .061:
        return 2.1 if normal.x < -.48 else 1.36
    if -.22 < p.x < .036 and p.z > .061:
        return 1.28
    return 1.


# ---------------------------------------------------------------- grip, trigger, front loop and foregrip
REC_Z0 = -0.032  # the Pistol 57 / MG42 grip profile hangs from here


def build_lower():
    grip = hs.side_profile("grip", [
        (0.044, REC_Z0 + 0.001), (0.047, -0.052), (0.040, -0.061), (-0.020, -0.061), (-0.027, -0.054),
        (-0.056, -0.134), (-0.061, -0.138), (-0.103, -0.138), (-0.107, -0.132), (-0.081, -0.046),
        (-0.095, REC_Z0 + 0.001)], 0.030)
    hs.cut(grip, hs.side_profile("guard_hole", [(-0.018, -0.0345), (0.037, -0.0345), (0.039, -0.050), (0.033, -0.0555),
                                                (-0.014, -0.0555), (-0.023, -0.046)], 0.05))
    groove = hs.cyl_y("finger_groove", 0.0068, 0.06, (-0.0300, 0, -0.0745), verts=32)
    hs.linear_array(groove, 3, (-0.0071, 0, -0.0197))
    hs.cut(grip, groove)
    finish(grip, M_POLY, bevel=0.0012)
    finish(hs.side_profile("grip_cap", [(-0.058, -0.137), (-0.105, -0.137), (-0.108, -0.1445), (-0.055, -0.1445)], 0.027),
           M_GRAPH, bevel=0.0008)
    # Painted side panels on the grip (inset, above the hand).
    for sy in (1, -1):
        panel = hs.side_profile(f"grip_panel{sy}", [(-0.084, -0.046), (-0.040, -0.046), (-0.046, -0.058), (-0.079, -0.058)],
                                0.0012, y=sy * 0.0153)
        finish(panel, M_CER, bevel=0.0004)
    finish(hs.side_profile("trigger", [(0.012, -0.033), (0.018, -0.033), (0.016, -0.041), (0.021, -0.051),
                                       (0.015, -0.053), (0.008, -0.041)], 0.0055), M_GRAPH, bevel=0.0005)
    # Selector (ambidextrous) above the grip.
    for sy in (1, -1):
        finish(hs.cyl_y(f"selector{sy}", 0.0055, 0.003, (-0.012, sy * 0.0315, -0.021), verts=24), M_GRAPH, bevel=0.0008)
        finish(hs.box(f"selector_lever{sy}", (0.012, 0.002, 0.0035), (-0.006, sy * 0.0332, -0.019), (0, math.radians(-20), 0)),
               M_GRAPH, bevel=0.0006)

    # Front loop: from the trigger guard down and forward to the foot of the support grip.
    loop = bar_xz("front_loop", [(0.041, -0.046), (0.047, -0.088), (0.056, -0.118), (0.074, -0.1335),
                                 (0.100, -0.1385), (0.188, -0.1385)], 0.0115, 0.020)
    finish(loop, M_POLY, bevel=0.0018, segments=3, angle=30)
    # Raked support grip under the shroud.
    top, axis = FORE_TOP, FORE_AXIS
    fwd = V((-axis.z, 0.0, axis.x))
    right = V((0.0, -1.0, 0.0))
    st = []
    for h, hd, hw in ((-0.012, 0.0175, 0.0165), (0.006, 0.0163, 0.0153), (0.03, 0.0168, 0.0158), (0.06, 0.0170, 0.0160),
                      (0.088, 0.0172, 0.0162), (0.098, 0.0198, 0.0182), (0.104, 0.0190, 0.0175)):
        st.append((top + axis * h, fwd, right, hd, hw))
    fg = hs.loft("foregrip", st, power=2.4)
    finish(fg, M_POLY, bevel=0.0015, angle=40)
    finish(hs.box("fg_mount", (0.05, 0.026, 0.012), (0.172, 0, -0.040)), M_GRAPH, bevel=0.0012)
    # Painted strip down the front of the support grip.
    strip = []
    for h in (0.004, 0.09):
        c = top + axis * h + fwd * 0.0172
        strip.append((c, fwd, right, 0.0025, 0.009))
    finish(hs.loft("fg_strip", strip, power=3.0), M_CER, bevel=0.0006)


FORE_TOP = V((0.168, 0.0, -0.036))
FORE_AXIS = V((0.022, 0.0, -0.094)).normalized()


# ---------------------------------------------------------------- build
def build(detail, name):
    hs.set_detail(detail)
    PART_OF.clear()
    part("body")
    build_shell()
    build_rails()
    build_magazine()
    build_lower()
    bpy.ops.object.select_all(action="DESELECT")
    for ob in hs.PARTS:
        ob.select_set(True)
    bpy.context.view_layer.objects.active = hs.PARTS[0]
    bpy.ops.object.convert(target="MESH")
    for ob in list(hs.PARTS):
        pid = PART_IDS[PART_OF.get(ob.name, "body")]
        attr = ob.data.attributes.new("part_id", "INT", "FACE")
        attr.data.foreach_set("value", [pid] * len(ob.data.polygons))
    joined = hs.join_parts(name)
    print(f"rail_carbine {detail['name']}: {bakeutil.tri_count(joined)} tris")
    return joined


def split_parts(low):
    objs = []
    for pname, pid in PART_IDS.items():
        ob = low.copy()
        ob.data = low.data.copy()
        ob.name = pname
        ob.data.name = pname
        bpy.context.scene.collection.objects.link(ob)
        bm = bmesh.new()
        bm.from_mesh(ob.data)
        layer = bm.faces.layers.int.get("part_id")
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if f[layer] != pid], context="FACES")
        bm.to_mesh(ob.data)
        bm.free()
        ob.data.attributes.remove(ob.data.attributes["part_id"])
        objs.append(ob)
        print(f"rail_carbine: part {pname}: {bakeutil.tri_count(ob)} tris")
    bpy.data.objects.remove(low)
    return objs


def export(objs, path):
    bpy.ops.object.select_all(action="DESELECT")
    for ob in objs:
        ob.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLTF_SEPARATE", export_texture_dir="textures",
                              use_selection=True, export_apply=True, export_tangents=True,
                              export_image_format="AUTO", export_attributes=False)


# ---------------------------------------------------------------- preview
def setup_render(samples, res):
    w, h = (int(x) for x in res.split("x"))
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = samples
    scene.cycles.use_denoising = True
    scene.render.resolution_x, scene.render.resolution_y = w, h
    scene.view_settings.view_transform = "AgX"
    scene.view_settings.look = "AgX - Medium High Contrast"
    world = bpy.data.worlds.new("studio")
    nt = world.node_tree
    bg = nt.nodes["Background"]
    tc = nt.nodes.new("ShaderNodeTexCoord")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    nt.links.new(tc.outputs["Generated"], sep.inputs["Vector"])
    nt.links.new(sep.outputs["Z"], ramp.inputs["Fac"])
    ramp.color_ramp.elements[0].position = 0.45
    ramp.color_ramp.elements[0].color = (0.006, 0.006, 0.008, 1)
    ramp.color_ramp.elements[1].position = 0.62
    ramp.color_ramp.elements[1].color = (0.10, 0.11, 0.13, 1)
    nt.links.new(ramp.outputs["Color"], bg.inputs["Color"])
    scene.world = world

    floor = hs.link(bpy.data.objects.new("floor", bpy.data.meshes.new("floor")))
    bm = bmesh.new()
    bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=4.0)
    bm.to_mesh(floor.data)
    bm.free()
    floor.location = (0, 0, -0.16)
    floor.data.materials.append(mat("floor", (0.008, 0.0085, 0.009), 0.55, 0.0))

    def area(name, loc, energy, size, color=(1, 1, 1), aim=(-0.03, 0, -0.03), sy=None):
        ld = bpy.data.lights.new(name, "AREA")
        ld.energy, ld.color = energy, color
        ld.shape = "RECTANGLE"
        ld.size = size
        ld.size_y = sy or size
        ob = hs.link(bpy.data.objects.new(name, ld))
        ob.location = loc
        ob.rotation_euler = (V(aim) - V(loc)).to_track_quat("-Z", "Y").to_euler()

    area("key", (-0.4, -1.2, 1.1), 40, 1.6, sy=0.5)
    area("strip_top", (0.0, 0.0, 1.1), 26, 2.0, sy=0.18)
    area("fill", (0.4, 1.3, 0.3), 26, 1.4, (0.75, 0.85, 1.0))
    area("rim", (1.3, -0.4, 0.5), 40, 0.8, (1.0, 0.85, 0.7))
    area("kick", (-1.3, 0.3, 0.2), 22, 1.0, (0.8, 0.9, 1.0))
    cam = hs.link(bpy.data.objects.new("cam", bpy.data.cameras.new("cam")))
    scene.camera = cam
    return cam


def shoot(cam, path, loc, target, lens=50, fov_deg=None, fstop=0.0):
    d = cam.data
    if fov_deg:
        d.sensor_fit = "VERTICAL"
        d.angle = math.radians(fov_deg)
    else:
        d.sensor_fit = "AUTO"
        d.lens = lens
    d.dof.use_dof = fstop > 0
    if fstop:
        d.dof.aperture_fstop = fstop
        d.dof.focus_distance = (V(target) - V(loc)).length
    d.clip_start = 0.01
    cam.location = loc
    cam.rotation_euler = (V(target) - V(loc)).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    print(f"rail_carbine: rendered {path}")


def render_previews(stem):
    cam = setup_render(args.samples, args.res)
    shots = {
        "side": ((-0.03, -1.75, 0.0), (-0.03, 0, -0.025), 55, 0.0),
        "beauty": ((0.63, -0.91, 0.35), (0.03, 0, -0.02), 45, 8.0),
        "left": ((-0.3, 1.01, 0.37), (-0.055, 0, -0.02), 42, 8.0),
        "detail": ((0.52, 0.2, 0.16), (0.24, 0.0, 0.01), 50, 4.0),
        "top": ((-0.38, 0.12, 0.2), (0.12, 0.0, 0.03), 40, 5.0),
        # Roughly the player's hip view: eye behind and left of the gun, above it.
        "fp": ((-0.36, 0.085, 0.13), (0.6, -0.02, -0.04), 0, 0.0),
    }
    only = [s for s in args.only.split(",") if s]
    for key, (loc, target, lens, fstop) in shots.items():
        if only and key not in only:
            continue
        if key == "fp":
            shoot(cam, f"{stem}_{key}.png", loc, target, fov_deg=60)
        else:
            shoot(cam, f"{stem}_{key}.png", loc, target, lens=lens, fstop=fstop)


# ---------------------------------------------------------------- run
if not args.out and not args.preview:
    build(hs.LOW, "rail_low")
elif args.out:
    high_ob = build(hs.HIGH, "rail_high")
    low = build(hs.LOW, "rail_low")
    bakeutil.clean_low(low, tolerance=1.e-6)
    bakeutil.unwrap(low, boost={M_CER.name: 1.15, M_GRAPH.name: 1.0, M_POLY.name: 0.7, M_SABOT.name: 1.3,
                                M_RAIL.name: 1.4, M_PAINT.name: 1.4, M_MARK.name: 1.4},
                    margin=.0017, closeup=closeup)
    tex_dir = os.path.join(os.path.dirname(os.path.abspath(args.out)), "textures")
    lanes = (0., .25, -.25, .50)
    for ob in (high_ob, low):
        bakeutil.separate_for_bake(ob, lanes)
    tex = bakeutil.bake_finished(high_ob, low, MATERIALS, args.tex, tex_dir, "rail_carbine",
                                 os.path.join(HERE, "finish.py"), args.maps, spread=lanes,
                                 cage=0.0012, ray=0.004)
    bakeutil.separate_for_bake(low, lanes, -1)
    bpy.data.objects.remove(high_ob)
    bakeutil.apply_baked_material(low, tex, "rail_carbine", emission_strength=1.6)
    objs = split_parts(low)
    objs.append(open_glass(objs[PART_IDS["body"]]))
    export(objs, args.out)
    print(f"rail_carbine: exported {args.out}")
    if args.preview:
        for ob in list(bpy.data.objects):
            bpy.data.objects.remove(ob)
        g = bpy.data.node_groups.get("glTF Material Output")
        if g:
            bpy.data.node_groups.remove(g)
        bpy.ops.import_scene.gltf(filepath=args.out)
        render_previews(args.preview.rsplit(".", 1)[0])
elif args.preview:
    build(hs.HIGH, "rail_high")
    render_previews(args.preview.rsplit(".", 1)[0])
