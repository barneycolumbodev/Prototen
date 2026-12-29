class_name PlayerMeleeWeapon
extends Node
## True first-person melee weapon controller for snatched blades (Fire Axe &
## Chinese Cleaver; docs/design.md §5.7d).
##
## Controls while a melee weapon is wielded:
## - Tap RT: snappy directional light combo (2-hit heavy chop on Fire Axe;
##   3-hit wide multi-target butcher's hack on Cleaver with heavy bleed).
## - Hold RT briefly -> Release: Elder Scrolls-style power attack! Lethality
##   and embed/sever odds scale with operative usable_strength, melee_power,
##   weapon weight_kg, and charge.
##   * Fire Axe overhead cleave sinks into the enemy's shoulder blade/collar ->
##     press LT to WRENCH it out, finishing him in an absolute shower of blood!
##   * Chinese Cleaver wide butcher's shear cleanly severs limbs/heads or bites
##     deep into the ribs -> press LT to RIP FREE in a sideways arterial shower!
## - Hold LT -> Press RT: cock arm back and hurl the spinning weapon into an
##   enemy (or stick it into a wall), snapping rapidly back to your own gun.

signal hit_landed(victim: Node, style: StringName, lethal: bool)
signal embedded_started(victim: Enemy)
signal wrench_finished(victim: Enemy)
signal thrown_weapon(projectile: ThrownMelee)
signal state_changed(active: bool, data: MeleeWeaponData)

enum Phase {
	NONE,
	DRAW,
	READY,
	ANTICIPATE,
	POWER_CHARGE,
	LIGHT_SWING,
	POWER_SWING,
	EMBEDDED,
	WRENCHING,
	RECOVER,
	THROW_COCK,
	THROWING,
}

const TRAIL_SAMPLES: int = 18
const TRAIL_LIFE: float = 0.11

var player: Player
var data: MeleeWeaponData
var phase: Phase = Phase.NONE
var phase_t: float = 0.0
var combo_step: int = 0
var power_charge: float = 0.0
var throw_cock: float = 0.0
var embedded_victim: Enemy
var embedded_zone: StringName = &"chest"
var embedded_point: Vector3 = Vector3.ZERO
var embedded_t: float = 0.0
## Stats / counters for tests and HUD.
var swings: int = 0
var power_swings: int = 0
var embeds: int = 0
var wrenches: int = 0
var throws: int = 0
var kills: int = 0

var _rig: ArmRig
var _rig_weapon_id: StringName = &""
var _forearm: Node3D
var _wrist_rest: Transform3D
var _tip_local: Vector3 = Vector3.ZERO
var _base_local: Vector3 = Vector3.ZERO
var _trail: MeshInstance3D
var _im: ImmediateMesh = ImmediateMesh.new()
var _trail_base: PackedVector3Array = PackedVector3Array()
var _trail_tip: PackedVector3Array = PackedVector3Array()
var _trail_age: PackedFloat32Array = PackedFloat32Array()
var _last_trail_pose := Transform3D.IDENTITY
var _sampling: bool = false
var _trail_blood: float = 0.0
var _trail_power: float = 0.0
var _blood_coat: float = 0.0
var _blood_fresh: float = 0.0
var _blood_mats: Array[ShaderMaterial] = []
var _blood_mat_proto: ShaderMaterial
var _sway: Spring = Spring.new(6.0, 0.72)
var _kick_pos: Spring = Spring.new(10.0, 0.55)
var _kick_rot: Spring = Spring.new(10.0, 0.55)
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

var _rt_held_t: float = 0.0
var _hit_done: bool = false
var _wrench_done: bool = false
var _throw_done: bool = false
var _combo_queued: bool = false
var _last_swing_was_power: bool = false
var _power_charge_on_swing: float = 0.0
var _embed_anchor_offset: Vector3 = Vector3.ZERO
var _embed_yaw: float = 0.0
var _cur_pose: Transform3D = Transform3D.IDENTITY
var _phase_pose: Transform3D = Transform3D.IDENTITY
var _sprint_blend: float = 0.0
var _stride_blend: float = 0.0

## Deterministic test / demo input overrides.
var _scripted: bool = false
var _script_rt: bool = false
var _script_rt_prev: bool = false
var _script_lt: bool = false
var _script_lt_prev: bool = false
var _script_wrench: bool = false


func _ready() -> void:
	_rng.randomize()
	player = get_parent() as Player


func _exit_tree() -> void:
	_cleanup_rig()
	_release_embed(false)


func is_active() -> bool:
	return phase != Phase.NONE and data != null


func is_embedded() -> bool:
	return phase == Phase.EMBEDDED


func is_wrenching() -> bool:
	return phase == Phase.WRENCHING


func is_throw_cocking() -> bool:
	return phase == Phase.THROW_COCK and throw_cock > 0.1


func is_charging_power() -> bool:
	return phase == Phase.POWER_CHARGE


func embed_remaining_fraction() -> float:
	if phase != Phase.EMBEDDED or data == null:
		return 0.0
	return clampf(1.0 - embedded_t / maxf(data.embed_hold_max, 0.1), 0.0, 1.0)


func fov_scale() -> float:
	if not is_active() or data == null:
		return 1.0
	if phase == Phase.THROW_COCK:
		return lerpf(1.0, data.throw_zoom_fov_scale, throw_cock)
	if phase == Phase.POWER_CHARGE:
		return lerpf(1.0, 0.94, power_charge)
	if phase == Phase.EMBEDDED or phase == Phase.WRENCHING:
		return 0.93
	return 1.0


## Equips a snatched melee weapon immediately with a rapid badass catch-spin draw.
func equip(p_data: MeleeWeaponData, carry_blood: float = 0.0) -> void:
	if p_data == null:
		return
	_release_embed(false)
	data = p_data
	combo_step = 0
	power_charge = 0.0
	throw_cock = 0.0
	_rt_held_t = 0.0
	_combo_queued = false
	_clear_trail()
	_trail_blood = 0.0
	_trail_power = 0.0
	_blood_coat = clampf(carry_blood, 0.0, 1.0)
	_blood_fresh = 1.0 if carry_blood > 0.05 else 0.0
	_sprint_blend = 0.0
	_stride_blend = 0.0
	_ensure_rig()
	if _rig:
		_rig.visible = true
	_set_phase(Phase.DRAW)
	state_changed.emit(true, data)


## Release a pinned enemy and discard pending swings without losing the weapon.
func cancel_attack() -> void:
	if not is_active():
		return
	if phase == Phase.THROWING and _throw_done:
		# The axe is already in flight even though the follow-through isn't over.
		unequip()
		player.snatch.on_melee_thrown()
		return
	_clear_attack()
	_set_phase(Phase.READY)


func _clear_attack() -> void:
	_release_embed(false)
	if player:
		player.body_motion_rot = Vector3.ZERO
		player.body_motion_pos = Vector3.ZERO
		player.move_lock = false
	_combo_queued = false
	power_charge = 0.0
	throw_cock = 0.0
	_clear_trail()
	_im.clear_surfaces()


## Where the enemy's own model of this weapon (head up +Y, edge +X, its far
## corner at `corner`) lies when it's drawn over the one in the hand.
func held_model_transform(corner: Vector3) -> Transform3D:
	var tip: Node3D = _rig.part("blade_tip") if _rig else null
	if tip == null:
		return Transform3D.IDENTITY
	var turn: Basis = Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP)
	return tip.global_transform.orthonormalized() * Transform3D(turn, -(turn * corner))


## Unequips cleanly (weapon switched away, chained to another snatch, or died).
func unequip() -> void:
	if not is_active():
		return
	_clear_attack()
	phase = Phase.NONE
	data = null
	if _rig:
		_rig.visible = false
	state_changed.emit(false, null)


## Scripted input for GUT tests and capture demos.
func script_input(rt_held: bool, lt_held: bool = false) -> void:
	_scripted = true
	_script_rt = rt_held
	_script_lt = lt_held


func script_wrench() -> void:
	_scripted = true
	_script_wrench = true


func end_script_input() -> void:
	_scripted = false
	_script_rt = false
	_script_rt_prev = false
	_script_lt = false
	_script_lt_prev = false
	_script_wrench = false


