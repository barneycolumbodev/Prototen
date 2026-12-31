"""Everything a ground crew writes on an aircraft, at the size they write it.
Masks are R warning red, G low-visibility grey, B black."""

import random
import sys
from pathlib import Path

sys.path.append(str(Path(__file__).resolve().parent.parent / "hunter_killer_baseline"))
import importlib.util

# The stencil tools are the ground machine's; only the words differ
_spec = importlib.util.spec_from_file_location("ground_markings", Path(__file__).resolve().parent.parent / "hunter_killer_baseline" / "markings.py")
_g = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(_g)
canvas, text, pack, digits, RED, GREY, BLACK = _g.canvas, _g.text, _g.pack, _g.digits, _g.RED, _g.WHITE, _g.BLACK

# Finish, then the centre and width of the print in that plate's millimetres.
FIELDS = {
    "hatch": ("skin", 62, 47, 92),
    "danger": ("skin", 76, 124, 120),
    "stencil": ("skin", 58, 190, 120),
    "door": ("skin", 104, 230, 400),
    "number": ("skin", 82, 130, 150),
    "fin": ("tail", 6, 300, 240),
    "wing": ("skin", 290, 330, 300),
    "wing_": ("skin", 250, -40, 300),
}


def warn(d, x, y, r):
    """A red triangle, the only bright thing on it."""
    d.polygon([(x - r, y - r * 0.87), (x + r, y - r * 0.87), (x, y + r * 0.87)], fill=RED)
    d.polygon([(x - r * 0.52, y - r * 0.60), (x + r * 0.52, y - r * 0.60), (x, y + r * 0.30)], fill=(0, 0, 0))


def mask(key):
    im, d = canvas()
    rng = random.Random(key)
    kind = key.rstrip("_")
    if kind == "hatch":
        text(im, 180, 380, 640, 64, "EXT PWR", GREY)
        text(im, 180, 470, 640, 46, "115V 400HZ", GREY)
        d.rectangle((180, 560, 820, 572), fill=GREY)
        text(im, 180, 600, 420, 40, "GND CREW ONLY", GREY)
    elif kind == "danger":
        warn(d, 512, 330, 130)
        text(im, 262, 500, 500, 84, "DANGER", RED)
        text(im, 262, 610, 500, 58, "JET INTAKE", GREY)
        d.rectangle((170, 780, 850, 800), fill=RED)
    elif kind == "stencil":
        text(im, 250, 420, 520, 110, "NO STEP", GREY)
        d.rectangle((250, 560, 770, 574), fill=GREY)
    elif kind == "door":
        digits(d, 370, 250, 300, 190, "09F", GREY)
        text(im, 370, 462, 300, 30, "HUNTER-KILLER AIR", GREY)
        text(im, 370, 700, 190, 24, "KEEP CLEAR OF DOOR", RED)
        # Sorties: a small dart each, stencilled on in fives
        for i in range(17):
            x, y = 380 + (i % 6) * 48 + (i % 6 == 5) * 8, 530 + (i // 6) * 46
            d.polygon([(x, y - 14), (x + 5, y), (x + 14, y + 12), (x + 3, y + 8), (x - 3, y + 8), (x - 14, y + 12), (x - 5, y)], fill=GREY)
    elif kind == "number":
        digits(d, 250, 300, 520, 330, "09", GREY)
        text(im, 250, 680, 520, 60, "HK-09F AIR", GREY)
    elif kind == "hot":
        text(im, 220, 420, 580, 150, "HOT", RED)
    elif kind == "fin":
        text(im, 300, 380, 420, 130, "HK", GREY)
        text(im, 300, 530, 420, 60, "31 1209", GREY)
    elif kind == "wing":
        text(im, 300, 460, 300, 46, "NO STEP", GREY)
        for i in range(14):
            d.rectangle((120 + i * 58, 560, 120 + i * 58 + 36, 566), fill=GREY)
    elif kind == "pod":
        warn(d, 512, 380, 60)
        text(im, 330, 470, 364, 60, "ROTOR", RED)
        text(im, 330, 545, 364, 40, "PLANE OF ROTATION", GREY)
        d.rectangle((0, 640, 1024, 660), fill=RED)
    return pack(im, key)
