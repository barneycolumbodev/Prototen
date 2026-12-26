"""The Saiga-12K, fitted out for breaching (docs/design.md 4.3). Owner, 2026-12-25: "Graphize the saiga and make it
more tactical as well". What hangs on the gun changed; how it is held, aimed and loaded didn't.

Read off photographs, none of them in the repository. The base is the Saiga-12K исп. 030 traced on 2026-12-04
(trace.py, outline.json: its grip, guard and magazine lines are still the photo's). A factory Saiga-12 photographed
close up gave the receiver; Kalashnikov USA's KS-12T, Komrad and Khaos, the same gun as the factory kits it out, gave
the tube stock, the alloy handguard and the ribbed magazine. What they say:
  - The receiver is folded from 1.5 mm sheet: round lower corners, a separate, slightly wider front section over the
    magazine, domed rivets where the blocks inside are held, spot welds along the top, an optic dovetail riveted to
    the left side. The cover is pressed: round shoulders, a step ahead of the middle, cut away over the port.
  - The handguard is extruded and milled: flats, M-LOK slots (32 x 7 mm on a 40 mm pitch), a seam where the upper half
    unscrews. Rails are 1913: 21.2 mm wide, 5.35 mm slots every 10 mm, numbered.
  - The stock folds on a steel hinge block and slides on a 29 mm tube with a row of position holes under it.
  - The magazine is moulded, ribbed down both edges, with a floor plate that slides on.
  - A breaching brake has a toothed crown to stand off a door and ports to vent beside it. The ones made for the
    Saiga are 32 to 38 mm across: with the bore, the magazine and the bolt they are what makes it a big gun.

Fixed, because the arms, the animations and data/weapons/saiga12k.tres count on them (mm from the origin, 17 mm ahead
of the grip, on the bore): the grip; the lower handguard where the left hand wraps it (x 236-324); the sight line,
46.5 up; the muzzle, 622.8; the magazine's path; the scope's axis, 74 up; the part names. The weapon light stands just
ahead of the left thumb.

Parts (viewmodel_rig.gd): body; slide (carrier and handle, runs back 75 mm); magazine, with shell_hull and mag_tape,
which the game tints for the loaded shell; stock (hidden while aiming); optic (only with slugs, on the cover's rail).

  tools/blender.sh raw_assets/weapons/saiga12k/build.py --out assets/weapons/saiga12k/saiga12k.gltf --maps <dir>
  ... build.py --preview <dir> [--detail high|low] [--views side,left,eye,rear,right,front]     flat, no bake
Then change the look alone with finish.py.
"""
import json
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "../../_lib"))
import bakeutil as bake
import gunkit as g
import hardsurface as hs
from gunkit import MM

bpy.ops.wm.read_factory_settings(use_empty=True)


def option(name, default):
    return sys.argv[sys.argv.index(name) + 1] if name in sys.argv else default


g.frame(0, 0, 1)            # everything here is in mm: x along the bore, z up; gunkit's v runs down
SIDES = (-1, 1)             # right, left
SIGHT, SCOPE = 46.5, 74.0
RAIL, HG_RAIL = 44.4, 41.4  # rail tops: the cover's, and the handguard's a step lower
SHELL, FRONT, COVER = 15.8, 16.6, 16.6      # half widths
with open(os.path.join(HERE, "outline.json")) as fh:
    TRACE = json.load(fh)["parts"]
traced = lambda name: [((u - 716) / 1.885, (231.75 - v) / 1.885) for u, v in TRACE[name]]

g.kinds({
    "Receiver": ((.03, .031, .033), .42, .6), "Cover": ((.03, .031, .033), .4, .6), "Alloy": ((.045, .046, .05), .46, .55),
    "Rail": ((.035, .035, .038), .48, .55), "Steel": ((.05, .05, .053), .36, 1), "Hinge": ((.07, .07, .07), .42, 1),
    "Rivet": ((.09, .09, .09), .35, 1), "Bolt": ((.42, .41, .39), .28, 1), "Barrel": ((.04, .041, .045), .34, 1),
    "Brake": ((.075, .072, .068), .44, 1), "Polymer": ((.024, .024, .025), .58, 0), "Grip": ((.021, .021, .022), .66, 0),
    "Magazine": ((.026, .026, .028), .52, 0), "Rubber": ((.016, .016, .016), .85, 0), "Optic": ((.02, .021, .021), .55, .2),
    "Mount": ((.028, .028, .03), .46, .55), "Light": ((.026, .026, .028), .42, .55), "Glass": ((.01, .012, .02), .06, 0),
    "Brass": ((.6, .42, .18), .3, 1), "Stamp": ((.012, .012, .012), .7, 0), "Mark": ((.5, .5, .48), .6, 0),
    "Amber": ((1., .45, .08), .4, 0), "Lamp": ((.8, .1, .05), .3, 0), "Dark": ((.004, .004, .004), .9, 0),
})


# ---------------------------------------------------------------- in millimetres, z up
uv = lambda pts: [(x, -z) for x, z in pts]
rect = lambda x0, z0, x1, z1, r=0.: g.corners(x0, -z1, x1, -z0, r) if r else uv([(x0, z0), (x1, z0), (x1, z1), (x0, z1)])
slab = lambda pts, w, kind, b=.4, y=0.: g.slab(uv(pts), w, kind, b, y)
plate = lambda x0, z0, x1, z1, w, kind, b=.4, y=0., r=0.: g.slab(rect(x0, z0, x1, z1, r), w, kind, b, y)
across = lambda yz, x0, x1, kind, b=.4: g.across([(y, -z) for y, z in yz], x0, x1, kind, b)
pin = lambda x, z, r, y, stand, kind, b=.25, verts=16: g.pin(x, -z, r, y, stand, kind, b, verts)
screw = lambda x, z, r, y, stand, kind="Steel", turn=.6: g.screw(x, -z, r, y, stand, kind, turn)
turned = lambda prof, kind, z=0., y=0., b=.25, verts=32, relief=None: g.turned(prof, kind, (0, y * MM, z * MM), "x", b, verts, relief)


def gap(x0, z0, x1, z1, y0=-60., y1=60., r=0.):
    """A cutter."""
    return g.solid(rect(x0, z0, x1, z1, r), y1 - y0, (y0 + y1) / 2)


def cut(ob, *tools):
    for t in tools:
        hs.cut(ob, t)
    return ob


