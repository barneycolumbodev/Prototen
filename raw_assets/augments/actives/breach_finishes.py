"""Linear RGB finishes shared by the folded hardware and the animated rigs."""
from typing import NamedTuple


class Finish(NamedTuple):
    shell: tuple
    trim: tuple
    light: tuple


FINISHES = {
    "pd6_piledriver": Finish((0.24, 0.026, 0.012), (0.95, 0.22, 0.018), (1.0, 0.32, 0.035)),
    "cw7_crosswire": Finish((0.72, 0.72, 0.84), (0.29, 0.04, 0.66), (0.72, 0.16, 1.0)),
    "bl8_breakwater": Finish((0.012, 0.055, 0.17), (0.018, 0.48, 0.34), (0.035, 1.0, 0.54)),
}
