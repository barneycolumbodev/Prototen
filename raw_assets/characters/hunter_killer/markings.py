"""Three paint masks (oxide, stencil, rubber print) in each packed image."""

import random

import bpy
import numpy as np
from PIL import Image, ImageDraw, ImageFont

# Projection centre in the part pivot frame, square width, projection plane.
FIELDS = {
    "unit": (245, 340, 220, "XZ"),
    "insignia": (-249, 349, 208, "XZ"),
    "hazard": (42, 0, 540, "XZ"),
    "division": (-20, 25, 222, "XZ"),
    "brow": (34, 148, 173, "XZ"),
    "gauntlet": (-39, -101, 187, "XZ"),
    "thigh": (-14, -162, 161, "XZ"),
    "shin": (34, -248, 210, "XZ"),
    "mantle": (0, 17, 270, "YZ"),
    "vambrace": (1, -197, 240, "YZ"),
}


def mask(key):
    im = Image.new("RGB", (1024, 1024))
    d = ImageDraw.Draw(im)
    red, white, black, none = (255, 0, 0), (0, 255, 0), (0, 0, 255), (0, 0, 0)
    rng = random.Random(908)

    def rect(x, y, w, h, c=white):
        d.rectangle((x, y, x + w, y + h), fill=c)

    def poly(pts, c=white):
        d.polygon(pts, fill=c)

    def text(x, y, w, h, s, c=white):
        font = ImageFont.truetype("DejaVuSansMono-Bold.ttf", 132)
        t = Image.new("L", (int(font.getlength(s)) + 10, 191))
        ImageDraw.Draw(t).text((0, 0), s, font=font, fill=255)
        t = t.crop(t.getbbox()).resize((int(w), int(h)), Image.Resampling.LANCZOS)
        im.paste(c, (x, y, x + w, y + h), t)

    def code(x, y, w, h, c=white):
        n = x
        while n < x + w - 7:
            k = rng.choice([2, 4, 4, 7, 10])
            rect(n, y, k, h, c)
            n += k + rng.choice([3, 4, 7])

    def stencil(x, y, w, h, c=white):
        # Stencil nine with broken counter and chamfered corners
        for i in [0, 1]:

            def panel(pts, clr=c, i=i):
                poly([(x + (u + i * 1.14) * w / 2.14, y + v * h) for u, v in pts], clr)

            panel([(0.2, 0), (0.8, 0), (1, 0.14), (1, 0.86), (0.8, 1), (0.2, 1), (0, 0.86), (0, 0.14)])
            if i:
                panel([(-0.1, 0.6), (0.71, 0.6), (0.71, 0.78), (0.65, 0.82), (-0.1, 0.82)], none)
            panel(
                [
                    (0.33, 0.18),
                    (0.67, 0.18),
                    (0.71, 0.22),
                    (0.71, 0.39 if i else 0.78),
                    (0.67, 0.43 if i else 0.82),
                    (0.33, 0.43 if i else 0.82),
                    (0.29, 0.39 if i else 0.78),
                    (0.29, 0.22),
                ],
                none,
            )
            panel([(0.464, 0), (0.533, 0), (0.533, 1), (0.464, 1)], none)

    def insignia(x, y, s, c):
        def design(pts):
            poly([(x + u * s, y + v * s) for u, v in pts], c)

        for i in [-1, 1]:
            design(
                [
                    (0, 0.55),
                    (0.5 * i, -0.18),
                    (0.5 * i, -0.5),
                    (0.19 * i, -0.15),
                    (0.19 * i, 0.01),
                    (0, 0.275),
                ]
            )
        design([(0, -0.52), (-0.12, -0.37), (-0.12, -0.03), (0, 0.14), (0.12, -0.03), (0.12, -0.37)])

    def slashes(x, y, w, h, n, c):
        for j in range(n):
            a = x + j * w
            poly([(a, y), (a + 0.57 * w, y), (a + 0.26 * w, y + h), (a - 0.31 * w, y + h)], c)

    if key == "unit":
        stencil(133, 231, 640, 447)
        rect(134, 725, 644, 9)
        text(140, 767, 269, 42, "HK // 09")
        code(484, 768, 285, 40)
        rect(132, 166, 131, 21, red)
        rect(284, 166, 489, 21, black)
    elif key == "insignia":
        insignia(504, 420, 464, white)
        text(308, 732, 396, 36, "RESTRICTED")
        rect(280, 799, 450, 16, red)
        rect(280, 196, 37, 11)
        rect(697, 196, 37, 11)
    elif key == "hazard":
        poly([(290, 0), (469, 0), (756, 1024), (577, 1024)], red)
        poly([(242, 0), (267, 0), (554, 1024), (529, 1024)], white)
        text(415, 422, 110, 28, "HK-09", black)
    elif key == "division":
        rect(215, 312, 352, 10)
        rect(215, 337, 95, 12, red)
        text(215, 384, 345, 63, "TX / 4")
        text(215, 478, 329, 30, "DANGER   096")
        code(217, 530, 349, 104)
        rect(216, 665, 352, 8)
    elif key == "brow":
        rect(128, 450, 31, 34, red)
        text(188, 449, 286, 36, "OPTIC // 09")
        code(657, 450, 203, 38)
        rect(125, 521, 734, 7, black)
        rect(485, 562, 29, 105, white)
        rect(447, 606, 105, 18)
        rect(487, 603, 24, 24, none)
    elif key == "gauntlet":
        slashes(-21, 499, 194, 161, 7, red)
        rect(0, 686, 1024, 13, black)
    elif key == "thigh":
        rect(288, 488, 395, 8, white)
        text(296, 532, 272, 45, "LIFT")
        rect(622, 532, 61, 43, red)
        code(297, 619, 388, 100)
    elif key == "shin":
        slashes(-30, 431, 172, 161, 8, white)
        rect(0, 394, 1024, 18, red)
    elif key == "mantle":
        text(284, 195, 386, 113, "HK")
        text(284, 342, 389, 28, "SERIES / 09")
    elif key == "vambrace":
        slashes(12, 311, 145, 318, 8, red)
    img = bpy.data.images.new("Screen print / " + key, width=1024, height=1024, alpha=False)
    img.colorspace_settings.name = "Non-Color"
    img.pixels.foreach_set((np.array(im.convert("RGBA"), dtype=np.float32)[::-1] / 255).ravel())
    img.pack()
    return img
