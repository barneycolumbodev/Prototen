class_name FanShield
extends ActivePart
## BW-6 Bulwark Fan Shield. The left forearm's leaves fan
## out (the deploy clip, scrubbed from the blend). While it's up, hits from
## the front go to Player.hit_interceptors -> _intercept(): the round is
## stopped, sparks fly, the arm jolts, and the shield's integrity (the
## charge) pays for it. Integrity scales with the skeleton (structure).

enum Mode { GUARD, BASH, WINDUP, OUTBOUND, RETURN }

var mode: Mode = Mode.GUARD
var wind: float = 0.0
var banks: int = 0
var path: ShieldPath
var view: ShieldView
var _impact := AugHit.weapon_named("BW-6 Bulwark")
var _bash_cd: float = 0.0
var _dir: Vector3
var _at: Vector3
var _range_left: float
var _bounces: int
var _corners: Array[Vector3] = []
var _swing: float = 0.0

var cfg: FanShieldData
var rig: ArmRig
## Rounds stopped since it came up (tests, HUD).
var stopped: int = 0
var broken: bool = false

var _glow: StandardMaterial3D
var _flash: float = 0.0
var _break_left: float = 0.0


func _ready() -> void:
	super._ready()
	cfg = data as FanShieldData
	rig = ArmRig.make(player, cfg.scene, cfg.viewmodel, "FanShieldRig")
	rig.physical_socket = true
	if player == null:
		add_child(rig)
	rig.raise_drop = 0.4
	_glow = rig.drive("glow")
	if _glow:
		_glow.emission = cfg.glow_color
		_glow.emission_energy_multiplier = cfg.glow_idle
	path = ShieldPath.new(player, cfg)
	view = ShieldView.new()
	add_child(view)
	view.setup(rig, cfg, _glow, player.colors if player else null)
	state_changed.connect(_on_state_changed)


func _exit_tree() -> void:
	super._exit_tree()
	_release()
	if is_instance_valid(rig) and rig.get_parent() != self:
		rig.queue_free()


func hand() -> StringName:
	return &"left"


func claims_triggers() -> bool:
	return is_running() and player.augments.selected_part() == self


func can_input() -> bool:
	return super.can_input() and (not player.hands.has(&"right") or claims_triggers())


func charge_capacity() -> float:
	if body == null:
		return data.charge_max
	var c: FanShieldData = data as FanShieldData
	return data.charge_max * clampf(body.stat(&"structure") / maxf(c.structure_ref, 0.1), 0.5, 2.0)


## Integrity isn't spent over time, only by what it stops.
func _drain(_real: float) -> void:
	pass


func offline_reason() -> String:
	var why: String = super.offline_reason()
	if why == "" and _break_left > 0.0:
		return "broken: %.0f s" % ceilf(_break_left)
	return why


func _on_start() -> void:
	stopped = 0
	broken = false
	rig.visible = true
	if player:
		if not player.hit_interceptors.has(_intercept):
			player.hit_interceptors.append(_intercept)
		if not player.melee_interceptors.has(_intercept_melee):
			player.melee_interceptors.append(_intercept_melee)
		player.aug_move_scale = cfg.move_scale
		if player.melee:
			player.melee.push_bonus = cfg.bash_bonus
	Sfx.play_ui(&"bw6_deploy", -2.0, 0.0)
	rumble(0.2, 0.4, 0.25)


func _on_stop() -> void:
	_release()
	Sfx.play_ui(&"bw6_stow", -4.0, 0.0)


func _release() -> void:
	mode = Mode.GUARD
	wind = 0.0
	_swing = 0.0
	if is_instance_valid(view):
		view.dock()
	if is_instance_valid(rig):
		rig.extra = Transform3D.IDENTITY
	if player and is_instance_valid(player):
		player.cancel_dash(_bash_hit)
		player.hit_interceptors.erase(_intercept)
		player.melee_interceptors.erase(_intercept_melee)
		player.aug_move_scale = 1.0
		if player.melee:
			player.melee.push_bonus = 1.0


func _on_denied() -> void:
	Sfx.play_ui(&"gx4_dry", -8.0, 0.0)


func _on_state_changed(s: State) -> void:
	if s == State.COOLDOWN:
		rig.visible = false


func _on_blend(a: float) -> void:
	rig.seek(arm_blend(a))


