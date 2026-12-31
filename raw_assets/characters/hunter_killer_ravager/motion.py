"""HK Mk 50 body: the skeleton, its stances and the knuckle gallop.

Metres and degrees on the finished size. Every bone rests square to the world,
so a pitch is a lean forward (-Y) on any of them. Hands and feet are placed on
the ground and the limbs are solved on to them.
"""

from dataclasses import dataclass, field
from math import acos, atan2, cos, degrees, pi, radians, sin

import bpy
import numpy as np
from mathutils import Matrix, Quaternion
from mathutils import Vector as V
from scipy.interpolate import PchipInterpolator

FPS = 60
SIDES = ((1, ".L"), (-1, ".R"))
DIGITS = ("Index", "Middle", "Ring", "Little")
X = V((1, 0, 0))

# Bend at the knuckle, the middle joint and the tip, then the thumb's two
GRIPS = {
    "rest": (0, 0, 0, 0, 0),
    "open": (-24, -14, -6, -22, -14),
    "claw": (-16, 26, 22, -8, 10),
    "fist": (70, 74, 46, 34, 30),
    "knuckle": (-42, 82, 40, 16, 12),
    "neck": (26, 32, 18, 30, 26),
}


def turn(pitch=0.0, yaw=0.0, roll=0.0):
    """Lean forward, then turn left, then tip over to its left."""
    return (
        Quaternion((0, 0, 1), radians(yaw)) @ Quaternion((0, 1, 0), radians(roll)) @ Quaternion((1, 0, 0), radians(pitch))
    )


@dataclass
class Limb:
    """Where it touches, how the hand or foot is turned, which way it bends."""

    at: V
    turn: Quaternion = field(default_factory=Quaternion)
    pole: V = None
    grip: tuple = GRIPS["rest"]
    direct: bool = False  # `at` is the wrist or the ankle itself


@dataclass
class Pose:
    root: V = field(default_factory=lambda: V((0, 0, 0)))
    pelvis: Quaternion = field(default_factory=Quaternion)
    lumbar: tuple = (0, 0, 0)
    thorax: tuple = (0, 0, 0)
    gaze: Quaternion = field(default_factory=Quaternion)
    jaw: float = 0.0
    mantle: dict = field(default_factory=lambda: {".L": (0, 0, 0), ".R": (0, 0, 0)})
    hand: dict = field(default_factory=dict)
    foot: dict = field(default_factory=dict)
    tail: list = field(default_factory=lambda: [(0, 0)] * 9)
    pinch: float = 0.0


def frame(u, n):
    u = u.normalized()
    n = (n - u * n.dot(u)).normalized()
    return Matrix((u, n, u.cross(n))).transposed()


def chain(a, c, l1, l2, pole):
    """The middle joint, and the end pulled in to what the limb can reach."""
    d = c - a
    far = min(d.length, (l1 + l2) * 0.996)
    d.normalize()
    k = min(1, max(-1, (l1 * l1 + far * far - l2 * l2) / (2 * l1 * far)))
    side = (pole - d * pole.dot(d)).normalized()
    return a + d * l1 * k + side * l1 * (1 - k * k) ** 0.5, a + d * far


class Rest:
    def __init__(self, joints):
        self.at = {k: v[0].copy() for k, v in joints.items()}
        self.parent = {k: v[1] for k, v in joints.items()}
        # What the hand stands on in a knuckle walk, from the wrist
        self.knuckle = {t: 0.265 for _, t in SIDES}
        self.ball = {t: self.at["Toe" + t] - self.at["Spring" + t] + V((0, 0, -0.029)) for _, t in SIDES}


