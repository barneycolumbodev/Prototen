class_name FanShieldData
extends ActivePartData
## Left forearm guard, dash and returning fan. The integrity bar is
## independent of the throw's windup. See data/body/parts/bw6_fan_shield.tres.

@export var viewmodel: ViewmodelConfig

@export_group("Protection")
## Half-angle (deg) of the cone in front of the view it covers.
@export_range(10.0, 180.0) var arc_deg: float = 75.0
## Integrity lost per kJ stopped.
@export var loss_per_kj: float = 1.0
## Integrity a blade blow from the front costs (the Hatchet Man's chop: a heavy round's worth).
@export var melee_loss: float = 3.0
## Part of a stopped round's damage that still gets through (blunt trauma).
@export_range(0.0, 1.0) var leak: float = 0.0
## Structure at which `charge_max` applies; integrity scales with structure ÷ this.
@export var structure_ref: float = 1.45
## Seconds before it can come up again after breaking.
@export var break_cooldown: float = 5.0

@export_group("Handling")
## Move speed while it's up.
@export_range(0.3, 1.0) var move_scale: float = 0.85
## R3 strike shove multiplier while it's up (a shield bash).
@export var bash_bonus: float = 1.6

@export_group("Bash")
@export var bash_speed: float = 18.0
@export var bash_time: float = 0.18
@export var bash_recovery: float = 0.65
@export var bash_damage: float = 85.0
@export var bash_push: float = 11.0

@export_group("Throw")
@export var windup_time: float = 0.62
## Tap and full windup values.
@export var throw_speed: Vector2 = Vector2(23.0, 38.0)
@export var throw_range: Vector2 = Vector2(15.0, 39.0)
## Early releases interpolate over these ranges until the ring turns white.
@export var throw_damage: Vector2 = Vector2(46.0, 92.0)
@export var throw_push: Vector2 = Vector2(4.0, 9.0)
@export var throw_bounces: Vector2i = Vector2i(1, 4)
@export var bank_bonus: float = 1.25
@export var return_speed: float = 51.0
## Horizontal contact radius including the rim. A glancing hit at
## this distance sends the shield sideways by the full deflection.
@export var contact_radius: float = 0.56
@export var deflection_deg: float = 88.0
@export var assist_range: float = 11.0
@export var enemy_assist_deg: float = 34.0
@export var wall_assist_deg: float = 10.0

@export_group("Full throw")
@export var full_throw_damage: float = 110.0
@export var full_throw_push: float = 13.0
@export var full_throw_stun: float = 1.0
@export var full_throw_flinch: float = 0.7
@export var full_throw_hitstop: float = 0.04
@export var full_throw_shake: float = 0.25

@export_group("Look")
@export var glow_color: Color = Color(1.0, 0.62, 0.25)
@export var glow_idle: float = 1.6
@export var glow_hit: float = 9.0
