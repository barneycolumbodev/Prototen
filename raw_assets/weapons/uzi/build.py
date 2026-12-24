"""The Uzi (docs/design.md 5.6c): what the street soldiers carry, and what you hold after a Snatch.

Everything is measured in the pixels of one side photo (the frame of triad_arms/outlines/uzi.json, 2.244 px a mm);
photos of the left side and of the sights gave the rest. They stay out of the repository.

What the photos say. The receiver is 1.5 mm sheet folded into an open box, stiffened by long pressed beads, and a
second folded sheet lies over it as a lid. The ears of both sights are bent plates with daylight between them. The
trigger group is a third pressed box pinned under the receiver, the grip and the handguard are black moulded halves
held on by screws, and the stock folds up under the back as four pieces of sheet on two rivets. It fires from an open
bolt: cocked, the bolt and the knob stand 68 mm back, and they run forward with the shot (slide_travel in
data/weapons/snatched/uzi.tres).

From the project root, through tools/blender.sh:
  build.py [--only fp|tp]           bake and export both guns: assets/weapons/snatched/uzi_fp.gltf (the player's) and
                                    assets/weapons/enemy/smg.gltf (an enemy's)
  build.py --maps <dir>             where the baked maps go (kept, so finish.py can run again on its own)
  build.py --preview <dir> [--detail high|low|tp] [--views side,left,eye,rear]     flat materials, no bake (seconds)
"""
import math
import os
import sys

import bpy
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "../../_lib"))
import gunkit as g
import hardsurface as hs
from gunkit import L, MM, X, Z

bpy.ops.wm.read_factory_settings(use_empty=True)


def option(name, default):
    return sys.argv[sys.argv.index(name) + 1] if name in sys.argv else default


g.frame(432, 302, 2.24444)
PX = 2.24444                    # pixels a millimetre
BORE = 224
FP_SHIFT = (-.054, 0, -.045)    # the player's arms hold it here
COCKED = 68 * PX                # how far back the bolt stands on the sear
SIDES = (-1, 1)

g.kinds({
    "Phosphate": ((.055, .058, .055), .55, .6), "Bead": ((.055, .058, .055), .55, .6), "Polymer": ((.022, .022, .023), .55, 0),
    "Blued": ((.04, .045, .055), .32, 1), "Bright": ((.33, .32, .31), .33, 1),
    "Screw": ((.09, .09, .09), .4, 1), "Paint": ((.5, .5, .46), .6, 0),
    "Stamp": ((.03, .03, .03), .6, .5), "Dark": ((.005, .005, .005), .9, 0),
})


# ---------------------------------------------------------------- the receiver and its lid
COVER = np.array([(190, 155), (230, 153), (240, 150), (275, 149), (300, 145), (340, 141), (400, 139.5), (520, 138.5),
                  (560, 138), (640, 140), (700, 142.5), (750, 146), (785, 148.5), (797, 152), (877, 152.5)], float)
top = lambda u: g.curve(u, COVER[:, 0], COVER[:, 1])
WIDE, NARROW = 19., 14.5


def half(u):
    """The receiver's half width: it necks down just ahead of the trigger group."""
    return np.interp(u, (768, 802), (WIDE, NARROW))


def box_cut(u0, v0, u1, v1, y0, y1, r=0.):
    """A cutter through the side, y0..y1 mm."""
    pts = g.corners(u0, v0, u1, v1, r) if r else [(u0, v0), (u1, v0), (u1, v1), (u0, v1)]
    return g.solid(pts, y1 - y0, (y0 + y1) / 2)


def receiver():
    st = [(84, 19), (768, 19), (785, 16.6), (802, NARROW), (955, NARROW)]
    n = 72 if g.high() else 16
    ob = g.loft([g.ring("x", X(u), Z(255), Z(154), h * MM, 2.4 * MM, .3 * MM, n) for u, h in st], "Phosphate", .35)
    hs.cut(ob, box_cut(398, 145, 528, 217, -30, -6, 10))        # the ejection port
    if not g.tp():
        hs.cut(ob, box_cut(95, 148, 188, 160, -16.2, 16.2))      # open under the rear sight
    # Nothing of it is left under the lid: two skins a hair apart would read as one worn edge.
    hs.cut(ob, box_cut(191, 140, 793, 174.5, -30, 30))
    hs.cut(ob, box_cut(792, 140, 956, 185.5, -30, 30))
    # The trunnion the barrel screws into.
    g.lathe([(940, 30), (963, 30), (964, 26), (985, 26)], BORE, "Phosphate", .5, 40)
    # What shows inside the port: the back of the barrel and the feed ramp.
    g.lathe([(505, 14), (560, 14)], BORE - 22, "Bright", .3, 24)
    if not g.tp():
        g.slab([(470, 217.5), (520, 209), (528, 209), (528, 219), (470, 219)], 14, "Bright", .2, -10)


