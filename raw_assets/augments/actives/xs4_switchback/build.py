"""XS-4 wrist exchanger. Run with bpy 5.2 from the repository root.
python raw_assets/augments/actives/xs4_switchback/build.py -- --out assets/augments/xs4_switchback/xs4.gltf
Add --preview <stem> to render four positions of the half-turn.
"""
import math
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import _kit as K
from _kit import hs, piece

END = 36
args = K.init("xs4", END, "2,9,13,23", "hero")
K.mat("ceramic", (0.49, 0.52, 0.45), 0.32, 0.38)
K.mat("rescue", (0.94, 0.18, 0.012), 0.43, 0.22)
K.mat("send", (0.12, 0.43, 0.52), 0.27, emission=((0.03, 0.84, 1.0), 2.2))
K.mat("return", (0.7, 0.22, 0.014), 0.29, emission=((1.0, 0.29, 0.03), 2.2))
X = -0.112


def plate(x, y, z, a, b, h, cut, mat):
    edge = [(-a+cut, -b), (a-cut, -b), (a, -b+cut), (a, b-cut),
            (a-cut, b), (-a+cut, b), (-a, b-cut), (-a, -b+cut)]
    return piece(K.poly_plate("plate", edge, h, (x, y, z), v=(0, 1, 0)), mat, 0.0009)


def drum(r, z, h, mat):
    return piece(hs.cyl_z("disc", r, h, (X, 0, z), 40), mat, 0.00065)


# Two band clamps carry the stator above the armour, with exposed windings
# on each side under protective rails. Dimensions in metres.
case = K.forearm(side=-1)
for x in (-0.18, -0.049):
    r = K.r_at(x) + 0.006
    case += [piece(K.ring("clamp", x-0.013, x+0.013, r, r-0.008), "gunmetal"),
             piece(K.ring("rubber", x-0.008, x+0.008, r+0.001, r-0.004), "polymer")]
case += [plate(X, 0, 0.032, 0.087, 0.037, 0.016, 0.012, "gunmetal"),
         plate(X, 0, 0.047, 0.081, 0.042, 0.009, 0.012, "graft"),
         plate(X, 0, 0.055, 0.077, 0.038, 0.008, 0.009, "ceramic")]
for s in (-1, 1):
    y = s * 0.041
    case += [piece(hs.cyl_x("coil", 0.009, X-0.05, X+0.05, 12, 0.045, y), "copper"),
             piece(hs.box("rail", (0.116, 0.008, 0.011), (X, y*1.19, 0.034)), "gunmetal", 0.0015)]
    for i in range(-6, 7):
        x = X + i * 0.007
        case.append(piece(hs.cyl_x("winding", 0.0098, x-0.001, x+0.001, 12, 0.045, y), "graft", 0))
    for x in (X-0.058, X+0.058):
        case += [plate(x, y, 0.027, 0.011, 0.011, 0.032, 0.004, "gunmetal"),
                 plate(x, y, 0.057, 0.009, 0.008, 0.005, 0.002, "rescue"),
                 piece(hs.cyl_z("lock", 0.0043, 0.003, (x, y, 0.063), 8), "steel"),
                 piece(hs.cyl_z("socket", 0.0025, 0.001, (x, y, 0.0646), 6), "weave", 0)]
    for i in range(4):
        x = X + s * (0.051 + 0.005 * i)
        case.append(piece(hs.box("vent", (0.0026, 0.020, 0.001), (x, s*0.021, 0.063),
                                 (0, 0, -0.32)), "weave", 0.0003))
case += [drum(0.048, 0.061, 0.012, "gunmetal"), drum(0.0455, 0.067, 0.004, "steel"),
         drum(0.0435, 0.069, 0.003, "graft"), drum(0.035, 0.071, 0.002, "send")]
for i in range(40):
    a = math.tau * i / 40
    size = 0.005 if i % 5 == 0 else 0.0025
    case.append(piece(hs.box("index", (size, 0.0018, 0.001), (X+0.0395*math.cos(a), 0.0395*math.sin(a), 0.0705),
                             (0, 0, a)), "rescue" if i % 5 == 0 else "steel", 0))
case += [hs.text("id", "XS-4", 0.015, (X-0.067, 0.028, 0.0631), (0, 0, -math.pi/2), K.M["weave"]),
         hs.text("id", "04", 0.016, (X+0.054, 0.004, 0.0631), (0, 0, -math.pi/2), K.M["weave"])]
K.part("housing", case)

# The opposing chevrons actually trade places. Their colours match the HUD.
rotor = [drum(0.0325, 0.073, 0.004, "gunmetal"), drum(0.03, 0.075, 0.002, "weave")]
for sign, mat in ((1, "send"), (-1, "return")):
    outline = [(-17, 3), (-17, 10), (5, 10), (5, 16), (19, 6.5), (5, -1), (5, 3)]
    pts = [(sign*y*0.001, -sign*x*0.001) for x, y in outline]
    rotor.append(piece(K.poly_plate("arrow", pts, 0.001, (X, 0, 0.076), v=(0, 1, 0)), mat, 0.00025))
    path = [(X+sign*0.027*math.cos(a*0.1), 0.027*math.sin(a*0.1), 0.076) for a in range(-13, 14)]
    rotor.append(piece(K.tube("arc", path, 0.0014), mat, 0))
switch = K.part("rotor", rotor, (X, 0, 0.072))
wrist, palm, fingers, thumb = K.hand(-1)
K.capture_rest()
K.track(switch, [(f, (0, 0, h), (0, 0, angle)) for f, h, angle in (
    (0, 0, 0), (6, 0.003, -10), (11, 0.009, 79), (16, 0.002, 187), (20, 0, 180), (END, 0, 180))])
K.track(wrist, [(f, (0, 0, 0), (0, bend, tilt)) for f, bend, tilt in (
    (0, 24, 6), (7, -12, 2), (14, 2, -6), (END, 22, -4))])
K.curl(fingers, thumb, 4, 12, END, (7, 11, 10), (67, 88, 51), which=("ring", "little"), stagger=1)
for i, finger in enumerate(("index", "middle")):
    base = fingers[finger][0]
    K.key(base, 10, drot=(0, 0, (i*2-1)*8))
    K.key(base, END, drot=(0, 30, 0))
if args.out:
    K.export(args.out)
if args.preview:
    K.render_previews(args.preview, {"hero": ((-0.22, -0.29, 0.46), (-0.062, 0, 0.04), 0)})
