class_name GrappleWinch
extends PulsePart
## The player owns movement and collisions. This part supplies the cable
## velocity each physics step until contact, release or obstruction.

var cfg: GrappleWinchData
var anchor: Vector3 = Vector3.INF
var target: Node3D
var rig: ArmRig
var _guide: Node3D
var _line: MeshInstance3D
var _last_dist: float
var _stuck: float


func hand() -> StringName:
	return &"left"


func _ready() -> void:
	super._ready()
	cfg = data as GrappleWinchData
	rig = ArmRig.make(player, cfg.scene, cfg.viewmodel, "GrappleRig")
	_guide = rig.part("fairlead")
	_line = MeshInstance3D.new()
	_line.top_level = true
	_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var cable: CylinderMesh = CylinderMesh.new()
	cable.radial_segments = 6
	cable.top_radius = 0.006
	cable.bottom_radius = 0.006
	cable.height = 1.0
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.82, 0.55, 0.2)
	mat.metallic = 0.62
	mat.emission_enabled = true
	mat.emission = Color(0.26, 0.105, 0.02)
	cable.material = mat
	_line.mesh = cable
	_line.hide()
	add_child(_line)
	state_changed.connect(_on_state)


func _exit_tree() -> void:
	if is_instance_valid(rig):
		rig.queue_free()
	super._exit_tree()


func _acquire() -> bool:
	target = null
	anchor = Vector3.INF
	var cam: Camera3D = player.camera()
	var from: Vector3 = cam.global_position
	var to: Vector3 = from - cam.global_basis.z * maxf(cfg.reach, cfg.enemy_reach)
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to,
			Ballistics.LAYER_WORLD | Ballistics.LAYER_PROPS | Ballistics.LAYER_ENEMY)
	var hit: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return false
	anchor = hit.position
	var collider: Object = hit.collider
	if collider is Enemy or collider is AttackDog:
		target = collider as Node3D
	var reach: float = cfg.enemy_reach if target else cfg.reach
	var distance: float = from.distance_to(anchor)
	return distance > 0.75 and distance <= reach


func toggle() -> void:
	if is_running():
		stop()
	elif can_start() and _acquire():
		super.toggle()
	else:
		_on_denied()


func _on_start() -> void:
	super._on_start()
	_last_dist = INF
	_stuck = 0.0
	rig.show()
	Sfx.play_ui(&"gl2_reel", -1.0, 0.025)


func _on_state(next: State) -> void:
	if next == State.ACTIVE:
		player.begin_zip(self)
	elif next == State.COOLDOWN:
		rig.hide()


func _on_blend(amount: float) -> void:
	rig.seek(amount)


func _on_active(_real: float) -> void:
	pass


func _on_stop() -> void:
	if player.winch == self:
		player.winch = null
	_line.hide()
	target = null


func _process(delta: float) -> void:
	super._process(delta)
	if not rig.visible:
		return
	rig.tick(TimeControl.real_delta(delta), blend, player)
	if not is_running() or blend < 0.45:
		return
	var from: Vector3 = _guide.global_position
	var dir: Vector3 = (anchor - from) * smoothstep(0.45, 1.0, blend)
	if dir.length_squared() > 0.001:
		var rot: Basis = Basis(Quaternion(Vector3.UP, dir.normalized()))
		_line.global_transform = Transform3D(rot.scaled_local(Vector3(1, dir.length(), 1)), from + dir * 0.5)
		_line.show()


func step_zip(delta: float, release: bool) -> void:
	if target != null:
		if not is_instance_valid(target) or not target.is_in_group(&"enemies"):
			stop()
			return
		anchor = target.global_position + Vector3.UP * 0.94
	var offset: Vector3 = anchor - (player.global_position + Vector3.UP * 0.94)
	var dist: float = offset.length()
	var dir: Vector3 = offset.normalized()
	if release:
		var launch: Vector3 = dir * cfg.pull_speed * 0.84
		launch.y = maxf(launch.y, player.jump_velocity())
		stop()
		player.enter_dive_stance(&"grapple", signf(dir.dot(player.global_basis.x)), launch)
		return
	_stuck = _stuck + delta if _last_dist - dist < 0.01 else 0.0
	_last_dist = dist
	if dist <= (1.55 if target else 0.85) or _stuck > 0.12:
		if dist <= 1.55 and target:
			if target is Enemy:
				(target as Enemy).disorient(cfg.stagger_s)
			elif target is AttackDog:
				(target as AttackDog).disorient(cfg.stagger_s)
		player.velocity = dir * 2.0
		stop()
		return
	player.velocity = dir * minf(cfg.pull_speed, dist / maxf(delta, 0.001))
