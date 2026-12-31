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

# Key the point the player sees close on the victim. HK50.grasp() is the
# midpoint of two finger joints, about 20 cm from the wrist. In particular
# when twisting a grip we need the wrist to orbit that point.
def grip_offsets():
    rest = motion.Rest(sketch.joints())
    offsets = {}
    for grip in motion.GRIPS:
        pose = to(HOLD, hl=palm(1, 0.5, -1, 1.5, (0, 0, 0), grip))
        _, p = motion.solve(rest, pose, True)
        offsets[grip] = (p["Middle2.L"] + p["Thumb2.L"]) * 0.5 - p["Claw.L"]
    return offsets


OFFSETS = grip_offsets()


def grasp(s, x, y, z, turns, grip="neck", pole=(0.9, 0.2, -0.3)):
    hand = palm(s, x, y, z, turns, grip, pole)
    offset = OFFSETS[grip]
    hand.at -= hand.turn @ V((s * offset.x, offset.y, offset.z))
    return hand


# The two ankle catches share the neck toss. Drive up, open at the
# top, then fold down under the turning body with the fingers spread.
scoop = to(
    HOLD, root=(0.07, 0.06, -0.25), pelvis=(18, -6, 3), lumbar=(9, -8, 0), thorax=(6, -12, 5),
    hl=grasp(1, 0.19, -1.11, 1.55, (-75, -8, 14)), hr=palm(-1, 0.65, -0.64, 0.88, (-44, 0, 0)),
    gaze=(18, 2, 5), jaw=8,
)
cast = to(
    HOLD, root=(0, -0.05, -0.10), pelvis=(7, -9, 2), lumbar=(3, -6, 0), thorax=(-2, -5, 0),
    ml=(-12, 14, -12), mr=(-12, 18, -2), gaze=(-9, 0, 2), jaw=23,
    hl=grasp(1, 0.11, -1.42, 2.07, (-95, -8, 12)), hr=palm(-1, 0.38, -0.89, 0.99, (-72, -8, 14), OPEN),
)
catch = to(
    HOLD, root=(0, 0.08, -0.30), pelvis=(27, 0, 0), lumbar=(12, -2, 0), thorax=(12, -5, 2),
    gaze=(26, 0, -2), jaw=16, ml=(-10, 14, 2), mr=(-10, 14, 2), fr=foot(-1, 0.52, 0.05, 28),
    hl=grasp(1, 0.16, -1.31, 1.18, (-65, -12, 16)), hr=grasp(-1, 0.16, -1.31, 1.14, (-68, -10, 18)),
)
toss = [
    (0.0, HOLD), (0.10, scoop), (0.20, cast, "drop"),
    (0.27, to(cast, hl=palm(1, 0.41, -1.29, 2.13, (-113, -6, 8), OPEN, (1, 0, -0.4)), gaze=(2, -6, 5)), "brake"),
    (0.38, to(catch, root=(0, 0.06, -0.22), gaze=(20, 0, 4),
              hl=palm(1, 0.46, -1.0, 1.44, (-80, -8, 18), OPEN), hr=palm(-1, 0.32, -1.05, 1.08, (-70, 0, 12), OPEN)), "even"),
]


def pivot(heel):
    # Direct ankle keys let the heel rise about the ball of the foot
    # without the automatic step between different planted poses.
    leg = foot(-1, 0.42, 0.16, 34, heel)
    leg.at -= leg.turn @ acting.BALL[".R"]
    leg.direct = True
    return leg


# Wishbone. Lift with the legs. The elbows cock twice against resistance
# before it gives, then run out to their stops. A second flick throws both away.
def ankles(x, y, z, yaw, pitch, grip="neck"):
    def hand(side):
        return grasp(side, x, y, z + side * 0.03, (pitch, yaw, 18), grip, (0.88, 0.46, -0.24))
    return both(hand(1), hand(-1))


