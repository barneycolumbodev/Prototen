"""The bolter: a stockless boltgun with iron sights, traced from the owner's reference photo.

Owner (2026-12-05): "Here's an image of the bolter. I need you to trace this like you did the other
guns, and then wire it in as a new 3D model. And yeah, I want iron sights. I don't want the scope ...
we're instead going to use this design for the model ... a full-size bolter that is held with 2
hands and not 1 hand ... Even though the proportions kind of look like a pistol, do what you need to
do to make it convincingly a bolter wielded by our operative." The photo is a boltgun replica built
round a human hand; its design is Games Workshop's (CLAUDE.md §13, CREDITS.md) and the photo stays
out of the repository. trace.py reads it into outline.json (millimetres); this script builds from
outline.json only.

What it is, rear to front, as the photo shows it (the photo is the LEFT side, the side the player
sees; every detail below is on both sides unless it says otherwise):
  the knurled cap on the rear face; the grey frame: the rear block with its L-shaped panel seams and
  the big round boss, the lower receiver with the second boss and the four-bar grille, the magazine
  well with the oblong catch and its lever, the flared lip; the raised black upper plate (square at
  the back with two screws, an arch round the second boss) with the long dark window (on the right,
  the same opening is the ejection port with the bolt carrier in it); the black front block with the
  gilt winged skull and two screws; under it the handguard with six slots that run out through its
  bottom edge (the support hand's grip); the strip along the top at the back and the front, the
  front one rising into the sight fin; out of the front face the barrel (a cross-hole through it),
  the short tube over it and the rod under it; the heavy raked grip with two finger ridges, its
  flared heel and the knurled screw in its base; the trigger guard bar and the trigger; the curved
  magazine with two long flutes and the base plate with its feet.
Added for the owner's iron sights (not on the replica): a rear sight tower on the rear strip, its
U-notch level with the tip of the front fin (the front sight). Sight line 114 mm over the bore,
sight radius 0.44 m.

Scale: 0.53 mm per photo pixel (a finger in each groove of the grip): 0.64 m long, the receiver
178 mm deep, the barrel 58 mm across, a 19 mm (.75) bore. Thickness (not in a side photo): frame
58 mm, upper plate 64, front block and handguard 66, magazine 42, grip 34 (38 at the heel).

Finish study: the two circular bosses sit proud of the casting. The large
knurled plug has a recessed face. A milled rim protects the dark window
under the black upper. Keep the cast texture and scoring off that glass.

Moving parts (separate nodes, see src/player/viewmodel_rig.gd):
  slide           the bolt carrier in the right-hand port (runs back on each shot)
  charging_handle the cocking knob in its slot under the port, right side (back on the empty reload)
  magazine        the magazine, its base plate and the round on top (drops on reload)
  (no stock)

Axes: +X = muzzle, +Z = up, -Y = the gun's RIGHT side. Origin = the bore axis above the front of the
grip (photo column 300). Units: metres (the outline in millimetres).

Run:
  tools/blender.sh raw_assets/weapons/bolter/build.py --out assets/weapons/bolter/bolter.gltf --tex 4096 \
      --round-out assets/weapons/bolter/bolt_round.gltf --preview docs/previews/bolter.png
  Fast look at the procedural HIGH model (no bake): --preview /tmp/bolter.png [--only side,fp] [--fast]
  Outline over the photo: --overlay /tmp/bolter_overlay.png --photo <trace.py --overlay-photo png> [--masks-only]
  (docs/previews/bolter_overlay.png is the --masks-only one: the photo stays out of the repository)
  Grip and support-hand frames for the arms, sight line: --print-data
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
import sdf  # noqa: E402
from field2d import poly_sdf, rinter, ss  # noqa: E402

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
ap = argparse.ArgumentParser()
ap.add_argument("--out", default="", help=".gltf path; enables bake + export")
ap.add_argument("--round-out", default="", help=".gltf path for the bolt round (flight and the magazine's top round)")
ap.add_argument("--tex", type=int, default=4096)
ap.add_argument("--maps", default="/tmp/bolter_maps", help="scratch maps for finish.py")
ap.add_argument("--preview", default="", help="preview stem; renders <stem>_<shot>.png")
ap.add_argument("--samples", type=int, default=96)
ap.add_argument("--res", default="1600x900")
ap.add_argument("--only", default="", help="comma list of preview shots to render")
ap.add_argument("--fast", action="store_true", help="coarse sculpts and few samples (look only)")
ap.add_argument("--overlay", default="", help="render the right view in the trace's overlay frame to this png")
ap.add_argument("--photo", default="", help="the levelled photo in the overlay frame (trace.py --overlay-photo)")
ap.add_argument("--masks-only", action="store_true",
                help="overlay as silhouettes only (grey = both, red = photo only, blue = model only), no photo pixels")
ap.add_argument("--print-data", action="store_true", help="print the numbers the game and the arms need")
ap.add_argument("--tri-report", action="store_true")
args = ap.parse_args(argv)

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
V = Vector
mat = hs.material
PI = math.pi
F32 = np.float32

# ---------------------------------------------------------------- materials (read off the photo)
# Upper plate, front block, handguard, strips: black steel, satin, dry-brushed silver on every edge
# and scratched all over.
M_UPPER = mat("black_steel", (0.020, 0.021, 0.024), 0.36, 0.9, wear=(0.58, 0.59, 0.61), wear_rough=0.2,
              brushed=0.07, bump_scale=1500, bump_strength=0.03)
# The frame, the magazine and the bosses: blue-grey gunmetal, a little lighter and rougher.
M_FRAME = mat("gunmetal", (0.062, 0.070, 0.088), 0.46, 0.8, wear=(0.46, 0.47, 0.50), wear_rough=0.24,
              brushed=0.03, bump_scale=1100, bump_strength=0.04)
M_STEEL = mat("dark_steel", (0.045, 0.047, 0.052), 0.34, 0.95, wear=(0.50, 0.50, 0.52), wear_rough=0.2,
              brushed=0.03, bump_scale=1300, bump_strength=0.02)
M_BRIGHT = mat("bright_steel", (0.34, 0.345, 0.35), 0.3, 1.0, wear=(0.62, 0.62, 0.64), wear_rough=0.16, brushed=0.05)
M_BARREL = mat("barrel_steel", (0.075, 0.08, 0.09), 0.3, 1.0, wear=(0.55, 0.56, 0.58), wear_rough=0.18,
               brushed=0.05)
M_GRIP = mat("grip_polymer", (0.022, 0.023, 0.025), 0.62, 0.0, wear=(0.12, 0.125, 0.13), wear_rough=0.45,
             bump_scale=1700, bump_strength=0.12)
M_GILT = mat("gilt", (0.80, 0.62, 0.34), 0.36, 1.0, wear=(0.95, 0.82, 0.56), wear_rough=0.22,
             bump_scale=2400, bump_strength=0.08)
M_GLASS = mat("window_black", (0.004, 0.004, 0.005), 0.08, 0.0, coat=0.6)
M_BORE = mat("bore_dark", (0.006, 0.006, 0.007), 0.6, 0.6)
M_STENCIL = mat("stencil", (0.70, 0.67, 0.56), 0.6, 0.0)
M_BRASS = mat("case_brass", (0.72, 0.52, 0.24), 0.26, 1.0, wear=(0.9, 0.75, 0.45), wear_rough=0.15)
M_TIP = mat("bolt_tip", (0.62, 0.66, 0.70), 0.12, 1.0)
M_DOT = mat("sight_dot", (0.9, 0.85, 0.6), 0.4, 0.0, emission=((1.0, 0.86, 0.5), 0.6))


def add_scratches(m, color, amount, rough, seed):
    """Fine scratches in every direction over the whole part (the replica is dry-brushed silver over
    black and grey): thin iso-lines of stretched noise in six orientations, thinned out by a patchy
    mask, mixed into the base colour and roughness. Baked into the maps with everything else."""
    nt = m.node_tree
    N, L = nt.nodes, nt.links
    bsdf = N["Principled BSDF"]
    tc = N.new("ShaderNodeTexCoord")
    rng = np.random.default_rng(seed)
    acc = None
    for k in range(6):
        mp = N.new("ShaderNodeMapping")
        mp.inputs["Rotation"].default_value = tuple(rng.uniform(0, PI, 3))
        mp.inputs["Scale"].default_value = (rng.uniform(25, 70), 2200.0, 2200.0)
        mp.inputs["Location"].default_value = tuple(rng.uniform(0, 50, 3))
        nz = N.new("ShaderNodeTexNoise")
        nz.inputs["Scale"].default_value = 1.0
        nz.inputs["Detail"].default_value = 0.0
        L.new(tc.outputs["Object"], mp.inputs["Vector"])
        L.new(mp.outputs["Vector"], nz.inputs["Vector"])
        band = N.new("ShaderNodeValToRGB")
        el = band.color_ramp.elements
        el[0].position, el[0].color = 0.485, (0, 0, 0, 1)
        el[1].position, el[1].color = 0.5, (1, 1, 1, 1)
        e2 = el.new(0.515)
        e2.color = (0, 0, 0, 1)
        L.new(nz.outputs["Fac"], band.inputs["Fac"])
        mask = N.new("ShaderNodeTexNoise")
        mask.inputs["Scale"].default_value = rng.uniform(18, 40)
        mask.inputs["Detail"].default_value = 2.0
        L.new(tc.outputs["Object"], mask.inputs["Vector"])
        mr = N.new("ShaderNodeMapRange")
        mr.inputs["From Min"].default_value = 0.5
        mr.inputs["From Max"].default_value = 0.62
        L.new(mask.outputs["Fac"], mr.inputs["Value"])
        mul = N.new("ShaderNodeMath")
        mul.operation = "MULTIPLY"
        L.new(band.outputs["Color"], mul.inputs[0])
        L.new(mr.outputs["Result"], mul.inputs[1])
        if acc is None:
            acc = mul.outputs[0]
        else:
            mx = N.new("ShaderNodeMath")
            mx.operation = "MAXIMUM"
            L.new(acc, mx.inputs[0])
            L.new(mul.outputs[0], mx.inputs[1])
            acc = mx.outputs[0]
    fac = N.new("ShaderNodeMath")
    fac.operation = "MULTIPLY"
    fac.use_clamp = True
    fac.inputs[1].default_value = amount
    L.new(acc, fac.inputs[0])
    for sock_name, mix_type in (("Base Color", "RGBA"), ("Roughness", "FLOAT")):
        sock = bsdf.inputs[sock_name]
        mix = N.new("ShaderNodeMix")
        mix.data_type = mix_type
        a_in, b_in = (mix.inputs[6], mix.inputs[7]) if mix_type == "RGBA" else (mix.inputs[2], mix.inputs[3])
        if sock.is_linked:
            L.new(sock.links[0].from_socket, a_in)
        else:
            a_in.default_value = sock.default_value
        b_in.default_value = (*color, 1) if mix_type == "RGBA" else rough
        L.new(fac.outputs[0], mix.inputs["Factor"])
        L.new(mix.outputs[0 if mix_type == "FLOAT" else 2], sock)
    return m


add_scratches(M_UPPER, (0.42, 0.43, 0.45), 0.6, 0.22, 1)
add_scratches(M_FRAME, (0.40, 0.41, 0.44), 0.6, 0.26, 2)
add_scratches(M_BARREL, (0.42, 0.43, 0.45), 0.4, 0.2, 3)
MATERIALS = [M_UPPER, M_FRAME, M_STEEL, M_BRIGHT, M_BARREL, M_GRIP, M_GILT, M_GLASS, M_BORE, M_STENCIL,
             M_BRASS, M_TIP, M_DOT]


# ---------------------------------------------------------------- the trace (millimetres)
def mm(v):
    return v / 1000.0


def P(x, z):
    return (mm(x), mm(z))


with open(os.path.join(HERE, "outline.json")) as _f:
    TRACE = json.load(_f)
PARTS_MM = TRACE["parts"]
HOLES_MM = TRACE.get("holes", {})
FEAT = TRACE["features"]
LATHE = TRACE["lathe"]


def O(name):
    """Traced outline `name` in metres."""
    return [P(x, z) for x, z in PARTS_MM[name]]


def bbox(name):
    a = np.asarray(PARTS_MM[name])
    return a[:, 0].min(), a[:, 0].max(), a[:, 1].min(), a[:, 1].max()


# Half widths (mm): what a side photo can't show.
HW_FRAME = 29.0
HW_PLATE = 32.0
HW_FRONT = 33.0
HW_LIP = 31.5
HW_MAG = 21.0
HW_BASE = 23.5
HW_RAIL = 19.0
HW_FIN = 4.5
HW_GUARD = 9.0
BORE_R = 9.6            # .75 calibre: 19.05 mm
FRONT_X = FEAT["front_x"]
SIGHT_TIP = FEAT["front_sight_tip"]          # [x, z] mm: the front sight (the fin's tip)
SIGHT_Z = max(z for _, z in PARTS_MM["front_rail"])   # the sight line: the fin's traced top, mm over the bore
REAR_SIGHT_X = (-41.0, -12.0)                 # the rear sight tower's foot on the rear strip
NOTCH_W = 6.0
NOTCH_D = 6.0                                  # the notch's depth under the ears' tops
BARREL_END = max(x for x, _ in LATHE["barrel"])
MUZZLE_X = mm(BARREL_END)
PART_IDS = {"body": 0, "slide": 1, "magazine": 2, "charging_handle": 3}
CURRENT = ["body"]
PART_OF = {}


def part(name):
    CURRENT[0] = name


def hi():
    return hs.D["text"]


def finish(ob, m, **kw):
    PART_OF[ob.name] = CURRENT[0]
    return hs.finish(ob, m, **kw)


def text(name, body, size, loc, rot, m=M_STENCIL, extrude=0.00008):
    ob = hs.text(name, body, size, loc, rot, m, extrude=extrude)
    if ob:
        PART_OF[ob.name] = CURRENT[0]
    return ob


def apply_loc(ob):
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    return ob


def chaikin(pts, n=1):
    p = np.asarray(pts, float)
    for _ in range(n):
        q = np.roll(p, -1, 0)
        p = np.stack([0.75 * p + 0.25 * q, 0.25 * p + 0.75 * q], 1).reshape(-1, 2)
    return [tuple(v) for v in p]


def profile(name, pts, half_width, y=0.0, smooth=0):
    xz = chaikin(pts, smooth) if smooth else pts
    return hs.side_profile(name, xz, 2 * mm(half_width), y=mm(y))


def stadium(x0, x1, z0, z1, round_back=True, round_front=False, n=10):
    """Outline (mm) of a box with a half-round rear and/or front end."""
    r = (z1 - z0) / 2
    zc = (z0 + z1) / 2
    pts = []
    if round_front:
        pts += [(x1 - r + r * math.cos(a), zc + r * math.sin(a)) for a in np.linspace(-PI / 2, PI / 2, n)]
    else:
        pts += [(x1, z0), (x1, z1)]
    if round_back:
        pts += [(x0 + r + r * math.cos(a), zc + r * math.sin(a)) for a in np.linspace(PI / 2, 1.5 * PI, n)]
    else:
        pts += [(x0, z1), (x0, z0)]
    return [P(x, z) for x, z in pts]


def screw(name, x, z, face_y, side, r=4.5, m=None):
    """A hex socket screw head standing proud of a side face (side -1 = right, +1 = left)."""
    ob = hs.cyl_y(name, mm(r), 0.0016, (mm(x), side * (mm(face_y) + 0.0006), mm(z)), verts=24)
    finish(ob, m or M_STEEL, bevel=0.0005)
    if hi():
        hs.cut(ob, hs.cyl_y(name + "_hex", mm(r * 0.5), 0.004, (mm(x), side * (mm(face_y) + 0.0016), mm(z)), verts=6))


def side_cut(target, name, outline_m, face_y, depth, side):
    """Cut `outline_m` (metres, x-z) `depth` mm into the side face at |y| = face_y."""
    y0 = side * (mm(face_y) - mm(depth))
    y1 = side * (mm(face_y) + 0.01)
    c = hs.side_profile(name, outline_m, abs(y1 - y0), y=(y0 + y1) / 2)
    hs.cut(target, c)


def side_plate(name, outline_m, face_y, proud, side, m, bevel=0.0005, sink=0.4):
    """A plate `proud` mm out of the side face at |y| = face_y (sunk `sink` mm into it)."""
    y0 = side * (mm(face_y) - mm(sink))
    y1 = side * (mm(face_y) + mm(proud))
    ob = hs.side_profile(name, outline_m, abs(y1 - y0), y=(y0 + y1) / 2)
    return finish(ob, m, bevel=bevel, segments=2, angle=40)


def groove_line(target, name, pts_mm, face_y, side, width=1.2, depth=0.9):
    """Cut a narrow groove along a polyline (mm) into a side face."""
    for i, (a, b) in enumerate(zip(pts_mm[:-1], pts_mm[1:])):
        ax, az = a
        bx, bz = b
        length = math.hypot(bx - ax, bz - az) + width
        ang = math.atan2(bz - az, bx - ax)
        g = hs.box(f"{name}{i}", (mm(length), 2 * mm(depth), mm(width)),
                   (mm((ax + bx) / 2), side * mm(face_y), mm((az + bz) / 2)), rot=(0, -ang, 0))
        hs.cut(target, g)


# ---------------------------------------------------------------- SDF helpers (the grip)
class FnPrim(sdf.Prim):
    def __init__(self, lo, hi_, f):
        self.lo, self.hi, self.f = np.asarray(lo, float), np.asarray(hi_, float), f

    def aabb(self):
        return self.lo, self.hi

    def __call__(self, x, y, z):
        return self.f(x, y, z)


def carve(f, band, depth):
    return np.maximum(f, np.minimum(-band, f + F32(depth)))


def seg_sdf(x, z, a, b, r):
    ax, az = a
    bx, bz = b
    ex, ez = F32(bx - ax), F32(bz - az)
    wx, wz = x - F32(ax), z - F32(az)
    h = np.clip((wx * ex + wz * ez) / F32(ex * ex + ez * ez + 1e-12), 0.0, 1.0)
    return np.sqrt((wx - ex * h) ** 2 + (wz - ez * h) ** 2) - F32(r)


def sculpt(name, lo, hi_, model, h, m):
    lo = tuple(v + h * k for v, k in zip(lo, (0.371, 0.413, 0.297)))
    grid = sdf.Grid(lo, hi_, h)
    print(f"bolter: sculpting {name} on {grid.shape} ({grid.size / 1e6:.1f} M cells)")
    F = model.evaluate(grid)
    me = sdf.to_mesh(name, F, grid)
    del F
    ob = hs.link(bpy.data.objects.new(name, me))
    me.materials.append(m)
    me.shade_smooth()
    PART_OF[ob.name] = CURRENT[0]
    hs.PARTS.append(ob)
    return ob


def decimated(ob, tris):
    dec = ob.modifiers.new("decimate", "DECIMATE")
    dec.ratio = min(1.0, tris / max(1, 2 * len(ob.data.polygons)))
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.convert(target="MESH")
    return ob


def sculpted(name, lo, hi_, model, m, h_high, low_tris):
    if hi():
        return sculpt(name + "_high", lo, hi_, model, 2.2 * h_high if args.fast else h_high, m)
    return decimated(sculpt(name + "_low", lo, hi_, model, 0.0015, m), low_tris)


# ---------------------------------------------------------------- the frame (grey)
def frame_outline():
    """The traced frame, with its top cut down where the upper plate covers it (no coincident tops)."""
    hidden_top = mm(24.0)
    x_back = mm(bbox("upper_plate")[0]) - 0.0005
    pts = []
    for x, z in O("frame"):
        if x > x_back and z > hidden_top:
            z = hidden_top
        if not pts or abs(pts[-1][0] - x) > 1e-5 or abs(pts[-1][1] - z) > 1e-5:
            pts.append((x, z))
    return pts


def build_frame():
    part("body")
    fr = profile("frame", frame_outline(), HW_FRAME)
    sm = FEAT["seams"]
    for side in (1, -1):
        # The rear block's L-shaped panel seams.
        groove_line(fr, f"rear_seam{side}_", sm["rear_panel"], HW_FRAME, side)
        groove_line(fr, f"rear_seam_top{side}_", sm["rear_panel_top"], HW_FRAME, side)
        # The grille's recess.
        g = FEAT["grille"]
        side_cut(fr, f"grille_pocket{side}", [P(g["x"][0], g["z"][0]), P(g["x"][1], g["z"][0]),
                                              P(g["x"][1], g["z"][1]), P(g["x"][0], g["z"][1])], HW_FRAME, 3.0, side)
    finish(fr, M_FRAME, bevel=0.0022, segments=3, angle=40)
    for side in (1, -1):
        # Four bars in the grille, and its dark floor.
        g = FEAT["grille"]
        x0, x1 = g["x"]
        z0, z1 = g["z"]
        span = x1 - x0 - 4.0
        n = g["ribs"]
        for i in range(n):
            cx = x0 + 2.0 + span * (i + 0.5) / n
            bar = [P(cx - 3.4, z0 + 2.2), P(cx + 3.4, z0 + 2.2), P(cx + 3.4, z1 - 2.2), P(cx - 3.4, z1 - 2.2)]
            side_plate(f"grille_bar{side}{i}", bar, HW_FRAME - 3.0, 2.6, side, M_FRAME, bevel=0.0007, sink=0.2)
        floor = [P(x0 + 0.5, z0 + 0.5), P(x1 - 0.5, z0 + 0.5), P(x1 - 0.5, z1 - 0.5), P(x0 + 0.5, z1 - 0.5)]
        side_plate(f"grille_floor{side}", floor, HW_FRAME - 3.0, 0.15, side, M_BORE, bevel=0, sink=0.1)
        # The two round bosses.
        for i, (x, z, r) in enumerate(FEAT["bosses"]):
            boss = hs.cyl_y(f"boss{side}{i}", mm(r), mm(6.0), (mm(x), side * mm(HW_FRAME + 1.6), mm(z)), verts=56)
            hs.cut(boss, hs.cyl_y("pin_seat", mm(r * .69), .0038,
                                  (mm(x), side * mm(HW_FRAME + 5.1), mm(z)), verts=48))
            finish(boss, M_FRAME, bevel=.00062, segments=3, angle=30)
            pin = hs.cyl_y("boss_pin", mm(r * .638), .0026,
                           (mm(x), side * mm(HW_FRAME + 2.7), mm(z)), verts=48)
            hs.cut(pin, hs.cyl_y("socket", mm(r * .31), .004,
                                 (mm(x), side * mm(HW_FRAME + 4.5), mm(z)), verts=6))
            finish(pin, M_STEEL, bevel=.00041)
        # The magazine catch: an oblong rim and the lever into it.
        mc = FEAT["mag_catch"]
        ox, oz, ix, iz = mc["outer"]["x"], mc["outer"]["z"], mc["inner"]["x"], mc["inner"]["z"]
        rim = side_plate(f"catch_rim{side}", stadium(ox[0], ox[1], oz[0], oz[1], False, True), HW_FRAME, 1.6, side,
                         M_FRAME, bevel=0.0005)
        side_cut(rim, f"catch_inner{side}", stadium(ix[0], ix[1], iz[0], iz[1], False, True), HW_FRAME + 1.6, 1.2, side)
        side_plate(f"catch_lever{side}", [P(x, z) for x, z in mc["lever"]], HW_FRAME, 2.4, side, M_STEEL, bevel=0.0005)
    # The magazine well's flared lip.
    lip = profile("well_lip", O("well_lip"), HW_LIP)
    finish(lip, M_FRAME, bevel=0.0018, segments=3, angle=40)
    # The knurled cap on the rear face (a disc along X).
    x0, x1, z0, z1 = bbox("rear_cap")
    r = (z1 - z0) / 2
    cap = hs.cyl_x("rear_cap", mm(r), mm(x0), mm(x1) + 0.002, verts=64, z=mm((z0 + z1) / 2))
    centre = mm((z0 + z1) / 2)
    hs.cut(cap, hs.cyl_x("plug_seat", mm(r - 4.), mm(x0 - 2), mm(x0 + 2.6), verts=64, z=centre))
    plug = hs.cyl_x("plug", mm(r - 4.9), mm(x0 + 1.2), mm(x0 + 3.8), verts=64, z=centre)
    for side in (-1, 1):
        hs.cut(plug, hs.cyl_x("key", .0031, mm(x0), mm(x0 + 5), y=side * mm(r - 12.), z=centre, verts=24))
    finish(plug, M_FRAME, bevel=.00055)
    if hi():
        for i in range(40):
            a = 2 * PI * i / 40
            k = hs.box(f"knurl{i}", (mm(x1 - x0) + 0.004, mm(1.6), mm(1.6)),
                       (mm((x0 + x1) / 2), mm(r) * math.cos(a), mm((z0 + z1) / 2) + mm(r) * math.sin(a)),
                       rot=(a + PI / 4, 0, 0))
            hs.cut(cap, k)
    finish(cap, M_STEEL, bevel=0.0008, segments=2, angle=30)
    # Markings on the right side of the frame (the left is the photo's, bare).
    if hi():
        text("mark_cal", "CAL .75   MASS-REACTIVE", 0.0042, (mm(-62), -mm(HW_FRAME) - 0.00006, mm(-74)), (PI / 2, 0, 0))
        text("mark_serial", "Mk.IV  0441-208-C", 0.0036, (mm(-120), -mm(HW_FRAME) - 0.00006, mm(-66)), (PI / 2, 0, 0))
        text("mark_load", "LOAD", 0.0046, (mm(120), -mm(HW_FRAME) - 0.00006, mm(-112)), (PI / 2, 0, 0))


# ---------------------------------------------------------------- the upper plate (black)
def window_outline():
    w = FEAT["window"]
    return stadium(w["x"][0], w["x"][1], w["z"][0], w["z"][1], True, False, 14)


def build_upper():
    part("body")
    plate = profile("upper_plate", O("upper_plate"), HW_PLATE)
    # Left: the dark window, recessed. Right: the same opening is the ejection port, cut deep, with
    # the cocking slot under it.
    side_cut(plate, "window_l", window_outline(), HW_PLATE, 3.2, 1)
    side_cut(plate, "port_r", window_outline(), HW_PLATE, 15.0, -1)
    slot = stadium(-58.0, 34.0, -22.5, -12.5, True, True, 10)
    side_cut(plate, "ch_slot", slot, HW_PLATE, 7.0, -1)
    finish(plate, M_UPPER, bevel=0.0020, segments=3, angle=40)
    # Back of the receiver in the shoulder view. The two return-spring
    # anchors sit below the iron sight, in a single removable steel plate.
    panel = [(-23, 43.9), (23, 43.9), (28, 48.9), (28, 58.5),
             (24, 62.5), (-24, 62.5), (-28, 58.5), (-28, 48.9)]
    seal = [(y * .001038, .0532 + (z - 53.2) * .00111) for y, z in panel]
    finish(hs.section("back_seal", seal, -.0684, -.0667), M_BORE, bevel=.00028)
    back = hs.section("back_plate", [P(y, z) for y, z in panel], -.0704, -.0679)
    for s in (-1, 1):
        y = s * .019
        hs.cut(back, hs.cyl_x("countersink", .00604, -.073, -.06932, verts=40, y=y, z=.0532))
        cap = hs.cyl_x("anchor", .00498, -.07072, -.0691, verts=40, y=y, z=.0532)
        hs.cut(cap, hs.cyl_x("driver", .00273, -.072, -.06956, verts=6, fixed=True, y=y, z=.0532))
        finish(cap, M_BRIGHT, bevel=.00041)
        finish(hs.cyl_x("driver_floor", .00265, -.06966, -.0694,
                        verts=6, fixed=True, y=y, z=.0532), M_BORE, bevel=0)
    for z in (.0491, .0532, .0573):
        hs.cut(back, hs.box("relief", (.0024, .0198, .0023), (-.07036, 0, z)))
        finish(hs.box("shadow", (.00056, .01926, .00174), (-.06902, 0, z)), M_BORE, bevel=0)
    finish(back, M_STEEL, bevel=.00047, angle=22)
    w = FEAT["window"]
    # The window's glass and the port's dark inside.
    side_plate("window_seal", window_outline(), HW_PLATE - 3.2, .6, 1, M_BORE, bevel=.0002, sink=.1)
    glass = stadium(w["x"][0] + 2., w["x"][1] - 2., w["z"][0] + 2., w["z"][1] - 2., True, False, 14)
    side_plate("window_glass", glass, HW_PLATE - 2.6, .85, 1, M_GLASS, bevel=.00039, sink=.2)
    finish(hs.box("port_inside", (mm(w["x"][1] - w["x"][0]), 0.002, mm(w["z"][1] - w["z"][0])),
                  (mm((w["x"][0] + w["x"][1]) / 2), -mm(HW_PLATE - 15.2), mm((w["z"][0] + w["z"][1]) / 2))),
           M_BORE, bevel=0)
    finish(hs.side_profile("ch_slot_inside", slot, 0.002, y=-mm(HW_PLATE - 7.2)), M_BORE, bevel=0)
    for side in (1, -1):
        for i, (x, z, r) in enumerate(FEAT["screws"][:2]):
            screw(f"plate_screw{side}{i}", x, z, HW_PLATE, side, r)
    # The strip along the top at the back, and the rear sight on it.
    rail = profile("rear_rail", O("rear_rail"), HW_RAIL)
    finish(rail, M_UPPER, bevel=0.0016, segments=2, angle=40)
    build_rear_sight()


def build_rear_sight():
    """Iron sights (owner): a tower on the rear strip, two ears and a U-notch. The ears' tops are level
    with the front fin's tip and the notch is NOTCH_D deep, so aimed the fin stands in the notch, its
    tip flush with the ears (the sight line, SIGHT_Z)."""
    x0, x1 = REAR_SIGHT_X
    rail_top = bbox("rear_rail")[3]
    top = SIGHT_Z
    back = x0 + 8.0
    tower = profile("rear_sight", [P(x0, rail_top - 1.0), P(x1, rail_top - 1.0), P(x1 - 3.0, top), P(back, top),
                                   P(back, SIGHT_Z - 11.0), P(x0, rail_top + 12.0)], 12.0)
    # The U-notch: straight sides, a round floor NOTCH_D under the ears' tops.
    r = NOTCH_W / 2
    floor = SIGHT_Z - NOTCH_D
    hs.cut(tower, hs.box("notch", (0.06, mm(NOTCH_W), mm(16.0)), (mm((x0 + x1) / 2), 0, mm(floor + r + 8.0))))
    hs.cut(tower, hs.cyl_x("notch_round", mm(r), mm(x0) - 0.01, mm(x1) + 0.01, z=mm(floor + r), verts=24))
    finish(tower, M_UPPER, bevel=0.0010, segments=2, angle=35)
    # Cross-pin and slotted heads at the foot of the sight. The U and
    # the centre of the two dots stay on the original aiming line.
    for side in (-1, 1):
        x, z = mm(x0 + 13.), mm(rail_top + 6.5)
        head = hs.cyl_y("sight_pin", .0046, .0025, (x, side * .0121, z), verts=32)
        hs.cut(head, hs.box("pin_slot", (.011, .0018, .0011), (x, side * .0135, z), rot=(0, .56, 0)))
        finish(head, M_STEEL, bevel=.00028)
    # Two pale dots either side of the notch on its rear face, for a quick picture through the sights.
    for side in (1, -1):
        dot = hs.cyl_x(f"notch_dot{side}", mm(1.3), mm(back) - 0.0004, mm(back) + 0.0003,
                       y=side * mm(r + 3.2), z=mm(floor + 1.5), verts=12)
        finish(dot, M_DOT, bevel=0)


# ---------------------------------------------------------------- the front block, handguard, fin
def build_front():
    part("body")
    blk = profile("front_block", O("front_block"), HW_FRONT)
    finish(blk, M_UPPER, bevel=0.0020, segments=3, angle=40)
    for side in (1, -1):
        for i, (x, z, r) in enumerate(FEAT["screws"][2:]):
            screw(f"front_screw{side}{i}", x, z, HW_FRONT, side, r)
        build_emblem(side)
    hg = profile("handguard", O("handguard"), HW_FRONT)
    s = FEAT["slots"]
    w = s["w"]
    for side in (1, -1):
        for i, x in enumerate(s["x"]):
            depth = 7.0
            hs.cut(hg, hs.box(f"slot{side}{i}", (mm(w), 2 * mm(depth), mm(s["top"] - s["bottom"] + 6.0)),
                              (mm(x), side * mm(HW_FRONT), mm((s["top"] + w / 2 + s["bottom"] - 6.0) / 2))))
            hs.cut(hg, hs.cyl_y(f"slot_top{side}{i}", mm(w / 2), 2 * mm(depth),
                                (mm(x), side * mm(HW_FRONT), mm(s["top"] + w / 2)), verts=28))
    # Each slot runs out through the bottom edge as a notch across it (finger grooves under the block).
    hb = bbox("handguard")[2]
    for i, x in enumerate(s["x"]):
        hs.cut(hg, hs.box(f"notch_bot{i}", (mm(w - 4.0), 0.1, mm(6.0)), (mm(x), 0, mm(hb + 2.0))))
        hs.cut(hg, hs.cyl_y(f"notch_bot_top{i}", mm(w / 2 - 2.0), 0.1, (mm(x), 0, mm(hb + 5.0)), verts=24))
    finish(hg, M_UPPER, bevel=0.0018, segments=3, angle=40)
    # Dark backs in the slots.
    for side in (1, -1):
        for i, x in enumerate(s["x"]):
            back = stadium(x - w / 2 + 0.4, x + w / 2 - 0.4, s["bottom"] + 2.0, s["top"] + w - 0.4, False, False)
            side_plate(f"slot_back{side}{i}", back, HW_FRONT - 7.0, 0.15, side, M_BORE, bevel=0, sink=0.1)
    # The strip along the top at the front, and the fin rising from it: the front sight.
    strip = profile("front_rail", O("front_rail"), HW_RAIL)
    hs.cut(strip, hs.box("strip_cut", (0.2, 0.08, 0.06), (mm(360), 0, mm(79.6) + 0.03)))
    finish(strip, M_UPPER, bevel=0.0016, segments=2, angle=40)
    fin = profile("fin", O("front_rail"), HW_FIN)
    hs.cut(fin, hs.box("fin_cut", (0.2, 0.08, 0.06), (mm(360), 0, mm(78.0) - 0.03)))
    finish(fin, M_UPPER, bevel=0.0010, segments=2, angle=35)


def build_emblem(side):
    """The winged skull, traced, standing out of the front block, the grooves between the feathers and
    the skull's sockets cut into it."""
    proud = 2.8
    outline = O("emblem") if hi() else O("emblem")[::2]   # the bake carries the fine edge
    em = hs.side_profile(f"emblem{side}", outline, mm(proud + 0.5),
                         y=side * (mm(HW_FRONT) + mm(proud - 0.5) / 2))
    if hi():
        face = HW_FRONT + proud
        for i, line in enumerate(FEAT["emblem_lines"]):
            groove_line(em, f"emblem_groove{side}{i}_", line, face, side, width=1.1, depth=1.0)
        for i, (x, z, r) in enumerate(FEAT["emblem_holes"]):
            hs.cut(em, hs.cyl_y(f"emblem_hole{side}{i}", mm(r), mm(2.4), (mm(x), side * mm(face), mm(z)), verts=24))
    finish(em, M_GILT, bevel=0.0007, segments=3, angle=30)


