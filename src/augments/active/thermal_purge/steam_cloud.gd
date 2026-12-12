class_name SteamCloud
extends MultiMeshInstance3D
## A single batch of camera-facing steam wisps. The world-space volume
## persists independently of the venting player and of visible effects.

const COUNT: int = 14
var radius: float
var lifetime: float
var _age: float = 0.0
var _material: ShaderMaterial


static func blocks(observer: Node, eye: Vector3, target: Vector3) -> bool:
	if not observer.get_tree().has_group(&"steam_clouds"):
		return false
	for n: Node in observer.get_tree().get_nodes_in_group(&"steam_clouds"):
		var cloud: SteamCloud = n as SteamCloud
		if cloud and not cloud.is_queued_for_deletion():
			var near: Vector3 = Geometry3D.get_closest_point_to_segment(cloud.global_position, eye, target)
			if near.distance_squared_to(cloud.global_position) < cloud.radius * cloud.radius:
				return true
	return false


func _ready() -> void:
	add_to_group(&"steam_clouds")
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE * radius * 1.55
	_material = ShaderMaterial.new()
	_material.shader = preload("res://src/augments/active/thermal_purge/steam.gdshader")
	quad.material = _material
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = quad
	multimesh.instance_count = COUNT if Fx.enabled else 0
	_place()


func _place() -> void:
	var t: float = _age / lifetime
	var spread: float = 1.0 - exp(-_age * 7.0)
	_material.set_shader_parameter(&"density", 0.34 * (1.0 - smoothstep(0.45, 1.0, t)))
	for i: int in multimesh.instance_count:
		var angle: float = i * 2.4 + t * (0.1 + 0.02 * i)
		var dist: float = sqrt((i + 1.0) / COUNT) * radius * spread
		var pos: Vector3 = Vector3(cos(angle) * dist, (i % 5) * 0.42 + t * 1.6 - 0.8, sin(angle) * dist)
		multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, pos))


func _physics_process(delta: float) -> void:
	_age += delta
	if _age >= lifetime:
		queue_free()
	else:
		_place()
