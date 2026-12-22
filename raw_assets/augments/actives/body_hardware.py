"""The active parts' hardware on the operative's body (docs/design.md §3.4, 2026-11-10): what the loadout screen
and the drone's view of the operative show. The first-person models are separate (one build.py per part beside
this file); this is each part folded away, modelled on the operative's real surface with the passive-hardware
kit (raw_assets/augments/passives/_common.py: HIGH and LOW pieces per bone, baked to one 1024² set per part,
exported as B_<bone>__<part> meshes that BodyAppearance mounts on the bones).

  sd3_shrike_drone      three launch tubes in a cradle behind the left shoulder, hazard-banded lids, a feed cable
  ad2_arc_projector     the emitter head stowed nose-down behind the right shoulder on its mast and base block
  kr5_ram_thrusters     two thruster nacelles on the shoulder blades, a bell nozzle under each, a gas bottle between
  tc4_thermoptic_shroud hexagonal emitter studs across the chest, back, shoulders, arms and legs
  nt5_mesh_arm          the braid sleeved over the left forearm between a driver collar and a slip ring
  sx8_urticating_setae  the setae bank on the back of the left forearm: 24 ceramic ports, gill plates, feed lines
  lc6_lorentz_catcher   the drive ring at the left wrist and its eight coil petals folded back along the forearm
  hv3_harvester_hive    the closed hex iris in the left palm, six cells on the back of the hand, the windowed
                        canister of sleeping harvesters along the inner left forearm
  xs4_switchback        the exchanger cuff on the front of the left wrist: two band clamps, a ceramic case between
                        two exposed coils, the dial with its pair of opposed chevrons
  rk8_requisition_key   command transponder on the upper back, removable key cassette, whip aerial

For the folded BW-6 and MW-7 use folded_gauntlets.py.
Run (one part per run; they bake independently):
  tools/blender.sh raw_assets/augments/actives/body_hardware.py --part sd3_shrike_drone \\
      --out assets/augments/actives_body/sd3_shrike_drone/sd3_shrike_drone.gltf --preview docs/previews/sd3_shrike_drone_body
"""
import math
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "passives"))
if "--part" in sys.argv:
    i = sys.argv.index("--part")
    PART = sys.argv[i + 1]
    del sys.argv[i:i + 2]
else:
    PART = "sd3_shrike_drone"
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from breach_finishes import FINISHES
import _common as C  # noqa: E402
from _common import V, hs  # noqa: E402

args = C.args_parser()
C.TAG = PART[:3]
body = C.body_once()

GRAFT = C.mat_ceramic(PART + "_graft", base=(0.022, 0.023, 0.026))
METAL = C.mat_metal(PART + "_metal")
STEEL = C.mat_metal(PART + "_steel", base=(0.42, 0.43, 0.45), rough=0.26, wear=(0.7, 0.7, 0.72), brushed=0.12)
COPPER = hs.material(PART + "_copper", (0.86, 0.46, 0.26), 0.3, 1.0)
RUBBER = C.mat_rubber(PART + "_rubber")
GLOW = C.mat_glow(PART + "_glow")
OLIVE = C.mat_paint(PART + "_olive", (0.13, 0.15, 0.08), 0.6)
HAZARD = C.mat_paint(PART + "_hazard", (0.85, 0.62, 0.05), 0.5)
if PART in FINISHES:
    finish = FINISHES[PART]
    GRAFT = C.mat_ceramic(PART + "_shell", base=finish.shell)
    HAZARD = C.mat_paint(PART + "_trim", finish.trim, 0.3)
    GLOW = C.mat_glow(PART + "_signal", finish.light)
MATS = [GRAFT, METAL, STEEL, COPPER, RUBBER, GLOW, OLIVE, HAZARD]
Z = V((0, 0, 1))
X = V((1, 0, 0))
Y = V((0, 1, 0))


def both(build):
    """Runs `build(det, out)` for HIGH and LOW and returns the two joined objects."""
    hi, lo = [], []
    build(True, hi)
    build(False, lo)
    return C.join(hi, PART + "_hi"), C.join(lo, PART + "_lo")


def arm_frame(side, t):
    """A frame on the forearm of `side` ("L"/"R") at fraction t from elbow to wrist: (point on the surface of
    the back of the arm, along the arm, across it, outward normal)."""
    a, b = body.joint("forearm." + side), body.joint("hand." + side)
    d = (b - a).normalized()
    out = V((1.0 if side == "L" else -1.0, 0.0, 0.0))
    n = (out - d * out.dot(d)).normalized()
    p = a.lerp(b, t)
    hit, _n = body.cast(p + n * 0.25, -n, ("suit",), 0.5)
    return (hit if hit else p + n * 0.045), d, d.cross(n).normalized(), n


views = (("back", (0.9, 3.4, 1.9), (0.0, 0.0, 1.35), 85), ("front", (-1.0, -3.4, 1.7), (0.0, 0.0, 1.3), 85))

