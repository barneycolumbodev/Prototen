class_name PlayerClinch
extends Node
## The Clinch (RB; docs/design.md §5.7c, docs/clinch-plan.md). The GS-2's
## left prosthetic hand has an MR clutch in its finger joints: once it closes
## on a collar the fluid stiffens and the grip locks without muscle. The
## forearm actuators lift; that's the Grip (usable strength).
##
## RB on a man whose Brace (EnemyConfig × wounds, stagger, from behind,
## panic; zero in the air or in a chop's wind-up) is within your Grip takes
## him: a decision window of slow time, then (owner, 2026-11-29) a human
## shield: he's spun round with his back to you, your left hand round his
## neck, for 5 s or more (longer the more your Grip clears his Brace), his
## squad holding fire half a second and then shooting into him; what goes
## through him is weaker. Your sidearm comes up on its own, over his right
## shoulder (only a sidearm fires; it reloads itself). Above your Grip, RB is
## the Collar Check (a stiff-arm: aim off-line, a stagger, a lower Brace).
##
## While you hold him: RB throws (where you aim picks it: level, the Throw:
## he tumbles limp and the first wall or floor he hits breaks him; high, the
## Toss; low, the Spike or, in the air, the Meteor), RB held overcharges it.
## A throw is a wind-up and a heave (owner, 2026-11-30): the shoulders coil
## and swing him across, then the body unwinds, steps into it and the left
## arm goes out after him; you stay on your feet (no dive);
## A is the Launch (a boot in the back of his knee, a boot on his back, and
## you go up and back into the dropkick's dive stance while he's left face
## down); X fires an M32 shell into his back and kicks him at his friends;
## B slide-surfs on him; R3 knifes him (a Flamer's can hisses and cooks off);
## LB with the HV-3 vents the swarm into him, with the KR-5 carries him on
## the burn. Down on one knee, the boss is the top of it: RB executes him.
## Leaping dogs are caught by the scruff and punted.
##
## Runs in the player's own time (player_boost), after the player has moved.

signal grabbed(target: Node3D)
signal thrown(target: Node3D, move: StringName)
signal collar_checked(target: Enemy)

enum Phase { IDLE, CHECK, HOLD, SPIKE, METEOR, SURF, VENT, WRENCH, LAUNCH, GRENADE, STRUGGLE }
## How the man is held: on his feet by the collar (LIVE), a ragdoll (the
## mesh arm's limp man, a corpse: LIMP), or a dog by the scruff.
enum Grip { LIVE, LIMP, DOG }

const HANDS: PackedScene = preload("res://assets/characters/fp_execution/execution_hands.gltf")
## The left shoulder (camera space): the forearm points from it to the hand.
const SHOULDER_L: Vector3 = Vector3(-0.24, -0.5, 0.1)
## Where the open hand waits before it reaches, and the stiff-arm's thrust (camera space).
const HAND_REST: Vector3 = Vector3(-0.3, -0.6, -0.22)
const HAND_THRUST: Vector3 = Vector3(-0.12, -0.24, -0.62)

var player: Player
var cfg: ClinchConfig = preload("res://data/player/clinch_default.tres")
var phase: Phase = Phase.IDLE
var grip_mode: Grip = Grip.LIVE
## Who's in the grip (a man or a dog).
var victim: Enemy
var dog: AttackDog
var hunter: HunterKiller
var struggle_taps := 0
var struggle_time := 0.0
var _brace_hand: Node3D
## Player seconds since the grab, and in the current phase.
var hold_t: float = 0.0
var phase_t: float = 0.0
## The HUD's prompt under the crosshair: &"" (none), &"clinch", &"catch",
## &"braced" (with `prompt_brace` against `grip()`), &"wrench".
var prompt: StringName = &""
var prompt_target: Node3D
var prompt_brace: float = 0.0
## Counts and the last move (tests, demos, the HUD).
var grabs: int = 0
var checks: int = 0
var throws: int = 0
var kills: int = 0
var last_move: StringName = &""

var _rb_down: float = -1.0
var _pull_from: Vector3 = Vector3.INF
var _ambush_scale: float = 1.0
var _bonus: float = 1.0
var _lunge_left: float = 0.0
var _lunge_dir: Vector3 = Vector3.ZERO
var _hands: Node3D
var _grip_hand: Node3D
var _hand_k: float = 0.0
var _hand_goal: Vector3 = HAND_REST
var _domino: DropkickConfig
var _spike_from: Transform3D
var _meteor_y: float = 0.0
var _spear: bool = false
var _spear_dir: Vector3 = Vector3.FORWARD
var _spear_speed: float = 0.0
var _vent_hive: HarvesterHive
var _wrench_boss: Enemy
var _knife_left: float = -1.0
## The blade is in his neck, and comes out when `_knife_left` runs out.
var _knife_in: bool = false
var _smear_at: Vector3 = Vector3.INF
var _thrown_at_ms: int = 0
var _thrown_move: StringName = &""
## The man just thrown: not offered as a catch for a moment (physics frames).
var _last_thrown: Node = null
var _last_thrown_ms: int = 0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
## Real seconds left of the decision window (-1: none running).
var _window_left: float = -1.0
## Player seconds this hold lasts (ClinchConfig.hold_time + the Grip's margin).
var _hold_total: float = 5.0
## His yaw when he was taken (the grab spins him round from it).
var _pull_yaw: float = 0.0
## Rounds his squad put through him (shot ids, newest last), and how many of
## them reached the operative (tests, HUD).
var _through: PackedInt32Array = PackedInt32Array()
var _delivered: PackedInt32Array = PackedInt32Array()
## shot id -> [energy out of him (J), direction, exit point, physics frame].
var _pending_through: Dictionary[int, Array] = {}
var shield_hits: int = 0
## The Launch: the knee kick has landed.
var _kneed: bool = false
## The grenade: the M32's slot, the gun to go back to, the shell in, the kick.
var _gren_slot: int = -1
var _gren_back: int = -1
var _gren_stowed: bool = false
var _gren_shot: bool = false
var _gren_kicked: bool = false
var _jam: float = 0.0
var _jam_goal: float = 0.0
## The throw's wind-up and heave (ClinchConfig Heave): RB let go before the
## wind-up is done (the throw waits for it); player seconds since the release
## (-1: none); how far the coil was at the release; the hand's path out.
var _release_queued: bool = false
var _heave_r: float = -1.0
var _heave_coil: float = 0.0
var _heave_from: Vector3 = HAND_REST
var _hand_now: Vector3 = HAND_REST
var _fingers: Array[Node3D] = []
var _finger_rest: Array[Quaternion] = []


func _ready() -> void:
	_rng.randomize()
	player = get_parent() as Player
	if player and player.clinch_config:
		cfg = player.clinch_config
	if player:
		player.hit_interceptors.append(_shield_interceptor)


func _exit_tree() -> void:
	_end_window()
	if is_instance_valid(_hands):
		_hands.queue_free()


# ------------------------------------------------------------------ queries

## The Grip: usable strength (docs/design.md §5.7c).
func grip() -> float:
	return player.body.usable_strength() if player and player.body else 1.0


## Holding something (a man, a corpse, a dog), in any phase.
func is_holding() -> bool:
	return (victim != null or dog != null) and phase != Phase.IDLE and phase != Phase.CHECK and phase != Phase.WRENCH


## A, B, the sprint and the R3 strike are the Clinch's (the hold itself; not
## the slide-surf, where the slide is yours).
func blocks_moves() -> bool:
	return phase == Phase.STRUGGLE or phase == Phase.HOLD or phase == Phase.SPIKE or phase == Phase.VENT or phase == Phase.METEOR \
			or phase == Phase.LAUNCH or phase == Phase.GRENADE


## The man held on his feet (not a corpse, not a dog), or null.
func held_enemy() -> Enemy:
	if is_holding() and victim and is_instance_valid(victim) and victim.alive and victim.clinched:
		return victim
	return null


## His squad holds fire for the first half second of the grab.
func squad_holds_fire() -> bool:
	return phase == Phase.STRUGGLE or (held_enemy() != null and hold_t < cfg.squad_hold_fire)


## The left hand is out (on a collar, a scruff, the boss's arm, or the stiff-arm).
func hand_out() -> bool:
	return _hand_k > 0.05


## 0..1 how far the left hand is out (the gun's one-handed pose follows it).
func hand_amount() -> float:
	return _hand_k


## What the gun may do while holding (PlayerWeapon): &"none" (not holding),
## &"sidearm" (a sidearm is up: it fires over his shoulder), &"busy" (any
## other gun, or the Clinch is in the middle of a move: no fire, no sights).
func fire_mode(data: WeaponData) -> StringName:
	if phase == Phase.STRUGGLE:
		return &"busy"
	if data != null and (coil_amount() > 0.0 or (_heave_r >= 0.0 and _heave_r < cfg.heave_follow * 0.55)):
		return &"busy"  # both hands in the throw
	if not is_holding() or data == null:
		return &"none"
	if phase == Phase.SPIKE or phase == Phase.METEOR or phase == Phase.LAUNCH or phase == Phase.GRENADE:
		return &"busy"
	return &"sidearm" if data.sidearm else &"busy"


## How far the throw's wind-up has coiled (0 none, 1 a tap's, up to
## 1 + coil_overcharge held to the Overcharge).
func coil_amount() -> float:
	if phase != Phase.HOLD or _rb_down < 0.0:
		return 0.0
	var k: float = clampf(_rb_down / maxf(cfg.heave_windup, 0.01), 0.0, 1.0)
	k = k * k * (3.0 - 2.0 * k)
	if grip_mode == Grip.DOG or cfg.overcharge_hold <= cfg.heave_windup:
		return k
	var over: float = clampf((_rb_down - cfg.heave_windup) / (cfg.overcharge_hold - cfg.heave_windup), 0.0, 1.0)
	return k + over * cfg.coil_overcharge


## 0..1 how far the sidearm is swung out of the throw's way (PlayerWeapon):
## half of it tucked in on the coil, all of it on the heave, back after.
func heave_amount() -> float:
	if _heave_r < 0.0:
		return minf(coil_amount(), 1.0) * 0.5
	var snap: float = _ease_out(_heave_r / maxf(cfg.heave_snap, 0.01))
	return lerpf(minf(_heave_coil, 1.0) * 0.5, 1.0, snap) * (1.0 - _heave_back())