def mirrored(half):
    """A cross-section from its left half, (y, z) from the bottom up."""
    return half + [(-y, z) for y, z in half[::-1]]


def rounded(half_w, z0, z1, r0, r1):
    """A cross-section with round corners: r0 at the bottom, r1 at the top."""
    n = 18 if g.high() else 2
    out = []
    for z, r, s in ((z0, r0, 1), (z1, r1, -1)):
        for i in range(n + 1 if r else 1):
            a = math.pi / 2 * (i / n if r else 0)
            t = a if s > 0 else math.pi / 2 - a
            out.append((half_w - r + r * math.sin(t), z + s * (r - r * math.cos(t))))
    return mirrored(out)


def tilted(ob, x, z, deg, at_y=0.):
    """Turns a part (or a cutter) about the axis across the gun at (x, z)."""
    c = Vector((x * MM, at_y * MM, z * MM))
    ob.data.transform(Matrix.Translation(c) @ Matrix.Rotation(math.radians(deg), 4, "Y") @ Matrix.Translation(-c))
    return ob


def loft(sections, kind, b=0., relief=None):
    return g.loft([np.asarray(s) * MM for s in sections], kind, b, relief)


def tube_section(x, z0, z1, half, r0, r1, n):
    return g.ring("x", x, z0, z1, half, r0, r1, n)


def tag(body, x, y, z, size, kind="Stamp"):
    """Lettering on top of a rail, read from behind the gun."""
    if g.high():
        ob = hs.text("tag", body, size / .7 * MM, (x * MM, y * MM, (z + .01) * MM), (0, 0, -math.pi / 2), g.M[kind], .04 * MM)
        ob.data.align_x, ob.data.align_y = "CENTER", "CENTER"


letters = lambda body, x, z, size, y, kind="Stamp", spacing=1.05: g.lettering(body, x, -z, size, y, kind, spacing=spacing)


def rail(x0, x1, top, first=0):
    """A 1913 rail, tooth by tooth. (Slots cut one after another come out wrong now and then: a boolean chain this
    long isn't reliable.)"""
    n = int((x1 - x0 - 4) / 10)
    start = x0 + ((x1 - x0) - (n - 1) * 10) / 2
    tooth = mirrored([(7.8, top - 6.2), (10.6, top - 3.4), (10.6, top - 3.), (10.6, top - 2.7), (7.85, top)])
    slot = [(y, min(z, top - 3.)) for y, z in tooth]
    at = lambda x, yz: [(x, y, z) for y, z in yz]
    rings = [at(x0, tooth)]
    for i in range(n):
        x = start + 10 * i
        rings += [at(x - 2.68, tooth), at(x - 2.68, slot), at(x + 2.68, slot), at(x + 2.68, tooth)]
        if (i + 1) % 2 == 0 and i < n - 1:
            tag(str(first + i + 1), x + 5, 0, top, 2.0)
    return loft(rings + [at(x1, tooth)], "Rail", .25)


# ---------------------------------------------------------------- receiver
def receiver():
    shell = across(rounded(SHELL, -34.6, 17.4, 3.6, .6), -88.6, 61, "Receiver", .3)
    cut(shell, g.solid(uv([(-95, 1.5), (-88.6, 1.5), (-82.5, 20), (-95, 20)]), 60))
    front = across(rounded(FRONT, -34.8, 17.4, 2.6, .6), 60, 175, "Receiver", .3)
    # Open over the port, for the carrier and its handle.
    cut(front, gap(66, 4.6, 158, 30, -30, -2.5))
    plate(66.5, 4, 157.5, 17, 1., "Dark", 0, -2.6)
    for s in SIDES:
        y = s * SHELL
        for x, z, r in ((-73.7, -2.8, 3.1), (-67.9, -29.3, 2.6), (-42.4, -17.1, 2.6)):
            dome(x, z, r, y)
        for x, z, r in ((-2.1, -28.6, 2.5), (22.5, -20., 2.5)):        # the trigger's and the hammer's pins
            pin(x, z, r, y, .35, "Rivet", .3)
        y = s * FRONT
        for x, z, r in ((112.5, -16., 3.), (156., -16., 3.3), (166.8, -16., 3.3)):
            dome(x, z, r, y)
        if g.high():
            hs.cut(front, g.pocket(rect(108.5, -9.6, 151.8, -.2, 2.5), y, .55, .7))
            hs.cut(front, g.pocket(rect(64.4, -30.5, 66.2, 1.5, .8), y, .35, .3))
    # The left side, which the player sees: the optic dovetail on its riveted plate.
    plate(-60, -11.2, 58, 8.6, 1.8, "Steel", .35, SHELL + .8, 2.)
    dove = across([(17.2, -6.2), (22.2, -8.2), (22.2, 5.8), (17.2, 3.8)], -57, 55, "Steel", .35)
    cut(dove, gap(-22, -10, -13, -3.4, 16, 30), gap(27, -10, 36, -3.4, 16, 30), gap(-60, 2.2, -52, 10, 16, 30))
    for x in (-40, 5, 46):
        dome(x, -1.2, 2.7, 22.2)
    letters("САЙГА-12К", 135, -21.5, 3.4, FRONT)
    letters("12x76   18,5", 135, -27, 2.4, FRONT)
    letters("030 7418", 16, 13, 2.6, SHELL)
    letters("12x76", 134, -22.5, 2.6, -FRONT)
    letters("П", 60, 9, 3., -FRONT)
    letters("О", 60, -13, 3., -FRONT)
    # Its sling plate and ring, by the wrist.
    plate(-86, -21, -76, -9, 2.2, "Hinge", .4, SHELL + 1., 1.5)
    ring = [(-81 + 7.5 * math.cos(t), SHELL + 4.2 + 1.2 * math.sin(t), -24 - 9 * math.sin(t))
            for t in np.linspace(0, 2 * math.pi, 28 if g.high() else 12, endpoint=False)]
    g.wire(np.array(ring) * MM, 1.25, "Hinge", closed=True)
    pin(-81, -15, 2.6, SHELL + 2.1, 1.9, "Hinge", .4)


def dome(x, z, r, y):
    """A rivet: a low dome, not a button."""
    s = 1 if y > 0 else -1
    prof = [(-.6, r), (.05, r), (.35, r * .9), (.75, r * .6), (.95, r * .22)] if g.high() else [(-.6, r), (.1, r), (.85, r * .45)]
    ob = hs.lathe_x("rivet", [(a * MM, b * MM) for a, b in prof], 24 if g.high() else 16)
    ob.data.transform(Matrix.Translation((x * MM, y * MM, z * MM)) @ Matrix.Rotation(s * math.pi / 2, 4, "Z"))
    return g.fin(ob, "Rivet", 0)