def solve(rest, p, whole=False):
    """Global turn and place of every bone, then each against its parent."""
    G, P = {}, {}

    def put(name, q, at=None):
        up = rest.parent[name]
        G[name] = q
        P[name] = at if at is not None else P[up] + G[up] @ (rest.at[name] - rest.at[up])

    def bend(name, *angles):
        put(name, G[rest.parent[name]] @ turn(*angles))

    put("Pelvis", p.pelvis, rest.at["Pelvis"] + p.root)
    bend("Lumbar", *p.lumbar)
    bend("Thorax", *p.thorax)
    neck = G["Thorax"].slerp(p.gaze, 0.5)
    put("Cervical", neck)
    put("Scanner", p.gaze)
    bend("Jaw", p.jaw)
    for i, (pitch, yaw) in enumerate(p.tail):
        bend(f"Tail{i + 1}", pitch, yaw)
    for i in range(3):
        name = f"TailGrip{i + 1}"
        out = rest.at[name] - rest.at["Tail9"]
        put(name, G["Tail9"] @ turn(p.pinch if i == 0 else -p.pinch * 0.5 + 0 * out.x))
    for side, tag in SIDES:
        # Arm
        mantle = p.mantle[tag]
        bend("Mantle" + tag, mantle[0], side * mantle[1], side * mantle[2])
        b, f, c = (n + tag for n in ("Biceps", "Forearm", "Claw"))
        put(b, G["Mantle" + tag])
        u0, f0 = rest.at[f] - rest.at[b], rest.at[c] - rest.at[f]
        n0 = u0.cross(f0).normalized()
        want = p.hand.get(tag)
        if want is None:
            for n in (f, c):
                put(n, G[rest.parent[n]])
            grip = GRIPS["rest"]
        else:
            wrist = want.at if want.direct else want.at + want.turn @ V((0, 0, rest.knuckle[tag]))
            pole = want.pole or V((side * 0.55, 0.9, -0.1))
            e, w = chain(P[b], wrist, u0.length, f0.length, pole)
            n = (e - P[b]).cross(w - e).normalized()
            G[b] = (frame(e - P[b], n) @ frame(u0, n0).transposed()).to_quaternion()
            G[f] = (frame(w - e, n) @ frame(f0, n0).transposed()).to_quaternion()
            P[f], P[c] = e, w
            # The forearm rolls half the way the hand does
            q = G[f].inverted() @ want.turn
            axis = f0.normalized()
            twist = 2 * atan2(V((q.x, q.y, q.z)).dot(axis), q.w)
            twist = (twist + pi) % (2 * pi) - pi
            G[f] = G[f] @ Quaternion(axis, twist * 0.5)
            G[c] = want.turn
            grip = want.grip
        for k, digit in enumerate(DIGITS):
            for j in range(3):
                bend(f"{digit}{j + 1}{tag}", grip[j] * (1 + 0.05 * (k - 1) if grip[j] > 0 else 1))
        put("Thumb1" + tag, G[c] @ Quaternion(V((0.55, 0, side * -0.83)), radians(grip[3])))
        put("Thumb2" + tag, G["Thumb1" + tag] @ Quaternion(V((0.55, 0, side * -0.83)), radians(grip[4])))
        # Leg
        t, s, a = (n + tag for n in ("Thigh", "Shin", "Spring"))
        put(t, G["Pelvis"])
        u0, f0 = rest.at[s] - rest.at[t], rest.at[a] - rest.at[s]
        n0 = u0.cross(f0).normalized()
        want = p.foot.get(tag)
        if want is None:
            for n in (s, a):
                put(n, G[rest.parent[n]])
        else:
            ankle = want.at if want.direct else want.at - want.turn @ rest.ball[tag]
            e, w = chain(P[t], ankle, u0.length, f0.length, want.pole or V((side * 0.45, -1, 0.1)))
            n = (e - P[t]).cross(w - e).normalized()
            G[t] = (frame(e - P[t], n) @ frame(u0, n0).transposed()).to_quaternion()
            G[s] = (frame(w - e, n) @ frame(f0, n0).transposed()).to_quaternion()
            P[s], P[a] = e, w
            G[a] = want.turn
        toe = want.grip[0] if want else 0
        bend("Toe" + tag, toe)
        bend("Hallux" + tag, toe * 0.8)
    if whole:
        return G, P
    out = {}
    for name, up in rest.parent.items():
        if up is None:
            out[name] = (P[name] - rest.at[name], G[name])
        else:
            loose = G[up].inverted() @ (P[name] - P[up]) - (rest.at[name] - rest.at[up])
            out[name] = (loose if loose.length > 1e-5 else V((0, 0, 0)), G[up].inverted() @ G[name])
    return out


# ------------------------------------------------------------------ stances


def both(a, b):
    return {".L": a, ".R": b}


def tail(*bends):
    """Nine bends spread from a few: (pitch, yaw) at even steps down it."""
    q = np.linspace(0, 1, len(bends))
    return [tuple(np.interp(i / 8, q, [b[k] for b in bends]) for k in (0, 1)) for i in range(9)]


