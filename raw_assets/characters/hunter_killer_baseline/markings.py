"""What's on HK-09: a number, and a tally someone keeps with a scriber.
Masks are R oxide red, G stencil white, B black."""

import random

import bpy
import numpy as np
from PIL import Image, ImageDraw, ImageFont

# Finish, then the centre and width of the print in that plate's millimetres.
FIELDS = {
    "unit": ("plate", 150, 2206, 210),
    "tally": ("plate", 150, 2210, 210),
    "shoulder": ("plate", 0, 110, 330),
    "thigh": ("plate", 26, -210, 200),
    "breech": ("plate", 30, 0, 160),
    "struck": ("bareplate", -132, 27, 88),
    "strucker": ("bareplate", 132, 27, 88),
}


def canvas(size=1024):
    im = Image.new("RGB", (size, size))
    return im, ImageDraw.Draw(im)


def text(im, x, y, w, h, s, c, font="DejaVuSansMono-Bold.ttf"):
    face = ImageFont.truetype(font, 132)
    t = Image.new("L", (int(face.getlength(s)) + 10, 191))
    ImageDraw.Draw(t).text((0, 0), s, font=face, fill=255)
    t = t.crop(t.getbbox()).resize((int(w), int(h)), Image.Resampling.LANCZOS)
    im.paste(c, (int(x), int(y), int(x) + int(w), int(y) + int(h)), t)


def pack(im, key):
    img = bpy.data.images.new("Screen print / " + key, width=im.width, height=im.height, alpha=False)
    img.colorspace_settings.name = "Non-Color"
    img.pixels.foreach_set((np.array(im.convert("RGBA"), dtype=np.float32)[::-1] / 255).ravel())
    img.pack()
    return img


RED, WHITE, BLACK = (255, 0, 0), (0, 255, 0), (0, 0, 255)


def digits(d, x, y, w, h, s, c, gap=0.16, t=0.22):
    """Stencil numerals with their bridges."""
    n = len(s)
    each = w / (n + gap * (n - 1))
    for i, ch in enumerate(s):
        a = x + i * each * (1 + gap)
        k = each * t
        seg = {"0": "abcdef", "9": "abcfgd", "1": "bc", "2": "abged", "F": "aefg", "5": "afgcd", "7": "abc"}[ch]
        r = {
            "a": (0, 0, each, k), "d": (0, h - k, each, h), "g": (0, h / 2 - k / 2, each, h / 2 + k / 2),
            "f": (0, 0, k, h / 2), "e": (0, h / 2, k, h), "b": (each - k, 0, each, h / 2), "c": (each - k, h / 2, each, h),
        }
        for q in seg:
            u, v, uu, vv = r[q]
            d.rectangle((a + u, y + v, a + uu, y + vv), fill=c)
        b = each * 0.05
        d.rectangle((a + each / 2 - b, y - 2, a + each / 2 + b, y + h + 2), fill=(0, 0, 0))


def mask(key):
    im, d = canvas()
    rng = random.Random(909)
    if key == "unit":
        digits(d, 400, 380, 250, 200, "09", WHITE)
        text(im, 400, 606, 250, 28, "HK-09 / GND", WHITE)
        d.rectangle((400, 650, 520, 662), fill=RED)
    elif key == "shoulder":
        # One broad stroke of oxide red, half worn off: whose it is
        d.polygon([(150, 0), (300, 0), (300, 1024), (150, 1024)], fill=RED)
        d.polygon([(318, 0), (330, 0), (330, 1024), (318, 1024)], fill=WHITE)
        text(im, 640, 560, 190, 32, "HK-09", WHITE)
    elif key == "thigh":
        text(im, 520, 470, 240, 30, "KEEP CLEAR", WHITE)
        d.rectangle((520, 512, 760, 520), fill=RED)
    elif key == "breech":
        text(im, 512, 440, 560, 74, "HIGH ENERGY", WHITE)
        text(im, 512, 560, 560, 44, "DISCHARGE BEFORE SERVICE", RED)
    elif key in ("struck", "strucker"):
        # One blow of the hammer a figure: no two sit straight
        cjk = "/usr/share/fonts/truetype/wqy/wqy-zenhei.ttc"
        for i, (ch, x, y, h, font) in enumerate([("3", 90, 350, 300, 0), ("1", 270, 330, 300, 0), ("昆", 520, 400, 200, cjk), ("明", 750, 385, 200, cjk)] if key == "struck" else [("试", 90, 345, 290, cjk), ("K", 480, 400, 200, 0), ("-", 600, 410, 200, 0), ("4", 700, 385, 200, 0), ("0", 830, 405, 200, 0)]):
            face = ImageFont.truetype(font or "DejaVuSansMono-Bold.ttf", h)
            tile = Image.new("L", (h * 2, h * 2))
            ImageDraw.Draw(tile).text((h // 2, h // 3), ch, font=face, fill=255)
            tile = tile.rotate((i * 53 % 9) - 4, Image.Resampling.BICUBIC)
            im.paste(BLACK, (x - h // 2, y - h // 3), tile)
    elif key == "tally":
        # Fives, scratched by hand. Nobody has ever wiped them off
        x, y = 330, 330
        for row in range(3):
            for five in range(4 if row < 2 else 2):
                a = x + five * 112 + rng.uniform(-6, 6)
                for i in range(4 if (row, five) != (2, 1) else 3):
                    q = a + i * 19 + rng.uniform(-3, 3)
                    t, b = y + row * 126 + rng.uniform(-8, 6), y + row * 126 + 84 + rng.uniform(-6, 9)
                    d.line((q + rng.uniform(-4, 4), t, q + rng.uniform(-4, 4), b), fill=WHITE, width=rng.choice([4, 5, 6]))
                if (row, five) != (2, 1):
                    d.line((a - 14, y + row * 126 + 66 + rng.uniform(-6, 6), a + 74, y + row * 126 + 14 + rng.uniform(-6, 6)), fill=WHITE, width=5)
    return pack(im, key)
