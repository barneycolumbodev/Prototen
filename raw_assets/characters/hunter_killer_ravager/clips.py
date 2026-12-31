"""Everything it can do, by name. See acting.py for the words used here.

Marks are the moments the game code needs: `hit` a blow lands, `hold` a wind-up
that waits for the button, `free` when the next move may take over, `go` when
a man leaves the hand. Seconds from the start of the clip.
"""

from dataclasses import dataclass, field
from math import pi, sin

import acting
import gait
import motion
import sketch
from acting import Key, Move, flip, foot, kick, knuck, palm, to
from motion import Limb, Pose, V, both, tail, turn

acting.BALL.update(motion.Rest(sketch.joints()).ball)


@dataclass
class Loop:
    stride: gait.Stride
    loop: bool = True
    marks: dict = field(default_factory=dict)

    @property
    def length(self):
        return self.stride.g.period

    def pose(self, s):
        return self.stride.pose(s)


# ------------------------------------------------------------------ where moves begin and end

REST_TAIL = ((8, 4), (0, 8), (-10, 12), (4, 10), (16, 6))
# On its knuckles, ready
KN = Pose(
    root=V((0.0, 0.30, -0.15)), pelvis=turn(19, 3, 0), lumbar=(12, -2, 1), thorax=(14, -3, 1), gaze=turn(4, 4, -2), jaw=6,
    mantle=both((2, 4, 0), (2, 2, 0)), hand=both(knuck(1, 0.52, -0.66, 14), knuck(-1, 0.50, -0.50, 16)),
    foot=both(foot(1, 0.42, 0.14, 16), foot(-1, 0.42, 0.32, 20, 10)), tail=tail(*REST_TAIL),
)  # fmt: skip
# Up on its feet, hands out
UP = Pose(
    root=V((0.0, 0.14, -0.20)), pelvis=turn(13, 0, 0), lumbar=(9, 0, 0), thorax=(9, 0, 0), gaze=turn(4, 0, 0), jaw=10,
    mantle=both((0, -4, 0), (0, -4, 0)), hand=both(palm(1, 0.62, -0.78, 1.18, (-52, 6, 10)), palm(-1, 0.62, -0.70, 1.10, (-48, 6, 10))),
    foot=both(foot(1, 0.44, -0.26, 14), foot(-1, 0.44, 0.24, 24, 6)), tail=tail((14, 6), (2, 10), (-6, 12), (6, 8), (16, 6)),
)  # fmt: skip
# A man off the floor in the left hand
HOLD = to(motion.hold(), hr=palm(-1, 0.86, -0.22, 1.30, (-46, -6, 8), "fist", (0.9, 0.7, 0.0)), pelvis=(9, -8, 0), lumbar=(4, -4, 0), thorax=(3, -8, 2), jaw=12)
AIR = Pose(
    root=V((0, 0.18, 0.10)), pelvis=turn(26, 0, 0), lumbar=(12, 0, 0), thorax=(8, 0, 0), gaze=turn(12, 0, 0), jaw=14,
    mantle=both((0, -8, -8), (0, -8, -8)), hand=both(palm(1, 0.92, -0.62, 1.42, (-34, 20, -14), "claw", (0.9, 0.8, 0.3)), palm(-1, 0.92, -0.62, 1.42, (-34, 20, -14), "claw", (0.9, 0.8, 0.3))),
    foot=both(kick(1, 0.34, 0.34, 0.52, (34, 12, 0)), kick(-1, 0.34, 0.52, 0.40, (48, 12, 0))), tail=tail((-10, 4), (-6, 6), (2, 8), (8, 8), (12, 6)),
)  # fmt: skip


def with_man(p, **kw):
    """The right hand's work, the left one keeping its grip."""
    return to(p, **kw)


# ------------------------------------------------------------------ standing about

NECK = palm(1, 0.30, -1.02, 1.90, (-84, 0, 0), "neck", (0.8, 0.1, -0.6))

idle = Move(
    4.4,
    (0.0, KN),
    (0.9, to(KN, root=(-0.05, 0.31, -0.165), pelvis=(19, 4, -2), thorax=(15, -5, -2), ml=(2, -2, 2), mr=(-2, 12, -2), gaze=(3, 16, -4), jaw=4)),
    (1.45, to(KN, root=(-0.06, 0.30, -0.160), thorax=(15, -4, -2), hl=knuck(1, 0.54, -0.72, 18), ml=(4, -10, -6), mr=(-2, 14, -2), gaze=(2, -14, 2)), "drop", 0.26),
    (2.0, to(KN, root=(0.03, 0.28, -0.17), hl=knuck(1, 0.54, -0.72, 18), pelvis=(20, 0, 2), thorax=(16, 1, 3), ml=(-2, 13, 2), mr=(4, 0, 0), gaze=(6, -20, 4), jaw=9)),
    (3.1, to(KN, root=(0.04, 0.30, -0.150), hl=knuck(1, 0.54, -0.72, 18), pelvis=(19, 1, 2), thorax=(13, 1, 2), ml=(-2, 10, 2), gaze=(2, 6, -7), jaw=5)),
    (3.75, to(KN, root=(-0.02, 0.30, -0.155), thorax=(14, -3, 0), gaze=(4, 4, -2)), "drop", 0.20),
    loop=True, stiff=0.55, parts={"gaze": 2.2, "arm": 1.5}, hits=((1.45, 0.8), (3.75, 0.7)), step=1.45, step2=3.75,
)  # fmt: skip
# Turning on the spot: hands first, the hips dragged after. To its left; flipped for the right.
turn_l = Move(
    0.62,
    (0.0, KN),
    (0.20, to(KN, root=(0.03, 0.30, -0.13), pelvis=(18, 8, 3), thorax=(14, 14, 4), hr=knuck(-1, 0.30, -0.78, -4), ml=(-2, 14, 2), mr=(4, -10, -4), gaze=(4, 26, -4)), "drop", 0.30),
    (0.40, to(KN, root=(-0.02, 0.30, -0.17), pelvis=(19, -4, -2), thorax=(15, 4, -2), hr=knuck(-1, 0.40, -0.70, 6), fr=foot(-1, 0.36, 0.20, 10, 6), fl=foot(1, 0.46, 0.22, 24, 8), mr=(-2, 14, 0), gaze=(4, 14, -2)), "drop", 0.12),
    (0.62, KN, "soft", 0.10),
    loop=True, hits=((0.20, 1.0), (0.42, 0.7)), step=0.20, step2=0.42,
)  # fmt: skip
start = Move(  # Everything folds, then the legs throw it
    0.34,
    (0.0, KN),
    (0.13, to(KN, root=(0, 0.40, -0.34), pelvis=(34, 0, 0), lumbar=(18, 0, 0), thorax=(18, 0, 0), gaze=(-4, 0, 0), hl=knuck(1, 0.52, -0.66, 14, 14), hr=knuck(-1, 0.50, -0.60, 14, 14), ml=(4, 14, 0), mr=(4, 14, 0), jaw=4), "brake"),
    (0.34, to(AIR, root=(0, 0.06, 0.0), pelvis=(34, 0, 0), lumbar=(2, 0, 0), thorax=(4, 0, 0), hl=palm(1, 0.45, -1.42, 0.86, (-30, 12, 0), "knuckle"), hr=palm(-1, 0.45, -1.30, 0.80, (-26, 12, 0), "knuckle"),
              fl=foot(1, 0.44, 0.62, 10, 60), fr=foot(-1, 0.44, 0.70, 10, 62)), "whip"),
    hits=((0.14, 0.8),), stiff=1.3,
)  # fmt: skip
skid = Move(  # Hands thrown out ahead, haunches down, and it slides to a stop
    0.62,
    (0.0, to(AIR, root=(0, 0.20, -0.05), hl=palm(1, 0.5, -1.2, 0.6, (-30, 12, 0), "knuckle"), hr=palm(-1, 0.5, -1.1, 0.6, (-30, 12, 0), "knuckle"))),
    (0.10, to(KN, root=(0, 0.52, -0.30), pelvis=(8, 0, 0), lumbar=(14, 0, 0), thorax=(18, 0, 0), gaze=(8, 0, 0), hl=knuck(1, 0.62, -0.72, 26, -18), hr=knuck(-1, 0.62, -0.66, 26, -18), fl=foot(1, 0.50, -0.06, 24, -6), fr=foot(-1, 0.50, 0.04, 24, -6), ml=(-4, 18, 0), mr=(-4, 18, 0), jaw=16), "drop"),
    (0.34, to(KN, root=(0, 0.42, -0.26), pelvis=(14, 0, 0), thorax=(20, 0, 0), hl=knuck(1, 0.62, -0.72, 26, -18), hr=knuck(-1, 0.62, -0.66, 26, -18), fl=foot(1, 0.50, -0.06, 24, -6), fr=foot(-1, 0.50, 0.04, 24, -6), ml=(-4, 14, 0), mr=(-4, 14, 0), jaw=10)),
    (0.62, KN, "soft", 0.10),
    hits=((0.10, 2.2),), land=0.10,
)  # fmt: skip

# ------------------------------------------------------------------ in the air

