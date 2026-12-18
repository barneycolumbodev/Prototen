class_name HunterConfig
extends Resource
## Baseline HK-09. The chassis supplies stride speeds and the brace clip.

@export var cannon: WeaponData
@export var health: float
@export var armor_scale: float
@export var optic_scale: float
@export var support_seconds: float
@export var pursuit_seconds: float
@export var command_interval: float
@export var command_radius: float
@export var lock_seconds: float
@export var sprint_turn_rate: float
@export_group("Nanite repair")
## Spare charges after the first health pool. A manual start consumes all of them.
@export var repairs: int
@export var repair_seconds: float
@export var rise_seconds: float
## Damage after armour in the rolling window ending on the disabling hit.
@export var burst_window: float
@export var burst_damage: float
@export var shutdown_seconds: float
@export var ripcord_seconds: float
@export var ripcord_reach: float
@export_group("Saw")
@export var reach: float
@export var windup: float
@export var recovery: float
@export var damage: float
@export var shove: float
@export var struggle_seconds: float
@export var trigger_presses: int
@export var escape_push: float
@export_group("Dropkick")
@export var min_mass_kg: float
@export var min_strength: float
@export var min_impact: float
@export var stagger_speed: float
@export var stagger_seconds: float
@export var bounce_back: float
@export var bounce_up: float
