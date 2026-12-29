"""The flamethrower: the JGSDF's Type 1-1 flame gun, traced from a photo of a real one (design §4.18).

The Type 1-1 (携帯放射機1-1型) is Japan's own M2: the same pack of tanks and the same gun with two pistol
grips. The rear hand works the fuel valve, the front hand the igniter. trace.py reads the photo
("JGSDF Flamethrower Type-1-1 Nozzle at Cump Katsura September 18, 2016.jpg", Wikimedia Commons) into
outline.json: silhouettes, the features inside them, the scale (730 mm over all) and the camera's angle
(34 degrees below square, from the 203 mm height in the JGSDF specification). This script builds from
outline.json only; `uv(px, row, h)` turns a photo point into millimetres given how far the face it lies
on stands out from the gun's centre plane.

Front to rear, as the photo shows it: the tapered nozzle shield with a ring of vent holes and a rolled
bead; the ignition cylinder's sleeve and its bayonet collar with the slot and pin; the neck with its
ledge and screw lug; the cast igniter housing with the maker's plate and two screws, its chequered grip
and the igniter lever; the fuel tube; the sleeve, lock nut and coupling nut; the valve body with the
round valve housing under it (two flanged ears, four screws, two drain holes); the ribbed rear grip with
the valve lever in front and the grip safety behind; the rear nuts and the fuel hose.
Not in a side photo: what is inside the shield (from TM 3-1040-204-14, the American manual for the M2A1-7:
the fuel nozzle in the middle of a five-match ignition cylinder) and the thicknesses (34 mm housing and
23 mm grips, from how much of the undersides shows at 34 degrees).

Parts (separate nodes, see src/player/viewmodel_rig.gd):
  body
  valve_lever     rear hand, hinged at its top: squeezed while the stream runs
  igniter_lever   front hand, hinged at its top: squeezed unless the igniter is shut (D-pad up)
  magazine        the hose with its coupling nut (pulled off and swapped for the other tank's hose)
  glow            the ignition cylinder's face inside the shield (runs red after a long burst)

Axes: +X = muzzle, +Z = up, -Y = the gun's RIGHT side. Origin = the bore axis above the rear grip
(photo column 850). Units: metres (outline.json in photo pixels).

Run:
  tools/blender.sh raw_assets/weapons/flamethrower/build.py --out assets/weapons/flamethrower/flamethrower.gltf \
      --tex 4096 --preview docs/previews/flamethrower.png
  then once, on the fresh bake: python3 raw_assets/weapons/flamethrower/finish.py assets/weapons/flamethrower
  Look only (no bake):  --preview /tmp/f.png [--only left,fp] [--fast]
  Overlay on the photo: --overlay /tmp/o.png --photo <levelled.png> --mask <mask.png>   (both from trace.py)
  Numbers for the game and the arms: --print-data
"""
import argparse
import json
import math
import os
import sys

import bpy  # first: the PyPI bpy module provides bmesh/mathutils
import bmesh
import numpy as np
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "..", "_lib"))
import bakeutil  # noqa: E402
import hardsurface as hs  # noqa: E402
from field2d import chaikin  # noqa: E402

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
ap = argparse.ArgumentParser()
ap.add_argument("--out", default="")
ap.add_argument("--tex", type=int, default=4096)
ap.add_argument("--preview", default="")
ap.add_argument("--samples", type=int, default=96)
ap.add_argument("--res", default="1600x900")
ap.add_argument("--only", default="")
ap.add_argument("--fast", action="store_true")
ap.add_argument("--overlay", default="")
ap.add_argument("--photo", default="")
ap.add_argument("--mask", default="")
ap.add_argument("--print-data", action="store_true")
ap.add_argument("--tri-report", action="store_true")
args = ap.parse_args(argv)

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
V = Vector
PI = math.pi
finish = hs.finish

# ---------------------------------------------------------------- the trace
T = json.load(open(os.path.join(HERE, "outline.json")))
FEAT = T["features"]
PX = T["px_per_mm"]
ROW0 = T["bore_row"]
COS, SIN = math.cos(math.radians(T["view_deg"])), math.sin(math.radians(T["view_deg"]))
X0 = 850.0


def X(px):
    return (X0 - px) / PX / 1000.0


def Z(row, h=0.0):
    """Height over the bore (m) of a photo row on a face `h` mm towards the camera."""
    return ((ROW0 - row) / PX - h * SIN) / COS / 1000.0


def uv(px, row, h=0.0):
    return (X(px), Z(row, h))


def mm(v):
    return v / 1000.0