jump = Move(
    0.26,
    (0.0, to(KN, root=(0, 0.30, -0.22))),
    (0.07, to(KN, root=(0, 0.28, -0.36), pelvis=(30, 0, 0), lumbar=(20, 0, 0), thorax=(16, 0, 0), gaze=(-10, 0, 0)), "brake"),
    (0.20, to(AIR, root=(0, 0.10, 0.14), pelvis=(16, 0, 0), lumbar=(0, 0, 0), thorax=(0, 0, 0), gaze=(-6, 0, 0), hl=palm(1, 0.62, -0.62, 0.62, (0, 14, 0), "fist"), hr=palm(-1, 0.62, -0.62, 0.62, (0, 14, 0), "fist"), fl=foot(1, 0.40, 0.24, 10, 66), fr=foot(-1, 0.40, 0.26, 10, 66)), "whip"),
    (0.26, AIR), stiff=1.4, go=0.10,
)  # fmt: skip
fall = Move(
    1.2, (0.0, AIR), (0.6, to(AIR, root=(0, 0.18, 0.12), hl=palm(1, 0.98, -0.52, 1.56, (-24, 24, -20), "claw", (0.9, 0.8, 0.4)), hr=palm(-1, 0.96, -0.70, 1.48, (-40, 24, -18), "claw", (0.9, 0.8, 0.4)), gaze=(16, 0, 0), jaw=18)), loop=True, stiff=0.7,
)  # fmt: skip
CROUCH = to(KN, root=(0, 0.34, -0.42), pelvis=(36, 0, 0), lumbar=(22, 0, 0), thorax=(20, 0, 0), gaze=(6, 0, 0), hl=knuck(1, 0.60, -0.56, 20, 8), hr=knuck(-1, 0.60, -0.50, 20, 8), fl=foot(1, 0.48, 0.02, 24, 8), fr=foot(-1, 0.48, 0.10, 24, 10), ml=(-6, 22, 4), mr=(-6, 22, 4), jaw=18)
land = Move(
    0.42, (0.0, to(AIR, hl=palm(1, 0.62, -0.62, 0.50, (-10, 16, 0), "knuckle"), hr=palm(-1, 0.62, -0.56, 0.50, (-10, 16, 0), "knuckle"), root=(0, 0.26, -0.05))),
    (0.06, to(CROUCH, root=(0, 0.33, -0.34)), "drop"), (0.14, CROUCH, "brake"), (0.42, KN, "soft", 0.05), hits=((0.05, 2.0),), stiff=1.2, free=0.14,
)  # fmt: skip
land_hard = Move(  # From the great leap: both fists through the floor
    0.72, (0.0, to(AIR, root=(0, 0.22, 0.0), hl=palm(1, 0.5, -0.72, 1.7, (-60, 0, 0), "fist"), hr=palm(-1, 0.5, -0.70, 1.7, (-60, 0, 0), "fist"))),
    (0.07, to(CROUCH, root=(0, 0.26, -0.40), hl=palm(1, 0.40, -0.84, 0.13, (4, 10, 0), "fist"), hr=palm(-1, 0.40, -0.80, 0.13, (4, 10, 0), "fist"), gaze=(20, 0, 0), jaw=30), "whip"),
    (0.22, to(CROUCH, root=(0, 0.28, -0.46), hl=palm(1, 0.40, -0.84, 0.12, (4, 10, 0), "fist"), hr=palm(-1, 0.40, -0.80, 0.12, (4, 10, 0), "fist"), gaze=(14, 0, 0), jaw=22), "brake"),
    (0.72, KN, "soft", 0.05), hits=((0.06, 3.2),), stiff=1.2, free=0.26,
)  # fmt: skip
COIL = to(motion.coil(), gaze=(-16, 0, 0))
coil = Move(1.0, (0.0, COIL), (0.5, to(COIL, root=(0, 0.32, -0.43), lumbar=(23, 0, 0), jaw=10, ml=(2, 6, 0), mr=(2, 6, 0))), loop=True, stiff=0.8)
LEAP = to(AIR, root=(0, 0.30, 0.20), pelvis=(58, 0, 0), lumbar=(4, 0, 0), thorax=(2, 0, 0), gaze=(16, 0, 0), jaw=24,
          hl=palm(1, 0.60, -1.36, 1.78, (-78, 10, -10), "claw", (0.9, 0.4, 0.2)), hr=palm(-1, 0.60, -1.28, 1.84, (-78, 10, -10), "claw", (0.9, 0.4, 0.2)),
          fl=kick(1, 0.26, 1.10, 0.74, (86, 6, 0)), fr=kick(-1, 0.26, 1.24, 0.62, (92, 6, 0)), tail=((-30, 4), (-6, 8), (4, 8), (8, 6), (10, 4)))  # fmt: skip
leap = Move(
    0.40, (0.0, to(COIL, gaze=(-20, 0, 0))), (0.10, to(LEAP, root=(0, 0.05, 0.10), pelvis=(44, 0, 0), fl=foot(1, 0.36, 0.40, 10, 70), fr=foot(-1, 0.36, 0.44, 10, 70)), "whip"), (0.40, LEAP, "brake"), hits=((0.09, 1.0),), stiff=1.3, go=0.05,
)  # fmt: skip
leap_air = Move(1.0, (0.0, LEAP), (0.5, to(LEAP, root=(0, 0.30, 0.17), pelvis=(60, 2, 0), jaw=28)), loop=True, stiff=0.7)

SUPER = motion.superman()
wound = to(AIR, root=(0, 0.42, 0.24), pelvis=(38, -14, 0), lumbar=(4, -14, 0), thorax=(2, -22, 6), gaze=(2, 4, 0), jaw=26, mr=(6, -18, -8), ml=(-8, 8, 0),
           hr=palm(-1, 0.74, 0.40, 1.92, (-60, -10, 10), "fist", (0.6, 0.7, 0.9)), hl=palm(1, 0.36, -1.30, 1.74, (-80, 0, 0), "claw", (0.9, 0.5, -0.2)),
           fr=kick(-1, 0.30, 1.20, 0.86, (96, 0, 0)), fl=kick(1, 0.28, 0.40, 0.62, (40, 6, 0)))  # fmt: skip
superman = Move(0.44, (0.0, AIR), (0.12, wound, "brake"), (0.24, SUPER, "whip"), (0.44, to(SUPER, root=(0, 0.52, 0.42), jaw=30)), stiff=1.3, hit=0.22, free=0.44)
superman_hit = Move(  # The arm goes through him and the rest of it follows
    0.40, (0.0, SUPER), (0.10, to(SUPER, root=(0, 0.20, 0.32), pelvis=(46, 14, 0), thorax=(18, 30, -10), hr=palm(-1, -0.18, -1.60, 1.30, (-58, 30, 0), "fist"), gaze=(12, 6, 6)), "brake"),
    (0.40, to(AIR, root=(0, 0.20, 0.08))), hits=((0.0, 3.0),), free=0.18,
)  # fmt: skip
slam_dive = Move(  # Down out of the air, feet and both fists together
    0.30, (0.0, AIR), (0.12, to(AIR, root=(0, 0.30, 0.30), pelvis=(10, 0, 0), lumbar=(-6, 0, 0), thorax=(-8, 0, 0), gaze=(26, 0, 0), jaw=30, hl=palm(1, 0.26, -0.10, 2.70, (-160, 0, 0), "fist", (0.9, 0.2, 0.2)), hr=palm(-1, 0.26, -0.10, 2.70, (-160, 0, 0), "fist", (0.9, 0.2, 0.2)), fl=kick(1, 0.36, 0.50, 0.66, (60, 10, 0)), fr=kick(-1, 0.36, 0.50, 0.66, (60, 10, 0))), "brake"),
    (0.30, to(AIR, root=(0, 0.26, 0.20), pelvis=(30, 0, 0), gaze=(30, 0, 0), jaw=34, hl=palm(1, 0.30, -0.70, 2.30, (-120, 0, 0), "fist", (0.9, 0.2, 0.2)), hr=palm(-1, 0.30, -0.70, 2.30, (-120, 0, 0), "fist", (0.9, 0.2, 0.2)), fl=kick(1, 0.36, 0.30, 0.46, (30, 10, 0)), fr=kick(-1, 0.36, 0.30, 0.46, (30, 10, 0)))), stiff=1.2,
)  # fmt: skip

# ------------------------------------------------------------------ hands free

# Standing on one fist, throwing the other
cock_r = to(KN, root=(0.06, 0.26, -0.13), pelvis=(15, -10, 3), lumbar=(9, -10, 0), thorax=(8, -20, 4), gaze=(4, 4, -3), jaw=12, mr=(4, -16, -8), ml=(-4, 16, 2),
            hr=palm(-1, 0.72, -0.10, 1.52, (-72, -12, 6), "fist", (0.75, 0.8, 0.35)))  # fmt: skip
jab_r = to(KN, root=(0.02, 0.02, -0.12), pelvis=(23, 12, -3), lumbar=(10, 12, 0), thorax=(12, 26, -8), gaze=(4, -4, 4), jaw=24, mr=(-16, 26, 6), ml=(2, 8, 0),
           hl=knuck(1, 0.52, -0.66, 14, 16), hr=palm(-1, 0.02, -1.96, 1.46, (-88, 4, 0), "fist", (0.8, 0.3, -0.4)), fr=foot(-1, 0.42, 0.32, 20, 40))  # fmt: skip
punch_r = Move(
    0.52, (0.0, KN), (0.055, cock_r, "brake"), (0.125, jab_r, "whip"), (0.20, to(jab_r, root=(0.04, -0.02, -0.15), hr=palm(-1, -0.12, -1.86, 1.34, (-82, 12, 0), "fist", (0.8, 0.3, -0.4))), "brake"), (0.52, KN, "soft"),
    hits=((0.125, 1.3),), stiff=1.55, parts={"arm": 1.6}, hit=0.115, free=0.22,
)  # fmt: skip
far = to(KN, root=(-0.02, 0.18, -0.13), hr=knuck(-1, 0.46, -0.82, 14), hl=palm(1, 0.60, -0.40, 0.9, (-40, 10, 0), "fist"), fr=foot(-1, 0.42, 0.10, 20))
cock_l = to(flip(cock_r), hr=knuck(-1, 0.46, -0.82, 14, 6))
jab_l = to(flip(jab_r), hr=knuck(-1, 0.46, -0.82, 14, 16), root=(-0.02, -0.02, -0.12))
punch_l = Move(
    0.52, (0.0, to(jab_r, hr=palm(-1, 0.30, -1.10, 0.70, (-40, 6, 0), "fist"))), (0.055, cock_l, "brake", 0.0), (0.125, jab_l, "whip"),
    (0.20, to(jab_l, root=(-0.04, -0.06, -0.15), hl=palm(1, -0.12, -1.90, 1.34, (-82, 12, 0), "fist", (0.8, 0.3, -0.4))), "brake"), (0.52, KN, "soft"),
    hits=((0.03, 0.6), (0.125, 1.3)), stiff=1.55, parts={"arm": 1.6}, hit=0.115, free=0.22,
)  # fmt: skip
rear_both = to(UP, root=(0, 0.26, -0.02), pelvis=(2, 0, 0), lumbar=(-6, 0, 0), thorax=(-10, 0, 0), gaze=(12, 0, 0), jaw=26, ml=(8, -18, -14), mr=(8, -18, -14),
               hl=palm(1, 0.46, 0.10, 2.36, (-120, 6, 0), "fist", (0.9, 0.4, 0.5)), hr=palm(-1, 0.46, 0.10, 2.36, (-120, 6, 0), "fist", (0.9, 0.4, 0.5)))  # fmt: skip
