class_name Enemy
extends CharacterBody3D
## A triad member (docs/design.md §5.1, §5.6). Unaugmented: slower, weaker
## and far more fragile than the player, and they know it.
##
## Damage: 17 zones with their own multipliers and reactions. Legs: stumble,
## limp, crawl. Wounded arms spoil aim. A lost arm forces a retreat, then
## collapse. Internal tracks drive breathing, blood loss and loss of support.
## Gut: doubled over. Head and neck: kill. Plates (Enforcer) stop what Ballistics says they stop.
## Gore at Maximum (docs/design.md §5.5, GoreConfig): a hit takes the body
## apart at the cut nearest where it landed, if it was violent enough
## (energy left + a share of what arrived): heads, arms at the upper arm,
## forearms, hands, legs above the knee, shins; destroyed outright when far
## past it; sustained fire adds up. Enough into the torso bursts the body.
##
## Behaviour (combat mode): awareness from sight, gunfire and bodies; cover,
## peeking and bursts, a few shooters at a time (Squad tokens); near misses
## suppress; morale drops with casualties, wounds and the augment close up,
## and when it breaks they flee, cower, fire blind or surrender.
## Passive mode (the firing range): they stand and react but never fire or walk off.

signal died(enemy: Enemy)
## Down again after a launch (the end of his flight: he hit the ground).
signal launch_landed(enemy: Enemy)

## Group of the men who are alive but out of the fight.
const BROKEN: StringName = &"broken"

enum State { IDLE, ALERT, COMBAT, FLEE, SURRENDER, COWER, BLIND, CRAWL, GUT, DEAD }
enum Tactic { HOLD, MOVE, HIDE, PEEK, ADVANCE }

const LEG_ZONES: Array[StringName] = [&"l_thigh", &"l_shin", &"l_foot", &"r_thigh", &"r_shin", &"r_foot"]
const ARM_ZONES: Array[StringName] = [&"l_upper_arm", &"l_forearm", &"l_hand", &"r_upper_arm", &"r_forearm", &"r_hand"]
const LOS_MASK: int = Ballistics.LAYER_WORLD
var _sight_ray := PhysicsRayQueryParameters3D.create(Vector3.ZERO, Vector3.ZERO, LOS_MASK)

@export var config: EnemyConfig
## Firing-range target: reacts, never fires or walks away.
@export var passive: bool = false
## Seed for what he wears (TriadLook); < 0: random.
@export var look_seed: int = -1
## What he wears, picked ahead by the spawner so his meshes are built in the
## background before he arrives (TriadMeshBaker); null: picked on spawn.
var look: TriadLook

var squad: Squad
## A disabled squad machine can call one human away from his normal tactic.
var ripcord: HK09Ripcord
var body: EnemyBody
## A man with a blade (EnemyConfig.melee): how he fights instead of shooting.
var melee: MeleeBrain
## A triad arsonist (EnemyConfig.flamer): aerosol can + lighter flame stream.
var flamer: FlamerBrain
## A two-person MG42 heavy-weapons crew member (EnemyConfig.mg_role != NONE).
var mg: MgBrain
## A boss (EnemyConfig.boss): his attacks, his knee, his execution.
var boss: BossBrain
var gear: CounterGear
## A jet trooper (EnemyConfig.jet): his pack, his flying.
var jet: JetBrain
## Aim error × this (a jet trooper firing from the air).
var aim_scale: float = 1.0
var nav: NavigationAgent3D
var state: State = State.IDLE
var tactic: Tactic = Tactic.HOLD
var health: float = 100.0
var alive: bool = true
var morale: float = 0.7
var suppression: float = 0.0
var awareness: float = 0.0
## Sight and last_known refer to the operative or his selected allied HK.
var sees_player: bool = false
var _hunter_target: HunterKiller
var stun_left: float = 0.0
var sees_drone: bool = false
var last_known: Vector3 = Vector3.INF
var last_ambush_hit: bool = false
var _drone_target: Node3D = null
var _drone_shouted: bool = false
var _drone_scatter_cd: float = 0.0
var _ambush_volley: int = -1
var zone_damage: Dictionary[StringName, float] = {}
var bleed_dps: float = 0.0
var injured_tissues := 0
var arm_lost := false
var _panic_left := 0.0
var _panic_turn := 0.0
var _buckle_left := 0.0
var _bleed_zone: StringName = &""
var _bleed_at := Vector3.ZERO
var _bleed_cut: StringName = &""
var _bleed_hit: BallisticHit
var has_gun: bool = true
var ammo: int = 30
var limping: bool = false
var arm_hurt: bool = false
var burn_left: float = 0.0
var burn_dps: float = 0.0
var charred: float = 0.0
## Plasma (docs/design.md §4.9): seconds left of burning agony (he runs
## blind, flails and screams, and doesn't fight), and when he next lurches.
var agony: float = 0.0
## Unlit fuel has soaked him once already; gobs until the next hit marker.
var _drenched: bool = false
var _fuel_mark: float = 0.0
var _agony_turn: float = 0.0
var _agony_cry: float = 0.0
var _spread_check: float = 0.0
## Fire on a man spreads: a burning man who comes within SPREAD_REACH of
## another sets him alight too (checked every SPREAD_EVERY s, CATCH_CHANCE each time).
const SPREAD_REACH: float = 1.1
const SPREAD_EVERY: float = 0.4
const CATCH_CHANCE: float = 0.45
var last_hit: BallisticHit
## Hits per zone (range readout, tests).
var zone_hits: Dictionary[StringName, int] = {}
## The zones' hitboxes (same keys as EnemyBody.ZONES).
var parts: Dictionary[StringName, HitboxPart]:
	get:
		return body.hitboxes if body else {}
var dead: bool:
	get:
		return not alive
## Seconds since the last decision, since first seeing the player this time, of aim settle.
var _think: float = 0.0
var _seen_for: float = 0.0
var _unseen_for: float = 99.0
var _perceive: float = 0.0
var _state_time: float = 0.0
var _tactic_time: float = 0.0
var _tactic_len: float = 2.0
var _move_target: Vector3 = Vector3.INF
var _cover_point: Vector3 = Vector3.INF
var _burst_left: int = 0
var _shot_timer: float = 0.0
var _reloading: float = 0.0
var _has_token: bool = false
var _rounds_this_engagement: int = 0
var _yaw: float = 0.0
var _volley: int = -1
var _volley_dep: Dictionary[StringName, float] = {}
## Dismemberment (GoreConfig): violence at each cut this volley and in
## total, and into the torso.
var _cut_volley: Dictionary[StringName, float] = {}
var _cut_left: Dictionary[StringName, float] = {}
## The round that last acted on each cut: through the hand and on through the
## forearm it's one arrival at the wrist, not two.
var _cut_shot: Dictionary[StringName, int] = {}
var _cut_total: Dictionary[StringName, float] = {}
## Splinters that have gone in near each joint (ShardData).
var _slices: Dictionary[StringName, int] = {}
var _torso_volley: float = 0.0
var _torso_total: float = 0.0
var _tear_hits: int = 0
var _tear_last_shot: int = -1
var _bleeders: Array[Bleeder] = []
var _pulse := 0.0
var _drip_dist: float = 0.0
var _last_drip: Vector3
var _last_pos: Vector3
const Flash = preload("res://src/vfx/muzzle_flash.gd")
var _flash: Flash
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _pain_cooldown: float = 0.0
## Shove from a slide or a blast (m/s, world); decays on the ground.
var _knock: Vector3 = Vector3.ZERO
const KNOCK_DECAY: float = 13.0
## Launched by a slide (owner, 2026-11-14: "knock them in the air and then
## shoot them"): airborne, tumbling, out of the fight until he has landed
## and found his feet again. See `launch`.
var launched: bool = false
var _launch_air: bool = false
var _launch_time: float = 0.0
var _launch_air_time: float = 1.0
var _launch_gravity: float = 20.0
var _launch_tumble: float = 0.0
## Tumble axis in his own frame, and the tilt now (rad).
var _launch_axis: Vector3 = Vector3.RIGHT
var _launch_tilt: float = 0.0
var _launch_stun: float = 0.0
var _launch_from: Node
var _launch_wall_damage: float = 0.0
var _launch_wall_hit: bool = false
## Set while a dropkick has him flying: he bowls over the men he reaches (§5.7b).
var _launch_domino: DropkickConfig
var _launch_domino_hit: Array[Node] = []
const GRAVITY: float = 20.0
const COLLIDE_MASK: int = Ballistics.LAYER_WORLD | Ballistics.LAYER_PROPS | Ballistics.LAYER_ENEMY | Ballistics.LAYER_CLIP
## Height (m) of the point his body tumbles about (about his hips).
const TUMBLE_PIVOT: float = 1.0
## State when the killing blow landed (picks the death voice).
var state_before_death: State = State.IDLE
## Seized by the mesh arm (NT-5): limp in its grip, alive until he's thrown
## or dropped. Out of the fight (no AI, not in the enemies group).
var held: bool = false
## Engulfed by the HV-3 swarm (docs/design.md §3.4e): out of the fight, thrashing
## while it strips him, until swarm_kill().
var engulfed: bool = false
var _engulf_thrash: float = 0.0
var _engulf_cry: float = 0.0
## Held by the collar in the Clinch (docs/design.md §5.7c): out of the fight
## (no thinking, no shooting, out of the "enemies" group), kicking and
## clawing; the operative puts him where he hangs every physics tick.
var clinched: bool = false
## Pinned with a snatched Fire Axe or Cleaver embedded in shoulder/chest (awaiting LT wrench/rip).
var melee_embedded: bool = false
var _embed_thrash: float = 0.0
## Arrows standing in him (null until the first), and nailed to a wall by one
## of them (docs/design.md §4.19).
var arrows: ArrowWounds
var nailed: bool = false
## His wrist was caught in the chop's wind-up (the parry-clinch).
var parried: bool = false
var _clinch_thrash: float = 0.0
## Collar Check: his Brace is cut by `_brace_cut` for `_brace_cut_left` s,
## and his aim is off-line for `_aim_off_left` s.
var _brace_cut: float = 0.0
var _brace_cut_left: float = 0.0
var _aim_off_left: float = 0.0
## Thrown up by the operative's Alley-oop: a dropkick on him while he's up
## launches him × `alley_scale` (cleared when he lands).
var alley_by: Node = null
var alley_scale: float = 1.0
## Set by a throw out of the Clinch: a wall hit at this speed (m/s) or more
## bursts him (0: never), and landing does `_launch_land_damage` (off a ledge).
var _launch_burst_speed: float = 0.0
var _launch_land_damage: float = 0.0
## Turning over in the air (rad/s; the Clinch's Toss): a real tumble instead
## of the tip back. Landing at `_launch_land_crunch` m/s or more (falling)
## breaks him; slower does `_launch_land_per_mps` per m/s.
var _launch_spin: float = 0.0
var _launch_land_crunch: float = 0.0
var _launch_land_per_mps: float = 0.0
var _launch_vy_min: float = 0.0
## Driven face-down (the Clinch's Launch off him): he goes over flat, stays
## down until his stun is nearly up, then gets back up.
var _launch_down: bool = false
var _launch_down_t: float = 0.0
var _tumble_pivot: float = TUMBLE_PIVOT
## Off his feet: thrown, kicked, bowled over, and what comes after
## (docs/design.md §5.7f). A jet trooper, and one body too many, still fly the
## cheap way below (`_update_launch`).
var tumble: Tumble
## Crunches since start (tests, demos).
static var crunches: int = 0
## Held as a shield in the Clinch: rounds that go through him are noted there
## (what's left of them reaches the operative × ClinchConfig.shield_pass_share).
var shield_for: PlayerClinch = null
## The highest he's been since he left the ground (-INF: on it): a fall of
## more than FALL_SAFE m hurts when he lands (thrown off the mezzanine).
var _fall_peak: float = -INF
## Going over a balustrade's handrail: world collisions off this long (s).
var _over_rail_left: float = 0.0
const FALL_SAFE: float = 3.0
const FALL_DAMAGE_PER_M: float = 90.0
## His last line was in Cantonese: its subtitle is a translation (italics).
var spoke_cantonese: bool = false
## Which of the voices speaks for him (VoiceLines.CAST), picked at spawn.
var voice: StringName = &""
var _fallback_voice: StringName = &""
## His voice: callouts, pain and dying sounds, from his head. Every enemy has
## his own, so impacts and gunfire never steal it (they share Sfx's pool).
var mouth: AudioStreamPlayer3D
## Said "where'd he go" since he last saw the operative.
var _said_lost: bool = false
## What the squad has him doing while there's contact (Squad.assign_roles,
## docs/design.md §5.6a): pin, flank or push. NONE: his own judgment.
var squad_role: Squad.Role = Squad.Role.NONE
## Which pack of the squad he runs with (Squad.add).
var pack: int = 0
## Where a flanker is running to, and when his last flank ended (-1: never).
var flank_target: Vector3 = Vector3.INF
var flank_done_at: float = -1.0
var _role_time: float = 0.0
var _in_cover_for: float = 0.0
var _said_suppress: bool = false
var _stuck_check: float = 1.0
var _stuck_from: Vector3 = Vector3.INF
var _stuck_for: float = 0.0
var _officer_near: bool = false
## Grenadier: rounds lobbed and where the last one was aimed (tests, demos).
var lobs: int = 0
var last_lob_target: Vector3 = Vector3.INF
var _settled_pos: Vector3 = Vector3.INF
const MOUTH_UNIT_SIZE: float = 10.0



## A stump bleeding after a limb or the head came off. A cut artery pumps
## in beats: a stream with each beat of the heart, weaker each time as the
## pressure falls; once the heart has stopped (or the pressure is gone) it
## only drips. `strength`: how big the artery is.
class Bleeder:
	extends RefCounted
	var part: StringName
	## A vessel wound follows a point and direction on the moving hitbox.
	var zone: StringName = &""
	var local_point := Vector3.ZERO
	var local_dir := Vector3.ZERO
	var age: float = 0.0
	var strength: float = 1.0
	## Seconds it goes on. 0: as long as a cut artery does.
	var time: float = 0.0
	## An ordinary wound that spurts for a moment (Maximum), not a vessel.
	var minor: bool = false
	## Drops owed (fractions carry over between frames).
	var owed: float = 0.0
	var count: int = 0

	func _init(p: StringName) -> void:
		part = p
		var n: String = String(p)
		strength = 1.0 if n == "head" or n.begins_with("upper_arm") or n.begins_with("thigh") else (0.5 if n.begins_with("hand") else 0.75)


func _ready() -> void:
	_rng.randomize()
	if config == null:
		config = load("res://data/enemies/gunman.tres") as EnemyConfig
	health = config.health
	ammo = config.magazine
	morale = clampf(config.courage + _rng.randf_range(-0.08, 0.08), 0.1, 1.0)
	add_to_group(&"enemies")
	add_to_group(&"aim_assist_targets")
	add_to_group(&"suppressible")
	add_to_group(&"triad")
	collision_layer = Ballistics.LAYER_ENEMY
	collision_mask = COLLIDE_MASK
	var cs: CollisionShape3D = CollisionShape3D.new()
	cs.name = "Capsule"
	var cap: CapsuleShape3D = CapsuleShape3D.new()
	cap.radius = 0.3 * maxf(config.body_scale / 1.12, 1.0)
	cap.height = 1.75 * config.body_scale
	cs.shape = cap
	cs.position = Vector3(0, cap.height * 0.5, 0)
	add_child(cs)
	SmoothMotion.on(self)
	tumble = Tumble.new(self)
	if body == null:
		body = EnemyBody.new()
		body.setup(self, config, look, look_seed)
	else:
		body.adopt(self)  # built ahead of him by the spawner
	body.name = "Body"
	add_child(body)
	nav = NavigationAgent3D.new()
	nav.path_desired_distance = 0.6
	nav.target_desired_distance = 0.7
	nav.radius = 0.35
	nav.avoidance_enabled = false
	add_child(nav)
	_yaw = rotation.y
	_last_pos = global_position
	_flash = Flash.new()
	SmoothMotion.off(_flash)  # rides on him, but jumps from shot to shot
	add_child(_flash)
	_build_mouth()
	body.set_stance(&"idle")
	if config.melee and not config.boss:
		melee = MeleeBrain.new(self)
	if config.flamer:
		flamer = FlamerBrain.new(self)
		flamer.setup()
	if config.mg_role != EnemyConfig.MgRole.NONE:
		mg = MgBrain.new(self)
		mg.setup()
	if config.riot_shield or config.glint_time > 0.0 or config.jammer_range > 0.0:
		gear = CounterGear.new(self)
	if config.boss:
		match config.boss.style:
			BossConfig.Style.ASSASSIN:
				boss = StrawSandal.new(self)
			BossConfig.Style.COUNSELLOR:
				boss = WhitePaperFan.new(self)
			BossConfig.Style.VANGUARD:
				boss = Vanguard.new(self)
			_:
				boss = BossBrain.new(self)
		boss.setup()
		morale = 1.0
	elif config.jet:
		jet = JetBrain.new(self)
		jet.setup()
	if not passive:
		EventBus.shot_fired.connect(_on_shot_heard)
		EventBus.blast_heard.connect(_on_blast_heard)


func _exit_tree() -> void:
	if tumble:
		tumble.left_tree()


# ------------------------------------------------------------------ queries

## True when this enemy has no live visual lock and is idle, alert, or hasn't
## seen the operative for at least 3.5 s (Plan 2026 W1.4).
func is_unaware() -> bool:
	return alive and not sees_player and (state == State.IDLE or state == State.ALERT or _unseen_for >= 3.5)


## True when `from` lies > 110° behind this enemy's forward facing.
func is_flanked_by(from: Vector3) -> bool:
	var to: Vector3 = from - global_position
	to.y = 0.0
	if to.length_squared() < 0.0025:
		return false
	return rad_to_deg(global_basis.z.angle_to(to.normalized())) > 110.0


func aim_points() -> PackedVector3Array:
	if not alive or state == State.SURRENDER:
		return PackedVector3Array()
	return PackedVector3Array([body.head_position(), body.chest_position()])


func suppress_point() -> Vector3:
	return body.head_position() if alive else Vector3(0, -1000, 0)


func ballistic_exclude() -> Array[RID]:
	return body.ballistic_exclude()


## Includes the brief stumbling retreat before an amputee falls. These
## men cannot reclaim a firing slot or hold up the end of a wave.
## Everyone a blow can land on: the fighting, and the men who've given up or
## can't fight any more (group `broken`: no threat, so the squad, the score and
## the counters leave them out).
static func in_reach(tree: SceneTree) -> Array[Node]:
	var out: Array[Node] = tree.get_nodes_in_group(&"enemies")
	if tree.has_group(BROKEN):
		out.append_array(tree.get_nodes_in_group(BROKEN))
	return out


## Out of the fight's lists, still there to be hit.
func _break_off() -> void:
	remove_from_group(&"enemies")
	add_to_group(BROKEN)


## Back in the lists he belongs in, after somebody or something had him.
func _rejoin() -> void:
	add_to_group(BROKEN if out_of_fight() else &"enemies")
	add_to_group(&"aim_assist_targets")
	add_to_group(&"suppressible")


## Nobody's target: dead, or in somebody's hands.
func _leave_lists() -> void:
	remove_from_group(&"enemies")
	remove_from_group(BROKEN)
	remove_from_group(&"aim_assist_targets")
	remove_from_group(&"suppressible")


func out_of_fight() -> bool:
	return arm_lost or state == State.CRAWL or state == State.SURRENDER or tumble.is_broken()


func is_threat() -> bool:
	return alive and (has_gun or (mg != null and mg.is_deployed())) and (state == State.COMBAT or state == State.ALERT or state == State.BLIND)


func state_name() -> String:
	return State.keys()[state]


func set_squad_role(r: Squad.Role) -> void:
	if r == squad_role:
		return
	squad_role = r
	_role_time = 0.0


func _hunting() -> bool:
	return squad != null and squad.hunt != null


# ------------------------------------------------------------------ hits

func on_part_hit(part: HitboxPart, hit: BallisticHit) -> void:
	var was_alive: bool = alive
	_resolve_part_hit(part, hit)
	if was_alive and squad and hit.shooter is Player and hit.weapon == preload("res://data/weapons/gx4_slug.tres"):
		if not alive or hit.result == BallisticHit.Result.PENETRATED:
			squad.witness_callout(&"gauss_terror", hit.point, self)


