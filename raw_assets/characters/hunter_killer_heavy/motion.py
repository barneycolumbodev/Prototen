"""HK-12 body animation: the walk, the charge and two-handed hammer work.

Metres and radians on the unscaled chassis; install() enlarges it all by SCALE.
The haft leads: each clip places the hammer, then both arms are solved on to it.
"""

import importlib.util
from math import cos, pi, sin, sqrt
from pathlib import Path

import bpy
from mathutils import Matrix, Quaternion
from mathutils import Vector as V

_spec = importlib.util.spec_from_file_location(
    "baseline_motion", Path(__file__).resolve().parents[1] / "hunter_killer_baseline" / "motion.py"
)
_base = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(_base)
curve, smooth, rotation = _base.curve, _base.smooth, _base.rotation

FPS = 60
SCALE = 1.07
SIDES = ((1, ".L"), (-1, ".R"))
# Duration in frames, frames under load per foot, travel in m/s once enlarged.
GAITS = {"Walk": (84, 52, 0.95), "Sprint": (40, 12, 5.4)}
# Seconds to the blow, seconds after it. hk12_ground.tres keeps the same times.
SWINGS = {"Sweep": (0.72, 1.10), "Slam": (0.95, 1.20)}
# The same two with a pilot behind them, over a full step (hk12.tres: metres, and
# the shares of the wind-up it starts and ends at, and the boot lands at). The
# feet are where a full step leaves them: the game blends in as much of it as
# the chassis really went (HK12Ground.stride).
SWINGS |= {name + "Drive": times for name, times in list(SWINGS.items())}
STEP, STEP_FROM, STEP_TO, STEP_PLANT = 2.0, 0.32, 0.88, 0.90
COLLAPSE = 1.4
# Along the haft from the left hand to the right, and to the hammer head
GRIP, HEAD = 0.60, 1.22
ANKLE = 0.162
TOE = V((0, -0.140, -0.077))
HEEL = V((0, 0.17, -ANKLE))


class Pose:
    """One frame. Hammer: left grip point, haft direction, striking direction."""

    def __init__(self, root, pelvis, spine, legs, hammer, right=GRIP, head=0.0, look=0.0, shock=0.0):
        self.root, self.pelvis, self.spine = root, V(pelvis), V(spine)
        self.legs, self.hammer, self.right = legs, hammer, right
        self.head, self.look, self.shock = head, look, shock


def haft(at, along, face):
    """Orientation whose Z runs up the haft and whose -Y is the striking face."""
    z = V(along).normalized()
    y = -V(face)
    y = (y - z * y.dot(z)).normalized()
    return V(at), Matrix((y.cross(z), y, z)).transposed().to_quaternion()


def mix(a, b, t):
    return a[0].lerp(b[0], t), a[1].slerp(b[1] if a[1].dot(b[1]) >= 0 else -b[1], t)


def path(t, *keys):
    """Hermite-timed blend of hammer placements: (time, placement, easing)."""
    for (x, a, _), (y, b, ease) in zip(keys, keys[1:]):
        if t <= y:
            u = min(1, max(0, (t - x) / (y - x)))
            return mix(a, b, u**ease if ease > 0 else 1 - (1 - u) ** -ease if ease else smooth(u))
    return keys[-1][1]