func _set_phase(p: Phase) -> void:
	# Retarget from the hand actually drawn on the last frame. A tap, an
	# interrupted wind-up or a chained backhand can enter at any angle.
	_phase_pose = _cur_pose
	phase = p
	phase_t = 0.0
	_hit_done = false
	_wrench_done = false
	_throw_done = false


# ------------------------------------------------------------------ tick

func _physics_process(delta: float) -> void:
	if not is_active() or player == null or player.body == null:
		return
	if player.dead:
		unequip()
		return
	var dt: float = delta * TimeControl.player_boost()
	phase_t += dt

	# Read inputs (controller/mouse or scripted test overrides).
	var live: bool = player.input_enabled and not player.look_blocked and not get_tree().paused
	var rt_down: bool = false
	var rt_just: bool = false
	var rt_rel: bool = false
	var lt_down: bool = false
	var lt_just: bool = false
	if _scripted:
		rt_down = _script_rt
		rt_just = _script_rt and not _script_rt_prev
		rt_rel = not _script_rt and _script_rt_prev
		lt_down = _script_lt or _script_wrench
		lt_just = (_script_lt and not _script_lt_prev) or _script_wrench
		_script_rt_prev = _script_rt
		_script_lt_prev = _script_lt
		_script_wrench = false
	elif live:
		rt_down = Input.is_action_pressed(&"fire")
		rt_just = Input.is_action_just_pressed(&"fire")
		rt_rel = Input.is_action_just_released(&"fire")
		lt_down = Input.is_action_pressed(&"aim")
		lt_just = Input.is_action_just_pressed(&"aim")

	var melee_spd: float = maxf(player.body.stat(&"melee_speed"), 0.25)

	match phase:
		Phase.DRAW:
			if phase_t >= 0.20:
				_set_phase(Phase.READY)
		Phase.READY:
			player.sprint_blocked = false
			player.auto_sprint_blocked = false
			if lt_down:
				player.stop_sprint()
				throw_cock = 0.0
				_set_phase(Phase.THROW_COCK)
			elif rt_just or (rt_down and _combo_queued):
				_combo_queued = false
				player.stop_sprint()
				_rt_held_t = 0.0
				power_charge = 0.0
				_set_phase(Phase.ANTICIPATE)
		Phase.ANTICIPATE:
			player.sprint_blocked = true
			player.auto_sprint_blocked = true
			_rt_held_t += dt
			if not rt_down or rt_rel:
				_begin_light_swing()
			elif _rt_held_t >= data.power_hold_time:
				_set_phase(Phase.POWER_CHARGE)
				_rumble(Vector3(0.2, 0.35, 0.08))
				Sfx.play_ui(&"clinch_lock", -12.0, 0.14)
		Phase.POWER_CHARGE:
			player.sprint_blocked = true
			player.auto_sprint_blocked = true
			_rt_held_t += dt
			var span: float = maxf(data.power_charge_max - data.power_hold_time, 0.05)
			power_charge = clampf((_rt_held_t - data.power_hold_time) / span, 0.0, 1.0)
			if lt_just:
				# Cancel charge into throw cock cleanly if LT pressed.
				power_charge = 0.0
				throw_cock = 0.0
				_set_phase(Phase.THROW_COCK)
			elif not rt_down or rt_rel:
				_begin_power_swing()
		Phase.LIGHT_SWING:
			player.sprint_blocked = true
			player.auto_sprint_blocked = true
			if rt_just and phase_t > data.light_swing_time * 0.45:
				_combo_queued = true
			var dur: float = data.light_swing_time / melee_spd
			_apply_lunge(data.light_lunge_speed, data.light_reach + 0.5)
			if not _hit_done and phase_t >= dur * 0.45:
				_hit_done = true
				_resolve_light_hit()
			if phase_t >= dur:
				_set_phase(Phase.RECOVER)
		Phase.POWER_SWING:
			player.sprint_blocked = true
			player.auto_sprint_blocked = true
			var dur: float = data.power_swing_time / melee_spd
			_apply_lunge(data.power_lunge_speed, data.power_reach + 0.7)
			if not _hit_done and phase_t >= dur * 0.46:
				_hit_done = true
				_resolve_power_hit()
			if phase == Phase.POWER_SWING and phase_t >= dur:
				_set_phase(Phase.RECOVER)
		Phase.EMBEDDED:
			_tick_embedded(dt, lt_just)
		Phase.WRENCHING:
			_tick_wrenching(dt)
		Phase.RECOVER:
			player.sprint_blocked = false
			var rec_base: float = data.power_recovery if _last_swing_was_power else data.light_recovery
			var dur: float = rec_base / melee_spd
			if rt_just and phase_t >= dur * 0.35:
				_combo_queued = true
			if _combo_queued and phase_t >= dur * 0.58 and not _last_swing_was_power:
				_combo_queued = false
				_rt_held_t = 0.0
				_set_phase(Phase.ANTICIPATE)
			elif lt_down and phase_t >= dur * 0.45:
				throw_cock = 0.0
				_set_phase(Phase.THROW_COCK)
			elif phase_t >= dur:
				combo_step = 0
				_set_phase(Phase.READY)
		Phase.THROW_COCK:
			player.sprint_blocked = true
			player.auto_sprint_blocked = true
			throw_cock = move_toward(throw_cock, 1.0, dt / maxf(data.throw_cock_time, 0.04))
			if not lt_down:
				throw_cock = 0.0
				_set_phase(Phase.READY)
			elif rt_just and throw_cock >= 0.25:
				_set_phase(Phase.THROWING)
				_play_sound(&"melee_throw", 0.0, 0.1)
				_rumble(Vector3(0.45, 0.75, 0.12))
				_cam_kick(Vector3(-2.6, -1.8, 3.5))
		Phase.THROWING:
			player.sprint_blocked = true
			if not _throw_done and phase_t >= 0.055:
				_throw_done = true
				_execute_throw()
			if phase == Phase.THROWING and phase_t >= 0.18:
				var snatch: PlayerSnatch = player.snatch
				unequip()
				if snatch:
					snatch.on_melee_thrown()


func _process(delta: float) -> void:
	if not is_active() or _rig == null or player == null:
		return
	var dt: float = delta * TimeControl.player_boost()
	if _blood_fresh > 0.0:
		_blood_fresh = maxf(_blood_fresh - dt / 40.0, 0.0)
		_apply_blood()
	_update_body_motion()
	_update_viewmodel(dt)
	_update_trail(dt)


# ------------------------------------------------------------------ combat moves

func _begin_light_swing() -> void:
	_last_swing_was_power = false
	swings += 1
	_trail_blood = 0.0
	_trail_power = 0.0
	_set_phase(Phase.LIGHT_SWING)
	_play_prefixed(&"swing", -2.0, 0.12)
	var sign_x: float = 1.0 if (combo_step % 2 == 0) else -1.0
	_cam_kick(Vector3(-1.1, sign_x * 1.4, sign_x * 2.4))
	combo_step = (combo_step + 1) % maxi(data.combo_steps, 1)


func _begin_power_swing() -> void:
	_last_swing_was_power = true
	_power_charge_on_swing = power_charge
	power_swings += 1
	swings += 1
	_trail_blood = 0.0
	_trail_power = 1.0
	_set_phase(Phase.POWER_SWING)
	var bank: StringName = StringName(data.sound_prefix + "power")
	if not Sfx.bank(bank).is_empty():
		Sfx.play_ui(bank, 1.0, 0.08)
	else:
		_play_prefixed(&"swing", 2.0, 0.08)
	if data.power_style == &"overhead_axe":
		_cam_kick(Vector3(-4.2, 0.8, 2.0))
	else:
		_cam_kick(Vector3(-1.8, 4.4, 5.2))
	power_charge = 0.0


func _apply_lunge(lunge_speed: float, max_dist: float) -> void:
	if lunge_speed <= 0.0:
		return
	var t: Enemy = _primary_enemy(max_dist, 65.0)
	if t == null:
		return
	var to: Vector3 = t.global_position - player.global_position
	to.y = 0.0
	if to.length() > 1.05:
		var dir: Vector3 = to.normalized()
		var along: float = Vector3(player.velocity.x, 0.0, player.velocity.z).dot(dir)
		if along < lunge_speed:
			player.velocity += dir * (lunge_speed - along)


