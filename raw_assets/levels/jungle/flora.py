"""Red Teak: the jungle, the palms and bananas round the camp, bamboo, undergrowth, the rice.

Trunks, buttress roots, branches and fallen logs are opaque geometry (kind main,
lightmapped, with colliders: the trees are cover). Leaves are alpha-cut cards
from the foliage atlases (kind foliage; grass clumps are kind grass, which has a
draw distance), lit per vertex by the bake and moved by the wind in the shader.

The woods north and west of the camp are open enough to walk and fight in:
big trunks every ~8 m, mid trees between, undergrowth that hides a crouching
man but doesn't stop anyone. Beyond the clip walls the jungle closes up into
a wall, and on the hills further out it becomes a canopy of big blob cards.
"""
import math

import numpy as np

K = None
C = None
RNG = np.random.default_rng(5150)
BARK_PALE = (0.4, 0.39, 0.35)
G = (0.5, 0.5, 0.5)


def rn(a, b):
    return float(RNG.uniform(a, b))


def leafc(base=1.0):
    """A leaf tint: small hue and value jitter around neutral."""
    v = base * rn(0.82, 1.12)
    return (0.5 * v * rn(0.94, 1.06), 0.5 * v, 0.5 * v * rn(0.88, 1.08))


def unit(v):
    v = np.asarray(v, np.float64)
    return v / (np.linalg.norm(v) + 1e-9)


def free(x, y, pad=0.0):
    for x0, y0, x1, y1 in C["keepout"]:
        if x0 - pad <= x <= x1 + pad and y0 - pad <= y <= y1 + pad:
            return False
    return True


def open_ground(x, y):
    """1 where the camp, yard, road, pit or paddies are (no jungle), 0 in the woods."""
    m = C["masks"](np.array(x, float), np.array(y, float))
    return float(np.max([m["camp"], m["yard"], m["road"], m["pit"], m["paddy"]]))


def in_play(x, y, pad=0.0):
    x0, y0, x1, y1 = C["PLAY"]
    return x0 + pad < x < x1 - pad and y0 + pad < y < y1 - pad


# ====================================================================== plants

def crown_cluster(c, radius, n, size, rects=("broad1", "broad2"), flat=0.45, base=1.0):
    """Leaf sprays scattered over a squashed sphere round `c`, facing out and up."""
    for _ in range(n):
        th = rn(0, 2 * math.pi)
        ph = rn(-0.35, 1.2)
        d = np.array([math.cos(th) * math.cos(ph), math.sin(th) * math.cos(ph), math.sin(ph) * flat])
        p = np.asarray(c) + d * radius * rn(0.55, 1.0)
        out = unit([d[0], d[1], 0.0]) if abs(d[2]) < 0.99 else np.array([1.0, 0, 0])
        right = np.array([-out[1], out[0], 0.0])
        tilt = rn(0.25, 1.1)  # 0 = upright card, ~1.4 = lying flat
        up = unit(np.array([0, 0, 1.0]) * math.cos(tilt) + out * math.sin(tilt))
        rect = rects[int(RNG.integers(0, len(rects)))]
        s = size * rn(0.75, 1.2)
        K.card(p, right, up, s, s, "foliage_a", rect, leafc(base), wind=(0.25, 0.7), centred=True, flip=RNG.random() < 0.5)