# ====================================================================== SD-3 drone pod
if PART == "sd3_shrike_drone":
    tilt = (Z + Y * 0.22).normalized()          # tubes lean back a little
    side = X
    back = side.cross(tilt).normalized() * -1.0  # away from the body
    base = V((0.125, 0.165, 1.36))

    def build(det, out):
        out.append(C.slab("cradle", base + tilt * 0.06 - back * 0.022, (side, tilt, back), (0.19, 0.14, 0.03), METAL, det, 0.004))
        for k in range(3):
            c = base + side * (k - 1) * 0.058
            out.append(C.cyl("tube", c, c + tilt * 0.235, 0.0265, OLIVE, det, 24, 0.0015))
            out.append(C.cyl("band", c + tilt * 0.205, c + tilt * 0.222, 0.0272, HAZARD, det, 24, 0.0))
            out.append(C.cyl("lid", c + tilt * 0.235, c + tilt * 0.243, 0.0275, GRAFT, det, 24, 0.0012))
            out.append(C.cyl("lid_light", c + tilt * 0.243 + back * 0.012, c + tilt * 0.2445 + back * 0.012, 0.005, GLOW, False, 10, 0.0))
            out.append(C.cyl("breech", c - tilt * 0.012, c, 0.0285, METAL, det, 24, 0.0012))
        out.append(C.slab("strap_hi", base + tilt * 0.17 + back * 0.004, (side, tilt, back), (0.2, 0.014, 0.062), GRAFT, det, 0.002))
        out.append(C.slab("strap_lo", base + tilt * 0.035 + back * 0.004, (side, tilt, back), (0.2, 0.014, 0.062), GRAFT, det, 0.002))
        out.append(C.slab("status", base + tilt * 0.1 + back * 0.0285, (side, tilt, back), (0.012, 0.05, 0.002), GLOW, False))
        if det:
            out.append(C.cable("feed", [base - tilt * 0.01 - side * 0.03, base - tilt * 0.06 - side * 0.07 - back * 0.02, V((0.02, 0.135, 1.27)), V((0.0, 0.125, 1.22))], 0.006, RUBBER, True))
        for k in (-1, 1):
            p = base + side * k * 0.08 + tilt * 0.1 - back * 0.03
            out.append(C.cyl("standoff", p, p - back * 0.03, 0.008, STEEL, det, 12, 0.0006))

    hi, lo = both(build)
    C.add_piece("pod", "chest", hi, lo)
    views = (("back", (1.2, 3.2, 2.2), (0.1, 0.1, 1.45), 85), ("close", (0.75, 1.1, 1.75), (0.12, 0.15, 1.47), 60))

# ====================================================================== AD-2 arc projector, stowed
elif PART == "ad2_arc_projector":
    hinge = V((-0.14, 0.14, 1.585))
    head_top = hinge + V((0.0, 0.055, -0.01))
    down = V((0.0, 0.1, -1.0)).normalized()

    def build(det, out):
        out.append(C.slab("block", hinge - Z * 0.03 - Y * 0.02, (X, Y, Z), (0.085, 0.07, 0.045), METAL, det, 0.004))
        out.append(C.slab("pad", hinge - Z * 0.055 - Y * 0.02, (X, Y, Z), (0.1, 0.085, 0.01), GRAFT, det, 0.002))
        out.append(C.cyl("pin", hinge - X * 0.045, hinge + X * 0.045, 0.011, STEEL, det, 16, 0.001))
        for s in (-1, 1):
            out.append(C.cyl("strut", hinge + X * s * 0.028, head_top + X * s * 0.03, 0.0065, METAL, det, 10, 0.0006))
        out.append(C.cyl("body", head_top, head_top + down * 0.11, 0.027, GRAFT, det, 24, 0.0012))
        out.append(C.cyl("tail", head_top - down * 0.012, head_top, 0.016, COPPER, det, 16, 0.001))
        if det:
            for k in range(8):
                p = head_top + down * (0.018 + k * 0.0095)
                out.append(C.cyl("fin", p, p + down * 0.0035, 0.033, METAL, True, 24, 0.0004))
        nose = head_top + down * 0.11
        out.append(C.cyl("nose", nose, nose + down * 0.014, 0.023, METAL, det, 20, 0.001))
        out.append(C.cyl("window", nose + down * 0.014, nose + down * 0.0155, 0.012, GLOW, False, 14, 0.0))
        u = down.cross(X).normalized()
        for k in range(3):
            a = math.radians(90 + k * 120)
            r = X * math.cos(a) + u * math.sin(a)
            out.append(C.cyl("prong", nose - down * 0.02 + r * 0.029, nose + down * 0.07 + r * 0.016, 0.004, STEEL, det, 8, 0.0, r2=0.0015))
            out.append(C.cyl("prong_root", nose - down * 0.035 + r * 0.03, nose - down * 0.015 + r * 0.03, 0.006, COPPER, det, 10, 0.0005))
        out.append(C.slab("status", hinge - Z * 0.03 + Y * 0.0155, (X, Z, Y), (0.03, 0.005, 0.002), GLOW, False))

    hi, lo = both(build)
    C.add_piece("turret", "chest", hi, lo)
    views = (("back", (-1.2, 3.2, 2.2), (-0.1, 0.1, 1.45), 85), ("close", (-0.75, 1.1, 1.75), (-0.13, 0.15, 1.5), 60))

