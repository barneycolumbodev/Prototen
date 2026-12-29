"""KB-1 combat knife in the operative's right hand: the first-person model for the R3 stab and the Clinch's
knife kill (CLAUDE.md §9.4, docs/design.md §3.6).

The gun drops out of view, this hand comes up from the lower right with the knife and drives it in
(KnifeViewmodel moves it; the model itself is static). Grounded hardware: a 17 cm clip-point blade,
black-coated with a bright steel grind and edge, a gunmetal guard and pommel, a dark rubber grip. The hand and
forearm are the GS-2 graft suit's (raw_assets/augments/actives/_kit.py), so the suit colours apply.

The blade has a 5 mm spine and a shallow fuller milled into the black flats.
The grind follows the belly, with a 1.6 mm honed land. The cross pin keys the
guard to the tang. The pommel ends in a bare steel glass breaker.

Pose (owner, 2026-12-26: "holding the knife pointing outward from your forearm"): reverse grip. The handle
across the palm, the blade out of the little finger's side at a right angle to the forearm and a little
forward, edge away from the wrist, the thumb capping the pommel to drive it.

The origin is the centre of the handle (the game pivots the stab there). Empties `blade_base` and `blade_tip`
mark the blade for the motion trail and for how deep it is in. In Godot axes: the forearm runs to -X, the
blade out along +Z and a little +X.

Run:
  tools/blender.sh raw_assets/weapons/knife/build.py --maps /tmp/kb1_maps --out assets/weapons/knife/knife_fp.gltf \
      --preview docs/previews/knife_fp.png
"""
import math
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "augments", "actives"))
import _kit as K  # noqa: E402
from _kit import V, hs  # noqa: E402
import blade_finish  # noqa: E402

import bmesh  # noqa: E402
from mathutils import Matrix  # noqa: E402

w_args = blade_finish.options()
args = K.init("kb1", 0, "0", views_default="fp,hero")
K.mat("blade_coat", (0.035, 0.036, 0.038), 0.42, 0.75)
K.mat("knife_grip", (0.03, 0.032, 0.03), 0.78, 0.0)

YAW = 17.0                        # wrist bend toward the thumb (about +Z): the blade leans forward
ROLL = 50.0                       # the knife about its own handle: the flat of the blade to the eye, edge down
SEAT = 0.008                      # the guard drawn up against the little finger
HX, HZ = 0.09, -0.034             # handle axis (along Y) in the hand's frame
Y_GUARD, Y_BLADE, Y_TIP = 0.050, 0.058, 0.235
Z_SPINE, Z_EDGE, Z_TIP = -0.021, -0.057, -0.033

# ---------------------------------------------------------------- forearm and hand
# A longer sleeve than the shared one: this arm comes across the view, and its end must stay out of it.
sleeve = hs.lathe_x("sleeve_up", [(-0.72, 0.0), (-0.72, 0.066), (-0.60, 0.061), (-0.46, 0.0565), (-0.46, 0.0)], verts=28)
arm = K.part("forearm", K.forearm(side=1) + [K.piece(sleeve, "weave", bevel=0.0)])
wrist, palm, fingers, tsegs = K.hand(side=1)
CURL = {"index": (54, 92, 62), "middle": (58, 92, 62), "ring": (62, 94, 62), "little": (66, 96, 64)}
for fname, segs in fingers.items():
    for seg, a in zip(segs, CURL[fname]):
        seg.rotation_euler = (0.0, math.radians(a), 0.0)
# The thumb lies over the pommel.
for seg, turn in zip(tsegs, ((-10, 20, 14), (0, 24, -8), (0, 22, 0))):
    seg.rotation_euler = tuple(math.radians(a) for a in turn)


