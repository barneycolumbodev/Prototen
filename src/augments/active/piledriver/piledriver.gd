class_name Piledriver
extends ActivePart
## The hydraulic accumulator stays charged when the gun comes back up.
## A blow transfers pressure only on contact. The release spends the bank
## on impact, so missing the floor or interrupting a dive wastes no stacks.

const MAX_PRESSURE: int = 3
var cfg: PiledriverData
var rig: ArmRig
var pressure: int = 0
var _glow: StandardMaterial3D
var _striker: Node3D
var _locked: Vector3
var _swing: float = 0.0
var _swing_hit: bool = false
var _slam: float = 0.0
var _descending: bool = false
var _lock_sound: bool = false


func hand() -> StringName:
	return &"right"


func _ready() -> void:
	super._ready()
	cfg = data as PiledriverData
	rig = ArmRig.make(player, cfg.scene, cfg.viewmodel, "PiledriverRig")
	_glow = rig.drive("signal")
	_striker = rig.part("striker")
	state_changed.connect(_on_state)
	EventBus.dropkick_impact.connect(_on_kick)
	EventBus.clinch_kill.connect(_on_clinch)


func _exit_tree() -> void:
	EventBus.dropkick_impact.disconnect(_on_kick)
	EventBus.clinch_kill.disconnect(_on_clinch)
	if is_instance_valid(rig):
		rig.queue_free()
	super._exit_tree()


func hud_name() -> String:
	var move: String = "LT  SLAM" if pressure else "RT  PUNCH"
	if _descending:
		move = "DIVING"
	return "%s   %d/%d   %s" % [data.short_name, pressure, MAX_PRESSURE, move if is_running() else "PRESSURE"]


func _on_kick(_enemy: Node, _push: float) -> void:
	_bank(2)


func _on_clinch(_enemy: Node, _move: StringName) -> void:
	_bank(MAX_PRESSURE)


func _bank(amount: int) -> void:
	if player.dead or is_offline() or pressure >= MAX_PRESSURE:
		return
	pressure = mini(pressure + amount, MAX_PRESSURE)
	Sfx.play_ui(&"clinch_overcharge" if pressure == MAX_PRESSURE else &"clinch_beep", -5.0, 0.03)
	rumble(0.22, 0.15, 0.08)


func _on_state(next: State) -> void:
	if next == State.ACTIVE:
		_locked = _striker.position
	elif next == State.COOLDOWN:
		rig.hide()


func _on_start() -> void:
	rig.show()
	_lock_sound = false
	Sfx.play_ui(&"gx4_deploy", -4.0, 0.05)


func _on_blend(amount: float) -> void:
	rig.seek(arm_blend(amount))
	if amount > 0.74 and state == State.DEPLOYING and not _lock_sound:
		_lock_sound = true
		Sfx.play_ui(&"ba2_clamp", -1.0, 0.02)
		rig.kick_pos.kick(Vector3(0, -0.013, 0.024))
		rumble(0.32, 0.45, 0.09)


func _on_stop() -> void:
	_swing = 0.0
	_slam = 0.0
	_descending = false
	Sfx.play_ui(&"gx4_stow", -5.0)


func _on_active(real: float) -> void:
	var dt: float = real * TimeControl.player_scale_now()
	# Spend the pressure from a kick immediately on its airborne rebound.
	var rebound: bool = player.dropkick_phase_now() == Player.DropkickPhase.REBOUND
	var blocked: bool = player.is_mantling() or player.is_dashing() or player.clinch.blocks_moves()
	if _descending:
		if player.is_on_floor():
			_release()
		elif blocked or (player.is_dropkicking() and not rebound):
			_descending = false
		else:
			player.velocity.y = minf(player.velocity.y, -cfg.dive_speed)
		return
	if _slam > 0.0:
		_slam = maxf(0.0, _slam - dt)
		return
	if _swing > 0.0:
		_swing = maxf(0.0, _swing - dt * body.stat(&"melee_speed") / cfg.punch_cycle)
		if _swing <= 0.68 and not _swing_hit:
			_swing_hit = true
			_punch()
		return
	if not can_input() or blocked or (player.is_dropkicking() and not rebound):
		return
	if Input.is_action_just_pressed(&"aim"):
		if pressure == 0 or charge < cfg.slam_cost:
			Sfx.play_ui(&"gx4_dry", -6.0)
		elif player.is_on_floor():
			_release()
		else:
			_descending = true
			player.velocity.y = -cfg.dive_speed
			Sfx.play_ui(&"vj4_burn", -2.0)
	elif Input.is_action_pressed(&"fire"):
		_swing = 1.0
		_swing_hit = false
		Sfx.play_ui(&"clinch_spring", -4.0, 0.08)