hoist = to(
    catch, root=(0, 0.01, -0.10), pelvis=(6, 0, 0), lumbar=(2, -3, 0), thorax=(-3, -3, -2),
    ml=(-14, 8, -14), mr=(-10, 10, -12), hand=ankles(0.23, -1.06, 2.51, -10, -114),
    gaze=(-6, -5, 3), jaw=28, tail=((10, 0), (4, 6), (0, 9), (14, 9), (16, 4)),
)
strain_legs = to(
    hoist, root=(0.04, 0.08, -0.20), pelvis=(10, -3, 2), lumbar=(4, -3, 0), thorax=(0, 1, 4),
    ml=(-12, 22, -8), mr=(-12, 22, -8), hand=ankles(0.47, -1.23, 2.16, 4, -94), gaze=(8, 6, -7), jaw=12,
)
split_ = to(
    hoist, root=(-0.03, 0.06, -0.10), pelvis=(3, 4, 0), lumbar=(-7, 2, -2), thorax=(-13, 2, -5),
    gaze=(-16, 4, -5), jaw=44, ml=(2, -20, -14), mr=(4, -22, -14),
    hand=ankles(1.47, -0.42, 2.09, 58, -99), tail=((16, -2), (3, 4), (-4, 12), (5, 14), (24, 4)),
)
wrench = to(
    strain_legs, root=(0.03, 0.04, -0.26), pelvis=(14, 6, -4), lumbar=(5, 3, 0), thorax=(5, 7, -2),
    hand=ankles(1.05, -0.84, 1.54, 30, -66), gaze=(18, 24, 6), jaw=21,
)
wishbone = Move(
    2.50, *toss, (0.45, catch, "even"),
    (0.54, to(catch, root=(0.02, 0.12, -0.38), hand=ankles(0.17, -1.30, 1.07, -10, -58), jaw=7), "brake"),
    (0.71, to(hoist, root=(-0.04, 0.03, -0.15), thorax=(5, -8, 0), hand=ankles(0.18, -1.43, 1.90, -8, -88)), "drop"),
    (0.85, hoist, "brake"),
    (1.02, to(strain_legs, hand=ankles(0.39, -1.17, 2.27, 0, -102), jaw=8)),
    (1.15, strain_legs, "drop"),
    (1.23, to(strain_legs, hand=ankles(0.45, -1.20, 2.20, 4, -100), jaw=15), "brake"),
    (1.30, to(strain_legs, root=(0.01, 0.08, -0.18), hand=ankles(0.53, -1.18, 2.25, 8, -101), jaw=24), "drop"),
    (1.35, to(hoist, hand=ankles(0.67, -1.12, 2.32, 15, -104), jaw=33), "even"),
    (1.45, to(split_, hand=ankles(1.34, -0.70, 2.23, 44, -100)), "even"),
    (1.52, split_, "brake"),
    (1.62, to(split_, root=(-0.03, 0.06, -0.14), gaze=(-4, 18, -2), hand=ankles(1.36, -0.53, 1.94, 51, -86)), "brake"),
    (1.74, wrench),
    (1.85, to(split_, hand=ankles(1.39, -0.68, 1.90, 49, -88), gaze=(2, 26, -8), jaw=34), "drop"),
    (1.94, to(split_, hand=ankles(1.56, -0.31, 2.03, 60, -95, OPEN), gaze=(4, 32, -8)), "brake"),
    (2.17, to(catch, fl=KN.foot[".L"], hand=ankles(0.94, -0.43, 0.81, 22, -30, "claw"), gaze=(14, 16, -2))),
    (2.36, to(KN, root=(0, 0.30, -0.21)), "drop"), (2.50, KN, "brake"),
    hits=((0.45, 0.9), (1.15, 0.5), (1.37, 1.6), (2.36, 1.1)), stiff=1.08,
    flip=0.20, take=0.45, lift=0.85, hit=1.35, go=1.85, free=2.35,
)  # fmt: skip


# Skullcap. The right palm comes down on the crown. Corkscrew against
# the left hand, squat under the load, and separate the hands vertically.
def skull(x, y, z, yaw):
    return both(
        grasp(1, x, y, z, (-78, -6, 18)),
        grasp(-1, -x, y, z + 0.22, (-71, yaw, -10), pole=(0.94, 0.14, 0.68)),
    )


