class_name ArmsFeel
extends Resource
## The small movements between things (docs/design.md §5.4a): how a gun leaves
## the hands, how the free hand comes off it, and how the arms settle. Looks
## only: no gun is ready later for any of it. Values: data/player/arms_feel.tres.

@export_group("Letting go")
## A gun you let go of falls this far (m) and turns this much (deg, camera
## axes) in this long (s), under the one that's already coming up.
@export_range(0.05, 1.0) var leave_time: float = 0.16
@export var leave_drop: float = 0.42
@export var leave_turn_deg: Vector3 = Vector3(-24.0, 0.0, 8.0)
## The free hand comes off the gun and back onto it (s), by this way (weapon
## space: +X muzzle, +Y up, +Z right).
@export_range(0.0, 0.5) var hand_off_time: float = 0.11
@export_range(0.0, 0.5) var hand_on_time: float = 0.14
@export var hand_away: Vector3 = Vector3(-0.1, -0.3, -0.12)
@export var hand_away_turn_deg: Vector3 = Vector3(20.0, 0.0, -30.0)
## What a reload had open (cover, cylinder) falls shut in this long (s) when it's cut short.
@export_range(0.01, 0.5) var shut_time: float = 0.12

@export_group("Settling")
## A landing pushes the gun down over this long (s), not in one frame.
@export_range(0.005, 0.2) var land_spread: float = 0.045
## After a burst of `burst_from` s the arms give a little when the trigger comes
## up, all of it from `burst_full` s: metres (camera space) and degrees (weapon space).
@export var burst_from: float = 0.35
@export var burst_full: float = 1.4
@export var burst_offset: Vector3 = Vector3(0.002, -0.011, -0.012)
@export var burst_turn_deg: Vector3 = Vector3(1.6, -0.5, -1.7)
## Breathing at rest (m, breaths a second), and out of breath after a sprint.
@export var breath: Vector2 = Vector2(0.0011, 0.26)
@export var breath_spent: Vector2 = Vector2(0.0036, 0.62)
## Degrees of muzzle rise per metre of it.
@export var breath_turn: float = 160.0
## Seconds of sprint to be out of breath, and to get it back.
@export var spent_after: float = 3.0
@export var rested_after: float = 3.5