## 0..1 the heave coming back to rest after the snap.
func _heave_back() -> float:
	var b: float = clampf((_heave_r - cfg.heave_snap) / maxf(cfg.heave_follow - cfg.heave_snap, 0.01), 0.0, 1.0)
	return b * b * (3.0 - 2.0 * b)


static func _ease_out(x: float) -> float:
	var c: float = clampf(x, 0.0, 1.0)
	return 1.0 - (1.0 - c) * (1.0 - c) * (1.0 - c)


## 0..1 how far the M32 is jammed into his back (the grenade; PlayerWeapon's pose).
func jam_amount() -> float:
	return _jam


## X would fire a shell into him now (a man on his feet, an M32 with a round).
func grenade_ready() -> bool:
	return phase == Phase.HOLD and held_enemy() != null and grip_mode == Grip.LIVE \
			and player.weapon() != null and player.weapon().grenade_slot() >= 0 and _knife_left < 0.0


## A would launch off him now.
func launch_ready() -> bool:
	return phase == Phase.HOLD and grip_mode != Grip.DOG and _knife_left < 0.0


## A round from his squad went through the man held (Enemy.on_part_hit):
## noted, with what's left of it when it came out of him. If it's heading at
## you it lands (`_deliver_through`), even when his back is so close to you
## that the round leaves him inside your body's collision.
func note_through(hit: BallisticHit) -> void:
	_through.append(hit.shot_id)
	if _through.size() > 48:
		_through.remove_at(0)
	_pending_through[hit.shot_id] = [hit.energy_out, hit.direction, hit.exit_point, Engine.get_physics_frames()]


## Player.hit_interceptors: a round that came through him is weaker still
## (tumbling, broken up by bone): × shield_pass_share of what's left.
func _shield_interceptor(hit: BallisticHit, amount: float) -> float:
	if _delivered.has(hit.shot_id):
		return 0.0  # it already landed (_deliver_through)
	if _through.has(hit.shot_id):
		_pending_through.erase(hit.shot_id)
		shield_hits += 1
		return amount * cfg.shield_pass_share
	return amount


## Rounds that came out of him toward you and didn't strike your collision a
## couple of ticks later land now.
func _deliver_through() -> void:
	if _pending_through.is_empty():
		return
	var now: int = Engine.get_physics_frames()
	var axis: Vector3 = player.global_position
	for id: int in _pending_through.keys():
		var e: Array = _pending_through[id]
		var at_frame: int = e[3]
		if now - at_frame < 2:
			continue
		_pending_through.erase(id)
		var energy: float = e[0]
		var dir: Vector3 = e[1]
		var from: Vector3 = e[2]
		# Does its line pass through the operative (a 0.45 m column, 0-1.9 m up)?
		var to_axis: Vector3 = Vector3(axis.x - from.x, 0.0, axis.z - from.z)
		var flat: Vector3 = Vector3(dir.x, 0.0, dir.z)
		if flat.length() < 0.01 or energy <= 0.0:
			continue
		flat = flat.normalized()
		var along: float = to_axis.dot(flat)
		if along < -0.45 or along > 1.0 or (to_axis - flat * along).length() > 0.45:
			continue
		var y: float = from.y + dir.y / maxf(Vector2(dir.x, dir.z).length(), 0.01) * along - axis.y
		if y < 0.0 or y > 1.9 or player.dead or player.invulnerable:
			continue
		_delivered.append(id)
		if _delivered.size() > 48:
			_delivered.remove_at(0)
		shield_hits += 1
		player.take_damage(energy * 0.001 * player.body.stat(&"damage_per_kj") * cfg.shield_pass_share, -dir)


## Point-blank into the man in the grip, from `eye` (world): the GX-4 goes
## this way. Vector3.ZERO if nobody's held.
func point_blank_dir(eye: Vector3) -> Vector3:
	if not is_holding() or victim == null or not is_instance_valid(victim):
		return Vector3.ZERO
	var at: Vector3 = victim.body.bone_position(&"spine") if victim.body else victim.global_position + Vector3.UP
	return (at - eye).normalized()


## 0..1 of the hold used (the HUD's ring).
func hold_fraction() -> float:
	var total: float = cfg.dog_hold_time if grip_mode == Grip.DOG else _hold_total
	return clampf(hold_t / maxf(total, 0.01), 0.0, 1.0)


## 0..1 how far RB has been held toward the Overcharge.
func overcharge_fraction() -> float:
	return clampf(_rb_down / maxf(cfg.overcharge_hold, 0.01), 0.0, 1.0) if _rb_down >= 0.0 else 0.0


## The throw RB would make now: &"throw", &"alley_oop" (the Toss), &"spike" (&"meteor" in the air).
func throw_kind() -> StringName:
	var p: float = rad_to_deg(player.pitch)
	if p < cfg.spike_pitch_deg:
		return &"spike" if player.is_on_floor() else &"meteor"
	if p > cfg.alley_pitch_deg and grip_mode != Grip.DOG:
		return &"alley_oop"
	return &"throw"


## Throw speed for this body (m/s): usable strength ÷ strength_ref × √impact.
func throw_speed() -> float:
	var b: BodyModel = player.body
	return cfg.throw_speed * b.usable_strength() / maxf(cfg.strength_ref, 0.1) * sqrt(b.stat(&"impact"))


## Player seconds a hold on a man braced at `brace` lasts: at least
## `hold_time`, up to `hold_bonus` more as your Grip clears his Brace.
func hold_seconds(brace: float) -> float:
	var margin: float = clampf((grip() - brace) / maxf(cfg.hold_margin_ref, 0.01), 0.0, 1.0)
	return cfg.hold_time + cfg.hold_bonus * margin


## Real seconds of the decision window: processing stretches it (RX-9's curve).
func window_seconds() -> float:
	var p: float = player.body.stat(&"processing") if player and player.body else 1.0
	return clampf(cfg.window_time * p / maxf(cfg.window_processing_ref, 0.01), cfg.window_min, cfg.window_max)


# ------------------------------------------------------------------ the tick

func _physics_process(delta: float) -> void:
	if player == null or player.body == null:
		return
	var dt: float = delta * TimeControl.player_boost()
	_deliver_through()
	var live: bool = player.input_enabled and not player.dead and not player.look_blocked and not get_tree().paused
	var pressed: bool = live and Input.is_action_just_pressed(&"clinch")
	var released: bool = live and Input.is_action_just_released(&"clinch")
	phase_t += dt
	if phase != Phase.IDLE and phase != Phase.CHECK and phase != Phase.WRENCH and (player.dead or not player.input_enabled):
		cancel()
		return
	match phase:
		Phase.IDLE:
			_update_prompt()
			if pressed:
				_press()
		Phase.STRUGGLE:
			_struggle(TimeControl.real_delta(delta))
		Phase.CHECK:
			prompt = &""
			if phase_t >= cfg.check_time:
				_set_phase(Phase.IDLE)
				_hand_goal = HAND_REST
		Phase.HOLD:
			prompt = &""
			_hold(dt, pressed, released, live)
		Phase.SPIKE:
			_spike_frame()
		Phase.METEOR:
			_meteor_frame(dt)
		Phase.SURF:
			_surf_frame()
		Phase.VENT:
			_vent_frame()
		Phase.WRENCH:
			_wrench_frame()
		Phase.LAUNCH:
			_launch_frame()
		Phase.GRENADE:
			_grenade_frame()
	if _lunge_left > 0.0:
		_lunge_left -= dt
		var along: float = Vector3(player.velocity.x, 0.0, player.velocity.z).dot(_lunge_dir)
		if along < cfg.lunge_speed:
			player.velocity += _lunge_dir * (cfg.lunge_speed - along)


func _process(delta: float) -> void:
	if player == null:
		return
	var real: float = TimeControl.real_delta(delta)
	if _window_left >= 0.0:
		_window_left -= real
		if _window_left < 0.0 or phase != Phase.HOLD:
			_end_window()
	if _heave_r >= 0.0:
		_heave_r += delta * TimeControl.player_boost()
		if _heave_r >= cfg.heave_follow:
			_heave_r = -1.0
	_body_motion()
	var want: float = 1.0 if (is_holding() or phase == Phase.STRUGGLE or phase == Phase.CHECK or phase == Phase.WRENCH or _heave_r >= 0.0) else 0.0
	_hand_k = move_toward(_hand_k, want, real / (0.08 if want > _hand_k else 0.16))
	_jam = move_toward(_jam, _jam_goal if phase == Phase.GRENADE else 0.0, real / 0.09)
	_update_hand()


## The upper body in the throw (ClinchConfig Heave) on the player's head: the
## coil while RB winds it up, then the unwind and the lunge after him.
func _body_motion() -> void:
	var rot: Vector3 = Vector3.ZERO
	var pos: Vector3 = Vector3.ZERO
	if _heave_r >= 0.0:
		var snap: float = _ease_out(_heave_r / maxf(cfg.heave_snap, 0.01))
		var env: float = snap * (1.0 - _heave_back())
		var left: float = _heave_coil * (1.0 - snap)
		rot = cfg.coil_rot_deg * left + cfg.heave_rot_deg * env
		pos = cfg.coil_shift * left + cfg.heave_shift * env
	else:
		var c: float = coil_amount()
		rot = cfg.coil_rot_deg * c
		pos = cfg.coil_shift * c
	player.body_motion_rot = rot * (PI / 180.0)
	player.body_motion_pos = pos


func _set_phase(p: Phase) -> void:
	phase = p
	phase_t = 0.0


# ------------------------------------------------------------------ targets

func _flat_forward() -> Vector3:
	# The aim (the player's yaw), not the camera: the throw turns the head under it.
	var f: Vector3 = -player.global_basis.z
	f.y = 0.0
	return f.normalized() if f.length_squared() > 0.0001 else Vector3.FORWARD


