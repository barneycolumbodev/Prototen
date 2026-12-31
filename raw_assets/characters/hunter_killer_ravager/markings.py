"""Paint masks for the HK Mk 50: R oxide red, G stencil white, B black."""

import random

import bpy
import numpy as np
from PIL import Image, ImageDraw, ImageFont

# Plate, then the centre and the width of the print in that plate's own millimetres.
FIELDS = {
    "unit": ("ablator", 214, 1928, 206),
    "insignia": ("ablator", -214, 1926, 190),
    "stripe": ("ablator", 10, 30, 420),
    "shoulder": ("ablator", -10, 30, 420),
    "vambrace": ("ablator", 40, -300, 300),
    "thigh": ("ablator", 50, -215, 230),
}


def mask(key):
    im = Image.new("RGB", (1024, 1024))
    d = ImageDraw.Draw(im)
    red, white, black = (255, 0, 0), (0, 255, 0), (0, 0, 255)
    rng = random.Random(1050)

    def rect(x, y, w, h, c=white):
        d.rectangle((x, y, x + w, y + h), fill=c)

    def poly(pts, c=white):
        d.polygon(pts, fill=c)

    def text(x, y, w, h, s, c=white):
        font = ImageFont.truetype("DejaVuSansMono-Bold.ttf", 132)
        t = Image.new("L", (int(font.getlength(s)) + 10, 191))
        ImageDraw.Draw(t).text((0, 0), s, font=font, fill=255)
        t = t.crop(t.getbbox()).resize((int(w), int(h)), Image.Resampling.LANCZOS)
        im.paste(c, (x, y, x + int(w), y + int(h)), t)

    def code(x, y, w, h, c=white):
        n = x
        while n < x + w - 7:
            k = rng.choice([2, 4, 4, 7, 10])
            rect(n, y, k, h, c)
            n += k + rng.choice([3, 4, 7])

    def stencil(x, y, w, h):
        # A stencil fifty, its loops held by bridges
        def panel(pts, c=white):
            poly([(x + u * w, y + v * h) for u, v in pts], c)

        panel([(0.0, 0), (0.44, 0), (0.44, 0.18), (0.17, 0.18), (0.17, 0.36), (0.36, 0.36), (0.45, 0.46), (0.45, 0.88), (0.36, 1), (0.05, 1), (0.0, 0.92), (0.0, 0.76), (0.17, 0.76), (0.17, 0.82), (0.29, 0.82), (0.29, 0.54), (0.0, 0.54)])
        panel([(0.62, 0), (0.93, 0), (1, 0.1), (1, 0.9), (0.93, 1), (0.62, 1), (0.55, 0.9), (0.55, 0.1)])
        panel([(0.72, 0.18), (0.83, 0.18), (0.83, 0.82), (0.72, 0.82)], (0, 0, 0))
        panel([(0.21, -0.01), (0.245, -0.01), (0.245, 1.01), (0.21, 1.01)], (0, 0, 0))
        panel([(0.758, -0.01), (0.792, -0.01), (0.792, 1.01), (0.758, 1.01)], (0, 0, 0))

    def insignia(x, y, s, c):
        def design(pts):
            poly([(x + u * s, y + v * s) for u, v in pts], c)

        for i in [-1, 1]:
            design([(0, 0.55), (0.5 * i, -0.18), (0.5 * i, -0.5), (0.19 * i, -0.15), (0.19 * i, 0.01), (0, 0.275)])
        design([(0, -0.52), (-0.12, -0.37), (-0.12, -0.03), (0, 0.14), (0.12, -0.03), (0.12, -0.37)])

    def claws(x, y, w, h, n, c):
        # Three ragged strokes, wider in the middle: what its handlers paint on
        for i in range(n):
            a = x + i * w * 1.5
            left, right = [], []
            for j in range(15):
                t = j / 14
                half = w * 0.5 * (0.12 + 0.88 * (4 * t * (1 - t)) ** 0.7) * rng.uniform(0.86, 1.1)
                cx = a + (t - 0.5) * h * 0.24
                left.append((cx - half, y + t * h))
                right.append((cx + half, y + t * h))
            poly(left + right[::-1], c)

    if key == "unit":
        stencil(200, 236, 620, 438)
        rect(200, 716, 620, 9)
        text(200, 756, 300, 42, "HK MK.50")
        code(560, 756, 258, 42)
        rect(200, 176, 131, 21, red)
    elif key == "insignia":
        insignia(512, 420, 430, white)
        text(330, 724, 364, 36, "RAVAGER")
        rect(330, 786, 364, 15, red)
    elif key == "stripe":
        poly([(430, 0), (570, 0), (640, 1024), (500, 1024)], red)
        poly([(396, 0), (412, 0), (482, 1024), (466, 1024)], white)
        text(604, 470, 118, 30, "MK.50", white)
    elif key == "shoulder":
        claws(420, 330, 46, 330, 3, white)
    elif key == "vambrace":
        text(330, 440, 330, 44, "KEEP CLEAR")
        rect(330, 506, 330, 12, red)
        code(330, 540, 330, 50)
    elif key == "thigh":
        rect(300, 420, 330, 9, white)
        text(300, 456, 236, 44, "LIFT")
        rect(560, 456, 70, 44, red)
        code(300, 530, 330, 78)
    img = bpy.data.images.new("Screen print / " + key, width=1024, height=1024, alpha=False)
    img.colorspace_settings.name = "Non-Color"
    img.pixels.foreach_set((np.array(im.convert("RGBA"), dtype=np.float32)[::-1] / 255).ravel())
    img.pack()
    return img
