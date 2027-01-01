"""K-40 Splinter. Nobody painted it. Bare milled steel, hot-rolled plate with the mill scale still on, tungsten, copper.
Care       Oiled every night and it rusted every day: tea-coloured bloom in the corners and round the bolts.
CONDITION  0.34. New when it was carried; the wear is river air, heat and one man's hands.
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../_lib"))
from fieldwear import Finish, finish_options, mix, ramp

CONDITION = .34
MATERIALS = {
    "steel": ("machined", (.158, .156, .150), .371, .962),
    "scale": ("stamped", (.033, .036, .043), .482, .73),
    "tungsten": ("machined", (.176, .171, .160), .276, .978),
    "copper": ("cartridge", (.47, .176, .075), .318, .985),
    "ceramic": ("ceramic", (.33, .305, .25), .52, .02),
    "can": ("stamped", (.151, .156, .163), .438, .88),
    "phenolic": ("phenolic", (.062, .025, .012), .428, .01),
    "polymer": ("grip", (.019, .0205, .0215), .592, .01),
    "braid": ("polymer", (.0155, .0165, .0175), .663, .06),
    "rubber": ("rubber", (.0125, .0135, .0145), .777, .0),
    "void": ("recess", (.0045, .0045, .005), .8, .0),
    "stamp": ("recess", (.014, .0115, .0095), .66, .35),
    "status": ("lamp", (.172, .291, .31), .215, .0),
}

gun = Finish(finish_options(), MATERIALS, CONDITION, 40)
x, y, z = gun.pos.T
nx, ny, nz = gun.nor.T
steel, scale, tung = gun.is_("steel"), gun.is_("scale"), gun.is_("tungsten")
copper, can = gun.is_("copper"), gun.is_("can")

grip = gun.zone((-.074, 0, -.09), (.059, .03, .092))
fore = gun.zone((.186, 0, -.08), (.054, .042, .085))
cheek = gun.zone((-.21, 0, .05), (.07, .06, .04))
mag = (z > .036) & (x < .037) & (x > -.222)
gun.handle(.88 * grip + .8 * fore + .55 * cheek + .5 * mag, .75 * fore + .6 * cheek + .55 * mag + .5 * (x < -.255) + .5 * scale,
           turn=.55)

# Milled faces: the cutter's arcs across the flats of the trunnion, the billet and the vertebrae.
arcs = np.sin(np.hypot(x + .31, z - .42) * 2 * np.pi / .0021) * ramp(np.abs(ny), .7, .95)
bars = np.sin(x * 2 * np.pi / .0017 + .6 * gun.fine) * ramp(np.abs(nz), .7, .95)
milled = steel * (arcs + bars) * (.55 + .45 * ramp(gun.mid, -1., 1.))
gun.height += 2.1e-6 * milled
gun.rough += .026 * milled
gun.base *= (1 + .045 * milled)[:, None]

# Hot-rolled plate: blue-black scale, dull, flaking back to grey steel wherever it was ground, bent or carried.
flake = np.maximum(gun.scan("chips_a", .11, .4), gun.scan("chips_b", .085, -.9))
bare = scale * np.clip(.74 * ramp(gun.edge + .15 * gun.fine + .1 * gun.mid, .42, .85)
                       + .62 * ramp(flake + .32 * gun.rim + .10 * gun.mid, .44, .74), 0, 1)
gun.coat(bare, (.205, .202, .194), .39, .95)
gun.base *= (1 + scale * (1 - bare) * (.16 * gun.mid + .10 * gun.fine))[:, None]

# The river air. It starts in the corners and round the fasteners and runs down from there.
damp = gun.scan("runs", .10, 0.) * .55 + gun.scan("grunge", .075, .7) * .45
bloom = (steel | scale | can) * ramp(.60 * gun.cavity + 1.05 * damp + .075 * gun.mid + .05 * gun.fine, .46, .80)
bloom *= 1 - .7 * ramp(grip + fore + cheek, .2, .8)
rust = mix((.118, .047, .018), (.050, .021, .011), ramp(gun.fine + gun.mid, -1., 1.2))
gun.base = mix(gun.base, rust, .58 * bloom)
gun.rough += .27 * bloom
gun.metal *= 1 - .72 * bloom
gun.height += 7e-6 * bloom * (1 + gun.grain)

# Oil over everything flat, wiped along the bore.
film = gun.film * (steel | scale | can | tung)
gun.rough -= .115 * ramp(film, .25, .7) * (1 - bloom)
gun.base *= (1 - .11 * ramp(film, .3, .8))[:, None]

# Four thousand metres a second leaves through the prongs. Straw, bronze, purple, then the blue, and grey past that.
def temper(t):
    stops = [(.0, (.176, .171, .160)), (.20, (.265, .195, .105)), (.40, (.165, .088, .055)), (.55, (.082, .050, .068)),
             (.72, (.040, .058, .112)), (.90, (.072, .102, .130)), (1.0, (.112, .116, .120))]
    at = np.array([s[0] for s in stops])
    return np.stack([np.interp(t, at, [s[1][i] for s in stops]) for i in range(3)], -1)


heat = np.clip((x - .271) / .066 + .05 * gun.mid + .03 * gun.fine, 0, 1)
hot = tung & (x > .2735) & (np.abs(z) < .034)
gun.base = np.where(hot[:, None], temper(heat) * (1 + .07 * gun.fine[:, None]), gun.base)
gun.rough += hot * (.06 * heat + .14 * ramp(heat, .88, 1.))
# The last vertebra and the dorsal blades only ever got to straw.
warm = np.clip(ramp(x, .205, .285) * (steel | scale) * (x < .2735) * ramp(np.abs(z), .0, .03) * (.55 + .25 * gun.mid), 0, .6)
gun.base = mix(gun.base, (.255, .176, .080), warm * ramp(gun.metal, .5, .9))
fins = tung & (z > .037) & (x > .1)
blued = temper(np.clip(.16 + .5 * ramp(x, .10, .28) * ramp(z, .054, .037) + .05 * gun.fine, 0, 1))
gun.base = mix(gun.base, blued, .82 * fins)

# Windings: lacquer browned where the field is strongest, bright where the steel rubbed it.
turns = copper & (np.abs(y) > .018) & (x > .09)
gun.base = mix(gun.base, (.19, .062, .034), turns * np.clip(.45 + .22 * gun.mid + .35 * ramp(x, .12, .25), 0, .85) * (1 - .8 * gun.edge))
gun.base *= (1 - .45 * turns * gun.cavity)[:, None]
verdigris = copper * ~turns * ramp(gun.cavity + .5 * damp, .45, .8)
gun.base = mix(gun.base, (.065, .120, .095), .4 * verdigris)
gun.metal *= 1 - .5 * verdigris

# The stamps were struck after the plate was made: sunk, a raised burr round each, and the oil has settled in them.
struck = gun.is_("stamp")
gun.height -= 1.5e-4 * struck
gun.write("splinter", {"status": (.55, .82, .85)}, emission_size=1024)