func _resolve_part_hit(part: HitboxPart, hit: BallisticHit) -> void:
	var zone: StringName = part.get_meta(&"zone")
	if shield_for and hit.result == BallisticHit.Result.PENETRATED and hit.shooter != shield_for.player:
		shield_for.note_through(hit)
	last_hit = hit
	zone_hits[zone] = zone_hits.get(zone, 0) + 1
	if hit.volley_id != _volley:
		_volley = hit.volley_id
		_volley_dep.clear()
		_cut_volley.clear()
		_cut_left.clear()
		_torso_volley = 0.0
		_tear_hits = 0
		_tear_last_shot = -1
	var dep: float = hit.deposited()
	_volley_dep[zone] = _volley_dep.get(zone, 0.0) + dep
	var head: bool = zone == &"head" or zone == &"neck"
	hit.tissues = WoundTrack.trace(part, zone, hit)
	Gore.wound(hit, body, zone, head)
	var impulse: Vector3 = hit.direction * hit.damage.impulse * TimeControl.impact_multiplier()
	if not alive:
		body.push_bone(zone, impulse * 1.2, hit.point)
		_try_sever(zone, hit)
		_try_burst(zone, hit)
		return
	var mult: float = config.zone_multipliers.get(zone, 1.0)
	var dmg: float = hit.damage.amount * mult
	# Stealth ambush bonus (Plan 2026 W1.4): hitting an unaware enemy, or flanking
	# >110° behind while cloaked/unseen, deals 1.35x * stealth_damage and rattles witnesses.
	last_ambush_hit = false
	var p_amb: Player = hit.shooter as Player
	if p_amb and p_amb.body:
		var same_volley: bool = hit.volley_id != 0 and hit.volley_id == _ambush_volley
		var cloaked_flank: bool = (p_amb.body.cloak > 0.5 or not sees_player) and is_flanked_by(p_amb.global_position)
		if is_unaware() or cloaked_flank or same_volley:
			last_ambush_hit = true
			dmg *= 1.35 * p_amb.body.stat(&"stealth_damage")
			if hit.damage:
				hit.damage.flags |= DamageInfo.Flags.AMBUSH
			if not same_volley:
				_ambush_volley = hit.volley_id if hit.volley_id != 0 else -2
				Sfx.play_ui(&"headshot", -5.0, 0.04)
				if squad:
					squad.on_ambush_witness(self)
	zone_damage[zone] = zone_damage.get(zone, 0.0) + dmg
	if boss:
		_boss_hit(zone, dmg, hit, head)
		return
	health -= dmg
	_record_injury(zone, part, hit)
	body.flinch(hit.direction, clampf(hit.damage.impulse / 3.0 * TimeControl.impact_multiplier(), 0.3, 3.5), head, hit.point)
	if melee:
		melee.on_hurt(dmg)
	if flamer:
		flamer.on_hurt(dmg)
	if mg:
		mg.on_hurt(dmg)
	_alerted_by(hit.shooter)
	suppression = minf(suppression + 0.45, 1.0)
	morale -= 0.08 + clampf(dmg / 300.0, 0.0, 0.2)
	if _try_sever(zone, hit) and not alive:
		return
	if _try_burst(zone, hit):
		return
	var kind: StringName = &"hit"
	if health <= 0.0:
		kind = &"kill"
		die(hit, zone)
	else:
		if head:
			kind = &"headshot"
		if hit.weapon and hit.weapon.stagger_push > 0.0 and not melee:
			# A heavy round that doesn't kill still takes him off his feet's line.
			knock_back(hit.direction * hit.weapon.stagger_push + Vector3.UP * 0.6, hit.shooter, 0.0, 0.15)
			if not alive:
				EventBus.target_hit.emit(&"kill", hit)
				EventBus.damage_applied.emit(hit.damage, self)
				return
			var p_st: Player = hit.shooter as Player
			if p_st and p_st.snatch_config:
				try_pop_weapon(p_st, p_st.snatch_config.stagger_pop_chance)
		_react(zone, dmg, hit)
	EventBus.target_hit.emit(kind, hit)
	EventBus.damage_applied.emit(hit.damage, self)


## A round into the boss: no limb wounds or flight, no gore that takes him
## apart; staggers and rage (BossBrain); at zero he goes down on one knee.
func _boss_hit(zone: StringName, dmg: float, hit: BallisticHit, head: bool) -> void:
	dmg *= boss.damage_scale()
	if boss.is_down() or boss.phase == BossBrain.Phase.INTRO:
		body.flinch(hit.direction, 0.6, head)
		EventBus.target_hit.emit(&"hit", hit)
		return
	health -= dmg
	body.flinch(hit.direction, clampf(hit.damage.impulse / 9.0 * TimeControl.impact_multiplier(), 0.15, 1.6), head)
	_alerted_by(hit.shooter)
	var was_enraged: bool = boss.enraged
	boss.on_hurt(dmg, hit)
	var kind: StringName = &"headshot" if head else &"hit"
	if health <= 0.0:
		kind = &"kill"
		die(hit, zone)
	elif _pain_cooldown <= 0.0 and dmg > 30.0 and boss.enraged == was_enraged:
		_pain_cooldown = 1.6
		vocal(&"enemy_pain", 2.0, 0.05)
	EventBus.target_hit.emit(kind, hit)
	EventBus.damage_applied.emit(hit.damage, self)


## Shoved by the operative (a slide into him): flies back along `push`,
## staggers, gets hurt a little and badly rattled. Dead men don't get shoved
## here (their ragdoll takes hits through push_bone).
func knock_back(push: Vector3, from: Node, damage: float, morale_loss: float, silent: bool = false) -> void:
	if not alive:
		return
	if boss:
		# Too heavy to shove: it hurts (capped: a knife isn't a kill here) and may stagger.
		if boss.is_down() or boss.phase == BossBrain.Phase.INTRO:
			return
		var dmg: float = minf(damage, 150.0)
		health -= dmg
		body.flinch(push.normalized(), 1.0, false)
		Sfx.play_at(&"impact_flesh", body.chest_position(), -2.0, 0.1)
		_alerted_by(from)
		boss.on_hurt(dmg, null)
		if health <= 0.0:
			die(null, &"chest", &"impact", from)
		return
	if clinched:
		# In the operative's grip: it hurts and he jerks, he goes nowhere.
		health -= damage
		body.flinch(push.normalized(), clampf(push.length() / 2.5, 0.6, 3.0), false)
		if health <= 0.0:
			die(null, &"chest", &"impact", from)
		return
	if tumble.active():
		_knock_tumbling(push, from, damage, morale_loss)
		return
	if jet and jet.flying():
		# In the air the shove goes into his flight; the pack holds him up.
		jet.vel += push
		body.flinch(push.normalized(), clampf(push.length() / 2.5, 0.6, 3.5), false)
		health -= damage
		morale -= morale_loss
		_alerted_by(from)
		if health <= 0.0:
			velocity = push
			die(null, &"chest", &"impact")
		return
	if melee:
		melee.reset()
	if flamer:
		flamer.reset()
	if mg and push.length() > 3.5:
		mg.on_disrupted()
	_knock = Vector3(push.x, 0.0, push.z).limit_length(14.0)
	velocity.y = maxf(velocity.y, minf(push.y, 6.0))
	body.play_stumble()
	body.flinch(push.normalized(), clampf(push.length() / 2.5, 0.6, 3.5), false)
	suppression = minf(suppression + 0.6, 1.0)
	morale -= morale_loss
	_alerted_by(from)
	health -= damage
	if not silent:
		Sfx.play_at(&"body_fall", body.chest_position(), -6.0, 0.1)
		if _pain_cooldown <= 0.0:
			_pain_cooldown = 1.5
			vocal(&"enemy_pain", -3.0)
	if health <= 0.0:
		# Broken by the impact: he goes flying the way he was shoved.
		velocity = Vector3(push.x, maxf(push.y, 2.0), push.z).limit_length(9.0)
		if silent:
			var amb_hit: BallisticHit = BallisticHit.new()
			amb_hit.shooter = from
			amb_hit.direction = push.normalized() if push.length_squared() > 0.001 else Vector3.FORWARD
			amb_hit.point = body.chest_position()
			var info: DamageInfo = DamageInfo.new()
			info.amount = damage
			info.type = DamageInfo.Type.BLADE
			info.source = from
			info.flags = DamageInfo.Flags.AMBUSH
			amb_hit.damage = info
			die(amb_hit, &"chest", &"knife")
		else:
			die(null, &"chest", &"impact", from)


## Shoved while he's off his feet already: it goes into the flight, or, hard
## enough, takes him down again on his way up.
func _knock_tumbling(push: Vector3, from: Node, damage: float, morale_loss: float) -> void:
	morale -= morale_loss
	_alerted_by(from)
	if tumble.is_loose():
		tumble.push(push * 0.8)
	elif push.length() > 3.5:
		send_flying(push * 0.8 + Vector3.UP * 0.8, push.cross(Vector3.UP) * 0.35, from, 0.0, 11.2, 0.9)
	else:
		body.flinch(push.normalized(), clampf(push.length() / 2.5, 0.6, 3.5), false)
	if damage > 0.0:
		struck(damage, from, &"chest")


## Hurt by what hit him, or by what he hit. True if it killed him.
func struck(damage: float, from: Node, zone: StringName) -> bool:
	if not alive or damage <= 0.0:
		return not alive
	health -= damage
	if health <= 0.0:
		health = 0.0
		die(null, zone, &"impact", from)
		return true
	if _pain_cooldown <= 0.0:
		_pain_cooldown = 1.2
		vocal(&"enemy_pain", 0.0, 0.1)
	return false


## Whether a body flying into him can take him off his feet.
func can_topple() -> bool:
	return alive and boss == null and not (held or clinched or engulfed or melee_embedded or nailed or in_scene)


## Off his feet for real (Tumble, docs/design.md §5.7f): `v` m/s, turning at
## `spin` rad/s, both in the world. Whoever sends him says what the walls and
## the floor do to him, on `tumble`, right after.
func send_flying(v: Vector3, spin: Vector3, from: Node, morale_loss: float, gravity: float, stun: float) -> void:
	unnail()
	if melee:
		melee.reset()
	if flamer:
		flamer.reset()
	if mg:
		mg.on_disrupted()
	_release_token()
	_stop()
	_launch_from = from
	suppression = 1.0
	morale -= morale_loss
	_alerted_by(from)
	tumble.fly(v, spin, from, gravity)
	tumble.stun = stun
	if _pain_cooldown <= 0.0:
		_pain_cooldown = 1.2
		vocal(&"enemy_pain", -2.0, 0.1)


## What his body ran into on the last step, alive or dead (EnemyBody).
func on_body_slam(hits: Array[RagdollImpacts.Hit]) -> void:
	# A prop can react to an actual bone contact even when another surface
	# took the hardest hit. Leave the damage and dent decisions to Tumble.
	if not held and not clinched:
		for hit: RagdollImpacts.Hit in hits:
			if hit.collider.has_method(&"on_ragdoll_hit"):
				hit.collider.call(&"on_ragdoll_hit", hit)
	if tumble.is_loose():
		tumble.on_slam(hits)
	else:
		BodySlam.corpse(body, hits)


## His hands go to his face: whatever was in them is on the floor.
func lose_grip() -> void:
	if not has_gun or flamer or mg or body.gun == null:
		return
	if pop_weapon(tumble.by) == null:
		has_gun = false
		body.drop_gun(Vector3.UP * 1.2)


## Too badly hurt to get up: his gun goes, and he's out of the fight.
func drop_out() -> void:
	_release_token()
	if has_gun or body.gun:
		has_gun = false
		if flamer:
			flamer.on_death()
		if body.gun:
			body.drop_gun(Vector3.UP * 0.6)
	morale = 0.0
	if state != State.CRAWL and state != State.SURRENDER:
		state = State.GUT
		_state_time = 0.0
	_break_off()
	_drip_dist = 0.0


## Knocked into the air by a slide (no damage) or a dropkick (blunt impact,
## wall-slam, domino): `v` (m/s, world) sends him up and along; he falls under
## `gravity`, tumbling back up to `tumble_deg` (feet swept out, head toward
## whoever hit him), can't shoot or think while he's up, and needs `stun`
## seconds on the ground after he lands. A kill on impact or in the air sends
## the ragdoll on with his flight (die() uses his velocity). With `domino` he
## flies through other men instead of landing on them, and bowls them over.
func launch(v: Vector3, from: Node, morale_loss: float, gravity: float, tumble_deg: float, stun: float,
		damage: float = 0.0, max_speed: float = 10.0, wall_slam_damage: float = 0.0, domino: DropkickConfig = null) -> void:
	if not alive or held or clinched or melee_embedded or boss:
		return
	unnail()
	var was_winding_up: bool = melee != null and melee.is_winding_up()
	if melee:
		melee.reset()
	if flamer:
		flamer.reset()
	if mg:
		mg.on_disrupted()
	var p_launch: Player = from as Player
	if p_launch and p_launch.snatch_config:
		try_pop_weapon(p_launch, 1.0 if was_winding_up else p_launch.snatch_config.launch_pop_chance)
	if tumble.takes():
		if domino:
			v = tumble.into_the_pack(v, gravity)
		var along: Vector3 = Vector3(v.x, 0.0, v.z)
		var way: Vector3 = along.normalized() if along.length() > 0.05 else -global_basis.z
		Sfx.play_at(&"body_fall", body.chest_position(), -4.0, 0.1)
		# Swept off his feet, his top comes back toward whoever did it, by about
		# `tumble_deg` at the top of the flight. Boots in the chest (`domino`)
		# throw it the other way: over on his back, his legs after him.
		var hang: float = maxf(2.0 * maxf(v.y, 0.5) / maxf(gravity, 1.0), 0.4)
		var over: float = deg_to_rad(tumble_deg) * (-1.1 if domino else 1.3) / hang
		send_flying(along.limit_length(max_speed) + Vector3.UP * v.y, way.cross(Vector3.UP) * over, from, morale_loss, gravity, stun)
		if domino:
			tumble.strike(&"chest", way * along.length() * 0.3)
			tumble.strike(&"spine", way * along.length() * 0.2)
		tumble.wall_least = wall_slam_damage
		tumble.men = domino
		tumble.gentle = damage <= 0.0 and wall_slam_damage <= 0.0
		if damage > 0.0:
			struck(damage, from, &"chest")
		return
	_launch_burst_speed = 0.0
	_launch_land_damage = 0.0
	_launch_spin = 0.0
	_launch_land_crunch = 0.0
	_launch_land_per_mps = 0.0
	_launch_vy_min = minf(v.y, 0.0)
	_launch_down = false
	_launch_down_t = 0.0
	_tumble_pivot = TUMBLE_PIVOT
	var flat: Vector3 = Vector3(v.x, 0.0, v.z)
	var dir: Vector3 = flat.normalized() if flat.length() > 0.05 else -global_basis.z
	if damage > 0.0:
		health -= damage
		if health <= 0.0:
			velocity = Vector3(flat.x, maxf(v.y, 2.5), flat.z).limit_length(max_speed)
			die(null, &"chest", &"impact", from)
			return
	launched = true
	_launch_air = true
	_launch_time = 0.0
	_launch_gravity = maxf(gravity, 1.0)
	_launch_air_time = 2.0 * maxf(v.y, 0.5) / _launch_gravity
	_launch_tumble = deg_to_rad(tumble_deg) * _rng.randf_range(0.85, 1.15)
	_launch_stun = stun
	_launch_from = from
	_launch_wall_damage = wall_slam_damage
	_launch_wall_hit = false
	_launch_domino = domino
	_launch_domino_hit.clear()
	# Other men don't stop him (no standing on heads); _bowl_over() hits them.
	collision_mask = COLLIDE_MASK & ~Ballistics.LAYER_ENEMY if domino else COLLIDE_MASK
	# Top of the body toward -dir: about dir × up, a little skewed so no two
	# launches look the same.
	var axis_world: Vector3 = dir.cross(Vector3.UP).rotated(Vector3.UP, _rng.randf_range(-0.35, 0.35))
	_launch_axis = (global_basis.inverse() * axis_world).normalized()
	_knock = flat.limit_length(max_speed)
	velocity.y = v.y
	_stop()
	body.play_stumble()
	body.flinch(-dir, 3.0, false)
	suppression = 1.0
	morale -= morale_loss
	_alerted_by(from)
	Sfx.play_at(&"body_fall", body.chest_position(), -4.0, 0.1)
	if _pain_cooldown <= 0.0:
		_pain_cooldown = 1.2
		vocal(&"enemy_pain", -2.0, 0.1)


## Flight, landing and getting up after a launch. True while he's out of the fight.
func _update_launch(delta: float) -> bool:
	if not launched:
		return false
	_launch_time += delta
	if _over_rail_left > 0.0:
		_over_rail_left -= delta
		if _over_rail_left <= 0.0:
			collision_mask = COLLIDE_MASK & ~Ballistics.LAYER_ENEMY if _launch_domino else COLLIDE_MASK
	if _launch_down:
		_launch_down_t += delta
	if _launch_air:
		_launch_vy_min = minf(_launch_vy_min, velocity.y)
		if _launch_down:
			# Over on his face: falling forward, faster as he goes.
			var u: float = clampf(_launch_down_t / 0.26, 0.0, 1.0)
			_launch_tilt = -(PI * 0.5 - 0.06) * u * u
		elif not is_zero_approx(_launch_spin):
			_launch_tilt += _launch_spin * delta
		else:
			var f: float = clampf(_launch_time / _launch_air_time, 0.0, 1.0)
			_launch_tilt = _launch_tumble * pow(sin(PI * minf(f * 1.15, 1.0)), 0.6)
		if _launch_domino:
			_bowl_over(_launch_domino)
		if _launch_time > 0.12 and is_on_floor() and velocity.y <= 0.0:
			_launch_air = false
			_launch_time = 0.0
			_launch_domino = null
			alley_by = null
			alley_scale = 1.0
			collision_mask = COLLIDE_MASK
			body.play_stumble()
			Sfx.play_at(&"body_fall", global_position + Vector3.UP * 0.3, -1.0, 0.1)
			launch_landed.emit(self)
			if not _launch_down:
				_launch_tilt = wrapf(_launch_tilt, -PI, PI)
			var fall: float = -_launch_vy_min
			if _launch_land_crunch > 0.0 and fall >= _launch_land_crunch:
				# Tossed high and down on the floor: it breaks him.
				_crunch_on(Vector3.DOWN, fall)
				return true
			if _launch_land_per_mps > 0.0 and fall > 2.0:
				health -= fall * _launch_land_per_mps
				Sfx.play_at(&"impact_flesh", body.chest_position(), 1.0, 0.1)
				if health <= 0.0:
					_crunch_on(Vector3.DOWN, fall)
					return true
			if _launch_land_damage > 0.0:
				# Thrown off a ledge head-first: the fall breaks him.
				health -= _launch_land_damage
				_launch_land_damage = 0.0
				if health <= 0.0:
					Gore.spray(body.chest_position(), Vector3.UP, 1.4, 10)
					Sfx.play_at(&"impact_flesh", body.chest_position(), 3.0, 0.1)
					die(null, &"head", &"impact")
					return true
	elif _launch_down:
		# Face-down until his stun is nearly up, then back on his feet.
		var u: float = clampf(_launch_down_t / 0.26, 0.0, 1.0)
		var hold: float = -(PI * 0.5 - 0.06) * u * u
		var rise: float = clampf((_launch_time - (_launch_stun - 0.55)) / 0.55, 0.0, 1.0)
		_launch_tilt = hold * (1.0 - rise * rise * (3.0 - 2.0 * rise))
		if _launch_time >= _launch_stun:
			_launch_tilt = 0.0
			_launch_down = false
			_tumble_pivot = TUMBLE_PIVOT
			launched = false
	else:
		_launch_tilt = move_toward(_launch_tilt, 0.0, delta * 4.0)
		if _launch_time >= _launch_stun and absf(_launch_tilt) <= 0.0001:
			launched = false
	_apply_tumble()
	return launched


## Domino (docs/design.md §5.7b): flying into another man sends him flying
## the same way (a little spread, like pins), and he can bowl over the next;
## each pass gives up speed, so the chain dies out. Dogs are struck, bosses shoved.
func _bowl_over(cfg: DropkickConfig) -> void:
	var flat: Vector3 = Vector3(_knock.x, 0.0, _knock.z)
	var spd: float = flat.length()
	if spd < cfg.domino_min_speed:
		return
	var me: Vector3 = global_position
	# He tumbles about his hips, legs flailing: a body skimming a man's head still takes him down.
	var hip_y: float = me.y + TUMBLE_PIVOT
	var dir: Vector3 = flat / spd
	for n: Node in get_tree().get_nodes_in_group(&"enemies"):
		if n == self or n in _launch_domino_hit:
			continue
		var other: Enemy = n as Enemy
		var dog: AttackDog = n as AttackDog
		if other == null and dog == null:
			continue
		var n3: Node3D = n as Node3D
		var to: Vector3 = n3.global_position - me
		var rise: float = hip_y - n3.global_position.y
		if rise < -0.2 or rise > (cfg.domino_reach_man if other else cfg.domino_reach_dog):
			continue
		to.y = 0.0
		var dist: float = to.length()
		if dist > cfg.domino_radius:
			continue
		if other and (not other.alive or (other.launched and other._launch_air)):
			continue
		if dog and not dog.alive:
			continue
		_launch_domino_hit.append(n)
		var side: Vector3 = to / dist if dist > 0.05 else dir
		var out: Vector3 = (dir * 0.7 + side * 0.3).normalized()
		var give: float = spd * cfg.domino_transfer
		var dmg: float = 9999.0 if cfg.domino_lethal_speed > 0.0 and spd >= cfg.domino_lethal_speed else cfg.domino_damage
		var at: Vector3 = (body.chest_position() + n3.global_position + Vector3.UP * (1.2 if other else 0.5)) * 0.5
		if other and other.boss:
			other.knock_back(out * give + Vector3.UP * 2.0, _launch_from, minf(dmg, 150.0), cfg.domino_morale_loss)
		elif other:
			other.launch(out * give + Vector3.UP * cfg.domino_up_speed, _launch_from, cfg.domino_morale_loss,
					_launch_gravity, cfg.launch_tumble_deg * cfg.domino_tumble_share, cfg.launch_stun,
					dmg, cfg.launch_max_speed, cfg.wall_slam_damage, cfg)
		else:
			dog.strike(dmg, out * give + Vector3.UP * cfg.domino_up_speed, _launch_from)
		Sfx.play_at(&"impact_flesh", at, 1.0, 0.1)
		Sfx.play_at(&"body_fall", at, 0.0, 0.1)
		Gore.spray(at, out + Vector3.UP * 0.2, 0.8, 4)
		# He loses speed in the collision and carries on through.
		_knock = flat * cfg.domino_keep
		flat = _knock
		spd = flat.length()
		if spd < cfg.domino_min_speed:
			return


