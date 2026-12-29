"""A dock worker's fire axe, snatched from a Hatchet Man.
He hones the edge and renews the friction tape. The poll has driven plenty of nails.
Baked red enamel over dark drop-forged steel, an oiled hickory haft and a steel wedge.
CONDITION 0.6. Misses mark the throat and the eye. Most of the cheeks still hold paint.

  python3 raw_assets/weapons/snatched/finish.py --maps /tmp/axe_maps --out assets/weapons/snatched
  python3 raw_assets/weapons/snatched/finish.py --maps /tmp/hatchet_maps --out assets/weapons/enemy/textures
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "..", "_lib"))
from blade_surface import blade_maps, cheeks
from fieldwear import mix, ramp

CONDITION = .6
axe, held, out = blade_maps()
if held:
    head = axe.is_("blade_axe_red")
    # The collar (blade_axe_poll) stays in dark, bare steel. Its two rivets shine.
    fittings = axe.is_("ferrule_steel")
    wood = axe.is_("hickory_shaft")
    tape = axe.is_("grip_tape")
else:
    head = axe.is_("t_fire_red", "t_forged", "t_edge")
    fittings = axe.is_("t_bright")
    wood = axe.is_("t_hickory")
    tape = axe.is_("t_rubber")

# Distances to the edge and hammer face, in millimetres. The world model's cutting
# edge curves across the traced Plumb head and its striking end is a little longer.
h, lateral, bit = axe.pos.T * 1000
if held:
    edge = 126 - bit
    poll = bit + 62
    puller = 0.
else:
    line = np.interp(h, [198, 200, 218, 246, 271, 281, 284], [71, 74, 73.8, 70, 64.5, 60.8, 55])
    edge = line.astype(np.float32) - bit
    poll = bit + 80
    # The half-hatchet has a V notch beneath the bit for pulling nails.
    puller = ramp(np.hypot(h - 220, bit - 35), 8, 3)

large, mid = axe.noise(.052, 2), axe.noise(.012, 3)
fine, grain = axe.noise(.0026, 4, 2), axe.noise(.00085, 5, 2)
worn = cheeks(axe)
grime = worn.scan("grunge", .13, .4)
oil = worn.scan("grease", .104, -.5)
flake = np.maximum(worn.scan("chips_a", .132, -.5), .8 * worn.scan("chips_b", .067, 1.2))
scratch = ramp(worn.scan("scratch_long", .103, 1.13), .12, .48)
web = ramp(worn.scan("scratch_web", .074, .35), .11, .33)
worn.pos[:, 0] = axe.pos[:, 0] + .084 * axe.pos[:, 2]
marks = worn.noise((.00047, .002, .017), 6, 2)

# Forging scale darkens in hollows, burnishes at the hammer and along the collar.
contact = np.clip(.6 * axe.edge + .35 * axe.rim + (.85 * ramp(poll, 4, .5) + puller) * head
                  - .7 * axe.cavity, 0, 1)
rust = ramp(.85 * grime + .17 * mid + .09 * fine + .35 * axe.cavity, .36, .74) * (1 - contact)
base = mix((.115, .112, .108), (.30, .288, .27), np.maximum(contact, .76 * fittings))
base = mix(base, (.068, .037, .018), CONDITION * rust)
base *= (1 + .10 * large + .055 * mid + .07 * fine)[:, None]
rough = .50 + .045 * mid + .26 * (grime - .29) + .11 * rust - .19 * contact - .14 * fittings
metal = .98 - .44 * rust
height = .000017 * fine + .000012 * grain - .000028 * rust

# Striking nails polishes the middle of the poll, leaving scattered small dings.
strike = ((h - (291 if held else 267)) / 14) ** 2 + (lateral / 11) ** 2
peen = head * ramp(poll, 3.5, 1.) * ramp(strike + .14 * fine, 1.8, .04)
dings = peen * ramp(.55 * flake + .30 * fine + .24 * grain, .25, .79)
base = mix(base, (.365, .35, .334), .78 * peen)
base = mix(base, (.104, .089, .074), .72 * dings)
rough += peen * (.04 * grain - .043) + .18 * dings
height -= .000106 * dings

# A cloudy enamel, chipped where it has been levered and where it strikes.
# The shoulder of the grind varies along the blade. The oxide under the paint
# stays between the paint line and the part of the bit the file reaches.
run = 3 * large + 1.1 * mid + .4 * fine
edge_wear = ramp(edge - run, 53, 29)
poll_wear = ramp(poll + .55 * run, 31, 15)
risk = np.maximum(edge_wear, poll_wear) + puller + 1.1 * axe.rim + .50 * axe.edge - .6 * axe.cavity
loss = .68 * flake + .50 * risk + .15 * mid + .065 * fine + .24 * scratch + .12 * web
chips = ramp(loss, 1.18 - .70 * CONDITION, 1.30 - .70 * CONDITION)
coat = head * ramp(edge - run, 29, 31) * ramp(poll + .55 * run, 12, 14) * (1 - chips) * (1 - puller)
fade = ramp(.58 * large + .32 * mid + 1.8 * (grime - .29), -.75, 1.35)
red = mix((.151, .008, .005), (.308, .025, .013), fade)
red *= (1 + .032 * fine + .06 * large - .16 * oil)[:, None]
base = mix(base, red, coat)
rough = mix(rough, .43 + .08 * fade + .035 * mid + .26 * (grime - .29) - .16 * oil, coat)
metal = mix(metal, .015, coat)
height = mix(height, .000078 + .000011 * fine + .000005 * grain, coat)

# File marks toward the edge. The last few millimetres are honed along it.
hone = axe.noise((.018, .001, .0007), 7, 2)
grind = head * ramp(edge - .55 * run, 24, 19)
bevel = head * ramp(edge - .12 * mid - .55 * large, 4.9, 4)
lip = head * ramp(edge, 1.2, .45)
base = mix(base, (.315, .308, .299), grind)
base = mix(base, (.48, .47, .45), bevel)
base = mix(base, (.61, .60, .57), lip)
base *= (1 + grind * (.045 * marks + .035 * fine + .04 * mid - .24 * grime))[:, None]
rough = mix(rough, .39 + .022 * marks + .02 * mid + .14 * (grime - .29), grind)
rough = mix(rough, .265 + .021 * hone, bevel)
metal = mix(metal, 1., grind)
height = mix(height, .0000026 * marks + .000002 * grain, grind)
height = mix(height, .000002 * hone, bevel)
scored = CONDITION * head * (.62 * scratch + .28 * web) * ramp(risk + .45 * mid + .30, .06, .82)
base = mix(base, (.46, .45, .42), .48 * scored)
rough -= .13 * scored
height -= .000044 * scored

# One continuous cut of hickory. The oiled throat has a sheen from choking up on
# the haft, with compressed fibres just below the eye where a blow went wide.
timber, pores = axe.timber(wood, (.204, .099, .039), .225, angle=.012, offset=(.16, .29))
grip = ramp(np.abs(h - 60), 99, 18) * (.50 + .48 * oil)
throat = ramp(h, 143, 218) * ramp(bit, -12, 12)
dent = throat * ramp(.64 * flake + .14 * mid + .09 * grain + .2 * grime, .47, .91)
end = ramp(np.abs(axe.nor[:, 0]), .72, .97)
timber *= (1 + .10 * large + .07 * mid - .25 * grip - .26 * oil - .22 * throat
           + end * (.12 * grain - .31))[wood, None]
base[wood] = mix(timber, (.069, .035, .011), .85 * dent[wood])
rough[wood] = (.49 - .20 * grip + .055 * mid + .12 * dent + .13 * end)[wood] + .145 * pores
height[wood] = (.000005 * grain * (1 + 2 * end) - .00013 * dent)[wood] - .000054 * pores
base[tape] = np.array((.023, .022, .021), np.float32) * (1 + .09 * mid + .08 * grain + .2 * grime)[tape, None]
rough[tape] = (.82 + .04 * fine - .11 * grip)[tape]
height[tape] = .000017 * grain[tape]

dirt = ramp(axe.cavity + .16 * grime + .04 * mid, .32, .91)
base = mix(base, (.024, .018, .011), .68 * dirt)
rough = mix(rough, .66, .6 * dirt)
metal[wood | tape] = 0
axe.save(out, "axe_fp" if held else "hatchet", base, rough, metal, height, None, size=axe.size)
print("Fire axe enamel covers %.1f%% of the head" % (100 * coat[head].mean()))
