class_name ExecutionerGround
extends HK09Ground
## The hooded HK-09's legs under a pilot, and its right fist (docs/design.md
## §8.8j). On its own it walks and charges like any spring chassis.

var _fist := AugHit.weapon_named("HK-09 fist")
var _shoved: Dictionary[int, bool] = {}


func _init() -> void:
	cfg = preload("res://data/enemies/hk09_ground.tres")


func tick(robot: HunterKiller, delta: float) -> void:
	var kept := _stride
	super(robot, delta)
	# A stride goes on into a sprint, a saw or a stomp.
	if robot.piloted and robot.state != HunterKiller.State.STAGGER:
		_stride = kept


## Its momentum after something else moved it.
func carry(motion: Vector3) -> void:
	_stride = motion.slide(Vector3.UP)


## The stick is the view's, not the hull's: the hull may still be coming round.
func drive(robot: HunterKiller, move: Vector3, delta: float) -> Vector3:
	var p := (robot as Executioner).driver()
	if p == null:
		return super(robot, move, delta)
	var view := Basis.looking_at(p.direction, Vector3.UP, true)
	var want: Vector3
	if robot.state == HunterKiller.State.PURSUIT:
		# Flat out it still carves: the stick leans it up to a third across.
		var across := view.x.dot(p.move) * 0.38
		want = (view.z + view.x * across).normalized() * cfg.sprint_speed
	else:
		var local := view.inverse() * move.limit_length()
		local.x *= cfg.strafe_scale
		local.z *= cfg.reverse_scale if local.z < 0.0 else 1.0
		want = view * local * cfg.stride_speed * lerpf(1.0, (robot as Executioner).hood.sights_stride, p.sights)
	var rate := cfg.braking if want.dot(_stride) < _stride.length_squared() else cfg.acceleration
	_stride = _stride.move_toward(want, rate * delta)
	return _stride


func gait_pace(robot: HunterKiller) -> float:
	if not robot.piloted or robot.state == HunterKiller.State.STOMP or robot.rig.mode != HK09.Mode.SPRINT:
		return super(robot)
	var speed := robot.get_real_velocity().slide(Vector3.UP).length()
	return clampf(speed / robot.rig.paces[HK09.Mode.SPRINT], 0.5, 1.45)


# ------------------------------------------------------------------ the fist

## Whoever the punch would go and get: where he stands, or INF.
func reaching_for(robot: Executioner, way: Vector3) -> Vector3:
	var best := Vector3.INF
	var least := INF
	for target: Node3D in robot.get_tree().get_nodes_in_group(&"enemies"):
		var to := (target.global_position - robot.global_position).slide(Vector3.UP)
		var gap := to.length()
		if gap > robot.hood.punch_lunge or to.normalized().dot(way) < 0.80 \
				or absf(target.global_position.y - robot.global_position.y) > 1.6:
			continue
		var cost := gap + 4.0 * (1.0 - to.normalized().dot(way))
		if cost < least and robot.clear_path(robot.chest_position(), target.global_position + Vector3.UP * 1.1):
			least = cost
			best = target.global_position
	return best


func punch(robot: Executioner, p: ExecutionerPilot) -> void:
	var hood := robot.hood
	var way := p.direction
	var launch := way * hood.punch_push + Vector3.UP * (hood.punch_lift + maxf(0.0, p.pitch()) * hood.punch_push * 0.55)
	var landed := false
	var at := Vector3.ZERO
	for target: Node3D in robot.get_tree().get_nodes_in_group(&"enemies"):
		var to := target.global_position - robot.global_position
		var flat := to.slide(Vector3.UP)
		if flat.length() > hood.punch_reach or absf(to.y) > 1.6 \
				or (flat.length() > 0.5 and flat.normalized().dot(way) < cos(deg_to_rad(hood.punch_arc_deg * 0.5))):
			continue
		var part := _chest(target)
		if part == null or not robot.clear_path(robot.chest_position(), part.global_position):
			continue
		# Off to the side of it, he goes off to that side.
		var off := (way + flat.normalized() * 0.35).normalized() if flat.length() > 0.3 else way
		_shove(robot, target, part, _fist, hood.punch_damage, off * launch.slide(Vector3.UP).length() + Vector3.UP * launch.y, hood.punch_wall_damage)
		if target is HunterKiller:
			(target as HunterKiller).dropkick(way, 900.0, 9.0, 90.0)
		at = part.global_position
		landed = true
	if landed:
		if Fx.enabled:
			Fx.explosion_fx().wall_ring(at - way * 0.3, -way, 1.1)
		Sfx.play_ui(&"hk09_punch", 0.0, 0.04)
		TimeControl.hitstop(hood.punch_stop.x, hood.punch_stop.y)
	else:
		landed = _hit_wall(robot, p)
	p.punched(landed)


## A fist that size leaves something behind in a wall.
func _hit_wall(robot: Executioner, p: ExecutionerPilot) -> bool:
	var from := p.eye() + Vector3.DOWN * 0.25
	var ray := PhysicsRayQueryParameters3D.create(from, from + p.direction * robot.hood.punch_reach * 0.8, HunterKiller.COVER)
	var hit := robot.get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit:
		return false
	var at: Vector3 = hit["position"]
	var normal: Vector3 = hit["normal"]
	if Fx.enabled:
		Fx.blade_strike(at, normal, Vector3.UP)
		Fx.debris(at + normal * 0.1, normal * 3.0 + Vector3.UP, Color(0.42, 0.40, 0.37), 0.05, 8, 1.8)
	Sfx.play_at(&"impact_concrete", at, 4.0)
	Sfx.play_at(&"impact_metal", at, 1.0)
	return true


# ------------------------------------------------------------------ the quick step

func fresh() -> void:
	_shoved.clear()


## Nobody stands in the way of it. Each man goes once a step.
func barge(robot: Executioner, way: Vector3) -> void:
	for target: Node3D in robot.get_tree().get_nodes_in_group(&"enemies"):
		var to := target.global_position - robot.global_position
		var flat := to.slide(Vector3.UP)
		if flat.length() > 1.25 or absf(to.y) > 1.35 or flat.normalized().dot(way) < 0.35 or _shoved.has(target.get_instance_id()):
			continue
		var part := _chest(target)
		if part == null or target is HunterKiller:
			continue
		_shoved[target.get_instance_id()] = true
		var hood := robot.hood
		_shove(robot, target, part, _drive, hood.step_damage, (way + flat.normalized() * 0.5).normalized() * hood.step_push + Vector3.UP * hood.step_lift, cfg.wall_damage)
		robot.impulse(0.4)


func _shove(robot: Executioner, target: Node3D, part: HitboxPart, with: WeaponData, damage: float, push: Vector3, wall: float) -> void:
	var at := part.global_position
	var dir := push.normalized()
	AugHit.strike(part, with, robot, at - dir * 0.12, dir, damage, push.length(), damage, DamageInfo.Type.BLUNT)
	Sfx.play_at(&"impact_metal" if target is HunterKiller else &"impact_flesh", at, 3.0)
	if target is HunterKiller:
		(target as HunterKiller).shield_impact(dir, push.length())
	elif target is Enemy:
		var man := target as Enemy
		if not man.alive:
			man.body.fling_spin(push, Vector3.UP.cross(dir) * 7.0)
		elif not man.boss:
			man.launch(push, robot, 0.5, cfg.gravity, cfg.tumble_deg, cfg.stun_seconds, 0.0, push.length(), wall,
					robot.player.dropkick_config)