## Out of a launch at once, still in the air (a jet trooper relighting his
## pack): no tumble, no stun, his own collision back.
func end_launch() -> void:
	tumble.stop()
	launched = false
	_launch_air = false
	_launch_down = false
	_launch_tilt = 0.0
	_launch_domino = null
	_knock = Vector3.ZERO
	_fall_peak = -INF
	alley_by = null
	collision_mask = COLLIDE_MASK
	_apply_tumble()


func _apply_tumble() -> void:
	if is_zero_approx(_launch_tilt):
		body.transform = Transform3D.IDENTITY
		return
	var b: Basis = Basis(_launch_axis, _launch_tilt)
	var pivot: Vector3 = Vector3.UP * _tumble_pivot
	body.transform = Transform3D(b, pivot - b * pivot)


# ------------------------------------------------------------------ the Clinch (docs/design.md §5.7c)

## How hard he is to take by the collar right now, for an operative at
## `from` (world): his EnemyConfig Brace × the modifiers in `cfg`. Zero in
## the air (anything airborne can be caught) and in the Hatchet Man's chop
## wind-up (the parry-clinch); a boss is unbreakable until he's on one knee.
func brace_against(from: Vector3, cfg: ClinchConfig) -> float:
	if not alive:
		return 0.0
	if boss:
		return 0.0 if boss.is_down() else config.clinch_brace
	if is_unaware() or stun_left > 0.0:
		return 0.0
	if launched and _launch_air:
		return 0.0
	if melee and melee.is_winding_up():
		return 0.0
	var b: float = config.clinch_brace
	b *= cfg.wounded_base + (1.0 - cfg.wounded_base) * clampf(health / maxf(config.health, 1.0), 0.0, 1.0)
	if staggered():
		b *= cfg.staggered_scale
	var to: Vector3 = from - global_position
	to.y = 0.0
	if to.length() > 0.05 and rad_to_deg(global_basis.z.angle_to(to.normalized())) > cfg.behind_deg:
		b *= cfg.behind_scale
	if panicked():
		b *= cfg.panic_scale
	if _brace_cut_left > 0.0:
		b -= _brace_cut
	return maxf(b, 0.0)


## Keep paired actors, scripted flight and anchored hardware intact.
func can_displace() -> bool:
	return alive and not boss and not held and not clinched and not engulfed \
			and not melee_embedded and not nailed and not launched and not tumble.active() \
			and state != State.SURRENDER and not (mg and mg.is_stationary()) \
			and not (jet and jet.phase in [JetBrain.Phase.LOOP, JetBrain.Phase.SPIN])


## Discard motion, fall and trail history belonging to the other position.
func displace(seconds: float) -> void:
	_last_pos = global_position
	_last_drip = global_position
	_fall_peak = -INF
	_knock = Vector3.ZERO
	if jet and jet.flying():
		jet._to_ground()
	disorient(seconds)


## Disables perception and actions without pausing burns or movement physics.
func disorient(seconds: float) -> void:
	if not alive or (boss and (boss.is_down() or boss.phase == BossBrain.Phase.INTRO)):
		return
	stun_left = maxf(stun_left, seconds)
	_aim_off_left = maxf(_aim_off_left, seconds)
	sees_player = false
	sees_drone = false
	_burst_left = 0
	_release_token()
	if mg and mg.team:
		mg.team._stop_burst()
	_stop()
	if melee:
		melee.reset()
	if flamer:
		flamer.reset()
	body.play_stumble()


func interrupt_hardware(seconds: float) -> void:
	disorient(seconds)
	if boss:
		boss.interrupt_hardware()
	if flamer and flamer.pilot_flame:
		flamer.pilot_flame.hide()


func scald(source: Player, push: Vector3, amount: float, ignite_now: bool) -> void:
	if not alive or (boss and (boss.phase == BossBrain.Phase.INTRO or boss.is_down())):
		return
	var hit: BallisticHit = BallisticHit.new()
	hit.shooter = source
	hit.point = body.chest_position()
	hit.direction = push.normalized()
	hit.normal = -hit.direction
	hit.damage = DamageInfo.new()
	hit.damage.type = DamageInfo.Type.FIRE
	hit.damage.amount = amount
	hit.damage.impulse = push.length()
	hit.damage.source = source
	hit.damage.point = hit.point
	hit.damage.zone = &"chest"
	last_hit = hit
	health -= amount
	EventBus.damage_applied.emit(hit.damage, self)
	if boss:
		boss.on_hurt(amount, hit)
	if ignite_now:
		ignite(parts[&"chest"], hit, 3.0, 12.0, 1.0)
	if health <= 0.0:
		velocity = push
		die(hit, &"chest", &"burn")
		return
	knock_back(push, source, 0.0, 0.25)
	disorient(0.8)


## Off balance after a launch, a shove, an interruption or a wound.
func staggered() -> bool:
	return limping or state == State.CRAWL or state == State.GUT or (launched and not _launch_air) or tumble.active() \
			or _knock.length() > 1.0 or _aim_off_left > 0.0


## Burning, in agony, running, cowering or surrendered: no fight left in his arms.
func panicked() -> bool:
	return is_burning() or agony > 0.0 or state == State.FLEE or state == State.COWER \
			or state == State.SURRENDER or state == State.BLIND


## In the air from a launch (thrown, kicked, blown).
func in_air() -> bool:
	return launched and _launch_air


## Taken by the collar (the clutch locks): out of the fight at once, his
## gun clatters to the floor (a Flamer keeps his can: it's what the knife is
## for), and he kicks and claws until he's thrown, dropped or killed. A
## Hatchet Man caught in his wind-up loses the blade (`parried`). False if
## he can't be taken (dead, held, engulfed, a boss).
func clinch_grab(by: Node) -> bool:
	if not alive or clinched or held or engulfed or boss:
		return false
	unnail()
	parried = melee != null and melee.is_winding_up()
	clinched = true
	if jet:
		jet.cut_out()
	tumble.stop()
	if launched:
		launched = false
		_launch_air = false
		_launch_tilt = 0.0
		_launch_domino = null
		collision_mask = COLLIDE_MASK
		_apply_tumble()
	alley_by = null
	_knock = Vector3.ZERO
	velocity = Vector3.ZERO
	if melee:
		melee.reset()
	if flamer:
		flamer.reset()
	if mg:
		mg.on_disrupted()
	_leave_lists()
	_release_token()
	_stop()
	if has_gun and flamer == null:
		if parried:
			pop_weapon(by, true)
		else:
			has_gun = false
			body.drop_gun(Vector3(_rng.randf_range(-0.8, 0.8), 0.1, _rng.randf_range(-0.8, 0.8)), false)
	(get_node(^"Capsule") as CollisionShape3D).disabled = true
	# Hauled back by the neck, up on his toes, his hands at his throat.
	body.set_stance(&"choked")
	body.set_aim(0.0, 0.0, 0.0)
	morale -= 0.3
	suppression = 1.0
	_clinch_thrash = 0.0
	_pain_cooldown = 0.5
	if _rng.randf() < 0.6:
		speak(&"grabbed")
	else:
		vocal(&"death_choke", -2.0, 0.1)
	if squad:
		squad.on_ally_seized(self, by)
	return true


## A scene has him (docs/design.md §5.9): an execution, or he's finishing the
## operative off. Nothing of his own runs until `leave_scene`.
var in_scene: bool = false


## `keep_gun`: he's the one doing the killing.
func enter_scene(keep_gun: bool = false) -> void:
	if in_scene:
		return
	in_scene = true
	if jet:
		jet.cut_out()
	if launched or tumble.active():
		end_launch()
	_knock = Vector3.ZERO
	velocity = Vector3.ZERO
	burn_left = 0.0 if not keep_gun else burn_left
	if melee:
		melee.reset()
	if flamer:
		flamer.reset()
	if mg:
		mg.on_disrupted()
	_release_token()
	_stop()
	_leave_lists()
	(get_node(^"Capsule") as CollisionShape3D).disabled = true
	if not keep_gun and body.gun:
		has_gun = false
		body.drop_gun(-global_basis.z * 0.6 + Vector3.UP * 0.6)
	SmoothMotion.off(self)


## Back on his own feet, if he has any left.
func leave_scene() -> void:
	if not in_scene:
		return
	in_scene = false
	body.set_puppet(false)
	SmoothMotion.on(self)
	reset_physics_interpolation()
	if alive:
		(get_node(^"Capsule") as CollisionShape3D).disabled = false
		_rejoin()


## Where he hangs this tick (the operative puts him there): feet at `at`, facing `yaw`.
func clinch_place(at: Vector3, yaw: float) -> void:
	global_position = at
	face(yaw)


## Let go: back in the fight's lists (if he's alive), his capsule back.
func clinch_release() -> void:
	if not clinched:
		return
	clinched = false
	shield_for = null
	(get_node(^"Capsule") as CollisionShape3D).disabled = false
	velocity = Vector3.ZERO
	if alive:
		_rejoin()


## Thrown out of the grip (the Launch, the Overcharge, the Alley-oop): the
## dropkick's flight with the Clinch's numbers; `domino` makes him bowl men
## over; a wall hit at `burst_speed` or more bursts him; `land_damage` lands
## with him (off a ledge). `damage` is taken now.
func clinch_throw(v: Vector3, by: Node, cfg: ClinchConfig, gravity: float, stun: float,
		domino: DropkickConfig = null, burst_speed: float = 0.0, land_damage: float = 0.0, damage: float = 0.0,
		tumble_deg: float = -1.0, spin_deg: float = 0.0, land_crunch: float = 0.0, land_per_mps: float = 0.0) -> void:
	clinch_release()
	if not alive:
		return
	launch(v, by, cfg.throw_morale_loss, gravity, cfg.throw_tumble_deg if tumble_deg < 0.0 else tumble_deg, stun,
			damage, maxf(cfg.throw_max_speed, v.length()), cfg.wall_slam_damage, domino)
	if tumble.active():
		if not is_zero_approx(spin_deg):
			var way: Vector3 = Vector3(v.x, 0.0, v.z).normalized()
			body.fly(v, way.cross(Vector3.UP) * deg_to_rad(spin_deg) * _rng.randf_range(0.85, 1.15))
		tumble.burst_speed = burst_speed
		tumble.land_damage = land_damage
		tumble.land_crunch = land_crunch
		tumble.land_per_mps = land_per_mps
		return
	_launch_burst_speed = burst_speed
	_launch_land_damage = land_damage
	_launch_spin = deg_to_rad(spin_deg) * _rng.randf_range(0.85, 1.15)
	_launch_land_crunch = land_crunch
	_launch_land_per_mps = land_per_mps


## The Launch off him (A in the Clinch): a boot in the back of his knee, a boot
## on his back, and he's driven face-down `push` m/s along `dir`, hurt
## (`damage`), down for `stun` s. Alive, for the operative to shoot from the air.
func clinch_knock_down(dir: Vector3, by: Node, push: float, damage: float, stun: float) -> void:
	clinch_release()
	if not alive:
		return
	launch(dir * push + Vector3.UP * 0.8, by, 0.5, GRAVITY, 0.0, stun, damage, 10.0)
	if not alive:
		return
	if tumble.active():
		# On his face: the boot between his shoulders, his knees going under him.
		body.fly(dir * push * 0.7 + Vector3.UP * 0.3, Vector3.UP.cross(dir) * 3.4)
		tumble.stun = stun
		vocal(&"enemy_pain", 1.0, 0.1)
		return
	_launch_down = true
	_launch_down_t = 0.0
	_tumble_pivot = 0.12
	vocal(&"enemy_pain", 1.0, 0.1)


## Hurled out of the Clinch (the Throw, the Overcharge, the grenade's kick):
## he flies on `v` (m/s), turning over at `spin` (rad/s, world). What he hits
## decides the rest (Tumble): brick breaks more of him than plaster, the men
## he flies into go down with him, dead from `hurl_lethal_speed`; into a hard
## wall at `burst_speed` or more (the Overcharge) he bursts.
func clinch_hurl(v: Vector3, spin: Vector3, by: Node, cfg: ClinchConfig, burst_speed: float = 0.0) -> void:
	if not clinched or not alive:
		return
	clinch_release()
	alley_by = null
	send_flying(v, spin, by, 0.0, cfg.throw_gravity, cfg.throw_stun)
	tumble.hurled = true
	tumble.burst_speed = burst_speed
	tumble.spared = burst_speed <= 0.0
	tumble.men_lethal = cfg.hurl_lethal_speed
	morale = minf(morale, 0.1)
	if Sfx.claim_death_voice():
		vocal(&"death_scream", 1.0, 0.08)


## True while he's flying out of the Clinch (before he's hit anything).
func is_hurled() -> bool:
	return tumble.hurled and tumble.phase == Tumble.Phase.FLY


## Broken by an impact at `speed` m/s going `dir` (world): a crunch, his blood
## on what he hit, and he's dead. Emits launch_landed (a shell in his vest
## goes off).
func _crunch_on(dir: Vector3, speed: float) -> void:
	if not alive:
		return
	crunches += 1
	var at: Vector3 = body.chest_position()
	var head: Vector3 = body.head_position()
	var n: Vector3 = Vector3.UP
	var contact: Vector3 = Vector3(at.x, global_position.y, at.z)
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var d: Vector3 = dir.normalized() if dir.length() > 0.05 else Vector3.DOWN
	for from: Vector3 in [head, at]:
		var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from - d * 0.35, from + d * 1.3, Ballistics.LAYER_WORLD | Ballistics.LAYER_PROPS)
		var res: Dictionary = space.intersect_ray(q)
		if not res.is_empty():
			n = res["normal"]
			contact = res["position"]
			break
	if n == Vector3.UP:
		var down: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(at, at + Vector3.DOWN * 2.5, Ballistics.LAYER_WORLD | Ballistics.LAYER_PROPS)
		var fl: Dictionary = space.intersect_ray(down)
		if not fl.is_empty():
			contact = fl["position"]
			n = fl["normal"]
	Sfx.play_at(&"clinch_crunch", head, 5.0, 0.06)
	Sfx.play_at(&"body_fall", at, 3.0, 0.1)
	Gore.spray(head, n + Vector3.UP * 0.3, 1.5, 12)
	Gore.splat(contact + n * 0.02, n, clampf(speed / 11.0, 0.5, 1.0))
	var p: Player = get_tree().get_first_node_in_group(&"player") as Player
	if p and p.global_position.distance_to(at) < 9.0:
		p.add_shake(0.35 * (1.0 - p.global_position.distance_to(at) / 9.0))
	launch_landed.emit(self)
	if not alive:
		return
	health = 0.0
	morale = 0.0
	if body.hitboxes.has(&"neck"):
		body.add_wound(&"neck", body.hitboxes[&"neck"].global_position, 0.03, false)
	if mouth:
		Sfx.cut_voice(mouth)
	die(null, &"head", &"impact")


## R3 in the Clinch: the KB-1 into his neck. A quiet kill: no cry, no shot
## for anyone to hear; only men who see him drop know.
func knife_kill(by: Node) -> void:
	if not alive:
		return
	health = 0.0
	morale = 0.0
	if body.hitboxes.has(&"neck"):
		body.add_wound(&"neck", body.hitboxes[&"neck"].global_position, 0.022, false)
	_bleeders.append(Bleeder.new(&"head"))
	die(null, &"neck", &"knife", by)
	_launch_from = by


## A body thrown out of the Clinch (killed in the grip, a flayed corpse):
## the ragdoll flies, knocks down whoever it hits (lethal at 13 m/s).
func throw_corpse(v: Vector3, by: Node) -> void:
	body.hold_awake = false
	body.fling(v)
	tumble.carry(by)
	set_physics_process(true)


## Dropped at the operative's feet (the hold ran out): dazed, out for `stun` s.
func clinch_drop(away: Vector3, by: Node, stun: float) -> void:
	clinch_release()
	if not alive:
		return
	launch(away * 0.6 + Vector3.UP * 1.2, by, 0.1, GRAVITY, 35.0, stun)


## The Collar Check: a stiff-arm on a man too braced to take. His gun goes
## off-line, he staggers back, and his Brace drops for a moment (the next RB
## may clinch him). Also has a high chance to knock his weapon spinning into
## the air for an immediate RB Snatch (docs/design.md §5.7d).
func collar_check(dir: Vector3, by: Node, cfg: ClinchConfig) -> void:
	if not alive:
		return
	var was_staggered: bool = staggered()
	_aim_off_left = cfg.check_aim_off
	_brace_cut = cfg.check_brace_cut
	_brace_cut_left = cfg.check_brace_time
	_burst_left = 0
	_shot_timer = maxf(_shot_timer, cfg.check_aim_off)
	if boss:
		body.flinch(dir, 1.2, false)
		Sfx.play_at(&"impact_flesh", body.chest_position(), -2.0, 0.1)
		return
	var p_cc: Player = by as Player
	if p_cc and p_cc.snatch_config:
		var chance: float = 1.0 if (arm_hurt or was_staggered) else p_cc.snatch_config.collar_check_pop_chance
		try_pop_weapon(p_cc, chance)
	knock_back(dir * cfg.check_push + Vector3.UP * 0.4, by, 0.0, 0.12)


# ------------------------------------------------------------------ Snatch disarm & melee embed (§5.7d)

## Rolls `chance` (0..1) to knock this enemy's weapon spinning into the air for RB Snatch.
func try_pop_weapon(by: Node, chance: float) -> SnatchableWeapon:
	if chance <= 0.0 or not has_gun or body == null or body.gun == null or flamer != null or mg != null or boss != null:
		return null
	if chance < 1.0 and _rng.randf() >= chance:
		return null
	return pop_weapon(by, false)


## Launches this enemy's weapon spinning upward into a catchable airborne arc.
## Returns the spawned SnatchableWeapon, or null if he had no snatchable weapon.
func pop_weapon(by: Node, _force: bool = false) -> SnatchableWeapon:
	if body == null or body.gun == null or flamer != null or mg != null or boss != null:
		return null
	if not SnatchableWeapon.is_melee_id(body.weapon_id) and not PlayerSnatch.is_supported(body.weapon_id):
		return null
	var p: Player = by as Player
	if p == null and squad:
		p = squad.player()
	var s_cfg: SnatchConfig = p.snatch_config if (p and p.snatch_config) else preload("res://data/player/snatch_default.tres")
	var at: Vector3 = body.gun.global_position
	var toward: Vector3 = Vector3.ZERO
	if p and not p.piloting:  # a machine's pilot can't catch it: it'd only fly in his eye
		var flat: Vector3 = p.global_position - at
		flat.y = 0.0
		if flat.length() > 0.25:
			toward = flat.normalized() * s_cfg.pop_toward_player
	var side: Vector3 = Vector3(_rng.randf_range(-0.65, 0.65), 0.0, _rng.randf_range(-0.65, 0.65))
	var vel: Vector3 = Vector3.UP * s_cfg.pop_up_speed + toward + side
	has_gun = false
	var sw: SnatchableWeapon = body.drop_gun(vel, true, s_cfg) as SnatchableWeapon
	if sw == null:
		return null
	Sfx.play_at(&"snatch_pop", at, 1.0, 0.1)
	if alive and not clinched and not melee_embedded and not nailed and not launched and not tumble.active() and not passive:
		morale -= 0.28
		if morale < 0.45 and p and global_position.distance_to(p.global_position) < 16.0:
			_enter(State.SURRENDER)
		else:
			_enter(State.FLEE)
	if alive:
		_callout(&"snatch_disarm", false, 0 if _rng.randf() < 0.5 else 2)
	return sw


## True if a Fire Axe / Cleaver power strike can sink into this enemy for the LT wrench/rip finisher.
func can_be_melee_embedded() -> bool:
	return alive and not clinched and not held and not engulfed and not melee_embedded and boss == null


## Locks the enemy in place with an axe/cleaver sunk into his shoulder or ribcage.
func melee_embed_lock(by: Node, _hit_at: Vector3, _zone: StringName) -> void:
	if not can_be_melee_embedded():
		return
	unnail()
	melee_embedded = true
	if jet:
		jet.cut_out()
	tumble.stop()
	if launched:
		launched = false
		_launch_air = false
		_launch_tilt = 0.0
		_launch_domino = null
		collision_mask = COLLIDE_MASK
		_apply_tumble()
	_knock = Vector3.ZERO
	velocity = Vector3.ZERO
	if melee:
		melee.reset()
	if flamer:
		flamer.reset()
	if mg:
		mg.on_disrupted()
	_release_token()
	_stop()
	if has_gun and flamer == null:
		pop_weapon(by, false)
	(get_node(^"Capsule") as CollisionShape3D).disabled = true
	body.set_stance(&"gut")
	body.set_aim(0.0, 0.0, 0.0)
	_embed_thrash = 0.0
	_pain_cooldown = 0.0
	vocal(&"death_choke", 1.5, 0.1)


func melee_embed_place(at: Vector3, yaw: float) -> void:
	global_position = at
	face(yaw)


func melee_embed_release() -> void:
	if not melee_embedded:
		return
	melee_embedded = false
	(get_node(^"Capsule") as CollisionShape3D).disabled = false
	velocity = Vector3.ZERO


func _update_melee_embedded(delta: float) -> void:
	_update_bleeders(delta)
	_update_burn(delta)
	if not alive:
		return
	_embed_thrash -= delta
	if _embed_thrash <= 0.0:
		_embed_thrash = _rng.randf_range(0.09, 0.19)
		var dir: Vector3 = Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-0.3, 0.5), _rng.randf_range(-1, 1)).normalized()
		body.flinch(dir, _rng.randf_range(1.2, 2.3), _rng.randf() < 0.35)
	_pain_cooldown -= delta
	if _pain_cooldown <= 0.0:
		_pain_cooldown = _rng.randf_range(0.55, 1.0)
		vocal(&"death_choke" if _rng.randf() < 0.5 else &"enemy_pain", 1.0, 0.14)
	body.set_motion(Vector3.ZERO)


