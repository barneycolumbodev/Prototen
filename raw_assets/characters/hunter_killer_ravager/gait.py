"""How it moves: a heavy body thrown from its hands to its feet and back.

The travel of the trunk is not drawn. Each limb that touches the ground pushes
with a share of the machine's weight, and the bob, the pitch and the roll are
what those pushes do to a body this heavy. The limbs, the shoulder blades, the
springs and the tail follow from the same forces, so they always agree.

Metres, seconds and degrees. -Y is forward.
"""

from dataclasses import dataclass, field, replace
from math import cos, exp, pi, sin

import numpy as np
from mathutils import Quaternion
from mathutils import Vector as V
from motion import GRIPS, SIDES, Limb, Pose, both, tail, turn
from scipy.interpolate import CubicHermiteSpline, PchipInterpolator

N = 240  # Samples in a stride
G = 9.81


@dataclass
class Gait:
    period: float
    speed: float
    # When each limb lands, as a share of the stride: left, right
    hands: tuple
    feet: tuple
    hand_duty: float
    foot_duty: float
    # Middle of each limb's travel, and how far out it stands
    hand_at: tuple = (0.43, -0.92)
    foot_at: tuple = (0.45, 0.10)
    hand_lift: float = 0.42
    foot_lift: float = 0.20
    reach: float = 0.25  # How far past its landing a hand throws itself
    # The trunk's mean, and how much of the physics to show
    root: tuple = (0.0, 0.34, -0.05)
    pitch: float = 40
    bend: tuple = (10, 10)
    bob: float = 1.0
    rock: float = 1.0
    roll: float = 1.0
    peak: float = 0.72  # Under 1 a limb takes the weight early, like a dropped load
    hump: float = 1.0
    curl: tuple = ()  # Spine: keys of (share, degrees)
    twist: float = 0.0
    sway: float = 0.0
    give: float = 0.05  # How far the trunk sinks into its arms when they take it
    brow: float = 2
    jaw: float = 6
    toe: float = 50
    dig: float = 1.0
    drag: tuple = (0, 0, 0, 0, 0)
    pole: float = 0.9
    ring: float = 1.0


def push(t, start, duty, peak, hump):
    """One limb's share of the load over the stride, as a mean of 1."""
    u = ((t - start) % 1) / duty
    f = np.where(u < 1, np.sin(pi * np.clip(u, 0, 1) ** peak) ** hump, 0)
    return f / f.mean()


def twice(a, period):
    """The travel an acceleration makes in a loop."""
    k = np.fft.rfftfreq(len(a), period / len(a)) * 2 * pi
    f = np.fft.rfft(a - a.mean())
    f[1:] /= -(k[1:] ** 2)
    f[0] = 0
    return np.fft.irfft(f, len(a))


def slow(a, period, hz, damp=1.0):
    """A signal as a mass on a spring follows it, late and past the mark."""
    w = np.fft.rfftfreq(len(a), period / len(a)) / hz
    return np.fft.irfft(np.fft.rfft(a) / (1 - w**2 + 2j * damp * w), len(a))


def knocks(times, period, hz, fade, n=N):
    """What every landing leaves ringing in the frame."""
    t = np.arange(n) / n * period
    out = np.zeros(n)
    for start, k in times:
        for turn_ in range(3):
            u = t - start * period + turn_ * period
            out += np.where(u >= 0, k * np.exp(-np.maximum(u, 0) / fade) * np.sin(2 * pi * hz * u), 0)
    return out


def loop(t, *keys):
    k = sorted(keys)
    ts = [a - 1 for a, _ in k] + [a for a, _ in k] + [a + 1 for a, _ in k]
    return PchipInterpolator(ts, [v for _, v in k] * 3)(np.asarray(t) % 1)


def swing(u, lo, td, v, lift, past, keys):
    """A limb through the air: it leaves and lands at the speed of the ground."""
    us = [0, *[k[0] for k in keys], 1]
    ys = [lo, *[(lo + (td - lo) * k[1]) for k in keys], td]
    ys[-2] -= past
    slope = np.gradient(ys, us)
    slope[0], slope[-1] = v * 0.55, v * 0.8
    zs = [0, *[lift * k[2] for k in keys], 0]
    dz = np.gradient(zs, us)
    dz[0], dz[-1] = lift * 1.6, -lift * 5.5  # It is thrown at the floor
    return float(CubicHermiteSpline(us, ys, slope)(u)), max(0.0, float(CubicHermiteSpline(us, zs, dz)(u)))


ARM = [(0.18, 0.10, 0.52), (0.45, 0.52, 0.72), (0.74, 0.98, 1.0)]
LEG = [(0.18, 0.05, 0.85), (0.45, 0.50, 1.0), (0.78, 1.0, 0.72)]


