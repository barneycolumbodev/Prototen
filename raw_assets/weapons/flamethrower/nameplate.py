"""Draws the maker's plate (nameplate.png, 41 x 20.6 mm) for build.py (system Python: Pillow, fontTools).

The plate's layout follows the photo (black enamel, a light border with a screw in each corner, a
crest and an inspector's stamp, four lines of text). The words are generic: "projector, type 1-1",
"serial number", "date of manufacture", "handle with care"; no maker's name.
"""
import os
import sys

from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "..", "_lib"))
import cjk  # noqa: E402

W, H = 820, 412
F = cjk.FontSet("sans")
im = Image.new("RGB", (W, H), (176, 170, 150))
d = ImageDraw.Draw(im)
d.rounded_rectangle((16, 16, W - 17, H - 17), 26, fill=(14, 14, 15))
LIGHT = (196, 190, 172)
for x in (52, W - 53):
    for y in (52, H - 53):
        d.ellipse((x - 34, y - 34, x + 34, y + 34), fill=(176, 170, 150))
        d.ellipse((x - 21, y - 21, x + 21, y + 21), fill=(120, 116, 104))
        d.line((x - 15, y - 15, x + 15, y + 15), fill=(40, 40, 38), width=6)
# A plain five-lobed crest, and the inspector's stamp.
import math  # noqa: E402
for k in range(5):
    a = math.radians(-90 + 72 * k)
    x, y = 310 + 21 * math.cos(a), 74 + 21 * math.sin(a)
    d.ellipse((x - 15, y - 15, x + 15, y + 15), outline=LIGHT, width=5)
d.ellipse((600, 34, 672, 106), fill=(188, 184, 170))


def row(y, text, size=52, x=112):
    F.draw(d, (x, y), text, size, LIGHT, tracking=0.12)


row(126, "放射機", 58)
d.text((342, 108), "1 - 1", font=F.font("1", 60), fill=LIGHT)
row(126, "型", 58, x=498)
for y, label, value in ((198, "製造番號", "0 4 1 7"), (262, "製造年月", "5 2 . 1 0")):
    row(y, label, 50)
    d.rectangle((352, y - 2, 700, y + 54), fill=(188, 184, 170))
    d.text((390, y - 22), value, font=F.font("1", 54), fill=(60, 58, 52))
row(330, "嚴禁煙火", 46, x=150)
d.text((390, 312), "40-3260-0417", font=F.font("1", 46), fill=LIGHT)
im.save(os.path.join(HERE, "nameplate.png"))
print("nameplate.png written")