## Score the chassis and ordinary targets together, so RB reaches the
## intended opponent when a guard is standing next to the HK-09.
func target() -> Node3D:
	var me: Vector3 = player.global_position
	var fwd: Vector3 = _flat_forward()
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	var eye: Vector3 = player.camera().global_position
	var best: Node3D = null
	var best_score: float = INF
	for n: Node in Enemy.in_reach(get_tree()):
		var robot := n as HunterKiller
		if robot and robot.alive and robot.grappleable() and player.hand_free(&"right", self):
			var gap := robot.global_position - me
			if absf(gap.y) > 1.25:
				continue
			gap.y = 0.0
			var angle := rad_to_deg(fwd.angle_to(gap))
			var near := gap.length() < cfg.close_range and angle < 80.0
			var cost := angle + gap.length() * 10.0
			if gap.length() <= cfg.reach and (near or angle <= cfg.cone_deg * 0.5) and cost < best_score:
				if robot.clear_path(eye, robot.chest_position()):
					best = robot
					best_score = cost
			continue
		var e: Enemy = n as Enemy
		if e == null or not e.alive or e.clinched or e.held or e.engulfed:
			continue
		if e == _last_thrown and Engine.get_physics_frames() - _last_thrown_ms < 48:
			continue
		if e.boss and e.boss.phase == BossBrain.Phase.INTRO:
			continue
		var air: bool = e.in_air()
		var to: Vector3 = e.global_position - me
		if to.y < -1.6 or to.y > (3.4 if air else 1.6):
			continue
		to.y = 0.0
		var d: float = to.length()
		var reach: float = (cfg.aerial_reach if air else cfg.reach) + (0.5 if e.boss else 0.0)
		if d > reach:
			continue
		var ang: float = rad_to_deg(fwd.angle_to(to / d)) if d > 0.05 else 0.0
		var cone: float = (cfg.aerial_cone_deg if air else cfg.cone_deg) * 0.5
		if ang > cone and not (d < cfg.close_range and ang < 80.0):
			continue
		var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(eye, e.body.chest_position(), Ballistics.LAYER_WORLD)
		if not space.intersect_ray(q).is_empty():
			continue
		var score: float = ang + d * 10.0
		if score < best_score:
			best_score = score
			best = e
	return best


## A dog in its leap, in the aerial reach and in front, or null.
func dog_target() -> AttackDog:
	var me: Vector3 = player.global_position + Vector3.UP * 0.9
	var fwd: Vector3 = _flat_forward()
	var best: AttackDog = null
	var best_d: float = INF
	for n: Node in get_tree().get_nodes_in_group(&"dogs"):
		var d: AttackDog = n as AttackDog
		if d == null or not d.alive or not d.is_leaping() or d.clinched:
			continue
		var to: Vector3 = d.chest_position() - me
		var dist: float = to.length()
		if dist > cfg.aerial_reach:
			continue
		var flat: Vector3 = Vector3(to.x, 0.0, to.z)
		if flat.length() > 0.3 and rad_to_deg(fwd.angle_to(flat.normalized())) > cfg.aerial_cone_deg * 0.5 + 20.0:
			continue
		if dist < best_d:
			best_d = dist
			best = d
	return best


## The boss's execution, if RB would start it now (he's down on one knee, close, looked at).
func boss_execution() -> BossExecution:
	for n: Node in get_tree().get_nodes_in_group(&"boss"):
		var e: Enemy = n as Enemy
		if e and e.boss and e.boss.is_down() and e.boss.execution and not e.boss.execution.running \
				and not e.boss.execution.done and e.boss.execution.can_start():
			return e.boss.execution
	return null


## The boss, if his Gauss arm can be wrenched now (charging, close, strong enough).
func wrench_target() -> Enemy:
	if grip() < cfg.wrench_grip:
		return null
	var fwd: Vector3 = _flat_forward()
	for n: Node in get_tree().get_nodes_in_group(&"boss"):
		var e: Enemy = n as Enemy
		if e == null or e.boss == null or not e.alive or e.boss.phase != BossBrain.Phase.CANNON or e.boss.wrenched:
			continue
		var to: Vector3 = e.global_position - player.global_position
		to.y = 0.0
		if to.length() > cfg.wrench_reach:
			continue
		if to.length() > 0.3 and rad_to_deg(fwd.angle_to(to.normalized())) > 50.0:
			continue
		return e
	return null


func _update_prompt() -> void:
	prompt = &""
	prompt_target = null
	if not player.input_enabled or player.dead:
		return
	if player.melee_weapon and (player.melee_weapon.is_embedded() or player.melee_weapon.is_wrenching()):
		return
	if boss_execution():
		return  # the boss bar shows RB EXECUTE
	if player.snatch and player.snatch.has_target():
		return  # the HUD shows RB SNATCH <WEAPON> (takes priority over Clinch)
	var broken: Enemy = _execution_target()
	if broken:
		prompt = &"execute"
		prompt_target = broken
		return
	var w: Enemy = wrench_target()
	if w:
		prompt = &"wrench"
		prompt_target = w
		return
	if not player.hand_free(&"left", self):
		var left_part: Node = player.hands.get(&"left")
		var mesh: MeshArm = left_part as MeshArm
		if mesh and mesh.mode == MeshArm.Mode.HOLDING and mesh.victim:
			prompt = &"clinch"
			prompt_target = mesh.victim
		return
	var d: AttackDog = dog_target()
	if d:
		prompt = &"catch"
		prompt_target = d
		return
	prompt_target = target()
	if prompt_target is HunterKiller:
		prompt = &"saw"
		return
	var e := prompt_target as Enemy
	if e == null:
		return
	prompt_brace = e.brace_against(player.global_position, cfg)
	if e.boss and not e.boss.is_down():
		prompt = &"braced"
	elif grip() >= prompt_brace:
		prompt = &"catch" if e.in_air() else &"clinch"
	else:
		prompt = &"braced"


# ------------------------------------------------------------------ RB from empty hands

## A man who's given up, close enough to finish (docs/design.md §5.10). With LT
## held RB takes him as a shield like anyone else.
func _execution_target() -> Enemy:
	if player.execution == null or player.weapon().aim_held or not player.hand_free(&"left", self) or not player.hand_free(&"right", self):
		return null
	return player.execution.target()


func _press() -> void:
	if player.melee_weapon and (player.melee_weapon.is_embedded() or player.melee_weapon.is_wrenching()):
		return
	var ex: BossExecution = boss_execution()
	if ex:
		ex.begin()
		return
	# Midair / pinned enemy weapon snatch takes priority over Clinch on RB.
	if player.snatch and player.snatch.try_snatch():
		return
	var broken: Enemy = _execution_target()
	if broken and player.execution.begin(broken):
		return
	var w: Enemy = wrench_target()
	if w:
		_start_wrench(w)
		return
	if not player.hand_free(&"left", self):
		# A left-arm part has the hand: only the mesh arm hands its man over.
		var left_part: Node = player.hands.get(&"left")
		var mesh: MeshArm = left_part as MeshArm
		if mesh and mesh.mode == MeshArm.Mode.HOLDING and mesh.victim:
			_hand_off(mesh)
		return
	var d: AttackDog = dog_target()
	if d:
		_grab_dog(d)
		return
	var opponent := target()
	if opponent is HunterKiller:
		_start_struggle(opponent as HunterKiller)
		return
	var e := opponent as Enemy
	if e == null:
		return
	var brace: float = e.brace_against(player.global_position, cfg)
	if not e.boss and grip() >= brace:
		_grab(e, brace)
	else:
		_check(e)


## This is a counter, never a hold. Stowing the gun reserves both hands and
## keeps every RT edge out of weapon fire, including a charged shot.
func _start_struggle(robot: HunterKiller) -> void:
	if not robot.operational() or not player.hand_free(&"right", self) or not player.hand_free(&"left", self):
		return
	player.claim_hand(&"left", self)
	player.claim_hand(&"right", self)
	player._end_dropkick_immediate()
	player.move_state = Player.MoveState.NORMAL
	player.stop_sprint()
	player.velocity = Vector3.ZERO
	player.move_lock = true
	player.look_blocked = true
	_lunge_left = 0.0
	_heave_r = -1.0
	hunter = robot
	prompt = &""
	prompt_target = null
	struggle_taps = 0
	struggle_time = 0.0
	_set_phase(Phase.STRUGGLE)
	hunter.struggle(0.0)
	_rumble(Vector3(0.62, 0.9, 0.18))


func _struggle(real: float) -> void:
	if not is_instance_valid(hunter) or not hunter.alive or hunter.state != HunterKiller.State.STRUGGLE:
		cancel()
		return
	var toward := hunter.global_position - player.global_position
	if toward.length() > cfg.reach + 0.5 or not hunter.clear_path(player.camera().global_position, hunter.chest_position()):
		cancel()
		return
	var yaw := atan2(-toward.x, -toward.z)
	player.set_view(rotate_toward(player.yaw, yaw, real * 9.0), move_toward(player.pitch, 0.37, real * 6.0))
	var tuning := hunter.config
	struggle_time += real
	if Input.is_action_just_pressed(&"fire"):
		struggle_taps += 1
		_rumble(Vector3(0.28, 0.55, 0.06))
		player.add_shake(0.18)
	var elapsed := struggle_time / tuning.struggle_seconds
	var effort := float(struggle_taps) / tuning.trigger_presses
	hunter.struggle(clampf(0.31 + elapsed * 0.71 - effort * 0.8, 0.0, 1.0))
	if struggle_taps >= tuning.trigger_presses:
		hunter.release(true)
		_kick(Vector3(4.0, 0, -4.0))
		_rumble(Vector3(0.85, 1.0, 0.2))
		cancel()
	elif elapsed >= 1.0:
		cancel()
		player.take_damage(player.health + player.overshield + 1.0, toward.normalized())


