"""Hunter-killer chassis. Run with Blender 5.2, see README.md."""

import argparse
import sys
from collections import defaultdict
from itertools import pairwise
from math import atan2, cos, pi, radians, sin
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
ap.add_argument(
    "--view",
    nargs="+",
    choices=("hero", "front", "face", "rear", "side", "hand", "foot", "profile", "study"),
    default=[],
)
ap.add_argument("--size", type=int, default=1080)
ap.add_argument("--samples", type=int, default=12)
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
sc.render.threads = 4
sc.world = bpy.data.worlds.new("Studio")
bpy.context.preferences.filepaths.save_version = 0

# Shop drawings in millimetres. Blender and glTF in metres.
IDENTITY = Matrix.Identity(4)
X, Y, Z = V((1, 0, 0)), V((0, 1, 0)), V((0, 0, 1))


def rot(deg, axis):
    return Matrix.Rotation(radians(deg), 4, axis)


def shift(x=0, y=0, z=0):
    return Matrix.Translation((x, y, z))


# X, depth and height of each production casting, mounted on the new hip datum.
def billet(w, d, h):
    return Matrix.Diagonal((w, d, h, 1))


def frame(name, pivot, mat=IDENTITY, parent=None):
    global base, part
    if name in ("Pelvis", "Lumbar", "Thorax"):
        mat = shift(0, 0, 1430) @ billet(0.642, 0.615, 0.925) @ shift(0, 0, -1200) @ mat
    base, part = mat, name
    joints[name] = (mat @ V(pivot) * 0.001, parent)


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
    # Suspended cranium. Negative space behind the cheek arches is open to
    # the jaw hardware. The face mounts on a separately articulated neck.
    skull = shift(0, -141, 2571) @ rot(16, "Z") @ rot(15, "X")
    frame("Scanner", (0, 40, -111), skull, "Cervical")
    loft(
        [
            (-138, 0, 18, 111, 115, 25),
            (-60, 0, 20, 158, 168, 38),
            (34, 0, 12, 218, 214, 42),
            (96, 0, 24, 190, 183, 42),
        ],
        "joint",
        4,
    )
    # Low forehead with a break plane over each temple
    loft(
        [
            (27, 0, 2, 264, 246, 48),
            (81, 0, 12, 256, 230, 45),
            (114, 0, 16, 199, 200, 38),
            (130, 0, 16, 136, 142, 25),
        ],
        "armor",
        4,
    )
    loft([(127, 0, 11, 84, 152, 14), (134, 0, 17, 79, 119, 12)], "joint", 2)
    for i in range(6):
        box((0, -18 + i * 15, 134), (61, 7, 3), "void", 0.8)
    # Double break in the brow pushes the outer corners back into the skull.
    for s in [-1, 1]:
        frame("Scanner", (0, 40, -111), skull @ Matrix.Diagonal((s, 1, 1, 1)), "Cervical")

        def brow(x, z):
            return -169 + 0.49 * (z - 48) + 0.21 * x

        plate(
            [(1, 47), (1, 106), (56, 105), (109, 78), (132, 42), (117, 24), (63, 15), (45, 35)],
            brow,
            64,
            "brow",
            3,
        )
        plate([(7, 91), (61, 92), (91, 76), (66, 78), (7, 80)], lambda x, z: brow(x, z) - 1.8, 5, "void", 0.6)
        plate(
            [(1, 45), (43, 32), (62, 11), (116, 19), (136, 38), (121, -14), (65, -36), (10, -63)],
            lambda x, z: -144 + 0.17 * x,
            69,
            "void",
            2,
        )
        flank(
            [(-119, 46), (-58, 89), (31, 92), (86, 56), (103, -10), (53, -57), (-48, -68), (-103, -22)],
            123,
            42,
            "slate",
            4,
        )
        bolt((94, brow(94, 59) - 1, 59), V((0.18, -0.88, 0.43)), 6)
        beam((43, -66, 126), (51, 65, 131), 9, 13, "joint", 1, hint=X)
        cyl((91, 20, 0), (132, 20, 0), 53, "void", 2)
        hinge((124, 20, 0), X, 45, "joint")
        box((147, 20, 0), (6, 9, 37), "slate", 1, rot(-36, "X"))
        for i in range(4):
            box((126, -49 - i * 12, 10 + 6 * i), (9, 6, 35), "joint", 1, rot(-26, "X"))
        box((82, 100, 6), (55, 48, 116), "joint", 4, cut=11)
        for i in range(5):
            box((110, 101, i * 14 - 24), (6, 32, 7), "void", 0.8)
        # Recessed cheek cavity, floating zygomatic rail, exposed masseter
        plate(
            [(37, -39), (107, -10), (111, -59), (69, -117), (36, -117)],
            lambda x, z: -94 + 0.29 * (x - 40),
            51,
            "void",
            2,
        )
        plate(
            [(43, -55), (81, -22), (127, -7), (116, -44), (75, -60), (55, -75)],
            lambda x, z: -157 + 0.31 * (x - 44) - 0.065 * (z + 40),
            57,
            "slate",
            2.5,
        )
        plate(
            [(74, -44), (118, -20), (108, -33), (79, -49)],
            lambda x, z: -160 + 0.31 * (x - 44) - 0.065 * (z + 40),
            9,
            "joint",
            1,
        )
        bolt((107, -137, -34), V((0.28, -0.96, 0)), 5)
        plate(
            [(111, -43), (129, -25), (121, -80), (87, -128), (62, -154), (46, -144), (85, -105), (103, -76)],
            lambda x, z: -115 + 0.25 * (x - 72) - 0.1 * (z + 85),
            57,
            "armor",
            2,
        )
        ram((112, -48, -52), (63, -100, -139), 9, "steel")
        cyl((87, -114, -44), (56, -116, -136), 4.6, "nickel", 1)
        cyl((61, -115, -120), (54, -115, -139), 7, "steel", 1)
        # Truncated return of the lower jaw braces the grille.
        beam((77, -100, -129), (40, -142, -139), 17, 19, "steel", 2, 4)
        bolt((72, -110, -124), -Y, 6)
        hose([(118, 22, -37), (123, -22, -91), (97, -59, -124), (57, -95, -145)], 8, "rubber", 7)
        hose([(94, -3, -33), (101, -26, -91), (81, -80, -125), (63, -115, -132)], 4, "copper")
        beam((107, 23, -19), (67, -10, -128), 29, 44, "steel", 3, 6)
        for i in range(3):
            box(
                (75 + i * 12, -136 + 0.17 * (i * 12), -9 + i * 4),
                (5, 9, 10),
                "brass" if i == 2 else "joint",
                1,
                rot(18, "Y"),
            )
    frame("Scanner", (0, 40, -111), skull, "Cervical")
    # Maxilla and tapered, wraparound chrome breathing grille
    plate(
        [(-37, -47), (37, -47), (56, -106), (42, -143), (19, -160), (-19, -160), (-42, -143), (-56, -106)],
        lambda x, z: -156 - 0.13 * (z + 90),
        86,
        "armor",
        3,
    )
    plate([(-26, -54), (0, -47), (26, -54), (40, -86), (0, -81), (-40, -86)], -163, 44, "steel", 2)
    for s in (-1, 1):
        plate([(s * 3, -54), (s * 14, -57), (s * 29, -80), (s * 4, -77)], -165, 6, "void", 0.7)
    plate([(-52, -90), (0, -82), (52, -90), (42, -135), (0, -141), (-42, -135)], -157, 17, "void", 2)
    for i in range(13):
        x = (i - 6) * 8.25
        y = -171 + 13 * (x / 50) ** 2
        a = (x, y, -83 - abs(x) * 0.17)
        b = (x * 0.83, y + 5, -143 + abs(x) * 0.15)
        beam(a, b, 5.5, 11, "chrome", 1.82, end=0.78)
        cyl(V(a) - Y * 4.9, V(b) - Y * 4.9, 1.81, "chrome", 0.44, 12, r2=1.34)
        if hi:
            for z in (-106, -125):
                box((x * 0.93, -158, z), (7, 4, 2), "steel", 0.3)
    for i in range(-6, 6):
        for z, slant in [(-83, -0.17), (-143, 0.15)]:

            def at(x, z=z, slant=slant):
                return (
                    x if z == -83 else x * 0.83,
                    -171 + 13 * (x / 50) ** 2 + (0 if z == -83 else 5),
                    z + slant * abs(x),
                )

            beam(at(i * 8.25), at((i + 1) * 8.25), 4.5, 8.5, "nickel", 0.55)
    plate([(-40, -141), (0, -148), (40, -141), (18, -166), (-18, -166)], -155, 45, "slate", 2)
    box((0, -157, -154), (22, 5, 5), "void", 0.5)
    # A blackened optical barrel with engraved iris, ruby glass and a hot pinpoint
    p = V((0, -116, -7))
    disk(p, -Y, 66, 30, "joint", 2, 48)
    ring(p - Y * 27, -Y, 63, 47, 15, "steel", 1.5, 64)
    ring(p - Y * 41, -Y, 60, 44, 7, "armor", 1.2, 64)
    ring(p - Y * 44, -Y, 44, 41, 5, "nickel", 0.7, 64)
    disk(p - Y * 34, -Y, 43, 10, "void", 0.7, 64)
    ring(p - Y * 44, -Y, 39, 37, 2, "red", 0.3, 64)
    ring(p - Y * 43, -Y, 35, 31, 6, "joint", 0.5, 64)
    ring(p - Y * 44, -Y, 30, 26.5, 2, "ember", 0.4, 64)
    turned(p, -Y, [(42, 26), (47, 24), (50, 19), (52, 12)], "lens", 0.4, 64)
    ring(p - Y * 51, -Y, 14, 9, 2, "red", 0.4, 64)
    disk(p - Y * 52, -Y, 8.8, 2, "core", 0.5, 64)
    if hi:
        for j in range(48):
            a = j * pi / 24
            t = p + V((sin(a) * 53, -48, cos(a) * 53))
            if j % 8 == 4:
                bolt(t, -Y, 3.5)
            else:
                box(
                    t,
                    (1.1, 1.2, 6 if j % 4 == 0 else 3),
                    "nickel" if j % 4 == 0 else "steel",
                    0.15,
                    rot(7.5 * j, "Y"),
                )
        disk((11, -165, 9), -Y, 1.5, 2, "glint", 0.2, 16)
        disk((15, -165, 5), -Y, 0.85, 2, "glint", 0.2, 12)


