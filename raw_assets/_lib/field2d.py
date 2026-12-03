"""2D signed distance fields of traced side outlines, for the SDF sculpts (numpy only).

A traced outline (a closed polygon in the gun's x/z plane, metres) is turned into a
signed distance raster once (exact distance to the polygon, negative inside), then
sampled bilinearly wherever the sculpt needs it. A 3D part is then

    rinter(field.sample(x, z), abs(y) - half_width(x, z), edge_radius)

the side outline extruded across Y with rounded edges (see the pistols' build.py).
"""
import numpy as np

F32 = np.float32


def chaikin(pts, n=1, closed=True):
    """Corner-cutting subdivision (smooths a traced polyline)."""
    p = np.asarray(pts, float)
    for _ in range(n):
        q = np.roll(p, -1, 0) if closed else p[1:]
        a = p if closed else p[:-1]
        mid = np.stack([0.75 * a + 0.25 * q, 0.25 * a + 0.75 * q], 1).reshape(-1, 2)
        p = mid if closed else np.concatenate([p[:1], mid, p[-1:]])
    return p


def smooth_closed(pts, sigma, step=None):
    """Resamples a closed outline evenly and blurs it (sigma in the outline's units): takes the
    pixel steps out of a traced edge without moving it. Returns about one point per sigma."""
    p = np.asarray(pts, float)
    seg = np.linalg.norm(np.roll(p, -1, 0) - p, axis=1)
    t = np.concatenate([[0.0], np.cumsum(seg)])
    L = t[-1]
    step = step or sigma / 4.0
    n = max(8, int(L / step))
    s = np.linspace(0.0, L, n, endpoint=False)
    q = np.stack([np.interp(s, t, np.append(p[:, i], p[0, i])) for i in range(2)], 1)
    k = int(3 * sigma / (L / n)) + 1
    w = np.exp(-0.5 * (np.arange(-k, k + 1) * (L / n) / sigma) ** 2)
    w /= w.sum()
    out = np.zeros_like(q)
    for j, wj in zip(range(-k, k + 1), w):
        out += wj * np.roll(q, j, 0)
    return [tuple(v) for v in out[::4]]


def simplify(pts, eps, closed=True):
    """Ramer-Douglas-Peucker: drops points that lie within eps of the line through their neighbours."""
    p = np.asarray(pts, float)
    if len(p) < 4:
        return [tuple(v) for v in p]

    def rdp(a):
        if len(a) < 3:
            return a
        d = a[-1] - a[0]
        n = np.hypot(*d)
        r = a[1:-1] - a[0]
        dist = np.abs(r[:, 0] * d[1] - r[:, 1] * d[0]) / n if n > 0 else np.hypot(r[:, 0], r[:, 1])
        i = int(np.argmax(dist))
        if dist[i] <= eps:
            return a[[0, -1]]
        return np.vstack([rdp(a[:i + 2])[:-1], rdp(a[i + 1:])])
    if closed:
        j = int(np.argmax(np.hypot(*(p - p[0]).T)))     # split at the far point: two open chains
        out = np.vstack([rdp(p[:j + 1])[:-1], rdp(np.vstack([p[j:], p[:1]]))[:-1]])
    else:
        out = rdp(p)
    return [tuple(v) for v in out]


def poly_sdf(x, z, poly):
    """Signed distance to a closed polygon (negative inside), broadcasting x and z."""
    d = None
    s = None
    n = len(poly)
    for i in range(n):
        ax, az = poly[i]
        bx, bz = poly[i - 1]
        ex, ez = F32(bx - ax), F32(bz - az)
        wx, wz = x - F32(ax), z - F32(az)
        h = np.clip((wx * ex + wz * ez) / F32(ex * ex + ez * ez + 1e-14), 0.0, 1.0)
        dx, dz = wx - ex * h, wz - ez * h
        dd = dx * dx + dz * dz
        c1 = z >= F32(az)
        c2 = z < F32(bz)
        c3 = ex * wz > ez * wx
        flip = (c1 & c2 & c3) | (~c1 & ~c2 & ~c3)
        if d is None:
            d = dd
            s = np.where(flip, F32(-1), F32(1))
        else:
            d = np.minimum(d, dd)
            s = np.where(flip, -s, s)
    return s * np.sqrt(d)


def polyline_dist(x, z, pts):
    d = None
    for (ax, az), (bx, bz) in zip(pts[:-1], pts[1:]):
        ex, ez = F32(bx - ax), F32(bz - az)
        wx, wz = x - F32(ax), z - F32(az)
        h = np.clip((wx * ex + wz * ez) / F32(ex * ex + ez * ez + 1e-14), 0.0, 1.0)
        dd = (wx - ex * h) ** 2 + (wz - ez * h) ** 2
        d = dd if d is None else np.minimum(d, dd)
    return np.sqrt(d)


class Field2D:
    """Signed distance raster of `poly` minus the `holes` (polygons in metres), over lo..hi."""

    def __init__(self, poly, holes=(), res=0.0001, pad=0.004, kind="poly"):
        pts = np.asarray(poly, float)
        allp = np.concatenate([pts] + [np.asarray(h, float) for h in holes]) if holes else pts
        self.lo = allp.min(0) - pad
        hi = allp.max(0) + pad
        self.res = res
        nx = int(np.ceil((hi[0] - self.lo[0]) / res)) + 1
        nz = int(np.ceil((hi[1] - self.lo[1]) / res)) + 1
        xs = (self.lo[0] + np.arange(nx) * res).astype(F32)[:, None]
        zs = (self.lo[1] + np.arange(nz) * res).astype(F32)[None, :]
        if kind == "line":
            d = polyline_dist(xs, zs, pts)
        else:
            d = poly_sdf(xs, zs, pts)
        for h in holes:
            d = np.maximum(d, -poly_sdf(xs, zs, np.asarray(h, float)))
        self.d = d.astype(F32)
        self.far = F32(pad)

    def sample(self, x, z):
        """Bilinear sample; points off the raster read as far outside (distance grows past `pad`)."""
        fx = (np.asarray(x, F32) - F32(self.lo[0])) / F32(self.res)
        fz = (np.asarray(z, F32) - F32(self.lo[1])) / F32(self.res)
        fx, fz = np.broadcast_arrays(fx, fz)
        nx, nz = self.d.shape
        cx = np.clip(fx, 0, nx - 1.001)
        cz = np.clip(fz, 0, nz - 1.001)
        i = cx.astype(np.int32)
        k = cz.astype(np.int32)
        tx = (cx - i).astype(F32)
        tz = (cz - k).astype(F32)
        d = self.d
        v = (d[i, k] * (1 - tx) * (1 - tz) + d[i + 1, k] * tx * (1 - tz)
             + d[i, k + 1] * (1 - tx) * tz + d[i + 1, k + 1] * tx * tz)
        off = np.hypot(np.maximum(np.abs(fx - cx) - 0.001, 0), np.maximum(np.abs(fz - cz) - 0.001, 0)) * F32(self.res)
        return v + off.astype(F32)


def ss(e0, e1, t):
    t = np.clip((t - F32(e0)) / F32(e1 - e0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def rinter(a, b, r):
    """Intersection with a rounded edge of radius r (r may be an array)."""
    a = a + r
    b = b + r
    return np.sqrt(np.maximum(a, 0) ** 2 + np.maximum(b, 0) ** 2) + np.minimum(np.maximum(a, b), 0) - r
