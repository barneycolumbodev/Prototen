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
## The hold (s, player time; owner, 2026-11-29: "at least 5 seconds if you get
## a solid clinch"): `hold_time` for a man you only just out-grip, up to
## `hold_bonus` more as your Grip clears his Brace by `hold_margin_ref` (a man
## caught in the air: all of it). At the end, with no input, he breaks free,
## dazed at your feet for `drop_stun` s.
@export var hold_time: float = 5.0
@export var hold_bonus: float = 3.0
@export var hold_margin_ref: float = 0.6
@export var drop_stun: float = 1.0
## His squad holds fire this long (s) after the grab, then shoots through him.
@export var squad_hold_fire: float = 0.5
## The human shield (owner, 2026-11-29): he's turned round with his back to
## you, held close (m, flat, from the operative: in front, off to the left so
## the sidearm comes over his right shoulder), the left forearm round his
## neck pulling him back off balance `shield_lean_deg`. `pull_in_time`: the
## grab spins him round into it.
@export var hold_forward: float = 0.68
@export var hold_left: float = 0.21
@export_range(0.0, 25.0) var shield_lean_deg: float = 2.0
@export var hold_lift: float = 0.0
@export var pull_in_time: float = 0.16
## The left hand clamped on his neck from behind (m from his neck bone, × his
## size): out to his left, ahead (negative: toward you), up. Over his left
## shoulder, where you can see it.
@export var hand_side: float = 0.1
@export var hand_ahead: float = -0.1
@export var hand_up: float = 0.14
## A round that goes through him reaches you with what's left of it (its
## real loss in his body, Ballistics) × this: it's tumbling and broken up by
## bone. Plates (the Enforcer's) stop rounds outright.
@export_range(0.0, 1.0) var shield_pass_share: float = 0.55
## Share of his mass added to the load the muscles feel (design §3.6).
@export_range(0.0, 2.0) var carry_share: float = 0.3
## Camera: the pull-in punch (degrees of field of view, zooming in), the kick
## on the grab; rumble on the lock (weak, strong, s).
@export var fov_punch_deg: float = 6.0
@export var grab_kick_deg: Vector3 = Vector3(-1.6, -1.2, -2.4)
@export var rumble_lock: Vector3 = Vector3(0.7, 0.9, 0.12)

@export_group("Sidearm")
## The grab draws a sidearm (WeaponData.sidearm: the one in your hand, else
## the last you used, else the first you carry) at `sidearm_draw_speed` × the
## usual switch; with none, the gun goes away and RT does nothing. Only a
## sidearm fires in the Clinch. It reloads itself when it runs dry (dipped
## under his shoulder: `reload_dip_offset`). After the Clinch, the gun you
## had comes back `return_delay` s after you're on your feet (not mid-dive).
@export var sidearm_draw_speed: float = 2.2
@export var return_to_previous: bool = true
@export var return_delay: float = 0.45
## The over-the-shoulder stance from the hip: the pistol pushed out over his
## right shoulder, `shield_ads_share` of the way to the sights, then moved
## (camera space, m) and canted in (degrees, about the grip). LT is the real
## sight picture over his shoulder. Hip spread there × `shield_hip_spread`
## (the wrist braced on his shoulder).
@export_range(0.0, 1.0) var shield_ads_share: float = 0.72
@export var shield_gun_offset: Vector3 = Vector3(0.012, -0.014, -0.02)
@export var shield_gun_rot_deg: Vector3 = Vector3(-13.0, 0.0, 0.0)
@export_range(0.2, 2.0) var shield_hip_spread: float = 0.85
@export var reload_dip_offset: Vector3 = Vector3(0.03, -0.16, 0.06)
@export var reload_dip_rot_deg: Vector3 = Vector3(-26.0, 8.0, 18.0)

