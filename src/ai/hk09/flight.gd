class_name HK09Flight
extends RefCounted
## The HK-09K brakes to paint a strike, accelerates across the sightline,
## then re-acquires once from the opposite pod before breaking away.

const State := HunterKiller.State
const SOLID := HunterKiller.COVER | Ballistics.LAYER_CLIP

var config: KestrelConfig = preload("res://data/enemies/kestrel.tres")
var robot: HunterKiller
var kit: KestrelRig
var pending: KestrelMissile
var _pod := 0
var _charge := 0.0
var _cooldown := 0.0
var _followup := false
var _side := 1.0
var _lost := 0.0
var _probe := 0.0
var _floor := -INF
var _roof := INF
var _tight := false
var _clock := 0.0
var _engine_wear: Dictionary[HitboxPart, float] = {}


func fit(hunter: HunterKiller) -> void:
	robot = hunter
	kit = KestrelRig.new(robot)
	robot._last_known = robot.global_position
	Sfx.play_at(&"jet_ignite", robot.global_position, 1.0)


func enter(state: HunterKiller.State) -> void:
	match state:
		State.HOVER:
			# Recovery rises to a walking pose. Clear it before resuming flight.
			if robot.motion_mode == CharacterBody3D.MOTION_MODE_GROUNDED:
				kit.sk.reset_bone_poses()
			robot.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
			_probe = 0.0
			Sfx.play_at(&"jet_ignite", robot.chest_position(), 2.0)
		State.STRAFE:
			Sfx.play_at(&"jet_ignite", robot.chest_position(), 2.0)
		State.STAGGER, State.DOWN, State.DEAD:
			_abort()
			kit.cut_power()
			if state == State.STAGGER:
				robot.velocity = robot._stagger
				Sfx.play_at(&"jet_sputter", robot.chest_position(), 3.0)
			elif state == State.DOWN:
				# Land upright for the squad's ripcord animation and floor test.
				robot.motion_mode = CharacterBody3D.MOTION_MODE_GROUNDED
				robot.rig.transform = Transform3D.IDENTITY
				_engine_wear.clear()
				_cooldown = 0.0
				_lost = 0.0
			else:
				robot.collision_mask = SOLID
				robot.velocity *= 0.47


func on_hit(part: HitboxPart, damage: float) -> void:
	var bone: String = part.get_meta(&"bone")
	if not bone.begins_with("Engine.") or robot.state == State.STAGGER:
		return
	_engine_wear[part] = _engine_wear.get(part, 0.0) + damage
	if _engine_wear[part] >= config.engine_interrupt_damage:
		_engine_wear[part] = 0.0
		robot._stagger = robot.velocity * 0.53
		robot._enter(State.STAGGER)


func _abort() -> void:
	if pending:
		pending.queue_free()
		pending = null
	_followup = false
	_charge = 0.0


func disengage() -> void:
	_abort()
	robot.velocity = Vector3.ZERO


func tick(delta: float, sight: bool) -> void:
	_clock += delta
	if robot.state == State.STAGGER:
		robot.velocity.y -= 19.0 * delta
		robot.move_and_slide()
		kit.update(delta, robot.to_global(Vector3(0, 1, 5)), -1, 0.0, true)
		if robot._time >= robot.config.stagger_seconds:
			robot._enter(State.HOVER)
		return

	_lost = 0.0 if sight else _lost + delta
	var target := robot._last_known
	var offset := (target - robot.global_position).slide(Vector3.UP)
	var dir := offset.normalized() if offset.length_squared() > 0.01 else robot.global_basis.z
	robot.rotation.y = rotate_toward(robot.rotation.y, atan2(dir.x, dir.z), 5.4 * delta)
	var can_lock := sight and robot.global_basis.z.dot(dir) > 0.78 \
			and robot.chest_position().distance_to(target) <= config.launcher.max_range
	_attack(delta, can_lock, dir)
	_fly(delta, target, dir, offset.length(), sight)
	var aim := pending.global_position if pending else target
	kit.update(delta, aim, _pod if pending else -1, _charge / config.launcher.charge_time, _tight)


func _attack(delta: float, can_lock: bool, dir: Vector3) -> void:
	_cooldown -= delta
	if robot.state == State.HOVER:
		if not pending and can_lock and _cooldown <= 0.0 and robot._time >= config.hover_seconds:
			if _paint():
				_cooldown = config.salvo_interval
			else:
				_cooldown = 0.3
		if pending and _charge >= config.launcher.charge_time * 0.7:
			# Pass on the side with the longest clear lane.
			var across := Vector3.UP.cross(dir)
			var start := robot.chest_position()
			_side = -_side
			if _span(start, across * _side * 14.0) < _span(start, -across * _side * 14.0):
				_side = -_side
			_followup = true
			robot._enter(State.STRAFE)
	elif robot.state == State.STRAFE:
		if _followup and not pending and robot._time >= config.launcher.fire_interval - config.launcher.charge_time * 0.7:
			_followup = false
			if can_lock:
				_paint()
		if robot._time >= config.pass_seconds and not pending:
			robot._enter(State.HOVER)

	if pending:
		_charge += delta
		pending.charge(_charge / config.launcher.charge_time)
		if _charge >= config.launcher.charge_time:
			if pending.launch(kit.pods[_pod]):
				kit.recoil(_pod)
			else:
				pending.queue_free()
			_pod = 1 - _pod
			pending = null
			_charge = 0.0