func _grab(e: Enemy, brace: float) -> void:
	if not player.claim_hand(&"left", self):
		return
	var from: Vector3 = e.global_position
	_pull_yaw = e.rotation.y
	var dist: float = Vector3(from.x - player.global_position.x, 0.0, from.z - player.global_position.z).length()
	var ambush: bool = e.is_unaware() or e.is_flanked_by(player.global_position)
	if not e.clinch_grab(player):
		player.release_hand(&"left", self)
		return
	victim = e
	grip_mode = Grip.LIVE
	_ambush_scale = player.body.stat(&"stealth_damage") if ambush else 1.0
	_bonus = cfg.parry_bonus if e.parried else 1.0
	_start_hold(from, e.config.clinch_mass_kg, hold_seconds(brace))
	if dist > 1.2:
		_lunge_dir = Vector3(from.x - player.global_position.x, 0.0, from.z - player.global_position.z).normalized()
		_lunge_left = cfg.lunge_time
	if e.parried:
		Sfx.play_at(&"impact_metal", e.body.chest_position(), -2.0, 0.1)
	grabbed.emit(e)


## The mesh arm's man, reeled in limp, goes straight into the grip (no Brace check).
func _hand_off(mesh: MeshArm) -> void:
	var e: Enemy = mesh.hand_off()
	if e == null:
		return
	if not player.claim_hand(&"left", self):
		e.release(Vector3.ZERO, player)
		return
	victim = e
	grip_mode = Grip.LIMP
	e.body.hold_awake = true
	_ambush_scale = 1.0
	_bonus = 1.0
	_start_hold(Vector3.INF, e.config.clinch_mass_kg, hold_seconds(0.0))
	grabbed.emit(e)


func _grab_dog(d: AttackDog) -> void:
	if not player.claim_hand(&"left", self):
		return
	if not d.clinch_grab(player):
		player.release_hand(&"left", self)
		return
	dog = d
	grip_mode = Grip.DOG
	_ambush_scale = 1.0
	_bonus = 1.0
	_start_hold(Vector3.INF, 34.0, cfg.dog_hold_time)
	grabbed.emit(d)


func _start_hold(pull_from: Vector3, mass_kg: float, seconds: float) -> void:
	_set_phase(Phase.HOLD)
	hold_t = 0.0
	_hold_total = seconds
	_through.clear()
	_jam_goal = 0.0
	_rb_down = -1.0
	_release_queued = false
	_heave_r = -1.0
	_pull_from = pull_from
	_knife_left = -1.0
	_spear = false
	grabs += 1
	player.body.carried_kg = mass_kg * cfg.carry_share
	player.stop_sprint()
	Sfx.play_ui(&"clinch_lock", 0.0, 0.05)
	Sfx.play_ui(&"clinch_grab", -3.0, 0.08)
	_rumble(cfg.rumble_lock)
	_kick(cfg.grab_kick_deg)
	player.fov_clinch_deg = -cfg.fov_punch_deg
	if victim:
		victim.shield_for = self
		if victim.squad:
			victim.squad.witness_callout(&"clinch_shield", victim.body.chest_position(), victim)
	# Discard any snatched melee blade or two-handed stolen firearm so the sidearm comes up cleanly
	# (keep a snatched .44 Magnum since it is a sidearm!).
	var w: PlayerWeapon = player.weapon()
	if player.snatch and player.snatch.has_snatched_weapon():
		var keep_snatched_sidearm: bool = w != null and w.is_snatched_active() and w.data != null and w.data.sidearm
		if not keep_snatched_sidearm:
			player.snatch.discard_active(true, true)
	# The sidearm comes up over his shoulder; the M32 gets ready for X.
	if w:
		w.clinch_begin(cfg.sidearm_draw_speed)
		var gi: int = w.grenade_slot()
		if gi >= 0 and grip_mode == Grip.LIVE:
			w.slots[gi].rig.preload_async()
	# The decision window (RX-9 carries it with its own slow motion).
	if TimeControl.dilation_amount() < 0.2:
		_window_left = window_seconds()
		TimeControl.set_window(cfg.window_scale)
	EventBus.clinch_move.emit(victim if victim else dog, &"grab")


## The Collar Check: a stiff-arm on a man too braced to take.
func _check(e: Enemy) -> void:
	_set_phase(Phase.CHECK)
	checks += 1
	_hand_goal = HAND_THRUST
	var dir: Vector3 = e.global_position - player.global_position
	dir.y = 0.0
	dir = dir.normalized() if dir.length() > 0.05 else _flat_forward()
	e.collar_check(dir, player, cfg)
	Sfx.play_ui(&"clinch_check", -1.0, 0.08)
	Sfx.play_at(&"impact_flesh", e.body.chest_position(), -3.0, 0.1)
	_kick(cfg.check_kick_deg)
	_rumble(Vector3(0.5, 0.6, 0.1))
	TimeControl.hitstop(0.05, 0.15)
	collar_checked.emit(e)
	EventBus.clinch_move.emit(e, &"collar_check")


# ------------------------------------------------------------------ the hold

func _hold(dt: float, pressed: bool, released: bool, live: bool) -> void:
	hold_t += dt
	if grip_mode == Grip.DOG:
		if dog == null or not is_instance_valid(dog) or not dog.alive:
			_end()
			return
	elif victim == null or not is_instance_valid(victim):
		_end()
		return
	elif grip_mode == Grip.LIVE and not victim.alive:
		# Killed in the grip (a gut shot, his squad): the corpse hangs on.
		# He's still a shield: the body hangs on to the end of the hold.
		grip_mode = Grip.LIMP
		victim.body.hold_awake = true
	elif grip_mode == Grip.LIMP and victim.alive and not victim.held:
		_end()
		return
	_place()
	if player.is_dashing():
		if not _spear and victim and grip_mode == Grip.LIVE:
			_spear = true
			_spear_dir = player.dash_velocity().normalized()
			_spear_speed = player.dash_velocity().length()
			EventBus.clinch_move.emit(victim, &"rocket_spear")
		return
	if _spear:
		_spear_impact()
		return
	if _knife_left >= 0.0:
		_knife_left -= dt * (TimeControl.out_of_hitstop() if _knife_in else 1.0)
		if _knife_left < 0.0:
			if _knife_in:
				_knife_out()
			else:
				_knife_lands()
		return
	if live:
		if Input.is_action_just_pressed(&"jump") and grip_mode != Grip.DOG:
			_drop_coil()
			_start_launch()
			return
		if Input.is_action_just_pressed(&"reload") and grenade_ready():
			_drop_coil()
			_start_grenade(player.weapon().grenade_slot())
			return
		if Input.is_action_just_pressed(&"slide") and grip_mode == Grip.LIVE:
			_drop_coil()
			_start_surf()
			return
		if Input.is_action_just_pressed(&"melee") and grip_mode != Grip.DOG:
			_drop_coil()
			_knife()
			return
	if pressed and _rb_down < 0.0:
		# The wind-up: the shoulders coil and swing him across, the feet plant.
		_rb_down = 0.0
		_release_queued = false
		player.move_lock = true
		Sfx.play_ui(&"mw7_swish", -12.0, 0.1)
		_kick(cfg.coil_kick_deg)
	elif _rb_down >= 0.0:
		_rb_down += dt
		if released or not Input.is_action_pressed(&"clinch"):
			_release_queued = true
		if _rb_down >= cfg.overcharge_hold and grip_mode != Grip.DOG and not _release_queued:
			_throw(true)
			return
		var kind: StringName = throw_kind()
		if _release_queued and (_rb_down >= cfg.heave_windup or kind == &"spike" or kind == &"meteor"):
			_throw(false)
			return
	var total: float = cfg.dog_hold_time if grip_mode == Grip.DOG else _hold_total
	if hold_t >= total and _rb_down < 0.0:
		if grip_mode == Grip.DOG:
			_throw(false)  # a beat, and the dog is punted
		else:
			_drop()


## Another move out of the hold (A, X, B, R3) calls off a throw's wind-up.
func _drop_coil() -> void:
	if _rb_down >= 0.0:
		_rb_down = -1.0
		_release_queued = false
		player.move_lock = false


## Puts him where he hangs: the human shield (owner, 2026-11-29), in front
## and off to the left with his back to you, the left hand round his neck
## pulling him back off balance; spun round into it over `pull_in_time`
## from where he was.
func _place() -> void:
	var fwd: Vector3 = _flat_forward()
	var left: Vector3 = Vector3(fwd.z, 0.0, -fwd.x)
	var me: Vector3 = player.global_position
	# The wind-up: swung round with your shoulders, pulled in and up off his heels.
	var coil: float = coil_amount()
	var swing: Vector3 = (left * cfg.coil_pull.x - fwd * cfg.coil_pull.z + Vector3.UP * cfg.coil_pull.y) * coil
	if grip_mode == Grip.DOG:
		dog.clinch_place(me + fwd * 0.72 + left * 0.28 + Vector3.UP * 0.75 + swing, atan2(-fwd.x, -fwd.z))
		return
	if grip_mode == Grip.LIMP:
		var chest: Vector3 = me + fwd * (cfg.hold_forward + 0.08) + left * cfg.hold_left + Vector3.UP * 1.3 + swing
		victim.body.drag_to(chest, 16.0, 10.0)
		return
	var out: Vector3 = fwd * cfg.hold_forward + left * cfg.hold_left
	var face_dir: Vector3 = fwd
	if coil > 0.0:
		var turn: float = deg_to_rad(cfg.coil_rot_deg.y) * coil
		out = out.rotated(Vector3.UP, turn) + (left * cfg.coil_pull.x - fwd * cfg.coil_pull.z) * coil
		face_dir = fwd.rotated(Vector3.UP, turn)
	if _spear:
		out = Vector3(_spear_dir.x, 0.0, _spear_dir.z).normalized() * 1.05
		face_dir = out.normalized()
	# Not through a wall: pulled in short of it.
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	var from: Vector3 = me + Vector3.UP * 1.1
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, from + out.normalized() * (out.length() + 0.32), Ballistics.LAYER_WORLD)
	var res: Dictionary = space.intersect_ray(q)
	if not res.is_empty():
		var hit: Vector3 = res["position"]
		out = out.normalized() * maxf(Vector3(hit.x - me.x, 0.0, hit.z - me.z).length() - 0.32, 0.25)
	var at: Vector3 = me + out + Vector3.UP * (cfg.hold_lift + cfg.coil_pull.y * coil)
	var yaw: float = atan2(face_dir.x, face_dir.z)
	var lean: float = cfg.shield_lean_deg + cfg.coil_lean_deg * coil
	if _pull_from != Vector3.INF:
		var k: float = clampf(hold_t / maxf(cfg.pull_in_time, 0.01), 0.0, 1.0)
		var ke: float = k * k * (3.0 - 2.0 * k)
		at = _pull_from.lerp(at, ke)
		yaw = lerp_angle(_pull_yaw, yaw, ke)
		lean *= ke
		if k >= 1.0:
			_pull_from = Vector3.INF
	victim.clinch_place(at, yaw)
	# Pulled back by the neck: his top toward you (his back), about his feet.
	victim.body.transform = Transform3D(Basis(Vector3.RIGHT, -deg_to_rad(lean)), Vector3.ZERO)


