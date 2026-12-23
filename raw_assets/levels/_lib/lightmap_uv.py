"""Lightmap UVs for a whole map: Blender cuts the charts, this packs them.

Nearly every chart of the level kit is a small rectangle (one side of a box),
and there are tens of thousands. Blender's packer keeps a fixed margin round
each and left 75 to 99 % of the atlas empty. Here every chart is turned along
its longest edge, stretched to whole texels and laid on shelves by height, so
the same picture holds several times the detail.
"""
import math

import bpy
import numpy as np

PAD = 2          # texels between charts: one each side for the bilinear reads
DARK = 0.002     # light below this is a face buried in another
DARK_SCALE = 0.2  # ...which gets a fifth of the density


def chart(objs):
    """Joins every lit chunk (tagged by a temporary material), cuts it into
    charts at one world scale, and splits it back into the same chunks."""
    names = [o.name for o in objs]
    for o in objs:
        o.data.materials.clear()
        o.data.materials.append(bpy.data.materials.new("src:" + o.name))
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    big = bpy.context.view_layer.objects.active
    big.data.uv_layers.active = big.data.uv_layers["UV2"]
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(55), island_margin=0.0, area_weight=0.0, correct_aspect=True, scale_to_bounds=False)
    bpy.ops.mesh.separate(type="MATERIAL")
    bpy.ops.object.mode_set(mode="OBJECT")
    out = []
    for o in list(bpy.context.selected_objects):
        src = o.data.materials[0].name[4:]
        o.name = src
        o.data.name = src
        o.data.materials.clear()
        o.data.uv_layers.active = o.data.uv_layers["UVMap"]
        out.append(o)
    assert sorted(x.name for x in out) == sorted(names), "chunk names changed in the unwrap"
    return out


