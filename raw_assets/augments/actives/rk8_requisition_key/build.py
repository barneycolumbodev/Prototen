"""RK-8 recovery transponder and two-handed commit animation, bpy 5.2.
python raw_assets/augments/actives/rk8_requisition_key/build.py -- --out assets/augments/rk8_requisition_key/rk8.gltf
"""
import math
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import _kit as K
from _kit import hs, piece

END = 36
args = K.init("rk8", END, "8,19,27,34", "fp")
K.mat("enamel", (0.42, 0.43, 0.34), 0.35, 0.32)
K.mat("rescue", (0.83, 0.083, 0.012), 0.4, 0.3)
K.mat("signal", (0.06, 0.28, 0.22), 0.27, emission=((0.08, 1.0, 0.71), 2.3))
K.mat("confirm", (0.85, 0.19, 0.004), 0.3, emission=((1.0, 0.28, 0.008), 2.0))
X = -0.094


def box(loc, dims, mat, bevel=0.001, angle=0):
    return piece(hs.box("block", dims, loc, (0, 0, angle)), mat, bevel)


def disc(z, radius, h, mat):
    return piece(hs.cyl_z("disc", radius, h, (X, 0, z), 40), mat, 0.0006)


def sleeve(side):
    return K.forearm(side) + [
        piece(hs.cyl_x("joint", 0.023, -0.015, 0.015, 18), "polymer"),
        piece(K.ring("seal", -0.009, -0.003, 0.032, 0.021), "rescue"),
    ]


# Two clamp saddles and a recessed bezel. The top rim shields the plunger.
case = sleeve(-1)
for x in (X-0.061, X+0.061):
    r = K.r_at(x) + 0.005
    case += [piece(K.ring("band", x-0.011, x+0.011, r, r-0.007), "gunmetal"),
             piece(K.ring("gasket", x-0.006, x+0.006, r+0.001, r-0.003), "polymer")]
case += [box((X-0.009, 0, 0.036), (0.175, 0.085, 0.029), "gunmetal", 0.006),
         box((X-0.009, 0, 0.052), (0.167, 0.078, 0.014), "enamel", 0.004),
         box((X-0.068, 0, 0.059), (0.038, 0.036, 0.002), "graft"),
         hs.text("id", "RK-8", 0.014, (X-0.068, 0, 0.0602), (0, 0, -math.pi/2), K.M["enamel"]),
         disc(0.059, 0.048, 0.012, "gunmetal"), disc(0.065, 0.045, 0.004, "steel"),
         disc(0.067, 0.042, 0.004, "weave"), disc(0.069, 0.034, 0.003, "signal"),
         disc(0.071, 0.030, 0.004, "polymer")]
for side in (-1, 1):
    y = side * 0.041
    case += [box((X-0.009, y, 0.048), (0.162, 0.012, 0.022), "rescue", 0.003)]
    for x in (X-0.075, X+0.058):
        case += [piece(hs.cyl_z("fastener", 0.005, 0.003, (x, side*0.028, 0.059), 10), "steel"),
                 piece(hs.cyl_z("socket", 0.0028, 0.001, (x, side*0.028, 0.061), 6), "weave", 0)]
for i in range(32):
    a = math.tau * i / 32
    case.append(box((X+0.038*math.cos(a), 0.038*math.sin(a), 0.069), (0.006, 0.0025, 0.001),
                    "confirm" if i % 4 == 0 else "steel", 0, a))
for i in range(4):
    case.append(box((X+0.058, 0.015-i*0.010, 0.059), (0.016, 0.005, 0.002), "signal", 0.0004, -0.28))
K.part("Cuff", case)

# Matching the key motif on the lock sight.
cap = [disc(0.078, 0.027, 0.017, "rescue"), disc(0.086, 0.024, 0.003, "confirm"),
       disc(0.088, 0.021, 0.002, "graft"),
       piece(hs.cyl_z("key", 0.008, 0.001, (X-0.008, 0, 0.089), 16), "confirm", 0),
       piece(hs.cyl_z("hole", 0.004, 0.001, (X-0.008, 0, 0.0896), 16), "graft", 0),
       box((X+0.007, 0, 0.089), (0.019, 0.004, 0.001), "confirm", 0)]
for x in (X+0.008, X+0.014):
    cap.append(box((x, -0.004, 0.089), (0.004, 0.007, 0.001), "confirm", 0))
button = K.part("Plunger", cap, (X, 0, 0.078))

left, _, fingers, thumb = K.hand(-1)
right = K.empty("Press", (0, 0, 0))
K.parent(K.part("Sleeve", sleeve(1)), right)
wrist, _, tips, thumb_r = K.hand()
K.parent(wrist, right)
for name, segs in tips.items():
    angles = (13, 23, 20) if name == "index" else (57, 78, 40)
    for joint, angle in zip(segs, angles):
        joint.rotation_euler.y = math.radians(angle)
thumb_r[0].rotation_euler.z = math.radians(20)
thumb_r[1].rotation_euler.y = math.radians(28)
thumb_r[2].rotation_euler.y = math.radians(32)
# Place the last pad on the raised key and follow its 10 mm travel.
right.rotation_euler.z = math.radians(122)
K.bpy.context.view_layer.update()
pad = tips["index"][-1].matrix_world @ K.V((0.016, 0, -0.007))
right.location = K.V((X, 0, 0.089)) - pad
K.capture_rest()
K.curl(fingers, thumb, 0, 17, END, (10, 12, 7), (54, 72, 43), stagger=2)
K.track(left, [(0, (0, 0, 0), (0, -16, 7)), (18, (0, 0, 0), (0, 4, 4)),
               (END, (0, 0, 0), (0, 12, 1))])
K.track(right, [(0, (0.26, -0.16, 0.10), (8, -18, 16)),
                (13, (0.118, -0.075, 0.047), (5, -9, 8)),
                (23, (0.016, -0.012, 0.047), (0, -4, 1)),
                (29, (0, 0, 0), (0, 0, 0)),
                (33, (0, 0, -0.010), (0, 0, 0)), (END, (0, 0, -0.010), (0, 0, 0))])
K.track(button, [(f, (0, 0, h), (0, 0, 0)) for f, h in ((0, 0), (29, 0), (33, -0.010), (END, -0.010))])
if args.out:
    K.export(args.out)
if args.preview:
    K.render_previews(args.preview, {"fp": ((-0.25, -0.25, 0.34), (-0.032, 0.015, 0.166), 65)})