class Stride:
    """One gait worked out. `pose(t)` for any share of the stride."""

    def __init__(self, g):
        self.g = g
        t = np.arange(N) / N
        T = g.period
        arm = {tag: push(t, g.hands[i], g.hand_duty, g.peak, g.hump) for i, (_, tag) in enumerate(SIDES)}
        leg = {tag: push(t, g.feet[i], g.foot_duty, g.peak, g.hump) for i, (_, tag) in enumerate(SIDES)}
        fh, ff = 0.5 * (arm[".L"] + arm[".R"]), 0.5 * (leg[".L"] + leg[".R"])
        # Lengths from the middle of the mass to the shoulders and to the hips
        ah, af, inertia = 0.46, 0.40, 0.30
        jh = af / (ah + af)
        self.z = twice(G * (jh * fh + (1 - jh) * ff - 1), T) * g.bob
        self.pitch = np.degrees(twice(G * jh * ah * (ff - fh) / inertia, T)) * g.rock
        side = 0.5 * jh * (arm[".L"] - arm[".R"]) * 0.45 + 0.5 * (1 - jh) * (leg[".L"] - leg[".R"]) * 0.30
        self.roll = -np.degrees(twice(G * side / 0.12, T)) * 0.16 * g.roll
        self.side = -twice(G * side, T) * 0.35 * g.sway
        lands = [(s, 1.0) for s in g.hands] + [(s, 0.7) for s in g.feet]
        self.ringing = knocks(lands, T, 8.5, 0.075) * g.ring
        # Elastic parts: how hard each arm is being driven into its shoulder
        self.load = {k: slow(a * jh * 0.5, T, 7.0, 0.55) for k, a in arm.items()}
        self.sink = slow(0.5 * (fh * jh + 0), T, 6.0, 0.6) - 0.5 * jh
        self.haul = slow(ff * (1 - jh) * 0.5, T, 6.0, 0.6) - 0.5 * (1 - jh)
        # The chin follows the drop late, the scanner is held level
        self.nod = slow(-(fh * jh + ff * (1 - jh)) + 1, T, 3.4, 0.45)
        self.curl = loop(t, *g.curl) if g.curl else np.zeros(N)
        self.hips = self.pitch + g.pitch
        # Tail: every joint wants to stay where the one before it was
        self.lag = [np.roll(self.pitch, int(N * 0.045 / T * (i + 1))) for i in range(9)]
        self.roam = [np.roll(self.roll, int(N * 0.055 / T * (i + 1))) for i in range(9)]

    def at(self, a, t):
        x = (t % 1) * N
        i = int(x)
        return float(a[i % N] + (a[(i + 1) % N] - a[i % N]) * (x - i))

    def limb(self, t, start, duty, centre, lift, past, keys):
        g = self.g
        span = g.speed * g.period * duty
        p = (t - start) % 1
        if p < duty:
            return centre + span * (p / duty - 0.5), 0.0, p / duty, -1.0
        u = (p - duty) / (1 - duty)
        y, z = swing(u, centre + span / 2, centre - span / 2, g.speed * g.period * (1 - duty), lift, past, keys)
        return y, z, 1.0, u

    def pose(self, t):
        g, at = self.g, lambda a: self.at(a, t)
        roll, side, ring_ = at(self.roll), at(self.side), at(self.ringing)
        curl, pitch = at(self.curl), at(self.hips)
        hand, foot, mantle = {}, {}, {}
        for i, (s, tag) in enumerate(SIDES):
            y, z, p, u = self.limb(t, g.hands[i], g.hand_duty, g.hand_at[1], g.hand_lift, g.reach, ARM)
            if u < 0:
                lean, open_ = -16 + 62 * p**1.2, 0.0
            else:
                lean = float(PchipInterpolator((0, 0.16, 0.45, 0.72, 0.9, 1), (46, 84, 52, -8, -34, -16))(u))
                open_ = sin(pi * min(1, u * 1.25)) if u < 0.8 else 0
            grip = tuple(a + (b - a) * open_ * 0.75 for a, b in zip(GRIPS["knuckle"], GRIPS["fist"]))
            out = g.hand_at[0] + (0.07 * sin(pi * u) if u > 0 else 0)
            hand[tag] = Limb(V((s * out, y, z)), turn(lean, s * 12, 0), V((s * g.pole, 0.75, 0.1)), grip)
            y, z, p, u = self.limb(t, g.feet[i], g.foot_duty, g.foot_at[1], g.foot_lift, 0.12, LEG)
            if u < 0:
                lean = -6 + 12 * p + g.toe * p**3
                toe = -max(0, lean) * 0.82
            else:
                lean = float(PchipInterpolator((0, 0.2, 0.5, 0.82, 1), (g.toe + 6, g.toe + 34, 34, -20, -6))(u))
                toe = float(PchipInterpolator((0, 0.25, 0.6, 0.85, 1), (-g.toe * 0.8, 26, 14, -10, 0))(u))
            foot[tag] = Limb(V((s * g.foot_at[0], y, z)), turn(lean, s * 12, 0), V((s * 0.8, -1, 0.1)), (toe, 0, 0))
            # Under load the shoulder is driven up out of the back; in the air it reaches
            load = at(self.load[tag])
            mantle[tag] = (4 - 10 * load, -9 + 24 * load * g.dig, -5 + 7 * load)
        nod = at(self.nod)
        level = g.pitch - pitch
        drop = -g.give * at(self.sink)
        bends = []
        for i in range(9):
            d = g.drag[min(i, 4)] if g.drag else 0
            keep = (at(self.lag[i]) - at(self.pitch)) * (0.42, 0.34, 0.22, 0.12, 0.06, 0.05, 0.04, 0.03, 0.02)[i]
            bends.append((TAIL[i][0] + level * (0.34, 0.22, 0.10, 0, 0, 0, 0, 0, 0)[i] + keep + d, TAIL[i][1] * g.twist + (at(self.roam[i]) - roll) * 1.1))
        return Pose(
            root=V((g.root[0] + side, g.root[1], g.root[2] + at(self.z) + 0.6 * drop - 0.05 * at(self.haul) - 0.010 * ring_)),
            pelvis=turn(pitch, g.twist * at(self.roll) * -1.1, roll * 0.8),
            lumbar=(g.bend[0] + curl * 0.55 + 0.9 * ring_, g.twist * roll * 1.2, -roll * 0.3),
            thorax=(g.bend[1] + curl * 0.45 + 60 * -drop * 0.6 + 1.3 * ring_, g.twist * roll * 1.4, roll * 0.5),
            gaze=turn(g.brow + 5.0 * nod + 1.4 * ring_, -g.twist * roll * 0.5, -roll * 0.25),
            jaw=max(0.0, g.jaw - 5 * nod + 1.6 * ring_),
            mantle=mantle,
            hand=hand,
            foot=foot,
            tail=bends,
        )


