"""From a few drawn poses to a move with mass in it.

A clip is poses at times. Between them the joints aim for the pose, and each
part of the body gets there as heavy as it is: hips first, then the chest, the
arm after the shoulder, the head and the tail last, all a little past the mark
and back. Hands and feet on the ground stay exactly where they were put.
"""

from copy import deepcopy
from dataclasses import dataclass, field
from math import exp, pi, sin

import numpy as np
from mathutils import Quaternion
from mathutils import Vector as V
from motion import GRIPS, SIDES, Limb, Pose, both, tail, turn

RATE = 240
KNUCKLE = 0.265
BALL = {}

# Hertz and damping of each part's spring, and how late it starts
PARTS = {
    "root": (7.0, 0.80, 0.0),
    "pelvis": (7.0, 0.75, 0.0),
    "lumbar": (7.5, 0.70, 0.008),
    "thorax": (7.5, 0.66, 0.014),
    "mantle": (9.0, 0.60, 0.018),
    "arm": (13.0, 0.72, 0.0),
    "leg": (12.0, 0.80, 0.0),
    "gaze": (6.0, 0.62, 0.020),
    "jaw": (7.0, 0.45, 0.0),
    "tail": (3.2, 0.42, 0.030),
}


# ------------------------------------------------------------------ poses, briefly


def knuck(s, x, y, yaw=12, lean=2, out=0.9, z=0.0):
    """A hand standing on its knuckles."""
    return Limb(V((s * x, y, z)), turn(lean, s * yaw, 0), V((s * out, 0.75, 0.1)), GRIPS["knuckle"])


def palm(s, x, y, z, turns, grip="claw", pole=(0.85, 0.6, 0.0)):
    """A hand in the air: the wrist, its turn, the grip."""
    return Limb(V((s * x, y, z)), turn(turns[0], s * turns[1], s * turns[2]), V((s * pole[0], pole[1], pole[2])), GRIPS[grip], True)


def foot(s, x, y, yaw=14, heel=0, out=0.75):
    return Limb(V((s * x, y, 0)), turn(heel, s * yaw, 0), V((s * out, -1, 0.1)), (-heel * 0.8, 0, 0))


def kick(s, x, y, z, turns, toe=20, pole=(0.5, -1, 0.1)):
    return Limb(V((s * x, y, z)), turn(turns[0], s * turns[1], s * turns[2]), V((s * pole[0], pole[1], pole[2])), (toe, 0, 0), True)


NAMES = {"hl": ("hand", ".L"), "hr": ("hand", ".R"), "fl": ("foot", ".L"), "fr": ("foot", ".R"), "ml": ("mantle", ".L"), "mr": ("mantle", ".R")}


def to(base, **kw):
    """`base` with some of it changed. Pelvis and gaze are (pitch, yaw, roll)."""
    p = deepcopy(base)
    for k, v in kw.items():
        if k in NAMES:
            a, b = NAMES[k]
            getattr(p, a)[b] = v
        elif k == "root":
            p.root = V(v)
        elif k in ("pelvis", "gaze"):
            setattr(p, k, turn(*v))
        elif k == "tail":
            p.tail = tail(*v)
        else:
            setattr(p, k, v)
    return p


def flip(p):
    """The same pose in a mirror."""
    q = deepcopy(p)
    m = lambda r: Quaternion((r.w, r.x, -r.y, -r.z))  # noqa: E731
    x = lambda v: V((-v.x, v.y, v.z)) if v is not None else None  # noqa: E731

    def limb(a):
        return Limb(x(a.at), m(a.turn), x(a.pole), a.grip, a.direct)

    q.root = x(p.root)
    q.pelvis, q.gaze = m(p.pelvis), m(p.gaze)
    q.lumbar = (p.lumbar[0], -p.lumbar[1], -p.lumbar[2])
    q.thorax = (p.thorax[0], -p.thorax[1], -p.thorax[2])
    q.mantle = both(p.mantle[".R"], p.mantle[".L"])
    q.hand = both(limb(p.hand[".R"]), limb(p.hand[".L"]))
    q.foot = both(limb(p.foot[".R"]), limb(p.foot[".L"]))
    q.tail = [(a, -b) for a, b in p.tail]
    return q