def flange(x, y, g, d, s, r, reach, top, tint, steps):
    """One buttress root: a wing that sweeps down from the trunk in a curve, thick where it joins, wavering a
    little on its way out, damp and green at the foot. Inside the box that stops rounds and men."""
    side = unit(s)
    waver = math.sin(x * 3.1 + y * 5.7 + d[0] * 4.0) * 0.1
    verts, tints = [], []
    for i in range(steps + 1):
        t = i / steps
        out = r * 0.62 + (reach - r * 0.62) * t
        up = max(top * (1 - t) ** 1.9, 0.0) + 0.1 * (1 - t)
        half = np.linalg.norm(s) * (1.5 - 1.05 * t)
        o = np.array([x, y, 0.0]) + d * out + side * waver * math.sin(t * math.pi)
        for v, z in ((o - side * half * 1.7, g - 0.12), (o - side * half, g + up * 0.55), (o, g + up), (o + side * half, g + up * 0.55), (o + side * half * 1.7, g - 0.12)):
            verts.append((v[0], v[1], z))
            damp = max(0.0, 1.0 - max(z - g, 0.0) / 0.9)
            tints.append((tint[0] * (1 - 0.5 * damp), tint[1] * (1 - 0.32 * damp), tint[2] * (1 - 0.55 * damp)))
    faces, uvs = [], []
    verts = np.array(verts)
    along = verts @ d / K.tile("pale_bark")
    for i in range(steps):
        for j in range(4):
            f = [i * 5 + j, i * 5 + j + 1, (i + 1) * 5 + j + 1, (i + 1) * 5 + j]
            faces.append(f)
            uvs.append(np.array([(along[v] - d @ np.array([x, y, 0]) / K.tile("pale_bark"), verts[v][2] / K.tile("pale_bark")) for v in f]))
    K.raw(verts, faces, uvs, "pale_bark", vtint=np.array(tints, np.float32), tint=tint)


def buttress(x, y, g, r, n, tint=BARK_PALE, collide=True):
    for i in range(n):
        a = i / n * 2 * math.pi + rn(-0.3, 0.3)
        d = np.array([math.cos(a), math.sin(a), 0.0])
        s = np.array([-d[1], d[0], 0.0]) * rn(0.06, 0.09)
        reach = r + rn(0.8, 1.6)
        top = rn(1.1, 2.0)
        p0 = np.array([x, y, g + top]) + d * r * 0.7
        p1 = np.array([x, y, g - 0.1]) + d * reach
        p2 = np.array([x, y, g - 0.1]) + d * r * 0.6
        flange(x, y, g, d, s, r, reach, top, tint, 6 if collide else 3)
        if collide:
            mid = (p0 + p1 + p2) / 3
            L = float(np.linalg.norm(p1[:2] - p2[:2])) + 0.3
            K.colliders.append({"c": [round(float(mid[0]), 3), round(float(mid[1]), 3), round(float(g + top * 0.35), 3)],
                                "s": [round(L, 3), 0.22, round(top * 0.7, 3)], "yaw": round(math.degrees(a), 2), "surface": "wood"})


def big_tree(x, y, h=None, r=None, collide=True):
    """An emergent hardwood: pale smooth trunk, buttress roots, a high spreading crown, vines."""
    g = C["gz"](x, y)
    h = h or rn(20, 28)
    r = r or rn(0.5, 0.8)
    v = rn(0.75, 1.1)
    tint = (BARK_PALE[0] * v * rn(0.95, 1.08), BARK_PALE[1] * v, BARK_PALE[2] * v * rn(0.9, 1.05))
    mat = "pale_bark" if RNG.random() < 0.6 else "bark"
    if mat == "bark":
        tint = (0.46 * v, 0.44 * v, 0.4 * v)
    lean = np.array([rn(-0.6, 0.6), rn(-0.6, 0.6), 0.0])
    pts = [np.array([x, y, g - 0.3]) + lean * (t ** 2) + np.array([0, 0, h * t]) for t in np.linspace(0, 1, 5)]
    for i in range(4):
        r0 = r * (1 - 0.45 * i / 4)
        r1 = r * (1 - 0.45 * (i + 1) / 4)
        K.cyl(pts[i], pts[i + 1], r0, mat, tint, sides=12, caps=False, r1=r1)
    if collide:
        C["cyl_col"](pts[0], pts[2], r * 0.92, "wood")
    if collide:
        K.lathe(np.array([x, y, g]), [(r * 1.42, -0.15), (r * 1.14, 0.3), (r * 0.99, 1.15)], mat, tuple(c * 0.8 for c in tint), sides=12, cap_top=False, cap_bottom=False)
    buttress(x, y, g, r, int(RNG.integers(3, 6)), tint, collide=collide)
    top = pts[-1]
    nb = int(RNG.integers(6, 9))
    for i in range(nb):
        a = i / nb * 2 * math.pi + rn(-0.4, 0.4)
        d = np.array([math.cos(a), math.sin(a), rn(0.25, 0.8)])
        start = top - np.array([0, 0, rn(0.5, h * 0.3)])
        L = rn(4.0, 7.5)
        end = start + unit(d) * L
        K.cyl(start, end, r * 0.3, mat, tint, sides=6, caps=False, r1=r * 0.1)
        crown_cluster(end + np.array([0, 0, 0.6]), rn(3.8, 5.2), int(RNG.integers(12, 17)), rn(3.2, 4.0), base=rn(0.85, 1.05))
        if RNG.random() < 0.45:
            vx, vy = end[0] + rn(-1, 1), end[1] + rn(-1, 1)
            vl = rn(5, 10)
            right = unit([rn(-1, 1), rn(-1, 1), 0.0])
            K.card((vx, vy, end[2] - vl), right, (0, 0, 1), 1.0, vl, "foliage_b", "vine", leafc(0.9), wind=(0.9, 0.1))
    crown_cluster(top + np.array([0, 0, 1.0]), 3.0, 10, 3.2, base=0.95)
    # epiphytes: a fern clump in a crotch
    if RNG.random() < 0.5:
        fern(top[0], top[1], top[2] - 3.0, scale=1.3)


