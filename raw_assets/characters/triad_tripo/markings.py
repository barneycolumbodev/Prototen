"""Generate the shared 1K sheet of worn finishes, hardware and jacket prints."""
from pathlib import Path
import math
import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[3]
OUT = ROOT / "assets/characters/triad_tripo/street_kit.png"
CJK = "/usr/share/fonts/opentype/noto/NotoSerifCJK-Bold.ttc"
MONO = "/usr/share/fonts/truetype/dejavu/DejaVuSansMono-Bold.ttf"
cream, gold, red, ink = "#ffe9ac", "#daa25a", "#dd3728", "#171821"


def label(draw, point, text, size, color=cream, font=MONO):
    f = ImageFont.truetype(font, size, index=3 if font == CJK else 0)
    draw.text(point, text, font=f, anchor="mm", fill=color)


def disk(draw, x, y, r, fill, edge=None, w=2):
    draw.ellipse((x-r, y-r, x+r, y+r), fill, edge, w)


def guardian():
    """A pair of coiling brows, hooked horns, whiskers and flames around a
    central pearl. Draw from the midline to keep the guardian symmetrical."""
    img = Image.new("RGB", (512, 512))
    d = ImageDraw.Draw(img)
    for r, width, c in [(217, 3, gold), (206, 9, red), (194, 2, gold), (145, 4, gold)]:
        disk(d, 256, 246, r, None, c, width)
    for i in range(64):
        a = math.pi*i/32
        d.line([(256+r*math.cos(a), 246+r*math.sin(a)) for r in (188, 166 if i % 4 == 0 else 180)], red, 4)
    for s in (-1, 1):
        def pts(coords):
            return [(256+s*x, y) for x, y in coords]
        def poly(coords, fill):
            d.polygon(pts(coords), fill)
        def line(coords, fill, w):
            d.line(pts(coords), fill, w, joint="curve")
        poly([(0, 160), (60, 120), (122, 176), (174, 216), (121, 307),
              (95, 347), (38, 411), (0, 423)], ink)
        # Antler and inner ridge.
        poly([(44, 161), (110, 81), (124, 22), (128, 92), (105, 132),
              (175, 85), (140, 139), (92, 155), (86, 181)], gold)
        line([(59, 156), (105, 107), (119, 71)], cream, 5)
        poly([(35, 161), (16, 121), (42, 134), (76, 63), (69, 119)], red)
        for i in range(3):
            a, y = 123-12*i, 184+45*i
            poly([(a, y+15), (a+53, y-19), (a+110, y-69), (a+81, y-6), (a+31, y+19),
                  (a+80, y+8), (a+33, y+52), (a+55, y+25), (a-24, y+57)], gold if i != 1 else red)
        # Forehead, eyes and cheek scrolls.
        poly([(0, 150), (56, 167), (110, 153), (148, 175), (110, 181), (50, 221),
              (20, 215), (32, 201), (21, 176)], gold)
        line([(11, 166), (48, 185), (91, 171), (125, 171)], ink, 6)
        poly([(32, 221), (95, 194), (82, 223), (55, 237)], cream)
        disk(d, 256+62*s, 218, 9, red)
        disk(d, 256+62*s, 218, 4, ink)
        line([(40, 245), (86, 232), (113, 196), (132, 197), (105, 252), (78, 261)], gold, 8)
        poly([(0, 206), (23, 230), (64, 246), (78, 284), (41, 309), (0, 290)], red)
        poly([(0, 250), (28, 245), (53, 261), (23, 260), (15, 277), (0, 284)], ink)
        line([(3, 292), (41, 305), (82, 274), (151, 266), (204, 289),
              (233, 280), (243, 262), (219, 273)], cream, 6)
        line([(12, 300), (43, 316), (105, 290), (152, 290), (224, 335)], gold, 4)
        poly([(43, 317), (81, 306), (63, 335), (49, 372), (43, 338)], cream)
        for i in range(3):
            poly([(i*13, 311+i*4), (12+i*13, 315+i*4), (6+i*13, 337+i*2)], gold)
        line([(0, 382), (43, 375), (91, 331), (98, 306)], red, 9)
        poly([(0, 356), (22, 345), (47, 358), (26, 358), (0, 374)], red)
        poly([(0, 389), (39, 384), (94, 354), (51, 401), (64, 407), (23, 429), (0, 465)], gold)
        line([(9, 425), (15, 399), (52, 389)], ink, 5)
        poly([(61, 392), (137, 306), (211, 362), (139, 332), (144, 374), (115, 354)], red)
        line([(87, 401), (148, 388), (184, 399)], gold, 5)
    disk(d, 256, 119, 36, ink, gold, 5)
    disk(d, 256, 119, 24, red, cream, 3)
    disk(d, 249, 111, 7, cream)
    return img


