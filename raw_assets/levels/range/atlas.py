"""Original painted finishes for the range. One RGB atlas, padded for mips.
Requires Pillow, numpy and DejaVu Sans Condensed Bold (Debian fonts-dejavu-extra).
"""
import numpy as np
from PIL import Image, ImageDraw, ImageFont

SIZE = 2048
INK, BLACK, RAIL = '#243139', '#151d22', '#334956'
AMBER, IVORY, BLUE = '#edac3d', '#ebe4cf', '#3d6269'
rng = np.random.default_rng(730)
atlas = Image.new('RGB', (SIZE, SIZE), INK)
uv = {}


def paint(w, h, base):
    global tile, d
    tile = Image.new('RGB', (w, h), base)
    d = ImageDraw.Draw(tile)


def label(box, word, color=IVORY):
    """Paint a tightly fitted sign. No font files go into the game."""
    x, y, r, b = box
    font = ImageFont.truetype('DejaVuSansCondensed-Bold.ttf', 120)
    glyph = Image.new('L', font.getbbox(word, anchor='lt')[2:], 0)
    ImageDraw.Draw(glyph).text((0, 0), word, font=font, fill=255, anchor='lt')
    tile.paste(color, box, glyph.resize((r - x, b - y), Image.Resampling.LANCZOS))


