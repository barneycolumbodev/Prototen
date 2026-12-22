"""HK-12 heavy destroyer chassis. Run with Blender 5.2, see README.md.

Started from the original HK-09 heavy (../hunter_killer), which stays as it was.
"""

import argparse
import sys
from collections import defaultdict
from itertools import pairwise
from math import cos, pi, radians, sin
from pathlib import Path

import bpy  # Provides bmesh and mathutils when using the standalone bpy wheel.

# isort: split
import bmesh
from mathutils import Matrix
from mathutils import Vector as V

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
sys.path.insert(0, str(HERE.parents[1] / "_lib"))
import finish

ap = argparse.ArgumentParser(description=__doc__)
modes = ap.add_mutually_exclusive_group()
ap.add_argument("--out", type=Path, default=HERE)
modes.add_argument("--master", action="store_true", help="Save the editable high-poly .blend")
modes.add_argument("--bake", type=int, default=0, metavar="PIXELS")
ap.add_argument("--view", nargs="+", choices=("hero", "front", "face", "rear", "side", "hand", "study"), default=[])
ap.add_argument("--size", type=int, default=1080)
ap.add_argument("--samples", type=int, default=12)
ap.add_argument("--pose", nargs="+", metavar="CLIP SECONDS", help="Pose the master for --view")
ap.add_argument("--threads", type=int, default=4)
ap.add_argument("--draft", action="store_true", help="Plain paint on the atlas mesh, for pose checks")
modes.add_argument("--load", type=Path, help="Inspect an existing GLB with --view")
args = ap.parse_args(
    [a for a in sys.argv[sys.argv.index("--") + 1 :] if a != "--"] if "--" in sys.argv else sys.argv[1:]
)
if args.bake and args.view:
    ap.error("Render the baked mesh in a second invocation with --load and --view")
if not (args.bake or args.view or args.master):
    ap.error("Choose --master, --bake PIXELS or --view NAME")
