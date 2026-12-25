class_name HK09Flight
extends RefCounted
## HK-09F. The pilot and the autopilot supply commands to the same lift frame.
## The chassis moves the capsule and reports contact after move_and_slide.

const FRAME := preload("res://assets/characters/hk09/lift_frame.glb")
const CFG: HK09FlightConfig = preload("res://data/enemies/hk09f.tres")
const HEADROOM := 2.75
const OBSTACLES := HunterKiller.COVER | Ballistics.LAYER_CLIP

var diving := false
var altitude := 0.0
var salvo_left := 0.0
var _salvo_at := Vector3.INF
var _salvo_forward := Vector3.ZERO
var _rocket := 0
var _next_rocket := 0.0
var _friendly: WeaponData
var _hostile: WeaponData
var _rocket_mark: MeshInstance3D
var _landing_mark: MeshInstance3D
var _follow_up := false
var _dive_from := 0.0
var _dive_start := 0.0
var _dive_span := 0.0
var _dive_velocity := Vector3.ZERO
var _dive_accel := 0.0
var _edge_ray := PhysicsRayQueryParameters3D.new()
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
	_edge_ray.collision_mask = OBSTACLES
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
	for cue: StringName in [&"jet_dive", &"jet_land", &"bolter_ignite", &"bolt_burst"]:
		Sfx.bank(cue)


func launch() -> void:
	_clock = 0.0
	_repath = 0.0
	_avoid_time = 0.0
	_path.clear()
	_drop_at = INF
	_follow_up = false
	diving = false
	_side = -_side
	_speed = Vector3.ZERO
	if _engine.stream:
		_engine.play()


func cut_power() -> void:
	diving = false
	altitude = 0.0
	_salvo_at = Vector3.INF
	if _rocket == 0 and is_instance_valid(_rocket_mark):
		_rocket_mark.queue_free()
	if is_instance_valid(_landing_mark):
		_landing_mark.queue_free()
	_engine.stop()
	for flame: MeshInstance3D in _exhausts:
		flame.hide()
	for pod: Node3D in _pods:
		pod.rotation.x = 0.0


func fired() -> void:
	_follow_up = true
	_drop_at = _clock + CFG.dive_after_shot


## The pods reload on the ground too. Losing thrust cancels unlaunched
## rockets, but never shortens the reload or deletes rounds in the air.
func tick(robot: HunterKiller, delta: float) -> void:
	salvo_left = maxf(0.0, salvo_left - delta)
	if robot.state != HunterKiller.State.FLIGHT:
		return
	_clock += delta
	if not _salvo_at.is_finite():
		return
	_next_rocket -= delta
	if _next_rocket <= 0.0:
		_fire_rocket(robot)
		_rocket += 1
		_next_rocket += CFG.launcher.fire_interval
		if _rocket >= CFG.pattern.size():
			_salvo_at = Vector3.INF


## A fixed footprint. Sidestepping the mark, swapping or getting behind
## cover beats the whole salvo, even if the HK turns during the ripple.
func _salvo(robot: HunterKiller, aim: Vector3) -> void:
	if salvo_left > 0.0 or not aim.is_finite() or diving:
		return
	_salvo_at = aim
	_salvo_forward = (aim - robot.global_position).slide(Vector3.UP).normalized()
	if _salvo_forward.is_zero_approx():
		_salvo_forward = robot.global_basis.z
	salvo_left = CFG.reload_seconds * (CFG.pilot_reload if robot.piloted else 1.0)
	_next_rocket = CFG.launcher.charge_time
	_rocket = 0
	Sfx.play_at(&"hk09_load", robot.chest_position(), 2.0)
	if not robot.hacked:
		_next_rocket += CFG.warning_seconds
		var seconds := _next_rocket + CFG.pattern.size() * CFG.launcher.fire_interval
		seconds += aim.distance_to(robot.chest_position()) / CFG.launcher.bolt.launch_speed
		_rocket_mark = GrenadierLob.mark(robot.get_parent(), aim, CFG.launcher.bolt.warhead.blast_radius, seconds)


