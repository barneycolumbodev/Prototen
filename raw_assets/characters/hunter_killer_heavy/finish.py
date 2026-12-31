"""HK-12's surfaces.

Who owns it: a motor pool. How it's kept: like a tank, which is to say greased,
patched, repainted by hand over whatever was there, and never washed. What it's
made of: cast and rolled armour with a sand-rough skin, weld laid on by hand,
manganese track, rubber tyres, and black oily machinery wherever it bends.
Olive so dark it's nearly brown, chipped to primer at the corners and to steel
where it has hit things; mud to the shin and soot behind the stacks.
"""

from markings import FIELDS, mask
from surfaces import COMMON, Look

OLIVE = dict(
    kind="paint", metal=0.55, rough=0.62, primer="3a1d14", under="5c5b59", tarnish="2e2a26", near=0.13, struck="65625d",
    faded="35362a", grime="0f0d0a", soil="3e372b", mire="2a2218", dried="463a2b", streak=0.80, vary=0.20,
    cavity=0.80, bore=2.3, reach=0.035, rust="2b1c10",
)

TABLE = {
    **COMMON,
    # Two skins of the same paint: cast like a sand mould, rolled like plate
    "cast": dict(OLIVE, skin="cast", color="22271b", chips=0.80, fade=0.50, dust=0.32, hits=0.5, mud=0.94, mud_top=0.66),
    "olive": dict(OLIVE, skin="grit", color="262b1e", chips=0.85, fade=0.55, dust=0.34, hits=0.45, mud=0.94, mud_top=0.66),
    # Boxes bolted on later, from another batch
    "brick": dict(OLIVE, skin="sheet", color="2d2c1c", faded="403c28", chips=0.50, fade=0.6, dust=0.38, hits=0.06, near=0.08, vary=0.26),
    # Everything behind the exhausts
    "soot": dict(OLIVE, skin="grit", color="14130e", faded="211f18", chips=0.30, fade=0.4, dust=0.12, under="4a4742"),
    "track": dict(kind="bare", bright="5a524a", shine=0.55, color="3d3630", metal=0.80, rough=0.50, grime=0.9, dirt="231a13", lump=0.9),
    "iron": dict(kind="bare", bright="4d4a46", shine=0.55, color="242322", metal=0.74, rough=0.46, grime=0.75, dirt="15110d", lump=0.7),
    "joint": dict(kind="bare", bright="4a4a4b", shine=0.55, color="1f1f20", metal=0.72, rough=0.40, grime=0.6, dirt="120e0b", lump=0.4),
    "steel": dict(kind="bare", bright="807c76", shine=0.55, color="56534f", metal=0.88, rough=0.38, grime=0.8, dirt="1d1611"),
    "nickel": dict(kind="bare", bright="6e6b66", shine=0.55, color="4a4845", metal=0.86, rough=0.40, grime=0.8, dirt="17120e"),
    "chrome": dict(kind="bare", color="6a6967", metal=0.92, rough=0.26, grime=0.7, dirt="1d1814"),
    "brass": dict(kind="bare", color="5c4426", metal=0.85, rough=0.42, grime=0.8, dirt="17110b"),
    "gun": dict(kind="black", color="1e201f", metal=0.80, rough=0.46, rust=0.4, rub=0.35, hits=0.12, beat=0.4),
    "burnt": dict(kind="bare", bright="5a4a3e", shine=0.55, color="3c2f27", metal=0.80, rough=0.52, grime=0.85, dirt="0e0b09", lump=0.9),
    "face": dict(kind="bare", bright="85827d", shine=0.5, color="5b5957", metal=0.92, rough=0.36, grime=0.8, dirt="221a15", lump=1.2),
    # Where rounds bounced
    "spall": dict(kind="bare", color="251a14", metal=0.25, rough=0.74, grime=0.6, dirt="1a1410", lump=1.2),
    "dent": dict(kind="bare", color="6d6b68", metal=0.90, rough=0.38, grime=0.7, dirt="1f1915", lump=1.4),
    "rubber": dict(kind="plain", color="131312", metal=0.0, rough=0.80, dust=0.7, soil="393126"),
    "sight": dict(kind="light", color="8f0b02", metal=0.2, rough=0.12, glow=1.7),
    "ember": dict(kind="light", color="ff1c04", metal=0.2, rough=0.2, glow=5.5),
    "core": dict(kind="light", color="ff6a2c", metal=0.1, rough=0.17, glow=11),
    "lamp": dict(kind="plain", color="2c3231", metal=0.55, rough=0.14, bump=0),
    "neon": dict(kind="plain", color="0a2024", metal=0.1, rough=0.25, bump=0),
}
look = Look(TABLE, FIELDS, mask, inks=("5a1a10", "a9a58f", "0c0d0e"))