both_out = to(UP, root=(0, -0.10, -0.22), pelvis=(30, 0, 0), lumbar=(14, 0, 0), thorax=(18, 0, 0), gaze=(10, 0, 0), jaw=32, ml=(-14, 22, 4), mr=(-14, 22, 4),
              hl=palm(1, 0.20, -1.62, 1.22, (-76, 0, 0), "fist", (0.9, 0.3, 0)), hr=palm(-1, 0.20, -1.62, 1.22, (-76, 0, 0), "fist", (0.9, 0.3, 0)), fr=foot(-1, 0.44, 0.24, 24, 30))  # fmt: skip
punch_both = Move(
    0.72, (0.0, to(jab_l, hr=palm(-1, 0.4, -0.9, 0.9, (-40, 0, 0), "fist"))), (0.12, rear_both, "brake"), (0.205, both_out, "whip"),
    (0.30, to(both_out, root=(0, -0.14, -0.30), hl=palm(1, 0.20, -1.50, 0.96, (-60, 0, 0), "fist", (0.9, 0.3, 0)), hr=palm(-1, 0.20, -1.50, 0.96, (-60, 0, 0), "fist", (0.9, 0.3, 0))), "brake"), (0.72, KN, "soft"),
    hits=((0.20, 2.2),), stiff=1.4, parts={"arm": 1.5}, hit=0.195, free=0.34,
)  # fmt: skip
wind = to(UP, root=(0.10, 0.30, -0.24), pelvis=(8, -30, 5), lumbar=(4, -20, 0), thorax=(0, -34, 8), gaze=(6, 6, -6), jaw=14, mr=(10, -24, -10), ml=(-6, 14, 0),
          hr=palm(-1, 0.86, 0.66, 1.52, (-30, -40, 10), "fist", (0.9, 0.6, 0.5)), hl=palm(1, 0.30, -1.18, 1.50, (-78, -10, 0), "open", (0.9, 0.4, -0.3)),
          fl=foot(1, 0.42, -0.44, 6), fr=foot(-1, 0.52, 0.42, 40, 12))  # fmt: skip
haymaker_wind = Move(0.34, (0.0, KN), (0.34, wind, "brake"), stiff=1.1, hold=0.30)
haymaker_hold = Move(0.5, (0.0, wind), (0.25, to(wind, root=(0.10, 0.31, -0.26), jaw=17, hr=palm(-1, 0.88, 0.68, 1.55, (-28, -42, 10), "fist", (0.9, 0.6, 0.5)))), loop=True)
swung = to(UP, root=(-0.10, -0.30, -0.26), pelvis=(24, 34, -5), lumbar=(12, 22, 0), thorax=(12, 40, -10), gaze=(6, -6, 6), jaw=34, mr=(-18, 30, 8), ml=(6, -10, -6),
           hr=palm(-1, -0.04, -2.02, 1.42, (-88, 16, 0), "fist", (0.9, 0.2, 0.1)), hl=palm(1, 0.82, -0.10, 1.10, (-30, 10, 0), "claw"),
           fl=foot(1, 0.42, -0.44, 6), fr=foot(-1, 0.46, 0.30, 20, 52))  # fmt: skip
haymaker = Move(
    0.72, (0.0, wind), (0.10, swung, "whip"), (0.22, to(swung, root=(-0.12, -0.34, -0.36), thorax=(20, 52, -12), hr=palm(-1, -0.70, -1.24, 1.02, (-60, 60, 0), "fist", (0.9, 0.2, 0.3))), "brake"), (0.72, KN, "soft", 0.12),
    hits=((0.10, 3.0),), stiff=1.5, parts={"arm": 1.6}, hit=0.095, free=0.30,
)  # fmt: skip
over = to(rear_both, hl=palm(1, 0.20, 0.02, 2.62, (-150, 4, 0), "fist", (0.9, 0.3, 0.5)), hr=palm(-1, 0.20, 0.02, 2.62, (-150, 4, 0), "fist", (0.9, 0.3, 0.5)), root=(0, 0.26, 0.04), gaze=(14, 0, 0), jaw=30)
down = to(CROUCH, root=(0, 0.04, -0.36), pelvis=(44, 0, 0), lumbar=(24, 0, 0), thorax=(22, 0, 0), gaze=(12, 0, 0), jaw=36, hl=palm(1, 0.26, -1.18, 0.14, (-6, 4, 0), "fist"), hr=palm(-1, 0.26, -1.18, 0.14, (-6, 4, 0), "fist"),
          fl=foot(1, 0.44, -0.20, 16, 10), fr=foot(-1, 0.44, 0.24, 24, 24))  # fmt: skip
slam_wind = Move(0.24, (0.0, KN), (0.24, over, "brake"), stiff=1.2, hold=0.19)
slam_hold = Move(0.5, (0.0, over), (0.25, to(over, root=(0, 0.27, 0.05), jaw=36, lumbar=(-9, 0, 0))), loop=True)
slam = Move(
    0.74, (0.0, over), (0.105, down, "whip"), (0.26, to(down, root=(0, 0.06, -0.42), gaze=(8, 0, 0), jaw=24), "brake"), (0.74, KN, "soft"), hits=((0.10, 4.0),), stiff=1.5, hit=0.10, free=0.30,
)  # fmt: skip
sweep0 = to(KN, root=(0.04, 0.26, -0.18), pelvis=(16, 16, 0), lumbar=(8, 14, 0), thorax=(10, 34, -6), gaze=(4, -6, 4), jaw=14, mr=(-10, 24, 6), hr=palm(-1, -0.62, -0.72, 1.26, (-60, 70, 0), "claw", (0.8, -0.3, 0.4)))
sweep1 = to(KN, root=(0.06, 0.12, -0.16), pelvis=(18, -8, 2), lumbar=(8, -10, 0), thorax=(10, -20, 6), gaze=(4, -8, 0), jaw=30, mr=(-6, 0, -4), hr=palm(-1, 0.80, -1.34, 1.30, (-84, 20, 60), "claw", (0.7, 0.3, 0.5)))
sweep2 = to(sweep1, root=(0.08, 0.18, -0.18), pelvis=(17, -22, 3), thorax=(10, -42, 8), mr=(6, -18, -8), hr=palm(-1, 1.36, 0.02, 1.36, (-50, -40, 40), "claw", (0.4, 0.7, 0.5)))
backhand = Move(0.60, (0.0, KN), (0.09, sweep0, "brake"), (0.165, sweep1, "whip"), (0.25, sweep2, "brake"), (0.60, KN), hits=((0.16, 1.4),), stiff=1.5, hit=0.15, free=0.28)
dash = Move(
    0.34, (0.0, KN), (0.04, to(KN, root=(0, 0.34, -0.38), pelvis=(34, 0, 0), lumbar=(18, 0, 0)), "brake"),
    (0.14, to(AIR, root=(0, 0.20, -0.22), pelvis=(46, 0, 0), lumbar=(8, 0, 0), gaze=(-2, 0, 0), hl=palm(1, 0.72, -0.90, 0.70, (-20, 16, 0), "claw"), hr=palm(-1, 0.72, -0.80, 0.70, (-20, 16, 0), "claw"), fl=foot(1, 0.44, 0.62, 10, 58), fr=foot(-1, 0.44, 0.72, 10, 60)), "whip"),
    (0.22, to(CROUCH, root=(0, 0.36, -0.36)), "drop"), (0.34, KN, "soft"), hits=((0.21, 1.6),), stiff=1.4, free=0.20,
)  # fmt: skip
lash = Move(  # The hips spin under it and the tail comes round like a cable parting
    0.62, (0.0, KN), (0.10, to(KN, root=(0, 0.28, -0.24), pelvis=(26, -26, 0), thorax=(10, 20, 0), tail=((10, -16), (0, -22), (-6, -20), (4, -10), (10, -6)), jaw=16), "brake"),
    (0.20, to(KN, root=(0, 0.26, -0.22), pelvis=(30, 30, 0), thorax=(8, -26, 0), gaze=(4, 26, 0), tail=((16, 24), (-4, 30), (-4, 26), (2, 20), (6, 16)), jaw=26), "whip"),
    (0.32, to(KN, root=(0, 0.27, -0.20), pelvis=(26, 34, 0), thorax=(8, -24, 0), gaze=(4, 14, 0), tail=((14, 26), (-2, 34), (-4, 30), (4, 24), (8, 18))), "brake"), (0.62, KN),
    parts={"tail": 3.0}, stiff=1.3, hit=0.20, free=0.32, hits=((0.20, 0.8),),
)  # fmt: skip

# ------------------------------------------------------------------ the roar

beat_l = to(UP, root=(0, 0.16, -0.10), pelvis=(6, 0, 0), lumbar=(2, 0, 0), thorax=(2, 8, 0), gaze=(-2, -4, 4), jaw=26, hl=palm(1, 0.16, -0.58, 1.60, (-70, -60, -30), "fist", (0.95, 0.1, 0.3)), hr=palm(-1, 0.74, -0.46, 1.62, (-60, -10, -30), "fist", (0.95, 0.2, 0.4)))
beat_r = flip(beat_l)
beat_r.foot = beat_l.foot
ROAR = to(motion.roar(), root=(0, 0.13, -0.13), pelvis=(9, 0, 0), lumbar=(4, 2, 0), thorax=(2, 3, 2), gaze=(-8, 6, -4), jaw=36)
back = to(UP, root=(0, 0.28, -0.05), pelvis=(0, 0, 0), lumbar=(-8, 0, 0), thorax=(-12, 0, 0), gaze=(-14, 0, 0), jaw=12, hl=palm(1, 0.90, 0.10, 1.24, (-10, 20, -20), "claw"), hr=palm(-1, 0.90, 0.10, 1.24, (-10, 20, -20), "claw"))
roar = Move(  # Up, the chest beaten five times, then everything out of the jaws
    2.05, (0.0, KN), (0.26, to(beat_l, root=(0, 0.16, -0.08))), (0.36, beat_r, "whip"), (0.46, beat_l, "whip"), (0.56, beat_r, "whip"), (0.66, beat_l, "whip"), (0.80, back, "brake"), (1.00, ROAR, "whip"),
    (1.62, to(ROAR, root=(0.02, 0.06, -0.24), gaze=(-2, -8, 5), jaw=40, thorax=(10, -5, -2))), (2.05, KN, "drop", 0.2),
    hits=((0.36, 0.9), (0.46, 0.9), (0.56, 0.9), (0.66, 1.0), (1.00, 1.6), (2.0, 1.0)), stiff=1.1, parts={"arm": 1.5}, beat=0.36, hit=0.96, free=1.60,
)  # fmt: skip
roar_quick = Move(0.78, (0.0, KN), (0.12, back, "brake"), (0.26, ROAR, "whip"), (0.52, to(ROAR, gaze=(-2, -10, 6), jaw=40)), (0.78, KN), hits=((0.26, 1.6),), stiff=1.4, hit=0.24, free=0.56)