# ---------------------------------------------------------------- barrel, tubes
def lathe_at(name, prof, z, m, bevel=0.0006):
    ob = hs.lathe_x(name, [(mm(x), mm(r)) for x, r in prof], verts=56)
    ob.location = (0, 0, mm(z))
    apply_loc(ob)
    return ob


def build_barrel():
    part("body")
    rs = [r for x, r in LATHE["barrel"] if FRONT_X + 6 < x < BARREL_END - 5]
    R = float(np.median(rs))
    xe = BARREL_END
    prof = [(FRONT_X - 30, 0.0), (FRONT_X - 30, R), (xe - 3.2, R), (xe - 1.2, R - 1.4), (xe, R - 3.6), (xe, 0.0)]
    bar = lathe_at("barrel", prof, 0.0, M_BARREL)
    hs.cut(bar, hs.cyl_x("bore", mm(BORE_R), mm(FRONT_X + 10), mm(xe) + 0.01, verts=40))
    hs.cut(bar, hs.cyl_x("crown", mm(BORE_R + 3.2), mm(xe - 2.5), mm(xe) + 0.01, verts=40))
    x, z, r = FEAT["barrel_hole"]
    hs.cut(bar, hs.cyl_y("cross_hole", mm(r), 0.1, (mm(x), 0, mm(z)), verts=40))
    finish(bar, M_BARREL, bevel=0.0007, angle=30)
    finish(hs.cyl_x("bore_back", mm(BORE_R), mm(FRONT_X + 10), mm(FRONT_X + 11), verts=32), M_BORE, bevel=0)
    if hi():
        for i in range(8):
            a = 2 * PI * i / 8
            land = hs.box(f"land{i}", (mm(xe - FRONT_X - 12), mm(1.4), mm(1.2)),
                          (mm((xe + FRONT_X + 10) / 2), mm(8.9) * math.cos(a), mm(8.9) * math.sin(a)))
            land.rotation_euler = (a, 0, 0)
            finish(land, M_BARREL, bevel=0)
    # The short tube over the barrel and the rod under it.
    rt = float(np.median([r for x, r in LATHE["top_tube"] if x > FRONT_X + 3]))
    xt = max(x for x, _ in LATHE["top_tube"])
    zt = FEAT["axes_z"]["top_tube"]
    tube = lathe_at("top_tube", [(FRONT_X - 20, 0.0), (FRONT_X - 20, rt), (xt - 0.8, rt), (xt, rt - 0.8), (xt, 0.0)],
                    zt, M_BARREL)
    hs.cut(tube, hs.cyl_x("top_tube_bore", mm(rt - 3.2), mm(xt - 14), mm(xt) + 0.01, z=mm(zt), verts=28))
    finish(tube, M_BARREL, bevel=0.0005)
    finish(hs.cyl_x("top_tube_back", mm(rt - 3.2), mm(xt - 14), mm(xt - 13), z=mm(zt), verts=20), M_BORE, bevel=0)
    rr = float(np.median([r for x, r in LATHE["under_rod"] if x > FRONT_X + 3]))
    xr = max(x for x, r in LATHE["under_rod"] if r > 1.0)
    zr = FEAT["axes_z"]["under_rod"]
    rod = lathe_at("under_rod", [(FRONT_X - 20, 0.0), (FRONT_X - 20, rr), (xr - 1.5, rr), (xr, rr - 1.6), (xr, 0.0)],
                   zr, M_BARREL)
    finish(rod, M_BARREL, bevel=0.0004)


