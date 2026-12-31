"""What's stencilled on the HK-12: a hull number, a unit mark, the things a
crew has to know before it touches a tank. Masks are R oxide red, G stencil
white, B black."""

import random

import bpy
import numpy as np
from PIL import Image, ImageDraw, ImageFont

# Finish, then the centre and width of the print in that plate's millimetres.
FIELDS = {
    "hull": ("cast", 0, 40, 330),
    "gauge": ("olive", 0, 0, 300),
    "tow": ("olive", 0, 0, 220),
    "breech": ("gun", 0, 0, 260),
}
RED, WHITE, BLACK = (255, 0, 0), (0, 255, 0), (0, 0, 255)


def text(im, x, y, w, h, s, c, font="DejaVuSansMono-Bold.ttf"):
    face = ImageFont.truetype(font, 132)
    t = Image.new("L", (int(face.getlength(s)) + 10, 191))
    ImageDraw.Draw(t).text((0, 0), s, font=face, fill=255)
    t = t.crop(t.getbbox()).resize((int(w), int(h)), Image.Resampling.LANCZOS)
    im.paste(c, (int(x), int(y), int(x) + int(w), int(y) + int(h)), t)


SEG = {"0": "abcdef", "1": "bc", "2": "abged", "3": "abgcd", "4": "fgbc", "7": "abc", "9": "abcfgd"}


def digits(d, x, y, w, h, s, c, gap=0.22, t=0.25):
    """Stencil numerals, painted through a sheet with bridges in it."""
    n = len(s)
    each = w / (n + gap * (n - 1))
    for i, ch in enumerate(s):
        a = x + i * each * (1 + gap)
        k = each * t
        box = {
            "a": (0, 0, each, k), "d": (0, h - k, each, h), "g": (0, h / 2 - k / 2, each, h / 2 + k / 2),
            "f": (0, 0, k, h / 2), "e": (0, h / 2, k, h), "b": (each - k, 0, each, h / 2), "c": (each - k, h / 2, each, h),
        }
        for q in SEG[ch]:
            u, v, uu, vv = box[q]
            d.rectangle((a + u, y + v, a + uu, y + vv), fill=c)
        b = each * 0.045
        d.rectangle((a + each / 2 - b, y - 2, a + each / 2 + b, y + h + 2), fill=(0, 0, 0))


def mask(key):
    im = Image.new("RGB", (1024, 1024))
    d = ImageDraw.Draw(im)
    rng = random.Random(1212)
    if key == "hull":
        digits(d, 300, 330, 420, 300, "12", WHITE)
        text(im, 300, 668, 420, 40, "HK-12 / HVY", WHITE)
        # Kill rings, one a machine
        for i in range(5):
            d.rectangle((300 + i * 62, 742, 300 + i * 62 + rng.randint(36, 42), 772), fill=RED if i < 2 else WHITE)
    elif key == "gauge":
        text(im, 262, 420, 500, 52, "LIFT HERE", WHITE)
        d.polygon([(480, 500), (544, 500), (544, 590), (580, 590), (512, 660), (444, 590), (480, 590)], fill=WHITE)
    elif key == "tow":
        text(im, 262, 440, 500, 56, "11.4 T", WHITE)
        text(im, 262, 520, 500, 44, "TOW POINT", RED)
    elif key == "breech":
        text(im, 230, 430, 560, 60, "20 MM HE-I", WHITE)
        d.rectangle((230, 520, 790, 540), fill=RED)
        text(im, 230, 570, 560, 40, "CLEAR BEFORE SERVICE", WHITE)
    img = bpy.data.images.new("Screen print / " + key, width=im.width, height=im.height, alpha=False)
    img.colorspace_settings.name = "Non-Color"
    img.pixels.foreach_set((np.array(im.convert("RGBA"), dtype=np.float32)[::-1] / 255).ravel())
    img.pack()
    return img