# ------------------------------------------------------------------ a man in the hand

reach = to(KN, root=(0.0, -0.06, -0.14), pelvis=(26, -10, 2), lumbar=(10, -10, 0), thorax=(12, -22, 6), gaze=(0, 4, 0), jaw=24, ml=(-16, 26, 6), hr=knuck(-1, 0.50, -0.50, 16, 14),
           hl=palm(1, 0.12, -1.62, 1.50, (-88, 0, 0), "open", (0.9, 0.3, -0.4)), fl=foot(1, 0.42, 0.14, 16, 36))  # fmt: skip
grab = Move(  # Out, shut, and up off his feet
    0.50, (0.0, KN), (0.045, to(KN, root=(0.03, 0.34, -0.18), thorax=(10, 14, -2), ml=(4, -14, -4), hl=palm(1, 0.66, -0.30, 1.16, (-50, 0, 0), "open")), "brake"), (0.135, reach, "whip"),
    (0.20, to(reach, hl=palm(1, 0.14, -1.50, 1.46, (-88, 0, 0), "neck", (0.9, 0.3, -0.4)), root=(0, 0.0, -0.16)), "brake"),
    (0.36, to(HOLD, root=(0.02, 0.06, -0.10), pelvis=(2, -10, 0), hl=palm(1, 0.30, -0.98, 2.02, (-84, 0, 0), "neck", (0.8, 0.1, -0.6)), jaw=26), "brake"), (0.50, HOLD),
    hits=((0.14, 1.0), (0.36, 0.8)), stiff=1.5, hit=0.13, free=0.40,
)  # fmt: skip
grab_miss = Move(0.46, (0.0, KN), (0.045, to(KN, root=(0.03, 0.34, -0.18), hl=palm(1, 0.66, -0.30, 1.16, (-50, 0, 0), "open")), "brake"), (0.135, reach, "whip"), (0.22, to(reach, hl=palm(1, -0.16, -1.34, 1.10, (-60, 20, 0), "fist", (0.9, 0.3, -0.4)), thorax=(16, -34, 6)), "brake"), (0.46, KN), stiff=1.5, hit=0.13, free=0.26)


def writhe(s, p):
    """He is a hundred kilos on a long arm, and he is kicking."""
    a, b = sin(2 * pi * s * 3), sin(2 * pi * s * 5 + 1)
    h = p.hand[".L"]
    h.at = h.at + V((0.016 * a, 0.010 * b, 0.014 * b))
    p.thorax = (p.thorax[0] + 0.5 * b, p.thorax[1] + 0.8 * a, p.thorax[2])


hold = Move(2.4, (0.0, HOLD), (1.2, to(HOLD, root=(-0.02, 0.03, -0.14), pelvis=(9, -10, 1), gaze=(6, -10, -2), jaw=20, hl=palm(1, 0.30, -1.00, 1.87, (-84, 0, 0), "neck", (0.8, 0.1, -0.6)))), loop=True, stiff=0.6, wave=writhe)
gut0 = to(HOLD, root=(0.04, 0.10, -0.18), pelvis=(8, -24, 2), lumbar=(4, -14, 0), thorax=(2, -28, 4), jaw=18, mr=(8, -14, 6), hr=palm(-1, 0.78, 0.42, 0.98, (-40, -10, 0), "fist", (0.9, 0.7, 0.0)))
gut1 = to(HOLD, root=(0.0, -0.10, -0.08), pelvis=(10, 14, -2), lumbar=(2, 10, 0), thorax=(2, 22, -6), jaw=30, mr=(-14, 22, 0), hr=palm(-1, -0.16, -1.02, 1.32, (-96, 10, 0), "fist", (0.9, 0.5, -0.5)), hl=palm(1, 0.32, -1.00, 1.96, (-84, 0, 0), "neck", (0.8, 0.1, -0.6)), fr=foot(-1, 0.42, 0.16, 34, 40))
hold_gut = Move(0.44, (0.0, HOLD), (0.05, gut0, "brake"), (0.12, gut1, "whip"), (0.18, to(gut1, hr=palm(-1, -0.18, -1.08, 1.44, (-100, 10, 0), "fist", (0.9, 0.5, -0.5))), "brake"), (0.44, HOLD), hits=((0.12, 1.4),), stiff=1.6, parts={"arm": 1.5}, hit=0.115, free=0.21)
jaw0 = to(HOLD, root=(0.06, 0.12, -0.12), pelvis=(6, -26, 2), lumbar=(2, -16, 0), thorax=(-2, -34, 6), jaw=20, mr=(8, -22, -10), hr=palm(-1, 0.96, 0.30, 1.92, (-70, -20, 0), "fist", (0.8, 0.7, 0.5)))
jaw1 = to(HOLD, root=(-0.04, -0.08, -0.12), pelvis=(12, 20, -2), lumbar=(6, 14, 0), thorax=(8, 34, -8), jaw=34, mr=(-16, 28, 4), hr=palm(-1, -0.24, -1.18, 1.98, (-90, 26, 0), "fist", (0.9, 0.2, 0.1)), hl=palm(1, 0.34, -0.98, 1.88, (-84, 0, 0), "neck", (0.8, 0.1, -0.6)), fr=foot(-1, 0.42, 0.16, 34, 44))
hold_jaw = Move(0.56, (0.0, HOLD), (0.08, jaw0, "brake"), (0.155, jaw1, "whip"), (0.25, to(jaw1, thorax=(12, 46, -8), hr=palm(-1, -0.52, -0.92, 1.76, (-70, 50, 0), "fist", (0.9, 0.2, 0.3))), "brake"), (0.56, HOLD), hits=((0.155, 2.2),), stiff=1.6, parts={"arm": 1.5}, hit=0.15, free=0.30)
blast_hold = to(jaw0, root=(0.08, 0.20, -0.18), thorax=(-4, -42, 6), hr=palm(-1, 0.90, 0.62, 1.66, (-50, -30, 0), "fist", (0.8, 0.7, 0.5)), jaw=16)
hold_wind = Move(0.30, (0.0, HOLD), (0.30, blast_hold, "brake"), hold=0.26)
hold_wind_loop = Move(0.5, (0.0, blast_hold), (0.25, to(blast_hold, root=(0.08, 0.21, -0.20), jaw=20)), loop=True, wave=writhe)
blast1 = to(jaw1, root=(-0.06, -0.34, -0.20), pelvis=(26, 30, -4), thorax=(12, 40, -8), jaw=40, hr=palm(-1, 0.0, -1.92, 1.56, (-90, 8, 0), "fist", (0.9, 0.2, 0.0)), hl=palm(1, 0.66, -0.60, 1.60, (-70, 10, 0), "open"))
hold_blast = Move(0.66, (0.0, blast_hold), (0.09, blast1, "whip"), (0.20, to(blast1, root=(-0.08, -0.40, -0.26), hr=palm(-1, -0.20, -1.86, 1.42, (-84, 20, 0), "fist", (0.9, 0.2, 0.0))), "brake"), (0.66, KN, "soft", 0.1), hits=((0.09, 3.4),), stiff=1.6, hit=0.09, go=0.09, free=0.28)

# ------------------------------------------------------------------ throws. `go`: he leaves the hand

OPEN = "open"
sling0 = to(HOLD, root=(-0.10, 0.34, -0.22), pelvis=(6, 34, -4), lumbar=(0, 20, 0), thorax=(-4, 36, -8), gaze=(4, -8, 0), jaw=16, ml=(12, -20, -8), hl=palm(1, 1.02, 0.42, 1.60, (-60, 60, 0), "neck", (0.8, 0.6, 0.3)), hr=palm(-1, 0.30, -1.10, 1.40, (-80, 0, 0), "claw"), fr=foot(-1, 0.42, -0.36, 6), fl=foot(1, 0.50, 0.34, 40, 8))
sling1 = to(HOLD, root=(0.10, -0.34, -0.20), pelvis=(26, -28, 4), lumbar=(12, -18, 0), thorax=(14, -34, 8), gaze=(2, 6, 0), jaw=38, ml=(-18, 30, 6), hl=palm(1, 0.06, -1.74, 1.62, (-92, -10, 0), OPEN, (0.8, 0.1, 0.4)), hr=palm(-1, 0.90, -0.10, 1.10, (-30, 0, 0), "claw"), fr=foot(-1, 0.42, -0.36, 6), fl=foot(1, 0.46, 0.26, 20, 54))
hurl = Move(0.74, (0.0, HOLD), (0.17, sling0, "brake", 0.1), (0.29, sling1, "whip"), (0.40, to(sling1, root=(0.12, -0.38, -0.30), thorax=(22, -46, 10), hl=palm(1, -0.46, -1.30, 1.06, (-60, -50, 0), OPEN, (0.8, 0.1, 0.4))), "brake"), (0.74, KN, "soft", 0.12), hits=((0.05, 0.6), (0.29, 2.0)), stiff=1.35, go=0.275, free=0.46)
drive0 = to(HOLD, root=(0.0, 0.40, -0.30), pelvis=(14, 10, 0), thorax=(0, 14, 0), jaw=20, ml=(10, -18, -6), hl=palm(1, 0.36, -0.62, 1.80, (-84, 0, 0), "neck", (0.9, 0.5, -0.4)), hr=palm(-1, 0.24, -0.62, 1.40, (-84, 0, 0), "claw", (0.9, 0.5, -0.4)))
drive1 = to(HOLD, root=(0.0, -0.40, -0.18), pelvis=(34, 0, 0), lumbar=(12, 0, 0), thorax=(16, 0, 0), gaze=(6, 0, 0), jaw=40, ml=(-18, 28, 4), mr=(-18, 28, 4), hl=palm(1, 0.18, -1.96, 1.72, (-90, 0, 0), OPEN, (0.9, 0.3, -0.3)), hr=palm(-1, 0.20, -1.96, 1.40, (-90, 0, 0), OPEN, (0.9, 0.3, -0.3)), fl=foot(1, 0.42, -0.42, 10, 10), fr=foot(-1, 0.42, 0.16, 34, 56))
crush = Move(0.68, (0.0, HOLD), (0.12, drive0, "brake"), (0.215, drive1, "whip"), (0.34, to(drive1, root=(0, -0.42, -0.26), jaw=30), "brake"), (0.68, KN, "soft", 0.12), hits=((0.215, 3.0),), stiff=1.5, go=0.205, free=0.42)


