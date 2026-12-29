"""The operative's KB-1, blackened at the factory and kept close.
He wipes it down after use. The sheath polishes the belly and the thumb finds the jimping.
Black phosphate over steel, a milled fuller, straw-coloured proofs and a moulded rubber grip.
CONDITION 0.25. Fine scuffs in the coating, a clean, recently honed cutting edge.

  python3 raw_assets/weapons/knife/finish.py --maps /tmp/kb1_maps --out assets/weapons/knife
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "..", "_lib"))
from blade_surface import blade_maps, cheeks, stroke
from field2d import polyline_dist
from fieldwear import mix, ramp

CONDITION = .25
knife, _, out = blade_maps()
blade = knife.is_("blade_coat")
grip = knife.is_("knife_grip")
x, _, z = knife.pos.T * 1000
worn = cheeks(knife)
oil = worn.scan("grease", .183, .28)
dust = worn.scan("grunge", .15, -.49)
hairs = ramp(worn.scan("hairlines", .088, -.13), .074, .36)
scuff = ramp(worn.scan("scratch_long", .109, .37), .15, .45)
cloud, fine = knife.noise(.025, 4), knife.noise(.003, 6)
grain = knife.noise(.00055, 7, 2)

# Match both shoulders of the loft in build.py, right through the clip point.
clip = np.maximum((x - 168) / 67, 0)
belly = np.maximum((x - 150) / 85, 0)
spine = -13 + 12 * clip ** 1.25
edge = 23 - 24 * belly ** 2.2
width = np.maximum(edge - spine, 0)
ground = blade * ramp(z - edge + .4 * width - .07 * fine, -.22, .16)
hone = blade * ramp(z - edge + np.minimum(1.6, .16 * width), -.17, .14)
swedge = blade * ramp(spine + np.minimum(.8 + 3 * clip, .25 * width) - z, -.12, .17)

# Matte phosphate. The jimping sits proud of the spine, with brighter tops where
# it catches on the sheath. The inside corners stay dark with trapped oil.
jimping = ramp(z - spine, -.08, -.7) * ramp(x, 95, 86)
sheath = ramp(x, 100, 214) * ramp(z - spine, 1, 14)
rub = blade * np.clip(.35 * knife.edge + .48 * jimping + .17 * swedge + .27 * sheath
                      + .24 * ramp(x, 205, 232) - .51 * knife.cavity, 0, 1)
worn_through = ramp(rub + CONDITION * (.48 * fine + .65 * scuff + .32 * hairs), .46, .99)
base = mix((.024, .031, .039), (.155, .165, .169), worn_through)
base *= (1 + .07 * cloud + .034 * fine + .045 * grain - .25 * oil + .22 * (dust - .29))[:, None]
rough = .47 + .034 * cloud + .136 * (dust - .29) - .106 * oil - .12 * rub
metal = .76 + .19 * worn_through
height = .000006 * grain + .000004 * fine - .000011 * worn_through

# The fuller has a round bottom, a machined rim and a short angled run-out.
# Preserve the original two chevrons and three proof strokes at the ricasso.
flat = blade * ramp(np.abs(knife.nor[:, 1]), .90, .99)
d = polyline_dist(x, z, [(91, -5), (167, -5), (188, -4)])
groove = flat * ramp(d, 2.72, 2.25)
rim = flat * ramp(d, 3.17, 2.84) * (1 - groove)
base = mix(base, (.009, .014, .020), .85 * groove)
base = mix(base, (.133, .148, .160), .69 * rim)
height -= .00035 * flat * np.maximum(1 - (d / 2.93) ** 2, 0) ** 1.45
rough += .058 * groove - .108 * rim
mark = stroke(x, z, [(66, -7), (71, -2), (76, -7)], .85)
mark += stroke(x, z, [(66, -3), (71, 2), (76, -3)], .85)
for station in (80, 82, 84):
    mark += stroke(x, z, [(station, -6), (station, -2)], .46)
mark = np.minimum(mark, 1) * flat
proof = np.array((.53, .366, .126), np.float32) * (1 + .067 * fine - .23 * oil - .15 * scuff)[:, None]
base = mix(base, proof, mark)
height -= .000063 * mark
rough = mix(rough, .36 + .042 * fine, mark)
metal = mix(metal, .57, mark)

# A fine transverse belt grind under the hollow. The stone runs along the edge.
belt = knife.noise((.00037, .001, .014), 19, 2)
stone = knife.noise((.017, .001, .00043), 21, 2)
base = mix(base, (.327, .35, .372), ground)
base = mix(base, (.65, .654, .65), hone)
base *= (1 + ground * (.025 * belt + .018 * fine + .09 * (dust - .29) - .11 * oil))[:, None]
rough = mix(rough, .347 + .014 * belt + .016 * cloud + .076 * (dust - .29) - .055 * oil, ground)
rough = mix(rough, .214 + .018 * stone + .01 * fine, hone)
height = mix(height, .0000018 * belt + .0000011 * grain, ground)
height = mix(height, .000002 * stone, hone)
metal = mix(metal, .992, ground)
score = CONDITION * blade * (.76 * scuff + .57 * hairs) * (.3 + .8 * rub + .36 * ground) * (1 - hone)
base = mix(base, (.34, .35, .36), .50 * score)
rough -= .15 * score
height -= .000052 * score

# The palm smooths the high spots on the moulded rubber between the ribs.
polish = ramp(np.abs(x - 2), 52, 21) * (.53 + .38 * oil + .24 * knife.rim) * (1 - knife.cavity)
grit = .08 * fine + .085 * grain + .16 * (dust - .29)
base[grip] = np.array((.023, .026, .024), np.float32) * (1 + grit - .16 * polish)[grip, None]
rough[grip] = (.758 + .036 * fine + .035 * grain - .21 * polish)[grip]
height[grip] = (.000019 * grain * (1 - .46 * polish))[grip]
metal[grip] = 0
knife.save(out, "kb1_fp", base, rough, metal, height, None, size=knife.size)