## Held: kicking and clawing at the hand on his collar. Bleeding, burning and
## a Flamer's can (the cook-off) keep running.
func _update_clinched(delta: float) -> void:
	_update_bleeders(delta)
	_update_burn(delta)
	if not alive:
		return
	if flamer:
		flamer.tick(delta)
		if not alive:
			return
	if bleed_dps > 0.0:
		health -= bleed_dps * delta
		if health <= 0.0:
			_bleed_out()
			return
	_clinch_thrash -= delta
	if _clinch_thrash <= 0.0:
		_clinch_thrash = _rng.randf_range(0.12, 0.26)
		var dir: Vector3 = Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-0.2, 0.6), _rng.randf_range(-1, 1)).normalized()
		body.flinch(dir, _rng.randf_range(0.9, 1.8), _rng.randf() < 0.3)
	_pain_cooldown -= delta
	if _pain_cooldown <= 0.0:
		_pain_cooldown = _rng.randf_range(0.9, 1.7)
		vocal(&"enemy_pain", -1.0, 0.15)
	body.set_motion(Vector3.ZERO)


## Flying into the hotel's glass (thrown out of the Clinch, kicked, blown):
## the panes burst and he goes on through (a balustrade: over its handrail,
## into the atrium). True if he did.
func _through_glass(pre_knock: Vector3, pre_velocity: Vector3) -> bool:
	var broke: bool = false
	var over_rail: bool = false
	var dir: Vector3 = pre_knock.normalized() if pre_knock.length() > 0.1 else pre_velocity.normalized()
	for i: int in get_slide_collision_count():
		var c: KinematicCollision3D = get_slide_collision(i)
		var pane: GlassPanes.Pane = c.get_collider() as GlassPanes.Pane
		if pane and pane.panes:
			pane.panes.shatter(pane.index, dir, c.get_position())
			broke = true
		elif pre_knock.length() > 4.5 and absf(c.get_normal().y) < 0.4:
			# The handrail over a glass balustrade: the glass under it goes, and he goes over.
			for g: Node in get_tree().get_nodes_in_group(&"glass_panes"):
				var gp: GlassPanes = g as GlassPanes
				for k: int in gp.panes_near(c.get_position(), 0.9):
					gp.shatter(k, dir, c.get_position())
					broke = true
					over_rail = true
	if over_rail:
		# Over the rail: he clears it (no world for a moment), then falls into the atrium.
		global_position.y += 0.35
		pre_velocity.y = maxf(pre_velocity.y, 2.5)
		_over_rail_left = 0.22
		collision_mask = COLLIDE_MASK & ~(Ballistics.LAYER_WORLD | Ballistics.LAYER_ENEMY)
	if broke:
		_knock = pre_knock
		velocity = pre_velocity
		global_position += Vector3(pre_velocity.x, 0.0, pre_velocity.z) * get_physics_process_delta_time()
	return broke


## Seized by the mesh arm: he goes limp in its grip (a ragdoll, still
## alive), drops his gun and leaves the fight. Returns false if he can't be
## taken (dead, already held).
func seize(by: Node) -> bool:
	if not alive or held or boss:
		return false
	unnail()
	held = true
	tumble.give_up_body()
	if jet:
		jet.cut_out()
	if melee:
		melee.reset()
	if flamer:
		flamer.reset()
	if mg:
		mg.on_disrupted()
	_leave_lists()
	_release_token()
	_stop()
	if has_gun:
		has_gun = false
		body.drop_gun(Vector3.UP * 1.5)
	(get_node(^"Capsule") as CollisionShape3D).disabled = true
	velocity = Vector3.ZERO
	body.hold_awake = true
	body.ragdoll(Vector3.ZERO, body.chest_position(), &"chest")
	morale = 0.0
	_pain_cooldown = 0.9
	if _rng.randf() < 0.65:
		speak(&"grabbed")
	else:
		vocal(&"death_scream", -3.0)
	if squad:
		squad.on_ally_seized(self, by)
	return true


## Let go by the mesh arm with `throw_velocity` (zero: dropped). He flies,
## knocks down whoever he hits, and dies where he lands.
func release(throw_velocity: Vector3, by: Node) -> void:
	if not held:
		return
	held = false
	body.hold_awake = false
	set_physics_process(true)
	if not alive:
		body.fling(throw_velocity)
		tumble.carry(by)
		return
	var way: Vector3 = Vector3(throw_velocity.x, 0.0, throw_velocity.z)
	send_flying(throw_velocity, way.cross(Vector3.UP) * 0.5, by, 0.0, 9.8, 1.0)
	tumble.doomed = true
	tumble.men_lethal = 13.0


## The HV-3's harvesters are on him (docs/design.md §3.4e): he's out of the
## fight at once (the gun goes, no more thinking or shooting), and stands
## there clawing at himself and screaming while they strip him. The swarm
## kills him when it's done (swarm_kill). Returns false if he can't be taken
## (dead, held, already engulfed, a boss).
func engulf(by: Node) -> bool:
	if not alive or engulfed or held or boss:
		return false
	unnail()
	engulfed = true
	tumble.stop()
	if melee:
		melee.reset()
	if mg:
		mg.on_disrupted()
	_leave_lists()
	_release_token()
	_stop()
	velocity = Vector3.ZERO
	agony = 0.0
	burn_left = 0.0
	if has_gun:
		has_gun = false
		body.drop_gun(Vector3(_rng.randf_range(-1.0, 1.0), 1.4, _rng.randf_range(-1.0, 1.0)))
	body.set_stance(&"cower")
	morale = 0.0
	_engulf_thrash = 0.0
	_engulf_cry = 0.45
	if Sfx.claim_death_voice():
		vocal(&"death_scream", 3.0, 0.08)
	else:
		vocal(&"enemy_pain", 2.0, 0.15)
	if squad:
		squad.on_ally_seized(self, by)
	return true


## Engulfed: he claws at the swarm and lurches, screaming, on the spot.
func _update_engulfed(delta: float) -> void:
	_engulf_thrash -= delta
	if _engulf_thrash <= 0.0:
		_engulf_thrash = _rng.randf_range(0.07, 0.16)
		var dir: Vector3 = Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-0.3, 0.5), _rng.randf_range(-1, 1)).normalized()
		body.flinch(dir, _rng.randf_range(1.6, 3.0), _rng.randf() < 0.45)
		if _rng.randf() < 0.12:
			body.play_stumble()
	_engulf_cry -= delta
	if _engulf_cry <= 0.0:
		_engulf_cry = _rng.randf_range(0.5, 0.8)
		if Sfx.claim_death_voice():
			vocal(&"death_scream", 2.0, 0.12)
		else:
			vocal(&"enemy_pain", 1.0, 0.2)
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
		move_and_slide()


## The swarm has finished with him: he drops, flayed.
func swarm_kill(hit: BallisticHit) -> void:
	if not alive:
		return
	engulfed = false
	health = 0.0
	die(hit, &"chest", &"swarm")
	if hit:
		EventBus.target_hit.emit(&"kill", hit)


## A round hit a plate in the carrier (stopped or not: Ballistics decided).
func on_plate_hit(_plate: Node, hit: BallisticHit) -> void:
	if not alive or (boss and (boss.is_down() or boss.phase == BossBrain.Phase.INTRO)):
		return
	body.flinch(hit.direction, clampf(hit.damage.impulse / 2.5, 0.4, 2.5), false)
	if hit.result == BallisticHit.Result.STOPPED:
		# Blunt trauma through the plate.
		health -= hit.damage.amount * config.armor_blunt
		suppression = minf(suppression + 0.3, 1.0)
		_alerted_by(hit.shooter)
		if hit.energy_in > 1500.0 and _rng.randf() < 0.6:
			body.play_stumble()
		if boss:
			boss.on_hurt(hit.damage.amount * config.armor_blunt, hit)
		if health <= 0.0:
			die(hit, &"chest")
			EventBus.target_hit.emit(&"kill", hit)
			return
		EventBus.target_hit.emit(&"armor", hit)


## Precision shot hit a Triad Flamer's aerosol can (AerosolCan weak point).
func on_can_hit(_can: Node, hit: BallisticHit) -> void:
	if flamer:
		flamer.on_can_hit(hit)


func on_part_burn(part: HitboxPart, hit: BallisticHit) -> void:
	if not alive:
		return
	if burn_left <= 0.0:
		Fx.burn_at(part, hit.point, hit.normal, hit.weapon.burn_time, true)
		if _rng.randf() < 0.6:
			speak(&"burning")
		elif Sfx.claim_death_voice():
			vocal(&"death_scream", -2.0)
	burn_left = maxf(burn_left, hit.weapon.burn_time)
	burn_dps = maxf(burn_dps, hit.weapon.burn_dps)
	last_hit = hit
	_alerted_by(hit.shooter)
	morale -= 0.05


func is_burning() -> bool:
	return burn_left > 0.0


func on_near_miss(shooter: Node, weapon: WeaponData, distance: float, point: Vector3) -> void:
	if not alive or shooter == self or (shooter != null and shooter.is_in_group(&"triad")):
		return
	if flamer and has_gun and not flamer.can_detonated and point.distance_to(flamer.can_world_position()) < 0.5:
		_callout(&"flamer_can_panic", false, 0)
	var k: float = (1.0 - distance / Ballistics.NEAR_MISS_RADIUS) * clampf(weapon.muzzle_energy() / 1500.0, 0.3, 2.0)
	var before: float = suppression
	suppression = minf(suppression + k * 0.35 * (1.0 - config.suppression_resist), 1.0)
	_alerted_by(shooter)
	if before < 0.55 and suppression >= 0.55 and state == State.COMBAT:
		_callout(&"pinned")


func _alerted_by(shooter: Node) -> void:
	var p: Player = squad.player() if squad else null
	if shooter is HunterKiller and (shooter as HunterKiller).hacked:
		last_known = (shooter as HunterKiller).global_position
	elif p and (shooter == p or shooter == null):
		last_known = p.global_position
	awareness = 1.0
	if (state == State.IDLE or state == State.ALERT) and not passive:
		_enter(State.COMBAT)


func _record_injury(zone: StringName, part: HitboxPart, hit: BallisticHit) -> void:
	var through := hit.result == BallisticHit.Result.PENETRATED
	var shard: ShardData = hit.weapon.shard if hit.weapon else null
	var mask := hit.tissues
	injured_tissues |= mask
	var rate := WoundTrack.bleed_rate(injured_tissues, Gore.config)
	if through:
		rate = maxf(rate, minf(bleed_dps + 1.5, 6.0))
	if shard:
		# Every slit stays open, and they add up.
		rate = maxf(rate, minf(bleed_dps + shard.bleed_per_cut, shard.bleed_max))
	if rate > bleed_dps:
		bleed_dps = rate
		_bleed_zone = zone
		_bleed_hit = hit
		_bleed_at = part.to_local(hit.exit_point if through else hit.point)
		_bleed_cut = &""
	if mask & WoundTrack.LUNGS:
		body.injury_pose().breath_side = 1.0 if mask & WoundTrack.Tissue.LEFT_LUNG else -1.0
	var most := Gore.is_maximum()
	var vessel := (mask & WoundTrack.VASCULAR) != 0
	if not Gore.is_on() or not (vessel or (most and hit.damage.type == DamageInfo.Type.BALLISTIC \
			and hit.deposited() >= Gore.config.spurt_min_j)):
		return
	# At most one pressure source per hitbox. A later cut supersedes it, a
	# vessel supersedes an ordinary wound, and a new wound the last one.
	var oldest: Bleeder = null
	var minors: int = 0
	for i: int in range(_bleeders.size() - 1, -1, -1):
		var prior := _bleeders[i]
		if prior.zone == zone:
			if not prior.minor:
				return
			_bleeders.remove_at(i)
		elif prior.minor:
			minors += 1
			if oldest == null or prior.age > oldest.age:
				oldest = prior
	var b := Bleeder.new(&"")
	b.zone = zone
	if vessel:
		b.strength = 0.53 if mask & WoundTrack.Tissue.ARTERY else 0.39
		if most:
			b.strength *= 1.6
	else:
		if Gore.config.spurt_wounds <= 0:
			return
		if minors >= Gore.config.spurt_wounds:
			_bleeders.erase(oldest)
		b.minor = true
		b.time = Gore.config.spurt_time
		b.strength = clampf(0.3 + hit.deposited() * 0.0004, 0.3, 0.62)
		if shard:
			b.strength = shard.spurt
			b.time = shard.spurt_time
	b.local_point = part.to_local(hit.exit_point if through else hit.point)
	var axis := hit.direction if through else -hit.direction
	var normal := hit.exit_normal if through else hit.normal
	b.local_dir = (part.global_basis.inverse() * (axis + normal * 0.6)).normalized()
	_bleeders.append(b)


func _react(zone: StringName, dmg: float, hit: BallisticHit) -> void:
	# A sever, a spinal hit or a failed knee takes precedence over disarm,
	# morale and wound clips, including later pellets of the same volley.
	if state == State.CRAWL:
		if hit.tissues & WoundTrack.Tissue.SPINE and hit.deposited() >= Gore.config.support_loss_j:
			body.injury_pose().spinal = true
		return
	if hit.tissues & WoundTrack.Tissue.SPINE and hit.deposited() >= Gore.config.support_loss_j:
		body.injury_pose().spinal = true
		_collapse()
		return
	var leg_hits: int = 0
	for z: StringName in LEG_ZONES:
		if zone_damage.get(z, 0.0) > config.limb_cripple:
			leg_hits += 1
	if zone in LEG_ZONES:
		var pose := body.injury_pose()
		var knee := (hit.tissues & WoundTrack.Tissue.KNEE) != 0
		if knee or not limping or zone_damage[zone] > config.limb_cripple:
			pose.leg_side = 1.0 if zone.begins_with("l_") else -1.0
		if (knee and hit.deposited() >= Gore.config.support_loss_j) or leg_hits >= 2 \
				or (leg_hits == 1 and health < config.health * 0.45):
			_collapse()
			return
		if knee or leg_hits == 1:
			limping = true
			pose.limping = true
		body.play_stumble()
	elif arm_lost:
		return
	elif zone in ARM_ZONES:
		body.injury_pose().arm_side = 1.0 if zone.begins_with("l_") else -1.0
		arm_hurt = arm_hurt or zone_damage.get(zone, 0.0) > config.limb_cripple * 0.6
		var drop: float = {&"r_hand": 0.8, &"l_hand": 0.55, &"r_forearm": 0.5, &"l_forearm": 0.35}.get(zone, 0.15)
		if has_gun and _rng.randf() < drop:
			if flamer:
				has_gun = false
				flamer.on_death()
				body.drop_gun(hit.direction * 2.0 + Vector3.UP)
			elif mg:
				if mg.is_gun_on_emplacement():
					mg.on_disrupted()
				else:
					has_gun = false
					mg.on_disrupted()
					var dropped_mg: RigidBody3D = body.drop_gun(hit.direction * 2.0 + Vector3.UP)
					if mg.team and not mg.is_gunner_role and dropped_mg:
						mg.team.dropped_ammo_body = dropped_mg
			elif pop_weapon(hit.shooter, true) == null:
				has_gun = false
				body.drop_gun(hit.direction * 2.0 + Vector3.UP)
			morale -= 0.25
			if morale < 0.45 and squad and squad.player() and global_position.distance_to(squad.player().global_position) < 18.0:
				_enter(State.SURRENDER)
			else:
				_enter(State.FLEE)
			return
	elif hit.tissues & WoundTrack.ABDOMEN or ((zone == &"stomach" or zone == &"pelvis") and dmg > 20.0 and health < config.health * 0.7):
		_enter(State.GUT)
		return
	elif hit.tissues & (WoundTrack.LUNGS | WoundTrack.Tissue.HEART):
		body.play_stumble()
		_shot_timer = maxf(_shot_timer, 0.7)
		if _pain_cooldown <= 0.0:
			_pain_cooldown = 2.0
			vocal(&"death_choke", -5.0)
		return
	elif dmg > 35.0 and _rng.randf() < 0.5:
		body.play_stumble()
		var p_r: Player = hit.shooter as Player
		if p_r and p_r.snatch_config:
			try_pop_weapon(p_r, p_r.snatch_config.stagger_pop_chance)
	if _pain_cooldown <= 0.0:
		_pain_cooldown = 2.0
		vocal(&"enemy_pain", -4.0)


## Stop fighting immediately. Sink on the bad knee before blending to prone.
func _collapse() -> void:
	if state == State.CRAWL:
		return
	_buckle_left = Gore.config.buckling_time
	_enter(State.CRAWL)
	_pain_cooldown = 2.0
	speak(&"legs")


func _update_trauma(delta: float) -> void:
	if _buckle_left > 0.0:
		_buckle_left = maxf(0.0, _buckle_left - delta)
		body.injury_pose().buckle = smoothstep(0.0, 1.0, 1.0 - _buckle_left / Gore.config.buckling_time)
		if _buckle_left <= 0.0:
			body.set_stance(&"crawl")
	if not arm_lost or state == State.CRAWL or agony > 0.0:
		return
	_panic_left -= delta
	_panic_turn -= delta
	if _panic_left <= 0.0:
		_enter(State.CRAWL)
		return
	if _panic_turn <= 0.0:
		_panic_turn = _rng.randf_range(0.52, 1.05)
		if not passive:
			_pick_flee_point()
		body.flinch(global_basis.x * body.injury_pose().arm_side, 0.57, false)
	if _pain_cooldown <= 0.0:
		_pain_cooldown = _rng.randf_range(1.6, 2.5)
		if Sfx.claim_death_voice():
			vocal(&"death_scream", -1.0, 0.1)
		else:
			speak(&"cower", 1)


## Maximum gore: takes the body apart at the cut nearest the hit when the
## volley is violent enough there, or enough has added up (GoreConfig).
## Returns whether something came off.
func _try_sever(zone: StringName, hit: BallisticHit) -> bool:
	if not Gore.is_maximum() or body.gibbed or zone in Dismemberment.TORSO or (boss and not boss.executed):
		return false
	var cfg: GoreConfig = Gore.config
	if hit.weapon and hit.weapon.shard:
		return _slice(hit.weapon.shard, zone, hit)
	var type: DamageInfo.Type = hit.damage.type if hit.damage else DamageInfo.Type.BALLISTIC
	var pick: Array = Dismemberment.nearest_cut(cfg, zone, hit.point, body.cut_points(zone), body.severed)
	var seg: StringName = pick[0]
	if seg == &"":
		return false
	var again: bool = hit.shot_id != 0 and _cut_shot.get(seg, 0) == hit.shot_id
	_cut_shot[seg] = hit.shot_id
	var v: float = Dismemberment.violence(cfg, hit.deposited(), 0.0 if again else hit.energy_in, type)
	var reach: float = pick[1]
	var share: float = v * reach
	_cut_volley[seg] = _cut_volley.get(seg, 0.0) + share
	# What the round left in the piece (not what it carried on through).
	_cut_left[seg] = _cut_left.get(seg, 0.0) + Dismemberment.violence(cfg, hit.deposited(), 0.0, type) * reach
	if Dismemberment.adds_up(cfg, seg, share):
		_cut_total[seg] = _cut_total.get(seg, 0.0) + share
	var volley: float = _cut_volley[seg]
	var so_far: float = _cut_total.get(seg, 0.0)
	var result: Dismemberment.Outcome = Dismemberment.outcome(cfg, seg, volley, so_far, _cut_left[seg], zone == &"head")
	if result == Dismemberment.Outcome.NONE:
		return false
	var destroy: bool = result == Dismemberment.Outcome.PULP
	var speed: float = Dismemberment.fling_speed(cfg, volley)
	var v_out: Vector3 = hit.direction * speed + Vector3.UP * minf(1.5 + speed * 0.15, 3.0)
	return sever(seg, v_out, destroy, hit, zone)


## A splinter near a joint: enough of them and it comes away clean. Energy has
## nothing to do with it, so nothing is ever broken up.
func _slice(shard: ShardData, zone: StringName, hit: BallisticHit) -> bool:
	var pick: Array = Dismemberment.nearest_cut(Gore.config, zone, hit.point, body.cut_points(zone), body.severed)
	var seg: StringName = pick[0]
	var near: float = pick[1]
	if seg == &"" or near < shard.joint_share:
		return false
	_slices[seg] = _slices.get(seg, 0) + 1
	if _slices[seg] < shard.cuts_to_sever(seg):
		return false
	return sever(seg, hit.direction * shard.part_speed + Vector3.UP * 1.5, false, hit, zone)