# ---------------------------------------------------------------- materials
def painted(name, base, rough=0.44, soot=None, chips=1.0, bump=0.05):
    """Semi-gloss olive drab enamel: rubbed lighter on the edges, chipped to steel in a few places, with
    faint orange peel and dust in the low spots. `soot` = (x_from, x_to): burnt black towards x_to."""
    m = bpy.data.materials.new(name)
    nt = m.node_tree
    N, L = nt.nodes, nt.links
    b = N["Principled BSDF"]
    geo = N.new("ShaderNodeNewGeometry")
    tc = N.new("ShaderNodeTexCoord")

    def noise(scale, detail=3.0, rough_=0.55):
        n = N.new("ShaderNodeTexNoise")
        n.inputs["Scale"].default_value = scale
        n.inputs["Detail"].default_value = detail
        n.inputs["Roughness"].default_value = rough_
        L.new(tc.outputs["Object"], n.inputs["Vector"])
        return n.outputs["Fac"]

    def ramp(src, a, b_, invert=False):
        r = N.new("ShaderNodeMapRange")
        r.clamp = True
        r.interpolation_type = "SMOOTHSTEP"
        r.inputs["From Min"].default_value = a
        r.inputs["From Max"].default_value = b_
        r.inputs["To Min"].default_value = 1.0 if invert else 0.0
        r.inputs["To Max"].default_value = 0.0 if invert else 1.0
        L.new(src, r.inputs["Value"])
        return r.outputs["Result"]

    def mul(a, c):
        n = N.new("ShaderNodeMath")
        n.operation = "MULTIPLY"
        L.new(a, n.inputs[0])
        if isinstance(c, (int, float)):
            n.inputs[1].default_value = c
        else:
            L.new(c, n.inputs[1])
        return n.outputs[0]

    def mixc(a, c, f):
        n = N.new("ShaderNodeMix")
        n.data_type = "RGBA"
        for sock, val in (("A", a), ("B", c)):
            if isinstance(val, tuple):
                n.inputs[sock].default_value = (*val, 1)
            else:
                L.new(val, n.inputs[sock])
        L.new(f, n.inputs["Factor"])
        return n.outputs["Result"]

    def mixf(a, c, f):
        n = N.new("ShaderNodeMix")
        n.data_type = "FLOAT"
        for sock, val in (("A", a), ("B", c)):
            if isinstance(val, (int, float)):
                n.inputs[sock].default_value = val
            else:
                L.new(val, n.inputs[sock])
        L.new(f, n.inputs["Factor"])
        return n.outputs["Result"]

    pt_ = geo.outputs["Pointiness"]
    mottle = ramp(noise(38, 4), 0.35, 0.68)
    rub = mul(ramp(pt_, 0.535, 0.62), ramp(noise(160, 3), 0.38, 0.62))
    chip = mul(mul(ramp(pt_, 0.545, 0.62), ramp(noise(120, 5, 0.7), 0.52, 0.57)), chips)
    dirt = mul(ramp(pt_, 0.44, 0.495, invert=True), 0.6)
    light = tuple(min(1.0, c * 1.9 + 0.012) for c in base)
    col = mixc(tuple(c * 0.95 for c in base), tuple(c * 1.05 for c in base), mottle)
    col = mixc(col, light, mul(rub, 0.55))
    col = mixc(col, (0.030, 0.026, 0.019), dirt)
    col = mixc(col, (0.36, 0.35, 0.33), chip)
    rgh = mixf(rough, rough - 0.12, rub)
    rgh = mixf(rgh, 0.68, dirt)
    rgh = mixf(rgh, 0.30, chip)
    met = mixf(0.0, 0.95, chip)
    if soot:
        sep = N.new("ShaderNodeSeparateXYZ")
        L.new(tc.outputs["Object"], sep.inputs["Vector"])
        warp = N.new("ShaderNodeMath")
        warp.operation = "MULTIPLY_ADD"
        L.new(noise(55, 4), warp.inputs[0])
        warp.inputs[1].default_value = (soot[1] - soot[0]) * 0.9
        L.new(sep.outputs["X"], warp.inputs[2])
        off = (soot[1] - soot[0]) * 0.45
        s = ramp(warp.outputs[0], soot[0] + off, soot[1] + off)
        blue = ramp(warp.outputs[0], soot[0] + off * 0.2, soot[0] + off * 1.4)
        col = mixc(col, tuple(c * 0.55 for c in base), mul(blue, 0.7))
        col = mixc(col, (0.010, 0.0095, 0.009), mul(s, 0.93))
        rgh = mixf(rgh, 0.80, s)
        met = mixf(met, 0.0, s)
    L.new(col, b.inputs["Base Color"])
    L.new(rgh, b.inputs["Roughness"])
    L.new(met, b.inputs["Metallic"])
    bp = N.new("ShaderNodeBump")
    bp.inputs["Strength"].default_value = bump
    bp.inputs["Distance"].default_value = 0.0003
    L.new(noise(900, 2), bp.inputs["Height"])
    L.new(bp.outputs["Normal"], b.inputs["Normal"])
    return m


# Munsell 7.5Y 3/1 (NDS Z 8201 no. 2314, the specification's paint), a little lifted for the game's night maps.
OD = (0.094, 0.083, 0.064)
mat = hs.material
M_OD = painted("od_enamel", OD)
M_SHIELD = painted("od_burnt", OD, soot=(X(128), X(48)), chips=1.4)
M_LEVER = painted("od_lever", tuple(c * 0.92 for c in OD), rough=0.40, chips=1.9)
M_NUT = painted("od_nut", tuple(c * 0.90 for c in OD), rough=0.40, chips=2.2)
M_CAST = painted("od_cast", OD, rough=0.46, bump=0.28)
M_SCREW = mat("screw_black", (0.030, 0.029, 0.027), 0.34, 0.9, wear=(0.42, 0.41, 0.39), wear_rough=0.2)
M_DARK = mat("inside_dark", (0.007, 0.0065, 0.006), 0.8, 0.0)
M_STEEL = mat("burnt_steel", (0.075, 0.062, 0.052), 0.42, 0.9, wear=(0.36, 0.33, 0.30), wear_rough=0.28,
              bump_scale=900, bump_strength=0.1)
M_MATCH = mat("match_red", (0.20, 0.035, 0.022), 0.6, 0.0)
M_HOSE = mat("hose_rubber", (0.020, 0.020, 0.021), 0.62, 0.0, wear=(0.075, 0.072, 0.068), wear_rough=0.5,
             bump_scale=1500, bump_strength=0.18)
M_FERRULE = mat("ferrule", (0.30, 0.30, 0.295), 0.36, 0.95, wear=(0.55, 0.55, 0.54), wear_rough=0.22, brushed=0.06)


