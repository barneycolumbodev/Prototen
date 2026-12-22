class_name EnemyConfig
extends Resource
## One enemy role (data/enemies/*.tres): body, armour, weapon, behaviour.
## Triad roles (docs/design.md §5.6, §8.8): Gunman (Type 56), Bruiser (Ithaca
## pump gun), Enforcer (.44 Magnum + plate carrier, cover to cover), Red Pole
## (lieutenant, Uzi), Grenadier (M32), Hatchet Man, Flamer, Blue Lantern.

@export var display_name: String = "Gunman"
## Shown with callouts ("GUNMAN: Augment!").
@export var callsign: String = "GUNMAN"
## Whose voice he may have (VoiceLines.CAST; raw_assets/audio/voice_script.py).
## Empty: one of the everyday gunmen's (VoiceLines.VOICES).
@export var voice_pool: Array[StringName] = []

@export_group("Look")
## What men in this role wear (data/enemies/outfits/*.tres): one outfit is
## picked per man, then garments, colours, prints, tattoos (TriadLook).
@export var outfits: Array[Outfit] = []
@export var plate_carrier: bool = false
## Whole-body scale (model, hitboxes, capsule). Owner, 2026-11-05: enemies read
## too small on the phone screen; 1.08 made a 1.75 m man about 1.89 m.
## 2026-11-11 ("they are quite small"): 1.12, about 1.96 m.
@export_range(0.8, 1.6) var body_scale: float = 1.12
## Rim light that outlines the body against a dark background, stronger with
## distance (owner: "they need to stand out against the environment, think
## Halo CE"). 0 = off. Fades out when he dies.
@export var rim_color: Color = Color(0.62, 0.72, 0.85)
@export_range(0.0, 2.0) var rim_strength: float = 1.0
## Soft light from the viewer on his front (2026-11-11: "really hard to see"),
## a little more with distance, so a man in a dark street still reads. 0 = off.
@export_range(0.0, 1.0) var fill_light: float = 0.45
## Third-person gun model (assets/weapons/enemy/*.gltf) and its ballistics.
@export var gun_scene: PackedScene
@export var weapon: WeaponData
## Muzzle in the gun model's space (Blender +X forward, +Z up → Godot +X, +Y).
@export var muzzle: Vector3 = Vector3(0.635, 0.047, 0.0)

@export_group("Body")
@export_range(10.0, 1000.0) var health: float = 100.0
## Damage multiplier per zone (docs/design.md §5.1).
@export var zone_multipliers: Dictionary[StringName, float] = {
	&"head": 4.0, &"neck": 3.0, &"chest": 1.25, &"stomach": 1.0, &"pelvis": 1.0,
	&"l_upper_arm": 0.6, &"l_forearm": 0.5, &"l_hand": 0.35, &"r_upper_arm": 0.6, &"r_forearm": 0.5, &"r_hand": 0.35,
	&"l_thigh": 0.75, &"l_shin": 0.6, &"l_foot": 0.4, &"r_thigh": 0.75, &"r_shin": 0.6, &"r_foot": 0.4,
}
## Armour is physical: an Enforcer's carrier holds AR500 plates and
## Ballistics decides what gets through. A stopped round still does this
## fraction of its damage (blunt trauma).
@export_range(0.0, 1.0) var armor_blunt: float = 0.15
## Damage to a limb before it is crippled (leg: limp/crawl, arm: weapon dropped).
@export_range(5.0, 200.0) var limb_cripple: float = 18.0

@export_group("Movement")
@export_range(0.5, 4.0) var walk_speed: float = 1.4
@export_range(1.0, 8.0) var run_speed: float = 4.4
@export_range(1.0, 30.0) var turn_speed_deg: float = 220.0

