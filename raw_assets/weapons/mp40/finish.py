"""Erma MP40, 1943.
Owner      An armourer accepting a freshly issued gun, straight from the crate.
Care       Proof fired, wiped down and oiled. The stock has barely been unfolded.
Materials  Blued tube, stamped magazine, machined bolt, wood-filled brown and black phenolic.
CONDITION  0.10. The only bright tracks are inside the working slot.
"""
import os
import sys

import numpy as np
from scipy.ndimage import gaussian_filter

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../_lib"))
from fieldwear import Finish, finish_options, ramp

CONDITION = .10
MATERIALS = {
    "blued": ("blue", (.043, .049, .057), .309, .98),
    "blued_tube": ("blue", (.047, .054, .065), .279, 1.),
    "sling_bridge": ("blue", (.050, .055, .065), .299, .98),
    "mag_steel": ("stamped", (.034, .038, .045), .391, .91),
    "phosphate": ("phosphate", (.063, .065, .064), .54, .69),
    "bare_steel": ("machined", (.296, .291, .283), .315, 1.),
    "dark_steel": ("machined", (.025, .026, .028), .44, .82),
    "bore": ("recess", (.006, .006, .007), .66, .55),
    "bakelite_red": ("phenolic", (.021, .006, .0038), .303, 0.),
    "bakelite_black": ("phenolic", (.014, .012, .011), .432, 0.),
    "brass": ("cartridge", (.54, .364, .127), .35, 1.),
    "jacket": ("cartridge", (.55, .269, .123), .32, 1.),
    "engraving": ("mark", (.019, .021, .026), .37, .96),
}
gun = Finish(finish_options(), MATERIALS, CONDITION, seed=40)
x, y, z = gun.pos.T
gun.phenolic(gun.process("phenolic"), .022)
# Very short flecks of wood flour in the pressed resin. The die leaves the
# outside smooth even where the warmer fibres show just below the surface.
resin = gun.is_("bakelite_red")
filler, pores = gun.timber(resin, (.057, .018, .008), .142, -.083, (.4, .75))
flow = gun.noise((.034, .009, .0048), 603)[resin]
fibre = ramp(flow + .28 * gun.fine[resin], -.94, 1.14) * (1 - pores)
gun.base[resin] += filler * (.13 + .42 * fibre[:, None])
gun.rough[resin] += .061 * (.48 - fibre)
gun.height[resin] += (fibre - .43) * .000019
grip = gun.zone((-.068, 0, -.116), (.05, .044, .072))
support = gun.zone((.155, 0, -.025), (.084, .055, .045))
knob = gun.zone((.018, .028, .002), (.027, .02, .024))
hinge = gun.zone((-.085, 0, -.044), (.029, .045, .03))
# The bridge was checked with a leather strap. The blue is still intact.
strap = gun.zone((-.089, 0, .004), (.016, .027, .013)) * gun.is_("sling_bridge")
box = gun.is_("mag_steel")
insert = box * ramp(z, -.101, -.064)
gun.handle(.35 * grip + .32 * support + .41 * knob + .18 * strap + .27 * hinge,
           .34 * knob + .22 * hinge + .28 * insert, turn=.17)

# Oily rails in the cocking slot and a thin silver witness on the edge.
tube = gun.is_("blued_tube")
inside = (tube & (gun.nor[:, 1] * y + gun.nor[:, 2] * z < -.012) &
          (np.abs(np.hypot(y, z) - .018) < .00045))
gun.coat(inside.astype(np.float32), (.012, .013, .015), .485, .75)
bolt = gun.is_("bare_steel") & (np.hypot(y, z) < .017) & (x > -.066) & (x < .11)
gun.rough[bolt] -= .043
slot = (tube * ramp(y, .016, .019) * ramp(x, -.044, -.012) * ramp(x, .184, .166)
        * ramp(abs(z + .0004), .0051, .0029))
gun.rough -= .075 * slot
gun.coat(slot * gun.edge * (.24 + .07 * gun.fine).clip(.05, .36), (.265, .255, .234), .242, 1.)
# The magazine slides vertically. Fine drags run with its long ribs.
pull = gun.noise((.00091, .0012, .046), 74)
gun.rough += .044 * pull * box
gun.height += 6.e-6 * pull * box
gun.coat(insert * ramp(pull, .93, 2.1) * .09, (.18, .178, .176), .32, .92)

# Polish runs down the crown with the die. Keep the oiled surface continuous
# over the small stamp so the letter edges read as a pressed depression.
bridge = gun.is_("sling_bridge")
back = bridge * ramp(-gun.nor[:, 0], .2, .8)
brushed = gun.noise((.003, .00046, .009), 89)
gun.rough[bridge] = (.308 + .010 * gun.fine + .011 * brushed + .024 * (gun.film - .23))[bridge]
gun.rough -= back * .044 * ramp(np.abs(y), .006, .014)
gun.base *= (1. + back * (.045 * brushed - .083 * gun.mid))[:, None]
gun.height[bridge] = (2.9e-6 * brushed + 1.9e-6 * gun.grain)[bridge]
die = gun._sheet(gun.is_("engraving").astype(np.float32))
gun.height -= .000105 * gaussian_filter(die, .78)[gun.where]
gun.rough -= .047 * tube * ramp(gun.nor[:, 2], .23, .88)
gun.write("mp40")