def neck():
    frame("Cervical", (0, -48, 2334), IDENTITY, "Thorax")
    a, b = V((0, -33, 2300)), V((0, -101, 2502))
    axis = (b - a).normalized()
    cyl(a, b, 57, "void", 3)
    for j in range(8):
        t = a.lerp(b, 0.08 + j * 0.116)
        disk(t, axis, 66 + (j % 2) * 3, 13, "steel" if j % 3 == 1 else "joint", 1)
    for s in (-1, 1):
        ram((s * 87, -35, 2322), (s * 68, -111, 2482), 16)
        hose(
            [(s * 51, 35, 2315), (s * 65, 20, 2401), (s * 72, -3, 2452), (s * 60, -32, 2510)], 12, "rubber", 9
        )
        hose(
            [(s * 105, -62, 2326), (s * 91, -89, 2391), (s * 74, -125, 2444), (s * 54, -158, 2463)],
            7,
            "copper",
        )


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
    # Leave the lower bellows visible behind the articulated sternum.
    beam((0, -190, 1610), (0, -232, 1789), 114, 106, "joint", 4, 11)
    for z in range(1640, 1770, 26):
        box((0, -217 - (z - 1640) * 0.31, z), (138, 70, 15), "slate", 2, cut=12)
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
        for j in (1, 2):
            x = 256 + j * 35
            z = 1604 + j * 87
            plate(
                [(126, z + 70), (160, z + 51), (x, z + 125), (x - 10, z + 66), (174, z + 1), (123, z + 25)],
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
        # Small heat exchanger beneath each wing of the outer breastplate
        ram((77, -199, 1581), (116, -240, 1789), 21, "joint")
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
        frame(
            "Thorax", (0, 0, 1660), R @ shift(0, 0, 2090) @ billet(1, 1, 0.66) @ shift(0, 0, -2090), "Lumbar"
        )
        cyl((282, 0, 2090), (557, 0, 2090), 138, "void", 3)
        for k in range(4):
            disk((364 + 32 * k, 0, 2090), X, 151, 19, "steel" if k % 2 else "joint", 2)
        frame("Thorax", (0, 0, 1660), R, "Lumbar")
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
        disk((220, 243, 2340), Z, 53, 7, "void", 1)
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
        x = -318 - 29 * j
        disk((x, 196, 2167), Z, 19, 120, "joint", 2)
        disk((x, 196, 2272), Z, 14, 67, "steel", 1)
        disk((x, 196, 2335), Z, 6, 187 - j * 119, "joint", 1, 12)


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
    top = mirror @ shift(356, -5, 2254)
    upper = top @ rot(-9 if s > 0 else -15, "Y") @ rot(6 if s > 0 else 13, "X")
    # Circular shoulder races share the saddle axes, independent of arm rake.
    frame("Biceps" + tag, (0, 0, 0), top, "Thorax")
    disk((0, -87, 0), Y, 91, 188, "joint", 3)
    hinge((0, -88, 0), -Y, 79, "joint")
    ring((0, -106, 0), -Y, 50, 44, 4, "slate", 0.8)
    for i in range(3):
        u = V((sin(2 * pi * i / 3), 0, cos(2 * pi * i / 3)))
        bolt(u * 35 - Y * 110, -Y, 6)
    frame("Biceps" + tag, (0, 0, 0), upper @ billet(0.616, 0.647, 1.048), "Thorax")
    beam((0, 0, -80), (0, 0, -525), 116, 120, "joint", 4, 21)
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
    board(0, -63, -275, 89, 173)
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
    # Split saddle leaves the shoulder bearing and inner bridge exposed.
    frame("Mantle" + tag, (0, 0, 0), top, "Thorax")
    mantle = "hazard" if s == 1 else "division"
    loft([(30, 0, 0, 205, 204, 42), (104, -7, 0, 190, 188, 43), (131, -21, 0, 128, 148, 35)], "armor", 5)
    plate(
        [
            (-95, 63),
            (-62, 112),
            (19, 122),
            (82, 83),
            (106, -37),
            (80, -87),
            (63, -48),
            (76, -14),
            (66, 29),
            (39, 59),
            (-5, 72),
            (-42, 64),
            (-74, 29),
        ],
        lambda x, z: -124 + 0.105 * z + 0.06 * x,
        42,
        mantle,
        4,
    )
    flank(
        [(-87, 65), (-37, 87), (70, 69), (109, 17), (87, -109), (22, -155), (-61, -97)],
        lambda y, z: 114 - 0.17 * z,
        46,
        "mantle" if s == 1 else "slate",
        4,
    )
    for k in range(4):
        z = -25 - k * 17
        box((115 - 0.17 * z, 13, z), (9, 107 - k * 5, 7), "void", 1, rot(-10, "Y") @ rot(-14, "X"))
    for y in (-54, 71):
        bolt((110, y, 23), X, 7)
    for x, z in [(-61, 78), (62, 72), (85, -33)]:
        bolt((x, -124 + 0.105 * z + 0.06 * x, z), -Y, 6)
    box((0, 102, 8), (161, 40, 157), "armor", 4, cut=12)
    for k in range(5):
        box((0, 123, 51 - 20 * k), (118, 16, 8), "slate", 1, rot(-25, "X"))
    hose([(-71, -33, 127), (-60, -33, 145), (9, -33, 145), (24, -33, 127)], 6, "steel")
    # Elbow trunnion and forearm cage
    elbow = upper @ shift(0, 0, -548)
    fore = elbow @ rot(0 if s > 0 else 5, "Y") @ rot(-19 if s > 0 else -25, "X")
    frame("Forearm" + tag, (0, 0, 0), fore, "Biceps" + tag)
    cyl((-68, 0, 0), (69, 0, 0), 71, "joint", 3)
    hinge((66, 0, 0), X, 64, "slate")
    hinge((-66, 0, 0), -X, 58)
    frame("Forearm" + tag, (0, 0, 0), fore @ billet(0.625, 0.635, 1.055), "Biceps" + tag)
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
    # Narrow service recesses on the bracer.
    plate([(-74, -111), (-53, -99), (-32, -247), (-59, -230)], lambda x, z: -157 - 0.12 * z, 9, "joint", 1)
    beam((-61, -145, -119), (-48, -132, -229), 9, 11, "steel", 1.5)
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
        @ shift(0, 0, -507)
        @ rot(7 if s == 1 else 8, "X")
        @ rot(7, "Y")
        @ rot(-27 if s > 0 else -9, "Z")
        @ billet(0.83, 0.86, 0.995),
        tag,
    )