def seal():
    img = Image.new("RGB", (512, 512))
    d = ImageDraw.Draw(img)
    for i in range(10):
        r = 212 - i*6
        d.arc((256-r, 256-r, 256+r, 256+r), 23+i*7, 330+i*3, red, 4)
    d.polygon([(256, 12), (454, 392), (58, 392)], ink, gold, 8)
    d.line([(256, 52), (423, 374), (89, 374), (256, 52)], red, 5)
    label(d, (254, 274), "龍", 182, cream, CJK)
    for s in (-1, 1):
        for j in range(4):
            x, y = 256+165*s, 104+43*j
            d.line([(x+54*s, y-45), (x, y), (x-35*s, y-11)], gold, 7)
    label(d, (256, 439), "九 龍 堂", 44, cream, CJK)
    return img


def swatch(i):
    colors = ("141922 36404a a5aeb0 c48b48 a32320 f3dbab 101a24 ffffff "
              "272431 333339 1a2124 272529 a94825 564b48 a5a9a8 ffffff "
              "931818 211f21 282927 14151a 292425 202128 a22118 3e474a "
              "23262c 1e3044 a62921 141722 302d2e 731e15 dcb15f ffffff").split()
    img = Image.new("RGB", (128, 128), "#"+colors[i])
    d = ImageDraw.Draw(img)
    if i in (1, 5, 13):
        for x, y in [(14, 14), (114, 14), (14, 114), (114, 114)]:
            disk(d, x, y, 5, ink, "#868583", 1)
            d.line((x-2, y+2, x+2, y-2), "#acb0aa", 1)
    if i == 6:
        for y in range(128):
            d.line((0, y, 128, y), (10+int(51*math.exp(-y*.04)), 17+int(65*math.exp(-y*.04)), 23+int(78*math.exp(-y*.04))))
        d.line((8, 28, 114, 20), "#778588", 2)
    if i == 11:
        # The turned shearling facing of the pilots' collar.
        d.rectangle((0, 0, 127, 127), "#b39d7b")
        for x in range(-2, 130, 4):
            for y in range(-2, 130, 6):
                d.arc((x, y+(x%3), x+7, y+8), 32, 247, "#dbc19a", 2)
    if i in (9, 10, 12, 28):
        for j in range(-128, 130, 6):
            d.line((j, 128, j+128, 0), "#1c1c20" if i != 12 else "#773320", 1)
        for x in (13, 115):
            d.line((x, 0, x, 128), "#0d1013", 7)
            for y in range(0, 128, 10):
                d.line((x, y, x, y+6), "#807c6c", 2)
    if i == 16:
        d.rectangle((12, 12, 116, 116), None, gold, 4)
        label(d, (64, 59), "龍", 86, cream, CJK)
    if i == 17:
        label(d, (63, 50), "K-14", 38)
        label(d, (63, 85), "九龍堂", 23, gold, CJK)
        for x in range(20, 111, 4):
            d.line((x, 100, x, 111), cream, 1+x % 3)
    if i == 18:
        for j in range(-40, 130, 28):
            d.polygon([(j, 44), (j+25, 6), (j+40, 6), (j+15, 44)], gold)
        label(d, (64, 76), "危險", 40, cream, CJK)
        label(d, (64, 105), "HIGH VOLT", 14)
    if i == 19:
        for x in range(1, 128, 14):
            h = 104 if x in (15, 99) else 56
            d.polygon([(x, 18), (x+12, 18), (x+10, h), (x+5, h+11), (x+3, h)], cream)
            d.polygon([(x, 118), (x+12, 118), (x+7, 71)], gold)
    if i == 20:
        for j in range(24):
            a = math.tau*j/24
            d.line([(64+r*math.cos(a),64+r*math.sin(a)) for r in (36, 60)], gold, 5)
    if i == 21:
        for y in range(12, 124, 15):
            d.rounded_rectangle((14, y, 114, y+9), 4, "#080a0c")
            d.line((17, y+10, 111, y+10), "#888586", 2)
    if i == 22:
        d.rectangle((13, 8, 115, 120), None, gold, 3)
        label(d, (64, 58), "九龍堂", 32, cream, CJK)
        for y in (22, 96):
            d.line((25, y, 102, y), gold, 3)
    if i == 23:
        d.rounded_rectangle((15, 14, 112, 114), 10, ink, "#939997", 4)
        d.rectangle((24, 42, 104, 82), "#485054")
        for x in (46, 57, 68, 79):
            d.line((x, 49, x, 75), "#171a1d", 5)
    if i == 26:
        for y in range(16, 88, 25):
            d.line([(21, y), (64, y+20), (107, y)], cream, 10)
        label(d, (64, 101), "438", 24)
    if i == 27:
        # Alternating knit ribs, stamped around the watch cap.
        for j in range(0, 128, 7):
            d.line((j, 0, j, 127), "#393e40", 4)
            for y in range(0, 128, 5):
                d.line([(j-2, y), (j, y+3), (j+2, y)], "#50504c")
    if i == 28:
        d.rectangle((18, 19, 110, 96), None, "#726a57", 2)
        d.line((20, 49, 108, 49), ink, 6)
    if i == 30:
        # Staggered holes and raised thread on the load vest. Opaque, so
        # the mesh still reads at distance without alpha testing.
        d.rectangle((0, 0, 127, 127), "#424644")
        for y in range(0, 134, 9):
            for x in range(-6 + (y % 2)*6, 134, 12):
                d.polygon([(x-5,y), (x,y-5), (x+5,y), (x,y+5)], "#06090b")
                d.line([(x-5,y), (x,y+5), (x+5,y)], "#939289")
    if i == 31:
        # Bar-tacked webbing with two lines of contrasting stitching.
        d.rectangle((0, 0, 127, 127), "#333732")
        for y in range(0, 128, 6):
            d.line((0, y, 128, y), "#43473f", 2)
        for y in (20, 106):
            for x in range(0, 128, 8):
                d.line((x, y, x+4, y), "#969483", 3)
        for x in (10, 62, 116):
            d.rectangle((x-4, 6, x+4, 122), "#1b1e1e")
            for y in range(9, 122, 6):
                d.line((x-3, y, x+3, y+3), "#898575", 2)
    return img


