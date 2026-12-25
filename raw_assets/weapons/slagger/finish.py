"""The Slagger's surface, worked out on its baked maps (raw_assets/_lib/fieldwear.py).

  python3 raw_assets/weapons/slagger/finish.py --maps <dir> --out assets/weapons/slagger/textures --name slagger [--fast]

Whose is it?   The one who built it, and now yours. A shop tool that became a gun.
How is it kept? Like a tool: it works, nobody polishes it. Wiped with the same rag as the bench.
Of what?       The cutter's ochre paint, scuffed at the corners and round its screws, sooted where it breathes; steel
               left as it was cut, blued and brown where it was welded; enamelled copper browning towards the front;
               amber resin, grey composite, a cream dial; black rubber, resin and tape that go grey and shiny.
CONDITION      0.5: used every day, dropped twice.
"""
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../_lib"))
from scipy.ndimage import gaussian_filter  # noqa: E402
from fieldwear import Surface, mix, ramp

opt = lambda name, default: sys.argv[sys.argv.index(name) + 1] if name in sys.argv else default
OUT, NAME, SIZE, FAST = opt("--out", ""), opt("--name", "slagger"), int(opt("--size", 2048)), "--fast" in sys.argv

MADE = {    # linear colour, roughness, metal
    "Polymer": ((.0215, .0210, .0210), .60, 0), "Tape": ((.0240, .0225, .0205), .90, 0), "Paint": ((.222, .122, .0190), .46, 0),
    "Steel": ((.150, .146, .141), .42, 1), "Flange": ((.082, .077, .073), .52, 1), "Ring": ((.110, .102, .096), .44, 1),
    "Aluminium": ((.235, .232, .226), .50, 1), "Panel": ((.215, .213, .207), .40, 1), "Plate": ((.290, .287, .278), .38, 1),
    "Copper": ((.330, .118, .052), .33, 1), "Shield": ((.400, .165, .090), .34, 1), "Brass": ((.310, .200, .070), .36, 1),
    "Former": ((.092, .031, .0085), .40, 0), "Composite": ((.170, .172, .168), .74, 0), "Black": ((.0170, .0168, .0166), .44, 0),
    "Rubber": ((.0185, .0180, .0175), .72, 0), "Wire": ((.0190, .0187, .0185), .50, 0), "Shrink": ((.075, .0105, .0085), .50, 0),
    "Sleeve": ((.0170, .0205, .0320), .38, 0), "Dial": ((.480, .430, .310), .13, 0), "Print": ((.0170, .0165, .0160), .55, 0),
    "Needle": ((.220, .0170, .0110), .50, 0), "Weld": ((.125, .118, .110), .42, 1),
    "Dark": ((.004, .004, .004), .85, 0), "Glow": ((.02, .02, .02), .3, 0)}

gun = Surface(opt("--maps", ""), 2 if FAST else 1)
print("no finish for:", [n for n in gun.kinds if n not in MADE])
MADE = {n: v for n, v in MADE.items() if n in gun.kinds}
x, y, z = gun.pos.T * 1000                  # mm: along the bore, to the left, up
is_ = gun.is_
base, rough, metal = (gun.per_kind({n: v[i] for n, v in MADE.items()}) for i in range(3))
broad, mid, fine, tiny = gun.noise(.06, 1), gun.noise(.014, 2), gun.noise(.003, 3, 2), gun.noise(.0008, 4, 2)


def drawn(size, seed, along=.03, axis=0):
    """Noise pulled out along the part: brushing, extrusion lines, a turned finish."""
    keep, s = gun.pos, np.ones(3, np.float32)
    s[axis] = along
    gun.pos = keep * s
    out = gun.noise(size, seed, 3)
    gun.pos = keep
    return out


