class_name HK09Flight
extends RefCounted
## HK-09F. Follow the walkable route below cover, then climb out for an
## oblique rail shot. The shared chassis handles collision and landing.

const FRAME := preload("res://assets/characters/hk09/lift_frame.glb")
const HEADROOM := 2.75
const CRUISE := 3.8
const SPEED := 9.0
const OBSTACLES := HunterKiller.COVER | Ballistics.LAYER_CLIP

var diving := false
var _engine := AudioStreamPlayer3D.new()
var _pods: Array[Node3D] = []
var _exhausts: Array[MeshInstance3D] = []
var _path := PackedVector3Array()
var _waypoint := 0
var _repath := 0.0
var _side := 1.0
var _clock := 0.0
var _drop_at := INF
var _speed := Vector3.ZERO
var _avoid := Vector3.ZERO
var _avoid_time := 0.0
var _neutral: Array[Transform3D] = []


func _init(chest: HitboxPart, sk: Skeleton3D) -> void:
	for i: int in sk.get_bone_count():
		_neutral.append(sk.get_bone_pose(i).orthonormalized())
	var frame := FRAME.instantiate() as Node3D
	chest.add_child(frame)
	frame.position.y = -0.2
	for mesh: MeshInstance3D in frame.find_children("*", "MeshInstance3D", true, false):
		(mesh.get_active_material(0) as StandardMaterial3D).vertex_color_use_as_albedo = true
	for side: String in ["L", "R"]:
		var pod := frame.find_child("Vector" + side, true, false) as Node3D
		_pods.append(pod)
		var cone := CylinderMesh.new()
		cone.top_radius = 0.106
		cone.bottom_radius = 0.018
		cone.height = 1.35
		cone.radial_segments = 12
		cone.rings = 1
		cone.cap_bottom = false
		cone.cap_top = false
		var flame := MeshInstance3D.new()
		flame.mesh = cone
		flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var burn := ShaderMaterial.new()
		burn.shader = JetHardware.FLAME_SHADER
		burn.set_shader_parameter(&"seed", float(_pods.size()))
		flame.material_override = burn
		pod.add_child(flame)
		flame.hide()
		_exhausts.append(flame)
	_engine.bus = &"SFX"
	_engine.unit_size = 10.0
	_engine.max_distance = 70.0
	var loop := Sfx.bank(&"jet_thrust")
	if not loop.is_empty():
		_engine.stream = loop[0]
	chest.add_child(_engine)


func launch() -> void:
	_clock = 0.0
	_repath = 0.0
	_avoid_time = 0.0
	_path.clear()
	_drop_at = INF
	diving = false
	_side = -_side
	_speed = Vector3.ZERO
	if _engine.stream:
		_engine.play()


func cut_power() -> void:
	_engine.stop()
	for flame: MeshInstance3D in _exhausts:
		flame.hide()
	for pod: Node3D in _pods:
		pod.rotation.x = 0.0


func fired() -> void:
	_drop_at = _clock + 0.85


## The floor path navigates around high walls and through the hotel entrance.
## Compare horizontal distances so the path can advance while we're aloft.
func _course(map: RID, floor_at: Vector3, goal: Vector3, delta: float) -> Vector3:
	_repath -= delta
	if _repath <= 0.0 and map.is_valid() and NavigationServer3D.map_get_iteration_id(map) > 0:
		_repath = 0.42
		_path = NavigationServer3D.map_get_path(map, floor_at, goal, true)
		_waypoint = 1
	while _waypoint < _path.size():
		var offset := (_path[_waypoint] - floor_at).slide(Vector3.UP)
		if offset.length_squared() > 0.16:
			return offset.normalized()
		_waypoint += 1
	return (goal - floor_at).slide(Vector3.UP).normalized()


func _surface(space: PhysicsDirectSpaceState3D, start: Vector3, end: Vector3) -> Vector3:
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(start, end, OBSTACLES))
	return hit.get("position", end)