cap = to(
    HOLD, root=(-0.03, -0.03, -0.15), pelvis=(9, 4, 0), lumbar=(7, 5, 2), thorax=(3, 3, 3),
    gaze=(-4, 7, 5), jaw=13, ml=(-4, 19, 0), mr=(-10, 18, -12), hand=skull(0.05, -1.18, 1.86, 10),
)
twist = to(
    cap, root=(0.06, -0.10, -0.24), pelvis=(14, 10, 5), lumbar=(8, 9, 0), thorax=(4, 14, 4),
    gaze=(6, 0, -6), jaw=34, ml=(2, 23, 5), mr=(-8, 24, -16), hand=skull(0.13, -1.21, 1.68, -72),
)
pull = to(
    HOLD, root=(-0.08, 0.04, -0.10), pelvis=(3, -6, 4), lumbar=(-2, -8, 3), thorax=(-8, -7, 7),
    ml=(-8, 18, 2), mr=(2, -14, -18), gaze=(-30, -20, 9), jaw=44,
    hl=grasp(1, 0.29, -1.12, 1.40, (-64, 6, 6)),
    hr=grasp(-1, 0.62, -0.66, 3.04, (-132, -46, -8), pole=(0.9, 0.2, 0.22)),
)
inspect = to(
    HOLD, root=(0.04, 0.01, -0.19), pelvis=(12, -7, 0), lumbar=(6, -5, 0), thorax=(1, -4, -2),
    gaze=(-9, -28, 12), jaw=13, ml=(-10, 12, 0), mr=(-10, 4, -6),
    hl=grasp(1, 0.45, -1.19, 1.50, (-70, 12, 8)), hr=grasp(-1, 0.43, -1.05, 2.12, (-104, -10, 24)),
)
skullcap = Move(
    2.50, (0.0, HOLD),
    (0.16, to(HOLD, root=(-0.08, 0.03, -0.20), gaze=(6, 12, -4), jaw=20,
              hl=grasp(1, 0.10, -1.16, 1.78, (-76, -6, 6)), hr=palm(-1, 0.92, -0.66, 1.94, (-88, 8, 0), "claw", (1, 0.2, 0.35)))),
    (0.31, to(cap, gaze=(-8, 4, -8), hr=palm(-1, 0.32, -0.91, 2.41, (-89, -22, -10), OPEN, (0.95, 0.16, 0.6))), "brake"),
    (0.40, cap, "drop"),
    (0.48, to(cap, root=(-0.02, -0.05, -0.20), hand=skull(0.04, -1.16, 1.79, 13), jaw=18), "brake"),
    (0.67, to(cap, thorax=(2, -8, 0), gaze=(0, -3, 10), jaw=8, hand=skull(0.01, -1.18, 1.84, 15))),
    (0.80, twist, "drop"),
    (0.87, to(twist, hand=skull(0.15, -1.20, 1.69, -78), thorax=(6, 20, 4)), "brake"),
    (1.07, to(twist, root=(0.02, -0.03, -0.29), hand=skull(0.08, -1.18, 1.57, -66), thorax=(4, 5, 2), jaw=11, gaze=(12, -6, 4))),
    (1.15, to(cap, hand=skull(0.05, -1.14, 1.75, -62), jaw=26), "drop"),
    (1.25, to(pull, hr=grasp(-1, 0.43, -1.03, 2.76, (-113, -51, 4), pole=(0.94, 0.14, 0.48))), "even"),
    (1.33, pull, "brake"),
    (1.50, to(pull, root=(-0.05, 0.02, -0.14), jaw=25, gaze=(-22, -32, 2),
              hr=grasp(-1, 0.57, -0.77, 2.78, (-117, -28, 10))), "brake"),
    (1.72, inspect),
    (1.84, to(inspect, gaze=(-4, -19, -7), jaw=23, hr=grasp(-1, 0.37, -1.02, 2.08, (-98, -6, 28)))),
    (1.91, to(inspect, root=(0.02, -0.03, -0.23), jaw=36, hr=grasp(-1, 0.39, -1.05, 1.98, (-84, -2, 42), "fist")), "drop"),
    (2.06, to(inspect, fl=KN.foot[".L"], gaze=(9, -20, -4), jaw=18, hl=palm(1, 0.70, -0.89, 1.27, (-60, 20, 8), OPEN),
              hr=palm(-1, 0.52, -0.86, 1.76, (-74, 0, 22), "fist")), "brake"),
    (2.36, to(KN, root=(0.02, 0.30, -0.20), gaze=(20, 6, 4)), "drop"), (2.50, KN),
    hits=((0.40, 0.6), (0.80, 1.2), (1.17, 1.4), (1.90, 1.1), (2.36, 1.2)),
    stiff=1.12, take=0.40, crack=0.80, hit=1.15, pop=1.90, free=2.35,
)  # fmt: skip


# Rag doll. One claw does the work, the other checks the rotation. Take
# a different path up from the one down. Let the hips run on past each
# impact while the ankle stays put, before reversing the load.
def swing(x, y, z, pitch, yaw):
    return grasp(1, x, y, z, (pitch, yaw, 12), pole=(0.9, 0.4, -0.1))