zone = lambda c, r: gun.zone(np.array(c) / 1000, np.array(r) / 1000)
turn = np.arctan2(z, y)
off = np.hypot(y, z)
cx = np.abs(gun.nor[:, 0])
ends = ramp(cx, .3, .7)
lines = mix(drawn(.0008, 5, .02), drawn(.0007, 6, .02, 1), ends)        # along the gun; across it on the back panel
grunge, grease, mottle = gun.scan("grunge", .085, .2), gun.scan("grease", .075, 1.3), gun.scan("mottle", .09, .7)
hair, web, long = gun.scan("hairlines", .06, .08), gun.scan("scratch_web", .07, .35), gun.scan("scratch_long", .09, -.1)
nicks = np.maximum(gun.scan("chips_b", .060, .9, (.2, .1)), gun.scan("chips_a", .052, 2.1))
paint = coat = is_("Paint")
steel = is_("Steel", "Flange", "Weld", "Ring")
alu = is_("Aluminium", "Panel", "Plate")
soft = is_("Rubber", "Wire", "Shrink", "Tape")
hard = is_("Polymer", "Black", "Former", "Sleeve", "Composite")

# ---------------------------------------------------------------- what touches it, what heats it
rub = sum(w * zone(c, r) for w, c, r in [
    (.85, (-104, 0, 34), (9, 22, 6)), (.75, (-52, 17, 34), (60, 5, 5)), (.45, (-52, -17, 34), (60, 5, 5)),      # the lid's back edge and shoulders
    (.80, (0, 0, 30), (4, 24, 14)), (.45, (-50, 17, 10), (70, 4, 10)),                                          # its front lip; the side a leg brushes
    (.8, (-95.5, 17, 2.6), (6, 4, 6)), (.8, (-7.5, 17, 2.6), (6, 4, 6)), (.9, (-50, 17, 3), (9, 4, 8)),        # round the screws that come out every time
    (.55, (-90, 0, 36), (12, 14, 4)), (.8, (-96, 0, 47), (4, 12, 4)), (.7, (63, 0, 42), (5, 5, 6)),            # the sights
    (.6, (155, 0, 0), (6, 26, 26)), (.6, (15, 0, -58), (40, 12, 6)), (.5, (-70, 0, -35), (30, 26, 26))])
hot = ramp(x, 60, 156)                                     # how close to the business end
breath = sum(zone(c, r) for c, r in [((-66, 18, 21), (18, 8, 17)), ((-58, 0, 34), (24, 18, 4)), ((-66, -18, 21), (18, 8, 17))])

# ---------------------------------------------------------------- 1. each material as it's made, before any use
height = np.zeros(len(x), np.float32)
base = base * (1 + .05 * broad + .05 * mid + .03 * fine)[:, None]
wander = gun.per_kind({n: v for n, v in {"Polymer": .10, "Tape": .05, "Paint": .13, "Steel": .16, "Flange": .14, "Ring": .14, "Aluminium": .15,
                                         "Panel": .15, "Plate": .12, "Copper": .12, "Shield": .14, "Brass": .15, "Former": .10, "Composite": .06,
                                         "Black": .13, "Rubber": .11, "Wire": .10, "Sleeve": .10, "Shrink": .10, "Weld": .1}.items() if n in gun.kinds}, 0.)
rough = rough + wander * (.45 * mid + .40 * broad + 2.8 * (grunge - .29) + .15 * fine)