def cover():
    n = 88 if g.high() else 16
    us = COVER[:, 0] if not g.tp() else COVER[[0, 5, 8, 11, 13, 14], 0]
    us = np.unique(np.concatenate((us, [815])))
    if g.high():
        us = np.arange(190, 877.1, 1.0)
    skirt = lambda u: np.interp(u, (789, 797), (175.5, 186.5))

    def relief(p, nn):
        """The lid is pressed: two long beads at the back, a step across it, the hollow over the port."""
        u, y = p[:, 0] * g.FRAME[2] + 432, p[:, 1] / MM
        up = nn[:, 2] > .8
        d = np.hypot(np.maximum(np.abs(u - 318) - 78, 0) / PX, np.abs(np.abs(y) - 7.2)) - 2.2
        t = np.clip((.9 - d) / 1.8, 0, 1)
        h = .75 * t * t * (3 - 2 * t) * up
        h -= .35 * np.exp(-((u - 236) / 2.6) ** 2) * up
        side = np.clip((-nn[:, 1] - .2) / .5, 0, 1) * np.clip((-nn[:, 1] + nn[:, 2]), 0, 1)
        q = np.clip((np.minimum(u - 402, 522 - u) / PX) / 3, 0, 1)
        return (h - .8 * side * q * q * (3 - 2 * q)) * MM
    ob = g.loft([g.ring("x", X(u), Z(skirt(u)), Z(top(u)), (half(u) + .45) * MM, .1 * MM, 4.2 * MM, n)
                 for u in us], "Phosphate", .3, relief)
    hs.cut(ob, box_cut(405, 157.5, 519, 200, -30, -14.5, 5))
    # The knob's slot, open to the dark inside.
    slot = hs.box("slot", (L(208), 6.2 * MM, 12 * MM), (0, 0, 0))
    slot.location = (X(646 if g.tp() or not FIRST else 640), 0, Z(142))
    hs.cut(ob, slot)
    if not g.tp():
        g.slab([(535, 146), (752, 148), (752, 152), (535, 152)], 7.4, "Dark", 0)
    # The catch of the lid at the back, ribbed for the thumb, between the ears.
    g.slab([(158, 141), (187, 141), (194, 146), (194, 157), (158, 157)], 13, "Phosphate", .5)
    if g.high():
        for u in np.arange(163, 186, 3.6):
            g.slab(g.corners(u, 139.2, u + 1.7, 143, .5), 11.6, "Phosphate", .15)


def beads():
    g.pressed([(177, 199, 309, 199), (177, 227.5, 309, 227.5)], 7.4, 1.35, -WIDE, "Bead")
    g.pressed([(351, 199, 384, 199), (384, 199, 390, 229), (355, 229, 611, 229), (541, 199, 611, 199),
               (541, 199, 535, 229)], 7.2, 1.35, -WIDE, "Bead")
    g.pressed([(338, 199, 612, 199), (338, 227.5, 612, 227.5)], 7.4, 1.35, WIDE, "Bead")
    g.pressed([(173, 199, 302, 199), (173, 227.5, 302, 227.5)], 7.4, 1.35, WIDE, "Bead")
    for body, v, size in (("SMG UZI", 180.5, 7.6), ("9mm", 197, 6), ("081146", 211, 7.4), ("IMI-ISRAEL", 228, 6)):
        g.lettering(body, 134, v, size, WIDE, spacing=1.12)
    g.lettering("081146", 130, 224, 7.4, -WIDE, spacing=1.12)


