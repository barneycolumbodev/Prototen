class_name RavagerConfig
extends HunterConfig
## The HK-50's numbers: data/enemies/hk50.tres (docs/design.md §8.8l).

@export_group("Ablator")
## What gets through the tiles, by what hit them.
@export_range(0.0, 1.0) var share_bullet: float
@export_range(0.0, 1.0) var share_rail: float
@export_range(0.0, 1.0) var share_heat: float
@export_range(0.0, 1.0) var share_blast: float
@export_range(0.0, 1.0) var share_blunt: float
## The eight lenses; the bare tendons behind knee and elbow; the gills on its
## back while it rages.
@export_range(0.0, 1.0) var share_eyes: float
@export_range(0.0, 1.0) var share_tendon: float
@export_range(0.0, 1.0) var share_gills: float
## This much through one tendon and the limb gives way, for this long. It
## forgets at `tendon_heal` a second.
@export var tendon_break: float
@export var tendon_heal: float
@export var limp_seconds: float

@export_group("Drive")
@export var mass_kg: float
@export var walk_speed: float
@export var run_speed: float
@export var walk_accel: float
@export var run_accel: float
@export var brake: float
@export var air_accel: float
@export var gravity: float
@export var jump_speed: float
@export var dash_speed: float
@export var dash_seconds: float
@export var dash_pause: float
@export var climb_speed: float
@export var climb_seconds: float
@export var coyote: float
## A button pressed this long before it can be used still counts.
@export var buffer: float
## How soon after a blow lands anything else can cut in.
@export_range(0.0, 1.0) var cancel_share: float

@export_group("Great leap")
## A held this long is a leap and not a jump, and this long is all of it.
@export var leap_after: float
@export var leap_full: float
@export var leap_range: Vector2
@export var leap_apex: float
@export var leap_blow: RavagerBlow

@export_group("Superman punch")
@export var super_speed: float
@export var super_seconds: float
@export var super_width: float
@export var super_pitch_deg: Vector2
## How far off the crosshair, sideways, a man can be and still be who it's for.
@export var super_assist_deg: float
@export var super_blow: RavagerBlow

@export_group("Hands free")
@export var jab: RavagerBlow
@export var both: RavagerBlow
@export var haymaker: RavagerBlow
@export var haymaker_full: float
@export var slam: RavagerBlow
@export var slam_radius: Vector2
@export var slam_full: float
@export var dive_speed: float
## The hop into a chokeslam from the ground: speed up, for how long, and across.
@export var hoist_up: float
@export var hoist_seconds: float
@export var hoist_run: float
@export var dive_blow: RavagerBlow
@export var sweep: RavagerBlow
@export var lash: RavagerBlow
@export var trample: RavagerBlow
@export var trample_speed: float
## Turns towards a man this near the line of a blow, up to this far away.
@export var assist_deg: float
@export var assist_range: float

@export_group("Rampage")
@export var roar_radius: float
@export var rage_seconds: float
@export var rage_pause: float
@export var rage_speed: float
@export var rage_rate: float
@export var lens_seconds: float
@export var lens_range: float
@export var lens_pause: float

@export_group("Grip")
@export var grab_reach: float
@export var grab_arc_deg: float
@export var hold_walk: float
@export var hold_run: float
@export var hold_gut: RavagerBlow
@export var hold_jaw: RavagerBlow
@export var hold_blast: RavagerBlow
@export var club: RavagerBlow
@export var club_wear: float
@export var ram: RavagerBlow
@export var choke_blow: RavagerBlow
@export var watch_radius: float
## RB held this long over-winds a throw.
@export var over_after: float
@export var over_full: float
@export var throws: Dictionary[StringName, RavagerThrow] = {}
@export var crush_reach: float
@export var edge_drop: float
@export var fastball_range: float

@export_group("Into the wall")
## Speed into it that leaves a man-shaped hole with him in it.
@export var crater_speed: float
@export var pinned: Vector2
@export var crater_damage: float

@export_group("Executions")
@export_range(0.0, 1.0) var feeds_hull: float
@export var feeds_link: float

@export_group("On its own")
## How near it hangs about between flurries, and for how long.
@export var npc_range: Vector2
@export var npc_pause: Vector2
@export var roar_seconds: float
@export var throw_warning: float
@export var throw_range: Vector2
## What you take of its blows, on top of `npc_damage`.
@export_range(0.0, 1.0) var share_player: float
## How long it stares before it comes at a run, and how near it lets you get
## to while it's getting its breath.
@export var stare_seconds: float
@export var circle_range: Vector2
@export var missile_damage: float
@export var missile_push: float
@export var grab_player_pause: float
@export var hold_player_seconds: float
@export var hold_player_presses: int
@export var hold_player_damage: float
@export var hold_player_throw: float
@export var tread_shake: float
@export var tread_range: float
@export var burn_seconds: float
@export var loose_seconds: float

@export_group("Its pilot's view")
@export var eye_forward: float
@export var eye_up: float
@export var eye_follow: float
@export var eye_bob: float
## How far down it looks at a man it has driven into the ground (radians).
@export var eye_bow: float
@export var eject_speed: float
@export var eject_up: float
