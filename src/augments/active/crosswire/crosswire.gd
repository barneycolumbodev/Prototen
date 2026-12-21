class_name Crosswire
extends PulsePart
## Both hands stay free. The first pin shocks on arrival. While the second
## pin is stowed, its transform previews the next tap. Live pins ride their
## targets and stay at the last contact when a carrier dies.

const ARC: Color = Color(0.66, 0.82, 1.0)
const LAMP: Color = Color(1.0, 0.66, 0.29)
var cfg: CrosswireData
var rig: ArmRig
var pins: Array[MeshInstance3D] = []
var carriers: Array[Node3D] = []
var deployed: int = 0
var remaining: float = 0.0
var _link: MeshInstance3D
var _guide: MeshInstance3D
var _prompt: String = ""
var _glow: StandardMaterial3D
var _pulse: float = 0.0
var _elapsed: float = 0.0
var _next_hit: Dictionary[int, float] = {}
var _fold: float = 0.0
var _armed: bool = false
var _queued: bool = false
var _flash: float = 0.0


func _ready() -> void:
	super._ready()
	cfg = data as CrosswireData
	rig = ArmRig.make(player, cfg.scene, cfg.viewmodel, "CrosswireRig")
	rig.raise_drop = -0.34
	rig.raise_share = 0.55
	_glow = rig.drive("signal")
	var tip: CylinderMesh = CylinderMesh.new()
	tip.top_radius = 0.045
	tip.bottom_radius = 0.065
	tip.height = 0.13
	tip.radial_segments = 8
	var collar: StandardMaterial3D = StandardMaterial3D.new()
	collar.albedo_color = Color(0.14, 0.15, 0.16)
	collar.metallic = 0.6
	collar.roughness = 0.38
	tip.material = collar
	var ring: CylinderMesh = CylinderMesh.new()
	ring.top_radius = 0.061
	ring.bottom_radius = 0.061
	ring.height = 0.04
	ring.radial_segments = 8
	ring.material = _lit(LAMP)
	for i: int in 2:
		var pin: MeshInstance3D = _emitter(tip)
		var band: MeshInstance3D = MeshInstance3D.new()
		band.mesh = ring
		band.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pin.add_child(band)
		pins.append(pin)
		carriers.append(null)
	var rod: BoxMesh = BoxMesh.new()
	rod.size = Vector3(0.019, 0.019, 1.0)
	rod.material = _lit(ARC)
	_link = _emitter(rod)
	_guide = _emitter(rod)
	var guide_mat: ShaderMaterial = ShaderMaterial.new()
	guide_mat.shader = preload("res://src/augments/active/crosswire/guide.gdshader")
	_guide.material_override = guide_mat
	state_changed.connect(_on_state)


func _lit(color: Color) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color * 1.6
	return mat


func _emitter(mesh: PrimitiveMesh) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.top_level = true
	mi.hide()
	add_child(mi)
	return mi


func _exit_tree() -> void:
	if is_instance_valid(rig):
		rig.queue_free()
	super._exit_tree()


func regen_scale() -> float:
	return body.stat(&"processing") if body else 1.0


func hud_name() -> String:
	if not is_running():
		return data.short_name
	var mode: String = _prompt if deployed < 2 else ("BURST" if _armed else "CUT / BURST")
	return "%s   LB  %s   %.1fs" % [data.short_name, mode, remaining]


func toggle() -> void:
	if state == State.DEPLOYING:
		_queued = true
	elif state == State.ACTIVE:
		if deployed == 1:
			_place_second()
		else:
			_burst()
	elif can_start() and _pin(0):
		super.toggle()
	else:
		_on_denied()


func _pin(i: int) -> bool:
	var cam: Camera3D = player.camera()
	var eye: Vector3 = cam.global_position
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(eye, eye - cam.global_basis.z * cfg.reach,
			FieldImpact.SOLID | Ballistics.LAYER_ENEMY)
	var hit: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(q)
	_prompt = "AIM AT SURFACE"
	if hit.is_empty():
		return false
	var collider: Object = hit.collider
	var n: Node3D = collider as Node3D
	var point: Vector3 = FieldImpact.center(n)
	if not point.is_finite():
		n = null
		var normal: Vector3 = hit.normal
		point = hit.position + normal * (0.32 if normal.y > 0.65 else 0.075)
	if i == 1:
		var a: Vector3 = pins[0].global_position
		if point.distance_to(a) < 0.5 or (n != null and n == carriers[0]):
			return _quick_link(a, eye)
		_prompt = "TOO FAR"
		if point.distance_to(a) > cfg.reach:
			return false
		_prompt = "BLOCKED"
		if not FieldImpact.clear_path(player, a, point):
			return false
	carriers[i] = n
	pins[i].global_position = point
	_prompt = "PIN B"
	return true