# ---------------------------------------------------------------- sights
def tombstone(u0, u1, v0, v1, r):
    n = 14 if g.high() else 6 if not g.tp() else 3
    r0 = min(r, (u1 - u0) / 2 - .01)
    return ([(u0, v1)] + [(u0 + r0 - r0 * math.cos(math.pi / 2 * i / n), v0 + r - r * math.sin(math.pi / 2 * i / n))
                          for i in range(n + 1)] +
            [(u1 - r0 + r0 * math.sin(math.pi / 2 * i / n), v0 + r - r * math.cos(math.pi / 2 * i / n))
             for i in range(n + 1)] + [(u1, v1)])


SIGHT_V = 104.       # over the knob's shoulders: a player needs to see more than a soldier did


def rear_sight():
    for s in SIDES:
        g.slab(tombstone(92, 190, 84.5, 155, 48), 2.3, "Phosphate", .5, s * 17.9)
        g.slab(tombstone(100, 184, 92, 158, 40), 1.6, "Phosphate", .3, s * 15.9)        # the second plate inside
    # The elevation disc on the right, two notches in its rim; the pivot's end on the left.
    disc = g.pin(137, 115, 25, -19, 2.2, "Phosphate", .4, 40)
    if g.high():
        for a in (.75, .75 + math.pi):
            n = hs.box("notch", (3.6 * MM, 3 * MM, 2.6 * MM), (0, 0, 0))
            n.location = (X(137) + L(24) * math.cos(a), -21.4 * MM, Z(115) + L(24) * math.sin(a))
            n.rotation_euler = (0, -a, 0)
            hs.cut(disc, n)
    g.screw(137, 115, 5.5, -21.1, .3, "Screw", .5)
    g.screw(141, 113.5, 8, 19, .7, "Screw", 1.1)
    g.slab([(96, 149), (156, 149), (156, 158), (96, 158)], 30, "Phosphate", .3)
    if g.tp():
        return g.slab([(132, 101), (136, 101), (136, 150), (132, 150)], 13, "Blued", .3)
    # The flip aperture: two leaves at a right angle on a spring, the big hole up.
    r, n = 6.9, 20 if g.high() else 12
    arch = [(r * math.cos(math.pi * i / n), SIGHT_V - r * PX * math.sin(math.pi * i / n)) for i in range(n + 1)]
    leaf = g.across([(r, 151)] + arch + [(-r, 151)], 133, 136.4, "Blued", .3)
    hs.cut(leaf, hs.cyl_x("hole", 4.5 * MM, X(120), X(150), 48 if g.high() else 24, Z(SIGHT_V), fixed=True))
    g.slab([(133, 138), (163, 139.5), (163, 142.5), (133, 142.5)], 12.6, "Blued", .3)
    g.turned([(-15, 1.6), (15, 1.6)], "Blued", (X(141), 0, Z(145)), "y", .1, 14)
    if g.high():
        g.wire([(X(103 + 24 * i / 90), 3.3 * MM * math.cos(i * .48), Z(143) + 3.3 * MM * math.sin(i * .48))
                for i in range(91)], .5, "Screw")
    g.lathe([(102, 2.7 * PX), (127, 2.7 * PX)] if g.high() else [(102, 3.6 * PX), (127, 3.6 * PX)], 143, "Dark", 0, 20)


def front_sight():
    g.slab([(878, 187), (878, 151.5), (957, 151.5), (957, 187)], 26.6, "Phosphate", .5)
    for s in SIDES:
        g.slab(tombstone(880, 949, 97.5, 187, 34), 2.4, "Phosphate", .5, s * 14.4)
    # A post on a round base that screws up and down.
    g.turned([(-1, 4.6), (1.4, 4.6), (1.5, 3.4), (4.6, 3.0), (4.7, 1.15), ((152 - SIGHT_V) / PX, .95)], "Blued",
             (X(912), 0, Z(152)), "z", .15, 20)
    # The catch that keeps the barrel nut from turning.
    g.slab([(958, 156), (966, 156), (967, 153), (974, 153), (974, 181), (958, 181)], 8, "Phosphate", .4)


# ---------------------------------------------------------------- barrel
def barrel():
    knurl = g.knurl(1.15, .32)
    mm = lambda u: (u - 962) / PX
    g.turned([(mm(961), 15.4), (mm(964), 16.4), (mm(980), 16.4), (mm(982), 16.5), (mm(1018), 16.5), (mm(1020), 16),
              (mm(1028), 15.6), (mm(1032), 13.6), (mm(1032.5), 8)], "Phosphate", (X(962), 0, Z(BORE)), "x", .4, 44,
             lambda x, t, r: knurl(x, t, r) if mm(983) < x < mm(1017) else 0)
    g.lathe([(1020, 18), (1090.6, 18), (1092.4, 16.4), (1092.4, 10.2), (1074, 10.2)], BORE, "Blued", .3, 36)
    g.lathe([(1070, 10.4), (1075, 10.4)], BORE, "Dark", 0, 20)