def build():
    sheet = Image.new("RGB", (1024, 1024))
    sheet.paste(guardian())
    sheet.paste(seal(), (512, 0))
    for i in range(32):
        sheet.paste(swatch(i), (128*(i%8), 512+128*(i//8)))
    x = np.array(sheet, np.float32)
    rng = np.random.default_rng(438)
    def grain(size):
        return np.array(Image.fromarray(rng.normal(size=(size, size)).astype('f')).resize(sheet.size, Image.BICUBIC))
    noise = grain(1024)
    wear = noise + .76*grain(128) + .43*grain(32)
    x[:512] *= np.clip(1+wear[:512, :, None]*.22, 0, 1)
    x[:512][wear[:512] < -1.8] = 0
    y, u = np.mgrid[:512, :1024] % 128
    edge = np.minimum.reduce([u, y, 127-u, 127-y])
    chips = np.clip(wear[512:] - 2 + 1.9*np.exp(-((edge-8)/4)**2), 0, 1)
    x[512:] += (noise[512:]*7+wear[512:]*4+chips*86)[:, :, None]
    # Two adjacent cells reserved for a continuous cloth sample.
    v, u = np.mgrid[0:128, 0:256]
    weave = 146 + 12*np.cos((v+u)*math.pi/2) + 8*np.sin(u*math.pi*.5)
    weave += wear[-128:, :256]*16 + grain(24)[:128,:256]*14
    x[-128:, :256] = weave[:, :, None]
    Image.fromarray(np.clip(x, 0, 255).astype('uint8')).save(OUT)


if __name__ == "__main__":
    build()
