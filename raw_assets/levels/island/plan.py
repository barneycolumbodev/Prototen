"""Deep Water: the island's site plan and its ground (Blender axes: +x east, +y north, metres; sea level z = 0).

  y=60          ── pier ── speedboat
  y=43   boathouse │      cabana 1   cabana 2   cabana 3      granite outcrop
         drive ────┘ ─────── north path ───────────────────  TRAP DOOR (tunnel)
  y=29  palms   ┌────────────── THE HOUSE ─────────────┐
         sundial│ bedrooms, watch passage              │    service yard: staff
  y=14  roundel═╡ hall   courtyard, lotus pool   study ╞═══ quarters, generator,
  y=0    hedges │ karaoke   great room   bar, kitchen  │    containers, tanks
         garden └──── loggia ── roof terrace over ─────┘
  y=-12  path        pool terrace, bar, DJ desk            helipad
  y=-25 PAVILION        beach cove, beach bar, dinghy       rocks
  y=-37  cliff, ledge path underneath
       x=-55                  x=0                          x=50
"""
import math

import numpy as np

from jkit import Noise2, smoothstep

SUN_AZ, SUN_EL = 145.0, 44.0
_a, _e = math.radians(SUN_AZ), math.radians(SUN_EL)
TO_SUN = np.array([math.sin(_a) * math.cos(_e), math.cos(_a) * math.cos(_e), math.sin(_e)])
HM = 66  # the ground collider: 1 m grid, +-66 m

HOUSE_Z, POOL_Z, YARD_Z, PAV_Z, HELI_Z, DRIVE_Z, CAB_Z, BOAT_Z, HATCH_Z = 4.0, 3.0, 3.05, 6.0, 3.05, 3.6, 1.75, 1.15, 2.65
HOUSE = (-15.0, 0.0, 15.0, 29.0)
PAV = (-43.0, -25.0)
CABANAS = [(-13.0, 41.0), (2.0, 43.5), (17.0, 41.0)]
HELI = (36.0, -13.0)
SUNDIAL = (-25.5, 14.5)
POOL = (-8.0, -15.5, 8.0, -8.5)
PIT = (35.0, 30.0, 37.0, 40.0)  # the trap door's ramp and tunnel mouth, x0 y0 x1 y1

N1 = Noise2(31, 21.0, 3)
N2 = Noise2(32, 4.5, 2)
N3 = Noise2(33, 11.0, 3)


def _bump(th, at, w):
    d = np.angle(np.exp(1j * (th - math.radians(at))))
    return np.exp(-(d / math.radians(w)) ** 2)


def coast(th):
    """Distance from the middle to the waterline in direction th (radians, from +x)."""
    a, b = 62.0, 52.0
    r = a * b / np.sqrt((b * np.cos(th)) ** 2 + (a * np.sin(th)) ** 2)
    r = r + 13.5 * _bump(th, 210.0, 21) - 3.5 * _bump(th, 286, 17) + 3.0 * _bump(th, 40, 16)
    return r + 0.9 * np.sin(3 * th + 1) + 0.8 * np.sin(5 * th + 2.2) + 0.55 * np.sin(11 * th) + 0.3 * np.sin(23 * th + 1)


def shore(x, y):
    """Metres inside the waterline (negative at sea)."""
    x, y = np.asarray(x, float), np.asarray(y, float)
    return (coast(np.arctan2(y, x)) - np.hypot(x, y)) * 0.93