func _end_window() -> void:
	_window_left = -1.0
	if not is_equal_approx(TimeControl.window_scale, 1.0):
		TimeControl.set_window(1.0)


func _end() -> void:
	_end_window()
	_jam_goal = 0.0
	if victim and is_instance_valid(victim):
		victim.body.hold_awake = false
		victim.shield_for = null
		# A body that went limp keeps the pose it died in (spiked head-down, face-down on the surf).
		if not victim.body.ragdolling:
			victim.body.transform = Transform3D.IDENTITY
	victim = null
	dog = null
	_set_phase(Phase.IDLE)
	_rb_down = -1.0
	_release_queued = false
	_spear = false
	_knife_left = -1.0
	_knife_in = false
	_pull_from = Vector3.INF
	_hand_goal = HAND_REST
	player.body.carried_kg = 0.0
	player.move_lock = false
	player.slide_reach_bonus = 0.0
	player.release_hand(&"left", self)


## Let go of everything now (death, respawn, a cutscene): he's dropped as he is.
func cancel() -> void:
	_heave_r = -1.0
	player.body_motion_rot = Vector3.ZERO
	player.body_motion_pos = Vector3.ZERO
	match phase:
		Phase.STRUGGLE:
			if is_instance_valid(hunter):
				hunter.release(false)
			hunter = null
			player.look_blocked = false
			player.release_hand(&"right", self)
			_end()
			return
		Phase.IDLE, Phase.CHECK:
			_set_phase(Phase.IDLE)
			return
		Phase.WRENCH:
			if _wrench_boss and is_instance_valid(_wrench_boss) and _wrench_boss.boss:
				_wrench_boss.boss.wrenched = false
			_wrench_boss = null
			_end()
			return
	_let_go()
	_end()


func _let_go() -> void:
	if grip_mode == Grip.DOG:
		if dog and is_instance_valid(dog):
			dog.clinch_drop()
		return
	if victim == null or not is_instance_valid(victim):
		return
	victim.body.transform = Transform3D.IDENTITY
	if grip_mode == Grip.LIVE and victim.clinched:
		victim.clinch_drop(_flat_forward(), player, cfg.drop_stun)
	elif victim.alive and victim.held:
		victim.release(Vector3.ZERO, player)
	else:
		victim.body.hold_awake = false
		victim.body.fling(Vector3.ZERO)


## The hold ran out: he falls dazed at your feet.
func _drop() -> void:
	last_move = &"drop"
	_let_go()
	Sfx.play_ui(&"clinch_grab", -8.0, 0.1)
	EventBus.clinch_move.emit(victim, &"drop")
	_end()


# ------------------------------------------------------------------ throws

func _domino_config() -> DropkickConfig:
	if _domino == null and player.dropkick_config:
		_domino = player.dropkick_config.duplicate() as DropkickConfig
	if _domino:
		_domino.domino_lethal_speed = cfg.domino_lethal_speed
	return _domino


## RB in the grip: the throw by where you aim (and the Overcharge if RB was held).
func _throw(over: bool) -> void:
	var kind: StringName = throw_kind()
	if kind == &"spike" or kind == &"meteor":
		_spike(kind == &"meteor")
		return
	var alley: bool = kind == &"alley_oop"
	# Swung across: from where he hangs (off to the left, coiled) toward the
	# point under the crosshair, not parallel to it.
	var fwd: Vector3 = _flat_forward()
	var held: Node3D = victim if victim else dog
	var to_aim: Vector3 = player.global_position + fwd * cfg.throw_aim_distance - held.global_position
	to_aim.y = 0.0
	if to_aim.length() > 0.5:
		fwd = to_aim.normalized()
	var k: float = (cfg.overcharge_scale if over else 1.0) * _bonus
	if over:
		player.body.heat_j = minf(player.body.heat_j + cfg.overcharge_heat_j, player.body.stat(&"heat_capacity_j"))
		Sfx.play_ui(&"clinch_overcharge", -1.0, 0.04)
	var own: Vector3 = Vector3(player.velocity.x, maxf(player.velocity.y, 0.0), player.velocity.z) * cfg.inherit
	var v: Vector3
	if alley:
		v = fwd * cfg.alley_forward * sqrt(k) + Vector3.UP * cfg.alley_up * sqrt(sqrt(k)) + Vector3(own.x, 0.0, own.z) * 0.5
	else:
		var p: float = clampf(player.pitch, -deg_to_rad(cfg.max_pitch_deg), deg_to_rad(cfg.max_pitch_deg))
		var dir: Vector3 = fwd * cos(p) + Vector3.UP * sin(p)
		v = (dir * throw_speed() * k + Vector3.UP * cfg.throw_up + own).limit_length(cfg.throw_max_speed * (cfg.overcharge_scale if over else 1.0))
	var move: StringName = &"alley_oop" if alley else (&"overcharge" if over else &"throw")
	var spin: Vector3 = _spin_for(fwd, cfg.throw_spin_deg * (1.15 if over else 1.0))
	if grip_mode == Grip.DOG:
		v = (fwd * cfg.dog_throw_speed * sqrt(grip())) + Vector3.UP * 3.2 + Vector3(own.x, 0.0, own.z)
		dog.clinch_throw(v, player, cfg.dog_lethal_speed)
		move = &"punt"
	elif grip_mode == Grip.LIVE and victim.alive:
		if alley:
			victim.body.transform = Transform3D.IDENTITY
			victim.clinch_throw(v, player, cfg, cfg.alley_gravity, cfg.alley_stun, null, 0.0, 0.0, 0.0, 40.0,
					cfg.alley_spin_deg, cfg.land_crunch_speed, cfg.land_damage_per_mps)
			victim.alley_by = player
			victim.alley_scale = cfg.alley_dropkick_scale
		else:
			# Limp in the air, turning over: the first wall or floor breaks him.
			victim.clinch_hurl(v, spin, player, cfg, cfg.burst_speed if over else 0.0)
	elif victim.alive and victim.held:
		victim.release(v, player)
	else:
		victim.body.hold_awake = false
		victim.throw_corpse(v, player)
		victim.body.fling_spin(v, spin)
	_watch_thrown(move)
	var target_node: Node3D = victim if victim else dog
	_last_thrown = target_node
	_last_thrown_ms = Engine.get_physics_frames()
	throws += 1
	last_move = move
	Sfx.play_ui(&"clinch_heave", 0.0, 0.06)
	_rumble(cfg.rumble_heave)
	_kick(cfg.throw_kick_deg)
	thrown.emit(target_node, move)
	EventBus.clinch_move.emit(target_node, move)
	_heave_coil = coil_amount()
	_end()
	_heave()


## Head over heels along `fwd` at `deg` degrees/s, skewed a little each time.
func _spin_for(fwd: Vector3, deg: float) -> Vector3:
	var axis: Vector3 = Vector3.UP.cross(fwd).normalized()
	axis = axis.rotated(fwd, _rng.randf_range(-1.0, 1.0) * cfg.throw_spin_jitter * PI * 0.5)
	var w: Vector3 = axis * deg_to_rad(deg) * _rng.randf_range(0.85, 1.15)
	return w + Vector3.UP * _rng.randf_range(-1.0, 1.0) * cfg.throw_spin_jitter * 2.0


## The release (owner, 2026-11-30: no dive after a throw): the body unwinds
## and lunges after him, the left arm goes out at full stretch with the hand
## opening; on the ground it's a step into the throw, in the air the throw
## pushes you back.
func _heave() -> void:
	_heave_r = 0.0
	_heave_from = _hand_now
	var fwd: Vector3 = _flat_forward()
	if player.is_on_floor():
		player.velocity += fwd * cfg.heave_step
	else:
		player.velocity -= fwd * cfg.heave_air_push
	TimeControl.hitstop(cfg.heave_hitstop.x, cfg.heave_hitstop.y)


## A man thrown (or a body): if he dies in the next few seconds, the kill is the Clinch's.
func _watch_thrown(move: StringName) -> void:
	if victim == null or not is_instance_valid(victim) or not victim.alive:
		if victim and is_instance_valid(victim):
			_count_kill(victim, move)
		return
	_thrown_at_ms = TimeControl.now_ms()
	_thrown_move = move
	if not victim.died.is_connected(_on_thrown_died):
		victim.died.connect(_on_thrown_died, CONNECT_ONE_SHOT)


func _on_thrown_died(e: Enemy) -> void:
	if TimeControl.now_ms() - _thrown_at_ms < 4000:
		_count_kill(e, _thrown_move)


func _count_kill(e: Node, move: StringName) -> void:
	kills += 1
	EventBus.clinch_kill.emit(e, move)


# ------------------------------------------------------------------ the Spike and the Meteor

