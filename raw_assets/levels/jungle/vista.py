"""Red Teak: the view. Everything here is out of reach and exists for scale.

  - A ring of hills from the edge of the ground mesh (a 300 m square) out to
    1.5 km: jungle ridges climbing behind the camp to the north, east and
    west; to the south the valley floor 60 m below the drop.
  - The valley: a patchwork of paddies (green rice, silver water, brown
    stubble), a braided river, a hamlet or two of tin-roofed houses.
  - Limestone karst towers, the region's signature: sheer grey walls streaked
    black and orange, jungle on every ledge and on the rounded tops, 80 to
    330 m tall, from 300 m out to 1.4 km.

Kind "far": no lightmap; the far shader lights it with the sun and sky and the
fog turns it to haze with distance (sky.py renders the panorama beyond it).
"""
import math

import numpy as np

from jkit import Noise2, smoothstep

K = None
C = None
RNG = np.random.default_rng(777)
N_RIDGE = Noise2(91, 180.0, 4)
N_FINE = Noise2(92, 40.0, 3)
VALLEY_Z = -62.0
INNER = 150.0
OUTER = 1500.0


def rn(a, b):
    return float(RNG.uniform(a, b))


def south_weight(th):
    """1 toward the valley (south, -Y), 0 toward the ridges."""
    s = -math.sin(th)
    return float(smoothstep(-0.15, 0.55, s))


def ring_height(x, y, th, t):
    r = math.hypot(x, y)
    sw = south_weight(th)
    ridge = 25.0 + (r - INNER) / (OUTER - INNER) * 260.0 * (0.6 + 0.6 * N_RIDGE(x, y)) + 30.0 * N_FINE(x, y)
    valley = VALLEY_Z + 0.6 * N_FINE(x, y) * smoothstep(0, 400, r - INNER) + smoothstep(900, 1500, r) * 160.0 * (0.5 + N_RIDGE(x, y))
    return ridge * (1 - sw) + valley * sw


def ring():
    n_th = 160
    radii = np.concatenate([[0.0], np.linspace(0.02, 1.0, 22) ** 1.6])
    verts, tints = [], []
    for i in range(n_th):
        th = i / n_th * 2 * math.pi
        c, s = math.cos(th), math.sin(th)
        m = max(abs(c), abs(s))
        ix, iy = INNER * c / m, INNER * s / m  # the square's edge at this angle
        for j, t in enumerate(radii):
            x = ix + (OUTER * c - ix) * t
            y = iy + (OUTER * s - iy) * t
            if j == 0:
                z = float(C["H"](ix, iy))
            else:
                z = ring_height(x, y, th, t)
                z = z * smoothstep(0.0, 0.08, t) + float(C["H"](ix, iy)) * (1 - smoothstep(0.0, 0.08, t))
            verts.append((x, y, z))
            sw = south_weight(th)
            green = np.array([0.36, 0.44, 0.22]) * (0.85 + 0.3 * N_FINE(x * 3, y * 3))
            valley = np.array([0.44, 0.5, 0.26])
            tints.append(green * (1 - sw * (1 - smoothstep(0.1, 0.5, t))) + valley * sw * (1 - smoothstep(0.1, 0.5, t)))
    nr = len(radii)
    faces, uvs = [], []
    V = np.array(verts)
    for i in range(n_th):
        for j in range(nr - 1):
            a = i * nr + j
            b = ((i + 1) % n_th) * nr + j
            f = [a, b, b + 1, a + 1]
            faces.append(f)
            uvs.append(V[f, :2] / 60.0)
    K.raw(V, faces, uvs, "litter", vtint=np.array(tints, np.float32), smooth=True)


def valley_patchwork():
    """Fields on the valley floor: rice, flooded, stubble; and the river."""
    rng = RNG
    for gx in np.arange(-700, 700, 24.0):
        for gy in np.arange(-700, -160, 18.0):
            r = math.hypot(gx, gy)
            if r < 170 or r > 760:
                continue
            th = math.atan2(gy, gx)
            if south_weight(th) < 0.9:
                continue
            z = ring_height(gx, gy, th, 0) + 0.35
            kind = rng.random()
            if kind < 0.45:
                t = (0.32 + rng.uniform(-0.05, 0.06), 0.48 + rng.uniform(-0.05, 0.05), 0.18)
            elif kind < 0.75:
                t = (0.62, 0.68, 0.72)  # flooded: the sky in it
            else:
                t = (0.5, 0.42, 0.3)
            w, d = 24.0 * rng.uniform(0.8, 0.95), 18.0 * rng.uniform(0.8, 0.95)
            p = [(gx - w / 2, gy - d / 2, z), (gx + w / 2, gy - d / 2, z), (gx + w / 2, gy + d / 2, z), (gx - w / 2, gy + d / 2, z)]
            K.raw(np.array(p), [[0, 1, 2, 3]], [np.array(p)[:, :2] / 60.0], "plastic" if kind >= 0.45 and kind < 0.75 else "grass",
                  vtint=np.tile(np.array(t, np.float32), (4, 1)), smooth=False)
    # the river: a braid across the valley, silver-brown
    xs = np.arange(-1500, 1500.1, 30.0)
    yc = -520 + 90 * np.sin(xs / 260.0) + 40 * np.sin(xs / 97.0 + 1.0)
    w = 26 + 10 * np.sin(xs / 140.0)
    verts, faces, uvs = [], [], []
    for i, x in enumerate(xs):
        th = math.atan2(yc[i], x)
        z = ring_height(x, yc[i], th, 0) + 0.5
        verts += [(x, yc[i] - w[i], z), (x, yc[i] + w[i], z)]
    for i in range(len(xs) - 1):
        a = i * 2
        f = [a, a + 2, a + 3, a + 1]
        faces.append(f)
        uvs.append(np.array([verts[j][:2] for j in f]) / 60.0)
    K.raw(np.array(verts), faces, uvs, "plastic", vtint=np.tile(np.array((0.6, 0.62, 0.6), np.float32), (len(verts), 1)), smooth=False)
    # hamlets: small houses with tin roofs along the river
    for hx, hy, n in ((-260, -430, 7), (180, -470, 9), (420, -600, 5), (-480, -640, 6)):
        for i in range(n):
            x, y = hx + rn(-40, 40), hy + rn(-30, 30)
            z = ring_height(x, y, math.atan2(y, x), 0)
            yaw = rn(0, 360)
            K.box((x, y, z + 1.6), (7, 5, 3.2), "plastic", (0.6, 0.58, 0.52), yaw=yaw)
            K.box((x, y, z + 3.4), (7.6, 5.6, 0.4), "plastic", (0.55, 0.3, 0.22) if i % 3 else (0.4, 0.42, 0.44), yaw=yaw)


