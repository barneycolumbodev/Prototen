"""The 870's surface, worked out on its baked maps (raw_assets/_lib/fieldwear.py), for the player's and the enemy's.

  python3 raw_assets/weapons/rem870/finish.py --maps <dir>/fp --out assets/weapons/snatched/textures --name pump_fp [--fast]
  python3 raw_assets/weapons/rem870/finish.py --maps <dir>/tp --out assets/weapons/enemy/textures --name pump --size 1024

Whose is it?   Los Angeles, 77th Street Division, gun 14 in the rack. Fifteen years upright in a patrol car's lock, out
               on every bad night of 1992, gone from the inventory in 1993. Somebody ground the number off. Then the triad.
How is it kept? An armourer oiled it until it vanished; nobody has scrubbed it since. It works. Black, greasy, scarred.
Of what?       Charcoal phosphate on the steel, gone dark where hands oil it and silver where the car's lock held it. Black
               enamel on the folding stock and the vented shield, chipped to bare steel where they knock and fold.
               Walnut under old varnish, near black in its grooves. Hard rubber gone grey. White stencil paint, half gone.
CONDITION      0.55: every mark has a cause (the rack, the hinge, the pump's stroke, the pavement), and the rest is sound.
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../_lib"))
from fieldwear import Surface, mix, ramp

opt = lambda name, default: sys.argv[sys.argv.index(name) + 1] if name in sys.argv else default
NAME, SIZE, FAST = opt("--name", "pump_fp"), int(opt("--size", 2048)), "--fast" in sys.argv
TUBE = 32.3                     # the magazine's axis, below the bore
P = .001                        # build.py measures in millimetres: u along the bore, v down from it
at = lambda u, v, y=0.: (u * P, y * P, -v * P)
box = lambda u, v, y: (u * P, y * P, v * P)

gun = Surface(opt("--maps", ""), 2 if FAST else 1)
x, y, z = gun.pos.T
u, v, w = x / P, -z / P, y / P
side, nor_up = np.abs(gun.nor[:, 1]), gun.nor[:, 2]
k = lambda table, default=0.: gun.per_kind(table, default)
is_ = gun.is_
broad, mid, fine, tiny = gun.noise(.06, 1), gun.noise(.014, 2), gun.noise(.003, 3, 2), gun.noise(.0008, 4, 2)


def drawn(size, seed, along=.03, axis=0):
    """Noise pulled out along the part: brushing, wood fibre."""
    keep, s = gun.pos, np.ones(3, np.float32)
    s[axis] = along
    gun.pos = keep * s
    out = gun.noise(size, seed, 3)
    gun.pos = keep
    return out


def lines(coord, pitch, seed):
    """One value for each line of `coord` (mm): what a sliding or turning part scores into the one it rubs."""
    t = np.random.default_rng(seed).normal(size=4096).astype(np.float32)
    q = coord / pitch + 2048
    i = np.clip(q.astype(int), 0, 4094)
    return t[i] + (t[i + 1] - t[i]) * (q - i)


brush, fibre = drawn(.0007, 5, .02), drawn(.0013, 6, .035)
grunge, grease, mottle = gun.scan("grunge", .085, .2), gun.scan("grease", .075, 1.3), gun.scan("mottle", .09, .7)
hair, web, long = gun.scan("hairlines", .06, .08), gun.scan("scratch_web", .07, .35), gun.scan("scratch_long", .09, -.1)
nicks = np.maximum(gun.scan("chips_b", .046, .9, (.2, .1)), gun.scan("chips_a", .038, 2.1))
paint = is_("Stock", "Shield")
phos = is_("Receiver", "Stamp", "Stencil")
blued = is_("Barrel", "Tube")
bright = is_("Bar", "Bolt", "Steel", "Ring")
wood, grip = is_("Wood", "GripWood"), is_("GripWood")
rubber = is_("Butt")
steel = phos | blued | bright | is_("Screw")
left = ramp(gun.nor[:, 1], .5, .9)

# ---------------------------------------------------------------- what touches it
rub = sum(a * gun.zone(c, r) for a, c, r in [
    (.80, at(158, -9), box(26, 9, 30)), (.45, at(150, 20, 16), box(28, 30, 8)),                    # the car's lock closes round here
    (1.05, at(18, -8), box(56, 14, 15)), (.45, at(92, -14), box(60, 7, 14)), (.35, at(60, 40), box(110, 12, 30)),                      # the roof's hump; the carrying hand
    (.75, at(10, 74), box(46, 10, 14)), (.60, at(46, 60), box(26, 14, 14)),                        # the bow of the guard
    (.70, at(-52, -4), box(44, 8, 24)), (.65, at(-86, 8), box(16, 30, 24)),                        # the stock's block, on every door frame
    (.55, at(60, -19), box(170, 7, 30)), (.70, at(236, -30), box(44, 16, 32)),                     # the tubes; the ears and plate
    (.80, at(625, 0), box(26, 24, 24)), (.75, at(622, TUBE), box(24, 24, 24)),             # both muzzle ends, stood on concrete
    (.80, at(603, -26), box(20, 8, 10)), (.55, at(580, 24), box(22, 40, 24)),                      # the sight; the clamp
    (.50, at(452, -10), box(30, 12, 24)), (.55, at(479, 32), box(16, 24, 24))])                    # the shield's lip; the nut

# ---------------------------------------------------------------- the ground each material starts from
silver = np.array((.36, .352, .338), np.float32)
base = k({"Receiver": (.0400, .0425, .0420), "Stamp": (.0400, .0425, .0420), "Stencil": (.0400, .0425, .0420), "Barrel": (.0340, .0355, .0370),
          "Tube": (.0370, .0380, .0390), "Guard": (.0190, .0192, .0200), "Ring": (.215, .208, .195), "Bar": (.40, .395, .385), "Bolt": (.44, .435, .425),
          "Steel": (.27, .265, .255), "Shield": (.0135, .0136, .0140), "Stock": (.0125, .0126, .0132), "Screw": (.060, .058, .056),
          "Butt": (.0175, .0172, .0168), "Wood": (.1, .05, .02), "GripWood": (.1, .05, .02), "Red": (.23, .012, .008), "White": (.50, .48, .42),
          "Dark": (.003, .003, .003)})
rough = k({"Receiver": .54, "Stamp": .54, "Stencil": .54, "Barrel": .43, "Tube": .46, "Guard": .44, "Ring": .40, "Bar": .27, "Bolt": .22, "Steel": .34,
           "Shield": .44, "Stock": .31, "Screw": .38, "Butt": .74, "Wood": .4, "GripWood": .4, "Red": .5, "White": .55, "Dark": .9})
metal = k({"Receiver": .72, "Stamp": .72, "Stencil": .72, "Barrel": .85, "Tube": .82, "Guard": .25, "Ring": 1., "Bar": 1., "Bolt": 1., "Steel": 1.,
           "Screw": .9})
height = np.zeros(len(u), np.float32)

# ---------------------------------------------------------------- phosphate and blue
# Blasted and parkerized: a fine even tooth, cloudy where it drank oil, paler where it dried out.
tooth = gun.noise(.00055, 31, 2)
cloud = ramp(.55 * broad + .35 * mid + 2.4 * (mottle - .5) + .9 * (grease - .25), -1.1, 1.5)
base = mix(base, base * (1.55, 1.52, 1.50), .62 * cloud * phos + .35 * cloud * blued)
hands = np.clip(gun.zone(at(35, 22, 16), box(60, 26, 9)) + .8 * gun.zone(at(60, 40), box(100, 12, 30)), 0, 1) * phos     # oil from fingers
oiled = np.clip(hands * ramp(mid + .8 * broad + 2 * (grease - .25), -1.2, 1.2) + .35 * ramp(grease, .22, .5) * phos, 0, 1)
base, rough = mix(base, base * (.62, .62, .63), .75 * oiled), rough - .15 * oiled
rough = rough + phos * (.035 * tooth + .05 * cloud + .22 * (grunge - .29)) + blued * (.03 * brush + .05 * cloud + .24 * (grunge - .29))
base = base * (1 + phos * .055 * tooth + blued * (.06 * brush + .03 * fine))[:, None]
height += phos * 5.5e-6 * tooth + blued * 2e-6 * brush

# Worn through: soft and wide where something held it for years, never a line along every edge.
line = phos * np.exp(-((v - np.interp(u, (-29, -20, -10, 0, 10, 20, 32, 46), (10, 7, 4.1, 1.7, 0, -1.4, -2.6, -3))) / 1.5) ** 2) * (side > .3)     # roof meets side
worn = ramp(.60 * gun.edge * (.30 + 1.0 * rub + .28 * broad) + .30 * gun.rim * (.15 + rub) + .42 * rub * (.7 + .25 * mid) + .42 * line * (.5 + .5 * rub + .25 * mid)
            + .09 * mid + .07 * fine + .05 * brush + .5 * (grunge - .29) - .6 * gun.cavity, .27, .84) * (phos | blued)
base, rough, metal = mix(base, silver * .86, .80 * worn), rough - .13 * worn, mix(metal, 1., worn)
# The lock's jaws: a polished band round the receiver's front, scored round, not along.
jaw = phos * ramp(u, 147, 150) * ramp(u, 163, 160) * ramp(.8 * broad + .5 * mid + 1.6 * lines(u, .32, 7) * .35 + .3 * fine, -.5, 1.2)
base, rough, metal = mix(base, silver * .92, .55 * jaw), rough - .10 * jaw, mix(metal, 1., .7 * jaw)

# The forend's stroke: bright lines along the tube and the bars, black grease beside them.
angle = np.arctan2(w, v - TUBE) * 12.5
track = is_("Tube") * ramp(u, 163, 172) * ramp(u, 456, 440)
slide = track * ramp(lines(angle, .30, 11) + .7 * lines(angle, 2.6, 12) + .35 * broad, .35, 1.7)
base, rough = mix(base, silver * .82, .70 * slide), rough - .12 * slide
film = track * ramp(lines(angle, 3.2, 13) + .5 * mid + 2 * (grease - .25), .3, 1.6)
base, rough = mix(base, base * .5, .6 * film), rough - .10 * film
score = is_("Bar") * lines(v + 40 * (w > 0), .16, 14)
base, rough = base * (1 + .13 * score + is_("Bar") * .10 * brush)[:, None], rough + .035 * score + is_("Bar", "Bolt") * .20 * (grunge - .29)
smear = is_("Bar") * ramp(mid + .6 * broad + 2.5 * (grease - .25), .2, 1.6)
base, rough = mix(base, (.085, .078, .066), .55 * smear), rough + .08 * smear

# The barrel ring left in the white: grey, stained, never polished.
ring = is_("Ring")
stain = ring * ramp(mid + broad + 3 * (grunge - .29), -.4, 1.8)
base, rough = mix(base, (.115, .104, .088), .55 * stain), rough + .10 * stain

# ---------------------------------------------------------------- the guard: black over aluminium
al = is_("Guard")
base, rough = base * (1 + al * (.10 * cloud))[:, None], rough + al * (.03 * mid + .22 * (grunge - .29))
alu = al * ramp(.50 * gun.edge * (.3 + rub) + .75 * rub * (.62 + .22 * mid + .10 * fine) + .4 * gun.rim * rub + .55 * (grunge - .29) - .5 * gun.cavity, .46, .86)
base, rough, metal = mix(base, (.36, .358, .352), .72 * alu), mix(rough, .36, .7 * alu), mix(metal, 1., alu)

# ---------------------------------------------------------------- black enamel over steel: the folder and the shield
peel = gun.noise(.0016, 33, 2)          # brushed on in a workshop: orange peel, a run here and there
base = base * (1 + paint * (.10 * cloud + .05 * fine))[:, None]
rough = rough + paint * (.045 * mid + .05 * cloud + .30 * (grunge - .29) + .05 * peel)
height += paint * 6e-6 * peel
# The block is two pressed plates and a back strip, welded down both corners and dressed with a file.
block = is_("Stock") * (u < -21) * (v > -4) * (v < 47) * (side < .75) * (np.abs(w) < 15.6)
along = u * nor_up - v * (1 - np.abs(nor_up))
bead = block * ramp(np.abs(np.abs(w) - 12.6 - .35 * mid), 1.7, .5)
height += bead * (1.7e-4 + 6e-5 * np.sin(along * 3.4 + 5 * (np.abs(w) - 12.6) ** 2 * .3 + .8 * mid)) - 1.6e-4 * block * ramp(np.abs(np.abs(w) - 10.5 - .35 * mid), .5, .15)
filed = bead * ramp(mid + .6 * broad + .4 * fine, -.2, 1.2)
satin = paint * np.clip(rub, 0, 1) * ramp(mid + broad, -1.4, 1.2)                 # polished by hands before it wears through
rough = rough - .09 * satin
# The arms swing on the pivot: rings scored into the block, and into the arms' own faces.
r_ = np.hypot(u + 61, v - 8.4)
swing = is_("Stock") * (side > .7) * (np.abs(w) < 17) * ramp(r_, 9, 12) * ramp(r_, 34, 22) * ramp(lines(r_, .28, 17) + .5 * lines(r_, 1.9, 18) + .55 * mid + .45 * broad, .7, 2.1)
ear = is_("Stock") * (side > .7) * ramp(np.hypot(u - 228.6, v + 18.4), 3.4, 4.2) * ramp(np.hypot(u - 228.6, v + 18.4), 9, 6) \
    * ramp(lines(np.hypot(u - 228.6, v + 18.4), .25, 19), .5, 1.6)
# Chips: the scans decide the shape, corners and knocks decide where.
flaw = .52 * nicks + .80 * gun.edge * (.40 + .75 * rub + .30 * broad) + .30 * gun.rim * (.2 + .9 * rub) + .15 * rub * mid + .09 * mid + .13 * fine + .07 * tiny + .24 * filed - .75 * gun.cavity
tubes = is_("Stock") * (np.abs(w) > 13.2) * (np.abs(w) < 22.8) * ramp(u, 8, 26) * ramp(u, 197, 180) * (v < -9)
crown = tubes * ramp(nor_up, .72, .97)                         # the top of each tube, where it's carried folded
flaw = flaw + .46 * crown * (.6 + .5 * broad + .35 * mid)
chip = paint * ramp(flaw, .60, .74)
halo = paint * ramp(flaw, .48, .64) * (1 - chip)              # the primer and the first rust round each one
base, rough, metal = mix(base, (.050, .036, .027), .65 * halo), rough + .10 * halo, metal + .1 * halo
bare = np.where(ramp(mid + .6 * broad + .5 * fine, -.3, 1.4)[:, None] > .5, silver * .95, np.array((.175, .155, .135), np.float32))
base, rough, metal = np.where(chip[:, None] > 0, mix(base, bare.astype(np.float32), .92 * chip), base), mix(rough, .38, chip), mix(metal, .95, chip)
height -= 3.2e-5 * chip
lines_ = np.maximum(swing, ear)
base, rough, metal = mix(base, silver * .66, .62 * lines_), mix(rough, .36, .6 * lines_), mix(metal, .9, .8 * lines_)
# Heat and powder have dulled the shield's forward half.
burnt = is_("Shield") * ramp(u, 230, 470) * (.6 + .25 * mid)
base, rough = mix(base, (.026, .0235, .0205), .55 * burnt), rough + .10 * burnt
scuff = paint * ramp(web, .15, .38) * np.clip(.30 + .7 * rub + .25 * mid, 0, 1)
base, rough = mix(base, (.055, .054, .053), .40 * scuff), rough + .10 * scuff

# ---------------------------------------------------------------- scratches through everything metal
cut_ = np.maximum(ramp(hair, .16, .36), .85 * ramp(web, .17, .42)) * (phos | blued | bright) * np.clip(.14 + .55 * rub + .25 * gun.rim + .16 * mid + .12 * broad, 0, 1)
base, rough = mix(base, silver * .85, .38 * cut_), rough - .05 * cut_
gash = ramp(long, .30, .6) * (phos | blued | paint) * ramp(.7 * broad + .5 * mid + .8 * rub, .3, 1.5)
base, rough, metal, height = mix(base, silver * .9, .55 * gash), rough - .06 * gash, mix(metal, 1., .6 * gash), height - 2e-5 * gash
ding = ramp(nicks, .40, .78) * (phos | blued) * ramp(.45 * gun.rim + .5 * rub + .16 * mid, .38, .9)
base, height = mix(base, silver, .55 * ding), height - 3e-5 * ding

# ---------------------------------------------------------------- the number somebody took off, and the number they left on
rag = .22 * fine + .12 * tiny
d = np.maximum(np.abs(u - 14.5 - .25 * (v - 31)) / 13.5, np.abs(v - 31.2 + .4 * np.sin(u * .5)) / 4.0) + .16 * rag
ground = phos * left * ramp(d, 1.03, .90)
sweep = lines((u - 14.5) * .94 + (v - 31) * .34 + .02 * (u - 14.5) ** 2 * .2, .17, 41)            # a disc grinder, held on the slant
base = mix(base, silver * (.62 + .10 * np.clip(sweep, -1.5, 1.5) + .06 * mid)[:, None] * np.array((1., .965, .92), np.float32), .90 * ground)
rough, metal = mix(rough, .43 + .05 * np.clip(sweep, -1.5, 1.5), ground), mix(metal, 1., ground)
height -= ground * (7e-5 + 1.3e-5 * np.clip(sweep, -2, 2))
bloom = phos * left * ramp(np.abs(d - .97), .16, .02) * ramp(gun.noise(.002, 42, 2) + .5 * mid, -.1, 1.2) + .55 * ground * ramp(gun.noise(.0026, 43, 2) + .5 * mid, .8, 1.9)
base, rough, metal = mix(base, (.072, .036, .019), .60 * bloom), mix(rough, .78, .7 * bloom), metal * (1 - .7 * bloom)

sten = is_("Stencil")
keep = 1 - ramp(.9 * ramp(web, .12, .36) + .8 * ramp(hair, .14, .34) + .85 * nicks + .20 * mid + .16 * fine + .16 * broad + .10 * tiny + .9 * jaw + .25 * hands, .34, .72)
coat = sten * keep
white = np.array((.400, .385, .325), np.float32) * (1 - .30 * ramp(grunge + .1 * mid, .22, .55) + .04 * fine)[:, None]
base, rough, metal, height = mix(base, white.astype(np.float32), .94 * coat), mix(rough, .62, coat), metal * (1 - coat), height + 2.5e-5 * coat
stamp = is_("Stamp")
height -= 1.5e-4 * stamp
base, rough, metal = mix(base, (.0065, .0060, .0055), .96 * stamp), mix(rough, .8, stamp), metal * (1 - .7 * stamp)

# ---------------------------------------------------------------- rubber
top_ = rubber * (nor_up > .5)
s_ = (u - 150) * .9973 + 0.
stand = top_ * ramp(np.abs(((s_ - 58.1) / 5.75 + .5) % 1 - .5) * 5.75, 1.3, .5) * ramp(np.abs(w), 19.5, 16.5)            # the ribs' backs
base = base * (1 + rubber * (.18 * cloud + .08 * fine))[:, None]
chalk = rubber * ramp(.55 * stand + .28 * mid + .3 * broad + 1.4 * (grunge - .29) + .5 * gun.edge * rub, .35, 1.25)
base, rough = mix(base, (.047, .046, .045), .58 * chalk), rough + .05 * chalk - .10 * stand * ramp(mid, -1, 1)
grit = rubber * (1 - stand) * ramp(grunge + .10 * mid + .4 * gun.cavity, .24, .62)
base, rough = mix(base, (.036, .033, .029), .45 * grit), rough + .10 * grit
bite = rubber * ramp(nicks, .45, .8)
base, height = mix(base, (.006, .006, .006), .7 * bite), height - 8e-5 * bite

# ---------------------------------------------------------------- walnut
flat, up = gun.scan("wood_open_grain", .165, .02, (.15, .55)), gun.scan("wood_open_grain", .125, -1.30, (.3, .1))
plank = np.where(grip[:, None], up, flat)
lum = plank @ np.array((.35, .5, .15), np.float32)
rel = lum / max(float(np.median(lum[wood])) if wood.any() else 1., 1e-4)
pores = ramp(rel, .76, .40) * wood
plank = plank / np.maximum(np.median(plank[wood], axis=0) if wood.any() else 1., 1e-4)
figure = drawn(.010, 51, .11) + .5 * drawn(.0045, 52, .06)       # dark heartwood bands wandering along it
tone = np.where(grip[:, None], (.047, .0190, .0083), (.062, .0262, .0112)).astype(np.float32)
w_ = tone * np.clip(plank, .25, 2.2) ** 1.05
w_ = mix(w_, w_ * (.40, .36, .34), .70 * ramp(figure, -.1, 1.7))
groove = is_("Wood") * (u > 282) * (u < 421) * (v > 20.5) * (v < 51.5) * (side > .15) * ramp(np.abs(((u - 283.5) / 5.02 + .5) % 1 - .5) * 5.02, 1.12, .72)
crest = is_("Wood") * (u > 281) * (u < 421) * (v > 22) * (v < 50) * (1 - groove)
palm = np.clip(gun.zone(at(330, 34), box(90, 34, 40)) + grip * 1., 0, 1)
oil = ramp(.5 * broad + .22 * mid + .9 * (grease - .25) + .9 * gun.cavity + .55 * palm + .25 * fibre, -.5, 1.5)
w_ = mix(w_, w_ * (.42, .38, .37), .72 * oil)
w_ = mix(w_, (.0095, .0062, .0044), .72 * pores)
w_ = w_ * (1 + .10 * fibre + .05 * fine)[:, None]
# Varnish: still glossy in the scoop and at the ends, rubbed off the belly.
varnish = ramp(.9 * gun.zone(at(355, 14), box(110, 9, 40)) + .5 * gun.zone(at(262, 30), box(14, 40, 40)) - .5 * palm + .25 * mid + .35 * broad, -.1, .9) * (1 - grip)
w_rough = .47 - .17 * varnish - .10 * palm * ramp(mid + broad, -1., 1.) + .14 * pores + .04 * mid + .035 * fibre + .36 * (grunge - .29)
w_height = -5e-5 * pores * (1 - .5 * varnish) + 8e-6 * fibre + 3e-6 * tiny
pale = np.clip(ramp(.62 * gun.edge + .5 * gun.rim * rub + .20 * mid + .14 * fine + .18 * broad - .8 * gun.cavity, .48, .95) + .30 * crest * ramp(mid + .7 * broad + .4 * fine, .2, 1.6), 0, 1)
w_ = mix(w_, w_ * (1.9, 1.95, 2.0), .50 * pale)
w_, w_rough = mix(w_, (.0070, .0052, .0040), .86 * groove * (.85 + .1 * mid)), w_rough + .22 * groove      # a duty career of dirt
# Knocks: dark dents, and a few that took a splinter with them.
rng = np.random.default_rng(870)
marks = [(312, 45, 1, 6, 1.5, 1.0, 2), (300, 9, 1, 13, .9, .05, 2), (268, 38, 1, 9, 2.2, .3, 1), (425, 30, 1, 12, 2, -.2, 1),
         (436, 12, 1, 6, 1.4, .3, 2), (262, 12, 1, 6, 2, 1.3, 1), (-60, 120, 1, 12, 2, .5, 1), (-48, 132, 1, 6, 1.5, .2, 2), (-70, 104, -1, 11, 2, .6, 1)]
for _ in range(74):
    if rng.random() < .72:
        a, c = rng.uniform(260, 446), rng.uniform(5, 53)
    else:
        c = rng.uniform(82, 140)
        a = np.interp(c, (82, 140), (-46, -62)) + rng.uniform(-20, 20)
    marks.append((a, c, rng.choice((-1, 1)), rng.uniform(1.5, 7), rng.uniform(.4, 1.4), rng.normal(0, .5), 2 if rng.random() < .10 else 1))
rag = .30 * fine + .18 * gun.noise(.0015, 12, 2)
for a, c, s, long_, wide_, turn, sort in marks:
    near = np.nonzero(wood & (np.abs(u - a) < long_ * 2) & (np.abs(v - c) < long_ * 2) & (gun.nor[:, 1] * s > .2))[0]
    if not len(near):
        continue
    du, dv = u[near] - a, v[near] - c
    p_, q_ = du * np.cos(turn) + dv * np.sin(turn), dv * np.cos(turn) - du * np.sin(turn)
    m = ramp(np.sqrt((p_ / long_) ** 2 + (q_ / wide_) ** 2) + rag[near], 1.05, .45)
    w_height[near] -= m * (8e-5 if sort == 1 else 2.0e-4)
    colour = (.013, .0080, .0054) if sort == 1 else (.105, .060, .030)
    w_[near] = w_[near] + (np.asarray(colour, np.float32) - w_[near]) * ((.60 if sort == 1 else .80) * m)[:, None]
    w_rough[near] += .14 * m
nick = ramp(nicks, .42, .75) * ramp(.5 * gun.rim + .2 * mid + .25 * broad, .1, .9)
w_, w_height = mix(w_, (.012, .0075, .005), .55 * nick), w_height - 5e-5 * nick
base = np.where(wood[:, None], w_, base)
rough, height = np.where(wood, w_rough, rough), np.where(wood, w_height, height)

# ---------------------------------------------------------------- soot, grime, rust, dust
soot = .85 * ramp(u, 612, 638) * (np.hypot(w, v) < 14) + .45 * gun.zone(at(112, 4, -16), box(46, 20, 9)) + .8 * is_("Receiver") * (w > -13) * (w < 11) * gun.zone(at(112, 4), box(39, 13, 16))
soot = np.clip(soot * (.55 + .15 * mid + 1.2 * (grunge - .25)), 0, .85) * (steel | paint)
base, rough, metal = mix(base, (.010, .0095, .0090), soot), mix(rough, .74, soot), metal * (1 - .6 * soot)
grime = ramp(gun.cavity + .10 * mid + .22 * (grunge - .29), .34, .80) * np.where(rubber | is_("Dark", "Red", "White"), .3, 1.)
base, rough, metal = mix(base, (.0118, .0096, .0072), .80 * grime), mix(rough, .60, .7 * grime), metal * (1 - .5 * grime)
rust = (phos | blued | paint | is_("Screw")) * ramp(gun.cavity * .75 + .42 * nicks + .16 * mid + .15 * broad + .5 * (grunge - .29) - .35 * rub, .64, 1.05)
base, rough, metal = mix(base, (.066, .033, .0175), .62 * rust), mix(rough, .82, .8 * rust), metal * (1 - .8 * rust)
dust = ramp(gun.cavity, .10, .34) * (1 - ramp(gun.cavity, .5, .8)) * ramp(grunge + .1 * mid, .26, .6) * ramp(nor_up, -.2, .8)
base, rough = mix(base, (.105, .090, .068), .16 * dust), mix(rough, .88, .5 * dust)

gun.save(opt("--out", ""), NAME, base, rough, metal, height, None, size=SIZE // (2 if FAST else 1))
print("%s: silver on %.1f%% of the phosphate and blue, %.1f%% of the enamel chipped, %.0f%% of the stencil left, rust on %.1f%%" % (
    NAME, 100 * (worn > .5)[phos | blued].mean(), 100 * (chip > .5)[paint].mean(), 100 * (keep[sten].mean() if sten.any() else 0), 100 * (rust > .3)[steel | paint].mean()))
