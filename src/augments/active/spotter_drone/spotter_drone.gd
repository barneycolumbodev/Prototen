class_name SpotterDrone
extends PulsePart
## A quiet wingman. Re-tapping LB alternates a fixed survey position
## and follow mode without spending another drone or taking the camera.

var cfg: SpotterDroneData
var craft: CharacterBody3D
var drone_hp: float
var battery: float
var hold: Vector3 = Vector3.INF
var _model: Node3D
var _fans: Array[Node3D] = []
var _tagged: Array[Node3D] = []
var _squads: Array[Squad] = []
var _scan_left: float = 0.0
var _forward: Vector3
var _hb: HitboxPart


func _ready() -> void:
	super._ready()
	cfg = data as SpotterDroneData
	craft = CharacterBody3D.new()
	craft.top_level = true
	craft.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	craft.collision_layer = 0
	craft.collision_mask = Ballistics.LAYER_WORLD | Ballistics.LAYER_PROPS
	add_child(craft)
	_sphere(craft, 0.19)
	_hb = HitboxPart.new()
	_hb.target = self
	_hb.collision_layer = 0
	_hb.collision_mask = 0
	_hb.set_meta(&"zone", &"chassis")
	_hb.set_meta(&"surface", &"metal")
	craft.add_child(_hb)
	_sphere(_hb, 0.26)
	_model = cfg.scene.instantiate() as Node3D
	craft.add_child(_model)
	for n: Node in _model.find_children("fan*", "MeshInstance3D", true, false):
		_fans.append(n as Node3D)
	RigidMerge.apply(_model)
	craft.hide()


func _sphere(parent: Node3D, radius: float) -> void:
	var shape: SphereShape3D = SphereShape3D.new()
	shape.radius = radius
	var cs: CollisionShape3D = CollisionShape3D.new()
	cs.shape = shape
	parent.add_child(cs)


func regen_scale() -> float:
	return body.stat(&"drone_perf") if body else 1.0


func toggle() -> void:
	if not is_running():
		super.toggle()
		return
	if hold.is_finite():
		hold = Vector3.INF
	else:
		var cam: Camera3D = player.camera()
		var src: Vector3 = cam.global_position
		var dest: Vector3 = src - cam.global_basis.z * cfg.scan_radius
		var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(src, dest, craft.collision_mask)
		var hit: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(q)
		hold = hit.get("position", dest)
		_forward = -player.global_basis.z
	Sfx.play_ui(&"sr1_scan", -5.0, 0.0)


func _on_start() -> void:
	super._on_start()
	hold = Vector3.INF
	battery = cfg.duration * regen_scale()
	drone_hp = cfg.hp
	_scan_left = 0.0
	craft.global_position = player.camera().global_position
	craft.velocity = Vector3.UP * cfg.speed
	craft.add_to_group(&"player_drones")
	craft.set_meta(&"quiet", true)
	_hb.collision_layer = Ballistics.LAYER_HITBOX
	craft.show()
	Sfx.play_ui(&"sr1_scan", -4.0, 0.03)


func _on_active(real: float) -> void:
	battery -= real
	if battery <= 0.0:
		stop()


func _physics_process(delta: float) -> void:
	if not is_running():
		return
	var base: Vector3 = hold if hold.is_finite() else player.global_position
	if not hold.is_finite():
		_forward = -player.global_basis.z
	var to: Vector3 = base + Vector3.UP * (cfg.hover_height + 0.09 * sin(3.0 * battery)) - craft.global_position
	craft.velocity = craft.velocity.lerp((to * 2.8).limit_length(cfg.speed * regen_scale()), 1.0 - exp(-delta * 6.0))
	craft.move_and_slide()
	_model.rotation.y = atan2(-_forward.z, _forward.x)
	for fan: Node3D in _fans:
		fan.rotate_y(delta * 44.0)
	_scan_left -= delta
	if _scan_left <= 0.0:
		_scan_left = 0.2
		_scan()


func _scan() -> void:
	_clear_tags()
	var axis: Vector3 = (_forward + Vector3.DOWN * 0.65).normalized()
	for n: Node in get_tree().get_nodes_in_group(&"enemies"):
		var target: Node3D = n as Node3D
		if target == null:
			continue
		var to: Vector3 = target.global_position + Vector3.UP - craft.global_position
		if to.length_squared() > cfg.scan_radius * cfg.scan_radius:
			continue
		var e: Enemy = target as Enemy
		if e and e.squad and not _squads.has(e.squad):
			e.squad.scan_jammed = true
			_squads.append(e.squad)
		if axis.dot(to.normalized()) < 0.35:
			continue
		if e:
			e.spot_amp = cfg.damage_amp
		elif target is AttackDog:
			(target as AttackDog).spot_amp = cfg.damage_amp
		_tagged.append(target)


func _clear_tags() -> void:
	for target: Node3D in _tagged:
		if not is_instance_valid(target):
			continue
		if target is Enemy:
			(target as Enemy).spot_amp = 1.0
		elif target is AttackDog:
			(target as AttackDog).spot_amp = 1.0
	for sq: Squad in _squads:
		if is_instance_valid(sq):
			sq.scan_jammed = false
	_squads.clear()
	_tagged.clear()


func on_part_hit(_part: HitboxPart, hit: BallisticHit) -> void:
	if not is_running() or hit.shooter == player:
		return
	drone_hp -= hit.damage.amount if hit.damage else 10.0
	if drone_hp <= 0.0:
		Fx._emit(&"sparks", craft.global_position, Vector3.UP, Color.ORANGE, 10, 2.0)
		stop()


func _on_stop() -> void:
	_clear_tags()
	craft.remove_from_group(&"player_drones")
	_hb.collision_layer = 0
	craft.hide()