func _fire_rocket(robot: HunterKiller) -> void:
	var weapon := CFG.launcher
	if robot.hacked:
		# A separate nested warhead keeps already airborne rounds on the
		# side that launched them, even if the next unit is hostile.
		if _friendly == null:
			_friendly = weapon.duplicate(true) as WeaponData
			_friendly.bolt.warhead.self_blast_scale = 0.0
		weapon = _friendly
	else:
		if _hostile == null:
			_hostile = weapon.duplicate(true) as WeaponData
			_hostile.bolt.body_damage *= robot.damage_scale()
			_hostile.bolt.warhead.blast_damage *= robot.damage_scale()
		weapon = _hostile
	var muzzle := _pods[_rocket % _pods.size()].to_global(weapon.muzzle_point)
	if not robot.clear_path(robot.chest_position(), muzzle):
		return
	var target := _salvo_at
	var offset := CFG.pattern[_rocket]
	if offset != Vector2.ZERO:
		target += _salvo_forward.cross(Vector3.UP) * offset.x + _salvo_forward * offset.y
		target = GrenadierLob.ground(robot.get_world_3d().direct_space_state, target)
	var dir := muzzle.direction_to(target)
	if dir.is_zero_approx():
		return
	BoltRounds.get_for(robot).launch(weapon, muzzle, dir, robot)
	Fx.muzzle_flash(Transform3D(Basis(Quaternion(Vector3.RIGHT, dir)), muzzle), weapon)
	Sfx.play_at(&"bolter_ignite", muzzle, 3.0)
	EventBus.shot_fired.emit(robot, muzzle, dir)
	if robot.piloted:
		robot.impulse(weapon.shot_shake)


## Vector the pods toward one committed point. Stop a chassis length
## short of a standing target, so the springs can hit the floor beside it.
func _dive(robot: HunterKiller, aim: Vector3) -> void:
	diving = true
	_dive_start = _clock
	_dive_from = robot.global_position.y
	var offset := (aim - robot.global_position).slide(Vector3.UP)
	var reach := maxf(0.0, offset.length() - HunterKiller.CONTACT)
	_dive_span = clampf(maxf(reach, altitude) / CFG.dive_speed, CFG.dive_seconds.x, CFG.dive_seconds.y)
	_dive_velocity = offset.normalized() * minf(reach / _dive_span, CFG.dive_speed)
	_dive_accel = 2.0 * altitude / (_dive_span * _dive_span)
	Sfx.play_at(&"jet_dive", robot.chest_position(), 4.0)
	if not robot.hacked and altitude >= CFG.minimum_drop:
		var end := robot.global_position + _dive_velocity * _dive_span
		var mark := _surface(robot.get_world_3d().direct_space_state, end, end + Vector3.DOWN * (altitude + HEADROOM))
		_landing_mark = GrenadierLob.mark(robot.get_parent(), mark, CFG.impact_radius, _dive_span,
				Color(1.0, 0.55, 0.1, 0.85))


func _plunge(robot: HunterKiller, delta: float) -> Vector3:
	var elapsed := _clock - _dive_start
	var horizontal := _dive_velocity * clampf((_dive_span - elapsed) / delta, 0.0, 1.0)
	var fall := clampf((elapsed + delta * 0.5) * _dive_accel, 2.5, CFG.dive_speed)
	return _travel(robot, horizontal, -fall, delta)


func land(robot: HunterKiller) -> void:
	if not diving or not robot.is_on_floor():
		return
	diving = false
	var at := robot.global_position
	Sfx.play_at(&"jet_land", at, 3.0)
	if _dive_from - at.y < CFG.minimum_drop:
		return
	var scale := 0.0 if robot.hacked else CFG.impact_player_scale
	Explosion.detonate(robot, at + Vector3.UP * 0.18, CFG.impact_radius, CFG.impact_damage * robot.damage_scale(),
			robot, CFG.launcher, scale, true, robot)
	if robot.piloted:
		robot.impulse(1.0)
	elif is_instance_valid(robot.player):
		var distance := at.distance_to(robot.player.global_position)
		robot.player.add_shake(maxf(0.0, 1.0 - distance / (CFG.impact_radius * 2.0)))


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


func _ground(robot: HunterKiller) -> Vector3:
	var at := robot.global_position
	var space := robot.get_world_3d().direct_space_state
	var below := _surface(space, at + Vector3.UP * 0.35, at + Vector3.DOWN * (CFG.ceiling + HEADROOM))
	altitude = maxf(0.0, at.y - below.y)
	return below


## People-height clip walls rim the water in Chinatown. Check under the
## next step too, so a high pass or a dive cannot strand the unit offshore.
func _travel(robot: HunterKiller, horizontal: Vector3, vertical: float, delta: float) -> Vector3:
	var step := horizontal * delta
	if not step.is_zero_approx():
		var space := robot.get_world_3d().direct_space_state
		# The narrowest clip is 20 cm across.
		var samples := ceili(step.length() / 0.19)
		for i: int in samples:
			_edge_ray.from = robot.global_position + Vector3.UP * 0.35 + step * (float(i + 1) / samples)
			_edge_ray.to = _edge_ray.from + Vector3.DOWN * CFG.ceiling * 2.0
			var hit := space.intersect_ray(_edge_ray)
			var collider: Object = hit.get("collider")
			var body := collider as CollisionObject3D
			if hit.is_empty() or (body and body.collision_layer == Ballistics.LAYER_CLIP):
				_speed = Vector3.ZERO
				return Vector3.UP * vertical
	return horizontal + Vector3.UP * vertical


