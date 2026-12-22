"""Linear RGB finishes shared by the folded hardware and the animated rigs."""
from typing import NamedTuple


class Finish(NamedTuple):
    shell: tuple
    trim: tuple
    light: tuple


FINISHES = {
    "pd6_piledriver": Finish((0.24, 0.026, 0.012), (0.95, 0.22, 0.018), (1.0, 0.32, 0.035)),
    "cw7_crosswire": Finish((0.082, 0.091, 0.068), (0.031, 0.035, 0.039), (0.76, 0.33, 0.058)),
    "bl8_breakwater": Finish((0.044, 0.051, 0.054), (0.16, 0.148, 0.097), (0.76, 0.33, 0.058)),
    "xs4_switchback": Finish((0.40, 0.43, 0.36), (0.94, 0.18, 0.012), (0.03, 0.84, 1.0)),
    "rk8_requisition_key": Finish((0.059, 0.069, 0.053), (0.51, 0.063, 0.024), (0.05, 0.86, 0.64)),
}
