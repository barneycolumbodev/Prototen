class_name EnemyLifeConfig
extends Resource
## How a man moves while he isn't doing anything (EnemyLife, docs/design.md §5.6d).

## Only this close to the camera, and on screen (m).
@export var reach: float = 18.0
@export_group("Feet")
## A foot stays down until the body has turned this far from it, or moved this far (degrees, m).
@export var turn_max: float = 26.0
@export var slip_max: float = 0.13
## What it puts right once he's stopped turning.
@export var turn_rest: float = 9.0
## One step (s) and how high it goes (m).
@export var step_time: float = 0.2
@export var step_lift: float = 0.055
## Quicker steps the faster he turns (a share per radian per second).
@export var step_hurry: float = 0.32
@export_group("Weight")
## The hips go this far over the leg that carries him (m), and sink on the other side (degrees).
@export var shift: float = 0.052
@export var hip_drop: float = 5.5
## He stays on one leg this long (s, from and to).
@export var hold: Vector2 = Vector2(2.2, 6.0)
@export_group("Head")
## How far the head goes past the body, sideways and up or down (degrees).
@export var look_yaw: float = 68.0
@export var look_pitch: float = 24.0
## How quick it is (1/s).
@export var look_speed: float = 13.0
## He looks about on his own this often (s) and this far (degrees).
@export var glance_every: Vector2 = Vector2(1.6, 5.0)
@export var glance_yaw: Vector2 = Vector2(14.0, 46.0)
## How long he looks at a shot or a blast, and at a friend who falls (s).
@export var look_at_noise: float = 0.9
@export var look_at_fallen: float = 1.1