## Cuts `seg` off (and what's on it) and makes the man react. Also used by
## blasts. Returns whether it came off.
func sever(seg: StringName, velocity_out: Vector3, destroy: bool, hit: BallisticHit = null, zone: StringName = &"chest",
		cauterize: bool = false) -> bool:
	if boss and not boss.executed:
		return false
	var group: Array[StringName] = body.attached(seg)
	if not body.sever(seg, velocity_out, destroy, cauterize):
		return false
	if flamer:
		flamer.on_sever(group)
	if mg:
		mg.on_sever(group)
	# Cutting above an earlier wound must not leave it pumping from midair.
	for i: int in range(_bleeders.size() - 1, -1, -1):
		var b := _bleeders[i]
		# attached() only contains pieces still present. Walk the old
		# wound's parents as well, including already severed descendants.
		var ancestor := b.part
		while ancestor != &"" and ancestor != seg:
			ancestor = EnemyBody.SEGMENTS[ancestor][2]
		if b.zone != &"":
			var source := body.hitboxes[b.zone]
			# Upper arms and thighs keep a proximal hitbox. A wound below
			# the cut can no longer emit blood from the attached body.
			if source.collision_layer == 0 or (source.get_meta(&"bone") == EnemyBody.SEGMENTS[seg][3] \
					and b.local_point.y >= source.to_local(body.cut_point(seg)).y):
				_bleeders.remove_at(i)
		elif ancestor == seg:
			if _bleed_cut == b.part:
				_bleed_cut = seg
			_bleeders.remove_at(i)
	if not cauterize:
		_bleeders.append(Bleeder.new(seg))
	set_physics_process(true)
	Sfx.play_at(&"gore_sever", body.cut_point(seg), 0.0, 0.1)
	if not alive:
		return true
	if seg == &"head":
		health = 0.0
		die(hit, zone)
		if hit:
			EventBus.target_hit.emit(&"kill", hit)
		return true
	morale = 0.0
	if seg.begins_with("thigh") or seg.begins_with("shin"):
		body.injury_pose().leg_side = 1.0 if seg.ends_with("_L") else -1.0
		_collapse()
	else:
		arm_lost = true
		arm_hurt = true
		var pose := body.injury_pose()
		pose.arm_side = 1.0 if seg.ends_with("_L") else -1.0
		pose.cut = seg
		pose.both_hands = body.is_severed(&"hand_L") and body.is_severed(&"hand_R")
		has_gun = false
		if flamer:
			flamer.on_death()
		if body.gun:
			body.drop_gun(velocity_out * 0.3 + Vector3.UP)
		if jet:
			jet.cut_out()
		_panic_left = Gore.config.panic_run_time * _rng.randf_range(0.8, 1.2)
		_pain_cooldown = 1.35
		_enter(State.FLEE)
		if state == State.FLEE:
			body.set_stance(&"flee")
			_break_off()
		speak(&"limb_off")
	if not cauterize:
		var rate := 14.0 if seg.begins_with("upper_arm") or seg.begins_with("thigh") else 9.0
		if rate >= bleed_dps:
			_bleed_cut = seg
			_bleed_hit = hit
			_bleed_zone = zone
			bleed_dps = rate
	return true


# ------------------------------------------------------------------ arrows (docs/design.md §4.19)

## The segment that takes each zone with it when it's cut off.
const ZONE_SEGMENT: Dictionary[StringName, StringName] = {
	&"head": &"head", &"neck": &"head",
	&"l_upper_arm": &"upper_arm_L", &"l_forearm": &"forearm_L", &"l_hand": &"hand_L",
	&"r_upper_arm": &"upper_arm_R", &"r_forearm": &"forearm_R", &"r_hand": &"hand_R",
	&"l_thigh": &"thigh_L", &"l_shin": &"shin_L", &"l_foot": &"shin_L",
	&"r_thigh": &"thigh_R", &"r_shin": &"shin_R", &"r_foot": &"shin_R",
}


func zone_severed(zone: StringName) -> bool:
	return ZONE_SEGMENT.has(zone) and body.severed.has(ZONE_SEGMENT[zone])


## One went in and stayed in.
func arrow_stood(a: ArrowFlight.Arrow, hit: BallisticHit, power: float, dir: Vector3) -> void:
	if boss or not alive:
		return
	if arrows == null:
		arrows = ArrowWounds.new(self)
	arrows.stood(a, hit, power, dir)


## One went through him and on.
func arrow_passed(a: ArrowFlight.Arrow, _hit: BallisticHit) -> void:
	if not boss:
		bleed_dps += a.head.bleed_dps * 0.6


## Called home, broken off, or left behind in the wall.
func arrow_gone(a: ArrowFlight.Arrow) -> void:
	if arrows:
		arrows.gone(a)


## The head tore a hand or a forearm off on its way out.
func arrow_tears_off(zone: StringName, hit: BallisticHit) -> void:
	sever(ZONE_SEGMENT[zone], hit.direction * 6.0 + Vector3.UP * 2.0, false, hit, zone)


## Nailed up: he drops what he's holding and stays where he is.
func nail_down(by: Node) -> void:
	nailed = true
	tumble.stop()
	if jet:
		jet.cut_out()
	_knock = Vector3.ZERO
	velocity = Vector3.ZERO
	if melee:
		melee.reset()
	if flamer:
		flamer.reset()
	if mg:
		mg.on_disrupted()
	_release_token()
	_stop()
	if has_gun and flamer == null:
		pop_weapon(by, false)
	(get_node(^"Capsule") as CollisionShape3D).disabled = true
	body.set_stance(&"gut")
	body.set_aim(0.0, 0.0, 0.0)
	morale = minf(morale, 0.1)
	vocal(&"death_scream", 2.0, 0.08)


func nail_up() -> void:
	if not nailed:
		return
	nailed = false
	(get_node(^"Capsule") as CollisionShape3D).disabled = false
	velocity = Vector3.ZERO


func unnail() -> void:
	if arrows:
		arrows.free_nail()


## Pulled himself off the wall.
func tore_free(damage: float) -> void:
	health -= damage
	_pain_cooldown = 1.2
	vocal(&"death_scream", 1.0, 0.1)
	if health <= 0.0:
		die(null, &"chest", &"bleed")
		return
	body.play_stumble()
	if state != State.CRAWL:
		_enter(State.FLEE)


func _update_nailed(delta: float) -> void:
	_update_bleeders(delta)
	_update_burn(delta)
	if not alive:
		return
	if flamer:
		flamer.tick(delta)
		if not alive:
			return
	health -= bleed_dps * delta
	if health <= 0.0:
		_bleed_out()
		return
	arrows.frame(delta)


## Something in front of him he'd rather not have seen: a man on the end of an
## arrow. `stare`: seconds he forgets what he was doing.
func on_dread(loss: float, stare: float) -> void:
	if not alive or boss or nailed or held or clinched:
		return
	morale -= loss * (0.55 if config.officer else 1.0)
	if stare > 0.0 and not passive and state != State.CRAWL and state != State.FLEE:
		disorient(stare)


# ------------------------------------------------------------------ plasma (docs/design.md §4.9)

## A plasma bolt hit `part` square on. `charge`: the shot's 0..1. Returns
## true if the bolt stops in him, false if it burned through and carries on.
func on_plasma_hit(part: HitboxPart, hit: BallisticHit, charge: float, pd: PlasmaData) -> bool:
	var zone: StringName = part.get_meta(&"zone")
	last_hit = hit
	zone_hits[zone] = zone_hits.get(zone, 0) + 1
	var torso: bool = zone in Dismemberment.TORSO
	var head: bool = zone == &"head" or zone == &"neck"
	var maximum: bool = Gore.is_maximum()
	var through: bool = torso and charge >= pd.burn_through_charge
	# The wound is a burn: cooked, no blood (Gore.plasma_hit), charred round it.
	body.add_wound(zone, hit.point, pd.at(0.02, 0.045, charge), false)
	if through:
		body.add_hole(zone, hit.point, hit.direction, pd.hole_radius(charge))
	Gore.plasma_hit(hit, charge, through)
	var push: Vector3 = hit.direction * pd.push_full * charge
	if not alive:
		body.push_bone(zone, push * 6.0, hit.point)
		if not torso and maximum and charge >= pd.sever_charge and not body.gibbed:
			_plasma_sever(zone, hit, charge, pd)
		Fx.burn_at(part, hit.point, hit.normal, pd.burn_time, true)
		charred = minf(charred + 0.3 * charge, 1.0)
		body.set_char(charred)
		return not through
	var mult: float = config.zone_multipliers.get(zone, 1.0)
	var dmg: float = pd.damage(charge) * mult
	if boss:
		_boss_hit(zone, dmg, hit, head)
		ignite(part, hit, pd.burn_time * 0.5, pd.burn_dps(charge) * 0.5, 0.0)
		return true
	zone_damage[zone] = zone_damage.get(zone, 0.0) + dmg
	health -= dmg
	_alerted_by(hit.shooter)
	body.flinch(hit.direction, clampf(1.0 + 2.5 * charge, 0.6, 3.5), head)
	if maximum and charge >= (pd.head_charge if head else pd.sever_charge) and not torso:
		_plasma_sever(zone, hit, charge, pd)
		if not alive:
			return true
	ignite(part, hit, pd.burn_time, pd.burn_dps(charge), pd.agony_time)
	var kind: StringName = &"hit"
	if health <= 0.0:
		kind = &"kill"
		die(hit, zone, &"shot")
	elif head:
		kind = &"headshot"
	EventBus.target_hit.emit(kind, hit)
	EventBus.damage_applied.emit(hit.damage, self)
	if alive and charge > 0.3 and not melee:
		knock_back(push + Vector3.UP * 0.5, hit.shooter, 0.0, 0.2)
	return not through


## Plasma that only passed close (or the splash where it burst): he catches
## fire and goes mad with it.
func on_plasma_graze(part: HitboxPart, hit: BallisticHit, charge: float, pd: PlasmaData) -> void:
	if not alive:
		Fx.burn_at(part, hit.point, hit.normal, pd.burn_time * 0.5, false)
		return
	last_hit = hit
	_alerted_by(hit.shooter)
	health -= pd.damage(charge) * 0.12
	ignite(part, hit, pd.burn_time * pd.graze_burn, pd.burn_dps(charge), pd.agony_time)
	if health <= 0.0:
		die(hit, &"chest", &"burn")
		EventBus.target_hit.emit(&"kill", hit)
	else:
		EventBus.target_hit.emit(&"hit", hit)


## Sets him alight (Fx fire riding on `part`): `seconds` of `dps`, and
## `agony_s` seconds of burning panic.
func ignite(part: HitboxPart, hit: BallisticHit, seconds: float, dps: float, agony_s: float) -> void:
	if not alive:
		return
	charred = minf(charred + 0.12, 1.0)
	var on: Node3D = part
	if on == null:
		on = body
	Fx.burn_at(on, hit.point, hit.normal, seconds, true)
	_catch_fire(seconds, dps, agony_s)


func _catch_fire(seconds: float, dps: float, agony_s: float) -> void:
	var first: bool = burn_left <= 0.0
	burn_left = maxf(burn_left, seconds)
	burn_dps = maxf(burn_dps, dps)
	body.set_char(charred)
	if agony_s <= 0.0 or boss:
		return
	var was: float = agony
	agony = maxf(agony, agony_s)
	morale = 0.0
	suppression = 1.0
	if was <= 0.0 and state != State.CRAWL and state != State.DEAD and state != State.SURRENDER:
		if has_gun and _rng.randf() < 0.55:
			has_gun = false
			body.drop_gun(Vector3(_rng.randf_range(-1, 1), 1.5, _rng.randf_range(-1, 1)))
		_enter(State.FLEE)
		_agony_turn = 0.0
	if first or was <= 0.0:
		_agony_cry = 0.0


## Burning fuel on him (FuelFire, docs/design.md §4.18): `soak` is all he has on
## him now, `gobs` how much of it just landed, `flash` when he only now goes up.
## The more there is on him the hotter and longer he burns.
func on_burning_fuel(hit: BallisticHit, soak: float, gobs: float, flash: bool, fd: FuelData) -> void:
	if not alive or (boss and (boss.phase == BossBrain.Phase.INTRO or boss.is_down())):
		return
	last_hit = hit
	if gobs > 0.9:
		_alerted_by(hit.shooter)
		velocity += Vector3(hit.direction.x, 0.0, hit.direction.z) * fd.push * (0.3 if boss else 1.0)
	var share: float = fd.boss_scale if boss else 1.0
	if flash:
		charred = minf(charred + 0.12 + 0.3 * soak, 1.0)
		Sfx.play_at(&"flamethrower_whoosh", hit.point, -5.0 + 5.0 * soak, 0.08)
		speak(&"burning")
	_catch_fire(lerpf(fd.burn_time.x, fd.burn_time.y, soak), lerpf(fd.burn_dps.x, fd.burn_dps.y, soak) * share,
			lerpf(fd.agony_time.x, fd.agony_time.y, soak))
	var hurt: float = (fd.contact_damage * minf(gobs, 1.0) + (fd.flash_damage * soak if flash else 0.0)) * share
	scorch(hurt)
	_fuel_mark -= gobs
	if alive and (flash or _fuel_mark <= 0.0):
		_fuel_mark = 3.0
		EventBus.target_hit.emit(&"hit", hit)
	if boss:
		boss.on_hurt(hurt, hit)


## Unlit fuel on him: his clothes go dark with it, and he knows what comes next.
func on_fuel(hit: BallisticHit, soak: float) -> void:
	if not alive:
		return
	_alerted_by(hit.shooter)
	body.set_char(maxf(charred, soak * 0.42))
	suppression = maxf(suppression, soak * 0.8)
	morale -= 0.02
	if soak >= 0.5 and not _drenched:
		_drenched = true
		morale -= 0.25
		_callout(&"pinned")


## Heat, a little at a time (standing in burning fuel).
func scorch(amount: float) -> void:
	if not alive or (boss and (boss.phase == BossBrain.Phase.INTRO or boss.is_down())):
		return
	health -= amount
	if health <= 0.0:
		die(last_hit, &"chest", &"burn")
		if last_hit:
			EventBus.target_hit.emit(&"kill", last_hit)


## Takes off the piece nearest a plasma hit, cauterised: whole and burning,
## or (a full charge, or the head) burned to charred pieces.
func _plasma_sever(zone: StringName, hit: BallisticHit, charge: float, pd: PlasmaData) -> void:
	var pick: Array = Dismemberment.nearest_cut(Gore.config, zone, hit.point, body.cut_points(zone), body.severed)
	var seg: StringName = pick[0]
	if seg == &"":
		return
	var destroy: bool = seg == &"head" or charge >= pd.pulp_charge
	var v_out: Vector3 = hit.direction * (3.0 + 4.0 * charge) + Vector3.UP * (1.5 + 1.5 * charge)
	var at: Vector3 = body.cut_point(seg)
	if sever(seg, v_out, destroy, hit, zone, true):
		Gore.charred_chunks(at, hit.direction + Vector3.UP * 0.4, 3 + roundi(4.0 * charge) if destroy else 2,
				3.0 + 5.0 * charge, pd.burn_time)
		Fx._emit(&"smoke", at, Vector3.UP, Color(0.18, 0.16, 0.15, 0.4), 4, 0.8)


# ------------------------------------------------------------------ bolts (docs/design.md §4.15)

## A mass-reactive bolt went into `part` and its warhead went off inside him
## (BoltRounds). The zone it burst in is destroyed: at Maximum gore a head is
## gone, a limb comes off or is turned to pieces, a trunk bursts (or is blown
## open and thrown). `hit.damage.amount` is the warhead's body damage; the
## zone's multiplier applies. The blast round it leaves him alone.
func on_bolt_hit(part: HitboxPart, hit: BallisticHit, bd: BoltData) -> void:
	var zone: StringName = part.get_meta(&"zone")
	last_hit = hit
	zone_hits[zone] = zone_hits.get(zone, 0) + 1
	var head: bool = zone == &"head" or zone == &"neck"
	body.add_wound(zone, hit.point, 0.032, false)
	Gore.flesh_hit(hit, 3.2, head)
	if not alive:
		# A corpse is taken apart too.
		body.push_bone(zone, hit.direction * bd.push * 9.0, hit.point)
		_bolt_gore(zone, hit, bd)
		return
	var mult: float = config.zone_multipliers.get(zone, 1.0)
	var dmg: float = bd.body_damage * mult
	if boss:
		hit.damage.amount = dmg * bd.boss_scale
		_boss_hit(zone, hit.damage.amount, hit, head)
		return
	hit.damage.amount = dmg
	zone_damage[zone] = zone_damage.get(zone, 0.0) + dmg
	health -= dmg
	_alerted_by(hit.shooter)
	suppression = 1.0
	morale -= 0.5
	if melee:
		melee.on_hurt(dmg)
	if flamer:
		flamer.on_hurt(dmg)
	if mg:
		mg.on_hurt(dmg)
	if _bolt_gore(zone, hit, bd) and not alive:
		# The head went (sever killed him and said so) or the trunk burst.
		EventBus.damage_applied.emit(hit.damage, self)
		return
	if health <= 0.0:
		die(hit, zone)
		EventBus.target_hit.emit(&"kill", hit)
		EventBus.damage_applied.emit(hit.damage, self)
		return
	# A limb gone and he's still standing: thrown off his feet, in shock.
	body.flinch(hit.direction, 3.5, head)
	if not melee:
		knock_back(hit.direction * bd.push * 0.6 + Vector3.UP * 1.2, hit.shooter, 0.0, 0.4)
	if alive:
		_react(zone, dmg, hit)
	EventBus.target_hit.emit(&"headshot" if head else &"hit", hit)
	EventBus.damage_applied.emit(hit.damage, self)


## Maximum gore for a bolt that burst in `zone`. Returns whether a piece of
## him went (or all of him).
func _bolt_gore(zone: StringName, hit: BallisticHit, bd: BoltData) -> bool:
	if not Gore.is_maximum() or body.gibbed or (boss and not boss.executed):
		if not alive or health <= 0.0:
			Gore.spray(hit.point, hit.direction + Vector3.UP * 0.3, 2.2, 30)
		return false
	var throw: Vector3 = hit.direction * bd.push
	if zone in Dismemberment.TORSO:
		if alive and health > 0.0:
			return false
		if _rng.randf() < bd.torso_burst_chance:
			burst(throw + Vector3.UP * 2.0, hit, zone)
			return true
		# Blown open and thrown: a crater front and back, everything inside out of the back.
		body.add_wound(zone, hit.point, 0.07, false)
		body.add_wound(zone, hit.point + hit.direction * 0.22, 0.09, true)
		Gore.burst_chunks(hit.point + hit.direction * 0.2, hit.direction + Vector3.UP * 0.25, 6, bd.push)
		Gore.spray(hit.point + hit.direction * 0.2, hit.direction, 2.6, 40)
		body.push_bone(zone, throw * 10.0, hit.point)
		return false
	var pick: Array = Dismemberment.nearest_cut(Gore.config, zone, hit.point, body.cut_points(zone), body.severed)
	var seg: StringName = pick[0]
	if seg == &"":
		return false
	var small: bool = seg.begins_with("hand") or seg.begins_with("shin") or seg == &"head"
	var destroy: bool = small or _rng.randf() < bd.limb_pulp_chance
	var v_out: Vector3 = throw * 0.8 + Vector3.UP * (2.0 + bd.push * 0.2)
	return sever(seg, v_out, destroy, hit, zone)


## A burning man sets those he runs into alight (and the panic with it).
func _spread_fire(delta: float) -> void:
	if burn_left <= 0.0 or not alive:
		return
	_spread_check -= delta
	if _spread_check > 0.0:
		return
	_spread_check = SPREAD_EVERY
	for n: Node in get_tree().get_nodes_in_group(&"triad"):
		var other: Enemy = n as Enemy
		if other == null or other == self or not other.alive or other.is_burning() or other.boss:
			continue
		if other.global_position.distance_to(global_position) > SPREAD_REACH:
			continue
		if _rng.randf() > CATCH_CHANCE:
			continue
		var h: BallisticHit = last_hit
		if h == null:
			continue
		var part: HitboxPart = other.body.hitboxes[&"chest"] if other.body.hitboxes.has(&"chest") else null
		var catch_hit: BallisticHit = BallisticHit.new()
		catch_hit.weapon = h.weapon
		catch_hit.shooter = h.shooter
		catch_hit.damage = h.damage
		catch_hit.point = other.body.chest_position()
		catch_hit.normal = (global_position - other.global_position).normalized()
		catch_hit.direction = -catch_hit.normal
		other.last_hit = catch_hit
		other.ignite(part, catch_hit, burn_left * 0.8, burn_dps * 0.8, 4.0)
		other.speak(&"burning")


func _update_agony(delta: float) -> void:
	_spread_fire(delta)
	if agony <= 0.0:
		return
	agony -= delta
	if not alive or state == State.DEAD or state == State.CRAWL:
		agony = 0.0
		return
	_agony_turn -= delta
	if _agony_turn <= 0.0:
		# Blind, burning: he lurches one way then another, clawing at himself.
		_agony_turn = _rng.randf_range(0.45, 0.9)
		var dir: Vector3 = Vector3(_rng.randf_range(-1, 1), 0.0, _rng.randf_range(-1, 1)).normalized()
		_go(global_position + dir * _rng.randf_range(3.0, 6.5))
		body.flinch(-dir, _rng.randf_range(1.2, 2.6), _rng.randf() < 0.3)
		if _rng.randf() < 0.3:
			body.play_stumble()
	_agony_cry -= delta
	if _agony_cry <= 0.0:
		_agony_cry = _rng.randf_range(1.4, 2.4)
		if _rng.randf() < 0.45:
			speak(&"burning")
		elif Sfx.claim_death_voice():
			vocal(&"death_scream", -1.0, 0.15)
		else:
			vocal(&"enemy_pain", 0.0, 0.2)
	if state != State.FLEE and state != State.DEAD:
		_enter(State.FLEE)