# A second tap on A chains to the closest exposed target. On an empty
# lane, plant a short tripwire to either side instead.
func _quick_link(a: Vector3, eye: Vector3) -> bool:
	var nearest: float = cfg.chain_range
	var best: Node3D = null
	for n: Node in get_tree().get_nodes_in_group(&"enemies"):
		if n == carriers[0]:
			continue
		var at: Vector3 = FieldImpact.center(n)
		if not at.is_finite() or a.distance_to(at) >= nearest or at.distance_to(eye) > cfg.reach:
			continue
		if a.distance_to(at) < 0.5 or not FieldImpact.clear_path(player, a, at) or not FieldImpact.clear_path(player, eye, at):
			continue
		nearest = a.distance_to(at)
		best = n as Node3D
	if best:
		pins[1].global_position = FieldImpact.center(best)
		carriers[1] = best
		_prompt = "CHAIN"
		return true
	for side: float in [1.0, -1.0]:
		var start: Vector3 = a + player.global_basis.x * side * cfg.quick_span + Vector3.UP * 0.4
		var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(start, start + Vector3.DOWN * 3.0, FieldImpact.SOLID)
		var ground: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(q)
		if ground.is_empty() or ground.normal.y < 0.65:
			continue
		var point: Vector3 = ground.position + Vector3.UP * 0.32
		if eye.distance_to(point) <= cfg.reach and FieldImpact.clear_path(player, a, point) and FieldImpact.clear_path(player, eye, point):
			pins[1].global_position = point
			carriers[1] = null
			_prompt = "TRIPWIRE"
			return true
	_prompt = "AIM OFF PIN"
	return false


func _on_start() -> void:
	super._on_start()
	remaining = cfg.duration
	_queued = false
	_pulse = 0.0
	_elapsed = 0.0
	_next_hit.clear()
	_fold = 0.0
	rig.show()
	Sfx.play_ui(&"gl2_reel", -4.0, 0.05)


func _on_blend(amount: float) -> void:
	rig.seek(arm_blend(amount))


func _on_state(next: State) -> void:
	if next == State.ACTIVE:
		_launch(0)
		_shock()
		if _queued:
			_place_second()
	elif next == State.COOLDOWN:
		rig.hide()


func _place_second() -> void:
	if _pin(1):
		_guide.hide()
		_launch(1)
		remaining = cfg.duration
		_update_link()
		if _armed:
			_shock()
	else:
		_on_denied()


func _launch(i: int) -> void:
	deployed += 1
	var fork: Node3D = rig.part("fork%d" % i)
	var to: Vector3 = pins[i].global_position
	var tip: Vector3 = fork.to_global(Vector3(0.262, -0.021, 0))
	# Short spans keep the arc tight near the camera.
	var path: PackedVector3Array = PackedVector3Array([tip, tip.lerp(to, 0.14), tip.lerp(to, 0.42), to])
	ArcBolt.spawn(world(), path, ARC, 0.15, 0.036)
	pins[i].show()
	_flash = 1.0
	rig.kick_pos.kick(Vector3(0, 0.006, 0.04))
	Fx._emit(&"sparks", to, Vector3.UP, ARC, 10, 2.0)
	Sfx.play_ui(&"gx4_zap", -2.0, 0.06)
	rumble(0.28, 0.14, 0.12)
	EventBus.shot_fired.emit(player, player.camera().global_position, -player.camera().global_basis.z)


func _update_link() -> void:
	var a: Vector3 = pins[0].global_position
	var b: Vector3 = pins[1].global_position
	var length: float = a.distance_to(b)
	_armed = length > 0.1 and length <= cfg.reach and FieldImpact.clear_path(player, a, b)
	_link.visible = _armed
	if _armed:
		_span(_link, a, b)


func _span(line: MeshInstance3D, a: Vector3, b: Vector3) -> void:
	var rot: Basis = Basis(Quaternion(Vector3.BACK, a.direction_to(b)))
	line.global_transform = Transform3D(rot.scaled_local(Vector3(1, 1, a.distance_to(b))), (a + b) * 0.5)


# Stay deployed between presses. The physics tick handles expiry and contacts.
func _on_active(_delta: float) -> void:
	pass