def lever():
    """The safety, on the right: a stamping on a boss, its finger shelf turned out."""
    y = -SHELL - 1.6
    arm = [((u - 716) / 1.885, (231.75 - v) / 1.885) for u, v in (
        (648, 258), (654, 250), (668, 245), (700, 233), (716, 223), (728, 213), (746, 206), (860, 201), (861, 211), (812, 214),
        (748, 216), (734, 224), (718, 238), (700, 250), (672, 271), (658, 274), (649, 268))]
    slab(arm, 1.6, "Steel", .3, y)
    slab([(6, 7.5), (15, 7.5), (14, 1), (8, 0)], 6., "Steel", .5, y - 2.4)
    pin(-29.7, -16.1, 6.4, y - .7, 1.2, "Steel", .5, 24)
    pin(-29.7, -16.1, 2.6, y - 1.8, .9, "Rivet", .3)
    if g.high():
        g.pressed([(-14, 1.5, 6, -10.5), (12, -12.6, 70, -14.4)], 1.1, .5, y - .8, "Steel")


def cover():
    n = 96 if g.high() else 20
    st = [(-85.5, 17.9, 13.6), (-83.5, 21.5, 14.8), (-79.5, 24.8, 15.6), (-70, 31.6, 16.4), (-62, 36.4, 16.6), (-57, 38.2, 16.6), (-50, 39.2, 16.6),
          (6, 39.2, 16.6), (10, 39.9, 17.4), (144, 39.9, 17.4), (145.5, 39.2, 16.8)]
    ob = loft([tube_section(x, 16.6, top, w, .5, 9., n) for x, top, w in st], "Cover", 0.)
    cut(ob, gap(63, 10, 160, 27.5, -30, -3), g.solid(uv([(50, 10), (63.5, 10), (63.5, 27.5), (57, 27.5)]), 27, -16.5))
    plate(55, 16.6, 145, 27.4, 1., "Dark", 0, -3.2)
    for s in SIDES:                      # the rolled lower edge, and the bead that stiffens the side
        x1 = 49 if s < 0 else 145
        plate(-79, 17., x1, 19.2, 1., "Cover", .4, s * (COVER + (.5 if x1 < 50 else .9)), .9)
    g.pressed([(-44, -26.5, -2, -26.5)], 1.6, .7, COVER, "Cover")
    g.pressed([(20, -26.5, 128, -26.5)], 1.6, .7, 17.4, "Cover")
    # The recoil spring's button, which locks the cover: it stands out of the slope at the back.
    slab([(-89, 22.4), (-72, 22.4), (-72, 30.4), (-83.5, 30.4), (-89, 28)], 9.6, "Hinge", .7)
    if g.high():
        for i in range(4):
            plate(-89.35, 23.6 + 1.25 * i, -87, 24.2 + 1.25 * i, 9., "Steel", .2)
    rail(-57, 142, RAIL)


def rear_sight():
    """The block the cover hinges on, and the notch."""
    across(rounded(13.8, 14, 40.4, .8, 6.5), 145.8, 178, "Steel", .5)
    for y0, y1 in ((-17, -9.4), (9.4, 17)):
        g.turned([(y0, 3.7), (y1, 3.7)], "Steel", (150.5 * MM, 0, 33 * MM), "y", .5, 20)
    g.turned([(-18, 1.9), (18, 1.9)], "Rivet", (150.5 * MM, 0, 33 * MM), "y", .4, 14)
    across(rounded(10.6, 39, 43.6, 0, 1.2), 146.4, 169, "Steel", .4)
    across([(-6.6, 42), (6.6, 42), (6.6, 47.), (1.55, 47.), (1.55, 44.3), (-1.55, 44.3), (-1.55, 47.), (-6.6, 47.)],
           147.2, 149.8, "Steel", .25)
    for s in SIDES:                      # the wings that keep it from being knocked
        slab([(146.4, 40), (168, 40), (164, 44.5), (153, 48.8), (146.4, 48.8)], 2.2, "Steel", .5, s * 9.6)
        pin(160, 42.2, 2.7, s * 10.6, 1.5, "Rivet", .4)


# ---------------------------------------------------------------- front end
HG0, HG1 = 178, 372
MLOK = [(187 + 40 * i, 219 + 40 * i) for i in range(4)]


def handguard():
    lower = across(mirrored([(9.5, -25.2), (23.4, -12.6), (23.4, -.2), (15.6, 15.3)]), HG0, HG1, "Alloy", .55)
    upper = across(mirrored([(15.6, 15.9), (15.6, 29.5), (10.4, 36.4)]), HG0, HG1 - 4, "Alloy", .55)
    for x0, x1 in MLOK:
        cut(lower, gap(x0, -9.9, x1, -2.9, r=3.4))
        cut(upper, gap(x0, 20.3, x1, 27.3, r=3.4))
    for x0, x1 in MLOK[1:]:              # underneath
        cut(lower, bottom_slot(x0, x1))
    for ob in (lower, upper):
        cut(ob, gap(347, -9.9 if ob is lower else 20.3, 354, -2.9 if ob is lower else 27.3, r=3.45))
    across([(-14, 14.5), (14, 14.5), (14, 16.6), (-14, 16.6)], HG0 + 1, HG1 - 6, "Dark", 0)
    rail(182, 368, HG_RAIL, 20)
    across(mirrored([(9.7, -25.4), (23.8, -12.8), (23.8, 0), (16, 15.5)]), 175, HG0 + .6, "Steel", .4)      # the clamp behind it
    for s in SIDES:
        for x, z in ((181.8, -6.4), (366.5, -6.4)):
            screw(x, z, 2.7, s * 23.4, .45, "Steel", x * .7 + s)
        for x in (182.6, 363.):
            screw(x, 23.8, 2.2, s * 15.6, .4, "Steel", x + s)


