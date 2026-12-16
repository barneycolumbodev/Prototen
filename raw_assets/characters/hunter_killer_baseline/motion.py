"""HK-09 contact-driven rigid body animation. Units are metres and radians."""

from itertools import pairwise
from math import cos, pi, sin, sqrt
from typing import NamedTuple

import bpy
from mathutils import Matrix
from mathutils import Vector as V

FPS = 60
# Duration in frames, frames under load per foot, travel in m/s.
GAITS = {"Walk": (80, 49, 0.78), "Sprint": (38, 7, 10), "WallRun": (34, 6, 12)}
SIDES = ((1, ".L"), (-1, ".R"))


class Leg(NamedTuple):
    ankle: V
    flex: float
    pitch: float
    arm: float
    elbow: float
    drive: float
    shear: float


class Pose(NamedTuple):
    root: V
    pelvis: V
    spine: V
    shock: float
    legs: list


def smooth(t):
    t = min(1, max(0, t))
    return t * t * (3 - 2 * t)


def curve(t, *keys):
    """Monotone Hermite between stops. Preserve velocity across intermediate keys."""

    def slope(i):
        if i == 0 or i == len(keys) - 1:
            return 0
        a, b, c = keys[i - 1 : i + 2]
        left = (b[1] - a[1]) / (b[0] - a[0])
        right = (c[1] - b[1]) / (c[0] - b[0])
        return 2 * left * right / (left + right) if left * right > 0 else 0

    for i, ((x, a), (y, b)) in enumerate(pairwise(keys)):
        if t <= y:
            u = (t - x) / (y - x)
            velocity = slope(i) * (1 - u) - slope(i + 1) * u
            return a + (b - a) * smooth(u) + velocity * (y - x) * u * (1 - u)
    return keys[-1][1]


def solve(hip, ankle, upper, lower):
    axis = ankle - hip
    d = axis.length
    assert abs(upper - lower) < d < upper + lower, (hip, ankle, d, upper + lower)
    axis.normalize()
    pole = V((0, -1, 0))
    pole = (pole - axis * pole.dot(axis)).normalized()
    along = (d * d + upper * upper - lower * lower) / (2 * d)
    return hip + axis * along + pole * sqrt(upper * upper - along * along)


def leg_cycle(name, phase, side):
    frames, planted, speed = GAITS[name]
    duty = planted / frames
    # Stance is linear relative to the actor, even as the socket sweeps
    # through the contact. The toe joint cancels socket shear in world space.
    p = min(1, phase / duty)
    u = max(0, (phase - duty) / (1 - duty))
    reach = speed * planted / (2 * FPS)
    y = reach * (2 * p - 1)
    lift = sin(pi * u) ** 2
    if name == "Walk":
        load = curve(
            p,
            (0, 0),
            (0.065, 0.78),
            (0.15, 1),
            (0.27, 0.71),
            (0.59, 0.84),
            (0.79, 0.98),
            (0.90, 0.73),
            (1, 0),
        )
        flex = 0.058 * load
        shear = -0.024 * load
        y -= 2 * reach * smooth(u) - speed * (frames - planted) / FPS * u * (1 - u) * (1 - 2 * u)
        z = (
            0.42
            - flex
            + curve(u, (0, 0), (0.19, 0.103), (0.47, 0.184), (0.77, 0.123), (0.94, 0.067), (1, 0))
        )
        pitch = curve(u, (0, 0), (0.24, 0.43), (0.5, 0.22), (0.77, -0.17), (0.93, -0.085), (1, 0))
        arm = curve(
            phase,
            (0, 0.21),
            (0.085, 0.27),
            (0.34, -0.12),
            (0.52, -0.25),
            (0.61, -0.29),
            (0.86, 0.14),
            (1, 0.21),
        )
        elbow = 0.26 - 0.33 * arm + 0.085 * load
        return Leg(V((side * (0.223 + 0.036 * lift), y + shear, z)), flex, pitch, arm, elbow, load, shear)

    # Drive onto the spring quickly, hold at the stops, then snap free.
    load = curve(p, (0, 0), (0.13, 0.35), (0.38, 0.96), (0.56, 1), (0.76, 0.77), (0.93, 0.16), (1, 0))
    shear = load * (0.032 - 0.106 * p)
    flex = load * (0.103 if name == "WallRun" else 0.115)
    # Fold the stilt up behind the hip, pull the knee through, extend and
    # actively rake the blade back before the next plant.
    y += curve(
        u,
        (0, 0),
        (0.064, 0.174),
        (0.148, 0.24),
        (0.318, 0.096),
        (0.48, -0.21),
        (0.67, -0.898),
        (0.807, -1.254),
        (0.892, -1.37),
        (0.97, -1.255),
        (1, -2 * reach),
    )
    z = (
        0.42
        - flex
        + curve(
            u,
            (0, 0),
            (0.057, 0.238),
            (0.17, 0.53),
            (0.31, 0.538),
            (0.49, 0.285),
            (0.62, 0.245),
            (0.79, 0.308),
            (0.91, 0.209),
            (0.97, 0.083),
            (1, 0),
        )
    )
    pitch = curve(
        u,
        (0, 0),
        (0.12, 0.76),
        (0.235, 1.11),
        (0.40, 0.86),
        (0.58, 0.49),
        (0.75, -0.05),
        (0.88, -0.22),
        (0.96, -0.135),
        (1, 0),
    )
    # Brake the shoulder before reversing the forearm. Arms oppose the legs.
    arm = curve(
        phase,
        (0, 0.78),
        (0.049, 0.83),
        (0.135, 0.42),
        (0.29, -0.36),
        (0.455, -0.51),
        (0.53, -0.48),
        (0.61, -0.29),
        (0.78, 0.49),
        (0.94, 0.74),
        (1, 0.78),
    )
    elbow = curve(
        phase, (0, 0.39), (0.125, 0.54), (0.32, 1.28), (0.48, 1.49), (0.63, 1.11), (0.84, 0.31), (1, 0.39)
    )
    return Leg(V((side * (0.168 + 0.058 * lift), y + shear, z)), flex, pitch, arm, elbow, load, shear)


