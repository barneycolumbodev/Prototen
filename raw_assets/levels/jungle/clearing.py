"""Red Teak's worked ground. Metres, Blender axes. Shared by the mesh,
collision, planting and the top-down terrain bake. All sampling is offline.
"""
import numpy as np

from jkit import Noise2, sample, smoothstep

# From the ramp to the fire and fields, across to the generator and mine,
# and around the bikes to the kitchen and mill.
TRAILS = (
    [(-6, 2), (-6, 0), (-5, -2), (-3, -4), (-2, -6), (-3, -10), (-2, -16)],
    [(-16, 9), (-14, 5), (-12, 2), (-10, 0), (-6, -0.6), (-3, -1), (1, -2), (7, -2)],
    [(-10, 0), (-11, -4), (-14, -8), (-16, -11)],
    [(-4, -3), (-1, -3.5), (2, -3), (5, -2), (6, 0.8)],
    [(3, -8), (5, -6), (7, -3), (10, -2)],
    [(4, -1), (4, 4), (5, 8), (10, 9), (16, 6), (24, 5), (29, 3)],
)
# Truck turns in under the logs, passing north of the mill. Match the
# parked axles at (40.5, 3.5), yaw 172 degrees, track width 2 m.
ROAD = [(70, 6), (53, 4), (47, 2.8), (45, 2.87), (36, 4.13), (32, 4),
        (28, 3.1), (24, 1.3), (19, 0.2), (15, -0.3), (11, -2.3), (8, -4)]
ROUGH = Noise2(234, 2.8, 3)
BANK = Noise2(78, 7.0, 2)


def distance(x, y, points):
    """Distance from points to a polyline, including its end caps."""
    best = np.inf
    for (ax, ay), (bx, by) in zip(points, points[1:]):
        dx, dy = bx - ax, by - ay
        t = np.clip(((x - ax) * dx + (y - ay) * dy) / (dx * dx + dy * dy), 0, 1)
        best = np.minimum(best, np.hypot(x - ax - t * dx, y - ay - t * dy))
    return best


def traffic(x, y):
    edge = ROUGH(x, y)
    paths = np.minimum.reduce([distance(x, y, pts) for pts in TRAILS])
    foot = 1 - smoothstep(0.42, 1.65, paths + 0.52 * edge)
    lane = distance(x, y, ROAD)
    wheels = 1 - smoothstep(1.45, 3.1, lane + 0.58 * edge)
    return foot, wheels, lane


# Planting islands (centre, radii, height scale). Leave the lanes between
# them open. Smaller tufts break off into the foot traffic.
BEDS = (
    (-9.5, 3.7, 2.0, .8, 1), (-4, 3.4, .8, .9, .7), (-.5, 3.8, 1.8, .65, 1),
    (-8.4, .8, .8, .7, .6), (-3.1, .4, 1.1, .7, .9), (-9, -3.5, 1.5, 1.7, 1),
    (-6.5, -6.8, 1.4, 1, .7), (-.6, -8.6, 1, .75, .6), (3.5, -9.5, 1, .65, .8),
    (-9, -11, 2.2, 1.2, 1), (1, -12, 1.4, 1, .8), (7, -11.6, 2.4, .8, .8),
    (12.5, -8, 1.7, 1.6, 1), (11, -12.7, 1, 1.1, .8), (6.7, .8, 1.1, .55, .6),
    (12.9, 2, .85, 2.5, 1), (9, 6, 2.7, .8, .85), (2.1, 8.6, .9, 2.6, 1),
    (-14, 3.7, 1.4, .7, 1), (-15.7, -1.45, 2.6, .7, .8), (-18.7, 6, 1.6, 2, 1),
    (-19, -6, 2.3, 1.3, .9), (-11, 12.2, 3, .8, 1), (-4, 13, 2.1, 1, 1),
    (13, 10.2, 2.1, .8, .75), (17.5, 9, 1, 2.2, 1), (23, 8, 2.5, .7, .7),
    (29, 12, 2, 1.5, .9), (32, 8.3, 2, .9, .8), (38, 7.5, 3, .9, 1),
    (42, -.9, 3, 1, .95), (34, -3, 2, 2.1, 1), (27.8, -5.3, .8, 2, .7),
    (21, -10.4, 3, 1.3, .7), (26, -11, 1.5, .9, .9), (15, 4, 1.6, 1.2, .8),
    (19, 4.8, .9, 1.2, .7), (9, -7.5, 1.2, .8, .55), (-3.3, -12, .9, .75, .65),
)