func _resolve_light_hit() -> void:
	var targets: Array[Dictionary] = _collect_targets(data.light_reach, data.light_arc_deg, data.light_cleave_max)
	if targets.is_empty():
		_check_world_clang(data.light_reach)
		return
	var str_k: float = player.body.usable_strength() * player.body.stat(&"melee_power")
	var weight_k: float = pow(maxf(data.weight_kg, 0.3), 0.35)
	var cam: Camera3D = player.camera()
	var any_lethal: bool = false
	for entry: Dictionary in targets:
		var node: Node = entry["node"]
		var zone: StringName = entry["zone"]
		var hit_at: Vector3 = entry["point"]
		var dir: Vector3 = entry["dir"]
		var enemy: Enemy = node as Enemy
		var dog: AttackDog = node as AttackDog
		if dog:
			var dmg_d: float = data.light_damage * str_k * weight_k
			var lethal_d: bool = dmg_d >= dog.health
			dog.strike(9999.0 if lethal_d else dmg_d, dir * data.light_push, player)
			any_lethal = any_lethal or lethal_d
			_emit_hit_feedback(dog, hit_at, dir, zone, &"light", lethal_d)
			continue
		if enemy == null or not enemy.alive:
			continue
		var head: bool = zone == &"head" or zone == &"neck"
		var dmg: float = data.light_damage * str_k * weight_k * (1.55 if head else 1.0)
		var lethal: bool = dmg >= enemy.health
		any_lethal = any_lethal or lethal
		if data.light_bleed_dps > 0.0:
			enemy.bleed_dps = maxf(enemy.bleed_dps, data.light_bleed_dps)
		if enemy.body:
			enemy.body.add_wound(zone, hit_at, 0.036, true)
		# Cleaver combo finisher (step 0 just wrapped from 2) has a crisp forearm/hand sever chance on wounded men!
		var did_sever: bool = false
		if Gore.is_maximum() and enemy.boss == null and data.power_style == &"butcher_cleave" \
				and (lethal or enemy.health < enemy.config.health * 0.55) \
				and zone in [&"r_forearm", &"l_forearm", &"r_hand", &"l_hand", &"head", &"neck"]:
			var seg: StringName = _zone_to_segment(zone)
			if seg != &"" and _rng.randf() < (0.65 if lethal else 0.35):
				did_sever = enemy.sever(seg, dir * 5.0 + Vector3.UP * 2.2, false, null, zone)
		if enemy.alive:
			enemy.knock_back(dir * data.light_push + Vector3.UP * 1.1, player, 9999.0 if lethal else dmg, 0.3)
		if not enemy.alive or did_sever:
			any_lethal = true
		var across: Vector3 = (-cam.global_basis.x - cam.global_basis.y * 0.25 + dir * 0.5).normalized()
		Gore.spray(hit_at, across, 1.35 if lethal else 0.85, 11 if lethal else 6)
		Gore.mist(hit_at, across, 0.9 if lethal else 0.5)
		_emit_hit_feedback(enemy, hit_at, dir, zone, &"light", not enemy.alive)

	_play_hit_sound(false)
	_coat_blood(data.blood_per_hit * (1.35 if any_lethal else 1.0))
	_trail_blood = 1.0
	TimeControl.hitstop(data.hitstop_light * (1.35 if any_lethal else 1.0), data.hitstop_scale)
	_rumble(Vector3(0.7, 0.9, 0.14) if any_lethal else Vector3(0.45, 0.65, 0.10))
	_kick_pos.kick(Vector3(0.0, -0.02, 0.05))


func _resolve_power_hit() -> void:
	var targets: Array[Dictionary] = _collect_targets(data.power_reach, data.power_arc_deg, data.power_cleave_max)
	if targets.is_empty():
		_check_world_clang(data.power_reach)
		return
	var str_u: float = player.body.usable_strength()
	var mp: float = player.body.stat(&"melee_power")
	var weight_k: float = pow(maxf(data.weight_kg, 0.3), 0.45)
	var cam: Camera3D = player.camera()

	var did_embed: bool = false
	var any_lethal: bool = false

	for idx: int in targets.size():
		var entry: Dictionary = targets[idx]
		var node: Node = entry["node"]
		var zone: StringName = entry["zone"]
		var hit_at: Vector3 = entry["point"]
		var dir: Vector3 = entry["dir"]
		var dog: AttackDog = node as AttackDog
		if dog:
			dog.strike(9999.0, dir * data.power_push + Vector3.UP * 2.5, player)
			any_lethal = true
			Gore.spray(hit_at, dir + Vector3.UP * 0.4, 1.8, 14)
			_emit_hit_feedback(dog, hit_at, dir, zone, &"power", true)
			continue
		var enemy: Enemy = node as Enemy
		if enemy == null or not enemy.alive:
			continue
		var head_or_neck: bool = zone == &"head" or zone == &"neck"
		var hp_frac: float = clampf(enemy.health / maxf(enemy.config.health, 1.0), 0.0, 1.0)
		var kill_prob: float = data.lethal_chance(str_u, mp, _power_charge_on_swing, hp_frac, enemy.config.plate_carrier, head_or_neck)
		var dmg: float = data.power_damage * str_u * mp * weight_k * lerpf(0.85, 1.25, _power_charge_on_swing)

		# Bosses take chunky heavy damage & stagger (never insta-pinned at full HP).
		if enemy.boss != null:
			enemy.knock_back(dir * data.power_push, player, dmg, 0.35)
			Gore.spray(hit_at, dir + Vector3.UP * 0.4, 1.6, 12)
			_emit_hit_feedback(enemy, hit_at, dir, zone, &"power", not enemy.alive)
			continue

		# --- Signature Move A: Primary target EMBED (Fire Axe shoulder-blade sink / Cleaver ribcage bite) ---
		if idx == 0 and not did_embed and enemy.can_be_melee_embedded():
			var wants_embed: bool = false
			if data.power_style == &"overhead_axe":
				# Overhead Fire Axe strike loves sinking deep into shoulder/chest/neck/head!
				wants_embed = _rng.randf() < clampf(data.power_embed_chance * (0.55 + kill_prob * 0.65), 0.25, 0.96)
			else:
				# Cleaver: head/neck/arms prefer clean decapitation/sever; torso/chest prefers deep ribcage bite -> LT RIP FREE!
				var is_torso: bool = zone in [&"chest", &"stomach", &"pelvis"]
				if is_torso:
					wants_embed = _rng.randf() < clampf(data.power_embed_chance * (0.55 + kill_prob * 0.6), 0.25, 0.92)
			if wants_embed:
				did_embed = true
				_enter_embedded(enemy, zone, hit_at, dir)
				return

		# --- Signature Move B: Lethal power strike / Cleaver decapitation & limb sever ---
		var lethal: bool = dmg >= enemy.health or _rng.randf() < kill_prob
		var did_sever: bool = false
		if Gore.is_maximum():
			var seg: StringName = _zone_to_segment(zone)
			if seg == &"" and data.power_style == &"butcher_cleave" and lethal:
				seg = &"upper_arm_R" if _rng.randf() < 0.55 else &"head"
			if seg != &"" and (lethal or _rng.randf() < data.power_sever_bonus * clampf(str_u, 0.7, 1.5)):
				var sever_vel: Vector3 = (dir * 5.2 + cam.global_basis.x * (-2.8) + Vector3.UP * 2.8)
				did_sever = enemy.sever(seg, sever_vel, seg == &"head" and data.power_style == &"overhead_axe", null, zone)
		if enemy.body:
			enemy.body.add_wound(zone, hit_at, 0.055, true)
		if enemy.alive:
			if lethal:
				enemy.health = 0.0
				enemy.velocity = dir * data.power_push + Vector3.UP * 2.2
				enemy.die(null, zone, &"melee_power")
			else:
				enemy.bleed_dps = maxf(enemy.bleed_dps, 16.0)
				enemy.knock_back(dir * data.power_push + Vector3.UP * 1.5, player, dmg, 0.55)
		any_lethal = any_lethal or not enemy.alive or did_sever
		var jet_dir: Vector3 = (-cam.global_basis.x * 0.6 + Vector3.UP * 0.5 + dir * 0.5).normalized()
		Gore.spurt(hit_at, jet_dir, 5.5 if lethal else 3.6, 20 if lethal else 10, 4)
		Gore.spray(hit_at, jet_dir, 2.0 if lethal else 1.2, 16 if lethal else 8)
		Gore.mist(hit_at, jet_dir, 1.3 if lethal else 0.7)
		_emit_hit_feedback(enemy, hit_at, dir, zone, &"power", not enemy.alive)

	_play_hit_sound(true)
	_coat_blood(data.blood_per_hit * 1.8)
	_trail_blood = 1.0
	TimeControl.hitstop(data.hitstop_power * (1.25 if any_lethal else 1.0), data.hitstop_scale)
	_rumble(Vector3(0.9, 1.0, 0.22))
	player.add_shake(0.32 if any_lethal else 0.18)