# ------------------------------------------------------------------ keys


@dataclass
class Key:
    at: float
    pose: Pose
    ease: str = "soft"  # How the travel to this key goes: soft, whip, drop, brake, even
    lift: float = 0.0  # A hand or foot moving over the ground picks itself up this much


EASES = {
    "soft": lambda u: u * u * (3 - 2 * u),
    "whip": lambda u: u**2.6,
    "drop": lambda u: u * u,
    "brake": lambda u: 1 - (1 - u) ** 2.4,
    "even": lambda u: u,
}


def channels(p):
    """A pose as plain numbers and turns, the limbs by wrist and ankle."""
    out = {"root": np.array(p.root), "pelvis": p.pelvis, "lumbar": np.array(p.lumbar, float), "thorax": np.array(p.thorax, float), "gaze": p.gaze}
    out["jaw"] = np.array([p.jaw], float)
    out["tail"] = np.array(p.tail, float).ravel()
    out["pinch"] = np.array([p.pinch], float)
    for s, tag in SIDES:
        out["mantle" + tag] = np.array(p.mantle[tag], float)
        h, f = p.hand[tag], p.foot[tag]
        at = h.at if h.direct else h.at + h.turn @ V((0, 0, KNUCKLE))
        out["hand" + tag] = np.array([*at, *(h.pole or V((s * 0.55, 0.9, -0.1))), *h.grip], float)
        out["hturn" + tag] = h.turn
        at = f.at if f.direct else f.at - f.turn @ BALL[tag]
        out["foot" + tag] = np.array([*at, *(f.pole or V((s * 0.45, -1, 0.1))), f.grip[0]], float)
        out["fturn" + tag] = f.turn
    return out


def planted(p, key):
    limb = p.hand[key[-2:]] if key.startswith("h") else p.foot[key[-2:]]
    return not limb.direct and abs(limb.at.z) < 1e-6


def part(key):
    k = key.split(".")[0]
    return {"hand": "arm", "hturn": "arm", "foot": "leg", "fturn": "leg", "pinch": "arm"}.get(k, k)


def quat(a):
    a = np.array([tuple(q) for q in a])
    for i in range(1, len(a)):
        if a[i] @ a[i - 1] < 0:
            a[i] = -a[i]
    return a


def follow(target, hz, damp, late, loop, stiff):
    """The path of a mass sprung to `target`, brought forward so it lands on time."""
    hz = hz * stiff
    n = len(target)
    lead = int((2 * damp / (2 * pi * hz) - late) * RATE)
    rounds = 3 if loop else 1
    seq = np.concatenate([target[:-1]] * rounds) if loop else target
    m = len(seq)
    x, v = seq[0].copy(), np.zeros_like(seq[0])
    w = 2 * pi * hz
    dt = 1 / RATE
    out = np.empty_like(seq)
    for i in range(m):
        want = seq[(i + lead) % m] if loop else seq[min(m - 1, max(0, i + lead))]
        for _ in range(2):
            v += (w * w * (want - x) - 2 * damp * w * v) * dt / 2
            x = x + v * dt / 2
        out[i] = x
    if loop:
        out = out[-(n - 1) :]
        return np.concatenate([out, out[:1]])
    return out


