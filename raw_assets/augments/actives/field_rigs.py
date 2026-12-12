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
else:
    raise SystemExit("Expected PS-2 output path")
K.export(args.out)
