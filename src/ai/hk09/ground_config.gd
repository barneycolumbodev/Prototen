class_name HK09GroundConfig
extends Resource
## Shared spring drive. The walk and sprint clips supply their reference speeds.
## A machine can have a second one for when a man is driving it
## (HunterConfig.pilot_drive).

@export_group("Stride")
@export var stride_speed: float
@export var acceleration: float
@export var braking: float
@export_range(0, 1) var strafe_scale: float
@export_range(0, 1) var reverse_scale: float
## Flat out, m/s. 0: as fast as the clip runs.
@export var sprint_speed: float = 0.0
## How far the hips sink per unit of extra stride length, so the feet still reach.
@export var stride_drop: float = 0.17

@export_group("Contact")
@export var ram_run_up: float
@export var ram_min_speed: float
@export var ram_damage: float
@export var ram_push: float
@export var ram_lift: float
@export var saw_arc_deg: float
@export var saw_energy_j: float

@export_group("Piston stomp")
@export var stomp_radius: float
## Where it lands: metres ahead of the chassis.
@export var stomp_ahead: float = 0.0
@export var stomp_height: float
@export var stomp_windup: float
@export var stomp_recovery: float
@export var stomp_cooldown: float
@export var stomp_damage: float
@export var stomp_push: float
@export var stomp_lift: float

@export_group("Launch")
@export var gravity: float
@export var tumble_deg: float
@export var stun_seconds: float
@export var wall_damage: float
