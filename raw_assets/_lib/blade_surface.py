"""Common grip coordinates for the held knife, snatched blades and their world models."""
from copy import copy

import numpy as np

from field2d import polyline_dist
from fieldwear import Surface, finish_options, ramp


def blade_maps():
    args = finish_options()
    tool = Surface(args.maps, 2 if args.fast else 1)
    held = any(name.startswith("blade_") for name in tool.kinds)
    # X runs the length of the tool. Z points toward the cutting edge.
    if held:
        axes = np.array(((0, 1, 0), (1, 0, 0), (0, 0, -1)), np.float32)
    else:
        # Undo the metre spacing and tilted melee socket from triad_arms/build.py.
        tool.pos[:, 2] -= np.round(tool.pos[:, 2])
        tool.pos -= (-.018, 0, -.052)
        tilt = np.arctan2(.045, .105)
        s, c = np.sin(tilt), np.cos(tilt)
        axes = np.array(((s, 0, c), (0, -1, 0), (c, 0, -s)), np.float32)
    tool.pos = tool.pos @ axes.T
    tool.nor = tool.nor @ axes.T
    weights = np.abs(tool.nor) ** 4 + 1e-6
    tool.weight = weights / weights.sum(1, keepdims=True)
    return tool, held, args.out


def cheeks(tool):
    """Skew the scan slightly across the thickness. A scratch on one side
    shouldn't appear in exactly the same spot on the other side."""
    worn = copy(tool)
    worn.pos = tool.pos.copy()
    worn.pos[:, 0] += .82 * tool.pos[:, 1]
    return worn


def stroke(x, z, points, radius):
    """Proof marks cut with a round tool. Dimensions in millimetres."""
    return ramp(polyline_dist(x, z, points), radius + .22, radius - .22)