def hand(H, tag):
    frame("Claw" + tag, (0, 0, 0), H, "Forearm" + tag)
    cyl((0, 0, 16), (0, 0, -57), 59, "joint", 3)
    loft([(-157, 0, 0, 86, 182, 21), (-84, 0, 0, 106, 191, 24), (-18, 0, 0, 99, 114, 22)], "joint", 5)
    flank([(-60, -14), (53, -14), (99, -114), (68, -144), (-81, -133), (-102, -89)], 62, 36, "armor", 4)
    for j in [-1, 0, 1]:
        y = j * 68
        beam((63, j * 38, -41), (56, y, -142), 20, 24, "steel", 2, 4, X)
        hose([(25, j * 26, -23), (51, j * 47, -92), (28, y, -163), (42, y * 1.11, -204)], 7, "rubber")
        # Staggered knuckles, flexor on the inside and a hooked tool-steel tip
        a = V((0, y, -145 + abs(j) * 6))
        b = V((20 - j * 11, y * 1.37, -221 + abs(j) * 7))
        c = V((-19 - j * 19, y * 1.51, -298 + abs(j) * 16))
        d = V((-94 - j * 17, y * 1.48, -335 + abs(j) * 24))
        for k, (p, q, r) in enumerate([(a, b, 29), (b, c, 24), (c, d, 18)]):
            cyl(p - Y * r * 0.9, p + Y * r * 0.9, r, "joint", 1)
            for direction in [Y, -Y]:
                disk(p + direction * (r * 0.84), direction, r * 0.71, 6, "nickel", 1, 12)
                if hi:
                    disk(p + direction * (r * 0.84 + 5.5), direction, r * 0.37, 2, "joint", 0.5, 6)
            if k < 2:
                beam(p, q, 1.56 * r, 1.44 * r, "steel" if k else "slate", 3, 6, end=0.84)
                beam(p + X * r * 0.72, q + X * r * 0.69, r * 0.4, r * 1.6, "armor", 1.5, end=0.86)
                beam(p - X * r * 0.67, q - X * r * 0.72, 9, 16, "copper", 1)
            else:
                beam(p, (p + q) * 0.5 + V((3, 0, -9)), 36, 31, "steel", 2, 6, end=0.79)
                beam((p + q) * 0.5 + V((6, 0, -6)), q, 30, 27, "nickel", 1.5, 5, end=0.17)
    # Offset opposing thumb
    a, b, c, d = V((-32, -68, -62)), V((-106, -92, -97)), V((-147, -110, -159)), V((-141, -108, -228))
    for i, (p, q, r) in enumerate([(a, b, 38), (b, c, 30), (c, d, 22)]):
        cyl(p - Y * r * 0.91, p + Y * r * 0.91, r, "joint", 2)
        disk(p - Y * r * 0.85, -Y, r * 0.74, 7, "steel", 1.5, 12)
        bolt(p - Y * (r * 0.85 + 7), -Y, r * 0.42)
        beam(p, q, r * 1.6, r * 1.46, ["armor", "steel", "nickel"][i], 3, 7, end=0.78 if i < 2 else 0.18)


