"""The Uzi's surface, worked out on its baked maps (raw_assets/_lib/fieldwear.py), for the player's and the enemy's.

  python3 raw_assets/weapons/uzi/finish.py --maps <dir>/fp --out assets/weapons/snatched/textures --name smg_fp [--fast]
  python3 raw_assets/weapons/uzi/finish.py --maps <dir>/tp --out assets/weapons/enemy/textures --name smg --size 1024

Whose is it?   Army surplus that has passed through a dozen hands; the triad keeps a crate of them behind a restaurant.
How is it kept? It isn't: wiped with whatever oil there was, never scrubbed. Grime in the seams, a little rust bloom.
Of what?       Folded sheet steel under a thin black phosphate that has gone grey and greasy; black moulded grips, shiny
               where they're held; a bare steel bolt; a blued magazine with its sides rubbed.
CONDITION      0.5: worn where the lid, the knob, the magazine and the stock's rivets rub, and only there.
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../_lib"))
from fieldwear import Surface, mix, ramp

opt = lambda name, default: sys.argv[sys.argv.index(name) + 1] if name in sys.argv else default
NAME, SIZE, FAST = opt("--name", "smg_fp"), int(opt("--size", 2048)), "--fast" in sys.argv
P = 1 / 2244.44                 # metres a pixel of the photo
U, V = lambda u: (u - 432) * P, lambda v: (302 - v) * P
at = lambda u, v, y=0.: (U(u), y * .001, V(v))
box = lambda u, v, y: (u * P, y * .001, v * P)

gun = Surface(opt("--maps", ""), 2 if FAST else 1)
x, y, z = gun.pos.T
k = lambda table, default=0.: gun.per_kind(table, default)
is_ = gun.is_
broad, mid, fine, tiny = gun.noise(.06, 1), gun.noise(.014, 2), gun.noise(.003, 3, 2), gun.noise(.0008, 4, 2)
grunge, grease, mottle = gun.scan("grunge", .085, .2), gun.scan("grease", .075, 1.3), gun.scan("mottle", .09, .7)
hair, web, long = gun.scan("hairlines", .06, .08), gun.scan("scratch_web", .07, .35), gun.scan("scratch_long", .09, -.1)
chips = np.maximum(gun.scan("chips_a", .105, .5), gun.scan("chips_b", .125, -1.1))
nicks = np.maximum(gun.scan("chips_b", .046, .9, (.2, .1)), gun.scan("chips_a", .038, 2.1))
metal_ = is_("Phosphate", "Bead", "Blued", "Bright", "Screw", "Stamp")
coat = is_("Phosphate", "Bead", "Stamp")

# ---------------------------------------------------------------- what touches it
rub = sum(w * gun.zone(c, r) for w, c, r in [
    (.65, at(645, 141), box(125, 10, 9)),                                                          # the knob's track
    (.45, at(300, 146), box(120, 12, 24)), (.35, at(800, 150), box(30, 14, 24)),                   # the lid's shoulders
    (.60, at(137, 88), box(60, 12, 26)), (.60, at(915, 100), box(44, 12, 26)),                     # tops of the ears
    (.50, at(475, 520, 20), box(40, 40, 8)), (.55, at(476, 318, 20), box(30, 30, 8)),              # catch and selector
    (.45, at(84, 200), box(12, 70, 30)), (.55, at(40, 290, 20), box(40, 40, 10)),                  # the back; the hinge
    (.35, at(296, 287, 19), box(26, 26, 8)), (.45, at(30, 510), box(40, 40, 24)),                  # the butt's toe
    (.60, at(462, 640), box(60, 20, 20)), (.45, at(1085, 224), box(26, 40, 40)),                   # floor plate, muzzle
    (.35, at(460, 220, -19), box(90, 12, 6)), (.30, at(560, 390), box(60, 14, 8))])                # under the port; the guard
hands = np.clip(sum(w * gun.zone(c, r) for w, c, r in [
    (1., at(400, 420), box(80, 120, 40)), (.8, at(800, 270), box(130, 50, 40)), (.5, at(430, 270), box(110, 40, 40)),
    (.4, at(462, 600), box(60, 60, 30))]), 0, 1)

# A bead stands on the sheet it was pressed from, which the bake takes for an edge: only its crown gets rubbed.
bead = is_("Bead")
gun.edge, gun.rim = np.where(bead, 0, gun.edge), np.where(bead, .20 + .25 * ramp(np.abs(gun.nor[:, 1]), .5, .95) * ramp(mid, .2, 1.4), gun.rim)

# ---------------------------------------------------------------- the metals and mouldings as made
base = k({"Phosphate": (.0300, .0295, .0290), "Bead": (.0300, .0295, .0290), "Stamp": (.0300, .0295, .0290), "Polymer": (.0100, .0100, .0102), "Blued": (.030, .033, .040),
          "Bright": (.27, .262, .25), "Screw": (.050, .049, .048), "Paint": (.42, .41, .36), "Dark": (.004, .004, .004)})
rough = k({"Phosphate": .43, "Bead": .42, "Stamp": .43, "Polymer": .43, "Blued": .36, "Bright": .34, "Screw": .42, "Paint": .7, "Dark": .9})
metal = k({"Phosphate": .80, "Bead": .80, "Stamp": .80, "Blued": 1., "Bright": 1., "Screw": 1.})
base = base * (1 + .04 * mid + .06 * broad + .03 * fine + .14 * (mottle - .5))[:, None]
# Phosphate drinks oil: blotches where it's dark and smooth, and dry grey ones where it was wiped off.
oiled = ramp(.55 * broad + .5 * mid + 1.6 * (grease - .25) + .7 * hands, -.35, 1.0)
base = np.where(coat[:, None], mix(base * (1.18, 1.17, 1.14), base * (.78, .79, .82), oiled), base)
rough = rough + coat * (.07 - .15 * oiled) + .38 * (grunge - .29) + .035 * mid
rough = rough + is_("Polymer") * (.06 * broad + .05 * mid) + is_("Blued", "Bright") * .07 * mid
height = 5e-6 * tiny * coat + 8e-6 * tiny * is_("Polymer") + 3e-6 * tiny * is_("Blued", "Bright")
base = np.where(is_("Polymer")[:, None], base * (1 + .25 * ramp(-oiled + .3 * grunge, -.6, 0))[:, None], base)

# ---------------------------------------------------------------- handling and wear
shine = hands * ramp(grunge + .2 * grease + .5 * gun.rim, .2, .75)
rough = rough - .20 * shine * is_("Polymer") - .08 * shine * coat
# Corners go first, and only where something rubs. Flats are polished long before they're bare.
wear = (.50 * gun.edge * (.55 + .75 * rub + .25 * broad) + .24 * gun.rim * (.3 + 1.1 * rub) + .16 * rub
        + .42 * nicks * ramp(gun.rim + .5 * rub + .1 * mid, .45, 1.1) + .05 * mid + .05 * fine) - .30 * gun.cavity
line = np.maximum(ramp(web, .17, .36) * ramp(mid - broad + 1.2 * rub, .7, 1.7), ramp(long, .30, .52) * ramp(rub + .4 * broad, .3, 1.))
through = ramp(wear + .16 * line, .52, .68) * is_("Phosphate", "Bead", "Blued", "Screw")
thin = ramp(wear + .20 * line + .10 * (grunge - .29), .20, .60) * coat     # rubbed thin first: greyer, smoother
base = mix(base, (.072, .072, .070), .60 * thin)
rough = rough - .12 * thin
bare = np.array((.215, .210, .200), np.float32) * (1 + .08 * fine + .10 * mid)[:, None]
base, rough, metal = mix(base, bare, .80 * through), mix(rough, .33 + .10 * hair + .12 * grunge, through), mix(metal, 1., through)
# Bare steel that nobody oils goes brown; so do the corners where damp sits.
rust = np.maximum(.55 * through * ramp(grunge + .22 * broad + .1 * fine, .46, .76),
                  metal_ * ramp(gun.cavity + .30 * nicks + .14 * mid + .10 * broad, .92, 1.35) * .6) * ~is_("Bright")
base, rough, metal = mix(base, (.050, .027, .015), .75 * rust), mix(rough, .82, rust), metal * (1 - .85 * rust)
score = np.maximum(ramp(hair, .13, .34), .7 * ramp(web, .15, .4)) * metal_ * np.clip(.12 + .7 * rub + .35 * gun.rim + .12 * mid, 0, 1)
base, rough = mix(base, bare * .55, .25 * score * (1 - rust)), rough - .06 * score
# Pale scuffs on the plastic: it never shines like metal.
scuff = is_("Polymer") * ramp(web, .14, .34) * ramp(gun.rim + .5 * mid - .6 * gun.cavity, .3, 1.2)
base, rough = mix(base, (.045, .044, .042), .45 * scuff), rough + .12 * scuff
# The bolt is drawn along its length, with powder burnt on.
streak = gun.noise(.0011, 11, 2)
base = np.where(is_("Bright")[:, None], base * (1 + .10 * streak)[:, None], base)

# ---------------------------------------------------------------- soot, oil, dust
soot = (.95 * gun.zone(at(463, 187, -14), box(90, 44, 14)) + .6 * gun.zone(at(500, 150, -19), box(110, 26, 8)) * ramp(mid + broad, -1., 1.)
        + .9 * ramp(x, U(1072), U(1094)) + .35 * gun.zone(at(646, 143), box(130, 9, 8)))
soot = np.clip(soot * (.62 + .12 * mid + 1.2 * (grunge - .25)), 0, .85)
base, rough, metal = mix(base, (.012, .011, .010), soot), mix(rough, .78, soot), metal * (1 - .7 * soot)
grime = ramp(gun.cavity + .10 * mid + .18 * (grunge - .29), .30, .74)
base, rough = mix(base, (.0135, .0120, .0100), .85 * grime), mix(rough, .60, .7 * grime)
dust = ramp(gun.cavity, .10, .34) * (1 - ramp(gun.cavity, .5, .8)) * ramp(grunge + .1 * mid, .26, .60) * ramp(gun.nor[:, 2], -.3, .8)
base, rough = mix(base, (.105, .090, .068), .20 * dust), mix(rough, .88, .5 * dust)
smear = ramp(grease, .20, .55) * ramp(broad - mid, -.6, 1.3)
base, rough = mix(base, (.060, .056, .050), .05 * smear), rough + .07 * smear * is_("Blued", "Polymer")

# The stamps: struck into the steel, pale with old polish and dust.
stamp = is_("Stamp")
height -= 1.4e-4 * stamp
base, rough = mix(base, (.115, .110, .098), stamp * (.62 + .2 * mid)), mix(rough, .62, stamp)
paint = is_("Paint")
base = mix(base, (.05, .048, .042), paint * ramp(grunge + .5 * chips, .30, .62))
height -= 1.5e-5 * line * metal_ + 1.0e-5 * through + 1.2e-5 * score - 8e-6 * rust * tiny

gun.save(opt("--out", ""), NAME, base, rough, metal, height, None, size=SIZE // (2 if FAST else 1))
print("%s: bare steel on %.1f%% of the finish, rust on %.1f%%" % (NAME, 100 * through[coat].mean(), 100 * (rust > .4)[metal_].mean()))