single = to(
    catch, hl=swing(0.09, -1.34, 1.18, -68, -10), hr=palm(-1, 0.67, -0.82, 1.10, (-54, 2, 8)),
)
upswing = to(
    single, root=(-0.06, 0.01, -0.11), pelvis=(8, 5, 0), lumbar=(0, -3, 0), thorax=(-6, -9, -5),
    ml=(-8, 8, -18), mr=(4, -8, 6), gaze=(6, 18, -6), jaw=22,
    hl=swing(0.25, -0.85, 2.85, -143, -10), hr=palm(-1, 0.97, -0.52, 1.12, (-42, 10, 6), "claw"),
    tail=((8, -4), (1, 3), (-5, 10), (12, 14), (19, 4)),
)
left_arc = to(
    upswing, root=(0.06, -0.04, -0.21), pelvis=(27, 14, 6), lumbar=(10, 8, 2), thorax=(9, 5, 8),
    ml=(-10, 12, -8), gaze=(23, 28, 6), jaw=30,
    hl=swing(1.17, -1.12, 1.88, -82, 26), hr=palm(-1, 0.91, -0.62, 0.91, (-28, -4, 4), "fist"),
)
left_floor = to(
    left_arc, root=(0.13, 0.02, -0.36), pelvis=(33, 16, 8), lumbar=(14, 6, 0), thorax=(14, 10, 6),
    gaze=(37, 36, 7), jaw=38, ml=(-6, 18, 4), mr=(8, -10, -4),
    hl=swing(1.07, -1.00, 0.28, -20, 24), hr=palm(-1, 0.88, -0.58, 0.60, (-16, -2, 4), "fist"),
    tail=((-6, -9), (-6, -2), (-6, 12), (8, 14), (16, 6)),
)
right_arc = to(
    upswing, root=(-0.08, -0.05, -0.20), pelvis=(21, -17, -5), lumbar=(9, -13, 0), thorax=(7, -12, 1),
    gaze=(18, -26, -4), jaw=30, ml=(-10, 18, -10),
    hl=swing(-0.44, -1.52, 1.90, -85, -42), hr=palm(-1, 1.08, -0.13, 1.36, (-56, 14, 4), "claw"),
)
right_floor = to(
    right_arc, root=(-0.13, 0.00, -0.35), pelvis=(32, -15, -7), lumbar=(13, -12, 0), thorax=(15, -18, 4),
    gaze=(38, -39, -5), jaw=38, ml=(-12, 22, 4),
    hl=swing(-0.71, -1.24, 0.27, -24, -32), hr=palm(-1, 1.14, 0.03, 1.03, (-27, 18, 6), "fist"),
    tail=((-8, 9), (-6, 6), (-4, -6), (8, -14), (16, -8)),
)
slingshot = to(
    upswing, root=(-0.08, 0.06, -0.15), pelvis=(5, 14, -6), lumbar=(-4, 9, 0), thorax=(-9, 13, -5),
    hl=swing(0.90, -0.13, 2.85, -152, 30), hr=palm(-1, 0.54, -1.06, 1.48, (-57, -6, 6)),
    gaze=(-3, 0, 3), jaw=17,
)
cast_off = to(
    right_arc, root=(-0.07, -0.14, -0.19), pelvis=(23, -14, 2), lumbar=(8, -10, 0), thorax=(6, -12, 3),
    hl=swing(0.12, -1.77, 2.11, -105, -9), hr=palm(-1, 0.99, -0.03, 1.10, (-30, 8, 4), "claw"),
    gaze=(0, 0, -6), jaw=40,
)
ragdoll = Move(
    3.20, *toss, (0.45, single, "even"),
    (0.52, to(single, root=(-0.05, 0.07, -0.36), hl=swing(0.03, -1.30, 1.06, -60, -12)), "brake"),
    (0.65, to(upswing, root=(-0.07, 0.02, -0.14), thorax=(7, -18, 3), hl=swing(-0.08, -1.33, 2.22, -98, -22)), "drop"),
    (0.75, upswing, "brake"), (0.86, left_arc, "drop"), (0.95, left_floor, "even"),
    (1.03, to(left_floor, root=(0.16, 0.03, -0.43), thorax=(18, 14, 9), jaw=30), "brake"),
    (1.17, to(left_arc, hl=swing(1.28, -1.05, 1.95, -92, 24), gaze=(5, 6, -3)), "drop"),
    (1.30, to(upswing, root=(0.03, 0.01, -0.14), gaze=(2, -26, -8), hl=swing(0.24, -1.02, 2.68, -127, -12)), "brake"),
    (1.41, right_arc, "drop"), (1.50, right_floor, "even"),
    (1.58, to(right_floor, root=(-0.16, 0.02, -0.42), thorax=(22, -19, 4), jaw=26), "brake"),
    (1.76, to(right_arc, gaze=(2, -6, 7), hl=swing(-0.56, -1.37, 1.97, -88, -44)), "drop"),
    (1.90, to(upswing, hl=swing(0.34, -0.75, 2.98, -147, -8), gaze=(2, 32, 5)), "brake"),
    (2.01, to(left_arc, hl=swing(1.33, -1.05, 1.93, -82, 28)), "drop"),
    (2.10, to(left_floor, hl=swing(1.18, -1.04, 0.24, -18, 28), jaw=43), "even"),
    (2.23, to(left_floor, root=(0.17, 0.03, -0.44), thorax=(20, 17, 9), hl=swing(1.18, -1.04, 0.24, -18, 28)), "brake"),
    (2.38, to(left_arc, root=(0.02, -0.02, -0.21), hl=swing(1.39, -0.97, 2.06, -106, 32), gaze=(6, 4, -2)), "drop"),
    (2.50, slingshot, "brake"),
    (2.59, to(upswing, root=(0, -0.01, -0.14), pelvis=(17, -8, 2), hl=swing(0.57, -0.89, 2.86, -133, 10)), "drop"),
    (2.65, cast_off, "even"),
    (2.78, to(right_floor, root=(-0.08, -0.06, -0.30), gaze=(6, -7, 3), hl=palm(1, -0.40, -1.24, 0.98, (-43, -30, 10), OPEN)), "brake"),
    (2.94, to(single, fl=KN.foot[".L"], hl=palm(1, 0.30, -1.02, 0.71, (-32, -6, 4)), gaze=(4, 2, 4))),
    (3.07, to(KN, root=(0, 0.31, -0.22)), "drop"), (3.20, KN),
    hits=((0.45, 0.8), (0.95, 2.3), (1.50, 2.5), (2.10, 2.8), (2.66, 1.4), (3.07, 1.2)), stiff=1.14,
    flip=0.20, take=0.45, high=0.75, hit=0.95, high2=1.30, hit2=1.50, high3=1.90, hit3=2.10, sling=2.50, go=2.65, free=3.05,
)  # fmt: skip