## Whether a round travelling along `direction` would meet the shield.
func covers(direction: Vector3) -> bool:
	if mode != Mode.GUARD and mode != Mode.BASH:
		return false
	if state != State.ACTIVE and not (state == State.DEPLOYING and blend > 0.6):
		return false
	var fwd: Vector3 = -player.camera().global_basis.z
	return rad_to_deg(fwd.angle_to(-direction)) <= cfg.arc_deg


func _intercept(hit: BallisticHit, amount: float) -> float:
	if not covers(hit.direction):
		return amount
	stopped += 1
	charge -= hit.energy_in * 0.001 * cfg.loss_per_kj
	_flash = 1.0
	var cam: Camera3D = player.camera()
	var at: Vector3 = cam.global_position - hit.direction * 0.55 - cam.global_basis.x * 0.12
	Fx._emit(&"sparks", at, -hit.direction, Color(1.0, 0.8, 0.5, 1.0), 4, 1.0)
	Sfx.play_ui(&"bw6_hit", -2.0, 0.08)
	rig.kick_pos.kick(Vector3(0.0, 0.0, 0.035))
	rig.kick_rot.kick(Vector3(deg_to_rad(3.0), 0.0, deg_to_rad(randf_range(-2.0, 2.0))))
	rumble(0.5, 0.7, 0.1)
	if charge <= 0.0:
		charge = 0.0
		broken = true
		_break_left = cfg.break_cooldown
		Sfx.play_ui(&"bw6_break", 0.0, 0.0)
		rumble(1.0, 1.0, 0.35)
		stop()
	return amount * cfg.leak


## A blade from the front (the Hatchet Man's chop) rings off the fan: it
## costs `melee_loss` of integrity, and only `leak` of it gets through.
func _intercept_melee(_attacker: Node, amount: float, direction: Vector3) -> float:
	if not covers(direction):
		return amount
	stopped += 1
	charge -= cfg.melee_loss
	_flash = 1.0
	var cam: Camera3D = player.camera()
	Fx._emit(&"sparks", cam.global_position - direction * 0.5, -direction, Color(1.0, 0.8, 0.5, 1.0), 6, 1.0)
	Sfx.play_ui(&"bw6_hit", 0.0, 0.08)
	rig.kick_pos.kick(Vector3(0.0, -0.02, 0.06))
	rig.kick_rot.kick(Vector3(deg_to_rad(6.0), 0.0, deg_to_rad(randf_range(-4.0, 4.0))))
	rumble(0.7, 0.9, 0.15)
	if charge <= 0.0:
		charge = 0.0
		broken = true
		_break_left = cfg.break_cooldown
		Sfx.play_ui(&"bw6_break", 0.0, 0.0)
		rumble(1.0, 1.0, 0.35)
		stop()
	return amount * cfg.leak


func _process(delta: float) -> void:
	super._process(delta)
	var real: float = TimeControl.real_delta(delta)
	_break_left = maxf(0.0, _break_left - real)
	var dt: float = real * TimeControl.player_scale_now()
	_bash_cd = maxf(0.0, _bash_cd - dt)
	_swing = maxf(0.0, _swing - dt * 4.5)
	if rig.visible:
		_pose()
		rig.tick(real, arm_blend(blend), player)
		_flash = maxf(0.0, _flash - real * 5.0)
		if _glow:
			var k: float = clampf(charge_fraction(), 0.0, 1.0)
			_glow.emission_energy_multiplier = lerpf(0.3, cfg.glow_idle, k) * arm_blend(blend) + cfg.glow_hit * (_flash * _flash + wind * 0.55)
			_glow.emission = cfg.glow_color.lerp(Color(1.0, 0.2, 0.1), 1.0 - k)