# ---------------------------------------------------------------- grip (sculpt), guard, trigger
GX0, GX1, GZ0, GZ1 = bbox("grip")
GRIP_LO = (mm(GX0 - 6), -0.024, mm(min(GZ0, bbox("grip_screw")[2]) - 6))
GRIP_HI = (mm(GX1 + 6), 0.024, mm(GZ1 + 3))
# Finger ridges across the front strap and the seam round the flared heel (mm, from the photo).
GRIP_RIDGES = [((-67.3, -132.8), (-41.3, -139.6)), ((-82.1, -153.9), (-50.3, -164.0))]
GRIP_HEEL = [(-122.4, -157.7), (-104.9, -191.6), (-64.7, -208.5)]


def grip_model():
    out = O("grip")
    m = sdf.Model()

    def hw(x, z):
        return F32(0.0170) + F32(0.0020) * ss(mm(-150), mm(-200), z)

    def f(x, y, z):
        body = rinter(poly_sdf(x, z, out), np.abs(y) - hw(x, z), F32(0.0060))
        for a, b in GRIP_RIDGES:
            rib = np.maximum(seg_sdf(x, z, P(*a), P(*b), mm(2.8)), np.abs(y) - hw(x, z) - F32(0.0014))
            body = sdf.smin(body, rib, F32(0.0015))
        return body
    m.add(FnPrim(GRIP_LO, GRIP_HI, f))

    def detail(fv, x, y, z):
        # The seam round the heel, and a light stipple between the ridges.
        d = np.minimum(seg_sdf(x, z, P(*GRIP_HEEL[0]), P(*GRIP_HEEL[1]), mm(0.6)),
                       seg_sdf(x, z, P(*GRIP_HEEL[1]), P(*GRIP_HEEL[2]), mm(0.6)))
        fv = carve(fv, d, 0.0007)
        if not args.fast:
            k = F32(0.0034)
            u = np.mod(x, k) - k / 2
            v = np.mod(z + F32(0.0017) * (np.floor(x / k) % 2), k) - k / 2
            dimple = np.sqrt(u * u + v * v) - F32(0.0010)
            band = np.maximum(poly_sdf(x, z, out) + F32(0.008), z - F32(mm(-100)))
            fv = carve(fv, np.maximum(band, dimple), 0.0004)
        return fv
    if hi():
        m.fn(GRIP_LO, GRIP_HI, detail)
    return m