TAIL = [(4, 1), (0, 1), (-6, 2), (-9, 2), (-6, 2), (2, 1), (8, 1), (10, 1), (8, 1)]

STALK = Gait(
    period=1.06, speed=2.2, hands=(0.0, 0.5), feet=(0.60, 0.10), hand_duty=0.58, foot_duty=0.60, hand_at=(0.48, -0.70), foot_at=(0.42, 0.20),
    hand_lift=0.30, foot_lift=0.13, reach=0.12, root=(0, 0.30, -0.14), pitch=18, bend=(12, 14), bob=1.8, rock=1.1, roll=3.4, peak=0.60, hump=0.6,
    twist=0.8, sway=3.4, give=0.09, brow=4, jaw=5, toe=34, dig=1.35, ring=1.0,
)  # fmt: skip
LOPE = Gait(
    period=0.62, speed=6.0, hands=(0.0, 0.5), feet=(0.56, 0.06), hand_duty=0.33, foot_duty=0.31, hand_at=(0.46, -0.80), foot_at=(0.42, 0.14),
    hand_lift=0.44, foot_lift=0.22, reach=0.22, root=(0, 0.30, -0.11), pitch=22, bend=(12, 13), bob=2.4, rock=1.3, roll=2.6, peak=0.58, hump=0.9,
    twist=0.8, sway=2.8, give=0.13, brow=4, jaw=7, toe=48, dig=1.35, ring=1.1,
)  # fmt: skip
GALLOP = Gait(
    period=0.68, speed=12.0, hands=(0.0, 0.085), feet=(0.475, 0.55), hand_duty=0.185, foot_duty=0.150, hand_at=(0.45, -0.84), foot_at=(0.46, 0.10),
    hand_lift=0.66, foot_lift=0.28, reach=0.34, root=(0, 0.30, -0.06), pitch=28, bend=(9, 11), bob=1.4, rock=0.95, roll=1.6, peak=0.60, hump=1.0,
    curl=((0.0, -8), (0.14, -1), (0.30, 13), (0.46, 24), (0.58, 14), (0.72, -8), (0.88, -12)), twist=0.25, sway=1.0, give=0.13, brow=5, jaw=11,
    toe=58, dig=1.25, ring=1.4,
)  # fmt: skip