# ====================================================================== KR-5 ram thrusters
elif PART == "kr5_ram_thrusters":
    def build(det, out):
        for s in (-1, 1):
            top = V((s * 0.085, 0.175, 1.5))
            axis = V((s * 0.12, 0.1, -1.0)).normalized()
            bot = top + axis * 0.2
            out.append(C.cyl("nacelle", top, bot, 0.04, GRAFT, det, 24, 0.002, r2=0.046))
            out.append(C.cyl("intake", top - axis * 0.012, top, 0.034, METAL, det, 20, 0.001))
            out.append(C.cyl("throat", bot, bot + axis * 0.02, 0.03, STEEL, det, 20, 0.001))
            out.append(C.cyl("bell", bot + axis * 0.02, bot + axis * 0.075, 0.03, STEEL, det, 24, 0.001, r2=0.052))
            out.append(C.cyl("glow", bot + axis * 0.068, bot + axis * 0.07, 0.044, GLOW, False, 20, 0.0))
            if det:
                for k in range(5):
                    p = top + axis * (0.03 + k * 0.03)
                    out.append(C.cyl("rib", p, p + axis * 0.006, 0.043 + k * 0.0016, METAL, True, 24, 0.0006))
            mid = top + axis * 0.1
            out.append(C.cyl("mount", mid - Y * 0.035, mid - Y * 0.062, 0.014, METAL, det, 12, 0.001))
            out.append(C.slab("seam", mid + Y * 0.0435 + axis * 0.0, (X, axis, Y), (0.003, 0.11, 0.002), GLOW, False))
        out.append(C.cyl("bottle", V((0.0, 0.165, 1.5)), V((0.0, 0.16, 1.36)), 0.028, OLIVE, det, 20, 0.004))
        out.append(C.cyl("bottle_band", V((0.0, 0.1645, 1.47)), V((0.0, 0.164, 1.455)), 0.0287, HAZARD, det, 20, 0.0))
        out.append(C.cyl("valve", V((0.0, 0.165, 1.5)), V((0.0, 0.166, 1.52)), 0.012, STEEL, det, 12, 0.001))
        out.append(C.cyl("manifold", V((-0.085, 0.17, 1.49)), V((0.085, 0.17, 1.49)), 0.009, STEEL, det, 10, 0.0006))

    hi, lo = both(build)
    C.add_piece("thrusters", "chest", hi, lo)
    views = (("back", (0.9, 3.2, 2.0), (0.0, 0.1, 1.4), 85), ("close", (0.6, 1.2, 1.55), (0.0, 0.15, 1.42), 60))

# ====================================================================== TC-4 thermoptic shroud
elif PART == "tc4_thermoptic_shroud":
    # (bone, point outside the body, direction to cast)
    SPOTS = []
    for sx in (-1, 1):
        SPOTS += [("chest", (sx * 0.085, -0.6, 1.47), (0, 1, 0)), ("chest", (sx * 0.06, -0.6, 1.33), (0, 1, 0)),
                  ("spine", (sx * 0.07, -0.6, 1.2), (0, 1, 0)), ("chest", (sx * 0.1, 0.6, 1.45), (0, -1, 0)),
                  ("chest", (sx * 0.06, 0.6, 1.3), (0, -1, 0)), ("spine", (sx * 0.07, 0.6, 1.17), (0, -1, 0)),
                  ("thigh." + ("L" if sx > 0 else "R"), (sx * 0.1, -0.6, 0.8), (0, 1, 0)),
                  ("thigh." + ("L" if sx > 0 else "R"), (sx * 0.5, 0.0, 0.72), (-sx, 0, 0)),
                  ("shin." + ("L" if sx > 0 else "R"), (sx * 0.11, -0.6, 0.38), (0, 1, 0)),
                  ("shin." + ("L" if sx > 0 else "R"), (sx * 0.5, 0.0, 0.3), (-sx, 0, 0))]
        side = "L" if sx > 0 else "R"
        a, b, c = body.joint("upper_arm." + side), body.joint("forearm." + side), body.joint("hand." + side)
        for bone, p0, p1, ts in (("upper_arm." + side, a, b, (0.35, 0.7)), ("forearm." + side, b, c, (0.3, 0.65))):
            d = (p1 - p0).normalized()
            for t in ts:
                for n0 in (V((sx, 0, 0)), V((0, -1, 0))):
                    n = (n0 - d * n0.dot(d)).normalized()
                    p = p0.lerp(p1, t)
                    SPOTS.append((bone, tuple(p + n * 0.3), tuple(-n)))
    by_bone = {}
    for bone, o, d in SPOTS:
        hit, n = body.cast(V(o), V(d), ("suit",), 1.0)
        if hit is None:
            continue
        by_bone.setdefault(bone, []).append((hit, n))
    hexagon = [(math.cos(math.radians(60 * k)) * 0.016, math.sin(math.radians(60 * k)) * 0.016) for k in range(6)]
    inner = [(x * 0.55, y * 0.55) for x, y in hexagon]
    for bone, pts in by_bone.items():
        def build(det, out, pts=pts):
            for hit, n in pts:
                fr = C.frame_at(hit - n * 0.001, n, Z if abs(n.z) < 0.9 else Y)
                out.append(C.prism("stud", hexagon, fr, 0.0055, METAL, det, 0.001))
                o, U, Vv, N = fr
                out.append(C.prism("lens", inner, (o + N * 0.0055, U, Vv, N), 0.0012, GLOW, False))
        hi, lo = both(build)
        C.add_piece("studs_" + bone.replace(".", "_"), bone, hi, lo)
    views = (("front", (0.9, -3.6, 1.5), (0.0, 0.0, 1.1), 85), ("back", (-0.9, 3.6, 1.5), (0.0, 0.0, 1.1), 85))

