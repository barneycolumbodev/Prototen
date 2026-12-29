"""The Governor. Black synthetic furniture and the large loop of the Henry.
Owner      A working lever gun, used often, wiped down at the end of the day.
Care       The case mouth and bolt polish the port. Fibres and flats stay clean.
CONDITION  0.27. Thin bluing inside the lever, oil in the serrations.
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../_lib"))
from fieldwear import Finish, finish_options, ramp

CONDITION = .27
MATERIALS = {
    "blued_steel": ("blue", (.04, .048, .061), .276, .97),
    "barrel_blued": ("blue", (.033, .039, .047), .305, .98),
    "black_synthetic": ("polymer", (.02, .021, .023), .557, 0.),
    "synthetic_stipple": ("grip", (.011, .012, .013), .698, 0.),
    "rubber": ("rubber", (.012, .011, .01), .794, 0.),
    "bright_steel": ("machined", (.392, .397, .4), .273, .992),
    "screw_blued": ("machined", (.068, .071, .083), .309, .98),
    "port_dark": ("recess", (.004, .004, .005), .677, .42),
    "brass": ("cartridge", (.748, .493, .177), .239, 1.),
    "lead": ("cast", (.172, .164, .16), .502, .771),
    "engraving": ("mark", (.263, .264, .257), .355, .93),
    "fiber_red": ("lamp", (1., .085, .025), .22, .02),
    "fiber_green": ("lamp", (.226, 1., .109), .22, .02),
}

gun = Finish(finish_options(), MATERIALS, CONDITION, 45)
x, y, z = gun.pos.T
nx, ny, nz = gun.nor.T
blue = gun.is_("blued_steel")
turn = gun.is_("barrel_blued")
synthetic = gun.is_("black_synthetic")
checkering = gun.is_("synthetic_stipple")
hardware = gun.is_("screw_blued")
loop = blue & (x < .056) & (z < -.042) & (abs(y) < .0045)
spur = hardware & (x < -.02) & (x > -.048) & (z > -.015)
action = blue & (x > -.033) & (x < .116) & (z > -.039)
bolt = gun.is_("bright_steel") & (x < .09)

# The sides of the action were polished lengthwise. The turned barrel,
# magazine tube, hammer spur and the four slotted plugs catch a narrower light.
flat = action * ramp(abs(ny), .62, .97)
draw = gun.noise((.063, .0017, .00093), 46, 2)
lathe = gun.noise((.00129, .026, .026), 47, 2)
gun.height += 4.e-6 * (draw * flat + lathe * turn)
gun.rough += .019 * (draw * flat + lathe * turn)
gun.rough -= .037 * flat
gun.base *= (1 + (.148 * gun.mid + .61 * (gun.film - .16)) * action)[:, None]
port = action * (y < -.011) * gun.zone((.055, -.015, .003), (.038, .008, .016))
finger = loop * ramp(nz, -.1, .73)
crest = spur * ramp(nz, .19, .85)
rim = turn * ramp(x, .47, .507)
palm = gun.zone((-.088, 0, -.038), (.084, .044, .047))
support = gun.zone((.18, 0, -.023), (.11, .04, .048))
handled = (synthetic | checkering) * (palm + support)
gun.handle(.84 * handled + .76 * loop + .92 * spur + .67 * bolt + .25 * flat,
           .52 * action + .69 * loop + .39 * finger + .46 * hardware + .61 * crest + .83 * rim,
           turn=-.31)
gun.coat(port * gun.edge * .32, (.283, .27, .256), .288, .97)
gun.coat(crest * gun.rim * .42, (.249, .248, .238), .234, .982)
# The lever wears on the inside, where the glove draws it shut.
gun.coat(.44 * finger * ramp(gun.film + .24 * gun.mid, -.11, .62),
         (.197, .189, .181), .215, .985)
gun.rough[bolt] = (.236 + .021 * draw - .076 * gun.film)[bolt]

# The fine pebble in the mould has a finer finish at the centre line.
# Leave the coarser, raised panels open where the support hand wraps around.
seam = synthetic * ramp(abs(y), .00091, .00016) * ramp(abs(nz), .62, .93)
pebble = ramp(.84 * gun.fine + .42 * gun.grain, -.036, .79) * checkering
gun.height += .000067 * seam + .000103 * pebble
gun.base *= (1. + .15 * pebble + .082 * seam - .08 * handled)[:, None]
gun.rough -= .062 * pebble + .054 * seam
gun.write("governor", {"fiber_red": (1., .12, .04), "fiber_green": (.3, 1., .12)})