def stride(name, t):
    t %= 1
    legs = [leg_cycle(name, (t + 0.5 * i) % 1, side) for i, (side, _) in enumerate(SIDES)]
    step = (2 * t) % 1
    if name == "Walk":
        sway = cos(2 * pi * (t - 0.265))
        yaw = cos(2 * pi * (t - 0.055))
        drop = curve(
            step,
            (0, 0),
            (0.058, 0.042),
            (0.155, 0.092),
            (0.29, 0.072),
            (0.57, 0.014),
            (0.80, -0.015),
            (0.93, -0.011),
            (1, 0),
        )
        brake = curve(step, (0, 0), (0.11, 0.036), (0.28, 0.027), (0.67, -0.023), (0.91, -0.021), (1, 0))
        shock = curve(
            step, (0, 0), (0.09, 0.63), (0.16, 1), (0.275, -0.32), (0.38, 0.13), (0.56, 0), (1, 0)
        )
        root = V((0.102 * sway, brake, -0.092 - drop))
        pelvis = V((0.025 * shock, 0.052 * sway, -0.089 * yaw))
        spine = V((0.081 + 0.066 * shock, 0.095 * sway, 0.126 * yaw))
    else:
        wall = name == "WallRun"
        frames, contact, _ = GAITS[name]
        duty = 2 * contact / frames
        p = min(step / duty, 1)
        air = max(0, (step - duty) / (1 - duty))
        # Drop into the stop, rebound, then coast through a ballistic arc.
        drop = curve(
            p, (0, 0), (0.15, 0.047), (0.43, 0.139), (0.58, 0.148), (0.76, 0.119), (0.91, 0.036), (1, 0)
        )
        rise = (0.065 if wall else 0.087) * 4 * air * (1 - air)
        brake = curve(
            step,
            (0, 0),
            (0.088, 0.041),
            (0.18, 0.046),
            (0.33, 0.008),
            (0.48, -0.037),
            (0.77, -0.027),
            (1, 0),
        )
        shock = curve(
            step,
            (0, 0),
            (0.085, 0.24),
            (0.19, 1),
            (0.26, 0.84),
            (0.40, -0.54),
            (0.51, -0.12),
            (0.61, 0.12),
            (0.75, 0),
            (1, 0),
        )
        sway = cos(2 * pi * (t - 0.146))
        yaw = cos(2 * pi * (t + 0.022))
        root = V((0.051 * sway, brake, -0.214 - drop + rise))
        pelvis = V((0.036 * shock, 0.055 * sway, -0.142 * yaw))
        spine = V(
            ((0.55 if wall else 0.445) + 0.105 * shock, 0.102 * sway, 0.224 * cos(2 * pi * (t - 0.047)))
        )
    return Pose(root, pelvis, spine, shock, legs)