class Atlas:
    """The charts of a set of meshes, and where they lie."""

    def __init__(self, objs, log=print):
        from scipy import sparse
        from scipy.sparse import csgraph
        self.objs, self.log = objs, log
        uv, vert, face, co = [], [], [], []
        nv = nf = 0
        for o in objs:
            me = o.data
            n = len(me.loops)
            a = np.zeros(n * 2, np.float32)
            me.uv_layers["UV2"].data.foreach_get("uv", a)
            uv.append(a.reshape(-1, 2).astype(np.float64))
            v = np.zeros(n, np.int64)
            me.loops.foreach_get("vertex_index", v)
            c = np.zeros(len(me.vertices) * 3, np.float32)
            me.vertices.foreach_get("co", c)
            co.append(c.reshape(-1, 3)[v])
            vert.append(v + nv)
            t = np.zeros(len(me.polygons), np.int64)
            me.polygons.foreach_get("loop_total", t)
            face.append(np.repeat(np.arange(len(t)), t) + nf)
            nv += len(me.vertices)
            nf += len(t)
        self.count = [len(u) for u in uv]
        self.uv, vert, face = np.concatenate(uv), np.concatenate(vert), np.concatenate(face)
        co = np.concatenate(co)
        # one node per corner position in the chart; faces that share two join
        q = np.rint(self.uv * 1e6).astype(np.int64)
        _, node = np.unique(np.stack([vert, q[:, 0], q[:, 1]], 1), axis=0, return_inverse=True)
        node = node.ravel()
        g = sparse.coo_matrix((np.ones(len(node), np.int8), (face, node + nf)), shape=(nf + node.max() + 1,) * 2)
        _, lab = csgraph.connected_components(g, directed=False)
        _, self.isle = np.unique(lab[face], return_inverse=True)
        self.n = int(self.isle.max()) + 1
        # each chart lies along its longest edge, at metres
        start = np.r_[True, face[1:] != face[:-1]]
        first = np.maximum.accumulate(np.where(start, np.arange(len(face)), 0))
        last = np.r_[start[1:], True]
        nxt = np.where(last, first, np.arange(len(face)) + 1)
        e = self.uv[nxt] - self.uv
        el, wl = np.linalg.norm(e, axis=1), np.linalg.norm(co[nxt] - co, axis=1)
        order = np.lexsort((-el, self.isle))
        lead = order[np.r_[True, self.isle[order][1:] != self.isle[order][:-1]]]
        ang = np.arctan2(e[lead, 1], e[lead, 0])[self.isle]
        metre = np.bincount(self.isle, wl, self.n) / np.maximum(np.bincount(self.isle, el, self.n), 1e-12)
        x = (self.uv[:, 0] * np.cos(ang) + self.uv[:, 1] * np.sin(ang)) * metre[self.isle]
        y = (-self.uv[:, 0] * np.sin(ang) + self.uv[:, 1] * np.cos(ang)) * metre[self.isle]
        w, h = self._span(x), self._span(y)
        turn = (h[1] - h[0]) > (w[1] - w[0])
        self.x, self.y = np.where(turn[self.isle], y, x), np.where(turn[self.isle], x, y)
        self.lx, self.ly = self._span(self.x), self._span(self.y)
        self.w, self.h = self.lx[1] - self.lx[0], self.ly[1] - self.ly[0]

    def _span(self, a):
        lo, hi = np.full(self.n, np.inf), np.full(self.n, -np.inf)
        np.minimum.at(lo, self.isle, a)
        np.maximum.at(hi, self.isle, a)
        return lo, hi

    def _shelves(self, size, s):
        nw = np.maximum(np.ceil(self.w * s - 0.05), 1).astype(np.int64)
        nh = np.maximum(np.ceil(self.h * s - 0.05), 1).astype(np.int64)
        if nw.max() + PAD > size:
            return None
        order = np.lexsort((-nw, -nh))
        run = np.r_[0, np.cumsum(nw[order] + PAD)]
        px, py = np.zeros(self.n, np.int64), np.zeros(self.n, np.int64)
        i = top = 0
        while i < self.n:
            j = int(np.searchsorted(run, run[i] + size, side="right")) - 1
            px[order[i:j]], py[order[i:j]] = run[i:j] - run[i], top
            top += int(nh[order[i]]) + PAD
            if top > size:
                return None
            i = j
        return px, py, nw, nh

    def pack(self, size, scale=None):
        """Lays the charts out at the finest density that fits; `scale` weighs each."""
        scale = np.ones(self.n) if scale is None else scale
        lo, hi, best = 0.05, 400.0, None
        for _ in range(26):
            mid = math.sqrt(lo * hi)
            got = self._shelves(size, mid * scale)
            if got:
                lo, best = mid, got
            else:
                hi = mid
        px, py, nw, nh = best
        k = self.isle
        in_x = (self.x - self.lx[0][k]) / np.maximum(self.w[k], 1e-9)
        in_y = (self.y - self.ly[0][k]) / np.maximum(self.h[k], 1e-9)
        u = (px[k] + PAD / 2 + 0.05 + in_x * (nw[k] - 0.1)) / size
        v = (py[k] + PAD / 2 + 0.05 + in_y * (nh[k] - 0.1)) / size
        out = np.stack([u, v], 1).astype(np.float32)
        self.packed = out
        at = 0
        for o, c in zip(self.objs, self.count):
            o.data.uv_layers["UV2"].data.foreach_set("uv", out[at:at + c].ravel())
            at += c
        self.rect = (px, py, nw, nh)
        self.log("lightmap UVs: %d charts, %.1f texels a metre, %.0f %% filled" % (self.n, lo, 100 * float((nw * nh).sum()) / size ** 2))

    def dark(self, light, level=DARK):
        """Charts with no light over `level` anywhere in a baked picture (H x W, bottom up)."""
        px, py, nw, nh = self.rect
        lit = np.pad(np.cumsum(np.cumsum(light > level, 0, np.int64), 1), ((1, 0), (1, 0)))
        x0, y0 = px + PAD // 2, py + PAD // 2
        got = lit[y0 + nh, x0 + nw] - lit[y0, x0 + nw] - lit[y0 + nh, x0] + lit[y0, x0]
        return got == 0


    def drop(self, gone):
        """Deletes the faces of these charts. No light finds its way to a buried
        face in four bounces, so nobody standing in the light can see one."""
        import bmesh
        at = lost = 0
        for o, c in zip(self.objs, self.count):
            me = o.data
            first = np.zeros(len(me.polygons), np.int64)
            me.polygons.foreach_get("loop_start", first)
            kill = np.flatnonzero(gone[self.isle[at + first]])
            at += c
            lost += len(kill)
            bm = bmesh.new()
            bm.from_mesh(me)
            bm.faces.ensure_lookup_table()
            bmesh.ops.delete(bm, geom=[bm.faces[i] for i in kill], context="FACES")
            bm.to_mesh(me)
            bm.free()
        self.log("buried faces dropped: %d of %d" % (lost, lost + sum(len(o.data.polygons) for o in self.objs)))