# ---------------------------------------------------------------- trigger group and grip
def trigger_group():
    g.slab([(346, 299)] +
                [(346, 250), (348.5, 244), (355, 241), (626, 241), (632, 243.5), (634.5, 249), (634.5, 299)], 41.4,
                "Phosphate", .8)
    for s in SIDES:
        g.pressed([(419, 273, 557, 273)], 11.2, 1.1, s * 20.7, "Bead", 1.3)
        # The tube the group hangs on, and the two screws.
        ring = g.pin(366, 275, 10, s * 20.7, 1.0, "Screw", .3, 24)
        hs.cut(ring, hs.cyl_y("bore", L(5.6), 5 * MM, (X(366), s * 21.7 * MM, Z(275)), 20))
        g.screw(534, 269, 5.8, s * (21.8 if s < 0 else 21.8), .5, "Screw", .4 * s)
        g.screw(610, 269, 5.8, s * 20.7, .6, "Screw", 1.2)
    g.lettering("A R S", 461, 272.5, 9.5, 21.83, "Paint", .05, 1.05)
    for u in (447, 461, 475) if g.high() else ():
        g.slab([(u - .7, 288), (u + .7, 288), (u + .7, 294), (u - .7, 294)], .1, "Paint", 0, 20.75)
    # The guard is a bent strip, the trigger a curved casting.
    g.strip([(513, 297), (513, 346), (515, 357), (521, 366), (531, 372.5), (558, 385), (572, 386.5), (601, 385.5),
             (615, 382), (626, 375), (634, 365), (639, 352), (641, 335), (641, 297)] if not g.tp() else
            [(513, 297), (514, 357), (531, 372.5), (558, 385), (601, 385.5), (626, 375), (639, 352), (641, 297)],
            1.7, 8, "Phosphate", .35)
    g.slab([(548, 298), (562, 298), (559, 311), (556, 322), (556, 332), (559, 342), (566, 351), (576, 358), (581.5, 360),
            (580, 363.5), (572, 362.5), (562, 357), (553, 347), (548, 336), (546, 323)], 6.4, "Phosphate", 1.0)


BACK = np.array([(300, 356), (312, 365), (320, 375), (335, 383), (350, 386), (370, 385.5), (390, 382), (405, 379.5),
                 (418, 375.5), (440, 370), (470, 369), (495, 371), (508, 376), (522, 387), (531, 401), (536, 416)], float)


