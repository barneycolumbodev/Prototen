"""W3 field hardware. Rebuild the 11 fitted 256² models with NumPy and Pillow.

    python3 raw_assets/augments/passives/field_hardware.py [short code ...]
"""
from collections import defaultdict
import sys

from finish import PARTS
from fittings import Suit, X, Y, Z, limb, mount, export

FIELD = 'af1 cb4 dt2 fr2 kd4 km1 pc5 ql2 sb4 sr7 sv3'.split()


def torso(mesh, suit, code):
    if code == 'cb4':  # Heat exchanger. A cold fluid line through three cartridges.
        p = mount(mesh, suit, 'spine', (-96, 1157, -69), -Z - X * .42)
        p.box(0, 0, -5, 106, 131, 38, 'plate', 14, 3)
        p.box(0, 0, 14, 91, 103, 5, 'seal', 10)
        for x in (-29, 0, 29):
            p.rod(x, 0, 20, 13, 94, 'steel')
            for y in (-37, 37):
                p.rod(x, y, 19, 15, 13, 'alloy')
                p.rod(x, y, 19, 16, 4, 'brass')
            p.box(x, 0, 33, 11, 51, 3, 'gauge')
        for y in (-50, 50):
            p.box(0, y, 19, 101, 15, 30, 'plate', 5, 2)
            p.bolts(39, y, 35, 9)
        p.box(0, 50, 35, 34, 14, 2, 'label')
        p.light(0, -50, 35, 44, 4)

    elif code == 'km1':
        # Outboard rim bolts, spokes and an inspection glass sit over the dynamo wheel.
        p = mount(mesh, suit, 'spine', (69, 1108, -85), -Z - .1 * X)
        p.box(0, 0, -4, 114, 117, 47, 'plate', 29, 4)
        for z, r, h, mat in [(21, 61, 12, 'alloy'), (29, 55, 8, 'plate'), (35, 45, 7, 'seal'),
                              (40, 39, 4, 'brass'), (43, 34, 4, 'lamp'), (46, 31, 5, 'alloy'),
                              (51, 19, 7, 'steel'), (56, 14, 5, 'glass')]:
            p.disk(0, 0, z, r, h, mat, 24)
        for a in range(0, 360, 45):
            p.rotated(a).box(0, 27, 48, 6, 25, 6, 'plate')
            p.rotated(a).box(0, 50, 34, 9, 9, 3, 'bolt')

    elif code == 'sr7':
        p = mount(mesh, suit, 'chest', (-93, 1407, 94), Z - .15 * X + .19 * Y, offset=16)
        p.box(0, 0, -7, 93, 103, 39, 'plate', 13, 3)
        for x in (-26, 0, 26):
            p.rod(x, 0, 18, 11, 76, 'steel')
            p.rod(x, 0, 18, 12, 44, 'stripe')
            p.light(x, -1, 30, 4, 28)
            for y in (-31, 31):
                p.rod(x, y, 18, 13, 8, 'alloy')
        for y in (-40, 40):
            p.box(0, y, 16, 84, 16, 30, 'plate', 5, 2)
            p.bolts(32, y, 32)
        p.box(0, 40, 32, 33, 14, 3, 'label')
        p.box(0, -40, 32, 39, 9, 3, 'caution')

    elif code == 'pc5':
        # Clear the fuel pouch at the hip and the holster above.
        p = mount(mesh, suit, 'spine', (-34, 1104, 90), Z - .15 * X, offset=6)
        p.box(0, 0, -2, 142, 93, 38, 'plate', 12, 4)
        p.box(0, 0, 16, 103, 81, 6, 'seal', 5)
        for i in range(-3, 4):
            p.box(0, i * 11, 25, 101, 6, 18, 'brass', 2)
            p.box(0, i * 11, 34, 87, 4, 3, 'steel')
        for x in (-55, 55):
            p.box(x, 0, 23, 21, 91, 30, 'plate', 6, 2)
            p.box(x, 7, 39, 12, 46, 3, 'gauge')
        p.bolts(55, -31, 39, 13)