def mid_tree(x, y, h=None, collide=True):
    g = C["gz"](x, y)
    h = h or rn(7, 13)
    r = rn(0.16, 0.3)
    pale = RNG.random() < 0.4
    mat, tint = ("pale_bark", (0.36, 0.35, 0.31)) if pale else ("bark", (0.42, 0.42, 0.38))
    lean = np.array([rn(-0.5, 0.5), rn(-0.5, 0.5), 0.0])
    pts = [np.array([x, y, g - 0.2]) + lean * t * t + np.array([0, 0, h * t]) for t in np.linspace(0, 1, 3)]
    for i in range(2):
        K.cyl(pts[i], pts[i + 1], r * (1 - 0.3 * i), mat, tint, sides=8, caps=False, r1=r * (1 - 0.3 * (i + 1)))
    if collide:
        C["cyl_col"](pts[0], pts[1], r, "wood")
    for i in range(int(RNG.integers(3, 5))):
        a = rn(0, 2 * math.pi)
        c = pts[-1] + np.array([math.cos(a) * rn(0.8, 2.4), math.sin(a) * rn(0.8, 2.4), rn(-3.0, 0.5)])
        K.cyl(pts[-1] - np.array([0, 0, 1.5]), c, r * 0.4, mat, tint, sides=5, caps=False, r1=r * 0.15)
        crown_cluster(c, rn(2.2, 3.2), int(RNG.integers(10, 15)), rn(2.2, 3.0), base=rn(0.75, 0.95))


def palm(x, y, h=None, lean_dir=None):
    """A coconut palm: a thin curving grey trunk, a crown of drooping fronds, a few nuts."""
    g = C["gz"](x, y)
    h = h or rn(8, 13)
    a = rn(0, 2 * math.pi) if lean_dir is None else lean_dir
    lean = np.array([math.cos(a), math.sin(a), 0.0]) * h * rn(0.12, 0.25)
    pts = [np.array([x, y, g - 0.2]) + lean * (t ** 1.8) + np.array([0, 0, h * t]) for t in np.linspace(0, 1, 7)]
    K.tube(pts, 0.17, "pale_bark", (0.48, 0.45, 0.4), sides=8)
    C["cyl_col"](pts[0], pts[3], 0.18, "wood")
    top = pts[-1]
    n = int(RNG.integers(10, 14))
    for i in range(n):
        th = i / n * 2 * math.pi + rn(-0.2, 0.2)
        out = np.array([math.cos(th), math.sin(th), 0.0])
        droop = rn(-0.15, 0.55)
        axis = unit(out + np.array([0, 0, -droop]))
        side = np.array([-out[1], out[0], 0.0])
        L = rn(3.6, 4.6)
        c = top + axis * L * 0.5
        # two crossed cards along the frond axis: one upright, one lying
        K.card(c, axis, (0, 0, 1), L, L * 0.55, "foliage_a", "palm", leafc(1.0), wind=(0.1, 0.9), centred=True)
        K.card(c, axis, side, L, L * 0.55, "foliage_a", "palm", leafc(0.92), wind=(0.1, 0.9), centred=True)
    for i in range(4):
        th = rn(0, 2 * math.pi)
        K.cyl(top + np.array([math.cos(th) * 0.22, math.sin(th) * 0.22, -0.35]), top + np.array([math.cos(th) * 0.22, math.sin(th) * 0.22, -0.6]),
              0.12, "plastic", (0.34, 0.4, 0.14), sides=6)