func _physics_process(delta: float) -> void:
	if not is_running():
		return
	for i: int in 2:
		if is_instance_valid(carriers[i]):
			var at: Vector3 = FieldImpact.center(carriers[i])
			if at.is_finite():
				pins[i].global_position = at
			else:
				carriers[i] = null
	if state != State.ACTIVE:
		return
	_elapsed += delta
	remaining -= delta
	if remaining <= 0.0:
		if deployed == 2:
			_burst()
		else:
			# An unfinished circuit returns half a charge.
			charge = minf(charge_capacity(), charge + 0.5)
			stop()
		return
	if deployed == 1:
		_guide.visible = player.augments.selected == slot and _pin(1)
		if _guide.visible:
			_span(_guide, pins[0].global_position, pins[1].global_position)
		return
	_update_link()
	_pulse -= delta
	if _armed:
		_shock()


func _shock() -> void:
	var a: Vector3 = pins[0].global_position
	var b: Vector3 = pins[1].global_position if deployed == 2 else a
	if deployed == 2 and _pulse <= 0.0:
		_pulse = cfg.pulse_interval
		ArcBolt.spawn(world(), PackedVector3Array([a, b]), ARC, 0.21, 0.043)
	# Sample crossings every tick. A runner can clear the wire between arcs.
	for n: Node in get_tree().get_nodes_in_group(&"enemies"):
		if _elapsed < _next_hit.get(n.get_instance_id(), 0.0):
			continue
		var at: Vector3 = FieldImpact.center(n)
		if not at.is_finite():
			continue
		var foot: Vector3 = (n as Node3D).global_position + Vector3.UP * 0.18
		var source: Vector3 = a
		var contact: Vector3
		if deployed == 2:
			var near: PackedVector3Array = Geometry3D.get_closest_points_between_segments(a, b, foot, at)
			source = near[0]
			contact = near[1]
		else:
			contact = Geometry3D.get_closest_point_to_segment(a, foot, at)
		if source.distance_squared_to(contact) > cfg.shock_radius * cfg.shock_radius or not FieldImpact.clear_path(player, source, at):
			continue
		_next_hit[n.get_instance_id()] = _elapsed + cfg.pulse_interval
		# Route the visible discharge over the clothing, outside the chest.
		var facing: Vector3 = at.direction_to(player.camera().global_position)
		var shoulder: Vector3 = at + facing * 0.25 + Vector3.UP * 0.18
		var hip: Vector3 = at.lerp(foot, 0.4) + facing * 0.28 + facing.cross(Vector3.UP) * 0.17
		ArcBolt.spawn(world(), PackedVector3Array([source, shoulder, hip, foot]), ARC, 0.26, 0.052)
		FieldImpact.hit(n, player, cfg.pulse_damage, Vector3.UP * 0.4, cfg.stun_time)
		Fx._emit(&"sparks", at, Vector3.UP, ARC, 7, 2.5)
		Sfx.play_at(&"ad2_fire", at, -5.0, 0.08)


func _burst() -> void:
	var struck: Array[Node] = []
	for pin: MeshInstance3D in pins:
		var at: Vector3 = pin.global_position
		Fx._emit(&"sparks", at, Vector3.UP, ARC, 28, 5.0)
		Sfx.play_at(&"ej4_pulse", at, 1.0, 0.04)
		EventBus.blast_heard.emit(player, at, 1.0)
		for n: Node in get_tree().get_nodes_in_group(&"enemies"):
			var point: Vector3 = FieldImpact.center(n)
			if not point.is_finite() or n in struck or at.distance_to(point) > cfg.burst_radius:
				continue
			if not FieldImpact.clear_path(player, at, point):
				continue
			struck.append(n)
			var push: Vector3 = (point - at).normalized() * 8.0 + Vector3.UP * 3.5
			ArcBolt.spawn(world(), PackedVector3Array([at + Vector3.UP * 0.32, point]), ARC, 0.34, 0.087)
			FieldImpact.hit(n, player, cfg.burst_damage, push, 1.0)
	rumble(0.65, 0.6, 0.2)
	stop()


func _on_stop() -> void:
	for i: int in 2:
		pins[i].hide()
		carriers[i] = null
	_link.hide()
	_guide.hide()
	deployed = 0
	_armed = false
	Sfx.play_ui(&"ad2_stow", -6.0)


func _process(delta: float) -> void:
	super._process(delta)
	if rig.visible:
		var dt: float = TimeControl.real_delta(delta)
		_flash = move_toward(_flash, 0.0, 6.0 * dt)
		# Once both pins are out, retract the forks to free the sight line.
		if deployed == 2 and _flash <= 0.0:
			_fold = minf(1.0, _fold + dt / cfg.recover_time)
		var pose: float = minf(arm_blend(blend), 1.0 - _fold)
		if _fold > 0.0:
			rig.seek(pose)
			if _fold >= 1.0:
				rig.hide()
		rig.tick(dt, pose, player)
		if _glow:
			_glow.emission = LAMP
			_glow.emission_energy_multiplier = arm_blend(blend) * (0.65 + 1.75 * _flash)
