"""HK-09's thermal shroud: hood, half cape, split coat.

Heavy canvas over a metallised lining, the kind a sniper lies under so a drone
doesn't see him. It hides the saw arm to the elbow and leaves the gun arm, the
cells and the face clear. Cut in three pieces and dropped on the machine.
"""

import sys
from math import cos, pi, sin
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE), str(HERE.parent / "hunter_killer_shop"), str(HERE.parents[1] / "_lib")]
import garment
import shop as s
from garment import Cloth, drape, form, grid, weights_near
from shop import V, f

STORE = Path(__file__).resolve().parent / "drape"
_kept = {}


def _noise(t, seed, waves=7):
    r = np.random.default_rng(seed)
    return sum(r.uniform(0.3, 1) / k**0.7 * np.sin(k * t + r.uniform(0, 6.3)) for k in range(1, waves + 1)) / 2


def _tears(cols, seed, every, deep, start=0):
    """Column -> how far up from the hem the cloth is torn there, 0 for not."""
    r = np.random.default_rng(seed)
    out, c = {}, start + int(r.integers(2, every))
    while c < cols - 3:
        out[c] = r.uniform(*deep)
        c += int(r.integers(max(3, every // 2), every * 2))
    return out


def _cut(rows, cols, length, tears, closed):
    """Faces with the tears opened, and how near each point is to a raw edge."""
    def hole(r, c):
        return c in tears and (1 - r / (rows - 1)) * length[c] < tears[c]

    near = np.zeros((rows, cols))
    for c, d in tears.items():
        for r in range(rows):
            up = (1 - r / (rows - 1)) * length[c]
            if up < d + 12:
                for k in (c, (c + 1) % cols):
                    near[r, k] = 1
    return grid(rows, cols, closed, hole), near.ravel()


def cape():
    """A poncho cut long on the right and behind, torn to strips at the hem.
    Angle runs from the front (-Y) round by the robot's left (+X)."""
    cols, rows = 176, 62
    q = np.linspace(0, 2 * pi, cols, endpoint=False)
    #        front  fl    left  bl    back  br    right  fr    front
    reach = np.interp(q, np.arange(9) * pi / 4, [235, 215, 285, 620, 900, 1080, 1130, 700, 235])
    reach = np.convolve(np.concatenate([reach[-9:], reach, reach[:9]]), np.ones(19) / 19, "valid")
    reach = reach * (1 + 0.055 * _noise(q, 4, 22))
    tears = _tears(cols, 5, 9, (60, 330))
    tears = {c: d for c, d in tears.items() if reach[c] > 520}
    fs, raw = _cut(rows, cols, reach, tears, True)
    vs, plan, hem, pin = [], [], [], []
    for r in range(rows):
        t = r / (rows - 1)
        for c in range(cols):
            rad = 104 + (reach[c] - 104) * t
            z = 2352 + 120 * min(1, (rad - 104) / 90) - 0.10 * max(0, rad - 300)
            wave = 9 * sin(q[c] * 11) * min(1, max(0, rad - 220) / 200)
            vs.append((rad * sin(q[c]), -30 - rad * cos(q[c]), z + wave))
            plan.append((q[c] * 330, rad))
            hem.append(max(np.clip(1 - (reach[c] - rad) / 30, 0, 1), raw[r * cols + c]))
            pin.append(1.0 if r == 0 else 0.0)
    out = drape(np.array(vs) * 0.001, fs, pin, 80, 30, 3.0)
    return Cloth(out, fs, plan, hem)


def coat():
    """Hung from the belt ring, open in front, torn to the thigh behind."""
    gap = 0.60
    cols, rows = 152, 74
    q = np.linspace(gap, 2 * pi - gap, cols)
    length = np.interp(q, [gap, 1.1, 1.9, pi, 2 * pi - 1.9, 2 * pi - 1.1, 2 * pi - gap], [560, 800, 900, 1010, 930, 860, 640])
    length = length * (1 + 0.075 * _noise(q, 11, 24))
    vent = cols // 2
    tears = _tears(cols, 12, 8, (70, 420))
    tears[vent - 1] = 720
    fs, raw = _cut(rows, cols, length, tears, False)
    vs, plan, hem, pin = [], [], [], []
    for r in range(rows):
        t = r / (rows - 1)
        for c in range(cols):
            n = length[c] * t
            a = 0.62 + 0.10 * cos(2 * q[c])
            rad = 136 + n * sin(a)
            wave = 1 + 0.05 * sin(q[c] * 13) * min(1, n / 200)
            vs.append((rad * wave * sin(q[c]), 4 - rad * wave * 0.92 * cos(q[c]), 1530 - n * cos(a)))
            plan.append((q[c] * 420, n))
            low = np.clip(1 - (length[c] - n) / 34, 0, 1)
            hem.append(max(low, raw[r * cols + c], 1.0 if c in (0, cols - 1) else 0))
            pin.append(1.0 if r == 0 else 0.0)
    out = drape(np.array(vs) * 0.001, fs, pin, 80, 30, 3.0)
    return Cloth(out, fs, plan, hem)


def hood():
    """Two side panels on a centre seam, the face edge wired so it stands off
    the brow, and more cloth at the throat than it needs."""
    from body import SKULL

    side, rows = 26, 58
    # Down the face edge and down the back of the head, in the skull's frame
    k = [0.0, 0.10, 0.24, 0.42, 0.60, 0.72, 0.86, 1.0]
    face = np.array([(0, -214, 118), (50, -212, 110), (100, -190, 62), (124, -164, -30), (130, -128, -130), (134, -110, -210), (150, -112, -262), (168, -124, -300)], float)
    back = np.array([(0, 178, 128), (0, 204, 70), (0, 206, -10), (0, 184, -96), (0, 170, -176), (0, 190, -232), (0, 214, -276), (0, 232, -312)], float)
    wide = [0, 80, 126, 142, 154, 190, 226, 250]
    v = np.linspace(0, 1, rows)
    F = np.stack([np.interp(v, k, face[:, i]) for i in range(3)], 1)
    B = np.stack([np.interp(v, k, back[:, i]) for i in range(3)], 1)
    Wd = np.interp(v, k, wide)
    base = s.shift(0, -100, 2520)
    rough = 9 * _noise(np.linspace(0, 12, rows), 8, 9)
    vs, plan, hem, pin = [], [], [], []
    cols = 2 * side + 1
    for r in range(rows):
        t = np.clip((v[r] - 0.45) / 0.35, 0, 1)
        t = t * t * (3 - 2 * t)
        for c in range(cols):
            u = c / side - 1  # -1 right face edge, 0 back seam, 1 left face edge
            a = abs(u)
            sgn = 1 if u >= 0 else -1
            y = B[r, 1] + (F[r, 1] + rough[r] - B[r, 1]) * (0.5 - 0.5 * cos(pi * a) if r else a)
            x = F[r, 0] * a**3 + Wd[r] * sin(pi * min(a, 0.94)) ** 0.8 * (1 - 0.25 * a)
            z = B[r, 2] + (F[r, 2] - B[r, 2]) * a
            if r == 0:
                x, z = 0.4, z + 46 * sin(pi * a) ** 0.8
            fold = 12 * sin(v[r] * 26 + 2 * a) * t
            p = V((sgn * (x + fold * 0.4), y, z))
            w = (SKULL @ p).lerp(base @ p, t)  # The head is turned; the shoulders aren't
            vs.append(tuple(w))
            plan.append((u * 330, v[r] * 640))
            hem.append(np.clip(1 - (1 - a) * 330 / 22, 0, 1))
            edge = c in (0, cols - 1)
            pin.append(1.0 if (edge and v[r] < 0.62) or r == 0 else 0.35 if edge and v[r] < 0.8 else 0.0)
    fs = grid(rows, cols)
    out = drape(np.array(vs) * 0.001, fs, pin, 50, 26, 2.2, shrink=-0.03)
    return Cloth(out, fs, plan, hem)


PIECES = {"cape": cape, "coat": coat, "hood": hood}


def cut(name):
    """Drop one piece on the bare machine and keep it."""
    import body
    import finish

    s.start(False)
    body.body(cloth=False)
    obs = f.assemble("Dummy", garment.bpy.context.scene, finish.look)
    form(obs)
    STORE.mkdir(exist_ok=True)
    garment.save(STORE / (name + ".npz"), PIECES[name]())


def drapes():
    if not _kept:
        _kept.update({k: garment.load(STORE / (k + ".npz")) for k in PIECES if (STORE / (k + ".npz")).exists()})
        if "hood" in _kept:
            # The crown seam: two edges a hair apart, sewn
            v = _kept["hood"].vs
            for c in range(26):
                v[c] = v[52 - c] = (v[c] + v[52 - c]) / 2
        if "cape" in _kept:
            c = _kept["cape"] = garment.unseam(_kept["cape"], 176, 2 * pi * 330)
            c.fs = [tuple(reversed(q)) for q in c.fs]
        if "coat" in _kept:
            _kept["coat"].fs = [tuple(reversed(q)) for q in _kept["coat"].fs]
    return _kept


def step(x, a, b):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def wear():
    d = drapes()

    def cape_w(vs, fs):
        x, z = vs[:, 0], vs[:, 2]
        arm = step(-x, 0.24, 0.40)
        arm = arm * step(-x + (2.2 - z) * 0.10, 0.26, 0.40)
        # What hangs down the arm goes with the arm
        return {"Biceps.R": arm * 0.92, "Mantle.L": step(x, 0.22, 0.34) * 0.8, "Thorax": 1 - arm * 0.92 - step(x, 0.22, 0.34) * 0.8}

    def coat_w(vs, fs):
        x, z = vs[:, 0], vs[:, 2]
        left = step(x, -0.07, 0.07)
        go = step(1.50 - z, 0.0, 0.42) * 0.86
        shin = step(0.90 - z, 0.0, 0.45) * 0.30 * go
        return {"Pelvis": 1 - go, "Thigh.L": (go - shin) * left, "Thigh.R": (go - shin) * (1 - left), "Shin.L": shin * left, "Shin.R": shin * (1 - left)}

    def hood_w(vs, fs):
        z = vs[:, 2]
        head = step(z, 2.36, 2.52)
        neck = step(z, 2.26, 2.40) * (1 - head)
        return {"Scanner": head, "Cervical": neck, "Thorax": 1 - head - neck}

    for name, w, budget in (("cape", cape_w, 2300), ("coat", coat_w, 2000), ("hood", hood_w, 2000)):
        if name in d:
            garment.lay(d[name], w, "shroud", "lining", budget)


if __name__ == "__main__":
    cut(sys.argv[1])
