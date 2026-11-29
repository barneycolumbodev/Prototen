class_name ClinchConfig
extends Resource
## The Clinch (RB, docs/design.md §5.7c, docs/clinch-plan.md): the MR clutch
## in the left prosthetic hand locks on a man's collar; what happens next
## comes from where you aim and what you press. Numbers for the base
## operative; the body scales them (usable strength is the Grip). Each
## enemy's Brace (how hard he is to take) is in his EnemyConfig (Clinch
## group). Tuning lives in data/player/clinch_default.tres.

@export_group("Reach")
## How far (m, flat, from the operative to the man) and how wide (degrees,
## full cone) RB reaches a man on his feet.
@export var reach: float = 2.2
@export_range(5.0, 90.0) var cone_deg: float = 30.0
## A man in the air (launched by the slide, a dropkick, a blast...) is hard
## to meet exactly: more reach and a wider cone.
@export var aerial_reach: float = 3.0
@export_range(5.0, 120.0) var aerial_cone_deg: float = 44.0
## The short lunge at him (m/s) for `lunge_time` s, like the R3 strike's.
@export var lunge_speed: float = 5.0
@export var lunge_time: float = 0.12
## Close up the cone opens: inside this distance (m) any man in front is in.
@export var close_range: float = 0.9

@export_group("Gate")
## Brace modifiers (multiplied): a wounded man × (wounded_base + (1 −
## wounded_base) × health fraction); staggered or crippled; taken from
## behind (more than `behind_deg` off his facing); burning, panicking or
## surrendered. Airborne and the Hatchet Man's chop wind-up are zero.
@export_range(0.0, 1.0) var wounded_base: float = 0.35
@export_range(0.0, 1.0) var staggered_scale: float = 0.6
@export_range(60.0, 180.0) var behind_deg: float = 110.0
@export_range(0.0, 1.0) var behind_scale: float = 0.6
@export_range(0.0, 1.0) var panic_scale: float = 0.5
## Collar Check: RB on a man braced above your Grip is a stiff-arm this
## long (s): his aim goes off-line for `check_aim_off` s, he staggers, and
## his Brace drops by `check_brace_cut` for `check_brace_time` s.
@export var check_time: float = 0.28
@export var check_aim_off: float = 0.6
@export var check_brace_cut: float = 0.25
@export var check_brace_time: float = 1.2
@export var check_push: float = 2.2
@export var check_kick_deg: Vector3 = Vector3(-1.2, 0.8, 2.2)
## The parry-clinch (his wrist caught in the chop): the next throw × this.
@export var parry_bonus: float = 1.35

@export_group("Hold")
## The decision window: the world at `window_scale` for `window_time` real
## seconds × processing ÷ `window_processing_ref` (RX-9's curve), between
## `window_min` and `window_max`. Under RX-9 its own slow motion carries it.
@export var window_time: float = 0.6
@export_range(0.1, 1.0) var window_scale: float = 0.6
@export var window_processing_ref: float = 1.0
@export var window_min: float = 0.4
@export var window_max: float = 1.1
## The hold, all told (s, player time): at the end, with no input, he's dropped
## dazed at your feet for `drop_stun` s.
@export var hold_time: float = 2.5
@export var drop_stun: float = 1.0
## His squad holds fire this long (s) after the grab, then shoots through him.
@export var squad_hold_fire: float = 0.5
## Where he hangs (m, flat, from the operative): in front, off to the left
## (the left hand has him, the gun's side stays clear), lifted off his feet
## by `lift` + `lift_per_strength` × (usable strength − 1).
@export var hold_forward: float = 0.86
@export var hold_left: float = 0.4
@export var hold_lift: float = 0.04
@export var hold_lift_per_strength: float = 0.18
## Seconds for him to be yanked from where he was to the hold.
@export var pull_in_time: float = 0.1
## Share of his mass added to the load the muscles feel (design §3.6).
@export_range(0.0, 2.0) var carry_share: float = 0.3
## Camera: the pull-in punch (degrees of field of view, zooming in), the kick
## on the grab; rumble on the lock (weak, strong, s).
@export var fov_punch_deg: float = 6.0
@export var grab_kick_deg: Vector3 = Vector3(-1.6, -1.2, -2.4)
@export var rumble_lock: Vector3 = Vector3(0.7, 0.9, 0.12)

@export_group("Throw")
## The Launch: along the view at throw_speed × usable strength ÷
## strength_ref × √impact (m/s), plus `inherit` of your own velocity, and
## `throw_up` (m/s) up so he arcs; the aim is clamped to `max_pitch_deg`.
@export var throw_speed: float = 14.0
@export var strength_ref: float = 1.15
@export_range(0.0, 1.5) var inherit: float = 1.0
@export var throw_up: float = 2.6
@export var max_pitch_deg: float = 18.0
@export var throw_max_speed: float = 30.0
## His flight (the dropkick's launch): gravity, tip back, stun on landing;
## damage on a wall (the blood stays there), and the men he flies into die
## at `domino_lethal_speed` or more (m/s).
@export var throw_gravity: float = 11.2
@export var throw_tumble_deg: float = 82.0
@export var throw_stun: float = 1.4
@export var wall_slam_damage: float = 30.0
@export var domino_lethal_speed: float = 13.0
@export var throw_morale_loss: float = 0.4
## Aim above this (degrees) is the Alley-oop, below `spike_pitch_deg` the Spike.
@export var alley_pitch_deg: float = 25.0
@export var spike_pitch_deg: float = -25.0
## Overcharge: RB held this long (s) throws × `overcharge_scale` for
## `overcharge_heat_j` of heat; a wall hit past `burst_speed` (m/s) bursts him.
@export var overcharge_hold: float = 0.35
@export var overcharge_scale: float = 1.6
@export var overcharge_heat_j: float = 2500.0
@export var burst_speed: float = 19.0
## Feel: hit-stop on the release (s, world scale), camera kick, rumble.
@export var throw_kick_deg: Vector3 = Vector3(3.5, 0.0, -4.0)
@export var rumble_heave: Vector3 = Vector3(0.8, 1.0, 0.2)

