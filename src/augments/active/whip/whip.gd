class_name Whip
extends ActivePart
## MW-7 coordinator. Shot axis and script inputs use screen coordinates.
## The simulation is authoritative for both damage and presentation.

signal lash_started(direction: Vector2, directional: bool)
signal contacted(target: Node, point: Vector3, manual: bool, precision: bool)
signal takeover
signal reversal

var cfg: WhipData
var rig: ArmRig
var weapon: WeaponData
var controller: WhipController
var sim: WhipSimulation
var _contact: WhipContact
var _feedback: WhipFeedback
var pts: PackedVector3Array:
	get:
		return sim.points if sim else PackedVector3Array()
var cuts: int
var peak_tip_speed: float
var attack_targets: Dictionary[int, bool] = {}
var _script_stick: Vector2 = Vector2.INF
var _mouse: Vector2
var _live: bool
var _accumulator: float
var _last_view: Transform3D
var _last_root: Vector3
var _suspended: bool
var _last_fire: bool
var _line: MeshInstance3D
var _im := ImmediateMesh.new()
var _bead: MeshInstance3D
var _emitter: Node3D
var _render := PackedVector3Array()
const HISTORY: int = 12
var _tips := PackedVector3Array()
var _mids := PackedVector3Array()
var _ages := PackedFloat32Array()
var _head: int
var _samples: int
var _debug: bool
var _profile: bool
var sim_us: int
var draw_us: int


func _ready() -> void:
	super._ready()
	cfg = data as WhipData
	weapon = AugHit.weapon_named("MW-7 Monofilament Whip")
	rig = ArmRig.make(player, cfg.scene, cfg.viewmodel, "WhipRig")
	rig.physical_socket = true
	if player == null:
		add_child(rig)
	_emitter = rig.part("emitter")
	_line = MeshInstance3D.new()
	_line.name = "Filament"
	_line.top_level = true
	_line.mesh = _im
	_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_line.material_override = m
	_line.visible = false
	add_child(_line)
	_bead = MeshInstance3D.new()
	_bead.top_level = true
	var sphere: SphereMesh = SphereMesh.new()
	sphere.radius = 0.014
	sphere.height = 0.036
	sphere.radial_segments = 10
	sphere.rings = 5
	_bead.mesh = sphere
	var bm: StandardMaterial3D = StandardMaterial3D.new()
	bm.albedo_color = Color(0.3, 0.32, 0.36)
	bm.metallic = 1.0
	bm.roughness = 0.25
	bm.emission_enabled = true
	bm.emission = cfg.filament_color
	bm.emission_energy_multiplier = 1.5
	_bead.material_override = bm
	_bead.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bead.visible = false
	add_child(_bead)
	_render.resize(cfg.segments + 1)
	_tips.resize(HISTORY)
	_mids.resize(HISTORY)
	_ages.resize(HISTORY)
	_debug = OS.is_debug_build() and "--whip-debug" in OS.get_cmdline_user_args()
	_profile = "--whip-bench" in OS.get_cmdline_user_args()
	state_changed.connect(_on_state_changed)


func _exit_tree() -> void:
	super._exit_tree()
	if player and is_instance_valid(player):
		player.look_frozen = false
	if is_instance_valid(rig) and rig.get_parent() != self:
		rig.queue_free()


func hand() -> StringName:
	return &"right"


func _drain(_real: float) -> void:
	pass


## Damage of one cut: the filament does the cutting, the arm sets how deep.
func cut_damage() -> float:
	return cfg.damage * sqrt(body.stat(&"melee_power") if body else 1.0)


## How fast the handle swings (rad/s) and the lash lands: the melee speed stat.
func swing_rate() -> float:
	return deg_to_rad(cfg.swing_rate_deg) * (body.stat(&"melee_speed") if body else 1.0)


func script_lash() -> void:
	script_directional_lash(Vector2.ZERO)


func script_directional_lash(direction: Vector2) -> void:
	if state == State.ACTIVE:
		controller.request(direction)


func set_script_steering(direction: Vector2) -> void:
	_script_stick = direction.limit_length()


func clear_script_steering() -> void:
	_script_stick = Vector2.INF


func set_aim(yaw: float, pitch: float) -> void:
	if controller:
		controller.aim = Vector2(yaw, pitch)


func lash_ready() -> bool:
	return state == State.ACTIVE and can_input() and controller.ready() and owns_fire()


func lash_progress() -> float:
	return controller.progress() if state == State.ACTIVE else blend


func is_steering() -> bool:
	return state == State.ACTIVE and controller.steering


func tension() -> float:
	return sim.extension if _live else 0.0


func tip_speed() -> float:
	return sim.speed if _live else 0.0


