"""Inspection room for the shop: the Ravager's lights and cove, any subject."""

import importlib.util
import sys
from pathlib import Path

RAVAGER = Path(__file__).resolve().parent.parent / "hunter_killer_ravager"


def _borrow():
    """The Ravager's finish.py under another name; ours are called the same."""
    held = {k: sys.modules.pop(k, None) for k in ("markings",)}
    sys.path.insert(0, str(RAVAGER))
    spec = importlib.util.spec_from_file_location("ravager_finish", RAVAGER / "finish.py")
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    sys.path.pop(0)
    sys.modules.pop("markings", None)
    for k, v in held.items():
        if v:
            sys.modules[k] = v
    return mod


_room = _borrow()
Graph, rgb, aim = _room.Graph, _room.rgb, _room.aim


def light(sc, mood="shop"):
    _room.studio(sc, mood)


# Position, target, vertical span in metres, aspect. Feet at the origin, facing -Y.
VIEWS = {
    "hero": ((2.7, -5.8, 1.05), (0, 0.02, 1.36), 2.95, 0.80),
    "off": ((-2.9, -5.6, 1.25), (0, 0.02, 1.36), 2.95, 0.80),
    "front": ((0, -12, 1.36), (0, 0, 1.36), 2.90, 0.72),
    "side": ((12, -0.4, 1.35), (0, 0.05, 1.36), 2.90, 0.80),
    "rear": ((-4.4, 8, 2.5), (0, 0.10, 1.36), 2.95, 0.80),
    "back": ((0, 12, 1.6), (0, 0, 1.36), 2.90, 0.80),
    "face": ((0.80, -3.1, 2.50), (0.0, -0.12, 2.47), 0.72, 1.0),
    "mug": ((-0.45, -3.4, 2.44), (0.0, -0.12, 2.46), 0.62, 1.0),
    "bust": ((1.25, -4.2, 2.30), (0.0, -0.05, 2.20), 1.25, 1.1),
    "torso": ((1.5, -4.2, 1.95), (0, 0, 1.90), 1.35, 1.0),
    "waist": ((1.3, -4.0, 1.55), (0, 0, 1.52), 0.95, 1.0),
    "arm": ((3.4, -2.8, 1.8), (0.50, 0, 1.75), 1.45, 0.7),
    "hand": ((2.4, -2.5, 1.5), (0.45, -0.12, 1.12), 0.60, 0.9),
    "leg": ((2.6, -3.9, 1.0), (0.12, 0, 0.75), 1.55, 0.75),
    "foot": ((1.9, -2.6, 0.75), (0.15, 0.0, 0.25), 0.80, 1.0),
    "under": ((1.6, -5.0, -1.4), (0, 0, 1.55), 2.6, 0.9),
    "kit": ((2.6, -2.2, 1.5), (0, -0.08, 0.72), 1.06, 1.0),
    "kitoff": ((-2.6, -2.2, 1.5), (0, -0.08, 0.72), 1.06, 1.0),
    "gun": ((2.6, -1.9, 2.0), (0.05, -0.16, 1.15), 0.86, 1.9),
    "gunoff": ((-2.4, -2.2, 1.9), (0.05, -0.16, 1.15), 0.86, 1.9),
    "gunside": ((6, -0.16, 1.2), (0.05, -0.16, 1.15), 0.60, 2.1),
    "gunrear": ((-0.8, 2.2, 1.9), (0.05, -0.10, 1.15), 0.74, 1.4),
    "mount": ((1.5, -1.25, 0.95), (0.06, -0.15, 0.14), 0.62, 1.9),
    "mountoff": ((-1.3, -1.4, 0.85), (0.06, -0.15, 0.14), 0.62, 1.9),
    "backside": ((-1.7, 4.4, 2.6), (0, 0, 1.95), 1.45, 1.0),
}