def build_lower():
    part("body")
    sculpted("grip", GRIP_LO, GRIP_HI, grip_model(), M_GRIP, 0.0005, 1800)
    # The knurled screw in the grip's base, its axis square to the base.
    x0, x1, z0, z1 = bbox("grip_screw")
    c = V((mm((x0 + x1) / 2), 0.0, mm((z0 + z1) / 2)))
    ax = V((-0.266, 0.0, -0.964)).normalized()
    sc = hs.cyl_between("grip_screw", c - ax * 0.008, c + ax * 0.0055, mm(20.0), verts=48)
    if hi():
        for i in range(36):
            a = 2 * PI * i / 36
            off = V((ax.z * math.cos(a), math.sin(a), -ax.x * math.cos(a))) * mm(20.0)
            k = hs.cyl_between(f"gs_knurl{i}", c - ax * 0.010 + off, c + ax * 0.008 + off, mm(0.9), verts=6)
            hs.cut(sc, k)
    finish(sc, M_STEEL, bevel=0.0006, segments=2, angle=30)
    guard = profile("guard", O("guard"), HW_GUARD)
    for i, h in enumerate(HOLES_MM.get("guard", [])):
        hs.cut(guard, hs.side_profile(f"guard_hole{i}", [P(x, z) for x, z in h], 0.06))
    # The trigger's silhouette is in the guard's: cut it out (with a little clearance) so the blade
    # stands on its own in the opening.
    tr = np.asarray(FEAT["trigger"], float)
    c = tr.mean(0)
    grown = [P(*(p + np.sign(p - c) * 1.2)) for p in tr]
    hs.cut(guard, hs.side_profile("trigger_clear", grown, 0.06))
    finish(guard, M_UPPER, bevel=0.0018, segments=3, angle=40)
    finish(hs.side_profile("trigger", chaikin([P(x, z) for x, z in FEAT["trigger"]], 1), 0.008), M_BRIGHT,
           bevel=0.0012, segments=3)


