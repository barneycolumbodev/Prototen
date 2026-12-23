"""The light in the air of a map, baked with its walls (docs/design.md §6.3).

A grid of points at chest height over everything people walk on. At each one
the light along the six axes is worked out by the same baker that lights the
walls, so a man standing there gets the light the wall beside him gets, in the
same units. The six are kept as a mean and three slopes per
colour: light(n) = mean + slope · n.

Written as a LightGrid resource (src/levels/light_grid.gd), Godot axes.
"""
import math

import bpy
import numpy as np

CHEST = 1.25      # m over the floor
HEADROOM = 1.5    # a floor needs this much air above it
CARD = 0.02       # half size of a card (m)
# Blender axis and sign of each card
AXES = ((0, 1), (0, -1), (1, 1), (1, -1), (2, 1), (2, -1))
LEVELS = 2


def floors(dg, x, y, z_top, z_low):
    """Heights people can stand on in this column, highest first."""
    sc = bpy.context.scene
    out = []
    z = z_top
    for _ in range(40):
        hit, loc, nrm, _i, _o, _m = sc.ray_cast(dg, (x, y, z), (0, 0, -1), distance=z - z_low)
        if not hit:
            break
        if abs(nrm.z) > 0.55:
            up, _l, _n, _i, _o, _m = sc.ray_cast(dg, (x, y, loc.z + 0.05), (0, 0, 1), distance=HEADROOM)
            if not up:
                out.append(loc.z)
        z = loc.z - 0.02
    return out


def columns(bounds, step, z_top, z_low, floor_at=None):
    """[(ix, iy, floor height)...] and the grid size. `floor_at(heights)` picks the walkable ones."""
    x0, y0, x1, y1 = bounds
    nx = int(math.floor((x1 - x0) / step)) + 1
    ny = int(math.floor((y1 - y0) / step)) + 1
    dg = bpy.context.evaluated_depsgraph_get()
    out = []
    for j in range(ny):
        for i in range(nx):
            hs = floors(dg, x0 + i * step, y0 + j * step, z_top, z_low)
            hs = floor_at(hs) if floor_at else hs[-LEVELS:]
            out.append(sorted(hs)[:LEVELS])
    return out, nx, ny


def cards(points):
    """One object with six cards a point; UVs give each card its own texel."""
    n = len(points) * 6
    side = int(math.ceil(math.sqrt(n)))
    verts, faces, uvs = [], [], []
    k = 0
    for p in points:
        for axis, sign in AXES:
            u, v = np.zeros(3), np.zeros(3)
            u[(axis + 1) % 3], v[(axis + 2) % 3] = CARD, CARD
            if sign < 0:
                u = -u
            d = np.zeros(3)
            d[axis] = 0.03 * sign
            c = np.asarray(p) + d
            b = len(verts)
            verts += [tuple(c - u - v), tuple(c + u - v), tuple(c + u + v), tuple(c - u + v)]
            faces.append((b, b + 1, b + 2, b + 3))
            tx, ty = k % side, k // side
            # a hair over the texel, so its centre is always covered
            uvs += [((tx + a) / side, (ty + e) / side) for a, e in ((0.02, 0.02), (0.98, 0.02), (0.98, 0.98), (0.02, 0.98))]
            k += 1
    me = bpy.data.meshes.new("light_grid")
    me.from_pydata(verts, [], faces)
    me.uv_layers.new(name="UV2").data.foreach_set("uv", np.asarray(uvs, np.float32).ravel())
    ob = bpy.data.objects.new("light_grid", me)
    bpy.context.scene.collection.objects.link(ob)
    # The cards take light and give none back: nothing else may see them. (Fog
    # may, there is none: an object that nothing at all sees isn't baked.)
    for a in ("visible_diffuse", "visible_glossy", "visible_transmission", "visible_shadow", "visible_camera"):
        setattr(ob, a, False)
    return ob, side