def finish(name, x, y, wear=1.0, grain=False):
    """Aggregate, vertical streaking and edge grime, then extend the gutter."""
    w, h = tile.size
    def noise(xn, yn):
        a = rng.standard_normal((yn, xn), dtype=np.float32)
        return np.asarray(Image.fromarray(a).resize((w, h), Image.Resampling.BILINEAR))
    j, i = np.mgrid[:h, :w]
    edge = np.minimum.reduce([i, j, w - i - 1, h - j - 1])
    n = (noise(w, h)*10 + noise(w//3, h//3)*9 + noise(11, 9)*10
         + noise(w//2, 4)*5 + noise(4, 4)*6 - 32*np.exp(-edge/10))
    if grain:
        n += noise(w, 6)*16 + noise(w//3, 3)*10
    a = np.asarray(tile) + (n*wear)[:, :, None]
    pixels = np.clip(a, 0, 255).astype(np.uint8)
    atlas.paste(Image.fromarray(np.pad(pixels, ((8, 8), (8, 8), (0, 0)), mode='edge')), (x, y))
    uv[name] = ((x + 8)/SIZE, 1 - (y + h + 8)/SIZE, w/SIZE, h/SIZE)


def bolt(x, y, r=4):
    for dy, size, color in [(2, r + 1, BLACK), (-1, r, '#b5b0a4'), (0, r - 1, RAIL)]:
        d.ellipse((x - size, y - size + dy, x + size, y + size + dy), color)


def hazard(x, y, w, h):
    d.rectangle((x, y, x + w - 1, y + h - 1), AMBER)
    for px in range(x, x + w - h, 2*h):
        d.polygon([(px, y + h - 1), (px + h - 1, y + h - 1), (px + 2*h - 1, y), (px + h, y)], INK)


# Slabs 4 m across. Linear metre ticks keep the old room's scale cues.
paint(496, 496, '#68665f')
d.rectangle((0, 0, 495, 495), outline=INK, width=2)
for i in range(4):
    k = i*124
    for n in range(2):
        d.line((k + 2, 4, k + 2, 18 if not i else 12), IVORY, 3)
        d.line((4, k + 2, 18 if not i else 12, k + 2), IVORY, 3)
for _ in range(300):
    x, y = rng.integers(496, size=2)
    r = int(rng.choice([1, 1, 1, 2, 3]))
    d.ellipse((x, y, x + r, y + r), '#655f52')
finish('slab', 0, 0)

paint(496, 752, '#a39f92')
d.rectangle((0, 560, 495, 751), BLUE)
d.rectangle((0, 564, 495, 575), IVORY)
d.rectangle((0, 728, 495, 751), INK)
for i in (0, 248, 496):
    for j in (0, 188, 376, 564, 752):
        d.line((i, j, i, j + 188), '#464a47', 2)
        d.line((i, j, i + 248, j), '#464a47', 2)
        for a in (i + 35, i + 212):
            for b in (j + 30, j + 158):
                d.ellipse((a - 3, b - 3, a + 3, b + 3), '#525450')
finish('wall', 512, 0, 1.05)

paint(496, 496, '#a87746')
for i in range(0, 496, 62):
    d.rectangle((i, 0, i + 2, 495), '#412f24')
    d.line((i + 3, 0, i + 3, 495), '#dca572', 2)
    for y in (58, 439):
        bolt(i + 30, y, 3)
d.rectangle((0, 64, 495, 114), '#b7692e')
d.rectangle((0, 72, 495, 78), IVORY)
label((72, 151, 238, 221), 'RX-9', INK)
label((74, 229, 239, 247), 'FIELD SERVICE', INK)
label((75, 367, 229, 389), 'LOT   04 - 891', INK)
d.rectangle((300, 136, 429, 266), outline=INK, width=6)
for n in (340, 390):
    d.line((n, 167, n, 233), INK, 10)
    d.polygon([(n, 155), (n - 18, 184), (n + 18, 184)], INK)
d.line((318, 240, 414, 240), INK, 6)
finish('timber', 0, 512, .90, True)

paint(496, 496, '#958d80')
for j in (12, 484):
    for i in (16, 232, 262, 480):
        d.ellipse((i - 3, j - 3, i + 3, j + 3), '#544f42')
d.rectangle((0, 0, 495, 495), outline='#5c574c', width=2)
finish('cast', 1024, 0, 1.12)

paint(240, 496, '#b99161')
for i in range(0, 240, 48):
    d.rectangle((i, 0, i + 2, 495), '#432e21')
    d.line((i + 3, 0, i + 3, 495), '#d2b080', 2)
    for y in (15, 477):
        bolt(i + 24, y, 2)
finish('oak', 1536, 0, .84, True)

paint(240, 240, '#637060')
d.rectangle((10, 10, 229, 229), outline=BLACK, width=5)
d.rectangle((16, 16, 223, 223), outline='#959573', width=3)
d.rectangle((20, 28, 220, 44), '#c57835')
label((47, 105, 154, 143), 'MK 04')
label((47, 153, 176, 164), 'RETURN TO DEPOT')
for i in range(49, 141, 4):
    d.line((i, 170, i, 184), BLACK, int(rng.integers(1, 4)))
finish('case', 1792, 0, .6)

for i, (name, color, brand) in enumerate([('can', '#ae3225', 'TURBO'), ('bottle', '#ddd3a8', 'HOP YARD')]):
    paint(240, 112, color)
    for y in (5, 102):
        d.line((0, y, 240, y), AMBER, 4)
    for x in (0, 120):
        d.polygon([(x + 10, 40), (x + 56, 12), (x + 110, 40), (x + 61, 90)], BLUE if i else '#76201a')
        label((x + 12, 40, x + 109, 67), brand)
        label((x + 33, 77, x + 86, 85), '330 ML', INK if i else IVORY)
    finish(name, 1792, 256 + i*128, .24)

for i, (name, word) in enumerate([
        ('01', 'STEEL'), ('02', 'BREACH'), ('03', 'BALLISTICS'), ('04', 'MOBILITY'),
        ('05', 'WALL RUN'), ('06', 'CONTROL'), ('07', 'LIVE FIRE'), ('08', 'RANGE  7')]):
    paint(496, 112, INK)
    if i < 6:
        d.rectangle((0, 0, 118, 111), AMBER)
        label((22, 18, 98, 93), name, INK)
        label((145, 20, 469, 77), word)
        d.rectangle((145, 89, 469, 92), BLUE)
    else:
        if i == 6:
            d.rectangle((0, 0, 495, 111), '#a43329')
        label((34, 15, 462, 97), word)
    for x in (7, 488):
        for y in (7, 104):
            bolt(x, y, 3)
    finish(name, 1024 + i % 2*512, 512 + i//2*128, .42)

paint(496, 240, BLUE)
for i in range(0, 448, 64):
    color = IVORY if i % 128 else AMBER
    d.polygon([(i + 8, 63), (i + 42, 63), (i + 80, 120), (i + 42, 177), (i + 8, 177), (i + 46, 120)], color)
for y in (16, 218):
    d.line((0, y, 495, y), IVORY, 4)
finish('arrows', 512, 768, .56)

paint(240, 240, BLACK)
for y in range(240):
    f = y/240
    d.line((0, y, 239, y), (int(18 + 33*f), int(40 + 64*f), int(50 + 74*f)))
for i in range(-240, 440, 14):
    d.line((i, 0, i - 120, 240), '#243e4a', 3)
d.rectangle((0, 0, 239, 239), outline=BLACK, width=7)
finish('glass', 0, 1024, .14)

paint(240, 240, INK)
for i in range(16, 225, 12):
    d.rectangle((12, i, 227, i + 9), BLACK)
    d.rectangle((12, i, 227, i + 3), '#667272')
finish('vent', 256, 1024, .34)

paint(496, 112, INK)
hazard(0, 25, 496, 62)
finish('hazard', 512, 1024, .72)

paint(496, 112, '#7f6d54')
for x in range(0, 496, 62):
    d.rectangle((x, 0, x + 3, 111), INK)
    bolt(x + 15, 16)
    bolt(x + 15, 95)
finish('beam', 512, 1152, .82)

# Forged finishes used for narrow pieces. All surfaces share one draw call.
for i, (name, color) in enumerate([
        ('steel', INK), ('rail', RAIL), ('blue', BLUE), ('black', BLACK), ('gold', AMBER),
        ('ivory', IVORY), ('zinc', '#999788'), ('red', '#bc4032'), ('sage', '#647060'),
        ('foil', '#d1cec1'), ('cap', '#a5803e'), ('green', '#1f4631'), ('light', '#fff9e1'),
        ('rust', '#ac5e30'), ('roof', '#696b64'), ('shadow', '#403c34')]):
    paint(112, 112, color)
    finish(name, 128*i, 1280, .48)

paint(496, 496, INK)
for i in range(0, 496, 31):
    d.rectangle((0, i, 495, i + 28), '#415965')
    d.line((0, i + 4, 495, i + 4), '#60757b', 3)
label((74, 136, 235, 282), '07')
label((74, 313, 339, 340), 'RESTRICTED ACCESS')
hazard(0, 434, 496, 31)
finish('shutter', 0, 1408, .67)

# Fixed sheets and destructible wall finishes. The material tints the neutral
# samples per surface. See range/panel.gdshader for the matching tile indices.
for i in range(4):
    paint(240, 240, '#dedede' if i != 3 else '#cdbb97')
    if i in (0, 1):
        for x in range(0, 240, 48 if i else 120):
            d.line((x, 0, x, 239), '#716c65', 2)
            d.line((x + 2, 0, x + 2, 239), '#eeeeee')
            for y in (13, 114, 227):
                bolt(x + 8, y, 2)
    if i == 2:
        d.rectangle((5, 5, 234, 234), outline='#909090', width=2)
        for x in (14, 225):
            for y in (14, 225):
                bolt(x, y, 4)
    if i == 3:
        d.rectangle((10, 10, 229, 229), outline=INK, width=2)
        label((73, 15, 168, 27), 'WITNESS', INK)
        for r in (15, 40, 68, 93):
            d.ellipse((120 - r, 124 - r*.68, 120 + r, 124 + r*.68), outline=INK, width=2)
        d.ellipse((113, 119, 127, 129), '#b0462e')
    finish('sheet' + str(i), 512 + 256*(i % 2), 1408 + 256*(i//2), .68, i == 1)

paint(496, 496, '#958d7c')
for i in range(0, 496, 62):
    d.rectangle((i, 0, i + 6, 495), '#605d53')
    d.rectangle((i + 7, 0, i + 12, 495), '#c4b9a3')
finish('ribs', 1024, 1408, .85)

paint(496, 496, BLUE)
for i in range(0, 496, 62):
    d.rectangle((i, 0, i + 6, 495), INK)
    d.rectangle((i + 7, 0, i + 12, 495), '#567779')
finish('clad', 1536, 1408, .66)

for i, word in enumerate(['1.0 M', '1.5 M', '2.0 M', '25 M']):
    paint(240, 112, BLUE)
    label((26, 24, 216, 90), word)
    finish(word, 1024 + 256*i, 1024, .55)

paint(496, 112, '#837d72')
for i in range(0, 496, 16):
    d.rectangle((i, 10, i + 8, 101), BLACK)
    d.line((i, 10, i, 101), IVORY, 1)
finish('grate', 1024, 1152, .77)

paint(496, 112, INK)
for x in range(0, 496, 31):
    for y in range(0, 112, 16):
        k = x + y % 32
        d.line((k, y + 8, k + 10, y), '#6f7f8a', 4)
        d.line((k + 10, y, k + 20, y + 8), '#475862', 4)
finish('tread', 1536, 1152, .49)
