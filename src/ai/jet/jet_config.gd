class_name JetConfig
extends Resource
## The jet troopers (docs/design.md §8.8f): triad men with a scrap-built
## turbojet pack on their back and a welded strut frame on their legs, the
## first augmented enemies. The Kite hovers high with a suppressed M14; the
## Hornet (rare) comes in low with two switched Glocks. JetBrain flies them,
## JetHardware fits the pack. data/enemies/jet/*.tres.

@export_group("Arrival")
## He arrives from above: this far (m) over his spawn point, or under the
## ceiling there, falling with the engines cut, and lands hard (the jet_land
## clip, about 1.4 s), then lifts off.
@export_range(0.0, 40.0) var drop_height: float = 16.0
## Gravity (m/s²) and top speed (m/s) of the fall; the engines fire
## `drop_brake_at` m above the ground to slow it, just short of a stop.
@export_range(5.0, 60.0) var drop_gravity: float = 26.0
@export_range(5.0, 50.0) var drop_max_speed: float = 24.0
@export_range(0.0, 10.0) var drop_brake_at: float = 3.0
@export_range(0.0, 20.0) var drop_land_speed: float = 9.0
## The landing's shockwave: radius (m), damage to the operative at its middle
## and edge (bare suit), shove and lift (m/s); men inside it stumble.
@export_range(0.0, 10.0) var land_radius: float = 4.5
@export_range(0.0, 100.0) var land_near_damage: float = 22.0
@export_range(0.0, 100.0) var land_far_damage: float = 5.0
@export_range(0.0, 15.0) var land_push: float = 6.0
@export_range(0.0, 10.0) var land_lift: float = 3.0
## Seconds in the landing crouch before he lifts off (the clip is 1.4 s:
## the look up comes at 0.95).
@export_range(0.3, 3.0) var land_hold: float = 1.25

@export_group("Flight")
## Height (m) over the operative's feet, a random amount up to `hover_jitter`
## added per man; at least `min_clearance` m over whatever is under him (a
## roof), and kept `ceiling_clearance` m under any ceiling.
@export_range(1.0, 20.0) var hover_height: float = 8.0
@export_range(0.0, 6.0) var hover_jitter: float = 2.0
@export_range(0.5, 10.0) var min_clearance: float = 2.5
@export_range(0.5, 4.0) var ceiling_clearance: float = 0.8
## Never lower than this (m) over the operative's feet while hovering.
@export_range(0.0, 15.0) var above_target_min: float = 4.0
## Flat distance (m) he holds from the operative, give or take `range_slack`.
@export_range(1.0, 40.0) var preferred_range: float = 15.0
@export_range(0.0, 15.0) var range_slack: float = 4.0
## Top flying speed (m/s), acceleration (m/s²) and climb rate (m/s).
@export_range(1.0, 25.0) var max_speed: float = 7.0
@export_range(1.0, 40.0) var accel: float = 8.0
@export_range(0.5, 15.0) var climb_speed: float = 4.0
## How fast (deg/s) he circles the operative while strafing, and how often
## (s, min-max) he changes direction.
@export_range(0.0, 120.0) var orbit_deg_per_s: float = 16.0
@export var orbit_flip_time: Vector2 = Vector2(2.0, 4.5)
## Lean into his motion (deg at top speed), and the bob of the engines (m, Hz).
@export_range(0.0, 45.0) var bank_deg: float = 14.0
@export_range(0.0, 1.0) var bob_m: float = 0.22
@export_range(0.0, 3.0) var bob_hz: float = 0.55
## Seconds in the air before he comes down to cool the engines (min-max),
## and how long he then fights on foot before lifting off again.
@export var air_time: Vector2 = Vector2(14.0, 22.0)
@export var ground_time: Vector2 = Vector2(4.0, 7.0)
## Out of sight this long (s) in the air, he drops lower and closes in.
@export_range(0.5, 10.0) var lost_sight_close: float = 2.5

@export_group("Dive")
## Comes straight in (the Hornet): every `dive_every` s (min-max) the range
## he holds drops to `dive_range` for `dive_time` s at `dive_speed` m/s.
@export var dive: bool = false
@export var dive_every: Vector2 = Vector2(3.0, 5.0)
@export_range(0.0, 10.0) var dive_range: float = 1.8
@export_range(0.2, 4.0) var dive_time: float = 1.2
@export_range(1.0, 25.0) var dive_speed: float = 12.0

@export_group("Guns")
## Two pistols (the Hornet): the second in the left hand, fired in turn
## with the right, no fire tokens (he doesn't wait his turn), no reload clip.
@export var akimbo: bool = false
@export var left_gun_scene: PackedScene
## Aim error × this while he's flying (a moving, swaying platform).
@export_range(0.5, 4.0) var air_aim_scale: float = 1.3