# Sprayed by hand over the factory coat: orange peel, a paler second coat that didn't cover everywhere, sun on the top.
height += coat * (1.2e-5 * gun.noise(.0021, 7, 2) + 4e-6 * tiny)
fade = paint * ramp(.5 * broad + .35 * mid + .5 * np.clip(gun.nor[:, 2], 0, 1), -.3, 1.1)
base = mix(base, (.255, .148, .030), .50 * fade)
base = base * (1 - .16 * paint * (mottle - .5))[:, None]
# Bare plate: mill scale and handling, darker and browner than polished steel; brushed only where a file went.
scale = steel * ramp(.55 * broad + .45 * mid + 1.6 * (grunge - .29), -.4, .9)
base = mix(base, base * (.60, .57, .54), .75 * scale)
rough = rough + .10 * scale - .02 * lines * steel
base = base * (1 + .06 * lines * (steel | alu) + .10 * (mottle - .5) * (steel | alu))[:, None]
# Extruded and brushed aluminium: fine lines, a dull oxide skin.
skin = alu * ramp(.6 * mid + .4 * broad + 1.4 * (grunge - .29), -.5, 1.)
base, rough = mix(base, base * (.72, .725, .74), .55 * skin), rough + .09 * skin + .035 * lines * alu
height += (steel | alu) * 2.2e-6 * lines
# Moulded parts: a sandblasted mould on the frame, smooth resin on the knobs and nuts.
height += is_("Polymer") * 1.5e-5 * tiny + is_("Composite") * (1.8e-5 * tiny + 1.0e-5 * drawn(.0011, 8, .2, 1)) + is_("Black") * 3e-6 * tiny
base = base * (1 + is_("Composite") * (.10 * drawn(.0011, 8, .2, 1) + .07 * tiny))[:, None]
# Cloth tape: the weave, gum bleeding out at every edge.
weave = np.sin(x * 2 * np.pi / .55 + .4 * fine) * np.sin((z + .6 * y) * 2 * np.pi / .55 + .4 * mid)
tape = is_("Tape")
height += tape * (1.6e-5 * weave + 1.2e-5 * fine)
base = base * (1 + tape * (.16 * weave + .12 * fine))[:, None]
# Rubber: an extruder's faint lines, dust in the skin.
height += is_("Rubber", "Shrink") * (4e-6 * lines + 5e-6 * tiny)
# Enamelled wire: gloss over copper, darker between the turns.
wire = is_("Copper")
base = mix(base, (.120, .038, .016), wire * ramp(gun.cavity, .10, .55) * .8)
base = mix(base, base * (.55, .50, .50), wire * ramp(hot + .15 * mid, .30, .75) * .55)
base = mix(base, (.05, .030, .020), is_("Former") * ramp(hot + .12 * mid, .35, .85) * .65)