# rect, height, falloff (m)
PADS = [((-18.0, -3.4, 18.0, 31.5), HOUSE_Z - 0.12, 5.0), ((-18.5, -19.0, 18.5, -4.6), POOL_Z - 0.12, 1.2),
        ((-55.0, -37.0, -31.5, -13.5), PAV_Z - 0.12, 2.6), ((22.0, 3.0, 46.5, 28.0), YARD_Z - 0.1, 3.5),
        ((27.0, -22.0, 45.0, -4.0), HELI_Z - 0.1, 4.0), ((-32.5, 7.5, -18.5, 21.5), DRIVE_Z - 0.08, 4.0),
        ((-49.0, 32.0, -37.5, 41.0), BOAT_Z - 0.12, 3.0), ((31.0, 28.5, 41.0, 41.0), HATCH_Z - 0.08, 3.0),
        ((-15.5, -35.0, -7.0, -28.0), 1.25, 3.0)] + [((x - 4.6, y - 4.6, x + 4.6, y + 4.6), CAB_Z - 0.12, 3.0) for x, y in CABANAS]

# graded ways: (points x y z, width, paving or None)
PATHS = {
    "drive": ([(-30, 44.5, 0.95), (-30, 37, 1.5), (-28.6, 28, 2.6), (-27, 21.5, 3.5), (-25.5, 14.5, 3.52)], 4.2, "travertine"),
    "door": ([(-25.5, 14.0, 3.52), (-20.5, 13.0, 3.6), (-15.2, 13.0, 3.88)], 4.0, "travertine"),
    "garden": ([(-25.5, 12, 3.52), (-27, 1, 3.75), (-28, -9, 4.5), (-29.6, -18, 5.4), (-31.8, -22, 5.88)], 2.8, "travertine"),
    "lawn": ([(-27.4, -4, 4.1), (-22.5, -8.5, 3.4), (-18, -10, 2.88)], 2.4, "travertine"),
    "north": ([(-30, 38.5, 1.35), (-21, 36.4, 1.6), (-13, 35.6, 1.65), (2, 37.6, 1.65), (17, 35.8, 1.65), (27, 35, 2.05), (33.5, 33.6, 2.57)], 2.4, "travertine"),
    "back": ([(0, 30.6, 3.88), (1, 34, 2.7), (2, 38, 1.65)], 2.4, "travertine"),
    "yard": ([(15, 14, 3.88), (18.5, 14, 3.75), (23, 14, 2.95)], 3.0, "travertine"),
    "heli": ([(34, 4, 2.95), (34.5, -1.5, 2.97), (35, -5, 2.95)], 3.4, "concrete"),
    "pool_e": ([(28.5, -13, 2.95), (22.5, -12, 2.9), (17.5, -11, 2.88)], 2.6, "travertine"),
    "beach_w": ([(-12, -18.6, 2.88), (-12, -23, 1.75), (-11, -28, 1.27)], 3.0, None),
    "beach_e": ([(12, -18.6, 2.88), (12, -23, 1.75), (14.5, -32, 1.2), (19, -38, 0.85)], 3.0, None),
    "rocks": ([(22, -36, 1.05), (30.5, -28.5, 1.7), (34, -21, 2.95)], 2.4, None),
    "gate_n": ([(36, 27, 2.95), (36, 29.5, 2.6)], 3.2, "concrete"),
    "cliff": ([(-40, -36.4, 5.88), (-34, -41, 3.1), (-27, -42.5, 1.0), (-17, -41.5, 0.8)], 2.2, None),
    "west": ([(-34, 37.5, 1.2), (-46, 28.5, 1.0), (-53, 15, 1.0), (-55, 1, 1.2), (-52, -8, 3.1), (-45, -13.6, 5.88)], 2.4, None),
    "east": ([(40, 30.5, 2.55), (49, 24, 1.2), (53.5, 8, 1.0), (52, -9, 1.0), (46, -22, 1.5), (35, -28.5, 1.5)], 2.3, None),
}


PAVED = ("drive", "door", "garden", "lawn", "north", "back", "yard", "heli", "pool_e", "gate_n")


def on_paving(x, y, skip=None, slack=0.1):
    """Is this point on a paved way or the sundial's round, other than `skip`? Kerbs stop where ways meet."""
    for name in PAVED:
        pts, w, _ = PATHS[name]
        if name != skip and path_info(x, y, pts)[0] < w * 0.43 + slack:
            return True
    return skip != "sundial" and math.hypot(x - SUNDIAL[0], y - SUNDIAL[1]) < 6.6 + slack


