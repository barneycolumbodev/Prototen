"""MP5/SD-L. A worn patrol gun with a clean sight and fresh can.
Care       Oiled carrier and cocking tube. The magazine is polished on its shoulders.
Materials  Satin enamel over stamped steel, black rubber, hardcoat and dyed polymer.
CONDITION  0.32. Small chips along the folds, a clean glass seat.
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../_lib"))
from fieldwear import Finish, finish_options, ramp

CONDITION = .32
MATERIALS = {
    "black_enamel": ("paint", (.018, .021, .023), .344, .232),
    "black_oxide": ("blue", (.026, .032, .038), .357, .931),
    "bolt_steel": ("machined", (.181, .188, .198), .274, .972),
    "black_polymer": ("polymer", (.019, .019, .02), .541, 0.),
    "stippled_polymer": ("grip", (.011, .012, .011), .655, 0.),
    "black_anodised": ("anodised", (.024, .028, .032), .427, .572),
    "suppressor_coat": ("ceramic", (.026, .027, .029), .462, .326),
    "rubber": ("rubber", (.009, .01, .009), .679, 0.),
    "bore_dark": ("recess", (.004, .005, .005), .602, .57),
    "brass": ("cartridge", (.675, .438, .164), .253, .995),
    "bullet_jacket": ("cartridge", (.683, .302, .139), .264, .992),
    "lens_coated": ("glass", (.005, .015, .021), .107, .08),
    "laser_window": ("lamp", (.104, .941, .259), .171, 0.),
    "reticle_lamp": ("lamp", (.929, .038, .015), .2, 0.),
    "engraving": ("mark", (.33, .324, .312), .417, .601),
    "index_paint": ("mark", (.767, .749, .635), .52, 0.),
    "red_paint": ("mark", (.63, .023, .013), .481, 0.),
    "warning_label": ("mark", (.813, .541, .024), .521, 0.),
}

gun = Finish(finish_options(), MATERIALS, CONDITION, 54)
x, y, z = gun.pos.T
nx, ny, nz = gun.nor.T
steel = gun.is_("black_enamel")
upper = steel & (z > -.011)
well = gun.zone((.072, 0, -.044), (.035, .027, .041))
mag = (x > .04) & (x < .164) & (z < -.043) & gun.is_("black_oxide", "black_enamel")
drum = (x > -.138) & (x < -.110) & (z > .0472) & gun.is_("black_oxide")
optic = gun.is_("black_anodised") & (z > .0535)
can = gun.is_("suppressor_coat")
cock = gun.zone((.159, .013, .033), (.081, .027, .027))
palm = gun.zone((-.028, 0, -.082), (.044, .038, .07))
support = gun.zone((.173, 0, -.086), (.059, .052, .082))
lip = ramp(-nx, .21, .96) * optic * ramp(-x, .041, .048)
gun.handle(.8 * palm + .89 * support + .74 * cock + .71 * drum + .48 * mag,
           .59 * upper + .83 * cock + .73 * well + .67 * lip + .49 * drum + .37 * mag, turn=.39)

# The light follows the pressings. The film left by the bolt is strongest
# in the groove and the long draw marks follow the receiver tube.
enamel = gun.noise(.00104, 55, 2)
flank = upper * ramp(abs(ny), .52, .97)
line = gun.noise((.039, .0011, .0008), 56, 2) * flank
gun.height += .000013 * enamel * steel + .000003 * line
gun.rough += .017 * line - .128 * flank * gun.film
gun.base *= (1 + .065 * enamel * steel + .136 * gun.mid * upper)[:, None]
carrier = gun.is_("bolt_steel") * ramp(x, .015, .038)
gun.rough -= carrier * (.03 + .093 * gun.film)
rub = ramp(gun.scan("scratch_long", .115, 1.44), .124, .39)
gun.coat(mag * well * rub * .49, (.182, .177, .161), .296, .89)

# Turned top face of the drum, with oxide rubbed back on the high rim.
radius = np.hypot(x + .1245, y)
top = drum * ramp(nz, .53, .91)
lathe = top * np.cos(radius * (2. * np.pi / .00092))
gun.height += .000006 * lathe
gun.rough += .057 * lathe
gun.coat(top * ramp(radius, .0098, .0107) * .49, (.157, .155, .14), .282, .956)
gun.rough += .032 * lip - .038 * optic * gun.rim
seal = gun.is_("rubber") & (z > .056)
gun.base[seal] = (.008, .009, .009)

# The three-lug collar and hot face wear differently from the tube.
hot = can * ramp(x + .006 * gun.mid, .435, .481)
gun.coat(.56 * hot, (.056, .038, .027), .383, .59)
gun.rough += .021 * gun.noise((.00092, .017, .017), 57, 2) * can
gun.write("mp5", {"laser_window": (.1, 1., .22), "reticle_lamp": (1., .1, .04)}, emission_size=1024)
