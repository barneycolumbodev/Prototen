"""Five-seveN SR. A clean duty sidearm with a removable, freshly coated can.
Care       Thumb and holster burnish the controls. Little exposed metal.
Materials  Charcoal ceramic, black slide cover, olive frame and nitrided steel.
CONDITION  0.20. The hood and collar move. Keep grease off the ceramic tube.
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../_lib"))
from fieldwear import Finish, finish_options, ramp

CONDITION = .20
MATERIALS = {
    "frame_polymer": ("polymer", (.042, .049, .035), .521, 0.),
    "grip_stipple": ("grip", (.033, .039, .027), .643, 0.),
    "slide_cover": ("polymer", (.015, .018, .022), .439, .01),
    "slide_nitride": ("blue", (.038, .045, .055), .297, .94),
    "steel_dark": ("machined", (.052, .058, .068), .306, .96),
    "barrel_nitride": ("blue", (.082, .087, .093), .269, .965),
    "insert_steel": ("machined", (.331, .329, .326), .281, 1.),
    "control_grey": ("polymer", (.22, .237, .245), .419, .035),
    "bore_dark": ("recess", (.005, .005, .006), .62, .72),
    "suppressor_cerakote": ("ceramic", (.019, .022, .026), .383, .34),
    "engraving": ("mark", (.26, .269, .277), .497, .69),
    "engraving_frame": ("mark", (.013, .015, .012), .629, .01),
    "logo_polymer": ("mark", (.019, .021, .016), .511, 0.),
    "mag_polymer": ("polymer", (.026, .027, .026), .524, 0.),
    "brass": ("cartridge", (.639, .41, .152), .234, .99),
    "bullet_tip": ("paint", (.038, .113, .318), .321, .12),
    "readout_glass": ("glass", (.004, .008, .011), .091, .12),
    "readout_amber": ("lamp", (1., .438, .059), .322, .01),
    "contact_pad": ("cartridge", (.577, .334, .14), .263, 1.),
}

gun = Finish(finish_options(), MATERIALS, CONDITION, 57)
x, y, z = gun.pos.T
nx, ny, nz = gun.nor.T
can = gun.is_("suppressor_cerakote")
grip = gun.is_("grip_stipple")
frame = gun.is_("frame_polymer")
cover = gun.is_("slide_cover")
control = gun.is_("control_grey")
hood = gun.is_("barrel_nitride") & (x < .05)
aft = cover * ramp(x, -.041, -.069) * ramp(abs(ny), .32, .82)
thumb = frame * gun.zone((-.043, 0, -.032), (.039, .034, .037))
gun.handle(.74 * grip + .89 * control + .51 * thumb + .98 * aft + .56 * hood,
           .93 * hood + .65 * gun.is_("steel_dark", "insert_steel") + .67 * can, turn=.16)

# Turned collars and recessed seams. The uninterrupted middle is blasted
# before coating, so it has just a trace of circumferential machining.
axial = (x - .1045) * 1000
back = can & (axial < 18.85)
front = can & (axial > 159.95)
joint = np.minimum(abs(axial - 18.83), abs(axial - 159.97))
band = can * ramp(joint, 1.6, .72)
ring = np.sin(axial * (2 * np.pi / 1.2))
gun.base[can] = (.016, .019, .024)
gun.base[can] *= (1 + .034 * gun.mid[can] + .029 * gun.fine[can])[:, None]
gun.rough[can] = (.375 + .012 * ring + .018 * gun.fine)[can]
gun.height[can] *= .37
gun.coat(back | front, (.04, .045, .051), .313 + .019 * ring, .801)
gun.coat(band, (.005, .005, .006), .437, .53)
gun.height += back * .000012 * ring
# Only the narrow lips and the socket inside the front cap show bare steel.
rim = can * ramp(joint, 2.01, 1.25) * ramp(joint, .77, 1.26)
socket = can * (axial > 174) * ramp(np.hypot(y, z), .0055, .0033)
gun.coat(.44 * rim + .85 * socket, (.117, .124, .132), .297, .93)

# Palm diamonds follow the rake of the grip. The moulded peaks polish,
# while the valleys and the recessed slide serrations keep their matt finish.
u = x - .3625 * z
pitch = 2 * np.pi / .00184
peaks = (.5 + .5 * np.cos((u + z) * pitch)) * (.5 + .5 * np.cos((u - z) * pitch))
peaks *= grip * ramp(abs(ny), .5, .93)
gun.height += .000116 * peaks
gun.rough -= .084 * peaks
gun.base *= (1 + .19 * peaks + .12 * aft * gun.edge - .39 * aft * gun.cavity)[:, None]
# Barrel hood contact along its top. Leave the engravings and lamps alone.
strip = hood * ramp(nz, .74, .99) * ramp(abs(y), .003, .0059)
gun.coat(strip * (.48 + .14 * gun.fine), (.243, .24, .231), .214, .97)
gun.write("pistol_57", {"readout_amber": (1., .42, .06)})
