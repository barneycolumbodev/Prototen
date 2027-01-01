"""HK-09's surfaces.

Who owns it: whoever wants it feared, so nobody paints it. How it's kept: the
edges are dressed before every job and the rest is wiped down with oil. What
it's made of: oxide-black tool steel, ground bright only along the edges that
face you; machined bearings; a carbon blade to walk on; and a thermal shroud
in heavy canvas, washed out along its folds, muddy at the hem.
"""

from markings import FIELDS, mask
from surfaces import COMMON, Look

TABLE = {
    **COMMON,
    "black": dict(kind="black", color="25272a", metal=0.82, rough=0.47, rust=0.5, rub=0.75, hits=0.20, beat=0.5),
    "plate": dict(kind="paint", skin="sheet", color="25272a", metal=0.70, rough=0.46, chips=0.16, streak=0.25, dust=0.2, primer="303337", under="85888a", fade=0.3, faded="36393c"),
    "mask": dict(kind="black", color="2c2f32", metal=0.88, rough=0.38, rust=0.34, rub=0.6, hits=0.30, beat=0.6),
    "ground": dict(kind="ground", color="8b8f91", metal=1.0, rough=0.30),
    "gunplate": dict(kind="black", color="2a2c2e", metal=0.80, rough=0.44, rust=0.5, rub=0.8, hits=0.25, beat=0.5),
    # The shard gun: nobody painted it. Plain plate, browned copper, tungsten run hot
    "bareplate": dict(kind="bare", color="5b5f62", metal=0.94, rough=0.37, grime=0.75),
    "prong": dict(kind="bare", color="6d6a66", metal=1.0, rough=0.24, grime=0.25),
    "winding": dict(kind="bare", color="7a3c20", metal=0.95, rough=0.33, grime=0.45),
    "varnish": dict(kind="plain", color="2a120a", metal=0.0, rough=0.42),
    "ceramic": dict(kind="plain", color="7d776b", metal=0.0, rough=0.55),
    "can": dict(kind="paint", skin="sheet", color="1f2224", metal=0.3, rough=0.42, chips=0.18, streak=0.2, dust=0.25, primer="303337", under="7d7f80", fade=0.2, faded="2c2f31"),
    "wheel": dict(kind="ground", color="a9adad", metal=1.0, rough=0.24, left=0.2),
    "window": dict(kind="plain", color="170a06", metal=0.1, rough=0.3, bump=0),
    "carbon": dict(kind="black", color="17181a", metal=0.25, rough=0.34, rust=0.0, rub=0.4),
    "cable": dict(kind="plain", color="1d1b1a", metal=0.05, rough=0.55),
    "slit": dict(kind="light", color="ff2a08", metal=0.2, rough=0.3, glow=3.2),
    "shroud": dict(kind="canvas", color="1a1918", faded="4b473f", rough=0.90, fade=0.85, mud=0.7, soil="3a3228", mud_top=1.35, thread=2.2),
    "lining": dict(kind="canvas", color="33100a", faded="57221a", rough=0.92, fade=0.35, mud=0.6, soil="3c3026", mud_top=1.25, thread=2.2),
}

look = Look(TABLE, FIELDS, mask, inks=("5e150d", "b9b5a8", "0c0d0e"))