# ---------------------------------------------------------------- magazine
def build_magazine():
    part("magazine")
    body = profile("magazine", O("magazine"), HW_MAG)
    fl = FEAT["mag_flutes"]
    for side in (1, -1):
        for i, line in enumerate(fl["lines"]):
            pts = [V((mm(x), 0.0, mm(z))) for x, z in line]
            t = hs.tube_path(f"flute{side}{i}", pts, mm(fl["w"] / 2), resolution=8)
            t.scale = (1.0, 0.42, 1.0)
            t.location = (0, side * mm(HW_MAG), 0)
            apply_loc(t)
            hs.cut(body, t)
    finish(body, M_FRAME, bevel=0.0024, segments=3, angle=40)
    base = profile("mag_base", O("mag_base"), HW_BASE)
    finish(base, M_FRAME, bevel=0.0018, segments=2, angle=40)
    # The part that sits up in the well (hidden while seated), and the top round in its feed lips.
    lx0, lx1, lz0, lz1 = bbox("well_lip")
    top = bbox("magazine")[3]
    tongue = hs.box("mag_tongue", (mm(lx1 - lx0 - 26), mm(2 * HW_MAG - 4), mm(48)),
                    (mm((lx0 + lx1) / 2), 0, mm(top + 22)))
    finish(tongue, M_FRAME, bevel=0.0012)
    rnd = round_parts("mag_round", (mm(lx0 + 34), 0.0, mm(top + 46 + 11.4)), part_name="magazine")
    return rnd