def grip():
    front = lambda v: 498.
    vs = np.array([300, 312, 320, 335, 350, 390, 418, 440, 470, 495, 508, 522, 531, 536.]) if not g.high() else \
        np.arange(300, 536.1, .8)
    if g.tp():
        vs = np.array([300, 320, 350, 390, 440, 470, 500, 522, 536.])

    def relief(p, nn):
        """Ribs moulded across the panel and round its back: they start on a slant, and stop for the screws."""
        u, v = p[:, 0] * g.FRAME[2] + 432, 302 - p[:, 2] * g.FRAME[2]
        flank = np.clip((np.abs(nn[:, 1]) - .05) / .3, 0, 1)
        w = np.clip(1.6 - np.abs((v - 368) % 6.25 - 3.1), 0, 1)
        start = np.where(v < 420, 470 - (v - 366) * 1.62, 300)        # the slanted edge
        on = (v > 367) & (v < 513) & (u < 472) & (u > start)
        for cu, cv, r in ((402, 401, 14), (402, 468, 13)):
            on &= np.hypot(u - cu, v - cv) > r
        on &= ~((u > 402) & (v > 474) & (nn[:, 1] > .3))
        h = .75 * w * on * np.maximum(flank, .55)
        return h * MM
    ob = g.loft([g.ring("z", Z(v), X(float(g.curve(v, BACK[:, 0], BACK[:, 1]))), X(front(v)), 17.5 * MM,
                        (12.5 if v < 520 else 10) * MM, 3.2 * MM, 150 if g.high() else 16 if not g.tp() else 12)
                 for v in vs], "Polymer", 0, relief)
    for s in SIDES:
        for v in (401, 468):
            g.pin(402, v, 9.5, s * 17.5, .35, "Dark", .1, 20)
            g.screw(402, v, 7.2, s * 17.5, .75, "Screw", .5 + v)
    # The steel magazine housing shows as a strap up the front, flared at the mouth.
    g.slab([(488, 299), (510, 299), (510, 505), (512, 517), (516.5, 531), (513, 534.5), (488, 536.5)], 29, "Phosphate", 1.2)
    # Grip safety behind, the fire selector on the left, the magazine catch at the bottom left.
    g.slab([(372, 317), (376, 317), (386, 336), (388.5, 352), (388, 384), (384, 403), (371, 401), (364.5, 396), (364, 332),
            (367, 321)], 13, "Phosphate", 1.2)
    g.slab(g.corners(455, 300, 498, 335, 3), 3.4, "Phosphate", .4, 18.6)
    g.slab([(471, 296), (478, 296), (478, 303), (471, 303)], 2, "Phosphate", .3, 20.6)
    if g.high():
        for u in np.arange(459, 495, 4.1):
            g.slab([(u, 303), (u + 2, 303), (u + 2, 333), (u, 333)], .9, "Phosphate", .15, 20.6)
    g.slab([(410, 484), (454, 484), (458, 488), (458, 539), (406, 539), (406, 488)], 3.4, "Phosphate", .5, 18.2)
    g.slab(g.corners(413, 512, 451, 537, 3), 2.4, "Phosphate", .5, 20.6)
    if g.high():
        for v in np.arange(514.5, 535, 4.2):
            g.slab([(415, v), (449, v), (449, v + 1.9), (415, v + 1.9)], .8, "Phosphate", .15, 22)


def handguard():
    us = np.array([645, 652, 660, 880, 898, 908, 930, 950, 958.])
    if g.high():
        us = np.arange(645, 958.1, .8)
    elif g.tp():
        us = np.array([645, 652, 898, 930, 950, 958.])
    base = lambda u: np.interp(u, (645, 655, 898, 908, 930, 948, 958), (291, 299, 299, 291, 286, 283, 278))
    crown = lambda u: np.interp(u, (645, 652, 772, 792, 950, 958), (201, 197.5, 197.5, 190, 190, 196))
    wide = lambda u: np.interp(u, (645, 652, 772, 792, 945, 958), (24.4, 25.6, 25.6, 24.6, 24.2, 21.5))

    def relief(p, nn):
        u, v = p[:, 0] * g.FRAME[2] + 432, 302 - p[:, 2] * g.FRAME[2]
        on = (u > 657) & (u < 938) & (v > 199)
        for cu, cv in ((700, 274), (893, 272)):
            on &= np.hypot(u - cu, v - cv) > 14.5
        on &= ~((nn[:, 1] > .1) & (np.hypot((u - 676) / 1.25, v - 205) < 46))
        t = np.abs(((u - 657) % 6.35) / 6.35 * 2 - 1)
        return .85 * MM * on * np.clip(np.minimum(np.abs(nn[:, 1]) + np.clip(-nn[:, 2], 0, 1), 1), 0, 1) * \
            np.clip((t - .25) / .5, 0, 1)
    n = 130 if g.high() else 16 if not g.tp() else 12
    ob = g.loft([g.ring("x", X(u), Z(base(u)), Z(crown(u)), wide(u) * MM, 9 * MM, 5 * MM, n) for u in us], "Polymer", 0,
                relief)
    if not g.tp():      # a scoop on the left for the sling's loop
        hs.cut(ob, hs.cyl_y("scoop", L(48), 20 * MM, (X(680), 30.6 * MM, Z(196)), 56 if g.high() else 48))
    for s in SIDES:
        for u, v in ((700, 274), (893, 272)):
            g.pin(u, v, 9.6, s * (25.6 if u < 780 else 24.35), .25, "Dark", .1, 20)
            g.screw(u, v, 7.6, s * (25.6 if u < 780 else 24.35), .55, "Screw", .8 * s + u)