def whirl(turns, at0, at1):
    """The whole machine round on its heel, once."""
    def wave(s, p):
        u = min(1, max(0, (s - at0) / (at1 - at0)))
        u = u * u * (3 - 2 * u)
        q = motion.Quaternion((0, 0, 1), -2 * pi * turns * u)
        p.root = q @ p.root
        p.pelvis = q @ p.pelvis
        p.gaze = q @ p.gaze
        for side in (".L", ".R"):
            for limb in (p.hand[side], p.foot[side]):
                limb.at, limb.turn, limb.pole = q @ limb.at, q @ limb.turn, q @ limb.pole
    return wave


span = to(HOLD, root=(-0.16, 0.10, -0.20), pelvis=(10, 20, -4), lumbar=(4, 14, 0), thorax=(2, 26, -8), jaw=26, ml=(-8, 6, -8), hl=palm(1, 1.24, -0.60, 1.72, (-86, 40, 0), "neck", (0.4, 0.6, 0.6)), hr=palm(-1, 0.80, -0.40, 1.30, (-50, 0, 0), "claw"), fr=foot(-1, 0.36, -0.10, 10), fl=foot(1, 0.44, 0.24, 20, 20))
discus = Move(1.0, (0.0, HOLD), (0.14, span, "brake"), (0.50, to(span, root=(-0.18, 0.08, -0.24), jaw=34), "even"), (0.60, sling1, "whip"), (0.70, to(sling1, root=(0.12, -0.38, -0.30), thorax=(22, -46, 10), hl=palm(1, -0.46, -1.30, 1.06, (-60, -50, 0), OPEN, (0.8, 0.1, 0.4))), "brake"), (1.0, KN, "soft", 0.1), hits=((0.30, 1.2), (0.58, 2.0)), stiff=1.35, wave=whirl(1, 0.08, 0.565), go=0.565, free=0.74)
low0 = to(HOLD, root=(0.0, 0.40, -0.38), pelvis=(34, 18, 0), lumbar=(14, 14, 0), thorax=(14, 22, -4), gaze=(-6, -4, 0), jaw=16, ml=(12, -16, 4), hl=palm(1, 0.92, 0.62, 0.86, (10, 20, 0), "neck", (0.8, 0.5, 0.4)), hr=knuck(-1, 0.52, -0.66, 10), fr=foot(-1, 0.42, -0.10, 10), fl=foot(1, 0.46, 0.36, 24, 20))
low1 = to(low0, root=(0.04, -0.20, -0.36), pelvis=(40, -16, 0), thorax=(18, -22, 6), gaze=(-8, 4, 0), jaw=34, ml=(-14, 26, 4), hl=palm(1, 0.16, -1.66, 0.62, (-60, 0, 0), OPEN, (0.8, 0.2, 0.3)), hr=knuck(-1, 0.52, -0.66, 10, 20))
bowl = Move(0.74, (0.0, HOLD), (0.19, low0, "brake", 0.12), (0.31, low1, "whip"), (0.42, to(low1, hl=palm(1, 0.04, -1.60, 1.36, (-110, 0, 0), OPEN, (0.8, 0.2, 0.3)), pelvis=(30, -20, 0)), "brake"), (0.74, KN), hits=((0.19, 1.0), (0.31, 1.6)), stiff=1.35, go=0.30, free=0.46)
dip = to(HOLD, root=(0.0, 0.20, -0.46), pelvis=(38, 0, 0), lumbar=(22, 0, 0), thorax=(18, 0, 0), gaze=(-6, 0, 0), jaw=14, hl=palm(1, 0.26, -0.72, 0.94, (-60, 0, 0), "neck", (0.9, 0.4, -0.2)), hr=palm(-1, 0.24, -0.72, 0.60, (-60, 0, 0), "claw", (0.9, 0.4, -0.2)))
high = to(HOLD, root=(0.0, 0.06, 0.06), pelvis=(-4, 0, 0), lumbar=(-10, 0, 0), thorax=(-14, 0, 0), gaze=(-34, 0, 0), jaw=42, ml=(0, 10, -22), mr=(0, 10, -22), hl=palm(1, 0.26, -0.62, 3.20, (-170, 0, 0), OPEN, (0.9, 0.2, 0.2)), hr=palm(-1, 0.26, -0.62, 3.20, (-170, 0, 0), OPEN, (0.9, 0.2, 0.2)), fl=foot(1, 0.44, -0.20, 10, 40), fr=foot(-1, 0.42, 0.16, 34, 46))
sky = Move(0.80, (0.0, HOLD), (0.17, dip, "brake"), (0.29, high, "whip"), (0.46, to(high, root=(0, 0.08, 0.0)), "brake"), (0.80, KN, "drop"), hits=((0.17, 0.8), (0.29, 1.8)), stiff=1.4, go=0.265, free=0.48)
aloft = to(HOLD, root=(0.0, 0.24, 0.0), pelvis=(0, 0, 0), lumbar=(-8, 0, 0), thorax=(-12, 0, 0), gaze=(16, 0, 0), jaw=28, ml=(4, -8, -18), mr=(4, -8, -18), hl=palm(1, 0.34, -0.10, 2.78, (-165, 0, 0), "neck", (0.9, 0.3, 0.3)), hr=palm(-1, 0.38, -0.10, 2.70, (-165, 0, 0), "claw", (0.9, 0.3, 0.3)))
planted_him = to(down, hl=palm(1, 0.22, -1.16, 0.34, (-20, 0, 0), OPEN), hr=palm(-1, 0.26, -1.12, 0.30, (-20, 0, 0), OPEN))
spike = Move(0.80, (0.0, HOLD), (0.19, aloft, "brake"), (0.30, planted_him, "whip"), (0.44, to(planted_him, root=(0, 0.06, -0.42)), "brake"), (0.80, KN), hits=((0.30, 4.0),), stiff=1.45, go=0.285, free=0.46)
edge = Move(0.66, (0.0, HOLD), (0.10, to(HOLD, root=(0.06, 0.24, -0.20), pelvis=(-4, -10, 0), jaw=20, fr=kick(-1, 0.20, -0.62, 1.06, (-20, 0, 0)), hl=palm(1, 0.34, -0.86, 1.86, (-84, 0, 0), "neck", (0.8, 0.1, -0.6))), "brake"),
            (0.185, to(HOLD, root=(0.06, -0.06, -0.14), pelvis=(-10, -6, 0), lumbar=(-6, 0, 0), jaw=38, fr=kick(-1, 0.06, -1.40, 1.16, (-34, 0, 0)), hl=palm(1, 0.50, -0.80, 1.86, (-84, 0, 0), OPEN)), "whip"), (0.66, KN, "drop"), hits=((0.185, 2.0), (0.6, 0.8)), stiff=1.5, go=0.18, free=0.36)  # fmt: skip
ball0 = to(aloft, root=(0, 0.36, -0.06), pelvis=(-4, 14, 0), lumbar=(-10, 8, 0), thorax=(-16, 16, 0), hl=palm(1, 0.30, 0.36, 2.60, (-200, 0, 0), "neck", (0.9, 0.2, 0.5)), hr=palm(-1, 0.30, 0.36, 2.56, (-200, 0, 0), "claw", (0.9, 0.2, 0.5)), fl=foot(1, 0.42, -0.42, 10), fr=foot(-1, 0.42, 0.34, 30, 10))
ball1 = to(sling1, root=(0, -0.36, -0.14), pelvis=(34, -6, 0), lumbar=(14, -4, 0), thorax=(20, -8, 0), jaw=42, ml=(-16, 24, -4), mr=(-16, 24, -4), hl=palm(1, 0.18, -1.80, 1.76, (-100, 0, 0), OPEN, (0.9, 0.2, 0.3)), hr=palm(-1, 0.18, -1.80, 1.72, (-100, 0, 0), OPEN, (0.9, 0.2, 0.3)), fl=foot(1, 0.42, -0.42, 10), fr=foot(-1, 0.42, 0.24, 20, 58))
fastball = Move(0.86, (0.0, HOLD), (0.25, ball0, "brake", 0.12), (0.36, ball1, "whip"), (0.48, to(ball1, root=(0, -0.38, -0.28), hl=palm(1, 0.20, -1.56, 0.96, (-60, 0, 0), OPEN), hr=palm(-1, 0.20, -1.56, 0.96, (-60, 0, 0), OPEN)), "brake"), (0.86, KN, "soft", 0.12), hits=((0.06, 0.6), (0.36, 2.4)), stiff=1.45, go=0.345, free=0.54)
apart = to(HOLD, root=(0, 0.18, -0.20), jaw=24, ml=(4, -16, -4), mr=(4, -16, -4), hl=palm(1, 1.14, -0.74, 1.86, (-84, 40, 0), "neck", (0.5, 0.6, 0.3)), hr=palm(-1, 1.14, -0.74, 1.86, (-84, 40, 0), "neck", (0.5, 0.6, 0.3)))
heads = Move(0.76, (0.0, HOLD), (0.17, apart, "brake"), (0.255, to(HOLD, root=(0, 0.02, -0.16), jaw=42, thorax=(8, 0, 0), ml=(-14, 26, 2), mr=(-14, 26, 2), hl=palm(1, 0.16, -1.08, 1.86, (-84, -14, 0), "neck", (0.95, 0.3, 0)), hr=palm(-1, 0.16, -1.08, 1.86, (-84, -14, 0), "neck", (0.95, 0.3, 0))), "whip"),
             (0.40, to(HOLD, root=(0, 0.06, -0.18), jaw=30, hl=palm(1, 0.40, -1.10, 1.70, (-84, 0, 0), OPEN), hr=palm(-1, 0.40, -1.10, 1.70, (-84, 0, 0), OPEN)), "soft"), (0.76, KN), hits=((0.255, 3.0),), stiff=1.5, go=0.27, free=0.44)  # fmt: skip