# Drum solo. Drop to a wide squat, trap the throat for the first blow.
# The other arm recoils OUTSIDE the shoulder. Folding the wrist back into
# the shoulder makes the elbow change sides in a single frame.
kneel = to(
    catch, root=(-0.03, 0.12, -0.39), pelvis=(31, -5, 2), lumbar=(16, -2, 0), thorax=(16, -7, 5),
    ml=(-8, 22, 4), mr=(5, -6, -4), gaze=(40, 4, -3), jaw=24,
    hl=grasp(1, 0.02, -1.15, 0.19, (-18, -9, 6), pole=(0.9, 0.35, 0.16)),
    hr=palm(-1, 1.02, -0.58, 1.38, (-62, -16, 6), "fist", (0.6, 0.88, 0.16)),
    tail=((-8, 6), (-10, 9), (-3, 10), (9, 8), (15, 6)),
)
roll_up = to(
    kneel, root=(-0.05, 0.08, -0.10), pelvis=(7, -6, 0), lumbar=(0, -4, 0), thorax=(-5, -8, -2),
    gaze=(14, 6, -3), jaw=17, ml=(-12, 12, -8), hl=grasp(1, 0.08, -1.20, 2.49, (-118, -12, 4)),
    hr=palm(-1, 1.02, -0.34, 1.36, (-56, -8, 8), "fist"),
)


def pound(i):
    # Alternate between the sternum and the face. Shorter return strokes
    # in the middle, full extension on the last pair.
    s = 1 if i % 2 else -1
    chest = i % 3 == 0
    reach = 0.96 if chest else 1.30
    peak = (1.43, 1.34, 1.17, 1.56, 1.34, 1.12, 1.51, 1.35)[i]
    low = grasp(s, 0.04, -reach, 0.21 if chest else 0.19, (-12, -8, 6), "fist", (0.92, 0.34, 0.38))
    back = palm(-s, 0.96, -1.06, peak, (-52, -20, 4), "fist", (0.64, 0.92, 0.18))
    return to(
        kneel, root=(s * 0.05, 0.10, -0.36 - 0.03 * chest), pelvis=(31, -4 * s, 2 * s),
        lumbar=(16, -4 * s, 0), thorax=(19, -9 * s, 6 * s), gaze=(46, 2 * s, 3 * s), jaw=24 + i,
        ml=(-6, 16, 4) if s > 0 else (4, -4, -6), mr=(4, -4, -6) if s > 0 else (-6, 16, 4),
        hl=low if s > 0 else back, hr=back if s > 0 else low,
    )


beats = (0.75, 0.95, 1.10, 1.25, 1.45, 1.60, 1.75, 1.90)
first = to(pound(0), hl=grasp(1, 0.13, -1.22, 0.28, (-24, -12, 10), "claw", (0.9, 0.3, 0.12)))
hammer = to(
    kneel, root=(0, 0.08, -0.11), pelvis=(6, 0, 0), lumbar=(-4, 0, 0), thorax=(-9, 0, 0), gaze=(30, 0, -6), jaw=14,
    hand=ankles(0.19, -0.23, 3.00, -8, -164, "fist"), ml=(0, -14, -14), mr=(0, -14, -14),
    tail=((16, 6), (2, 9), (-2, 10), (8, 8), (15, 6)),
)
crusher = to(
    kneel, root=(0, 0.10, -0.41), pelvis=(36, 0, 0), lumbar=(18, 0, 0), thorax=(20, 0, 0), gaze=(48, 0, 0), jaw=44,
    ml=(-14, 24, 8), mr=(-14, 24, 8),
    hl=grasp(1, 0.08, -1.31, 0.18, (-10, -8, 6), "fist", (0.94, 0.24, 0.32)),
    hr=grasp(-1, 0.08, -1.31, 0.18, (-10, -8, 6), "fist", (0.94, 0.24, 0.32)),
)
drum = Move(
    3.15, (0.0, HOLD), (0.11, to(scoop, hr=HOLD.hand[".R"])), (0.23, roll_up, "brake"),
    (0.34, to(roll_up, root=(-0.06, 0.01, -0.22), pelvis=(23, -5, 4), lumbar=(9, -6, 2), thorax=(8, -9, 4),
              hl=grasp(1, 0.02, -1.59, 1.67, (-69, -12, 8)), gaze=(29, 0, -2), jaw=30), "drop"),
    (0.45, kneel, "even"),
    (0.54, to(kneel, root=(-0.02, 0.14, -0.45), thorax=(23, -8, 5), gaze=(50, 0, 4), jaw=35), "brake"),
    (0.63, to(kneel, root=(0.02, 0.15, -0.35), jaw=19, hr=palm(-1, 0.97, -1.08, 1.56, (-78, -19, 8), "fist", (0.65, 0.95, 0.16)))),
    (beats[0], first, "drop"),
    *[(t, pound(i), "drop") for i, t in enumerate(beats) if i],
    (1.99, to(pound(7), root=(0.02, 0.13, -0.44), hr=palm(-1, 0.76, -1.01, 0.72, (-33, -8, 4), "fist")), "brake"),
    (2.14, to(kneel, root=(0, 0.06, -0.25), pelvis=(18, 0, 0), lumbar=(10, 0, 0), thorax=(8, 0, 0),
              hand=ankles(0.80, -1.13, 1.92, -6, -96, "fist"), gaze=(28, 0, -3)), "drop"),
    (2.29, hammer, "brake"),
    (2.36, to(hammer, root=(0, 0.05, -0.14), pelvis=(12, 0, 0), jaw=23, gaze=(37, 3, 0))),
    (2.46, to(kneel, root=(0, 0.01, -0.24), pelvis=(26, 0, 0),
              lumbar=(10, 0, 0), thorax=(8, 0, 0), hand=ankles(0.21, -1.49, 1.92, -4, -98, "fist"), jaw=36), "drop"),
    (2.55, crusher, "even"),
    (2.64, to(crusher, root=(0.0, 0.11, -0.45), jaw=40, thorax=(24, 0, 0), gaze=(52, 2, -3)), "brake"),
    (2.83, to(crusher, root=(-0.02, 0.14, -0.36), jaw=22, gaze=(36, -6, 7), thorax=(14, -4, 3))),
    (2.98, to(kneel, fl=KN.foot[".L"], hl=palm(1, 0.41, -1.03, 0.50, (-18, -6, 4), "knuckle"), hr=palm(-1, 0.49, -0.92, 0.59, (-26, 8, 0), "knuckle")), "soft"),
    (3.15, KN), stiff=1.14, parts={"arm": 1.12},
    hits=((0.45, 2.0), *[(t, 0.85 + i * 0.06) for i, t in enumerate(beats)], (2.55, 2.8)),
    slam=0.45, hit=beats[0], hit2=beats[1], hit3=beats[2], hit4=beats[3], hit5=beats[4], hit6=beats[5], hit7=beats[6], hit8=beats[7],
    end=2.55, free=3.00,
)  # fmt: skip