def karst(x, y, h, rbase, seed):
    """One limestone tower: a steep, lumpy, leaning column, grey cliffs streaked black and
    orange where water runs, jungle on every ledge and over the rounded crown."""
    rng = np.random.default_rng(seed)
    n_th, n_z = 28, 16
    base = ring_height(x, y, math.atan2(y, x), 0) - 4.0
    ph = rng.uniform(0, 10, 6)
    lean = np.array([rng.uniform(-1, 1), rng.uniform(-1, 1)]) * h * 0.08
    veg = Noise2(seed + 5, 0.35, 3)
    verts, tints = [], []
    for j in range(n_z + 1):
        t = j / n_z
        z = base + h * t
        for i in range(n_th):
            th = i / n_th * 2 * math.pi
            lump = (1 + 0.24 * math.sin(th * 3 + ph[0] + t * 2.5) + 0.13 * math.sin(th * 7 + ph[1] - t * 6)
                    + 0.1 * math.sin(th * 2 + ph[2]) + 0.07 * math.sin(th * 13 + ph[4] + t * 11))
            # bulges and an undercut band (overhangs) part way up
            lump *= 1 + 0.12 * math.sin(t * 7.0 + ph[5]) - 0.1 * math.exp(-((t - 0.3) / 0.08) ** 2)
            if t < 0.82:
                prof = 1.15 - 0.32 * t ** 1.4
            else:
                q = (t - 0.82) / 0.18
                prof = (1.15 - 0.32 * 0.82 ** 1.4) * math.sqrt(max(0.0, 1 - q * q) * 0.82 + 0.18)
            if j == n_z:
                prof = 0.1
            r = rbase * prof * lump * (1.3 if j == 0 else 1.0)
            verts.append((x + math.cos(th) * r + lean[0] * t * t, y + math.sin(th) * r + lean[1] * t * t, z))
            streak = 0.5 + 0.5 * math.sin(th * 11 + ph[3] + 0.4 * math.sin(t * 9))
            rock = np.array([0.5, 0.49, 0.46]) * (0.7 + 0.3 * streak)
            if streak > 0.86:
                rock = rock * np.array([1.08, 0.86, 0.6])  # orange-stained run
            if streak < 0.16:
                rock = rock * 0.45  # black algae streak
            g = float(veg(th * 3.0, t * 6.0))
            ledge = g > 0.1 - 0.5 * t
            if t >= 0.78 or ledge or j == 0:
                c = np.array([0.16, 0.25, 0.09]) * rng.uniform(0.75, 1.2)
            else:
                c = rock
            tints.append(c)
    faces, uvs = [], []
    V = np.array(verts)
    for j in range(n_z):
        for i in range(n_th):
            a = j * n_th + i
            b = j * n_th + (i + 1) % n_th
            f = [a, b, b + n_th, a + n_th]
            faces.append(f)
            u0, u1 = i / n_th * 8, (i + 1) / n_th * 8
            v0, v1 = j / n_z * h / 40, (j + 1) / n_z * h / 40
            uvs.append(np.array([(u0, v0), (u1, v0), (u1, v1), (u0, v1)]))
    top = list(range(n_z * n_th, (n_z + 1) * n_th))
    faces.append(top)
    uvs.append(V[top, :2] / 60.0)
    K.raw(V, faces, uvs, "limestone", vtint=np.array(tints, np.float32), smooth=True)


def towers():
    # (bearing in degrees from +X counter-clockwise, distance, height, base radius); most to the south
    spec = []
    rng = RNG
    for _ in range(34):
        bearing = -90 + rng.normal(0, 42)
        dist = rng.uniform(300, 1400)
        if abs(bearing + 90) > 75 and dist < 600:
            dist += 500
        h = rng.uniform(80, 200) * (1.0 + 0.6 * smoothstep(500, 1400, dist))
        rb = h * rng.uniform(0.22, 0.4)
        spec.append((bearing, dist, h, rb))
    # a couple of close giants that frame the view from the verandah
    spec += [(-112, 330, 170, 55), (-58, 420, 230, 70), (-84, 760, 300, 95)]
    for i, (b, d, h, rb) in enumerate(spec):
        x = math.cos(math.radians(b)) * d
        y = math.sin(math.radians(b)) * d
        karst(x, y, h, rb, 1000 + i)


def stepped_slope_note():
    """The drop below the last terrace is terraced in build.H (rice steps down the hill)."""


def build(ctx):
    global K, C
    K = ctx["k"]
    C = ctx
    K.kind = "far"
    ring()
    valley_patchwork()
    towers()
    K.kind = "main"