scorpion = Move(  # Hips up, the tail over its own head and down the other side
    0.80, (0.0, KN), (0.16, to(KN, root=(0, 0.22, -0.30), pelvis=(40, 0, 0), lumbar=(18, 0, 0), thorax=(14, 0, 0), gaze=(-10, 0, 0), jaw=12, tail=((-26, 0), (-14, 0), (-6, 0), (4, 0), (8, 0))), "brake"),
    (0.30, to(KN, root=(0, 0.10, -0.02), pelvis=(66, 0, 0), lumbar=(10, 0, 0), thorax=(4, 0, 0), gaze=(-4, 0, 0), jaw=36, hl=knuck(1, 0.52, -0.66, 14, 20), hr=knuck(-1, 0.50, -0.50, 16, 20), tail=((12, 0), (9, 0), (7, 0), (7, 0), (10, 0))), "whip"),
    (0.42, to(KN, root=(0, 0.14, -0.06), pelvis=(58, 0, 0), tail=((17, 0), (15, 0), (11, 0), (10, 0), (12, 0)), jaw=30), "brake"), (0.80, KN), parts={"tail": 3.4}, stiff=1.35, hits=((0.30, 1.4),), go=0.28, free=0.46,
)  # fmt: skip

# ------------------------------------------------------------------ a man as a tool

side0 = to(HOLD, root=(-0.10, 0.20, -0.22), pelvis=(10, 34, -4), lumbar=(4, 20, 0), thorax=(2, 34, -8), jaw=22, ml=(8, -14, -6), hl=palm(1, 1.20, -0.12, 1.36, (-60, 60, 30), "neck", (0.6, 0.7, 0.5)))
side1 = to(HOLD, root=(0.02, -0.12, -0.24), pelvis=(20, -4, 0), lumbar=(8, -4, 0), thorax=(8, -8, 2), jaw=34, ml=(-14, 24, 4), hl=palm(1, 0.30, -1.62, 1.22, (-88, 10, 60), "neck", (0.8, 0.2, 0.6)))
side2 = to(HOLD, root=(0.10, -0.04, -0.24), pelvis=(16, -34, 4), lumbar=(6, -22, 0), thorax=(6, -42, 8), jaw=30, ml=(-18, 30, 6), hl=palm(1, -0.80, -1.12, 1.26, (-80, -60, 60), "neck", (0.8, -0.1, 0.7)), hr=palm(-1, 1.0, 0.10, 1.20, (-30, 0, 0), "claw"))
club = Move(0.70, (0.0, HOLD), (0.13, side0, "brake"), (0.225, side1, "whip"), (0.31, side2, "brake"), (0.70, HOLD), hits=((0.22, 1.6),), stiff=1.4, hit=0.215, free=0.38)
club_back = Move(0.66, (0.0, side2), (0.10, to(side2, root=(0.10, 0.08, -0.26)), "brake"), (0.19, side1, "whip"), (0.28, side0, "brake"), (0.66, HOLD), hits=((0.19, 1.6),), stiff=1.4, hit=0.185, free=0.34)
choke_air = Move(0.30, (0.0, to(HOLD, fl=kick(1, 0.34, 0.34, 0.52, (34, 12, 0)), fr=kick(-1, 0.34, 0.52, 0.40, (48, 12, 0)))), (0.16, to(aloft, root=(0, 0.24, 0.16), hl=palm(1, 0.20, -0.62, 2.62, (-130, 0, 0), "neck", (0.9, 0.2, 0.2)), hr=palm(-1, 0.80, 0.0, 1.9, (-40, 0, 0), "claw"), fl=kick(1, 0.36, 0.42, 0.56, (50, 10, 0)), fr=kick(-1, 0.36, 0.50, 0.50, (50, 10, 0))), "brake"),
                 (0.30, to(AIR, root=(0, 0.10, 0.04), pelvis=(34, -8, 0), thorax=(10, -20, 4), gaze=(24, 0, 0), jaw=36, hl=palm(1, 0.14, -1.30, 1.34, (-80, 0, 0), "neck", (0.9, 0.2, 0.3)))), stiff=1.2)  # fmt: skip
choke_land = Move(0.74, (0.0, to(AIR, hl=palm(1, 0.14, -1.24, 0.90, (-60, 0, 0), "neck"))), (0.06, to(CROUCH, root=(0.02, 0.10, -0.40), thorax=(26, -18, 4), hl=palm(1, 0.14, -1.10, 0.22, (-30, 0, 0), "neck", (0.95, 0.2, 0.5)), hr=knuck(-1, 0.60, -0.50, 20, 8), gaze=(26, 6, 0), jaw=38), "whip"), (0.24, to(CROUCH, root=(0.02, 0.12, -0.46), thorax=(26, -18, 4), hl=palm(1, 0.14, -1.10, 0.20, (-30, 0, 0), "neck", (0.95, 0.2, 0.5)), gaze=(24, 6, 0), jaw=26), "brake"), (0.74, HOLD), hits=((0.055, 3.6),), stiff=1.3, hit=0.055, free=0.34)
over_tail = Move(0.56, (0.0, HOLD), (0.20, to(HOLD, root=(0.0, 0.10, -0.28), pelvis=(26, 40, 0), thorax=(8, 44, -6), gaze=(8, 40, 0), hl=palm(1, 0.90, 0.60, 1.10, (-20, 70, 0), "neck", (0.8, 0.4, 0.5)), tail=((-14, 14), (-12, 18), (-6, 18), (4, 12), (8, 8))), "brake"), (0.30, to(KN, root=(0, 0.20, -0.22), pelvis=(24, 26, 0), gaze=(8, 24, 0), hl=palm(1, 0.92, 0.36, 0.96, (-20, 60, 0), OPEN), tail=((-16, 6), (-10, 8), (-4, 8), (6, 6), (8, 4))), "soft"), (0.56, KN), stiff=1.3, parts={"tail": 2.4}, go=0.25, free=0.36)
from_tail = Move(0.50, (0.0, KN), (0.16, to(KN, root=(0, 0.20, -0.22), pelvis=(24, 28, 0), thorax=(10, 34, -4), gaze=(8, 28, 0), hl=palm(1, 0.92, 0.50, 1.00, (-20, 66, 0), OPEN), tail=((-14, 12), (-12, 16), (-6, 16), (4, 10), (8, 6))), "brake"), (0.24, to(KN, root=(0, 0.16, -0.22), pelvis=(20, 30, 0), thorax=(10, 34, -4), hl=palm(1, 0.92, 0.46, 1.06, (-20, 66, 0), "neck")), "soft"), (0.50, HOLD, "brake"), stiff=1.3, parts={"tail": 2.4}, go=0.22, free=0.34)
face = to(HOLD, root=(0.0, 0.02, -0.16), pelvis=(12, -4, 0), thorax=(8, -10, 0), gaze=(2, -10, -6), jaw=16, hl=palm(1, 0.26, -0.72, 1.92, (-88, 0, 0), "neck", (0.95, 0.4, -0.5)))
roar_face = Move(0.98, (0.0, HOLD), (0.20, face, "brake"), (0.30, to(face, gaze=(0, -6, -10), jaw=44, root=(0, -0.04, -0.16)), "whip"), (0.68, to(face, gaze=(2, -14, 8), jaw=40, root=(0.01, -0.04, -0.17))), (0.98, HOLD), hits=((0.30, 1.4),), stiff=1.2, hit=0.28, free=0.70)
drop = Move(0.40, (0.0, HOLD), (0.10, to(HOLD, hl=palm(1, 0.46, -1.0, 1.62, (-70, 20, 0), OPEN)), "drop"), (0.40, KN, "soft"), stiff=1.2, go=0.06, free=0.18)

# ------------------------------------------------------------------ what is done to it

stagger = Move(0.62, (0.0, KN), (0.07, to(KN, root=(0.06, 0.52, -0.22), pelvis=(4, -14, 4), lumbar=(2, -10, 0), thorax=(-6, -22, 8), gaze=(-16, 18, -14), jaw=26, hl=palm(1, 0.80, -0.50, 1.10, (-20, 20, 0), "claw"), fr=foot(-1, 0.44, 0.50, 20, 14)), "brake"),
               (0.26, to(KN, root=(0.04, 0.46, -0.30), pelvis=(16, -8, 2), thorax=(18, -10, 4), gaze=(18, 8, -8), jaw=14, fr=foot(-1, 0.44, 0.50, 20, 14)), "drop"), (0.62, KN, "soft"), hits=((0.02, 2.4), (0.24, 1.4)), stiff=1.2, free=0.40)  # fmt: skip
arm_down = Move(1.05, (0.0, KN), (0.10, to(KN, root=(0.14, 0.18, -0.34), pelvis=(26, 10, 12), thorax=(26, 12, 16), gaze=(16, -10, 10), jaw=30, hl=palm(1, 0.66, -0.56, 0.16, (70, 40, 0), "rest", (0.8, 0.8, 0)), ml=(6, 26, 10)), "drop"),
                (0.62, to(KN, root=(0.12, 0.20, -0.30), pelvis=(24, 8, 10), thorax=(24, 8, 13), gaze=(4, -6, 6), jaw=20, hl=palm(1, 0.64, -0.50, 0.18, (60, 40, 0), "rest", (0.8, 0.8, 0)), ml=(4, 22, 8))), (1.05, KN, "soft"), hits=((0.10, 2.2),), free=0.9)  # fmt: skip
leg_down = Move(1.05, (0.0, KN), (0.10, to(KN, root=(0.10, 0.42, -0.42), pelvis=(8, -8, 16), lumbar=(12, 0, -4), thorax=(18, 0, -6), gaze=(6, 8, 8), jaw=28, fl=kick(1, 0.40, 0.60, 0.19, (70, 20, 0), -30)), "drop"),
                (0.62, to(KN, root=(0.08, 0.40, -0.38), pelvis=(10, -6, 13), thorax=(18, 0, -4), jaw=18, fl=kick(1, 0.40, 0.56, 0.19, (66, 20, 0), -30))), (1.05, KN, "soft"), hits=((0.10, 2.0),), free=0.9)  # fmt: skip


def strain(s, p):
    a, b = sin(2 * pi * s * 4), sin(2 * pi * s * 9 + 1)
    p.root = p.root + V((0.010 * a, 0.006 * b, 0.006 * b))
    p.thorax = (p.thorax[0] + 1.0 * b, p.thorax[1] + 1.6 * a, p.thorax[2])
    p.gaze = turn(1.2 * b, 2.0 * a, 0) @ p.gaze


