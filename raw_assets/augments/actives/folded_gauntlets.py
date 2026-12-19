"""Folded BW-6 and MW-7 on the GS-2 forearms. Rebuild with NumPy and Pillow.

    python3 raw_assets/augments/actives/folded_gauntlets.py

The seven blades telescope to clear the support hand on a shouldered weapon.
The separate deployable first-person rigs retain their full travel.
"""
from collections import defaultdict
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'passives'))
from fittings import Suit, X, Z, limb, export
from finish import ROOT

OUT = ROOT / 'assets/augments/actives_body'


def shield(suit):
    mesh = defaultdict(list)
    p = limb(mesh, suit, 'forearm', 'hand', 1, .39, X, 7)
    p.box(0, -8, -3, 65, 130, 20, 'seal', 13)
    p.box(0, 0, 9, 72, 119, 9, 'alloy', 12, 2)
    p.disk(0, 27, 34, 32, 47, 'steel', 16)
    # The top leaf has a chamfered nose, rolled spine and inspection marks.
    for k in range(7):
        length = 216 - k * 4
        span = 62 - k
        edge = [(-span, -length + 21), (-span + 15, -length),
                (span - 15, -length), (span, -length + 21),
                (28, -14), (22, 0), (-22, 0), (-28, -14)]
        p.solid(edge, (0, 31, 16 + 5 * k), 4, 'plate', 1)
    p.disk(0, 27, 56, 29, 4, 'plate', 16)
    p.disk(0, 27, 60, 21, 5, 'brass', 12)
    p.disk(0, 27, 64, 17, 4, 'alloy', 12)
    p.disk(0, 27, 67, 9, 3, 'bolt', 8)
    p.box(0, -70, 50, 24, 136, 6, 'alloy', 7, 1.5)
    p.box(0, -58, 54, 12, 83, 3, 'vent')
    p.box(0, -119, 54, 18, 12, 2, 'label')
    p.bolts(40, -126, 50)
    for side in (-1, 1):
        p.box(side * 26, -80, 49, 6, 70, 2, 'stripe')
    p.light(0, -148, 50, 65, 3)
    export('bw6_fan_shield', mesh, OUT)


def reel(suit):
    mesh = defaultdict(list)
    p = limb(mesh, suit, 'forearm', 'hand', -1, .54, -X - Z * .22, 7)
    p.box(0, 0, -4, 59, 128, 22, 'seal', 13)
    p.box(0, 3, 10, 67, 108, 12, 'plate', 10, 2)
    p.disk(0, 10, 22, 35, 17, 'steel', 16)
    for i in range(4):
        p.disk(0, 10, 31 + 3.5 * i, 29, 3, 'brass', 20)
    p.disk(0, 10, 46, 35, 6, 'alloy', 16)
    p.disk(0, 10, 50, 28, 3, 'plate', 16)
    p.disk(0, 10, 53, 17, 4, 'seal')
    p.disk(0, 10, 56, 12, 4, 'bolt', 8)
    p.bolts(21, 10, 53, 6)
    p.box(0, -53, 23, 41, 77, 19, 'plate', 8, 3)
    p.rod(0, -92, 23, 10, 21, 'steel')
    p.rod(0, -104, 23, 7, 6, 'brass')
    p.box(0, -69, 33, 22, 11, 2, 'label')
    p.light(0, -42, 33, 4, 28)
    export('mw7_monofilament_whip', mesh, OUT)


if __name__ == '__main__':
    gs2 = Suit()
    shield(gs2)
    reel(gs2)
