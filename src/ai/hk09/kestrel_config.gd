class_name KestrelConfig
extends Resource
## Flight and attack timing. The HK-09 chassis still supplies armor, HP and kick resistance.

@export var launcher: WeaponData
@export_group("Flight")
@export var altitude: float
@export var standoff: float
@export var climb_speed: float
@export var approach_speed: float
@export var strafe_speed: float
@export var acceleration: float
@export var bank_degrees: float
@export var pass_seconds: float
@export var hover_seconds: float
@export var engine_interrupt_damage: float
@export_group("Salvo")
@export var salvo_interval: float
@export var lead_seconds: float
@export var min_flight_seconds: float
@export var loft: float
