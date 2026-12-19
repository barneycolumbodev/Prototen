"""Fitted hard-surface passives, including the external interfaces of internal implants.

    python3 raw_assets/augments/passives/service_hardware.py [short code ...]
    python3 tools/parts/gen_parts.py

Runs offline with NumPy and Pillow. See fittings.py for the millimetre jig and
finish.py for the material library. Keep one mesh per bone, no runtime primitives.
"""
from collections import defaultdict
import sys

from finish import PARTS
from fittings import Suit, X, Y, Z, limb, mount, export

SERVICE = 'ab1 cb1 ch2 ds2 er2 fb1 ft1 gp1 hn1 hp4 ir3 lf8 nw4 oc2 sb2 sr3 tg6'.split()


def single(code, mesh, suit):
    def front(bone, x, y, z=0, n=Z, lift=0):
        return mount(mesh, suit, bone, (x, y, z), n, offset=lift)

    if code == 'ch2':  # Magnetic impeller. One exposed port between the shoulder clamps.
        p = front('chest', 30, 1428, 95, Z + .27 * Y, 11)
        p.box(0, 0, -8, 83, 92, 36, 'plate', 16, 3)
        for z, r, h, mat in [(12, 36, 9, 'alloy'), (18, 31, 4, 'brass'), (21, 27, 4, 'seal'),
                              (24, 23, 3, 'lamp'), (27, 20, 5, 'plate'), (31, 13, 4, 'bolt')]:
            p.disk(0, 0, z, r, h, mat, 16)
        for a in range(0, 360, 60):
            p.rotated(a).box(0, 28, 24, 5, 13, 4, 'steel')
        p.bolts(25, -39, 10)
        p.box(0, -38, 11, 28, 10, 3, 'label')

    elif code == 'fb1':  # Soft fuel pouch with a guarded quick-fill port worn below the belt plates.
        p = front('hips', 114, 1099, 82, Z + .57 * X, 14)
        p.box(0, 0, -20, 127, 66, 30, 'seal', 12)
        p.box(0, 0, 0, 155, 77, 28, 'weave', 18, 5)
        p.box(0, 0, 17, 90, 58, 11, 'plate', 13, 2)
        p.box(-17, 6, 23, 46, 22, 3, 'label')
        p.box(-15, -14, 23, 45, 11, 3, 'gauge')
        for s in (-1, 1):
            p.box(s * 54, 0, 9, 17, 78, 22, 'tread', 4)
            p.box(s * 54, -22, 20, 20, 16, 6, 'steel', 2)
            p.box(s * 54, -22, 24, 13, 5, 2, 'seal')
        for z, r, mat in [(24, 18, 'alloy'), (28, 15, 'brass'), (32, 11, 'seal')]:
            p.disk(23, 0, z, r, 5, mat, 10)
        p.box(23, 0, 35, 23, 7, 3, 'stripe', 2)
        p.rod(29, 41, 5, 7, 26, 'alloy')
        p.rod(29, 39, 5, 9, 7, 'brass')
        p.box(29, 56, -4, 23, 12, 32, 'plate', 4)

    elif code == 'er2':  # Bypass taps run off-centre to clear the trunk of the SB-2.
        for s in (-1, 1):
            p = mount(mesh, suit, 'chest', (s * 66, 1342, -110), -Z + s * X * .22, offset=13)
            p.box(0, 0, -6, 27, 152, 33, 'alloy', 7)
            for x in (-8, 8):
                p.rod(x, 0, 11, 4, 139, 'brass')
            for y in (-55, 0, 55):
                p.box(0, y, 13, 39, 39, 16, 'plate', 9, 2)
                p.box(0, y + 4, 22, 24, 14, 4, 'vent')
                p.light(0, y - 9, 22, 17, 4)

    elif code == 'sb2':
        for bone, y, rows in [('spine', 1199, 3), ('chest', 1339, 4)]:
            p = mount(mesh, suit, bone, (0, y, 0), -Z, offset=10)
            p.box(0, 0, -6, 35, rows * 39, 38, 'seal', 9)
            for x in (-19, 19):
                p.rod(x, 0, 11, 5, rows * 40, 'brass')
            for step in range(rows):
                v = (step - (rows - 1) * .5) * 39
                p.box(0, v, 16, 60, 33, 18, 'plate', 8, 2)
                p.box(0, v, 26, 33, 15, 3, 'alloy')
                p.light(0, v, 28, 21, 6)
                p.bolts(22, v, 25, 8)

    elif code == 'tg6':
        # Swept brow processor, exposed heat vanes and a separate aiming diode.
        p = front('head', 0, 1822, 86, Z + .86 * Y, 2)
        p.box(0, 0, -4, 88, 43, 24, 'seal', 10)
        p.box(0, 0, 10, 83, 38, 13, 'plate', 8, 2)
        p.box(-17, 6, 17, 32, 16, 3, 'label')
        p.bolts(32, -13, 17, 6)
        p.light(-17, -8, 18, 25, 3)
        for i in range(6):
            p.box(4 + i * 5, 0, 19, 3, 27 - abs(i - 2) * 2, 7, 'steel')
        for s in (-1, 1):
            p.box(41 * s, 0, 2, 8, 32, 12, 'brass', 2)
            p.disk(s * 40, -10, 13, 6, 11, 'bolt', 8)