## Maximum gore: enough into the torso in one volley (or into a corpse over
## time) blows the whole body apart. Returns whether it did.
func _try_burst(zone: StringName, hit: BallisticHit) -> bool:
	if not Gore.is_maximum() or body.gibbed or not zone in Dismemberment.TORSO or (boss and not boss.executed):
		return false
	var cfg: GoreConfig = Gore.config
	var type: DamageInfo.Type = hit.damage.type if hit.damage else DamageInfo.Type.BALLISTIC
	var v: float = Dismemberment.violence(cfg, hit.deposited(), hit.energy_in, type)
	var gun: WeaponData = hit.weapon
	var rail := gun != null and gun.gore_style == &"rail"
	if gun and gun.shard:
		return false  # cut open, not blown open
	# The HK-09 carries the torso away intact. The RC-6 still counts
	# toward the same lethal thresholds it had before the throw.
	if gun and gun.kill_throw != Vector2.ZERO and not rail:
		return false
	# Only a concentrated shotgun volley needs to combine pellet wounds.
	if gun and not rail and gun.tear_radius > 0.0 and hit.distance <= gun.tear_range and hit.shot_id != _tear_last_shot:
		_tear_last_shot = hit.shot_id
		_tear_hits += 1
		if _tear_hits == ceili(gun.pellets * 0.25):
			var size: float = gun.tear_radius * lerpf(1.0, 0.6, hit.distance / maxf(gun.tear_range, 0.01))
			body.add_hole(zone, hit.point, hit.direction, size, true)
			Gore.burst_chunks(hit.point, hit.direction, 4, cfg.gib_speed)
	_torso_volley += v
	_torso_total += v
	if _torso_volley < cfg.gib_volley_j * cfg.toughness and (alive or _torso_total < cfg.gib_corpse_j * cfg.toughness):
		return false
	if rail:
		# Keep the perforated torso on the ragdoll so it can tip back.
		_kill_from_burst(hit, zone)
	else:
		burst(hit.direction * Dismemberment.fling_speed(cfg, _torso_volley), hit, zone)
	return true


func _kill_from_burst(hit: BallisticHit, zone: StringName) -> void:
	if alive:
		health = 0.0
		die(hit, zone)
		if hit:
			EventBus.target_hit.emit(&"kill", hit)


## Blown apart (a huge hit, a blast up close, a corpse shot to pieces).
func burst(push: Vector3, hit: BallisticHit = null, zone: StringName = &"chest") -> void:
	if body.gibbed or (boss and not boss.executed):
		return
	_kill_from_burst(hit, zone)
	_bleeders.clear()
	body.burst(push, hit)
	Sfx.play_at(&"gore_sever", body.global_position + Vector3.UP, 3.0, 0.1)


## `cause`: &"shot", &"bleed" (bled out), &"burn" (burned to death) or &"swarm" (flayed, §3.4e).
func die(hit: BallisticHit, zone: StringName, cause: StringName = &"shot", attacker: Node = null) -> void:
	if not alive:
		return
	if boss and not boss.executed:
		# A boss doesn't die at zero: he goes down on one knee for the execution.
		boss.go_down()
		return
	alive = false
	if gear:
		gear.on_death()
	clinched = false
	melee_embedded = false
	nailed = false
	state_before_death = state
	_enter(State.DEAD)
	_leave_lists()
	_release_token()
	(get_node(^"Capsule") as CollisionShape3D).disabled = true
	if flamer:
		flamer.on_death()
	if mg:
		var was_loader_carry: bool = mg.team != null and not mg.is_gunner_role and not mg.team.has_ammo_at_gun
		var team_ref: MgTeam = mg.team
		mg.on_death()
		if was_loader_carry and body.gun:
			var dropped_box: RigidBody3D = body.drop_gun(velocity + (hit.direction if hit else Vector3.ZERO) * 1.2 + Vector3.UP * 0.8)
			if team_ref and dropped_box:
				team_ref.dropped_ammo_body = dropped_box
	if jet:
		jet.on_death()
	if body.gun:
		var p_kill: Player = (hit.shooter as Player) if hit else null
		if p_kill == null:
			p_kill = get_tree().get_first_node_in_group(&"player") as Player
		var popped_on_kill: bool = false
		if p_kill and p_kill.snatch_config and flamer == null and mg == null:
			var dist_p: float = global_position.distance_to(p_kill.global_position)
			if dist_p <= p_kill.snatch_config.close_kill_range:
				var chance: float = p_kill.snatch_config.melee_kill_pop_chance if config.melee else p_kill.snatch_config.close_kill_pop_chance
				if _rng.randf() < chance and pop_weapon(p_kill, true) != null:
					popped_on_kill = true
		if not popped_on_kill and body.gun:
			body.drop_gun(velocity + (hit.direction if hit else Vector3.ZERO) * 1.5 + Vector3.UP)
	var impulse: Vector3 = Vector3.ZERO
	var point: Vector3 = body.chest_position()
	if hit and cause == &"burn":
		impulse = hit.direction * clampf(hit.damage.impulse, 0.0, 2.5) * TimeControl.impact_multiplier()
		point = hit.point
	elif hit:
		var heavy: float = clampf(hit.damage.impulse, 4.0, 40.0) * (hit.weapon.ragdoll_push if hit.weapon else 1.0)
		impulse = (hit.direction * heavy * 1.4 + Vector3.UP * heavy * 0.15) * TimeControl.impact_multiplier()
		point = hit.point
	var was_down: bool = body.ragdolling
	if tumble.is_loose():
		# In the air or on the floor already: he goes on as he was, dead.
		tumble.on_death()
		body.push_bone(zone, impulse, point)
	else:
		tumble.on_death()
		body.ragdoll(impulse + velocity * 40.0, point, zone)
	if cause == &"shot" and hit and hit.weapon and hit.weapon.kill_throw != Vector2.ZERO:
		var launch := hit.weapon.kill_throw
		var away := hit.direction.slide(Vector3.UP)
		var pitch := hit.weapon.kill_pitch if hit.weapon.kill_pitch > 0.0 else launch.y
		body.fling_spin(away * launch.x + Vector3.UP * launch.y, Vector3.UP.cross(away) * pitch)
		if hit.weapon.kill_pitch > 0.0:
			var back := -global_basis.z
			body.buckle_knee(back, pitch * back.dot(away))
	elif cause == &"shot" and not was_down:
		DeathStart.begin(body, hit, zone, velocity)
	if arrows:
		arrows.on_death()
	body.ragdoll_frozen.connect(_on_frozen, CONNECT_ONE_SHOT)
	create_tween().tween_method(body.set_rim, 1.0, 0.0, 0.8)
	Sfx.play_at(&"body_fall", global_position + Vector3.UP * 0.5, -2.0, 0.1)
	# Stripped by the swarm: no lips left, a wet gurgle. A knife in the neck: nothing.
	var cry: StringName = &"death_choke" if cause == &"swarm" else death_cry(zone, cause == &"shot" and hit != null, state_before_death, cause == &"burn" or is_burning(), _rng.randf())
	if cause == &"knife" or cause == &"execution":
		cry = &""
	if cry != &"" and Sfx.claim_death_voice():
		vocal(cry, -1.0, 0.08)
	elif cry == &"" and mouth:
		Sfx.cut_voice(mouth)  # a head shot cuts him off mid-word
	if squad:
		squad.on_death(self, hit)
	var info: DamageInfo = hit.damage if hit else null
	if info == null and cause in [&"impact", &"knife"]:
		info = DamageInfo.new()
		info.type = DamageInfo.Type.BLADE if cause == &"knife" else DamageInfo.Type.BLUNT
		info.source = attacker
		info.zone = zone
	EventBus.killed.emit(self, info)
	died.emit(self)


## Which dying sound fits (owner, 2026-11-05: "add audio for enemies dying").
## Head shots: the air leaving, or nothing when the head is gone. Neck: choking.
## Chest: choking or a scream. Burning: a scream. Bleeding out or crawling: a
## long groan. Everything else: a scream. `roll` is 0..1.
static func death_cry(zone: StringName, shot: bool, before: State, burning: bool, roll: float) -> StringName:
	if burning:
		return &"death_scream"
	if not shot or before == State.CRAWL:
		return &"death_groan"
	match zone:
		&"head":
			return &"death_breath" if roll < 0.6 else &""
		&"neck":
			return &"death_choke"
		&"chest":
			return &"death_choke" if roll < 0.45 else &"death_scream"
		&"stomach", &"pelvis":
			return &"death_groan" if roll < 0.35 else &"death_scream"
	return &"death_scream"


func _on_frozen() -> void:
	if not Gore.is_maximum():
		Gore.pool_under(body.bone_position(&"chest"), 0.4)
		return
	Gore.pool_under(body.bone_position(&"chest"), Gore.config.pool_radius)
	for b: Bleeder in _bleeders:
		if b.zone == &"":
			Gore.pool_under(body.cut_point(b.part), Gore.config.stump_pool_radius)


# ------------------------------------------------------------------ hearing

func _on_shot_heard(shooter: Node, origin: Vector3, _dir: Vector3) -> void:
	if not alive or shooter == null or not (shooter.is_in_group(&"player") or shooter.is_in_group(&"hacked_hunters")):
		return
	var range_m: float = config.hearing_range
	var p: Player = shooter as Player
	# Remote origin (> 2.5 m from operative) is an explosion/blast, never a suppressed shot.
	var remote_blast: bool = p != null and origin.distance_to(p.global_position) > 2.5
	if not remote_blast and p and p.weapon() and p.weapon().data and p.weapon().data.flash_scale < 0.5:
		range_m *= config.suppressed_hearing  # suppressed guns
	if global_position.distance_to(origin) < range_m:
		_glance_at(origin, EnemyLife.SET.look_at_noise)
		last_known = origin
		awareness = maxf(awareness, 0.8)
		if state == State.IDLE:
			_enter(State.ALERT)


func _on_blast_heard(_source: Node, at: Vector3, loudness: float) -> void:
	if not alive or passive:
		return
	var range_m: float = maxf(config.hearing_range, loudness)
	if global_position.distance_to(at) < range_m:
		_glance_at(at, EnemyLife.SET.look_at_noise)
		last_known = at
		awareness = maxf(awareness, 0.85)
		if state == State.IDLE:
			_enter(State.ALERT)


## The eyes are quicker than the rest of him (EnemyLife; only drawn).
func _glance_at(at: Vector3, seconds: float, anyway: bool = false) -> void:
	if body.drawn and body.drawn.life:
		body.drawn.life.look(at, seconds, anyway)


## A friend went down where this one could see it.
func on_ally_down(where: Vector3, gory: bool, officer: bool) -> void:
	if not alive:
		return
	var d: float = global_position.distance_to(where)
	if d > 20.0:
		return
	_glance_at(where + Vector3.UP * 0.6, EnemyLife.SET.look_at_fallen, true)
	morale -= (0.12 + (0.12 if gory else 0.0)) * (1.0 - d / 25.0) + (0.25 if officer else 0.0)
	last_known = where if last_known == Vector3.INF else last_known
	awareness = maxf(awareness, 0.7)
	if state == State.IDLE and not passive:
		_enter(State.ALERT)


# ------------------------------------------------------------------ update

func _physics_process(delta: float) -> void:
	if gear and alive:
		gear.tick(delta)
	if not alive:
		if flamer and flamer.flame_jet and flamer.flame_jet.intensity > 0.0:
			flamer.flame_jet.step(delta)
		_update_bleeders(delta)
		if tumble.carried():
			tumble.step_corpse(delta)
		elif _bleeders.is_empty() and body.frozen and not held and (flamer == null or flamer.flame_jet == null or flamer.flame_jet.intensity <= 0.0):
			# A frozen corpse that has stopped bleeding runs no code until a
			# cut or a throw wakes it (optimization overhaul F-15).
			set_physics_process(false)
		return
	if in_scene:
		_update_bleeders(delta)
		return
	if engulfed:
		_update_engulfed(delta)
		return
	if clinched:
		_update_clinched(delta)
		return
	if melee_embedded:
		_update_melee_embedded(delta)
		return
	if nailed:
		_update_nailed(delta)
		return
	if held:
		if flamer:
			flamer.tick(delta)
		_update_bleeders(delta)
		if _pain_cooldown <= 0.0:
			_pain_cooldown = _rng.randf_range(1.2, 2.4)
			vocal(&"enemy_pain", -2.0, 0.15)
		_pain_cooldown -= delta
		return
	if boss and (boss.phase == BossBrain.Phase.INTRO or boss.is_down()):
		if boss.is_down():
			boss.down_frame(delta)
		return
	_state_time += delta
	_pain_cooldown -= delta
	_aim_off_left = maxf(0.0, _aim_off_left - delta)
	_brace_cut_left = maxf(0.0, _brace_cut_left - delta)
	_drone_scatter_cd = maxf(0.0, _drone_scatter_cd - delta)
	if state == State.CRAWL and _pain_cooldown <= 0.0:
		# Crawling wounded moan as they drag themselves away.
		_pain_cooldown = _rng.randf_range(3.5, 6.5)
		vocal(&"death_groan", -9.0)
	if arrows:
		arrows.step(delta)
	_update_burn(delta)
	_update_agony(delta)
	if alive and (arm_lost or _buckle_left > 0.0):
		_update_trauma(delta)
	_update_bleeders(delta)
	if flamer:
		flamer.tick(delta)
		if not alive:
			return
	if mg:
		mg.tick(delta)
	if bleed_dps > 0.0:
		health -= bleed_dps * delta
		_drip_dist += global_position.distance_to(_last_pos)
		if _drip_dist > (0.36 if state == State.CRAWL else (Gore.config.drip_step if Gore.is_maximum() else 0.7)):
			_drip_dist = 0.0
			if state == State.CRAWL:
				# Dragging himself along: wiped across the ground behind him.
				var back := _last_drip - global_position
				var side := global_basis.x * body.injury_pose().leg_side * 0.115
				Gore.drag_mark(global_position + side, back)
			else:
				var at := body.chest_position()
				if not _bleeders.is_empty():
					at = _source_point(_bleeders[0])
				elif _bleed_cut != &"":
					at = body.cut_point(_bleed_cut)
				elif body.hitboxes.has(_bleed_zone) and body.hitboxes[_bleed_zone].collision_layer != 0:
					at = body.hitboxes[_bleed_zone].to_global(_bleed_at)
				Gore.drip(at, 0.01 + 0.0012 * bleed_dps)
			_last_drip = global_position
		if health <= 0.0:
			_bleed_out()
			return
	_last_pos = global_position
	suppression = maxf(0.0, suppression - delta * 0.22)
	if tumble.active():
		stun_left = maxf(0.0, stun_left - delta)
		tumble.step(delta)
		return
	if stun_left > 0.0:
		_shot_timer = maxf(0.0, _shot_timer - delta)
		stun_left = maxf(0.0, stun_left - delta)
		_perceive = 0.0
		_think = 0.0
		_update_launch(delta)
		if alive:
			_move(delta)
		return
	_update_morale(delta)
	_perceive -= delta
	if _perceive <= 0.0:
		_perceive = 0.15
		_update_perception(0.15)
	if jet and jet.tick(delta):
		# The pack has him: flying, landing or spinning out (JetBrain).
		return
	if _update_launch(delta):
		# Up in the air or finding his feet: no thinking, no shooting.
		if alive:
			_move(delta)
		return
	if melee and melee.update_vault(delta):
		return
	if is_instance_valid(ripcord) and ripcord.direct(delta):
		return
	_think -= delta
	if _think <= 0.0:
		_think = _rng.randf_range(0.35, 0.7)
		_decide()
	_act(delta)
	_move(delta)
	if _hunting() and boss == null and (mg == null or not mg.is_stationary()) and squad.hunt.stuck_after > 0.0:
		_check_stuck(delta)


## Hunting and getting nowhere (caught on something, or thrown where
## there's no way back): after `stuck_after` the squad moves him to a spawn
## point out of the operative's sight.
func _check_stuck(delta: float) -> void:
	_stuck_check -= delta
	if _stuck_check > 0.0:
		return
	_stuck_check = 1.0
	var moved: float = global_position.distance_to(_stuck_from) if _stuck_from != Vector3.INF else 99.0
	_stuck_from = global_position
	var wants: bool = (state == State.ALERT or state == State.COMBAT) and not sees_player and not launched \
			and _move_target != Vector3.INF and global_position.distance_to(_move_target) > 2.5
	if wants and moved < 0.5:
		_stuck_for += 1.0
	else:
		_stuck_for = 0.0
	if _stuck_for >= squad.hunt.stuck_after:
		_stuck_for = 0.0
		squad.unstick(self)


## The controller stays in the tree during a takeover. Only its chassis is
## a physical target. Autonomous HKs compete with the operative on sight.
func combat_target() -> CharacterBody3D:
	var p: Player = squad.player() if squad else null
	if p and is_instance_valid(p.piloting):
		return p.piloting
	if is_instance_valid(_hunter_target) and _hunter_target.hacked and _hunter_target.operational():
		return _hunter_target
	return p


static func aim_point(target: CharacterBody3D, below_eye: float = 0.35) -> Vector3:
	if target is HunterKiller:
		return (target as HunterKiller).chest_position()
	return (target as Player).camera().global_position - Vector3.UP * below_eye


static func target_forward(target: CharacterBody3D) -> Vector3:
	return target.global_basis.z if target is HunterKiller else -(target as Player).camera().global_basis.z


static func target_alive(target: CharacterBody3D) -> bool:
	if target is HunterKiller:
		return (target as HunterKiller).operational()
	return target != null and not (target as Player).dead


static func hold_fire(target: CharacterBody3D) -> bool:
	var p := target as Player
	return p != null and p.clinch != null and p.clinch.squad_holds_fire()


## Direct hits use the same armour, regeneration delay and destruction as gunfire.
static func hit_hunter(bot: HunterKiller, source: Node, damage: float, dir: Vector3,
		kind: DamageInfo.Type = DamageInfo.Type.BLUNT) -> float:
	if not bot.operational():
		return 0.0
	var hit := AugHit.strike(bot.chest, null, source, bot.chest_position(), dir, damage, 0.0, damage, kind, false)
	return hit.damage.amount


func _update_perception(dt: float) -> void:
	var had_sight: bool = sees_player and not is_instance_valid(_hunter_target)
	_officer_near = squad != null and squad.officer_near(self)
	var p: Player = squad.player() if squad else null
	sees_player = false
	var eye: Vector3 = body.head_position()
	var fwd: Vector3 = global_basis.z
	_update_drone_perception(eye, fwd)
	_check_sight(p, eye, fwd, dt)
	if had_sight and not sees_player and p and not p.piloting and p.body.cloak > 0.6:
		_callout(&"cloak_vanish")


func _visible_distance(target: CharacterBody3D, eye: Vector3, fwd: Vector3, limit: float) -> float:
	var at := aim_point(target)
	var to := at - eye
	var dist := to.length()
	if dist > limit:
		return INF
	var flat := Vector3(to.x, 0, to.z).normalized()
	if dist >= 4.0 and awareness < 1.0 and fwd.angle_to(flat) >= deg_to_rad(config.sight_fov_deg) * 0.5:
		return INF
	if target is Player and (target as Player).body.hidden_at(dist):
		return INF
	_sight_ray.from = eye
	_sight_ray.to = at
	return dist if get_world_3d().direct_space_state.intersect_ray(_sight_ray).is_empty() else INF


func _check_sight(p: Player, eye: Vector3, fwd: Vector3, dt: float) -> void:
	if squad and squad.has_active_decoy():
		last_known = squad.decoy_pos
		_unseen_for += dt
		return
	if p == null:
		return
	var target: CharacterBody3D = p.piloting if is_instance_valid(p.piloting) else p
	var dist := _visible_distance(target, eye, fwd, config.sight_range)
	if target == p and get_tree().has_group(&"hacked_hunters"):
		for node: Node in get_tree().get_nodes_in_group(&"hacked_hunters"):
			var bot := node as HunterKiller
			if bot and bot.operational():
				var d := _visible_distance(bot, eye, fwd, minf(dist, config.sight_range))
				if d < dist:
					dist = d
					target = bot
	var hunter := target as HunterKiller
	if hunter != _hunter_target:
		_hunter_target = hunter
		_seen_for = 0.0
		_think = 0.0
		if gear:
			gear.reset_glint()
	sees_player = is_finite(dist)
	if sees_player:
		_unseen_for = 0.0
		_seen_for += dt
		last_known = target.global_position
		# A bigger, hotter body is spotted faster (silhouette × signature, docs/design.md §3.6).
		var detection := 1.0 if hunter else p.body.detection_scale()
		var rate: float = (3.0 if dist < 12.0 else 1.4) * (2.0 if target.velocity.length() > 7.0 else 1.0) * detection
		awareness = minf(awareness + rate * dt, 1.0)
		if awareness >= 1.0 and (state == State.IDLE or state == State.ALERT) and not passive:
			_enter(State.COMBAT)
			if squad:
				squad.report_contact(self, last_known)
		# The augment up close is terrifying.
		if dist < 5.0:
			morale -= 0.06 * dt * (1.0 - config.courage * 0.5)
	else:
		_seen_for = 0.0
		_unseen_for += dt
		if hunter:
			return
		# Footsteps: heard within footstep_hearing × how much noise he makes.
		var heard_at: float = config.footstep_hearing * p.noise_level()
		if heard_at > 0.5 and global_position.distance_to(p.global_position) < heard_at:
			awareness = minf(awareness + 0.9 * dt, 1.0)
			last_known = p.global_position
			if state == State.IDLE and awareness > 0.3:
				_enter(State.ALERT)
		elif state == State.IDLE:
			awareness = maxf(0.0, awareness - dt * 0.1)