@export_group("Combat")
## Rounds per burst, seconds between rounds, pause between bursts.
@export_range(1, 30) var burst_min: int = 3
@export_range(1, 30) var burst_max: int = 6
@export_range(0.03, 2.0) var fire_interval: float = 0.1
@export_range(0.0, 5.0) var burst_pause: float = 0.9
@export_range(1, 200) var magazine: int = 30
@export_range(0.5, 6.0) var reload_time: float = 2.4
## Aim error (degrees, full cone) at 10 m when calm and settled; grows with
## suppression and target speed, shrinks the longer they hold aim.
@export_range(0.0, 20.0) var aim_error_deg: float = 3.2
@export_range(0.0, 5.0) var aim_settle_time: float = 1.2
## Seconds from seeing the player to the first shot.
@export_range(0.0, 3.0) var reaction_time: float = 0.55
@export_range(2.0, 80.0) var preferred_range: float = 14.0
@export_range(2.0, 120.0) var max_range: float = 45.0
## Pushes toward the player instead of holding cover.
@export var aggressive: bool = false
## Officer: holds morale up while alive, the squad wavers when he dies.
@export var officer: bool = false

## Pushes in cover to cover (the Enforcer, docs/design.md §8.8e): never sits
## in one spot longer than `rush_hold` s while he can see a nearer cover
## within `rush_step` m, and when there's none he walks his fire straight in.
@export var cover_rush: bool = false
@export_range(0.2, 5.0) var rush_hold: float = 0.9
@export_range(2.0, 20.0) var rush_step: float = 7.0
## Inside this range (m) he stops hopping and stands his ground, firing.
@export_range(0.0, 20.0) var rush_stand: float = 6.0

@export_group("Grenadier")
## Lobs the weapon's 40 mm rounds (weapon.grenade) in an arc instead of firing
## straight (docs/design.md §8.8d): at your feet, or over your cover at where
## he last saw you. GrenadierLob solves the arc.
@export var grenadier: bool = false
## Won't fire closer than this (m): the fuze wouldn't arm and it's his own
## blast. Inside it he backs off to get the range.
@export_range(0.0, 30.0) var lob_min_range: float = 11.0
@export_range(5.0, 80.0) var lob_max_range: float = 38.0
## Flight time (s): he tries the highest arc first, then flatter ones under a
## ceiling or a canopy.
@export var lob_flight_time: Vector2 = Vector2(0.9, 1.7)
## Landing scatter (m, radius) at 20 m when calm; grows with suppression and range.
@export_range(0.0, 6.0) var lob_scatter: float = 1.3
## How far ahead of a moving operative he leads the landing point (share of the flight time).
@export_range(0.0, 1.0) var lob_lead: float = 0.5
## Seconds after losing sight of him that he still drops rounds where he was.
@export_range(0.0, 15.0) var lob_last_known_for: float = 6.0
## The red ring where a round will land (readable danger, Halo-style).
@export var lob_marker: bool = true

@export_group("Perception")
@export_range(5.0, 120.0) var sight_range: float = 45.0
@export_range(20.0, 180.0) var sight_fov_deg: float = 130.0
## Hearing range for unsuppressed shots; suppressed ones count at a fraction.
@export_range(5.0, 120.0) var hearing_range: float = 40.0
@export_range(0.0, 1.0) var suppressed_hearing: float = 0.25
## Hears the operative moving within this many metres at a full sprint with
## noise ×1 (scales with speed and the body's noise stat; crouched is quieter).
@export_range(0.0, 60.0) var footstep_hearing: float = 13.0

@export_group("Morale")
@export_range(0.0, 1.0) var courage: float = 0.6
@export_range(0.0, 1.0) var suppression_resist: float = 0.4

@export_group("Clinch")
## How hard he is to take by the collar (docs/design.md §5.7c): the
## operative's Grip (usable strength) must reach his Brace, times the
## modifiers in ClinchConfig (wounded, staggered, from behind, burning or
## panicking; zero in the air or in a chop's wind-up). Above it, RB is a
## Collar Check. 99: nobody (a boss until he's down on one knee).
@export_range(0.0, 99.0) var clinch_brace: float = 1.05
## His mass with what he carries (kg): held, it adds to the operative's load.
@export_range(20.0, 400.0) var clinch_mass_kg: float = 78.0