# ---------------------------------------------------------------- moving parts in the receiver
def build_slide():
    """The bolt carrier, seen through the right-hand port: a steel block with the bolt head, the
    extractor claw and a guide groove."""
    part("slide")
    w = FEAT["window"]
    x0, x1 = w["x"][0] - 10, w["x"][1] - 6
    z0, z1 = w["z"][0] - 18, w["z"][1] + 6
    face = -(HW_PLATE - 7.0)
    car = hs.box("carrier", (mm(x1 - x0), mm(8.0), mm(z1 - z0)), (mm((x0 + x1) / 2), mm(face + 4.0), mm((z0 + z1) / 2)))
    if hi():
        hs.cut(car, hs.box("carrier_groove", (mm(x1 - x0) + 0.01, 0.004, mm(4.0)),
                           (mm((x0 + x1) / 2), mm(face), mm(w["z"][0] + 26))))
    finish(car, M_BRIGHT, bevel=0.0010)
    head = hs.cyl_x("bolt_head", mm(11.0), mm(x1 - 2), mm(x1 + 12), z=mm(w["z"][0] + 12), y=mm(face + 5.0), verts=32)
    finish(head, M_BRIGHT, bevel=0.0008)
    finish(hs.box("extractor", (mm(26), mm(3), mm(5)), (mm(x1 - 4), mm(face - 1.0), mm(w["z"][0] + 24))), M_STEEL,
           bevel=0.0004)
    part("body")


def build_charging_handle():
    part("charging_handle")
    x, z = 26.0, -17.5
    knob = hs.cyl_y("ch_knob", mm(9.0), mm(15), (mm(x), -mm(HW_PLATE) - mm(6.5), mm(z)), verts=32)
    if hi():
        for i in range(18):
            a = 2 * PI * i / 18
            g = hs.box(f"ch_knurl{i}", (mm(1.2), mm(16), mm(1.2)),
                       (mm(x) + mm(9.0) * math.cos(a), -mm(HW_PLATE) - mm(6.5), mm(z) + mm(9.0) * math.sin(a)))
            g.rotation_euler = (0, -a, 0)
            hs.cut(knob, g)
    finish(knob, M_STEEL, bevel=0.0014, segments=3)
    finish(hs.cyl_y("ch_stem", mm(4.0), mm(16), (mm(x), -mm(HW_PLATE) + mm(2.0), mm(z)), verts=16), M_STEEL,
           bevel=0.0004)
    part("body")


# ---------------------------------------------------------------- the round
ROUND = {
    # The bolt (projectile): x from its base, radius. A dark steel rocket body, a copper driving band,
    # the diamantine-tipped penetrator.
    "bolt": [(0.0, 0.0), (0.0, 7.4), (2.0, 9.5), (24.0, 9.5), (25.0, 9.9), (30.0, 9.9), (31.0, 9.4), (35.0, 9.2),
             (41.0, 7.2), (47.0, 3.2), (50.0, 0.0)],
    # The case: brass, rimless, the bolt seated in its mouth (72 mm overall with the bolt).
    "case": [(-22.0, 0.0), (-22.0, 11.4), (-19.5, 11.4), (-18.5, 10.2), (-16.5, 10.2), (-15.5, 11.2), (5.0, 11.0),
             (7.0, 10.0), (7.0, 0.0)],
}


def round_parts(name, at, part_name=None, with_case=True, scale=1.0):
    """The bolt (+X forward) with its case, at `at` (metres): returns the objects."""
    if part_name:
        part(part_name)
    obs = []
    bolt = hs.lathe_x(name + "_bolt", [(mm(x) * scale, mm(r) * scale) for x, r in ROUND["bolt"]], verts=32)
    obs.append(finish(bolt, M_STEEL, bevel=0.0002))
    band = hs.cyl_x(name + "_band", mm(9.95) * scale, mm(25) * scale, mm(30) * scale, verts=32)
    obs.append(finish(band, M_BRASS, bevel=0.0002))
    tip = hs.lathe_x(name + "_tip", [(mm(x) * scale, mm(r) * scale) for x, r in ((41.5, 0.0), (41.5, 7.0), (47.0, 3.3),
                                                                             (50.1, 0.0))], verts=32)
    obs.append(finish(tip, M_TIP, bevel=0))
    if with_case:
        case = hs.lathe_x(name + "_case", [(mm(x) * scale, mm(r) * scale) for x, r in ROUND["case"]], verts=32)
        obs.append(finish(case, M_BRASS, bevel=0.0002))
    for ob in obs:
        ob.location = at
        apply_loc(ob)
    if part_name:
        part("body")
    return obs