func attack_direction() -> Vector2:
	if controller.steering and controller.stick.length() >= cfg.direction_threshold and controller.manual:
		return controller.stick.normalized()
	return Vector2.RIGHT if controller.ready() else controller.axis


func owns_fire() -> bool:
	return player.augments.owns_trigger(self, &"fire")


func wants_steer() -> bool:
	return state == State.ACTIVE and can_input() and player.augments.owns_trigger(self, &"aim") \
			and (_script_stick.is_finite() or Input.is_action_pressed(&"aim"))


func mouse_steer(motion: Vector2) -> void:
	var limits := Vector2(cfg.max_yaw_deg, cfg.max_pitch_deg)
	_mouse = (_mouse + motion * Settings.look_config().mouse_deg_per_pixel / limits).limit_length()


func _on_start() -> void:
	cuts = 0
	peak_tip_speed = 0.0
	controller = WhipController.new(cfg)
	sim = WhipSimulation.new(cfg)
	_contact = WhipContact.new(cfg)
	_contact.landed.connect(_land_cut)
	_feedback = WhipFeedback.new(cfg)
	_suspended = false
	_last_fire = true
	_accumulator = 0.0
	_samples = 0
	_mouse = Vector2.ZERO
	attack_targets.clear()
	rig.extra = Transform3D.IDENTITY
	rig.visible = true
	_live = false
	Sfx.play_ui(&"mw7_deploy", -2.0, 0.0)
	_feedback.pulse(cfg.rumble_draw)
	_feedback.flush(self)


func _on_stop() -> void:
	Sfx.play_ui(&"mw7_stow", -4.0, 0.0)
	_feedback.pulse(cfg.rumble_stow)
	_feedback.flush(self)
	_suspend()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED and controller:
		_suspend()


func _suspend() -> void:
	controller.cancel()
	clear_script_steering()
	_mouse = Vector2.ZERO
	_accumulator = 0.0
	if is_instance_valid(player):
		player.look_frozen = false


func _on_denied() -> void:
	Sfx.play_ui(&"gx4_dry", -8.0, 0.0)


func _on_state_changed(s: State) -> void:
	if s == State.ACTIVE:
		_reset_wire()
		_live = true
		_line.show()
		_bead.show()
	elif s == State.COOLDOWN:
		rig.hide()
		_live = false
		_line.hide()
		_bead.hide()
		_samples = 0


func _on_blend(a: float) -> void:
	rig.seek(arm_blend(a))


func root() -> Vector3:
	if _emitter and _emitter.is_inside_tree():
		return _emitter.global_position
	var cam: Camera3D = player.camera()
	return cam.global_position + cam.global_basis * Vector3(0.22, -0.2, -0.45)


func _direction(b: Basis) -> Vector3:
	var a: Vector2 = controller.aim
	return -(b * Basis(Vector3.UP, -a.x) * Basis(Vector3.RIGHT, a.y)).z


func aim_dir() -> Vector3:
	return _direction(player.camera().global_basis)


func _reset_wire() -> void:
	_last_root = root()
	_last_view = player.camera().global_transform
	sim.reset(_last_root, aim_dir())
	_samples = 0
	_accumulator = 0.0


func _stick(held: bool) -> Vector2:
	if not held:
		_mouse = Vector2.ZERO
		return Vector2.ZERO
	if _script_stick.is_finite():
		return _script_stick
	var look: LookConfig = Settings.look_config()
	var raw: Vector2 = Input.get_vector(&"look_left", &"look_right", &"look_up", &"look_down", 0.0)
	var analog: Vector2 = Stick.shape(raw, look.inner_deadzone, look.outer_deadzone, 1.0)
	if not analog.is_zero_approx():
		_mouse = Vector2.ZERO
		return analog
	return _mouse


func _read_controls() -> void:
	if not can_input():
		if not _suspended:
			_suspend()
			_suspended = true
		return
	_suspended = false
	var held: bool = wants_steer()
	var fire: bool = owns_fire()
	if _last_fire and not fire:
		controller.cancel_trigger()
	_last_fire = fire
	var cam: Camera3D = player.camera()
	var vp: Vector2 = cam.get_viewport().get_visible_rect().size
	var vertical: float = deg_to_rad(cam.fov * 0.5)
	var view := Vector2(atan(tan(vertical) * vp.aspect()), vertical)
	var curve: float = cfg.steer_exponents.y
	if Settings.look_preset == "linear":
		curve = cfg.steer_exponents.x
	elif Settings.look_preset == "precise":
		curve = cfg.steer_exponents.z
	controller.sample(held, _stick(held), view, curve, fire and Input.is_action_just_pressed(&"fire"),
			fire and Input.is_action_pressed(&"fire"))