@export_group("Melee")
## A blade instead of a gun (the Hatchet Man, docs/design.md §8.8): no
## shooting, no cover-to-cover firefight. He flanks, sprints from cover to
## cover, vaults what's low enough, and closes in for a telegraphed chop
## (MeleeBrain). `gun_scene` is then unused: one of `melee_scenes` is
## picked per man.
@export var melee: bool = false
@export var melee_scenes: Array[PackedScene] = []
## Damage of a chop that lands, before armour: scaled by the operative's
## damage per kJ over the bare suit's 7 (armour parts lower it).
@export_range(0.0, 500.0) var melee_damage: float = 42.0
## Seconds from the start of the chop to the blow (the tell: the blade goes
## up high over his shoulder), and from the blow until he can move again.
@export_range(0.15, 1.5) var melee_windup: float = 0.46
@export_range(0.1, 2.0) var melee_recovery: float = 0.55
## The blow lands if the operative is within this reach (m, flat, from his
## feet) and this arc (degrees, full) in front of him when it falls.
@export_range(0.8, 4.0) var melee_reach: float = 2.0
@export_range(20.0, 240.0) var melee_arc_deg: float = 110.0
## He starts the chop this close (m), and lunges (m/s) through the windup,
## turning toward the operative at most this fast (deg/s): a sidestep, a
## slide or a jump at the right moment leaves him swinging at air.
@export_range(1.0, 6.0) var melee_commit_range: float = 3.0
@export_range(0.0, 10.0) var melee_lunge_speed: float = 4.2
@export_range(30.0, 720.0) var melee_track_deg: float = 200.0
## This much damage taken during the windup (added up) breaks off the chop:
## two quick Five-seveN rounds (about 13 each to the body), one rifle round.
@export_range(1.0, 200.0) var melee_interrupt: float = 20.0
## Shove (m/s) and view kick (degrees) the operative takes from a chop.
@export_range(0.0, 10.0) var melee_push: float = 3.0
@export_range(0.0, 20.0) var melee_kick_deg: float = 7.0
## Inside this range (m) he stops hopping between covers and charges.
@export_range(2.0, 30.0) var charge_range: float = 9.0
## Approach angle (degrees) off the operative's facing: he runs wide to come
## in from the side, and switches sides when he's looked at.
@export_range(0.0, 150.0) var flank_angle_deg: float = 75.0
## Seconds crouched at each cover on the way in (min, max).
@export var cover_pause: Vector2 = Vector2(0.35, 1.1)
## Highest obstacle (m) he vaults, and how long a vault takes (s).
@export_range(0.4, 1.6) var vault_height: float = 1.25
@export_range(0.25, 1.5) var vault_time: float = 0.55

@export_group("Flamer")
## Agile triad arsonist (docs/design.md §8.8c): carries a pressurized aerosol
## can (`gun_scene`) in the right hand and a flip-top lighter (`lighter_scene`)
## in the left. Shooting the can ruptures it into a fireball that engulfs him
## and ignites nearby enemies.
@export var flamer: bool = false
@export var lighter_scene: PackedScene
## Reach (m) and full cone angle (deg) of the aerosol flame stream.
@export_range(2.0, 16.0) var flamer_range: float = 7.5
## Distance (m) at which he starts the ignite tell and flame spray.
@export_range(2.0, 18.0) var flamer_engage_range: float = 8.0
@export_range(10.0, 80.0) var flamer_cone_deg: float = 34.0
## Bare-suit direct DPS in the flame stream, plus lingering afterburn (s, DPS).
@export_range(5.0, 150.0) var flamer_dps: float = 34.0
@export_range(0.0, 8.0) var flamer_burn_time: float = 2.4
@export_range(0.0, 40.0) var flamer_burn_dps: float = 9.0
## Pre-spray tell (flint spark + hiss), spray burst length (s), reposition gap (s).
@export_range(0.1, 1.5) var flamer_ignite_time: float = 0.34
@export var flamer_spray_time: Vector2 = Vector2(1.4, 2.3)
@export var flamer_cooldown: Vector2 = Vector2(0.85, 1.45)
## Agile sideways strafe speed (m/s) and max turn speed (deg/s) while spraying.
@export_range(0.5, 6.0) var flamer_strafe_speed: float = 3.1
@export_range(30.0, 360.0) var flamer_track_deg: float = 155.0
## Cumulative damage during ignite/spray that staggers him off the burst.
@export_range(5.0, 150.0) var flamer_interrupt: float = 28.0
## Precision can-shot fireball: radius (m), self damage (engulfs him in place),
## splash heat damage, and burn/agony applied to nearby enemies.
@export_range(1.5, 10.0) var flamer_fireball_radius: float = 4.2
@export_range(20.0, 400.0) var flamer_can_self_damage: float = 140.0
@export_range(5.0, 150.0) var flamer_splash_damage: float = 42.0
@export_range(1.0, 12.0) var flamer_splash_burn_time: float = 5.0
@export_range(2.0, 40.0) var flamer_splash_burn_dps: float = 14.0
@export_range(0.0, 8.0) var flamer_splash_agony: float = 3.8
@export_range(0.0, 1.0) var flamer_player_splash_scale: float = 0.35

