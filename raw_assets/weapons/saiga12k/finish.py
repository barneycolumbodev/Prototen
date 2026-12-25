"""The Saiga's surface, worked out on its baked maps (raw_assets/_lib/fieldwear.py).

  python3 raw_assets/weapons/saiga12k/finish.py --maps <dir> --out assets/weapons/saiga12k/textures [--fast]

Whose is it?    The operative's: the gun he goes through doors with.
How is it kept? Stripped and oiled after every job, then used again. Wear only where something rubs every time.
Of what?        A stamped receiver in black factory enamel, thinning to steel on its corners; an anodised alloy
                handguard, greyer and drier; blued small parts; a bare, bright carrier; pebbled polymer; a brake that
                has been against doors and in the fire.
CONDITION       0.34: carried on duty, and looked after.
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../_lib"))
from fieldwear import Surface, mix, ramp  # noqa: E402

opt = lambda name, default: sys.argv[sys.argv.index(name) + 1] if name in sys.argv else default
OUT, NAME, SIZE, FAST = opt("--out", ""), opt("--name", "saiga12k"), int(opt("--size", 2048)), "--fast" in sys.argv
CONDITION = .34

MADE = {    # how it was finished, linear colour, roughness
    "Receiver": ("enamel", (.0165, .0168, .0175), .37), "Cover": ("enamel", (.0160, .0163, .0170), .34),
    "Alloy": ("anodised", (.0600, .0615, .0660), .50), "Rail": ("anodised", (.0330, .0336, .0355), .54),
    "Mount": ("anodised", (.0270, .0270, .0280), .48), "Light": ("anodised", (.0240, .0240, .0250), .42),
    "Steel": ("blued", (.0420, .0435, .0480), .33), "Hinge": ("phosphate", (.0620, .0640, .0650), .50),
    "Barrel": ("blued", (.0400, .0420, .0470), .29), "Brake": ("phosphate", (.0620, .0600, .0570), .46),
    "Rivet": ("blued", (.0700, .0700, .0720), .36), "Bolt": ("bare", (.3400, .3300, .3150), .30),
    "Polymer": ("moulded", (.0170, .0171, .0177), .57), "Grip": ("moulded", (.0180, .0180, .0185), .62),
    "Magazine": ("moulded", (.0235, .0235, .0240), .50), "Rubber": ("rubber", (.0150, .0148, .0146), .84),
    "Optic": ("crinkle", (.0270, .0290, .0275), .50), "Glass": ("glass", (.0080, .0100, .0170), .06),
    "Brass": ("bare", (.4800, .3200, .1250), .30), "Stamp": ("fill", (.2300, .2280, .2180), .58),
    "Mark": ("fill", (.4200, .4150, .3950), .60), "Amber": ("glass", (.6500, .2600, .0400), .35),
    "Lamp": ("glass", (.4500, .0500, .0250), .30), "Dark": ("void", (.0040, .0040, .0040), .88)}
METAL = {"anodised": .55, "blued": 1., "phosphate": .65, "bare": 1., "crinkle": .12}
WANDER = {"enamel": .13, "anodised": .11, "blued": .13, "phosphate": .10, "bare": .15, "moulded": .11, "rubber": .06, "crinkle": .10}
# What shows where a finish has gone: colour, roughness, metal.
UNDER = {"enamel": ((.200, .196, .188), .34, 1.), "anodised": ((.360, .356, .346), .36, 1.), "blued": ((.270, .266, .258), .28, 1.),
         "phosphate": ((.260, .255, .246), .32, 1.), "crinkle": ((.180, .176, .168), .36, 1.)}

gun = Surface(opt("--maps", ""), 2 if FAST else 1)
print("no finish for:", [n for n in gun.kinds if n not in MADE])
MADE = {n: v for n, v in MADE.items() if n in gun.kinds}
is_ = lambda *n: gun.is_(*[k for k in n if k in gun.kinds])
fam = lambda *f: is_(*[n for n, v in MADE.items() if v[0] in f])
of = lambda table, d=0.: gun.per_kind({n: table.get(v[0], d) for n, v in MADE.items()}, d)
base, rough, metal = gun.per_kind({n: v[1] for n, v in MADE.items()}), gun.per_kind({n: v[2] for n, v in MADE.items()}), of(METAL)
x, y, z = gun.pos.T * 1000                  # mm: along the bore, to the left, up
nx, ny, nz = gun.nor.T
zone = lambda c, r: gun.zone(np.array(c) / 1000, np.array(r) / 1000)
some = lambda *zones: np.clip(sum(w * zone(c, r) for w, c, r in zones), 0, 1)


def drawn(size, seed, along=.03, axis=0):
    """Noise pulled out along the part: extrusion lines, a drawn tube, a turned finish."""
    keep, s = gun.pos, np.ones(3, np.float32)
    s[axis] = along
    gun.pos = keep * s
    out = gun.noise(size, seed, 3)
    gun.pos = keep
    return out


broad, mid, fine, tiny = gun.noise(.06, 1), gun.noise(.014, 2), gun.noise(.003, 3, 2), gun.noise(.0007, 4, 2)
grunge, grease, mottle, hair = gun.scan("grunge", .085, .2), gun.scan("grease", .075, 1.3), gun.scan("mottle", .09, .7), gun.scan("hairlines", .06, .08)
web, long = gun.scan("scratch_web", .07, .35), gun.scan("scratch_long", .085, -.4)
chips = np.maximum(gun.scan("chips_a", .105, .5), gun.scan("chips_b", .125, -1.1))
lines = drawn(.0009, 5, .02)

# Which part a texel is on, where the material doesn't say.
magazine = is_("Magazine")
tube = is_("Alloy") & (x < -118)
guard_ = is_("Alloy") & (x > 177)
well = is_("Alloy") & (x > 50) & (x < 177)
scope = y * 0 + (z > 56) * (np.hypot(y, z - 74) < 46) > 0

# ---------------------------------------------------------------- 1. as it was made
base = base * (1 + .05 * mid + .06 * broad + .03 * fine + .09 * (mottle - .5) - .13 * (grunge - .29))[:, None]
rough = rough + of(WANDER) * (.50 * mid + .45 * broad + 3.2 * (grunge - .29) + .15 * fine)
height = 2.0e-6 * tiny * fam("blued", "bare") + 6e-6 * tiny * fam("anodised") + 1.4e-5 * tiny * fam("phosphate")
# Baked enamel: a faint orange peel over the sheet, which was never dead flat.
height = height + fam("enamel") * (7e-6 * gun.noise(.0021, 8, 1) + 4e-6 * gun.noise(.0075, 9, 1))
# The alloy is extruded, then blasted: its lines still catch the light.
height = height + guard_ * 3.5e-6 * lines
rough = rough + .045 * lines * (guard_ | tube) + .05 * drawn(.0006, 6, .05, 1) * is_("Barrel")
# The carrier is ground lengthwise. Coarse enough for its few texels: finer lines came out as squares once compressed.
rough = np.where(is_("Bolt"), .34 + .025 * drawn(.004, 7, .05) + .03 * broad, rough)
# Crinkle enamel on the scope.
height = height + is_("Optic") * 2.6e-5 * np.abs(gun.noise(.0011, 12, 2))
# Moulded parts: a spark-eroded pebble. The grip's is coarse, inside a panel on each side and down the back.
pebble = gun.noise(.00085, 14, 1)
height = height + (2.4e-5 * is_("Polymer") + 1.4e-5 * is_("Magazine")) * pebble + 2.0e-5 * tiny * is_("Rubber")
if "Grip" in gun.kinds:
    grip = is_("Grip")
    down = np.clip((-37.5 - z) / 104, 0, 1.1)                                   # along the grip, 0 at the top
    front = x - (-49 - 28 * down)                                               # ahead of its centre line
    panel = np.minimum(np.minimum(ramp(down, .23, .25), ramp(down, .92, .90)), np.maximum(ramp(front, 14., 13.) * ramp(front, -17.5, -16.5) * ramp(np.abs(ny), .55, .7),
                                                                                        ramp(np.abs(ny), .75, .55)))
    a, b, c = (np.abs(((q / 1.75) % 1) - .5) * 2 for q in (z, .5 * z + .866 * (x + y * .9), .5 * z - .866 * (x + y * .9)))
    stipple = ramp(1 - np.maximum(np.maximum(a, b), c), .02, .42)
    height = height + grip * (panel * (2.1e-4 * stipple - 1.4e-4) + (1 - panel) * 1.0e-5 * pebble)
    rough = rough + grip * panel * (.13 - .12 * stipple)
# Spot welds along the receiver's top edge, where the inner rails are held.
near = np.abs((x + 70) % 21 - 10.5)
weld = (is_("Receiver") & (np.abs(ny) > .8) & (x < 58) & (x > -76)) * ramp(np.hypot(near, z - 12.4), 2.7, 1.9)
weld = weld * ((y < 0) | (x < -62) | (z > 9))
height = height - 1.2e-4 * weld
# The light's reflector behind its glass.
face = is_("Glass") & (x > 400)
r = np.hypot(y - 35.2, z - 16.)
base = np.where((face & (r < 11.4))[:, None], np.array((.30, .30, .29), np.float32) * (.45 + .55 * ramp(r, 11., 3.))[:, None], base)
base = np.where((face & (r < 1.7))[:, None], np.array((.62, .50, .13), np.float32), base)
metal, rough = np.where(face & (r < 11.4) & (r > 1.7), 1., metal), np.where(face, .10, rough)

# ---------------------------------------------------------------- 2. hands and kit
hands = some((1., (-62, 0, -95), (42, 40, 66)), (.9, (276, 0, -8), (66, 40, 36)), (.6, (345, 34, 15), (22, 16, 16)), (.55, (110, 0, -205), (70, 40, 60)),
             (.45, (150, -28, 12), (14, 16, 12)), (.35, (-240, 0, 4), (90, 30, 18)))
held = hands * ramp(grunge + .15 * grease, .15, .5)
rough = rough - (.05 + .18 * CONDITION) * held * (1 - .4 * fam("rubber"))
film = ramp(grunge + .12 * mid + .35 * gun.cavity, .26, .62) * fam("enamel", "moulded", "anodised", "crinkle") * (.25 + .5 * CONDITION)
base, rough = mix(base, base * (.78, .765, .74), film), rough + .07 * film

rubs = some((.55, (175, 0, -36), (20, 40, 20)), (.75, (64, 0, -47), (16, 40, 10)), (.60, (160, 0, -47), (18, 40, 9)),          # magazines finding the well
            (.75, (622, 0, 0), (12, 30, 30)), (.35, (590, 0, 0), (40, 30, 30)),                                           # the crown, on doors
            (.55, (370, 0, -10), (16, 40, 40)), (.45, (396, 0, 50), (14, 20, 8)), (.35, (420, 35, 16), (16, 22, 20)),       # what meets the frame first
            (.50, (-82, 0, 27), (12, 12, 10)), (.35, (-70, 0, 34), (24, 26, 12)), (.30, (-100, 0, 0), (16, 30, 14)),         # the cover's back, the hinge
            (.45, (150, -14, 20), (30, 12, 14)), (.45, (190, 0, -236), (90, 40, 40)), (.35, (112, 0, 44), (110, 14, 5)))     # the handle's track; floor plates; the rail
# The safety's arm swings over the enamel every time: a grey arc, on the right only.
dx, dz = x + 29.7, z + 16.1
swing, turn = np.hypot(dx, dz), np.degrees(np.arctan2(dz, dx))
sweep = is_("Receiver", "Cover") * (ny < -.7) * ramp(turn, -13., -9.) * ramp(turn, 16., 12.)
strand = gun.noise(.012, 31, 2)
arc = (.85 * ramp(np.abs(swing - 103.4), .9, .3) + .75 * ramp(np.abs(swing - 101.2), .5, .15) * ramp(strand, -.6, .5)
       + .60 * ramp(np.abs(swing - 95.), .4, .1) * ramp(strand, .1, 1.) + .50 * ramp(np.abs(swing - 84.6), .4, .1) * ramp(-strand, 0., 1.))
arc = np.clip(sweep * arc * (.75 + .25 * fine), 0, 1)
dull = sweep * ramp(np.abs(swing - 99), 9., 3.)          # and the enamel between them polished

# ---------------------------------------------------------------- 3. use
wear = (.55 * gun.edge + .30 * gun.rim + .42 * rubs * gun.rim + .20 * rubs + .50 * chips * ramp(gun.rim + .3 * mid, .25, .9)
        + .14 * mid + .10 * fine + .12 * broad + .10 * is_("Rivet") - .10 * scope - .16 * is_("Rail") - .10 * is_("Mount"))
wear = wear - .45 * is_("Cover") * (y > 10) * ramp(np.abs(z - 26.5), 5., 3.5)          # the pressed bead has no sharp edge to lose
limit = 1.22 - .75 * CONDITION
through = ramp(wear, limit, limit + .10) * (1 - ramp(gun.cavity, .3, .7))
through = np.maximum(through, arc * .7)
rough = rough - .06 * dull
# The tube: the stock runs along it, and leaves its lines.
through = np.maximum(through, tube * ramp(drawn(.0007, 21, .008) + .4 * broad, 1.2, 2.6) * .38)
# The mould's parting line down the middle of the stock and the grip.
height = height + 4.5e-5 * ramp(np.abs(y), .45, .1) * is_("Polymer") * (x < -200) * (nz > .3)
for f, (c, q, m) in UNDER.items():
    t = through * fam(f)
    base, rough, metal = mix(base, np.asarray(c, np.float32) * (1 + .06 * fine)[:, None], t), mix(rough, q + .06 * fine, t), mix(metal, m, t)
# Bluing thins before it goes: a brown-grey bloom round the bright edge.
thin = ramp(wear, limit - .30, limit) * (1 - through) * fam("blued", "phosphate")
base = mix(base, (.105, .098, .088), .45 * thin)
line = np.maximum(ramp(web, .16, .34), .8 * ramp(long, .26, .46)) * CONDITION * ramp(gun.rim + .8 * rubs + .5 * hands + .3 * mid, .2, 1.)
line = line * (1 - .7 * fam("moulded")) * (1 - fam("rubber", "glass", "void", "fill"))
base = mix(base, base * 1.7 + .012, .5 * line * fam("enamel", "anodised", "blued"))
rough = rough - .07 * line + .05 * ramp(hair, .12, .34) * fam("bare", "blued")
height = height - 1.3e-5 * line - (1.6e-5 * fam("enamel") + .7e-5) * through

# ---------------------------------------------------------------- 4. fire, soot, oil
brake_, barrel = is_("Brake"), is_("Barrel")
heat = ramp(x, 540, 604) * brake_
base = np.where(brake_[:, None], base * np.stack([1 + .20 * heat, 1 + .03 * heat, 1 - .14 * heat], -1), base)
soot = some((.85, (587, 0, 0), (24, 60, 13)), (.75, (590, 0, 14), (18, 9, 6)), (.55, (622, 0, 0), (8, 30, 30)), (.55, (112, -17, 16), (62, 9, 15)),
            (.45, (100, -16, 30), (70, 9, 9)), (.40, (408, 0, 25), (18, 18, 18)), (.30, (500, 0, 6), (70, 14, 12)))
soot = np.clip(soot * (.62 + .12 * mid + .10 * fine + 1.6 * (grunge - .25)), 0, .85) * (1 - .55 * through)
base, rough, metal = mix(base, (.0125, .0115, .0105), soot), mix(rough, .78, soot), metal * (1 - .8 * soot)
dirt = ramp(gun.cavity + .10 * mid + .16 * (grunge - .29), .42, .85) * (.35 + .55 * CONDITION) * (1 - fam("glass", "fill"))
base, rough = mix(base, (.020, .0175, .014), .75 * dirt), mix(rough, .60, .6 * dirt)
dust = ramp(gun.cavity, .16, .42) * (1 - ramp(gun.cavity, .5, .8)) * ramp(grunge + .1 * mid, .26, .60) * ramp(nz, -.5, .7) * (1 - fam("glass", "bare"))
base, rough = mix(base, (.085, .075, .060), .20 * dust), mix(rough, .84, .4 * dust)

# ---------------------------------------------------------------- 5. lettering
stamp = is_("Stamp")
moulded = stamp & (z < -60)                         # the magazine's is part of the moulding
height = height - 1.1e-4 * (stamp & ~moulded)
base = np.where(moulded[:, None], np.array((.026, .026, .0265), np.float32), base)
rough = np.where(moulded, .44, rough)
base = np.where((stamp & ~moulded)[:, None], base * (1 - .35 * ramp(grunge, .25, .5))[:, None], base)
# Two dots by the rear notch.
dot = is_("Steel") & (nx < -.7) & (np.abs(x - 147.2) < .8) & (np.hypot(np.abs(y) - 4., z - 45.4) < .62)
base, rough, metal = np.where(dot[:, None], np.array((.52, .51, .47), np.float32), base), np.where(dot, .6, rough), np.where(dot, 0., metal)

glow = gun.per_kind({"Amber": (1., .42, .06), "Lamp": (.55, .07, .025)}, (0., 0., 0.))
gun.save(OUT, NAME, base, rough, metal, height, glow, size=SIZE // 2 if FAST else SIZE)
print("%s: bare metal on %.1f%% of what is coated" % (NAME, 100 * through[fam(*UNDER)].mean()))
