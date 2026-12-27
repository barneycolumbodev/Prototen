class_name ThrowMove
extends Resource
## One way of throwing the man in the Clinch (docs/design.md §5.7c), chosen by
## where you're looking and how you're turning (PlayerClinch.throw_kind).
## A throw is three beats: the wind-up while RB is down, the swing (he's still
## in your hand and leaves it at exactly the speed he flies at), and your own
## body following through. Everything is on springs, so a throw that changes
## its mind halfway stays smooth. Files: data/player/throws/*.tres.
##
## Offsets are (left, up, ahead or back) in metres, tilts are (top forward,
## turned to his left, laid over on his left) in degrees.

## What the HUD calls it.
@export var label: String = "THROW"

@export_group("Wind-up")
## Where he's pulled to from the shield hold (left, up, back toward you), and how he's tipped.
@export var coil_at: Vector3 = Vector3(0.35, 0.12, 0.15)
@export var coil_tilt_deg: Vector3 = Vector3(-6.0, 11.0, 0.0)
## Your shoulders and weight (pitch, yaw left, roll; camera space m: right, up, back).
@export var coil_rot_deg: Vector3 = Vector3(-1.5, 11.0, 4.0)
@export var coil_shift: Vector3 = Vector3(0.03, -0.035, 0.08)
@export var coil_kick_deg: Vector3 = Vector3(-1.0, 1.4, 1.8)

@export_group("Swing")
@export var swing_time: float = 0.1
## Where he leaves your hand (left, up, ahead of your feet) and how he's tipped then.
@export var let_go_at: Vector3 = Vector3(0.1, 0.16, 0.82)
@export var let_go_tilt_deg: Vector3 = Vector3(34.0, 0.0, 0.0)

@export_group("Flight")
## × the Clinch's throw speed, and the least he's lobbed up with (m/s).
@export var speed: float = 1.0
@export var least_up: float = 1.0
## Turning as he goes (degrees/s: head over heels, flat to the left, rolling).
@export var spin_deg: Vector3 = Vector3(420.0, 0.0, 0.0)
## With a wall in the way the turn is timed so that his head gets there first.
@export var head_first: bool = false

@export_group("Your body")
## Unwinding past the middle and lunging after him, and how fast (Hz).
@export var heave_rot_deg: Vector3 = Vector3(-5.0, -7.0, -5.5)
@export var heave_shift: Vector3 = Vector3(-0.03, -0.08, -0.2)
@export var heave_hz: float = 4.6
@export var settle_hz: float = 1.9
## Seconds after he's gone that you stay stretched out.
@export var reach_time: float = 0.1
## The left hand at full stretch (camera space, m), and how long it holds on
## to him after the swing (a wall smash keeps the hand on his neck).
@export var hand_end: Vector3 = Vector3(-0.1, -0.13, -0.76)
@export var hand_hold: float = 0.0
## The sidearm swung out of the way.
@export var gun_offset: Vector3 = Vector3(0.07, -0.13, 0.1)
@export var gun_rot_deg: Vector3 = Vector3(-6.0, 16.0, 26.0)
## A step into it (× ClinchConfig.heave_step), and the recoil off it (m/s back).
@export var step: float = 1.0
@export var recoil: float = 0.0
@export var kick_deg: Vector3 = Vector3(3.5, 0.0, -4.0)
## Real seconds, time scale.
@export var hitstop: Vector2 = Vector2(0.04, 0.2)
@export var rumble: Vector3 = Vector3(0.8, 1.0, 0.2)
