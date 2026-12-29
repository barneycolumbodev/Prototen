"""M32A1 MGL, issued to the Grenadier.
Owner      A unit armourer rotates this launcher through the team.
Care       Clean glass and bores. Slight rub on the hinge and along the stock rails.
Materials  Olive ceramic frame, black hard-anodised drum, blued pins and moulded rubber.
CONDITION  0.30. The spring and latch have had more use than the barrel.
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../_lib"))
from fieldwear import Finish, finish_options, ramp

CONDITION = .30
MATERIALS = {
    "frame_cerakote": ("ceramic", (.056, .069, .047), .508, .17),
    "black_anodised": ("anodised", (.029, .036, .045), .365, .72),
    "blued_steel": ("blue", (.044, .049, .055), .319, .97),
    "bright_steel": ("machined", (.259, .255, .248), .308, 1.),
    "black_polymer": ("polymer", (.02, .024, .025), .548, 0.),
    "stippled_polymer": ("grip", (.013, .016, .016), .673, 0.),
    "rubber": ("rubber", (.012, .013, .014), .805, 0.),
    "bore_dark": ("recess", (.005, .006, .007), .63, .62),
    "aluminium_case": ("machined", (.517, .537, .566), .311, .985),
    "primer_brass": ("cartridge", (.669, .432, .152), .27, 1.),
    "lens_coated": ("glass", (.015, .022, .027), .087, .15),
    "lrf_lens": ("glass", (.019, .008, .044), .104, .34),
    "reticle_lamp": ("lamp", (.92, .08, .03), .258, 0.),
    "status_led": ("lamp", (.041, .622, .31), .24, 0.),
    "engraving": ("mark", (.338, .347, .338), .54, .54),
    "index_paint": ("mark", (.782, .754, .682), .62, 0.),
    "red_paint": ("mark", (.608, .03, .016), .54, 0.),
    "warning_yellow": ("mark", (.796, .57, .022), .56, 0.),
    "cable_jacket": ("rubber", (.011, .012, .013), .612, 0.),
}

gun = Finish(finish_options(), MATERIALS, CONDITION, seed=32)
x, y, z = gun.pos.T
nx, ny, nz = gun.nor.T
anodised = gun.is_("black_anodised")
radius = np.hypot(y, z + .046)
drum = anodised & (x > .0568) & (x < .1632) & (radius < .072)
wall = drum & (radius > .0704) & (abs(nx) < .5)
flute = drum & (radius < .0704) & (radius > .063) & (ny * y + nz * (z + .046) > .02)
latch = gun.zone((-.044, .022, .007), (.043, .034, .031))
hinge = gun.zone((.16, 0, -.119), (.05, .035, .038))
feed = gun.zone((.057, .01, -.045), (.023, .093, .083))
palm = gun.zone((-.014, 0, -.111), (.071, .025, .096))
fore = gun.zone((.208, 0, -.084), (.04, .029, .078))
cheek = gun.zone((-.191, 0, .042), (.071, .03, .041))
knob = gun.zone((.071, .03, .084), (.021, .016, .016))
stock = gun.zone((-.134, 0, .01), (.039, .02, .016))
gun.handle(.71 * palm + .55 * fore + .53 * latch + .52 * cheek + .59 * knob + .54 * hinge + .28 * feed,
           .78 * latch + .94 * hinge + .85 * feed + .74 * stock + .26 * fore, turn=.52)

# The turning tool goes around the drum. The end mill passes straight
# through the flutes, leaving a different sheen at the two lips.
turn = gun.noise((.00092, .06, .06), 326, 2)
gun.rough[wall] = (.337 + .027 * turn + .009 * gun.mid + .055 * gun.film)[wall]
gun.height[wall] = (5.e-6 * turn + 2.e-6 * gun.grain)[wall]
gun.coat(flute * .58, (.017, .022, .027), .473, .61)
gun.coat(.24 * drum * gun.rim, (.088, .09, .091), .29, .87)
track = wall * ramp(abs(x - .068), .00118, .0004)
gun.rough -= .101 * track
gun.height -= .000037 * track
gun.coat(track * ramp(gun.mid, -.98, .75) * .3, (.179, .185, .187), .274, .89)

# The left dial has a fluted edge and a short ivory index at its twelve.
dial = anodised & (y > .0244) & (y < .0327) & (np.hypot(x - .071, z - .084) < .013)
angle = np.arctan2(x - .071, z - .084)
land = dial * ramp(abs(ny), .68, .12)
gun.height += .00017 * land * np.cos(32 * angle)
gun.rough += .044 * land * np.cos(32 * angle)
index = dial * ramp(abs(angle), .085, .039) * ramp(y, .027, .028)
gun.coat(index, (.694, .671, .504), .557, 0.)
# The cheek piece has a fine mould seam. Grooves and raised diamonds
# interrupt the pebbled rubber on the shoulder pad.
riser = gun.is_("black_polymer") * ramp(z, .033, .042) * (x < -.14)
gun.height += .000091 * riser * ramp(abs(y), .00072, .00018)
pad = gun.is_("rubber") * ramp(-nx, .68, .94)
groove = ramp(abs(((z + .080) / .0125 + .5) % 1 - .5), .12, .048)
tread = np.cos((y + z) * 1745) * np.cos((y - z) * 1745)
gun.height += pad * (.000097 * tread - .00021 * groove)
gun.rough += .052 * pad * tread
# The game supplies the transparent reticle and glass on their own meshes.
gun.write("m32", {"reticle_lamp": (1., .1, .04), "status_led": (.1, 1., .55),
                  "lrf_lens": (.088, .009, .093)}, emission_size=512)