def bottom_slot(x0, x1):
    b = hs.box("slot", ((x1 - x0) * MM, 7 * MM, 30 * MM), ((x0 + x1) / 2 * MM, 0, -20 * MM))
    m = b.modifiers.new("r", "BEVEL")
    m.width, m.segments, m.limit_method, m.affect = 3.4 * MM, 4 if g.high() else 2, "WEIGHT", "EDGES"
    w = b.data.attributes.new("bevel_weight_edge", "FLOAT", "EDGE")
    for e in b.data.edges:
        p, q = (b.data.vertices[i].co for i in e.vertices)
        w.data[e.index].value = 1. if abs(p.z - q.z) > .01 else 0.
    return b


def barrel():
    turned([(172, 11.9), (404, 11.9), (404.4, 13.2), (411, 13.2), (411.6, 11.9), (553, 11.9)], "Barrel", b=.2, verts=40)
    turned([(340, 11.8), (378, 11.8)], "Barrel", 24.8)
    turned([(180, 11.8), (340, 11.8)], "Dark", 24.8, b=0, verts=24)


def front_sight():
    """The gas block, with the post on top in its ears."""
    turned([(377, 14.), (377.6, 14.6), (402.4, 14.6), (403, 14.)], "Steel", b=0, verts=36)
    turned([(374, 13.2), (375, 14.), (402.4, 14.), (403, 13.4)], "Steel", 24.8, b=0, verts=36)
    across(mirrored([(9., 2), (9., 30)]), 377.4, 402.6, "Steel", .5)
    pin(384, 6.8, 2.2, 9., .5, "Rivet")
    pin(396, 6.8, 2.2, 9., .5, "Rivet")
    slab([(379, 33), (403, 33), (403, 43.4), (389.5, 43.4), (379, 38.8)], 15.5, "Steel", .7)
    n = 5 if g.high() else 3
    ear = lambda r, z1: [(r * math.sin(a), 45.4 + r * math.cos(a) * z1) for a in np.linspace(math.radians(98), math.radians(32), n)]
    for s in SIDES:                     # curved in over the post, open at the top
        out, inn = ear(9.6, .78), ear(7.2, .80)
        across([(s * y, z) for y, z in [(9.6, 40), *out, *inn[::-1], (7.2, 42)]], 389.6, 402.8, "Steel", .35)
    g.turned([(42.5, 3.6), (44, 3.6), (44.4, 1.15), (46.5, 1.05)], "Steel", (395.2 * MM, 0, 0), "z", .15, 20)
    hs_box(393.95, 0, 45.6, 1., 1.3, 1.5, "Amber")
    # The gas regulator's plug: turned with a coin.
    turned([(402.6, 11.2), (404, 11.6), (411.5, 11.6), (413, 10.8), (413.2, 7), (414.4, 7)], "Hinge", 24.8, b=.3, relief=lambda x, t, r:
           (.45 * (np.cos(24 * t) > .2) - .45 if 404.6 < x < 411 else 0.))


def hs_box(x, y, z, dx, dy, dz, kind, b=0.):
    return g.fin(hs.box("b", (dx * MM, dy * MM, dz * MM), (x * MM, y * MM, z * MM)), kind, b)


def brake():
    """36 mm across, half as thick again as the barrel: a 12-gauge brake is a lump of steel."""
    turned([(546, 14.2), (546.8, 15.), (557.2, 15.), (558, 14.2)], "Brake", b=0, verts=40)
    ob = turned([(558, 14.4), (563, 17.6), (564, 18.), (614, 18.), (615, 17.4), (622.8, 17.4)], "Brake", b=.35, verts=56)
    cut(ob, hs.cyl_x("bore", 9.6 * MM, 566 * MM, 630 * MM, 40), hs.cyl_x("cup", 13.4 * MM, 611 * MM, 630 * MM, 48))
    for x in (572.5, 585.5, 598.5):          # three ports a side, raked back
        cut(ob, tilted(gap(x, -10.4, x + 7.4, 10.4, r=3.), x + 3.7, 0, -16))
    for x in (583., 596.):                   # two on top to hold it down
        cut(ob, hs.cyl_z("vent", 2.6 * MM, 24 * MM, (x * MM, 0, 17 * MM), 20))
    for i in range(4):                       # the crown stands it off a door and bites
        t = hs.box("tooth", (10 * MM, 50 * MM, 7. * MM), (0, 0, 0))
        t.data.transform(Matrix.Translation((622.6 * MM, 0, 0)) @ Matrix.Rotation(math.pi / 4 * i + math.pi / 8, 4, "X"))
        cut(ob, t)
    turned([(563, 9.55), (566.4, 9.55)], "Dark", b=0)


def weapon_light():
    """On an M-LOK mount at half past ten, its tail switch under the left thumb."""
    y, z = 35.2, 16.
    flat = np.array([.892, .452])
    turned([(336.2, 5.2), (337.2, 6.6), (339., 7.)], "Rubber", z, y, 0, 24)
    turned([(338.6, 9.6), (339.4, 10.9), (355, 10.9), (355.8, 9.9)], "Light", z, y, .2, 28, relief=lambda x, t, r:
           (-.4 * (np.abs(np.sin(9 * t)) > .86) if 341 < x < 353.5 else 0.))
    turned([(355.4, 9.9), (356, 10.3), (399, 10.3), (400, 10.9), (405, 13.4), (407, 14.2), (424.4, 14.2), (425.4, 13.5)], "Light", z, y, .25, 32,
           relief=lambda x, t, r: (-.7 * (np.abs(np.sin(5 * t)) > .80) if 409.5 < x < 420 else 0.))
    turned([(425., 12.1), (425.7, 12.)], "Glass", z, y, 0, 28)
    band = turned([(357.5, 12.), (358, 12.5), (371, 12.5), (371.5, 12.)], "Mount", z, y, 0, 28)
    foot = hs.box("foot", (15 * MM, 9.4 * MM, 11 * MM), (0, 0, 0))
    c = np.array([19.5, 7.6]) + flat * 3.1
    foot.data.transform(Matrix.Translation((364.5 * MM, c[0] * MM, c[1] * MM)) @ Matrix.Rotation(math.atan2(flat[1], flat[0]), 4, "X"))
    g.fin(foot, "Mount", .5)
    for x in (361, 368):
        g.turned([(0, 2.), (1.6, 2.)], "Steel", (x * MM, y * MM, (z + 11.8) * MM), "z", .2, 12)
    letters("300 LM", 379, z, 2.0, y + 10.28, "Mark")


