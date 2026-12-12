class_name AcousticLure
extends PulsePart
## The ballistic arc is swept in physics time. The fuse only starts on contact.

var cfg: AcousticLureData
var puck: Node3D
var landed: bool = false
var remaining: float = 0.0
var _velocity: Vector3
var _flight: float
var _echo: float
var _anim: AnimationPlayer
var _chaff: MeshInstance3D
var _squads: Array[Squad] = []


func _ready() -> void:
	super._ready()
	cfg = data as AcousticLureData
	puck = cfg.scene.instantiate() as Node3D
	puck.top_level = true
	puck.hide()
	add_child(puck)
	for child: Node in puck.find_children("*", "AnimationPlayer", true, false):
		_anim = child as AnimationPlayer
	RigidMerge.apply(puck)
	_chaff = MeshInstance3D.new()
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.top_radius = 0.12
	mesh.bottom_radius = 0.27
	mesh.height = 1.65
	mesh.radial_segments = 12
	_chaff.mesh = mesh
	_chaff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = preload("res://src/augments/active/acoustic_lure/chaff.gdshader")
	_chaff.material_override = mat
	_chaff.top_level = true
	_chaff.hide()
	add_child(_chaff)


func toggle() -> void:
	if landed:
		_flash()
	elif not is_running():
		super.toggle()


func _on_start() -> void:
	super._on_start()
	_flight = 0.0
	remaining = cfg.duration
	landed = false
	if _anim:
		_anim.stop()
		_anim.play(_anim.get_animation_list()[0])
		_anim.seek(0.0, true)
		_anim.pause()


func _on_blend(amount: float) -> void:
	if state == State.DEPLOYING and amount >= 1.0 and not puck.visible:
		var cam: Camera3D = player.camera()
		puck.global_transform = cam.global_transform
		_velocity = -cam.global_basis.z * cfg.launch_speed + Vector3.UP * 2.4
		puck.show()
		Sfx.play_ui(&"ps2_pop", -2.0, 0.04)


func _on_active(_real: float) -> void:
	# Expiry, flight and AI share the world's clock.
	pass


func _physics_process(delta: float) -> void:
	if state != State.ACTIVE:
		return
	if landed:
		remaining -= delta
		_echo -= delta
		if remaining <= 0.0:
			_flash()
		elif _echo <= 0.0:
			_emit_echo()
		return
	_flight += delta
	var origin: Vector3 = puck.global_position
	_velocity.y -= 9.8 * delta
	var end: Vector3 = origin + _velocity * delta
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(origin, end, Ballistics.LAYER_WORLD | Ballistics.LAYER_PROPS)
	var hit: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		var point: Vector3 = hit.position
		var normal: Vector3 = hit.normal
		_land(point, normal)
	elif _flight > 5.0:
		stop()
	else:
		puck.global_position = end
		puck.rotate_y(delta * 13.0)


func _land(at: Vector3, normal: Vector3) -> void:
	landed = true
	var tangent: Vector3 = Vector3.RIGHT if absf(normal.x) < 0.9 else Vector3.FORWARD
	var z: Vector3 = tangent.cross(normal).normalized()
	puck.global_transform = Transform3D(Basis(normal.cross(z), normal, z), at + normal * 0.006)
	_chaff.global_position = at + normal * 0.26 + Vector3.UP * 0.78
	_chaff.show()
	if _anim:
		_anim.play()
	_emit_echo()


func _emit_echo() -> void:
	_echo = 1.45
	Sfx.play_at(&"ps2_echo", puck.global_position, 1.0, 0.08)
	for n: Node in get_tree().get_nodes_in_group(&"squads"):
		var sq: Squad = n as Squad
		if sq == null:
			continue
		sq.set_decoy(puck.global_position, remaining)
		if not _squads.has(sq):
			_squads.append(sq)
			sq.investigate_decoy()


func _flash() -> void:
	if cfg.flash_radius > 0.0:
		var at: Vector3 = puck.global_position
		Sfx.play_at(&"ps2_flash", at, 1.0, 0.02)
		Fx._emit(&"sparks", at, puck.global_basis.y, Color(1.0, 0.86, 0.53), 20, 4.0)
		for n: Node in get_tree().get_nodes_in_group(&"enemies"):
			var target: Node3D = n as Node3D
			if target and target.global_position.distance_to(at) <= cfg.flash_radius:
				if target is Enemy:
					(target as Enemy).disorient(cfg.blind_s)
				elif target is AttackDog:
					(target as AttackDog).disorient(cfg.blind_s)
	stop()


func _on_stop() -> void:
	for sq: Squad in _squads:
		if is_instance_valid(sq):
			sq.clear_decoy()
	_squads.clear()
	landed = false
	_chaff.hide()
	puck.hide()
