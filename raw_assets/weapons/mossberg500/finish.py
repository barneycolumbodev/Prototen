"""The Mossberg 500's surface, worked out on its baked maps (raw_assets/_lib/fieldwear.py), for the player's and the enemy's.

  python3 raw_assets/weapons/mossberg500/finish.py --maps <dir>/fp --out assets/weapons/snatched/textures --name pump_fp [--fast]
  python3 raw_assets/weapons/mossberg500/finish.py --maps <dir>/tp --out assets/weapons/enemy/textures --name pump --size 1024

Whose is it?   A shopkeeper's, eight years on two nails under the counter. A nephew bolted the ghost ring and the forend
               on. The man who came for the protection money left with it.
How is it kept? Wiped, never stripped. Black and dry on top, slick where hands go.
Of what?       A cast aluminium receiver, black anodised: it can't rust, it goes silver, first on the round of its
               shoulders. A blued steel barrel and tube, the tube polished in streaks by the forend. Glass-filled nylon on the
               grip and forend, which only ever goes shiny, or grey where it's scraped. Bright steel bars. One brass bead.
CONDITION      0.35: used and handled, nothing broken. Black, with four bright things on it: the bars, the bead, the dot, the wear.
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../_lib"))
from fieldwear import Surface, mix, ramp

opt = lambda name, default: sys.argv[sys.argv.index(name) + 1] if name in sys.argv else default
NAME, SIZE, FAST = opt("--name", "pump_fp"), int(opt("--size", 2048)), "--fast" in sys.argv
TUBE, DROP = 28.5, 6.           # the magazine's axis below the bore; how much lower than the frame's origin the gun hangs
P = .001                        # build.py measures in millimetres: u along the bore, v down from it
at = lambda u, v, y=0.: (u * P, y * P, -(v + DROP) * P)
box = lambda u, v, y: (u * P, y * P, v * P)

gun = Surface(opt("--maps", ""), 2 if FAST else 1)
x, y, z = gun.pos.T
u, v, w = x / P, -z / P - DROP, y / P
side, nor_up = np.abs(gun.nor[:, 1]), gun.nor[:, 2]
k = lambda table, default=0.: gun.per_kind(table, default)
is_ = gun.is_
broad, mid, fine, tiny = gun.noise(.06, 1), gun.noise(.014, 2), gun.noise(.003, 3, 2), gun.noise(.0008, 4, 2)


def drawn(size, seed, along=.03, axis=0):
    """Noise pulled out along the part: brushing."""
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


brush = drawn(.0007, 5, .02)
grunge, grease, mottle = gun.scan("grunge", .085, .2), gun.scan("grease", .075, 1.3), gun.scan("mottle", .09, .7)
hair, web, long = gun.scan("hairlines", .06, .08), gun.scan("scratch_web", .07, .35), gun.scan("scratch_long", .09, -.1)
nicks = np.maximum(gun.scan("chips_b", .046, .9, (.2, .1)), gun.scan("chips_a", .038, 2.1))
anod = is_("Receiver", "Stamp") * (u < 150) * (u > -60) * (np.hypot(w, v) > 12.2)
blued = is_("Barrel", "Tube") | (is_("Stamp") & (u > 150))
black = is_("Sight")
bright = is_("Bar", "Bolt")
small = is_("Steel")
nylon = is_("Grip", "Fore")
plastic = nylon | is_("Guard", "Safety")
steel = blued | black | bright | small
anod = anod.astype(np.float32)

# ---------------------------------------------------------------- what touches it
rub = sum(a * gun.zone(c, r) for a, c, r in [
    (.62, at(30, -14), box(70, 7, 15)), (.45, at(100, -14), box(50, 7, 15)),                       # the roof's round shoulders
    (.85, at(145, 12), box(9, 34, 26)),                                                         # the front edge, under the forend's slam
    (.85, at(60, 40), box(70, 10, 24)), (.70, at(-42, 34), box(14, 16, 24)),                        # the belly, on the nails; the back corner
    (.55, at(92, -1, -17), box(46, 18, 8)),                                                    # round the port
    (.80, at(590, 0), box(20, 24, 24)), (.55, at(545, 0), box(60, 24, 24)), (.70, at(520, TUBE), box(24, 24, 24)),    # the muzzle, the nut
    (.75, at(4, -34), box(24, 10, 24)), (.70, at(576, -21), box(22, 8, 12)),                       # the wings; the ramp
    (.75, at(8, 66), box(40, 12, 14)), (.8, at(-20, -9), box(20, 14, 14))])                        # the bow of the guard; the safety's ribs
palm = np.clip(gun.zone(at(-62, 85), box(60, 62, 40)) + gun.zone(at(330, 34), box(100, 36, 40)), 0, 1)

# ---------------------------------------------------------------- the ground each material starts from
alu, silver = np.array((.46, .452, .440), np.float32), np.array((.36, .352, .338), np.float32)
base = k({"Receiver": (.0180, .0190, .0214), "Stamp": (.0180, .0190, .0214), "Barrel": (.0330, .0352, .0405), "Tube": (.0350, .0370, .0420),
          "Guard": (.0132, .0135, .0145), "Bar": (.42, .413, .40), "Bolt": (.33, .325, .315), "Steel": (.085, .085, .086), "Safety": (.0145, .0148, .0158),
          "Sight": (.0190, .0196, .0212), "Grip": (.0132, .0135, .0145), "Fore": (.0140, .0143, .0152), "Brass": (.74, .50, .190),
          "Red": (.42, .010, .006), "Dark": (.003, .003, .003)})
rough = k({"Receiver": .385, "Stamp": .385, "Barrel": .345, "Tube": .37, "Guard": .50, "Bar": .27, "Bolt": .24, "Steel": .36, "Safety": .50, "Sight": .50,
           "Grip": .60, "Fore": .58, "Brass": .24, "Red": .42, "Dark": .9})
metal = k({"Receiver": .55, "Stamp": .55, "Barrel": .95, "Tube": .92, "Bar": 1., "Bolt": 1., "Steel": 1., "Sight": .75, "Brass": 1.})
height = np.zeros(len(u), np.float32)

# ---------------------------------------------------------------- the receiver: a casting, blasted, anodised black
tooth = gun.noise(.0006, 31, 2)
cloud = ramp(.55 * broad + .35 * mid + 2.4 * (mottle - .5) + .9 * (grease - .25), -1.1, 1.5)
base = mix(base, base * (1.45, 1.44, 1.42), .5 * cloud * anod)
rough = rough + anod * (.030 * tooth + .07 * (cloud - .5) + .26 * (grunge - .29))
height += anod * 5e-6 * tooth
# Slick where it's carried: a hand closes round the balance, a thumb lives on the roof behind the sight.
hands = np.clip(gun.zone(at(80, 16), box(80, 34, 30)) + .9 * gun.zone(at(-30, 0), box(28, 16, 26)), 0, 1)
oiled = anod * np.clip(hands * ramp(mid + .8 * broad + 2 * (grease - .25), -1.2, 1.2) + .3 * ramp(grease, .22, .5), 0, 1)
base, rough = mix(base, base * (.70, .70, .72), .6 * oiled), rough - .13 * oiled
# Anodising doesn't chip: it thins. Grey first, then the aluminium, soft-edged and wide on the round of the shoulders.
shoulder = anod * ramp(nor_up, .16, .42) * ramp(nor_up, .93, .70)
corner = .62 * gun.edge * (.25 + 1.0 * rub + .22 * broad) + .30 * gun.rim * (.1 + rub)
thin = ramp(corner + .36 * rub * (.7 + .25 * mid) + .46 * shoulder * rub * (1 + .5 * mid) + .10 * mid + .08 * fine + .5 * (grunge - .29) - .6 * gun.cavity, .30, .92) * anod
base, metal, rough = mix(base, (.115, .114, .114), .75 * thin), mix(metal, .9, thin), rough - .05 * thin
bare = ramp(corner + .31 * rub * (.6 + .3 * mid) + .34 * shoulder * rub + .12 * mid + .13 * fine + .06 * tiny + .45 * (grunge - .29) - .7 * gun.cavity, .54, .88) * anod
base, rough, metal = mix(base, alu * (1 + .05 * fine)[:, None], .88 * bare), mix(rough, .36, .8 * bare), mix(metal, 1., bare)

# ---------------------------------------------------------------- blued steel
base = mix(base, base * (1.5, 1.45, 1.36), .45 * cloud * blued)
rough = rough + blued * (.030 * brush + .06 * (cloud - .5) + .24 * (grunge - .29))
base = base * (1 + blued * (.07 * brush + .03 * fine) + small * .06 * fine)[:, None]
height += blued * 2e-6 * brush
worn = ramp(.60 * gun.edge * (.28 + 1.0 * rub + .28 * broad) + .30 * gun.rim * (.15 + rub) + .40 * rub * (.7 + .25 * mid) + .09 * mid + .07 * fine + .06 * brush
            + .5 * (grunge - .29) - .6 * gun.cavity, .33, .90) * (blued | black | small)
base, rough, metal = mix(base, silver * .86, .72 * worn), rough - .10 * worn, mix(metal, 1., worn)
# The forend's stroke: bright lines along the tube, black grease beside them. The barrel gets a pair from the forend's lips.
angle = np.arctan2(w, v - TUBE) * 11.25
track = is_("Tube") * ramp(u, 150, 158) * ramp(u, 446, 432)
slide = track * ramp(lines(angle, .30, 11) + .7 * lines(angle, 2.6, 12) + .35 * broad, .25, 1.6)
base, rough = mix(base, silver * .84, .74 * slide), rough - .11 * slide
film = track * ramp(lines(angle, 3.2, 13) + .5 * mid + 2 * (grease - .25), .3, 1.6)
base, rough = mix(base, base * .5, .6 * film), rough - .10 * film
lip = is_("Barrel") * ramp(u, 163, 172) * ramp(u, 432, 420) * ramp(np.abs(v - .5 - .25 * mid), 2.6, .8) * ramp(lines(v, .22, 15) + .5 * broad, -.6, 1.2)
base, rough = mix(base, silver * .72, .50 * lip), rough - .06 * lip
score = is_("Bar") * lines(v + 40 * (w > 0), .16, 14)
base, rough = base * (1 + .13 * score + is_("Bar") * .10 * brush + is_("Bolt") * .06 * brush)[:, None], rough + .035 * score + bright * .20 * (grunge - .29)
smear = is_("Bar") * ramp(mid + .6 * broad + 2.5 * (grease - .25), .2, 1.6)
base, rough = mix(base, (.085, .078, .066), .50 * smear), rough + .08 * smear
turned = small * np.clip(lines(np.hypot(w, v - TUBE) + u * .7, .21, 16), -1.5, 1.5)
rough = rough + .03 * turned

# ---------------------------------------------------------------- sights: blackened steel; the bead is lathe-turned brass
base = base * (1 + black * (.10 * cloud + .05 * tooth))[:, None]
rough = rough + black * (.03 * tooth + .22 * (grunge - .29))
bead = is_("Brass")
ball = bead * ramp(v, -21.5, -23.2)
stem = bead * (1 - ball)
base, rough = mix(base, (.200, .118, .048), .72 * stem * (.75 + .2 * mid)), rough + .16 * stem + .02 * bead * fine
dot = is_("Red")
base, rough = mix(base, (.16, .006, .004), dot * ramp(gun.cavity + .1 * mid, .25, .7)), rough + dot * .06 * mid

# ---------------------------------------------------------------- nylon and plastic: spark-eroded grain, no paint to lose
grain = gun.noise(.00085, 33, 2)
height += nylon * 1.5e-5 * np.clip(grain, -1.4, 1.4) + is_("Guard", "Safety") * 5e-6 * grain
base = base * (1 + plastic * (.10 * (cloud - .5) + .05 * grain))[:, None]
rough = rough + plastic * (.05 * (cloud - .5) + .30 * (grunge - .29)) + nylon * .035 * grain
seam = nylon * ramp(np.abs(w - .04 * mid), .34, .12) * ((side < .5) | is_("Grip")) * (1 - ramp(np.abs(nor_up), .985, 1.))       # where the mould's halves met
height += 4.5e-5 * seam
sheen = plastic * np.clip(np.maximum(palm * nylon, .8 * rub) * ramp(.8 * mid + broad + 1.6 * (grease - .25), -1.5, 1.1), 0, 1)
rough, base = rough - .20 * sheen * (1 - .3 * ramp(grain, .1, 1.)), mix(base, base * (.80, .80, .81), .5 * sheen)
crest = nylon * ramp(gun.edge + .10 * fine, .16, .62) * (1 - .5 * gun.cavity)                 # points of the diamonds, edges of the bands: rubbed smooth and paler
rough, base = rough - .07 * crest, mix(base, (.034, .0345, .0355), .55 * crest * ramp(mid + broad + 1.2 * palm, -.8, 1.4))
scrape = plastic * np.clip(ramp(web, .17, .42) * (.20 + .55 * rub + .20 * broad) + ramp(hair, .18, .40) * (.10 + .25 * rub + .10 * mid), 0, 1)
base, rough = mix(base, (.066, .067, .068), .50 * scrape), rough + .12 * scrape
bite = plastic * ramp(nicks, .46, .80) * ramp(.5 * gun.rim + .4 * rub + .2 * mid + .12 * broad, .30, .85)
base, rough, height = mix(base, (.052, .051, .050), .6 * bite), rough + .10 * bite, height - 6e-5 * bite

# ---------------------------------------------------------------- scratches through the metal's skins
sweeps = gun.scan("hairlines", .19, 1.15, (.35, .6))              # laid large on the flat sides, or its tangles show
cut_ = np.where(anod > 0, .7 * ramp(sweeps, .20, .50), np.maximum(ramp(hair, .17, .38), .8 * ramp(web, .19, .44))) * (anod + blued + bright) * np.clip(.10 + .50 * rub + .22 * gun.rim + .14 * mid + .10 * broad, 0, 1)
base, rough = mix(base, np.where(anod[:, None] > 0, alu * .7, silver * .85).astype(np.float32), .34 * cut_), rough - .04 * cut_
gash = ramp(long, .32, .62) * blued * ramp(.7 * broad + .5 * mid + .8 * rub, .5, 1.6)
base, metal, height = mix(base, silver * .9, .50 * gash), mix(metal, 1., .6 * gash), height - 2e-5 * gash
# The flat sides show every mark, so theirs are drawn one by one: long and light along the gun, a few short and deep.
rng = np.random.default_rng(500)
for n_ in range(64):
    s_ = rng.choice((-1, 1))
    a, c, deep = rng.uniform(-44, 146), rng.choice((rng.uniform(-6, 38), rng.uniform(22, 38))), rng.random() < .16
    long_, turn, bend = rng.uniform(3, 9) if deep else rng.uniform(8, 38), rng.normal(0, .5 if deep else .22), rng.normal(0, .004)
    near = np.nonzero((anod > 0) & (np.abs(u - a) < long_) & (np.abs(v - c) < long_) & (gun.nor[:, 1] * s_ > .35))[0]
    du, dv = u[near] - a, v[near] - c
    p_, q_ = du * np.cos(turn) + dv * np.sin(turn), dv * np.cos(turn) - du * np.sin(turn)
    m = ramp(np.abs(q_ - bend * p_ ** 2) + .05 * fine[near], .24 if deep else .17, .05) * ramp(np.abs(p_), long_ / 2, long_ / 5) * (.55 + .25 * mid[near])
    m = np.clip(m, 0, 1) * (.75 if deep else rng.uniform(.12, .38))
    base[near] = base[near] + (alu * .8 - base[near]) * m[:, None]
    metal[near], height[near] = np.maximum(metal[near], m), height[near] - (2.5e-5 if deep else 6e-6) * m
ding = ramp(nicks, .42, .80) * (anod + blued) * ramp(.45 * gun.rim + .5 * rub + .16 * mid, .46, .95)
base, height = mix(base, np.where(anod[:, None] > 0, alu, silver).astype(np.float32), .55 * ding), height - 3e-5 * ding
# The rolled marks: cut through the black, grey in the bottom.
stamp = is_("Stamp")
height -= 1.1e-4 * stamp
base, rough, metal = mix(base, (.165, .162, .155), .80 * stamp * (.85 + .1 * mid)), mix(rough, .58, stamp), mix(metal, .7, stamp)

# ---------------------------------------------------------------- powder, grime, rust, dust
soot = .85 * ramp(u, 578, 598) * (np.hypot(w, v) < 14) + .40 * gun.zone(at(96, 0, -16), box(46, 20, 9)) + .8 * is_("Receiver") * (w > -13) * (w < 11) * gun.zone(at(96, 2), box(40, 13, 16))
soot = np.clip(soot * (.55 + .15 * mid + 1.2 * (grunge - .25)), 0, .85) * np.clip(steel + anod, 0, 1)
base, rough, metal = mix(base, (.010, .0095, .0090), soot), mix(rough, .74, soot), metal * (1 - .6 * soot)
grime = ramp(gun.cavity + .10 * mid + .22 * (grunge - .29), .40, .86) * np.where(is_("Dark", "Red", "Brass"), .3, 1.)
base, rough, metal = mix(base, (.0092, .0087, .0078), .72 * grime), mix(rough, .66, .7 * grime), metal * (1 - .5 * grime)
rust = (blued | black | small) * ramp(gun.cavity * .75 + .40 * nicks + .16 * mid + .15 * broad + .5 * (grunge - .29) - .35 * rub, .74, 1.12)
base, rough, metal = mix(base, (.060, .032, .018), .50 * rust), mix(rough, .80, .8 * rust), metal * (1 - .8 * rust)
dust = ramp(gun.cavity, .10, .34) * (1 - ramp(gun.cavity, .5, .8)) * ramp(grunge + .1 * mid, .26, .6) * ramp(nor_up, -.2, .8) * (1 - sheen)
base, rough = mix(base, (.088, .085, .078), .14 * dust), mix(rough, .86, .5 * dust)

gun.save(opt("--out", ""), NAME, base, rough, metal, height, None, size=SIZE // (2 if FAST else 1))
print("%s: aluminium on %.1f%% of the receiver (thin on %.1f%%), silver on %.1f%% of the blue, rust on %.1f%%" % (
    NAME, 100 * (bare > .5)[anod > 0].mean(), 100 * (thin > .5)[anod > 0].mean(), 100 * (worn > .5)[blued].mean(), 100 * (rust > .3)[steel].mean()))