def leg_cycle(name, phase, side):
    frames, planted, speed = GAITS[name]
    speed /= SCALE
    duty = planted / frames
    p = min(1, phase / duty)
    u = max(0, (phase - duty) / (1 - duty))
    reach = speed * planted / (2 * FPS)
    y = reach * (2 * p - 1)
    lift = sin(pi * u) ** 2
    if name == "Walk":
        # A 1.1 tonne machine rolls from the heel block over the toe plates
        pitch = curve(p, (0, -0.19), (0.16, 0), (0.62, 0), (1, 0.42))
        if u > 0:
            pitch = curve(u, (0, 0.42), (0.17, 0.60), (0.48, 0.18), (0.80, -0.22), (1, -0.19))
            y -= 2 * reach * smooth(u) - speed * (frames - planted) / FPS * u * (1 - u) * (1 - 2 * u)
        z = curve(u, (0, 0), (0.2, 0.085), (0.46, 0.17), (0.8, 0.085), (1, 0))
        return V((side * (0.262 + 0.04 * lift), y - 0.03, z)), pitch, side * 0.12
    pitch = curve(p, (0, -0.08), (0.2, 0), (0.42, 0), (1, 0.74))
    if u > 0:
        pitch = curve(u, (0, 0.74), (0.18, 1.12), (0.42, 0.78), (0.72, 0.05), (0.9, -0.14), (1, -0.08))
        y += curve(
            u, (0, 0), (0.14, 0.15), (0.3, 0.1), (0.62, -0.62), (0.84, -1.09), (0.95, -2 * reach - 0.03), (1, -2 * reach)
        )
    z = curve(u, (0, 0), (0.14, 0.17), (0.33, 0.34), (0.6, 0.27), (0.85, 0.15), (1, 0))
    return V((side * (0.2 + 0.05 * lift), y - 0.10, z)), pitch, side * 0.05


# Port arms: haft across the belly, head up and forward of the right shoulder
CARRY = haft((0.30, -0.47, 1.40), (-0.70, -0.16, 0.60), (-0.35, -0.90, -0.2))
# Tucked for the charge, head trailing behind the right hip
TRAIL = haft((0.20, -0.52, 1.44), (-0.86, 0.34, -0.20), (0.1, -0.2, -1))


def seat(place, root, spine):
    """A placement in chest space, about the lumbar joint."""
    pivot = V((0, 0, 1.362))
    q = rotation(spine)
    return pivot + root + q @ (place[0] - pivot), q @ place[1]


def stride(name, t):
    t %= 1
    legs = [leg_cycle(name, (t + 0.5 * i) % 1, side) for i, (side, _) in enumerate(SIDES)]
    step = (2 * t) % 1
    if name == "Walk":
        sway = cos(2 * pi * (t - 0.27))
        yaw = cos(2 * pi * (t - 0.05))
        # Falls on to each foot, then has to be hauled back up
        drop = curve(step, (0, 0.03), (0.10, 0.066), (0.21, 0.073), (0.55, 0.018), (0.82, 0.002), (1, 0.03))
        shock = curve(step, (0, 0.05), (0.10, 0.85), (0.17, 1), (0.31, -0.28), (0.44, 0.1), (0.62, 0), (1, 0.05))
        brake = curve(step, (0, 0), (0.13, 0.03), (0.3, 0.018), (0.7, -0.024), (1, 0))
        root = V((0.092 * sway, brake, -0.118 - drop))
        pelvis = (0.03 * shock, 0.045 * sway, -0.085 * yaw)
        spine = (0.10 + 0.045 * shock, 0.07 * sway, 0.10 * yaw)
        bob = V((0, 0.006 * shock, -0.022 * shock))
        place = seat((CARRY[0] + bob, CARRY[1]), root, spine)
        return Pose(root, pelvis, spine, legs, place, shock=shock)
    frames, contact, _ = GAITS[name]
    duty = 2 * contact / frames
    p = min(step / duty, 1)
    air = max(0, (step - duty) / (1 - duty))
    drop = curve(p, (0, 0), (0.3, 0.07), (0.5, 0.078), (0.82, 0.02), (1, 0))
    shock = curve(step, (0, 0.1), (0.14, 1), (0.24, 0.7), (0.42, -0.42), (0.62, 0.1), (1, 0.1))
    sway = cos(2 * pi * (t - 0.15))
    yaw = cos(2 * pi * t)
    root = V((0.05 * sway, 0, -0.205 - drop + 0.12 * air * (1 - air)))
    pelvis = (0.12 + 0.03 * shock, 0.045 * sway, -0.14 * yaw)
    # The left shoulder and its gun shield lead
    spine = (0.60 + 0.07 * shock, 0.06 * sway, -0.36 + 0.15 * yaw)
    place = seat((TRAIL[0] + V((0, 0, -0.02 * shock)), TRAIL[1]), root, spine)
    return Pose(root, pelvis, spine, legs, place, 0.52, shock=shock, look=0.30)