@export_group("Alley-oop")
## A slow, high toss: up (m/s; about 3 m at this gravity), along the view
## (m/s), the slide launch's lighter gravity. A dropkick on a man you threw
## yourself launches him × `dropkick_scale`.
@export var alley_up: float = 7.8
@export var alley_forward: float = 3.2
@export var alley_gravity: float = 10.0
@export var alley_stun: float = 1.4
@export var alley_dropkick_scale: float = 1.6

@export_group("Dive")
## The throw-dive (owner, 2026-11-28): every throw puts the operative in the
## dropkick's air stance. Neutral stick: up and back (the dropkick's
## rebound_up / rebound_back); sideways: a side dive across the throw;
## forward: a chase dive after him; back: a long backward dive (m/s).
@export var dive_up: float = 3.3
@export var dive_back: float = 4.2
@export var dive_side: float = 4.6
@export var dive_forward: float = 5.6
@export var dive_back_long: float = 6.8
## Stick deflection that counts as a direction.
@export_range(0.1, 0.9) var dive_stick: float = 0.35
## The beat: hit-stop on the release, then 55 % for 0.35 s (RX-9 carries it).
@export var dive_hitstop_time: float = 0.06
@export_range(0.05, 1.0) var dive_hitstop_scale: float = 0.1
@export var dive_slowmo_time: float = 0.35
@export_range(0.1, 1.0) var dive_slowmo_scale: float = 0.55

@export_group("Spike")
## Aiming low: a head-first slam into the floor over `spike_time` s. It kills
## an unaugmented man; men within `spike_ring` m flinch and stagger. In the
## air it's a Meteor: you ride him down at `meteor_speed` (m/s), the damage
## grows by `meteor_damage_per_mps` per m/s of the fall. If the floor in front
## is more than `ledge_drop` m down (a ledge, the mezzanine), he goes first.
@export var spike_time: float = 0.4
@export var spike_damage: float = 9999.0
@export var spike_ring: float = 3.5
@export var spike_ring_push: float = 2.8
@export var meteor_speed: float = 14.0
@export var meteor_damage_per_mps: float = 18.0
@export var ledge_drop: float = 1.4
@export var ledge_throw_speed: float = 5.0
@export var spike_kick_deg: Vector3 = Vector3(-5.5, 0.0, 3.0)
@export var rumble_spike: Vector3 = Vector3(1.0, 1.0, 0.24)

@export_group("Springboard")
## A: kick off his chest: × a normal jump, the air dropkick back. He's
## driven down and launched back (m/s), hurt and stunned.
@export var springboard_jump: float = 1.25
@export var springboard_push: float = 3.0
@export var springboard_damage: float = 18.0
@export var springboard_stun: float = 1.6

@export_group("Slide-surf")
## B: into a slide at least this fast (m/s), riding him face-down in front
## as a ram (the slide hit reaches `surf_reach` m further). When the slide
## ends he's left wrecked: `surf_damage`.
@export var surf_speed: float = 10.0
@export var surf_reach: float = 0.9
@export var surf_ahead: float = 0.95
@export var surf_damage: float = 140.0

@export_group("Fire")
## Two-handed guns fire one gut shot (the muzzle jammed into him); at this
## usable strength or more they fire one-handed. One-handed fire spreads ×.
@export var one_hand_strength: float = 1.5
@export var one_hand_spread: float = 1.35
## Where a two-handed gun goes with only the right hand on it (camera space
## m, and its own turn in degrees).
@export var one_hand_offset: Vector3 = Vector3(0.025, -0.035, 0.03)
@export var one_hand_rot_deg: Vector3 = Vector3(-3.0, 4.0, -9.0)
## The M32's shell stuffed in his vest bursts this long after (s), or when he lands.
@export var m32_fuse: float = 1.2
@export var m32_beep_every: float = 0.22

@export_group("Knife")
## R3: the KB-1 into his neck, a quiet kill. A Flamer's can hisses this long
## (s) and cooks off.
@export var knife_time: float = 0.12
@export var flamer_hiss_time: float = 1.2

@export_group("Actives")
## KR-5 with a man held: carried on the burn, the impact × his mass ÷ this (kg).
@export var spear_mass_ref: float = 80.0
## HV-3 vented into the man in the grip: stripped in this long (s).
@export var vent_time: float = 0.7

@export_group("Boss")
## Grip needed to wrench the Gauss arm in the charged shot, how far it's
## turned (degrees), and when he throws you off (s) and how hard (m/s).
@export var wrench_grip: float = 1.5
@export var wrench_deg: float = 60.0
@export var wrench_time: float = 0.8
@export var wrench_reach: float = 2.8
@export var wrench_throw_off: float = 6.5

@export_group("Dogs")
## A leaping dog is caught by the scruff (Brace 0): held this long at most (s),
## thrown at `dog_throw_speed` (m/s); landing at `dog_lethal_speed` or more kills it.
@export var dog_hold_time: float = 0.8
@export var dog_throw_speed: float = 12.0
@export var dog_lethal_speed: float = 9.0
