class_name WaterSplash
extends RefCounted
## A man, or half a ton of machine, going into the sea.


static func at(parent: Node, where: Vector3, big: float = 1.0) -> void:
	Sfx.play_at(&"impact_water", where, 6.0, 0.1)
	var spray := CPUParticles3D.new()
	spray.emitting = false
	spray.one_shot = true
	spray.amount = 76
	spray.lifetime = 1.05
	spray.explosiveness = 0.94
	spray.direction = Vector3.UP
	spray.spread = 47.0
	spray.initial_velocity_min = 3.1 * big
	spray.initial_velocity_max = 8.8 * big
	spray.gravity = Vector3(1.6, -15, 1.4)
	spray.scale_amount_min = 0.35
	spray.scale_amount_max = 1.25
	var drop := SphereMesh.new()
	drop.radial_segments = 5
	drop.rings = 2
	drop.radius = 0.116
	drop.height = 0.41
	var foam := StandardMaterial3D.new()
	foam.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	foam.albedo_color = Color(0.78, 0.9, 1)
	drop.material = foam
	spray.mesh = drop
	spray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(spray)
	spray.global_position = where
	spray.finished.connect(spray.queue_free)
	spray.emitting = true