def stance(sway=0.0):
    """On its knuckles, weight forward, looking at you."""
    return Pose(
        root=V((0.02, 0.36, -0.10)),
        pelvis=turn(30, 5, 0),
        lumbar=(14, -2, 2),
        thorax=(15, -4, 2),
        gaze=turn(2, 14, -5),
        jaw=9,
        mantle=both((8, 0, 4), (0, 0, 2)),
        hand=both(
            Limb(V((0.60, -0.72, 0)), turn(6, 14, 0), V((0.8, 0.8, 0)), GRIPS["knuckle"]),
            Limb(V((-0.50, -0.40, 0)), turn(2, -20, 0), V((-0.9, 0.7, 0)), GRIPS["knuckle"]),
        ),
        foot=both(
            Limb(V((0.36, 0.02, 0)), turn(0, 16, 0), V((0.75, -1, 0.1))),
            Limb(V((-0.40, 0.34, 0)), turn(16, -20, 0), V((-0.75, -1, 0.1)), (-16, 0, 0)),
        ),
        tail=tail((26, 5), (2, 10), (-10, 12), (2, 10), (14, 6)),
    )


def roar():
    """Up on its hind legs, arms wide, everything it has at you."""
    return Pose(
        root=V((0, 0.12, -0.20)),
        pelvis=turn(16, 0, 0),
        lumbar=(8, 2, 0),
        thorax=(6, 3, 2),
        gaze=turn(-4, 10, -7),
        jaw=30,
        mantle=both((4, 10, -16), (4, 10, -16)),
        hand=both(
            Limb(V((1.12, -0.52, 1.02)), turn(-30, 30, -26), V((0.9, 0.7, 0.5)), GRIPS["claw"], True),
            Limb(V((-1.08, -0.62, 1.30)), turn(-52, -30, 30), V((-0.9, 0.7, 0.3)), GRIPS["claw"], True),
        ),
        foot=both(
            Limb(V((0.46, -0.30, 0)), turn(0, 22, 0), V((0.8, -1, 0))),
            Limb(V((-0.46, 0.16, 0)), turn(6, -28, 0), V((-0.8, -1, 0)), (-6, 0, 0)),
        ),
        tail=tail((26, 10), (0, 18), (-4, 18), (8, 10), (18, 6)),
    )


def superman():
    """The flying right: the whole machine behind one fist."""
    return Pose(
        root=V((0, 0.55, 0.42)),
        pelvis=turn(62, -10, 0),
        lumbar=(6, 10, 0),
        thorax=(8, 20, -8),
        gaze=turn(8, 4, 4),
        jaw=22,
        mantle=both((-8, -16, 0), (-20, 26, 16)),
        hand=both(
            Limb(V((0.62, -0.10, 1.06)), turn(30, 20, -20), V((0.8, 0.8, 0.15)), GRIPS["fist"], True),
            Limb(V((-0.20, -2.02, 1.86)), turn(-88, 0, 0), V((-0.8, 0.2, -0.5)), GRIPS["fist"], True),
        ),
        foot=both(
            Limb(V((0.26, 1.42, 1.16)), turn(100, 6, 0), V((0.3, -0.4, -1)), (30, 0, 0), True),
            Limb(V((-0.30, 0.86, 0.72)), turn(76, -8, 0), V((-0.4, -0.7, -0.6)), (26, 0, 0), True),
        ),
        tail=tail((-30, -6), (-6, -10), (4, -8), (6, 8), (10, 10)),
    )


def coil():
    """Loading the great leap: everything folded, knuckles down."""
    return Pose(
        root=V((0, 0.30, -0.40)),
        pelvis=turn(44),
        lumbar=(20, 0, 0),
        thorax=(12, 0, 0),
        gaze=turn(-22, 0, 0),
        jaw=6,
        hand=both(
            Limb(V((0.52, -0.52, 0)), turn(10, 12, 0), V((1, 0.5, 0.1)), GRIPS["knuckle"]),
            Limb(V((-0.52, -0.52, 0)), turn(10, -12, 0), V((-1, 0.5, 0.1)), GRIPS["knuckle"]),
        ),
        foot=both(
            Limb(V((0.40, 0.10, 0)), turn(26, 18, 0), V((0.9, -1, 0.3)), (-26, 0, 0)),
            Limb(V((-0.40, 0.10, 0)), turn(26, -18, 0), V((-0.9, -1, 0.3)), (-26, 0, 0)),
        ),
        tail=tail((14, 4), (4, 8), (-6, 10), (6, 8), (16, 6)),
    )