# ====================================================================== NT-5 mesh arm
elif PART == "nt5_mesh_arm":
    a, b = body.joint("forearm.L"), body.joint("hand.L")
    d = (b - a).normalized()
    u = d.cross(Z).normalized()
    v = d.cross(u).normalized()
    L = (b - a).length
    R0, R1 = 0.055, 0.044

    def build(det, out):
        out.append(C.cyl("sleeve", a + d * 0.02, a + d * (L - 0.01), R0 - 0.006, RUBBER, det, 20, 0.0, r2=R1 - 0.006))
        out.append(C.cyl("driver", a + d * 0.0, a + d * 0.03, R0 + 0.004, METAL, det, 24, 0.0014))
        out.append(C.cyl("driver_glow", a + d * 0.03, a + d * 0.0315, R0 + 0.001, GLOW, False, 24, 0.0))
        out.append(C.cyl("slip", a + d * (L - 0.025), a + d * (L - 0.005), R1 + 0.002, METAL, det, 24, 0.0012))
        out.append(C.cyl("slip_glow", a + d * (L - 0.005), a + d * (L - 0.0035), R1 - 0.002, GLOW, False, 20, 0.0))
        if det:
            for k in range(12):
                turns = 1.6 if k % 2 == 0 else -1.6
                pts = []
                for i in range(19):
                    t = i / 18
                    ang = k * 2 * math.pi / 12 + turns * 2 * math.pi * t
                    r = (R0 + (R1 - R0) * t) - 0.002
                    pts.append(a + d * (0.032 + (L - 0.06) * t) + (u * math.cos(ang) + v * math.sin(ang)) * r)
                out.append(C.cable("strand", pts, 0.0075, GRAFT, True))
        else:
            out.append(C.cyl("braid", a + d * 0.032, a + d * (L - 0.028), R0 + 0.004, GRAFT, False, 20, 0.0, r2=R1 + 0.004))
        for k in range(3):
            ang = math.radians(k * 120 + 30)
            r = u * math.cos(ang) + v * math.sin(ang)
            out.append(C.slab("clamp", a + d * (L * 0.48) + r * ((R0 + R1) / 2 + 0.006), (d, d.cross(r).normalized(), r), (L * 0.55, 0.034, 0.005), GRAFT, det, 0.0012))
            out.append(C.slab("clamp_glow", a + d * (L * 0.48) + r * ((R0 + R1) / 2 + 0.009), (d, d.cross(r).normalized(), r), (L * 0.36, 0.0018, 0.0012), GLOW, False))

    hi, lo = both(build)
    C.add_piece("braid", "forearm.L", hi, lo)
    views = (("side", (1.3, -1.3, 1.25), (0.45, 0.0, 1.13), 60), ("front", (1.0, -3.4, 1.7), (0.0, 0.0, 1.3), 85))

# ====================================================================== SX-8 setae bank
elif PART == "sx8_urticating_setae":
    CERAMIC = C.mat_paint(PART + "_ceramic", (0.78, 0.74, 0.66), 0.38)
    MATS.append(CERAMIC)
    o0, d, w, n = arm_frame("L", 0.2)
    o1, _d, _w, _n = arm_frame("L", 0.86)
    L = (o1 - o0).length

    def build(det, out):
        mid = o0.lerp(o1, 0.5)
        out.append(C.slab("bank", mid + n * 0.006, (d, w, n), (L, 0.046, 0.012), METAL, det, 0.003))
        for s in (-1, 1):
            out.append(C.slab("gill", mid + n * 0.002 + w * s * 0.031, (d, w, n), (L * 0.8, 0.014, 0.004), GRAFT, det, 0.001))
            out.append(C.slab("gill_glow", mid + n * 0.0045 + w * s * 0.025, (d, w, n), (L * 0.7, 0.0016, 0.0012), GLOW, False))
        if det:
            for r, ws in enumerate((-0.013, 0.0, 0.013)):
                for k in range(8):
                    t = (k + (0.5 if r == 1 else 0.0)) / 7.5
                    p = o0 + d * (0.012 + (L - 0.024) * t) + w * ws + n * 0.012
                    out.append(C.cyl("port", p, p + n * 0.003, 0.0042, CERAMIC, True, 12, 0.0004))
                    out.append(C.cyl("bore", p + n * 0.0026, p + n * 0.0032, 0.0025, RUBBER, False, 10, 0.0))
            for s in (-1, 1):
                out.append(C.cable("feed", [o0 + w * s * 0.012 + n * 0.008, o0 - d * 0.04 + w * s * 0.014 + n * 0.012, o0 - d * 0.09 + w * s * 0.016 + n * 0.006], 0.0035, RUBBER, True))
        else:
            out.append(C.slab("ports", mid + n * 0.0125, (d, w, n), (L - 0.02, 0.036, 0.002), CERAMIC, False))

    hi, lo = both(build)
    C.add_piece("bank", "forearm.L", hi, lo)
    views = (("side", (1.3, -1.3, 1.25), (0.45, 0.0, 1.13), 60), ("front", (1.0, -3.4, 1.7), (0.0, 0.0, 1.3), 85))