def banana(x, y, n_stems=None):
    g = C["gz"](x, y)
    for s in range(n_stems or int(RNG.integers(2, 4))):
        bx, by = x + rn(-0.8, 0.8), y + rn(-0.8, 0.8)
        h = rn(1.6, 2.8)
        K.cyl((bx, by, g - 0.1), (bx, by, g + h), 0.13, "pale_bark", (0.42, 0.5, 0.3), sides=7, r1=0.09)
        for i in range(int(RNG.integers(5, 8))):
            th = rn(0, 2 * math.pi)
            out = np.array([math.cos(th), math.sin(th), 0.0])
            tilt = rn(0.35, 1.0)
            up = unit(np.array([0, 0, 1.0]) * math.cos(tilt) + out * math.sin(tilt))
            right = np.array([-out[1], out[0], 0.0])
            L = rn(1.8, 2.6)
            K.card((bx, by, g + h - 0.1), right, up, L * 0.55, L, "foliage_a", "banana", leafc(0.95), wind=(0.05, 0.9), flip=RNG.random() < 0.5)


def bamboo(x, y, n=None):
    g = C["gz"](x, y)
    n = n or int(RNG.integers(14, 22))
    for i in range(n):
        a = rn(0, 2 * math.pi)
        rr = rn(0, 0.8)
        bx, by = x + math.cos(a) * rr, y + math.sin(a) * rr
        h = rn(7, 12)
        lean = np.array([math.cos(a), math.sin(a), 0.0]) * h * rn(0.08, 0.25)
        top = np.array([bx, by, g + h]) + lean
        K.cyl((bx, by, g - 0.2), top, rn(0.04, 0.07), "pale_bark", (0.48, 0.56, 0.26), sides=5, caps=False, r1=0.025)
        for j in range(int(RNG.integers(4, 7))):
            t = rn(0.45, 1.0)
            p = np.array([bx, by, g]) + (top - np.array([bx, by, g])) * t
            out = unit([math.cos(a + rn(-1, 1)), math.sin(a + rn(-1, 1)), 0.0])
            K.card(p, out, (0, 0, 1), 2.2, 2.2, "foliage_b", "bamboo", leafc(1.0), wind=(0.4, 1.0), centred=True, flip=RNG.random() < 0.5)
    C["cyl_col"]((x, y, g - 0.2), (x, y, g + 4.0), 0.75, "wood")


def fern(x, y, z=None, scale=1.0):
    z = C["gz"](x, y) - 0.05 if z is None else z
    n = int(RNG.integers(6, 9))
    for i in range(n):
        th = i / n * 2 * math.pi + rn(-0.3, 0.3)
        out = np.array([math.cos(th), math.sin(th), 0.0])
        tilt = rn(0.6, 1.1)
        up = unit(np.array([0, 0, 1.0]) * math.cos(tilt) + out * math.sin(tilt))
        right = np.array([-out[1], out[0], 0.0])
        L = rn(0.9, 1.4) * scale
        K.card((x, y, z), right, up, L * 0.55, L, "foliage_b", "fern", leafc(0.9), wind=(0.0, 0.7))


def alocasia(x, y):
    g = C["gz"](x, y)
    for i in range(int(RNG.integers(3, 6))):
        th = rn(0, 2 * math.pi)
        out = np.array([math.cos(th), math.sin(th), 0.0])
        tilt = rn(0.5, 1.2)
        up = unit(np.array([0, 0, 1.0]) * math.cos(tilt) + out * math.sin(tilt))
        right = np.array([-out[1], out[0], 0.0])
        L = rn(0.9, 1.5)
        K.card((x, y, g + rn(0.2, 0.6)), right, up, L, L, "foliage_b", "alocasia", leafc(0.9), wind=(0.1, 0.7))


