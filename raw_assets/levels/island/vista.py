"""What lies offshore: the sea out to the horizon, granite islets, green islands in the haze, a white
motor yacht holding station past the Pavilion (the man you came for, watching), two fishing boats and
a container ship. Lit in the shader (far.gdshader); out of reach."""
import math

import numpy as np

from ikit import rot_z
from jkit import Noise2
from plan import coast

G, R_, W_ = (0.11, 0.20, 0.065), (0.38, 0.33, 0.27), (0.80, 0.81, 0.82)


def sea(k):
    """Rings round the coast. Colour carries the distance offshore, so the shader knows shallow from deep and where to break."""
    d = [3.5, 1.2, 0.0, -1.0, -2.2, -4, -7, -12, -20, -34, -60, -110, -220, -500, -1100, -2600]
    n = 180
    th = np.linspace(0, 2 * math.pi, n + 1)
    c = coast(th)
    V, T = [], []
    for e in d:
        f = min(1, abs(e) / 220)
        r = (c - e / 0.93) * (1 - f) + f * (60 - e)
        for i in range(n + 1):
            V.append((math.cos(th[i]) * r[i], math.sin(th[i]) * r[i], 0.0))
            T.append((min(1, max(0, -e / 60.0)), min(1, max(0, (e + 12) / 16.0)), 0))
    m = n + 1
    F = [[a * m + i, (a + 1) * m + i, (a + 1) * m + i + 1, a * m + i + 1] for a in range(len(d) - 1) for i in range(n)]
    k.kind = "sea"
    k.raw(np.array(V), F, [np.array([V[q][:2] for q in f]) / 8 for f in F], "pooltile", vtint=np.array(T, np.float32), smooth=False)
    k.kind = "main"


def island(k, cx, cy, r, h, seed, rough=1.0):
    ns = Noise2(seed, r * 0.7, 4)
    nr, na = (7, 30) if r > 60 else (5, 18)
    V, T, F, U = [], [], [], []
    for i in range(nr + 1):
        t = i / nr
        for j in range(na):
            a = 2 * math.pi * j / na
            rr = r * (1 + 0.28 * math.sin(2 * a + seed) + 0.14 * math.sin(5 * a + seed * 2)) * (1 - t) * 1.0
            x, y = cx + math.cos(a) * rr, cy + math.sin(a) * rr * 0.8
            p = min(1, t * 6)
            z = -1.5 + (0.13 * h + 1.5) * p + h * 0.87 * (math.sin(min(1, t * 1.05) * math.pi / 2) ** 1.25) * (1 + 0.55 * rough * float(ns(x, y))) * (t > 0.01)
            V.append((x, y, z))
            c = np.array(R_) if t < 0.22 else np.array(G) * (0.82 + 0.4 * float(ns(x * 3, y * 3)))
            T.append(np.clip(c, 0.01, 1))
    for i in range(nr):
        for j in range(na):
            q = (j + 1) % na
            F.append([i * na + j, i * na + q, (i + 1) * na + q, (i + 1) * na + j])
    U = [np.array([(j / na * 2 * math.pi * r / 40, V[q][2] / 40) for q, j in zip(f, (f[0] % na, f[0] % na + 1, f[0] % na + 1, f[0] % na))]) for f in F]
    k.kind = "far"
    k.raw(np.array(V), F, U, "litter", vtint=np.array(T, np.float32), smooth=True)
    k.kind = "main"


class Ship:
    def __init__(self, k, x, y, yaw, s=1.0):
        self.k, self.p, self.R, self.s = k, np.array([x, y, 0.0]), rot_z(yaw), s

    def hull(self, sec, col):
        V = np.array([v for y, w, z0, z1 in sec for v in ((-w, y, z1), (-w * 0.7, y, z0), (w * 0.7, y, z0), (w, y, z1))]) * self.s @ self.R.T + self.p
        n = len(sec)
        F = [[i * 4 + j, (i + 1) * 4 + j, (i + 1) * 4 + j + 1, i * 4 + j + 1] for i in range(n - 1) for j in range(3)]
        F += [[i * 4, i * 4 + 3, (i + 1) * 4 + 3, (i + 1) * 4] for i in range(n - 1)]
        F += [[0, 1, 2, 3]]
        self.k.raw(V, F, [np.zeros((4, 2))] * len(F), "stucco", tint=col, smooth=False)

    def box(self, x, y, z, sx, sy, sz, col, slope=0.0):
        a, b = sx / 2, sy / 2
        v = [(-a, -b, 0), (a, -b, 0), (a, b, 0), (-a, b, 0), (-a, -b + slope * 0.4, sz), (a, -b + slope * 0.4, sz), (a, b - slope, sz), (-a, b - slope, sz)]
        V = (np.array(v) + [x, y, z]) * self.s @ self.R.T + self.p
        F = [[0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7], [4, 5, 6, 7]]
        self.k.raw(V, F, [np.zeros((4, 2))] * 5, "stucco", tint=col, smooth=False)


