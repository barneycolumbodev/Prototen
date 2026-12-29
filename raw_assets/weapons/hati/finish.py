"""The Hati's finish, over the maps build.py bakes (docs/design.md 4.20). System Python, NumPy + SciPy + Pillow:

  python3 raw_assets/weapons/hati/finish.py --maps <dir> --out assets/weapons/hati/textures [--fast]

A dark tungsten hard coat over aluminium and steel. Its owner sprayed it white, once, out of a can: thin at the
edges of the pattern, fogged over whatever was next to it. Then it was used. Hands, slings, kit and door frames have
taken the paint off every corner and polished the metal under it; the can has cooked its own white brown; soot has
blown back out of the port and the regulator, and oil holds dust in the corners.
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../_lib"))
from fieldwear import Surface, mix, ramp

opt = lambda name, default: sys.argv[sys.argv.index(name) + 1] if name in sys.argv else default
MAPS, OUT = opt("--maps", "/tmp/hati_maps"), opt("--out", "assets/weapons/hati/textures")
gun = Surface(MAPS, 2 if "--fast" in sys.argv else 1)
P = .0009
U, V = (lambda u: (780 - u) * P), (lambda v: (155 - v) * P)
at = lambda u, v, y=0: (U(u), y * P, V(v))
box = lambda u, v, y: (u * P, y * P, v * P)
x, y, z = gun.pos.T
k = gun.per_kind

# ---------------------------------------------------------------- what's underneath
coat = k({"Receiver": (.034, .033, .032), "Optic": (.022, .022, .023), "Lower": (.026, .0255, .025), "Rail": (.021, .021, .021),
          "Magazine": (.021, .021, .0215), "Can": (.064, .060, .056), "Steel": (.070, .069, .067), "Fastener": (.018, .018, .019),
          "Polymer": (.019, .019, .020), "Checker": (.017, .017, .018), "Rubber": (.013, .013, .014), "Void": (.004, .004, .004),
          "Laser": (.150, .118, .078), "Tape": (.017, .017, .018), "Engrave": (.012, .012, .012), "Scribe": (.30, .29, .275),
          "Brass": (.42, .27, .10), "Glass": (.010, .008, .020), "Lamp": (.12, .01, .006), "Label": (.36, .34, .27)}, (.02, .02, .02))
rough = k({"Receiver": .47, "Optic": .52, "Lower": .46, "Rail": .50, "Magazine": .43, "Can": .44, "Steel": .34, "Fastener": .42,
           "Polymer": .62, "Checker": .74, "Rubber": .84, "Void": .85, "Laser": .66, "Tape": .80, "Engrave": .7, "Scribe": .33,
           "Brass": .32, "Glass": .06, "Lamp": .3, "Label": .72}, .6)
metal = k({"Receiver": .55, "Optic": .35, "Lower": .55, "Rail": .5, "Magazine": .8, "Can": 1., "Steel": 1., "Fastener": .8,
           "Scribe": 1., "Brass": 1.})
bare = k({"Receiver": (.40, .395, .385), "Optic": (.40, .395, .385), "Lower": (.30, .295, .285), "Rail": (.27, .265, .255),
          "Magazine": (.21, .205, .20), "Can": (.24, .23, .215), "Steel": (.33, .325, .31), "Fastener": (.25, .245, .235)}, (.0, .0, .0))
is_metal = k({n: 1. for n in ("Receiver", "Optic", "Lower", "Rail", "Magazine", "Can", "Steel", "Fastener")})

broad, mid, fine = gun.noise(.055, 1), gun.noise(.013, 2), gun.noise(.0028, 3, 2)
chips = np.maximum(gun.scan("chips_a", .105, .5), gun.scan("chips_b", .125, -1.1, (.3, .6)))
nicks = np.maximum(gun.scan("chips_b", .046, .9, (.2, .1)), gun.scan("chips_a", .038, 2.1))
grunge, runs = gun.scan("grunge", .085, .2), gun.scan("runs", .11, 0)
web, long, hair = gun.scan("scratch_web", .070, .35), gun.scan("scratch_long", .085, -.4), gun.scan("hairlines", .060, .08)
grease, mottle = gun.scan("grease", .075, 1.3), gun.scan("mottle", .09, .7)

# ---------------------------------------------------------------- where it gets handled
rub = np.zeros_like(x)
for weight, centre, reach in [
        (.62, at(610, 116, 19), box(96, 17, 14)), (.35, at(590, 154, 24), box(60, 16, 10)),        # the charging hand's knuckles
        (.80, at(618, 243, 0), box(26, 30, 60)), (.60, at(726, 250, 0), box(26, 26, 60)),            # magazines hunting for the well
        (.62, at(440, 150, 0), box(20, 60, 60)), (.45, at(476, 97, 0), box(20, 12, 40)),             # the nose, on every door frame
        (.45, at(960, 101, 0), box(60, 14, 40)), (.35, at(1003, 134, 0), box(16, 40, 40)),           # cheek and sling
        (.50, at(885, 165, 20), box(44, 14, 22)), (.35, at(700, 18, 0), box(60, 12, 60)),            # sling loop; the hood's brow
        (.45, at(620, 355, 0), box(60, 40, 60)), (.40, at(1100, 250, 0), box(40, 30, 60)),           # what it gets set down on
        (.40, at(500, 118, 20), box(60, 22, 14)), (.30, at(560, 82, 0), box(16, 14, 40))]:
    rub += weight * gun.zone(centre, reach)
hands = sum(w * gun.zone(c, r) for w, c, r in [
    (.8, at(660, 200, 0), box(90, 50, 60)), (.7, at(860, 280, 0), box(80, 80, 60)), (.6, at(527, 215, 0), box(50, 50, 60)),
    (.7, at(500, 125, 20), box(60, 34, 20)), (.5, at(950, 120, 0), box(70, 40, 60)), (.5, at(880, 185, 0), box(60, 30, 60))])

# ---------------------------------------------------------------- the white
# How much landed: all of it on the upper, the sight and the stock's cap; a fog of it on what's beside them.
sprayed = k({"Receiver": 1., "Optic": 1., "Laser": .55, "Rail": .30, "Fastener": .55, "Can": 1., "Lower": .12, "Magazine": 0., "Engrave": .7,
             "Polymer": .05, "Checker": .02, "Rubber": .08, "Steel": .05, "Tape": .05, "Scribe": 0., "Label": .16, "Void": .30})
low = ramp(z, V(172), V(214))              # the lower only caught the fog off the upper
sprayed = np.where(gun.is_("Lower") & (z < V(172)), .17 * low ** 2.2, sprayed)
sprayed = np.where(gun.is_("Lower") & (z >= V(172)), .17, sprayed)
# The sight's mount, deck and the inside of its hood were under it: next to nothing got in.
sprayed = np.where(gun.is_("Lower") & (z > V(94)), .13, sprayed)
sprayed = np.where(gun.is_("Fastener", "Polymer", "Steel", "Checker", "Rubber") & (z < V(196)), .05, sprayed)
mag = gun.is_("Magazine")
sprayed = np.where(mag, .24 * gun.zone(at(676, 288, 0), box(74, 34, 60)), sprayed)             # one pass across the magazine
knob = gun.zone(at(552, 118, 46), box(22, 24, 24)) > 0
sprayed = np.where(knob, .10, sprayed)
sprayed = np.where(gun.is_("Fastener") & (np.hypot(y + 42 * P, z - V(149)) < 16 * P), .34, sprayed)      # the light
sprayed = np.where(gun.is_("Can"), .92 * ramp(x, U(306), U(352)), sprayed)
sprayed = np.where(gun.is_("Receiver") & (z < V(170.5)), .7, sprayed)

# What takes it off again. A threshold on real chips and nicks, pushed by edges, corners and hands.
wear = (.66 * gun.edge + .40 * gun.rim + .66 * rub + .22 * ramp(broad, .0, 1.6)
        + .54 * chips * ramp(.55 * mid + .5 * broad + 1.9 * rub + .9 * gun.rim, .05, 1.05)
        + .34 * nicks * ramp(gun.rim + .8 * rub + .25 * mid, .10, .75)
        + .085 * fine + .07 * mid + .22 * (grunge - .29))
wear -= .30 * gun.cavity + .13 * gun.is_("Optic")     # the sight is what he looks after
line = np.maximum(ramp(web, .13, .30) * ramp(mid - broad + rub, .1, 1.1), ramp(long, .24, .46) * ramp(broad + rub * 1.2, .1, 1.0))
line = np.maximum(line, .8 * ramp(hair, .16, .30) * ramp(rub + .35 * gun.rim + .2 * mid, .25, .7))
gone = ramp(wear + .66 * line, .455, .53)                              # white off, hard coat showing
through = ramp(wear + .26 * line - .10 * (1 - gun.rim), .66, .78)       # hard coat off too
hard = k({"Receiver": 1., "Optic": .8, "Lower": .62, "Rail": .7, "Magazine": .58, "Can": .5, "Fastener": .75, "Steel": .6})
polish = ramp(.78 * gun.edge + .30 * gun.rim + .55 * rub + .30 * nicks * gun.rim + .10 * fine + .08 * mid + .30 * line, .66, .96)
through = np.maximum(through, polish) * hard * is_metal * ramp(gun.cavity, .75, .35)

thick = np.clip(sprayed * (1 + .10 * mid + .05 * fine) + .16 * (sprayed - .5) * broad * (sprayed < .95), 0, 1)
speckle = gun.noise(.0006, 9, 2)
# A full coat hides the metal. Overspray is a fog of droplets too fine to see: it greys what's under it.
fog = np.clip(thick * (1 + .22 * mid + .20 * broad) + .10 * speckle * np.sqrt(np.clip(sprayed, 0, 1)), 0, .8)
film = np.where(sprayed > .9, ramp(thick, .30, .70) * (1 - .22 * np.clip(rub + .5 * hands, 0, 1) * ramp(grunge, .2, .6)), fog)
paint = film * (1 - gone) * (1 - k({"Glass": 1., "Lamp": 1., "Brass": 1., "Scribe": 1.}))

# ---------------------------------------------------------------- colour, sheen, relief: from the metal out
base = coat * (1 + .10 * mid[:, None] + .16 * (mottle - .5)[:, None])
rough = rough + .10 * (grunge - .29) + .05 * mid - .10 * hands * is_metal
bright = through * (1 - .25 * ramp(grunge, .3, .7))
base = mix(base, bare * (1 + .06 * fine)[:, None], bright)
rough = mix(rough, .30 + .10 * hair + .06 * fine + .10 * grunge, bright)
metal = np.maximum(metal, bright)
# Scoring on the dark metal: hairlines, only where it's touched.
score = np.maximum(ramp(hair, .12, .34), .8 * ramp(web, .14, .4)) * is_metal * np.clip(.16 + .75 * rub + .5 * gun.rim + .15 * mid, 0, 1)
base = mix(base, bare * .62, .42 * score * (1 - paint))
rough = rough - .06 * score

# The can: straw and violet where it's run hottest, and what is left of its white has cooked.
heat = ramp(x, U(420), U(276)) * gun.is_("Can")
tint = np.stack([np.interp(heat + .06 * mid, [0, .45, .68, .84, 1], c) for c in ((1, 1.05, 1.22, 1.0, .72), (1, .98, .92, .78, .74), (1, .90, .62, .82, .98))], -1)
base = np.where(gun.is_("Can")[:, None], base * tint.astype(np.float32), base)

white = np.empty_like(base)
# Judged in the game's Mobile renderer. Compatibility shows it a good deal brighter.
white[:] = (.365, .368, .366)
white *= (1 + .060 * broad + .035 * mid + .020 * fine)[:, None]
white = mix(white, (.150, .137, .114), .60 * ramp(grunge, .20, .56) * ramp(broad, -.9, 1.1))             # ingrained dirt
white = mix(white, (.092, .082, .066), .50 * ramp(runs, .13, .30) * ramp(-mid + broad, -.3, 1.4))         # runs
white = mix(white, (.064, .059, .051), .48 * hands * ramp(grunge + .2 * grease, .22, .62))                # hands
cooked = np.stack([np.interp(heat * 1.25 + .12 * mid + .08 * broad, [.05, .25, .5, .75, 1], c) for c in ((.33, .27, .150, .056, .023), (.32, .215, .094, .035, .019), (.295, .150, .050, .022, .016))], -1)
white = np.where(gun.is_("Can")[:, None], cooked.astype(np.float32) * (1 + .12 * fine)[:, None], white)
base = mix(base, white, paint)
rough = mix(rough, .60 + .05 * fine + .10 * (grunge - .29) - .13 * hands * ramp(grunge, .2, .6), paint)
metal = metal * (1 - paint)

# Soot out of the port, the regulator and the can's mouth; oil and dust in the corners.
soot = (.95 * gun.zone(at(735, 146, -24), box(78, 34, 14)) + .55 * gun.zone(at(790, 140, -22), box(100, 30, 14)) * ramp(mid, -.8, 1)
        + .95 * gun.zone(at(450, 116, 0), box(48, 30, 44)) + .9 * gun.zone(at(434, 150, 0), box(16, 44, 44)) + .6 * gun.zone(at(660, 118, 0), box(110, 11, 40)) * gun.cavity
        + 1.1 * ramp(x, U(286), U(270)) * gun.is_("Can"))
soot = np.clip(soot * (.66 + .10 * mid + .10 * fine + 1.5 * (grunge - .25)), 0, .94)
base = mix(base, (.012, .011, .010), soot)
rough = mix(rough, .80, soot)
metal = metal * (1 - .85 * soot)
soft = 1 - k({"Glass": 1., "Lamp": 1.})
oil = ramp(gun.cavity + .10 * mid + .16 * (grunge - .29), .34, .78) * soft
base = mix(base, (.020, .017, .013), .80 * oil)
rough = mix(rough, .52, .7 * oil)
dust = ramp(gun.cavity, .16, .42) * (1 - ramp(gun.cavity, .5, .8)) * ramp(grunge + .1 * mid, .24, .60) * ramp(gun.nor[:, 2], -.5, .7) * soft
base = mix(base, (.120, .102, .077), .30 * dust)
rough = mix(rough, .86, .5 * dust)
base = mix(base, (.088, .076, .060), .16 * ramp(grease, .16, .5) * soft * ramp(mid, -.5, 1))

# Relief, in metres: the film has a thickness, scratches a depth, moulded parts a grain.
height = 5.5e-5 * paint + 3e-6 * fine * paint - 2.2e-5 * line - 1.2e-5 * score - 1.2e-5 * bright
height += k({"Receiver": 1., "Lower": 1.6, "Optic": 1., "Polymer": 2.4, "Laser": 2.2, "Rubber": 2.4, "Can": 1.}) * 3.2e-6 * gun.noise(.0007, 21, 2)
height -= 9e-5 * k({"Engrave": 1.})
a, b = (x + z) / .0013, (x - z) / .0013
height += np.where(gun.is_("Checker"), 1.1e-4 * (np.abs((a % 1) - .5) + np.abs((b % 1) - .5)), 0)
weave = np.sin(x / .00035 * np.pi) * np.sin(z / .00035 * np.pi)
height += np.where(gun.is_("Tape"), 2.2e-5 * weave, 0)

gun.save(OUT, "hati", base, rough, metal, height, k({"Lamp": (1., .13, .06)}, (0, 0, 0)), size=1024 if "--fast" in sys.argv else 2048)
on = gun.is_("Receiver")
print("hati finish: white left on the upper %.0f%%, bare metal %.1f%%" % (100 * paint[on].mean(), 100 * through[on].mean()))