def hold():
    """One man off the floor by the neck, the other fist cocked."""
    return Pose(
        root=V((0.02, 0.02, -0.12)),
        pelvis=turn(8, -14, 0),
        lumbar=(2, -8, 0),
        thorax=(0, -14, 3),
        gaze=turn(4, -8, -8),
        jaw=22,
        mantle=both((-10, -10, -6), (6, 24, -8)),
        hand=both(
            Limb(V((0.30, -1.02, 1.90)), turn(-84, 0, 0), V((0.8, 0.1, -0.6)), GRIPS["neck"], True),
            Limb(V((-0.92, 0.10, 1.68)), turn(-70, -14, 0), V((-0.8, 0.8, 0.1)), GRIPS["fist"], True),
        ),
        foot=both(
            Limb(V((0.42, -0.42, 0)), turn(0, 10, 0), V((0.6, -1, 0))),
            Limb(V((-0.42, 0.16, 0)), turn(8, -34, 0), V((-0.8, -1, 0)), (-8, 0, 0)),
        ),
        tail=tail((16, 8), (0, 16), (-6, 16), (6, 10), (18, 6)),
    )


# ------------------------------------------------------------------ the gallop

GALLOP = 0.46  # Seconds a stride
SPEED = 9.0  # Metres a second it covers


def ring(t, *keys):
    """A closed curve through (time, value)."""
    k = sorted(keys)
    ts = [a - 1 for a, _ in k] + [a for a, _ in k] + [a + 1 for a, _ in k]
    vs = [v for _, v in k] * 3
    return float(PchipInterpolator(ts, vs)(t % 1))


def step(t, start, duty, centre, lift, over):
    """Fore and aft and up for one limb. It never slides on the ground."""
    travel = SPEED * GALLOP * duty
    p = (t - start) % 1
    if p < duty:
        return centre + travel * (p / duty - 0.5), 0.0, p / duty, -1.0
    u = (p - duty) / (1 - duty)
    v = SPEED * GALLOP * (1 - duty)  # Leaves and lands at the speed of the ground
    a, b = centre + travel / 2, centre - travel / 2
    h = (2 * u**3 - 3 * u**2 + 1) * a + (u**3 - 2 * u**2 + u) * v * over + (3 * u**2 - 2 * u**3) * b + (u**3 - u**2) * v * over
    return h, lift * sin(pi * u) ** 1.3, 1.0, u


def gallop(t):
    """Hands, gather, feet, flight. The hind feet land outside the hands."""
    t %= 1
    hand, foot = {}, {}
    for side, tag in SIDES:
        y, z, p, u = step(t, 0.0 if side > 0 else 0.07, 0.24, -0.92, 0.34, 0.30)
        lean = -14 + 58 * p if u < 0 else ring(u * 0.999, (0, 44), (0.22, 82), (0.55, 40), (0.85, -30), (0.98, -14))
        grip = tuple(a + (b - a) * (0 if u < 0 else sin(pi * u) * 0.55) for a, b in zip(GRIPS["knuckle"], GRIPS["fist"]))
        hand[tag] = Limb(V((side * (0.43 + 0.05 * (u > 0) * sin(pi * max(u, 0))), y, z)), turn(lean, side * 14, 0), V((side * 0.9, 0.75, 0.1)), grip)
        y, z, p, u = step(t, 0.46 if side > 0 else 0.53, 0.235, 0.12, 0.22, 0.24)
        lean = (-4 + 10 * p + 52 * p**3) if u < 0 else ring(u * 0.999, (0, 58), (0.25, 92), (0.6, 30), (0.88, -18), (0.98, -4))
        toe = -max(0, lean) * 0.8 if u < 0 else ring(u * 0.999, (0, -46), (0.3, 24), (0.7, 10), (0.98, 0))
        foot[tag] = Limb(V((side * 0.47, y, z)), turn(lean, side * 12, 0), V((side * 0.8, -1, 0.1)), (toe, 0, 0))
    # The hips ride highest as the hands pass under, the chest as the feet do
    hips = ring(t, (0.02, 0.02), (0.20, 0.10), (0.40, 0.03), (0.60, -0.17), (0.78, -0.04), (0.90, 0.05))
    pitch = ring(t, (0.0, 44), (0.16, 56), (0.36, 50), (0.56, 26), (0.76, 24), (0.90, 34))
    curl = ring(t, (0.0, 6), (0.20, 16), (0.42, 38), (0.60, 24), (0.80, 0), (0.92, -2))
    shock = ring(t, (0.0, 0), (0.10, 1), (0.22, 0.3), (0.45, 0), (0.60, 0.8), (0.74, 0.1), (0.9, 0))
    roll = ring(t, (0.0, 3), (0.25, -3), (0.5, 3), (0.75, -3))
    whip = ring(t, (0.0, -11), (0.22, 5), (0.45, 9), (0.70, -8), (0.88, -15))
    level = 30 - pitch  # the tail stays where it is while the hips throw
    return Pose(
        root=V((0.012 * roll, 0.34 + 0.05 * shock, -0.02 + hips)),
        pelvis=turn(pitch, 0, roll * 0.7),
        lumbar=(curl * 0.55 + 6, roll, 0),
        thorax=(curl * 0.45 + 8, roll, -roll * 0.5),
        gaze=turn(4 + 7 * shock, 0, -roll * 0.4),
        jaw=8 + 9 * shock,
        mantle=both((-10 + 24 * shock, 0, 2), (-10 + 24 * shock, 0, 2)),
        hand=hand,
        foot=foot,
        tail=tail((2 + whip * 0.4 + level * 0.36, roll), (-3 + whip * 0.5 + level * 0.25, -roll), (-5 + whip * 0.5, -roll * 2), (-4 - whip * 0.4, roll), (-4 - whip * 0.5, roll * 2)),
    )