func _enter_embedded(enemy: Enemy, zone: StringName, hit_at: Vector3, dir: Vector3) -> void:
	embeds += 1
	embedded_victim = enemy
	embedded_zone = &"chest" if zone == &"stomach" else zone
	embedded_point = hit_at
	embedded_t = 0.0
	var fwd: Vector3 = _flat_forward()
	var right: Vector3 = Vector3(-fwd.z, 0.0, fwd.x)
	_embed_yaw = atan2(-fwd.x, -fwd.z)
	_embed_anchor_offset = fwd * 1.28 + right * 0.14
	enemy.melee_embed_lock(player, hit_at, embedded_zone)
	if enemy.body:
		enemy.body.add_wound(embedded_zone, hit_at, 0.055, true)
	# Heavy initial sink-in sound, bone crunch, spray, hitstop and camera punch!
	var bank: StringName = StringName(data.sound_prefix + "embed")
	Sfx.play_ui(bank, 2.5, 0.06)
	Sfx.play_at(&"impact_flesh", hit_at, 2.0, 0.08)
	Gore.spurt(hit_at, Vector3.UP * 0.75 - dir * 0.4, 4.4, 18, 3)
	Gore.spray(hit_at, Vector3.UP * 0.6 - dir * 0.5, 1.5, 12)
	Gore.mist(hit_at, Vector3.UP * 0.4 - dir * 0.6, 1.0)
	_coat_blood(data.blood_per_hit * 1.4)
	_trail_blood = 1.0
	TimeControl.hitstop(data.hitstop_power, data.hitstop_scale)
	_rumble(Vector3(0.95, 1.0, 0.22))
	player.add_shake(0.30)
	_cam_kick(Vector3(-5.0, 0.6, 2.6) if data.power_style == &"overhead_axe" else Vector3(-2.0, 4.2, 4.0))
	player.move_lock = true
	_set_phase(Phase.EMBEDDED)
	embedded_started.emit(enemy)
	_emit_hit_feedback(enemy, hit_at, dir, embedded_zone, &"embed", false)


func _tick_embedded(dt: float, lt_just: bool) -> void:
	embedded_t += dt
	if embedded_victim == null or not is_instance_valid(embedded_victim) or not embedded_victim.alive:
		_release_embed(false)
		_set_phase(Phase.READY)
		return
	# Keep pinned enemy framed in front of the operative's stuck weapon, hunched & thrashing!
	var fwd: Vector3 = _flat_forward()
	var right: Vector3 = Vector3(-fwd.z, 0.0, fwd.x)
	var at: Vector3 = player.global_position + fwd * 1.28 + right * 0.14
	at.y = player.global_position.y
	embedded_victim.melee_embed_place(at, atan2(-fwd.x, -fwd.z))
	if fmod(embedded_t, 0.28) < dt:
		var wound_pos: Vector3 = _embed_world_spot()
		Gore.spray(wound_pos, Vector3.UP * 0.5 - fwd * 0.5, 0.85, 4)
	if lt_just:
		_set_phase(Phase.WRENCHING)
		var bank: StringName = StringName(data.sound_prefix + ("wrench" if data.power_style == &"overhead_axe" else "rip"))
		Sfx.play_ui(bank, 3.5, 0.06)
		_rumble(Vector3(0.7, 0.95, 0.16))
		return
	if embedded_t >= data.embed_hold_max:
		# Timeout safety: enemy slumps loose (wounded & heavily bleeding) so the player is never trapped.
		_release_embed(true)
		_set_phase(Phase.RECOVER)


func _tick_wrenching(dt: float) -> void:
	var k: float = clampf(phase_t / maxf(data.wrench_time, 0.05), 0.0, 1.0)
	if embedded_victim and is_instance_valid(embedded_victim) and embedded_victim.alive:
		var fwd: Vector3 = _flat_forward()
		var right: Vector3 = Vector3(-fwd.z, 0.0, fwd.x)
		var pull_back: float = smoothstep(0.0, data.wrench_release_at, k) * 0.14
		var at: Vector3 = player.global_position + fwd * (1.28 - pull_back) + right * 0.14
		at.y = player.global_position.y
		embedded_victim.melee_embed_place(at, atan2(-fwd.x, -fwd.z))
	if not _wrench_done and k >= data.wrench_release_at:
		_wrench_done = true
		_execute_wrench_finish()
	if k >= 1.0:
		player.move_lock = false
		_set_phase(Phase.READY)


func _execute_wrench_finish() -> void:
	wrenches += 1
	var v: Enemy = embedded_victim
	embedded_victim = null
	player.move_lock = false
	var cam: Camera3D = player.camera()
	var fwd: Vector3 = -cam.global_basis.z if cam else _flat_forward()
	var right: Vector3 = cam.global_basis.x if cam else Vector3.RIGHT
	var spot: Vector3 = _embed_world_spot_for(v)
	if v and is_instance_valid(v):
		v.melee_embed_release()
		var str_u: float = player.body.usable_strength()
		# Massive blood shower: multiple high-pressure arterial jets, heavy mist, chunks, floor splats!
		var jets: int = data.wrench_blood_jets
		for i: int in jets:
			var ang: float = (float(i) / maxf(float(jets - 1), 1.0) - 0.5) * 1.4
			var jet_dir: Vector3
			if data.power_style == &"overhead_axe":
				# Explosive upward & back arterial fountain ripped out of the shoulder blade!
				jet_dir = (Vector3.UP * (0.9 + 0.35 * sin(float(i))) - fwd * 0.55 + right * ang * 0.8).normalized()
			else:
				# Violent wide sideways curtain ripped horizontally across the chest/ribs!
				jet_dir = (right * (0.95 + 0.3 * absf(ang)) + Vector3.UP * (0.45 + 0.3 * ang) - fwd * 0.35).normalized()
			Gore.spurt(spot, jet_dir, 6.2 + _rng.randf_range(0.0, 2.2), 18, 5)
		Gore.spray(spot, Vector3.UP * 0.7 - fwd * 0.5, 2.6, 28)
		Gore.mist(spot, Vector3.UP * 0.5 - fwd * 0.5, 2.2)
		Gore.burst_chunks(spot, Vector3.UP * 0.7 - fwd * 0.4 + right * 0.3, 9, 5.2)
		Gore.splat(Vector3(spot.x, player.global_position.y + 0.02, spot.z), Vector3.UP, 0.95)
		if v.body:
			v.body.add_wound(embedded_zone, spot, 0.075, true)
		# Maximum gore: chance to tear off the shoulder/arm or head as the blade rips free!
		if Gore.is_maximum() and v.boss == null and _rng.randf() < data.wrench_sever_chance * clampf(str_u, 0.8, 1.5):
			var seg: StringName = &"upper_arm_R" if data.power_style == &"overhead_axe" else (&"head" if embedded_zone in [&"head", &"neck"] else &"upper_arm_R")
			v.sever(seg, (Vector3.UP * 3.8 - fwd * 2.5 + right * 3.2), false, null, embedded_zone)
		if v.alive:
			v.health = 0.0
			v.velocity = fwd * 3.6 + Vector3.UP * 1.6 + right * (2.4 if data.power_style == &"butcher_cleave" else -1.2)
			v.die(null, embedded_zone, &"axe_wrench" if data.power_style == &"overhead_axe" else &"cleaver_rip")
		wrench_finished.emit(v)
		_emit_hit_feedback(v, spot, fwd, embedded_zone, &"wrench", true)
	# Visceral camera yank, rumble, hitstop, and drench the blade in fresh blood!
	_coat_blood(data.blood_per_wrench)
	_trail_blood = 1.0
	TimeControl.hitstop(data.hitstop_wrench, data.hitstop_scale)
	Rumble.play(&"tear")
	player.add_shake(0.48)
	if data.power_style == &"overhead_axe":
		_cam_kick(Vector3(6.8, -2.5, -5.2))
	else:
		_cam_kick(Vector3(2.4, -7.2, -6.5))
	Sfx.play_at(&"gore_sever", spot, 2.5, 0.08)