# ---------------------------------------------------------------- the knife
def blade_mesh():
    """Lofted clip-point blade, chamfered spine and two distinct bevel angles.
    The last span ends at one welded tip instead of a ring of coincident vertices."""
    bm = bmesh.new()
    rings = []
    for i in range(22):
        t = i / 22
        y = Y_BLADE + (Y_TIP - Y_BLADE) * t
        u_clip = max(0.0, (y - 0.168) / (Y_TIP - 0.168))
        u_belly = max(0.0, (y - 0.150) / (Y_TIP - 0.150))
        zs = Z_SPINE + (Z_TIP - Z_SPINE) * u_clip ** 1.25
        ze = Z_EDGE + (Z_TIP - Z_EDGE) * u_belly ** 2.2
        zg = ze + 0.40 * (zs - ze)
        th = 0.0050 * (1.0 - 0.75 * max(0.0, (t - 0.55) / 0.45))
        shoulder = ze + min((zs - ze) * 0.16, 0.0016)
        spine = zs - min((zs - ze) * 0.25, 0.0008 + u_clip * 0.003)
        right = [(th * 0.24, zs), (th / 2, spine), (th / 2, zg), (th * 0.135, shoulder), (0.00011, ze)]
        pts = right + [(-x, z) for x, z in reversed(right)]
        rings.append([bm.verts.new((HX + x, y, z)) for x, z in pts])
    for a, b in zip(rings[:-1], rings[1:]):
        for k in range(len(a)):
            j = (k + 1) % len(a)
            bm.faces.new((a[k], a[j], b[j], b[k]))
    tip = bm.verts.new((HX, Y_TIP, Z_TIP))
    end = rings[-1]
    for k in range(len(end)):
        bm.faces.new((end[k], end[(k + 1) % len(end)], tip))
    bm.faces.new(rings[0][::-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    ob = hs.mesh_object("blade", bm)
    return K.piece(ob, "blade_coat", bevel=0.0, smooth=False)


# Split guard, tied into the tang by a cross pin. Chamfers and the quillon's
# lashing eye read in silhouette even when the steel is completely bloodied.
guard = hs.section("guard", [(0.049, -0.014), (0.056, -0.010), (0.061, -0.014), (0.059, -0.052),
                             (0.065, -0.066), (0.061, -0.072), (0.055, -0.071), (0.047, -0.054)],
                   HX - 0.010, HX + 0.010)
hs.cut(guard, hs.cyl_x("eye", 0.0027, HX - 0.018, HX + 0.018, y=0.0588, z=-0.064, verts=16))
kp = [blade_mesh(), K.piece(guard, "gunmetal", bevel=0.001),
      K.piece(hs.cyl_x("cross_pin", 0.004, HX - 0.0105, HX + 0.0105, y=0.0536, z=-0.034, verts=14),
              "steel", bevel=0.00045),
      K.piece(hs.cyl_x("socket", 0.0022, HX - 0.0107, HX + 0.0107, y=0.0536, z=-0.034, verts=6),
              "gunmetal", bevel=0),
      K.piece(hs.cyl_y("grip", 0.0128, 0.096, (HX, 0.002, HZ), verts=16), "knife_grip", bevel=0.0012),
      K.piece(hs.cyl_y("pommel", 0.0128, 0.014, (HX, -0.053, HZ), verts=10), "gunmetal", bevel=0.0015),
      K.piece(hs.cyl_between("breaker", (HX, -0.06, HZ), (HX, -0.068, HZ), 0.007, verts=12, radius2=0.0025), "steel", bevel=0.0)]
for i in range(7):
    kp.append(K.piece(hs.box("jimping", (0.005, 0.0021, 0.0026), (HX, 0.064 + i * 0.0039, Z_SPINE)),
                      "blade_coat", bevel=0.00045, segments=1))
for y in (-0.03, -0.012, 0.006, 0.024):
    kp.append(K.piece(hs.cyl_y("grip_ring", 0.0134, 0.0028, (HX, y, HZ), verts=14), "knife_grip", bevel=0.0004, segments=1))
knife = K.part("knife", kp, pivot=(HX, 0.0, HZ))
blade_finish.finish(knife, "kb1_fp", os.path.join(os.path.dirname(__file__), "finish.py"), args.out, w_args.maps)
K.parent(knife, palm)
base = K.empty("blade_base", (HX, Y_BLADE + 0.01, (Z_SPINE + Z_EDGE) / 2))
tip = K.empty("blade_tip", (HX, Y_TIP, Z_TIP))
K.parent(base, palm)
K.parent(tip, palm)
# Built and baked blade-to-thumb, then turned end for end in the fist.
turn = Matrix.Translation((HX, SEAT, HZ)) @ Matrix.Rotation(math.radians(ROLL), 4, "Y") \
    @ Matrix.Rotation(math.pi, 4, "Z") @ Matrix.Translation((-HX, 0.0, -HZ))
for ob in (knife, base, tip):
    ob.matrix_basis = turn @ ob.matrix_basis

# ---------------------------------------------------------------- the wrist and the origin
wrist.rotation_euler = (0.0, 0.0, math.radians(YAW))
root = K.empty("kb1_root")
K.parent(arm, root)
K.parent(wrist, root)
h = Matrix.Rotation(math.radians(YAW), 4, "Z") @ V((HX, 0.0, HZ))
root.location = -h
outer = K.empty("knife_fp")
K.parent(root, outer)

VIEWS = {
    # Roughly the game's view: looking down the stab, over the thumb.
    "fp": ((-0.10, 0.42, 0.16), (-0.02, -0.10, 0.0), 50),
    "hero": ((0.34, -0.20, 0.16), (0.0, -0.06, -0.01), 0),
    "palm": ((0.20, 0.10, -0.42), (0.0, -0.05, 0.0), 0),
}
print(f"kb1: {K.tri_count()} triangles")
if args.preview:
    K.render_previews(args.preview.rsplit(".", 1)[0], VIEWS, aim=(0.0, 0.0, 0.0))
if args.out:
    K.export(args.out, animated=False)
