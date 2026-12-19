class_name KestrelMissile
extends Node3D
## A single fixed ground lock. The warning lives at the strike point and
## owns the projectile. Interrupting the aircraft only cancels unlaunched locks.

const ROUND := preload("res://assets/characters/hk09/kestrel_missile.glb")
const MARKER := preload("res://src/ai/hk09/strike_zone.gdshader")

var shooter: HunterKiller
var config: KestrelConfig
var missile: Node3D
var _marker := MeshInstance3D.new()
var _material := ShaderMaterial.new()
var _origin: Vector3
var _loft: float
var _age := 0.0
var _duration: float
var _smoke: CPUParticles3D
var _whistle: AudioStreamPlayer3D


func mark(hunter: HunterKiller, ground: Vector3, normal: Vector3) -> void:
	shooter = hunter
	config = hunter.flight.config
	top_level = true
	hunter.add_child(self)
	global_position = ground + normal * 0.045
	global_basis = Basis(Quaternion(Vector3.UP, normal))
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * config.launcher.grenade.blast_radius * 2.0
	_marker.mesh = plane
	_material.shader = MARKER
	_marker.material_override = _material
	_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_marker.add_to_group(&"lob_markers")
	add_child(_marker)
	set_physics_process(false)
	Sfx.play_at(&"hk09_lock", global_position, -2.0, 0.0)


func charge(fraction: float) -> void:
	_material.set_shader_parameter(&"phase", 0.4 * fraction)


func _path(t: float) -> Vector3:
	return _origin.lerp(global_position, t) + Vector3.UP * (4.0 * _loft * t * (1.0 - t))


# Check the actual pod, including the span back to the fuselage. Prefer the
# high attack, flatten under ceilings, and hold fire if both paths are blocked.
func _clear() -> bool:
	var last := _origin
	for i: int in range(1, 9):
		var next := _path(i / 8.0)
		if not shooter.clear_path(last, next):
			return false
		last = next
	return true


func launch(pod: Node3D) -> bool:
	_origin = pod.to_global(KestrelRig.MOUTH)
	if not shooter.clear_path(shooter.chest_position(), _origin):
		return false
	_loft = config.loft
	if not _clear():
		_loft = 0.0
		if not _clear():
			return false
	_duration = maxf(config.min_flight_seconds, _origin.distance_to(global_position) / config.launcher.muzzle_velocity)
	_material.set_shader_parameter(&"launched", 1.0)
	missile = ROUND.instantiate() as Node3D
	missile.top_level = true
	add_child(missile)
	var shell := missile.get_node("Missile") as MeshInstance3D
	var metal := ShaderMaterial.new()
	metal.shader = KestrelRig.ALLOY
	metal.set_shader_parameter(&"heat", 1.0)
	shell.material_override = metal
	missile.global_position = _origin
	missile.global_basis = Basis(Quaternion(Vector3.BACK, _origin.direction_to(_path(0.03))))
	var nozzle := Node3D.new()
	missile.add_child(nozzle)
	nozzle.rotation.x = PI * 0.5
	var flame := KestrelRig.exhaust(nozzle, 0.36, 0.091)
	flame.scale.y = 1.75
	flame.position.y = -1.235
	if Fx.enabled:
		_trail()
		Fx.vent_steam(_origin, -missile.global_basis.z)
	Sfx.play_at(&"hk09_salvo", _origin, 1.0, 0.04)
	_whistle = AudioStreamPlayer3D.new()
	_whistle.bus = &"SFX"
	_whistle.unit_size = 5.0
	_whistle.volume_db = -5.0
	_whistle.max_db = -4.0
	missile.add_child(_whistle)
	var bank := Sfx.bank(&"hk09_incoming")
	if not bank.is_empty():
		_whistle.stream = bank[0]
		_whistle.play()
	EventBus.shot_fired.emit(shooter, _origin, missile.global_basis.z)
	set_physics_process(true)
	return true


func _trail() -> void:
	_smoke = CPUParticles3D.new()
	_smoke.amount = 72
	_smoke.lifetime = 0.54
	_smoke.local_coords = false
	_smoke.gravity = Vector3.UP * 0.9
	_smoke.spread = 180
	_smoke.initial_velocity_max = 0.62
	_smoke.color_ramp = Gradient.new()
	_smoke.color_ramp.offsets = PackedFloat32Array([0.0, 0.14, 1.0])
	_smoke.color_ramp.colors = PackedColorArray([Color(2.0, 0.78, 0.26, 0.95),
			Color(0.76, 0.79, 0.81, 0.82), Color(0.34, 0.37, 0.4, 0)])
	_smoke.scale_amount_curve = Curve.new()
	_smoke.scale_amount_curve.add_point(Vector2(0, 0.23))
	_smoke.scale_amount_curve.add_point(Vector2(1, 1))
	var puff := QuadMesh.new()
	puff.material = Fx._particle_material(&"smoke")
	puff.size = Vector2.ONE * 1.5
	_smoke.mesh = puff
	_smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	missile.add_child(_smoke)
	_smoke.position.z = -0.55


func _physics_process(delta: float) -> void:
	_age += delta
	if _whistle.stream:
		_whistle.pitch_scale = _whistle.stream.get_length() / _duration * maxf(0.25, Engine.time_scale)
	var t := minf(_age / _duration, 1.0)
	_material.set_shader_parameter(&"phase", 0.4 + 0.6 * t)
	# Accelerate away from the rail. Sweep the entire distance even in a slow frame.
	var next := _path(t * (0.46 + 0.54 * t))
	var ray := PhysicsRayQueryParameters3D.create(missile.global_position, next, HunterKiller.COVER)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty():
		var point: Vector3 = hit["position"]
		var normal: Vector3 = hit["normal"]
		_impact(point + normal * 0.05, normal)
	elif t >= 1.0:
		_impact(global_position, global_basis.y)
	else:
		missile.global_basis = Basis(Quaternion(Vector3.BACK, missile.global_position.direction_to(next)))
		missile.global_position = next


func _impact(point: Vector3, normal: Vector3) -> void:
	set_physics_process(false)
	_marker.queue_free()
	if _smoke:
		_smoke.emitting = false
		_smoke.reparent(self)
	missile.queue_free()
	var weapon := config.launcher
	Explosion.burst(shooter, point, normal, weapon.grenade, weapon, shooter, false)
	Sfx.play_at(&"hk09_burst", point, -9.0, 0.05)
	Sfx.play_ui(&"explosion_far", -12.0, 0.04)
	get_tree().create_timer(0.6, false).timeout.connect(queue_free)