def yacht(k, x, y, yaw):
    """Sixty metres, five decks, a helipad aft, dark glass all the way round."""
    s = Ship(k, x, y, yaw)
    gl, navy = (0.02, 0.03, 0.045), (0.035, 0.06, 0.12)
    s.hull([(-30, 4.6, -0.5, 3.0), (-22, 5.6, -0.5, 3.4), (0, 5.8, -0.5, 4.2), (14, 4.8, -0.5, 5.2), (24, 2.6, 0.0, 6.2), (31, 0.25, 2.6, 7.0)], navy)
    s.box(0, -6, 3.9, 9.4, 42, 0.5, W_)
    for z, y0, y1, w in ((4.4, -22, 13, 8.6), (7.1, -17, 9, 7.6), (9.7, -10, 5, 6.2)):
        s.box(0, (y0 + y1) / 2, z, w, y1 - y0, 0.7, W_)
        s.box(0, (y0 + y1) / 2, z + 0.7, w * 0.97, y1 - y0 - 0.6, 1.3, gl, 1.6)
        s.box(0, (y0 + y1) / 2 - 1.2, z + 2.0, w + 0.9, y1 - y0 + 2.4, 0.4, W_, 1.8)
    s.box(0, -4, 12.4, 1.3, 2.0, 3.4, W_, 0.9)
    s.box(0, -4, 13.6, 5.0, 0.5, 0.3, W_)
    for sx in (-1.6, 1.6):
        s.box(sx, -4.6, 13.0, 1.1, 1.1, 1.1, W_)
    for q in range(9):
        s.box(5.62, -20 + q * 3.6, 2.2, 0.2, 1.6, 0.5, gl)
        s.box(-5.62, -20 + q * 3.6, 2.2, 0.2, 1.6, 0.5, gl)
    s.box(0, 19, 5.6, 5.0, 6.0, 0.5, W_, 1.5)


def build(c):
    k = c.k
    sea(k)
    k.kind = "far"
    yacht(k, -170, -205, 118)
    # a line of stacked containers under way, far south; two trawlers
    s = Ship(k, 520, -1500, 84, 1.0)
    s.hull([(-120, 17, -1, 14), (90, 17, -1, 14), (128, 1.5, 2, 18)], (0.28, 0.07, 0.05))
    s.box(0, -96, 14, 30, 16, 26, W_)
    rng = np.random.default_rng(4)
    for i in range(13):
        s.box(0, -74 + i * 12.6, 14, 32, 11.6, rng.uniform(10, 20), [(0.32, 0.09, 0.05), (0.06, 0.18, 0.28), (0.35, 0.3, 0.2), (0.08, 0.22, 0.14)][rng.integers(4)])
    for x, y, a in ((290, 170, 30), (-60, 400, 200)):
        s = Ship(k, x, y, a)
        s.hull([(-9, 2.6, -0.4, 1.8), (4, 2.7, -0.4, 2.2), (10, 0.3, 0.6, 3.6)], (0.06, 0.20, 0.26))
        s.box(0, -4.5, 1.8, 3.4, 5.0, 3.0, (0.6, 0.58, 0.5), 0.8)
        s.box(0, 2.0, 2.0, 0.25, 0.25, 7.0, (0.3, 0.26, 0.2))
        s.box(0, -2.0, 7.0, 0.2, 9.0, 0.2, (0.3, 0.26, 0.2))
    k.kind = "main"
    for x, y, r, h, sd in ((150, -60, 15, 9, 3), (172, -40, 8, 5, 5), (-120, 95, 12, 7, 8), (60, 190, 18, 12, 9), (-400, -60, 62, 34, 12), (-640, 210, 110, 56, 14),
                           (520, 410, 120, 58, 15), (820, -300, 150, 66, 17), (-260, -1250, 230, 84, 19), (1250, 900, 330, 120, 21), (-1350, 760, 380, 135, 23), (160, 1750, 640, 150, 25), (-760, 1700, 460, 120, 27)):
        island(k, x, y, r, h, sd)