## Spot a drone in the cone of vision, or follow the sound of its rotors.
func _update_drone_perception(eye: Vector3, fwd: Vector3) -> void:
	sees_drone = false
	_drone_target = null
	if passive:
		return
	if not get_tree().has_group(&"player_drones"):
		_drone_shouted = false
		return
	var heard_rotor: bool = false
	var d_dist: float = 26.0
	var d_vec: Vector3 = Vector3.ZERO
	for node: Node in get_tree().get_nodes_in_group(&"player_drones"):
		var drone: Node3D = node as Node3D
		if not drone or drone.is_queued_for_deletion():
			continue
		var offset: Vector3 = drone.global_position - eye
		var distance: float = offset.length()
		if distance > d_dist:
			continue
		var audible: bool = distance <= 16.0 and not drone.has_meta(&"quiet")
		heard_rotor = heard_rotor or audible
		var flat: Vector3 = Vector3(offset.x, 0.0, offset.z)
		if not audible and (flat.length_squared() < 0.001 or fwd.angle_to(flat) >= deg_to_rad(config.sight_fov_deg) * 0.5):
			continue
		_sight_ray.from = eye
		_sight_ray.to = drone.global_position
		if get_world_3d().direct_space_state.intersect_ray(_sight_ray).is_empty():
			sees_drone = true
			_drone_target = drone
			d_dist = distance
			d_vec = offset
	if sees_drone or heard_rotor:
		if not _drone_shouted:
			_drone_shouted = true
			_callout(&"drone_spotted")
		awareness = maxf(awareness, 0.85)
		if state == State.IDLE:
			_enter(State.COMBAT if sees_drone else State.ALERT)
		elif sees_drone and state == State.ALERT:
			_enter(State.COMBAT)
		if sees_drone and d_dist < 6.0 and config.courage <= 0.65 and _drone_scatter_cd <= 0.0:
			_drone_scatter_cd = 2.0
			morale = maxf(0.0, morale - 0.15)
			var away: Vector3 = Vector3(-d_vec.x, 0.0, -d_vec.z)
			away = away.normalized() if away.length_squared() > 0.001 else -fwd
			var side: Vector3 = Vector3(-away.z, 0.0, away.x) * (1.0 if _rng.randf() < 0.5 else -1.0)
			tactic = Tactic.MOVE
			_go(global_position + side * 4.5 + away * 2.5)


func _update_morale(delta: float) -> void:
	if boss:
		morale = 1.0
		return
	if state == State.SURRENDER or state == State.CRAWL or state == State.DEAD:
		return
	var calm: bool = suppression < 0.2 and not sees_player
	morale += delta * ((0.02 if calm else 0.0) + (0.03 if _officer_near else 0.0))
	morale -= delta * 0.04 * suppression
	morale = clampf(morale, 0.0, 1.0)
	if morale < 0.18 and state == State.COMBAT and not passive:
		_break()
	elif (state == State.FLEE or state == State.COWER or state == State.BLIND) and has_gun:
		if morale > 0.45 and _state_time > 6.0:
			_enter(State.COMBAT)
		elif squad and squad.cornered() and _state_time > squad.hunt.cornered_after:
			# The last of them: nowhere left to run, so he comes back.
			morale = maxf(morale, 0.35)
			_enter(State.COMBAT)


func _break() -> void:
	var p := combat_target()
	var d: float = global_position.distance_to(p.global_position) if p else 99.0
	var r: float = _rng.randf()
	if not has_gun or (d < 9.0 and r < 0.5):
		_enter(State.SURRENDER)
	elif _cover_point != Vector3.INF and global_position.distance_to(_cover_point) < 1.0 and r < 0.6:
		_enter(State.BLIND if r < 0.35 and melee == null and flamer == null and mg == null else State.COWER)
	else:
		_enter(State.FLEE)


func _enter(s: State) -> void:
	if s != State.DEAD and (state == State.CRAWL or (arm_lost and s not in [State.FLEE, State.CRAWL])):
		return
	if state == State.DEAD:
		return
	if s == state:
		return
	var prev: State = state
	state = s
	_state_time = 0.0
	if melee and s != State.COMBAT:
		melee.reset()
	if flamer and s != State.COMBAT:
		flamer.reset()
	if mg and s in [State.FLEE, State.SURRENDER, State.COWER, State.CRAWL, State.GUT]:
		mg.on_disrupted()
	match s:
		State.COMBAT:
			_tactic_time = 0.0
			if mg and mg.team and not passive:
				var buddy: Enemy = mg.team.loader if self == mg.team.gunner else mg.team.gunner
				if buddy and is_instance_valid(buddy) and buddy.alive and not buddy.passive \
						and (buddy.state == State.IDLE or buddy.state == State.ALERT):
					if last_known != Vector3.INF:
						buddy.last_known = last_known
					buddy.awareness = 1.0
					buddy._enter(State.COMBAT)
			if prev == State.IDLE or prev == State.ALERT:
				# A man with a blade or flamer pushes in rather than shouting "shoot him".
				_callout(&"advance" if (melee or flamer) else &"contact")
		State.FLEE:
			_release_token()
			body.set_stance(&"flee")
			if not arm_lost:
				_callout(&"flee")
				if squad:
					squad.rally(self)
			_pick_flee_point()
		State.SURRENDER:
			_release_token()
			if flamer:
				flamer.on_death()
			if body.gun:
				has_gun = false
				body.drop_gun(global_basis.z * 1.5 + Vector3.UP)
			body.injury_pose()
			body.set_stance(&"surrender")
			_break_off()
			_callout(&"surrender", true)
		State.COWER:
			_release_token()
			body.set_stance(&"cower")
			_callout(&"cower")
		State.BLIND:
			body.set_stance(&"blind_fire")
		State.CRAWL:
			_last_drip = global_position
			_drip_dist = 0.0
			_release_token()
			has_gun = false
			if flamer:
				flamer.on_death()
			if body.gun:
				body.drop_gun(Vector3.UP)
			if jet:
				jet.cut_out()
			body.injury_pose()
			if _buckle_left <= 0.0:
				body.set_stance(&"crawl")
			_break_off()
			_pick_flee_point()
		State.GUT:
			_release_token()
			body.set_stance(&"gut")
			_callout(&"gut", true)
		State.DEAD:
			pass
		_:
			pass


func _decide() -> void:
	match state:
		State.IDLE:
			body.set_stance(&"idle")
		State.ALERT:
			if passive:
				body.set_stance(&"loco")
				return
			if mg:
				mg.decide()
				return
			# Hunting (wave modes): run where the squad says he is, never
			# stand down (docs/design.md §5.6a).
			var hunting: bool = _hunting()
			if hunting and (last_known == Vector3.INF or global_position.distance_to(last_known) <= 2.0):
				last_known = squad.search_point(self)
			var far: bool = last_known != Vector3.INF and global_position.distance_to(last_known) > (squad.hunt.run_beyond if hunting else INF)
			body.set_stance(&"run" if far and not limping else &"loco")
			if last_known != Vector3.INF and global_position.distance_to(last_known) > 2.0:
				_go(last_known)
			elif _state_time > 6.0 and not hunting:
				_enter(State.IDLE)
		State.GUT:
			if _state_time > 3.5 and health > config.health * 0.3 and has_gun and not passive:
				_enter(State.COMBAT)
		State.FLEE:
			if arm_lost:
				return
			if passive:
				body.set_stance(&"cower")
				return
			if agony > 0.0:
				pass  # running blind (_update_agony picks where)
			elif _move_target == Vector3.INF or global_position.distance_to(_move_target) < 1.5:
				_pick_flee_point()
		State.CRAWL:
			if not passive and (_move_target == Vector3.INF or global_position.distance_to(_move_target) < 1.0):
				_pick_flee_point()
		State.COMBAT:
			if boss and not passive:
				boss.decide()
			elif melee and not passive:
				if not has_gun:
					_enter(State.FLEE)
				else:
					melee.decide()
			elif flamer and not passive:
				if not has_gun or not flamer.has_lighter:
					_enter(State.FLEE)
				else:
					flamer.decide()
			elif mg and not passive:
				mg.decide()
			else:
				_decide_combat()
		_:
			pass


func _decide_combat() -> void:
	if passive:
		body.set_stance(&"loco")
		tactic = Tactic.HOLD
		return
	var p := combat_target()
	if p == null:
		return
	if not has_gun:
		_enter(State.FLEE)
		return
	var d: float = global_position.distance_to(p.global_position)
	_tactic_time += _think
	_role_time += _think
	var hunting: bool = _hunting()
	if sees_player:
		_said_suppress = false
	if gear and gear.combat(p, d):
		return
	# Follow a moving shield from its protected side, never through it.
	if hunting and not gear and not config.grenadier and not config.officer and not config.cover_rush:
		for ally: Enemy in squad.members:
			if not is_instance_valid(ally) or not ally.alive or not ally.config.riot_shield or ally.state != State.COMBAT:
				continue
			var offset: Vector3 = global_position - ally.global_position
			if offset.length() < 9.0 and offset.dot(ally.global_basis.z) < 0.0 and ally.tactic == Tactic.ADVANCE:
				tactic = Tactic.MOVE
				_go(ally.global_position - ally.global_basis.z * 1.7)
				return
	# Flanking: run round to his side while the pinners hold him.
	if squad_role == Squad.Role.FLANK and hunting:
		var there: bool = flank_target == Vector3.INF or global_position.distance_to(flank_target) < 1.5
		if there or (sees_player and d < 9.0) or _role_time > squad.hunt.flank_timeout:
			flank_done_at = squad.clock
			set_squad_role(Squad.Role.PUSH)
			_cover_point = Vector3.INF
			tactic = Tactic.HOLD
		else:
			tactic = Tactic.MOVE
			_cover_point = Vector3.INF
			_go(flank_target)
			return
	# Lost him: go look where he was (hunting: and keep looking).
	if _unseen_for > 4.0 and last_known != Vector3.INF:
		tactic = Tactic.MOVE
		if hunting and global_position.distance_to(last_known) < 2.5:
			last_known = squad.search_point(self)
		_go(last_known)
		if not _said_lost:
			_said_lost = true
			_callout(&"lost")
		return
	if sees_player:
		_said_lost = false
	# Grenadier: too close for his fuze; back off to get the range.
	if config.grenadier and sees_player and d < config.lob_min_range:
		var away: Vector3 = global_position - p.global_position
		away.y = 0.0
		var back_to: Vector3 = global_position + away.normalized() * (config.lob_min_range - d + 4.0)
		var c2: Vector3 = squad.find_cover(self, p.global_position) if squad else Vector3.INF
		if c2 != Vector3.INF and c2.distance_to(p.global_position) > d:
			back_to = c2
			_cover_point = c2
		tactic = Tactic.MOVE
		_go(back_to)
		return
	if config.cover_rush:
		if _rush(p, d):
			return
	elif config.aggressive:
		if d > 7.0 or not sees_player:
			if tactic != Tactic.ADVANCE and _rng.randf() < 0.35:
				_callout(&"advance")
			tactic = Tactic.ADVANCE
			_go(p.global_position + (global_position - p.global_position).normalized() * 4.5)
		else:
			tactic = Tactic.HOLD
			_stop()
		return
	var in_cover: bool = _cover_point != Vector3.INF and global_position.distance_to(_cover_point) < 0.9
	_in_cover_for = _in_cover_for + _think if in_cover else 0.0
	if tactic == Tactic.MOVE and _move_target != Vector3.INF and global_position.distance_to(_move_target) > 0.9:
		return
	# Pushing: don't sit in one spot, move up cover by cover.
	if in_cover and hunting and squad_role == Squad.Role.PUSH and _in_cover_for > squad.hunt.push_after \
			and suppression < 0.5 and _reloading <= 0.0:
		var nearer: Vector3 = squad.find_cover_nearer(self, p.global_position, squad.hunt.push_step)
		_in_cover_for = 0.0
		if nearer != Vector3.INF:
			_cover_point = nearer
			tactic = Tactic.MOVE
			_go(nearer)
			if _rng.randf() < 0.4:
				_callout(&"advance")
			return
	if in_cover:
		_stop()
		if tactic != Tactic.HIDE and tactic != Tactic.PEEK:
			tactic = Tactic.HIDE
			_tactic_time = 0.0
			_tactic_len = _rng.randf_range(1.0, 2.5)
		if _tactic_time > _tactic_len:
			_tactic_time = 0.0
			var pinning: bool = squad_role == Squad.Role.PIN
			if tactic == Tactic.HIDE and suppression < (0.75 if pinning else 0.6) and _reloading <= 0.0:
				tactic = Tactic.PEEK
				_tactic_len = _rng.randf_range(1.8, 3.8) * (1.5 if pinning else 1.0)
			else:
				tactic = Tactic.HIDE
				_tactic_len = _rng.randf_range(1.2, 3.0) * (1.0 + suppression * 1.5) * (0.6 if pinning else 1.0)
				if _rng.randf() < 0.2:
					_cover_point = Vector3.INF  # move on to another spot next time
		# Cover no longer between us: find another.
		if squad and not squad.cover_hides(_cover_point, p):
			_cover_point = Vector3.INF
		return
	# Out of cover: get to some if under fire or within his reach.
	if squad and (suppression > 0.25 or d < config.max_range):
		var c: Vector3 = squad.find_cover(self, p.global_position)
		if c != Vector3.INF:
			_cover_point = c
			tactic = Tactic.MOVE
			_go(c)
			return
	if d > config.preferred_range * 1.4 or not sees_player:
		tactic = Tactic.ADVANCE
		_go(p.global_position)
	else:
		tactic = Tactic.HOLD
		_stop()


## The Enforcer's push (EnemyConfig.cover_rush, docs/design.md §8.8e): cover
## to cover toward him, a short stop at each to fire, and in close he stands
## his ground and shoots. Always decides (true).
func _rush(p: CharacterBody3D, d: float) -> bool:
	if sees_player and d <= config.rush_stand:
		tactic = Tactic.HOLD
		_cover_point = Vector3.INF
		_stop()
		return true
	if tactic == Tactic.MOVE and _move_target != Vector3.INF and global_position.distance_to(_move_target) > 0.9:
		return true
	var in_cover: bool = _cover_point != Vector3.INF and global_position.distance_to(_cover_point) < 0.9
	if in_cover:
		_in_cover_for += _think
		_stop()
		tactic = Tactic.PEEK if suppression < 0.8 and _reloading <= 0.0 else Tactic.HIDE
		if _in_cover_for < config.rush_hold or _reloading > 0.0:
			return true
	_in_cover_for = 0.0
	var nearer: Vector3 = squad.find_cover_nearer(self, p.global_position, config.rush_step) if squad else Vector3.INF
	if nearer != Vector3.INF and nearer.distance_to(p.global_position) < d - 1.0:
		_cover_point = nearer
		tactic = Tactic.MOVE
		_go(nearer)
		if _rng.randf() < 0.3:
			_callout(&"advance")
		return true
	# No cover nearer: walk his fire straight in.
	_cover_point = Vector3.INF
	tactic = Tactic.ADVANCE
	_go(p.global_position + (global_position - p.global_position).normalized() * config.rush_stand * 0.8)
	return true


func _act(delta: float) -> void:
	var p := combat_target()
	_reloading = maxf(0.0, _reloading - delta)
	_shot_timer -= delta
	var aiming: bool = false
	if boss and state == State.COMBAT and not passive:
		boss.act(delta)
		return
	if melee and state == State.COMBAT and not passive:
		melee.act(delta)
		return
	if flamer and state == State.COMBAT and not passive:
		flamer.act(delta)
		return
	if mg and (state == State.COMBAT or state == State.ALERT) and not passive:
		mg.act(delta)
		return
	match state:
		State.COMBAT:
			match tactic:
				Tactic.HIDE:
					body.set_stance(&"cover")
				Tactic.PEEK:
					body.set_stance(&"crouch_aim" if suppression < 0.3 else &"cover")
					aiming = true
				Tactic.MOVE, Tactic.ADVANCE:
					var fast: bool = not config.riot_shield and (not sees_player or global_position.distance_to(_move_target) > 8.0 \
							or (config.cover_rush and tactic == Tactic.MOVE))
					body.set_stance(&"run" if fast and not limping else &"loco")
					aiming = not fast
				_:
					body.set_stance(&"crouch_aim" if suppression > 0.45 else &"loco")
					aiming = true
			if passive:
				aiming = sees_player
		State.BLIND:
			aiming = false
			if p and _shot_timer <= 0.0 and has_gun and config.glint_time == 0:
				_blind_burst(p)
		_:
			pass
	# Look/aim at the player (or a spotted player drone when player is out of sight).
	var drone_engaged: bool = not sees_player and sees_drone and _drone_target != null and is_instance_valid(_drone_target)
	if drone_engaged and state == State.COMBAT and not passive and has_gun and not config.grenadier and config.glint_time == 0:
		aiming = true
	var look_at_pos: Vector3 = Vector3.INF
	if drone_engaged:
		look_at_pos = _drone_target.global_position
	elif p and (sees_player or state == State.COMBAT):
		look_at_pos = aim_point(p, 0.3) if sees_player else last_known + Vector3.UP * 1.3
	elif state == State.ALERT and squad and squad.house and velocity.length() < 0.5:
		look_at_pos = squad.house.watch_for(self)  # waiting at a door for him
	if passive and p and state == State.IDLE:
		look_at_pos = aim_point(p, 0.0)
	if look_at_pos != Vector3.INF and (state == State.COMBAT or state == State.ALERT or state == State.GUT or state == State.SURRENDER or state == State.IDLE):
		var to: Vector3 = look_at_pos - body.chest_position()
		var want_yaw: float = atan2(to.x, to.z)
		var rel: float = wrapf(want_yaw - _yaw, -PI, PI)
		var moving: bool = velocity.length() > 0.5
		if not moving or tactic != Tactic.MOVE or drone_engaged:
			_turn_toward(want_yaw, delta)
			rel = wrapf(want_yaw - _yaw, -PI, PI)
		var pitch: float = atan2(to.y, Vector2(to.x, to.z).length())
		body.set_aim(rel, pitch, 1.0 if aiming else 0.35)
	else:
		body.set_aim(0.0, 0.0, 0.0)
	if aiming and drone_engaged and state == State.COMBAT and not passive and has_gun and not config.grenadier and config.glint_time == 0:
		_try_fire_at_drone(_drone_target)
	elif aiming and p and state == State.COMBAT and not passive and has_gun:
		_try_fire(p, delta)


## Fires burst shots at a spotted Shrike drone with wide lead error so weaving
## pilots dodge easily while careless hovering gets punished (Plan 2026 W1.3).
func _try_fire_at_drone(drone: Node3D) -> void:
	if _reloading > 0.0 or _aim_off_left > 0.0:
		return
	if ammo <= 0:
		_start_reload()
		return
	if _shot_timer > 0.0:
		return
	if _burst_left <= 0:
		_burst_left = mini(_rng.randi_range(config.burst_min, config.burst_max), 3)
	var err_deg: float = config.aim_error_deg * 2.4 * (1.0 + suppression)
	if arm_hurt:
		err_deg *= 1.8
	# Slight inaccurate lag behind fast-moving drones rewards evasive flight.
	var target: Vector3 = drone.global_position
	if drone is CharacterBody3D:
		var vel: Vector3 = (drone as CharacterBody3D).velocity
		target -= vel * 0.14
	_fire_at(target, err_deg)
	_burst_left -= 1
	_shot_timer = config.fire_interval
	if _burst_left <= 0:
		_shot_timer = config.burst_pause * _rng.randf_range(0.8, 1.5) * (1.0 + suppression)


func _try_fire(p: CharacterBody3D, _delta: float) -> void:
	if _reloading > 0.0 or _aim_off_left > 0.0:
		return
	# A friend just went into the augment's grip: a beat before they shoot through him.
	if hold_fire(p):
		if gear:
			gear.reset_glint()
		return
	if ammo <= 0:
		_start_reload()
		return
	if gear:
		if gear.sight:
			gear.aim(p, _delta)
			return
		if gear.try_emp(p):
			return
	if config.grenadier:
		_try_lob(p)
		return
	# A pinner keeps firing where he went for a while: rounds into his
	# cover keep his head down while the flankers go round.
	var pin_fire: bool = false
	if not sees_player:
		if squad_role != Squad.Role.PIN or not _hunting() or last_known == Vector3.INF \
				or _unseen_for > squad.hunt.pin_fire_time or _rounds_this_engagement == 0:
			return
		pin_fire = true
	elif _seen_for < config.reaction_time:
		return
	if not _has_token:
		_has_token = squad.request_token(self) if squad else true
		if not _has_token:
			return
	if _shot_timer > 0.0:
		return
	if _burst_left <= 0:
		_burst_left = _rng.randi_range(config.burst_min, config.burst_max)
	if pin_fire:
		if not _said_suppress:
			_said_suppress = true
			_callout(&"suppress")
		_fire_at(last_known + Vector3.UP * _rng.randf_range(0.9, 1.7), _aim_error(p) * squad.hunt.pin_error_scale)
	else:
		_fire_at(aim_point(p, _rng.randf_range(0.15, 0.55)), _aim_error(p))
	_burst_left -= 1
	_shot_timer = config.fire_interval
	if _burst_left <= 0:
		_shot_timer = config.burst_pause * _rng.randf_range(0.7, 1.4) * (1.0 + suppression)
		if squad and _rng.randf() < 0.4:
			_release_token()