def verge(x, y):
    d = np.minimum.reduce([((x - cx) / rx)**2 + ((y - cy) / ry)**2 for cx, cy, rx, ry, _ in BEDS])
    return 1 - smoothstep(.3, 2.45, d + ROUGH(x, y) * .65)


def relief(half):
    """Broad hummocks, raised verges, wheel hollows. Keep foundations,
    the fire circle, both ramps and the paddy banks on their original grade.
    """
    axis = np.arange(-half, half + 1, dtype=float)
    x, y = np.meshgrid(axis, axis)
    foot, wheels, lane = traffic(x, y)
    height = .28 * BANK(x, y) + .12 * ROUGH(x, y) + .16 * verge(x, y)
    height *= 1 - .85 * np.maximum(foot, wheels)
    height -= .045 * foot + .055 * (1 - smoothstep(.1, .8, abs(lane - 1)))
    pad = np.minimum.reduce([np.maximum(abs(x - cx) - w, abs(y - cy) - h)
                             for cx, cy, w, h in (
        (-6, 8, 7, 4), (-6, 2, 1.3, 1), (-15, 9, 2, 1), (-16, .5, 2, 1.7),
        (1.5, -6, 2.8, 2.6), (9, 3, 3.3, 2.4), (2.5, 1.4, 1.5, 1.1),
        (6.6, -11.4, 2, 1), (20, -5.5, 5.1, 3.8), (30, -3, 1.6, 3.5),
        (40.5, 3.5, 4, 1.6), (33.8, 6, 1, 1), (22, 10, 4, 1.8),
        (36.5, 12.5, 4, 1.7), (14.5, 13, 3.5, 2),
    )])
    fade = smoothstep(-20, -16, x) * smoothstep(48, 44, x) * smoothstep(-14, -10, y) * smoothstep(18, 14, y)
    return height * smoothstep(0, 1.7, pad) * fade


