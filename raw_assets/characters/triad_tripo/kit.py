"""Fitted street gear. Author in mm, +X screen right, +Y up, +Z toward viewer.
The same triangles are joined to the intact body and the correct detached part.
Tile coordinates are in the second UV square (see triad_finish.gdshaderinc).
"""
import math
import bpy
from mathutils import Vector as V, Matrix
from mathutils.bvhtree import BVHTree
from mathutils.interpolate import poly_3d_calc

X, Y, Z = V((1, 0, 0)), V((0, 1, 0)), V((0, 0, 1))
TO_GAME = Matrix(((1, 0, 0), (0, 0, 1), (0, -1, 0)))
BLACK, GUN, STEEL, BRASS, LACQUER, BONE, GLASS, LIGHT = range(8)
HIDE, GRIP, WEB, LINING, WIRE, CERAMIC, DYE, WHITE = range(8, 16)
SEAL, SERIAL, WARNING, TEETH, COIL, SLOT, CHARM, CLASP = range(16, 24)
RANK, KNIT, POCKET, RED, MESH, TAPE = range(26, 32)


def ring(n, rx=1, ry=1):
    return [(rx * math.cos(t * math.tau / n), ry * math.sin(t * math.tau / n)) for t in range(n)]


def outline(w, h, c):
    a, b = w / 2, h / 2
    if not c:
        return [(-a, -b), (a, -b), (a, b), (-a, b)]
    c = min(c, a * .95, b * .95)
    return [(-a+c, -b), (a-c, -b), (a, -b+c), (a, b-c), (a-c, b), (-a+c, b), (-a, b-c), (-a, -b+c)]