func _on_active(real: float) -> void:
	if not player or mode == Mode.RETURN:
		return
	if mode == Mode.OUTBOUND:
		if can_input() and Input.is_action_just_pressed(&"fire"):
			mode = Mode.RETURN
		return
	if mode == Mode.BASH:
		if not player.is_dashing():
			_guard()
		return
	var blocked: bool = player.is_mantling() or player.is_dropkicking() or player.is_dashing()
	if not can_input() or blocked or (player.melee_weapon and player.melee_weapon.is_active()):
		if mode == Mode.WINDUP:
			_guard()
		return
	if mode == Mode.GUARD:
		if Input.is_action_just_pressed(&"aim") and _bash_cd <= 0.0:
			_bash()
			return
		if not Input.is_action_pressed(&"fire") and not Input.is_action_just_pressed(&"fire"):
			return
		mode = Mode.WINDUP
		path.struck.clear()
		player.stop_sprint()
		player.melee.push_bonus = 1.0
		Sfx.play_ui(&"clinch_spring", -5.0)
	if not Input.is_action_pressed(&"fire"):
		_throw()
		return
	if wind < 1.0:
		wind = minf(1.0, wind + real * TimeControl.player_scale_now() / cfg.windup_time)
		if wind >= 1.0:
			Sfx.play_ui(&"ba2_clamp", -5.0)
			rumble(0.3, 0.4, 0.08)


func _guard() -> void:
	mode = Mode.GUARD
	wind = 0.0
	view.dock()
	player.melee.push_bonus = cfg.bash_bonus
	player.aug_move_scale = cfg.move_scale


func _bash() -> void:
	mode = Mode.BASH
	_dir = -player.global_basis.z
	_dir.y = 0.0
	_dir = _dir.normalized()
	_bash_cd = cfg.bash_time + cfg.bash_recovery / maxf(body.stat(&"melee_speed"), 0.1)
	player.start_dash(_dir * cfg.bash_speed, cfg.bash_time, _bash_hit)
	_swing = 1.0
	Sfx.play_ui(&"mw7_swish", -1.0)
	rumble(0.3, 0.55, cfg.bash_time)


func _bash_hit(target: Node) -> void:
	var at: Vector3 = ShieldPath.contact_center(target)
	if mode != Mode.BASH or not FieldImpact.clear_path(player, player.camera().global_position, at):
		return
	var damage: float = cfg.bash_damage * body.stat(&"melee_power") * body.usable_strength()
	var push: float = cfg.bash_push * (body.mass_kg / 100.0) * body.usable_strength() * body.stat(&"impact")
	_slam(target, damage, push)
	player.add_shake(0.35)
	rig.kick_pos.kick(Vector3(0.0, 0.0, 0.08))
	TimeControl.hitstop(0.055, 0.15)
	EventBus.slide_impact.emit(target, push)


func _slam(target: Node, damage: float, push: float, full_throw: bool = false) -> void:
	var at: Vector3 = ShieldPath.contact_center(target)
	var enemy: Enemy = target as Enemy
	# Pop before damage so a lethal bank still leaves a catchable weapon.
	if enemy and (mode == Mode.BASH or full_throw or banks > 0):
		enemy.try_pop_weapon(player, 1.0)
	var stun: float = cfg.full_throw_stun if full_throw else 0.55
	if target is HunterKiller:
		var robot := target as HunterKiller
		AugHit.strike(robot.chest, _impact, player, at, _dir, damage, push, damage, DamageInfo.Type.BLUNT, false)
		robot.shield_impact(_dir, push)
	else:
		FieldImpact.hit(target, player, damage, (_dir + Vector3.UP * 0.32) * push, stun)
	Fx._emit(&"sparks", at, -_dir, cfg.glow_color, 8, 1.5)
	Sfx.play_at(&"impact_metal" if target is HunterKiller else &"impact_flesh", at, 2.0)
	Sfx.play_at(&"bw6_hit", at, 1.0, 0.12)
	_flash = 1.0
	if full_throw:
		# The normal shove already caps torso flinch. Snap the head back as well.
		if enemy and enemy.alive and not enemy.boss:
			enemy.body.flinch(_dir, cfg.full_throw_flinch, true)
		# Let the rest of a chain play out at speed.
		if path.struck.size() == 1:
			TimeControl.hitstop(cfg.full_throw_hitstop, 0.2)
			player.add_shake(cfg.full_throw_shake)
		rumble(0.7, 1.0, 0.16)
	else:
		rumble(0.55, 0.8, 0.12)


func _throw() -> void:
	mode = Mode.OUTBOUND
	var cam: Camera3D = player.camera()
	_at = cam.global_position
	_dir = -cam.global_basis.z
	_range_left = lerpf(cfg.throw_range.x, cfg.throw_range.y, wind)
	_bounces = roundi(lerpf(cfg.throw_bounces.x, cfg.throw_bounces.y, wind))
	_corners = [_at]
	banks = 0
	view.launch(_dir)
	view.fly(rig.part("hub").global_position, _dir, 0.0)
	player.aug_move_scale = 1.0
	_swing = 1.0
	Sfx.play_ui(&"snatch_toss", 0.0)
	rumble(0.35, 0.5, 0.12)