def dress(ctx, ground):
    """Group ground cover and scatter by use, after the original forest pass
    so tweaking the understory doesn't re-roll the forest or rice.
    """
    import flora
    import props

    k = ctx["k"]
    rng = np.random.default_rng(913)
    rand = rng.uniform

    def at(x, y, dz=0):
        return np.array([x, y, float(sample(ground, x, y)) + dz])

    # A few crowns break up the unbroken pool of sun. Root fans run out
    # from the trunks into the verge and disappear back into the soil.
    palms = [(-3.1, .55, 8.4, 2.9), (-9.6, -4, 9.6, 1.2),
             (12.4, -8.2, 8, 3.7), (16, 5.1, 10, 2.3)]
    for x, y, height, lean in palms:
        flora.palm(x, y, height, lean)
    for x, y in [(-13, 3.3), (-8.8, -10.8), (2.6, 9.4), (33, -3.8)]:
        flora.banana(x, y, 2)

    k.kind = "main"
    for x, y in [(p[0], p[1]) for p in palms] + ctx["edge_trees"]:
        for a in rand(0, np.pi * 2, 4):
            base = at(x, y, .18)
            length = rand(1.35, 2.5)
            for t in (.22, .55, .8, 1.0):
                a += rand(-.48, .48)
                end = at(x + np.cos(a) * length * t, y + np.sin(a) * length * t, .04 - .09 * t)
                k.cyl(base, end, .105 * (1.22 - t), "bark", (.35, .31, .24),
                      sides=5, caps=False, r1=.105 * (1.02 - t))
                base = end

    # Split kindling behind the fire, offcuts and bark near the log ends.
    for row, n in enumerate((5, 4, 3)):
        for i in range(n):
            p = at(3.94 + (i - (n-1)*.5) * .148, -4.2, row * .114 + .05)
            d = np.array([.07, rand(.25, .39), .005])
            k.cyl(p - d, p + d, .075, "bark", (.47, .35, .23), sides=6)
            k.cyl(p + d, p + d * 1.02, .064, "boards", (.67, .5, .35), sides=6, caps=True)
    for cx, cy in [(4, -4), (17, 10), (26.7, 9.5), (15.6, -2.2), (23, -9.2), (31, .8), (32, 12)]:
        for i in range(12):
            x, y = rng.normal((cx, cy), (.72, .52))
            length = rand(.12, .6) if i else .95
            k.box(at(x, y, .014), (length, rand(.038, .095), .045), "boards" if i % 3 else "bark",
                  (rand(.24, .57), .33, .24), yaw=rand(-55, 55), faces=["+z", "+x", "-x", "+y", "-y"])
    # Supplies pushed up against the stilts and the tarp, fuel by the mill.
    for x, y, yaw in [(-8.7, 3.63, -8), (-9.4, 3.57, 21), (11.4, .65, -16)]:
        props.sack(at(x, y, -.035), yaw)
    props.sack(at(-9, 3.57, .2), 4)
    for x, y, yaw in [(12.1, .5, -12), (32.9, 5.8, 30), (32.6, 6.3, 79), (15.4, -3.1, 12)]:
        props.jerrycan(at(x, y, -.015), yaw, (.38, .26, .07))

    # Low, irregular chips of limestone, biased towards the haul ramp.
    for cx, cy in [(-13, -8), (-18, -10), (-24, -17), (-20, -12), (-23, -14),
                   (-7.7, 1), (-4, 1.7), (-4, -7), (4, -9), (14, -1), (27, 5), (36, .5)]:
        for i in range(10):
            x, y = rng.normal((cx, cy), (.82, .53))
            size = rand(.055, .25) * (1.8 if cx < -12 else 1)
            ring = np.arange(5) * (2 * np.pi / 5)
            v = np.stack([np.cos(ring), np.sin(ring) * .7, rand(-.55, .08, 5)], 1)
            v = np.vstack([v, [rand(-.36, .36), .18, rand(.28, .63)]])
            k.mesh(v * size, [[j, (j+1) % 5, 5] for j in range(5)], np.eye(3), at(x, y),
                   "limestone", (.31, .26, .21))

    # All small leaves go into the existing short-range grass batches.
    k.kind = "grass"
    for cx, cy, rx, ry, scale in BEDS:
        for i in range(int(11 + rx * ry * 5)):
            r, a = rand(.06, 1.35), rand(0, 6.28)
            x, y = cx + np.cos(a)*rx*r, cy + np.sin(a)*ry*r
            if -7.3 < x < -4.7 and y > .9:
                continue
            h = scale * rand(.2, .55) * (1.25 - .48*r)
            tint = (rand(.36, .65), rand(.41, .62), rand(.21, .46))
            for angle in (a, a + 1.57):
                k.card(at(x, y, -.035), (np.cos(angle), np.sin(angle), 0), (0, 0, 1),
                       h * 2.35, h, "foliage_b", "grass", tint, wind=(0, h * .9))
        for i in range(5):
            a = i * 2.4
            size = rand(.55, 1.16) * scale
            k.card(at(cx, cy, -.025), (-np.sin(a), np.cos(a), 0), (np.cos(a), np.sin(a), rand(.55, 1.3)),
                   size * .8, size, "foliage_b", "fern" if i % 2 else "alocasia",
                   (.42, .54, .39), wind=(0, .35))
        # Ochre and brown spent fronds, lying with the grade.
        for i in range(7):
            x, y = rng.normal((cx, cy), (rx, ry))
            a, length = rand(0, 6.28), rand(.21, .64)
            d = np.array([np.cos(a), np.sin(a)]) * length
            start = at(x, y, .025)
            tip = at(x + d[0], y + d[1], .048)
            k.card(start, (-d[1], d[0], 0), tip - start, length * .55, length, "foliage_a", "banana",
                   (.94, rand(.18, .41), .16), wind=(0, 0))
    k.kind = "main"