out = args.out.resolve()
out.mkdir(exist_ok=True, parents=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
sc.render.engine = "CYCLES"
sc.cycles.device = "CPU"
sc.render.threads_mode = "FIXED"
sc.render.threads = args.threads
sc.world = bpy.data.worlds.new("Studio")
bpy.context.preferences.filepaths.save_version = 0

# Shop drawings in millimetres. Blender and glTF in metres.
IDENTITY = Matrix.Identity(4)
X, Y, Z = V((1, 0, 0)), V((0, 1, 0)), V((0, 0, 1))


def rot(deg, axis):
    return Matrix.Rotation(radians(deg), 4, axis)


def shift(x=0, y=0, z=0):
    return Matrix.Translation((x, y, z))


def frame(name, pivot, mat=IDENTITY, parent=None):
    global base, part
    base, part = mat, name
    joints[name] = (mat @ V(pivot) * 0.001, parent)
    frames[name] = mat.copy()


def add(vs, fs, mat, edge=0, smooth=()):
    # Batch separate castings by finish & bevel, retain flat cylinder caps.
    vs0, fs0, sm = batches[part, mat, edge if hi else 0]
    n, f = len(vs0), len(fs0)
    vs0.extend((base @ V(p)) * 0.001 for p in vs)
    fs0.extend(tuple(n + i for i in indices) for indices in fs)
    sm.extend(f + i for i in smooth)


def skin(rings, mat, edge=0, smooth=False, loop=False):
    k, n = len(rings), len(rings[0])
    fs = [
        (j * n + i, j * n + (i + 1) % n, ((j + 1) % k) * n + (i + 1) % n, ((j + 1) % k) * n + i)
        for j in range(k - 1 + loop)
        for i in range(n)
    ]
    sm = range(len(fs)) if smooth else ()
    if not loop:
        fs.extend([tuple(reversed(range(n))), tuple(range((k - 1) * n, k * n))])
    add([p for row in rings for p in row], fs, mat, edge, sm)


def outline(w, d, c):
    a, b = w * 0.5, d * 0.5
    c = min(a * 0.95, b * 0.95, c)
    if not c:
        return [(-a, -b), (a, -b), (a, b), (-a, b)]
    return [
        (-a + c, -b),
        (a - c, -b),
        (a, -b + c),
        (a, b - c),
        (a - c, b),
        (-a + c, b),
        (-a, b - c),
        (-a, -b + c),
    ]


def loft(rows, mat, edge=4):
    # rings: height, x,y, width,depth, corner cut
    skin([[(x + i, y + j, z) for i, j in outline(w, d, c)] for z, x, y, w, d, c in rows], mat, edge)


def box(p, size, mat, edge=2, r=IDENTITY, cut=0):
    w, d, h = size
    skin(
        [[V(p) + r.to_3x3() @ V((x, y, z)) for x, y in outline(w, d, cut)] for z in [-h / 2, h / 2]],
        mat,
        edge,
    )


def plate(points, depth, thick, mat, edge=4, spread=1, side=False):
    u, v = (sum(q[i] for q in points) / len(points) for i in (0, 1))

    def layer(t):
        row = []
        for x, z in points:
            y = depth(x, z) if callable(depth) else depth
            if t:
                x, z = u + (x - u) * spread, v + (z - v) * spread
            row.append((y - t, x, z) if side else (x, y + t, z))
        return row

    skin([layer(0), layer(thick)], mat, edge)


def flank(points, depth, thick, mat, edge=4, spread=1):
    plate(points, depth, thick, mat, edge, spread, True)


def beam(a, b, w, d, mat, edge=2, cut=0, hint=Y, end=1):
    axis = (V(b) - V(a)).normalized()
    u = V(hint).cross(axis).normalized()
    v = axis.cross(u)
    skin(
        [[V(p) + (u * x + v * y) * s for x, y in outline(w, d, cut)] for p, s in [(a, 1), (b, end)]],
        mat,
        edge,
    )


def basis(vec):
    w = V(vec).normalized()
    u = w.cross(Z if abs(w.z) < 0.95 else Y).normalized()
    return u, w.cross(u), w


def segments(r, n):
    if not hi and part == "Scanner" and n >= 48:
        return 40 if n == 64 else 28
    if n <= 8:
        return n if hi else min(6, n)
    return n if hi else min(n, 16 if r >= 60 else 12 if r >= 40 else 8 if r >= 18 else 6 if r >= 8 else 5)


def turned(p, axis, profile, mat, edge=1, n=32, loop=False):
    n = segments(max(r for t, r in profile), n)
    u, v, w = basis(axis)
    ring = [u * cos(2 * pi * i / n) + v * sin(2 * pi * i / n) for i in range(n)]
    skin([[V(p) + w * t + d * r for d in ring] for t, r in profile], mat, edge, n > 8 or not hi, loop)


def cyl(a, b, r, mat, edge=1, n=24, r2=None):
    axis = V(b) - V(a)
    turned(a, axis, [(0, r), (axis.length, r if r2 is None else r2)], mat, edge, n)


def ring(p, axis, r, inner, h, mat, edge=1, n=48):
    turned(p, axis, [(0, r), (h, r), (h, inner), (0, inner)], mat, edge, n, True)


def disk(p, axis, r, h, mat, edge=1, n=32):
    cyl(p, V(p) + V(axis) * h, r, mat, edge, n)


def bolt(p, axis, r=8):
    if not hi and r < 11:
        return
    p = V(p)
    disk(p - axis * 1.5, axis, r * 1.22, 2, "void", 0.5, 16)
    disk(p, axis, r, 2.4, "nickel", 0.55, 12)
    if hi:
        disk(p + axis * 2, axis, r * 0.55, 0.6, "void", 0.2, 6)


def hinge(p, axis, r, cap="armor"):
    p = V(p)
    disk(p - axis * 12, axis, r, 17, "joint", 2)
    disk(p + axis * 4, axis, r * 0.81, 8, "steel", 2)
    disk(p + axis * 11, axis, r * 0.69, 7, "void", 1)
    disk(p + axis * 16, axis, r * 0.54, 6, cap, 1, 12)
    disk(p + axis * 21, axis, r * 0.28, 4, "joint", 1, 6)
    if hi:
        u, v, _ = basis(axis)
        for i in range(6):
            a = i * pi / 3
            bolt(p + axis * 12 + (u * cos(a) + v * sin(a)) * r * 0.753, axis, r * 0.056)


def ram(a, b, r=22, body="steel"):
    a, b = V(a), V(b)
    d = b - a
    cyl(a, a + d * 0.61, r, body, 2)
    cyl(a + d * 0.58, a + d * 0.69, r * 1.12, "joint", 1.5)
    cyl(a + d * 0.69, b, r * 0.64, "chrome", 1)
    if hi:
        for t, m in [(0.07, "joint"), (0.52, "brass"), (0.66, "steel")]:
            cyl(a + d * t, a + d * (t + 0.028), r * 1.14, m)


def hose(ctrl, r, mat="rubber", ribs=0):
    # Catmull-Rom with transported frames and optional conduit collars
    pts = list(map(V, ctrl))
    pts = [pts[0], *pts, pts[-1]]
    path = []
    steps = 6 if hi else 2
    for a, b, c, d in zip(pts, pts[1:], pts[2:], pts[3:], strict=False):
        for i in range(steps):
            t = i / steps
            path.append(
                b + 0.5 * t * ((c - a) + t * ((2 * a - 5 * b + 4 * c - d) + t * (-a + 3 * b - 3 * c + d)))
            )
    path.append(pts[-1])
    u = basis(path[1] - path[0])[0]
    rows = []
    n = 12 if hi else 5
    for i, p in enumerate(path):
        w = (path[min(i + 1, len(path) - 1)] - path[max(0, i - 1)]).normalized()
        v = w.cross(u).normalized()
        u = v.cross(w)
        rows.append([p + (u * cos(2 * pi * j / n) + v * sin(2 * pi * j / n)) * r for j in range(n)])
    skin(rows, mat, 0, True)
    if hi and ribs:
        dist = 0
        for a, b in pairwise(path):
            delta = (b - a).normalized()
            left = (b - a).length
            while dist < left:
                p = a + delta * dist
                cyl(p, p + delta * ribs * 0.36, 1.115 * r, "joint", 0.45, 12)
                dist += ribs
            dist -= left


def board(x, y, z, w, h):
    box((x, y, z), (w, 9, h), "pcb")
    for j in (-1, 1):
        box((x + j * w * 0.46, y - 5, z), (3, 4, h - 3), "brass", 0.3)
    for j in range(3):
        box((x - w * 0.08, y - 6, z + (j - 1) * h * 0.29), (w * 0.44, 6, h * 0.2), "void", 1)
        if hi:
            for i in range(6):
                for k in [-1, 1]:
                    box(
                        (x - w * 0.08 + k * w * 0.24, y - 6, z + (j - 1) * h * 0.29 + (i - 2.5) * h * 0.029),
                        (w * 0.11, 3, 1.3),
                        "nickel",
                        0.2,
                    )
            for i in range(4):
                box(
                    (x + w * 0.32, y - 5, z + (j - 1) * h * 0.29 + (i - 1.5) * h * 0.069),
                    (6, 4, 3),
                    "brass",
                    0.3,
                )


def head():
    # The optic hangs over the breastplate. Large flat temples and a recessed
    # shutter under a single armoured brow keep the silhouette low.
    skull = shift(0, -187, 2378) @ rot(11, "Z") @ rot(13, "X")
    frame("Scanner", (0, 28, -125), skull, "Cervical")
    loft(
        [
            (-163, 0, -5, 145, 181, 40),
            (-82, 0, -4, 247, 254, 45),
            (45, 0, 3, 295, 274, 56),
            (124, 0, 11, 259, 241, 58),
        ],
        "joint",
        7,
    )
    loft(
        [
            (36, 0, -4, 348, 327, 63),
            (104, 0, 0, 325, 306, 63),
            (147, 0, 12, 254, 240, 52),
            (157, 0, 14, 190, 190, 44),
        ],
        "armor",
        6,
    )
    loft([(154, 0, 9, 142, 204, 26), (161, 0, 17, 124, 174, 21)], "joint", 3)
    for k in range(6):
        box((0, 4 + 17 * k, 162), (85, 8, 3), "void", 1)
    plate(
        [
            (-143, 60),
            (-108, 107),
            (-65, 131),
            (65, 131),
            (108, 107),
            (143, 64),
            (135, 40),
            (61, 27),
            (33, 32),
            (-33, 32),
            (-61, 27),
            (-135, 40),
        ],
        lambda x, z: -211 + (z - 54) * 0.59,
        54,
        "brow",
        5,
    )
    # Recessed strip over the viewfinder and paired crown seams
    plate([(-96, 109), (-56, 124), (56, 124), (96, 109)], lambda x, z: -214 + (z - 54) * 0.59, 10, "void", 1)
    for j in [-1, 1]:
        beam((j * 70, -103, 143), (j * 69, 87, 151), 8, 13, "joint", 1, hint=X)
    plate(
        [
            (-106, 28),
            (-60, 46),
            (0, 58),
            (60, 46),
            (106, 28),
            (147, 42),
            (162, -7),
            (115, -50),
            (0, -76),
            (-115, -50),
            (-162, -7),
            (-147, 42),
        ],
        -154,
        60,
        "void",
        3,
    )
    plate(
        [(-72, -52), (-47, -146), (-23, -166), (23, -166), (47, -146), (72, -52)],
        lambda x, z: -193 - (z + 52) * 0.24,
        92,
        "armor",
        4,
    )
    plate(
        [(-47, -71), (-28, -137), (28, -137), (47, -71)], lambda x, z: -197 - (z + 52) * 0.24, 10, "void", 2
    )
    for k in range(-3, 4):
        beam((k * 8, -178, -135), (k * 12, -194, -72), 4, 8, "steel", 1)
    box((0, -171, -151), (33, 7, 6), "nickel", 1)
    for s in [-1, 1]:
        frame("Scanner", (0, 28, -125), skull @ Matrix.Diagonal((s, 1, 1, 1)), "Cervical")
        plate(
            [(50, -75), (91, -37), (142, -19), (133, -77), (80, -142), (53, -141)],
            lambda x, z: -179 + (x - 55) * 0.30 - (z + 72) * 0.17,
            68,
            "slate",
            4,
        )
        plate(
            [(82, -72), (137, -41), (135, -52), (85, -87)],
            lambda x, z: -186 + (x - 55) * 0.30 - (z + 72) * 0.17,
            13,
            "void",
            1,
        )
        bolt((82, -169, -57), -Y, 6)
        bolt((65, -170, -115), -Y, 5)
        bolt((105, -192, 86), V((0, -0.87, 0.5)), 7)
        flank(
            [(-156, 36), (-113, 95), (39, 100), (97, 50), (91, -14), (-114, -66), (-154, -33)],
            164,
            42,
            "armor",
            5,
        )
        cyl((136, 7, 5), (181, 7, 5), 71, "void", 3)
        hinge((177, 7, 5), X, 65, "slate")
        box((201, 7, 5), (7, 13, 53), "joint", 1, rot(-30, "X"))
        box((173, -96, 5), (21, 23, 78), "steel", 3, rot(22, "X"))
        for j in range(3):
            box((100 + j * 16, -157, -7 + j * 4), (9, 8, 23), "steel", 1, rot(14, "Y"))
        for j in range(2):
            hose(
                [
                    (132, 21 + j * 27, -49),
                    (145, -13 + j * 21, -101),
                    (113, -97 + j * 15, -137),
                    (72, -125, -121 + j * 19),
                ],
                9 if not j else 6,
                "rubber" if not j else "copper",
                9 if not j else 0,
            )
        box((118, 103, 18), (62, 69, 147), "joint", 6, cut=15)
        for j in range(5):
            box((149, 105, j * 17 - 22), (5, 48, 9), "void", 1)
    frame("Scanner", (0, 28, -125), skull, "Cervical")
    # Concentric aperture, dark moat, retainer with six locking screws.
    p = V((0, -139, -14))
    disk(p, -Y, 89, 35, "joint", 3, 48)
    ring(p - Y * 31, -Y, 83, 64, 24, "steel", 2, 64)
    ring(p - Y * 52, -Y, 76, 63, 8, "joint", 1, 64)
    ring(p - Y * 51, -Y, 62, 57, 9, "brass", 1, 64)
    disk(p - Y * 33, -Y, 59, 20, "void", 1, 64)
    ring(p - Y * 53, -Y, 55, 50, 2, "ember", 0.3, 64)
    ring(p - Y * 52, -Y, 49, 42, 6, "joint", 0.6, 64)
    ring(p - Y * 54, -Y, 43, 38, 3, "red", 0.5, 64)
    turned(p, -Y, [(52, 38), (59, 34), (62, 25), (63, 16)], "lens", 0.5, 64)
    ring(p - Y * 61, -Y, 26, 19, 2, "ember", 0.4, 64)
    ring(p - Y * 63, -Y, 18, 12, 1, "red", 0.25, 64)
    disk(p - Y * 63, -Y, 12, 2, "core", 0.5, 64)
    for j in range(12):
        a = j * pi / 6
        t = p + V((sin(a) * 69, -60, cos(a) * 69))
        if j % 2 == 1:
            bolt(t, -Y, 4.5)
        elif hi:
            box(t, (3, 2, 8), "nickel", 0.3, rot(j * 30, "Y"))
    if hi:
        for i in range(48):
            a = i * pi / 24
            t = p + V((sin(a) * 46, -58, cos(a) * 46))
            box(
                t,
                (1.05, 1.2, 4 if i % 3 == 0 else 2),
                "copper" if i % 3 else "nickel",
                0.13,
                rot(i * 7.5, "Y"),
            )
    for i in range(3):
        disk((96 + 15 * i, -161, 13 + 4 * i), -Y, 3, 3, "amber" if i == 0 else "brass", 0.5, 12)


def trunk():
    frame("Thorax", (0, 0, 1660), IDENTITY, "Lumbar")
    loft(
        [
            (1590, 0, 10, 410, 310, 63),
            (1755, 0, 9, 590, 407, 89),
            (2020, 0, 0, 817, 477, 102),
            (2162, 0, 14, 754, 409, 104),
            (2231, 0, 20, 495, 322, 84),
        ],
        "joint",
        10,
    )
    cyl((0, -30, 2110), (0, -128, 2290), 129, "void", 3)
    for z in range(4):
        disk((0, -54 - 14 * z, 2170 + 27 * z), V((0, -0.48, 0.877)), 143, 13, "steel", 2)
    # Central spine and serial bank of three serviceable pressure cells
    plate(
        [(-107, 2160), (107, 2160), (108, 1923), (78, 1792), (0, 1742), (-78, 1792), (-108, 1923)],
        lambda x, z: -313 - 0.19 * (z - 1970),
        105,
        "steel",
        6,
    )
    plate(
        [(-99, 2124), (99, 2124), (90, 1940), (66, 1807), (0, 1763), (-66, 1807), (-90, 1940)],
        lambda x, z: -320 - 0.19 * (z - 1970),
        38,
        "joint",
        5,
    )
    plate([(-87, 2142), (-54, 2170), (54, 2170), (87, 2142), (55, 2058), (-55, 2058)], -356, 90, "armor", 5)
    for i in range(4):
        box((0, -359, 2080 + i * 17), (78 + 8 * i, 10, 9), "void", 2)
    for x in (-50, 0, 50):
        a = V((x, -300, 1878 + abs(x) * 0.4))
        b = V((x, -335, 2026))
        cyl(a, b, 21, "void", 1)
        for t0, t1, r, m in [
            (0, 0.13, 23, "steel"),
            (0.13, 0.24, 21, "brass"),
            (0.24, 0.76, 19, "copper"),
            (0.76, 0.83, 21, "brass"),
            (0.83, 1, 23, "steel"),
        ]:
            cyl(a.lerp(b, t0), a.lerp(b, t1), r, m, 1)
        beam(a.lerp(b, 0.3) - Y * 19, a.lerp(b, 0.71) - Y * 19, 14, 6, "void", 1)
        beam(a.lerp(b, 0.34) - Y * 22, a.lerp(b, 0.67) - Y * 22, 7, 3, "amber", 0.5)
        if hi:
            for t in [0.06, 0.19, 0.80, 0.91]:
                cyl(a.lerp(b, t), a.lerp(b, t + 0.02), 23.5, "joint", 0.5)
    plate([(-61, 1867), (61, 1867), (48, 1817), (0, 1785), (-48, 1817)], -299, 40, "armor", 3)
    bolt((0, -299, 1834), -Y, 13)
    for s in (-1, 1):
        R = Matrix.Diagonal((s, 1, 1, 1))
        frame("Thorax", (0, 0, 1660), R, "Lumbar")
        # Collar saddle and a diagonal carry rail
        flank(
            [(-238, 2101), (-243, 2160), (-52, 2311), (113, 2361), (214, 2328), (222, 2132)],
            320,
            119,
            "armor",
            10,
        )
        flank([(-199, 2179), (-36, 2299), (148, 2345), (189, 2310), (18, 2266)], 326, 28, "steel", 4)
        # Protect the exposed shoulder feed with a grooved collar shoe
        for i in range(4):
            box((258, -187 + 23 * i, 2199 + 18 * i), (72, 8, 15), "joint", 1, rot(38, "X"))
        for j in range(4):
            box((272, 20 + j * 31, 2308 + j * 9), (72, 16, 29), "void", 2, rot(16, "X"))
        beam((163, -231, 2125), (331, -80, 2240), 62, 48, "steel", 6, 10)
        for k in range(2):
            hose(
                [
                    (96 + k * 28, -109, 2246),
                    (153 + k * 34, -166, 2202),
                    (194 + k * 32, -183, 2161),
                    (279, -81 + k * 40, 2117),
                ],
                13,
                "vermilion" if k and s == 1 else "rubber",
                11 if not k else 0,
            )

        # Layered pectoral casting. Narrow seams break at the sternum.
        def breast(x, z):
            return -355 + 0.36 * (x - 115) - 0.20 * (z - 2000)

        points = [
            (103, 2058),
            (147, 2157),
            (315, 2147),
            (436, 2084),
            (412, 1977),
            (355, 1908),
            (153, 1852),
            (113, 1901),
        ]
        plate(points, lambda x, z: breast(x, z) + 28, 133, "void", 9, 1.06)
        plate(
            [
                (107, 2055),
                (151, 2155),
                (310, 2144),
                (431, 2083),
                (405, 1980),
                (352, 1921),
                (153, 1866),
                (115, 1908),
            ],
            breast,
            93,
            "unit" if s == 1 else "insignia",
            9,
            1.035,
        )
        # The contactor sits behind the lower lip of the pectoral.
        plate(
            [(181, 1896), (340, 1938), (353, 1951), (177, 1907)],
            lambda x, z: breast(x, z) - 2,
            12,
            "joint",
            1,
        )
        for x in (148, 160):
            z = 1982 + (x - 148) * 0.2
            box((x, breast(x, z) - 2, z), (6, 9, 51), "joint", 1, rot(20, "Z") @ rot(-11, "X"))
        # Recessed lower flange
        plate(
            [(149, 1839), (369, 1907), (316, 1822), (199, 1762), (109, 1778)],
            lambda x, z: breast(x, z) + 10,
            95,
            "slate",
            6,
        )
        for k in range(3):
            i = 157 + 55 * k
            z = 1801 + 21 * k
            box((i, breast(i, z) + 7, z), (48, 12, 14), "void", 2, rot(20, "Z") @ rot(-19, "Y"))
        for x, z in [(144, 2058), (167, 1907), (386, 2009), (314, 2111)]:
            bolt((x, breast(x, z) - 1, z), V((0.34, -0.92, -0.18)), 9)
        plate(
            [(183, 2134), (299, 2126), (340, 2107), (178, 2116)],
            lambda x, z: breast(x, z) - 3,
            16,
            "joint",
            2,
        )
        # Anchor plate and a recessed grab handle
        for x, z in [(139, 2110), (371, 2072)]:
            box((x, breast(x, z) - 4, z), (28, 24, 43), "steel", 3, rot(20, "Z") @ rot(-11, "X"))
        hose(
            [
                (180, breast(180, 2141), 2141),
                (192, breast(192, 2156) - 25, 2156),
                (284, breast(284, 2152) - 25, 2152),
                (295, breast(295, 2134), 2134),
            ],
            8,
            "nickel",
        )
        for j in range(3):
            box(
                (364 + j * 13, breast(364 + j * 13, 2049) - 1, 2049),
                (7, 8, 41),
                "void",
                1,
                rot(20, "Z") @ rot(8, "Y"),
            )
        # Lower ribs wrap around an exposed electronics bay
        for j in range(3):
            x = 280 + j * 32
            z = 1604 + j * 87
            plate(
                [(81, z + 78), (153, z + 43), (x, z + 124), (x - 16, z + 45), (166, z - 20), (89, z + 4)],
                lambda i, k: -243 + 0.29 * (i - 100) - 0.13 * (k - 1670),
                98,
                "armor" if j != 1 else "slate",
                5,
            )
            flank(
                [(-135, z + 113), (112, z + 118), (164, z + 46), (104, z + 9), (-106, z + 24)],
                x + 5,
                93,
                "joint",
                5,
            )
            box((x + 5, -21, z + 68), (6, 139, 21), "void", 1)
            bolt((x + 7, 84, z + 72), X, 10)
        board(133, -221, 1589, 65, 133)
        for j in range(3):
            hose(
                [
                    (196 + j * 17, -178, 1695),
                    (246 + j * 16, -154, 1636),
                    (258 + j * 15, -94, 1551),
                    (206 + j * 11, -94, 1458),
                    (168 + j * 9, -123, 1404),
                ],
                11 if j else 17,
                ["rubber", "copper", "rubber"][j],
                12 if j != 1 else 0,
            )
        for i in (-1, 1):
            box((133 + i * 32, -233, 1577), (8, 19, 128), "steel", 1)
        for i, m in enumerate(("rubber", "copper", "rubber")):
            hose([(132 + i * 10, -206, 1539), (131 + i * 13, -195, 1495), (125 + i * 14, -112, 1427)], 4, m)
        ram((203, 63, 1375), (336, 108, 1842), 32)
        beam((213, 106, 1620), (337, 129, 2011), 54, 95, "steel", 5, 12)
        # Shoulder axle
        cyl((282, 0, 2070), (521, 0, 2070), 138, "void", 3)
        for k in range(4):
            disk((364 + 32 * k, 0, 2070), X, 156, 19, "steel" if k % 2 else "joint", 2)
    back()


def back():
    frame("Thorax", (0, 0, 1660), IDENTITY, "Lumbar")
    box((0, 231, 1967), (417, 166, 539), "armor", 10, cut=44)
    box((0, 319, 1951), (148, 52, 482), "void", 4, cut=16)
    for j in range(9):
        box((0, 345, 1765 + j * 45), (116, 45, 27), "steel", 3, rot(-17, "X"), 9)
    for s in (-1, 1):
        frame("Thorax", (0, 0, 1660), Matrix.Diagonal((s, 1, 1, 1)), "Lumbar")
        # Radiator towers with open exhaust stacks
        loft(
            [
                (1692, 193, 234, 159, 166, 22),
                (1825, 213, 267, 230, 210, 33),
                (2221, 229, 261, 222, 207, 32),
                (2304, 227, 244, 188, 176, 29),
            ],
            "slate",
            7,
        )
        box((219, 364, 2023), (166, 31, 337), "void", 3)
        for i in range(11):
            box((219, 385, 1870 + 30 * i), (154, 46, 13), "armor", 2, rot(-19, "X"))
        for x in (123, 315):
            box((x, 356, 2030), (19, 47, 371), "steel", 4)
            for z in [1863, 2197]:
                bolt((x, 379, z), Y, 8)
        box((216, 351, 1790), (151, 51, 88), "armor", 6)
        for i in range(3):
            box((179 + 37 * i, 378, 1790), (20, 5, 51), "brass" if i == 0 else "joint", 1, rot(20, "Y"))
        disk((220, 243, 2270), Z, 79, 51, "joint", 3)
        ring((220, 243, 2317), Z, 66, 51, 52, "steel", 2)
        ring((220, 243, 2339), Z, 71, 60, 15, "joint", 2)
        for i in [-2, -1, 0, 1, 2]:
            box((220 + i * 18, 243, 2351), (7, 94, 10), "void")
        ram((352, 183, 2178), (324, 191, 1778), 35)
        for j in range(2):
            hose(
                [
                    (208 + j * 36, 296, 1764),
                    (221 + j * 43, 283, 1663),
                    (157 + j * 41, 220, 1609),
                    (107 + j * 36, 166, 1493),
                ],
                17,
                "rubber" if j else "copper",
                13 if j else 0,
            )
    frame("Thorax", (0, 0, 1660), IDENTITY, "Lumbar")
    for j in range(2):
        x = -345 - 37 * j
        disk((x, 196, 2167), Z, 19, 120, "joint", 2)
        disk((x, 196, 2272), Z, 14, 67, "steel", 1)
        disk((x, 196, 2335), Z, 6, 236 - j * 142, "joint", 1, 12)


def core():
    frame("Pelvis", (0, 0, 1200))
    loft(
        [
            (1082, 0, 12, 218, 212, 39),
            (1174, 0, 11, 422, 298, 64),
            (1332, 0, 2, 495, 342, 64),
            (1392, 0, 0, 418, 309, 65),
        ],
        "joint",
        7,
    )
    plate(
        [(-142, 1311), (142, 1311), (74, 1122), (0, 1094), (-74, 1122)],
        lambda x, z: -218 - (z - 1300) * 0.25,
        111,
        "steel",
        6,
    )
    plate(
        [(-115, 1290), (115, 1290), (57, 1136), (0, 1113), (-57, 1136)],
        lambda x, z: -229 - (z - 1300) * 0.25,
        57,
        "armor",
        5,
    )
    box((0, -195, 1341), (234, 80, 91), "slate", 6, cut=21)
    box((0, -238, 1341), (166, 15, 49), "void", 3)
    for i in range(-3, 4):
        box((i * 21, -250, 1341), (10, 18, 30), "steel", 1, rot(20, "Y"))
    for s in [-1, 1]:
        frame("Pelvis", (0, 0, 1200), Matrix.Diagonal((s, 1, 1, 1)))
        plate(
            [(123, 1366), (224, 1379), (298, 1302), (283, 1192), (174, 1144), (126, 1225)],
            lambda x, z: -215 + 0.33 * (x - 130),
            104,
            "armor",
            6,
        )
        box((196, -194, 1304), (103, 34, 94), "joint", 5, rot(18, "Z"))
        for j in range(3):
            box((196, -213, 1279 + j * 24), (81, 12, 12), "steel", 1, rot(18, "Z"))
        box((259, 0, 1312), (97, 189, 154), "slate", 6, rot(-14, "Y"), 28)
        hinge((300, 0, 1312), X, 59)
        plate([(12, 1351), (194, 1371), (246, 1224), (89, 1129), (18, 1152)], 197, -115, "armor", 7)
    frame("Lumbar", (0, 0, 1362), IDENTITY, "Pelvis")
    cyl((0, 0, 1306), (0, 0, 1718), 133, "void", 4)
    for i in range(6):
        z = 1394 + i * 46
        disk((0, 0, z), Z, 151, 28, "steel" if i % 2 else "joint", 3)
        plate(
            [(-83, z + 26), (0, z + 4), (83, z + 26), (78, z - 10), (0, z - 29), (-78, z - 10)],
            -186 - i * 10,
            87,
            "slate" if i % 2 == 0 else "armor",
            3,
        )
        box((0, 159, z), (142, 91, 31), "steel", 3, cut=15)
    for s in [-1, 1]:
        frame("Lumbar", (0, 0, 1362), Matrix.Diagonal((s, 1, 1, 1)), "Pelvis")
        ram((184, -136, 1343), (96, -180, 1656), 26, "joint")
        ram((157, 99, 1326), (104, 189, 1680), 31)
        hose([(216, 21, 1358), (234, 13, 1420), (219, 0, 1525), (152, -44, 1623)], 21, "rubber", 14)


def arm(s, tag):
    mirror = Matrix.Diagonal((s, 1, 1, 1))
    top = mirror @ shift(516, -8, 2110)
    upper = top @ rot(-18, "Y") @ rot(5 if s > 0 else 12, "X")
    frame("Biceps" + tag, (0, 0, 0), upper, "Thorax")
    disk((0, -146, 0), Y, 164, 292, "joint", 5)
    hinge((0, -152, 0), -Y, 121)
    beam((0, 0, -80), (0, 0, -525), 134, 141, "joint", 6, 24)
    # Paired load bearing spars. Leave a window onto the piston and circuit board
    for j in (-1, 1):
        beam((j * 71, -66, -95), (j * 68, -68, -467), 33, 78, "steel", 3, 9)
        beam((j * 76, -104, -115), (j * 70, -104, -458), 14, 14, "nickel", 1)
        ram((j * 68, 82, -121), (j * 52, 77, -470), 34, "slate")
        hose(
            [
                (j * 54, -55, -114),
                (j * 93, -42, -222),
                (j * 107, -24, -339),
                (j * 100, 7, -436),
                (j * 51, 6, -505),
            ],
            13,
            "rubber" if j == 1 else "copper",
            10 if j == 1 else 0,
        )
    board(0, -79, -275, 89, 173)
    ram((-24, -108, -190), (-24, -116, -457), 20)
    for i in range(2):
        hose(
            [
                (29 + i * 21, -99, -141),
                (35 + i * 21, -130, -194),
                (29 + i * 17, -131, -269),
                (42 + i * 11, -82, -384),
            ],
            8,
            "vermilion" if not i else "rubber",
        )
    loft([(-467, 0, 0, 188, 212, 34), (-394, 0, 1, 225, 211, 36), (-364, 0, 9, 179, 167, 29)], "armor", 6)
    flank([(-129, -155), (85, -136), (127, -234), (92, -355), (-20, -363), (-77, -321)], 139, 64, "armor", 5)
    for j in range(4):
        box((140, 21, -305 + 29 * j), (9, 105, 15), "void", 2, rot(15, "X"))
    # Shoulder mantle tilts downward outside the arm. A single painted slash
    # is carried across all three planes of the left casting.
    frame("Mantle" + tag, (0, 0, 0), top, "Thorax")
    mantle = "hazard" if s == 1 else "division"
    loft(
        [
            (-97, 54, 0, 374, 365, 90),
            (52, 39, 0, 402, 359, 91),
            (174, -4, 0, 299, 321, 67),
            (207, -19, 0, 213, 294, 60),
        ],
        mantle,
        10,
    )
    plate(
        [(-119, 114), (-44, 166), (81, 149), (181, 78), (212, -61), (122, -109), (15, -51), (-108, -41)],
        lambda x, z: -235 + 0.17 * z + 0.14 * x,
        60,
        mantle,
        7,
    )
    plate(
        [(-104, -56), (5, -67), (124, -127), (194, -95), (167, -146), (116, -169), (-71, -116)],
        lambda x, z: -214 + 0.14 * x,
        61,
        "steel",
        4,
    )
    for x, z in [(-80, 13), (148, 52), (169, -53)]:
        bolt((x, -235 + 0.17 * z + 0.14 * x, z), V((0.14, -0.98, 0.17)), 11)
    flank(
        [(-147, 39), (-86, 131), (91, 103), (180, 12), (137, -124), (12, -192), (-110, -135)],
        lambda y, z: 246 - 0.24 * z,
        89,
        "mantle" if s == 1 else "slate",
        7,
    )
    flank(
        [(-119, -142), (12, -204), (123, -139), (113, -184), (12, -249), (-108, -192)],
        lambda y, z: 217 - 0.24 * z,
        60,
        "joint",
        4,
    )
    for k in range(3):
        box((248 + k * 5, 10, -19 - k * 23), (17, 148, 11), "void", 2, rot(-13, "Y"))
    for k in [-1, 1]:
        bolt((266, k * 91, -91), X, 11)
    box((4, 195, 19), (245, 47, 175), "joint", 5, cut=21)
    for k in range(5):
        box((4, 221, 68 - 26 * k), (187, 26, 11), "steel", 1, rot(-25, "X"))
    # Grab hoops recessed into the shoulder cap
    hose([(-62, -77, 191), (-59, -76, 229), (-29, -76, 236), (16, -76, 234), (34, -76, 193)], 10, "joint")
    for x in [-60, 36]:
        box((x, -76, 206), (44, 81, 19), "joint", 3)
        bolt((x, -99, 216), Z, 9)
    for k in range(2):
        box((45, -231 + 4 * k, -20 + 14 * k), (82, 7, 5), "joint", 1, rot(8, "Z") @ rot(7, "Y"))
    # Elbow trunnion and forearm cage
    elbow = upper @ shift(0, 0, -523)
    fore = elbow @ rot(-4 if s > 0 else 3, "Y") @ rot(-24 if s > 0 else -33, "X")
    frame("Forearm" + tag, (0, 0, 0), fore, "Biceps" + tag)
    cyl((-114, 0, 0), (112, 0, 0), 99, "joint", 4)
    hinge((113, 0, 0), X, 92, "slate")
    hinge((-106, 0, 0), -X, 75)
    turned((0, 0, -18), -Z, [(0, 76), (140, 107), (325, 77), (450, 58)], "void", 2)
    for j in [-1, 1]:
        ram((64 * j, 82, -57), (48 * j, 69, -418), 25)
        beam((91 * j, 11, -92), (71 * j, 11, -404), 32, 69, "steel", 4, 7)
        ram((61 * j, -77, -75), (40 * j, -58, -414), 22, "steel")
        hose(
            [
                (78 * j, 49, -87),
                (107 * j, 78, -187),
                (93 * j, 108, -295),
                (62 * j, 91, -359),
                (33 * j, 55, -419),
            ],
            11,
            "rubber",
            9,
        )
    board(0, -92, -273, 69, 245)
    # Broad dorsal shield wraps back to the elbow. Offset lower cuff.
    flank(
        [
            (111, 27),
            (145, -61),
            (123, -237),
            (68, -374),
            (-51, -384),
            (-101, -187),
            (-95, -89),
            (-58, -66),
            (42, -53),
        ],
        lambda y, z: 159 + 0.106 * z,
        65,
        "vambrace" if s == -1 else "armor",
        6,
    )
    flank(
        [(75, -97), (96, -123), (67, -261), (20, -334), (-33, -330), (-92, -156), (-68, -107)],
        lambda y, z: 168 + 0.106 * z,
        20,
        "slate",
        5,
    )
    for i in range(5):
        z = -142 - 25 * i
        box((168 + 0.106 * z, 3, z), (12, 110 - 9 * i, 13), "void", 1, rot(18, "X") @ rot(6, "Y"))
    for j in [-1, 1]:
        bolt((143, j * 69, -140), X, 9)
    plate(
        [(-106, -86), (50, -59), (110, -96), (95, -204), (28, -309), (-91, -234)],
        lambda x, z: -154 - 0.12 * z,
        73,
        "gauntlet" if s < 0 else "armor",
        5,
    )
    plate(
        [(-89, -250), (23, -325), (85, -241), (66, -358), (-10, -400), (-69, -353)],
        lambda x, z: -151 - 0.12 * z,
        51,
        "slate",
        4,
    )
    for j in range(3):
        z = -251 + 15 * j
        box((23, -154 - 0.12 * z, z), (58, 8, 7), "joint", 1, rot(16, "Y"))
    for x in [-65, 73]:
        bolt((x, -140, -119), -Y, 9)
    for z, r, h, m in [
        (-391, 94, 32, "joint"),
        (-421, 96, 13, "steel"),
        (-433, 73, 31, "rubber"),
        (-459, 82, 24, "slate"),
    ]:
        disk((0, 0, z), -Z, r, h, m, 2)
    hand(
        fore
        @ shift(0, 0, -481)
        @ rot(15 if s == 1 else 24, "X")
        @ rot(7, "Y")
        @ rot(-38 if s > 0 else -10, "Z")
        @ Matrix.Scale(1.16, 4),
        tag,
    )


# Hammer haft through the closed fist: axis along the hand's Y, thumb side (-Y)
# towards the hammer head. Hand space, mm. motion.py seats the grips on it.
HAFT = V((-82, 0, -142))


def hand(H, tag):
    frame("Claw" + tag, (0, 0, 0), H, "Forearm" + tag)
    cyl((0, 0, 16), (0, 0, -57), 62, "joint", 3)
    loft([(-157, 0, 0, 90, 190, 21), (-84, 0, 0, 112, 204, 24), (-18, 0, 0, 108, 122, 22)], "joint", 5)
    flank([(-64, -10), (57, -10), (105, -112), (74, -146), (-86, -136), (-108, -88)], 66, 40, "armor", 5)
    flank([(-44, -34), (39, -34), (70, -108), (-68, -112)], 74, 14, "slate", 3)
    # Rubber heel pad: what the haft is pressed into.
    box((-49, 0, -104), (17, 176, 74), "rubber", 3, cut=0)
    for j in [-1, 0, 1]:
        y = j * 66
        beam((68, j * 38, -41), (61, y, -146), 21, 27, "steel", 2, 4, X)
        # Knuckle, two links over the top of the haft and a hooked tip under it
        a = V((8, y, -150))
        b = V((-40, y * 1.05, -207))
        c = V((-126, y * 1.07, -199))
        d = V((-150, y * 1.05, -124))
        for k, (p, q, r) in enumerate([(a, b, 30), (b, c, 26), (c, d, 20)]):
            cyl(p - Y * r * 0.9, p + Y * r * 0.9, r, "joint", 1)
            for direction in [Y, -Y]:
                disk(p + direction * (r * 0.84), direction, r * 0.71, 6, "nickel", 1, 12)
                if hi:
                    disk(p + direction * (r * 0.84 + 6), direction, r * 0.37, 2, "joint", 0.5, 6)
            out = (q - p).normalized().cross(Y) * -1
            if k < 2:
                beam(p, q, 1.5 * r, 1.5 * r, "steel" if k else "slate", 3, 6, end=0.86)
                beam(p + out * r * 0.72, q + out * r * 0.69, r * 1.6, r * 0.4, "armor", 1.5, end=0.86)
            else:
                beam(p, p.lerp(q, 0.55), 34, 30, "steel", 2, 6, end=0.8)
                beam(p.lerp(q, 0.5), q, 27, 25, "nickel", 1.5, 5, end=0.3)
    # The thumb closes past the index finger, towards the hammer head
    a, b, c, d = V((-32, -78, -62)), V((-92, -122, -84)), V((-143, -132, -122)), V((-128, -130, -186))
    for i, (p, q, r) in enumerate([(a, b, 38), (b, c, 31), (c, d, 23)]):
        cyl(p - Y * r * 0.82, p + Y * r * 0.82, r, "joint", 2)
        disk(p - Y * r * 0.85, -Y, r * 0.74, 7, "steel", 1.5, 12)
        bolt(p - Y * (r * 0.85 + 7), -Y, r * 0.42)
        beam(p, q, r * 1.6, r * 1.46, ["armor", "steel", "nickel"][i], 3, 7, end=0.78 if i < 2 else 0.35)


def heavy_plate():
    """What makes it the destroyer: a gorget, back armour, hip tassets and the
    plinth on the left radiator tower that carries the autocannon."""
    frame("Thorax", (0, 0, 1660), IDENTITY, "Lumbar")
    # Gorget: a raked bevor across the throat, open above for the scanner
    plate(
        [(-206, 2214), (-168, 2262), (168, 2262), (206, 2214), (150, 2142), (0, 2112), (-150, 2142)],
        lambda x, z: -330 + 0.00055 * x * x - 0.24 * (z - 2180),
        44,
        "armor",
        6,
    )
    for i in range(5):
        x = (i - 2) * 46
        box((x, -334 + 0.00055 * x * x - 2, 2196), (26, 12, 40), "void", 2, rot(8, "Y"))
    for s in (-1, 1):
        frame("Thorax", (0, 0, 1660), Matrix.Diagonal((s, 1, 1, 1)), "Lumbar")
        plate(
            [(196, 2212), (182, 2286), (246, 2352), (318, 2318), (300, 2206)],
            lambda x, z: -262 + 0.62 * (x - 190) - 0.2 * (z - 2260),
            60,
            "slate",
            6,
        )
        bolt((246, -262 + 0.62 * 56 - 2, 2270), V((0.45, -0.88, 0.18)), 11)
        # Side skirt under each arm closes the open flank of the baseline
        flank(
            [(-196, 1990), (150, 2004), (176, 1876), (92, 1726), (-104, 1716), (-206, 1836)],
            lambda y, z: 402 + 0.16 * (z - 1860),
            54,
            "armor",
            8,
        )
        flank([(-120, 1950), (92, 1960), (110, 1880), (52, 1782), (-66, 1776), (-128, 1846)],
            lambda y, z: 412 + 0.16 * (z - 1860), 20, "slate", 5)
        for j in range(3):
            box((418 + 0.16 * (1846 - 1860) - 4 * j, -6, 1880 - 30 * j), (14, 130 - 12 * j, 13), "void", 2)
        # Hip tassets, hung from the belt so they clear the thigh swing
        frame("Pelvis", (0, 0, 1200), Matrix.Diagonal((s, 1, 1, 1)))
        flank(
            [(-128, 1352), (118, 1352), (142, 1238), (108, 1086), (6, 1034), (-112, 1086), (-150, 1238)],
            lambda y, z: 362 - 0.22 * (z - 1200),
            48,
            "armor",
            7,
        )
        flank([(-86, 1312), (80, 1312), (98, 1230), (72, 1122), (4, 1088), (-76, 1122), (-104, 1230)],
            lambda y, z: 371 - 0.22 * (z - 1200), 16, "slate", 4)
        for y in (-104, 98):
            bolt((338, y, 1318), X, 11)
        beam((270, 0, 1352), (344, 0, 1330), 96, 34, "steel", 4, 8)
    # Gun plinth: a braced deck on the left tower, forward of the exhaust
    frame("Thorax", (0, 0, 1660), IDENTITY, "Lumbar")
    beam((262, 236, 2150), (392, 176, 2372), 92, 120, "steel", 6, 14)
    beam((250, 120, 2196), (380, 128, 2370), 54, 66, "slate", 5, 10)
    ram((306, 300, 2060), (408, 226, 2360), 22, "joint")
    loft([(2356, 402, 150, 214, 224, 40), (2392, 402, 150, 214, 224, 40)], "armor", 6)
    ring((402, 150, 2392), Z, 92, 66, 22, "steel", 2)
    disk((402, 150, 2380), Z, 66, 20, "void", 1)
    for x, y in [(318, 60), (486, 60), (318, 240), (486, 240)]:
        bolt((x, y, 2393), Z, 10)
    # Feed magazine behind the left shoulder, chute mouth on its top edge
    box((420, 330, 2130), (196, 178, 318), "armor", 9, rot(-6, "Y"), 30)
    box((424, 424, 2132), (142, 16, 232), "slate", 4, rot(-6, "Y"), 18)
    for j in range(4):
        box((424, 434, 2062 + 46 * j), (104, 12, 13), "void", 2, rot(-6, "Y"))
    box((404, 300, 2306), (124, 96, 54), "joint", 4, cut=10)
    for j in (-1, 1):
        beam((420 + 82 * j, 236, 2020), (330, 190 + 20 * j, 2010), 30, 44, "steel", 3, 6)


def leg(s, tag):
    mirror = Matrix.Diagonal((s, 1, 1, 1))
    h = V((190, 12, 1195))
    k = V((296, -177 if s < 0 else -29, 680))
    a = V((376, -81 if s < 0 else 182, 162))

    def align(p, q):
        return mirror @ Matrix.Translation(p) @ Z.rotation_difference(p - q).to_matrix().to_4x4()

    frame("Thigh" + tag, (0, 0, 0), align(h, k), "Pelvis")
    cyl((-89, 0, 0), (93, 0, 0), 119, "joint", 4)
    hinge((98, 0, 0), X, 91)
    beam((0, 0, 0), (0, 0, -495), 166, 182, "void", 6, 34)
    for j in [-1, 1]:
        ram((j * 68, 89, -65), (j * 51, 87, -487), 42, "steel" if j == 1 else "joint")
        beam((j * 80, -85, -56), (j * 77, -70, -461), 48, 61, "steel", 4, 11)
        hose(
            [(j * 94, 26, -58), (j * 126, 38, -203), (j * 97, 78, -368), (j * 70, 69, -446)], 15, "rubber", 12
        )
    ram((11, -91, -95), (10, -111, -488), 34, "slate")
    # Floating thigh shell, separate outer rail over the exposed drive
    plate(
        [
            (-103, -112),
            (-40, -65),
            (92, -95),
            (130, -200),
            (88, -337),
            (-19, -380),
            (-89, -332),
            (-116, -189),
        ],
        lambda x, z: -180 - 0.106 * z,
        96,
        "thigh" if s == -1 else "armor",
        8,
        1.04,
    )
    plate(
        [(-87, -348), (-21, -397), (92, -355), (78, -412), (0, -443), (-75, -404)],
        lambda x, z: -161 - 0.108 * z,
        50,
        "steel",
        4,
    )
    for x, z in [(-77, -151), (85, -149), (-15, -340)]:
        bolt((x, -180 - 0.106 * z, z), -Y, 9)
    for i in range(3):
        box((0, -167, -117 - i * 17), (81 + i * 6, 10, 8), "void", 1, rot(-6, "X"))
    # Tapered maintenance hatch and clamps
    plate(
        [(52, -175), (87, -176), (75, -290), (50, -322), (40, -280)],
        lambda x, z: -183 - 0.106 * z,
        14,
        "joint",
        2,
    )
    plate([(58, -184), (79, -184), (67, -276), (53, -289)], lambda x, z: -186 - 0.106 * z, 12, "steel", 1)
    for j in range(2):
        z = -226 - 34 * j
        box((62, -188 - 0.106 * z, z), (36, 12, 13), "joint", 1, rot(7, "Y"))
    flank(
        [(-92, -64), (60, -79), (121, -144), (95, -293), (41, -387), (-88, -319), (-123, -180)],
        lambda y, z: 177 + 0.085 * z,
        85,
        "slate",
        6,
    )
    flank(
        [(-76, -105), (52, -121), (75, -162), (52, -297), (1, -321), (-55, -287)],
        lambda y, z: 187 + 0.085 * z,
        23,
        "armor",
        4,
    )
    for j in range(5):
        box((176 - j * 2, 0, -156 - j * 23), (12, 96 - j * 5, 13), "void", 2, rot(-18, "X"))
    box((0, 108, -196), (138, 57, 222), "armor", 5, cut=20)
    for j in range(3):
        box((0, 140, -140 - j * 48), (115, 19, 16), "steel", 2)
    # Knee collars and shin rails
    frame("Shin" + tag, (0, 0, 0), align(k, a), "Thigh" + tag)
    cyl((-119, 0, 0), (119, 0, 0), 102, "joint", 5)
    hinge((123, 0, 0), X, 103, "slate")
    hinge((-122, 0, 0), -X, 89)
    beam((0, 0, -25), (0, 0, -567), 133, 134, "joint", 5, 24)
    for j in [-1, 1]:
        ram((48 * j, 98, -98), (54 * j, 72, -531), 37, "steel")
        beam((95 * j, -21, -31), (76 * j, -10, -507), 42, 76, "steel", 4, 10)
        beam((113 * j, -24, -122), (94 * j, -18, -464), 14, 39, "joint", 2)
        hose(
            [
                (73 * j, 76, -55),
                (121 * j, 61, -163),
                (119 * j, 59, -312),
                (85 * j, 81, -416),
                (78 * j, 67, -497),
            ],
            13,
            "rubber" if j == -1 else "copper",
            10 if j == -1 else 0,
        )
    flank(
        [(-64, -140), (58, -110), (122, -197), (87, -337), (-9, -403), (-56, -355)],
        lambda y, z: 153 + 0.068 * z,
        42,
        "armor",
        5,
    )
    for j in range(4):
        box((142 - j * 2, 21, -204 - j * 25), (14, 89, 14), "void", 1, rot(17, "X"))
    box((0, 137, -246), (190, 69, 254), "armor", 6, cut=25)
    for j in range(7):
        box((0, 170, -156 - j * 28), (121, 17, 14), "joint", 2, rot(25, "X"))
    loft(
        [
            (-519, 0, -44, 155, 138, 25),
            (-380, 0, -56, 187, 167, 35),
            (-179, 0, -54, 256, 212, 47),
            (-95, 0, -29, 205, 166, 37),
        ],
        "joint",
        5,
    )
    plate(
        [(-101, -125), (0, -166), (104, -133), (112, -259), (65, -483), (0, -536), (-65, -472), (-106, -249)],
        lambda x, z: -202 - 0.135 * z,
        81,
        "shin" if s > 0 else "armor",
        6,
    )
    plate(
        [(-51, -263), (0, -292), (52, -261), (33, -446), (0, -486), (-30, -442)],
        lambda x, z: -211 - 0.135 * z,
        32,
        "slate",
        4,
    )
    for j in [-1, 1]:
        bolt((j * 77, -177, -195), -Y, 9)
        beam((j * 86, -146, -262), (j * 53, -123, -464), 17, 27, "steel", 2)
    for j in range(4):
        z = -321 - 27 * j
        box((0, -214 - 0.135 * z, z), (49 - 5 * j, 11, 13), "joint", 1, rot(-8, "X"))
    # Kneecap points forward even with the bent shin
    frame("Patella" + tag, (0, 0, 0), mirror @ Matrix.Translation(k) @ rot(-6, "X"), "Shin" + tag)
    box((0, -83, -2), (193, 133, 167), "joint", 8, cut=40)
    plate(
        [(-123, 28), (-89, 105), (89, 105), (123, 28), (91, -84), (0, -131), (-91, -84)],
        -171,
        117,
        "steel",
        7,
        1.04,
    )
    plate(
        [(-106, 28), (-79, 96), (77, 96), (105, 29), (82, -65), (0, -106), (-84, -65)],
        -191,
        46,
        "armor" if s < 0 else "slate",
        6,
    )
    plate([(-78, 38), (0, 11), (78, 38), (69, 5), (0, -20), (-68, 3)], -194, 10, "joint", 2)
    for j in [-1, 1]:
        bolt((j * 63, -191, 63), -Y, 9)
    # Independent heel block and articulated toe
    foot = mirror @ shift(a.x, a.y, 0) @ rot(14 if s < 0 else 23, "Z") @ Matrix.Diagonal((1.09, 1.08, 1, 1))
    frame("Spring" + tag, (0, 0, 162), foot, "Shin" + tag)
    cyl((-112, 0, 162), (112, 0, 162), 82, "joint", 3)
    hinge((114, 0, 162), X, 74)
    hinge((-111, 0, 162), -X, 63)
    loft([(28, 0, -3, 253, 317, 46), (135, 0, 3, 235, 286, 48), (207, 0, 47, 178, 159, 27)], "armor", 7)
    box((0, 19, 45), (269, 298, 65), "joint", 5, cut=43)
    box((0, 143, 112), (192, 76, 68), "slate", 4, cut=17)
    for j in range(3):
        box((0, 177, 88 + j * 19), (139, 16, 8), "void", 1)
    for j in range(3):
        box((0, -111 - j * 32, 154 - j * 12), (181 + j * 10, 48, 33), "steel", 3, rot(19, "X"), 13)
    frame("Toe" + tag, (0, -130, 85), foot, "Spring" + tag)
    loft([(25, 0, -231, 285, 224, 37), (71, 0, -228, 286, 219, 37), (127, 0, -199, 241, 153, 28)], "joint", 5)
    for j in [-1, 1]:
        loft(
            [
                (55, 71 * j, -232, 135, 226, 28),
                (102, 70 * j, -222, 132, 211, 23),
                (143, 61 * j, -192, 112, 140, 19),
            ],
            "slate",
            4,
        )
        bolt((61 * j, -217, 143), Z, 11)
        box((71 * j, -342, 81), (65, 12, 19), "rubber", 2)
    for i in range(8):
        if i == 3:
            frame("Spring" + tag, (0, 0, 162), foot, "Shin" + tag)
        box((0, -310 + i * 62, 21), (275 if i < 3 else 255, 52, 42), "rubber", 3, cut=14)


def generate(high):
    global hi, batches, joints, frames
    hi = high
    joints = {}
    frames = {}
    batches = defaultdict(lambda: ([], [], []))
    core()
    trunk()
    heavy_plate()
    frame("Cervical", (0, -20, 2262), IDENTITY, "Thorax")
    head()
    for s, tag in [(1, ".L"), (-1, ".R")]:
        arm(s, tag)
        leg(s, tag)
    col = bpy.data.collections.new("HK-12  |  " + ("Master" if hi else "Atlas"))
    sc.collection.children.link(col)
    obs = []
    pivots = {}
    if hi:
        for name, (pos, parent) in joints.items():
            o = bpy.data.objects.new(name, None)
            col.objects.link(o)
            o.empty_display_type = "PLAIN_AXES"
            o.empty_display_size = 0.065
            if parent:
                o.parent = pivots[parent]
                pos = pos - joints[parent][0]
            o.location = pos
            pivots[name] = o
    for (name, key, width), (vs, fs, sm) in batches.items():
        me = bpy.data.meshes.new(name + " / " + key)
        origin = joints[name][0] if hi else V((0, 0, 0))
        me.from_pydata([p - origin for p in vs], [], fs)
        for i in sm:
            me.polygons[i].use_smooth = True
        bm = bmesh.new()
        bm.from_mesh(me)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        # Smooth the tube wall without letting the endcap normals bleed
        for e in bm.edges:
            if len(e.link_faces) == 2 and e.link_faces[0].smooth != e.link_faces[1].smooth:
                e.smooth = False
        bm.to_mesh(me)
        bm.free()
        me.update()
        ob = bpy.data.objects.new(me.name, me)
        col.objects.link(ob)
        if hi:
            ob.parent = pivots[name]
        else:
            ob.vertex_groups.new(name=name).add(list(range(len(vs))), 1, "REPLACE")
        obs.append(ob)
        me.materials.append(finish.material(key))
        if width > 0 and hi:
            bevel = ob.modifiers.new("Cast edge", "BEVEL")
            bevel.width = width * 0.001
            bevel.segments = 3 if width > 2 else 2
            bevel.limit_method = "ANGLE"
            bevel.angle_limit = radians(28)
            bevel.harden_normals = True
            if key not in ("void", "joint", "rubber", "red", "amber", "lens", "core", "ember"):
                me.materials.append(
                    finish.material(
                        "wear" if key not in ("nickel", "chrome", "steel", "brass", "copper") else "polish"
                    )
                )
                bevel.material = 1
            wn = ob.modifiers.new("Face weighting", "WEIGHTED_NORMAL")
            wn.keep_sharp = True
    bpy.context.view_layer.update()
    print(
        "Master" if hi else "Atlas",
        len(obs),
        "batches",
        sum(len(f) - 2 for vs, fs, sm in batches.values() for f in fs),
        "raw triangles",
        flush=True,
    )
    return obs


def run():
    if args.load:
        bpy.ops.import_scene.gltf(filepath=str(args.load))
    else:
        if args.draft:
            finish.enamel = lambda *_: None
        obs = generate(not args.draft)
    if args.bake:
        import transfer

        low = generate(False)
        transfer.bake(sc, obs, low, out, args.bake, joints, frames, HAFT)
        return
    if args.pose:
        import motion

        clip, *times = args.pose
        motion.install(obs, joints, frames, HAFT, [clip])
        import armament

        armament.stage(sc)
    finish.studio(sc)
    for view in args.view:
        finish.camera(sc, view, args.size, args.samples)
        for when in args.pose[1:] if args.pose else [""]:
            if when:
                sc.frame_set(round(float(when) * 60))
            sc.render.filepath = str(out / (view + "_".join(["", args.pose[0], when] if when else []) + ".png"))
            bpy.ops.render.render(write_still=True)
    if args.master:
        finish.camera(sc, "hero", 2000, 36)
        sc.render.filepath = "//previews/hero.png"
        bpy.ops.object.select_all(action="DESELECT")
        for screen in bpy.data.screens:
            for area in screen.areas:
                if area.type == "VIEW_3D":
                    space = area.spaces.active
                    space.overlay.show_overlays = False
                    space.shading.color_type = "MATERIAL"
                    space.shading.light = "STUDIO"
                    space.shading.show_cavity = True
                    space.region_3d.view_perspective = "CAMERA"
                    space.region_3d.view_camera_zoom = 8
        bpy.ops.wm.save_as_mainfile(filepath=str(out / "HK-12.blend"), compress=True)


if __name__ == "__main__":
    run()