def paired(mesh, suit, code, s):
    if code == 'sv3':  # Offset knurled focus turret and lamp behind a guard rail.
        p = mount(mesh, suit, 'head', (s * 47, 1775, 83), Z + s * X * .44)
        p.box(0, 0, -2, 62, 48, 29, 'plate', 8, 2)
        for z, r, mat in [(14, 22, 'alloy'), (19, 21, 'brass'), (24, 20, 'plate'),
                          (29, 18, 'seal'), (34, 16, 'steel'), (37, 14, 'glass')]:
            p.disk(0, 0, z, r, 6, mat, 16)
        p.light(s * 25, 0, 14, 3, 26)
        p.box(-s * 24, 0, 14, 6, 32, 5, 'vent')

    elif code == 'dt2':
        p = mount(mesh, suit, 'chest', (s * 90, 1510, -91), -Z + s * X * .24, offset=21)
        p.box(0, 0, -7, 64, 93, 47, 'plate', 11, 3)
        for x, length in ((-16 * s, 118), (16 * s, 72)):
            p.rod(x, 0, 21, 13, 66, 'alloy')
            p.rod(x, 31, 21, 14, 9, 'brass')
            p.rod(x, 35 + length / 2, 21, 4, length, 'steel')
            p.rod(x, 32 + length, 21, 6, 15, 'lamp')
            for i in range(3):
                p.rod(x, i * 10 - 24, 21, 14, 5, 'seal')
        p.box(0, -34, 24, 58, 17, 22, 'label', 4)

    elif code == 'af1':
        p = mount(mesh, suit, 'chest', (s * 112, 1385, 98), Z + s * X * .57)
        p.box(0, 0, -10, 84, 181, 45, 'weave', 15)
        for j in range(5):
            y = j * 31 - 62
            w = 73 + 8 * j
            p.box(0, y, 14, w, 37, 17, 'plate', 9, 3)
            p.box(0, y + 11, 23, w - 12, 5, 4, 'steel')
            p.bolts(w / 2 - 11, y - 6, 23, 9)
            if j == 4:
                p.box(0, y - 3, 23, 44, 19, 3, 'label')
            elif j == 0:
                p.light(0, y - 3, 23, 26, 4)
            else:
                p.box(0, y - 3, 23, w - 41, 13, 3, 'vent')

    elif code == 'kd4':
        p = limb(mesh, suit, 'shin', 'foot', s, .045, s * X + .43 * Z)
        p.box(0, -15, -6, 66, 114, 36, 'plate', 17, 3)
        for z, r, h, mat in [(12, 48, 16, 'alloy'), (22, 43, 7, 'plate'), (27, 33, 4, 'steel'),
                             (30, 30, 4, 'seal'), (33, 25, 3, 'lamp'), (37, 20, 6, 'brass'),
                             (41, 14, 4, 'bolt')]:
            p.disk(0, 0, z, r, h, mat, 16)
        for a in range(0, 360, 45):
            p.rotated(a).box(0, 38, 26, 9, 9, 3, 'bolt')
        p.box(0, -56, 13, 39, 17, 4, 'label')

    elif code == 'fr2':
        p = limb(mesh, suit, 'thigh', 'shin', s, .55, s * X - .46 * Z)
        p.box(0, 0, -9, 54, 280, 38, 'alloy', 10)
        for x in (-26, 26):
            p.rod(x, 0, 9, 7, 267, 'steel')
            for y in (-108, 108):
                p.rod(x, y, 10, 10, 35, 'brass')
        for i in range(-5, 6):
            p.box(0, 21 * i, 13, 43, 13, 12, 'plate', 4)
            p.box(0, 21 * i, 20, 26, 5, 3, 'lamp' if i == 5 else 'alloy')
        for y in (-130, 130):
            p.box(0, y, 11, 69, 21, 22, 'plate', 6, 2)
            p.bolts(22, y, 23, 11)

    elif code == 'ql2':
        p = limb(mesh, suit, 'forearm', 'hand', s, .73, s * X + .36 * Z)
        p.box(0, 0, -3, 69, 109, 29, 'plate', 11, 3)
        for x in (-25, 25):
            p.rod(x, 0, 11, 6, 91, 'steel')
            p.rod(x, 23, 11, 8, 31, 'alloy')
        for j in range(-3, 4):
            p.box(0, 11 * j, 14, 34, 8, 9, 'brass')
            p.box(-6, 11 * j, 19, 13, 4, 2, 'lamp' if j > 0 else 'seal')
        p.box(0, -42, 14, 37, 13, 7, 'label')

    elif code == 'sb4':
        p = limb(mesh, suit, 'hand', 'fingers', s, .5, -s * X - .25 * Z)
        p.box(0, 0, 1, 52, 62, 9, 'plate', 8, 1)
        for x in (-15, 0, 15):
            for y in (-17, 0, 17):
                p.disk(x, y, 6, 7, 4, 'brass', 8)
                p.disk(x, y, 9, 5.5, 4, 'tread', 8)
        p.light(0, 27, 6, 22, 2)
        # Attenuator index at the heel, visible with the hand closed.
        p = limb(mesh, suit, 'hand', 'fingers', s, .22, s * X - .78 * Z)
        p.box(0, 0, -1, 39, 26, 13, 'plate', 7, 2)
        p.box(0, 0, 6, 28, 13, 3, 'gauge')


def build(codes):
    suit = Suit()
    for code in codes:
        mesh = defaultdict(list)
        name = next(PARTS.glob(code + '_*.tres')).stem
        torso(mesh, suit, code)
        for s in (-1, 1):
            paired(mesh, suit, code, s)
        export(name, mesh)


if __name__ == '__main__':
    build(sys.argv[1:] or FIELD)