# ---------------------------------------------------------------- grip, guard, magazine well
def outline_at(poly, c, slope):
    """Where the line through c with that slope crosses the outline: its first and last x."""
    xs = []
    for (x0, z0), (x1, z1) in zip(poly, poly[1:] + poly[:1]):
        d0, d1 = z0 - c[1] - slope * (x0 - c[0]), z1 - c[1] - slope * (x1 - c[0])
        if (d0 > 0) != (d1 > 0):
            xs.append(x0 + (x1 - x0) * d0 / (d0 - d1))
    return min(xs), max(xs)


def grip():
    line = traced("grip")
    n, t = (110, np.linspace(0, 1, 90)) if g.high() else (18, np.linspace(0, 1, 13))
    edges = []
    for a in t:
        c, slope = (-49. - 28. * a, -37.5 - 104. * a), -.40 * a
        edges.append((*outline_at(line, c, slope), c, slope))
    e = np.array([(q[0], q[1]) for q in edges])
    if g.high():                         # the photo's steps out of the line
        from numpy import convolve
        k = np.hanning(13) / np.hanning(13).sum()
        for i in (0, 1):
            e[:, i] = convolve(np.pad(e[:, i], 6, "edge"), k, "valid")
    rings = []
    for a, (x0, x1), (_, _, c, slope) in zip(t, e, edges):
        half = 14.4 + 1.3 * math.sin(math.pi * min(1, a * 1.15)) - .5 * (a > .97)
        r = g.ring("z", 0, x0, x1, half, 9.5, 7.5, n)
        r[:, 2] = c[1] + slope * (r[:, 0] - c[0])
        rings.append(r)
    loft(rings, "Grip")
    base = [np.array(rings[-1]), np.array(rings[-1])]
    for r, (dz, k) in zip(base, ((-.4, 1.03), (-4.2, .96))):
        m = r.mean(0)
        r[:, :2] = m[:2] + (r[:, :2] - m[:2]) * k
        r[:, 2] += dz
    loft(base, "Polymer", .6)
    slab([(-84, -33.8), (-19, -33.8), (-19, -36.4), (-78, -38.4)], 25, "Steel", .4)       # the plate it hangs from


def guard():
    path = [(49, -35.9), (42.5, -36.6), (39.6, -39.6), (38.1, -45), (37.9, -61), (35.4, -66.4), (30, -69.4), (23, -70.3),
            (0, -70.5), (-6.6, -69), (-11.6, -64.6), (-14.4, -58), (-15.4, -48), (-15.8, -36)]
    g.strip(g.smooth(uv(path), 6.), 2.5, 16.5, "Steel", .5)
    slab([((u - 716) / 1.885, (231.75 - v) / 1.885) for u, v in ((706, 296), (721, 296), (723, 312), (729, 330), (738, 348), (737, 355), (730, 354),
                                                                 (720, 338), (711, 322), (705, 308))], 7., "Bolt", .9)
    # The magazine catch, with a paddle wide enough for a gloved thumb.
    slab([(53.6, -34), (60.4, -34), (60.4, -47), (58.6, -57), (54.8, -58.6), (52.6, -56), (54, -46)], 8, "Steel", .7)
    slab([(53.4, -48.5), (56.4, -48.5), (55.6, -59.4), (51.8, -58.4)], 21, "Steel", .8)


def magwell():
    ob = slab([(60.6, -33.4), (60.6, -45.5), (63.4, -49.2), (167, -47.4), (175, -41.5), (175, -33.4)], 36.4, "Alloy", 1.)
    cut(ob, gap(66.4, -60, 165.4, -37, -15.6, 15.6))
    plate(66.4, -38, 165.4, -36.9, 31, "Dark", 0)
    for s in SIDES:
        for x in (69.5, 169.6):
            screw(x, -39.6, 2.2, s * 18.2, .35, "Steel", x + s)


# ---------------------------------------------------------------- magazine
REAR = [(70, -19), (67.5, -40), (69.6, -62), (77, -80), (87, -99), (99.2, -127.5), (111.4, -154.5), (125, -181), (140, -206), (155.4, -228.2)]
FORE = [(158, -19), (162.4, -40), (163.2, -62), (165.8, -79), (172., -100), (183., -126), (196.5, -150.8), (208, -170), (218.6, -187.2)]
AXIS = np.array([.547, -.837])          # down its lower end


def edge(points, t):
    p = np.array(points)
    s = np.concatenate(([0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))))
    s /= s[-1]
    return np.stack([g.curve(np.atleast_1d(t), s, p[:, i]) for i in (0, 1)], 1)


def magazine():
    n = 88 if g.high() else 12
    # Ribs down both edges, from the well to the floor plate; plain where it goes into the gun.
    first, last, count = .27, .955, 13
    pitch = (last - first) / count
    keys = [(0, 0), (.12, 0), (first - .02, 0)]
    for i in range(count):
        a = first + i * pitch
        keys += ([(a, 0), (a + pitch * .10, 1.), (a + pitch * .34, 1.), (a + pitch * .46, 0), (a + pitch * .72, 0)] if g.high() else
                 [(a, 0), (a + pitch * .22, 1.), (a + pitch * .46, 0)])
    keys += [(last + .012, 0), (1., 0)]
    t, dip = np.array(keys).T
    r, f = edge(REAR, t), edge(FORE, t)
    rings = []
    for a, d, p, q in zip(t, dip, r, f):
        run = q - p
        width = np.linalg.norm(run)
        s = g.ring("z", 0, 1.7 * d, width - 1.7 * d, 14.2 if a < .2 else 15., 4.2, 4.2, n)
        rings.append(np.stack((p[0] + run[0] / width * s[:, 0], s[:, 1], p[1] + run[1] / width * s[:, 0]), 1))
    ob = loft(rings, "Magazine")
    # Between the lips lies the top shell.
    cut(ob, gap(74.5, -31, 146, 0, -10.6, 10.6))
    if g.high():
        for s in SIDES:
            for lo, hi, k0, k1 in ((.17, .83, .30, .955), (.255, .30, .335, .92), (.70, .745, .335, .92)):
                quad = panel(lo, hi, k0, k1)
                hs.cut(ob, recess(quad, s * 15., 1.2 if hi - lo > .3 else 2.1, 1.5 if hi - lo > .3 else .9))
    a, b = np.array(REAR[-1]), np.array(FORE[-1])
    d = (b - a) / np.linalg.norm(b - a)
    q = [a - d * 2.6 - AXIS * 1.2, b + d * 2.4 - AXIS * 1.2, b + d * 2.4 + AXIS * 6.6, b - d * 3 + AXIS * 9., a + d * 3 + AXIS * 9., a - d * 2.6 + AXIS * 6.6]
    slab([tuple(p) for p in q], 33.4, "Magazine", 1.1)
    turned([(72.2, 11.3), (73.4, 11.3), (73.6, 10.7), (86.2, 10.7)], "Brass", -27., b=.15, verts=28)
    m = (a + b) / 2 - AXIS * 20
    letters("10x12/76", m[0], m[1], 2.6, 14.1)