func steer(robot: HunterKiller, goal: Vector3, sight: bool, delta: float) -> Vector3:
	_clock += delta
	var at := robot.global_position
	var space := robot.get_world_3d().direct_space_state
	var below := _surface(space, at + Vector3.UP * 0.35, at + Vector3.DOWN * 18.0)
	var offset := (goal - at).slide(Vector3.UP)
	var distance := offset.length()
	var forward := offset.normalized()
	if _clock > _drop_at or _clock > 12.0 or (sight and distance < 4.0):
		diving = true
	var horizontal: Vector3
	var climb := CRUISE + 0.2 * sin(2.7 * _clock)
	if not sight:
		horizontal = _course(robot.nav.get_navigation_map(), below, goal, delta) * SPEED
		# The ground route can run under a leaning tree or a projecting eave.
		# Strafe clear of it before requesting a fresh route.
		if _avoid_time <= 0.0 and robot.is_on_wall() and robot.get_real_velocity().slide(Vector3.UP).length_squared() < 4.0:
			_avoid = horizontal.cross(Vector3.UP) * _side
			_avoid_time = 0.32
			_side = -_side
		if _avoid_time > 0.0:
			horizontal = _avoid
			_avoid_time -= delta
			_repath = 0.0
		# Clear low obstacles when there is an open firing lane over them.
		if not robot.clear_path(below + Vector3.UP * (climb + 1.8), goal + Vector3.UP * 1.4):
			climb = 0.32
	elif diving:
		horizontal = forward * clampf((distance - 1.05) * 3.0, 0.0, SPEED * 1.4)
	else:
		_repath = 0.0
		var strafe := forward.cross(Vector3.UP) * _side * 3.1
		if robot.is_on_wall():
			_side = -_side
		horizontal = forward * clampf((distance - 11.0) * 1.8, -2.5, SPEED) + strafe
		if not robot.clear_path(robot.chest_position() + horizontal * 0.24, goal + Vector3.UP * 1.4):
			horizontal = Vector3.ZERO
	var ahead := at + horizontal * 0.15
	var roof := _surface(space, ahead + Vector3.UP, ahead + Vector3.UP * 9.0)
	var height := minf(below.y + climb, roof.y - HEADROOM)
	var vertical := clampf((height - at.y) * 3.8, -6.0, 6.0)
	if diving:
		vertical = -clampf((at.y - below.y) * 3.0, 2.5, 9.0)
	elif sight and vertical > 0.0:
		# Keep a shot through an opening instead of climbing past the lintel.
		var predicted := robot.chest_position() + Vector3.UP * vertical * 0.32
		if not robot.clear_path(predicted, goal + Vector3.UP * 1.45):
			vertical = 0.0
	_speed = _speed.move_toward(horizontal, delta * (26.0 if sight else 64.0))
	return _speed + Vector3.UP * move_toward(robot.velocity.y, vertical, 22.0 * delta)


## Pose from the same neutral frame each tick, then layer cannon IK over it.
func pose(rig: HK09, local_speed: Vector3) -> void:
	var sk := rig._skeleton
	for i: int in _neutral.size():
		sk.set_bone_pose(i, _neutral[i])
	var pitch := clampf(local_speed.z * 0.042, -0.12, 0.48)
	var roll := -local_speed.x * 0.041
	var hip := sk.find_bone("Pelvis")
	var root := sk.get_bone_global_pose(hip)
	root.basis = Basis(Vector3.BACK, roll) * Basis(Vector3.RIGHT, pitch) * root.basis
	sk.set_bone_global_pose(hip, root)
	rig._pitch("Cervical", 0.22 - pitch * 0.65)
	for i in 2:
		var side := ".L" if i == 0 else ".R"
		var sign_x := 1.0 if i == 0 else -1.0
		var thigh := sk.get_bone_global_pose(sk.find_bone("Thigh" + side)).origin
		var tuck := 0.09 * sign_x + 0.03 * sin(_clock * 2.8 + i)
		var foot := thigh + Vector3(sign_x * 0.12, -0.61 + tuck, -0.22 - pitch + tuck)
		LimbPose.reach(sk, sk.find_bone("Spring" + side), foot, Vector3(0.25 * sign_x, 0, 1))
		rig._pitch("Spring" + side, 0.46 + pitch)
		var thrust := clampf(1.0 + local_speed.y * 0.068 + roll * sign_x, 0.48, 1.45)
		_pods[i].rotation.x = pitch * 0.32 + sign_x * roll * 0.5
		var flame := _exhausts[i]
		flame.show()
		flame.scale.y = thrust
		flame.position.y = -0.478 - 0.675 * thrust
	_engine.volume_db = -7.0 + local_speed.y * 0.48
	_engine.pitch_scale = Sfx.world_pitch(0.0) * (0.71 + local_speed.y * 0.018)