# ====================================================================== LC-6 Lorentz Catcher, folded
elif PART == "lc6_lorentz_catcher":
    a, b = body.joint("forearm.L"), body.joint("hand.L")
    d = (b - a).normalized()
    u = d.cross(Z).normalized()
    v = d.cross(u).normalized()
    L = (b - a).length
    R0, R1 = 0.055, 0.046  # the suit's forearm, elbow to wrist (with the plates)

    def build(det, out):
        ring_at = L - 0.03
        out.append(C.cyl("ring", a + d * (ring_at - 0.016), a + d * (ring_at + 0.012), R1 + 0.011, METAL, det, 32, 0.0014))
        out.append(C.cyl("ring_glow", a + d * (ring_at - 0.004), a + d * (ring_at - 0.001), R1 + 0.0118, GLOW, False, 32, 0.0))
        out.append(C.cyl("ring_lip", a + d * (ring_at + 0.012), a + d * (ring_at + 0.017), R1 + 0.005, GRAFT, det, 32, 0.0006))
        plen = 0.19
        for k in range(8):
            ang = math.radians(22.5 + 45.0 * k)
            r = u * math.cos(ang) + v * math.sin(ang)
            w_ = d.cross(r).normalized()
            # Folded: lying back from the ring toward the elbow, a little proud of the plates.
            t_mid = (ring_at - plen * 0.5) / L
            rad = R0 + (R1 - R0) * t_mid + 0.009
            mid = a + d * (ring_at - plen * 0.5) + r * rad
            out.append(C.slab("petal", mid, (d, w_, r), (plen, 0.026, 0.0055), GRAFT, det, 0.0012))
            out.append(C.slab("petal_glow", mid + r * 0.0032, (d, w_, r), (plen * 0.8, 0.003, 0.0012), GLOW, False))
            pack = a + d * (ring_at - plen * 0.55) + r * (rad + 0.002)
            if det:
                for i in range(7):
                    out.append(C.slab("turn", pack + d * ((i - 3) * 0.0102), (d, w_, r), (0.0072, 0.03, 0.0095), COPPER, True, 0.0007))
            else:
                out.append(C.slab("pack", pack, (d, w_, r), (0.072, 0.03, 0.0095), COPPER, False))
            out.append(C.slab("shoe", a + d * (ring_at - plen + 0.008) + r * rad, (d, w_, r), (0.016, 0.022, 0.0075), METAL, det, 0.001))

    hi, lo = both(build)
    C.add_piece("petals", "forearm.L", hi, lo)
    views = (("side", (1.3, -1.3, 1.25), (0.45, 0.0, 1.13), 60), ("front", (1.0, -3.4, 1.7), (0.0, 0.0, 1.3), 85))

# ====================================================================== HV-3 Harvester Hive, closed
elif PART == "hv3_harvester_hive":
    RED = C.mat_glow(PART + "_red", (1.0, 0.16, 0.09))
    MATS.append(RED)
    ha, hb = body.joint("hand.L"), body.joint("fingers.L")
    dh = (hb - ha).normalized()
    outv = V((1.0, 0.0, 0.0))
    nb = (outv - dh * outv.dot(dh)).normalized()  # back of the hand
    wh = dh.cross(nb).normalized()
    hc = ha + dh * 0.045
    back, _n1 = body.cast(hc + nb * 0.2, -nb, ("suit",), 0.4)
    palm, _n2 = body.cast(hc - nb * 0.2, nb, ("suit",), 0.4)
    back = back if back else hc + nb * 0.018
    palm = palm if palm else hc - nb * 0.018

    def build_hand(det, out):
        # The six cells on the back of the hand round a boss.
        out.append(C.cyl("cell_plate", back, back + nb * 0.0016, 0.019, METAL, det, 6, 0.0004))
        out.append(C.cyl("cell_boss", back + nb * 0.0016, back + nb * 0.0036, 0.0045, GRAFT, det, 6, 0.0003))
        for k in range(6):
            a = math.radians(60 * k + 30)
            p = back + (dh * math.cos(a) + wh * math.sin(a)) * 0.0108 + nb * 0.0016
            out.append(C.cyl("cell", p, p + nb * 0.0012, 0.0045, RED, False, 6, 0.0))
        # The palm: the hex iris, shut, in its rim.
        out.append(C.cyl("vent_rim", palm, palm - nb * 0.003, 0.023, METAL, det, 6, 0.0006))
        out.append(C.cyl("iris", palm - nb * 0.003, palm - nb * 0.0045, 0.02, GRAFT, det, 6, 0.0004))
        if det:
            for k in range(6):
                a = math.radians(60 * k)
                r = dh * math.cos(a) + wh * math.sin(a)
                out.append(C.slab("seam", palm - nb * 0.0047 + r * 0.01, (r, r.cross(nb).normalized(), nb), (0.02, 0.0008, 0.0006), RED, False))

    hi, lo = both(build_hand)
    C.add_piece("hive", "hand.L", hi, lo)

    # The canister along the inner side of the forearm (toward the body's front).
    fa, fb = body.joint("forearm.L"), body.joint("hand.L")
    d = (fb - fa).normalized()
    front = V((0.0, -1.0, 0.0))
    nf = (front - d * front.dot(d)).normalized()
    wf = d.cross(nf).normalized()

    def surf(t):
        p = fa.lerp(fb, t)
        hit, _n = body.cast(p + nf * 0.25, -nf, ("suit",), 0.5)
        return hit if hit else p + nf * 0.045

    c0, c1 = surf(0.3) + nf * 0.011, surf(0.9) + nf * 0.011

    def build_can(det, out):
        out.append(C.cyl("canister", c0, c1, 0.0115, GRAFT, det, 6, 0.001))
        for t in (0.0, 0.5, 1.0):
            p = c0.lerp(c1, t)
            out.append(C.cyl("band", p - d * 0.005, p + d * 0.005, 0.0128, METAL, det, 6, 0.0006))
        L = (c1 - c0).length
        for k in range(3):
            p = c0 + d * (L * (0.18 + 0.32 * k)) + nf * 0.0112
            out.append(C.slab("window", p, (d, wf, nf), (L * 0.22, 0.012, 0.0015), RUBBER, det, 0.0004))
            out.append(C.slab("strip", p - wf * 0.0062 + nf * 0.0004, (d, wf, nf), (L * 0.2, 0.0012, 0.001), RED, False))
        if det:
            out.append(C.cable("feed", [c1 + d * 0.004, c1 + d * 0.03 - nf * 0.004, palm + dh * -0.01 - nb * 0.006], 0.004, RUBBER, True))

    hi, lo = both(build_can)
    C.add_piece("canister", "forearm.L", hi, lo)
    views = (("side", (1.3, -1.3, 1.25), (0.45, 0.0, 1.1), 60), ("hand", (0.95, -0.55, 0.95), (0.5, 0.0, 0.92), 40))