def bake(path, cols, nx, ny, bounds, step, light, log=print):
    """Lights the grid and writes it. `light(points)` gives the six faces' light
    (points x 6 x 3): `lit_by` or `cycles`."""
    pts, where = [], []
    for c, hs in enumerate(cols):
        x, y = bounds[0] + (c % nx) * step, bounds[1] + (c // nx) * step
        for lv, h in enumerate(hs):
            pts.append((x, y, h + CHEST))
            where.append(c * LEVELS + lv)
    log("light grid: %d x %d, %d points" % (nx, ny, len(pts)))
    px = light(np.array(pts, np.float32))
    write(path, px, where, cols, nx, ny, bounds, step)
    e = px.mean((1, 2))
    log("light grid written: mean %.3f, p5 %.3f, p95 %.3f" % (e.mean(), np.percentile(e, 5), np.percentile(e, 95)))


def lit_by(scene):
    """The light of a lightbake.Scene that has baked its map."""
    def light(pts):
        nrm = np.zeros((6, 3), np.float32)
        for k, (axis, sign) in enumerate(AXES):
            nrm[k, axis] = sign
        return scene.bake_points(np.repeat(pts, 6, 0), np.tile(nrm, (len(pts), 1))).reshape(-1, 6, 3)
    return light


def cycles(samples, without=None):
    """Bakes six small cards a point in the Cycles scene as it stands (lights, world
    and materials set). `without`: sets the scene up to give only the light to take
    off again (a sun that also lights the people live)."""
    def light(pts):
        ob, side = cards(pts)
        img = bpy.data.images.new("light_grid", side, side, float_buffer=True, alpha=True)
        m = bpy.data.materials.new("light_grid")
        m.use_nodes = True
        bs = m.node_tree.nodes["Principled BSDF"]
        bs.inputs["Base Color"].default_value = (0.5, 0.5, 0.5, 1)
        bs.inputs["Specular IOR Level"].default_value = 0.0
        t = m.node_tree.nodes.new("ShaderNodeTexImage")
        t.image = img
        m.node_tree.nodes.active = t
        ob.data.materials.append(m)
        sc = bpy.context.scene
        was = sc.cycles.samples
        sc.cycles.samples = samples
        bpy.ops.object.select_all(action="DESELECT")
        ob.select_set(True)
        bpy.context.view_layer.objects.active = ob

        def shoot():
            bpy.ops.object.bake(type="DIFFUSE", pass_filter={"DIRECT", "INDIRECT"}, uv_layer="UV2", margin=0, use_clear=True)
            return np.array(img.pixels[:], np.float32).reshape(-1, 4)[:len(pts) * 6, :3].reshape(-1, 6, 3)
        px = shoot()
        if without:
            without()
            px = np.maximum(px - shoot(), 0.0)
        sc.cycles.samples = was
        bpy.data.objects.remove(ob)
        return px
    return light


def write(path, px, where, cols, nx, ny, bounds, step):
    mean = px.mean(1)
    # Blender x, y, z -> Godot x, z, -y
    sx = (px[:, 0] - px[:, 1]) / 2
    sy = (px[:, 4] - px[:, 5]) / 2
    sz = -(px[:, 2] - px[:, 3]) / 2
    n = nx * ny * LEVELS
    light = np.zeros((n, 4, 3), np.float32)
    floor = np.full(n, -1000.0, np.float32)
    for k, w in enumerate(where):
        light[w] = np.stack([mean[k], sx[k], sy[k], sz[k]])
        floor[w] = cols[w // LEVELS][w % LEVELS]
    fmt = lambda a, d: ", ".join(("%.*f" % (d, v)).rstrip("0").rstrip(".") if v else "0" for v in np.asarray(a).ravel()).replace("-0,", "0,")
    with open(path, "w") as f:
        f.write('[gd_resource type="Resource" script_class="LightGrid" format=3]\n\n')
        f.write('[ext_resource type="Script" path="res://src/levels/light_grid.gd" id="1"]\n\n[resource]\nscript = ExtResource("1")\n')
        f.write("nx = %d\nny = %d\nstep = %.3f\n" % (nx, ny, step))
        # cell (0, 0) is the north-west corner in Godot's axes: x east, z = -y
        f.write("origin = Vector2(%.3f, %.3f)\n" % (bounds[0], -bounds[1]))
        f.write("floors = PackedFloat32Array(%s)\n" % fmt(floor, 2))
        f.write("light = PackedVector3Array(%s)\n" % fmt(light, 3))