@export_group("Pack")
## The pack is the weak point, and where it's hit decides how he goes down
## (owner, 2026-12-04). Each part has its own damage it takes before it fails:
## - the fuel bottle (middle of his back): it ruptures and catches; he spins
##   out burning on one engine for `spin_time` s, then the fuel goes up;
## - an engine (left or right): it dies and the other runs away with him, a
##   loop over his own head and then a powered dive straight into the ground;
## - the control box (small, low on the frame, taped on): the engines cut and
##   he sinks like a rock (the fall does the rest from any height).
@export_range(5.0, 500.0) var tank_health: float = 30.0
@export_range(5.0, 500.0) var engine_health: float = 45.0
@export_range(1.0, 500.0) var control_health: float = 14.0
## Down off a dead control box: landing at `rock_crunch_speed` m/s or more
## breaks him (from about 1.6 m up); slower costs `rock_land_per_mps` health
## a m/s.
@export_range(2.0, 30.0) var rock_crunch_speed: float = 8.0
@export_range(0.0, 50.0) var rock_land_per_mps: float = 12.0
@export_range(0.2, 4.0) var spin_time: float = 1.5
@export_range(90.0, 1440.0) var spin_deg_per_s: float = 560.0
## The fuel blast: radius (m) and damage (bare-suit points at its middle).
@export_range(0.5, 10.0) var blast_radius: float = 4.2
@export_range(0.0, 300.0) var blast_damage: float = 90.0
## Share of the blast the operative takes (Explosion.detonate self_scale).
@export_range(0.0, 1.0) var blast_player_scale: float = 0.5
@export var blast_weapon: WeaponData
## The runaway engine: speed (m/s) and radius (m) of the loop, how fast it
## drives him into the ground at the end (m/s), and the blast there (× the
## fuel blast's radius and damage).
@export_range(2.0, 30.0) var loop_speed: float = 12.0
@export_range(1.0, 10.0) var loop_radius: float = 3.0
@export_range(5.0, 50.0) var crash_speed: float = 24.0
@export_range(0.0, 1.0) var crash_blast_scale: float = 0.6
## Knocked out of the air (dropkick, slide, blast): the engines relight after
## this many seconds if he's still off the ground.
@export_range(0.2, 3.0) var relight_after: float = 0.75

@export_group("Dropkick")
## Now and then (every `kick_every` s, min-max) he comes in boots first from
## between `kick_range` m (min, max) away when he has a clear line: a wind-up
## (the pack roars, the legs come up), then a flight at the operative at
## `kick_speed`, turning at most `kick_track_deg` deg/s (a sidestep or a
## slide beats it). A hit: `kick_damage` (bare suit; armour scales it like any
## melee blow, and so does strength against `kick_strength_ref`), and the
## operative is knocked flying into the dive-fire stance (the dropkick's air
## stance, docs/design.md §5.7b): a slow beat, a chance for the shot back.
@export var kick: bool = true
@export var kick_every: Vector2 = Vector2(8.0, 14.0)
@export var kick_range: Vector2 = Vector2(4.0, 18.0)
@export_range(0.1, 2.0) var kick_windup: float = 0.5
@export_range(4.0, 40.0) var kick_speed: float = 16.0
@export_range(0.0, 360.0) var kick_track_deg: float = 60.0
@export_range(0.3, 4.0) var kick_time: float = 1.6
## Contact: his boots within this many metres of the operative's chest.
@export_range(0.5, 3.0) var kick_reach: float = 1.3
@export_range(0.0, 200.0) var kick_damage: float = 34.0
@export_range(0.3, 3.0) var kick_strength_ref: float = 1.15
## The operative's flight: back along the kick (m/s) and up (m/s), and the
## air stance's beat: hit-stop (s, time scale), slow motion (s, time scale).
@export_range(0.0, 30.0) var kick_push: float = 9.0
@export_range(0.0, 15.0) var kick_up: float = 6.5
@export var kick_beat: Vector4 = Vector4(0.07, 0.08, 0.8, 0.5)
## In the air stance: gravity × (zero: the dropkick's), apex hang speed (m/s) and scale.
@export var kick_air: Vector3 = Vector3(0.5, 2.4, 0.45)

@export_group("Look and sound")
## The flight helmet's paint (owner, 2026-12-04): the Hornet gold with maroon
## underneath, the Kite a brilliant blue. Metallic and roughness of the paint,
## and the colour the polarised visor throws at a glance.
@export var helmet_color: Color = Color(0.08, 0.34, 0.95)
@export var helmet_accent: Color = Color(0.03, 0.07, 0.22)
@export_range(0.0, 1.0) var helmet_metallic: float = 0.55
@export_range(0.0, 1.0) var helmet_roughness: float = 0.28
@export var visor_tint: Color = Color(0.35, 0.6, 1.0)
## Nozzle glow at full thrust (the vertex-coloured hot metal), flame length (m).
@export_range(0.0, 8.0) var nozzle_heat: float = 3.0
@export_range(0.1, 2.0) var flame_length: float = 0.75
@export_range(-30.0, 12.0) var thrust_db: float = -3.0