# Plan 2026. Body-space coordinates in metres, +Y aft. The shoulder launches sit on opposite sides.
elif PART == "vj4_vector_thrusters":
    def build(det, out):
        for sign in (-1, 1):
            p = V((0.122 * sign, 0.145, 1.40))
            d = (Z - X * sign * 0.23 - Y * 0.25).normalized()
            out.append(C.slab("yoke", p - Y * 0.034, (X, Y, Z), (0.082, 0.057, 0.144), METAL, det, 0.006))
            out.append(C.cyl("vessel", p - d * 0.055, p + d * 0.108, 0.045, GRAFT, det, 12, 0.004, 0.032))
            for i in range(5):
                q = p + d * (0.09 - i * 0.012)
                out.append(C.cyl("rib", q, q + d * 0.006, 0.037 + i * 0.001, METAL, det, 12))
            out.append(C.cyl("valve", p - d * 0.057, p - d * 0.07, 0.038, HAZARD, det, 16))
            out.append(C.cyl("gimbal", p - d * 0.068, p - d * 0.093, 0.028, STEEL, det, 16))
            q = p - d * 0.089
            axis = (d - Y * 0.39).normalized()
            out.append(C.cyl("bell", q, q - axis * 0.05, 0.03, METAL, det, 16, 0.002, 0.044))
            out.append(C.cyl("lip", q - axis * 0.046, q - axis * 0.055, 0.045, COPPER, det, 16))
            out.append(C.cyl("throat", q - axis * 0.055, q - axis * 0.056, 0.039, RUBBER, False, 16))
            out.append(C.cyl("jet", q - axis * 0.056, q - axis * 0.057, 0.024, GLOW, False, 16))
            for j in range(3):
                out.append(C.slab("fuel", p + Y * 0.04 - d * (0.008 + 0.013 * j), (X, Y, Z), (0.032, 0.011, 0.005), GLOW, False))
    C.add_piece("jets", "chest", *both(build))

elif PART == "ps2_acoustic_lure":
    def build(det, out):
        p = V((0.189, 0.125, 1.493))
        d = (Z - Y * 0.24).normalized()
        out.append(C.slab("lock", p - Y * 0.032, (X, Y, Z), (0.082, 0.085, 0.09), GRAFT, det, 0.005))
        out.append(C.cyl("cassette", p - d * 0.058, p + d * 0.086, 0.057, METAL, det, 8, 0.003))
        for i in range(2):
            q = p + d * (0.016 + i * 0.063)
            out.append(C.cyl("puck", q, q + d * 0.042, 0.06, GRAFT, det, 16))
            out.append(C.cyl("rim", q + d * 0.022, q + d * 0.03, 0.061, HAZARD, det, 16))
            out.append(C.cyl("band", q + d * 0.01, q + d * 0.014, 0.061, GLOW, False, 16))
        out.append(C.cyl("grille", q + d * 0.042, q + d * 0.046, 0.039, STEEL, det, 16))
        for i in range(-2, 3):
            a = q + d * 0.046 + (Y + Z * 0.24) * 0.011 * i
            out.append(C.slab("vent", a, (X, d.cross(X), d), (0.056 - abs(i) * 0.008, 0.006, 0.002), RUBBER, False))
    C.add_piece("cassette", "chest", *both(build))