# Hood ornament. The left hand stays planted even while the right shoulder
# draws back. Lunge off the back leg and bury the fist, then haul it free.
ram = to(
    HOLD, root=(0.08, 0.09, -0.24), pelvis=(9, -16, 4), lumbar=(3, -9, 0), thorax=(-5, -13, 3),
    gaze=(5, 9, -4), jaw=12, hl=grasp(1, 0.29, -0.94, 1.71, (-78, 6, 4)),
    hr=palm(-1, 0.86, -0.49, 1.08, (-32, -10, 8), "claw"),
)
press = to(
    HOLD, root=(0.00, -0.19, -0.21), pelvis=(19, -8, 3), lumbar=(9, -4, 0), thorax=(6, -7, 4),
    gaze=(-2, 3, 4), jaw=30, ml=(-8, 22, 3), mr=(5, 2, -2),
    hl=grasp(1, 0.01, -1.47, 1.83, (-91, -12, 18)), hr=palm(-1, 0.96, -0.28, 1.00, (-34, 4, 2), "claw"),
    fl=foot(1, 0.42, -0.56, 14), fr=pivot(23),
)
drawn = to(
    press, root=(-0.10, 0.00, -0.20), pelvis=(13, -18, 2), lumbar=(8, -12, 1), thorax=(7, -16, 4),
    gaze=(11, 10, -9), jaw=11, mr=(8, -14, -16), fr=foot(-1, 0.42, 0.16, 34, 8),
    hr=palm(-1, 1.09, -0.23, 1.36, (-75, -26, 30), "fist", (0.50, 0.95, 0.02)),
)
piston = to(
    press, root=(-0.05, -0.08, -0.19), pelvis=(16, 8, -3), lumbar=(5, 6, 0), thorax=(6, 7, -4),
    gaze=(7, -6, 4), jaw=35, mr=(-10, 22, 3), fr=pivot(34),
    hr=grasp(-1, 0.01, -1.39, 1.54, (-86, -12, 14), "fist", (0.88, 0.25, 0.08)),
)
through = to(
    piston, root=(0.03, -0.19, -0.23), pelvis=(19, 11, -4), thorax=(10, 13, -5), jaw=44,
    ml=(-8, 18, 8), hr=grasp(-1, -0.04, -1.59, 1.51, (-87, -12, 8), "fist", (0.9, 0.22, 0.08)),
)
ornament = Move(
    2.35, (0.0, HOLD), (0.21, ram),
    (0.30, to(ram, root=(0.04, -0.01, -0.24), pelvis=(17, -10, 1), hl=grasp(1, 0.18, -1.06, 1.77, (-85, -6, 9)),
              fl=foot(1, 0.42, -0.56, 14), gaze=(0, 5, -4)), "drop"),
    (0.40, press, "drop"),
    (0.48, to(press, root=(0.03, -0.24, -0.27), thorax=(10, -8, 5), gaze=(2, 0, -4), jaw=36), "brake"),
    (0.64, to(press, gaze=(10, 7, 9), jaw=20, hr=palm(-1, 0.76, -0.41, 1.32, (-57, -18, 18), "neck"))),
    (0.94, drawn),
    (1.03, to(drawn, root=(-0.08, -0.04, -0.25), pelvis=(17, -2, 1), jaw=19, thorax=(8, -22, 4)), "drop"),
    (1.10, to(press, root=(0, -0.06, -0.22), pelvis=(17, 6, -2), thorax=(6, -2, 0), mr=(-4, 12, 0),
              hr=palm(-1, 0.74, -0.83, 1.43, (-87, -23, 15), "fist", (0.70, 0.78, 0.04))), "drop"),
    (1.15, piston, "even"), (1.23, through, "brake"),
    (1.38, to(through, root=(0.05, -0.18, -0.24), gaze=(13, -13, -9), jaw=22), "brake"),
    (1.65, to(through, gaze=(11, -9, 5), jaw=12, thorax=(13, 12, -5))),
    (1.75, to(piston, root=(0.02, -0.11, -0.19), gaze=(6, 2, -6), jaw=31), "drop"),
    (1.88, to(ram, fl=KN.foot[".L"], root=(-0.04, 0.06, -0.15), gaze=(7, -7, -6), jaw=34, hl=palm(1, 0.49, -1.07, 1.61, (-68, -4, 8), OPEN),
              hr=palm(-1, 0.72, -0.42, 1.37, (-67, -12, 12), "fist")), "brake"),
    (2.22, to(KN, root=(0, 0.28, -0.22), gaze=(3, 7, 3)), "drop"), (2.35, KN),
    hits=((0.40, 2.3), (1.15, 2.6), (1.77, 0.8), (2.22, 1.1)), stiff=1.14,
    slam=0.40, hit=1.15, go=1.75, free=2.20,
)  # fmt: skip