def brace(t):
    a, b = stride("Walk", 0), stride("Sprint", 0)
    load = curve(t, (0, 0), (0.2, 0.3), (0.46, 0.86), (0.6, 0.94), (0.8, 1), (0.88, 1), (1, 0))
    go = smooth((t - 0.86) / 0.14)
    shock = curve(t, (0, 0), (0.2, 0.5), (0.3, -0.2), (0.45, 0), (0.58, 0.6), (0.72, 0), (0.88, 0.3), (1, 0.1))
    root = a.root.lerp(b.root, go) + V((-0.03, 0.05, -0.20)) * load
    pelvis = a.pelvis.lerp(b.pelvis, go) + V((0.14, 0, -0.10)) * load
    spine = a.spine.lerp(b.spine, go) + V((0.52, 0, -0.34)) * load
    legs = []
    for i in range(2):
        u = smooth((t - (0.80 if i == 0 else 0.90)) / (0.20 if i == 0 else 0.10))
        p, q = a.legs[i], b.legs[i]
        at = p[0].lerp(q[0], u) + V((0, 0, 0.10 * sin(pi * u)))
        settle = smooth(t / 0.2)
        legs.append((at, p[1] * (1 - settle) + q[1] * u, p[2] * (1 - u) + q[2] * u))
    place = mix(seat(CARRY, root, spine), seat(TRAIL, root, spine), smooth(t / 0.5))
    return Pose(root, pelvis, spine, legs, place, GRIP + (0.52 - GRIP) * smooth(t), shock=shock, look=0.3 * smooth(t))


def travelled(u):
    """Unscaled metres the chassis has gone, `u` of the wind-up in."""
    return STEP / SCALE * smooth((u - STEP_FROM) / (STEP_TO - STEP_FROM))


def footwork(legs, u):
    """Both feet through a full step: the right leg drives, the left comes
    through and lands ahead of the blow, the right drags up after it. `u`: shares
    of the wind-up. A foot on the ground stays there while the chassis goes on."""
    (front, _, yaw_f), (rear, _, yaw_r) = legs
    gone = travelled(u)
    off, down = 0.345, STEP_PLANT
    v = min(1, max(0, (u - off) / (down - off)))
    at = front.copy()
    at.y += gone if u < off else travelled(off) * (1 - smooth(v)) + 0.10 * sin(pi * v) * (1 - v)
    at.z += 0.17 * sin(pi * v) ** 0.9 if 0 < v < 1 else 0
    at.x += 0.03 * sin(pi * v)
    pitch = curve(v, (0, 0), (0.16, 0.55), (0.45, 0.20), (0.80, -0.26), (0.95, -0.16), (1, 0))
    near = (at, pitch if 0 < v < 1 else 0, yaw_f)
    # The driving leg lets go once it's straight, and its toe scrapes along
    let_go, home, last = 0.53, 1.12, 0.26
    at = rear.copy()
    w = min(1, max(0, (u - let_go) / (home - let_go)))
    at.y += gone if u < let_go else travelled(let_go) * (1 - smooth(w)) + last * smooth(w)
    at.z += 0.085 * sin(pi * w) ** 0.8 if 0 < w < 1 else 0
    push = curve(u, (0, 0), (0.30, 0.0), (let_go, 0.95), (0.80, 1.0), (home, 0.42), (1.45, 0.42), (1.7, 0.1))
    # and steps back under it while the hammer is hauled home
    w = min(1, max(0, (u - 1.66) / 0.36))
    at.y -= last * smooth(w)
    at.z += 0.07 * sin(pi * w) if 0 < w < 1 else 0
    return near, (at, push * (1 - smooth((u - 1.66) / 0.2)), yaw_r)