## The Grenadier's shot (EnemyConfig.grenadier, docs/design.md §8.8d): a 40 mm
## round lobbed at his feet (led a little if he's moving), or over his cover
## at where he was last seen, with a red ring where it will land.
func _try_lob(p: CharacterBody3D) -> void:
	var target: Vector3 = Vector3.INF
	if sees_player:
		if _seen_for < config.reaction_time:
			return
		var lead: Vector3 = Vector3(p.velocity.x, 0.0, p.velocity.z) * config.lob_flight_time.y * config.lob_lead
		target = p.global_position + lead
	elif last_known != Vector3.INF and _unseen_for < config.lob_last_known_for and _rounds_this_engagement > 0:
		target = last_known
	else:
		return
	var flat: Vector3 = target - global_position
	flat.y = 0.0
	var d: float = flat.length()
	if d < config.lob_min_range or d > config.lob_max_range:
		return
	if not _has_token:
		_has_token = squad.request_token(self) if squad else true
		if not _has_token:
			return
	if _shot_timer > 0.0:
		return
	if _burst_left <= 0:
		_burst_left = _rng.randi_range(config.burst_min, config.burst_max)
	var g: GrenadeData = config.weapon.grenade
	var spread: float = config.lob_scatter * (d / 20.0) * (1.0 + 1.8 * suppression)
	if _rounds_this_engagement < 1:
		spread *= 2.0  # the first round goes wide: a warning the player can read
	if arm_hurt:
		spread *= 2.0
	var a: float = _rng.randf() * TAU
	var r: float = spread * sqrt(_rng.randf())
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	target = GrenadierLob.ground(space, target + Vector3(cos(a) * r, 0.0, sin(a) * r))
	var m: Transform3D = body.muzzle_transform()
	var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)
	gravity *= g.gravity_scale
	var v: Vector3 = GrenadierLob.solve(space, m.origin, target, config.lob_flight_time, gravity, ballistic_exclude(),
			g.muzzle_velocity)
	if v == Vector3.ZERO:
		_shot_timer = 0.6  # no clear arc from here: try again in a moment
		return
	Grenades.launch(g, config.weapon, m.origin, v, self)
	last_lob_target = target
	lobs += 1
	if config.lob_marker:
		var hv: float = Vector2(v.x, v.z).length()
		var t: float = Vector2(target.x - m.origin.x, target.z - m.origin.z).length() / maxf(hv, 0.1)
		var at: Node = get_parent() if get_parent() else get_tree().root
		GrenadierLob.mark(at, target, g.blast_radius * GrenadierLob.RING_SHARE, t)
	ammo -= 1
	_rounds_this_engagement += 1
	Sfx.play_at(_shot_bank(), m.origin, config.weapon.shot_volume_db, 0.05)
	_show_flash(m)
	body.flinch(-global_basis.z, 0.4, false)
	EventBus.shot_fired.emit(self, m.origin, v.normalized())
	_callout(&"grenadier_lob")
	_burst_left -= 1
	_shot_timer = config.fire_interval
	if _burst_left <= 0:
		_shot_timer = config.burst_pause * _rng.randf_range(0.7, 1.4) * (1.0 + suppression)
		if squad and _rng.randf() < 0.5:
			_release_token()


## The enemy's own shot bank for his gun, else the operative's for the same gun.
func _shot_bank() -> StringName:
	var w: WeaponData = config.weapon
	var own: StringName = StringName("enemy_" + w.sound_prefix + "shot")
	return own if not Sfx.bank(own).is_empty() else StringName(w.sound_prefix + "shot")


func _aim_error(p: CharacterBody3D) -> float:
	var settle: float = lerpf(1.7, 1.0, clampf(_seen_for / maxf(config.aim_settle_time, 0.01), 0.0, 1.0))
	var e: float = config.aim_error_deg * settle * (1.0 + 2.2 * suppression) * (1.0 + p.velocity.length() / 6.0)
	# A bigger silhouette is easier to hit: the same aim error covers less of it.
	if p is Player:
		e /= maxf((p as Player).body.stat(&"profile"), 0.3)
	e *= aim_scale
	if arm_hurt:
		e *= 2.2
	if limping:
		e *= 1.2
	# The first rounds of an engagement go wide: a warning the player can read.
	if _rounds_this_engagement < 3:
		e *= 2.4
	return e


func _fire_at(target: Vector3, error_deg: float) -> void:
	_fire_from(body.muzzle_transform(), target, error_deg)


## A round (or a shotgun's pellets) from muzzle `m` (a Hornet's left Glock
## fires from his left hand); `sound` off for every other round of a
## switched pistol, so its 3D voices aren't all taken.
func _fire_from(m: Transform3D, target: Vector3, error_deg: float, sound: bool = true) -> void:
	var dir: Vector3 = (target - m.origin).normalized()
	var w: WeaponData = config.weapon
	var volley: int = 0
	var tracer: bool = _rounds_this_engagement % 2 == 0
	for i: int in maxi(w.pellets, 1):
		var d: Vector3 = Ballistics.random_in_cone(dir, error_deg, _rng)
		if w.pellets > 1:
			d = Ballistics.pattern_dir(d, w.pattern_deg, i, w.pellets, _rng.randf() * TAU, _rng)
		var id: int = Ballistics.fire(w, m.origin, d, self, m.origin if tracer and i == 0 else Vector3.INF, volley)
		if volley == 0:
			volley = id
	ammo -= 1
	_rounds_this_engagement += 1
	if sound:
		Sfx.play_at(_shot_bank(), m.origin, w.shot_volume_db, 0.05)
	_show_flash(m)
	body.flinch(-global_basis.z, 0.25, false)
	EventBus.shot_fired.emit(self, m.origin, dir)


func _blind_burst(p: CharacterBody3D) -> void:
	if ammo <= 0:
		_start_reload()
		return
	_fire_at(p.global_position + Vector3(_rng.randf_range(-3, 3), _rng.randf_range(0.5, 2.5), _rng.randf_range(-3, 3)), 6.0)
	_shot_timer = config.fire_interval * 1.3
	if _rng.randf() < 0.15:
		_shot_timer = 1.2


func _start_reload() -> void:
	if _reloading > 0.0:
		return
	_reloading = config.reload_time
	ammo = config.magazine
	_burst_left = 0
	body.play_reload()
	Sfx.play_at(&"enemy_reload", body.chest_position(), -6.0)
	if _rng.randf() < 0.5:
		_callout(&"reload")
	_release_token()


func _release_token() -> void:
	if _has_token and squad:
		squad.release_token(self)
	_has_token = false


# ------------------------------------------------------------------ movement

func _go(target: Vector3) -> void:
	# Even assigning the same target clears the path. Keep a route in
	# progress when the squad repeats its order. The agent handles map
	# changes and leaving the path. A stuck man still gets a fresh route.
	if target == _move_target and _stuck_for <= 0.0 and nav.get_current_navigation_path_index() > 0 \
			and not nav.is_navigation_finished():
		return
	_move_target = target
	nav.target_position = target


func _stop() -> void:
	_move_target = Vector3.INF


func _pick_flee_point() -> void:
	var p := combat_target()
	var away: Vector3 = (global_position - (p.global_position if p else global_position + Vector3.FORWARD)).normalized()
	_go(global_position + away.rotated(Vector3.UP, _rng.randf_range(-0.7, 0.7)) * _rng.randf_range(6.0, 12.0))


func _move(delta: float, rescue_velocity: Vector3 = Vector3.INF) -> void:
	var speed: float = 0.0
	var run: bool = false
	if rescue_velocity.is_finite():
		run = rescue_velocity != Vector3.ZERO
	elif not passive and _move_target != Vector3.INF:
		match state:
			State.COMBAT, State.ALERT:
				if boss:
					run = true
					speed = boss.speed()
				elif melee:
					run = true
					speed = melee.speed() * (1.0 if state == State.COMBAT else 0.55)
				elif flamer:
					run = body.stance == &"run"
					speed = flamer.speed() * (1.0 if state == State.COMBAT else 0.7) if run else config.walk_speed
				elif mg:
					run = body.stance == &"run"
					speed = mg.speed() if run else config.walk_speed
				else:
					run = body.stance == &"run"
					speed = config.run_speed if run else config.walk_speed
			State.FLEE:
				speed = config.run_speed * 1.1
				if arm_lost:
					var reserve := clampf(_panic_left / maxf(0.01, Gore.config.panic_run_time), 0.0, 1.0)
					speed *= (0.28 + 0.72 * reserve) * (0.87 + 0.13 * sin(_state_time * 10.0))
				run = true
			State.CRAWL:
				var pose := body.injury_pose()
				var pull := 0.5 - 0.5 * cos(2.0 * pose.stride)
				speed = Gore.config.crawl_speed * (0.24 + 1.52 * pull)
				if pose.spinal or arm_lost:
					speed *= 0.54
				if _buckle_left > 0.0 or pose.both_hands:
					speed = 0.0
			_:
				speed = 0.0
		if limping and state != State.CRAWL:
			speed *= 0.5
		if arrows:
			speed *= arrows.pace()
	var want: Vector3 = Vector3.ZERO
	if speed > 0.0 and not nav.is_navigation_finished():
		var next: Vector3 = nav.get_next_path_position()
		var to: Vector3 = next - global_position
		to.y = 0.0
		if to.length() > 0.05:
			want = to.normalized() * speed
		if global_position.distance_to(_move_target) < nav.target_desired_distance + 0.2:
			_move_target = Vector3.INF
	elif speed > 0.0 and nav.get_navigation_map().is_valid() == false:
		var to2: Vector3 = _move_target - global_position
		to2.y = 0.0
		if to2.length() > 0.8:
			want = to2.normalized() * speed
	if melee and state == State.COMBAT and not passive:
		# Straight over low walls, the lunge, standing still for the chop.
		var mv: Vector3 = melee.want_velocity()
		if mv != Vector3.INF:
			want = mv
	if flamer and state == State.COMBAT and not passive:
		var fv: Vector3 = flamer.want_velocity()
		if fv != Vector3.INF:
			want = fv
	if mg and (state == State.COMBAT or state == State.ALERT) and not passive:
		var mgv: Vector3 = mg.want_velocity()
		if mgv != Vector3.INF:
			want = mgv
	if boss and state == State.COMBAT and not passive:
		var bv: Vector3 = boss.want_velocity()
		if bv != Vector3.INF:
			want = bv
	if rescue_velocity.is_finite():
		want = rescue_velocity
	if burn_left <= 0.0 and want != Vector3.ZERO and _knock.length_squared() < 0.01:
		want = FuelFire.steer(global_position, want)
	if stun_left > 0.0 or (arrows and arrows.root_left > 0.0):
		want = Vector3.ZERO
	if want == Vector3.ZERO and absf(velocity.x) < 0.001 and absf(velocity.z) < 0.001 \
			and is_on_floor() and _knock.length_squared() < 0.0001 and not launched \
			and global_position.distance_squared_to(_settled_pos) < 1e-6:
		body.set_motion(Vector3.ZERO)
		return
	var horizontal: Vector3 = Vector3(velocity.x, 0, velocity.z).move_toward(want, (20.0 if (melee or flamer) else 14.0) * delta)
	if _knock.length_squared() > 0.01:
		# Shoved: the push wins over his own legs until it dies away.
		horizontal = _knock
		# In the air nothing but drag slows him.
		_knock = _knock.move_toward(Vector3.ZERO, KNOCK_DECAY * (0.1 if _launch_air else 1.0) * delta)
	var g: float = _launch_gravity if _launch_air else GRAVITY
	var vy: float = velocity.y - g * delta if (not is_on_floor() or velocity.y > 0.0) else -0.5
	var pre_knock: Vector3 = _knock
	velocity = Vector3(horizontal.x, vy, horizontal.z)
	var before_pos: Vector3 = global_position
	var pre_velocity: Vector3 = velocity
	move_and_slide()
	if launched and _launch_air and _through_glass(pre_knock, pre_velocity):
		return
	if launched and _launch_air and not _launch_wall_hit and _launch_wall_damage > 0.0 \
			and is_on_wall() and pre_knock.length() > 4.5:
		for i: int in get_slide_collision_count():
			var c: KinematicCollision3D = get_slide_collision(i)
			var n: Vector3 = c.get_normal()
			if absf(n.y) < 0.4:
				_launch_wall_hit = true
				var at: Vector3 = body.chest_position()
				Sfx.play_at(&"impact_concrete", at, 1.0, 0.08)
				Sfx.play_at(&"body_fall", at, 1.5, 0.1)
				Gore.spray(at, n, 1.1, 6)
				# The blood stays on the wall where he hit it.
				Gore.splat(Vector3(c.get_position().x, at.y, c.get_position().z) + n * 0.02, n, clampf(pre_knock.length() / 18.0, 0.35, 0.9))
				if _launch_burst_speed > 0.0 and pre_knock.length() >= _launch_burst_speed:
					# Thrown that hard into a wall, the body comes apart (the gore model's gibbing).
					burst(n * 3.0 + Vector3.UP * 1.5)
					return
				_launch_stun += 0.45
				_knock = Vector3(pre_knock.x, 0.0, pre_knock.z).bounce(Vector3(n.x, 0.0, n.z).normalized()) * 0.35
				health -= _launch_wall_damage
				if health <= 0.0:
					velocity = n * 2.2 + Vector3.UP * 1.4
					die(null, &"chest", &"impact")
					return
				break
	if is_on_floor():
		if _fall_peak > -INF:
			var drop: float = _fall_peak - global_position.y
			_fall_peak = -INF
			# A launch with its own landing (a crunch on the floor) settles it there.
			if drop > FALL_SAFE and not (launched and _launch_land_crunch > 0.0):
				health -= 50.0 + (drop - FALL_SAFE) * FALL_DAMAGE_PER_M
				Sfx.play_at(&"body_fall", global_position + Vector3.UP * 0.3, 3.0, 0.1)
				if health <= 0.0:
					Gore.spray(body.chest_position(), Vector3.UP, 1.3, 10)
					Sfx.play_at(&"impact_flesh", body.chest_position(), 3.0, 0.1)
					die(null, &"chest", &"impact")
					return
	else:
		_fall_peak = maxf(_fall_peak, global_position.y)
	if is_on_floor() and want == Vector3.ZERO and _knock.length_squared() < 0.0001 and not launched \
			and absf(velocity.x) < 0.001 and absf(velocity.z) < 0.001 \
			and before_pos.distance_squared_to(global_position) < 1e-6:
		_settled_pos = global_position
	else:
		_settled_pos = Vector3.INF
	if launched:
		body.set_motion(Vector3.ZERO)
		return
	var flamer_locked: bool = flamer != null and (flamer.is_spraying() or flamer.is_igniting())
	var mg_locked: bool = mg != null and mg.is_stationary()
	if horizontal.length() > (0.05 if state == State.CRAWL else 0.3) and (run or state == State.FLEE or state == State.CRAWL or not sees_player) and not (boss and boss.is_busy()) and not flamer_locked and not mg_locked:
		_turn_toward(atan2(horizontal.x, horizontal.z), delta)
	var local: Vector3 = global_basis.inverse() * horizontal
	body.set_motion(local)


func _turn_toward(yaw: float, delta: float) -> void:
	_yaw = rotate_toward(_yaw, yaw, deg_to_rad(config.turn_speed_deg) * delta)
	rotation.y = _yaw


## Faces `yaw` at once (spawning).
func face(yaw: float) -> void:
	_yaw = yaw
	rotation.y = yaw


# ------------------------------------------------------------------ fire, bleeding, flash

func _update_burn(delta: float) -> void:
	if burn_left <= 0.0:
		return
	burn_left -= delta
	health -= burn_dps * delta
	charred = minf(charred + delta * 0.12, 1.0)
	body.set_char(charred)
	morale -= delta * 0.15
	if health <= 0.0:
		burn_left = 0.0
		die(last_hit, &"chest", &"burn")
		if last_hit:
			EventBus.target_hit.emit(&"kill", last_hit)
	elif state == State.COMBAT and morale < 0.4:
		_enter(State.FLEE)


## Beats per second of a man bleeding out, how fast the pressure falls
## (alive / heart stopped), and how long a stump goes on.
const BLEED_HEART_HZ: float = 2.3
const BLEED_PRESSURE_TIME: float = 2.2
const BLEED_PRESSURE_TIME_DEAD: float = 0.55
const BLEED_TIME: float = 5.0


func _bleed_out() -> void:
	var hit := _bleed_hit if _bleed_hit else last_hit
	die(hit, _bleed_zone if _bleed_zone != &"" else &"stomach", &"bleed")
	if hit:
		EventBus.target_hit.emit(&"kill", hit)


func _source_point(b: Bleeder) -> Vector3:
	if b.zone != &"":
		return body.hitboxes[b.zone].to_global(b.local_point)
	return body.cut_point(b.part)


func _update_bleeders(delta: float) -> void:
	if _bleeders.is_empty():
		_pulse = 0.0
		return
	# All wounds share one heartbeat, even when opened by different volleys.
	var before: float = _pulse
	_pulse = fposmod(_pulse + delta * BLEED_HEART_HZ, 1.0)
	var push: float = sin(_pulse / 0.35 * PI) if _pulse < 0.35 else 0.0
	var beat: bool = before < 0.17 and _pulse >= 0.17
	var floor_y: float = global_position.y
	var most: bool = Gore.is_maximum()
	var stump_time: float = Gore.config.stump_time if most else BLEED_TIME
	var pressure_time: float = BLEED_PRESSURE_TIME if alive else (Gore.config.dead_pressure_time if most else BLEED_PRESSURE_TIME_DEAD)
	var amount: float = Gore.config.blood_amount
	for i: int in range(_bleeders.size() - 1, -1, -1):
		var b := _bleeders[i]
		b.age += delta
		if b.age >= (b.time if b.time > 0.0 else stump_time):
			_bleeders.remove_at(i)
			continue
		# Between pulses only the slow drip can contribute.
		var flow: float = b.strength * exp(-b.age / pressure_time) * push if push > 0.0 else 0.0
		if flow > 0.04:
			b.owed += delta * (20.0 + 150.0 * flow) * amount
			var n: int = floori(b.owed)
			if n > 0:
				b.owed -= float(n)
				b.count += n
				# One in six is traced: they mark where the stream comes down.
				var point: Vector3
				var axis: Vector3
				if b.zone == &"":
					var t := body.stump(b.part)
					point = t.origin
					axis = t.basis.y
				else:
					var part := body.hitboxes[b.zone]
					point = part.to_global(b.local_point)
					axis = (part.global_basis * b.local_dir).normalized()
				Gore.spurt(point, axis, 1.0 + 3.8 * flow, n, 1 if b.count % 6 < n else 0, velocity, floor_y)
				if beat and flow > 0.1:
					Gore.pulse(point, axis, 1.0 + 3.8 * flow, lerpf(0.13, 0.42, minf(flow, 1.0)), velocity, floor_y)
		else:
			b.owed += delta * 2.5 * b.strength * amount
			if b.owed >= 1.0:
				b.owed -= 1.0
				Gore.drip(_source_point(b), 0.012)


func _show_flash(m: Transform3D) -> void:
	# Preserve the two existing random draws and their order.
	var roll: float = _rng.randf() * TAU
	var size: float = _rng.randf_range(0.8, 1.2) * config.weapon.flash_scale
	_flash.fire(m, config.weapon.flash_color, size, roll, 0.04)


## A callout for `situation` (VoiceLines.LINES). Through the squad, which
## keeps them from talking over each other unless `force`.
func _callout(situation: StringName, force: bool = false, index: int = -1) -> String:
	if squad:
		return squad.callout(self, situation, force, index)
	return speak(situation, index)


## Says one of the lines for `situation` (`index` < 0: one he recorded, not
## the one just heard) in his voice, from his head, with the subtitle in
## English whatever he speaks. Returns the subtitle, or "" if he can't speak
## (dead, no such line, or all the nearby voices are busy).
func speak(situation: StringName, index: int = -1) -> String:
	var lines: Array = VoiceLines.LINES.get(situation, [])
	if lines.is_empty() or not alive or not Sfx.claim_voice(mouth, situation):
		return ""
	var who: StringName = voice
	var i: int = index if index < lines.size() else -1
	if i < 0:
		i = VoiceBank.pick_line(who, situation, _rng)
		if i < 0:
			who = _fallback_voice
			i = VoiceBank.pick_line(who, situation, _rng)
		if i < 0:
			i = _rng.randi() % lines.size()
	var stream: AudioStream = VoiceBank.get_clip(who, situation, i)
	if not stream and who != _fallback_voice:
		stream = VoiceBank.get_clip(_fallback_voice, situation, i)
	if mouth:
		mouth.stream = stream if stream else VoiceBank.CHIRP
		mouth.volume_db = 3.0 if stream else -3.0
		mouth.pitch_scale = Sfx.world_pitch(0.02)
		Sfx.voice(mouth)
	var text: String = lines[i]
	Sfx.line_spoken(situation, global_position, stream.get_length() if stream else 0.5)
	_subtitle(text, stream, stream != null and VoiceLines.is_cantonese(situation, i))
	return text


## A cry from his mouth (pain, dying), in his own voice where he recorded
## that bank (VoiceLines.VOCALS), else one of Sfx's. Some have a word or two
## in them, and those are subtitled.
func vocal(bank: StringName, volume_db: float = 0.0, pitch_rand: float = 0.12) -> void:
	if not Sfx.claim_voice(mouth, bank, true):
		return
	var cry: StringName = &"burn_scream" if bank == &"death_scream" and is_burning() else bank
	var i: int = VoiceBank.pick_line(voice, cry, _rng)
	if i >= 0:
		mouth.stream = VoiceBank.get_clip(voice, cry, i)
		var words: String = VoiceLines.VOCALS[cry][i]
		if words != "":
			_subtitle(words, mouth.stream, true)
		pitch_rand *= 0.35  # still him
	else:
		var streams: Array = Sfx.bank(bank)
		if streams.is_empty():
			return
		mouth.stream = streams[_rng.randi() % streams.size()]
	mouth.volume_db = volume_db
	mouth.pitch_scale = Sfx.world_pitch(pitch_rand)
	Sfx.voice(mouth)


func _subtitle(text: String, clip: AudioStream, cantonese: bool) -> void:
	spoke_cantonese = cantonese
	EventBus.callout.emit(config.callsign, text, global_position, clip.get_length() if clip else 0.0, cantonese)


func _build_mouth() -> void:
	_fallback_voice = VoiceLines.VOICES[_rng.randi() % VoiceLines.VOICES.size()]
	if voice == &"":
		voice = VoiceBank.pick_voice(config.voice_pool, _fallback_voice, _rng)
	mouth = AudioStreamPlayer3D.new()
	mouth.name = "Mouth"
	mouth.bus = &"Voice"
	mouth.unit_size = MOUTH_UNIT_SIZE
	mouth.max_distance = 90.0
	mouth.attenuation_filter_cutoff_hz = 12000.0
	body.head_anchor().add_child(mouth)
	mouth.position = Vector3(0, 0.06, 0.08)