## Preserve momentum across turns. Reverse thrust arrests a skid faster
## than the turbines build speed, and contact sheds the blocked component.
func _thrust(robot: HunterKiller, horizontal: Vector3, vertical: float, delta: float) -> Vector3:
	if robot.is_on_wall():
		_speed = robot.velocity.slide(Vector3.UP)
	var braking := _speed.dot(horizontal) < _speed.length_squared()
	var rate := CFG.braking if braking else CFG.acceleration
	_speed = _speed.move_toward(horizontal.limit_length(CFG.speed), delta * rate)
	var ahead := robot.global_position + _speed * 0.15
	var roof := _surface(robot.get_world_3d().direct_space_state, ahead + Vector3.UP, ahead + Vector3.UP * 9.0)
	# Leave room for this tick's travel plus the braking distance.
	var clearance := minf(CFG.ceiling - altitude, roof.y - ahead.y - HEADROOM)
	var step := CFG.climb_acceleration * delta
	var permitted := sqrt(step * step + 2.0 * CFG.climb_acceleration * maxf(clearance, 0.0)) - step
	if clearance < 0.0:
		permitted = clearance * 3.8
	var lift := clampf(minf(vertical, permitted), -CFG.climb_speed, CFG.climb_speed)
	return _travel(robot, _speed, move_toward(robot.velocity.y, lift, step), delta)


func pilot(robot: HunterKiller, move: Vector3, lift: float, dive: bool, salvo: bool, aim: Vector3,
		delta: float) -> Vector3:
	_ground(robot)
	if salvo:
		_salvo(robot, aim)
	if dive and not diving and aim.is_finite():
		_dive(robot, aim)
	if diving:
		return _plunge(robot, delta)
	if _clock < CFG.takeoff_seconds and lift >= 0.0 and altitude < CFG.minimum_drop:
		lift = 1.0
	return _thrust(robot, move.slide(Vector3.UP) * CFG.speed, lift * CFG.climb_speed, delta)


func steer(robot: HunterKiller, goal: Vector3, sight: bool, delta: float) -> Vector3:
	var below := _ground(robot)
	var at := robot.global_position
	var offset := (goal - at).slide(Vector3.UP)
	var distance := offset.length()
	var forward := offset.normalized()
	if _follow_up:
		_follow_up = false
		if sight and distance >= CFG.dive_inside:
			_salvo(robot, GrenadierLob.ground(robot.get_world_3d().direct_space_state, goal))
	if not diving and (_clock > _drop_at or _clock > CFG.air_seconds or (sight and distance < CFG.dive_inside)):
		_dive(robot, goal if sight else at)
	if diving:
		return _plunge(robot, delta)
	var horizontal: Vector3
	var climb := CFG.cruise_height + 0.2 * sin(2.7 * _clock)
	if not sight:
		horizontal = _course(robot.nav.get_navigation_map(), below, goal, delta) * CFG.route_speed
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
	else:
		_repath = 0.0
		var strafe := forward.cross(Vector3.UP) * _side * CFG.strafe_speed
		if robot.is_on_wall():
			_side = -_side
		horizontal = forward * clampf((distance - CFG.standoff) * 1.8, -2.5, CFG.speed) + strafe
		if not robot.clear_path(robot.chest_position() + horizontal * 0.24, goal + Vector3.UP * 1.4):
			horizontal = Vector3.ZERO
	var vertical := clampf((climb - altitude) * 3.8, -CFG.climb_speed, CFG.climb_speed)
	if sight and vertical > 0.0:
		# Keep a shot through an opening instead of climbing past the lintel.
		var predicted := robot.chest_position() + Vector3.UP * vertical * 0.32
		if not robot.clear_path(predicted, goal + Vector3.UP * 1.45):
			vertical = 0.0
	return _thrust(robot, horizontal, vertical, delta)


## Pose from the same neutral frame each tick, then layer cannon IK over it.
func pose(rig: HK09, local_speed: Vector3) -> void:
	var sk := rig._skeleton
	for i: int in _neutral.size():
		sk.set_bone_pose(i, _neutral[i])
	var pitch := clampf(local_speed.z * 0.042, -0.12, 0.48)
	var roll := clampf(-local_speed.x * 0.041, -0.5, 0.5)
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
		if diving:
			_pods[i].rotation.x += smoothstep(0.0, _dive_span, _clock - _dive_start) * 1.15
			thrust = 1.55
		var flame := _exhausts[i]
		flame.show()
		flame.scale.y = thrust
		flame.position.y = -0.478 - 0.675 * thrust
	var load_factor := local_speed.slide(Vector3.UP).length() / CFG.speed
	_engine.volume_db = -1.0 if diving else -7.0 + local_speed.y * 0.48 + load_factor * 2.5
	var frequency := 1.16 if diving else 0.71 + local_speed.y * 0.018 + load_factor * 0.17
	_engine.pitch_scale = Sfx.world_pitch(0.0) * frequency
