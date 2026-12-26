"""Proportion and skinning pass on the A-pose, before dismemberment cuts."""
import bmesh
import numpy as np

# Eye midpoint in mm on each fitted master, head scale and forward tilt correction.
# Keep the eyes at the head hitbox, even on the stooped and high-haired masters.
LANDMARKS = {
    "gun_bomber": (-5, 1630, .89, 7),
    "gun_hoodie": (10, 1641, .91, 4),
    "gun_older": (0, 1641, .89, 1),
    "sum_singlet": (2, 1660, .91, 4),
    "sum_hawaii": (-2, 1594, .90, 6),
    "lantern_sport": (-4, 1643, .91, 3),
    "lantern_denim": (-22, 1613, .88, 11),
    "enf_hoodie": (-2, 1643, .88, 6),
    "enf_track": (0, 1629, .92, 0),
    "hatchet": (0, 1613, .91, 4),
    "red_pole": (0, 1614, .88, 5),
    "incense_master": (-2, 1642, .96, 1),
}


def ramp(x, a, b):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def tailor(man, name, joints, pilot=False):
    mesh = man.data
    field = name in ("lantern_denim", "lantern_sport", "gun_bomber", "gun_hoodie")
    frame = name in ("enf_track", "enf_hoodie")
    p = np.array([v.co[:] for v in mesh.vertices])
    x, y, z = p.T.copy()
    groups = man.vertex_groups
    weights = np.zeros((len(p), len(groups)))
    for v in mesh.vertices:
        for g in v.groups:
            weights[v.index, g.group] = g.weight

    def weight(bone):
        return weights[:, groups[bone].index]

    # Take some volume out of the belly of the coats, keeping the armholes
    # and the neck. Reduce the effect on the heavier builds.
    waist = ramp(z, .79, 1.05) * ramp(z, 1.53, 1.25) * ramp(abs(x), .27, .14)
    p[:, 1] *= 1 - waist * (.07 if name in ("incense_master", "enf_track", "sum_singlet") else .16)
    p[:, 0] *= 1 - waist * .05

    cx, eye, scale, tilt = LANDMARKS[name]
    pivot = [cx / 1000, np.mean(np.percentile(y[(z > 1.6) & (z < 1.69) & (abs(x) < .08)], [3, 97])), eye / 1000]
    theta = np.radians(tilt)
    c, s = np.cos(theta), np.sin(theta)
    target = (p - pivot) @ np.array([[1, 0, 0], [0, c, -s], [0, s, c]]) * scale + [0, -.022, 1.646]
    head = ramp(z, 1.44, 1.53) * ramp(abs(x), .174, .112) * ramp(y, .155, .085)
    p += (target - p) * head[:, None]
    if pilot:
        # Keep the head under the pressure hood, including the hair at
        # the temples. The leather sealing ring hides the jaw transition.
        center = np.array((0, -.009, 1.66))
        radius = np.linalg.norm((p-center) / [.099, .117, .139], axis=1)
        k = ramp(p[:, 2], 1.495, 1.55) * np.maximum(0, 1 - 1 / np.maximum(1, radius))
        p -= (p-center) * k[:, None]
    if field or frame:
        # Fold down the old sweatshirt hood behind the neck. Leave the
        # jaw, tattoo and the line of the trapezius exposed.
        hood = ramp(p[:, 2], 1.39, 1.53) * ramp(p[:, 2], 1.625, 1.57)
        hood *= np.maximum(ramp(abs(x), .080, .13), ramp(y, .078, .142))
        p[:, 2] -= hood * np.maximum(0, p[:, 2] - 1.46) * .62
        p[:, 1] *= 1 - .24 * hood
    if name.startswith("lantern_"):
        # Fit the temples under the new cap. Its angled lower edge clears
        # the brow and drops behind the ears. Trim the crown below.
        height = p[:, 2] + .37 * p[:, 1]
        radius = np.hypot(p[:, 0] / .082, (p[:, 1] + .012) / .105)
        k = ramp(height, 1.598, 1.636) * np.maximum(0, 1 - 1 / np.maximum(1, radius))
        p[:, 0] *= 1 - k
        p[:, 1] -= k * (p[:, 1] + .012)
    # A hard bond over the cheeks keeps glasses and jaw parts seated as the
    # neck turns. Do not pick up the edges of the hood or shoulders.
    lock = ramp(p[:, 2], 1.51, 1.56) * ramp(abs(x), .145, .105)
    weights *= 1 - lock[:, None]
    weight("head")[:] += lock
    if name == "gun_older":
        # His upturned lapels reach the jaw. Binding their tips to the
        # glasses stretches the jacket into spikes when he turns his head.
        # Blend down through the neck to the chest on the outside of the
        # collar only. This runs before the intact and cut meshes diverge.
        height = p[:, 2]
        outside = ramp(abs(p[:, 0]), .046, .083)
        collar = outside * ramp(height, 1.49, 1.53) * ramp(height, 1.585, 1.555)
        transfer = weight("head") * collar
        weight("head")[:] -= transfer
        weight("neck")[:] += transfer * .38
        weight("chest")[:] += transfer * .62

    for side, sign in (("L", 1), ("R", -1)):
        shoulder, elbow, wrist = (np.array(joints[f"{j}.{side}"]) for j in ("shoulder", "elbow", "wrist"))
        arm = weight("upper_arm." + side)
        fore = weight("forearm." + side)
        hand = weight("hand." + side)
        fingers = weight("fingers." + side)
        # Heat weights carry the chest down the sleeve. Restrict the
        # transition to the deltoid and keep the elbow volume on flexion.
        sleeve = ramp(arm + fore + hand + fingers, .18, .76)
        axis = (elbow - shoulder) / .3
        along = (p - shoulder) @ axis
        axis2 = (wrist - elbow) / .265
        t = (p - elbow) @ axis2
        # Keep the rounded cap of a sleeve on the clavicle. A mixed
        # rotation of the upper arm and chest flattens it in the aim pose.
        exposed = name in ("hatchet", "sum_singlet", "incense_master")
        r = .068 if exposed else .082
        if name == "incense_master":
            r = .093
        if field or frame:
            r = .068 if field else .072
        delta = p - shoulder - along[:, None] * axis
        size = np.maximum(.001, np.linalg.norm(delta, axis=1))
        blend = ramp(x*sign, .15, .25) * ramp(along, .33, .17) * ramp(z, 1.55, 1.45)
        p += delta * (blend * np.clip(r/size - 1, -.52, 0) * .82)[:, None]
        if name == "hatchet":
            p += delta * (blend * np.clip(.063/size - 1, 0, .65))[:, None]
        cap = ramp(x*sign, .12, .18) * ramp(z, 1.25, 1.38) * ramp(along, .152, .032)
        weights *= 1 - cap[:, None]
        weight("clavicle." + side)[:] += cap
        influence = sleeve * ramp(along, .026, .125)
        weights *= 1 - influence[:, None]
        bend = ramp(t, -.059, .059)
        arm += influence * (1 - bend)
        fore += influence * bend
        # Bring thin arms up to the muscle and wrist volumes of the rig.
        for center, d, u, length, radius in [
            (shoulder, axis, along, .30, .051), (elbow, axis2, t, .265, .044)
        ]:
            off = p - center - u[:, None] * d
            size = np.linalg.norm(off, axis=1)
            blend = sleeve * ramp(u, -.01, .072) * ramp(u, length, length - .103)
            p += off * (blend * np.clip(radius / np.maximum(size, .001) - 1, 0, .5))[:, None]
        if name == "hatchet" or field or frame:
            # Fit sleeves inside the wrist cuffs, retaining the elbow fold.
            extra = p - elbow - t[:, None] * axis2
            limit = .048 if name == "hatchet" else .062 - .014 * ramp(t, .07, .22)
            scale = limit / np.maximum(np.linalg.norm(extra, axis=1), .001)
            p += extra * (sleeve * ramp(t, -.072, .00) * ramp(t, .234, .157) *
                          np.clip(scale - 1, -.4, .28))[:, None]
        # Raise the inside seam of the support sleeve and round out the
        # front deltoid before the shoulder folds across the chest. The
        # support arm flexes ~100 degrees in idle and ~125 when aiming.
        if side == "L" and name not in ("hatchet", "incense_master"):
            back = ramp(y, -.095, .085)
            outer = ramp(x, .16, .251)
            local = ramp(z, 1.16, 1.29) * ramp(z, 1.51, 1.43) * ramp(along, .228, .096)
            p[:, 1] -= .038 * outer * local * ramp(y, .085, -.058)
            p[:, 2] += .035 * local * (1 - outer) * ramp(x, .126, .2)
            # Let the rear cap stay with the shoulder blade into the fold.
            hold = .78 * local * back * outer
            weights *= 1 - hold[:, None]
            weight("clavicle." + side)[:] += hold
            angle = .45 * ramp(along, .018, .145) * ramp(along, .29, .165) * sleeve
            radial = p - shoulder - along[:, None]*axis
            p += np.cross(axis, radial) * np.sin(angle)[:, None] + radial * (np.cos(angle) - 1)[:, None]
        # Circular socket into the glove cuff. The exposed cuff end turns
        # with the hand, the rest follows the forearm.
        u = t - .265
        cuff = sleeve * ramp(u, -.083, -.018)
        perp = p - wrist - u[:, None] * axis2
        p += perp * (cuff * (.031 / np.maximum(np.linalg.norm(perp, axis=1), .001) - 1))[:, None]
        hinge = sleeve * ramp(u, -.042, .014)
        weights *= 1 - hinge[:, None]
        hand += hinge

    # A jacket hem follows the pelvis even with the knee raised. Blend out
    # the automatic thigh weights and fit loose jackets to a tapered waist.
    arms = sum(weight(b+"."+s) for b in ("upper_arm", "forearm", "hand", "fingers") for s in ("L", "R"))
    middle = (1 - ramp(arms, .04, .52)) * ramp(z, .81, 1.00) * ramp(z, 1.34, 1.18)
    hips = ramp(z, 1.19, .94)
    chest = ramp(z, 1.12, 1.34)
    weights *= 1 - middle[:, None]
    weight("hips")[:] += middle * hips
    weight("chest")[:] += middle * chest
    weight("spine")[:] += middle * (1 - hips - chest).clip(min=0)
    bulky = name in ("enf_hoodie", "incense_master", "enf_track")
    width = .212 if bulky else .18
    thick = .188 if bulky else .139
    radius = np.hypot(p[:, 0]/width, p[:, 1]/thick)
    shrink = .81 * np.clip(1 - 1 / np.maximum(1, radius), 0, .44)
    p[:, :2] *= 1 - (middle * shrink)[:, None]
    if field:
        # Draw in the lower corners of the open coats and take out the
        # flare at the hip. Keep the jacket chest wide across the armholes.
        hem = ramp(z, .735, .89) * ramp(z, 1.36, .96) * ramp(arms, .5, .04)
        p[:, 0] *= 1 - hem * .105
        p[:, 1] *= 1 - hem * .074
    # Ease abrupt changes in weighting across the armpit instead of twisting
    # a single row of polygons through the whole turn of the shoulder.
    a, b = np.array([e.vertices[:] for e in mesh.edges]).T
    count = np.bincount(np.r_[a,b], minlength=len(p)).clip(min=1)
    smooth = (ramp(abs(x), .1, .21) * ramp(abs(x), .38, .29) *
              ramp(z, 1.13, 1.24) * ramp(z, 1.55, 1.45))[:, None]
    for _ in range(4):
        adj = np.zeros_like(weights)
        np.add.at(adj, a, weights[b])
        np.add.at(adj, b, weights[a])
        weights += .56 * smooth * (adj / count[:, None] - weights)
        # Ease the folds in the same transition zone without blurring
        # the face or the texture seams.
        coords = np.zeros_like(p)
        np.add.at(coords, a, p[b])
        np.add.at(coords, b, p[a])
        p += .24 * smooth * (coords / count[:, None] - p)
    mesh.vertices.foreach_set("co", p.ravel())
    indices = list(range(len(p)))
    for g in groups:
        g.remove(indices)
        for i in np.flatnonzero(weights[:, g.index] > 1e-5):
            g.add([int(i)], float(weights[i, g.index]), "REPLACE")
    # Remove flat T-pose hands at the glove seam. Keep a short wrist
    # beyond the hand cut for its flesh cap.
    bm = bmesh.new()
    bm.from_mesh(mesh)
    if name.startswith("lantern_"):
        bmesh.ops.bisect_plane(bm, geom=list(bm.verts) + list(bm.edges) + list(bm.faces),
                               plane_co=(0, 0, 1.651), plane_no=(0, .37, 1),
                               dist=1e-6, clear_outer=True)
    for side, sign in (("L", 1), ("R", -1)):
        wrist = joints["wrist." + side]
        axis = (wrist - joints["elbow." + side]).normalized()
        geom = [v for v in bm.verts if v.co.x * sign > .33]
        faces = [f for f in bm.faces if all(v.co.x * sign > .33 for v in f.verts)]
        edges = {e for f in faces for e in f.edges}
        bmesh.ops.bisect_plane(bm, geom=geom + list(edges) + faces, plane_co=wrist + .005 * axis,
                               plane_no=axis, dist=1e-6, clear_outer=True)
    # Split the fused inner seams before animation, or a running leg pulls a
    # strip of the opposite trouser leg along with it. Close each side in
    # shadow and transfer crossed weights to the corresponding leg.
    crotch = .795 if name == "gun_hoodie" else .81
    web = [f for f in bm.faces if f.calc_center_median().z < crotch
           and min(v.co.x for v in f.verts) < 0 < max(v.co.x for v in f.verts)]
    if web:
        res = bmesh.ops.bisect_plane(bm, geom=web + list({v for f in web for v in f.verts}) +
                                     list({e for f in web for e in f.edges}), dist=1e-6,
                                     plane_co=(0, 0, 0), plane_no=(1, 0, 0))
        bmesh.ops.split_edges(bm, edges=[e for e in res["geom_cut"] if isinstance(e, bmesh.types.BMEdge)])
        dl = bm.verts.layers.deform.active
        uv = bm.loops.layers.uv.active
        # Vertices within the numerical tolerance of the plane can be a
        # few ulps to either side. Determine ownership from adjacent faces
        # before moving either side of the seam.
        seams = [e for e in bm.edges if e.is_boundary and all(abs(v.co.x) < .0001 for v in e.verts)]
        left = {v for v in bm.verts if (v.co.x > .0001 or
                (abs(v.co.x) <= .0001 and sum(f.calc_center_median().x for f in v.link_faces) > 0))}
        for side, sign in (("L", 1), ("R", -1)):
            other = "R" if side == "L" else "L"
            edges = [e for e in seams if e.link_faces[0].calc_center_median().x * sign > 0]
            for v in bm.verts:
                if v.co.z >= crotch or v.co.x * sign < -.0001 or abs(v.co.x) > .12:
                    continue
                if (v in left) != (sign > 0):
                    continue
                t = min(1, (crotch - v.co.z) / .10)
                v.co.x += sign * .012 * t * (1 - abs(v.co.x) / .12)
                for part in ("thigh.", "shin.", "foot."):
                    a, b = groups[part + other].index, groups[part + side].index
                    if a in v[dl]:
                        value = v[dl][a] * t
                        v[dl][a] -= value
                        v[dl][b] = v[dl].get(b, 0) + value
            if edges:
                # An open seam runs up the inside of each leg. Its ends
                # meet at the crotch. Close it there before filling.
                ends = set()
                for e in edges:
                    ends.symmetric_difference_update(e.verts)
                if len(ends) == 2:
                    pair = tuple(ends)
                    edges.append(bm.edges.get(pair) or bm.edges.new(pair))
                faces = bmesh.ops.holes_fill(bm, edges=edges)["faces"]
                for f in faces:
                    f.normal_update()
                    if f.normal.x * sign > 0:
                        f.normal_flip()
                    for loop in f.loops:
                        loop[uv].uv = (1.04 + loop.vert.co.y * .15, .45 + (loop.vert.co.z - .65) * .12)
                if faces:
                    bmesh.ops.triangulate(bm, faces=faces)
        # At the top the two filled seams may end a triangle apart.
        rim = [e for e in bm.edges if e.is_boundary and
               all(abs(v.co.x) < .025 and abs(v.co.z-crotch) < .045 for v in e.verts)]
        if rim:
            for face in bmesh.ops.holes_fill(bm, edges=rim)["faces"]:
                for loop in face.loops:
                    loop[uv].uv = (1.04 + loop.vert.co.y * .15, .47)
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()