func _release_embed(apply_bleed: bool) -> void:
	if embedded_victim and is_instance_valid(embedded_victim):
		embedded_victim.melee_embed_release()
		if apply_bleed and embedded_victim.alive:
			embedded_victim.bleed_dps = maxf(embedded_victim.bleed_dps, 18.0)
	embedded_victim = null
	if player:
		player.move_lock = false


func _execute_throw() -> void:
	throws += 1
	var cam: Camera3D = player.camera()
	var origin: Vector3 = cam.global_position + (-cam.global_basis.z) * 0.45 + cam.global_basis.x * 0.16 - cam.global_basis.y * 0.06
	var dir: Vector3 = -cam.global_basis.z
	var proj: ThrownMelee = ThrownMelee.launch(data, player, origin, dir, player.snatch_config)
	thrown_weapon.emit(proj)


func _emit_hit_feedback(victim: Node, hit_at: Vector3, dir: Vector3, zone: StringName, style: StringName, lethal: bool) -> void:
	if lethal:
		kills += 1
	var bh: BallisticHit = BallisticHit.new()
	bh.point = hit_at
	bh.direction = dir
	bh.shooter = player
	var dinfo: DamageInfo = DamageInfo.new()
	dinfo.zone = zone
	dinfo.type = DamageInfo.Type.BLADE
	dinfo.source = player
	if zone == &"head" or zone == &"neck":
		dinfo.flags |= DamageInfo.Flags.HEADSHOT
	bh.damage = dinfo
	var kind: StringName = &"kill" if lethal else (&"headshot" if (zone == &"head" or zone == &"neck") else &"hit")
	EventBus.target_hit.emit(kind, bh)
	EventBus.melee_weapon_hit.emit(victim, style, lethal)
	hit_landed.emit(victim, style, lethal)


# ------------------------------------------------------------------ targeting

func _collect_targets(reach: float, arc_deg: float, max_hits: int) -> Array[Dictionary]:
	var cam: Camera3D = player.camera()
	if cam == null:
		return []
	var eye: Vector3 = cam.global_position
	var fwd: Vector3 = -cam.global_basis.z
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	var candidates: Array[Dictionary] = []

	# 1. Exact crosshair raycast on LAYER_HITBOX first so aiming at a head/shoulder/arm is honoured!
	var center_zone: Dictionary = {}
	var ray_q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(eye, eye + fwd * (reach + 0.35), Ballistics.LAYER_HITBOX)
	ray_q.exclude = [player.get_rid()]
	var ray_res: Dictionary = space.intersect_ray(ray_q)
	if not ray_res.is_empty():
		var col_obj: Object = ray_res["collider"]
		var hp: HitboxPart = col_obj as HitboxPart
		if hp and hp.target:
			center_zone[hp.target] = [hp.get_meta(&"zone", &"chest"), ray_res["position"]]

	# 2. Living enemies within reach & swing arc.
	for n: Node in Enemy.in_reach(get_tree()):
		var e: Enemy = n as Enemy
		if e == null or not e.alive or e.clinched:
			continue
		var chest: Vector3 = e.body.chest_position() if e.body else e.global_position + Vector3.UP * 1.25
		var to: Vector3 = chest - eye
		var dist: float = to.length()
		if dist > reach + 0.45:
			continue
		var ang: float = rad_to_deg(fwd.angle_to(to / maxf(dist, 0.01)))
		if ang > arc_deg * 0.5 and dist > 0.95:
			continue
		var wall_q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(eye, chest, Ballistics.LAYER_WORLD)
		if not space.intersect_ray(wall_q).is_empty():
			continue
		var zone: StringName = &"chest"
		var hit_pt: Vector3 = chest
		if center_zone.has(e):
			zone = center_zone[e][0]
			hit_pt = center_zone[e][1]
		elif e.body:
			# Choose closest anatomical hitbox to aim ray.
			var head_p: Vector3 = e.body.head_position()
			var head_ang: float = rad_to_deg(fwd.angle_to((head_p - eye).normalized()))
			if head_ang < 14.0 and (data.power_style == &"overhead_axe" or head_ang < ang):
				zone = &"head"
				hit_pt = head_p
		var flat_dir: Vector3 = e.global_position - player.global_position
		flat_dir.y = 0.0
		flat_dir = flat_dir.normalized() if flat_dir.length() > 0.05 else _flat_forward()
		candidates.append({"node": e, "zone": zone, "point": hit_pt, "dir": flat_dir, "score": ang + dist * 9.0})

	# 3. Living attack dogs in reach.
	for n: Node in get_tree().get_nodes_in_group(&"dogs"):
		var d: AttackDog = n as AttackDog
		if d == null or not d.alive:
			continue
		var at: Vector3 = d.chest_position()
		var flat: Vector3 = at - player.global_position
		flat.y = 0.0
		var dist: float = flat.length()
		if dist > reach + 0.55:
			continue
		var flat_fwd: Vector3 = _flat_forward()
		var ang: float = rad_to_deg(flat_fwd.angle_to(flat / maxf(dist, 0.01)))
		if ang > arc_deg * 0.5 and dist > 0.95:
			continue
		candidates.append({"node": d, "zone": &"chest", "point": at, "dir": flat.normalized() if dist > 0.05 else flat_fwd, "score": ang + dist * 10.0})

	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var sa: float = a["score"]
		var sb: float = b["score"]
		return sa < sb
	)
	if candidates.size() > max_hits:
		candidates.resize(max_hits)
	return candidates


func _primary_enemy(reach: float, arc_deg: float) -> Enemy:
	var list: Array[Dictionary] = _collect_targets(reach, arc_deg, 1)
	if list.is_empty():
		return null
	var first_node: Node = list[0]["node"]
	return first_node as Enemy


func _check_world_clang(reach: float) -> void:
	var cam: Camera3D = player.camera()
	if cam == null:
		return
	var eye: Vector3 = cam.global_position
	var fwd: Vector3 = -cam.global_basis.z
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(eye, eye + fwd * reach, Ballistics.LAYER_WORLD | Ballistics.LAYER_PROPS)
	var res: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(q)
	if not res.is_empty():
		var hit_pos: Vector3 = res["position"]
		var hit_norm: Vector3 = res["normal"]
		Sfx.play_at(&"melee_stick_world", hit_pos, -3.0, 0.12)
		Fx._emit(&"sparks", hit_pos, hit_norm, Color(1.0, 0.85, 0.55, 1.0), 8, 0.7)
		_rumble(Vector3(0.35, 0.45, 0.07))
		_kick_pos.kick(Vector3(0.0, 0.01, 0.04))


static func _zone_to_segment(zone: StringName) -> StringName:
	match zone:
		&"head", &"neck":
			return &"head"
		&"r_upper_arm":
			return &"upper_arm_R"
		&"l_upper_arm":
			return &"upper_arm_L"
		&"r_forearm":
			return &"forearm_R"
		&"l_forearm":
			return &"forearm_L"
		&"r_hand":
			return &"hand_R"
		&"l_hand":
			return &"hand_L"
	return &""


# ------------------------------------------------------------------ viewmodel & procedural animation

func _ensure_rig() -> void:
	if player == null or player.camera() == null or data == null:
		return
	if _rig != null and _rig_weapon_id == data.weapon_id:
		_apply_blood()
		return
	_cleanup_rig()
	var scene: PackedScene = load(data.fp_scene_path) as PackedScene
	if scene == null:
		return
	_rig = ArmRig.make(player, scene, null, "MeleeWeaponRig")
	_rig_weapon_id = data.weapon_id
	_forearm = _rig.part("forearm")
	if _forearm:
		_wrist_rest = KnifeViewmodel._local_to(_forearm, _rig)
	var tip: Node3D = _rig.part("blade_tip")
	var base: Node3D = _rig.part("blade_base")
	if tip and base:
		_tip_local = KnifeViewmodel._local_to(tip, _rig).origin
		_base_local = KnifeViewmodel._local_to(base, _rig).origin
	_setup_blood_shader()
	_trail = MeshInstance3D.new()
	_trail.name = "MeleeWeaponTrail"
	_trail.mesh = _im
	_trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat: ShaderMaterial = ShaderMaterial.new()
	var sh: Shader = Shader.new()
	sh.code = KnifeViewmodel.TRAIL_SHADER
	mat.shader = sh
	_trail.material_override = mat
	player.camera().add_child(_trail)