# ---------------------------------------------------------------- the build
def build(detail, name):
    hs.set_detail(detail)
    PART_OF.clear()
    part("body")
    build_frame()
    build_upper()
    build_front()
    build_barrel()
    build_lower()
    build_magazine()
    build_slide()
    build_charging_handle()
    bpy.ops.object.select_all(action="DESELECT")
    for ob in hs.PARTS:
        ob.select_set(True)
    bpy.context.view_layer.objects.active = hs.PARTS[0]
    bpy.ops.object.convert(target="MESH")
    for ob in list(hs.PARTS):
        pid = PART_IDS[PART_OF.get(ob.name, "body")]
        attr = ob.data.attributes.new("part_id", "INT", "FACE")
        attr.data.foreach_set("value", [pid] * len(ob.data.polygons))
    if args.tri_report:
        for ob in sorted(hs.PARTS, key=bakeutil.tri_count, reverse=True)[:30]:
            print(f"  {bakeutil.tri_count(ob):6d}  {ob.name}")
    joined = hs.join_parts(name)
    if detail is not hs.HIGH:
        bpy.ops.object.select_all(action="DESELECT")
        joined.select_set(True)
        bpy.context.view_layer.objects.active = joined
        bpy.ops.mesh.customdata_custom_splitnormals_clear()
        joined.data.shade_smooth()
        joined.data.set_sharp_from_angle(angle=math.radians(35))
        wn = joined.modifiers.new("wnormal", "WEIGHTED_NORMAL")
        wn.mode = "FACE_AREA"
        wn.weight = 100
        wn.keep_sharp = True
        bpy.ops.object.convert(target="MESH")
    print(f"bolter {detail['name']}: {bakeutil.tri_count(joined)} tris")
    return joined


EXPLODE = {"body": 0.0, "slide": 0.3, "magazine": -0.35, "charging_handle": 0.6}


def explode(ob, sign):
    """Moves the parts apart along Y for the bake (they sit within millimetres of the body)."""
    me = ob.data
    pid = np.empty(len(me.polygons), np.int32)
    me.attributes["part_id"].data.foreach_get("value", pid)
    loop_start = np.empty(len(me.polygons), np.int32)
    me.polygons.foreach_get("loop_start", loop_start)
    loop_total = np.empty(len(me.polygons), np.int32)
    me.polygons.foreach_get("loop_total", loop_total)
    loop_vert = np.empty(len(me.loops), np.int32)
    me.loops.foreach_get("vertex_index", loop_vert)
    vpart = np.zeros(len(me.vertices), np.int32)
    vpart[loop_vert] = np.repeat(pid, loop_total)
    co = np.empty(len(me.vertices) * 3, np.float32)
    me.vertices.foreach_get("co", co)
    co = co.reshape(-1, 3)
    for pname, i in PART_IDS.items():
        co[vpart == i, 1] += sign * EXPLODE[pname]
    me.vertices.foreach_set("co", co.ravel())
    me.update()


def split_parts(low):
    objs = {}
    for pname, pid in PART_IDS.items():
        ob = low.copy()
        ob.data = low.data.copy()
        ob.name = pname
        ob.data.name = pname
        scene.collection.objects.link(ob)
        bm = bmesh.new()
        bm.from_mesh(ob.data)
        layer = bm.faces.layers.int.get("part_id")
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if f[layer] != pid], context="FACES")
        bm.to_mesh(ob.data)
        bm.free()
        ob.data.attributes.remove(ob.data.attributes["part_id"])
        objs[pname] = ob
        print(f"bolter: part {pname}: {bakeutil.tri_count(ob)} tris")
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


def export_round(path):
    """The bolt in flight (its own small glTF, plain materials: it's a streak at 900 m/s)."""
    for ob in list(bpy.data.objects):
        bpy.data.objects.remove(ob)
    hs.set_detail(hs.HIGH)
    obs = round_parts("bolt_round", (0.0, 0.0, 0.0), with_case=False)
    nozzle = hs.lathe_x("bolt_nozzle", [(mm(-3.0), 0.0), (mm(-3.0), mm(6.0)), (mm(0.5), mm(7.4)), (mm(0.5), 0.0)],
                        verts=24)
    finish(nozzle, M_BORE, bevel=0)
    joined = hs.join_parts("bolt_round")
    joined.data.transform(Matrix.Translation((-mm(25.0), 0.0, 0.0)))
    bpy.ops.object.select_all(action="DESELECT")
    joined.select_set(True)
    bpy.context.view_layer.objects.active = joined
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLTF_SEPARATE", use_selection=True, export_apply=True,
                              export_attributes=False)
    print(f"bolter: exported the round {path} ({bakeutil.tri_count(joined)} tris; {len(obs)} parts)")


# ---------------------------------------------------------------- numbers for the game and the arms
def print_data():
    print(f"muzzle_point = Vector3({MUZZLE_X:.4f}, 0.0, 0.0)")
    print(f"sight line {mm(SIGHT_Z):.4f} m over the bore: front tip x {mm(SIGHT_TIP[0]):.4f}, "
          f"rear notch x {mm(REAR_SIGHT_X[0]):.4f}..{mm(REAR_SIGHT_X[1]):.4f}")
    print(f"length {mm(BARREL_END - bbox('rear_cap')[0]):.4f} m, rear face x {mm(bbox('rear_cap')[0]):.4f}")
    print(f"grip bbox x {mm(GX0):.4f}..{mm(GX1):.4f}, z {mm(GZ0):.4f}..{mm(GZ1):.4f}")
    gw = np.asarray(PARTS_MM["grip"])
    for zz in (-95, -110, -125, -140, -155, -170, -185, -200):
        xs = []
        a = gw
        for i in range(len(a)):
            p, q = a[i], a[i - 1]
            if (p[1] - zz) * (q[1] - zz) < 0:
                xs.append(p[0] + (zz - p[1]) * (q[0] - p[0]) / (q[1] - p[1]))
        print(f"  grip at z {zz}: x {sorted(round(v, 1) for v in xs)}")
    hx0, hx1, hz0, hz1 = bbox("handguard")
    print(f"handguard x {mm(hx0):.4f}..{mm(hx1):.4f}, z {mm(hz0):.4f}..{mm(hz1):.4f}, half width {mm(HW_FRONT):.4f}")
    print(f"trigger {FEAT['trigger']}")
    print(f"guard hole {HOLES_MM.get('guard')}")
    w = FEAT["window"]
    print(f"ejection port centre ({mm((w['x'][0] + w['x'][1]) / 2):.4f}, {-mm(HW_PLATE):.4f}, "
          f"{mm((w['z'][0] + w['z'][1]) / 2):.4f}) (Blender axes)")
    print(f"magazine bbox {bbox('magazine')}, base {bbox('mag_base')}")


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
    ramp.color_ramp.elements[0].color = (0.006, 0.006, 0.007, 1)
    ramp.color_ramp.elements[1].position = 0.62
    ramp.color_ramp.elements[1].color = (0.13, 0.135, 0.145, 1)
    nt.links.new(ramp.outputs["Color"], bg.inputs["Color"])
    scene.world = world
    floor = hs.link(bpy.data.objects.new("floor", bpy.data.meshes.new("floor")))
    bm = bmesh.new()
    bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=4.0)
    bm.to_mesh(floor.data)
    bm.free()
    floor.location = (0, 0, -0.32)
    floor.data.materials.append(mat("floor", (0.008, 0.0085, 0.009), 0.55, 0.0))

    def area(name, loc, energy, size, color=(1, 1, 1), aim=(0.15, 0, -0.04), sy=None):
        ld = bpy.data.lights.new(name, "AREA")
        ld.energy, ld.color = energy, color
        ld.shape = "RECTANGLE"
        ld.size = size
        ld.size_y = sy or size
        ob = hs.link(bpy.data.objects.new(name, ld))
        ob.location = loc
        ob.rotation_euler = (V(aim) - V(loc)).to_track_quat("-Z", "Y").to_euler()

    area("key", (-0.1, -1.4, 1.1), 85, 1.8, sy=0.7)
    area("key_l", (0.2, 1.5, 1.0), 85, 1.8, sy=0.7)
    area("strip_top", (0.15, 0.0, 1.2), 50, 2.4, sy=0.2)
    area("fill", (0.8, 1.3, 0.3), 30, 1.5, (0.75, 0.85, 1.0))
    area("rim", (1.6, -0.4, 0.5), 50, 0.9, (1.0, 0.82, 0.62))
    area("kick", (-1.4, 0.3, 0.2), 30, 1.0, (0.9, 0.95, 1.0))
    cam = hs.link(bpy.data.objects.new("cam", bpy.data.cameras.new("cam")))
    scene.camera = cam
    return cam