STANCES = {"stance": stance, "roar": roar, "superman": superman, "coil": coil, "hold": hold}
LOOPS = {"gallop": (gallop, GALLOP)}


def pose(name):
    """`stance`, or a moment in a loop: `gallop@0.25`."""
    name, _, at = name.partition("@")
    return LOOPS[name][0](float(at or 0)) if name in LOOPS else STANCES[name]()


# ------------------------------------------------------------------ on the model


def rig(objects, joints, name="Chassis"):
    data = bpy.data.armatures.new("HK-50")
    ob = bpy.data.objects.new(name, data)
    objects[0].users_collection[0].objects.link(ob)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.mode_set(mode="EDIT")
    for key, (at, up) in joints.items():
        b = data.edit_bones.new(key)
        b.head, b.tail = at, at + V((0, 0.08, 0))
        if up:
            b.parent = data.edit_bones[up]
    bpy.ops.object.mode_set(mode="OBJECT")
    for part in objects:
        part.parent = ob
        mod = part.modifiers.new("Chassis", "ARMATURE")
        mod.object = ob
    return ob


def apply(ob, solved, key=None):
    for name, (loc, q) in solved.items():
        bone = ob.pose.bones[name]
        last = bone.rotation_quaternion.copy()
        bone.location = loc
        bone.rotation_quaternion = q if q.dot(last) >= 0 else -q
        if key is not None:
            bone.keyframe_insert("rotation_quaternion", frame=key, group=name)
            if name == "Pelvis":
                bone.keyframe_insert("location", frame=key, group=name)


def record(ob, tracks):
    """A whole action at once: `tracks` holds every frame's solved bones."""
    action = ob.animation_data.action
    slot = action.slots.new("OBJECT", ob.name)
    ob.animation_data.action_slot = slot
    strip = action.layers.new("Base").strips.new(type="KEYFRAME")
    bag = strip.channelbag(slot, ensure=True)
    frames = np.arange(len(tracks), dtype="f")
    for name in tracks[0]:
        q = np.array([tuple(f[name][1]) for f in tracks], "f")
        for i in range(1, len(q)):
            if q[i] @ q[i - 1] < 0:
                q[i] = -q[i]
        rows = [(f'pose.bones["{name}"].rotation_quaternion', q)]
        if name == "Pelvis":
            rows.append((f'pose.bones["{name}"].location', np.array([tuple(f[name][0]) for f in tracks], "f")))
        for path, values in rows:
            for i in range(values.shape[1]):
                curve = bag.fcurves.new(path, index=i)
                curve.keyframe_points.add(len(frames))
                curve.keyframe_points.foreach_set("co", np.stack([frames, values[:, i]], 1).ravel())
                curve.keyframe_points.foreach_set("interpolation", [1] * len(frames))
                curve.update()


def install(objects, joints):
    """The rig with its clips, for the GLB: the gallop, and each stance as one key."""
    sc = bpy.context.scene
    sc.render.fps = FPS
    ob = rig(objects, joints)
    ob.animation_data_create()
    rest = Rest(joints)
    for name in [*STANCES, *LOOPS]:
        action = bpy.data.actions.new(name.capitalize())
        action.use_fake_user = True
        ob.animation_data.action = action
        for b in ob.pose.bones:
            b.location, b.rotation_quaternion = (0, 0, 0), (1, 0, 0, 0)
        frames = round(LOOPS[name][1] * FPS) if name in LOOPS else 1
        for i in range(frames + 1):
            apply(ob, solve(rest, pose(f"{name}@{i / frames}")), i)
    sc.frame_start = 0
    sc.frame_set(0)
    return ob


def strike(objects, joints, name):
    ob = rig(objects, joints)
    apply(ob, solve(Rest(joints), pose(name)))
    bpy.context.view_layer.update()
    return ob
