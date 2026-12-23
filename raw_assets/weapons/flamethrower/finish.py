#!/usr/bin/env python3
"""Finish the baked gun: run once after build.py (system python, cv2).

  python3 raw_assets/weapons/flamethrower/finish.py assets/weapons/flamethrower

The bake's faint bump on flat faces is one to three steps out of 255, which in
game shows as contour bands, like wood grain. Those steps are pulled flat and a
fine cast-paint grain goes over the painted metal instead. The glTF also gets a
tint: the game's key lights are warm, and the olive drab (7.5Y 3/1) came out tan.
"""
import json
import os
import sys

import cv2
import numpy as np

SHRINK = 3.0    # levels pulled towards flat
GRAIN = 3.2     # levels, one sigma

TINT = [0.50, 0.57, 0.45, 1.0]

tex = os.path.join(sys.argv[1], "textures")
path = os.path.join(tex, "flamethrower_normal.png")
n = cv2.imread(path)[:, :, ::-1].astype(np.float32)
metal = cv2.imread(os.path.join(tex, "flamethrower_orm.png"))[:, :, 0].astype(np.float32) / 255.0
size = n.shape[0]
xy = n[:, :, :2] - 128.0
xy = np.sign(xy) * np.maximum(np.abs(xy) - SHRINK, 0.0)
# The grain is made at the size the game loads (2048), so that it survives.
g = np.random.default_rng(11).normal(0, 1, (2048, 2048, 2)).astype(np.float32)
g = cv2.GaussianBlur(g, (0, 0), 0.8)
g *= GRAIN / g.std()
g = cv2.resize(g, (size, size), interpolation=cv2.INTER_LINEAR)
xy += g * (1.0 - np.clip(metal * 1.5, 0, 1))[:, :, None]
xy = np.clip(xy, -127, 127)
z = np.sqrt(np.maximum(1.0 - (xy[:, :, 0] / 127) ** 2 - (xy[:, :, 1] / 127) ** 2, 0.0)) * 127
keep = n[:, :, 2] < 128          # facing away in the bake: leave as it is
z = np.where(keep, n[:, :, 2] - 128, z)
out = np.dstack([xy, z]) + 128.0
cv2.imwrite(path, np.clip(np.round(out), 0, 255).astype(np.uint8)[:, :, ::-1])
print("flamethrower: grain ->", path)

gltf = os.path.join(sys.argv[1], "flamethrower.gltf")
with open(gltf) as f:
    doc = json.load(f)
for m in doc["materials"]:
    m["pbrMetallicRoughness"]["baseColorFactor"] = TINT
with open(gltf, "w") as f:
    json.dump(doc, f, indent="\t", separators=(",", ":"))
print("flamethrower: tint ->", gltf)