def swing(name, t):
    """t in seconds from the start. Both feet stay where the walk left them,
    unless it's driven into (footwork)."""
    a = stride("Walk", 0)
    driven = name.endswith("Drive")
    hit, after = SWINGS[name]
    end = hit + after
    settle = smooth(t / 0.2) * (1 - smooth((t - end + 0.25) / 0.25))
    legs = [(p[0].copy(), p[1] * (1 - settle), p[2]) for p in a.legs]
    front, rear = legs
    home = seat(CARRY, a.root, a.spine)
    look = 0.0
    # Weight down and forward over the near knee as it goes
    u = t / hit
    lunge = curve(u, (0, 0), (0.30, -0.25), (0.62, 0.85), (1, 1), (1.45, 0.7), (1.9, 0)) if driven else 0
    if name.startswith("Sweep"):
        # Coil over the right leg, then the hips lead and the head follows
        coil = curve(t, (0, 0), (0.42, 0.92), (0.56, 1), (0.66, 0.35), (hit, -0.35), (hit + 0.22, -0.95), (hit + 0.42, -1), (end, 0))
        hips = curve(t, (0, 0), (0.38, 0.95), (0.52, 0.9), (0.64, -0.1), (hit, -0.65), (hit + 0.2, -1), (hit + 0.5, -0.9), (end, 0))
        deep = curve(t, (0, 0), (0.45, 0.8), (0.58, 1), (hit, 0.75), (hit + 0.3, 0.85), (end, 0))
        shock = curve(t, (0, 0), (hit - 0.02, 0), (hit + 0.06, 1), (hit + 0.17, -0.3), (hit + 0.32, 0), (end, 0))
        root = a.root + V((-0.075 * hips, 0.09 * hips - 0.05 * deep - 0.07 * lunge, -0.085 * deep - 0.055 * max(0, lunge)))
        pelvis = a.pelvis + V((0.05 * deep + 0.07 * lunge, 0.03 * hips, -0.36 * hips))
        spine = a.spine + V((0.17 * deep + 0.08 * lunge, 0.05 * coil, -0.80 * coil))
        rear = (rear[0], 0.46 * smooth((t - 0.52) / 0.2) * (1 - smooth((t - hit - 0.55) / 0.4)), rear[2] + 0.4 * max(0, -hips))
        q = lambda az, el: V((sin(az) * cos(el), -cos(az) * cos(el), sin(el)))
        blow = lambda az: V((cos(az), sin(az), 0))
        # azimuth 0 is dead ahead, negative to the robot's right
        back = haft((-0.20, -0.44, 1.52), q(-2.15, 0.34), blow(-2.15))
        whip = haft((-0.12, -0.60, 1.42), q(-1.05, 0.06), blow(-1.05))
        front_hit = haft((0.06, -0.52, 1.30), q(-0.05, -0.04), blow(-0.05))
        past = haft((0.30, -0.42, 1.34), q(1.25, 0.10), blow(1.25))
        wrap = haft((0.42, -0.24, 1.46), q(1.95, 0.30), blow(1.95))
        across = haft((0.24, -0.58, 1.40), q(0.10, 0.75), (-0.2, -0.75, -0.6))
        early, late = 0.62, 0.11
        if driven:
            # The face is 0.4 m ahead of the haft. It gets to dead ahead as the
            # clock says, not before it, and comes round faster.
            early, late = 0.60, 0.125
            whip = haft((-0.16, -0.60, 1.42), q(-1.42, 0.06), blow(-1.42))
            front_hit = haft((0.02, -0.56, 1.28), q(-0.30, -0.04), blow(-0.30))
            past = haft((0.28, -0.46, 1.32), q(1.16, 0.08), blow(1.16))
        place = path(
            t,
            (0, home, 0), (0.50, back, 0), (early, whip, 2.0), (hit, front_hit, 1), (hit + late, past, 1),
            (hit + 0.34, wrap, -2.2), (hit + 0.50, wrap, 0), (hit + 0.74, across, 0), (end, home, 0),
        )
        right = curve(t, (0, GRIP), (0.45, 0.50), (0.62, 0.42), (hit, 0.32), (hit + 0.2, 0.25), (hit + 0.52, 0.24), (hit + 0.78, 0.44), (end, GRIP))
        look = 0.05 * deep
        turn = -spine.z
    else:
        rise = curve(t, (0, 0), (0.30, -0.45), (0.62, 0.9), (0.76, 1), (hit, 0), (end, 0))
        fall = curve(t, (0, 0), (0.78, 0), (hit, 0.92), (hit + 0.10, 1), (hit + 0.42, 0.98), (hit + 0.95, 0.15), (end, 0))
        shock = curve(t, (0, 0), (hit - 0.01, 0), (hit + 0.05, 1), (hit + 0.16, -0.35), (hit + 0.3, 0.12), (hit + 0.45, 0), (end, 0))
        root = a.root + V((0, 0.07 * rise - 0.13 * fall - 0.10 * lunge, 0.045 * rise - 0.24 * fall - 0.02 * max(0, lunge)))
        pelvis = a.pelvis + V((-0.07 * rise + 0.24 * fall, 0, -0.12 * rise + 0.10 * fall))
        spine = a.spine + V((-0.20 * rise + 0.72 * fall, 0, -0.42 * rise + 0.12 * fall))
        rear = (rear[0], 0.35 * max(0, rise) + 0.62 * fall, rear[2])
        high = haft((0.0, -0.54, 1.96), (-0.50, 0.36, 0.86), (0.25, -0.75, 0.6))
        peak = haft((-0.05, -0.56, 2.05), (-0.42, 0.60, 0.70), (0.2, -0.6, 0.8))
        over = haft((-0.02, -0.76, 1.72), (-0.18, -0.60, 0.78), (0.05, -0.8, -0.6))
        # HEAD along this line lands on the floor 1.9 m ahead
        slam = haft((0.02, -0.76, 0.80), (-0.03, -0.935, -0.35), (0, 0.35, -0.935))
        if driven:
            # and 2.10 m ahead once enlarged, which is where the game puts it
            slam = haft((0.02, -0.955, 0.80), (-0.03, -0.935, -0.35), (0, 0.35, -0.935))
            over = haft((-0.02, -0.90, 1.72), (-0.18, -0.60, 0.78), (0.05, -0.8, -0.6))
        lifted = haft((0.16, -0.62, 1.12), (-0.45, -0.75, 0.30), (-0.2, -0.6, -0.8))
        place = path(
            t,
            (0, home, 0), (0.58, high, 0), (0.76, peak, 0), (0.87, over, 1.9), (hit, slam, 1),
            (hit + 0.42, slam, 0), (hit + 0.85, lifted, 0), (end, home, 0),
        )
        kick = 0.03 * max(0, -shock)
        place = (place[0] + V((0, 0, kick)), place[1])
        right = curve(t, (0, GRIP), (0.55, 0.62), (0.76, 0.60), (hit, 0.30), (hit + 0.42, 0.30), (end, GRIP))
        look = 0.35 * fall
        turn = -spine.z
    if driven:
        front, rear = footwork(a.legs, u)
    return Pose(root, pelvis, spine, [front, rear], place, right, head=turn, look=look, shock=shock)


