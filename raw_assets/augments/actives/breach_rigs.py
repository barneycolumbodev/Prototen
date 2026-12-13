"""Export one moving assembly with Blender 5.2 and --out assets/augments/<id>/<id>.gltf.
+X forward on first-person hardware. The standing barrier spans the XZ plane.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import _kit as K
from _kit import hs
from breach_finishes import FINISHES

end = 24
args = K.init("breach", end, "0,8,16,24")
parts = []
zero = (0, 0, 0)
finish = next(value for key, value in FINISHES.items() if key in args.out)
if "pd6_piledriver" in args.out:
    K.mat("shell", finish.shell, 0.26, 0.14, coat=0.5)
    K.mat("enamel", finish.trim, 0.3, 0.24, coat=0.5)
    K.mat("signal", finish.light, 0.3, emission=(finish.light, 2.0))
else:
    K.mat("shell", finish.shell, 0.49, 0.33, coat=0.08)
    K.mat("enamel", finish.trim, 0.42, 0.42)
    K.mat("signal", finish.light, 0.35, emission=(finish.light, 0.7))


def box(at, size, material, angle=0):
    parts.append(K.piece(hs.box(material, size, at, (0, 0, angle)), material, min(0.005, min(size)*0.2), 1))


def shaft(a, b, y, z, r, mat):
    parts.append(K.piece(hs.cyl_x(mat, r, a, b, verts=16, y=y, z=z), mat, 0.0007, 1))


def join(name, pivot=zero):
    ob = K.part(name, parts, pivot)
    parts.clear()
    return ob


if "pd6_piledriver" in args.out:
    parts.extend(K.forearm(side=1, top_gap=True))
    box((-0.124, 0, 0.05), (0.244, 0.099, 0.031), "shell")
    for s in (-1, 1):
        y = s * 0.029
        shaft(-0.258, -0.07, y, 0.074, 0.026, "shell")
        shaft(-0.11, 0.052, y, 0.074, 0.015, "steel")
        for j in range(6):
            x = -0.248 + j * 0.023
            shaft(x, x+0.013, y, 0.074, 0.028, "shell" if j%2 else "copper")
        shaft(-0.106, -0.095, y, 0.074, 0.029, "signal")
        shaft(-0.095, -0.065, y, 0.074, 0.031, "enamel")
        parts.append(K.piece(K.tube("return", [(-0.285, y, 0.03), (-0.241, 2*y, 0.059),
                                               (-0.13, 2*y, 0.065), (-0.105, y, 0.078)], 0.005), "polymer"))
    join("manifold")
    wrist, palm, fingers, thumb = K.hand(side=1)
    jaws = []
    for s in (-1, 1):
        y = s * 0.051
        box((-0.058, y, 0.048), (0.164, 0.018, 0.068), "shell")
        box((-0.058, y*1.19, 0.053), (0.142, 0.008, 0.027), "enamel")
        for j in range(5):
            box((-0.113+j*0.024, y*1.19, 0.053), (0.011, 0.01, 0.028), "gunmetal", 0.18)
        jaws.append((join("clamp"+str(s), (-0.13, y, 0.048)), s))
    box((-0.008, 0, 0.084), (0.126, 0.115, 0.033), "gunmetal")
    for s in (-1, 1):
        shaft(-0.141, 0.045, s*0.029, 0.074, 0.012, "steel")
    box((0.044, 0, 0.05), (0.036, 0.136, 0.101), "shell")
    for i in range(-2, 3):
        box((0.056, i*0.026, 0.053), (0.028, 0.021, 0.105-abs(i)*0.009), "steel")
        box((0.038, i*0.026, 0.098-abs(i)*0.004), (0.031, 0.019, 0.009), "enamel")
    for i in range(3):
        box((-0.052+i*0.026, 0, 0.102), (0.014, 0.082, 0.005), "signal")
    head = join("striker")
    K.capture_rest()
    K.curl(fingers, thumb, 2, 10, end, stagger=1)
    K.track(wrist, [(0, zero, (0, -25, 8)), (12, zero, (0, 15, 0)), (end, zero, (0, 9, 0))])
    for jaw, s in jaws:
        K.track(jaw, [(0, zero, zero), (9, (0.022, s*0.017, 0.008), (s*28, 0, s*9)),
                      (19, (0.084, 0, 0), zero), (end, (0.078, 0, 0), zero)])
    K.track(head, [(0, (-0.08, 0, 0.044), zero), (8, (-0.08, 0, 0.044), zero),
                   (16, (0.136, 0, 0.027), zero), (21, (0.115, 0, -0.008), zero), (end, (0.118, 0, 0), zero)])
elif "cw7_crosswire" in args.out:
    # Drop from the top left, rack the two carriers independently and spread the contacts.
    box((-0.119, 0, 0.08), (0.071, 0.072, 0.25), "shell")
    box((-0.119, 0, 0.094), (0.061, 0.081, 0.047), "enamel")
    shaft(-0.178, 0.035, 0, 0, 0.039, "gunmetal")
    for i in range(6):
        x = -0.156 + 0.023*i
        shaft(x, x+0.016, 0, 0, 0.043, "shell")
    # Recessed service cap, insulated feed and two small status lamps.
    shaft(-0.185, -0.176, 0, 0, 0.043, "enamel")
    shaft(-0.188, -0.184, 0, 0, 0.032, "steel")
    shaft(-0.189, -0.187, 0, 0, 0.029, "polymer")
    for s in (-1, 1):
        shaft(-0.191, -0.188, s*0.009, -0.006, 0.003, "signal")
        parts.append(K.piece(K.tube("loom", [(-0.124, s*0.031, 0.114), (-0.144, s*0.055, 0.069),
                                             (-0.102, s*0.055, 0.027), (-0.08, s*0.031, 0.01)], 0.006), "polymer"))
    join("mast")
    forks = []
    for i, s in enumerate([-1, 1]):
        y = s*0.042
        box((-0.024, y, 0), (0.203, 0.028, 0.064), "shell")
        shaft(-0.101, 0.085, y, -0.021, 0.017, "steel")
        shaft(0.07, 0.128, y, -0.021, 0.023, "enamel")
        shaft(0.126, 0.134, y, -0.021, 0.02, "copper")
        shaft(0.134, 0.155, y, -0.021, 0.013, "gunmetal")
        shaft(0.154, 0.158, y, -0.021, 0.011, "signal")
        box((-0.024, y, -0.038), (0.174, 0.032, 0.012), "enamel")
        for x in (-0.081, 0.039):
            box((x, y, 0.002), (0.012, 0.034, 0.061), "gunmetal")
        for j in range(6):
            box((-0.094+j*0.024, y, -0.045), (0.012, 0.022, 0.003), "signal" if j == i else "gunmetal")
        forks.append((join("fork"+str(i), (-0.104, y, 0)), s))
    K.capture_rest()
    for fork, s in forks:
        K.track(fork, [(0, zero, (0, -86, 0)), (6, zero, (0, -86, 0)),
                       (16+s, (0.02, s*0.036, 0), (0, 8, s*9)), (end, (0.065, s*0.023, 0), (0, 0, -s*4))])
elif "bl8_breakwater" in args.out:
    box((0, 0, 0.113), (0.44, 0.215, 0.19), "shell")
    box((0, -0.107, 0.12), (0.27, 0.013, 0.109), "enamel")
    for j in range(-2, 3):
        box((0.046*j, -0.121, 0.12), (0.025, 0.018, 0.061), "signal")
    for s in (-1, 1):
        box((0.185*s, 0, 0.112), (0.05, 0.23, 0.21), "gunmetal")
        box((0.185*s, -0.115, 0.112), (0.032, 0.012, 0.148), "enamel")
    join("capacitor")
    posts = []
    for s in (-1, 1):
        for i in range(3):
            x = s*(0.064+i*0.023)
            z = 0.045 + i*0.057
            box((x, 0, z), (0.51, 0.121, 0.056), "shell")
            box((x, -0.062, z), (0.483, 0.012, 0.017), "steel")
            box((x+s*0.205, -0.066, z), (0.073, 0.021, 0.049), "enamel")
            box((x+s*0.205, -0.078, z), (0.036, 0.006, 0.012), "signal")
            posts.append((join("slide%d_%d"%(s, i), (x, 0, z)), s*(0.21+i*0.429), 0, i))
        for i in range(4):
            x = s*0.28
            z = 0.334 + 0.083*i
            box((x, 0, z), (0.138-i*0.015, 0.176-i*0.02, 0.535), "shell")
            box((x, -0.09+i*0.01, z), (0.104-i*0.013, 0.024, 0.44), "gunmetal")
            for side in (-1, 1):
                box((x+side*(0.043-i*0.006), -0.104+i*0.01, z), (0.009, 0.009, 0.403), "steel")
            for j in range(5):
                box((x, -0.104+i*0.01, z-0.106+j*0.043), (0.054-i*0.006, 0.013, 0.016), "shell")
            box((x, -0.107+i*0.01, z+0.141), (0.015, 0.012, 0.069), "signal")
            box((x, 0, z+0.23), (0.148-i*0.013, 0.19-i*0.019, 0.056), "enamel")
            posts.append((join("post%d_%d"%(s, i), (x, 0, z)), s*1.12, i*0.373, i+3))
    K.capture_rest()
    for ob, x, z, i in posts:
        a = min(8, i+2)
        K.track(ob, [(0, zero, zero), (a, zero, zero), (14, (x*1.02, 0, 0), zero),
                     (17+i, (x, 0, z*1.04), zero), (end, (x, 0, z), zero)])
else:
    raise SystemExit("Expected PD-6, CW-7 or BL-8 output path")
K.export(args.out)