def plate_material():
    m = bpy.data.materials.new("nameplate")
    nt = m.node_tree
    img = nt.nodes.new("ShaderNodeTexImage")
    img.image = bpy.data.images.load(os.path.join(HERE, "nameplate.png"))
    uvn = nt.nodes.new("ShaderNodeUVMap")
    uvn.uv_map = "plate"
    nt.links.new(uvn.outputs["UV"], img.inputs["Vector"])
    b = nt.nodes["Principled BSDF"]
    nt.links.new(img.outputs["Color"], b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = 0.38
    b.inputs["Metallic"].default_value = 0.35
    return m


M_PLATE = plate_material()
MATERIALS = [M_OD, M_SHIELD, M_LEVER, M_NUT, M_CAST, M_SCREW, M_DARK, M_STEEL, M_MATCH, M_HOSE, M_FERRULE, M_PLATE]


# ---------------------------------------------------------------- shapes
def hi():
    return hs.D["name"] == "high"


def revolve(name, loop, axis="x", at=(0.0, 0.0), verts=48, closed=True):
    """Solid of revolution about X (or Z through (x, y) = at). `loop`: closed (along, radius) profile."""
    n = hs.nverts(verts)
    bm = bmesh.new()
    rings = []
    for a, r in loop:
        ring = []
        for i in range(n):
            t = 2 * PI * i / n
            c, s = r * math.cos(t), r * math.sin(t)
            ring.append(bm.verts.new((a, c, s) if axis == "x" else (at[0] + c, at[1] + s, a)))
        rings.append(ring)
    pairs = list(zip(rings, rings[1:] + rings[:1])) if closed else list(zip(rings[:-1], rings[1:]))
    for a, b in pairs:
        for i in range(n):
            j = (i + 1) % n
            bm.faces.new((a[i], a[j], b[j], b[i]))
    if not closed:
        bm.faces.new(list(reversed(rings[0])))
        bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return hs.mesh_object(name, bm)


def hexnut(name, px0, px1, r, material, chamfer=0.16, back=True):
    """A nut about the bore, corners at the top and bottom (as the photo's seams put them)."""
    x1, x0 = X(px0), X(px1)
    pts = [(r * math.cos(PI / 2 + k * PI / 3), r * math.sin(PI / 2 + k * PI / 3)) for k in range(6)]
    ob = hs.section(name, pts, x0, x1)
    c = r * chamfer
    prof = [(x0 - 1e-4, r - c if back else r + 1e-3), (x0 + c * 0.62, r + 2e-4), (x1 - c * 0.62, r + 2e-4), (x1 + 1e-4, r - c)]
    hs.cut(ob, revolve(name + "_c", prof, verts=48, closed=False), "INTERSECT")
    return finish(ob, material, bevel=0.0005)


def screw_y(name, px, row, h, r=0.0040, host=None, depth=0.0016, turn=0.5):
    """A cross-head screw let into a left- and right-hand face `h` mm out (both sides of the gun)."""
    if not hi():
        return
    x, z = uv(px, row, h)
    for s in (1, -1):
        y = s * mm(h)
        if host is not None:
            hs.cut(host, hs.cyl_y(name + f"_hole{s}", r * 1.28, depth * 2, (x, y, z), verts=28))
        head = hs.cyl_y(name + f"_head{s}", r, 0.004, (x, y - s * (depth + 0.0014), z), verts=28)
        for k in (0, 1):
            slot = hs.box(name + f"_slot{s}{k}", (r * 1.35, 0.0022, r * 0.26), (0, 0, 0))
            slot.location = (x, y - s * (depth - 0.0006), z)
            slot.rotation_euler = (0, turn + k * PI / 2, 0)
            hs.cut(head, slot)
        finish(head, M_SCREW, bevel=0.0003)


def rake_loft(name, stations, power=6.0, n=None):
    """Loft of horizontal rounded sections: (z, x front, x rear, half width)."""
    return hs.loft(name, [(((xf + xr) / 2, 0.0, z), (1, 0, 0), (0, 1, 0), (xf - xr) / 2, hw)
                          for z, xf, xr, hw in stations], n=n or hs.nverts(48), power=power)


def lerp_edge(pts, row):
    """x (px) of a polyline (px, row) at `row`, extended past its ends."""
    pts = sorted(pts, key=lambda p: p[1])
    for a, b in zip(pts, pts[1:]):
        if row <= b[1]:
            t = (row - a[1]) / max(1e-6, b[1] - a[1])
            return a[0] + (b[0] - a[0]) * t
    a, b = pts[-2], pts[-1]
    return b[0] + (b[0] - a[0]) * (row - b[1]) / max(1e-6, b[1] - a[1])


# ---------------------------------------------------------------- the shield and the igniter's front
R_TIP, R_CONE, R_BODY, R_COLLAR = 0.0214, 0.0322, 0.0336, 0.0355
ST = FEAT["shield_steps"]


def shield():
    a = [X(v) for v in (ST["tip"], ST["cone_end"], ST["bead"][1], ST["groove"][1])]
    body0, body1 = X(ST["body"][0]), X(ST["body"][1])
    col0, col1 = X(ST["collar"][0]), X(ST["collar"][1])
    rim0, rim1 = X(ST["rim"][0]), X(ST["rim"][1])
    w = 0.0022
    outer = [(a[0], R_TIP), (a[1] + 0.0004, R_CONE), (a[1] - 0.0004, R_CONE + 0.0012), (a[2] + 0.0004, R_CONE + 0.0012),
             (a[2], R_CONE - 0.0012), (a[3], R_CONE - 0.0012), (body0 - 0.0006, R_BODY), (body1 + 0.004, R_BODY),
             (body1, R_BODY - 0.0010), (col0, R_BODY - 0.0008), (col0 - 0.0016, R_COLLAR - 0.0004),
             (col0 - 0.0026, R_COLLAR), (col1 + 0.0004, R_COLLAR), (col1, R_COLLAR - 0.0009), (rim0 - 0.0003, R_COLLAR - 0.0009),
             (rim0 - 0.0007, R_COLLAR + 0.0006), (rim1 + 0.0008, R_COLLAR + 0.0006), (rim1, R_COLLAR - 0.0006)]
    inner = [(rim1, 0.012), (X(150), 0.012), (X(150), R_BODY - w * 1.6), (a[3], R_CONE - w * 1.6), (a[1], R_CONE - w * 1.4),
             (a[0] - 0.0004, R_TIP - w), (a[0], R_TIP - w * 0.6)]
    ob = revolve("shield", outer + inner, verts=72)
    hx = X(FEAT["shield_holes"]["x"])
    if hi():
        slope = math.atan2(R_CONE - R_TIP, a[0] - a[1])
        for k in range(8):
            t = math.radians(2 + 45 * k)
            # Holes at -34 degrees from the camera's centre line in the photo; the ring starts there.
            d = V((math.sin(slope), math.cos(t - math.radians(34)) * math.cos(slope),
                   math.sin(t - math.radians(34)) * math.cos(slope)))
            p = V((hx, math.cos(t - math.radians(34)) * 0.0308, math.sin(t - math.radians(34)) * 0.0308))
            hs.cut(ob, hs.cyl_between(f"vent{k}", p - d * 0.006, p + d * 0.006, 0.0029, verts=24))
            plug = hs.cyl_between(f"ventplug{k}", p - d * 0.0032, p - d * 0.0024, 0.0033, verts=16)
            finish(plug, M_DARK, bevel=0)
        # The bayonet slot in the collar, with its pin: row 211 on a 35.5 mm radius is nearly its bottom.
        sx0, sx1 = X(223), X(200)
        ys, zs = 0.0040, -R_COLLAR
        hs.cut(ob, hs.box("slot", (sx1 - sx0, 0.0044, 0.012), ((sx0 + sx1) / 2, ys, zs)))
        finish(hs.box("slot_dark", (sx1 - sx0, 0.0060, 0.001), ((sx0 + sx1) / 2, ys, zs + 0.0050)), M_DARK, bevel=0)
        finish(hs.cyl_z("pin", 0.0021, 0.006, (sx1 - 0.0024, ys, zs + 0.0032), verts=20), M_FERRULE, bevel=0.0004)
    finish(ob, M_SHIELD, bevel=0.0005, angle=25)


MATCH_X = X(82)


def igniter_face():
    """The ignition cylinder's face inside the shield: five match tubes round the fuel nozzle."""
    ob = hs.cyl_x("glow_face", 0.0236, X(150), MATCH_X, verts=40)
    for k in range(5):
        t = 2 * PI * k / 5 + PI / 2
        c = (0.0, 0.0155 * math.cos(t), 0.0155 * math.sin(t))
        if hi():
            hs.cut(ob, hs.cyl_x(f"match{k}", 0.0056, MATCH_X - 0.006, MATCH_X + 0.004, verts=24, y=c[1], z=c[2]))
            m = hs.cyl_x(f"tip{k}", 0.0036, MATCH_X - 0.007, MATCH_X - 0.0035, verts=20, y=c[1], z=c[2])
            finish(m, M_MATCH, bevel=0.0008)
    if hi():
        hs.cut(ob, hs.cyl_x("glow_bore", 0.0085, MATCH_X - 0.004, MATCH_X + 0.004, verts=32))
    finish(ob, M_STEEL, bevel=0.0008)


def nozzle():
    ob = hs.lathe_x("nozzle", [(MATCH_X - 0.01, 0.0078), (MATCH_X + 0.006, 0.0078), (MATCH_X + 0.016, 0.0058),
                               (MATCH_X + 0.018, 0.0058)], verts=28)
    if hi():
        hs.cut(ob, hs.cyl_x("nozzle_bore", 0.0036, MATCH_X + 0.006, MATCH_X + 0.03, verts=24))
        finish(hs.cyl_x("nozzle_dark", 0.0038, MATCH_X + 0.005, MATCH_X + 0.007, verts=16), M_DARK, bevel=0)
    finish(ob, M_STEEL, bevel=0.0006)


# ---------------------------------------------------------------- the igniter housing and its grip
H_HW = 17.0       # half width of the housing (mm)
HOUSE_R = 0.0168  # its round top about the bore
Z_HOUSE = -0.0470


def housing():
    hw = mm(H_HW)
    pts = []
    for k in range(0, 13):
        t = math.radians(180.0 * k / 12)
        pts.append((HOUSE_R * math.cos(t) * hw / HOUSE_R, HOUSE_R * math.sin(t)))
    pts += [(-hw, -0.020), (-hw, Z_HOUSE + 0.0055), (-hw + 0.0016, Z_HOUSE + 0.0016), (-hw + 0.0055, Z_HOUSE),
            (hw - 0.0055, Z_HOUSE), (hw - 0.0016, Z_HOUSE + 0.0016), (hw, Z_HOUSE + 0.0055), (hw, -0.020)]
    ob = hs.section("housing", pts, X(427.5), X(272))
    for i, (px, row) in enumerate(FEAT["front_screws"]["c"]):
        screw_y(f"hs{i}", px, row, H_HW, host=ob, turn=0.4 + i)
    f = FEAT["nameplate"]
    x0, x1 = X(f["x"][1]), X(f["x"][0])
    z0, z1 = Z(f["row"][1], H_HW), Z(f["row"][0], H_HW)
    finish(ob, M_OD, bevel=0.0026, segments=4, angle=40)
    plate = hs.box("plate", (x1 - x0, 0.0008, z1 - z0), ((x0 + x1) / 2, hw + 0.0001, (z0 + z1) / 2))
    me = plate.data
    layer = me.uv_layers.new(name="plate")
    for poly in me.polygons:
        for li in poly.loop_indices:
            co = me.vertices[me.loops[li].vertex_index].co
            layer.data[li].uv = ((x1 - co.x) / (x1 - x0), (co.z - z0) / (z1 - z0))
    finish(plate, M_PLATE, bevel=0.0)
    # The wire's boot on the rear face.
    finish(hs.cyl_x("boot", 0.0042, X(431.5), X(426), verts=16, z=-0.0185, y=0.004), M_DARK, bevel=0.0008)


def neck():
    ob = hs.cyl_x("neck_round", 0.0160, X(276), X(226), verts=48)
    finish(ob, M_OD, bevel=0.0008)
    rail = hs.section("neck_rail", [(-0.0148, -0.0120), (-0.0148, -0.0340), (-0.0110, -0.0385), (0.0110, -0.0385),
                                    (0.0148, -0.0340), (0.0148, -0.0120)], X(275), X(228))
    if hi():
        for s in (1, -1):
            hs.cut(rail, hs.cyl_y(f"rail_hole{s}", 0.0016, 0.004, (X(236.5), s * 0.0148, Z(203, 14.8)), verts=16))
    finish(rail, M_OD, bevel=0.0016)
    tab = hs.box("neck_tab", (X(245) - X(259), 0.012, 0.010), ((X(245) + X(259)) / 2, 0.004, -0.0405))
    finish(tab, M_LEVER, bevel=0.0009)
    # The lug that clamps the ignition cylinder's sleeve, with its screw.
    lx, lz = uv(*FEAT["lug_screw"]["c"], FEAT["lug_screw"]["h"])
    lug = hs.cyl_y("lug", 0.0066, 0.012, (lx, 0, lz), verts=28)
    foot = hs.box("lug_foot", (0.0132, 0.012, 0.012), (lx, 0, lz - 0.006))
    screw_y("lugs", *FEAT["lug_screw"]["c"], 6.0, r=0.0038, host=lug, turn=0.2)
    finish(lug, M_OD, bevel=0.0008)
    finish(foot, M_OD, bevel=0.0008)


G_HW = 11.5       # half width of both grips (mm)


def grip_stations(poly_front, poly_rear, rows, h, taper=()):
    out = []
    for i, r in enumerate(rows):
        hw = mm(h) * (taper[i] if i < len(taper) else 1.0)
        out.append((Z(r, h), X(lerp_edge(poly_front, r)), X(lerp_edge(poly_rear, r)), hw))
    return out


FG_FRONT = [(345, 221), (388, 330), (390, 335)]
FG_REAR = [(417, 214), (412, 221), (416, 236), (449, 328), (450, 333)]
RG_FRONT = [(811, 236), (858, 332), (860, 336)]
RG_REAR = [(866, 236), (922, 331), (923, 335)]


def chequer(name, poly, h, y0):
    """Long raised diamonds over a panel, both sides (HIGH only: the bake keeps them)."""
    from field2d import poly_sdf
    P = [uv(px, r, h) for px, r in poly]
    arr = np.array(P)
    x0, z0 = arr.min(0)
    x1, z1 = arr.max(0)
    dx, dz = 0.0043, 0.0112
    bm = bmesh.new()
    j = 0
    z = z0
    while z < z1:
        x = x0 + (dx / 2 if j % 2 else 0.0)
        while x < x1:
            d = poly_sdf(np.array([x]), np.array([z]), arr)[0]
            if d < -0.0014:
                for s in (1, -1):
                    c = bm.verts.new((x, s * (y0 + 0.0011), z))
                    ring = [bm.verts.new((x + a, s * (y0 - 0.0001), z + b)) for a, b in
                            ((dx / 2 * 0.94, 0), (0, dz / 2 * 0.94), (-dx / 2 * 0.94, 0), (0, -dz / 2 * 0.94))]
                    for i in range(4):
                        f = (c, ring[i], ring[(i + 1) % 4])
                        bm.faces.new(f if s < 0 else f[::-1])
            x += dx
        z += dz / 2
        j += 1
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    ob = hs.mesh_object(name, bm)
    finish(ob, M_LEVER, bevel=0, smooth=False)


def front_grip():
    rows = [212, 221, 236, 260, 285, 310, 326, 335, 339.5, 342]
    ob = rake_loft("front_grip", grip_stations(FG_FRONT, FG_REAR, rows, G_HW, taper=[1] * 6 + [0.99, 0.95, 0.84, 0.62]), power=6.5)
    panel = [uv(px, r, G_HW) for px, r in FEAT["chequer"]["poly"]]
    if hi():
        for s in (1, -1):
            hs.cut(ob, hs.prism(f"panel{s}", [(x, s * (mm(G_HW) - 0.0012), z) for x, z in panel], (0, s * 0.01, 0)))
    screw_y("fgs", *FEAT["front_grip_screw"]["c"], G_HW, r=0.0043, host=ob, turn=0.3)
    finish(ob, M_OD, bevel=0.0012)
    if hi():
        chequer("chequer", FEAT["chequer"]["poly"], G_HW, mm(G_HW) - 0.0012)


# ---------------------------------------------------------------- tube, nuts, valve body
def tube_and_nuts():
    finish(hs.cyl_x("fuel_tube", 0.01185, X(660), X(425), verts=40), M_OD, bevel=0)
    finish(revolve("sleeve", [(X(676), 0.0135), (X(676), 0.0155), (X(663), 0.0155), (X(661.5), 0.0147), (X(659), 0.0147),
                              (X(658), 0.0118), (X(664), 0.0100)], verts=40), M_NUT, bevel=0.0004)
    hexnut("thin_nut", 674.5, 690, 0.0232, M_NUT, 0.2)
    hexnut("front_nut", 690.5, 727, 0.0246, M_NUT)
    hexnut("rear_nut", 873, 907, 0.0246, M_NUT)


DRUM_X = X((FEAT["drum"]["x"][0] + FEAT["drum"]["x"][1]) / 2)
DRUM_R = 0.0290


def valve_body():
    tube = hs.cyl_x("valve_tube", 0.0210, X(875), X(725), verts=56)
    finish(tube, M_CAST, bevel=0.0008)
    zt, zb = -0.0150, -0.0525
    drum = revolve("drum", [(zt + 0.010, 0.006), (zt + 0.0065, 0.0205), (zt + 0.0025, DRUM_R - 0.0022), (zt, DRUM_R),
                            (zb + 0.004, DRUM_R), (zb, DRUM_R - 0.0008), (zb, 0.006)], axis="z", at=(DRUM_X, 0.0), verts=64)
    for i, (px, row) in enumerate(FEAT["drum_holes"]["c"]):
        x = X(px)
        dy = math.sqrt(max(0.0, (DRUM_R ** 2) - (x - DRUM_X) ** 2))
        z = Z(row, dy * 1000)
        if hi():
            for s in (1, -1):
                n = V((x - DRUM_X, s * dy, 0)).normalized()
                p = V((x, s * dy, z))
                hs.cut(drum, hs.cyl_between(f"drain{i}{s}", p - n * 0.005, p + n * 0.005, 0.0042, verts=24))
                finish(hs.cyl_between(f"draind{i}{s}", p - n * 0.0042, p - n * 0.0034, 0.0046, verts=16), M_DARK, bevel=0)
    finish(drum, M_CAST, bevel=0.0010)
    # The valve housing's flange, an ear each side of the drum: two screws up through each. In the photo the
    # screws sit at rows 204 and 216, squashed to ellipses: heads on a level face 31.6 mm under the bore,
    # 8.7 mm either side of centre.
    zf = -0.0316
    for nm, (ax, bx), (cx, dx), scr in (("front", (763, 800), (757, 800), (769, 0)), ("rear", (862, 889), (862, 893), (878, 0))):
        cap = hs.box(f"ear_cap_{nm}", (X(ax) - X(bx), 0.0330, 0.0140), ((X(ax) + X(bx)) / 2, 0, -0.0182))
        finish(cap, M_CAST, bevel=0.0032, segments=3)
        low = hs.box(f"ear_low_{nm}", (X(cx) - X(dx), 0.0348, 0.0066), ((X(cx) + X(dx)) / 2, 0, zf + 0.0033))
        if hi():
            for i, y in enumerate((0.0087, -0.0087)):
                x = X(scr[0] + (3 if i == 0 else -3))
                hs.cut(low, hs.cyl_z(f"earhole{nm}{i}", 0.0046, 0.0032, (x, y, zf), verts=28))
                head = hs.cyl_z(f"earhead{nm}{i}", 0.0036, 0.0040, (x, y, zf + 0.0036), verts=28)
                for k in (0, 1):
                    slot = hs.box(f"earslot{nm}{i}{k}", (0.0049, 0.00095, 0.0022), (0, 0, 0))
                    slot.location = (x, y, zf + 0.0012)
                    slot.rotation_euler = (0, 0, 0.4 + i + k * PI / 2)
                    hs.cut(head, slot)
                finish(head, M_SCREW, bevel=0.0003)
        finish(low, M_CAST, bevel=0.0018, segments=3)
    # The casting's swell under the tube, ahead of the drum.
    web = hs.side_profile("cast_web", [(X(735), -0.017), (X(758), -0.0245), (X(800), -0.0245), (X(800), -0.012),
                                       (X(735), -0.012)], 0.016)
    finish(web, M_CAST, bevel=0.0030, segments=3)
    # The skirt that carries the grip.
    ZG = Z(238, G_HW)
    sk = hs.loft("skirt", [((DRUM_X, 0, zb + 0.003), (1, 0, 0), (0, 1, 0), DRUM_R - 0.0038, DRUM_R - 0.0040),
                           ((DRUM_X, 0, zb - 0.0005), (1, 0, 0), (0, 1, 0), DRUM_R - 0.0040, DRUM_R - 0.0046),
                           (((X(809) + X(868)) / 2 + 0.001, 0, zb - 0.0050), (1, 0, 0), (0, 1, 0), 0.0250, 0.0205),
                           (((X(810) + X(867)) / 2, 0, zb - 0.0100), (1, 0, 0), (0, 1, 0), 0.0246, 0.0158),
                           (((X(811) + X(867)) / 2, 0, ZG), (1, 0, 0), (0, 1, 0), 0.0232, mm(G_HW) + 0.0002)], n=hs.nverts(48), power=2.6)
    finish(sk, M_CAST, bevel=0.0006)


def rear_grip():
    rows = [231, 240, 262, 285, 308, 324, 333, 338, 341]
    ob = rake_loft("rear_grip", grip_stations(RG_FRONT, RG_REAR, rows, G_HW, taper=[0.98] + [1] * 6 + [0.95, 0.80]), power=7.0)
    if hi():
        t0, t1 = FEAT["rear_grip_ribs"]["top"]
        b0, b1 = FEAT["rear_grip_ribs"]["bottom"]
        n = FEAT["rear_grip_ribs"]["count"]
        poly = [(t0[0] - 5, t0[1] - 3), (t1[0] - 3, t1[1] - 3), (b1[0] + 4, b1[1] + 3), (b0[0] - 4, b0[1] + 3)]
        for s in (1, -1):
            hs.cut(ob, hs.prism(f"ribs_panel{s}", [(X(px), s * (mm(G_HW) - 0.0014), Z(r, G_HW)) for px, r in poly], (0, s * 0.01, 0)))
        for i in range(n):
            k = i / (n - 1)
            a = uv(t0[0] + (t1[0] - 4 - t0[0]) * k, 244, G_HW)
            b = uv(b0[0] + (b1[0] - 2 - b0[0]) * k, 317, G_HW)
            for s in (1, -1):
                rib = hs.cyl_between(f"rib{i}{s}", (a[0], s * (mm(G_HW) - 0.0014), a[1]), (b[0], s * (mm(G_HW) - 0.0014), b[1]), 0.0019, verts=20)
                finish(rib, M_LEVER, bevel=0.0008)
                for p in (a, b):
                    bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=8, radius=0.0019, location=(p[0], s * (mm(G_HW) - 0.0014), p[1]))
                    finish(bpy.context.active_object, M_LEVER, bevel=0)
    for i, (px, row) in enumerate(FEAT["rear_grip_screws"]["c"]):
        screw_y(f"rgs{i}", px, row, G_HW, r=0.0040, host=ob, turn=0.5 + i)
    finish(ob, M_OD, bevel=0.0012)
    # The grip safety: a plate behind the grip with a curled thumb rest at the top.
    pl = [(868, 226), (884, 229), (893, 231), (897, 246), (901, 268), (909, 304), (896, 304), (866, 244)]
    finish(hs.side_profile("safety", [uv(px, r, 4) for px, r in pl], 0.0090), M_LEVER, bevel=0.0009)
    curl = [uv(px, r, 0) for px, r in chaikin([(904, 224), (897, 226), (891, 233), (890.5, 242), (894, 251), (897, 258),
                                               (900, 257), (896, 247), (894.5, 239), (897, 232), (904, 229)], 2 if hi() else 1)]
    finish(hs.side_profile("safety_curl", curl, 0.0165), M_LEVER, bevel=0.0006)