func _spike(in_air: bool) -> void:
	if grip_mode == Grip.DOG:
		dog.global_position = player.global_position + _flat_forward() * 0.8
		dog.clinch_spike(player)
		_spike_ring(dog.global_position)
		_spike_feel()
		throws += 1
		last_move = &"spike"
		_count_kill(dog, &"spike")
		EventBus.clinch_move.emit(dog, &"spike")
		_end()
		return
	if grip_mode != Grip.LIVE:
		# A limp man or a body: driven straight down.
		var down: Vector3 = Vector3.DOWN * 9.0 + _flat_forward() * 2.0
		if victim.alive and victim.held:
			victim.release(down, player)
		else:
			victim.body.hold_awake = false
			victim.throw_corpse(down, player)
		_spike_feel()
		last_move = &"spike"
		throws += 1
		_end()
		return
	var fwd: Vector3 = _flat_forward()
	if in_air:
		_set_phase(Phase.METEOR)
		_meteor_y = player.global_position.y
		last_move = &"meteor"
		Sfx.play_ui(&"clinch_heave", -2.0, 0.06)
		return
	# Is there floor in front of him? Off a ledge, he goes first.
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	var probe: Vector3 = player.global_position + fwd * 1.0 + Vector3.UP * 0.5
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(probe, probe + Vector3.DOWN * (cfg.ledge_drop + 0.5), Ballistics.LAYER_WORLD | Ballistics.LAYER_PROPS)
	if space.intersect_ray(q).is_empty():
		victim.body.transform = Transform3D.IDENTITY
		victim.clinch_throw(fwd * cfg.ledge_throw_speed + Vector3.UP * 1.0, player, cfg, Enemy.GRAVITY, 2.0, null, 0.0, 9999.0, 0.0, 150.0)
		_watch_thrown(&"spike")
		last_move = &"spike_ledge"
		throws += 1
		Sfx.play_ui(&"clinch_heave", 0.0, 0.06)
		_kick(cfg.throw_kick_deg)
		EventBus.clinch_move.emit(victim, &"spike_ledge")
		_end()
		return
	_set_phase(Phase.SPIKE)
	_spike_from = Transform3D(Basis(), victim.global_position)
	last_move = &"spike"
	player.move_lock = true
	Sfx.play_ui(&"clinch_heave", -2.0, 0.06)


## The slam: he's swung head-first into the floor in front of you over `spike_time`.
func _spike_frame() -> void:
	if victim == null or not is_instance_valid(victim) or not victim.alive or not victim.clinched:
		_end()
		return
	var k: float = clampf(phase_t / maxf(cfg.spike_time, 0.01), 0.0, 1.0)
	var e: float = k * k * k
	var fwd: Vector3 = _flat_forward()
	var at: Vector3 = player.global_position + fwd * lerpf(cfg.hold_forward, 0.55, e)
	at.y = lerpf(victim.global_position.y, player.global_position.y, e)
	victim.clinch_place(at, atan2(fwd.x, fwd.z))
	# Tipped over backwards toward you: the head goes down to the floor between you.
	var tilt: float = -deg_to_rad(118.0) * e
	var pivot: Vector3 = Vector3.UP * 0.95
	var b: Basis = Basis(Vector3.RIGHT, tilt)
	victim.body.transform = Transform3D(b, pivot - b * pivot)
	if k >= 1.0:
		var head: Vector3 = victim.body.head_position()
		_spike_feel()
		Gore.spray(head, Vector3.UP + fwd * 0.3, 1.6, 12)
		Gore.splat(Vector3(head.x, player.global_position.y + 0.02, head.z), Vector3.UP, 0.7)
		Sfx.play_at(&"clinch_spike", head, 3.0, 0.06)
		victim.health -= cfg.spike_damage * _ambush_scale
		throws += 1
		var e_node: Enemy = victim
		if victim.health <= 0.0:
			victim.die(null, &"head", &"impact")
			_count_kill(e_node, &"spike")
		else:
			victim.clinch_drop(fwd, player, 2.5)
		_spike_ring(head)
		EventBus.clinch_move.emit(e_node, &"spike")
		_end()


## In the air: you ride him down; the longer the fall, the harder he lands.
func _meteor_frame(dt: float) -> void:
	if victim == null or not is_instance_valid(victim) or not victim.clinched:
		_end()
		return
	hold_t += dt
	player.velocity.y = -cfg.meteor_speed
	var fwd: Vector3 = _flat_forward()
	victim.clinch_place(player.global_position + fwd * 0.6 + Vector3.DOWN * 0.15, atan2(fwd.x, fwd.z))
	var b: Basis = Basis(Vector3.RIGHT, -deg_to_rad(150.0))
	var pivot: Vector3 = Vector3.UP * 0.95
	victim.body.transform = Transform3D(b, pivot - b * pivot)
	if player.is_on_floor() or phase_t > 3.0:
		var fall: float = maxf(_meteor_y - player.global_position.y, 0.0)
		var at: Vector3 = victim.body.head_position()
		var dmg: float = cfg.spike_damage if victim.boss == null else cfg.meteor_damage_per_mps * (cfg.meteor_speed + fall)
		victim.health -= dmg * _ambush_scale
		_spike_feel()
		Gore.spray(at, Vector3.UP, 2.0, 14)
		Gore.splat(Vector3(at.x, player.global_position.y + 0.02, at.z), Vector3.UP, 0.9)
		Sfx.play_at(&"clinch_spike", at, 5.0, 0.06)
		throws += 1
		var e_node: Enemy = victim
		if victim.health <= 0.0:
			victim.die(null, &"head", &"impact")
			_count_kill(e_node, &"meteor")
		else:
			victim.clinch_drop(fwd, player, 3.0)
		_spike_ring(at, 1.0 + fall * 0.12)
		player.add_shake(0.6 + fall * 0.08)
		EventBus.clinch_move.emit(e_node, &"meteor")
		_end()


## The men around the impact flinch and stagger.
func _spike_ring(at: Vector3, scale: float = 1.0) -> void:
	var r: float = cfg.spike_ring * scale
	for n: Node in Enemy.in_reach(get_tree()):
		var n3: Node3D = n as Node3D
		if n3 == null:
			continue
		var to: Vector3 = n3.global_position - at
		to.y = 0.0
		var d: float = to.length()
		if d > r:
			continue
		var away: Vector3 = to / d if d > 0.05 else Vector3.FORWARD
		var push: float = cfg.spike_ring_push * (1.0 - d / r) * scale
		var e: Enemy = n as Enemy
		var dg: AttackDog = n as AttackDog
		if e and e.alive:
			e.knock_back(away * push + Vector3.UP * 0.6, player, 0.0, 0.2)
		elif dg and dg.alive:
			dg.strike(0.0, away * push, player)


func _spike_feel() -> void:
	_rumble(cfg.rumble_spike)
	_kick(cfg.spike_kick_deg)
	player.add_shake(0.45)
	TimeControl.hitstop(0.08, 0.1)
	player.move_lock = false


# ------------------------------------------------------------------ the Launch, the grenade, slide-surf

## A: the Launch (owner, 2026-11-29): a boot into the back of his knee, the
## boot on his back, and the push sends you up and back into the dive stance.
## He lives, face-down, for you to shoot from the air.
func _start_launch() -> void:
	_set_phase(Phase.LAUNCH)
	_kneed = grip_mode != Grip.LIVE
	last_move = &"launch"
	player.move_lock = true
	if player.dropkick_view:
		var live: bool = grip_mode == Grip.LIVE
		player.dropkick_view.start_launch_off(cfg.launch_knee_time if live else 0.04, cfg.launch_push_time if live else 0.1)
	Sfx.play_ui(&"mw7_swish", -9.0, 0.1)
	EventBus.clinch_move.emit(victim, &"launch_knee")


func _launch_frame() -> void:
	if victim == null or not is_instance_valid(victim):
		_end()
		return
	var push_t: float = cfg.launch_push_time if grip_mode == Grip.LIVE else 0.1
	var live: bool = grip_mode == Grip.LIVE and victim.alive and victim.clinched
	if not _kneed and phase_t >= cfg.launch_knee_time:
		_kneed = true
		if live:
			Sfx.play_at(&"clinch_knee", victim.global_position + Vector3.UP * 0.5, 2.0, 0.08)
			victim.vocal(&"enemy_pain", 3.0, 0.1)
			_kick(Vector3(-1.4, 0.0, 1.6))
			_rumble(Vector3(0.5, 0.7, 0.1))
	if live:
		_place()
		# He buckles: down on the knee, folding forward off your arm.
		var kb: float = clampf((phase_t - cfg.launch_knee_time) / 0.08, 0.0, 1.0) if _kneed else 0.0
		kb = kb * kb * (3.0 - 2.0 * kb)
		victim.global_position += Vector3.DOWN * cfg.launch_knee_drop * kb
		victim.body.transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-cfg.shield_lean_deg + 22.0 * kb)), Vector3.ZERO)
	elif grip_mode == Grip.LIMP:
		_place()
	if phase_t >= push_t:
		_launch_push()


func _launch_push() -> void:
	var fwd: Vector3 = _flat_forward()
	var target_node: Node3D = victim
	if grip_mode == Grip.LIVE and victim.alive and victim.clinched:
		victim.body.transform = Transform3D.IDENTITY
		victim.clinch_knock_down(fwd, player, cfg.launch_push, cfg.launch_damage * _ambush_scale, cfg.launch_stun)
		_watch_thrown(&"launch")
	elif victim.alive and victim.held:
		victim.release(Vector3.DOWN * 4.0 + fwd * 2.0, player)
	else:
		victim.body.hold_awake = false
		victim.throw_corpse(Vector3.DOWN * 4.0 + fwd * 2.5, player)
	throws += 1
	_last_thrown = target_node
	_last_thrown_ms = Engine.get_physics_frames()
	_end()
	_leap()
	Sfx.play_ui(&"clinch_spring", 1.0, 0.06)
	Sfx.play_at(&"impact_flesh", target_node.global_position + Vector3.UP * 1.1, 0.0, 0.1)
	_rumble(Vector3(0.7, 0.9, 0.16))
	_kick(cfg.launch_kick_deg)
	thrown.emit(target_node, &"launch")
	EventBus.clinch_move.emit(target_node, &"launch")


## Off his back, up and back (or the way the left stick says) into the dive stance.
func _leap() -> void:
	var stick: Vector2 = Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back", 0.0) if player.input_enabled else Vector2.ZERO
	var fwd: Vector3 = _flat_forward()
	var right: Vector3 = Vector3(-fwd.z, 0.0, fwd.x)
	var up_k: float = player.jump_scale * sqrt(player.body.stat(&"jump") * player.body.load_scale())
	var v: Vector3
	var roll: float = 1.0
	if stick.length() < cfg.launch_stick or stick.y < -0.5:
		v = -fwd * cfg.launch_back + Vector3.UP * cfg.launch_up * up_k
	elif absf(stick.x) >= absf(stick.y):
		var side: float = signf(stick.x)
		v = right * side * cfg.launch_side - fwd * 1.6 + Vector3.UP * cfg.launch_up * 0.92 * up_k
		roll = -side
	else:
		v = -fwd * cfg.launch_back_long + Vector3.UP * cfg.launch_up * 1.04 * up_k
	player.enter_dive_stance(&"launch", roll, v,
			Vector4(cfg.launch_hitstop_time, cfg.launch_hitstop_scale, cfg.launch_slowmo_time, cfg.launch_slowmo_scale),
			Vector3(cfg.launch_gravity_scale, cfg.launch_hang_speed, cfg.launch_hang_scale))


