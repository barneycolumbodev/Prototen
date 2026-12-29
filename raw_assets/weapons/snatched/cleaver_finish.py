"""A butcher's heavy cleaver carried by a Hatchet Man.
He hangs it by the hole, sharpens it on a water stone and oils the handle.
Hammer-black carbon steel, a satin grind and a turned hardwood grip with brass fittings.
CONDITION 0.45. The hook has worn through the scale and the ferrule is thumb-polished.

  python3 raw_assets/weapons/snatched/cleaver_finish.py --maps /tmp/cleaver_maps --out assets/weapons/snatched
  python3 raw_assets/weapons/snatched/cleaver_finish.py --maps /tmp/cleaver_world --out assets/weapons/enemy/textures
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "..", "_lib"))
from blade_surface import blade_maps, cheeks, stroke
from fieldwear import mix, ramp

CONDITION = .45
tool, held, out = blade_maps()
x, side, z = tool.pos.T * 1000
if held:
    blade = tool.is_("blade_cleaver_dark")
    wood = tool.is_("cleaver_wood")
    brass = tool.is_("brass_cap")
    spine = -18
    edge = 68 - 5.5 * np.maximum(0, (x - 78) / 230) ** 2.6
    eye = np.hypot(x - 285, z + 2) - 5.2
else:
    blade = tool.is_("t_kurouchi", "t_carbon_steel", "t_edge")
    wood = tool.is_("t_pale_wood")
    brass = tool.is_("t_brass")
    # The world blade is traced from the Commons photo in triad_arms/build.py.
    # Follow its gently sloping back, swept edge and slightly smaller hanging hole.
    spine = -12.7 + (x - 71) * .012
    edge = np.interp(x, [70, 133, 224, 297, 299], [69.7, 68.8, 66.4, 61.5, 59.1]).astype(np.float32)
    eye = np.hypot(x - 275.76, z - 4.55) - 4.85

depth = z - spine
land = edge - z
flat = blade * ramp(np.abs(tool.nor[:, 1]), .85, .97)
worn = cheeks(tool)
grime = worn.scan("grunge", .195, .37)
oil = worn.scan("grease", .14, -.68)
dust = worn.scan("mottle", .107, .02)
scratch = ramp(worn.scan("scratch_long", .122, -.56), .12, .48)
hairs = ramp(worn.scan("hairlines", .143, .30), .07, .25)
cloud, mid = tool.noise(.050, 15), tool.noise(.013, 16)
fine, grain = tool.noise(.0027, 17), tool.noise(.00063, 18, 2)

# Shallow overlapping blows. A slightly different path down each cheek keeps the
# individual facets, most visible in reflection, from lining up like a pattern.
hammer = np.zeros_like(x)
rng = np.random.default_rng(132)
for face in (-1, 1):
    upper = (side * face > 0) & (depth < 43) & blade
    u, v = x[upper] + .24 * fine[upper], depth[upper] + .17 * fine[upper]
    hollows = np.zeros_like(u)
    for row in range(4):
        for col in range(22):
            centre = (87 + 10 * col + (row % 2) * 5, 5 + 7.7 * row)
            a, b = rng.normal(centre, (1.4, 1.1))
            ru, rv = rng.uniform((4.3, 3.0), (6.3, 4.4))
            tilt = rng.uniform(-.4, .4)
            d = ((u - a + tilt * (v - b)) / ru) ** 2 + ((v - b) / rv) ** 2
            hollows += rng.uniform(.47, 1.) * np.maximum(1 - d, 0) ** 1.63
    hammer[upper] = hollows
hammer *= flat

# The hook rubs the inside of the bore bright. Along the spine only the exposed
# high spots of the scale have rubbed down to steel.
hook = blade * ramp(eye + .23 * fine, 1.65, .22) * (.19 + .81 * ramp(depth, 18, 11))
rub = ramp(.75 * tool.rim + .6 * tool.edge + .53 * scratch + .22 * fine - .36 * tool.cavity, .52, 1.49)
line = 35 + 1.15 * cloud + .58 * mid + .26 * fine + 1.1 * (grime - .29)
skin = blade * ramp(depth - line, 1.45, -1.28) * (1 - hook) * (1 - CONDITION * rub)
scale = mix((.022, .021, .020), (.044, .049, .055), ramp(dust + .2 * cloud, .02, .95))
scale *= (1 - .47 * hammer + .06 * fine - .16 * oil)[:, None]
belt = tool.noise((.00041, .001, .018), 3, 2)
stone = tool.noise((.019, .001, .00054), 4, 2)
base = mix((.298, .324, .35), (.362, .34, .309), ramp(grime + .19 * mid, .11, .56))
base *= (1 + .033 * belt + .036 * mid + .048 * cloud - .14 * oil)[:, None]
base = mix(base, scale, skin)
base = mix(base, (.316, .303, .284), hook)
rough = .33 + .023 * belt + .018 * cloud - .066 * hook
rough = mix(rough, .436 + .099 * hammer + .032 * mid, skin)
rough += .127 * (grime - .29) - .086 * oil
metal = .986 - skin * (.21 + .12 * grime)
height = mix(.0000022 * belt, .000033 + .000011 * fine + .000010 * grain - .00029 * hammer, skin)

# The old guild stamp is pressed through the scale, 6 mm below the back.
stamp_z = depth - 18
seal = stroke(x, stamp_z, [(91, -12), (112, -12), (112, 9), (91, 9), (91, -12)], 1.15)
seal += stroke(x, stamp_z, [(95, -5), (95, 4), (108, 4), (108, -5)], 1.2)
seal += stroke(x, stamp_z, [(101.5, 4), (101.5, -8)], 1.2)
seal = np.minimum(1, seal) * flat
gold = np.array((.51, .304, .083), np.float32) * (1 + .077 * fine - .22 * oil - .18 * hammer)[:, None]
base = mix(base, gold, seal)
rough = mix(rough, .392 + .041 * fine, seal)
height -= .000145 * seal
metal = mix(metal, .72, seal)

# A wide regrind follows the belly. Keep the final few millimetres polished.
grind = blade * ramp(land - .56 * mid - .37 * cloud, 19.4, 16.7)
hone = blade * ramp(land - .18 * mid, 4.2, 3.6)
base = mix(base, (.515, .54, .566), grind)
base = mix(base, (.666, .663, .646), hone)
base *= (1 + grind * (.035 * stone + .028 * fine - .2 * oil))[:, None]
rough = mix(rough, .247 + .015 * stone + .016 * mid + .084 * (grime - .29), grind)
rough = mix(rough, .17 + .018 * stone, hone)
height = mix(height, .0000025 * belt + .000001 * grain, grind)
height = mix(height, .0000021 * stone, hone)
exposure = .23 + .45 * ramp(land, 42, 18) + .52 * hook + .31 * tool.edge
score = CONDITION * blade * (.61 * scratch + .34 * hairs) * exposure * (1 - .53 * skin) * (1 - .74 * hone)
base = mix(base, (.45, .44, .42), .54 * score)
height -= .000043 * score
rough -= .133 * score

# Turned steel at the ferrule and pin, with tarnish in the brass recesses.
fittings = ~(wood | blade)
touch = ramp(np.abs(x - 7), 74, 28) * (.54 + .37 * oil)
brushed = tool.noise((.00046, .009, .009), 22, 2)
patina = ramp(.31 * mid + grime + .58 * tool.cavity - .38 * touch, .09, .99)
hardware = mix((.352, .359, .366), (.68, .409, .113), brass)
hardware = mix(hardware, (.112, .070, .029), patina * (.17 + .54 * brass))
base[fittings] = hardware[fittings] * (1 + .028 * brushed + .034 * mid)[fittings, None]
rough[fittings] = (.328 + .022 * brushed + .17 * patina - .094 * touch - .076 * tool.edge)[fittings]
metal[fittings] = (.98 - .16 * patina)[fittings]
height[fittings] = (.000002 * brushed - .00001 * patina)[fittings]

timber, pores = tool.timber(wood, (.178, .073, .029), .166, angle=-.018, offset=(.57, .41))
end = ramp(np.abs(tool.nor[:, 0]), .7, .95)
timber *= (1 + .073 * mid - .18 * oil - .127 * touch - .22 * end)[wood, None]
base[wood] = timber
height[wood] = .000006 * grain[wood] - .000046 * pores
rough[wood] = (.472 + .051 * mid - .17 * touch + .168 * end)[wood] + .121 * pores
metal[wood] = 0
dirt = ramp(tool.cavity + .14 * grime + .04 * mid, .32, .88)
base = mix(base, (.029, .019, .012), .61 * dirt)
rough = mix(rough, .626, .51 * dirt)
tool.save(out, "cleaver_fp" if held else "cleaver", base, rough, metal, height, None, size=tool.size)