def grass(x, y, s=1.0):
    g = C["gz"](x, y) - 0.04
    a0 = rn(0, math.pi)
    for i in range(3):
        a = a0 + i * math.pi / 3
        right = np.array([math.cos(a), math.sin(a), 0.0])
        K.card((x, y, g), right, (0, 0, 1), 1.3 * s, 0.65 * s, "foliage_b", "grass", leafc(1.0), wind=(0.0, 1.0))


def rotten_log(a, b, r, seed):
    """A trunk long down: swollen and shrunk along its length, snapped at the ends, moss along the top."""
    from envkit import basis_from_dir
    rng = np.random.default_rng(int(abs(seed) * 100))
    d = b - a
    L = float(np.linalg.norm(d))
    R = basis_from_dir(d)
    sides, rings = 12, 7
    verts, tints = [], []
    for i in range(rings):
        t = i / (rings - 1)
        swell = r * (1.0 + 0.07 * math.sin(t * 9 + seed) - 0.1 * t)
        for j in range(sides + 1):
            q = j % sides / sides * math.tau
            n = R @ np.array([math.cos(q), math.sin(q), 0.0])
            jag = (0.22 * r * math.sin(q * 3 + seed) + 0.3 * r * math.sin(q * 5 + 1.3)) * (i in (0, rings - 1)) * (1 if i else -1)
            verts.append(a + d * t + n * swell * (1.0 + 0.035 * math.sin(q * 4 + i)) + d / L * jag)
            moss = min(max((n[2] - 0.25) * 1.7 + 0.5 * math.sin(t * 13 + q * 2 + seed), 0.0), 1.0)
            v = 1.0 + rng.uniform(-0.05, 0.05)
            tints.append(((0.42 - 0.22 * moss) * v, (0.41 + 0.03 * moss) * v, (0.34 - 0.24 * moss) * v))
    faces, uvs = [], []
    tile = K.tile("bark")
    for i in range(rings - 1):
        for j in range(sides):
            f = [i * (sides + 1) + j, i * (sides + 1) + j + 1, (i + 1) * (sides + 1) + j + 1, (i + 1) * (sides + 1) + j]
            faces.append(f)
            u, v = math.tau * r / tile, L / tile
            uvs.append(np.array([(j / sides * u, i / (rings - 1) * v), ((j + 1) / sides * u, i / (rings - 1) * v), ((j + 1) / sides * u, (i + 1) / (rings - 1) * v), (j / sides * u, (i + 1) / (rings - 1) * v)]))
    K.raw(np.array(verts), faces, uvs, "bark", vtint=np.array(tints, np.float32), tint=(0.42, 0.42, 0.34))
    for i, rev in ((0, True), (rings - 1, False)):   # the hollow, rotten inside
        ring = np.array(verts[i * (sides + 1):i * (sides + 1) + sides])
        c = ring.mean(0) + d / L * (0.35 * r if i == 0 else -0.35 * r)
        v = np.concatenate([ring, [c]])
        fs = [[j, (j + 1) % sides, sides] for j in range(sides)]
        fs = [f[::-1] for f in fs] if rev else fs
        K.raw(v, fs, [((v[f] - c) @ R)[:, :2] / 1.5 for f in fs], "sawdust", tint=(0.3, 0.26, 0.2), smooth=False)


def fallen_log(x, y, yaw, L, r):
    g0 = C["gz"](x, y)
    d = np.array([math.cos(math.radians(yaw)), math.sin(math.radians(yaw)), 0.0]) * L / 2
    a = np.array([x, y, 0.0]) - d
    b = np.array([x, y, 0.0]) + d
    a[2] = C["gz"](a[0], a[1]) + r * 0.7
    b[2] = C["gz"](b[0], b[1]) + r * 0.7
    rotten_log(a, b, r, x * 7.3 + y)
    C["cyl_col"](a, b, r, "wood")
    for t in np.linspace(0.1, 0.9, 4):
        p = a + (b - a) * t
        fern(p[0], p[1], p[2] + r * 0.6, scale=0.7)