# ---------------------------------------------------------------- the levers
VALVE_HINGE = uv(796, 229, 0)
IGNITER_HINGE = uv(338, 223, 0)


def lever(name, edge, web, half=0.0078):
    fr, bk = edge["front"], edge["back"]
    pts = [uv(px, r, 0) for px, r in chaikin(fr, 2 if hi() else 1, closed=False)] + [uv(px, r, 0) for px, r in bk]
    finish(hs.side_profile(name, pts, half * 2), M_LEVER, bevel=0.0011, segments=3)
    for s in (1, -1):
        finish(hs.side_profile(f"{name}_web{s}", [uv(px, r + 6, 0) for px, r in web], 0.0022, y=s * (half - 0.0024)), M_LEVER,
               bevel=0.0005)


def valve_lever():
    lever("valve_lever", FEAT["rear_lever_edge"], [(799, 232), (806, 240), (849, 315), (824, 318)])


def igniter_lever():
    lever("igniter_lever", FEAT["front_lever_edge"], [(343, 226), (349, 230), (374, 306), (346, 309)])


# ---------------------------------------------------------------- the hose
HOSE = [(-0.0600, 0.0, 0.0), (-0.0980, 0.0, -0.0015), (-0.1450, -0.010, -0.0160), (-0.2000, -0.030, -0.0560),
        (-0.2450, -0.055, -0.1200), (-0.2750, -0.075, -0.2050), (-0.2850, -0.085, -0.3100), (-0.2800, -0.090, -0.4300)]
