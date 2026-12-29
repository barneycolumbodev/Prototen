"""Stockless .75 bolter, built around the original traced profile.
Owner      Issued to the operative. The shielded upper has been on one gun for years.
Care       Clean sight and observation window. Oil on the carrier, bare spots at the catch.
Materials  Cast alloy frame, blackened steel plates, ground bosses, blued barrel and gilt relief.
CONDITION  0.40. The magazine and latch take knocks. The protected flats retain their coating.
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../_lib"))
from fieldwear import Finish, finish_options, ramp

CONDITION = .40
MATERIALS = {
    "black_steel": ("blue", (.024, .029, .037), .367, .92),
    "gunmetal": ("cast", (.087, .098, .108), .485, .76),
    "dark_steel": ("machined", (.066, .071, .076), .327, .95),
    "bright_steel": ("machined", (.339, .337, .331), .289, 1.),
    "barrel_steel": ("blue", (.069, .076, .085), .309, .97),
    "grip_polymer": ("grip", (.019, .018, .017), .592, 0.),
    "gilt": ("cast", (.622, .386, .124), .343, .985),
    "window_black": ("glass", (.004, .011, .014), .087, .21),
    "bore_dark": ("recess", (.005, .005, .006), .634, .5),
    "stencil": ("mark", (.58, .567, .471), .581, 0.),
    "case_brass": ("cartridge", (.58, .364, .134), .3, 1.),
    "bolt_tip": ("machined", (.399, .436, .489), .236, .99),
    "sight_dot": ("lamp", (.86, .79, .54), .42, 0.),
}
gun = Finish(finish_options(), MATERIALS, CONDITION, seed=75)
x, y, z = gun.pos.T
nx, ny, nz = gun.nor.T
grip = gun.zone((-.069, 0, -.158), (.081, .034, .066))
support = gun.zone((.274, 0, -.075), (.111, .056, .064))
catch = gun.zone((.081, .029, -.084), (.075, .036, .034))
cock = gun.zone((.032, -.03, -.02), (.103, .024, .022))
well = gun.zone((.113, 0, -.133), (.117, .051, .029))
heel = gun.zone((.149, 0, -.235), (.101, .043, .031))
cap = gun.zone((-.145, 0, -.033), (.018, .044, .044))
gun.handle(grip + .78 * support + .7 * catch + .62 * cock + .5 * cap + .31 * heel,
           .93 * well + .83 * heel + .84 * catch + .91 * cock + .64 * cap + .46 * support, turn=1.34)

# The frame retains the granular skin from its mould. Cutter tracks only
# reach the lapped flats at the pin seats and the back of the receiver.
frame = gun.is_("gunmetal")
metal = gun.is_("dark_steel", "bright_steel")
bare = frame & (abs(y) > .03) & (abs(ny) > .63) & (x < .026) & (z > -.034)
rear = frame & (x < -.075) & (z > -.062) & (nx < -.72)
machined = bare | rear
feed = gun.noise((.0014, .002, .084), 86, 2)
gun.height[machined] = (.000006 * feed)[machined]
gun.rough[machined] = (.328 + .037 * feed + .065 * gun.film)[machined]
gun.base *= (1 + .126 * frame * gun.mid + .6 * (gun.film - .13) * (frame | metal))[:, None]
pits = ramp(gun.grain, -1.47, -2.31) * (frame & ~machined)
gun.height -= .000076 * pits
gun.base *= (1 - .38 * pits)[:, None]
# The concentric tool marks stop at the edge of the separate rear plug.
plug = (x < -.145) & (nx < -.65)
rings = np.cos(np.hypot(y, z + .03317) * (2. * np.pi / .0015)) * plug
gun.rough += .049 * rings
gun.height += 1.3e-5 * rings

# A pass across the spring plate, then two narrow arcs rubbed into its
# countersinks. Restrict them to the plate and the two turned fasteners.
plate = metal & (x < -.0675) & (z > .043) & (z < .064)
turn = np.hypot(abs(y) - .019, z - .0532)
cut = gun.noise((.003, .038, .00077), 87, 2)
gun.height += .000008 * cut * plate
gun.rough += (.027 * cut - .087 * gun.film) * plate
gun.coat(plate * ramp(turn, .0068, .0058) * ramp(turn, .0051, .0061) * .46, (.207, .193, .163), .321, .97)

# The worn high spots on the relief catch more light. Tarnish settles
# behind the feathers and at the root of the screws.
gold = gun.is_("gilt")
gun.height[gold] *= .48
gun.coat(.68 * gold * ramp(gun.cavity, .11, .56), (.189, .076, .018), .476, .81)
gun.coat(gold * gun.rim * .77, (.784, .581, .314), .251, .99)

# Shallow file cuts on the face below the irons. Keep the two glass
# sight dots and the recessed black window completely free of scoring.
upper = gun.is_("black_steel")
tower = upper * ramp(-nx, .52, .96) * ramp(z, .078, .083) * (x < -.024)
serration = (.5 + .5 * np.cos(z * (2 * np.pi / .00142))) * tower
gun.base *= (1. - .44 * serration)[:, None]
gun.height -= .000085 * serration
gun.rough += .114 * tower
rub = upper * ramp(abs(y), .027, .033) * ramp(z, .046, .069)
scuff = ramp(gun.scan("scratch_web", .082, .41), .137, .47) * rub
gun.coat(.22 * scuff * gun.rim, (.24, .233, .219), .33, .95)
gun.height -= .000013 * scuff
# A darker seal and a hint of green from the thick edge of the glass.
glass = gun.is_("window_black")
depth = np.maximum(abs(z - .03207) - .0115, .059 - x)
edge = glass * ramp(depth, .001, .0051)
gun.coat(.48 * edge, (.009, .043, .041), .132, .24)
gun.write("bolter", {"sight_dot": (1., .86, .5)})
