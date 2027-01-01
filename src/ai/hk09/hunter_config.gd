class_name HunterConfig
extends Resource
## What every Hunter-Killer has. The chassis supplies stride speeds and the brace clip.

@export var cannon: WeaponData
@export var health: float
@export var armor_scale: float
@export var optic_scale: float
## Everything a machine under its own control does to others. A hijacked one
## keeps its full rating (owner, 2026-12-22).
@export_range(0.1, 1.5) var npc_damage: float = 1.0
@export var support_seconds: float
@export var pursuit_seconds: float
@export var command_interval: float
@export var command_radius: float
@export var lock_seconds: float
@export var sprint_turn_rate: float
@export var turn_rate: float = 2.8
## How far off the hull's nose its own computer will open fire (a dot product).
@export var fire_arc: float = 0.88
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
## How far off the middle of the chassis the cord comes out, and how close the
## man may stand to pull it.
@export var ripcord_socket: float = 0.22
@export var ripcord_standoff: float = 0.0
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
## What the pilot's optics call the machine and its three attacks.
@export var designation: String = "HK-09"
@export var gun_label: String = "RAIL"
@export var heavy_label: String = "STOMP"
@export var melee_label: String = "SAW"
@export var scanner_height: float
@export var step_dip: float
@export var impact_pitch: float
@export_group("Pilot")
## A man at the controls asks more of the legs than its own computer does
## (owner, 2027-01-01): the drive he gets, and how fast the hull comes round to
## where he looks, rad/s. Unset: the machine's own.
@export var pilot_drive: HK09GroundConfig
@export var pilot_turn_rate: float = 0.0
## How far off the hull's nose the pilot can fire (a dot product). The arm covers it.
@export var pilot_arc: float
## What a pilot waits between shots, as a share of the machine's own time
## (owner, 2026-12-25: minus 85% on the rail). Its own trigger is unchanged.
@export_range(0.05, 1.0) var pilot_cycle: float = 1.0
## How hard one of his shots knocks the view, and the pad.
@export var pilot_shot_shock: float = 1.0
@export var pilot_shot_rumble: float = 1.0
## A trigger pulled while the hull is still turning fires when it comes round.
@export var trigger_buffer: float
## Seconds before the rails are ready that the breech starts to close. The
## clunk in hk09_load_1.wav is that far into the file.
@export var reload_cue: float