def collapse(t):
    """Down on the right knee, the hammer set head-down in front of it."""
    a = stride("Walk", 0)
    down = curve(t, (0, 0), (0.34, 0.45), (0.62, 1.03), (0.72, 0.98), (0.84, 1), (COLLAPSE, 1))
    slump = curve(t, (0, 0), (0.5, 0.25), (0.95, 1.05), (1.12, 0.97), (COLLAPSE, 1))
    shock = curve(t, (0, 0), (0.56, 0), (0.63, 1), (0.75, -0.2), (0.9, 0), (COLLAPSE, 0))
    root = a.root + V((0.0, 0.10, -0.40)) * down
    pelvis = a.pelvis + V((0.05, 0, 0)) * down
    spine = a.spine + V((0.46, -0.05, 0.08)) * slump
    front, rear = a.legs
    front = (front[0].lerp(V((0.27, -0.42, 0)), down), front[1] * (1 - down), 0.16)
    # Knee to the floor, the foot folded back on its toe plates
    rear = (rear[0].lerp(V((-0.24, 0.60, 0.0)), down), rear[1] + (1.05 - rear[1]) * down, rear[2])
    plant = haft((0.02, -0.66, 1.40), (-0.04, -0.14, -1), (0, -1, 0.1))
    low = haft((0.02, -0.66, 1.28), (-0.12, -0.75, -0.62), (0, -0.6, 0.8))
    home = seat(CARRY, a.root, a.spine)
    place = path(t, (0, home, 0), (0.40, low, 0), (0.62, plant, 0), (COLLAPSE, plant, 0))
    right = curve(t, (0, GRIP), (0.3, 0.30), (0.5, 0.24), (COLLAPSE, 0.22))
    return Pose(root, pelvis, spine, [front, rear], place, right, look=0.55 * slump, shock=shock)