@export_group("Throw")
## The Throw (RB, aimed level; owner, 2026-11-29: "it's a fucking person"):
## along the view at throw_speed × usable strength ÷ strength_ref × √impact
## (m/s), plus `inherit` of your own velocity and `throw_up` (m/s) up, at most
## `throw_max_speed`; the aim is clamped to `max_pitch_deg`. He goes limp in
## the air (a living ragdoll) tumbling head over heels at `throw_spin_deg`
## (degrees/s, ± `throw_spin_jitter`), and the first thing he hits at
## `crunch_speed` m/s or more (a wall, the floor) breaks him: a crunch, his
## blood on it, dead. Slower, he dies where he comes to rest. Men in his way
## are knocked off their feet (`hurl_knock_speed` or more), killed from
## `hurl_lethal_speed`. You stay on your feet (the Heave below).
@export var throw_speed: float = 7.5
## He's thrown from where he hangs toward the point this far (m) along the aim.
@export var throw_aim_distance: float = 7.0
@export var strength_ref: float = 1.15
@export_range(0.0, 1.5) var inherit: float = 0.5
@export var throw_up: float = 3.2
@export var max_pitch_deg: float = 18.0
@export var throw_max_speed: float = 13.0
@export var throw_spin_deg: float = 420.0
@export_range(0.0, 1.0) var throw_spin_jitter: float = 0.3
@export var crunch_speed: float = 4.0
@export var hurl_knock_speed: float = 4.0
@export var hurl_lethal_speed: float = 9.0
## Flights that keep him on his feet's physics (the KR-5 spear, off a ledge):
## gravity, tip back, stun on landing; a wall at speed does `wall_slam_damage`;
## the men he flies into die at `domino_lethal_speed` or more (m/s).
@export var throw_gravity: float = 11.2
@export var throw_tumble_deg: float = 82.0
@export var throw_stun: float = 1.4
@export var wall_slam_damage: float = 120.0
@export var domino_lethal_speed: float = 13.0
@export var throw_morale_loss: float = 0.4
## Aim above this (degrees) is the Toss, below `spike_pitch_deg` the Spike.
@export var alley_pitch_deg: float = 25.0
@export var spike_pitch_deg: float = -25.0
## Overcharge: RB held this long (s) throws × `overcharge_scale` for
## `overcharge_heat_j` of heat; hitting a wall at `burst_speed` (m/s) or more bursts him.
@export var overcharge_hold: float = 0.35
@export var overcharge_scale: float = 1.35
@export var overcharge_heat_j: float = 2500.0
@export var burst_speed: float = 11.0
## Feel: camera kick, rumble.
@export var throw_kick_deg: Vector3 = Vector3(3.5, 0.0, -4.0)
@export var rumble_heave: Vector3 = Vector3(0.8, 1.0, 0.2)
@export var rumble_crunch: Vector3 = Vector3(0.6, 0.9, 0.16)

@export_group("Alley-oop")
## The Toss (aim high): a slow, high toss (m/s up; about 3 m at this
## gravity; along the view), turning over backwards at `alley_spin_deg`
## (degrees/s). A dropkick on a man you threw yourself launches him ×
## `dropkick_scale`. Coming down at `land_crunch_speed` m/s or more (from
## about 2.5 m) breaks him; slower, `land_damage_per_mps` per m/s.
@export var alley_up: float = 7.8
@export var alley_forward: float = 3.2
@export var alley_gravity: float = 10.0
@export var alley_stun: float = 1.4
@export var alley_dropkick_scale: float = 1.6
@export var alley_spin_deg: float = 300.0
@export var land_crunch_speed: float = 7.0
@export var land_damage_per_mps: float = 9.0

@export_group("Heave")
## The throw's body (owner, 2026-11-30: "use your arm and your body to throw
## them"; no dive after it). RB starts the wind-up: the shoulders turn
## (`coil_rot_deg`: pitch, yaw left, roll, degrees) and the weight goes back
## (`coil_shift`, camera space, m: right, up, back), and he's swung with them,
## pulled in and lifted off his heels (`coil_pull`: m to the left, up, back
## toward you; `coil_lean_deg` more lean). A tap throws once the wind-up is
## done (`heave_windup`, s); held to the Overcharge it coils on by
## `coil_overcharge` more. On the release the body unwinds past centre and
## lunges after him (`heave_rot_deg`, `heave_shift`) in `heave_snap` s, the
## left arm out at full stretch (`heave_hand`, camera space, m; the fingers
## open to `hand_open` of their curl) and back over `heave_follow` s. On the
## ground it's a step into the throw (`heave_step`, m/s); in the air the
## throw pushes you back (`heave_air_push`, m/s). The sidearm swings out of
## the way (`heave_gun_offset`, `heave_gun_rot_deg`).
@export var heave_windup: float = 0.17
@export var heave_snap: float = 0.075
@export var heave_follow: float = 0.42
@export var coil_rot_deg: Vector3 = Vector3(-1.5, 11.0, 4.0)
@export var coil_shift: Vector3 = Vector3(0.03, -0.035, 0.08)
@export var coil_pull: Vector3 = Vector3(0.22, 0.12, 0.1)
@export var coil_lean_deg: float = 6.0
@export_range(0.0, 1.0) var coil_overcharge: float = 0.35
@export var heave_rot_deg: Vector3 = Vector3(-5.0, -7.0, -5.5)
@export var heave_shift: Vector3 = Vector3(-0.03, -0.08, -0.2)
@export var heave_hand: Vector3 = Vector3(-0.1, -0.13, -0.74)
@export_range(0.0, 1.0) var hand_open: float = 0.12
@export var heave_step: float = 2.8
@export var heave_air_push: float = 1.6
@export var heave_gun_offset: Vector3 = Vector3(0.07, -0.13, 0.1)
@export var heave_gun_rot_deg: Vector3 = Vector3(-6.0, 16.0, 26.0)
@export var coil_kick_deg: Vector3 = Vector3(-1.0, 1.4, 1.8)
## The release beat: a hit-stop this long (real s) at this time scale.
@export var heave_hitstop: Vector2 = Vector2(0.04, 0.2)

