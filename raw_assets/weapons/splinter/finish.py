"""K-40 Splinter. A toolroom's trials gun: nobody painted it, and somebody has looked after it.
Owner      Number 17 of forty. It lived on a test bench, then on one man's sling.
Kept       Wiped down with oil every night. River air found the places the rag didn't: a few specks, no more.
Made of    Hot-blackened plate, milled steel left bare, core laminations, enamelled copper, shrink sleeve, moulded grips.
CONDITION  0.3
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../_lib"))
from fieldwear import Finish, finish_options, mix, ramp

CONDITION = .30
RAKE = 15 / 34 * .5                     # build.py: how far a stage leans, mm along for each mm up
CAN = (.0174, -.003)                    # the capacitors' axis: y (either side), z
MATERIALS = {
    "steel": ("machined", (.345, .334, .314), .335, 1.),
    "plate": ("stamped", (.0385, .0360, .0320), .57, .55),
    "lam": ("machined", (.150, .147, .142), .43, .95),
    "tungsten": ("machined", (.185, .178, .166), .30, 1.),
    "copper": ("cartridge", (.245, .098, .052), .43, .95),
    "winding": ("cartridge", (.190, .057, .024), .31, .78),
    "film": ("lamp", (.118, .046, .0085), .23, .0),
    "ceramic": ("ceramic", (.36, .335, .28), .55, .0),
    "alu": ("machined", (.40, .398, .39), .40, 1.),
    "sleeve": ("phenolic", (.0125, .0142, .0195), .36, .0),
    "phenolic": ("phenolic", (.034, .0145, .0095), .37, .0),
    "laminate": ("phenolic", (.098, .031, .018), .50, .0),
    "polymer": ("polymer", (.0175, .0178, .018), .60, .0),
    "braid": ("polymer", (.0165, .0168, .0172), .66, .0),
    "webbing": ("polymer", (.030, .0305, .023), .86, .0),
    "rubber": ("rubber", (.0125, .013, .0135), .83, .0),
    "sink": ("anodised", (.0165, .0165, .0175), .47, .5),
    "tag": ("stamped", (.30, .297, .288), .42, 1.),
    "void": ("recess", (.0045, .0045, .005), .82, .0),
    "stamp": ("recess", (.012, .0105, .009), .62, .3),
    "print": ("mark", (.30, .295, .27), .52, .0),
    "torque": ("mark", (.36, .235, .045), .55, .0),
    "status": ("lamp", (.172, .291, .31), .215, .0),
}

gun = Finish(finish_options(), MATERIALS, CONDITION, 40)
x, y, z = gun.pos.T
nx, ny, nz = gun.nor.T
steel, sheet, lam, tung = gun.is_("steel"), gun.is_("plate"), gun.is_("lam"), gun.is_("tungsten")
copper, wound, alu, sleeve = gun.is_("copper"), gun.is_("winding"), gun.is_("alu"), gun.is_("sleeve")
sheen, specks, oxide = gun.scan("steel_sheen", .16, .1), gun.scan("steel_specks", .13, 0.), gun.scan("steel_oxide", .15, .6)

grip = gun.zone((-.074, 0, -.09), (.059, .05, .075))
fore = gun.zone((.186, 0, -.08), (.054, .05, .07))
cheek = gun.zone((-.235, 0, .03), (.07, .06, .03))
mag = (z > .036) & (x < .037) & (x > -.222)
ends = ramp(x, -.190, -.208) * mag + ramp(x, -.012, .004) * mag      # where it's taken hold of to change it
gun.handle(.9 * grip + .8 * fore + .5 * cheek + .6 * ends, .6 * fore + .5 * cheek + .75 * ends + .30 * sheet, turn=.55)

# ---- Blackened plate. Its sheen does the work: cloudy, from the scan; the colour barely moves.
cloud, film = sheen - .50, oxide - .345
gun.rough += sheet * (.44 * cloud + .55 * film)
gun.base *= (1 + sheet * (.50 * cloud + 1.1 * film))[:, None]
gun.height += sheet * 1.6e-5 * film
# It has gone thin and grey along the edges that get handled, never in a bright line.
thin = sheet * ramp(gun.rim * .8 + .5 * gun.edge + .34 * gun.mid + 1.1 * cloud - .7 * gun.cavity, .62, 1.25)
gun.base = mix(gun.base, (.088, .088, .089), .62 * thin)
gun.metal += .25 * thin
gun.rough -= .07 * thin

# ---- Milled steel. Cutter arcs on the flats, a straight pass on what was done on its side, and oil dried in clouds.
bare = steel | alu
arcs = np.sin(np.hypot(x - .075, z - .30) * 2 * np.pi / .0016 + .5 * gun.fine) * ramp(np.abs(ny), .75, .95)
bars = np.sin(x * 2 * np.pi / .0015 + .8 * gun.fine) * ramp(np.abs(nz), .75, .95)
big = steel & ((np.abs(y) > .0215) | (z > .033)) & (x > -.215) & (x < .29)
milled = big * (arcs + bars) * (.5 + .5 * ramp(gun.mid, -1., 1.))
gun.height += 1.5e-6 * milled
gun.rough += .020 * milled
gun.rough += bare * (.38 * cloud + .20 * film)
gun.base *= (1 + bare * (.34 * cloud) + .03 * milled)[:, None]
# A film of old oil takes the white off it
oil = bare * ramp(gun.film + .30 * gun.cavity + .10 * gun.mid, .10, .42)
gun.base = mix(gun.base, gun.base * (.76, .73, .68), .45 * oil)
gun.rough += .07 * oil

# ---- The stacks: .5 mm core plates between two thicker ones, edge on. Varnish between them, a smear where they were filed.
lean = (x - RAKE * z) * 1000
stage = lean - 128 - 40 * np.round((lean - 128) / 40)
inner = lam & (np.abs(stage) < 6.9)
edge_on = ramp(np.abs(nx), .75, .45)
line = np.abs((stage / 1.0) % 1 - .5) * 2
each = np.sin(np.floor(stage) * 12.9898 + np.round((lean - 128) / 40) * 4.1) * .5
cut = ramp(line, .62, .95) * inner * edge_on
gun.height -= 2.2e-5 * cut
gun.base *= (1 - .52 * cut + .20 * each * inner * edge_on)[:, None]
gun.rough += .10 * cut + .10 * each * inner
joint = lam * ramp(np.abs(np.abs(stage) - 7.2), .55, .15) * edge_on
gun.base *= (1 - .7 * joint)[:, None]
gun.height -= 4e-5 * joint
caps = lam & (np.abs(stage) > 7.2)
gun.base = mix(gun.base, (.060, .061, .064), .8 * caps)
gun.rough += .06 * caps + .3 * lam * cloud

# ---- Specks of rust, from a scan of them: on bare steel and in the corners, rubbed off wherever a hand or a rag goes.
damp = ramp(specks, .35, .8) * ramp(gun.cavity + .18 * gun.mid + .12 * gun.rim, .12, .55) * (steel | lam | sheet)
damp *= 1 - .8 * ramp(grip + fore + cheek + ends, .2, .8)
tea = steel * ramp(gun.cavity + .10 * gun.mid + .8 * (oxide - .345), .40, .80) * .16
gun.base = mix(gun.base, mix(np.broadcast_to(np.float32((.095, .038, .015)), gun.base.shape), (.045, .020, .011), ramp(gun.fine, -1., 1.)),
               np.clip(.62 * damp + tea, 0, .8))
gun.rough += .24 * damp + .08 * tea
gun.metal *= 1 - .7 * damp

# ---- Heat. Straw, bronze, purple and blue on the prongs, all of it thin and broken; grey at the very end.
def temper(t):
    stops = [(.0, (.185, .178, .166)), (.22, (.215, .168, .105)), (.44, (.140, .082, .056)), (.58, (.078, .052, .068)),
             (.74, (.044, .057, .098)), (.90, (.070, .090, .108)), (1.0, (.090, .090, .090))]
    at = np.array([s[0] for s in stops])
    return np.stack([np.interp(t, at, [s[1][i] for s in stops]) for i in range(3)], -1)


heat = np.clip((x - .283) / .056 + .09 * gun.mid + .03 * gun.fine, 0, 1)
hot = tung & (x > .2735)
gun.base = mix(gun.base, temper(heat) * (1 + .06 * gun.fine[:, None]), .74 * hot)
gun.rough += hot * (.05 * heat + .24 * ramp(heat, .84, 1.) + .25 * cloud)
soot = ramp(x + .006 * gun.mid, .322, .340) * hot
gun.base = mix(gun.base, (.022, .021, .020), .55 * soot)
warm = np.clip(ramp(x, .25, .285) * steel * (x > .255) * (.45 + .25 * gun.mid), 0, .5)
gun.base = mix(gun.base, (.205, .150, .088), warm)

# ---- The heat sink: dyed black, bronzed where it cooks, bright where the saw went through it.
sink = gun.is_("sink")
cooled = sink & (x > .108)
gun.base = mix(gun.base, (.036, .024, .0175), cooled * ramp(x + .010 * gun.mid, .175, .262) * .8)
sawn = cooled & (np.abs(nx) > .8)
saw = np.sin(z * 2 * np.pi / .0011 + .9 * gun.fine)
gun.base = mix(gun.base, (.34, .338, .33), .80 * sawn)
gun.metal = mix(gun.metal, 1., sawn)
gun.rough = mix(gun.rough, .44 + .05 * saw, sawn)
gun.height += 2.e-6 * saw * sawn
# The sight's inner cheeks are grooved across so nothing glints into the eye
groove = ramp(np.abs(((z * 1000) / 1.6) % 1 - .5) * 2, .35, .9) * (sink & (x < .1)) * ramp(np.abs(ny), .5, .8)
gun.height -= 9e-5 * groove
gun.rough += .16 * (sink & (x < .1))

# ---- Copper. Bus bars go brown in a week, and stay pink only round the bolts. The winding wire is under clear enamel.
fresh = copper * np.clip(1.4 * gun.edge + .25 * gun.mid, 0, 1)
gun.base = mix(gun.base, (.135, .060, .036), copper * np.clip(.62 + 1.1 * cloud + .22 * gun.mid, 0, .95) * (1 - .6 * fresh))
gun.rough += copper * (.10 + .5 * cloud)
gun.base *= (1 + wound * (.15 * gun.mid + .10 * gun.fine - .75 * gun.cavity))[:, None]
baked = wound * ramp(x + .008 * gun.mid, .17, .255)      # darker where the field is strongest
gun.base = mix(gun.base, (.088, .030, .017), .60 * baked)
gun.rough += wound * (.10 * gun.cavity + .25 * cloud)

# ---- Polyimide film: clear amber over what's under it, a lap line, a few bubbles.
tape = gun.is_("film")
gun.base *= (1 + tape * (.22 * gun.mid + .13 * gun.fine))[:, None]
gun.rough += tape * (.05 * gun.mid + .24 * cloud)
gun.height += tape * 1.1e-5 * gun.noise((.006, .002, .002), 77, 2)
bubble = tape * ramp(gun.noise(.0032, 78, 1), 1.35, 1.9)
gun.base = mix(gun.base, (.19, .093, .026), .5 * bubble)

# ---- The capacitors' sleeve: shrunk on, so it ripples near the ends; the minus stripe down the upper outside.
ring = np.arctan2(z - CAN[1], (np.abs(y) - CAN[0]))      # 0 at the outside, pi/2 on top
if sleeve.any():
    stripe = sleeve & (np.abs(ring - 1.02) < .17)
    dash = stripe & (np.abs(ring - 1.02) < .055) & (np.abs(((x * 1000 + 3) % 11) - 5.5) < 2.4)
    ink = np.clip(.78 + .2 * gun.mid - 1.2 * np.maximum(gun.scan("chips_a", .08, .4) - .45, 0), 0, 1)
    gun.base = mix(gun.base, (.165, .168, .165), stripe * ~dash * ink)
    pinch = ramp(np.minimum(np.abs(x + .170), np.abs(x + .2445)), .007, .0)
    gun.height += sleeve * pinch * 4.5e-5 * np.sin(ring * 17 + 2 * gun.mid)
    gun.rough += sleeve * (.24 * cloud + .05 * gun.mid)
# The slots in the hose clamps' bands
band = steel & (np.abs(np.hypot(np.abs(y) - CAN[0], z - CAN[1]) - .0170) < .0006) & (x < -.17) & (x > -.245)
slot = band * ramp(np.abs(((ring * 17.) / 2.3 + 30) % 1 - .5) * 2, .62, .40) * ((np.abs(x + .237) < .0029) | (np.abs(x + .179) < .0029))
gun.base *= (1 - .88 * slot)[:, None]
gun.height -= 1.2e-4 * slot

# ---- The follower: cotton cloth in resin, sawn from a sheet. Weave on its faces, the plies on its cut edges, pale
# where it rubs the walls and the blades' feet have stood against it, dark with oil in between.
ply = gun.is_("laminate")
flat = ply * ramp(np.abs(nx), .6, .9)
warp = np.sin(y * 2 * np.pi / .00085 + .5 * gun.fine) * np.sin(z * 2 * np.pi / .00085 + .5 * gun.fine)
plies = np.abs(((x * 1000) / .55) % 1 - .5) * 2 * (ply - flat)
gun.height += 9e-6 * flat * warp - 1.2e-5 * plies
gun.base *= (1 + .16 * flat * warp - .34 * plies)[:, None]
oiled = ply * ramp(gun.film + .5 * gun.cavity + .18 * gun.mid, .05, .45)
gun.base = mix(gun.base, (.040, .014, .010), .68 * oiled)
gun.rough -= .10 * oiled
stood = flat * ramp(np.abs(np.abs(y) - .0074), .0042, .0012) * ramp(z, .0445, .047) * np.clip(.35 + .3 * gun.fine + .2 * gun.mid, 0, 1)
pale = np.clip(ply * (1.3 * gun.edge + .12 * gun.mid) + .30 * stood + ply * .7 * gun.scan("hairlines", .03, .3) ** 2, 0, .75)
gun.base = mix(gun.base, (.215, .105, .066), pale)
gun.rough += .10 * pale

# ---- The floor of the magazine: blacked, and dragged grey by everything that has run down it.
floor = gun.is_("void") * (z > .0395) * (z < .0435) * (x < -.014) * (x > -.20)
drag = gun.scan("scratch_long", .11, 0.)
lane = ramp(np.abs(np.abs(y) - .0074), .0052, .0015)
worn = floor * np.clip(.14 + .55 * lane * (.55 + .3 * gun.mid) + .9 * (drag - drag.mean()), 0, 1)
gun.base = mix(gun.base, (.105, .102, .097), worn)
gun.metal += .7 * worn
gun.rough -= .30 * worn

# ---- Woven things. The lead's sleeve is a fine plait, the pull a coarse one.
braid = gun.is_("braid")
turn = np.arctan2(np.abs(y) - .032, z + .0175) * 3.7
along = x * 1000
plait = np.sin((along + turn) * 2 * np.pi / 2.6) * np.sin((along - turn) * 2 * np.pi / 2.6)
gun.height += braid * 6e-5 * plait
gun.base *= (1 + braid * .42 * plait)[:, None]
gun.rough -= braid * .09 * plait
web = gun.is_("webbing")
weave = np.sin(y * 1000 * 2 * np.pi / 1.7) * np.sin((z + x) * 1000 * 2 * np.pi / 2.2)
gun.height += web * 7e-5 * weave
gun.base *= (1 + web * (.38 * weave + .18 * gun.mid))[:, None]
gun.base = mix(gun.base, (.075, .072, .058), web * .5 * ramp(gun.edge + .3 * gun.mid, .5, 1.))

# ---- Moulded grips. A fine even spark texture, a pebbled panel inside a smooth border, a parting line down the middle.
poly = gun.is_("polymer")
spark = gun.noise(.00095, 91, 1)
gun.height += poly * 7e-6 * spark
back = -.0905 - (z + .046) * -.30
inside = np.minimum.reduce([(z + .131) / .004, (-.049 - z) / .004, (x - (-.0975 - (z + .09) * -.28)) / .004, ((-.0475 - (z + .09) * -.34) - x) / .004])
panel = poly * (x < 0) * ramp(inside, 0., 1.) * ramp(np.abs(ny), .72, .92)
u, v = (x + .28 * z) * 1000 / 1.75, z * 1000 / 1.75
row = np.floor(v)
du, dv = (u + .5 * (row % 2)) % 1 - .5, v % 1 - .5
dome = np.sqrt(np.clip(1 - (du * du + dv * dv) / .19, 0, 1))
gun.height += panel * 1.5e-4 * (dome - .4)
gun.rough += panel * (.07 - .17 * dome * ramp(grip, .3, .9))
seam = poly * ramp(np.abs(y), .0005, .00015)
gun.height += 2.5e-5 * seam
gun.rough += poly * (.30 * cloud)
shine = poly * ramp(grip + fore, .25, .9) * np.clip(.45 + .5 * gun.mid + gun.edge, 0, 1)
gun.rough -= .12 * shine
gun.base = mix(gun.base, (.030, .029, .0275), poly * .5 * ramp(specks + .3 * gun.mid, .2, .7) * ramp(gun.cavity, .1, .4))

# ---- Struck and etched: sunk in, with a little burr round the hammered ones, and the oil has settled there.
struck = gun.is_("stamp")
gun.height -= 1.6e-4 * struck
gun.rough += gun.is_("print", "torque") * .1 * gun.mid
faded = gun.is_("print", "torque") * np.clip(.25 + .25 * gun.mid + .3 * gun.edge, 0, .6)
gun.base *= (1 - .6 * faded)[:, None]
dust = (gun.is_("plate", "sleeve", "sink", "polymer", "phenolic", "braid", "rubber")) * ramp(nz, .55, .95) * np.clip(.30 + 1.1 * (gun.scan("grunge", .07, .9) - .28) + .15 * gun.mid, 0, 1)
dust *= ramp(gun.cavity + .10 * gun.mid, .04, .40)
gun.base = mix(gun.base, (.070, .066, .058), .42 * dust)
gun.rough += .12 * dust

gun.rough = np.clip(gun.rough, .17, .95)
gun.write("splinter", {"status": (.55, .82, .85)}, emission_size=1024)