func _aim_pose() -> Transform3D:
	var a: Vector2 = controller.aim
	var reach: float = clampf(a.length(), 0.0, 1.0)
	var rotation := Vector3(a.y * 0.40, -a.x * 0.40, -a.x * 0.14 + a.y * 0.1)
	var pos := Vector3(-a.x * 0.06, a.y * 0.03, -reach * 0.023)
	if controller.phase == WhipController.Phase.PREPARE:
		pos.z += 0.045
	return Transform3D(Basis.from_euler(rotation), pos)


func _pose(dt: float) -> void:
	rig.extra = _aim_pose()
	rig.tick(dt, arm_blend(blend), player)


func _on_active(real: float) -> void:
	var start_us: int = Time.get_ticks_usec() if _profile else 0
	_read_controls()
	var scale: float = TimeControl.player_scale_now()
	var view: Transform3D = player.camera().global_transform
	if view.origin.distance_squared_to(_last_view.origin) > 4.0:
		_suspend()
		_reset_wire()
		return
	_accumulator = minf(_accumulator + real * scale, WhipSimulation.STEP * WhipSimulation.MAX_STEPS)
	var steps: int = floori((_accumulator + 0.000001) / WhipSimulation.STEP)
	var speed_scale: float = maxf(body.stat(&"melee_speed") if body else 1.0, 0.1)
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	var last_offset: Vector3 = _last_view.affine_inverse() * _last_root
	for i: int in steps:
		_accumulator = maxf(_accumulator - WhipSimulation.STEP, 0.0)
		controller.step(WhipSimulation.STEP, speed_scale, sim.extension, sim.speed)
		if controller.started:
			attack_targets.clear()
			var axis: Vector2 = controller.axis
			rig.kick_rot.kick(Vector3(-axis.y, axis.x, axis.x * 0.6) * deg_to_rad(14.0))
			lash_started.emit(axis, controller.directional)
		if controller.took_over:
			takeover.emit()
		if controller.reversed:
			rig.kick_pos.kick(Vector3(0, 0, 0.08))
			reversal.emit()
		_pose(WhipSimulation.STEP / maxf(scale, 0.001))
		var k: float = float(i + 1) / steps
		var frame: Transform3D = _last_view.interpolate_with(view, k)
		var offset: Vector3 = view.affine_inverse() * root()
		var r: Vector3 = frame * last_offset.lerp(offset, k)
		var correction: Vector3 = (frame.origin - r).slide(frame.basis.z)
		var plane := Vector3.ZERO
		if controller.phase >= WhipController.Phase.PREPARE and controller.phase <= WhipController.Phase.CROSSING:
			plane = frame.basis * Vector3(controller.axis.y, controller.axis.x, 0.0)
		sim.step(space, r, _direction(frame.basis), correction, controller.reversal_left > 0.0, plane)
		peak_tip_speed = maxf(peak_tip_speed, sim.speed)
		_contact.advance()
		_feedback.motion(controller, sim)
		if controller.damaging():
			var radius: float = cfg.directional_contact_radius if controller.directional else cfg.quick_contact_radius
			_contact.sweep(sim, player, frame.origin, cfg.manual_contact_radius if controller.manual else radius)
	if steps > 0:
		_last_view = view
		_last_root = sim.points[0]
	if _profile:
		sim_us = Time.get_ticks_usec() - start_us


func _land_cut(part: StaticBody3D, at: Vector3, velocity: Vector3, outer: bool) -> void:
	var target: Node = part.get(&"target")
	if not is_instance_valid(target):
		return
	cuts += 1
	attack_targets[target.get_instance_id()] = true
	var speed: float = velocity.length()
	var k: float = clampf(speed / (cfg.min_cut_speed * 2.5), 0.6, 1.5)
	var metal: bool = part.get_meta(&"armor", false)
	var precision: bool = outer and sim.extension >= cfg.crack_min_extension and sim.speed >= cfg.crack_speed
	var victim: Enemy = target as Enemy
	var before: int = victim.body.severed.size() if victim and victim.alive else -1
	AugHit.strike_surface(part, weapon, player, at, velocity.normalized(), cut_damage() * k, cfg.impulse,
			cfg.energy_j * k, DamageInfo.Type.BLADE, not metal)
	if before >= 0 and victim.squad and victim.body.severed.size() > before:
		victim.squad.witness_callout(&"whip_terror", at, victim)
	_feedback.contact(at, speed, precision, metal)
	contacted.emit(target, at, controller.manual, precision)