@export_group("Launch")
## A: the Launch off him (owner, 2026-11-29): a boot into the back of his knee
## (he buckles, at `launch_knee_time` s), the boot on his back, and the push
## (at `launch_push_time` s) sends the operative up and back into the dive
## stance with the sidearm up (m/s; the left stick steers it: sideways, back
## for a longer one; `launch_stick` of deflection counts). He lives: driven
## face-down `launch_push` m/s ahead, `launch_damage`, down for `launch_stun`
## s, for you to shoot from the air. The beat: hit-stop, then slow motion
## (RX-9 carries it).
## The arc (owner, 2026-11-30: "more of an arc ... more of a chance to get
## shots off"): gravity × `launch_gravity_scale` on the way, and within
## `launch_hang_speed` m/s of the top × `launch_hang_scale` more: a high,
## slow apex over him (about 2.6 m and 1.9 s in the air on the base body).
@export var launch_knee_time: float = 0.11
@export var launch_push_time: float = 0.25
@export var launch_up: float = 7.0
@export var launch_back: float = 3.0
@export var launch_side: float = 3.6
@export var launch_back_long: float = 4.4
@export_range(0.1, 0.9) var launch_stick: float = 0.35
@export_range(0.1, 1.0) var launch_gravity_scale: float = 0.5
@export var launch_hang_speed: float = 2.4
@export_range(0.1, 1.0) var launch_hang_scale: float = 0.4
@export var launch_push: float = 3.6
@export var launch_damage: float = 20.0
@export var launch_stun: float = 3.2
@export var launch_knee_drop: float = 0.28
@export var launch_hitstop_time: float = 0.08
@export_range(0.05, 1.0) var launch_hitstop_scale: float = 0.08
@export var launch_slowmo_time: float = 0.9
@export_range(0.05, 1.0) var launch_slowmo_scale: float = 0.5
@export var launch_kick_deg: Vector3 = Vector3(-4.0, 0.0, 3.0)

@export_group("Grenade")
## X: the M32 comes up in the right hand (it has to be one you carry, with a
## round), its muzzle into his back over `grenade_draw_time` s: *thoonk*, the
## shell goes in, live and beeping; at `grenade_kick_time` a front kick sends
## him `grenade_kick_speed` m/s ahead (+ up), you a step back. The shell
## bursts on whatever he hits first, or `grenade_fuse` s after the kick.
@export var grenade_draw_time: float = 0.2
@export var grenade_kick_time: float = 0.42
@export var grenade_kick_speed: float = 9.5
@export var grenade_kick_up: float = 2.4
@export var grenade_step_back: float = 2.6
@export var grenade_fuse: float = 0.9
@export var m32_beep_every: float = 0.12
## The M32 jammed into his back: moved (camera space, m) and turned (degrees).
@export var grenade_jam_offset: Vector3 = Vector3(-0.06, -0.03, -0.1)
@export var grenade_jam_rot_deg: Vector3 = Vector3(-22.0, 8.0, 0.0)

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

@export_group("Slide-surf")
## B: into a slide at least this fast (m/s), riding him face-down in front
## as a ram (the slide hit reaches `surf_reach` m further). When the slide
## ends he's left wrecked: `surf_damage`.
@export var surf_speed: float = 10.0
@export var surf_reach: float = 0.9
@export var surf_ahead: float = 0.95
@export var surf_damage: float = 140.0

@export_group("Knife")
## R3: the KB-1 into his neck, a quiet kill. A Flamer's can hisses this long
## (s) and cooks off.
@export var knife_time: float = 0.16
## The stab itself: in at `knife_time`, held in him, and he dies as it's torn out.
@export var knife_strike: KnifeStrike
@export var knife_hitstop: float = 0.06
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
