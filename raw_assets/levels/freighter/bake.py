"""Feed Deadweight's GPU atlas and photometric points to the island BVH baker."""
import ctypes as C

import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt

import tracer
from tracer import p


class DeckBake(tracer.Tracer):
    def __init__(self, soup, k):
        self.s = soup
        self.k = k
        self.L = tracer.lib()
        mean = np.array([v["mean_linear"] for v in k.layers.values()], np.float32)
        alb = np.clip(mean[soup.layer] * soup.tint.mean(1) * 2, 0, .82)
        lamp = (soup.layer == k.L("lamp")).astype(np.uint8)
        emi = alb*soup.emit[:,None]
        self.L.scene(soup.n, p(soup.v), p(soup.uv), p(np.full(soup.n,-1,np.int32), C.c_int32),
                     p(alb), p(emi), p(lamp,C.c_uint8), None, 0)
        lights = []
        for m in k.markers:
            if m["kind"] != "light":
                continue
            col = np.array(m["color"])**2.2 * m["energy"] * .80
            cone = np.cos(np.deg2rad(m["spot"]*.5)) if "spot" in m else -2
            lights.append([*m["p"], *col, m["radius"], m["range"], *m.get("dir",(0,0,0)),cone])
        assert len(lights) < 128
        sky = np.array([[.085,.123,.187],[.024,.036,.049]],np.float32)
        self.L.lighting(p(np.array([.6,.48,.64],np.float32)),p(np.zeros(3,np.float32)),C.c_float(.02),
                        p(sky),1,2,len(lights),p(np.array(lights,np.float32)))

    def contact(self, k, pos):
        # Soft contact term for the plate beneath each piece of cargo. Keep
        # the light from overlapping cones off the deck right under its feet.
        q = np.ones(len(pos), np.float32)
        for m in k.colliders:
            x, y, z = m["c"]
            w, d, h = m["s"]
            if m.get("clip") or abs(z-h*.5) > .19:
                continue
            a = np.radians(m["yaw"])
            dx,dy = pos[:,0]-x,pos[:,1]-y
            u = np.maximum(0,abs(dx*np.cos(a)+dy*np.sin(a))-.5*w)
            v = np.maximum(0,abs(dy*np.cos(a)-dx*np.sin(a))-.5*d)
            r = np.sqrt(u*u+v*v) if m.get("shape")!="cyl" else np.maximum(0,np.hypot(dx,dy)-.5*w)
            q *= 1-.89*np.exp(-r*6.)
        return q

    def write(self, dest, size, spp):
        s = self.s
        ids, uv = self.texels(np.arange(s.n),size,size,.24)
        y, x = np.nonzero(ids>=0)
        direct, bounce = np.zeros((2,size,size,3),np.float32)
        for start in range(0,len(x),300000):
            at = y[start:start+300000],x[start:start+300000]
            tri = ids[at]
            w = uv[at]
            bary = np.column_stack((1-w.sum(1),w))
            pos = np.einsum("ij,ijk->ik",bary,s.v[tri])
            d, i, _ = self.light(pos,s.fn[tri],spp=spp,nsun=1,bounces=1,seed=start+23)
            floor = (abs(pos[:,2]) < .045) & (s.fn[tri,2] > .9)
            occ = self.contact(self.k,pos[floor])[:,None]
            d[floor] *= occ
            i[floor] *= occ
            direct[at],bounce[at] = d,i
            print("Lighting",start+len(tri),"/",len(x),flush=True)
        # Denoise only within a chart. Keep cast shadows sharp.
        charts = np.where(ids<0,-1,s.chart[ids])
        for light, steps in ((direct,1),(bounce,5)):
            for step in range(steps):
                total, weight = light*2, np.full(ids.shape,2,np.float32)
                for j,axis in ((1,0),(-1,0),(1,1),(-1,1)):
                    same = np.roll(charts,j,axis) == charts
                    total += np.roll(light,j,axis)*same[...,None]
                    weight += same
                light[:] = total/weight[...,None]
        rgb = np.sqrt(np.clip((direct+bounce)/8,0,1))*255
        near = distance_transform_edt(ids<0,return_distances=False,return_indices=True)
        Image.fromarray(rgb.astype(np.uint8)[tuple(near)]).save(dest)
