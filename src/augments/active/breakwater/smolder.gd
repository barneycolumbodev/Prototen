extends CPUParticles3D
## Parent to the casualty so despawning it also removes the emitter.
## World-space wisps trail behind the body, then rise from the settled chest.

func ignite(seconds: float) -> void:
	top_level = true
	_follow_chest()
	local_coords = false
	amount = 32
	lifetime = 2.1
	direction = Vector3.UP
	spread = 26.0
	gravity = Vector3(0.075, 0.29, 0.0)
	initial_velocity_min = 0.36
	initial_velocity_max = 0.6
	emission_shape = EMISSION_SHAPE_SPHERE
	emission_sphere_radius = 0.13
	scale_amount_min = 0.31
	scale_amount_max = 0.53
	scale_amount_curve = Curve.new()
	scale_amount_curve.add_point(Vector2(0, 0.25))
	scale_amount_curve.add_point(Vector2(1, 1))
	color_ramp = Gradient.new()
	color_ramp.offsets = PackedFloat32Array([0.0, 0.13, 1.0])
	color_ramp.colors = PackedColorArray([Color.TRANSPARENT, Color(1, 1, 1, 0.71), Color.TRANSPARENT])
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(2, 2)
	mesh = quad
	var smoke: ShaderMaterial = ShaderMaterial.new()
	smoke.shader = preload("res://src/vfx/barrel_smoke.gdshader")
	smoke.set_shader_parameter(&"tint", Color(0.14, 0.145, 0.15))
	material_override = smoke
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	emitting = true
	var fade: Tween = create_tween()
	fade.tween_interval(seconds)
	fade.tween_callback(set_emitting.bind(false))
	fade.tween_interval(lifetime)
	fade.tween_callback(queue_free)


func _process(_delta: float) -> void:
	if emitting:
		_follow_chest()


func _follow_chest() -> void:
	var victim: Node = get_parent()
	if victim is Enemy:
		global_position = (victim as Enemy).body.chest_position()
	elif victim is AttackDog:
		global_position = (victim as AttackDog).chest_position()