def path_info(x, y, pts):
    """Distance to a polyline and the graded height along it."""
    x, y = np.asarray(x, float), np.asarray(y, float)
    best, z = np.full(x.shape, 1e9), np.zeros(x.shape)
    for a, b in zip(pts[:-1], pts[1:]):
        dx, dy = b[0] - a[0], b[1] - a[1]
        t = np.clip(((x - a[0]) * dx + (y - a[1]) * dy) / (dx * dx + dy * dy), 0, 1)
        d = np.hypot(x - a[0] - t * dx, y - a[1] - t * dy)
        m = d < best
        best, z = np.where(m, d, best), np.where(m, a[2] + (b[2] - a[2]) * t, z)
    return best, z


def headland(x, y):
    return _bump(np.arctan2(y, x), 210, 24) * smoothstep(20, 36, np.hypot(x, y))


def bluff(x, y):
    th = np.arctan2(y, x)
    return np.clip(_bump(th, 8, 34) + _bump(th, 44, 14), 0, 1) * smoothstep(30, 42, np.hypot(x, y))


def H(x, y):
    """Ground height."""
    x, y = np.asarray(x, float), np.asarray(y, float)
    x, y = np.broadcast_arrays(x, y)
    d = shore(x, y)
    n1, n2 = N1(x, y), N2(x, y)
    beach = np.where(d < 0, d * 0.135, np.interp(d, [0, 10, 19, 30], [0, 1.35, 3.2, 3.75]))
    beach = np.maximum(beach, -5.0) + n1 * 0.35 * smoothstep(5, 18, d) + n2 * 0.05
    hh = headland(x, y)
    cliff = np.where(d < 0, d * 0.4, np.interp(d, [0, 0.8, 3.6, 4.3, 7.2, 9], [0, 0.4, 0.75, 1.0, 5.6, 5.9])) + n2 * 0.12
    h = beach * (1 - hh) + cliff * hh
    bl = bluff(x, y)
    rock = np.where(d < 0, d * 0.3, np.interp(d, [0, 1.0, 5.4, 6.0, 9.4, 20], [0, 0.55, 0.95, 1.1, 2.7, 3.4])) + n2 * 0.1
    h = h * (1 - bl) + rock * bl
    h = h + 1.9 * np.exp(-((x + 36) ** 2 + (y + 14) ** 2) / 15.0 ** 2) * smoothstep(6, 14, d)
    for (x0, y0, x1, y1), z, m in PADS:
        q = np.hypot(np.maximum(np.maximum(x0 - x, x - x1), 0), np.maximum(np.maximum(y0 - y, y - y1), 0))
        w = 1 - smoothstep(0, m, q)
        h = h * (1 - w) + z * w
    for pts, wd, _ in PATHS.values():
        q, z = path_info(x, y, pts)
        w = 1 - smoothstep(wd / 2 + 0.35, wd / 2 + 2.4, q)
        h = h * (1 - w) + z * w
    # holes: the pool, the trap door's ramp and tunnel (their walls hide the drop between grid lines)
    x0, y0, x1, y1 = POOL
    h = np.where((x > x0 - 0.1) & (x < x1 + 0.1) & (y > y0 - 0.1) & (y < y1 + 0.1), 1.45, h)
    x0, y0, x1, y1 = PIT
    h = np.where((x > x0 - 0.6) & (x < x1 + 0.6) & (y > y0 - 0.6) & (y < y1 + 0.6), -1.3, h)
    return h


def gz(x, y):
    return float(H(x, y))