def sling_loop():
    g.pin(678, 194.7, 9, 19, 5, "Phosphate", .3, 24)
    g.pin(678, 194.7, 17, 23.4, 2.4, "Phosphate", .6, 32)
    if not g.tp():
        g.pin(678, 194.7, 7, 25.6, .5, "Screw", .3, 20)
    n = 40 if g.high() else 14 if not g.tp() else 8
    pts = []
    for i in range(n):
        a = 2 * math.pi * i / n
        c, s = math.cos(a), math.sin(a)
        du = 27 * math.copysign(min(1, abs(c) * 1.6), c) + 18 * c * (abs(c) > .5)
        dv = 19 * s
        t = -.35
        pts.append((X(679 + du * math.cos(t) - dv * math.sin(t)), 22.4 * MM, Z(212 + du * math.sin(t) + dv * math.cos(t))))
    g.wire(pts, 1.75, "Phosphate", closed=True)


# ---------------------------------------------------------------- the folded stock
def stock():
    arm = ([(83, 255)] + [(57 + 25.5 * math.cos(a), 247 + 25 * math.sin(a)) for a in
                          np.linspace(-.05, -math.pi + .15, 10 if g.high() else 6 if not g.tp() else 4)] +
           [(27, 275), (22, 304), (23.5, 309), (29, 312), (315, 312), (330, 303), (340, 290), (341.5, 268), (338, 259),
            (330, 255)])
    for s in SIDES:
        g.slab(arm, 1.8, "Phosphate", .5, s * 17.6)
        g.pressed([(84, 281.5, 252, 281.5)], 12, 1.7, s * 18.5, "Bead", 1.5)
        g.pin(296, 287, 9.6, s * 18.5, 1.3, "Phosphate", .9, 24)
    g.pin(57, 247, 9.5, -18.5, 1.4, "Phosphate", .9, 24)
    # On the left the hinge ends in a big round button on its own plate.
    g.slab([(18, 300), (24, 310), (36, 312), (74, 300), (81, 291), (50, 252), (40, 250), (32, 258)], 1.6, "Phosphate", .5, 19.4)
    g.turned([(0, 8.2), (2.2, 8.2), (2.3, 7.4), (3.4, 7.0), (3.4, 3.2), (4.2, 3.0), (4.2, 1.2)], "Phosphate",
             (X(39), 20 * MM, Z(284)), "y", .4, 32)
    # The pan that joins the arms, the lug it locks on and the hinge plate on the receiver.
    g.slab([(60, 300), (322, 300), (312, 317), (278, 318.5), (205, 320), (98, 322), (60, 322)], 32, "Phosphate", .6)
    g.slab([(277, 312), (314, 312), (311, 324), (302, 326), (277, 326)], 24, "Phosphate", .6)
    bracket = g.slab([(51, 199), (54, 191), (60, 187.5), (84, 187.5), (84, 250), (49, 235)], 26, "Phosphate", .6)
    if not g.tp():      # bent from one plate: open at the back and above
        hs.cut(bracket, g.solid([(40, 180), (79, 180), (79, 246), (40, 246)], 22))
        g.turned([(-12.5, 2.4), (12.5, 2.4)], "Blued", (X(57), 0, Z(247)), "y", .1, 14)
    # The curved strut, with daylight through it.
    curve = [(222, 318), (200, 324.5), (178, 334), (152, 350), (128, 371), (108, 398), (99, 415), (90, 430), (80, 438.5),
             (70, 442.5), (66, 443)]
    strut = g.slab(curve + [(70, 318)], 21, "Phosphate", .6)
    hs.cut(strut, g.solid([(100, 310), (166, 310), (152, 324), (132, 338), (119, 351), (112, 356.5), (106, 357.5),
                           (101, 355), (99.5, 350)], 60))
    # The butt: a long pressed shell and the liner inside it.
    v = np.array([279, 288, 300, 330, 400, 470, 500, 512, 524, 532, 536.])
    a = np.array([30, 17, 11, 11.5, 14, 17.5, 20, 23.5, 30, 38, 45.])
    b = np.array([66, 67, 67, 66, 59, 54, 51.5, 51, 51, 51, 50.5])
    w = np.array([13, 14.5, 15, 15, 15, 14.5, 13.5, 12.4, 10, 7, 3.5])
    vs = np.arange(279, 536.1, 1.5) if g.high() else v if not g.tp() else v[[0, 2, 5, 7, 9, 10]]
    at = lambda t, k: float(g.curve(t, v, k))
    n = 80 if g.high() else 16 if not g.tp() else 10
    g.loft([g.ring("z", Z(t), X(at(t, a)), X(at(t, b)), at(t, w) * MM, 6.5 * MM, .8 * MM, n) for t in vs], "Phosphate", .4)
    g.slab([(50, 300), (80, 300), (74, 420), (69, 443), (64, 500), (59, 525), (54.5, 532), (50, 532)], 20, "Phosphate", .6)