# Headhunter. Toss just clear of the fingers. A level right hook travels
# through the target, with the hips already braking when the arm comes round.
wind_hook = to(
    drawn, root=(-0.08, 0.08, -0.24), pelvis=(12, -24, 4), lumbar=(6, -16, 2), thorax=(6, -23, 5),
    gaze=(4, 15, -5), jaw=15, hl=grasp(1, 0.14, -1.27, 1.82, (-86, -8, 3)),
    hr=palm(-1, 1.03, 0.22, 1.53, (-63, -32, 28), "fist", (0.7, 0.66, 0.16)), fl=foot(1, 0.42, -0.42, 10),
)
let_go = to(
    wind_hook, root=(-0.04, -0.04, -0.22), pelvis=(13, 0, -3), lumbar=(5, -11, 0), thorax=(8, -18, 2),
    hl=grasp(1, 0.10, -1.32, 1.90, (-92, -8, 12)), hr=palm(-1, 1.08, -0.28, 1.74, (-74, -24, 28), "fist"),
    gaze=(0, 6, 2), jaw=23, mr=(2, -4, -6),
)
hook = to(
    piston, root=(0.06, -0.15, -0.19), pelvis=(16, 23, -3), lumbar=(7, 13, 0), thorax=(8, 16, -6),
    gaze=(-3, -8, 6), jaw=38, mr=(-14, 22, -9), ml=(4, -4, 0), fl=foot(1, 0.42, -0.42, 10),
    hl=palm(1, 0.87, -0.65, 1.52, (-54, 19, 10), OPEN),
    hr=grasp(-1, -0.10, -1.32, 2.02, (-102, -39, 21), "fist", (0.94, 0.18, 0.19)),
)
follow_hook = to(
    hook, root=(0.14, -0.14, -0.29), pelvis=(23, 29, -6), lumbar=(9, 21, -1), thorax=(11, 35, -9),
    gaze=(4, 23, 11), jaw=42, ml=(6, -12, -3),
    hl=palm(1, 0.92, 0.17, 1.10, (-34, 28, 12), "claw"),
    hr=grasp(-1, -1.02, -1.15, 1.76, (-81, -74, 26), "fist", (0.86, 0.25, 0.46)),
)
headhunter = Move(
    1.85, (0.0, HOLD),
    (0.21, to(HOLD, gaze=(-4, 2, -10), jaw=19, hl=grasp(1, 0.07, -1.09, 1.94, (-90, -6, 6)),
              hr=palm(-1, 0.78, -0.50, 1.56, (-73, -8, 14), "fist"))),
    (0.45, wind_hook, "brake"),
    (0.56, to(wind_hook, root=(-0.08, 0.07, -0.27), jaw=8, thorax=(5, -29, 6))),
    (0.65, let_go, "drop"),
    (0.70, to(hook, root=(0.00, -0.10, -0.19), pelvis=(13, 17, -4), thorax=(6, -7, 2),
              hl=grasp(1, 0.55, -1.23, 1.85, (-83, 8, 18), OPEN),
              hr=palm(-1, 0.78, -0.86, 1.96, (-95, -34, 24), "fist", (0.9, 0.28, 0.20))), "even"),
    (0.75, hook, "even"),
    (0.81, to(follow_hook, hr=grasp(-1, -0.74, -1.34, 2.04, (-98, -58, 26), "fist", (0.93, 0.2, 0.39))), "even"),
    (0.92, follow_hook, "brake"),
    (1.13, to(follow_hook, gaze=(1, 6, -5), jaw=20, thorax=(7, 19, -3),
              hr=grasp(-1, -0.67, -1.26, 1.43, (-67, -51, 16), "fist"))),
    (1.28, to(UP, fl=KN.foot[".L"], fr=HOLD.foot[".R"], root=(0.02, 0.00, -0.20), thorax=(6, 14, -5), gaze=(10, 0, -4), jaw=22,
              hr=palm(-1, 0.15, -1.12, 1.14, (-44, -22, 10), "fist"))),
    (1.58, to(KN, root=(0.0, 0.22, -0.24), gaze=(3, 10, -5), hr=palm(-1, 0.58, -0.63, 0.49, (-14, 6, 4))), "drop"),
    (1.70, to(KN, root=(0, 0.29, -0.19)), "drop"), (1.85, KN),
    hits=((0.75, 2.2), (1.58, 1.1), (1.70, 0.8)), stiff=1.14, release=0.65, hit=0.75, go=1.20, free=1.70,
)  # fmt: skip