def recess(poly, y, depth, draft):
    """gunkit's pocket for a shape that isn't square to the gun: its wall leans in by `draft` all the way round."""
    p = np.array(poly, float)
    a, b = p - np.roll(p, 1, 0), np.roll(p, -1, 0) - p
    a, b = (v / np.linalg.norm(v, axis=1)[:, None] for v in (a, b))
    n = np.stack((a[:, 1] + b[:, 1], -a[:, 0] - b[:, 0]), 1)
    n /= (np.linalg.norm(n, axis=1) ** 2 / 2)[:, None]
    area = np.sum(p[:, 0] * np.roll(p[:, 1], -1) - p[:, 1] * np.roll(p[:, 0], -1))
    n, s = n * (-1 if area > 0 else 1), 1 if y > 0 else -1
    rings = []
    for down, leans in ((-.4, 0), (-.03, 0), (.25, .12), (.6, .34), (.88, .66), (1., 1.)):
        q = p + n * leans * draft
        rings.append(np.stack((q[:, 0], np.full(len(q), y - s * down * depth), q[:, 1]), 1) * MM)
    import bmesh
    bm = bmesh.new()
    vs = [[bm.verts.new(c) for c in r] for r in rings]
    for u, w in zip(vs[:-1], vs[1:]):
        for i in range(len(u)):
            j = (i + 1) % len(u)
            bm.faces.new((u[i], u[j], w[j], w[i]))
    bm.faces.new(vs[0][::-1])
    bm.faces.new(vs[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return hs.mesh_object("recess", bm)


def panel(lo, hi, k0, k1):
    """A patch of the magazine's side: lo..hi across it, k0..k1 down it, following its curve."""
    t = np.linspace(k0, k1, 12)
    r, f = edge(REAR, t), edge(FORE, t)
    left, right = r + (f - r) * lo, r + (f - r) * hi
    c = np.concatenate((left, right[::-1]))
    return [tuple(p) for p in c]


def tinted(parent):
    """The top shell's hull and the cloth tape: the game colours them for the loaded shell, so they have no texture."""
    hs.set_detail(hs.LOW)
    hull = hs.lathe_x("shell_hull", [(x * MM, r * MM) for x, r in ((85.9, 10.1), (136, 10.1), (138.2, 9.2), (139.1, 5.5), (139.2, 0.))], 28)
    hull.location.z = -27. * MM
    t = np.array([.590, .652])
    r, f = edge(REAR, t), edge(FORE, t)
    rings = []
    for p, q in zip(r, f):
        run = (q - p) / np.linalg.norm(q - p)
        s = g.ring("z", 0, -.45, np.linalg.norm(q - p) + .45, 15.4, 4.4, 4.4, 20)
        rings.append(np.stack((p[0] + run[0] * s[:, 0], s[:, 1], p[1] + run[1] * s[:, 0]), 1) * MM)
    tape = loft([v / MM for v in rings], "Rubber")
    tape.name = tape.data.name = "mag_tape"
    hs.PARTS.clear()
    for ob, colour, rough in ((hull, (.6, .05, .04), .45), (tape, (.6, .05, .04), .85)):
        ob.data.materials.clear()
        ob.data.materials.append(hs.material(ob.name, colour, rough, 0))
        for mod in list(ob.modifiers):
            ob.modifiers.remove(mod)
        ob.data.shade_smooth()
        ob.data.set_sharp_from_angle(angle=math.radians(40))
        ob.parent = parent
    return [hull, tape]


# ---------------------------------------------------------------- the carrier
def carrier():
    across(rounded(12.2, 6.2, 26.5, 2., 8.), 49, 159, "Bolt", .4)
    turned([(118, 8.6), (143, 8.6)], "Bolt", 12.5, -4.8, .4, 28)
    # The handle is turned up beside the cover, as on a Galil: either hand can reach it, and from behind the gun it is
    # the one working part in plain sight. Its top stays under the sight line and clear of the scope's rings.
    plate(142, 7.6, 158, 16.8, 20., "Bolt", 1., -20., 1.8)
    g.turned([(6.4, 5.6), (7.2, 6.4), (19, 6.4), (19.8, 5.7), (21.4, 5.7), (22.2, 6.6), (42.4, 6.6), (43.8, 5.8), (44.6, 4.2)], "Bolt",
             (150 * MM, -27.6 * MM, 0), "z", .2, 24, relief=lambda x, t, r: (g.knurl(1.6, .4)(x, t, r) if 23.4 < x < 41.4 else 0.))


# ---------------------------------------------------------------- hinge and stock
TUBE = -13.5


def hinge():
    ob = across(rounded(15.2, -33.4, 2.6, 2.4, 3.2), -110, -88, "Hinge", .6)
    cut(ob, hs.cyl_x("socket", 10.6 * MM, -120 * MM, -98 * MM, 32, z=TUBE * MM), gap(-103.5, -9.5, -95, -3.5, 13.6, 30, 1.))
    turned([(-99, 10.4), (-98, 10.4)], "Dark", TUBE, b=0, verts=20)
    turned([(-109.2, 4.), (-108.4, 4.7), (-98.5, 4.7)], "Steel", TUBE, b=.2, verts=20)
    for z0, z1 in ((-31.8, -22.6), (-9.6, 1.2)):
        g.turned([(z0, 4.4), (z1, 4.4)], "Hinge", (-106.4 * MM, 17.4 * MM, 0), "z", .5, 20)
    g.turned([(-32.8, 2.2), (2.2, 2.2)], "Rivet", (-106.4 * MM, 17.4 * MM, 0), "z", .4, 14)
    pin(-99.3, -6.5, 2.6, 13.7, 1., "Rivet")
    pin(-97.5, -25.5, 4.4, -15.2, 2.6, "Steel", .8, 20)          # the button that lets it fold
    for s in SIDES:
        screw(-92.6, -26.5, 2.4, s * 15.2, .3, "Steel", 1.1 * s)


def stock():
    flange = across(rounded(15.4, -33.4, 2.6, 3.4, 3.4), -118.4, -110.5, "Hinge", .6)
    g.turned([(-21.6, 4.4), (-10.6, 4.4)], "Hinge", (-106.4 * MM, 17.4 * MM, 0), "z", .5, 20)
    slab([(-118, -21.6), (-108, -21.6), (-108, -10.6), (-118, -10.6)], 5, "Hinge", .6, 16.2)
    turned([(-127, 16.), (-126.4, 16.7), (-119.2, 16.7), (-118.4, 16.)], "Steel", TUBE, b=.2, verts=44, relief=lambda x, t, r:
           (-1.5 * (np.cos(8 * t) > .82) if x < -122 else 0.))
    turned([(-330, 14.6), (-126.6, 14.6)], "Alloy", TUBE, b=.2, verts=44)
    key = plate(-240, -32.4, -127, -25, 11, "Alloy", .5, 0, 1.)
    for i in range(6):
        cut(key, hs.cyl_z("stop", 3.2 * MM, 6 * MM, ((-140 - 17 * i) * MM, 0, -33 * MM), 20))
    # The sliding stock: a sleeve on the tube, a cheek on top, the window under it.
    n = 72 if g.high() else 16
    st = [(-202.4, -33., 3.4, 17.8), (-203.6, -33.8, 4.6, 19.), (-212.6, -33.8, 5., 19.3), (-213.8, -32.6, 3.7, 18.), (-216.4, -32.6, 3.8, 18.),
          (-217.8, -33.8, 5.1, 19.2), (-232, -33.8, 5.4, 19.2), (-316, -33.8, 6.8, 19.), (-335, -33.4, 6.8, 18.8)]
    sleeve = loft([tube_section(x, z0, z1, w, 6., 9.5, n) for x, z0, z1, w in st[::-1]], "Polymer")
    if g.high():
        cut(sleeve, hs.cyl_x("mouth", 15.1 * MM, -215 * MM, -195 * MM, 48, z=TUBE * MM))
        for s in SIDES:
            for x in (-236, -262, -288):
                hs.cut(sleeve, g.pocket(rect(x - 20, -16.6, x, -9.4, 3.5), s * 19., 1.8, 1.))
    else:
        turned([(-203.4, 15.2), (-202.9, 15.2)], "Dark", TUBE, b=0, verts=16)
    frame_ = slab([(-206, -30), (-206, -37.5), (-216, -44), (-232, -48), (-312, -94), (-321, -98.6), (-336, -99), (-336, -30)], 24, "Polymer", 1.6)
    cut(frame_, g.solid(uv(soft([(-247, -36.5), (-318, -36.5), (-318, -84), (-311, -82.5)], 5.)), 60))
    plate(-337, -99.4, -320.5, 2, 33, "Polymer", 2.2)
    slab([(-207, -36), (-240, -36), (-246, -39), (-243, -43.5), (-214, -43.5), (-207, -40)], 13, "Steel", .9)       # its release
    for s in SIDES:
        cup = turned_y(-328.6, -14, [(16.6, 5.6), (17.3, 5.3)], "Hinge", s)
        pin(-328.6, -14, 3.7, s * 17.3, .06, "Dark", 0)
    # The pad: ribbed rubber, a little hollow for the shoulder.
    z = np.linspace(4.4, -98.6, 45 if g.high() else 12)
    a = np.linspace(-1, 1, len(z))
    back = -345.6 + 2.4 * (1 - a * a) + 2.4 * np.abs(a) ** 9
    if g.high():
        back = back + .55 * (np.arange(len(z)) % 2)
    slab([(-336.6, 4.4), *zip(back, z), (-336.6, -98.6)], 36, "Rubber", 1.8)


def turned_y(x, z, prof, kind, s):
    p = [(s * a, r) for a, r in prof]
    return g.turned(sorted(p), kind, (x * MM, 0, z * MM), "y", .2, 20)


def soft(pts, r):
    """The polygon with its corners rounded by about r mm."""
    n, out = 5 if g.high() else 2, []
    for i, p in enumerate(pts):
        a, p, b = np.array(pts[i - 1], float), np.array(p, float), np.array(pts[(i + 1) % len(pts)], float)
        a, b = (p + (q - p) / np.linalg.norm(q - p) * min(r, np.linalg.norm(q - p) * .45) for q in (a, b))
        out += [tuple((1 - k) ** 2 * a + 2 * k * (1 - k) * p + k * k * b) for k in np.linspace(0, 1, n + 1)]
    return out


# ---------------------------------------------------------------- the slug scope: a PSO on a quick-release mount
def optic():
    z = SCOPE
    ob = across(mirrored([(11.2, 39.2), (13.8, 40.2), (13.8, 46.6), (12, 48.4)]), -36, 66, "Mount", .5)
    cut(ob, gap(-60, 30, 90, RAIL, -10.75, 10.75), gap(-8, 45.8, 38, 60, -60, 60, 1.5))
    for x in (-30, 45):
        cut(slab([(x - 1, 46), (x + 17, 46), (x + 15.4, 60), (x + .6, 60)], 21, "Mount", .5), hs.cyl_x("t", 13 * MM, -.2, .2, 32, z=z * MM))
        turned([(x, 16.4), (x + .5, 16.9), (x + 15.5, 16.9), (x + 16, 16.4)], "Mount", z, b=0, verts=48)
        for s in SIDES:
            plate(x + .6, z - 5, x + 15.4, z + 5, 5, "Mount", .5, s * 17.2)
            if g.high():
                plate(x + .2, z - .3, x + 15.8, z + .3, 4.6, "Dark", 0, s * 17.9)
            for dx in (4.4, 11.6):
                g.turned([(z + 4.6, 2.1), (z + 6.2, 2.1)], "Steel", ((x + dx) * MM, s * 17.4 * MM, 0), "z", .2, 10)
    for x in (-22, 53):                       # throw levers on the left
        pin(x, 43.4, 5., 13.8, 2.4, "Mount", .5, 20)
        slab([(x - 2, 41), (x + 4, 40.6), (x + 22, 41.4), (x + 23, 43.4), (x + 21, 45.4), (x + 3, 46.2), (x - 3, 46)], 2.4, "Steel", .7, 17.2)
        pin(x, 43.4, 3., 18.4, .8, "Steel", .3)

    cup = turned([(-157, 18.6), (-156, 20.6), (-153, 21.5), (-139, 20.8), (-129, 19.2), (-121, 17.8)], "Rubber", z, b=0, verts=52, relief=lambda x, t, r:
                 (.8 * abs(math.sin((x + 150) * math.pi / 7)) if -150 < x < -129 else 0.))
    cut(cup, hs.cyl_x("eye", 15. * MM, -170 * MM, -126.4 * MM, 40, z=z * MM))
    turned([(-128.1, 14.8), (-127.5, 14.8)], "Glass", z, b=0, verts=36)          # equipment_finish.gd's OCULARS
    turned([(-124, 17.6), (-120, 18.2), (-99, 18.2), (-93, 16.), (-85, 13.2)], "Optic", z, b=0, verts=52, relief=lambda x, t, r:
           (g.knurl(1.7, .4)(x, t, r) if -117 < x < -104 else 0.))
    turned([(-87, 13.), (97, 13.)], "Optic", z, b=0, verts=52)
    turned([(95, 13.1), (103, 14.), (113, 16.8), (118, 17.6), (156, 17.6), (157, 17.)], "Optic", z, b=0, verts=52)
    turned([(156.7, 16.), (157.05, 16.)], "Dark", z, b=0, verts=36)
    n = 64 if g.high() else 20
    loft([tube_section(x, z0, z1, w, 5., 5., n) for x, z0, z1, w in
          ((-11, 62.6, 86.6, 14.8), (-7, 60.8, 89.8, 16.2), (33, 60.8, 89.8, 16.2), (37, 62.6, 86.6, 14.8))], "Optic")
    flute = lambda lo, hi, k: (lambda x, t, r: (-.75 * (np.cos(k * t) > .15) if lo < x < hi else 0.))
    g.turned([(89.4, 14.4), (90.4, 14.4), (90.6, 13.), (92, 13.), (92.2, 14.2), (106.4, 14.2), (107.4, 13.4), (107.6, 9.), (109.6, 9.), (110.2, 8.2)],
             "Optic", (13 * MM, 0, 0), "z", 0, 32, flute(97, 106, 26))
    g.turned([(15.8, 10.4), (17.6, 10.4), (17.8, 9.4), (18.6, 9.4), (18.8, 10.2), (28, 10.2), (29, 9.4), (29.2, 6), (31, 6)],
             "Optic", (13 * MM, 0, z * MM), "y", 0, 28, flute(21, 27.6, 20))
    if g.high():
        for a in range(-75, 80, 15):
            r = math.radians(180 + a)
            m = hs.box("m", (.3 * MM, .35 * MM, (3.4 if a % 45 == 0 else 2.) * MM), (0, 0, 0))
            m.data.transform(Matrix.Translation(((13 + math.cos(r) * 14.2) * MM, math.sin(r) * 14.2 * MM, 95 * MM)) @ Matrix.Rotation(r, 4, "Z"))
            g.fin(m, "Mark", 0)
    g.turned([(12, 6.2), (21.4, 6.2), (21.6, 6.8), (24, 6.8)], "Optic", (-46 * MM, 0, (z - 2) * MM), "y", .2, 24)
    g.turned([(23.8, 2.2), (24.3, 2.2)], "Lamp", (-46 * MM, 0, (z - 2) * MM), "y", 0, 16)
    letters("ПСО-1  1x24", 74, z, 2.7, 13.05, "Mark")
    letters("№ 7412", -68, z, 2.2, 13.05, "Mark")


GROUPS = [("body", [receiver, lever, cover, rear_sight, handguard, barrel, front_sight, brake, weapon_light, grip, guard, magwell, hinge]),
          ("slide", [carrier]), ("magazine", [magazine]), ("stock", [stock]), ("optic", [optic])]


def closeup(c, normal, name):
    """More texture for what sits near the eye: the back, the top and the left side."""
    f = 1.
    if -.13 < c.x < .19 and (normal.z > .3 or normal.y > .5):
        f *= 1.45
    elif c.x > .4 or normal.z < -.6:
        f *= .75
    if c.y > 1.05:                    # the scope only rides along with slugs
        f *= .72
    elif c.y > .75:                   # the stock runs back under the eye; its butt is behind it
        f *= .55 if c.x < -.30 else 1.25 if normal.z > -.3 else .8
    return f


REACH = {"body": 50, "slide": 37, "magazine": 17.5, "stock": 24, "optic": 33}          # how far out each part may stand, mm


def checked(groups, detail, build=g.assemble):
    """Builds, and stops if a cut went wrong: that always shows as something sticking out."""
    ob = build(groups, detail)
    part = np.empty(len(ob.data.polygons), np.int32)
    ob.data.attributes["part_id"].data.foreach_get("value", part)
    for i, (name, _) in enumerate(groups):
        ys = [abs(ob.data.vertices[v].co.y - i * g.SPREAD) for p in np.nonzero(part == i)[0][::7] for v in ob.data.polygons[p].vertices]
        if max(ys) > REACH[name] * MM:
            raise SystemExit("a cut failed: %s reaches %.1f mm out. Run it again." % (name, max(ys) / MM))
    return ob


if __name__ == "__main__":
    where = option("--preview", "")
    if where:
        low = option("--detail", "high") == "low"
        groups = [q for q in GROUPS if q[0] not in option("--without", "").split(",")]
        g.SPREAD = 0.
        ob = checked(groups, hs.LOW if low else hs.HIGH)
        if low:
            g.cull(ob)
            print("after the cull:", bake.tri_count(ob))
        g.snapshots([ob], where, option("--views", "side,left,eye,rear,right,front").split(","), option("--detail", "high"))
    else:
        path = os.path.abspath(option("--out", "assets/weapons/saiga12k/saiga12k.gltf"))
        assemble = g.assemble
        g.assemble = lambda groups, detail: checked(groups, detail, assemble)
        parts = g.produce(GROUPS, hs.LOW, "saiga12k", path, os.path.join(HERE, "finish.py"), option("--maps", "/tmp/saiga12k_maps"),
                          int(option("--bake", 4096)), 2048, boost={"Dark": .3, "Glass": .5, "Rubber": .7, "Cover": 1.15, "Rail": 1.2, "Bolt": 1.1},
                          closeup=closeup, margin=.0012, lamps=4.)
        bake.export_gltf_many(parts + tinted(next(p for p in parts if p.name == "magazine")), path)