# ====================================================================== placement

def scatter(region, spacing, accept, tries=6000, existing=None):
    """Poisson-disc-ish scatter: points at least `spacing` apart where accept(x, y) holds."""
    x0, y0, x1, y1 = region
    pts = [] if existing is None else list(existing)
    out = []
    grid = {}
    cell = spacing

    def near(x, y):
        cx, cy = int(x // cell), int(y // cell)
        for i in (-1, 0, 1):
            for j in (-1, 0, 1):
                for (px, py) in grid.get((cx + i, cy + j), ()):
                    if (px - x) ** 2 + (py - y) ** 2 < spacing * spacing:
                        return True
        return False

    for (px, py) in pts:
        grid.setdefault((int(px // cell), int(py // cell)), []).append((px, py))
    for _ in range(tries):
        x, y = rn(x0, x1), rn(y0, y1)
        if not accept(x, y) or near(x, y):
            continue
        grid.setdefault((int(x // cell), int(y // cell)), []).append((x, y))
        out.append((x, y))
    return out


def woods(x, y):
    """Jungle ground, except the open strip between the camp and the paddies (the view south stays clear)."""
    if -16.0 < x < 47.0 and -20.0 < y < -6.0:
        return False
    return open_ground(x, y) < 0.15


def build(ctx):
    global K, C
    K = ctx["k"]
    C = ctx
    K.kind = "main"
    trunks = []
    # ---- the playable woods (north and west), and the jungle edge round the camp
    big = scatter((-46, -36, 48, 44), 8.5, lambda x, y: woods(x, y) and free(x, y, 2.0) and not (C["pit_rr"](x, y) < 1.3), tries=3000)
    for x, y in big:
        trunks.append((x, y))
        K.kind = "main"
        big_tree(x, y)
    mid = scatter((-46, -36, 48, 44), 4.2, lambda x, y: woods(x, y) and free(x, y, 1.0) and not (C["pit_rr"](x, y) < 1.2), tries=4000, existing=big)
    for x, y in mid:
        trunks.append((x, y))
        mid_tree(x, y)
    ctx["edge_trees"] = [(x, y) for x, y in big if abs(x) < 26 and -15 < y < 22]
    print("  trees: big", len(big), "mid", len(mid), flush=True)
    # ---- outside the clip walls: the jungle closes up into a wall
    def border(x, y):
        x0, y0, x1, y1 = C["PLAY"]
        return (not in_play(x, y, -1.0)) and -60 < x < 60 and -44 < y < 60 and C["gz"](x, y) > -6 and woods(x, y)

    wall_big = scatter((-62, -46, 62, 62), 7.0, border, tries=2500)
    for x, y in wall_big:
        big_tree(x, y, h=rn(20, 30), collide=False)
    wall_mid = scatter((-62, -46, 62, 62), 3.2, border, tries=3000, existing=wall_big)
    for x, y in wall_mid:
        mid_tree(x, y, h=rn(6, 12), collide=False)
    print("  wall: big", len(wall_big), "mid", len(wall_mid), flush=True)
    # ---- palms: round the camp edge, along the paddy dikes, by the field hut
    def palm_ok(x, y):
        m = C["masks"](np.array(x), np.array(y))
        edge = 0.2 < float(m["camp"]) < 0.75 or (0.1 < float(m["paddy"]) < 0.6)
        return edge and free(x, y, 1.5) and float(m["road"]) < 0.2
    for x, y in scatter((-30, -42, 46, 22), 6.5, palm_ok, tries=2500)[:34]:
        palm(x, y)
    # ---- bananas by the longhouse, the cook shelter, the generator; bamboo where the woods start
    for x, y in ((-15.5, 15.5), (-11.5, 14.5), (-3.0, 14.0), (2.5, 12.5), (13.5, 5.5), (14.0, 0.0), (-19.0, 2.5), (-19.5, -3.5),
                 (-3.5, -14.0), (6.0, 11.5), (-22.0, 13.0), (4.5, 16.0)):
        if free(x, y, 0.4):
            banana(x, y)
    for x, y in scatter((-46, -36, 48, 44), 11.0, lambda x, y: 0.05 < open_ground(x, y) < 0.5 and free(x, y, 1.5), tries=2000)[:16]:
        bamboo(x, y)
    # ---- fallen logs across the woods (cover, and something to vault)
    for i, (x, y) in enumerate(scatter((-44, -10, 46, 42), 12.0, lambda x, y: woods(x, y) and free(x, y, 3.0) and in_play(x, y, 3.0), tries=800)[:12]):
        fallen_log(x, y, rn(0, 180), rn(5, 9), rn(0.32, 0.55))
    # ---- undergrowth
    K.kind = "foliage"
    n_f = 0
    for x, y in scatter((-62, -46, 62, 62), 2.3, lambda x, y: woods(x, y) and free(x, y, 0.3) and C["gz"](x, y) > -6, tries=9000):
        r = RNG.random()
        if r < 0.62:
            fern(x, y)
        elif r < 0.85:
            alocasia(x, y)
        else:
            K.kind = "grass"
            grass(x, y, 1.3)
            K.kind = "foliage"
        n_f += 1
    # the clearing's ragged edge: grass and ferns where camp meets jungle
    K.kind = "grass"
    n_g = 0
    for x, y in scatter((-46, -42, 48, 44), 1.6, lambda x, y: 0.08 < open_ground(x, y) < 0.7 and free(x, y, 0.4) and float(C["masks"](np.array(x), np.array(y))["road"]) < 0.3, tries=9000):
        grass(x, y, rn(0.8, 1.3))
        n_g += 1
    print("  undergrowth", n_f, "grass", n_g, flush=True)
    # ---- rice on the first three terraces (the last one is flooded, freshly planted, bare)
    K.kind = "foliage"
    T = C["TERRACES"]
    n_r = 0
    for i in range(3):
        wz = C["water_level"](i)
        for yy in np.arange(-44, -12, 0.5):
            for xx in np.arange(C["PADDY_X"][0], C["PADDY_X"][1], 1.05):
                x = xx + rn(-0.25, 0.25)
                y = yy + rn(-0.1, 0.1)
                yt = float(C["terrace_coord"](x, y))
                if not (T[i][1] + 1.6 < yt < T[i][0] - 0.3):
                    continue
                if C["gz"](x, y) > wz - 0.04 or not free(x, y, 0.2) or RNG.random() < 0.07:
                    continue
                # one field on terrace 2 has been harvested
                if i == 1 and 15.0 < x < 29.0:
                    continue
                K.card((x, y, wz - 0.06), (1, rn(-0.12, 0.12), 0), (rn(-0.05, 0.05), rn(-0.05, 0.05), 1), 1.5, 0.75, "foliage_b", "rice",
                       leafc(1.0), wind=(0.0, 1.0), flip=RNG.random() < 0.5)
                n_r += 1
    print("  rice cards", n_r, flush=True)
    # ---- the hills beyond: a canopy of big blob cards over the terrain past the walls
    n_b = 0
    for x, y in scatter((-150, -60, 150, 150), 9.0, lambda x, y: (abs(x) > 58 or y > 58) and C["gz"](x, y) > -20, tries=6000):
        g = C["gz"](x, y)
        z = g + rn(14, 24)
        for j in range(3):
            th = rn(0, 2 * math.pi)
            right = np.array([math.cos(th), math.sin(th), 0.0])
            up = unit(np.array([-math.sin(th), math.cos(th), 0.0]) * rn(0.3, 0.9) + np.array([0, 0, 1.0]))
            K.card((x + rn(-2, 2), y + rn(-2, 2), z + rn(-1.5, 1.5)), right, up, rn(10, 14), rn(8, 11), "foliage_b", "blob", leafc(0.85),
                   wind=(0.05, 0.15), centred=True)
        K.kind = "far"
        K.cyl((x, y, g - 0.5), (x, y, z - 3), rn(0.4, 0.7), "pale_bark", (0.26, 0.25, 0.22), sides=5, caps=False)
        K.kind = "foliage"
        n_b += 1
    print("  far canopy trees", n_b, flush=True)
    K.kind = "main"
