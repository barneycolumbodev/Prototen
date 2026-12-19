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
@export_group("Recovery")
@export var regen_delay: float
@export var regen_rate: float
## Only the first lethal ballistic hit outside the scanner can leave a salvageable unit.
@export_range(0.0, 1.0) var rescue_chance: float
## Damage from the killing shot after armour.
@export var catastrophic_damage: float
@export_range(0.01, 1.0) var restart_fraction: float
@export var rise_seconds: float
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
@export_group("Scanner")
@export var scanner_height: float
@export var step_dip: float
@export var impact_pitch: float
@export var focus_degrees: float
@export var focus_sensitivity: float