OVERLAY = False


def hose():
    hexnut("tail_nut", 905, 921.5, 0.0198, M_NUT, 0.16)
    hexnut("tail_end", 921.5, 932, 0.0168, M_NUT, 0.2)
    if OVERLAY:
        return
    finish(revolve("ferrule", [(X(931), 0.0120), (X(931), 0.0150), (X(935), 0.0158), (X(940), 0.0150), (X(943), 0.0158),
                               (X(948), 0.0150), (X(951), 0.0158), (X(966), 0.0152), (X(967.5), 0.0132), (X(966), 0.0110)],
                   verts=40), M_FERRULE, bevel=0.0004)
    # Catmull-Rom through the points; the rings carry a woven wrap in the bump and three painted bands.
    P = [V(p) for p in HOSE]
    P = [P[0] * 2 - P[1]] + P + [P[-1] * 2 - P[-2]]
    path = []
    sub = 14 if hi() else 3
    for i in range(1, len(P) - 2):
        for k in range(sub):
            t = k / sub
            a, b, c, d = P[i - 1], P[i], P[i + 1], P[i + 2]
            path.append(0.5 * ((2 * b) + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    path.append(P[-2])
    bm = bmesh.new()
    n = hs.nverts(24)
    rings = []
    up = V((0, 1, 0))
    for i, p in enumerate(path):
        t = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized()
        u = (up - t * up.dot(t)).normalized()
        w = t.cross(u)
        rings.append([bm.verts.new(p + (u * math.cos(2 * PI * k / n) + w * math.sin(2 * PI * k / n)) * 0.0126) for k in range(n)])
    for a, b in zip(rings[:-1], rings[1:]):
        for i in range(n):
            j = (i + 1) % n
            bm.faces.new((a[i], b[i], b[j], a[j]))
    bm.faces.new(rings[0])
    bm.faces.new(list(reversed(rings[-1])))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    finish(hs.mesh_object("hose", bm), M_HOSE, bevel=0)


# ---------------------------------------------------------------- assembly
PARTS = {
    "body": [shield, nozzle, housing, neck, front_grip, tube_and_nuts, valve_body, rear_grip],
    "valve_lever": [valve_lever],
    "igniter_lever": [igniter_lever],
    "magazine": [hose],
    "glow": [igniter_face],
}
PART_IDS = {p: i for i, p in enumerate(PARTS)}
EXPLODE = {"body": 0.0, "valve_lever": 0.3, "igniter_lever": 0.45, "magazine": -0.4, "glow": 0.6}


def build(detail, name, only=None):
    obs = []
    for pname, fns in PARTS.items():
        if only and pname not in only:
            continue
        hs.set_detail(detail)
        for fn in fns:
            fn()
        ob = hs.join_parts(pname)
        attr = ob.data.attributes.new("part_id", "INT", "FACE")
        attr.data.foreach_set("value", [PART_IDS[pname]] * len(ob.data.polygons))
        obs.append(ob)
        print(f"flamethrower {detail['name']} {pname}: {bakeutil.tri_count(ob)} tris", flush=True)
    bpy.ops.object.select_all(action="DESELECT")
    for ob in obs:
        ob.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]
    if len(obs) > 1:
        bpy.ops.object.join()
    ob = bpy.context.active_object
    ob.name = name
    if detail is hs.LOW:
        bpy.ops.mesh.customdata_custom_splitnormals_clear()
        ob.data.shade_smooth()
        ob.data.set_sharp_from_angle(angle=math.radians(38))
        wn = ob.modifiers.new("wn", "WEIGHTED_NORMAL")
        wn.keep_sharp = True
        bpy.ops.object.convert(target="MESH")
    print(f"flamethrower {detail['name']}: {bakeutil.tri_count(ob)} tris", flush=True)
    return ob


def explode(ob, sign):
    me = ob.data
    layer = me.attributes["part_id"].data
    shift = {i: EXPLODE[p] for p, i in PART_IDS.items()}
    done = [None] * len(me.vertices)
    for poly in me.polygons:
        s = shift[layer[poly.index].value]
        for vi in poly.vertices:
            done[vi] = s
    for v, s in zip(me.vertices, done):
        if s:
            v.co.y += sign * s
    me.update()


def split_parts(low):
    objs = []
    for pname, pid in PART_IDS.items():
        ob = low.copy()
        ob.data = low.data.copy()
        ob.name = ob.data.name = pname
        scene.collection.objects.link(ob)
        bm = bmesh.new()
        bm.from_mesh(ob.data)
        layer = bm.faces.layers.int.get("part_id")
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if f[layer] != pid], context="FACES")
        bm.to_mesh(ob.data)
        bm.free()
        ob.data.attributes.remove(ob.data.attributes["part_id"])
        objs.append(ob)
    bpy.data.objects.remove(low)
    return objs