func _paint() -> bool:
	var p := robot.player
	var at := p.global_position + Vector3.UP * 0.7
	var lead := (p.velocity.slide(Vector3.UP) * config.lead_seconds).limit_length(2.5)
	if lead.length_squared() > 0.01 and robot.clear_path(at, at + lead):
		at += lead
	var query := PhysicsRayQueryParameters3D.create(at, at + Vector3.DOWN * 35.0, HunterKiller.COVER)
	var ground := robot.get_world_3d().direct_space_state.intersect_ray(query)
	if ground.is_empty():
		return false
	var point: Vector3 = ground["position"]
	var normal: Vector3 = ground["normal"]
	if normal.y < 0.5 or robot.chest_position().distance_to(point) < config.launcher.grenade.blast_radius:
		return false
	pending = KestrelMissile.new()
	pending.mark(robot, point, normal)
	return true


# Ray lengths, including invisible map bounds for flight but not for ordnance.
func _span(start: Vector3, ray: Vector3) -> float:
	var query := PhysicsRayQueryParameters3D.create(start, start + ray, SOLID)
	var hit := robot.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return INF
	var point: Vector3 = hit["position"]
	return start.distance_to(point)


func has_headroom() -> bool:
	return _roof - robot.global_position.y > 3.4 + config.loft


func _fly(delta: float, at: Vector3, dir: Vector3, distance: float, sight: bool) -> void:
	var pos := robot.global_position
	_probe -= delta
	if _probe <= 0.0:
		_probe = 0.09
		var center := pos + Vector3.UP * 1.4
		_floor = center.y - _span(center, Vector3.DOWN * 15.0)
		_roof = center.y + _span(center, Vector3.UP * 15.0)
		var span := robot.global_basis.x * 2.6
		var mount := pos + Vector3.UP * 2.3 + robot.velocity * 0.09
		_tight = _span(mount, span) < 2.6 or _span(mount, -span) < 2.6
	var flyby := robot.state == State.STRAFE
	var altitude := at.y + config.altitude + sin(_clock * 3.3) * 0.18
	var wish := Vector3.ZERO
	if flyby:
		var across := Vector3.UP.cross(dir) * _side
		wish = across * config.strafe_speed + dir * (distance - config.standoff) * 1.8
		wish = wish.limit_length(config.strafe_speed)
		altitude -= 1.65 * sin(PI * robot._time / config.pass_seconds)
	elif not sight:
		# Close on the last contact. Drop to door height and use the ground
		# route if a ceiling or full-height wall defeats the first climb.
		var approach := dir
		if _lost > 1.4:
			approach = robot._steer(at, delta)
			altitude = maxf(_floor, at.y) + 0.32
		wish = approach * minf(config.approach_speed, distance * 2.0)
	elif not pending:
		var gap := distance - config.standoff
		if absf(gap) > 1.7:
			wish = dir * clampf(gap * 2.0, -config.approach_speed, config.approach_speed)

	# Probe ahead of the braking distance. Reverse once on a blocked pass
	# and let the capsule slide on the real wall if it arrives first.
	if wish.length_squared() > 1.0:
		var ahead := wish.normalized()
		var reach := 0.9 + wish.length_squared() / (2.0 * config.acceleration)
		if _span(pos + Vector3.UP * 1.5, ahead * reach) < reach:
			if flyby:
				_side *= -1.0
				wish = -wish
			elif _lost <= 1.4:
				altitude += 3.0
				wish = Vector3.UP.cross(ahead) * _side * 4.0
	var clearance := 3.35 + (0.52 if flyby else 0.0)
	altitude = maxf(_floor + 0.06, minf(maxf(altitude, _floor + 0.24), _roof - clearance))
	wish.y = clampf((altitude - pos.y) * 3.8, -config.climb_speed, config.climb_speed)
	robot.velocity = robot.velocity.move_toward(wish + robot._shield_push, config.acceleration * delta)
	robot._shield_push = robot._shield_push.move_toward(Vector3.ZERO, 13.0 * delta)
	robot.move_and_slide()


func crash(delta: float) -> void:
	robot.velocity.y -= 24.0 * delta
	robot.move_and_slide()
	robot.rig.rotate_z(delta * 3.3 * _side)
	robot.rig.rotate_x(delta * 2.2)
	robot.rig.position = KestrelRig.HIP - robot.rig.basis * KestrelRig.HIP
	if robot.get_slide_collision_count() == 0 and robot._time < 3.0:
		return
	var point := robot.global_position
	if robot.get_slide_collision_count() > 0:
		point = robot.get_slide_collision(0).get_position()
	Fx.explosion(point, Vector3.UP, 1.65, false)
	Fx.debris(point, Vector3.UP * 5.0, Color(0.15, 0.18, 0.22), 0.12, 12, 7.0)
	Sfx.play_at(&"jet_land", point, 5.0)
	robot.rig.hide()
	robot.set_physics_process(false)
	# Keep the owner alive until the last missile has finished its flight.
	robot.get_tree().create_timer(3.0, false).timeout.connect(robot.queue_free)