def pose(name, seconds):
    if name in GAITS:
        return stride(name, seconds * FPS / GAITS[name][0])
    if name in SWINGS:
        return swing(name, seconds)
    return brace(seconds) if name == "Brace" else collapse(seconds)


def frames_of(name):
    if name in GAITS:
        return GAITS[name][0]
    if name in SWINGS:
        return round(sum(SWINGS[name]) * FPS)
    return FPS if name == "Brace" else round(COLLAPSE * FPS)


def basis(x, normal):
    """Rotation matrix with X along a limb and Z on its hinge."""
    x = x.normalized()
    z = (normal - x * normal.dot(x)).normalized()
    return Matrix((x, z.cross(x), z)).transposed()


def chain(a, c, l1, l2, pole, note=None):
    """Two-link solve. Returns the joint, clamping a target out of reach."""
    axis = c - a
    d = axis.length
    if note and d > l1 + l2 - 0.002:
        print("REACH", note, round(d - l1 - l2, 3))
    d = min(max(d, abs(l1 - l2) + 0.02), l1 + l2 - 0.002)
    axis.normalize()
    pole = (pole - axis * pole.dot(axis)).normalized()
    along = (d * d + l1 * l1 - l2 * l2) / (2 * d)
    return a + axis * along + pole * sqrt(max(0, l1 * l1 - along * along)), a + axis * d


class Rest:
    def __init__(self, joints, frames, grip):
        self.at = {k: v[0].copy() for k, v in joints.items()}
        self.limbs = {}
        self.hands = {}
        for side, tag in SIDES:
            for a, b, c in [("Thigh", "Shin", "Spring"), ("Biceps", "Forearm", "Claw")]:
                p, q, r = (self.at[k + tag] for k in (a, b, c))
                n = (q - p).cross(r - q).normalized()
                self.limbs[a + tag] = (q - p).length, (r - q).length, basis(q - p, n), basis(r - q, n)
            f = frames["Claw" + tag]
            y = (f.to_3x3() @ V((0, 1, 0))).normalized()
            z = (f.to_3x3() @ V((0, 0, 1))).normalized()
            self.hands[tag] = Matrix((y.cross(z), y, z)).transposed(), (f @ grip) * 0.001 - self.at["Claw" + tag]
            foot = frames["Spring" + tag].to_3x3() @ V((0, -1, 0))
            self.hands["yaw" + tag] = foot.angle_signed(V((0, -1, 0)), 0) if foot.length == 0 else _yaw(foot)


