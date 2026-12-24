"""Starting point for raw_assets/weapons/<gun>/finish.py. Copy it there, then make it that gun's own.

  python3 raw_assets/weapons/<gun>/finish.py --maps <dir> --out assets/weapons/<gun>/textures [--fast]

What makes a surface look photographed is here: real reflectance values, a sheen that is never even, and the fine
relief each process leaves (blasting, moulding, drawing, brushing). None of that is damage. CONDITION adds the use:
  0.1 out of the box   0.3 owned and looked after   0.5 carried on duty   0.8 a hard life (the Hati)
Per gun: MATERIALS (its build.py's names), CONDITION, and `touch`, the places hands and holsters really reach.
"""
import os
import sys

import numpy as np

ROOT = os.getcwd()          # run from the project root
sys.path.insert(0, os.path.join(ROOT, "raw_assets", "_lib"))
from fieldwear import Surface, mix, ramp

opt = lambda name, default: sys.argv[sys.argv.index(name) + 1] if name in sys.argv else default
MAPS, OUT, FAST = opt("--maps", ""), opt("--out", ""), "--fast" in sys.argv
GUN, CONDITION = "slagger", .35

# name: (family, linear colour, roughness). A colour scan can replace the colour: see "wood" in the skill.
MATERIALS = {
    "frame_polymer": ("moulded", (.024, .024, .025), .58), "friction_tape": ("cloth", (.022, .021, .020), .88),
    "safety_yellow": ("paint", (.30, .175, .030), .50), "raw_steel": ("steel", (.33, .32, .31), .36),
    "scorched_steel": ("steel", (.085, .070, .060), .52), "copper_coil": ("bare", (.60, .30, .175), .34),
    "ceramic": ("moulded", (.42, .40, .35), .60), "braided_hose": ("cloth", (.030, .030, .032), .66),
}
METAL = {"steel": 1., "bare": 1., "blued": 1., "phosphate": .65, "anodised": .55, "stainless": 1.}
# Fine relief in metres, and how far the sheen wanders. Blued and stainless are smooth, phosphate is a fine crystal.
GRAIN = {"moulded": 1.5e-5, "phosphate": 1.4e-5, "paint": 5e-6, "anodised": 6e-6, "steel": 4e-6, "cloth": 2.6e-5, "bare": 3e-6}
WANDER = {"moulded": .11, "phosphate": .10, "paint": .15, "anodised": .13, "steel": .16, "blued": .13, "stainless": .13, "bare": .16, "cloth": .06}
UNDER = {"paint": ((.10, .095, .09), .45, .6), "phosphate": ((.30, .295, .29), .32, 1.), "blued": ((.36, .355, .35), .26, 1.),
         "anodised": ((.42, .415, .405), .32, 1.), "steel": ((.42, .41, .40), .26, 1.)}     # what shows where it's worn through

gun = Surface(MAPS, 2 if FAST else 1)
missing = [n for n in gun.kinds if n not in MATERIALS]
print("on the default finish:", missing)
fam = lambda table, default=0.: gun.per_kind({n: table.get(f, default) for n, (f, _, _) in MATERIALS.items()}, default)
is_ = lambda *f: gun.is_(*[n for n, m in MATERIALS.items() if m[0] in f]) if any(m[0] in f for m in MATERIALS.values()) else np.zeros(len(gun.pos), bool)
base = gun.per_kind({n: c for n, (_, c, _) in MATERIALS.items()}, (.03, .03, .03))
rough = gun.per_kind({n: r for n, (_, _, r) in MATERIALS.items()}, .6)
metal = fam(METAL)

broad, mid, fine, tiny = gun.noise(.06, 1), gun.noise(.014, 2), gun.noise(.003, 3, 2), gun.noise(.0007, 4, 2)
grunge, grease, mottle, hair = gun.scan("grunge", .085, .2), gun.scan("grease", .075, 1.3), gun.scan("mottle", .09, .7), gun.scan("hairlines", .06, .08)
web, chips = gun.scan("scratch_web", .07, .35), np.maximum(gun.scan("chips_a", .105, .5), gun.scan("chips_b", .125, -1.1))
touch = sum(w * gun.zone(c, r) for w, c, r in [(1., (-.075, 0, -.09), (.05, .05, .07)), (.5, (.02, 0, -.02), (.05, .05, .03))])

# 1. The material as made: almost no colour variation, plenty in the sheen, relief from how it was made.
base = base * (1 + .05 * mid + .05 * broad + .03 * fine + .16 * (mottle - .5) - .30 * (grunge - .29))[:, None]
rough = rough + fam(WANDER, .06) * (.50 * mid + .45 * broad + 3.2 * (grunge - .29) + .15 * fine)
height = fam(GRAIN, 2e-6) * tiny + 1.3e-5 * is_("paint") * gun.noise(.0022, 5, 1)      # sprayed paint has an orange peel
rough = rough + .05 * ramp(hair, .12, .34) * is_("steel", "bare", "stainless", "blued")

# A film of handling dirt on what's painted or moulded: thin, patchy, thicker towards the corners.
film = ramp(grunge + .12 * mid + .35 * gun.cavity, .26, .62) * is_("paint", "moulded", "cloth") * (.25 + .6 * CONDITION)
base, rough = mix(base, base * (.52, .49, .45), film), rough + .08 * film

# 2. Handling: polymer and paint go glossier where they're held, metal takes a thin smear.
held = np.clip(touch, 0, 1) * ramp(grunge + .15 * grease, .15, .5)
rough = rough - (.05 + .16 * CONDITION) * held

# 3. Use, all of it scaled by CONDITION and kept to edges and contact. At .3 this is a little bright metal on corners.
wear = (.55 * gun.edge + .28 * gun.rim + .40 * np.clip(touch, 0, 1) * gun.rim + .75 * chips * ramp(gun.rim + .3 * mid, .1, .8)
        + .14 * mid + .10 * fine + .12 * broad)
limit = 1.22 - .75 * CONDITION
through = ramp(wear, limit, limit + .10) * (1 - ramp(gun.cavity, .3, .7))
for f, (c, r, m) in UNDER.items():
    t = through * is_(f)
    base, rough, metal = mix(base, np.asarray(c, np.float32) * (1 + .06 * fine)[:, None], t), mix(rough, r + .06 * fine, t), mix(metal, m, t)
line = ramp(web, .16, .34) * CONDITION * ramp(gun.rim + .8 * touch + .3 * mid, .2, 1.) * (1 - is_("cloth", "moulded"))
rough, height = rough - .08 * line, height - 1.5e-5 * line - 1.0e-5 * through

# 4. Dirt: oil and dust only where a cloth can't reach.
dirt = ramp(gun.cavity + .10 * mid + .16 * (grunge - .29), .42, .85) * (.35 + .65 * CONDITION)
base, rough = mix(base, (.022, .019, .015), .75 * dirt), mix(rough, .62, .6 * dirt)

glow = gun.per_kind({"glow_window": (1., .13, .02)}, (0., 0., 0.)) if "glow_window" in gun.kinds else np.zeros_like(base)
gun.save(OUT, GUN, base, rough, metal, height, glow, size=1024 if FAST else 2048)
print("%s: bare metal showing on %.1f%% of what is coated" % (GUN, 100 * through[is_(*UNDER)].mean()))