def print_data():
    v3 = lambda x, z: f"({x:.4f}, {z:.4f}, 0)"  # noqa: E731
    print(f"muzzle x {X(ST['tip']):.4f}; nozzle x {MATCH_X + 0.018:.4f}; tail x {X(932):.4f}; "
          f"length {X(ST['tip']) - X(932):.4f}")
    print(f"valve hinge {v3(*VALVE_HINGE)}; igniter hinge {v3(*IGNITER_HINGE)}")
    for nm, fr, bk, rows in (("front", FG_FRONT, FG_REAR, (226, 260, 300, 339)), ("rear", RG_FRONT, RG_REAR, (240, 270, 305, 339))):
        for r in rows:
            xf, xr = X(lerp_edge(fr, r)), X(lerp_edge(bk, r))
            print(f"{nm} grip z {Z(r, G_HW):.4f}: front x {xf:.4f}, rear x {xr:.4f}, mid {(xf + xr) / 2:.4f}")
    for nm in ("front_lever_edge", "rear_lever_edge"):
        print(nm, [tuple(round(c, 4) for c in uv(px, r)) for px, r in FEAT[nm]["front"]])


# ---------------------------------------------------------------- previews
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
    ramp.color_ramp.elements[0].position = 0.42
    ramp.color_ramp.elements[0].color = (0.010, 0.010, 0.011, 1)
    ramp.color_ramp.elements[1].position = 0.66
    ramp.color_ramp.elements[1].color = (0.10, 0.103, 0.11, 1)
    nt.links.new(ramp.outputs["Color"], bg.inputs["Color"])
    scene.world = world
    floor = hs.link(bpy.data.objects.new("floor", bpy.data.meshes.new("floor")))
    bm = bmesh.new()
    bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=4.0)
    bm.to_mesh(floor.data)
    bm.free()
    floor.location = (0, 0, -0.34)
    floor.data.materials.append(mat("floor", (0.014, 0.014, 0.015), 0.55, 0.0))

    def area(name, loc, energy, size, color=(1, 1, 1), aim=(0.3, 0, -0.04), sy=None):
        ld = bpy.data.lights.new(name, "AREA")
        ld.energy, ld.color = energy, color
        ld.shape = "RECTANGLE"
        ld.size = size
        ld.size_y = sy or size
        ob = hs.link(bpy.data.objects.new(name, ld))
        ob.location = loc
        ob.rotation_euler = (V(aim) - V(loc)).to_track_quat("-Z", "Y").to_euler()

    area("key_l", (0.4, 1.5, 1.0), 32, 1.8, sy=0.7)
    area("key_r", (0.0, -1.5, 1.0), 24, 1.8, sy=0.7)
    area("strip_top", (0.3, 0.0, 1.2), 18, 2.4, sy=0.2)
    area("rim", (1.8, -0.5, 0.5), 30, 0.9, (1.0, 0.82, 0.62))
    area("kick", (-1.4, 0.4, 0.2), 12, 1.0, (0.85, 0.92, 1.0))
    cam = hs.link(bpy.data.objects.new("cam", bpy.data.cameras.new("cam")))
    cam.data.clip_start = 0.01
    scene.camera = cam
    return cam