def _yaw(v):
    from math import atan2

    return atan2(v.x, -v.y)


def solve(rest, p, worst, note):
    """Bone name -> (location offset, quaternion) in parent space."""
    at = rest.at
    out = {}
    hips, chest = rotation(p.pelvis), rotation(p.spine)
    out["Pelvis"] = p.root, hips
    out["Lumbar"] = V(), hips.inverted() @ chest
    sag = V((0, 0.010 * p.shock, -0.026 * p.shock))
    lag = rotation((0.03 * p.shock, 0, 0))
    out["Thorax"] = sag, lag
    lumbar = at["Pelvis"] + p.root + hips @ (at["Lumbar"] - at["Pelvis"])
    thorax = lumbar + chest @ (at["Thorax"] - at["Lumbar"] + sag)
    trunk = chest @ lag
    # The optic stays on the target while the trunk works under it
    neck = rotation((0.25 * p.spine.x + p.look * 0.6, 0, 0.2 * p.spine.z))
    gaze = rotation((0.10 * p.spine.x + p.look, 0, 0.0))
    out["Cervical"] = V(), trunk.inverted() @ neck
    out["Scanner"] = V(), neck.inverted() @ gaze

    origin, turn = p.hammer
    out["Hammer"] = trunk.inverted() @ (origin - thorax) - (at["Hammer"] - at["Thorax"]), trunk.inverted() @ turn
    along = turn @ V((0, 0, 1))
    for i, (side, tag) in enumerate(SIDES):
        # Legs: ground contact, roll about heel or toe, then the two-link solve
        ground, pitch, yaw = p.legs[i]
        foot = Quaternion((0, 0, 1), yaw - rest.hands["yaw" + tag])
        level = Quaternion((0, 0, 1), yaw)
        ankle = ground + V((0, 0, ANKLE))
        pivot = TOE if pitch > 0 else HEEL
        roll = Quaternion(level @ V((1, 0, 0)), pitch)
        ankle = ankle + level @ pivot - roll @ (level @ pivot)
        hip = at["Pelvis"] + p.root + hips @ (at["Thigh" + tag] - at["Pelvis"])
        l1, l2, b1, b2 = rest.limbs["Thigh" + tag]
        knee, ankle = chain(hip, ankle, l1, l2, V((side * 0.20, -1, 0)), note and note + " leg" + tag)
        n = (knee - hip).cross(ankle - knee)
        upper = (basis(knee - hip, n) @ b1.transposed()).to_quaternion()
        lower = (basis(ankle - knee, n) @ b2.transposed()).to_quaternion()
        planted = roll @ foot
        out["Thigh" + tag] = V(), hips.inverted() @ upper
        out["Shin" + tag] = V(), upper.inverted() @ lower
        out["Spring" + tag] = V(), lower.inverted() @ planted
        flat = foot if pitch > 0 and ground.z < 0.01 else roll @ foot
        # Off the ground the toe plates spring back level
        ease = min(1, ground.z / 0.12) if pitch > 0 else 1
        toe = Quaternion(level @ V((1, 0, 0)), pitch * ease) @ foot
        out["Toe" + tag] = V(), planted.inverted() @ (toe if pitch > 0 else flat)
        bend = max(0, (knee - hip).angle(ankle - knee) - 0.5)
        out["Patella" + tag] = V((0, -0.006 * bend, -0.02 * bend)), rotation((-0.10 * bend, 0, 0))

        # Arms: seat the palm on the haft, wrist towards the elbow
        shoulder = thorax + trunk @ (at["Biceps" + tag] - at["Thorax"])
        grip = origin + along * (0 if side > 0 else p.right)
        l1, l2, b1, b2 = rest.limbs["Biceps" + tag]
        r0, offset = rest.hands[tag]
        y = -along
        pole = trunk @ V((side * 0.85, 0.35, -0.65))
        elbow = shoulder.lerp(grip, 0.5) + pole * 0.3
        for _ in range(6):
            z = elbow - grip
            z = (z - y * z.dot(y)).normalized()
            hand = Matrix((y.cross(z), y, z)).transposed() @ r0.transposed()
            wrist = grip - hand @ offset
            elbow, held = chain(shoulder, wrist, l1, l2, pole)
        miss = (held - wrist).length
        n = (elbow - shoulder).cross(held - elbow)
        upper = (basis(elbow - shoulder, n) @ b1.transposed()).to_quaternion()
        lower = (basis(held - elbow, n) @ b2.transposed()).to_quaternion()
        palm = hand.to_quaternion()
        flexed = (elbow - held).angle(hand @ r0 @ V((0, 0, 1)))
        for key, v in [("miss" + tag, miss), ("wrist" + tag, flexed)]:
            if v > worst.get(key, (0,))[0]:
                worst[key] = round(v, 3), note
        relative = trunk.inverted() @ upper
        out["Biceps" + tag] = V(), relative
        out["Forearm" + tag] = V(), upper.inverted() @ lower
        out["Claw" + tag] = V(), lower.inverted() @ palm
        out["Mantle" + tag] = V((0, 0, -0.012 * p.shock)), Quaternion().slerp(relative, 0.34)
    return out