def pose(name, t):
    if name in GAITS:
        return stride(name, t)
    start = stride("Walk", 0)
    target = stride("Sprint", 0)
    # First lock the legs, then drive down against both springs. Release
    # the lead knee before the trailing foot lets go.
    load = curve(
        t,
        (0, 0),
        (0.18, 0.31),
        (0.23, 0.27),
        (0.47, 0.83),
        (0.55, 0.91),
        (0.655, 0.86),
        (0.805, 1),
        (0.87, 1),
        (1, 0),
    )
    release = smooth((t - 0.855) / 0.145)
    recoil = curve(
        t,
        (0, 0),
        (0.19, 0.6),
        (0.27, -0.3),
        (0.4, 0),
        (0.56, 0.55),
        (0.69, 0),
        (0.84, 0.42),
        (0.94, -0.62),
        (1, 0),
    )
    root = start.root.lerp(target.root, release) + V((-0.033, 0.013, -0.256)) * load
    spine = start.spine.lerp(target.spine, release) + V((0.594, -0.06, -0.15)) * load
    legs = []
    for i, (a, b) in enumerate(zip(start.legs, target.legs)):
        u = smooth((t - (0.79 if i == 0 else 0.885)) / (0.21 if i == 0 else 0.115))
        flex = a.flex * (1 - u) + (0.11 - a.flex) * load * (1 - u)
        shear = a.shear * (1 - u)
        ankle = a.ankle.lerp(b.ankle, u)
        ankle.z += (0.14 if i == 0 else 0.075) * sin(pi * u) - flex + a.flex * (1 - u)
        legs.append(
            Leg(
                ankle,
                flex,
                b.pitch * u,
                a.arm * (1 - u) + b.arm * u + 0.73 * load,
                a.elbow * (1 - u) + b.elbow * u + 0.14 * load,
                flex / 0.11,
                shear,
            )
        )
    return Pose(root, start.pelvis.lerp(target.pelvis, release), spine, recoil, legs)


def bind(objects, rig):
    for obj in objects:
        if obj.parent:  # Master castings are initially local to staging pivots.
            name = obj.parent.name
            obj.data.transform(obj.matrix_world)
            obj.parent = None
            obj.matrix_world = Matrix.Identity(4)
            obj.vertex_groups.new(name=name).add(list(range(len(obj.data.vertices))), 1, "REPLACE")
        for side, tag in SIDES:
            blade = obj.vertex_groups.get("Blade" + tag)
            if not blade:
                continue
            bow = obj.vertex_groups.new(name="Bow" + tag)
            toe = obj.vertex_groups.new(name="Toe" + tag)
            for v in obj.data.vertices:
                if not any(g.group == blade.index for g in v.groups):
                    continue
                # Quadratic weights hold the clamp still and let the arc
                # bow backwards while the entire ground patch stays flat.
                u = smooth((0.333 - v.co.z) / 0.28)
                for g, w in ((blade, (1 - u) ** 2), (bow, 2 * u * (1 - u)), (toe, u * u)):
                    g.add([v.index], w, "REPLACE")
        obj.parent = rig
        obj.modifiers.new("Chassis", "ARMATURE").object = rig


def rotation(angles):
    x, y, z = angles
    return (
        Matrix.Rotation(x, 3, "X") @ Matrix.Rotation(y, 3, "Y") @ Matrix.Rotation(z, 3, "Z")
    ).to_quaternion()