def leg(s, tag):
    mirror = Matrix.Diagonal((s, 1, 1, 1))
    h = V((130, 3, 1421))
    k = V((189, -177 if s < 0 else 3, 828))
    a = V((244, -65 if s < 0 else 176, 420))

    def align(p, q):
        return mirror @ Matrix.Translation(p) @ Z.rotation_difference(p - q).to_matrix().to_4x4()

    thigh = align(h, k)
    frame("Thigh" + tag, (0, 0, 0), thigh, "Pelvis")
    length = (h - k).length
    cyl((-77, 0, 0), (78, 0, 0), 88, "joint", 3)
    hinge((82, 0, 0), X, 69)
    # The visible side rails span the unarmoured gap below a short thigh plate.
    beam((0, 0, -39), (0, 0, -length), 105, 85, "joint", 4, 17, end=0.65)
    for j in [-1, 1]:
        ram((j * 48, 64, -49), (j * 32, 49, -length + 48), 29, "joint" if j < 0 else "steel")
        beam((j * 67, -29, -62), (j * 50, -24, -length + 26), 30, 58, "steel", 3, 8, end=0.84)
        beam((j * 69, -56, -95), (j * 51, -48, -length + 58), 11, 12, "slate", 1)
        hose(
            [
                (j * 54, 30, -40),
                (j * 89, 42, -194),
                (j * 78, 56, -380),
                (j * 63, 39, -477),
                (j * 46, 29, -length + 26),
            ],
            12,
            "rubber",
            10 if j == 1 else 0,
        )
    ram((0, -78, -76), (0, -52, -length + 46), 34, "slate")
    ram((-30, -62, -263), (-29, -59, -length + 54), 13)
    loft(
        [
            (-length + 52, 0, 0, 109, 118, 20),
            (-length + 110, 0, -3, 154, 151, 29),
            (-length + 134, 0, -5, 141, 138, 27),
        ],
        "armor",
        4,
    )
    plate(
        [(-62, -95), (9, -50), (70, -98), (83, -238), (44, -332), (-21, -384), (-63, -301), (-82, -145)],
        lambda x, z: -129 - 0.074 * z,
        62,
        "thigh" if s < 0 else "armor",
        5,
        1.03,
    )
    plate(
        [(31, -110), (55, -137), (49, -266), (19, -320), (11, -267)],
        lambda x, z: -131 - 0.074 * z,
        10,
        "joint",
        2,
    )
    for j in range(3):
        z = -152 - 18 * j
        box((35, -134 - 0.074 * z, z), (27, 10, 7), "steel", 0.8, rot(-17, "Y"))
    for x, z in [(-45, -128), (44, -118), (-24, -325)]:
        bolt((x, -129 - 0.074 * z, z), -Y, 7)
    flank(
        [(-73, -75), (37, -79), (84, -127), (67, -264), (0, -380), (-55, -308), (-90, -122)],
        lambda y, z: 121 + 0.077 * z,
        50,
        "slate",
        4,
    )
    flank(
        [(-52, -117), (36, -134), (51, -192), (32, -255), (-14, -313), (-42, -267)],
        lambda y, z: 128 + 0.077 * z,
        17,
        "armor",
        3,
    )
    for j in range(4):
        box((118 - j * 2, -2, -167 - j * 19), (8, 68 - j * 6, 10), "void", 1, rot(-20, "X"))
    for i in range(3):
        box((0, 85, -112 - 30 * i), (123, 23, 20), "joint", 2, rot(-14, "X"), 6)
    # Lower rail has a constant length in this drawing, scaled between the two
    # hinge centres so the forward and trailing leg both terminate at the socket.
    shin = align(k, a) @ Matrix.Diagonal((1, 1, (k - a).length / 438, 1))
    frame("Shin" + tag, (0, 0, 0), shin, "Thigh" + tag)
    cyl((-85, 0, 0), (86, 0, 0), 69, "joint", 4)
    hinge((87, 0, 0), X, 67, "slate")
    hinge((-83, 0, 0), -X, 58)
    beam((0, 0, -3), (0, 0, -424), 86, 88, "joint", 4, 17, end=0.73)
    for j in [-1, 1]:
        ram((j * 36, 63, -41), (j * 33, 34, -388), 23, "steel")
        beam((j * 64, -11, -5), (j * 41, -6, -427), 25, 54, "steel", 3, 7)
        hose(
            [
                (55 * j, 50, -34),
                (82 * j, 52, -119),
                (74 * j, 43, -227),
                (55 * j, 33, -349),
                (42 * j, 16, -409),
            ],
            8,
            "rubber" if j == -1 else "copper",
            8 if j == -1 else 0,
        )
    box((0, 82, -150), (106, 36, 164), "armor", 4, cut=14)
    for j in range(6):
        box((0, 100, -89 - 22 * j), (88, 15, 9), "joint", 1, rot(25, "X"))
    plate(
        [(-69, -81), (0, -119), (71, -87), (78, -178), (37, -335), (0, -399), (-36, -337), (-72, -185)],
        lambda x, z: -120 - 0.113 * z,
        62,
        "shin" if s == 1 else "armor",
        4,
    )
    plate(
        [(-27, -170), (0, -190), (30, -169), (22, -299), (0, -352), (-21, -297)],
        lambda x, z: -126 - 0.113 * z,
        17,
        "slate",
        2.5,
    )
    for j in [-1, 1]:
        bolt((j * 52, -106, -128), -Y, 7)
        beam((j * 57, -91, -182), (j * 37, -63, -338), 15, 20, "steel", 2)
    for j in range(6):
        z = -213 - 15 * j
        box((0, -127 - 0.113 * z, z), (32 - 2 * j, 8, 6), "joint", 1, rot(-8, "X"))
    frame("Patella" + tag, (0, 0, 0), mirror @ Matrix.Translation(k) @ rot(-6, "X"), "Shin" + tag)
    box((0, -56, -3), (127, 92, 129), "joint", 5, cut=24)
    plate(
        [(-83, 37), (-51, 91), (55, 91), (82, 38), (61, -60), (0, -114), (-60, -61)],
        -120,
        81,
        "steel",
        4,
        1.045,
    )
    for j in [-1, 1]:
        beam((j * 56, -36, 7), (j * 39, -82, 88), 28, 41, "slate", 3, 8)
        beam((j * 53, -35, 2), (j * 39, -85, -76), 22, 41, "armor", 3, 7)
    plate([(-72, 33), (-43, 83), (44, 83), (71, 32), (50, -46), (0, -98), (-50, -46)], -134, 35, "armor", 4)
    plate([(-49, 41), (0, 18), (48, 41), (43, 20), (0, -7), (-43, 20)], -136, 9, "joint", 1)
    for j in [-1, 1]:
        bolt((j * 40, -134, 57), -Y, 7)
    spring_foot(s, tag, a, mirror)


