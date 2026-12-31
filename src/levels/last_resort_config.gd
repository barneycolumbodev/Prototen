class_name LastResortConfig
extends Resource
## When the HK-50 Ravager comes (docs/design.md §8.8l; data/enemies/hk50_arrival.tres).

@export_group("Pressure")
## Fighting men within `near_m`: what the first and the last of the range count for.
@export var crowd: Vector2
@export var near_m: float
@export var crowd_share: float
## Blades and dogs within reach of you, each.
@export var blade_m: float
@export var blade_share: float
## Of your full health, lost in the last `hurt_seconds`: this much counts whole.
@export var hurt_seconds: float
@export var hurt_whole: float
@export var hurt_share: float
## Below this much health (0..1) it starts to count.
@export_range(0.0, 1.0) var low_health: float
@export var low_health_share: float
## The gun in your hands running dry.
@export var dry_share: float

@export_group("Arrival")
## Pressure (the shares added up) from which you're being buried, and how long
## that has to go on. Let up and it drains again.
@export var enough: float
@export var hold_seconds: float
@export var drain: float
## Between one and the next (Sandbox), and none before this long into a fight.
@export var rest_seconds: float
@export var first_seconds: float
## Survival: none before this wave, and at most one in this many.
@export var first_wave: int
@export var waves_apart: int
## Left to itself this long, it burns out by itself.
@export var alone_seconds: float