enum MgRole { NONE, GUNNER, LOADER }

@export_group("MG Team")
## Two-person heavy weapons crew (docs/design.md §8.8f): the Gunner carries
## the bare MG42 out and the Loader carries the Patronenkasten ammo crate.
## Neither fires while moving; once set down on the tripod they become a
## stationary target pouring sustained 7.62×51mm bursts into open areas.
@export var mg_role: MgRole = MgRole.NONE
@export var mg_tripod_scene: PackedScene
@export var mg_ammo_scene: PackedScene
## Seconds to plant the tripod, set down the MG42 and feed the belt (with Loader / solo).
@export_range(0.3, 6.0) var mg_setup_time: float = 1.65
@export_range(0.5, 8.0) var mg_solo_setup_time: float = 3.4
## Seconds to pack up the gun and tripod when flanked out of arc or target lost.
@export_range(0.3, 4.0) var mg_pack_time: float = 1.1
## Distance band (m) where the team prefers to deploy an open-lane firing nest.
@export_range(4.0, 30.0) var mg_min_setup_range: float = 9.0
@export_range(12.0, 80.0) var mg_max_setup_range: float = 42.0
## Half-angle (deg) of the tripod's frontal firing arc (total sector = 2×).
@export_range(20.0, 90.0) var mg_arc_half_deg: float = 55.0
## Max horizontal tracking speed (deg/s) while firing on the tripod.
@export_range(15.0, 240.0) var mg_traverse_deg_s: float = 78.0
## Brief sighting beat (s) when locking onto the operative before ripping a burst.
@export_range(0.05, 2.0) var mg_acquire_time: float = 0.45
## Seconds of continued suppressing fire on cover after losing sight mid-fight.
@export_range(0.0, 8.0) var mg_suppress_time: float = 2.8
## Slow solo belt reload (s) when the Loader is down (assisted reload uses `reload_time`).
@export_range(1.5, 10.0) var mg_solo_reload_time: float = 5.4
## Seconds without sight before packing up to reposition.
@export_range(2.0, 15.0) var mg_reposition_after: float = 6.5
## Seconds the operative stays outside the firing arc before packing up.
@export_range(0.8, 8.0) var mg_flank_pack_after: float = 2.4
@export_group("Jet")
## A jet trooper (docs/design.md §8.8g): a turbojet pack and a leg frame,
## flying most of the time (JetBrain). Null for everyone else.
@export var jet: JetConfig

@export_group("Boss")
## A boss (docs/design.md §8.7): his attacks, entrance and execution
## (BossBrain). He doesn't die at zero health: he goes down on one knee and
## waits for the execution. Null for everyone else.
@export var boss: BossConfig

@export_group("Counter-play")
## Effective thickness of the ballistic insert (m), independent of the casing.
@export var plate_thickness: float = 0.008
@export var return_penetration: float = 9.0
@export var riot_shield: bool = false
@export var shield_open_time: float = 1.65
@export var glint_time: float = 0.0
@export var jammer_range: float = 0.0
@export var emp_cooldown: float = 8.0
@export var emp_radius: float = 5.0
@export var emp_stall: float = 3.5
@export var emp_drain_j: float = 25000.0