# ---------------------------------------------------------------- what moves
def bolt():
    d = -COCKED if FIRST else 0
    g.slab([(405 + d, 155), (527 + d, 155), (527 + d, 219), (405 + d, 219)], 27, "Bright", .6)
    if g.high():
        g.screw(415 + d, 209, 6, -13.5, .5, "Screw", .5)
        g.slab([(425 + d, 205), (520 + d, 205), (520 + d, 213), (425 + d, 213)], .7, "Bright", .2, -13.6)


def knob():
    d = -COCKED if FIRST else 0
    v0 = 143.
    k = g.knurl(1.1, .3)
    z = lambda v: (v0 - v) / PX
    ob = g.turned([(z(146), 5), (z(141), 9.3), (z(140), 9.3), (z(130.5), 9.6), (z(128.5), 9.6), (z(127.5), 10.6),
                   (z(101), 10.6), (z(99), 9.9)], "Phosphate", (X(720.5 + d), 0, Z(v0)), "z", .3, 36,
                  lambda x, t, r: k(x, t, r) if x > z(126.5) and x < z(100.6) else
                  (-.35 * abs(math.sin(x * math.pi / 1.3)) if x < z(131) else 0))
    # You sight through a notch in its crown.
    notch = hs.box("notch", (30 * MM, 8 * MM, 10 * MM), (0, 0, 0))
    notch.location = (X(720.5 + d), 0, Z(112) + 5 * MM)
    hs.cut(ob, notch)
    g.slab([(655 + d, 141.5), (757 + d, 143.5), (757 + d, 147), (655 + d, 146)], 9.6, "Phosphate", .4)


def magazine():
    ob = g.slab([(422, 530), (503, 530), (503, 645), (422, 645)], 22.6, "Blued", 1.4)
    g.slab([(420.5, 645), (504.5, 645), (504.5, 651), (502, 653), (423, 653), (420.5, 651)], 24.4, "Blued", .5)
    for s in SIDES:
        g.pressed([(435, 543, 435, 550), (465, 543, 465, 550)], 5, .7, s * 11.3, "Blued", .9)
    g.lettering("32", 462, 577, 6, 11.3, "Stamp")


BODY = [receiver, cover, beads, rear_sight, front_sight, barrel, trigger_group, grip, handguard, sling_loop, stock,
        magazine]
GROUPS = [("body", BODY), ("slide", [bolt, knob])]
FIRST = True


def closeup(c, n, name):
    """More texture at the back and on top, where the eye is; less underneath and on the far side."""
    u = c.x * g.FRAME[2] + 432
    f = 1.25 if u < 360 else 1. if u < 760 else .85
    if n.z > .5:
        f *= 1.2
    if n.y < -.5:
        f *= .8
    if n.z < -.6:
        f *= .7
    if name == "Dark" or name == "Bright" and n.y > -.5:
        f *= .3
    return f


if "--preview" in sys.argv:
    d = {"high": hs.HIGH, "low": hs.LOW, "tp": g.TP}[option("--detail", "low")]
    FIRST = d is not g.TP
    ob = g.assemble(GROUPS, d)
    g.settle(ob)
    g.snapshots([ob], option("--preview", "/tmp"), option("--views", "side,left,eye,rear").split(","), d["name"])
else:
    maps, only = os.path.abspath(option("--maps", "/tmp/uzi_maps")), option("--only", "fp,tp").split(",")
    fin_py = os.path.join(HERE, "finish.py")
    if "fp" in only:
        g.produce(GROUPS, hs.LOW, "smg_fp", "assets/weapons/snatched/uzi_fp.gltf", fin_py, maps + "/fp", 2048, 2048,
                  FP_SHIFT, closeup=closeup)
    if "tp" in only:
        FIRST = False
        g.produce(GROUPS, g.TP, "smg", "assets/weapons/enemy/smg.gltf", fin_py, maps + "/tp", 1024, 1024,
                  one_mesh="smg", cage=.0025, ray=.006, margin=.003)
