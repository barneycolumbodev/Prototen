"""Per-weapon trace regions for trace.py: pixel polygons in each reference photo
(after its `rotate`/`flip`), the scale and the origin (top of the pistol grip,
where the right hand's web sits). Read off zoomed crops of the photos.
"""

# ------------------------------------------------------------------ Type 56
# "Type 56.jpg", U.S. Bureau of Alcohol, Tobacco, Firearms and Explosives, public
# domain (Wikimedia Commons), 1920 x 499 thumbnail of the 3000 x 780 original. A
# Chinese Type 56 with the fixed wooden stock, right side, the spike bayonet
# folded under the barrel, no magazine. Butt (x 37) to muzzle (x 1855) is the
# rifle's 874 mm: 2.080 px/mm. Bore line on row 170 (the muzzle nut's centre).
# The magazine is traced from the cutaway "Chinese type 56 AK47.jpg" (KVDP,
# public domain), scaled to the same 874 mm (2.153 px/mm) and placed by the
# magazine catch's front edge and the receiver's underside.
T56_S = 1818 / 874.0
T56_O = (603, 234)
T56_CUT_S = (1894 - 12) / 874.0
_CATCH_MAIN, _CATCH_CUT = (822, 232), (803, 222)
T56_CUT_O = (_CATCH_CUT[0] - (_CATCH_MAIN[0] - T56_O[0]) * T56_CUT_S / T56_S,
             _CATCH_CUT[1] - (_CATCH_MAIN[1] - T56_O[1]) * T56_CUT_S / T56_S)

TYPE56 = {
    "source": "Type 56.jpg (ATF, public domain) + Chinese type 56 AK47.jpg (KVDP, public domain), Wikimedia Commons",
    "px_per_mm": T56_S, "origin_px": T56_O, "thresh": 24,
    "parts": {
        "buttplate": {"region": [(30, 130), (66, 130), (66, 400), (30, 400)], "blur": 1.2},
        "stock": {"region": [(64, 120), (522, 120), (522, 250), (64, 400)], "blur": 2.0, "eps": 1.0},
        "receiver": {"region": [(518, 48), (1163, 48), (1163, 129), (1079, 129), (1079, 237), (518, 237)], "blur": 0.8},
        "grip": {"region": [(500, 237), (670, 237), (676, 256), (650, 455), (500, 455)], "blur": 2.0, "eps": 1.0},
        # The trigger guard, trigger, magazine catch and front sight are drawn in
        # build.py (photo pixels): glare and the white background broke them up here.
        # The folded bayonet's blade crosses in front of the handguard's lower edge: the
        # region follows that edge (233 at the back, 205 at the front ferrule).
        "handguard_low": {"region": [(1079, 131), (1404, 131), (1404, 204), (1135, 231), (1079, 238)], "blur": 1.6},
        "handguard_up": {"region": [(1163, 60), (1406, 60), (1406, 132), (1163, 132)], "blur": 1.6},
        "gas_tube": {"kind": "lathe", "region": [(1406, 86), (1516, 86), (1516, 136), (1406, 136)], "axis_y": 112,
                     "edge": "top", "step": 4},
        "gas_block": {"region": [(1514, 86), (1634, 86), (1634, 168), (1514, 168)]},
        "barrel": {"kind": "lathe", "region": [(1404, 140), (1700, 140), (1700, 171), (1404, 171)], "axis_y": 170,
                   "edge": "top", "max_r": 18, "step": 3},
        "bayonet_hinge": {"region": [(1560, 198), (1690, 198), (1690, 256), (1560, 256)], "blur": 1.0},
    },
    "second": {
        "px_per_mm": T56_CUT_S, "origin_px": T56_CUT_O, "thresh": 30,
        "parts": {
            "magazine": {"region": [(816, 210), (980, 210), (1105, 380), (1155, 575), (1072, 612), (866, 458),
                                    (815, 330), (812, 262)], "solid": True, "blur": 1.5},
        },
    },
}

SPECS = {"type56": TYPE56}

# ------------------------------------------------------------------ Uzi
# "Uzi-nobg.png" (John Torch II, Wikimedia Commons, CC0), 1200 x 740 with the
# background cut away: an Action Arms import Uzi, right side, stock folded. The
# folded SMG is 470 mm with its barrel ~20 mm past the nut, so butt (x 20) to
# the nut's face (x 1030) is 450 mm: 2.24 px/mm (receiver 71 mm tall, as on the
# real gun). This import has the semi-auto's long barrel; the model keeps the
# SMG's short one (ends 28 mm past the nut). Origin: the grip's top centre.
UZI = {
    "source": "Uzi-nobg.png (John Torch II, CC0), Wikimedia Commons",
    "px_per_mm": 1010 / 450.0, "origin_px": (432, 302),
    "parts": {
        # The sights stand on top and are narrower than the receiver; the round
        # cocking knob is turned in build.py.
        "receiver": {"region": [(84, 147), (205, 147), (205, 137), (688, 137), (752, 137), (860, 137), (860, 147),
                                (968, 147), (968, 192), (640, 192), (640, 303), (346, 303), (346, 238), (84, 238)],
                     "blur": 0.8},
        "rear_sight": {"region": [(84, 80), (205, 80), (205, 149), (84, 149)], "blur": 0.6},
        "front_sight": {"region": [(860, 80), (968, 80), (968, 190), (860, 190)], "blur": 0.6},
        "handguard": {"region": [(640, 190), (948, 190), (948, 306), (640, 306)], "blur": 0.8},
        "nut": {"kind": "lathe", "region": [(962, 180), (1032, 180), (1032, 268), (962, 268)], "axis_y": 224,
                "edge": "both", "step": 2},
        "stock": {"region": [(4, 170), (84, 170), (84, 238), (346, 238), (346, 332), (205, 332), (112, 452),
                             (112, 548), (4, 548)], "blur": 0.8},
        "grip": {"region": [(346, 303), (522, 303), (522, 534), (346, 534)], "blur": 1.0},
        "magazine": {"region": [(412, 534), (512, 534), (512, 662), (412, 662)], "blur": 0.6},
        "guard": {"region": [(508, 296), (650, 296), (650, 398), (508, 398)], "blur": 0.6, "min_area": 8},
    },
}
SPECS["uzi"] = UZI
