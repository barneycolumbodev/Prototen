"""MG42/A, the gun crew's workhorse.
Owner      The gunner and his loader. The belt and box are fresh, the gun is on its third life.
Care       Cleaned regularly. An oily rag in the left hand, a dry one for the grip.
Materials  Pressed phosphated sheet, machined hardware, phenolic grips, stove-enamelled box.
CONDITION  0.45. The feed tray, hinge, latch and rim of the box take most of the punishment.
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../_lib"))
from fieldwear import Finish, finish_options, ramp

CONDITION = .45
MATERIALS = {
    "phosphate_steel": ("stamped", (.063, .071, .079), .423, .84),
    "dark_steel": ("phosphate", (.031, .035, .038), .483, .72),
    "barrel_blued": ("blue", (.046, .051, .063), .301, .98),
    "bore_dark": ("recess", (.005, .006, .006), .75, .5),
    "bright_steel": ("machined", (.366, .362, .352), .313, 1.),
    "bakelite_red": ("phenolic", (.042, .013, .007), .37, 0.),
    "bakelite_black": ("phenolic", (.014, .013, .012), .39, 0.),
    "brass": ("cartridge", (.58, .371, .149), .302, 1.),
    "gilding_metal": ("cartridge", (.608, .269, .111), .264, 1.),
    "readout_glass": ("glass", (.006, .008, .011), .12, 0.),
    "readout_amber": ("lamp", (.9, .37, .04), .37, 0.),
    "stencil_paint": ("mark", (.68, .56, .26), .59, 0.),
    "engraving": ("mark", (.202, .209, .207), .44, .86),
    "box_olive": ("paint", (.045, .053, .027), .511, .16),
}

gun = Finish(finish_options(), MATERIALS, CONDITION, seed=42)
x, y, z = gun.pos.T
nx, ny, nz = gun.nor.T
panel = gun.is_("phosphate_steel")
box = gun.is_("box_olive")
feed = gun.zone((.078, .031, .018), (.071, .033, .029))
catch = gun.zone((-.155, 0, .024), (.047, .032, .03))
grip = gun.zone((-.074, 0, -.093), (.051, .03, .068))
fore = gun.zone((.207, 0, -.091), (.036, .034, .068))
stock = gun.zone((-.349, 0, .009), (.075, .042, .051))
change = gun.zone((.249, -.028, .002), (.079, .018, .038))
hinge = gun.zone((.128, 0, .029), (.026, .032, .024))
mouth = box * ramp(z, -.045, -.014)
base = box * ramp(z, -.084, -.12)
gun.phenolic(gun.process("phenolic"), .011)
gun.handle(.89 * grip + .68 * fore + .66 * catch + .48 * stock + .57 * feed + .71 * change,
           .97 * feed + .76 * change + .95 * mouth + .64 * base + .91 * hinge + .82 * catch, turn=-.3)

# Press brake: light catches the roll, followed by a line of dark oil under
# the lip. Shallow ripples parallel to the draw break the ceiling reflection.
ripple = gun.noise((.094, .0094, .0094), 57, 2)
deck = panel * ramp(nz, .48, .84) * (x > -.205) * (x < .13) * (z > .019)
shoulder = deck * ramp(abs(y), .015, .021)
gun.rough += .038 * panel * ripple - .072 * deck - .051 * shoulder
gun.height += (.000051 * ripple + .000016 * gun.mid) * panel
gun.base *= (1 + .17 * shoulder)[:, None]
# The loader works both sides of the cover, scoring the high points with
# his gloves. Keep the lower receiver darker under the overhang.
fold = ramp(abs(y), .018, .023) * deck
rear = panel & (x < -.19) & (z > .005)
swept = np.maximum(deck, .67 * rear)
scrape = ramp(gun.scan("scratch_long", .128, .19), .112, .62)
fleck = gun.scan("chips_b", .116, .22)
gun.rough += swept * (.23 * (gun.film - .125) + .091 * scrape - .052)
gun.height -= .000025 * scrape * swept
gun.base *= (1. + panel * (.114 * gun.mid + .47 * (gun.film - .13)))[:, None]
gun.coat((.23 * swept + .4 * fold) * scrape, (.213, .203, .191), .34, .94)
wear = ramp(.25 * gun.mid + .27 * fleck + gun.rim + .42 * gun.edge, .65, 1.46)
gun.coat(.69 * wear * swept, (.225, .216, .2), .308, .98)
# The thumb pushes the ridged latch forward. Only its upper ridges shine.
tab = (gun.is_("dark_steel") & (x > -.164) & (x < -.145)
       & (np.abs(y) < .008) & (z > .027) & (nz > .5))
ridge = tab * (.5 + .5 * np.cos((x + .1546) * (2 * np.pi / .0022)))
gun.height += .000265 * ridge
gun.rough -= .086 * ridge
gun.coat(.36 * ridge, (.251, .248, .239), .29, .98)

# The round electrodes left a shallow cup, a raised shoulder and a dark
# halo on both sides of the receiver. Stop at the feed and the charging slot.
side = (panel & (abs(ny) > .82) & (abs(abs(y) - .0245) < .00031) & (z < -.016))
a, b = x[side], z[side]
centres = [-.243, -.214, -.185, -.156, -.127, -.098, -.069, -.040, -.011, .018, .047, .076, .105]
k = np.clip(np.rint((a - centres[0]) / .029).astype(int), 0, len(centres) - 1)
radius = np.hypot(a - np.asarray(centres, np.float32)[k], b + .024 + .00034 * np.sin(31 * k))
cup = ramp(radius, .00355, .00165)
lip = ramp(abs(radius - .0032), .0014, 0.)
halo = ramp(radius, .0059, .0015)
gun.height[side] += .000076 * lip - .000217 * cup
gun.base[side] *= (1 + .26 * lip - .295 * halo)[:, None]
gun.rough[side] += .115 * cup - .057 * lip

# The collar is exposed in the aimed view. Keep the ground bevel bright
# around the oil-blackened buffer seat, its turned edge and spanner holes.
collar = gun.is_("bright_steel") & (x < -.2875) & (nx < -.8)
u, v = y[collar], z[collar] + .0038
r = np.hypot(u, v)
seat = ramp(r, .0184, .0175)
gap = ramp(abs(r - .0163), .00096, .00025)
holes = ramp(np.hypot(abs(u) - .009, v - .009), .00235, .0015)
gun.base[collar] *= (1. - .82 * seat - .16 * np.maximum(gap, holes))[:, None]
gun.rough[collar] += .074 * seat - .064 * np.cos(r * 4800.)
gun.height[collar] -= .00019 * seat + .00046 * gap + .00071 * holes

# An inset pressed panel on the narrow end of the box, with two spot
# welds at each corner and a stiffening bead down the centre.
end = box & (nx < -.83) & (x < .024) & (z < -.026)
u, v = y[end] - .058, z[end] + .0725
d = np.hypot(np.maximum(abs(u) - .012, 0.), np.maximum(abs(v) - .035, 0.))
field = ramp(d, .0078, .0041)
bead = ramp(np.hypot(u, np.maximum(abs(v) - .028, 0.)), .0053, .001)
spot = ramp(np.hypot(abs(u) - .019, abs(v) - .041), .00275, .0011)
gun.height[end] += .00135 * (bead - field) - .00029 * spot
gun.base[end] *= (1. - .19 * field + .18 * bead - .32 * spot)[:, None]
gun.base *= (1. + box * (.081 * gun.mid + .4 * (gun.film - .13)))[:, None]
gun.coat(box * wear * (.61 + .39 * fleck), (.195, .188, .158), .366, .85)
gun.coat(box * .15 * scrape, (.184, .183, .152), .409, .41)
# A path cut in the enamel by six linked rounds going over the mouth.
lip = (mouth * ramp(abs(x - .078), .048, .032) * ramp(abs(y - .058), .018, .012))
gun.coat(lip * ramp(.7 * gun.edge + .18 * gun.mid + .16 * gun.fine, .29, .73),
         (.238, .23, .211), .312, .94)
# Primer pockets are visible end-on in the sights. Centres in mm from the
# belt path and the two rounds in the box in build.py, before animation.
heads = gun.is_("brass") & (nx < -.92) & (x < .0402)
radius = np.full(np.count_nonzero(heads), .01, np.float32)
for yc, zc in ((12., 19.36), (24.84, 20.05), (37.69, 19.86), (50.2, 18.2),
               (61.88, 13.36), (67.54, 2.5), (48., -18.), (62., -18.)):
    radius = np.minimum(radius, np.hypot(y[heads] - yc * .001, z[heads] - zc * .001))
ring = ramp(abs(radius - .00262), .00064, .00018)
gun.base[heads] *= (1. - .87 * ring)[:, None]
gun.base[heads] += ramp(radius, .00235, .00188)[:, None] * np.array([-.24, -.028, .16], np.float32)
gun.height[heads] -= .00018 * ring
gun.rough[heads] += .16 * ring
gun.write("mg42", {"readout_amber": (.68, .228, .024)})
