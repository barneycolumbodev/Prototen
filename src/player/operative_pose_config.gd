class_name OperativePoseConfig
extends Resource
## GS-2 body proportions and animation tuning, in metres and degrees.
## Speed, cadence, stance transitions and kicks come from the controller.

@export_group("Stance")
@export var stance_width: float = 0.38
@export var stance_stagger: float = 0.20
@export var ready_drop: float = 0.058
@export var crouch_setback: float = 0.20
@export var crouch_drop: float = 0.55
@export var slide_drop: float = 0.835
@export var ready_lean_deg: float = 8.0
@export var shoulder_turn_deg: float = 10.0
@export_range(0.0, 1.0) var aim_share: float = 0.28
@export var breath_hz: float = 0.24

@export_group("Stride")
## Forward and lateral reach of a boot from mid-stance.
@export var forward_reach: float = 0.30
@export var lateral_reach: float = 0.17
@export var walk_lift: float = 0.14
@export var sprint_lift: float = 0.30
@export var weight_shift: float = 0.032
@export var pelvis_twist_deg: float = 9.0