def spring_path():
    # A J in the sagittal plane. Cubic joins share tangent directions.
    controls = [
        ((-25, 439), (-5, 369), (99, 279), (105, 188)),
        ((105, 188), (111, 97), (9, 45), (-102, 39)),
        ((-102, 39), (-161, 36), (-211, 35), (-264, 69)),
    ]
    path = []
    for seg, p in enumerate(controls):
        a, b, c, d = map(V, p)
        count = (16, 23, 12)[seg] if hi else (6, 9, 5)[seg]
        for i in range(count + int(seg == 2)):
            t = i / count
            u = 1 - t
            y, z = a * u**3 + 3 * b * t * u * u + 3 * c * u * t * t + d * t**3
            dy, dz = ((b - a) * u * u + 2 * (c - b) * u * t + (d - c) * t * t).normalized()
            path.append((seg + t, y, z, -dz, dy))
    return path


def leaf(curve, x, half, offset, thick, mat, edge):
    # Swept cross-sections, tapered at both terminals. Recessed strip through
    # the middle of the spring exposes the lamination between the two rails.
    rows = []
    for t, y, z, ny, nz in curve:
        k = min(t, 1)
        width = half * (0.84 + 0.16 * k + 0.16 * max(t - 2, 0))
        h = thick * (1.06 - 0.14 * t)
        row = [
            (x + dx * width, y + ny * (offset + h * dh), z + nz * (offset + h * dh))
            for dx, dh in [(-1, -0.5), (1, -0.5), (1, 0.5), (-1, 0.5)]
        ]
        rows.append(row)
    n = len(rows)
    faces = [
        (i * 4 + k, i * 4 + (k + 1) % 4, (i + 1) * 4 + (k + 1) % 4, (i + 1) * 4 + k)
        for i in range(n - 1)
        for k in range(4)
    ]
    add(
        [v for row in rows for v in row],
        faces + [(3, 2, 1, 0), tuple(range(4 * n - 4, 4 * n))],
        mat,
        edge,
        range(len(faces)),
    )