func _process(delta: float) -> void:
	var real: float = TimeControl.real_delta(delta)
	if state == State.DEPLOYING and can_input() and owns_fire() and Input.is_action_just_pressed(&"fire") \
			and data.deploy_time - _t <= cfg.deploy_buffer_s:
		var held: bool = Input.is_action_pressed(&"aim") and player.augments.owns_trigger(self, &"aim")
		controller.sample(held, _stick(held), Vector2.ZERO, 1.0, true, true)
	if state == State.DEPLOYING and (not can_input() or not owns_fire()):
		controller.cancel()
	if rig.visible:
		_feedback.tick(real)
	var was_active: bool = state == State.ACTIVE
	super._process(delta)
	if not rig.visible:
		return
	if not was_active:
		if state == State.DEPLOYING:
			# Down to where the wire hangs from before it's let out, not after.
			rig.extra = Transform3D.IDENTITY.interpolate_with(_aim_pose(), smoothstep(0.5, 1.0, blend))
		rig.tick(real, arm_blend(blend), player)
	if state == State.RECOVERING and _live:
		var r: Vector3 = root()
		for i: int in sim.points.size():
			sim.points[i] = sim.points[i].lerp(r, minf(1.0, real * 14.0))
			sim.previous[i] = sim.points[i]
		_samples = 0
	if _live:
		var start_us: int = Time.get_ticks_usec() if _profile else 0
		_draw(real)
		if _profile:
			draw_us = Time.get_ticks_usec() - start_us
	_feedback.flush(self)


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color) -> void:
	_im.surface_set_color(tint)
	_im.surface_add_vertex(a)
	_im.surface_add_vertex(b)
	_im.surface_add_vertex(c)
	_im.surface_add_vertex(a)
	_im.surface_add_vertex(c)
	_im.surface_add_vertex(d)


func _draw(real: float) -> void:
	var cam: Camera3D = player.camera()
	var eye: Vector3 = cam.global_position
	var n: int = cfg.segments
	var px: float = 2.0 * tan(deg_to_rad(cam.fov * 0.5)) / 720.0
	var alpha: float = clampf(_accumulator / WhipSimulation.STEP, 0.0, 1.0)
	for i: int in _render.size():
		_render[i] = sim.previous[i].lerp(sim.points[i], alpha)
	_render[0] = root()
	_bead.global_position = _render[n]
	var mat: StandardMaterial3D = _bead.material_override as StandardMaterial3D
	mat.emission_energy_multiplier = 0.65 + 1.8 * sim.extension + 3.0 * _feedback.flash
	_bead.scale = Vector3.ONE * maxf(1.0, eye.distance_to(_render[n]) * px * 2.3 / 0.014)
	var intensity: float = clampf(sim.speed / cfg.crack_speed, 0.0, 1.0)
	var duration: float = lerpf(cfg.trail_duration_s.x, cfg.trail_duration_s.y, intensity)
	for i: int in _samples:
		_ages[(_head + i) % HISTORY] += real
	while _samples > 0 and _ages[(_head + _samples - 1) % HISTORY] > duration:
		_samples -= 1
	if controller.damaging() and state == State.ACTIVE:
		_head = (_head + HISTORY - 1) % HISTORY
		_tips[_head] = _render[n]
		_mids[_head] = _render[n * 2 / 3]
		_ages[_head] = 0.0
		_samples = mini(_samples + 1, HISTORY)
	_im.clear_surfaces()
	_im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in _samples - 1:
		var j: int = (_head + i) % HISTORY
		var k: int = (j + 1) % HISTORY
		var color: Color = cfg.trail_color
		color.a *= intensity * (1.0 - _ages[j] / duration)
		_quad(_tips[j], _tips[k], _mids[k], _mids[j], color)
	for i: int in n:
		var a: Vector3 = _render[i]
		var b: Vector3 = _render[i + 1]
		var side: Vector3 = (b - a).cross(eye - a).normalized() * px * eye.distance_to(b) * 0.5
		var hot: float = minf(1.0, sim.points[i + 1].distance_to(sim.previous[i + 1]) / (WhipSimulation.STEP * cfg.crack_speed))
		var w: float = lerpf(cfg.core_width_px.x, cfg.core_width_px.y, hot)
		var tint: Color = cfg.filament_color.lerp(Color.WHITE, _feedback.flash if i * 3 >= n * 2 else 0.0)
		if _debug:
			tint = Color.LIME_GREEN if controller.damaging() and b.distance_to(_render[0]) >= cfg.inner_safe_length else Color.ORANGE
		var edge: Vector3 = side * (w + 1.3)
		_quad(a - edge, a + edge, b + edge, b - edge, Color(0.02, 0.07, 0.10, 0.55))
		var glow: Vector3 = side * cfg.glow_width_px
		_quad(a - glow, a + glow, b + glow, b - glow, Color(tint, hot * 0.38))
		var core: Vector3 = side * w
		_quad(a - core, a + core, b + core, b - core, tint)
	_im.surface_end()