# The hanging. Brace on the left knuckles, turn to watch over the right
# shoulder. The haunches drive up against the ground, then the hook snaps taut.
brace = to(
    KN, root=(0.03, 0.26, -0.24), pelvis=(25, 6, -4), lumbar=(14, -14, -3), thorax=(9, -20, -4),
    gaze=(10, -66, -14), jaw=18, pinch=14, tail=((9, 11), (3, 14), (-3, 14), (-5, 12), (-4, 9)),
    hr=palm(-1, 0.64, -0.60, 0.50, (-10, 6, 5), "claw"), fr=foot(-1, 0.52, 0.06, 38),
)
hang = to(
    brace, root=(0.06, 0.12, -0.13), pelvis=(21, 22, -5), lumbar=(11, -30, -6), thorax=(9, -44, 1),
    ml=(7, 12, 26), mr=(-8, -8, -8), gaze=(-12, -100, -9), jaw=26,
    hr=palm(-1, 0.52, -0.88, 1.14, (-52, -18, 8), "claw"), hl=knuck(1, 0.52, -0.66, 14, 10),
    tail=((28, 28), (28, 12), (-15, -3), (-16, 0), (-9, -1)),
)
tight = to(
    hang, root=(0.09, 0.13, -0.23), pelvis=(25, 22, -8), thorax=(16, -46, -9), gaze=(2, -98, -14), jaw=9, pinch=21,
    hr=palm(-1, 0.58, -0.82, 0.95, (-28, -12, 14), "fist"), tail=((28, 25), (16, 12), (-5, 2), (-13, 0), (-9, 1)),
)
snap = to(
    hang, root=(0.0, 0.10, -0.08), pelvis=(21, 22, 2), lumbar=(7, -24, -5), thorax=(4, -42, 3),
    gaze=(-28, -119, 7), jaw=44, pinch=32, tail=((28, 28), (22, 6), (-11, -2), (-16, -1), (-10, 0)),
    hr=palm(-1, 0.44, -1.06, 1.48, (-70, -24, 22), "fist"),
)
hanging = Move(
    2.05, (0.0, KN), (0.18, brace),
    (0.35, to(hang, root=(0.05, 0.17, -0.14), pelvis=(23, 22, -6), gaze=(-5, -108, -2),
              tail=((22, 16), (12, 12), (-1, 6), (-7, 4), (-6, 4))), "even"),
    (0.52, hang, "brake"),
    (0.78, to(hang, root=(0.06, 0.12, -0.14), pelvis=(23, 22, -6), jaw=13, gaze=(-6, -98, -18), hr=palm(-1, 0.55, -0.88, 1.08, (-46, -18, 10), "neck"),
              tail=((28, 26), (17, 11), (-6, 2), (-13, 0), (-9, 1)))),
    (0.89, tight, "drop"), (1.00, snap, "drop"),
    (1.12, to(snap, root=(0.02, 0.12, -0.13), pelvis=(22, 22, 1), gaze=(-17, -116, -4), jaw=32,
              tail=((28, 18), (13, 10), (-5, 3), (-11, 1), (-8, 2))), "brake"),
    (1.34, to(hang, gaze=(-11, -108, -5), jaw=16, tail=((27, 23), (20, 10), (-7, 2), (-12, 0), (-8, 0)))),
    (1.45, to(brace, root=(0.10, 0.15, -0.21), pelvis=(21, 22, -3), gaze=(8, -120, 4), pinch=8,
              tail=((13, 11), (7, 9), (-1, 7), (-5, 6), (-4, 5))), "drop"),
    (1.60, to(brace, pinch=-8, gaze=(16, -94, 6), tail=((6, 4), (-2, 8), (-6, 9), (-1, 8), (8, 4))), "brake"),
    (1.90, to(KN, root=(0, 0.31, -0.19), gaze=(11, -22, 3)), "drop"), (2.05, KN),
    hits=((0.18, 0.7), (1.00, 1.6), (1.90, 1.2)), parts={"tail": 2.1}, stiff=1.16, crack=0.95, hit=1.00, go=1.45, free=1.95,
)  # fmt: skip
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
