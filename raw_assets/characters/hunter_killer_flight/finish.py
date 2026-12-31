"""HK-09F's surfaces.

Who owns it: an air force, on paper. How it's kept: by the hour, by a crew
that signs for it, so it's clean where it matters and filthy where it doesn't.
What it's made of: aluminium sheet under low-visibility grey, green primer
where the paint has gone, bare titanium along every leading edge, a composite
nose, hydraulic struts with chrome where they slide, and soot behind anything
that burns.
"""

from markings import FIELDS, mask
from surfaces import COMMON, Look

TABLE = {
    **COMMON,
    "skin": dict(kind="paint", skin="sheet", color="22272b", metal=0.62, rough=0.43, chips=0.30, streak=0.55, dust=0.10, primer="59603c", under="8d9192", tarnish="66675f", fade=0.40, faded="343b40", grime="0c0b0a", vary=0.22),
    "tail": dict(kind="paint", skin="sheet", color="1b1f22", metal=0.62, rough=0.42, chips=0.34, streak=0.5, dust=0.1, primer="59603c", under="8d9192", tarnish="66675f", fade=0.35, faded="2b3135", grime="121110", vary=0.12),
    "sooty": dict(kind="paint", skin="sheet", color="191b1c", metal=0.55, rough=0.56, chips=0.24, streak=0.8, dust=0.3, soil="17140f", primer="4b4f35", under="77797a", fade=0.4, faded="282b2c", grime="0c0b0a", vary=0.12),
    "composite": dict(kind="paint", skin="sheet", color="1c1e20", metal=0.05, rough=0.46, chips=0.14, streak=0.3, dust=0.12, primer="3b3d3c", under="55534c", tarnish="3f3d38", fade=0.4, faded="303335"),
    "inner": dict(kind="paint", skin="sheet", color="4d150d", metal=0.3, rough=0.5, chips=0.25, streak=0.6, dust=0.2, primer="59603c", under="8d9192", fade=0.3, faded="5f2418", grime="120d0a"),
    "gear": dict(kind="paint", skin="sheet", color="34383a", metal=0.65, rough=0.36, chips=0.30, streak=0.7, dust=0.2, primer="59603c", under="8d9192", fade=0.3, faded="464a4c", grime="15120f"),
    "leading": dict(kind="bare", color="777c7f", metal=0.96, rough=0.33, grime=0.75),
    "duct": dict(kind="plain", color="17191a", metal=0.5, rough=0.5),
    "rivet": dict(kind="bare", color="3d4144", metal=0.8, rough=0.42, grime=0.8),
    "titanium": dict(kind="bare", color="6d6257", metal=0.98, rough=0.34, grime=0.7),
    "burnt": dict(kind="bare", color="4a4452", metal=0.98, rough=0.32, grime=0.8),
    "glass": dict(kind="plain", color="10161c", metal=0.6, rough=0.08, bump=0),
    "carbon": dict(kind="black", color="17181a", metal=0.25, rough=0.34, rust=0.0, rub=0.4),
    "cable": dict(kind="plain", color="1d1b1a", metal=0.05, rough=0.55),
    "launcher": dict(kind="paint", skin="grit", color="24282b", metal=0.4, rough=0.5, chips=0.36, streak=0.4, dust=0.15, primer="59603c", under="8d9192", fade=0.3, faded="373c40", grime="0f0e0d"),
    "warhead": dict(kind="paint", skin="sheet", color="5a1a10", metal=0.2, rough=0.4, chips=0.12, streak=0.2, primer="6d6a5c", under="8d9192", fade=0.2, faded="6b2618"),
    "beacon": dict(kind="light", color="ff1604", metal=0.1, rough=0.2, glow=7),
    "slit": dict(kind="light", color="ff1604", metal=0.1, rough=0.25, glow=3.4),
    "strobe": dict(kind="light", color="ff1604", metal=0.1, rough=0.2, glow=4),
    "ground": dict(kind="ground", color="8b8f91", metal=1.0, rough=0.30),
    # The hands are the ground machine's
    "black": dict(kind="black", color="26292b", metal=0.82, rough=0.46, rust=0.3, rub=0.7),
    "plate": dict(kind="paint", skin="sheet", color="22272b", metal=0.62, rough=0.44, chips=0.30, streak=0.5, dust=0.12, primer="59603c", under="8d9192", fade=0.35, faded="343b40"),
}

look = Look(TABLE, FIELDS, mask, inks=("7c1d12", "8d9294", "0c0d0e"))