elif PART == "pd6_piledriver":
    p, d, u, n = arm_frame("R", 0.53)

    def build(det, out):
        out.append(C.prism("cradle", C.chamfer_rect(0.113, 0.045, 0.015), (p - n*0.015, d, -u, n), 0.036, GRAFT, det))
        for i in (-1, 1):
            q = p + u*0.024*i + n*0.029
            out.append(C.cyl("hydraulic", q - d*0.098, q + d*0.051, 0.021, METAL, det, 16))
            out.append(C.cyl("shaft", q + d*0.051, q + d*0.126, 0.014, STEEL, det, 16))
            for j in range(4):
                r = q + d*(0.032-j*0.026)
                out.append(C.cyl("gasket", r, r+d*0.009, 0.023, COPPER if j == 0 else RUBBER, det, 16))
        for j in range(3):
            out.append(C.slab("pressure", p + d*(0.02-j*0.03) + n*0.052, (d, -u, n), (0.015, 0.065, 0.006), GLOW, False))
        out.append(C.slab("hammer", p + d*0.133 + n*0.022, (d, -u, n), (0.039, 0.112, 0.055), HAZARD, det, 0.006))
    C.add_piece("driver", "forearm.R", *both(build))

elif PART == "cw7_crosswire":
    def build(det, out):
        p = V((-0.207, 0.107, 1.497))
        out.append(C.slab("housing", p, (X, Y, Z), (0.095, 0.072, 0.177), GRAFT, det, 0.006))
        for i in (-1, 1):
            q = p + X * 0.025 * i
            out.append(C.cyl("cell", q - Z * 0.058 + Y * 0.042, q + Z * 0.06 + Y * 0.042, 0.015, HAZARD, det, 12))
            d = (Z + X * i * 0.32).normalized()
            a = q + Z * 0.075
            out.append(C.cyl("pivot", a - Y * 0.027, a + Y * 0.04, 0.016, STEEL, det, 12))
            out.append(C.slab("aerial", a + d * 0.076, (Y.cross(d), Y, d), (0.025, 0.021, 0.15), HAZARD, det, 0.002))
            out.append(C.slab("signal", a + d * 0.105 + Y * 0.011, (Y.cross(d), Y, d), (0.009, 0.002, 0.064), GLOW, False))
        for i in (-1, 1):
            out.append(C.slab("clamp", p + Z * i * 0.042 + Y * 0.058, (X, Y, Z), (0.109, 0.013, 0.014), METAL, det))
    C.add_piece("fork", "chest", *both(build))

elif PART == "bl8_breakwater":
    def build(det, out):
        for s in (-1, 1):
            p = V((0.159 * s, 0.144, 1.25))
            d = (Z - X * 0.13 * s).normalized()
            u = Y.cross(d)
            out.append(C.slab("brace", p + d * 0.077 - Y * 0.036, (u, Y, d), (0.097, 0.083, 0.179), GRAFT, det, 0.006))
            out.append(C.cyl("pylon", p - d * 0.054, p + d * 0.174, 0.037, GRAFT, det, 8, 0.003))
            for i in (-1, 1):
                q = p + u * 0.039 * i + Y * 0.023
                out.append(C.cyl("piston", q - d * 0.13, q + d * 0.167, 0.011, STEEL, det, 12))
            for t in (-0.046, 0.097, 0.164):
                a = p + d * t
                out.append(C.cyl("band", a, a + d * 0.019, 0.054, HAZARD, det, 8))
                out.append(C.cyl("trim", a, a + d * 0.005, 0.055, GLOW if t == 0.164 else HAZARD, det, 8))
            out.append(C.cyl("shaft", p - d * 0.148, p - d * 0.048, 0.026, STEEL, det, 12))
            out.append(C.slab("foot", p - d * 0.146, (u, Y, d), (0.115, 0.106, 0.035), METAL, det, 0.006))
            for i in (-1, 0, 1):
                a = p - d * 0.156 + u * i * 0.038
                out.append(C.slab("tread", a, (u, Y, d), (0.022, 0.111, 0.034), RUBBER, det, 0.003))
    C.add_piece("projectors", "spine", *both(build))

