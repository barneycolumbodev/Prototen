"""RC-6 Lance. Green-grey ceramic paint, phosphate, polished tungsten and copper.
Care       Wiped gauge and shutter. Cartridge lips shine where they meet the top feed.
CONDITION  0.28. Well kept, but the last 90 mm of the exposed rails run hot.
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../_lib"))
from fieldwear import Finish, finish_options, mix, ramp

CONDITION = .28
MATERIALS = {
    "field_grey": ("ceramic", (.055, .076, .068), .463, .224),
    "phosphate": ("phosphate", (.038, .049, .055), .524, .616),
    "gunmetal": ("machined", (.045, .055, .067), .324, .89),
    "polymer": ("grip", (.02, .023, .024), .571, .01),
    "ceramic": ("ceramic", (.249, .233, .195), .5, .063),
    "tungsten": ("machined", (.337, .325, .278), .308, .941),
    "status": ("lamp", (.172, .291, .31), .215, .0),
    "glass": ("glass", (.006, .009, .013), .201, .31),
    "ochre": ("mark", (.62, .29, .029), .539, .01),
    "stencil": ("mark", (.664, .636, .522), .586, .02),
    "rubber": ("rubber", (.012, .014, .015), .751, .0),
    "rail_copper": ("cartridge", (.55, .205, .085), .261, .994),
}

gun = Finish(finish_options(), MATERIALS, CONDITION, 61)
x, y, z = gun.pos.T
nx, ny, nz = gun.nor.T
plating = gun.is_("field_grey")
receiver = gun.is_("gunmetal")
contact = gun.is_("rail_copper")
insulator = gun.is_("ceramic")
bridge = (x > .037) & (x < .109) & (z > .042)
shroud = plating & (x > .11) & (z > .03)
lid = (z > .056) & (x < .036) & (x > -.342)
pad = gun.zone((-.32, 0, .055), (.083, .061, .034))
grip = gun.zone((-.074, 0, -.09), (.059, .03, .092))
handle = gun.zone((.186, 0, -.067), (.054, .042, .075))
feet = (x < -.43) | ((z < -.127) & (x < 0))
gun.handle(.91 * grip + .78 * handle + .76 * pad + .22 * lid,
           .71 * lid + .68 * pad + .69 * shroud + .64 * bridge + .56 * feet + .26 * receiver,
           turn=.72)

# Straw, purple and oxide blue along the replaceable contacts. The copper
# jumpers and the runs in the sight cheeks never reach those temperatures.
temp = ramp(x + .007 * gun.mid + .0018 * gun.fine, .308, .402)
straw = mix((.55, .205, .085), (.44, .29, .14), ramp(temp, 0., .34))
oxide = mix((.23, .14, .16), (.13, .16, .22), ramp(temp, .62, 1.))
temper = mix(straw, oxide, ramp(temp, .34, .62))
gun.base[contact] = temper[contact] * (1 + .096 * gun.fine[contact, None] - .23 * gun.cavity[contact, None])
gun.rough += contact * .148 * temp
gun.rough += insulator * .036 * gun.fine
gun.base *= (1. - .23 * insulator * ramp(x, .32, .385))[:, None]

# Wear around the bridge runs up and forward with the sloped cheeks.
# Keep the interior matt against glare. The cutouts by the gauge and
# the sight's exposed tip have narrow lines of clean steel beneath.
edges = plating * bridge * gun.rim
tip = ramp(z, .088, .112)
glint = edges * ramp(.6 * gun.edge + .43 * tip + .13 * gun.fine, .57, 1.01)
gun.coat(.71 * glint, (.302, .317, .326), .283, .93)
inside = bridge & (abs(y) < .027) & (z > .074) & plating
gun.coat(inside, (.016, .021, .023), .612, .18)
face = receiver & bridge & (nx < -.41)
mill = gun.noise((.016, .024, .00125), 62, 2)
gun.height += .000011 * mill * face
gun.rough += .047 * mill * face

# The edges of the magazine scrape on the bed. Its top has been wiped
# lengthwise. Keep oil off the stencils, windows and non-slip pad.
cover = lid & plating
strip = cover * ramp(abs(y), .018, .024) * ramp(nz, .32, .8)
rub = ramp(gun.scan("scratch_long", .24, .092), .086, .41)
gun.coat(.43 * rub * strip, (.255, .251, .244), .341, .915)
gun.rough += cover * (.017 * gun.brushed(length=.094, seed=63) - .141 * gun.film)
gun.base *= (1 - .153 * gun.film * cover + .057 * gun.mid * (cover | receiver))[:, None]
gun.write("rail_carbine", {"status": (.55, .82, .85)}, emission_size=1024)