func _punch() -> void:
	var cam: Camera3D = player.camera()
	var eye: Vector3 = cam.global_position
	var aim: Vector3 = -cam.global_basis.z
	var best: Node
	var score: float = INF
	for n: Node in get_tree().get_nodes_in_group(&"enemies"):
		var at: Vector3 = FieldImpact.center(n)
		if not at.is_finite():
			continue
		var to: Vector3 = at - eye
		var align: float = aim.dot(to.normalized())
		if to.length() > cfg.punch_reach or align < (0.42 if to.length() < 1.6 else 0.83):
			continue
		var rank: float = to.length() + (1.0 - align) * 4.0
		if rank < score and FieldImpact.clear_path(player, eye, at):
			best = n
			score = rank
	if not best:
		return
	var contact: Vector3 = FieldImpact.center(best)
	var damage: float = cfg.punch_damage * body.stat(&"melee_power") * body.usable_strength()
	FieldImpact.hit(best, player, damage, aim * 6.0 + Vector3.UP * 2.0, 0.55)
	_bank(1)
	Fx._emit(&"sparks", contact, -aim, Color(1.0, 0.52, 0.11), 9, 2.0)
	Sfx.play_at(&"exec_punch", contact, 2.0, 0.06)
	player.add_shake(0.36)
	TimeControl.hitstop(0.048, 0.16)


func _release() -> void:
	var fraction: float = float(pressure) / MAX_PRESSURE
	var radius: float = cfg.slam_radius * lerpf(0.42, 1.0, fraction)
	var damage: float = cfg.slam_damage * fraction * body.usable_strength()
	var at: Vector3 = player.global_position + Vector3.UP * 0.08
	if _descending:
		damage *= 1.25
	pressure = 0
	_descending = false
	_slam = 0.48
	charge = maxf(charge - cfg.slam_cost, 0.0)
	Fx.explosion_fx().shockwave(at, Vector3.UP, radius)
	_pressure_wave(at, radius)
	Fx.debris(at, Vector3.UP * 4.5, Color(0.39, 0.34, 0.3), 0.045, 14, 2.0)
	Sfx.play_at(&"clinch_spike", at, 2.0, 0.02)
	Sfx.play_ui(&"kr5_hit", -1.0)
	EventBus.blast_heard.emit(player, at, 1.0)
	rumble(0.85, 0.95, 0.24)
	player.add_shake(0.65 + fraction * 0.45)
	for n: Node in get_tree().get_nodes_in_group(&"enemies"):
		var point: Vector3 = FieldImpact.center(n)
		if not point.is_finite():
			continue
		var to: Vector3 = point - at
		var flat: Vector3 = Vector3(to.x, 0.0, to.z)
		if absf(to.y) > 2.8 or flat.length() > radius or not FieldImpact.clear_path(player, at + Vector3.UP * 0.35, point):
			continue
		var push: Vector3 = (flat.normalized() * 13.0 + Vector3.UP * 6.0) * (0.55 + fraction * 0.45)
		FieldImpact.hit(n, player, damage * (1.0 - 0.32 * flat.length() / radius), push, 1.15)
		Fx._emit(&"sparks", point, Vector3.UP, Color(1.0, 0.44, 0.14), 10, 3.5)


## Draw the reach of this slam through the dust. Remains at the impact
## point if the player immediately moves on or stows the fist.
func _pressure_wave(at: Vector3, radius: float) -> void:
	var ring: MeshInstance3D = MeshInstance3D.new()
	var mesh: TorusMesh = TorusMesh.new()
	mesh.rings = 48
	mesh.ring_segments = 6
	mesh.inner_radius = 0.96
	mesh.outer_radius = 1.0
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = Color(1.0, 0.47, 0.09)
	ring.mesh = mesh
	ring.material_override = mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.top_level = true
	add_child(ring)
	ring.global_position = at
	ring.scale = Vector3(0.4, 3.0, 0.4)
	var tw: Tween = ring.create_tween()
	tw.tween_property(ring, "scale", Vector3(radius, 0.6, radius), 0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(mat, "albedo_color:a", 0.0, 0.19).set_delay(0.15)
	tw.tween_callback(ring.queue_free)


func _process(delta: float) -> void:
	super._process(delta)
	if not rig.visible:
		return
	var jab: float = smoothstep(1.0, 0.68, _swing) * smoothstep(0.05, 0.66, _swing)
	var slam: float = smoothstep(0.0, 0.34, _slam)
	if state == State.ACTIVE:
		_striker.position = _locked + Vector3.RIGHT * (0.062 * jab + 0.048 * slam)
	var lift: float = 1.0 if _descending else 0.0
	var roll: float = (1.0 - arm_blend(blend)) * -1.1 + 0.38 * jab + 0.65 * lift
	var swing: Basis = Basis.from_euler(Vector3(0.16 * jab - 0.58 * slam, -0.1 * jab, roll))
	rig.extra = Transform3D(swing, Vector3(-0.155 * jab - 0.13 * slam, -0.025 * jab + 0.085 * slam, -0.24 * jab - 0.12 * slam))
	rig.tick(TimeControl.real_delta(delta), arm_blend(blend), player)
	if _glow:
		_glow.emission = Color(1, 0.2, 0.02) if pressure >= MAX_PRESSURE else Color(1, 0.65, 0.16)
		_glow.emission_energy_multiplier = arm_blend(blend) * (0.4 + pressure * 1.5 + 5.0 * slam)