func _cleanup_rig() -> void:
	_blood_mats.clear()
	if is_instance_valid(_rig):
		_rig.queue_free()
	_rig = null
	_forearm = null
	_rig_weapon_id = &""
	if is_instance_valid(_trail):
		_trail.queue_free()
	_trail = null


func _setup_blood_shader() -> void:
	_blood_mats.clear()
	if _rig == null or _rig.model == null:
		return
	if _blood_mat_proto == null:
		_blood_mat_proto = ShaderMaterial.new()
		var sh: Shader = Shader.new()
		sh.code = KnifeViewmodel.BLOOD_SHADER
		_blood_mat_proto.shader = sh
		_blood_mat_proto.render_priority = 1
	for node: Node in _rig.model.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh == null:
			continue
		var to_mesh: Transform3D = KnifeViewmodel._local_to(mi, _rig).affine_inverse()
		var bm: ShaderMaterial = null
		for i: int in mi.mesh.get_surface_count():
			var m: Material = mi.get_active_material(i)
			if m == null or not m.resource_name.begins_with("blade_"):
				continue
			var own: Material = m.duplicate() as Material
			if bm == null:
				bm = _blood_mat_proto.duplicate() as ShaderMaterial
				bm.set_shader_parameter(&"tip", to_mesh * _tip_local)
				bm.set_shader_parameter(&"base", to_mesh * _base_local)
				_blood_mats.append(bm)
			own.next_pass = bm
			mi.set_surface_override_material(i, own)
	_apply_blood()


func _coat_blood(amount: float) -> void:
	_blood_coat = clampf(_blood_coat + amount, 0.0, 1.0)
	_blood_fresh = 1.0
	_apply_blood()


func _apply_blood() -> void:
	for bm: ShaderMaterial in _blood_mats:
		bm.set_shader_parameter(&"coat", _blood_coat)
		bm.set_shader_parameter(&"fresh", _blood_fresh)


## Model axes (Godot, from build_melee_fp.py): +X = cutting edge / front of knuckles
## (-X = forearm back to elbow), +Y = back of right hand, -Z = shaft / blade out thumb side.
func _pose(pos: Vector3, edge_dir: Vector3, shaft_dir: Vector3) -> Transform3D:
	var x_ax: Vector3 = edge_dir.normalized()
	var s_proj: Vector3 = shaft_dir - x_ax * shaft_dir.dot(x_ax)
	if s_proj.length_squared() < 0.0001:
		s_proj = Vector3.UP - x_ax * Vector3.UP.dot(x_ax)
	var z_ax: Vector3 = -s_proj.normalized()
	var y_ax: Vector3 = z_ax.cross(x_ax).normalized()
	return Transform3D(Basis(x_ax, y_ax, z_ax).orthonormalized(), pos)


func _lerp_pose(a: Transform3D, b: Transform3D, k: float) -> Transform3D:
	var t: float = clampf(k, 0.0, 1.0)
	var qa: Quaternion = a.basis.orthonormalized().get_rotation_quaternion()
	var qb: Quaternion = b.basis.orthonormalized().get_rotation_quaternion()
	return Transform3D(Basis(qa.slerp(qb, t)), a.origin.lerp(b.origin, t))


## The wrist leads the blade and pushes forward through contact. The
## existing hit check is at 45–46% of the swing, near the fastest part
## of this arc. Motion is sampled from the action clock, even on hit-stop.
func _stroke(windup: Transform3D, follow: Transform3D, k: float, arc: Vector3) -> Transform3D:
	var cut := smoothstep(0.035, 0.865, k)
	var pose := _lerp_pose(windup, follow, cut)
	pose.origin += arc * (4.0 * cut * (1.0 - cut))
	return _lerp_pose(_phase_pose, pose, smoothstep(0.0, 0.32, k))


func _ready_pose() -> Transform3D:
	if data and data.power_style == &"overhead_axe":
		# Fire axe held tall & upright on the right third, crimson head gleaming and cutting bit facing forward-left!
		return _pose(Vector3(0.24, -0.26, -0.44), Vector3(-0.34, 0.16, -0.93), Vector3(-0.22, 0.96, 0.14))
	# Chinese cleaver held tall on the right third, angled so its broad kurouchi + mirror blade reads cleanly!
	return _pose(Vector3(0.23, -0.26, -0.42), Vector3(-0.44, 0.14, -0.89), Vector3(-0.24, 0.95, 0.10))