def spring_foot(s, tag, a, mirror):
    foot = mirror @ shift(a.x, a.y, 0) @ rot(12 if s < 0 else 5, "Z")
    frame("Spring" + tag, (0, 0, a.z), foot, "Shin" + tag)
    # The socket hangs between two circular bearing races.
    cyl((-70, 0, a.z), (70, 0, a.z), 61, "joint", 3)
    for j in (-1, 1):
        hinge((j * 71, 0, a.z), j * X, 52, "slate")
        flank([(-59, 450), (9, 473), (44, 425), (58, 357), (13, 316), (-38, 366)], 56 * j, 22 * j, "slate", 4)
        bolt((57 * j, 27, 363), j * X, 9)
    loft([(341, 0, 17, 103, 56, 8), (379, 0, -10, 113, 82, 12), (442, 0, -23, 106, 87, 14)], "joint", 4)
    box((0, -46, 365), (118, 31, 57), "steel", 3, rot(33, "X"), 6)
    for j in (-1, 1):
        bolt((j * 35, -59, 357), V((0, -0.84, -0.54)), 10)
    curve = spring_path()
    # Carbon laminate, separate polished outer skids, double forefoot fork
    leaf(curve, 0, 61, 0, 26, "carbon", 2.6)
    for j in (-1, 1):
        leaf([c for c in curve if c[0] >= 0.25], j * 34, 30, -14, 10, "armor", 1.3)
        leaf([c for c in curve if 0.3 < c[0] < 2.78], j * 50, 3, -20, 3, "steel", 0.6)
        leaf([c for c in curve if 0.45 < c[0] < 2.6], j * 54, 6, 13, 5, "nickel", 1)
        leaf([c for c in curve if 0.3 < c[0] < 2.3], j * 30, 22, 14, 6, "joint", 1.4)
    leaf([c for c in curve if 1.5 < c[0] <= 3], 0, 66, 17, 16, "rubber", 2)
    for j in [-1, 1]:
        box((j * 38, -153, 11), (70, 136, 22), "rubber", 4, cut=12)
        for i in range(4):
            box((j * 73, -198 + 30 * i, 15), (5, 14, 13), "joint", 1)
        # Toe ends climb with the tip of the leaf
        box((j * 37, -238, 33), (69, 67, 27), "rubber", 3, rot(-28, "X"), 8)
        flank(
            [(-274, 43), (-275, 74), (-261, 84), (-225, 61), (-222, 44), (-244, 31)],
            j * 73,
            j * 70,
            "slate",
            3,
        )
        bolt((j * 73, -246, 54), X * j, 8)
        box((j * 36, -275, 61), (47, 6, 9), "joint", 1)
    # Heel stop is an independent, short, split trailing link. Its shoe and
    # the front ground pads share z = 0 at rest.
    frame("Heel" + tag, (0, 104, 170), foot, "Spring" + tag)
    cyl((-72, 104, 170), (72, 104, 170), 41, "joint", 2)
    for j in [-1, 1]:
        hinge((71 * j, 104, 170), j * X, 39, "steel")
        beam((j * 44, 103, 164), (j * 37, 177, 46), 31, 50, "slate", 3, 7, X, end=0.83)
        ram((j * 37, 118, 169), (j * 32, 203, 48), 13, "steel")
        bolt((j * 59, 161, 77), j * X, 8)
    loft([(15, 0, 184, 119, 90, 20), (56, 0, 181, 112, 86, 21), (75, 0, 174, 89, 70, 14)], "armor", 3)
    box((0, 186, 13), (127, 99, 26), "rubber", 4, cut=20)
    box((0, 226, 36), (63, 7, 13), "steel", 1)