gripped = to(HOLD, root=(0.0, 0.06, -0.24), pelvis=(16, 0, 0), lumbar=(8, 0, 0), thorax=(10, 0, 0), gaze=(4, 0, 0), jaw=30, hl=palm(1, 0.30, -0.96, 1.62, (-84, -10, 0), "neck", (0.95, 0.4, -0.3)), hr=palm(-1, 0.30, -0.96, 1.52, (-84, -10, 0), "neck", (0.95, 0.4, -0.3)))
grapple = Move(0.9, (0.0, gripped), (0.45, to(gripped, root=(0.03, 0.02, -0.26), gaze=(6, 5, 4), jaw=38)), loop=True, wave=strain)
cooked = to(KN, root=(0.0, 0.44, -0.52), pelvis=(30, 4, 4), lumbar=(28, 0, 0), thorax=(30, 4, 6), gaze=(52, 8, 6), jaw=22, hl=palm(1, 0.62, -0.62, 0.13, (62, 30, 0), "rest", (0.8, 0.8, 0)), hr=palm(-1, 0.56, -0.44, 0.13, (66, 24, 0), "rest", (0.8, 0.8, 0)),
            fl=foot(1, 0.46, 0.04, 26), fr=foot(-1, 0.44, 0.30, 26, 16), tail=((-14, 4), (-10, 10), (0, 16), (6, 12), (2, 6)), ml=(4, 16, 8), mr=(4, 16, 8))  # fmt: skip
burnout = Move(  # It seizes, it shakes, and the power goes out from the head down
    2.5, (0.0, KN), (0.10, to(KN, root=(0, 0.36, -0.10), pelvis=(8, 0, 0), thorax=(-8, 0, 0), gaze=(-30, 10, 10), jaw=36, hl=palm(1, 0.7, -0.5, 0.7, (-10, 20, 0), "claw"), hr=palm(-1, 0.7, -0.44, 0.7, (-10, 20, 0), "claw")), "brake"),
    (0.55, to(KN, root=(0.03, 0.36, -0.16), pelvis=(12, 4, 2), thorax=(4, 8, 4), gaze=(-20, -14, -10), jaw=30)), (0.95, to(KN, root=(-0.04, 0.38, -0.26), thorax=(18, -6, -4), gaze=(14, 12, 8), jaw=14)),
    (1.35, to(cooked, root=(0.02, 0.42, -0.42), gaze=(34, 0, 0)), "drop"), (1.62, cooked, "drop"), (2.5, to(cooked, gaze=(56, 9, 7), jaw=26)),
    hits=((0.02, 2.0), (0.30, 1.2), (0.62, 1.4), (1.35, 3.0), (1.62, 1.2)), stiff=0.9, down=1.35, dark=1.62,
)  # fmt: skip
wreck = Pose(  # On its side, one arm under it
    root=V((-0.10, 0.10, -0.62)), pelvis=turn(24, 10, 74), lumbar=(10, 0, 4), thorax=(12, 6, 6), gaze=turn(20, 24, 62), jaw=24, mantle=both((0, 10, 8), (0, 22, 10)),
    hand=both(palm(1, 0.30, -0.86, 0.12, (80, 10, 20), "rest", (0.6, 0.5, 0.8)), palm(-1, 0.86, -0.92, 0.12, (90, 0, 0), "rest", (0.3, 0.9, 0.3))),
    foot=both(kick(1, 0.08, -0.40, 0.24, (30, 0, 60), 10, (0.3, -1, 0.6)), kick(-1, 0.44, 0.46, 0.10, (70, 0, 60), 10, (0.3, -1, 0.2))), tail=tail((0, 10), (0, 16), (0, 14), (0, 10), (0, 6)),
)  # fmt: skip
death = Move(1.9, (0.0, KN), (0.10, to(KN, root=(0.04, 0.50, -0.06), pelvis=(-2, -10, 0), thorax=(-14, -14, 0), gaze=(-34, 12, 0), jaw=40, hl=palm(1, 0.9, -0.3, 1.3, (-20, 30, 0), "claw"), hr=palm(-1, 0.9, -0.3, 1.4, (-20, 30, 0), "claw")), "brake"),
             (0.55, to(UP, root=(0.0, 0.40, -0.26), pelvis=(4, 10, 14), thorax=(6, 14, 12), gaze=(10, 20, 24), jaw=30, hr=palm(-1, 0.8, -0.3, 0.9, (-10, 0, 0), "rest"), hl=palm(1, 0.7, -0.4, 1.0, (-10, 0, 0), "rest"))),
             (0.95, wreck, "whip"), (1.9, wreck), hits=((0.0, 3.0), (0.95, 3.4)), stiff=0.9, down=0.93)  # fmt: skip

# ------------------------------------------------------------------ executions. What each hand holds is in data/enemies/hk50/

GRIP = "neck"
# Wishbone: a leg in each hand, upside down, and then there are two of him
legs_low = to(HOLD, root=(0, 0.10, -0.30), pelvis=(26, 0, 0), lumbar=(10, 0, 0), thorax=(12, 0, 0), gaze=(8, 0, 0), jaw=16, hl=palm(1, 0.30, -1.10, 1.00, (-70, 0, 0), GRIP, (0.9, 0.3, 0)), hr=palm(-1, 0.30, -1.10, 1.00, (-70, 0, 0), GRIP, (0.9, 0.3, 0)))
legs_up = to(HOLD, root=(0, 0.16, -0.06), pelvis=(2, 0, 0), lumbar=(-4, 0, 0), thorax=(-6, 0, 0), gaze=(8, 0, 0), jaw=26, hl=palm(1, 0.26, -0.96, 2.30, (-110, 0, 0), GRIP, (0.9, 0.3, 0.2)), hr=palm(-1, 0.26, -0.96, 2.30, (-110, 0, 0), GRIP, (0.9, 0.3, 0.2)))
split_ = to(legs_up, root=(0, 0.18, -0.12), thorax=(-12, 0, 0), jaw=44, gaze=(-4, 0, 0), ml=(8, -14, -10), mr=(8, -14, -10), hl=palm(1, 1.30, -0.44, 2.10, (-90, 40, 0), GRIP, (0.5, 0.6, 0.4)), hr=palm(-1, 1.30, -0.44, 2.10, (-90, 40, 0), GRIP, (0.5, 0.6, 0.4)))
wishbone = Move(2.35, (0.0, HOLD), (0.26, legs_low, "drop"), (0.62, legs_up, "brake"), (0.98, to(legs_up, hl=palm(1, 0.44, -0.92, 2.28, (-110, 10, 0), GRIP, (0.9, 0.3, 0.2)), hr=palm(-1, 0.44, -0.92, 2.28, (-110, 10, 0), GRIP, (0.9, 0.3, 0.2)), jaw=34)), (1.14, split_, "whip"),
                (1.60, to(split_, gaze=(-10, 8, -6), jaw=38)), (2.35, KN, "drop", 0.2), hits=((0.30, 0.8), (1.14, 2.0), (2.2, 1.0)), stiff=1.2, take=0.26, hit=1.12, go=1.55, free=2.0)  # fmt: skip
# Skullcap: held up by the neck, the other hand over the top of his skull, a quarter turn and up
cap = to(HOLD, root=(0.02, 0.06, -0.12), thorax=(4, -4, 0), jaw=20, mr=(-8, 16, -10), hr=palm(-1, -0.20, -0.96, 2.22, (-150, 0, 0), GRIP, (0.95, 0.2, 0.5)))
twist = to(cap, root=(0.0, 0.04, -0.14), thorax=(6, 8, -4), jaw=30, hr=palm(-1, -0.20, -0.96, 2.22, (-150, 60, 0), GRIP, (0.9, 0.5, 0.4)))
pull = to(cap, root=(0.02, 0.14, -0.02), pelvis=(2, -8, 0), thorax=(-8, -14, 6), gaze=(-10, 6, -4), jaw=42, mr=(4, -12, -20), hr=palm(-1, 0.44, -0.52, 2.78, (-170, 60, 0), GRIP, (0.8, 0.5, 0.4)))
skullcap = Move(2.3, (0.0, HOLD), (0.30, cap, "brake"), (0.56, cap), (0.70, twist, "whip"), (0.92, twist), (1.08, pull, "whip"), (1.55, to(pull, gaze=(-4, 16, -8), jaw=26, hr=palm(-1, 0.46, -0.72, 2.40, (-140, 40, 0), GRIP, (0.8, 0.5, 0.2)))),
                (1.70, to(pull, gaze=(-2, 18, -8), jaw=40, hr=palm(-1, 0.46, -0.72, 2.36, (-140, 40, 0), "fist", (0.8, 0.5, 0.2))), "whip"), (2.3, KN, "drop", 0.2), hits=((0.70, 1.2), (1.08, 1.6), (1.70, 1.0)), stiff=1.3, take=0.28, crack=0.68, hit=1.05, pop=1.68, free=1.95)  # fmt: skip
# Rag doll: by one ankle, over its head to one side, then the other, then the first again
up_l = to(HOLD, root=(-0.04, 0.24, -0.04), pelvis=(-2, 10, -4), lumbar=(-6, 6, 0), thorax=(-10, 10, -6), gaze=(10, 0, 0), jaw=26, ml=(6, -12, -18), hl=palm(1, 0.30, -0.10, 2.76, (-165, 0, 0), GRIP, (0.9, 0.3, 0.3)), hr=palm(-1, 0.86, -0.20, 1.40, (-40, 0, 0), "claw"))
side = lambda s: to(down, root=(0.06 * s, 0.10, -0.34), pelvis=(38, 16 * s, 4 * s), lumbar=(20, 8 * s, 0), thorax=(20, 14 * s, 2 * s), gaze=(12, 8 * s, 0), jaw=38, hl=palm(1, 0.86 * s if s > 0 else -0.60, -1.00, 0.34, (-20, 0, 0), GRIP, (0.9, 0.2, 0.4)), hr=palm(-1, 0.80, -0.10, 0.9, (-20, 0, 0), "claw"))  # noqa: E731
ragdoll = Move(2.5, (0.0, HOLD), (0.22, legs_low, "drop"), (0.44, up_l, "brake"), (0.58, side(1), "whip"), (0.86, up_l, "brake"), (1.00, side(-1), "whip"), (1.28, up_l, "brake"), (1.42, side(1), "whip"), (1.70, to(up_l, thorax=(-14, 22, -6), hl=palm(1, 0.80, 0.30, 2.40, (-150, 30, 0), GRIP, (0.9, 0.3, 0.3))), "brake"), (1.84, sling1, "whip"),
               (2.5, KN, "soft", 0.12), hits=((0.58, 3.0), (1.00, 3.0), (1.42, 3.4), (1.84, 1.4)), stiff=1.35, take=0.24, hit=0.575, hit2=0.995, hit3=1.415, go=1.82, free=2.1)  # fmt: skip