func _update_viewmodel(dt: float) -> void:
	var lv: Vector2 = player.look_sway()
	_sway.target = Vector3(clampf(-lv.y * 0.0007, -0.05, 0.05), clampf(lv.x * 0.001, -0.07, 0.07), clampf(-lv.x * 0.0009, -0.08, 0.08))
	_sway.step(dt)
	_kick_pos.step(dt)
	_kick_rot.step(dt)

	var ready_x: Transform3D = _ready_pose()
	var goal: Transform3D = ready_x
	var melee_spd: float = maxf(player.body.stat(&"melee_speed"), 0.25)
	var is_axe: bool = data.power_style == &"overhead_axe"
	var sprint := phase == Phase.READY and player.is_sprinting()
	_sprint_blend = move_toward(_sprint_blend, 1.0 if sprint else 0.0, dt * 7.5)

	match phase:
		Phase.DRAW:
			var k: float = clampf(phase_t / 0.20, 0.0, 1.0)
			var e: float = 1.0 - pow(1.0 - k, 3.0)
			# Snappy catch-flip up from lower-center into upright ready grip!
			var start_x: Transform3D = _pose(Vector3(0.06, -0.44, -0.34), Vector3(-0.62, 0.35, -0.70), Vector3(0.25, 0.85, 0.46))
			goal = _lerp_pose(start_x, ready_x, e)
		Phase.READY:
			goal = ready_x
			if _sprint_blend > 0.0:
				var spr: Transform3D = _pose(Vector3(0.28, -0.34, -0.38), Vector3(-0.52, -0.18, -0.83), Vector3(-0.36, 0.91, -0.18))
				goal = _lerp_pose(ready_x, spr, 0.85 * smoothstep(0.0, 1.0, _sprint_blend))
			goal = _lerp_pose(_phase_pose, goal, smoothstep(0.0, 0.11, phase_t))
		Phase.ANTICIPATE:
			var k: float = clampf(_rt_held_t / maxf(data.power_hold_time, 0.05), 0.0, 1.0)
			var cock: Transform3D
			if is_axe:
				cock = _pose(Vector3(0.24, -0.12, -0.38), Vector3(-0.24, 0.26, -0.93), Vector3(-0.16, 0.92, 0.36))
			else:
				cock = _pose(Vector3(0.30, -0.20, -0.36), Vector3(-0.70, 0.06, -0.71), Vector3(-0.30, 0.90, 0.30))
			goal = _lerp_pose(_phase_pose, cock, smoothstep(0.0, 1.0, k))
		Phase.POWER_CHARGE:
			var e: float = smoothstep(0.0, 1.0, power_charge)
			var tremble: Vector3 = Vector3(sin(phase_t * 48.0), cos(phase_t * 53.0), 0.0) * (0.0045 * power_charge)
			if is_axe:
				# High overhead two-beat hoist: crimson head poised high above the right brow!
				var high_hoist: Transform3D = _pose(Vector3(0.18, 0.08, -0.34) + tremble, Vector3(-0.12, 0.42, -0.90), Vector3(-0.10, 0.84, 0.53))
				var low_cock: Transform3D = _pose(Vector3(0.24, -0.12, -0.38), Vector3(-0.24, 0.26, -0.93), Vector3(-0.16, 0.92, 0.36))
				goal = _lerp_pose(low_cock, high_hoist, e)
			else:
				# Deep coiled side-horizontal butcher's draw back!
				var side_coil: Transform3D = _pose(Vector3(0.38, -0.16, -0.30) + tremble, Vector3(-0.88, 0.02, -0.47), Vector3(-0.18, 0.56, 0.81))
				var low_cock: Transform3D = _pose(Vector3(0.30, -0.20, -0.36), Vector3(-0.70, 0.06, -0.71), Vector3(-0.30, 0.90, 0.30))
				goal = _lerp_pose(low_cock, side_coil, e)
		Phase.LIGHT_SWING:
			var dur: float = data.light_swing_time / melee_spd
			var k: float = clampf(phase_t / maxf(dur, 0.02), 0.0, 1.0)
			var step_prev: int = posmod(combo_step - 1, maxi(data.combo_steps, 1))
			if step_prev == 0:
				# Right-to-left diagonal chop/slash across center
				var a: Transform3D = _pose(Vector3(0.30, -0.06, -0.38), Vector3(-0.56, 0.18, -0.81), Vector3(-0.22, 0.94, 0.26))
				var b: Transform3D = _pose(Vector3(-0.20, -0.24, -0.52), Vector3(-0.74, -0.44, -0.51), Vector3(-0.36, 0.68, -0.64))
				goal = _stroke(a, b, k, Vector3(0.0, 0.035, -0.060))
			elif step_prev == 1:
				# Left-to-right cross backhand hack
				var a: Transform3D = _pose(Vector3(-0.22, -0.18, -0.42), Vector3(0.68, 0.10, -0.73), Vector3(0.22, 0.94, 0.24))
				var b: Transform3D = _pose(Vector3(0.30, -0.22, -0.50), Vector3(0.62, -0.36, -0.70), Vector3(0.28, 0.68, -0.68))
				goal = _stroke(a, b, k, Vector3(0.0, -0.025, -0.065))
			else:
				# Downward cleaver butcher chop
				var a: Transform3D = _pose(Vector3(0.16, 0.08, -0.36), Vector3(-0.16, 0.38, -0.91), Vector3(-0.12, 0.86, 0.49))
				var b: Transform3D = _pose(Vector3(0.04, -0.28, -0.54), Vector3(-0.10, -0.82, -0.56), Vector3(-0.08, 0.56, -0.82))
				goal = _stroke(a, b, k, Vector3(-0.015, 0.0, -0.085))
		Phase.POWER_SWING:
			var dur: float = data.power_swing_time / melee_spd
			var k: float = clampf(phase_t / maxf(dur, 0.02), 0.0, 1.0)
			if is_axe:
				# Crushing vertical overhead slam straight into shoulder blade!
				var a: Transform3D = _pose(Vector3(0.18, 0.08, -0.34), Vector3(-0.12, 0.42, -0.90), Vector3(-0.10, 0.84, 0.53))
				var b: Transform3D = _pose(Vector3(0.16, -0.26, -0.46), Vector3(-0.26, -0.22, -0.94), Vector3(-0.30, 0.72, -0.62))
				goal = _stroke(a, b, k, Vector3(-0.025, 0.0, -0.085))
			else:
				# Massive sweeping horizontal executioner's cleave!
				var a: Transform3D = _pose(Vector3(0.38, -0.16, -0.30), Vector3(-0.88, 0.02, -0.47), Vector3(-0.18, 0.56, 0.81))
				var b: Transform3D = _pose(Vector3(-0.30, -0.22, -0.54), Vector3(-0.84, -0.18, -0.51), Vector3(-0.42, 0.35, -0.84))
				goal = _stroke(a, b, k, Vector3(0.0, 0.024, -0.076))
		Phase.EMBEDDED:
			# Hand gripping the embedded haft/handle from lower-right as the bit stays buried in his shoulder/ribs!
			var tug: Vector3 = Vector3(sin(embedded_t * 21.0) * 0.008, cos(embedded_t * 17.0) * 0.009, sin(embedded_t * 13.0) * 0.005)
			if is_axe:
				goal = _pose(Vector3(0.16, -0.26, -0.46) + tug, Vector3(-0.26, -0.22, -0.94), Vector3(-0.30, 0.72, -0.62))
			else:
				goal = _pose(Vector3(0.16, -0.24, -0.46) + tug, Vector3(-0.76, -0.14, -0.63), Vector3(-0.34, 0.64, -0.69))
			goal = _lerp_pose(_phase_pose, goal, smoothstep(0.0, 0.052, phase_t))
		Phase.WRENCHING:
			var k: float = clampf(phase_t / maxf(data.wrench_time, 0.05), 0.0, 1.0)
			if k < data.wrench_release_at:
				# Straining against bone before it rips free!
				var s: float = k / maxf(data.wrench_release_at, 0.05)
				var vib: Vector3 = Vector3(sin(phase_t * 72.0), cos(phase_t * 68.0), 0.0) * (0.007 * s)
				if is_axe:
					var stuck_x: Transform3D = _pose(Vector3(0.16, -0.26, -0.46), Vector3(-0.26, -0.22, -0.94), Vector3(-0.30, 0.72, -0.62))
					var strain_x: Transform3D = _pose(Vector3(0.22, -0.18, -0.38) + vib, Vector3(-0.28, -0.06, -0.96), Vector3(-0.24, 0.84, -0.48))
					goal = _lerp_pose(stuck_x, strain_x, s)
				else:
					var stuck_x: Transform3D = _pose(Vector3(0.16, -0.24, -0.46), Vector3(-0.76, -0.14, -0.63), Vector3(-0.34, 0.64, -0.69))
					var strain_x: Transform3D = _pose(Vector3(0.24, -0.18, -0.40) + vib, Vector3(-0.82, -0.08, -0.56), Vector3(-0.24, 0.78, -0.58))
					goal = _lerp_pose(stuck_x, strain_x, s)
			else:
				# Violent free-rip snap back!
				var u: float = (k - data.wrench_release_at) / maxf(1.0 - data.wrench_release_at, 0.05)
				var e: float = 1.0 - pow(1.0 - minf(u / 0.55, 1.0), 3.0)
				if is_axe:
					var strain_x: Transform3D = _pose(Vector3(0.22, -0.18, -0.38), Vector3(-0.28, -0.06, -0.96), Vector3(-0.24, 0.84, -0.48))
					var free_x: Transform3D = _pose(Vector3(0.30, 0.02, -0.36), Vector3(-0.34, 0.26, -0.90), Vector3(-0.18, 0.90, 0.40))
					goal = _lerp_pose(strain_x, free_x, e) if u < 0.55 else _lerp_pose(free_x, ready_x, smoothstep(0.55, 1.0, u))
				else:
					var strain_x: Transform3D = _pose(Vector3(0.24, -0.18, -0.40), Vector3(-0.82, -0.08, -0.56), Vector3(-0.24, 0.78, -0.58))
					var free_x: Transform3D = _pose(Vector3(0.36, -0.12, -0.34), Vector3(-0.82, 0.14, -0.55), Vector3(-0.20, 0.90, 0.38))
					goal = _lerp_pose(strain_x, free_x, e) if u < 0.55 else _lerp_pose(free_x, ready_x, smoothstep(0.55, 1.0, u))
		Phase.RECOVER:
			var rec_base: float = data.power_recovery if _last_swing_was_power else data.light_recovery
			var k: float = clampf(phase_t / maxf(rec_base / melee_spd, 0.05), 0.0, 1.0)
			goal = _lerp_pose(_phase_pose, ready_x, smoothstep(0.03, 1.0, k))
			# Drop the wrist under the blade before rolling back to guard.
			goal.origin.y -= sin(k * PI) * (0.045 if is_axe else 0.028)
		Phase.THROW_COCK:
			# Arm cocked upright & back beside the right brow, full blade & edge aimed forward at the crosshair!
			var e: float = smoothstep(0.0, 1.0, throw_cock)
			var cock_x: Transform3D = _pose(Vector3(0.29, -0.11, -0.44), Vector3(-0.28, 0.20, -0.94), Vector3(-0.18, 0.93, 0.32))
			goal = _lerp_pose(_phase_pose, cock_x, e)
		Phase.THROWING:
			var k: float = clampf(phase_t / 0.16, 0.0, 1.0)
			var e: float = 1.0 - pow(1.0 - k, 2.5)
			var follow_x: Transform3D = _pose(Vector3(0.08, -0.22, -0.56), Vector3(-0.12, -0.78, -0.61), Vector3(-0.10, 0.60, -0.79))
			goal = _lerp_pose(_phase_pose, follow_x, e)
			if _throw_done:
				_rig.visible = false

	_cur_pose = goal
	# Add subtle gait stride bob & look sway when not rigidly embedded.
	var gait_off: Vector3 = Vector3.ZERO
	var stride := 1.0 if phase == Phase.READY else 0.0
	if phase in [Phase.ANTICIPATE, Phase.THROW_COCK, Phase.POWER_CHARGE]:
		stride = 0.35
	_stride_blend = move_toward(_stride_blend, stride, dt * 9.0)
	if player.gait and _stride_blend > 0.0:
		var scale_g := smoothstep(0.0, 1.0, _stride_blend)
		gait_off = player.gait.gun_offset(data.weight_kg * 0.85) * scale_g
		var p: float = player.gait.phase - 0.08
		gait_off.x += -sin(PI * p) * 0.011 * player.gait.bob_amount() * scale_g
		gait_off.y += (0.5 - 0.5 * cos(TAU * p) - 0.5) * 0.009 * player.gait.bob_amount() * scale_g
	var extra_rot: Basis = Basis.from_euler(_sway.value + _kick_rot.value)
	var final_x: Transform3D = Transform3D(extra_rot * goal.basis, goal.origin + gait_off + _kick_pos.value)
	_rig.transform = final_x
	# The blade can turn farther than the elbow, especially on a cross-body
	# cut. Pivot the separate sleeve at the wrist towards the right shoulder.
	if _forearm:
		var wrist := final_x * _wrist_rest
		var line := (Vector3(0.44, -0.43, -0.03) - wrist.origin).normalized()
		var bend := Quaternion(Vector3.LEFT, wrist.basis.transposed() * line)
		var weight := minf(0.86, 1.1 / maxf(bend.get_angle(), 0.01))
		_forearm.basis = Basis(Quaternion.IDENTITY.slerp(bend, weight))


