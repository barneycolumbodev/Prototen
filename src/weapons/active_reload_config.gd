class_name ActiveReloadConfig
extends Resource
## Window widths are in player seconds, capped as a share of short reloads.
## Both the meter and the input check read the same boundaries.

@export var perfect_seconds: float = 0.16
@export var fast_seconds: float = 0.44
@export var perfect_max_fraction: float = 0.18
@export var fast_max_fraction: float = 0.40
@export var perfect_rate: float = 3.5
@export var fast_rate: float = 2.0
@export var stall_fraction: float = 0.55
@export var stall_limits: Vector2 = Vector2(0.7, 1.6)
@export var rim_seconds: float = 0.14
@export var banner_seconds: float = 0.68
