"""The finish of the AUG's 1-8x28 scope (raw_assets/weapons/aug/build.py). The rest of the gun keeps the surface
build.py bakes; this lays the scope's own over it.

  python3 raw_assets/weapons/aug/finish.py --maps <dir> --tex assets/weapons/aug/textures

Character: issued to one man and looked after. Matte hard-anodised 7075, bead-blasted, so the light breaks up on it
and never shines. The zoom ring, its fin, the caps and the levers have a sheen from being turned, and a thread of
bare metal on their sharpest corners. Dust and oil only in the flutes and round the rings. The white numbers are the
bake's own. CONDITION 0.1: the rest of the gun is clean too.
"""
import os
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "_lib"))
from fieldwear import Surface, mix, ramp  # noqa: E402

opt = lambda name: sys.argv[sys.argv.index(name) + 1]
MAPS, TEX = opt("--maps"), opt("--tex")
CONDITION = .10
Image.MAX_IMAGE_PIXELS = None

gun = Surface(MAPS)
body, rubbed = gun.is_("scope_anodised"), gun.is_("scope_rubbed")
ours = body | rubbed

broad, mid, fine, tiny = gun.noise(.05, 1), gun.noise(.012, 2), gun.noise(.0026, 3, 2), gun.noise(.0006, 4, 2)
grunge, grease, mottle, hair = gun.scan("grunge", .080, .3), gun.scan("grease", .070, 1.2), gun.scan("mottle", .085, .6), gun.scan("hairlines", .055, .1)
web, chips = gun.scan("scratch_web", .065, .4), np.maximum(gun.scan("chips_a", .10, .5), gun.scan("chips_b", .12, -1.0))
# Fingers: the fin and zoom ring, the elevation cap, the levers.
X1, Z = .1195, .0766
sx = lambda px: X1 - (px - 407) / 3900.
touch = (1. * gun.zone((sx(1290), 0, Z + .020), (.032, .020, .016)) + .55 * gun.zone((sx(1290), 0, Z), (.034, .03, .03))
         + .7 * gun.zone((sx(806), 0, Z + .031), (.022, .022, .010)) + .6 * gun.zone((sx(940), -.019, Z - .037), (.04, .012, .012)))

base = np.zeros((len(gun.pos), 3), np.float32) + (.0215, .0215, .0225)
base = base * (1 + .06 * mid + .06 * broad + .03 * fine + .16 * (mottle - .5) - .3 * (grunge - .29))[:, None]
rough = .52 - .05 * rubbed + .12 * (.5 * mid + .45 * broad + 3. * (grunge - .29) + .15 * fine)
metal = np.full(len(gun.pos), .55, np.float32)
height = 7e-6 * tiny                                             # the blast

film = ramp(grunge + .12 * mid + .35 * gun.cavity, .28, .64) * (.25 + .5 * CONDITION)
base, rough = mix(base, base * (.62, .59, .55), film), rough + .06 * film
held = np.clip(touch, 0, 1) * ramp(grunge + .15 * grease, .12, .48)
rough = rough - (.05 + .20 * CONDITION) * held

wear = (.55 * gun.edge + .28 * gun.rim + .42 * np.clip(touch, 0, 1) * gun.rim + .28 * chips * ramp(gun.rim + .3 * mid, .1, .8)
        + .14 * mid + .10 * fine + .12 * broad)
limit = 1.27 - .75 * CONDITION
through = ramp(wear, limit, limit + .10) * (1 - ramp(gun.cavity, .3, .7)) * (.55 + .45 * rubbed)
base = mix(base, np.asarray((.36, .355, .35), np.float32) * (1 + .06 * fine)[:, None], through)
rough, metal = mix(rough, .34 + .06 * fine, through), mix(metal, 1., through)
line = ramp(web, .17, .36) * CONDITION * ramp(gun.rim + .8 * touch + .3 * mid, .2, 1.)
rough, height = rough - .07 * line, height - 1.2e-5 * line - 0.8e-5 * through
base = base * (1 + .5 * line)[:, None]
dirt = ramp(gun.cavity + .10 * mid + .16 * (grunge - .29), .42, .85) * (.35 + .5 * CONDITION)
base, rough = mix(base, (.034, .031, .026), .55 * dirt), mix(rough, .70, .6 * dirt)

# Over the gun's own maps, scope texels only, padded a few texels past their islands.
old = {k: np.asarray(Image.open(os.path.join(MAPS, f"plain_{k}.png")).convert("RGB"), np.float32) / 255 for k in ("basecolor", "orm", "normal")}
size = old["basecolor"].shape[0]
gun.save(MAPS, "scope", base, rough, metal, height, np.zeros_like(base), size=gun.size)
mask = gun._pad(gun._sheet(ours.astype(np.float32)))
from scipy.ndimage import binary_dilation, distance_transform_edt  # noqa: E402
mask = np.where(distance_transform_edt(~gun.seen) > 12, 0., mask)
up = lambda a: np.asarray(Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype(np.uint8)).resize((size, size), Image.BILINEAR), np.float32) / 255
numbers = binary_dilation(old["basecolor"].min(axis=2) > .42, iterations=1)
m = ((up(mask[::-1]) > .5) & ~numbers)[..., None]          # bakes run bottom up, pictures top down
for k in old:
    new = np.asarray(Image.open(os.path.join(MAPS, f"scope_{k}.png")).convert("RGB").resize((size, size), Image.BICUBIC), np.float32) / 255
    if k == "normal":
        # The full-size bake keeps the shape; the finish adds only its relief.
        blend = np.where(m, new, old[k])
    elif k == "orm":
        blend = np.where(m, np.dstack((np.minimum(old[k][..., 0], new[..., 0] * .4 + .6), new[..., 1:])), old[k])
    else:
        blend = np.where(m, new * (.72 + .28 * old["orm"][..., :1]), old[k])
    Image.fromarray((np.clip(blend, 0, 1) * 255 + .5).astype(np.uint8)).save(os.path.join(TEX, f"aug_{k}.png"))
print("aug scope: %.1f%% worn to bare metal" % (100 * through[ours].mean()))