def shoot(cam, path, loc, target, lens=50, fov_deg=None):
    d = cam.data
    if fov_deg:
        d.sensor_fit = "VERTICAL"
        d.angle = math.radians(fov_deg)
    else:
        d.sensor_fit = "AUTO"
        d.lens = lens
    cam.location = loc
    cam.rotation_euler = (V(target) - V(loc)).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    print(f"flamethrower: rendered {path}", flush=True)


def render_previews(stem):
    cam = setup_render(args.samples, args.res)
    shots = {
        "left": ((0.27, 1.9, -0.05), (0.27, 0, -0.07), 60),
        "right": ((0.27, -1.9, -0.05), (0.27, 0, -0.07), 60),
        "beauty": ((1.05, 0.80, 0.34), (0.30, 0, -0.05), 45),
        "front": ((0.98, 0.20, 0.10), (0.60, 0.0, -0.005), 60),
        "housing": ((0.48, 0.52, -0.02), (0.43, 0.0, -0.05), 50),
        "valve": ((0.10, 0.55, 0.02), (0.03, 0.0, -0.065), 50),
        # Roughly the player's hip view.
        "fp": ((-0.48, 0.24, 0.20), (0.9, -0.02, 0.0), 0),
    }
    only = [s for s in args.only.split(",") if s]
    for key, (loc, target, lens) in shots.items():
        if only and key not in only:
            continue
        shoot(cam, f"{stem}_{key}.png", loc, target, lens=lens or 50, fov_deg=60 if key == "fp" else None)