## X: the M32 into his back, a shell in, and a kick sends him at his friends.
func _start_grenade(slot: int) -> void:
	var w: PlayerWeapon = player.weapon()
	if w == null or slot < 0:
		return
	_set_phase(Phase.GRENADE)
	_gren_slot = slot
	_gren_back = w.current
	_gren_stowed = w.stowed
	_gren_shot = false
	_gren_kicked = false
	_jam_goal = 1.0
	last_move = &"grenade"
	w.flash_to(slot, 3.0)
	EventBus.clinch_move.emit(victim, &"grenade_draw")


func _grenade_frame() -> void:
	var w: PlayerWeapon = player.weapon()
	if victim == null or not is_instance_valid(victim) or w == null:
		_end()
		return
	var fwd: Vector3 = _flat_forward()
	var live: bool = victim.alive and victim.clinched
	if live or grip_mode == Grip.LIMP:
		_place()
	if not _gren_shot and phase_t >= cfg.grenade_draw_time:
		_gren_shot = true
		var wd: WeaponData = w.slots[_gren_slot].data
		if w.take_round(_gren_slot) and wd.grenade:
			var fuse: float = (cfg.grenade_kick_time - cfg.grenade_draw_time) + cfg.grenade_fuse
			StuffedShell.attach(victim, wd.grenade, wd, player, fuse, cfg.m32_beep_every, true)
			Sfx.play_ui(&"clinch_thoonk", 3.0, 0.05)
			Sfx.play_ui(&"m32_shot", -9.0, 0.05)
			w.motion.fire(0.0, _rng, 0.6)
			_kick(Vector3(2.2, 0.0, 0.8))
			_rumble(Vector3(0.6, 0.8, 0.12))
			Gore.spray(victim.body.chest_position(), -fwd + Vector3.UP * 0.3, 0.7, 5)
			if live:
				victim.vocal(&"death_scream", 2.0, 0.1)
			EventBus.clinch_move.emit(victim, &"grenade_in")
		if player.dropkick_view:
			player.dropkick_view.start_front_kick(cfg.grenade_kick_time - cfg.grenade_draw_time)
	if not _gren_kicked and phase_t >= cfg.grenade_kick_time:
		_gren_kicked = true
		_jam_goal = 0.0
		var v: Vector3 = fwd * cfg.grenade_kick_speed + Vector3.UP * cfg.grenade_kick_up
		var target_node: Node3D = victim
		if victim.alive and victim.clinched:
			victim.clinch_hurl(v, _spin_for(fwd, cfg.throw_spin_deg * 0.7), player, cfg)
		elif victim.alive and victim.held:
			victim.release(v, player)
		else:
			victim.body.hold_awake = false
			victim.throw_corpse(v, player)
		_watch_thrown(&"grenade")
		throws += 1
		_last_thrown = target_node
		_last_thrown_ms = Engine.get_physics_frames()
		player.velocity += -fwd * cfg.grenade_step_back + Vector3.UP * 0.5
		Sfx.play_ui(&"clinch_spring", 0.0, 0.06)
		Sfx.play_at(&"impact_flesh", target_node.global_position + Vector3.UP * 1.1, 1.0, 0.1)
		_rumble(cfg.rumble_heave)
		_kick(Vector3(-2.0, 0.0, -1.5))
		thrown.emit(target_node, &"grenade")
		EventBus.clinch_move.emit(target_node, &"grenade")
		var back: int = _gren_back
		var was_stowed: bool = _gren_stowed
		_end()
		w.flash_to(back, 2.5)
		if was_stowed and player.hands.has(&"right"):
			w.stow()


## B: down into a slide riding him face-down in front, a ram.
func _start_surf() -> void:
	_set_phase(Phase.SURF)
	last_move = &"slide_surf"
	player.slide_reach_bonus = cfg.surf_reach
	player.start_clinch_slide(cfg.surf_speed)
	_smear_at = victim.global_position
	Sfx.play_ui(&"clinch_surf", 0.0, 0.06)
	EventBus.clinch_move.emit(victim, &"slide_surf")


func _surf_frame() -> void:
	if victim == null or not is_instance_valid(victim) or not victim.alive or not victim.clinched:
		_end()
		return
	var h: Vector3 = Vector3(player.velocity.x, 0.0, player.velocity.z)
	var dir: Vector3 = h.normalized() if h.length() > 0.3 else _flat_forward()
	var at: Vector3 = player.global_position + dir * cfg.surf_ahead
	at.y = player.global_position.y
	victim.clinch_place(at, atan2(dir.x, dir.z))
	# Face-down, head first along the slide.
	var b: Basis = Basis(Vector3.RIGHT, PI * 0.5)
	victim.body.transform = Transform3D(b, Vector3(0.0, 0.2, 0.0))
	if _smear_at.distance_to(at) > 0.6:
		Gore.smear(at + Vector3.UP * 0.01 + dir * 0.6, Vector3.UP, -dir, 0.7, 0.32)
		_smear_at = at
	if not player.is_sliding():
		# The slide's done, and so is he.
		var e_node: Enemy = victim
		victim.health -= cfg.surf_damage * _ambush_scale
		Gore.spray(victim.body.chest_position(), Vector3.UP, 1.2, 8)
		Sfx.play_at(&"body_fall", at, 0.0, 0.1)
		if victim.health <= 0.0:
			victim.die(null, &"chest", &"impact")
			_count_kill(e_node, &"slide_surf")
		else:
			victim.clinch_drop(dir, player, 3.0)
		throws += 1
		_end()


# ------------------------------------------------------------------ RT, R3, LB

## R3 in the grip: the KB-1 into his neck.
func _knife() -> void:
	_end_window()  # decided: at full speed from here
	_knife_left = cfg.knife_time
	_knife_in = false
	if player.melee and player.melee.knife:
		player.melee.knife.play(player.body.stat(&"melee_speed"), cfg.knife_strike, cfg.knife_time, _knife_mark)
	Sfx.play_ui(&"mw7_swish", -8.0, 0.1)


func _knife_lands() -> void:
	if victim == null or not is_instance_valid(victim):
		_end()
		return
	if player.melee and player.melee.knife:
		player.melee.knife.cut(true)
	if victim.alive and victim.flamer and not victim.flamer.can_detonated:
		# The blade goes into the can instead: it hisses, then it goes. Throw him.
		victim.flamer.schedule_cookoff(cfg.flamer_hiss_time, player)
		Sfx.play_at(&"clinch_hiss", victim.flamer.can_world_position(), 2.0, 0.05)
		Fx._emit(&"sparks", victim.flamer.can_world_position(), Vector3.UP, Color(0.85, 0.9, 1.0, 0.6), 6, 0.6)
		hold_t = minf(hold_t, _hold_total - cfg.flamer_hiss_time - 0.3)
		last_move = &"knife_can"
		EventBus.clinch_move.emit(victim, &"knife_can")
		return
	# In to the guard, and held there: he goes stiff on it.
	var neck: Vector3 = victim.body.bone_position(&"neck")
	var side: Vector3 = _knife_side(neck)
	victim.body.add_wound(&"neck", neck + side * 0.05, 0.03, false)
	victim.body.flinch(-side, 1.2, false)
	Gore.spray(neck + side * 0.05, (side + Vector3.UP * 0.3).normalized(), 0.6, 4)
	Sfx.play_at(&"clinch_knife", neck, -2.0, 0.08)
	Rumble.pulse(player.melee.cfg.rumble, Rumble.Rank.HIT)
	player.kick_view(player.melee.cfg.camera_kick_deg * 0.7)
	TimeControl.hitstop(cfg.knife_hitstop, player.melee.cfg.hitstop_scale)
	_knife_in = true
	var strike: KnifeStrike = cfg.knife_strike
	_knife_left = (strike.pull - strike.contact) / maxf(player.body.stat(&"melee_speed"), 0.1) if strike else 0.0


## Torn out, and he drops where he hung.
func _knife_out() -> void:
	_knife_in = false
	if victim == null or not is_instance_valid(victim):
		_end()
		return
	var e_node: Enemy = victim
	if victim.alive:
		var neck: Vector3 = victim.body.bone_position(&"neck")
		var side: Vector3 = _knife_side(neck)
		Gore.spray(neck + side * 0.06, (side + Vector3.UP * 0.35).normalized(), 1.0, 9)
		Gore.mist(neck + side * 0.06, side, 0.9)
		victim.knife_kill(player)
		_count_kill(e_node, &"knife")
	last_move = &"knife"
	EventBus.clinch_move.emit(e_node, &"knife")
	victim.body.hold_awake = false
	_end()


func _knife_mark() -> Vector3:
	if victim == null or not is_instance_valid(victim) or victim.body == null:
		return Vector3.INF
	if victim.flamer and not victim.flamer.can_detonated:
		return victim.flamer.can_world_position()
	return victim.body.bone_position(&"neck") + Vector3.UP * 0.05


## From his neck out to the side the blade is on: your right.
func _knife_side(neck: Vector3) -> Vector3:
	var cam: Camera3D = player.camera()
	return ((cam.global_position - neck).normalized() * 0.6 + cam.global_basis.x).normalized()


## LB while holding (Augments asks first): true if the Clinch took it.
## The HV-3 vents its swarm into the man in the grip; the KR-5 and the AD-2
## run as they always do (the Clinch carries him on the burn; the arc goes
## through him).
func on_lb(part: ActivePart) -> bool:
	if phase == Phase.STRUGGLE:
		return true
	if phase != Phase.HOLD:
		return false
	var hive: HarvesterHive = part as HarvesterHive
	if hive == null:
		return false
	if held_enemy() and hive.state == ActivePart.State.IDLE and hive.charge >= 1.0 and not hive.is_offline():
		_start_vent(hive)
	else:
		hive._on_denied()
	return true