# Drum solo: on his back on the floor, one hand on his throat, then both fists
kneel = to(CROUCH, root=(0, 0.16, -0.40), pelvis=(34, 0, 0), thorax=(16, 0, 0), gaze=(22, 0, 0), jaw=30, hl=palm(1, 0.22, -0.92, 0.36, (-20, 0, 0), GRIP, (0.95, 0.3, 0.4)), hr=palm(-1, 0.60, -0.40, 1.60, (-60, 0, 0), "fist", (0.9, 0.5, 0.4)))
drum_l = to(kneel, root=(0.02, 0.12, -0.38), thorax=(20, 10, -4), hl=palm(1, 0.50, -0.50, 1.76, (-90, 0, 0), "fist", (0.9, 0.5, 0.4)), hr=palm(-1, 0.02, -1.00, 0.30, (-14, 0, 0), "fist", (0.95, 0.2, 0.4)), jaw=36)
drum_r = to(kneel, root=(-0.02, 0.12, -0.38), thorax=(20, -10, 4), hr=palm(-1, 0.50, -0.50, 1.76, (-90, 0, 0), "fist", (0.9, 0.5, 0.4)), hl=palm(1, 0.02, -1.00, 0.30, (-14, 0, 0), "fist", (0.95, 0.2, 0.4)), jaw=36)
beats = [0.62 + 0.105 * i for i in range(8)]
drum = Move(2.5, (0.0, HOLD), (0.16, aloft, "brake"), (0.30, kneel, "whip"), (0.50, kneel), *[(b, drum_l if i % 2 == 0 else drum_r, "whip") for i, b in enumerate(beats)], (1.62, to(over, root=(0, 0.26, -0.10)), "brake"), (1.74, to(down, hl=palm(1, 0.12, -1.02, 0.22, (-6, 4, 0), "fist"), hr=palm(-1, 0.12, -1.02, 0.22, (-6, 4, 0), "fist")), "whip"), (2.5, KN, "soft"),
            hits=((0.30, 2.4), *[(b, 1.0) for b in beats], (1.74, 4.0)), stiff=1.5, parts={"arm": 1.5}, slam=0.29, hit=beats[0], hit2=beats[1], hit3=beats[2], hit4=beats[3], hit5=beats[4], hit6=beats[5], hit7=beats[6], hit8=beats[7], end=1.73, free=2.1)  # fmt: skip
# Hood ornament: into the wall by the throat, and a fist through him to keep him there
press = to(drive1, root=(0, -0.10, -0.12), pelvis=(22, 0, 0), thorax=(10, 6, 0), gaze=(4, 0, 0), jaw=26, hl=palm(1, 0.16, -1.46, 1.74, (-90, 0, 0), GRIP, (0.9, 0.3, -0.3)), hr=palm(-1, 0.80, 0.30, 1.60, (-60, -10, 0), "fist", (0.8, 0.7, 0.4)), mr=(8, -18, -8))
through = to(press, root=(0, -0.30, -0.16), pelvis=(28, 14, 0), thorax=(12, 30, -8), jaw=42, mr=(-18, 28, 4), hr=palm(-1, -0.06, -1.62, 1.42, (-90, 4, 0), "fist", (0.9, 0.4, -0.2)))
ornament = Move(2.2, (0.0, HOLD), (0.12, drive0, "brake"), (0.22, press, "whip"), (0.72, to(press, gaze=(2, 12, -8), jaw=18)), (0.86, to(press, root=(0.04, 0.02, -0.14), thorax=(4, -14, 4))), (0.95, through, "whip"), (1.45, to(through, gaze=(0, -10, 8), jaw=30)), (1.62, to(press, root=(0, 0.10, -0.14), hr=palm(-1, 0.40, -0.70, 1.30, (-60, 0, 0), "fist"), hl=palm(1, 0.40, -1.10, 1.60, (-80, 0, 0), OPEN))), (2.2, KN, "drop"),
                hits=((0.22, 2.6), (0.95, 3.4)), stiff=1.45, slam=0.215, hit=0.94, go=1.50, free=1.85)  # fmt: skip
# Headhunter: let go of, and hit before he's fallen an inch
headhunter = Move(1.7, (0.0, HOLD), (0.30, blast_hold, "brake"), (0.52, to(blast_hold, jaw=26)), (0.62, to(jaw1, root=(-0.06, -0.26, -0.16), thorax=(10, 44, -8), jaw=44, hr=palm(-1, -0.16, -1.66, 1.98, (-90, 14, 0), "fist", (0.9, 0.2, 0.1)), hl=palm(1, 0.56, -0.90, 1.80, (-80, 10, 0), GRIP)), "whip"),
                  (0.74, to(jaw1, root=(-0.10, -0.26, -0.20), thorax=(14, 60, -10), hr=palm(-1, -0.80, -1.10, 1.70, (-60, 60, 0), "fist", (0.9, 0.2, 0.3)), hl=palm(1, 0.56, -0.86, 1.80, (-80, 10, 0), GRIP)), "brake"), (1.10, to(HOLD, gaze=(6, -16, 8), jaw=20)), (1.7, KN, "drop"), hits=((0.62, 3.0),), stiff=1.5, hit=0.615, go=1.20, free=1.40)  # fmt: skip
# The hanging: the tail has him by the neck, over its own head, where it can look at him
hang = to(UP, root=(0, 0.06, -0.14), pelvis=(22, 6, 0), lumbar=(4, 12, 0), thorax=(2, 30, -4), gaze=(-6, 74, 0), jaw=20, tail=((24, 8), (18, 12), (4, 8), (-2, 2), (-6, 0)))
hanging = Move(1.9, (0.0, KN), (0.34, hang, "brake"), (0.80, to(hang, gaze=(-12, 80, -8), jaw=30)), (0.92, to(hang, root=(0, 0.10, -0.20), tail=((26, 8), (22, 12), (10, 8), (0, 2), (-22, 0)), jaw=44), "whip"), (1.25, to(hang, gaze=(-2, 66, 8), jaw=30)), (1.9, KN, "drop", 0.15),
               hits=((0.92, 1.4), (1.75, 0.8)), parts={"tail": 2.6}, stiff=1.2, crack=0.91, hit=0.92, go=1.22, free=1.5)  # fmt: skip

# ------------------------------------------------------------------ with a man, moving


class Haul:
    """A gait on three limbs, the man out in front in the left hand."""

    loop = True

    def __init__(self, g, at, lean):
        self.stride, self.at, self.lean = gait.Stride(g), at, lean
        self.length, self.marks = g.period, {}

    def pose(self, s):
        p = self.stride.pose(s)
        sag = self.stride.at(self.stride.nod, s)
        p.hand[".L"] = Limb(V(self.at) + V((0.02 * sin(2 * pi * s), 0, 0.05 * sag)), turn(-84, 0, 0), V((0.85, 0.2, -0.6)), motion.GRIPS["neck"], True)
        p.mantle[".L"] = (-10, 12, -8)
        p.thorax = (p.thorax[0] + self.lean, p.thorax[1] - 10, p.thorax[2])
        return p


hold_walk = Haul(
    gait.replace(gait.LOPE, period=0.58, speed=5.0, hands=(0.02, 0.0), feet=(0.55, 0.05), foot_duty=0.36, hand_duty=0.36, pitch=8, bend=(8, 8), root=(0, 0.16, -0.12), hand_at=(0.52, -0.50), bob=1.8, roll=2.0, brow=2, foot_at=(0.42, 0.04)),
    (0.30, -1.02, 1.84), -2,
)  # fmt: skip
hold_run = Haul(
    gait.replace(gait.GALLOP, period=0.60, speed=11.0, hands=(0.03, 0.0), feet=(0.46, 0.56), hand_duty=0.22, foot_duty=0.17, pitch=24, rock=0.6, curl=((0, -4), (0.3, 8), (0.5, 12), (0.8, -5))),
    (0.20, -1.36, 1.44), 0,
)  # fmt: skip

LIBRARY = {n: Loop(gait.Stride(g)) for n, g in (("Stalk", gait.STALK), ("Lope", gait.LOPE), ("Gallop", gait.GALLOP))}
LIBRARY |= {
    "Idle": idle, "TurnL": turn_l, "Start": start, "Skid": skid,
    "Jump": jump, "Fall": fall, "Land": land, "LandHard": land_hard, "Coil": coil, "Leap": leap, "LeapAir": leap_air, "Superman": superman, "SupermanHit": superman_hit, "Dive": slam_dive,
    "PunchR": punch_r, "PunchL": punch_l, "PunchBoth": punch_both, "HaymakerWind": haymaker_wind, "HaymakerHold": haymaker_hold, "Haymaker": haymaker,
    "SlamWind": slam_wind, "SlamHold": slam_hold, "Slam": slam, "Backhand": backhand, "Dash": dash, "Lash": lash, "Roar": roar, "RoarQuick": roar_quick,
    "Grab": grab, "GrabMiss": grab_miss, "Hold": hold, "HoldWalk": hold_walk, "HoldRun": hold_run, "HoldGut": hold_gut, "HoldJaw": hold_jaw, "HoldWind": hold_wind, "HoldWindLoop": hold_wind_loop, "HoldBlast": hold_blast,
    "Hurl": hurl, "Crush": crush, "Discus": discus, "Bowl": bowl, "Sky": sky, "Spike": spike, "Edge": edge, "Fastball": fastball, "Heads": heads, "Scorpion": scorpion,
    "Club": club, "ClubBack": club_back, "ChokeAir": choke_air, "ChokeLand": choke_land, "ToTail": over_tail, "FromTail": from_tail, "RoarFace": roar_face, "Drop": drop,
    "Stagger": stagger, "ArmDown": arm_down, "LegDown": leg_down, "Grapple": grapple, "Burnout": burnout, "Death": death,
    "Wishbone": wishbone, "Skullcap": skullcap, "Ragdoll": ragdoll, "Drum": drum, "Ornament": ornament, "Headhunter": headhunter, "Hanging": hanging,
}  # fmt: skip


class Mirror:
    """A clip seen in a mirror."""

    def __init__(self, clip):
        self.clip, self.loop, self.length, self.marks = clip, clip.loop, clip.length, clip.marks

    def pose(self, s):
        return flip(self.clip.pose(s))


LIBRARY["TurnR"] = Mirror(turn_l)