def render_overlay(path):
    """The model seen as the photo saw the gun (34 degrees below square), at the photo's scale."""
    W, H = T["size"]
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 12
    scene.render.film_transparent = True
    scene.render.resolution_x, scene.render.resolution_y = W, H
    scene.view_settings.view_transform = "Standard"
    world = bpy.data.worlds.new("flat")
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.75, 0.75, 0.75, 1)
    scene.world = world
    sun = bpy.data.lights.new("sun", "SUN")
    sun.energy = 3.0
    so = hs.link(bpy.data.objects.new("sun", sun))
    so.rotation_euler = (math.radians(-55), math.radians(20), 0)
    cam = hs.link(bpy.data.objects.new("cam", bpy.data.cameras.new("cam")))
    scene.camera = cam
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = W / PX / 1000.0
    out = V((0, COS, -SIN))          # towards the camera
    up = V((0, SIN, COS))
    right = up.cross(out)            # image right = -X
    centre = V((X(W / 2), 0, 0)) + up * ((ROW0 - H / 2) / PX / 1000.0)
    cam.matrix_world = Matrix.Translation(centre + out * 2.0) @ Matrix((right, up, out)).transposed().to_4x4()
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)

    def load(fp):
        im = bpy.data.images.load(fp)
        w, h = im.size
        px = np.empty(w * h * 4, np.float32)
        im.pixels.foreach_get(px)
        return px.reshape(h, w, 4)[::-1]
    render = load(path)
    model = render[:, :, 3] > 0.5
    if args.photo and args.mask:
        photo_rgb = load(args.photo)[:, :, :3] * 255.0
        photo = load(args.mask)[:, :, 0] > 0.5
        out_im = photo_rgb.copy()
        out_im[photo & ~model] = out_im[photo & ~model] * 0.4 + np.array((255, 40, 40)) * 0.6
        out_im[model & ~photo] = out_im[model & ~photo] * 0.4 + np.array((40, 90, 255)) * 0.6
        edge = (model ^ np.roll(model, 1, 0)) | (model ^ np.roll(model, 1, 1))
        out_im[edge] = (255, 255, 60)
        lo, hi_ = 110, 375
        stack = np.concatenate([photo_rgb[lo:hi_], out_im[lo:hi_], render[lo:hi_, :, :3] * 255.0], 0)
        h = stack.shape[0]
        img = bpy.data.images.new("overlay", W, h, alpha=True)
        img.pixels.foreach_set(np.concatenate([stack / 255.0, np.ones((h, W, 1))], 2)[::-1].astype(np.float32).ravel())
        img.filepath_raw = path
        img.file_format = "PNG"
        img.save()
        both = (photo & model).sum()
        print(f"flamethrower: overlay {path}: photo-only {(photo & ~model).sum()}, model-only {(model & ~photo).sum()}, "
              f"IoU {both / (photo | model).sum():.4f}")


# ---------------------------------------------------------------- run
if args.fast:
    args.samples = min(args.samples, 20)
if args.print_data:
    print_data()
elif args.overlay:
    OVERLAY = True
    build(hs.HIGH, "flamethrower_high")
    render_overlay(args.overlay)
elif args.tri_report:
    build(hs.LOW, "flamethrower_low")
elif args.out:
    high = build(hs.HIGH, "flamethrower_high")
    low = build(hs.LOW, "flamethrower_low")
    bakeutil.unwrap(low, boost={M_OD.name: 1.15, M_SHIELD.name: 1.0, M_LEVER.name: 1.1, M_NUT.name: 1.25, M_CAST.name: 1.25,
                                M_PLATE.name: 2.2, M_HOSE.name: 0.6, M_STEEL.name: 0.8, M_DARK.name: 0.4}, angle_deg=40.0)
    tex_dir = os.path.join(os.path.dirname(os.path.abspath(args.out)), "textures")
    explode(high, 1)
    explode(low, 1)
    tex = bakeutil.bake_textures(high, low, MATERIALS, args.tex, tex_dir, "flamethrower", cage=0.0016, ray=0.006,
                                 ao_distance=0.03, grime=0.4, log=lambda *a: print(*a, flush=True))
    bpy.data.objects.remove(high)
    explode(low, -1)
    tex["emission"].scale(64, 64)
    tex["emission"].save()
    bakeutil.apply_baked_material(low, tex, "flamethrower", emission_strength=0.0)
    objs = split_parts(low)
    for ob in objs:
        print(f"flamethrower: part {ob.name}: {bakeutil.tri_count(ob)} tris")
    bpy.ops.object.select_all(action="DESELECT")
    for ob in objs:
        ob.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.export_scene.gltf(filepath=args.out, export_format="GLTF_SEPARATE", export_texture_dir="textures",
                              use_selection=True, export_apply=True, export_tangents=True, export_image_format="AUTO",
                              export_attributes=False)
    print(f"flamethrower: exported {args.out}")
    if args.preview:
        for ob in list(bpy.data.objects):
            bpy.data.objects.remove(ob)
        g = bpy.data.node_groups.get("glTF Material Output")
        if g:
            bpy.data.node_groups.remove(g)
        bpy.ops.import_scene.gltf(filepath=args.out)
        render_previews(args.preview.rsplit(".", 1)[0])
elif args.preview:
    build(hs.HIGH, "flamethrower_high")
    render_previews(args.preview.rsplit(".", 1)[0])
