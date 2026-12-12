class_name Crosswire
extends PulsePart
## A shoulder launcher stays independent of both hands. Each press samples
## aim once. Pin A can move before B is placed, and either pin can ride a
## target. If the carrier dies, the barb stays at the last contact.

const ARC: Color = Color(0.79, 0.32, 1.0)
var cfg: CrosswireData
var rig: ArmRig
var pins: Array[MeshInstance3D] = []
var carriers: Array[Node3D] = []
var deployed: int = 0
var remaining: float = 0.0
var _link: MeshInstance3D
var _glow: StandardMaterial3D
var _pulse: float = 0.0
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
	for i: int in 2:
		var tip: SphereMesh = SphereMesh.new()
		tip.radius = 0.083
		tip.height = 0.166
		tip.radial_segments = 10
		tip.rings = 5
		pins.append(_emitter(tip))
		carriers.append(null)
	var rod: BoxMesh = BoxMesh.new()
	rod.size = Vector3(0.019, 0.019, 1.0)
	_link = _emitter(rod)
	state_changed.connect(_on_state)


func _emitter(mesh: PrimitiveMesh) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = ARC * 1.6
	mi.material_override = mat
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
	var mode: String = "PIN B" if deployed < 2 else ("BURST" if _armed else "BLOCKED")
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
	if hit.is_empty():
		return false
	var collider: Object = hit.collider
	var n: Node3D = collider as Node3D
	var point: Vector3 = FieldImpact.center(n)
	var attach: bool = point.is_finite()
	if not attach:
		# Raise the emitter above the surface so a floor trap catches ankles.
		var normal: Vector3 = hit.normal
		point = hit.position + normal * (0.32 if normal.y > 0.65 else 0.055)
	if i > 0:
		var dist: float = point.distance_to(pins[0].global_position)
		if dist < 0.5 or dist > cfg.reach:
			return false
	carriers[i] = n if attach else null
	pins[i].global_position = point
	return true


func _on_start() -> void:
	super._on_start()
	remaining = cfg.duration
	_queued = false
	_pulse = 0.0
	_next_hit.clear()
	_fold = 0.0
	rig.show()
	Sfx.play_ui(&"gl2_reel", -4.0, 0.05)


func _on_blend(amount: float) -> void:
	rig.seek(amount)


func _on_state(next: State) -> void:
	if next == State.ACTIVE:
		_launch(0)
		if _queued:
			_place_second()
	elif next == State.COOLDOWN:
		rig.hide()


func _place_second() -> void:
	if _pin(1):
		_launch(1)
		_update_link()
		remaining = cfg.duration
	else:
		_on_denied()


func _launch(i: int) -> void:
	deployed += 1
	var fork: Node3D = rig.part("fork%d" % i)
	var to: Vector3 = pins[i].global_position
	ArcBolt.spawn(world(), PackedVector3Array([fork.global_position, to]), ARC, 0.18, 0.035)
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
	var span: Vector3 = b - a
	var length: float = span.length()
	_armed = length > 0.1 and length <= cfg.reach and FieldImpact.clear_path(player, a, b)
	_link.visible = _armed
	if _armed:
		var rot: Basis = Basis(Quaternion(Vector3.BACK, span / length))
		_link.global_transform = Transform3D(rot.scaled_local(Vector3(1, 1, length)), (a + b) * 0.5)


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
	remaining -= delta
	if remaining <= 0.0:
		if deployed == 2:
			_burst()
		else:
			# An unfinished circuit returns half a charge.
			charge = minf(charge_capacity(), charge + 0.5)
			stop()
		return
	if deployed != 2:
		return
	_update_link()
	_pulse -= delta
	if _armed:
		_shock()


func _shock() -> void:
	var a: Vector3 = pins[0].global_position
	var b: Vector3 = pins[1].global_position
	if _pulse <= 0.0:
		_pulse = cfg.pulse_interval
		ArcBolt.spawn(world(), PackedVector3Array([a, b]), ARC, 0.21, 0.043)
	# Sample crossings every tick. A runner can clear the wire between arcs.
	for n: Node in get_tree().get_nodes_in_group(&"enemies"):
		if remaining > _next_hit.get(n.get_instance_id(), INF):
			continue
		var at: Vector3 = FieldImpact.center(n)
		if not at.is_finite():
			continue
		var foot: Vector3 = (n as Node3D).global_position + Vector3.UP * 0.18
		var near: PackedVector3Array = Geometry3D.get_closest_points_between_segments(a, b, foot, at)
		if near[0].distance_squared_to(near[1]) > 0.55 * 0.55 or not FieldImpact.clear_path(player, near[0], at):
			continue
		_next_hit[n.get_instance_id()] = remaining - cfg.pulse_interval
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
		var pose: float = minf(blend, 1.0 - _fold)
		if _fold > 0.0:
			rig.seek(pose)
			if _fold >= 1.0:
				rig.hide()
		rig.tick(dt, pose, player)
		if _glow:
			_glow.emission = ARC if deployed < 2 or _armed else Color.ORANGE_RED
			_glow.emission_energy_multiplier = blend * (1.6 + 4.0 * _flash)
