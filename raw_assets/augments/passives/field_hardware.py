"""W3 passive hardware. Bake one atlas per implant using the operative mesh as a fitting jig.
tools/blender.sh raw_assets/augments/passives/field_hardware.py --part kd4_gyro_knees --tex 256 \
    --out assets/augments/passives/kd4_gyro_knees/kd4_gyro_knees.gltf
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import _common as C
from _common import V

i = sys.argv.index("--part")
part = sys.argv[i + 1]
del sys.argv[i:i + 2]
args = C.args_parser()
C.TAG = part[:3]
body = C.body_once()
X, Y, Z = V((1, 0, 0)), V((0, 1, 0)), V((0, 0, 1))
black = C.mat_ceramic(part + "_graphite", base=(0.019, 0.022, 0.026))
steel = C.mat_metal(part + "_steel", base=(0.27, 0.30, 0.32), rough=0.28)
alloy = C.mat_metal(part + "_alloy")
brass = C.hs.material(part + "_brass", (0.88, 0.47, 0.21), 0.31, 1.0)
glass = C.mat_glow(part + "_gauge", strength=4.0)
rubber = C.mat_rubber(part + "_pad")
materials = [black, steel, alloy, brass, glass, rubber]


def surface(center, normal, shell="suit"):
    loc, _ = body.cast(center + normal * 0.24, -normal, (shell,), 0.48)
    return loc if loc is not None else center


def piece(bone, p, u, v, normal):
    # Local depth follows the surface normal. The face stays attached when the limb bends.
    def point(x, y, z):
        return p + u * x + v * y + normal * z

    levels = []
    for detailed in (True, False):
        items = []

        def block(x, y, z, width, height, depth, mat):
            items.append(C.slab("plate", point(x, y, z), (u, v, normal), (width, height, depth),
                                mat, detailed, min(0.002, depth * 0.23)))

        def disk(x, y, z, radius, depth, mat, sides=24):
            items.append(C.cyl("disc", point(x, y, z), point(x, y, z + depth), radius, mat, detailed, sides))

        def rod(x, y, z, radius, length, mat):
            items.append(C.cyl("tube", point(x, y - length / 2, z), point(x, y + length / 2, z),
                               radius, mat, detailed, 16))

        if part == "kd4_gyro_knees":
            block(0, -0.018, -0.007, 0.058, 0.108, 0.036, black)
            for z, r, d, mat in [(0, 0.047, 0.014, alloy), (0.014, 0.042, 0.005, steel),
                                 (0.019, 0.034, 0.004, black), (0.023, 0.022, 0.003, glass),
                                 (0.026, 0.017, 0.006, brass), (0.032, 0.009, 0.002, alloy)]:
                disk(0, 0, z, r, d, mat, 32)
            for j in range(8):
                a = math.tau * j / 8
                disk(math.cos(a) * 0.038, math.sin(a) * 0.038, 0.019, 0.003, 0.003, black, 12)
        elif part == "fr2_modular_rails":
            for x in (-0.022, 0.022):
                rod(x, 0, 0.003, 0.009, 0.275, steel)
                for y in (-0.107, 0.107):
                    rod(x, y, 0.003, 0.012, 0.039, brass)
            block(0, 0, -0.007, 0.044, 0.26, 0.027, black)
            for j in range(-5, 6):
                block(0, j * 0.022, 0.009, 0.052, 0.012, 0.009, alloy)
                block(0, j * 0.022, 0.014, 0.024, 0.004, 0.002, steel)
        elif part == "ql2_mag_holsters":
            block(0, 0, -0.004, 0.068, 0.108, 0.032, black)
            for x in (-0.026, 0.026):
                rod(x, 0, 0.012, 0.007, 0.099, steel)
                rod(x, 0.023, 0.012, 0.009, 0.027, alloy)
            for j in range(-3, 4):
                block(0, j * 0.012, 0.016, 0.037, 0.009, 0.007, brass)
                block(-0.009, j * 0.012, 0.02, 0.008, 0.004, 0.002, glass if j > 0 else black)
        elif part == "sb4_subsonic_baffle":
            block(0, 0, 0, 0.047, 0.057, 0.008, rubber)
            for x in (-0.015, 0, 0.015):
                for y in (-0.019, 0, 0.019):
                    disk(x, y, 0.004, 0.007, 0.002, brass, 12)
                    disk(x, y, 0.006, 0.005, 0.002, black, 12)
        elif part == "sv3_salvage_optics":
            block(0, 0, 0, 0.053, 0.038, 0.023, black)
            for j, r in enumerate((0.018, 0.016, 0.018, 0.015, 0.012, 0.008)):
                disk(0, 0, 0.01 + 0.004 * j, r, 0.004, (steel, alloy, black, brass, glass, black)[j], 32)
            for x in (-0.022, 0.022):
                block(x, 0, 0.013, 0.003, 0.022, 0.003, glass)
        elif part == "cb4_cryo_baffle":
            block(0, 0, -0.009, 0.096, 0.119, 0.044, black)
            for x in (-0.03, 0, 0.03):
                rod(x, 0, 0.014, 0.014, 0.106, steel)
                for y in (-0.041, 0.041):
                    rod(x, y, 0.014, 0.016, 0.014, alloy)
                    rod(x, y, 0.014, 0.017, 0.003, glass)
                block(x, 0, 0.028, 0.007, 0.05, 0.002, glass)
        elif part == "km1_kinetic_dynamo":
            block(0, 0, -0.009, 0.106, 0.105, 0.043, black)
            for j, r in enumerate((0.063, 0.056, 0.054, 0.042, 0.034, 0.021, 0.014)):
                disk(0, 0, 0.01 + j * 0.005, r, 0.005, (alloy, glass, black, brass, alloy, steel, black)[j], 32)
            for j in range(12):
                a = math.tau * j / 12
                disk(math.cos(a) * 0.048, math.sin(a) * 0.048, 0.025, 0.004, 0.004, steel, 12)
        elif part == "dt2_dual_band_relay":
            block(0, 0, -0.007, 0.059, 0.092, 0.032, black)
            for x, length in ((-0.015, 0.092), (0.015, 0.053)):
                rod(x, 0, 0.012, 0.013, 0.068, alloy)
                rod(x, 0.026, 0.012, 0.014, 0.008, brass)
                rod(x, 0.031 + length * 0.5, 0.012, 0.005, length, steel)
                rod(x, 0.027 + length, 0.012, 0.006, 0.012, glass)
                for y in (-0.023, -0.014, -0.005):
                    rod(x, y, 0.012, 0.014, 0.004, rubber)
        elif part == "af1_aero_shroud":
            block(0, 0, -0.013, 0.072, 0.166, 0.053, rubber)
            for j in range(5):
                q = point(0, 0.031 * j - 0.066, 0.013)
                axes = (u, v * 0.94 + normal * 0.342, normal * 0.94 - v * 0.342)
                w = 0.083 + 0.008 * j
                items.append(C.slab("fin", q, axes, (w, 0.042, 0.007), black, detailed, 0.002))
                items.append(C.slab("edge", q + axes[1] * 0.018, axes, (w, 0.005, 0.008), steel, detailed))
                for x in (-0.024, 0.024):
                    disk(x, j * 0.031 - 0.066, 0.016, 0.003, 0.004, brass, 12)
        elif part == "sr7_stim_reservoir":
            block(0, 0, 0, 0.089, 0.087, 0.026, black)
            for x in (-0.029, 0, 0.029):
                rod(x, 0, 0.016, 0.012, 0.077, alloy)
                rod(x, 0, 0.016, 0.013, 0.045, brass)
                block(x, 0, 0.029, 0.005, 0.035, 0.003, glass)
                for y in (-0.031, 0.031):
                    rod(x, y, 0.016, 0.014, 0.007, steel)
            block(0, 0.042, 0.013, 0.094, 0.009, 0.039, black)
        elif part == "pc5_phase_sink":
            block(0, 0, -0.011, 0.145, 0.102, 0.048, black)
            for x in (-0.066, 0.066):
                rod(x, 0, 0.012, 0.011, 0.109, alloy)
            for j in range(-4, 5):
                block(0, j * 0.011, 0.024, 0.114, 0.005, 0.022, steel)
                block(0, j * 0.011, 0.035, 0.082, 0.004, 0.002, brass)
            for x in (-0.053, 0.053):
                rod(x, 0, 0.03, 0.008, 0.108, black)
                rod(x, 0.032, 0.03, 0.009, 0.012, glass)
        else:
            raise ValueError(part)
        levels.append(C.join(items, part + "_" + bone))
    C.add_piece(part[:3], bone, *levels)


# Torso fittings occupy separate service ports so the two organ sockets can stack.
ports = {
    "cb4_cryo_baffle": ("spine", -0.102, 1.155, Y),
    "km1_kinetic_dynamo": ("spine", 0.097, 1.116, Y),
    "pc5_phase_sink": ("spine", 0.012, 1.211, -Y),
    "sr7_stim_reservoir": ("chest", -0.092, 1.407, -Y),
}
for side, sign in (("L", 1), ("R", -1)):
    if part in ports:
        bone, x, z, n = ports[part]
        piece(bone, surface(V((x, 0, z)), n), Z.cross(n), Z, n)
        break
    elif part == "dt2_dual_band_relay":
        piece("chest", surface(V((sign * 0.065, 0, 1.531)), Y), -X, Z, Y)
    elif part == "af1_aero_shroud":
        n = V((0.58 * sign, -0.815, 0)).normalized()
        piece("chest", surface(V((0.082 * sign, -0.04, 1.382)), n), Z.cross(n), Z, n)
    elif part == "sv3_salvage_optics":
        piece("head", surface(V((0.048 * sign, -0.09, 1.777)), -Y, "helmet"), X, Z, -Y)
    else:
        bone, end, fraction = {
            "kd4_gyro_knees": ("shin", "foot", 0.04),
            "fr2_modular_rails": ("thigh", "shin", 0.55),
            "sb4_subsonic_baffle": ("hand", "fingers", 0.5),
            "ql2_mag_holsters": ("forearm", "hand", 0.70),
        }[part]
        a, b = body.joint(bone + "." + side), body.joint(end + "." + side)
        v = (a - b).normalized()
        axis = -V((sign, 0, 0.25)) if bone == "hand" else X * sign
        n = (axis - v * axis.dot(v)).normalized()
        piece(bone + "." + side, surface(a.lerp(b, fraction), n), v.cross(n), v, n)

C.run(part, args, materials, (("front", (1.9, -2.8, 1.45), (0, 0, 1.15), 65),))