class Part:
    def __init__(self, bone):
        self.bone = bone
        self.points, self.weights, self.faces, self.tiles = [], [], [], []

    def vertex(self, point, weights=None):
        self.points.append(TO_GAME.transposed() @ V(point) * .001)
        self.weights.append(weights or {self.bone: 1})
        return len(self.points) - 1

    def face(self, ids, tile, uv=None, smooth=False):
        self.faces.append(ids)
        self.tiles.append((tile, uv or [(0, 1), (1, 1), (1, 0), (0, 0)], smooth))

    def bridge(self, a, b, tile, smooth=False, v0=0, v1=1):
        # A continuous strip only needs one UV seam. Keeping each face
        # on a separate island duplicates most of a glove at export.
        n = len(a)
        for i in range(n):
            j = (i + 1) % n
            u, w = i/n, (i+1)/n
            uv = [(u, v0), (w, v0), (w, v1), (u, v1)] if smooth else None
            self.face((a[i], a[j], b[j], b[i]), tile, uv, smooth)

    def cap(self, ids, profile, tile):
        x, y = zip(*profile)
        w, h = max(x) - min(x), max(y) - min(y)
        self.face(ids, tile, [((u - min(x)) / w, (max(y) - v) / h) for u, v in profile])

    def plate(self, center, profile, depth, tile, bevel=0, edge=GUN, axis=Z, right=X, weights=None):
        """Extruded outline in a local plane, front face at center."""
        normal = V(axis).normalized()
        up = normal.cross(right).normalized()
        right = up.cross(normal)
        scale = max(.1, 1 - bevel / max(1, min(max(abs(x) for x, y in profile),
                                                max(abs(y) for x, y in profile))))
        def layer(z, k):
            return [self.vertex(V(center) + right * (x*k) + up * (y*k) + normal*z, weights) for x, y in profile]
        back = layer(-depth, 1)
        front = layer(-bevel, 1)
        self.bridge(back, front, edge)
        self.cap(back[::-1], profile[::-1], edge)
        if bevel:
            lip = layer(0, scale)
            self.bridge(front, lip, edge)
            front = lip
        self.cap(front, profile, tile)

    def box(self, center, w, h, depth, tile, cut=0, **kw):
        self.plate(center, outline(w, h, cut), depth, tile, **kw)

    def disk(self, center, r, d, tile, n=10, **kw):
        self.plate(center, ring(n, r, r), d, tile, **kw)

    def tube(self, path, radii, tile, n=6, ref=X, weights=None):
        """Successive elliptical sections normal to a polyline."""
        p = list(map(V, path))
        for i, center in enumerate(p):
            forward = (p[min(i+1, len(p)-1)] - p[max(i-1, 0)]).normalized()
            up = forward.cross(ref).normalized()
            ref = up.cross(forward)
            r = radii[i] if isinstance(radii, list) else radii
            shape = ring(n, *(r if isinstance(r, tuple) else (r, r)))
            row = [self.vertex(center+ref*x+up*y, weights[i] if weights else None) for x, y in shape]
            if i:
                self.bridge(prev, row, tile, True, 1-(i-1)/(len(p)-1), 1-i/(len(p)-1))
            else:
                self.cap(row[::-1], shape[::-1], tile)
            prev = row
        self.cap(row, shape, tile)

    def transform(self, basis, pos):
        self.points = [basis @ v + pos for v in self.points]

    def append_to(self, obj):
        me = bpy.data.meshes.new("kit")
        me.from_pydata(self.points, [], self.faces)
        uv = me.uv_layers.new(name=obj.data.uv_layers.active.name)
        for poly, (tile, coords, smooth) in zip(me.polygons, self.tiles):
            poly.use_smooth = smooth
            assert len(poly.loop_indices) == len(coords)
            for i, (u, v) in zip(poly.loop_indices, coords):
                uv.data[i].uv = (1 + (tile % 8 + .06 + .88*u)/8, .5 - (tile // 8 + .06 + .88*v)/8)
        gear = bpy.data.objects.new("kit", me)
        bpy.context.scene.collection.objects.link(gear)
        for i, weights in enumerate(self.weights):
            for bone, value in weights.items():
                if value > 0:
                    g = gear.vertex_groups.get(bone) or gear.vertex_groups.new(name=bone)
                    g.add([i], value, "REPLACE")
        bpy.ops.object.select_all(action="DESELECT")
        gear.select_set(True)
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.join()
        obj.data.calc_loop_triangles()


class Surface:
    def __init__(self, obj):
        self.obj = obj
        self.v = [TO_GAME @ v.co * 1000 for v in obj.data.vertices]
        self.faces = [p.vertices[:] for p in obj.data.polygons]
        self.tree = BVHTree.FromPolygons(self.v, self.faces)

    def at(self, x, y, sign=1):
        p, _, face, _ = self.tree.ray_cast(V((x, y, sign*480)), -sign*Z)
        if p is None:
            raise ValueError(f"{self.obj.name}: missed fabric at {x}, {y}")
        return p.z, face

    def weights(self, x, y, sign=1):
        z, face = self.at(x, y, sign)
        ids = self.faces[face]
        bary = poly_3d_calc([self.v[i] for i in ids], V((x, y, z)))
        weights = {}
        for i, t in zip(ids, bary):
            for g in self.obj.data.vertices[i].groups:
                bone = self.obj.vertex_groups[g.group].name
                weights[bone] = weights.get(bone, 0) + t * g.weight
        return weights


def glove(side, rest, accent):
    """Grip frame of the clips. Along the palm is Y, dorsal is Z."""
    hand, fingers = "hand." + side, "fingers." + side
    sign = 1 if side == "L" else -1
    p = Part(hand)
    p.tube([(0, -20, 0), (0, 3, 0), (0, 21, -1), (0, 62, -2), (0, 84, -3), (0, 93, -6)],
           [(34, 31), (34, 27), (35, 22), (43, 19), (40, 17), (33, 12)], HIDE, 10)
    p.tube([(0, -14, 0), (0, 1, 0), (0, 10, 0)], [(37, 34), (38, 31), (36, 28)], WEB, 10)
    p.box((0, 0, 33), 37, 16, 9, CLASP, 3)
    p.box((0, 49, 20), 58, 48, 10, GRIP, 9, bevel=3)
    p.box((0, 54, 21), 34, 19, 3, SERIAL)
    # The tips curl around the weapon in the rest pose. The second and
    # third phalanges can still lift with the animated fingers bone.
    for i, x in enumerate((29, 10, -10, -29)):
        k = (1, 1.04, .98, .82)[i]
        x *= sign
        y = 83 - (5 if i == 3 else 0)
        path = [(x, y-12, 2), (x, y+5, -1), (x, y+19*k, -20*k),
                (x, y+17*k, -38*k), (x, y+2*k, -52*k), (x, y-12*k, -50*k), (x, y-16*k, -48*k)]
        p.tube(path, [10, 10.7, 10.1, 9.7, 9.2, 8, 5], GRIP, 6,
               weights=[{hand: 1}, {hand: .5, fingers: .5}] + [{fingers: 1}] * 5)
        p.box((x, y-4, 15), 15, 17, 7, accent if i == 0 else GUN, 4)
    p.tube([(sign*x, y, z) for x, y, z in [(19, 16, -5), (33, 33, -15), (43, 49, -31),
            (42, 66, -43), (36, 82, -48), (32, 88, -48)]], [18, 18, 14, 12, 11, 7], HIDE, 7)
    p.transform(rest[hand].to_3x3() @ TO_GAME, rest[hand].translation)
    return p


# Height at the pupil, left/right orbital equipment, jaw, chest rig, metal.
# The Grenadiers retain the black bandana and get a blast shield or a respirator.
STYLES = {
    "jet_pilot":            (1658, "",         "",       "flight",  BRASS),
    "gun_bomber":           (1658, "optic",    "",       "field",   CERAMIC),
    "gun_hoodie":           (1654, "",         "filter", "field",   BRASS),
    "gun_older":            (1649, "round",    "",       "radio",   BRASS),
    "sum_hawaii":           (1643, "shield",   "bite",   "purse",   BONE),
    "sum_singlet":          (1653, "socket",   "",       "sling",   STEEL),
    "enf_track":            (1648, "socket",   "",       "carrier", CERAMIC),
    "enf_hoodie":           (1655, "optic",    "filter", "carrier", STEEL),
    "lantern_sport":        (1651, "shield",   "",       "field",   DYE),
    "lantern_denim":        (1657, "",         "bite",   "field",   DYE),
    "hatchet":              (1651, "",         "fang",   "rosary",  LACQUER),
    "red_pole":             (1661, "round",    "",       "pin",     BRASS),
    "incense_master":       (1649, "socket",   "",       "rosary",  BRASS),
    "gun_older_bandana":    (1649, "shield",   "",       "sling",   BRASS),
    "sum_singlet_bandana":  (1653, "",         "filter", "sling",   STEEL),
}


def eyepiece(p, surf, eye, style, trim):
    """A stepped lens in a scalloped socket. Lead the power cable back to a
    receiver behind the temple instead of ending it at the edge of the lens."""
    s = -1 if style == "optic" else 1
    x = 32 * s
    z = surf.at(x, eye)[0]
    nose = surf.at(0, eye)[0]
    r = 25 if style == "optic" else 17
    axis = V((.21*s, .015, 1)).normalized()
    at = V((x, eye, z + 5))
    pts = [(-24, -9), (-16, -22), (3, -31), (23, -25), (39, -5), (35, 20), (9, 26), (-17, 20)]
    if s < 0:
        pts = [(-u, v) for u, v in pts[::-1]]
    p.plate(at, [(u*r/25, v*r/25) for u, v in pts], 18, GUN, 2, BLACK, axis)
    for h, size, mat in [(5, .96, trim), (8, .83, BLACK), (10, .64, COIL),
                         (11, .50, LIGHT), (12, .41, GLASS), (13, .24, LIGHT), (14, .11, WHITE)]:
        p.disk(at + axis*h, r*size, 5, mat, 16 if size > .7 else 12, axis=axis, edge=GUN)
    for i in (-1, 1):
        p.disk(at + axis*5 + Y*(r*.78*i) + X*(r*.56*s), 2, 4, STEEL, 6, axis=axis)
    temple = surf.at(s*63, eye+3)[0]
    for off in (-1, 1):
        p.tube([(x+s*r*.72, eye+off*6, z+2), (s*61, eye+off*8, temple+6),
                (s*79, eye+off*10+4, temple-11), (s*88, eye+off*9+7, nose-82)],
               3 if off > 0 else 4, WIRE if off > 0 else BLACK, ref=Y)
    p.box((s*67, eye, temple+3), 21, 21, 14, CLASP, 4, axis=V((s, 0, .7)))
    p.box((s*69, eye, temple+6), 13, 3, 4, LIGHT, axis=V((s, 0, .7)))
    if style == "optic":
        # Flush lower cheek rail with three small gold contacts.
        p.tube([(s*27, eye-24, z+2), (s*42, eye-34, z-1),
                (s*64, eye-29, temple), (s*74, eye-26, temple-16)], 4.5, GUN, ref=Y)
        for i in range(3):
            p.box((s*(39+i*5), eye-33+i, z+3-i*2), 2.4, 5, 6, BRASS, axis=axis)


def glasses(p, surf, eye, round_lens, trim):
    z = max(surf.at(x, eye)[0] for x in (-31, 0, 31)) + 14
    for s in (-1, 1):
        axis = V((s*.29, 0, 1)).normalized()
        pos = V((s*35, eye, z-8))
        if round_lens:
            p.disk(pos, 27, 6, BRASS, 20, axis=axis, edge=BRASS)
            p.disk(pos+axis*1.5, 24.5, 3, GLASS, 20, axis=axis, edge=BLACK)
            if s == -1:
                p.disk(pos + axis*3 + X*11, 8, 4, COIL, 10, axis=axis)
                p.disk(pos + axis*4 + X*11, 3, 2, LIGHT, 8, axis=axis)
            p.tube([(s*11, eye+5, z), (0, eye+9, z+2)], 2.7, BRASS, ref=Y)
        else:
            pts = [(-39, -2), (-26, -20), (-7, -26), (27, -17), (45, 5), (41, 20), (-38, 15)]
            if s < 0:
                pts = [(-u, v) for u, v in pts[::-1]]
            p.plate(pos, pts, 12, GLASS, 3, BLACK, axis)
            p.box(pos+axis*2+Y*4, 72, 4, 3, LIGHT, axis=axis)
            p.box(pos+axis*3+Y*16, 76, 5, 6, trim, axis=axis)
        p.tube([(s*60, eye+6, z-13), (s*83, eye+7, z-30), (s*93, eye+6, z-60),
                (s*92, eye-4, z-120)], (5, 6), GUN, 6, ref=Y)
        p.box((s*78, eye+5, z-23), 24, 12, 8, trim, 3, axis=V((s, 0, .5)))


def mask(p, surf, eye, style, trim):
    """Contoured nose bridge, wrap-around jaw and inset mouth. The air
    filters stay on the cheek plane, clear of the stock in aim."""
    nose = surf.at(0, eye-27)[0]
    y = eye-72
    z = nose + 12
    bite = style != "filter"
    base = LACQUER if style == "fang" else BLACK
    # Cross sections from the chin to the bridge, following each face.
    profiles = [(34, -65, -31), (57, -48, -11), (72, -16, -2), (77, 22, 0), (65, 42, -3)]
    for j, (width, height, front) in enumerate(profiles):
        row = []
        for t in (-1, -.76, -.43, 0, .43, .76, 1):
            h = y + height + (16 if j == 4 and t == 0 else 0) + abs(t)**2 * (19 if j < 2 else 9)
            depth = z + front - abs(t)**2 * (72 if j > 1 else 52)
            row.append(p.vertex((t*width, h, depth)))
        if j:
            for k in range(len(row)-1):
                p.face((prev[k], prev[k+1], row[k+1], row[k]), base if k in (0, 5) else GUN)
        prev = row
    p.plate((0, y+24, z+4), [(-27, -7), (0, -13), (27, -7), (12, 10), (0, 32), (-12, 10)],
            23, base, 3, trim)
    p.plate((0, y-9, z+5), [(-42, 17), (-33, -15), (0, -26), (33, -15), (42, 17), (0, 9)],
            24, TEETH if bite else SLOT, 2, BLACK)
    p.box((0, y-42, z-2), 38, 14, 19, SERIAL, 5, bevel=1.5, edge=trim)
    for s in (-1, 1):
        axis = V((s*.65, 0, 1)).normalized()
        center = V((s*55, y-6, z-17))
        p.tube([(s*18, y+29, z-3), (s*49, y+37, z-25), (s*72, y+38, z-54),
                (s*83, y+46, z-86), (s*84, y+70, z-119)], (5, 8), HIDE, ref=Y)
        p.tube([(s*13, y-46, z-11), (s*43, y-35, z-20),
                (s*67, y-13, z-52), (s*80, y-7, z-110)], 6, base, ref=Y)
        if bite:
            p.box(center, 34, 40, 20, GUN, 8, bevel=2, edge=base, axis=axis)
            for i in range(3):
                p.box(center+axis*3+Y*(i*8-8), 23, 3, 4, LIGHT if i == 2 else BLACK, axis=axis)
            if style == "fang":
                p.tube([(s*31, y-26, z+2), (s*40, y-11, z+14), (s*47, y+4, z+14),
                        (s*50, y+22, z+6)], [9, 7, 4, .6], BONE, 8)
        else:
            for h, r, tile in [(1, 30, BLACK), (8, 27, trim), (13, 24, GUN), (14, 19, SLOT)]:
                p.disk(center+axis*h, r, 16, tile, 12, axis=axis, edge=tile)
            p.box(center+axis*16-Y*2, 14, 3, 4, LIGHT, axis=axis)


def lantern_cap(p, patrol):
    """Cuffed watch cap or panelled patrol cap. Cover the oblique cut
    through the old hair with a turned-under edge at the brow."""
    crown = [
        (1635, 68, 84, BLACK), (1634, 90, 112, WEB), (1640, 96, 117, GRIP),
        (1679, 96, 118, KNIT), (1684, 93, 115, GRIP), (1684, 88, 110, WEB),
        (1710, 87, 107, KNIT), (1742, 75, 92, KNIT), (1765, 51, 63, KNIT),
        (1777, 24, 31, KNIT), (1779, 5, 6, WEB),
    ]
    if patrol:
        crown = [
            (1636, 67, 83, BLACK), (1637, 92, 112, WEB), (1644, 94, 114, GRIP),
            (1664, 94, 114, WEB), (1668, 92, 112, HIDE), (1727, 89, 108, GRIP),
            (1743, 81, 99, GRIP), (1756, 55, 73, GRIP), (1765, 9, 12, GRIP),
        ]
    for j, (height, width, depth, tile) in enumerate(crown):
        row = []
        for i in range(24):
            a = math.tau*i/24
            z = 12 + depth*math.cos(a) - max(0, height-1690)*.12
            h = height + z*.27 + max(0, z)*.10*max(0, 1710-height)/75 + 3*math.sin(a)
            row.append(p.vertex((width*math.sin(a), h, z)))
        if j:
            for i in range(24):
                k = (i+1) % 24
                u = (i % 6)/6
                p.face((prev[i], prev[k], row[k], row[i]), tile,
                       [(u, 1), (u+1/6, 1), (u+1/6, 0), (u, 0)], True)
        prev = row
    p.cap(row, [(v, -u) for u, v in ring(24)], WEB)
    if patrol:
        # Short curved peak and black underside above the smoked visor.
        for j, (reach, rise) in enumerate([(0, 3), (57, -4), (59, -10), (0, -4)]):
            row = []
            for i in range(-6, 7):
                t = i/6
                row.append(p.vertex((87*t, 1696+rise-19*t*t, 119+reach-(59+.18*reach)*t*t)))
            if j:
                for k in range(12):
                    p.face((prev[k], row[k], row[k+1], prev[k+1]), WEB if j == 1 else BLACK, smooth=True)
            prev = row
    at = V((-56, 1698 if not patrol else 1714, 108))
    axis = V((-.67, .08, .74))
    p.box(at, 39, 29, 16, SERIAL, 2, axis=axis, edge=WEB)
    p.box(at+axis*2+X*17+Z*13, 6, 27, 8, DYE, axis=axis)


def headset(surf, name, eye, optical, jaw, trim):
    p = Part("head")
    if name == "jet_pilot":
        p.tube([(0, 1525, 10), (0, 1549, 9), (0, 1597, 6), (0, 1616, 8)],
               [(92, 102), (97, 116), (101, 125), (94, 114)], HIDE, 20)
        return p
    if name.startswith("lantern_"):
        lantern_cap(p, name == "lantern_sport")
    if name.endswith("_bandana"):
        wrap(p, surf, eye)
    if optical in ("optic", "socket"):
        eyepiece(p, surf, eye, optical, trim)
    elif optical:
        glasses(p, surf, eye, optical == "round", trim)
    if jaw:
        mask(p, surf, eye, jaw, trim)
    # Small frames hook directly over the ears.
    if optical == "round" or name == "sum_hawaii":
        return p
    # Capacitor behind one ear, ceramic shell on a dark pad.
    s = -1 if optical == "optic" else 1
    z = surf.at(0, eye)[0] - 115
    axis = V((s, 0, .24)).normalized()
    pos = V((s*96, eye-4, z))
    if name.startswith("enf_") or name in ("gun_hoodie", "gun_older_bandana", "lantern_denim"):
        for depth, r, mat in [(0, 37, BLACK), (5, 32, GUN), (7, 27, trim), (9, 22, SLOT)]:
            p.disk(pos+axis*depth, r, 24 if not depth else 6, mat, 12, axis=axis, edge=GUN)
        p.box(pos+axis*11-Y*15, 17, 3, 4, LIGHT, axis=axis)
        return p
    if name in ("sum_singlet", "incense_master"):
        p.box(pos, 28, 43, 25, GUN, 7, axis=axis)
        for i in (-1, 0, 1):
            p.box(pos + axis*3 + Y*(i*9), 16, 4, 5, LIGHT if i == 1 else trim, axis=axis)
        return p
    p.box(pos, 52, 64, 24, BLACK, 12, axis=axis)
    p.box(pos+axis*6, 46, 56, 9, SEAL if name == "hatchet" else GUN, 10, bevel=3, edge=trim, axis=axis)
    p.box(pos+axis*9+Y*15, 25, 3, 4, LIGHT, axis=axis)
    p.tube([pos-Y*19, pos-Y*39-Z*8, pos-Y*47-Z*26-X*s*8, pos-Y*41-Z*45-X*s*17, pos-Y*35-Z*63-X*s*41],
           4, WIRE, ref=X)
    return p


def strap(p, surf, start, end, width, tile=WEB, lift=8):
    """Woven ribbon sampled across folds. Skin each edge to the garment."""
    a, b = V(start), V(end)
    direction = (b-a).normalized()
    across = V((-direction.y, direction.x)) * (width*.5)
    rows = math.ceil((b-a).length/18)
    prev = None
    for i in range(rows+1):
        center = a.lerp(b, i/rows)
        row = []
        for k in (-1, 0, 1):
            x, y = center + across*k
            z, _ = surf.at(x, y)
            row.append(p.vertex((x, y, z+lift+2-abs(k)*2), surf.weights(x, y)))
        if prev:
            v = ((i-1) % 4) / 4
            for k in (0, 1):
                u = k/2
                p.face((prev[k], row[k], row[k+1], prev[k+1]), tile,
                       [(u, v), (u, v+.25), (u+.5, v+.25), (u+.5, v)], True)
        prev = row


def field_vest(surf, name):
    """Two flexible mesh panels. The yoke and outside binding turn back
    into the coat. Each webbing course gets a raised edge and a shadow."""
    p = Part("chest")
    lantern = name.startswith("lantern_")
    radio = name in ("lantern_denim", "gun_hoodie")
    # height, inside & outside x, tile up to here. Stitch the webbing
    # between the same vertices as the mesh to keep it seated in motion.
    rows = [(1018, 11, 139, WEB), (1041, 10, 146, TAPE),
            (1110, 9, 151, MESH), (1150, 9, 155, MESH),
            (1176, 9, 156, TAPE), (1208, 9, 157, MESH), (1233, 9, 158, TAPE),
            (1266, 9, 158, MESH), (1290, 9, 158, TAPE),
            (1338, 11, 153, MESH), (1370, 24, 146, MESH),
            (1406, 58, 143, MESH), (1434, 78, 143, TAPE), (1460, 87, 146, WEB)]
    for s in (-1, 1):
        for j, (y, lo, hi, tile) in enumerate(rows):
            row = []
            for i, t in enumerate((0, .1, .34, .56, .8, .92, 1)):
                x = s * (lo + (hi-lo)*t)
                # Bridge the open lapels and the hollow under the sternum.
                z = max(surf.at(x, y)[0], surf.at(s*69, y)[0] - 4 - 38*t*t)
                if name == "lantern_denim" and y < 1240:
                    z = max(z, 132 - 52*t*t)
                pt = V((x, y, z+13+(4 if i in (1, 5) else 0)))
                row.append(p.vertex(pt, surf.weights(x, y)))
            if j:
                for i in range(6):
                    q = (prev[i], prev[i+1], row[i+1], row[i])
                    mat = WEB if i in (0, 5) else tile
                    u = (i-1)*.25 if mat in (TAPE, MESH) else 0
                    w = u+.25 if mat in (TAPE, MESH) else 1
                    v = (y-rows[j-1][0])/150 if mat == MESH else 1
                    uv = [(u, v), (w, v), (w, 0), (u, 0)]
                    p.face(q if s == 1 else q[::-1], mat, uv if s == 1 else uv[::-1], True)
            prev = row
        # Stitched shoulder slings meet the vest above the clavicles.
        for z, h in [(72, 1492), (14, 1515), (-62, 1504), (-113, 1466), (-134, 1398)]:
            row = []
            for i in range(7):
                x = s*(84+10*i)
                row.append(p.vertex((x, h-4*i, z), {"clavicle." + ("L" if s > 0 else "R"): .55, "chest": .45}))
            for i in range(6):
                q = (prev[i], prev[i+1], row[i+1], row[i])
                p.face(q if s == 1 else q[::-1], WEB if i in (0, 5) else GRIP, smooth=True)
            prev = row
        # Sink both ends into the coat at the side seams. The lower
        # strap wraps continuously across the small of the back.
        for y in (1055, 1219):
            points = []
            for i in range(9):
                a = .70 + (math.pi-.70 if y == 1055 else 1.41)*i/8
                n = V((s*math.sin(a), 0, math.cos(a)))
                center = Y*y
                hit = surf.tree.ray_cast(center+n*221, -n, 213)[0]
                depth = (hit-center).length if hit else 142
                if i == 8 and y == 1219:
                    depth -= 24
                points.append(center+n*(depth+2))
            p.tube(points, (18, 4), WEB, 6, ref=Y, weights=[surf.weights(s*75, y)]*len(points))

        def mount(x, y, w, h, depth, tile, lift=15, edge=HIDE):
            x *= s
            normal = V((x/289, 0, 1)).normalized()
            front = max(surf.at(x, y)[0], 121 if name == "lantern_denim" and y < 1240 else 0)
            at = V((x, y, front)) + normal*(depth+lift)
            kw = dict(axis=normal, weights=surf.weights(x, y))
            p.box(at, w, h, depth+14, tile, 6, bevel=3, edge=edge, **kw)
            return at, kw

        # Bellows pockets. Alternating magazine carriers and map pouches.
        twin = (s == 1) == radio
        for x in ((47, 109) if twin else (81,)):
            w = 57 if twin else 123
            at, kw = mount(x, 1101, w, 128 if twin else 105, 37, POCKET)
            n = kw["axis"]
            p.box(at+n*6+Y*30, w, 48, 15, WEB if twin else TAPE, 4, edge=GRIP, **kw)
            p.box(at+n*10+Y*4, 23, 35, 10, CLASP, **kw)
        if s == -1 and radio:
            at, kw = mount(89, 1330, 66, 103, 31, SLOT, edge=GUN)
            p.tube([at+Y*39-Z*11, at+Y*90-Z*17, at+Y*145-Z*48], [7, 5, 3], BLACK)
            p.box(at+kw["axis"]*3+Y*30, 27, 6, 5, LIGHT, **kw)
        else:
            mount(88, 1335, 57, 56, 10, SEAL if s > 0 else SERIAL)
        at, kw = mount(107, 1419, 54, 35, 13, CLASP, edge=GUN)
        if s > 0:
            p.box(at+kw["axis"]*2+Y*11, 21, 4, 5, DYE if lantern else BRASS, **kw)
    for y in (1051, 1217, 1323):
        z = max(surf.at(s*26, y)[0] for s in (-1, 1))
        if name == "lantern_denim" and y < 1240:
            z = max(z, 132)
        at = V((0, y, z+30))
        p.box(at, 85, 26, 21, TAPE, weights=surf.weights(0, y))
        p.box(at+Z*5, 42, 30, 14, CLASP, 3, weights=surf.weights(0, y))
    return p


def load_frame(joints, trim):
    """A narrow powered yoke tied into the carrier. The turbine at the
    shoulder rotates with the upper arm inside the clavicle bracket."""
    p = Part("chest")
    p.box((0, 1320, -221), 141, 316, 86, GUN, 28, bevel=9, edge=BLACK, axis=-Z)
    p.box((0, 1348, -235), 96, 165, 23, SLOT, 13, edge=GUN, axis=-Z)
    p.box((0, 1228, -234), 78, 49, 26, WARNING, 8, axis=-Z)
    for s, side in ((1, "L"), (-1, "R")):
        a, b = [TO_GAME @ joints[j+"."+side]*1000 for j in ("shoulder", "elbow")]
        d = (b-a).normalized()
        z = d.cross(X).normalized()
        theta = math.radians(64 if s > 0 else 14)
        out = z.cross(d)*s*math.cos(theta) + z*math.sin(theta)
        n = d.cross(out)*s
        clav = {"clavicle."+side: 1}
        upper = {"upper_arm."+side: 1}
        # Side-mounted load rail sweeps over the shoulder. The last
        # link follows the arm pivot through the overhead firing pose.
        pivot = a+out*91+d*19
        path = [V((s*x, y, z)) for x, y, z in [
            (45, 1305, -199), (128, 1398, -172), (149, 1498, -107),
            (185, 1523, -65), (231, 1513, -39), (254, 1487, -30)]]
        bind = [{"chest": 1}, {"chest": .6, "clavicle."+side: .4}] + [clav]*4
        p.tube(path+[pivot], (27, 27), GUN, 8, ref=Z, weights=bind+[upper])
        p.tube([q+Z*27+Y*7 for q in path[1:]]+[pivot+n*20], 6, CERAMIC, 6, ref=Z, weights=bind[1:]+[upper])
        p.tube([V((s*x, y, z)) for x, y, z in [
            (67, 1190, -192), (120, 1270, -179), (155, 1370, -161),
            (155, 1490, -84), (158, 1523, 11), (150, 1483, 93), (115, 1379, 133)]],
            [11, 12, 11, 11, 13, 12, 10], BLACK, 6, ref=X,
            weights=[{"chest": 1}]*3+[clav]*3+[{"chest": 1}])
        p.box((s*119, 1385, 147), 50, 106, 61, SLOT, 9, edge=GUN, axis=V((s*.35, 0, 1)))
        p.box((s*122, 1419, 151), 27, 7, 8, LIGHT, axis=V((s*.35, 0, 1)))
        p.box((s*192, 1519, -25), 56, 49, 79, CLASP, 7, edge=trim, weights=clav)
        # Exposed piston rod, locking cuff and concentric drive housing.
        p.bone = "upper_arm."+side
        for k in (-1, 1):
            at = a+out*80+n*k*27
            p.tube([at+d*30, at+d*151], 9, STEEL, 6, ref=n)
            p.tube([at+d*102, at+d*156], 15, GUN, 6, ref=n)
        p.tube([a+d*121, a+d*158], 84, WEB, 10, ref=out)
        p.box(a+d*141+out*94, 100, 42, 41, SERIAL, 6, axis=out, right=out.cross(d))
        for depth, r, mat in ((0, 53, BLACK), (7, 46, GUN), (11, 34, STEEL), (14, 26, COIL), (17, 15, BLACK)):
            p.disk(pivot+out*depth, r, 55 if not depth else 9, mat, 10, axis=out,
                   right=out.cross(d), edge=mat if mat != COIL else GUN)
        p.bone = "chest"
    return p


def sleeve_pocket(side, joints, mark):
    p = Part("upper_arm." + side)
    sign = 1 if side == "L" else -1
    a, b = [TO_GAME @ joints[j+"."+side]*1000 for j in ("shoulder", "elbow")]
    d = (b-a).normalized()
    z = d.cross(X).normalized()
    angle = math.radians(88 if sign > 0 else 43)
    out = z.cross(d)*sign*math.cos(angle) + z*math.sin(angle)
    center = a+d*111+out*82
    kw = dict(axis=out, right=out.cross(d))
    p.box(center, 91, 121, 36, POCKET, 14, bevel=6, edge=GRIP, **kw)
    p.box(center-d*34+out*6, 94, 51, 16, TAPE, 5, **kw)
    p.box(center+d*7+out*7, 43, 51, 9, mark, 3, **kw)
    return p


def flight_jacket(surf):
    """Storm flap, shearling lapels and a pair of parachute buckles.
    The harness and the hose itself live on the removable jet rig."""
    p = Part("chest")
    strap(p, surf, (0, 1413), (0, 997), 56, HIDE, 14)
    strap(p, surf, (4, 1413), (4, 997), 9, BRASS, 18)
    for s in (-1, 1):
        # Turned down collar with a raised piping seam. Form a notch
        # between the oxygen valve and the tie-down over each shoulder.
        rows = [(34, 1386, 130, 18), (71, 1430, 140, 34), (91, 1493, 90, 41),
                (102, 1516, 30, 43), (104, 1520, -46, 46),
                (77, 1523, -88, 44), (0, 1528, -103, 38)]
        for j, (x, y, z, w) in enumerate(rows):
            pt = V((s*x, y, z))
            along = V((s*.93, -.42, 0)) if j < 4 else V((s*.65, -.3, -.7)) if j == 4 else V((0, -.45, -1))
            up = V((0, .35, 1)) if j < 2 else Y
            row = [p.vertex(pt+along*(t*w)+up*h) for t, h in [(-1, -22), (-1, 3), (-.78, 10),
                                                              (.74, 10), (1, 4), (1, -23)]]
            if j:
                for k in range(5):
                    q = (prev[k], prev[k+1], row[k+1], row[k])
                    p.face(q if s > 0 else q[::-1], LINING if 0 < k < 4 else HIDE, smooth=True)
            prev = row
        # Quick release boxes, web tails, deep bellows pouches and straps
        # down to the belt. Avoid rigid bridges over the waist joint.
        center = V((s*106, 1295, 156))
        p.box(center, 68, 99, 50, GRIP, 9, edge=HIDE, bevel=3)
        p.box(center+Z*7+Y*21, 61, 39, 14, CLASP, 6, edge=BRASS)
        p.box(center+Z*9-Y*14, 44, 20, 15, SERIAL)
        p.box(center+Z*10-Y*34, 23, 5, 6, LIGHT)
        strap(p, surf, (s*103, 1260), (s*41, 1000), 45, WEB, 17)
        axis = V((s*.34, 0, 1)).normalized()
        at = V((s*102, 1138, 172))
        kw = dict(axis=axis, weights=surf.weights(s*102, 1138))
        p.box(at, 122, 151, 76, POCKET, 13, edge=HIDE, bevel=7, **kw)
        p.box(at+axis*8+Y*38, 122, 67, 19, TAPE, 6, edge=WEB, **kw)
        for x in (-31, 31):
            p.box(at+axis*9+V((x, -7, -s*x*.34)), 26, 66, 14, CLASP, 3, edge=GRIP, **kw)
    p.disk((0, 1193, 183), 41, 54, GUN, 12, bevel=4, edge=HIDE)
    p.disk((0, 1193, 187), 32, 9, COIL, 12, edge=BRASS)
    p.box((0, 1193, 191), 26, 31, 10, SEAL, 4)
    p.box((0, 1354, 128), 57, 105, 59, GRIP, 7, edge=WEB)
    return p


def landing_boot(side):
    """Rubber sole, articulated toe guard and two instep straps. The
    damper runs to the heel on the other mesh, both on the foot bone."""
    p = Part("foot."+side)
    s = 1 if side == "L" else -1
    profile = [(-59, 101), (-31, 123), (34, 123), (61, 101), (64, 45),
               (71, -92), (66, -159), (44, -195), (10, -207),
               (-36, -205), (-59, -187), (-70, -124), (-65, -32)]
    # In plan, the second axis is -Z. Reverse the clockwise boot outline.
    profile = profile[::-1]
    for j, (height, scale, mat) in enumerate([(-5, .95, BLACK), (4, 1, BLACK),
                                               (16, 1, WEB), (24, .99, GRIP),
                                               (53, .98, HIDE), (72, .90, HIDE)]):
        row = [p.vertex((s*110+x*scale, height, -z*scale)) for x, z in profile]
        if j:
            p.bridge(prev, row, mat)
        else:
            p.cap(row[::-1], profile[::-1], BLACK)
        prev = row
    p.cap(row, profile, HIDE)
    for z in (-88, -56, 32, 63, 94, 125, 156, 178):
        p.box((s*110, -9, z), 94 if z > 156 else 112, 17, 7, GRIP, axis=-Y)
    p.box((s*110, 80, 154), 129, 95, 45, GRIP, 22, bevel=10, axis=Y, edge=GUN)
    for z, y in ((98, 88), (55, 105)):
        p.tube([(s*110+x, y-dy, z) for x, dy in [(-60, 39), (-52, 9), (0, 0), (52, 9), (60, 39)]],
               (16, 7), WEB, 6, ref=Z)
        p.box((s*147, y+2, z), 33, 27, 15, CLASP, axis=Y)
    return p


def pilot_pocket(side):
    """Low map case and radio cells under the hardpoints of the thigh cage."""
    s = 1 if side == "L" else -1
    p = Part("thigh."+side)
    at = V((s*94, 716, 127))
    if s == 1:
        p.box(at, 112, 148, 56, POCKET, 11, bevel=6, edge=WEB)
        p.box(at+Z*5+Y*42, 105, 50, 13, SERIAL, 6, edge=GRIP)
        p.box(at+Z*8, 23, 42, 15, CLASP)
    else:
        for i in (-1, 1):
            pt = at+X*i*27
            p.box(pt, 51, 139, 54, GRIP, 7, bevel=4, edge=HIDE)
            p.box(pt+Z*6+Y*24, 27, 67, 15, WEB, 5)
            p.box(pt+Z*8+Y*8, 25, 21, 6, CLASP)
    return p


def flight_cuff(side, joints):
    p = Part("forearm."+side)
    a, b = [TO_GAME @ joints[k+"."+side]*1000 for k in ("elbow", "wrist")]
    d = (b-a).normalized()
    sign = 1 if side == "L" else -1
    z = d.cross(X).normalized()
    angle = math.radians(89 if sign > 0 else 34)
    out = z.cross(d)*sign*math.cos(angle)+z*math.sin(angle)
    kw = dict(axis=out, right=out.cross(d))
    p.tube([a+d*t for t in (99, 114, 173, 229, 247)], [60, 68, 58, 47, 38], HIDE, 12, ref=out)
    for t, r in ((121, 69), (204, 55)):
        p.tube([a+d*(t-11), a+d*(t+11)], r, WEB, 12, ref=out)
        p.box(a+d*t+out*(r+2), 45, 29, 20, CLASP, 4, edge=BRASS, **kw)
    if side == "L":
        pt = a+d*161+out*71
        p.box(pt, 81, 87, 29, GUN, 13, edge=BLACK, **kw)
        p.disk(pt+out*6, 34, 11, COIL, 12, edge=BRASS, **kw)
        p.disk(pt+out*8, 20, 8, GLASS, 12, edge=BLACK, **kw)
        p.box(pt+out*10-d*6, 4, 23, 7, LIGHT, **kw)
    return p


def torso(surf, kind, trim, name):
    if kind == "flight":
        return flight_jacket(surf)
    if kind == "field":
        return field_vest(surf, name)
    p = Part("chest")

    def patch(x, y, w, h, tile, depth=14, color=BLACK, lift=0, roll=0):
        pos = V((x, y, surf.at(x, y)[0]+depth+lift))
        axis = V((x/255, 0, 1)).normalized()
        right = V((math.cos(roll), math.sin(roll), 0))
        p.box(pos, w, h, depth+7, tile, min(7, h*.2), bevel=2, edge=color,
              axis=axis, right=right, weights=surf.weights(x, y))
        return pos, axis

    if kind in ("sling", "purse"):
        s = -1 if kind == "purse" else 1
        strap(p, surf, (s*116, 1432), (-s*102, 1040), 57, WEB)
        patch(s*64, 1340, 68, 49, CLASP, 18, STEEL, 8, -s*.53)
        patch(s*27, 1280, 48, 48, SEAL, 12, BLACK, 7, -s*.53)
        pos, axis = patch(-s*70, 1116, 152, 112, POCKET, 51, HIDE, 9, -.24*s)
        p.box(pos+axis*5+Y*22, 152, 51, 12, SERIAL, 6, axis=axis, right=V((1, -.24*s, 0)),
              weights=surf.weights(-s*70, 1116))
        if kind == "sling":
            patch(-s*93, 1365, 65, 82, RANK, 11)
    if kind in ("radio", "carrier"):
        x = -87 if kind == "radio" else 60
        if kind == "radio":
            strap(p, surf, (x, 1430), (x+14, 1040), 54, WEB)
            patch(-x, 1336, 58, 77, SEAL, 9)
            patch(x+12, 1120, 70, 114, POCKET, 37, HIDE, 9)
        else:
            patch(-80, 1366, 88, 51, SERIAL, 13)
            patch(-80, 1300, 66, 62, SEAL, 12)
        at, axis = patch(x, 1329, 80, 119, SLOT, 42, GUN, 10)
        p.box(at+axis*3-Y*30, 67, 37, 9, CLASP, 5, axis=axis)
        for i in (-1, 0, 1):
            p.box(at+axis*4+Y*38+X*i*18, 11, 6, 7, LIGHT, axis=axis)
        p.tube([at+Y*49-Z*15, at+Y*74-Z*17, at+Y*155-Z*41], [8, 6, 3], BLACK)
        p.tube([at+Y*45-X*21-Z*9, at+Y*69-X*31-Z*13, at+Y*89-X*37-Z*28,
                at+Y*102-X*34-Z*73, at+Y*119-X*26-Z*115], 5, WIRE)
    if kind in ("pin", "rosary"):
        boss = name == "incense_master"
        h = 1200 if boss else 1260
        for s in (-1, 1):
            pts = []
            for i in range(11):
                a = math.pi*.5*i/11
                x, y = s*103*math.sin(a), h+(1432-h)*(1-math.cos(a))
                pts.append(V((x, y, surf.at(x, y)[0]+13)))
            pts.append(V((s*91, 1465, 64)))
            p.tube(pts, 4 if kind == "pin" else 7, BRASS if kind == "pin" else HIDE)
            if kind == "rosary":
                for j, pt in enumerate(pts[1:]):
                    r = 13 if boss else 10
                    p.tube([pt-Y*r, pt-Y*r*.48, pt+Y*r*.48, pt+Y*r], [r*.5, r, r, r*.5],
                           BRASS if j % 3 == 0 else RED, 6)
        patch(0, h-14, 58 if boss else 44, 77, CHARM, 15, BRASS, 13)
        if kind == "pin":
            patch(-121, 1383, 42, 55, SEAL, 12, BRASS)
    if kind == "radio":
        patch(x+12, 1116, 41, 85, CHARM, 11, LACQUER, 36)
    return p


def gauntlet(side, kind, trim, joints):
    """Layered steel vambrace on the forearm, below the elbow cut."""
    sign = 1 if side == "L" else -1
    p = Part("forearm." + side)
    a, b = [TO_GAME @ joints[j+"."+side]*1000 for j in ("elbow", "wrist")]
    d = (b-a).normalized()
    # The rifle grip pronates the support arm and the axe grip turns the
    # opposite way. Clock the plates outwards in their respective poses.
    front = d.cross(X).normalized()
    theta = math.radians(-136 if kind == "hatchet" and sign < 0 else
                         22 if kind == "hatchet" else 75 if sign == 1 else 15)
    out = front.cross(d)*sign*math.cos(theta) + front*math.sin(theta)
    n = d.cross(out)*sign
    radius = {"hatchet": 58, "sum_singlet": 54, "sum_singlet_bandana": 54, "sum_hawaii": 50,
              "gun_hoodie": 57, "gun_bomber": 59, "lantern_denim": 59, "lantern_sport": 59, "incense_master": 68}.get(kind, 74)
    p.tube([a+d*t for t in (101, 120, 173, 206, 238)], [radius*.94, radius, radius*.88, radius*.73, 41],
           GRIP, 10, ref=out)
    for t, r in ((112, radius+2), (219, 47)):
        p.tube([a+d*(t-8), a+d*(t+8)], r, BLACK, 10, ref=out)
    for i, (t, r) in enumerate(((137, radius), (183, radius*.83))):
        pos = a+d*t+out*(r+6)
        p.box(pos, 74 if not i else 60, 61, 28, WARNING if not i else CERAMIC, 12,
              bevel=4, edge=GUN, axis=out, right=n*sign)
        p.box(pos+out*3, 32, 6, 6, LIGHT if not i else trim, axis=out, right=n*sign)
    p.tube([a+d*t+n*r for t, r in [(108, radius-6), (131, radius+3), (172, radius*.96), (217, 43)]],
           5, WIRE, ref=out)
    return p


def hinge(side, name, joints):
    """Paired elbow couplings on the melee fighters. Each half rotates
    about the same pivot so the joint keeps its volume during the chop."""
    p = Part("upper_arm." + side)
    a, b, c = [TO_GAME @ joints[j+"."+side]*1000 for j in ("shoulder", "elbow", "wrist")]
    upper, lower = (b-a).normalized(), (c-b).normalized()
    radius = 65 if name == "hatchet" else 84
    p.tube([b+upper*t for t in (-92, -70, 0, 46, 61)],
           [radius-9, radius+3, radius+4, radius*.76, radius*.4], GUN, 10)
    p.tube([b-upper*88, b-upper*70], radius+4, LACQUER, 10)
    p.bone = "forearm." + side
    p.tube([b+lower*t for t in (0, 58, 89)], [radius, radius+1, radius-6], GRIP, 10)
    return p


def shoulder(side, name, trim, joints):
    """A curved deltoid shell built up from overlapping lames. The shoulder
    and upper cuff are proximal to the first arm cut, so both stay on body."""
    p = Part("upper_arm." + side)
    sign = 1 if side == "L" else -1
    start, elbow = [TO_GAME @ joints[j+"."+side]*1000 for j in ("shoulder", "elbow")]
    d = (elbow - start).normalized()
    z = d.cross(X).normalized()
    theta = math.radians(177 if name == "hatchet" else 64 if sign == 1 else 14)
    out = z.cross(d)*sign*math.cos(theta) + z*math.sin(theta)
    front = d.cross(out)*sign
    extra = 12 if name.startswith("enf") or name == "incense_master" else 0
    r = (74 if name in ("hatchet", "sum_singlet", "sum_singlet_bandana") else 86) + extra
    for j, (a, b, size) in enumerate(((-35, 74, r+17), (64, 122, r+8), (114, 164, r))):
        # Slight flare and turned under edges. z-axis through the arm.
        profile = [(a, size-19), (a+9, size-5), (b-8, size), (b, size-7), (b, size-17)]
        for i, (t, radius) in enumerate(profile):
            row = []
            for k in range(9):
                angle = (k-4)*.39
                sweep = 20*(1-math.cos(angle))
                depth = radius - 9*abs(math.sin(angle))
                pt = start+d*(t+sweep)+depth*(out*math.cos(angle)+front*math.sin(angle))
                row.append(p.vertex(pt))
            if i:
                for k in range(8):
                    q = (prev[k], prev[k+1], row[k+1], row[k])
                    tile = (trim if j == 1 else GUN) if i == 2 else (STEEL if i == 3 else BLACK)
                    p.face(q if sign == 1 else q[::-1], tile)
            prev = row
    p.tube([start+d*t for t in (121, 159)], (r-9, r-9), WEB, 12, ref=out)
    axis = (out*.83+front*.56).normalized()
    at = start+d*33 + axis*(r+16)
    p.box(at, 56, 61, 10, SEAL if trim != STEEL else RANK, 8, axis=axis, right=axis.cross(d))
    p.box(at-d*36, 41, 4, 10, LIGHT, axis=axis, right=axis.cross(d))
    return p


def pockets(surf, side):
    """Utility pocket and two bands at mid-thigh, above the thigh cut."""
    p = Part("thigh." + side)
    s = 1 if side == "L" else -1
    def fit(y, axis):
        center = V((s*98, y, 0))
        hit = surf.tree.ray_cast(center+axis*220, -axis, 192)[0]
        if hit is None:
            return center + axis*84
        return hit

    # Follow the outer thigh and sink the strap ends into the inseam.
    for y in (690, 795):
        prev = None
        for dy in (-14, 0, 14):
            row = []
            for i in range(17):
                angle = 2.16*(i/8-1)
                direction = V((s*math.cos(angle), 0, math.sin(angle)))
                pt = fit(y+dy, direction) + direction*(7 if dy else 10)
                row.append(p.vertex(pt))
            if prev:
                for i in range(16):
                    q = (prev[i], prev[i+1], row[i+1], row[i])
                    p.face(q[::-1] if s == 1 else q, WEB, smooth=True)
            prev = row
    axis = V((s*.80, 0, .60))
    pos = fit(744, axis) + axis*47
    p.box(pos, 120, 158, 71, POCKET, 12, bevel=7, edge=HIDE, axis=axis)
    p.box(pos+axis*9+Y*43, 123, 70, 18, GRIP, 8, edge=BLACK, axis=axis)
    p.box(pos+axis*13+Y*43, 78, 40, 8, SERIAL, axis=axis)
    for x in (-39, 39):
        p.box(pos+axis*9-Y*16+V((.60, 0, -s*.80))*x, 23, 53, 13, CLASP, 3, axis=axis)
    return p


def wrap(p, surf, eye):
    """Folded black cloth edging over the grenadiers' scalp shells."""
    for j, (h, lip, tile) in enumerate([(0, -4, BLACK), (1, 5, GRIP), (5, 9, HIDE),
                                         (14, 7, BLACK), (21, 9, GRIP), (42, 7, WEB), (49, -5, BLACK)]):
        row = []
        for i in range(24):
            a = math.tau*i/24
            axis = V((math.sin(a), 0, math.cos(a)))
            y = eye + h + 19 + 15*axis.z + 4*axis.x
            center = V((0, y, 19))
            hit = surf.tree.ray_cast(center+axis*165, -axis, 160)[0]
            # Keep the hem level across gaps between hair and temple.
            r = (hit-center).length if hit else 93 + 17*axis.z**2
            row.append(p.vertex(center + axis*(r+lip)))
        if j:
            p.bridge(prev, row, tile, True)
        prev = row


def collar(trim):
    """High, split-front storm collar. Source shoulders roll under its hem."""
    p = Part("chest")
    for side in (-1, 1):
        for j, (w, depth, h, mat) in enumerate([
            (134, 132, 1428, BLACK), (149, 155, 1461, HIDE), (158, 154, 1507, GUN),
            (151, 151, 1516, trim), (140, 141, 1516, BLACK), (115, 111, 1442, GRIP)
        ]):
            row = []
            for i in range(12):
                angle = .32 + (math.pi-.32)*i/11
                c = math.cos(angle)
                row.append(p.vertex((side*w*math.sin(angle), h - c*46 + 22*math.sin(angle), depth*c-5)))
            if j:
                for i in range(11):
                    f = (prev[i], prev[i+1], row[i+1], row[i])
                    p.face(f if side == 1 else f[::-1], mat, smooth=True)
            prev = row
        direction = V((side*.59, 0, .81))
        at = V((side*86, 1472, 126))
        p.box(at, 48, 38, 11, CLASP, 3, axis=direction)
        p.box(at+direction*3, 22, 4, 4, LIGHT, axis=direction)
    return p


def dress(man, parts, name, rest, joints):
    surface = Surface(man)
    y, optical, jaw, rig, trim = STYLES[name]
    items = {
        "hand_L": glove("L", rest, trim),
        "hand_R": glove("R", rest, trim),
        "head": headset(surface, name, y, optical, jaw, trim),
        "body": torso(surface, rig, trim, name),
    }
    if rig == "flight":
        for side in ("L", "R"):
            items["forearm_"+side] = flight_cuff(side, joints)
    elif rig != "pin":
        side = "L" if name not in ("sum_hawaii", "hatchet", "incense_master") else "R"
        items["forearm_" + side] = gauntlet(side, name, trim, joints)
    if name in ("hatchet", "incense_master"):
        for side in ("L", "R"):
            items["upper_arm_" + side] = hinge(side, name, joints)
    if name == "hatchet":
        items["forearm_L"] = gauntlet("L", name, trim, joints)
    extras = []
    if rig == "flight":
        extras.append(sleeve_pocket("L", joints, SEAL))
        extras.append(sleeve_pocket("R", joints, RANK))
        for side in ("L", "R"):
            items["shin_"+side] = landing_boot(side)
            extras.append(pilot_pocket(side))
    if rig == "carrier":
        extras.append(load_frame(joints, trim))
    if rig == "field":
        extras.append(sleeve_pocket("R", joints, RANK if name.startswith("gun") else SERIAL))
    if name == "gun_older_bandana":
        extras.append(collar(trim))
    if name in ("incense_master", "hatchet", "sum_singlet", "sum_singlet_bandana"):
        extras.append(shoulder("R", name, trim, joints))
    if name in ("incense_master", "sum_singlet", "sum_singlet_bandana"):
        extras.append(shoulder("L", name, trim, joints))
    if name in ("gun_bomber", "gun_hoodie", "enf_hoodie", "lantern_sport", "gun_older_bandana",
                "sum_singlet_bandana", "enf_track"):
        extras.append(pockets(surface, "R" if name == "lantern_sport" else "L"))
    for key, item in list(items.items()) + [("body", p) for p in extras]:
        item.append_to(man)
        item.append_to(parts[key])
    print("Dressed:", name, len(man.data.loop_triangles), "triangles")