def animate(rig, joints, name, frames):
    bones = rig.pose.bones
    action = bpy.data.actions.new(name)
    action.use_fake_user = True
    rig.animation_data.action = action
    rest = {key: entry[0] for key, entry in joints.items()}

    for frame in range(frames + 1):
        root, pelvis, spine, shock, legs = pose(name, frame / frames)
        lag_frame = max(0, frame - 2) if name == "Brace" else frame - 2
        delayed = pose(name, lag_frame / frames)
        # The shoulder rails bottom out after the lumbar stack. The head
        # stabilizer corrects the residual motion without freezing the optic.
        lag = delayed.shock
        hips = rotation(pelvis)
        chest = rotation(spine)
        bones["Pelvis"].location = root
        bones["Pelvis"].rotation_quaternion = hips
        bones["Lumbar"].rotation_quaternion = hips.inverted() @ chest
        bones["Thorax"].location = (0, 0.012 * shock, -0.035 * shock)
        bones["Thorax"].rotation_quaternion = rotation((0.055 * lag, 0, 0))
        bones["Cervical"].rotation_quaternion = chest.inverted() @ rotation(
            (0.18 * spine.x, -0.032 * lag, 0)
        )
        bones["Scanner"].rotation_quaternion = rotation((-0.076 * lag + 0.025 * shock, 0, 0.035 * spine.z))

        for i, (side, tag) in enumerate(SIDES):
            ankle, flex, pitch, swing, bend, drive, shear = legs[i]
            thigh, shin, foot = ("Thigh" + tag, "Shin" + tag, "Spring" + tag)
            h, k, a = rest[thigh], rest[shin], rest[foot]
            hip = rest["Pelvis"] + root + hips @ (h - rest["Pelvis"])
            knee = solve(hip, ankle, (k - h).length, (a - k).length)
            upper = (k - h).rotation_difference(knee - hip)
            lower = (a - k).rotation_difference(ankle - knee)
            bones[thigh].rotation_quaternion = hips.inverted() @ upper
            bones[shin].rotation_quaternion = upper.inverted() @ lower
            bones[foot].rotation_quaternion = lower.inverted() @ rotation((pitch, 0, 0))
            bones["Bow" + tag].location = (0, flex * 1.12 - shear * 0.45, flex * 0.17)
            bones["Toe" + tag].location = (0, -shear, flex)
            # Sliding knee guard and suspended shoulder cover. Both return
            # against their stops while the main joint is already reversing.
            bones["Patella" + tag].location = (0, -0.012 * drive, -0.046 * drive)
            bones["Patella" + tag].rotation_quaternion = rotation((-0.145 * drive, 0, 0))
            bones["Biceps" + tag].rotation_quaternion = rotation(
                (swing - 0.44 * spine.x, -side * (0.112 + 0.074 * drive), 0)
            )
            bones["Forearm" + tag].rotation_quaternion = rotation((-bend + 0.065 * lag, 0, 0))
            bones["Claw" + tag].rotation_quaternion = rotation(
                (0.33 * (swing - delayed.legs[i].arm) + 0.088 * lag, 0, 0)
            )
            bones["Mantle" + tag].rotation_quaternion = rotation(
                (0.38 * delayed.legs[i].arm + 0.075 * lag, 0, 0)
            )
            bones["Mantle" + tag].location = (
                side * 0.009 * drive,
                0.018 * lag,
                0.021 * shock - 0.037 * lag,
            )
        for bone in bones:
            for prop in ("location", "rotation_quaternion"):
                bone.keyframe_insert(prop, frame=frame, group=bone.name)
    return action


def install(objects, joints):
    sc = bpy.context.scene
    sc.render.fps = FPS
    data = bpy.data.armatures.new("HK-09")
    rig = bpy.data.objects.new("Chassis", data)
    objects[0].users_collection[0].objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    joints = joints.copy()
    for side, tag in SIDES:
        p = joints["Spring" + tag][0]
        joints["Bow" + tag] = (p + V((0, 0.045, -0.25)), "Blade" + tag)
        joints["Toe" + tag] = (p + V((0, -0.092, -0.403)), "Blade" + tag)
    for name, (pos, parent) in joints.items():
        b = data.edit_bones.new(name)
        b.head, b.tail = pos, pos + V((0, 0.094, 0))
        if parent:
            b.parent = data.edit_bones[parent]
    bpy.ops.object.mode_set(mode="OBJECT")
    bind(objects, rig)
    for key in joints:
        pivot = bpy.data.objects.get(key)
        if pivot and pivot.type == "EMPTY":
            bpy.data.objects.remove(pivot, do_unlink=True)
    rig.animation_data_create()
    for name, frames in [("Brace", FPS)] + [(key, g[0]) for key, g in reversed(GAITS.items())]:
        animate(rig, joints, name, frames)
    sc.frame_start, sc.frame_end = 0, GAITS["Walk"][0] - 1
    sc.frame_set(0)
    return rig
