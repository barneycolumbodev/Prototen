class_name HK09FlightConfig
extends Resource
## Both flight controllers drive the same turbines, launchers and dive.

@export_group("Thrust")
@export var speed: float
@export var acceleration: float
@export var braking: float
@export var climb_speed: float
@export var climb_acceleration: float
## Initial lift even on a short tap. Ceiling is measured from the ground.
@export var takeoff_seconds: float
@export var ceiling: float
@export var cruise_height: float
@export var route_speed: float
@export var strafe_speed: float
@export var standoff: float
@export var air_seconds: float

@export_group("Dive")
@export var dive_after_shot: float
@export var dive_inside: float
@export var dive_speed: float
@export var dive_seconds: Vector2
@export var minimum_drop: float
@export var impact_radius: float
@export var impact_damage: float
@export var impact_player_scale: float

@export_group("Rocket pods")
@export var launcher: WeaponData
## One rocket per offset, in metres across and along the line of fire.
@export var pattern: PackedVector2Array
@export var reload_seconds: float
## A pilot's pods come back in this share of it (owner, 2026-12-25: minus 25%).
@export_range(0.05, 1.0) var pilot_reload: float = 1.0
@export var warning_seconds: float