def shoot(cam, path, loc, target, lens=50, fov_deg=None, fstop=0.0):
    d = cam.data
    d.type = "PERSP"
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
    print(f"bolter: rendered {path}")


def render_previews(stem):
    cam = setup_render(args.samples, args.res)
    sz = mm(SIGHT_Z)
    shots = {
        "left": ((0.17, 2.0, -0.05), (0.17, 0, -0.07), 60, 0.0),
        "side": ((0.17, -2.0, -0.05), (0.17, 0, -0.07), 60, 0.0),
        "beauty": ((0.95, 0.95, 0.42), (0.16, 0, -0.04), 45, 8.0),
        "rear": ((-0.30, 0.42, 0.18), (0.05, 0.0, 0.0), 40, 4.0),
        "front": ((0.80, 0.42, 0.10), (0.38, 0.0, 0.0), 50, 4.0),
        "emblem": ((0.31, 0.40, 0.03), (0.31, 0.0, 0.01), 60, 5.0),
        # The iron sights from the eye, as the game aims (the eye 0.28 m behind the origin).
        "sights": ((-0.28, 0.0, sz), (1.0, 0.0, sz), 0, 0.0),
        # Roughly the player's hip view: eye behind and left of the gun, gun to the lower right.
        "fp": ((-0.50, 0.24, 0.19), (0.9, -0.04, 0.0), 0, 0.0),
    }
    only = [s for s in args.only.split(",") if s]
    for key, (loc, target, lens, fstop) in shots.items():
        if only and key not in only:
            continue
        if key in ("fp", "sights"):
            shoot(cam, f"{stem}_{key}.png", loc, target, fov_deg=60 if key == "fp" else 44)
        else:
            shoot(cam, f"{stem}_{key}.png", loc, target, lens=lens, fstop=fstop)


def render_overlay(path):
    """Orthographic right view in the trace's overlay frame (2 px per mm); with --photo, the model's
    outline drawn over the levelled photo (green = model edge, red = photo only, blue = model only); with
    --masks-only, over the two silhouettes instead of the photo (what docs/previews/bolter_overlay.png is)."""
    ov = {"px_mm": 2.0, "x": (-170.0, 510.0), "z": (-300.0, 130.0)}
    px_mm = ov["px_mm"]
    lo_x, hi_x = ov["x"]
    lo_z, hi_z = ov["z"]
    W, H = int((hi_x - lo_x) * px_mm), int((hi_z - lo_z) * px_mm)
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 8
    scene.render.film_transparent = True
    scene.render.resolution_x, scene.render.resolution_y = W, H
    scene.view_settings.view_transform = "Standard"
    world = bpy.data.worlds.new("flat")
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.6, 0.6, 0.6, 1)
    scene.world = world
    sun = bpy.data.lights.new("sun", "SUN")
    sun.energy = 3.0
    so = hs.link(bpy.data.objects.new("sun", sun))
    so.rotation_euler = (math.radians(60), 0, 0)
    cam = hs.link(bpy.data.objects.new("cam", bpy.data.cameras.new("cam")))
    scene.camera = cam
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = mm(hi_x - lo_x)
    cx, cz = mm((lo_x + hi_x) / 2), mm((lo_z + hi_z) / 2)
    cam.location = (cx, -1.0, cz)
    cam.rotation_euler = (V((cx, 0, cz)) - V((cx, -1.0, cz))).to_track_quat("-Z", "Z").to_euler()
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    print(f"bolter: overlay render {path} ({W}x{H}, {px_mm} px/mm, x {lo_x}..{hi_x} mm, z {lo_z}..{hi_z} mm)")
    if args.photo:
        def load(fp):
            im = bpy.data.images.load(fp)
            w, h = im.size
            px = np.empty(w * h * 4, np.float32)
            im.pixels.foreach_get(px)
            return px.reshape(h, w, 4)[::-1]
        model = load(path)[:, :, 3] > 0.5
        ph = load(args.photo)
        photo = ph[:, :, 3] > 0.5
        if args.masks_only:
            # Silhouettes only, no photo pixels (the reference picture stays out of the repository):
            # grey where both cover.
            out = np.full((H, W, 3), 255.0)
            out[photo & model] = (150, 150, 150)
        else:
            out = ph[:, :, :3] * 255.0 * 0.55 + 255.0 * 0.45 * (~photo)[:, :, None]
        out[photo & ~model] = out[photo & ~model] * 0.4 + np.array((255, 40, 40)) * 0.6
        out[model & ~photo] = out[model & ~photo] * 0.4 + np.array((40, 90, 255)) * 0.6
        edge = model ^ np.roll(model, 1, 0) | model ^ np.roll(model, 1, 1)
        out[edge] = (60, 255, 90)
        img = bpy.data.images.new("overlay", W, H, alpha=True)
        rgba = np.concatenate([out / 255.0, np.ones((H, W, 1))], 2)[::-1].astype(np.float32)
        img.pixels.foreach_set(rgba.ravel())
        img.filepath_raw = path
        img.file_format = "PNG"
        img.save()
        both = (photo & model).sum()
        print(f"bolter: overlay {path}: model {model.sum()} px, photo {photo.sum()} px, both {both}, "
              f"photo-only {(photo & ~model).sum()}, model-only {(model & ~photo).sum()}, "
              f"IoU {both / max(1, (photo | model).sum()):.4f}")


# ---------------------------------------------------------------- run
if args.fast:
    args.samples = min(args.samples, 24)
if args.print_data:
    print_data()
elif args.out:
    high = build(hs.HIGH, "bolter_high")
    low = build(hs.LOW, "bolter_low")
    bakeutil.clean_low(low)
    bakeutil.unwrap(low, boost={M_UPPER.name: 1.25, M_FRAME.name: 1.2, M_STEEL.name: 1.1, M_BRIGHT.name: 1.1,
                                M_BARREL.name: 1.1, M_GRIP.name: 1.1, M_GILT.name: 2.0, M_GLASS.name: 0.6,
                                M_BORE.name: 0.4, M_STENCIL.name: 1.5, M_BRASS.name: 1.0, M_TIP.name: 1.0,
                                M_DOT.name: 2.1},
                    angle_deg=35.0, margin=.00155,
                    closeup=lambda p, n, m: 1.96 if p.x < -.047 and p.z > .038 else 1.)
    tex_dir = os.path.join(os.path.dirname(os.path.abspath(args.out)), "textures")
    explode(high, 1)
    explode(low, 1)
    tex = bakeutil.bake_finished(high, low, MATERIALS, args.tex, tex_dir, "bolter",
                                 os.path.join(HERE, "finish.py"), args.maps, spread=EXPLODE.values(),
                                 cage=0.0015, ray=0.005)
    bpy.data.objects.remove(high)
    explode(low, -1)
    bakeutil.apply_baked_material(low, tex, "bolter", emission_strength=2.0)
    objs = split_parts(low)
    export(list(objs.values()), args.out)
    print(f"bolter: exported {args.out}")
    if args.round_out:
        export_round(args.round_out)
    if args.preview:
        for ob in list(bpy.data.objects):
            bpy.data.objects.remove(ob)
        g = bpy.data.node_groups.get("glTF Material Output")
        if g:
            bpy.data.node_groups.remove(g)
        bpy.ops.import_scene.gltf(filepath=args.out)
        render_previews(args.preview.rsplit(".", 1)[0])
elif args.round_out:
    export_round(args.round_out)
elif args.overlay:
    build(hs.HIGH, "bolter_high")
    render_overlay(args.overlay)
elif args.tri_report:
    build(hs.LOW, "bolter_low")
elif args.preview:
    build(hs.HIGH, "bolter_high")
    render_previews(args.preview.rsplit(".", 1)[0])