func _physics_process(delta: float) -> void:
	if state != State.ACTIVE:
		return
	var dt: float = delta * TimeControl.player_boost()
	match mode:
		Mode.WINDUP:
			var cam: Camera3D = player.camera()
			var reach: float = lerpf(cfg.throw_range.x, cfg.throw_range.y, wind)
			view.sight(cam, wind, path.trace(cam.global_position, -cam.global_basis.z, reach))
		Mode.OUTBOUND:
			_fly(dt)
		Mode.RETURN:
			_return_to_arm(dt)


func _fly(dt: float) -> void:
	var step: float = minf(lerpf(cfg.throw_speed.x, cfg.throw_speed.y, wind) * dt, _range_left)
	# Spend the remaining distance after a contact in this same tick.
	while step > 0.0001:
		var hit: ShieldPath.Contact = path.trace(_at, _dir, step)
		if not hit:
			_at += _dir * step
			_range_left -= step
			break
		_at = hit.point
		_range_left -= hit.distance
		step -= hit.distance
		if hit.target:
			path.struck.append(hit.target)
			var full: bool = wind >= 1.0
			var damage: float = cfg.full_throw_damage if full else lerpf(cfg.throw_damage.x, cfg.throw_damage.y, wind)
			var push: float = cfg.full_throw_push if full else lerpf(cfg.throw_push.x, cfg.throw_push.y, wind)
			if banks > 0:
				damage *= cfg.bank_bonus
			_slam(hit.target, damage, push, full)
		else:
			banks += 1
			Fx._emit(&"sparks", _at, hit.normal, cfg.glow_color, 10, 1.5)
			Sfx.play_at(&"ricochet", _at, -3.0, 0.1)
			Sfx.play_at(&"bw6_hit", _at, -2.0, 0.12)
			rumble(0.3, 0.2, 0.07)
		if _bounces <= 0 or hit.outgoing.is_zero_approx():
			mode = Mode.RETURN
			break
		_bounces -= 1
		_corners.append(_at)
		_dir = hit.outgoing
		view.fly(_at, _dir, 0.0)
	if _range_left <= 0.0001:
		mode = Mode.RETURN
	view.fly(_at, _dir, dt)


## Reel back harmlessly. Cut across open space, retrace bends around cover.
func _return_to_arm(dt: float) -> void:
	var home: Vector3 = rig.part("hub").global_position
	var goal: Vector3 = home
	if not _corners.is_empty() and not FieldImpact.clear_path(player, _at, home):
		goal = _corners.back()
	_dir = _at.direction_to(goal)
	_at = _at.move_toward(goal, cfg.return_speed * dt)
	if _at.is_equal_approx(home):
		_guard()
		_flash = 1.0
		rig.kick_pos.kick(Vector3(0.0, -0.025, 0.055))
		Sfx.play_ui(&"snatch_catch", -2.0)
		rumble(0.3, 0.55, 0.12)
	elif _at.is_equal_approx(goal):
		_corners.pop_back()
	else:
		view.fly(_at, _dir, dt)


func _pose() -> void:
	var draw: float = smoothstep(0.0, 0.85, wind)
	if view.visible:
		draw *= smoothstep(0.62, 1.0, _swing)
	var thrust: float = sin(_swing * PI)
	var away: float = 1.0 - _swing if view.visible else 0.0
	var shift: Vector3 = Vector3(-0.22, -0.04, 0.13) * draw + Vector3(0.12, 0.1, -0.23) * thrust
	shift += Vector3(-0.09, 0.07, 0.0) * away
	var turn: Vector3 = Vector3(-0.15, 0.26, 0.46) * draw + Vector3(0.1, -0.12, -0.25) * thrust
	# Rotate at the wrist, not around the eye.
	var pivot: Vector3 = cfg.viewmodel.weapon_transform() * rig.part("hub").position
	var basis: Basis = Basis.from_euler(turn)
	rig.extra = Transform3D(basis, pivot + shift - basis * pivot)