# The name, sprayed through a card one letter at a time: not quite in line, soft where the card lifted, thin in places.
PX = 24                                                     # card pixels a millimetre
card = Image.new("L", (40 * PX, 16 * PX), 0)
pen, font = ImageDraw.Draw(card), ImageFont.truetype(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../..", "assets/ui/type/BarlowSemiCondensed-Bold.ttf"), int(13.4 * PX))
for letter, left, drop in (("S", 1.5, .1), ("L", 10.6, -.2), ("-", 18.6, 0), ("9", 24.6, .25)):
    one = Image.new("L", card.size, 0)
    ImageDraw.Draw(one).text((left * PX, (13.2 + drop) * PX), letter, 255, font, anchor="ls")
    a, b, c, d = one.getbbox()
    if letter in "S9":                                      # the card's bridges
        ImageDraw.Draw(one).rectangle(((a + c) / 2 - .5 * PX, b, (a + c) / 2 + .5 * PX, d), fill=0)
    card = Image.fromarray(np.maximum(np.asarray(card), np.asarray(one)))
card = gaussian_filter(np.asarray(card, np.float32) / 255, .16 * PX) + .10 * gaussian_filter(np.asarray(card, np.float32) / 255, 1.1 * PX)
i, j = ((25.6 - z) * PX).astype(int), ((-9.5 - x) * PX).astype(int)
on = paint & (gun.nor[:, 1] > .8) & (y > 16.5) & (i >= 0) & (i < card.shape[0]) & (j >= 0) & (j < card.shape[1])
ink = np.zeros(len(x), np.float32)
ink[on] = card[i[on], j[on]]
ink *= 1 - .55 * ramp(.45 * mid + .30 * fine + 2.0 * (grunge - .29), .20, 1.1)
base, rough = mix(base, (.0200, .0185, .0170), np.clip(ink, 0, .94)), rough + .10 * np.clip(ink, 0, 1)

# ---------------------------------------------------------------- 2. heat
# Weld and flame colour, laid on as thin films: straw, brown, purple, blue, then grey scale, from the cold side in.
TINT = np.array([(1, 1, 1), (1.05, .86, .52), (.86, .55, .32), (.55, .34, .42), (.32, .40, .62), (.55, .58, .62)], np.float32)


def tint(b, t, on):
    t = np.clip(t, 0, 1) * (len(TINT) - 1)
    i = np.clip(t.astype(int), 0, len(TINT) - 2)
    f = (t - i)[:, None]
    return mix(b, b * (TINT[i] * (1 - f) + TINT[i + 1] * f), on)


near_weld = sum(zone((60.5, s * 18.5, -.5), (9, 7, 14)) for s in (1, -1))
base = tint(base, 1.05 * near_weld + .10 * mid + .06 * fine, is_("Steel", "Weld", "Flange") * ramp(near_weld, .02, .2) * .85)
base = tint(base, ramp(x, 145.5, 155.5) * .85 + .10 * mid + .05 * fine, is_("Ring") * .9)
base = tint(base, ramp(x, 144.5, 153.5) * .95 + .08 * mid, is_("Shield") * .75)
flame_cut = is_("Flange") * ramp(gun.edge + .4 * gun.rim, .3, .8)
base, rough = mix(base, (.150, .142, .133), .55 * flame_cut), rough - .08 * flame_cut
soot = np.clip(ramp(x, 128, 157) * ramp(.6 + .35 * mid + .25 * broad, .1, 1.1) * (.5 + .5 * ramp(off, 24, 15)), 0, 1)
soot = np.maximum(soot * is_("Ring", "Composite", "Former", "Shield", "Steel") * .75, .0)
scorch = paint * np.clip(breath, 0, 1) * ramp(.5 * gun.cavity + .25 * mid + 1.2 * (grunge - .29) + .35, .2, 1.)
base = mix(base, base * (.42, .33, .30), .62 * scorch)
rough = rough + .12 * scorch

# ---------------------------------------------------------------- 3. use
# Paint goes at the corners, round the screws, at the louvres' lips; a dark line of old primer rings every chip.
pressed = zone((-67, 0, 18), (17, 40, 13)) * (np.abs(y) > 16.9)        # the louvres are all edge: rubbed at the lips only
wear = ((.70 - .32 * pressed) * gun.edge + (.25 - .22 * pressed) * gun.rim + .62 * np.clip(rub, 0, 1) * (.35 + .65 * gun.rim) + .85 * nicks * ramp(gun.rim + .5 * rub + .30 * mid, .15, .9)
        + .15 * mid + .10 * fine + .10 * broad)
gone = ramp(wear, .86, .93) * coat * (1 - ramp(gun.cavity, .35, .7))
primer = ramp(wear, .74, .82) * coat * (1 - ramp(gun.cavity, .45, .8))
base, rough = mix(base, (.060, .040, .030), .85 * primer), rough + .06 * primer
sheet = np.array((.190, .184, .176), np.float32) * (1 + .10 * fine + .08 * lines)[:, None]
rusty = ramp(.6 * mid + .5 * fine + 1.6 * (grunge - .29), .25, 1.0)
sheet = mix(sheet, (.085, .036, .016), .70 * rusty)
base, rough, metal = mix(base, sheet, gone), mix(rough, .40 + .30 * rusty, gone), mix(metal, 1 - .75 * rusty, gone)
height -= 2.6e-5 * gone + 1.0e-5 * primer
# Bare metal shines where it's rubbed, plastic goes glossy, rubber scuffs grey.
bright = (steel | alu | is_("Brass")) * ramp(.60 * gun.edge + .18 * gun.rim + .55 * np.clip(rub, 0, 1) + .12 * mid + .10 * fine, .50, .95)
base = mix(base, np.clip(base * 1.9, 0, gun.per_kind({n: ((.34, .33, .31) if n != "Brass" else (.46, .32, .13)) for n in ("Steel", "Flange", "Weld", "Ring", "Aluminium", "Panel", "Plate", "Brass")}, (1., 1., 1.))), .75 * bright)
rough = mix(rough, rough * .72, bright)
held = np.clip(rub, 0, 1) * ramp(grunge + .15 * grease, .15, .5)
rough = rough - .16 * held * (hard | paint)
scuff = (soft + .35 * is_("Polymer") + .7 * is_("Black")) * ramp(1.1 * nicks + .5 * gun.edge + .5 * ramp(web, .15, .35) + .25 * mid, .75, 1.35)
base, rough = mix(base, (.060, .057, .053), .55 * scuff), rough + .06 * scuff
# Scratches: through the clear sheen of the paint and into the soft aluminium of the back panel.
line = np.maximum(ramp(web, .17, .36), ramp(long, .22, .45)) * ramp(.5 * gun.rim + .8 * rub + .35 * mid + .35 * is_("Panel", "Plate"), .10, .9)
base = mix(base, base * 1.45, .45 * line * (alu | steel))
base = mix(base, (.300, .205, .075), .35 * line * paint * (1 - gone))
rough, height = rough + .07 * line * (paint | alu), height - 6e-6 * line * (coat | alu | steel)
rough = rough + .06 * ramp(hair, .12, .34) * (alu | is_("Dial"))

# ---------------------------------------------------------------- 4. dirt
film = ramp(grunge + .12 * mid + .40 * gun.cavity, .24, .62) * (paint + .7 * is_("Panel", "Plate", "Composite", "Dial"))
base, rough = mix(base, base * (.56, .52, .47), .60 * film), rough + .09 * film
crevice = ramp(gun.cavity + .10 * mid + .16 * (grunge - .29), .36, .80)
base, rough = mix(base, (.0165, .0135, .0105), .80 * crevice * (1 - is_("Dial", "Glow", "Print"))), mix(rough, .70, .55 * crevice)
base, rough = mix(base, (.0100, .0092, .0085), soot), mix(rough, .82, soot)
dust = ramp(gun.nor[:, 2], .2, .9) * ramp(.5 * mid + .3 * broad + .8 * gun.cavity, .1, 1.1) * (soft | hard)
base, rough = mix(base, (.095, .083, .068), .13 * dust), rough + .10 * dust
# The dial is under glass: a thumb's grease on it, brown at the rim.
dial = is_("Dial")
base = mix(base, base * (.80, .70, .52), dial * ramp(np.hypot(y, z - 19.4) + .8 * mid, 5.5, 10.))
rough = np.where(dial | (is_("Print", "Needle") & (x < -104.6)), .10 + .16 * ramp(grease, .25, .6) + .05 * mid, rough)
# The capacitor's sleeve has its printed minus stripe.
stripe = is_("Sleeve") * (np.abs(np.arctan2(z - 18.6, -(y + 24.9)) - .75) < .24)
base = mix(base, (.21, .215, .22), .8 * stripe * (1 - ramp(np.abs(np.mod(x, 13) - 6.5), 3.6, 3.4) * .8))

glow = gun.per_kind({"Glow": (1., .13, .02)}, (0., 0., 0.))
gun.save(OUT, NAME, np.clip(base, .0025, .75), rough, metal, height, glow, size=1024 if FAST else SIZE)
lamp = os.path.join(OUT, NAME + "_emission.png")
Image.open(lamp).resize((256, 256), Image.BOX).save(lamp)
print("%s: paint gone on %.1f%%, primer showing on %.1f%%" % (NAME, 100 * gone[coat].mean(), 100 * primer[coat].mean()))