def generate(high):
    global hi, batches, joints
    hi = high
    joints = {}
    batches = defaultdict(lambda: ([], [], []))
    core()
    trunk()
    neck()
    head()
    for s, tag in [(1, ".L"), (-1, ".R")]:
        arm(s, tag)
        leg(s, tag)
    col = bpy.data.collections.new("HK-09  |  Baseline  |  " + ("Master" if hi else "Atlas"))
    sc.collection.children.link(col)
    obs = []
    pivots = {}
    foot_yaws = {}
    if hi:
        for name, (pos, parent) in joints.items():
            o = bpy.data.objects.new(name, None)
            col.objects.link(o)
            o.empty_display_type = "PLAIN_AXES"
            o.empty_display_size = 0.065
            if parent:
                o.parent = pivots[parent]
                pos = pos - joints[parent][0]
            # Align both hinges to their actual cross pins. The heel inherits
            # the ankle's yaw so R, X, X operates around the bearing axis.
            if name.startswith("Spring."):
                rear = joints["Heel" + name[-2:]][0] - joints[name][0]
                angle = atan2(-rear.x, rear.y)
                o.rotation_euler.z = angle
                foot_yaws[name] = angle
            elif name.startswith("Heel."):
                foot_yaws[name] = foot_yaws[parent]
                pos = Matrix.Rotation(-foot_yaws[name], 3, "Z") @ pos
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
            if name in foot_yaws:
                ob.matrix_parent_inverse = Matrix.Rotation(-foot_yaws[name], 4, "Z")
        else:
            ob.vertex_groups.new(name=name).add(list(range(len(vs))), 1, "REPLACE")
        obs.append(ob)
        me.materials.append(finish.material(key))
        if width > 0 and hi:
            bevel = ob.modifiers.new("Cast edge", "BEVEL")
            bevel.width = width * 0.00076
            bevel.segments = 3 if width > 2 else 2
            bevel.limit_method = "ANGLE"
            bevel.angle_limit = radians(28)
            bevel.harden_normals = True
            if key not in ("void", "joint", "rubber", "red", "amber", "lens", "core", "ember", "chrome"):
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
        obs = generate(True)
    if args.bake:
        import transfer

        low = generate(False)
        transfer.bake(sc, obs, low, out, args.bake)
        return
    finish.studio(sc)
    for view in args.view:
        finish.camera(sc, view, args.size, args.samples)
        sc.render.filepath = str(out / (view + ".png"))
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
        bpy.ops.wm.save_as_mainfile(filepath=str(out / "HK-09_Baseline.blend"), compress=True)


if __name__ == "__main__":
    run()