def install(objects, joints, frames, grip, names=None, rig_name="Chassis"):
    sc = bpy.context.scene
    sc.render.fps = FPS
    joints = {k: (v[0].copy(), v[1]) for k, v in joints.items()}
    joints["Hammer"] = joints["Thorax"][0].copy(), "Thorax"
    rest = Rest(joints, frames, grip)
    data = bpy.data.armatures.new("HK-12")
    rig = bpy.data.objects.new(rig_name, data)
    objects[0].users_collection[0].objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    for name, (pos, parent) in joints.items():
        b = data.edit_bones.new(name)
        b.head, b.tail = pos * SCALE, pos * SCALE + V((0, 0.094, 0))
        if parent:
            b.parent = data.edit_bones[parent]
    bpy.ops.object.mode_set(mode="OBJECT")
    for obj in objects:
        if obj.parent:
            name = obj.parent.name
            obj.data.transform(obj.matrix_world)
            obj.parent = None
            obj.matrix_world = Matrix.Identity(4)
            obj.vertex_groups.new(name=name).add(list(range(len(obj.data.vertices))), 1, "REPLACE")
        obj.data.transform(Matrix.Scale(SCALE, 4))
        obj.parent = rig
        obj.modifiers.new("Chassis", "ARMATURE").object = rig
    for key in joints:
        pivot = bpy.data.objects.get(key)
        if pivot and pivot.type == "EMPTY":
            bpy.data.objects.remove(pivot, do_unlink=True)
    rig.animation_data_create()
    worst = {}
    for name in names or ("Collapse", "SlamDrive", "SweepDrive", "Slam", "Sweep", "Brace", "Sprint", "Walk"):
        action = bpy.data.actions.new(name)
        action.use_fake_user = True
        rig.animation_data.action = action
        for frame in range(frames_of(name) + 1):
            note = "%s %.2f" % (name, frame / FPS)
            for key, (loc, turn) in solve(rest, pose(name, frame / FPS), worst, note).items():
                bone = rig.pose.bones[key]
                last = bone.rotation_quaternion.copy()
                bone.location = loc * SCALE
                bone.rotation_quaternion = turn if turn.dot(last) >= 0 else -turn
                for prop in ("location", "rotation_quaternion"):
                    bone.keyframe_insert(prop, frame=frame, group=key)
        sc.frame_end = frames_of(name)
    for key in sorted(worst):
        print("worst", key, *worst[key])
    sc.frame_start = 0
    sc.frame_set(0)
    return rig