class Move:
    """A clip: keys, landings that ring through it, and its named moments."""

    def __init__(self, length, *keys, loop=False, hits=(), stiff=1.0, parts=None, wave=None, **marks):
        self.length, self.loop, self.marks = length, loop, marks
        self.keys = [k if isinstance(k, Key) else Key(*k) for k in keys]
        self.hits, self.stiff, self.own, self.wave = hits, stiff, parts or {}, wave
        self.track = None

    def bake(self):
        n = round(self.length * RATE) + 1
        ts = np.arange(n) / RATE
        keys = list(self.keys)
        if self.loop and keys[-1].at < self.length - 1e-6:
            keys.append(Key(self.length, keys[0].pose, keys[0].ease, keys[0].lift))
        ch = [channels(k.pose) for k in keys]
        self.track = {}
        seg = np.clip(np.searchsorted([k.at for k in keys], ts, "right") - 1, 0, len(keys) - 1)
        for name in ch[0]:
            spin = isinstance(ch[0][name], Quaternion)
            raw = []
            firm = np.zeros(n)
            for i, t in enumerate(ts):
                a = seg[i]
                b = min(a + 1, len(keys) - 1)
                gap = keys[b].at - keys[a].at
                u = EASES[keys[b].ease](min(1, (t - keys[a].at) / gap)) if gap > 0 else 0
                pa, pb = ch[a][name], ch[b][name]
                raw.append(pa.slerp(pb, u) if spin else pa + (pb - pa) * u)
                limb = name.split(".")[0] in ("hand", "hturn", "foot", "fturn")
                if limb:
                    q = min(1, (t - keys[a].at) / gap) if gap > 0 else 0
                    la, lb = planted(keys[a].pose, name), planted(keys[b].pose, name)
                    own = "hand" + name[-2:] if name[0] == "h" else "foot" + name[-2:]
                    still = la and lb and np.linalg.norm(ch[a][own][:3] - ch[b][own][:3]) < 0.03
                    if still:
                        firm[i] = 1
                    elif la and lb and not spin:
                        raw[-1] = raw[-1].copy()
                        raw[-1][2] += (keys[b].lift or (0.20 if name[0] == "h" else 0.12)) * sin(pi * q)
            raw = quat(raw) if spin else np.array(raw)
            hz, damp, late = PARTS[part(name)]
            f = self.stiff * self.own.get(part(name), 1.0)
            smooth = follow(raw, hz, damp, late, self.loop, f)
            if firm.any():
                k = np.hanning(int(0.05 * RATE) | 1)
                hold = np.minimum(1, np.convolve(np.pad(firm, len(k) // 2, "wrap" if self.loop else "edge"), k / k.sum(), "valid"))
                hold = np.where(firm > 0, np.maximum(hold, hold), 0) if False else hold
                smooth = smooth + (raw - smooth) * hold[:, None]
            if spin:
                smooth /= np.linalg.norm(smooth, axis=1, keepdims=True)
            self.track[name] = smooth
        for tag in (".L", ".R"):
            low = {"hand": 0.10, "foot": 0.05}
            for k, z in low.items():
                self.track[k + tag][:, 2] = np.maximum(self.track[k + tag][:, 2], z)
        ring = np.zeros(n)
        for t0, k in self.hits:
            for lap in range(2 if self.loop else 1):
                u = ts - t0 + lap * self.length
                ring += np.where(u >= 0, k * np.exp(-np.maximum(u, 0) / 0.085) * np.sin(2 * pi * 8.0 * u), 0)
        self.track["lumbar"][:, 0] += ring * 1.2
        self.track["thorax"][:, 0] += ring * 1.7
        self.track["root"][:, 2] -= ring * 0.013
        self.track["jaw"][:, 0] += np.abs(ring) * 1.5
        for k in ("mantle.L", "mantle.R"):
            self.track[k][:, 1] += ring * 3

    def pose(self, s):
        if self.track is None:
            self.bake()
        x = min(1, max(0, s)) * (len(self.track["root"]) - 1)
        i = min(int(x), len(self.track["root"]) - 2)
        k = x - i
        g = {n: a[i] + (a[i + 1] - a[i]) * k for n, a in self.track.items()}
        q = lambda n: Quaternion(g[n]).normalized()  # noqa: E731
        hand = {t: Limb(V(g["hand" + t][:3]), q("hturn" + t), V(g["hand" + t][3:6]), tuple(g["hand" + t][6:]), True) for t in (".L", ".R")}
        feet = {t: Limb(V(g["foot" + t][:3]), q("fturn" + t), V(g["foot" + t][3:6]), (g["foot" + t][6], 0, 0), True) for t in (".L", ".R")}
        p = Pose(
            root=V(g["root"]), pelvis=q("pelvis"), lumbar=tuple(g["lumbar"]), thorax=tuple(g["thorax"]), gaze=q("gaze"), jaw=max(0, g["jaw"][0]),
            mantle={t: tuple(g["mantle" + t]) for t in (".L", ".R")}, hand=hand, foot=feet, tail=[tuple(r) for r in g["tail"].reshape(9, 2)], pinch=g["pinch"][0],
        )  # fmt: skip
        if self.wave:
            self.wave(s, p)
        return p