elif PART == "xs4_switchback":
    # The front of the wrist: the SX-8 bank and the NT-5 driver have the back of this forearm.
    a, b = body.joint("forearm.L"), body.joint("hand.L")
    d = (b - a).normalized()
    n = (-Y - d * (-Y).dot(d)).normalized()
    u = d.cross(n).normalized()
    L = (b - a).length
    hit, _n = body.cast(a.lerp(b, 0.66) + n * 0.25, -n, ("suit",), 0.5)
    c = hit + n * 0.004
    axis = a.lerp(b, 0.66)
    R = (hit - axis).length

    def build(det, out):
        for t in (-0.062, 0.062):
            m = axis + d * t
            out.append(C.cyl("clamp", m - d * 0.012, m + d * 0.012, R + 0.006, METAL, det, 28, 0.0012))
            out.append(C.cyl("seal", m - d * 0.0135, m + d * 0.0135, R + 0.004, RUBBER, det, 28, 0.0))

        def plate(name, lift, half_l, half_w, cut, depth, mat):
            out.append(C.prism(name, C.chamfer_rect(half_l, half_w, cut), (c + n * lift, d, u, n), depth, mat, det, 0.0012))

        plate("shoe", 0.0, 0.082, 0.034, 0.011, 0.014, METAL)
        plate("case", 0.014, 0.076, 0.036, 0.010, 0.012, GRAFT)
        for s in (-1, 1):
            q = c + u * s * 0.039 + n * 0.013
            out.append(C.cyl("coil", q - d * 0.046, q + d * 0.046, 0.0085, COPPER, det, 12, 0.0006))
            out.append(C.slab("rail", q + u * s * 0.009 - n * 0.004, (d, u, n), (0.108, 0.007, 0.010), METAL, det, 0.0012))
            for e in (-1, 1):
                out.append(C.slab("lug", q + d * e * 0.054, (d, u, n), (0.017, 0.019, 0.026), HAZARD, det, 0.002))
        top = c + n * 0.026
        out.append(C.cyl("bezel", top, top + n * 0.008, 0.034, STEEL, det, 32, 0.0010))
        out.append(C.cyl("dial", top + n * 0.008, top + n * 0.010, 0.029, RUBBER, det, 32, 0.0))
        for s, mat in ((1, GLOW), (-1, HAZARD)):
            pts = [(s * x * 0.00075, s * y * 0.00075) for x, y in ((-17, 3), (5, 3), (5, -1), (19, 6.5), (5, 16), (5, 10), (-17, 10))]
            out.append(C.prism("chevron", pts, (top + n * 0.010, d, u, n), 0.0012, mat, False, 0.0))
        for s in (-1, 1):
            out.append(C.slab("signal", c + d * s * 0.057 + n * 0.0265, (d, u, n), (0.004, 0.030, 0.0014), GLOW, False))

    C.add_piece("cuff", "forearm.L", *both(build))
    views = (("side", (0.7, -1.5, 1.2), (0.40, 0.0, 1.05), 60), ("front", (0.9, -3.4, 1.6), (0.0, 0.0, 1.25), 85))

elif PART == "rk8_requisition_key":
    # Keep the shoulder launchers clear. The radio clips to the yoke between the shoulder blades.
    p, _ = body.surface_toward((0.0, 0.0, 1.495), -Y)

    def build(det, out):
        def plate(name, offset, half_width, half_height, bevel, depth, mat):
            frame = (p + V(offset), -X, Z, Y)
            out.append(C.prism(name, C.chamfer_rect(half_width, half_height, bevel), frame,
                               depth, mat, det, 0.0014))

        plate("shoe", (0, -0.018, 0), 0.066, 0.079, 0.011, 0.032, METAL)
        plate("seal", (0, 0.013, 0), 0.059, 0.072, 0.011, 0.008, RUBBER)
        plate("receiver", (0, 0.021, 0), 0.061, 0.075, 0.012, 0.032, GRAFT)
        plate("socket", (0, 0.053, 0.016), 0.036, 0.044, 0.006, 0.005, METAL)
        plate("cassette", (0, 0.058, 0.016), 0.03, 0.038, 0.005, 0.008, OLIVE)
        out.append(C.slab("pull", p + V((0, 0.067, -0.01)), (X, Y, Z), (0.069, 0.009, 0.012), HAZARD, det))
        for side in (-1, 1):
            for i in range(5):
                r = p + V((side * 0.048, 0.054, 0.028 - i * 0.011))
                out.append(C.slab("sink", r, (X, Y, Z), (0.016, 0.008, 0.005), METAL, det))
            for end in (-1, 1):
                r = p + V((side * 0.046, 0.053, end * 0.056))
                out.append(C.cyl("bolt", r, r + Y * 0.002, 0.005, STEEL, det, 12))
        key = p + V((0, 0.066, 0.026))
        out.append(C.cyl("collar", key, key + Y * 0.005, 0.018, STEEL, det, 20))
        out.append(C.cyl("rotary", key + Y * 0.005, key + Y * 0.013, 0.014, RUBBER, det, 16))
        out.append(C.slab("index", key + V((0, 0.013, 0.007)), (X, Y, Z), (0.003, 0.003, 0.011), GLOW, False))
        for i in range(4):
            r = p + V(((i - 1.5) * 0.014, 0.054, -0.05))
            out.append(C.slab("link", r, (X, Y, Z), (0.009, 0.004, 0.006), GLOW, False))
        root = p + V((-0.039, 0.037, 0.071))
        axis = (Z - X * 0.43 + Y * 0.12).normalized()
        for start, end, radius, mat in [(0, 0.022, 0.014, METAL), (0.022, 0.032, 0.011, STEEL),
                                          (0.032, 0.059, 0.009, RUBBER), (0.059, 0.236, 0.004, GRAFT),
                                          (0.236, 0.245, 0.005, HAZARD)]:
            out.append(C.cyl("whip", root + axis * start, root + axis * end, radius, mat, det, 12))
        feed = p + V((0.036, 0.038, 0.073))
        out.append(C.cyl("plug", feed, feed + Z * 0.021, 0.011, COPPER, det, 12))
        out.append(C.cable("uplink", [feed + Z * 0.02, feed + V((0.006, 0, 0.05)),
                                      feed + V((0.03, -0.04, 0.075)), feed + V((0.04, -0.105, 0.03))],
                           0.006, RUBBER, det))

    C.add_piece("radio", "chest", *both(build))
    views = (("back", (0.65, 2.15, 1.85), (0, 0, 1.47), 85), ("close", (-0.32, 0.77, 1.67), p, 65))

else:
    raise SystemExit("unknown part " + PART)

C.run(PART, args, MATS, views)
