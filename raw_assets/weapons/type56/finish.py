"""The Type 56's surface, worked out on its baked maps (raw_assets/_lib/fieldwear.py), for the player's and the enemy's.

  python3 raw_assets/weapons/type56/finish.py --maps <dir>/fp --out assets/weapons/snatched/textures --name type56_fp [--fast]
  python3 raw_assets/weapons/type56/finish.py --maps <dir>/tp --out assets/weapons/enemy/textures --name type56 --size 1024

Whose is it?   Older than whoever carries it: a jungle war, then forty years of back rooms, then the triad.
How is it kept? Oiled and wiped by people who knew it had to work. Clean where a rag reaches, brown where it doesn't.
Of what?       Milled steel whose blue is mostly gone: brushed grey, silver on the corners, blue-black only where nothing
               ever rubbed. Open-grained wood under dark oil, dented, chipped pale here and there; the grip redder.
               A black-enamelled magazine with rust freckles; a bare, drawn bolt carrier and a bright spike.
CONDITION      0.6: the steel is worn by handling, not by neglect.
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../_lib"))
from fieldwear import Surface, mix, ramp

opt = lambda name, default: sys.argv[sys.argv.index(name) + 1] if name in sys.argv else default
NAME, SIZE, FAST = opt("--name", "type56_fp"), int(opt("--size", 2048)), "--fast" in sys.argv
P = 1 / 2105.                   # metres a pixel of the photo
U, V = lambda u: (u - 612) * P, lambda v: (220 - v) * P
at = lambda u, v, y=0.: (U(u), y * .001, V(v))
box = lambda u, v, y: (u * P, y * .001, v * P)

gun = Surface(opt("--maps", ""), 2 if FAST else 1)
x, y, z = gun.pos.T
u, v = x / P + 612, 220 - z / P
side = np.abs(gun.nor[:, 1])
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


ends = ramp(np.abs(gun.nor[:, 0]), .3, .7)               # faces that look along the gun are brushed up and down
brush = mix(drawn(.0007, 5, .02), drawn(.0007, 5, .02, 2), ends)
fibre = drawn(.0014, 6, .035)
grunge, grease, mottle = gun.scan("grunge", .085, .2), gun.scan("grease", .075, 1.3), gun.scan("mottle", .09, .7)
hair, web, long = gun.scan("hairlines", .06, .08), gun.scan("scratch_web", .07, .35), gun.scan("scratch_long", .09, -.1)
nicks = np.maximum(gun.scan("chips_b", .046, .9, (.2, .1)), gun.scan("chips_a", .038, 2.1))
blue = is_("Receiver", "Lid", "Steel", "Stamp")
steel = blue | is_("Pin", "Carrier", "Spike")
mag, wood, grip = is_("Magazine"), is_("Wood", "GripWood"), is_("GripWood")
nor_up = gun.nor[:, 2]

# ---------------------------------------------------------------- what touches it
rub = sum(w * gun.zone(c, r) for w, c, r in [
    (.60, at(1000, 180), box(150, 60, 40)), (.35, at(900, 200), box(120, 40, 40)),                 # the carrying hand, under the receiver
    (.55, at(1130, 90), box(80, 60, 40)), (.55, at(1048, 55), box(30, 20, 20)),                    # sight block and slide
    (.70, at(815, 105, 14), box(260, 10, 9)), (.55, at(815, 72), box(260, 14, 24)),                # the lid's shoulders and crown
    (.60, at(565, 100), box(50, 60, 40)), (.65, at(745, 290), box(80, 20, 20)),                    # its back; the trigger guard
    (.60, at(822, 270), box(40, 60, 20)), (.55, at(735, 165, -18), box(130, 60, 8)),               # the catch; the selector
    (.80, at(1829, 60), box(60, 40, 30)), (.60, at(1860, 155), box(40, 40, 30)),                   # the front sight, the muzzle
    (.45, at(1690, 210), box(90, 30, 20)), (.50, at(55, 280), box(40, 160, 40)),                   # bayonet's socket; the butt plate
    (.55, at(1205, 575), box(70, 90, 30)), (.35, at(1050, 420), box(180, 60, 30))])                # the magazine's foot and spine
# Where the blue is still there: corners a hand doesn't get into, the flats between the lid's steps.
kept = sum(w * gun.zone(c, r) for w, c, r in [
    (.9, at(660, 190), box(110, 60, 30)), (1.1, at(690, 126), box(260, 15, 24)), (1.0, at(800, 88), box(330, 8, 24)),
    (.8, at(840, 222), box(260, 14, 24)), (.7, at(1470, 160), box(120, 40, 30)), (.6, at(1010, 90), box(60, 9, 24)),
    (.7, at(600, 230), box(70, 18, 24))])

# ---------------------------------------------------------------- steel
grey, dark = np.array((.158, .156, .154), np.float32), np.array((.034, .0315, .030), np.float32)
base = k({"Receiver": grey, "Lid": grey, "Stamp": grey, "Steel": grey * .86, "Pin": grey * 2., "Carrier": (.30, .293, .28),
          "Spike": (.44, .44, .435), "Magazine": (.0110, .0112, .0120), "Wood": (.1, .05, .02), "GripWood": (.1, .05, .02), "Dark": (.004, .004, .004)})
rough = k({"Receiver": .40, "Lid": .32, "Stamp": .40, "Steel": .42, "Pin": .47, "Carrier": .27, "Spike": .20, "Magazine": .39, "Wood": .5,
           "GripWood": .44, "Dark": .9})
metal = k({"Receiver": 1., "Lid": 1., "Stamp": 1., "Steel": 1., "Pin": 1., "Carrier": 1., "Spike": 1., "Magazine": 0.})
left = np.clip(.42 + .12 * ends * is_("Lid") + .50 * kept - .50 * rub + .16 * broad + (.055 * mid + .24 * (mottle - .5)) * (1 - .75 * ends) + .07 * brush + .03 * fine - .35 * gun.rim - .30 * gun.edge
               + .45 * gun.cavity, 0, 1)
left = ramp(left, .30, .95) * blue * np.where(is_("Steel"), 1., .92)
base = mix(base, dark, .88 * left)
rough = rough - .05 * left
# Handled steel has a brown cast in patches, and it's drawn along the gun.
patina = ramp(.7 * broad + .15 * mid + 1.2 * (grunge - .29) + .06 * fine, .05, 1.3) * blue * (1 - .8 * ends)
base = mix(base, base * (.86, .77, .68), .80 * patina)
base = base * (1 + steel * (.085 * brush + .02 * mid + .03 * fine))[:, None]
rough = rough + steel * (.045 * brush + .02 * mid + .08 * patina + .26 * (grunge - .29))
height = steel * (2.2e-6 * brush + 2e-6 * tiny) + mag * 2.5e-6 * tiny

# Corners rubbed silver: soft on the receiver's long edges, plain on the lid's steps.
silver = np.array((.40, .392, .378), np.float32)
roll = is_("Lid") * np.clip(np.exp(-((v - 107) / 3.2) ** 2) + .8 * np.exp(-((v - 78) / 3.) ** 2) + .55 * np.exp(-((v - 93.5) / 1.6) ** 2), 0, 1) * ramp(u, 560, 600)
# The pocket over the magazine: a hand polishes its lower edge, the upper one keeps its blue and its dirt.
pocket = is_("Receiver") * (np.abs(y) > .0118) * (np.abs(y) < .01575) * ramp(u, 890, 898) * ramp(u, 1076, 1070) * ramp(v, 156, 160) * ramp(v, 209, 205)
lower, upper = pocket * ramp(v + .025 * (u - 985), 193, 200), pocket * ramp(v + .025 * (u - 985), 173, 164)
worn = ramp(.62 * gun.edge * (.45 + .9 * rub + .22 * broad) + .34 * gun.rim * (.3 + rub) + .22 * rub + .62 * roll * (.8 + .08 * mid + .12 * broad) + .75 * lower - .4 * upper + .06 * mid + .05 * fine
            - .55 * gun.cavity, .22, .74) * blue
base, rough = mix(base, silver, .78 * worn), rough - .09 * worn - .07 * roll
score = np.maximum(ramp(hair, .13, .34), .8 * ramp(web, .15, .4)) * steel * np.clip(.16 + .5 * rub + .3 * gun.rim + .14 * mid, 0, 1)
base, rough = mix(base, silver * .9, .30 * score), rough - .05 * score
dings = ramp(nicks, .35, .75) * steel * ramp(.5 * gun.rim + .4 * rub + .16 * mid, .32, .85)
base, height = mix(base, silver, .5 * dings), height - 3e-5 * dings

# ---------------------------------------------------------------- the magazine: enamel over pressed steel
base = base * (1 + mag * (.04 * mid + .10 * broad))[:, None]
rough = rough + mag * (.02 * mid + .20 * (grunge - .29) + .04 * broad)
lift = np.abs(y) * 1000 - 12.6                # how far the press pushed it out: the crown and the shoulders of each rib rub
ribs = mag * (side > .3) * np.maximum(ramp(lift, .74, .97), .45 * np.exp(-((lift - .55) / .13) ** 2)) * ramp(mid + .8 * broad + .3 * fine, -1.6, .8)
crest = mag * ramp(gun.rim + .5 * gun.edge + .10 * mid + .08 * fine + .25 * rub - .8 * gun.cavity, .50, 1.0)
crest = np.maximum(crest, ribs)
base, rough, metal = mix(base, (.13, .128, .124), .50 * crest), mix(rough, .34, .5 * crest), mix(metal, .9, .6 * crest)
specks = gun.noise(.0011, 21, 1) + .45 * mid + .35 * broad
freck = mag * ramp(specks, 3.0, 3.7) * .8
bloom = mag * np.clip(gun.zone(at(903, 300, 12), box(15, 20, 6)) + gun.zone(at(974, 428, 12), box(16, 20, 6)) + gun.zone(at(986, 290, 12), box(12, 16, 6))
                      + gun.zone(at(1060, 455, -12), box(20, 22, 6)), 0, 1) * ramp(gun.noise(.0018, 9, 2) + .4 * fine, .3, 1.3)
freck = np.maximum(freck, bloom)
base, rough, metal = mix(base, (.115, .062, .036), .75 * freck), mix(rough, .82, freck), metal * (1 - freck)
scuff = mag * ramp(web, .15, .36) * ramp(rub + .3 * mid, .1, .9)
base, rough = mix(base, (.045, .045, .047), .5 * scuff), rough + .10 * scuff

# ---------------------------------------------------------------- wood
flat, up = gun.scan("wood_open_grain", .150), gun.scan("wood_open_grain", .115, -1.386, (.3, .1))
plank = np.where(grip[:, None], up, flat)
lum = plank @ np.array((.35, .5, .15), np.float32)
rel = lum / max(float(np.median(lum[wood])) if wood.any() else 1., 1e-4)
pores = ramp(rel, .74, .34) * wood                        # open grain, full of old oil
coarse = np.where(grip, gun.scan("wood_open_grain", .21, -1.36, (.6, .2)).sum(1), gun.scan("wood_open_grain", .26, .02, (.4, .7)).sum(1))
pores = np.maximum(pores, .85 * ramp(coarse / max(float(np.median(coarse[wood])), 1e-4), .60, .28) * wood)
plank = plank / np.maximum(np.median(plank[wood], axis=0), 1e-4)
oil = ramp(.55 * broad + .16 * mid + .8 * (grease - .25) + .8 * gun.cavity + .55 * (nor_up < -.3) + .25 * fibre, -.55, 1.35)
tone = np.where(grip[:, None], (.112, .0350, .0088), (.135, .0610, .0210)).astype(np.float32)
w_ = tone * np.clip(plank, .2, 2.4) ** 1.10
w_ = mix(w_, w_ * (.38, .36, .36), .85 * oil)
streak = ramp(1.1 * fibre + .10 * mid + .3 * broad + .6 * pores, .60, 1.7)        # old oil and dirt along the grain
w_ = mix(w_, (.022, .0150, .0098), .62 * streak)
w_ = mix(w_, (.011, .0074, .0052), .80 * pores)
w_ = w_ * (1 + .10 * fibre + .05 * fine)[:, None]
hands = np.clip(gun.zone(at(605, 330), box(110, 140, 60)) + .7 * gun.zone(at(1260, 160), box(190, 70, 60)) + .5 * gun.zone(at(420, 200), box(120, 70, 60)), 0, 1)
w_rough = .42 - .07 * grip + .18 * pores + .05 * mid + .05 * fibre + .40 * (grunge - .29) - .12 * hands * ramp(mid + broad, -1., 1.) - .05 * oil
w_height = -1.1e-4 * pores + 5e-6 * tiny + 1.4e-5 * fibre

# Dents and gouges: pressed dark ones everywhere, a few that broke through to pale wood. Some are in the photos.
rng = np.random.default_rng(56)
marks = [(168, 218, 1, 22, 7, .15, 1), (262, 243, 1, 10, 9, .1, 2), (110, 205, 1, 12, 4, .6, 1), (232, 252, 1, 10, 6, .2, 1), (165, 311, 1, 8, 5, 0., 1),
         (335, 163, 1, 12, 6, 0., 1), (135, 327, 1, 10, 4, .3, 1), (1300, 158, 1, 30, 3, -.95, 1), (560, 425, -1, 16, 9, .5, 2), (545, 380, 1, 12, 5, .7, 2)]
for _ in range(120):
    if rng.random() < .55:
        a, b = rng.uniform(65, 500), rng.uniform(.12, .88)
        c = np.interp(a, (50, 335, 534), (180, 150, 142)) * (1 - b) + np.interp(a, (50, 335, 534), (375, 292, 215)) * b
    elif rng.random() < .6:
        a, c = rng.uniform(1105, 1405), rng.uniform(132, 194)
    elif rng.random() < .5:
        a, c = rng.uniform(1205, 1400), rng.uniform(70, 110)
    else:
        c = rng.uniform(265, 425)
        a = np.interp(c, (265, 425), (625, 572)) + rng.uniform(-35, 35)
    marks.append((a, c, rng.choice((-1, 1)), rng.uniform(3, 15), rng.uniform(1., 3.2), rng.normal(0, .5), 2 if rng.random() < .10 else 1))
rag = .30 * fine + .18 * gun.noise(.0015, 12, 2)
for a, c, s, long_, wide_, turn, sort in marks:
    near = np.nonzero(wood & (np.abs(u - a) < long_ * 2) & (np.abs(v - c) < long_ * 2) & (gun.nor[:, 1] * s > .25))[0]
    if not len(near):
        continue
    du, dv = u[near] - a, v[near] - c
    p_, q_ = du * np.cos(turn) + dv * np.sin(turn), dv * np.cos(turn) - du * np.sin(turn)
    d = np.sqrt((p_ / long_) ** 2 + (q_ / wide_) ** 2) + rag[near]
    m = ramp(d, 1.05, .45)
    w_height[near] -= m * (9e-5 if sort == 1 else 2.0e-4)
    colour = (.022, .013, .008) if sort == 1 else (.27, .180, .092)
    w_[near] = w_[near] + (np.asarray(colour, np.float32) - w_[near]) * ((.60 if sort == 1 else .85) * m)[:, None]
    w_rough[near] += .12 * m
bump = ramp(gun.edge * .6 + gun.rim * .5 + .16 * mid + .12 * fine - gun.cavity, .55, 1.0)       # corners rubbed paler
w_ = mix(w_, w_ * (1.7, 1.75, 1.8), .55 * bump)
nick = ramp(nicks, .35, .7)
w_, w_height = mix(w_, (.024, .015, .010), .45 * nick), w_height - 5e-5 * nick
base = np.where(wood[:, None], w_, base)
rough, height = np.where(wood, w_rough, rough), np.where(wood, w_height, height)

# ---------------------------------------------------------------- soot, grime, a little rust
soot = (.75 * gun.zone(at(1590, 112), box(60, 40, 30)) + .6 * gun.zone(at(1497, 91), box(50, 12, 30)) + .8 * ramp(u, 1862, 1882)
        + .55 * gun.zone(at(1000, 118, -14), box(60, 30, 10)))
soot = np.clip(soot * (.55 + .14 * mid + 1.2 * (grunge - .25)), 0, .8) * steel
base, rough, metal = mix(base, (.012, .011, .010), soot), mix(rough, .75, soot), metal * (1 - .6 * soot)
grime = ramp(gun.cavity + .10 * mid + .20 * (grunge - .29), .36, .82) * np.where(is_("Pin"), .25, 1.)
base, rough, metal = mix(base, (.0145, .0120, .0090), .82 * grime), mix(rough, .62, .7 * grime), metal * (1 - .5 * grime)
rust = blue * ramp(gun.cavity * .8 + .32 * nicks + .16 * mid + .13 * broad + .5 * (grunge - .29) - .4 * rub, .72, 1.15) * .5
base, rough, metal = mix(base, (.070, .036, .019), .75 * rust), mix(rough, .8, rust), metal * (1 - .8 * rust)
dust = ramp(gun.cavity, .10, .34) * (1 - ramp(gun.cavity, .5, .8)) * ramp(grunge + .1 * mid, .26, .6) * ramp(nor_up, -.3, .8)
base, rough = mix(base, (.110, .092, .068), .18 * dust), mix(rough, .88, .5 * dust)

# The stamps: struck in, their floors bright and dusty.
stamp = is_("Stamp")
height -= 1.4e-4 * stamp
base, rough = mix(base, (.42, .405, .375), stamp * (.85 + .1 * mid)), mix(rough, .5, stamp)

gun.save(opt("--out", ""), NAME, base, rough, metal, height, None, size=SIZE // (2 if FAST else 1))
print("%s: blue left on %.0f%% of the steel, silver on %.1f%%, rust on %.1f%%" % (
    NAME, 100 * left[blue].mean(), 100 * (worn > .5)[blue].mean(), 100 * (rust > .3)[blue].mean()))