# What stands in a room is drawn with that room, so the walls can hide it: name, x0, y0, x1, y1, floor, ceiling.
ROOMS = [(n, *b, HOUSE_Z, HOUSE_Z + 3.7) for n, b in (
    ("karaoke", (-15, 0.2, -8.6, 7)), ("great", (-8.6, 0.2, 8.6, 7)), ("kitchen", (8.6, 0.2, 15, 7)), ("bath", (-15, 7, -8.6, 10.2)), ("hall", (-15, 10.2, -8.6, 16)),
    ("lounge", (-15, 16, -8.6, 22.4)), ("study", (8.6, 7, 15, 12.4)), ("side", (8.6, 12.4, 15, 15.6)), ("watch", (8.6, 15.6, 15, 22.4)), ("bed1", (-15, 22.4, -8.4, 27.1)),
    ("bed2", (-8.4, 22.4, -1.5, 27.1)), ("back", (-1.5, 22.4, 1.5, 28.8)), ("bed3", (1.5, 22.4, 8.4, 27.1)), ("bed4", (8.4, 22.4, 13.05, 27.1)))]
ROOMS += [("pavilion", -48.6, -30.6, -37.4, -19.4, PAV_Z, PAV_Z + 7.6), ("quarters", 24.0, 19.2, 29.2, 26.6, YARD_Z, YARD_Z + 3.0), ("lockers", 29.2, 19.2, 34.0, 26.6, YARD_Z, YARD_Z + 3.0)]


def covered(x, y):
    """Ground nobody sees: under the floors and decks."""
    x, y = np.asarray(x, float), np.asarray(y, float)
    r = [(-15.2, -2.6, 15.2, 29.2), (-17.4, -18.4, 17.4, -5.0), (-53.6, -35.6, -32.4, -14.4), (34.2, 29.2, 37.8, 40.6)]
    return np.logical_or.reduce([(x > a) & (x < c) & (y > b) & (y < e) for a, b, c, e in r])


def splat(x, y, z):
    """Ground layers by weight: sand, lawn, litter; gravel is the rest."""
    d = shore(x, y)
    p, q = N3(x, y), N2(x * 1.6, y * 1.6)
    e = 0.7
    sl = np.hypot(H(x + e, y) - H(x - e, y), H(x, y + e) - H(x, y - e)) / (2 * e)
    hh, bl = headland(x, y), bluff(x, y)
    cove = _bump(np.arctan2(y, x), 272, 26)
    sand = (1 - smoothstep(9.5, 14.5, d - 7.5 * cove + p * 3.5 + q * 1.2)) * (1 - 0.8 * np.maximum(hh, bl))
    rocky = np.clip(smoothstep(0.42, 0.75, sl) + hh * 0.85 * (1 - smoothstep(9, 14, d)) + bl * 0.75 * (1 - smoothstep(9, 13, d)), 0, 1)
    way = np.zeros(np.shape(d))
    for name in ("cliff", "west", "east", "rocks", "beach_w", "beach_e"):
        pts, w, _ = PATHS[name]
        g, _z = path_info(x, y, pts)
        way = np.maximum(way, 1 - smoothstep(w * 0.28, w * 0.75, g + q * 0.3))
    rocky = np.maximum(rocky, way * (d > 8) * 0.9)
    yard = (1 - smoothstep(0, 1.6, np.maximum(np.maximum(21.5 - x, x - 47), np.maximum(2.5 - y, y - 28.5)))) * 0.9
    rocky = np.maximum(rocky, yard)
    grove = smoothstep(0.12, 0.5, N3(x + 40, y - 13)) * smoothstep(12, 17, d) * 0.85
    grove = np.maximum(grove, 0.9 * np.exp(-((x - 24) ** 2 + (y - 31) ** 2) / 60.0))
    lawn = np.ones(np.shape(d)) * (1.0 + 0.25 * p)
    w = [sand * 1.6, lawn * (1 - sand) * (1 - rocky), grove * 1.5 * (1 - sand) * (1 - rocky), rocky * 1.35]
    w = [np.clip(v, 0, 3) + 1e-4 for v in w]
    t = sum(w)
    return np.stack([w[0] / t, w[1] / t, w[2] / t], -1)