def bilateral(code, mesh, suit, s):
    def chest(x, y, z=85, slope=.25, rise=0, lift=0):
        return mount(mesh, suit, 'chest', (x * s, y, z), Z + X * s * slope + rise * Y, offset=lift)

    def arm(f, normal, lift=0):
        return limb(mesh, suit, 'forearm', 'hand', s, f, normal, lift)

    if code == 'ir3':  # Low, wraparound thermal slit and a cooled outer shutter on each side.
        p = mount(mesh, suit, 'head', (s * 39, 1750, 87), Z + s * .61 * X, offset=4)
        p.box(0, 0, -4, 71, 29, 19, 'plate', 7, 2)
        p.box(-s * 7, 0, 6, 48, 21, 6, 'seal', 5)
        p.box(-s * 7, 0, 9, 41, 10, 2, 'lamp', 3)
        p.box(-s * 7, 0, 11, 32, 6, 2, 'glass', 2)
        for k in (-7, 0, 7):
            p.box(25 * s, k, 8, 12, 4, 6, 'steel')
        p.disk(16 * s, -2, 10, 4, 4, 'brass', 8)
        p.disk(16 * s, -2, 13, 3, 3, 'bolt', 8)

    elif code == 'nw4':
        # Flexible panels and interlocking webbing strips over each side of the chest.
        p = chest(71, 1373, 99, .08)
        p.solid([(-56, -56), (12, -85), (56, -51), (58, 39), (29, 70), (-54, 61)]
                if s > 0 else [(-58, 39), (-56, -51), (-12, -85), (56, -56), (54, 61), (-29, 70)],
                (0, 0, 1), 19, 'weave', 4)
        for y in (-41, -11, 19):
            p.box(0, y, 12, 106, 18, 6, 'tread', 3)
            for x in (-36, 0, 36):
                p.box(x, y, 16, 8, 21, 5, 'plate')
        p.box(0, 44, 13, 90, 21, 6, 'plate', 5)
        p.box(-22 * s, 44, 17, 37, 16, 3, 'label')
        p.light(s * 20, 44, 17, 23, 4)
        p = chest(94, 1468, 78, .31, .54)
        p.box(0, 0, 1, 42, 80, 20, 'weave', 7)
        p.box(0, -4, 12, 49, 26, 9, 'steel', 5)
        p.box(0, -3, 16, 35, 14, 5, 'seal')

    elif code == 'ab1':
        # Four interleaved ablative shingles per side, with sacrificial edge strips.
        for i, (x, y, w, h) in enumerate([(56, 1268, 91, 57), (69, 1321, 115, 72),
                                           (79, 1381, 135, 79), (72, 1443, 121, 75)]):
            p = chest(x, y, 90, .21 if i < 2 else .11, .47 if i == 3 else 0, 3 * i).rotated(12 * s)
            p.box(0, 0, -7, w, h, 31, 'alloy', 14)
            p.box(0, 0, 7, w - 4, h - 5, 13, 'plate', 13, 3)
            p.box(0, -h * .36, 14, w - 39, 3, 2, 'stripe')
            p.box(s * (w / 2 - 17), 0, 14, 13, h * .45, 2, 'vent')
            if i == 3:
                p.box(0, 4, 15, 55, 29, 4, 'label')
                p.light(-35 * s, 4, 14, 4, 19)

    elif code == 'hp4':
        # Filter cartridges along the clavicles, canted out from the collar seal.
        p = chest(86, 1504, 51, .45, .65, 9).rotated(-s * 22)
        p.box(0, 0, -8, 83, 48, 40, 'plate', 10, 3)
        p.box(0, 0, 14, 69, 33, 8, 'seal', 5)
        for i in range(6):
            p.box(i * 9 - 23, 0, 19, 5, 23, 8, 'steel', 2)
        p.light(-28 * s, 0, 19, 3, 22)
        p.box(s * 36, 0, 14, 6, 21, 4, 'brass')

    elif code in ('hn1', 'oc2'):
        if s < 0:
            return
        # Low-profile radial artery access. HN-1 metering ampoules vs OC-2 membrane pump.
        p = arm(.34, .43 * X + Z, 5)
        p.box(0, 0, -2, 51, 76, 18, 'plate', 9, 2)
        if code == 'hn1':
            for x in (-11, 11):
                p.rod(x, 0, 10, 9, 59, 'steel')
                p.rod(x, -2, 10, 9.5, 38, 'stripe')
                p.light(x, 0, 19, 4, 25)
                for y in (-25, 25):
                    p.rod(x, y, 10, 10, 6, 'alloy')
            p.box(0, 31, 11, 43, 8, 16, 'alloy')
        else:
            for y in (-16, 16):
                p.disk(0, y, 10, 17, 10, 'steel')
                p.disk(0, y, 17, 13, 6, 'glass')
            for x in (-19, 19):
                p.rod(x, 0, 9, 3, 60, 'brass')
            p.light(0, 0, 19, 29, 4)
        p.bolts(16, -32, 8, 7)

    elif code == 'ds2':
        p = limb(mesh, suit, 'upper_arm', 'forearm', s, .68, s * X - .12 * Z)
        p.box(0, 0, -4, 91, 134, 19, 'seal', 23)
        for j in range(5):
            for i in (-1, 0, 1):
                if (j == 4 and i) or (j == 0 and not i):
                    continue
                y = 30 * (j - 2) + (abs(i) * 15) - 7
                p.disk(27 * i, y, 4, 17, 10, 'steel', 6)
                p.disk(27 * i, y, 10, 15, 5, 'plate' if j != 3 else 'stripe', 6)
        p.light(0, -37, 13, 14, 4)

    elif code == 'cb1':
        p = limb(mesh, suit, 'thigh', 'shin', s, .54, s * .65 * X + Z)
        p.box(0, 0, -11, 66, 194, 34, 'weave', 16, 3)
        p.box(0, 4, 8, 33, 156, 9, 'plate', 12)
        for x in (-22, 22):
            p.rod(x, 0, 6, 4, 151, 'alloy')
        for y in (-76, 76):
            p.box(0, y, 9, 67, 23, 12, 'alloy', 5)
            p.bolts(23, y, 16, 13)
        p.box(0, 33, 13, 26, 54, 3, 'vent')
        p.light(0, -37, 13, 4, 44)

    elif code == 'ft1':
        p = limb(mesh, suit, 'thigh', 'shin', s, .47, Z + X * s * .2)
        p.box(0, 0, -12, 66, 195, 34, 'seal', 22)
        for i in (-1, 0, 1):
            p.rod(i * 16, 0, 8, 7, 167, 'alloy')
            p.box(i * 16, 1, 15, 5, 146, 3, 'stripe' if i else 'lamp')
        for y in (-78, 78):
            p.box(0, y, 11, 67, 33, 20, 'plate', 10, 2)
            p.bolts(21, y, 22, 12)
            p.box(0, y, 22, 26, 12, 3, 'vent')
        for y in (-29, 29):
            p.box(0, y, 15, 59, 10, 7, 'steel')

    elif code == 'gp1':
        p = limb(mesh, suit, 'hand', 'fingers', s, .54, -s * X - .27 * Z)
        p.box(0, 0, -2, 53, 66, 9, 'seal', 10)
        for x in (-12, 12):
            for y in (-19, 0, 19):
                p.box(x, y, 4, 20, 16, 6, 'tread', 4, 1)
        p.light(0, 29, 4, 27, 2)
        # Return over the outside of the glove so the pad is visible at rest.
        p = limb(mesh, suit, 'hand', 'fingers', s, .34, s * X + Z * .65)
        p.box(0, 0, 0, 33, 36, 11, 'plate', 7, 2)
        p.box(0, 0, 6, 26, 15, 3, 'label')

    elif code == 'sr3':
        p = arm(.46, X * s - Z * .95, 5)
        p.box(0, 0, -8, 45, 173, 26, 'seal', 10)
        for x in (-11, 11):
            p.rod(x, 0, 9, 6, 172, 'chrome')
            p.rod(x, 28, 9, 10, 87, 'plate')
            for y in (-13, 62):
                p.rod(x, y, 9, 11, 11, 'brass')
        for y in (-79, 79):
            p.box(0, y, 8, 51, 21, 28, 'plate', 5, 2)
            p.bolts(17, y, 22, 11)
        p.box(0, 30, 18, 45, 33, 9, 'label', 5)
        p.light(0, -79, 23, 14, 5)

    elif code == 'lf8':
        for bone, end in [('thigh', 'shin'), ('shin', 'foot')]:
            high = bone == 'thigh'
            p = limb(mesh, suit, bone, end, s, .53 if high else .43, X * s - Z * .25)
            y = -20 if high else 13
            p.box(0, y, -10, 46, 357, 43, 'alloy', 9, 3)
            p.box(0, y, 15, 43, 225, 21, 'plate', 11, 3)
            for x in (-19, 19):
                p.rod(x, y, 12, 7, 354, 'chrome')
            for v in (-131, 131):
                p.box(0, y + v, 15, 69, 29, 25, 'plate', 7, 3)
                p.bolts(21, y + v, 28, 15)
            p.box(0, y + 33, 26, 28, 107, 3, 'vent')
            p.box(0, y - 66, 26, 33, 27, 3, 'caution')
            # Fork into the outboard knee hub, and an inward clamp at the ankle.
            if not high:
                p.box(0, -148, -20, 51, 56, 77, 'alloy', 12)
                p.box(0, 164, -4, 52, 85, 63, 'alloy', 12)
            if high:
                for z, r, mat in [(11, 51, 'plate'), (25, 44, 'alloy'), (33, 29, 'steel'), (39, 17, 'bolt')]:
                    p.disk(0, -206, z, r, 13 if z <= 25 else 7, mat, 16)
                p.light(0, -169, 32, 24, 5)


def build(codes):
    suit = Suit()
    for code in codes:
        mesh = defaultdict(list)
        name = next(PARTS.glob(code + '_*.tres')).stem
        single(code, mesh, suit)
        for s in (-1, 1):
            bilateral(code, mesh, suit, s)
        export(name, mesh)


if __name__ == '__main__':
    build(sys.argv[1:] or SERVICE)