func _start_vent(hive: HarvesterHive) -> void:
	_vent_hive = hive
	_set_phase(Phase.VENT)
	last_move = &"vent"
	hive.charge = maxf(hive.charge - 1.0, 0.0)
	Sfx.play_ui(&"hv3_release", -1.0, 0.05)
	Sfx.play_at(&"hv3_swarm", victim.body.chest_position(), 2.0, 0.05)
	EventBus.clinch_move.emit(victim, &"vent")


## The swarm out of the palm on his collar strips him in the grip.
func _vent_frame() -> void:
	if victim == null or not is_instance_valid(victim):
		_end()
		return
	_place()
	var k: float = clampf(phase_t / maxf(cfg.vent_time, 0.05), 0.0, 1.0)
	if victim.alive:
		victim.body.set_flay(k, victim.body.chest_position())
		if _rng.randf() < 0.5:
			var at: Vector3 = victim.body.chest_position() + Vector3(_rng.randf_range(-0.2, 0.2), _rng.randf_range(-0.5, 0.4), _rng.randf_range(-0.2, 0.2))
			Gore.mist(at, Vector3.UP, 0.35)
	if k >= 1.0:
		var e_node: Enemy = victim
		if victim.alive:
			Sfx.play_at(&"hv3_feed", victim.body.chest_position(), 0.0, 0.05)
			victim.swarm_kill(null)
			_count_kill(e_node, &"vent")
		var got: float = player.heal(_vent_hive.heal_amount() if _vent_hive else 0.0)
		if got > 0.0:
			Sfx.play_ui(&"hv3_heal", -2.0, 0.0)
		if _vent_hive:
			_vent_hive._since_stop = 0.0
			_vent_hive.healed = got
		# The flayed body hangs on in the grip: the next throw flings it.
		grip_mode = Grip.LIMP
		victim.body.hold_awake = true
		hold_t = minf(hold_t, _hold_total - 1.2)
		_set_phase(Phase.HOLD)


## The KR-5's burn ended with him on the front of it: the impact is the ram's × his mass.
func _spear_impact() -> void:
	_spear = false
	if victim == null or not is_instance_valid(victim) or not victim.alive or not victim.clinched:
		_end()
		return
	var k: float = victim.config.clinch_mass_kg / maxf(cfg.spear_mass_ref, 1.0)
	var v: Vector3 = _spear_dir * maxf(_spear_speed * 0.75, 12.0) * sqrt(k) + Vector3.UP * 2.0
	victim.body.transform = Transform3D.IDENTITY
	victim.clinch_throw(v, player, cfg, cfg.throw_gravity, cfg.throw_stun, _domino_config(), cfg.burst_speed, 0.0, 0.0)
	_watch_thrown(&"rocket_spear")
	throws += 1
	last_move = &"rocket_spear"
	Sfx.play_ui(&"clinch_heave", 2.0, 0.05)
	_rumble(cfg.rumble_spike)
	_kick(cfg.throw_kick_deg * 1.4)
	_end()


## The KR-5's burn with a man held: hits on the men in front are × his mass.
func spear_scale() -> float:
	if _spear and victim and is_instance_valid(victim):
		return maxf(victim.config.clinch_mass_kg / maxf(cfg.spear_mass_ref, 1.0), 1.0)
	return 1.0


# ------------------------------------------------------------------ the boss's arm

func _start_wrench(e: Enemy) -> void:
	if not player.claim_hand(&"left", self):
		return
	var side: float = 1.0 if _rng.randf() < 0.5 else -1.0
	if not e.boss.wrench(player, cfg.wrench_deg, side):
		player.release_hand(&"left", self)
		return
	_wrench_boss = e
	_set_phase(Phase.WRENCH)
	last_move = &"wrench"
	player.move_lock = true
	Sfx.play_ui(&"clinch_lock", 2.0, 0.04)
	Sfx.play_at(&"impact_metal", e.body.bone_position(&"forearm.R"), 0.0, 0.1)
	_rumble(cfg.rumble_lock)
	_kick(cfg.grab_kick_deg)
	EventBus.clinch_move.emit(e, &"wrench")


## On his arm for `wrench_time`, then he throws you off (no hold, no throw).
func _wrench_frame() -> void:
	var e: Enemy = _wrench_boss
	if e == null or not is_instance_valid(e) or e.boss == null or phase_t >= cfg.wrench_time:
		if e and is_instance_valid(e) and e.boss:
			e.boss.wrenched = false
		_wrench_boss = null
		var away: Vector3 = player.global_position - (e.global_position if e and is_instance_valid(e) else player.global_position - _flat_forward())
		away.y = 0.0
		away = away.normalized() if away.length() > 0.05 else -_flat_forward()
		_end()
		player.velocity = away * cfg.wrench_throw_off + Vector3.UP * 3.0
		Sfx.play_ui(&"clinch_check", 2.0, 0.05)
		_kick(Vector3(4.0, 0.0, -3.0))
		_rumble(Vector3(0.8, 0.9, 0.2))
		return
	player.velocity = Vector3(0.0, player.velocity.y, 0.0)


# ------------------------------------------------------------------ the hand

func _ensure_hands() -> void:
	if _hands or player.camera() == null:
		return
	_hands = HANDS.instantiate() as Node3D
	_hands.name = "ClinchHand"
	player.camera().add_child(_hands)
	_grip_hand = _hands.find_child("grip_l", true, false) as Node3D
	if _grip_hand:
		for n: Node in _grip_hand.find_children("*", "Node3D", true, false):
			var f: Node3D = n as Node3D
			for finger: String in ["index_", "middle_", "ring_", "little_", "thumb_"]:
				if f.name.begins_with(finger):
					_fingers.append(f)
					_finger_rest.append(f.quaternion)
	var fist: Node3D = _hands.find_child("fist_r", true, false) as Node3D
	if fist:
		fist.visible = false
	if player.colors:
		player.colors.apply_to_model(_hands, true)
	for n: Node in _hands.find_children("*", "MeshInstance3D", true, false):
		(n as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hands.visible = false


## The left prosthetic hand: out to the collar (or the scruff, the boss's arm,
## the stiff-arm's thrust), the forearm from the left shoulder.
func _update_hand() -> void:
	if _hand_k <= 0.001:
		if _hands:
			_hands.visible = false
		return
	_ensure_hands()
	if _grip_hand == null:
		return
	_hands.visible = true
	var cam: Camera3D = player.camera()
	var inv: Transform3D = cam.global_transform.affine_inverse()
	var goal: Vector3 = _hand_goal
	var collar: Vector3 = Vector3.INF
	var bracing := phase == Phase.STRUGGLE and is_instance_valid(hunter)
	if bracing and not _brace_hand:
		_brace_hand = _grip_hand.duplicate() as Node3D
		_hands.add_child(_brace_hand)
	if _brace_hand:
		_brace_hand.visible = bracing
	if bracing:
		var mount := inv * hunter.kit.right.mount_pose()
		collar = cam.to_global(mount * Vector3(-0.25, -0.04, 0.407))
		var brace := mount * Vector3(-0.22, -0.073, 0.473)
		var along := (brace - Vector3(0.33, -0.36, 0.05)).normalized()
		var up := Vector3(-0.5, 1, 0.4).slide(along).normalized()
		_brace_hand.transform = Transform3D(Basis(along, up, -along.cross(up)), brace - along * 0.095)
	elif is_holding():
		if dog and is_instance_valid(dog):
			collar = SmoothMotion.drawn_point(dog, dog.head_position() + Vector3.DOWN * 0.08)
		elif victim and is_instance_valid(victim):
			# Round his neck from behind (ClinchConfig hand_*: out to his left, ahead, up).
			var fwd: Vector3 = _flat_forward()
			var left: Vector3 = Vector3(fwd.z, 0.0, -fwd.x)
			collar = SmoothMotion.drawn_point(victim, victim.body.bone_position(&"neck")) + (left * cfg.hand_side + fwd * cfg.hand_ahead + Vector3.UP * cfg.hand_up) * victim.config.body_scale
	elif phase == Phase.WRENCH and _wrench_boss and is_instance_valid(_wrench_boss):
		collar = _wrench_boss.body.bone_position(&"forearm.R")
	if collar != Vector3.INF:
		goal = inv * collar
		# The arm at full stretch: the collar, or as far toward it as the arm goes.
		if goal.length() > 0.82:
			goal = goal.normalized() * 0.82
	var hk: float = _hand_k * _hand_k * (3.0 - 2.0 * _hand_k)
	var hand: Vector3 = HAND_REST.lerp(goal, hk)
	var open: float = 0.0
	if _heave_r >= 0.0:
		# The heave: out after him at full stretch, the hand opening, then back.
		var snap: float = _ease_out(_heave_r / maxf(cfg.heave_snap, 0.01))
		var back: float = clampf((_heave_r - cfg.heave_snap * 1.8) / maxf(cfg.heave_follow - cfg.heave_snap * 1.8, 0.01), 0.0, 1.0)
		back = back * back * (3.0 - 2.0 * back)
		hand = _heave_from.lerp(cfg.heave_hand, snap).lerp(HAND_REST, back)
		open = snap * (1.0 - back)
	_hand_now = hand
	for i: int in _fingers.size():
		_fingers[i].quaternion = Quaternion.IDENTITY.slerp(_finger_rest[i], lerpf(1.0, cfg.hand_open, open))
	var x: Vector3 = (hand - SHOULDER_L).normalized()
	var y: Vector3 = Vector3(0.5, 1.0, 0.4).normalized()
	y = (y - x * y.dot(x)).normalized()
	_grip_hand.transform = Transform3D(Basis(x, y, x.cross(y)), hand - x * 0.07)


# ------------------------------------------------------------------ feel

func _rumble(r: Vector3) -> void:
	Rumble.pulse(r, Rumble.Rank.HIT)


func _kick(deg: Vector3) -> void:
	player.kick_view(deg)
