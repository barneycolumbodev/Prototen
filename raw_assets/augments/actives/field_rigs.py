"""Moving hardware. Run with tools/blender.sh .../field_rigs.py --out assets/augments/<id>/<id>.gltf"""
import math
import os
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import _kit as K
from _kit import hs

end = 15
args = K.init("field", end, "0,5,10,15")
parts = []


def disc(r, z, h, mat, x=0, y=0, sides=24):
    parts.append(K.piece(hs.cyl_z(mat, r, h, (x, y, z), verts=sides), mat, min(0.0012, h / 5), 1))


def block(size, at, mat, yaw=0):
    parts.append(K.piece(hs.box(mat, size, at, (0, 0, yaw)), mat, min(min(size)/5, 0.004), 1))


def join(name, pivot=(0, 0, 0)):
    ob = K.part(name, parts, pivot)
    parts.clear()
    return ob


if "ps2_acoustic_lure" in args.out:
    disc(0.061, 0.021, 0.042, "graft", sides=12)
    disc(0.063, 0.017, 0.006, "glow")
    disc(0.051, 0.045, 0.01, "copper")
    disc(0.041, 0.051, 0.006, "gunmetal")
    for i in range(-2, 3):
        block((0.06 - abs(i)*0.009, 0.007, 0.002), (0, i*0.012, 0.055), "polymer")
    join("puck")
    fins = []
    for i in range(3):
        a = math.tau * i / 3
        x, y = math.cos(a), math.sin(a)
        block((0.063, 0.016, 0.013), (x*0.027, y*0.027, 0.066), "steel", a)
        block((0.01, 0.017, 0.014), (x*0.005, y*0.005, 0.066), "glow", a)
        fins.append((join("leaf" + str(i), (x*0.057, y*0.057, 0.066)), x, y))
    K.capture_rest()
    for ob, x, y in fins:
        K.track(ob, [(0, (0, 0, 0), (0, 0, 0)), (end, (x*0.052, y*0.052, 0.01), (-y*36, x*36, 0))])
elif "sr1_spotter_drone" in args.out:
    block((0.24, 0.09, 0.05), (0, 0, 0), "graft")
    block((0.16, 0.094, 0.012), (0.01, 0, 0.014), "glow")
    for s in (-1, 1):
        block((0.33, 0.024, 0.019), (0, 0, 0), "gunmetal", s*0.82)
    disc(0.04, -0.036, 0.042, "gunmetal", 0.08)
    disc(0.032, -0.057, 0.008, "copper", 0.08)
    disc(0.023, -0.065, 0.012, "glow", 0.08)
    join("fuselage")
    for i in range(4):
        a = math.tau*(i+0.5)/4
        x, y = math.cos(a)*0.165, math.sin(a)*0.165
        disc(0.074, 0, 0.022, "gunmetal", x, y)
        disc(0.067, 0, 0.024, "graft", x, y)
        disc(0.018, 0, 0.036, "copper", x, y, 12)
        disc(0.007, -0.02, 0.005, "glow", x, y, 8)
        for k in range(3):
            block((0.127, 0.012, 0.027), (x, y, 0), "polymer", k*math.pi/3)
        join("fan" + str(i), (x, y, 0))
elif "gl2_grapple_winch" in args.out:
    parts.extend(K.forearm(side=-1, top_gap=True))
    block((0.225, 0.065, 0.028), (-0.135, 0, 0.052), "gunmetal")
    for s in (-1, 1):
        block((0.211, 0.01, 0.013), (-0.125, s*0.031, 0.069), "steel")
    join("forearm")
    disc(0.047, 0.077, 0.024, "copper", -0.158)
    for i in range(5):
        disc(0.048, 0.068+i*0.004, 0.002, "polymer", -0.158)
    disc(0.052, 0.092, 0.012, "graft", -0.158, sides=12)
    disc(0.033, 0.099, 0.006, "steel", -0.158, sides=8)
    disc(0.024, 0.103, 0.004, "gunmetal", -0.158)
    for i in range(8):
        a = i*math.pi/4
        block((0.011, 0.004, 0.003), (-0.158+0.04*math.cos(a), 0.04*math.sin(a), 0.099), "glow", a)
    reel = join("reel", (-0.158, 0, 0.077))
    for a, b, r, mat in [(-0.115, -0.022, 0.02, "graft"), (-0.02, -0.009, 0.021, "steel"),
                         (-0.025, -0.02, 0.021, "glow"), (-0.01, 0, 0.014, "polymer")]:
        parts.append(K.piece(hs.cyl_x("fairlead", r, a, b, verts=20, z=0.084), mat))
    shoe = join("fairlead", (0, 0, 0.084))
    wrist, palm, fingers, thumb = K.hand(side=-1)
    K.capture_rest()
    K.curl(fingers, thumb, 0, 11, end, stagger=1)
    K.track(wrist, [(0, (0, 0, 0), (0, 0, 0)), (end, (0, 0, 0), (0, 24, -6))])
    K.track(shoe, [(0, (0, 0, 0), (0, 0, 0)), (end, (0.083, 0, 0), (0, 0, 0))])
    K.track(reel, [(0, (0, 0, 0), (0, 0, 0)), (end, (0, 0, 0), (0, 0, -150))])
else:
    raise SystemExit("Expected PS-2, SR-1 or GL-2 output path")
K.export(args.out, animated="sr1_spotter_drone" not in args.out)