func _update_body_motion() -> void:
	# Don't fight Clinch's body motion if Clinch is somehow active.
	if player.clinch and (player.clinch.is_holding() or player.clinch.heave_amount() > 0.01):
		return
	var rot_deg: Vector3 = Vector3.ZERO
	var pos: Vector3 = Vector3.ZERO
	var is_axe: bool = data.power_style == &"overhead_axe"
	match phase:
		Phase.POWER_CHARGE:
			if is_axe:
				rot_deg = Vector3(4.5, -2.5, -3.0) * power_charge
				pos = Vector3(0.01, 0.025, 0.03) * power_charge
			else:
				rot_deg = Vector3(1.5, -6.5, -4.5) * power_charge
				pos = Vector3(0.03, -0.01, 0.03) * power_charge
		Phase.THROW_COCK:
			rot_deg = Vector3(2.8, -5.0, -3.5) * throw_cock
			pos = Vector3(0.02, 0.01, 0.03) * throw_cock
		Phase.EMBEDDED:
			rot_deg = Vector3(-3.5, 0.0, sin(embedded_t * 16.0) * 1.4)
			pos = Vector3(0.0, -0.025, -0.04)
		Phase.WRENCHING:
			var k: float = clampf(phase_t / maxf(data.wrench_time, 0.05), 0.0, 1.0)
			var pull: float = sin(k * PI)
			if is_axe:
				rot_deg = Vector3(7.5, -3.0, -5.5) * pull
				pos = Vector3(0.02, 0.03, 0.08) * pull
			else:
				rot_deg = Vector3(2.5, -9.0, -7.0) * pull
				pos = Vector3(0.06, 0.01, 0.06) * pull
	player.body_motion_rot = rot_deg * (PI / 180.0)
	player.body_motion_pos = pos


func _clear_trail() -> void:
	_sampling = false
	_im.clear_surfaces()
	_trail_base.clear()
	_trail_tip.clear()
	_trail_age.clear()


func _update_trail(dt: float) -> void:
	var active_swing: bool = phase == Phase.LIGHT_SWING or phase == Phase.POWER_SWING or (phase == Phase.WRENCHING and _wrench_done)
	if not active_swing and _trail_age.is_empty():
		return
	_im.clear_surfaces()
	for i: int in _trail_age.size():
		_trail_age[i] += dt
	if active_swing and _rig and _rig.visible:
		# Interpolate the wrist in large frame steps, preserving the radius
		# of the cutting edge. In slow motion replace redundant tip samples.
		var steps := clampi(roundi(dt * 120.0), 1, 8) if _sampling else 1
		if _sampling and _trail_age.size() >= 2 and _trail_age[-2] < TRAIL_LIFE / (TRAIL_SAMPLES - 1):
			_trail_base.remove_at(_trail_base.size() - 1)
			_trail_tip.remove_at(_trail_tip.size() - 1)
			_trail_age.remove_at(_trail_age.size() - 1)
		for i: int in range(1, steps + 1):
			var t := float(i) / steps
			var pose := _last_trail_pose.interpolate_with(_rig.transform, t) if i < steps else _rig.transform
			_trail_base.append(pose * _base_local)
			_trail_tip.append(pose * _tip_local)
			_trail_age.append(dt * (1.0 - t))
		_last_trail_pose = _rig.transform
		_sampling = true
	else:
		_sampling = false
	while not _trail_age.is_empty() and (_trail_age[0] >= TRAIL_LIFE or _trail_age.size() > TRAIL_SAMPLES):
		_trail_base.remove_at(0)
		_trail_tip.remove_at(0)
		_trail_age.remove_at(0)
	var n: int = _trail_age.size()
	if n < 2:
		return
	var col: Color = data.trail_color.lerp(data.trail_power_color, _trail_power).lerp(data.trail_blood_color, _trail_blood)
	_im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i: int in n:
		var a: float = clampf(1.0 - _trail_age[i] / TRAIL_LIFE, 0.0, 1.0)
		a = a * a * col.a
		var c: Color = Color(col.r, col.g, col.b, a)
		var u: float = float(i) / maxf(float(n - 1), 1.0)
		_im.surface_set_color(c)
		_im.surface_set_uv(Vector2(u, 0.0))
		_im.surface_add_vertex(_trail_base[i])
		_im.surface_set_color(c)
		_im.surface_set_uv(Vector2(u, 1.0))
		_im.surface_add_vertex(_trail_tip[i])
	_im.surface_end()


# ------------------------------------------------------------------ helpers

func _flat_forward() -> Vector3:
	var f: Vector3 = -player.global_basis.z
	f.y = 0.0
	return f.normalized() if f.length_squared() > 0.0001 else Vector3.FORWARD


func _embed_world_spot() -> Vector3:
	return _embed_world_spot_for(embedded_victim)


func _embed_world_spot_for(v: Enemy) -> Vector3:
	if v and is_instance_valid(v) and v.body:
		if data and data.power_style == &"overhead_axe" and v.body.skeleton and v.body.skeleton.find_bone(&"clavicle.R") >= 0:
			return v.body.bone_position(&"clavicle.R")
		return v.body.chest_position()
	return embedded_point


func _play_prefixed(suffix: StringName, vol_db: float = 0.0, pitch_rand: float = 0.08) -> void:
	var bank: StringName = StringName(data.sound_prefix + String(suffix))
	if not Sfx.bank(bank).is_empty():
		Sfx.play_ui(bank, vol_db, pitch_rand)
	else:
		Sfx.play_ui(&"mw7_swish", vol_db, pitch_rand)


func _play_hit_sound(heavy: bool) -> void:
	if data.power_style == &"overhead_axe":
		Sfx.play_ui(&"axe_hit", 2.0 if heavy else 0.0, 0.08)
	else:
		Sfx.play_ui(&"cleaver_chop", 2.0 if heavy else 0.0, 0.08)


func _play_sound(bank: StringName, vol_db: float = 0.0, pitch_rand: float = 0.08) -> void:
	Sfx.play_ui(bank, vol_db, pitch_rand)


func _cam_kick(deg: Vector3) -> void:
	player.kick_view(deg)


func _rumble(r: Vector3) -> void:
	Rumble.pulse(r, Rumble.Rank.HIT)
