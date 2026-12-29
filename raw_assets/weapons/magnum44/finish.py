"""Model 629, six inch.
Owner      A target shooter. The Enforcer bought it complete with the original stocks.
Care       Wiped with an oily cloth after shooting, stored in its lined case.
Materials  Turned stainless drum, polished frame, case-hardened hammer, black sights, oiled walnut.
CONDITION  0.15. The thin cylinder stop track is the one place use is unmistakable.

python3 raw_assets/weapons/magnum44/finish.py --maps /tmp/maps629 --out assets/weapons/magnum44/textures
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../_lib"))
from fieldwear import Surface, mix, ramp

CONDITION = .15
opt = lambda name: sys.argv[sys.argv.index(name) + 1]
gun = Surface(opt("--maps"), 2 if "--fast" in sys.argv else 1)
# Linear reflectance, roughness, metal. The inserts have no lamp or bloom.
MATERIALS = {
    "stainless": ((.539, .544, .553), .232, 1.),
    "turned": ((.567, .575, .582), .205, 1.),
    "stainless_satin": ((.221, .227, .236), .455, .94),
    "dark_steel": ((.038, .041, .046), .40, .82),
    "bore": ((.006, .006, .007), .72, .57),
    "wood": ((.085, .028, .012), .335, 0.),
    "wood_checkered": ((.052, .016, .007), .50, 0.),
    "hardened": ((.204, .181, .162), .322, .97),
    "ramp": ((.018, .02, .022), .52, .72),
    "leaf": ((.019, .02, .022), .54, .72),
    "medallion": ((.65, .46, .205), .32, 1.),
    "brass": ((.65, .435, .16), .275, 1.),
    "primer": ((.55, .52, .48), .325, 1.),
    "jacket": ((.67, .285, .134), .32, 1.),
    "lead": ((.22, .216, .222), .55, .82),
    "loader_black": ((.016, .016, .017), .57, 0.),
    "engraving": ((.166, .156, .14), .46, .96),
}
base, rough, metal = (gun.per_kind({k: row[i] for k, row in MATERIALS.items()}) for i in range(3))
x, y, z = gun.pos.T
stain, drum, satin = gun.is_("stainless"), gun.is_("turned"), gun.is_("stainless_satin")
steel = stain | drum | satin
wood = gun.is_("wood", "wood_checkered")
mottle = gun.scan("mottle", .098, -.51)
film = gun.scan("grease", .105, .4)
mid = gun.noise(.014, 11)
fine = gun.noise(.0022, 12, 2)
blast = gun.noise(.00068, 13, 2)
brush = gun.brushed(.00093, .039, 14)
# The turned finish circles the cylinder, stopping at the end faces.
wall = drum & (np.abs(gun.nor[:, 0]) < .65)
rings = gun.noise((.00078, .039, .039), 17, 2)
brush[wall] = rings[wall]
del rings
sheen = .013 * mid + .009 * fine + .067 * (mottle - .5) + .075 * (film - .25)
base *= (1. + .01 * mid + .008 * fine + .013 * brush * (drum | stain))[:, None]
rough += sheen + .024 * brush * (stain | drum) + .029 * blast * satin
height = 2.9e-6 * brush * steel + blast * (.8e-6 + 4.e-6 * satin + 1.6e-5 * gun.is_("loader_black"))

# The top flat and the backstrap see a cloth, the latch sees a thumb.
hold = (gun.zone((-.05, .015, -.022), (.028, .016, .026))
        + .8 * gun.zone((-.078, 0., -.036), (.031, .031, .046))
        + .45 * gun.zone((.045, 0., .012), (.15, .008, .006)))
rub = ramp(hold * (.64 + .35 * mid + film), .1, 1.0)
rough -= (.04 + .14 * CONDITION) * rub
rough -= .065 * steel * gun.rim * ramp(mid + .5 * fine, -.5, .8)
# Very fine scoring at the stop notches, broken where the stop lifts free.
path = np.abs(x - (-.0224 + (626 - 610) / 2770.))
track = ramp(path, .00032, .000065) * wall * ramp(mid + .5 * fine, -1.45, -.32)
base = mix(base, (.246, .228, .206), .72 * track)
rough -= .104 * track
height -= 12.e-6 * track
# Lift out a few fine lines where a cloth has crossed the steel, never the sight.
lines = ramp(gun.scan("hairlines", .065, -.055), .14, .37) * steel * (.18 + .78 * rub)
rough += .18 * CONDITION * lines
height -= 1.2e-5 * CONDITION * lines

# Two tools left deliberate cuts. The file ran lengthwise over the sight rib.
# A pair of crossing passes cut the thumb pad on the hammer.
up = ramp(gun.nor[:, 2], .65, .94)
rib = satin * up * (x > .043) * (np.abs(y) < .0039) * (z > .012)
file_cut = rib * (.5 + .5 * np.cos(y * (2 * np.pi / .00071)))
base *= (1 - .22 * file_cut)[:, None]
rough += .075 * rib
height -= 3.5e-5 * file_cut
hard = gun.is_("hardened")
# The trigger and target hammer keep a muted straw and blue temper. Their
# highly polished sides show a narrow dark bevel under the thumb pad.
temper = ramp(.66 * mid + .23 * fine + 2 * (film - .13), -.3, .68)
base = mix(base, (.088, .115, .154), .78 * hard * temper)
rough -= .063 * hard * ramp(np.abs(gun.nor[:, 1]), .71, .96)
spur = hard * up * (x < -.048) * (x > -.067) * (np.abs(y) < .00582) * (z > .0018)
cut = lambda q: np.abs((q / .00127) % 1. - .5) * 2.
valley = spur * (1 - np.minimum(cut(.707 * (x + y)), cut(.707 * (x - y))))
base *= (1 - .6 * valley)[:, None]
height -= 2.2e-4 * valley
rough += .19 * valley

# Reflective white inlay in the rear face, following the existing notch.
# The top of the sloping front ramp carries a recessed red polymer insert.
rear = gun.is_("leaf") * ramp(-gun.nor[:, 0], .56, .86)
depth = .02160 - z
distance = np.maximum(np.abs(y) - .0015, depth - .0016)
outline = (rear * ramp(distance, .00025, .00035) * ramp(distance, .00102, .00091)
           * ramp(depth, .00004, .00016))
insert = (gun.is_("ramp") * up * ramp(x, .154, .1542) * ramp(x, .168, .1679)
          * ramp(abs(y), .00146, .00132))
base = mix(base, (.589, .583, .526), outline)
base = mix(base, (.724, .043, .008), insert)
metal *= 1 - np.maximum(insert, outline)
height -= .000052 * outline + .00011 * insert
height += 2.8e-5 * rear * (1. - outline) * np.sin(z * 2 * np.pi / .00058)

# The original stocks are a bookmatched pair. A continuous dark blank shows
# through both the polished border and the field of cut diamonds.
stock, pores = gun.timber(wood, (.039, .0105, .0058), .154, 1.232, (.7, .36))
a, b = x[wood], z[wood]
fig = gun.noise((.009, .044, .042), 28)[wood]
stock *= np.clip(1. + .43 * fig + .13 * mid[wood] - .38 * pores, .21, 2.16)[:, None]
stock *= 1 + ramp(fig, .14, 1.46)[:, None] * np.array([.18, .54, .22], np.float32)
# The exposed end grain drinks more of the dark oil.
stock *= (1 - .28 * ramp(b, -.098, -.133))[:, None]
checked = gun.is_("wood_checkered")[wood]
# Cut with crossing V grooves, 20 lines per inch. Lower, oil-dark valleys.
diamond = np.minimum(cut(.865 * a + .502 * b), cut(.865 * a - .502 * b))
base[wood] = stock * np.where(checked, .38 + .56 * diamond, 1.)[:, None]
rough[wood] += .095 * pores + .02 * fig - .085 * diamond * checked
height[wood] = (.000135 * diamond - .000085) * checked - 2.5e-5 * pores

# A trace of oil in the corners around the rod and the knurling. No chips.
dark = ramp(gun.cavity + .08 * mid, .32, .91) * (.42 + CONDITION)
base = mix(base, (.023, .019, .017), dark)
rough = mix(rough, .53, dark)
glow = np.zeros_like(base)  # Both sight inserts depend entirely on light from the scene.
gun.save(opt("--out"), "magnum44", base, rough, metal, height, glow, emission_size=256)
