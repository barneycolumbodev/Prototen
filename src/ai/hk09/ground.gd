class_name HK09Ground
extends RefCounted
## A single spring drive and close-combat envelope for either operator.
## Local +Z is the chest forward axis. The chassis owns yaw and collision.

enum Blow { RAM, SAW, STOMP }

var cfg: HK09GroundConfig = preload("res://data/enemies/hk09_ground.tres")
var stomp_left := 0.0
var _stride := Vector3.ZERO
var _run_up := 0.0
var _rammed: Dictionary[int, bool] = {}
var _blade := AugHit.weapon_named("HK-09 folding saw")
var _drive := AugHit.weapon_named("HK-09 spring drive")


func tick(robot: HunterKiller, delta: float) -> void:
	stomp_left = maxf(0.0, stomp_left - delta)
	if robot.state != HunterKiller.State.SUPPORT:
		_stride = Vector3.ZERO
	if robot.rig.mode != HK09.Mode.SPRINT or robot.state != HunterKiller.State.PURSUIT:
		_run_up = 0.0
		_rammed.clear()


## A deliberate range walk keeps the cannon level during fire support.
func support_throttle(robot: HunterKiller) -> float:
	return robot.rig.paces[HK09.Mode.WALK] / cfg.stride_speed


func drive(robot: HunterKiller, move: Vector3, delta: float) -> Vector3:
	var basis := robot.global_basis
	var local := basis.inverse() * move.limit_length()
	if robot.rig.mode == HK09.Mode.BRACE:
		return Vector3.ZERO
	if robot.rig.mode == HK09.Mode.SPRINT:
		return basis.z * maxf(0.0, local.z) * (cfg.sprint_speed if cfg.sprint_speed > 0.0 else robot.rig.paces[HK09.Mode.SPRINT])
	local.x *= cfg.strafe_scale
	local.z *= cfg.reverse_scale if local.z < 0.0 else 1.0
	var desired := basis * local * cfg.stride_speed
	var rate := cfg.braking if desired.dot(_stride) < _stride.length_squared() else cfg.acceleration
	_stride = _stride.move_toward(desired, rate * delta)
	return _stride


func gait_pace(robot: HunterKiller) -> float:
	var mode := robot.rig.mode
	if robot.state == HunterKiller.State.STOMP:
		# Vent just before the strike, then crossfade back to a planted stance.
		return 0.56 / cfg.stomp_windup if mode == HK09.Mode.BRACE else 0.2 / cfg.stomp_recovery
	if mode == HK09.Mode.BRACE or robot.state == HunterKiller.State.STAGGER:
		return 1.0
	var speed := robot.get_real_velocity().slide(Vector3.UP).length()
	if mode == HK09.Mode.WALK and speed > robot.rig.paces[mode]:
		# Split extra speed between cadence and the distance covered per step.
		return _extension(robot, speed)
	return minf(1.0, speed / robot.rig.paces[mode])


func _extension(robot: HunterKiller, speed: float) -> float:
	# A shield impact can skid the chassis faster than the legs can reach.
	return sqrt(maxf(1.0, minf(speed, cfg.stride_speed) / robot.rig.paces[HK09.Mode.WALK]))


## Layer longer steps over each fresh Walk frame. Move the spring bearings
## with two-link IK so the blade compression, toe and upper body stay keyed.
func pose(robot: HunterKiller) -> void:
	var sk := robot.kit.skeleton
	if robot.state == HunterKiller.State.STOMP and robot.rig.mode == HK09.Mode.BRACE:
		var t := robot._time / cfg.stomp_windup
		var lift := smoothstep(0.0, 0.56, t) * (1.0 - smoothstep(0.73, 1.0, t))
		var foot := sk.find_bone("Spring.R")
		var raised := sk.get_bone_global_pose(foot).origin + Vector3(-0.06, 0.39, 0.17) * lift
		LimbPose.reach(sk, foot, raised, Vector3(-0.3, 0, 1))
		return
	if robot.state != HunterKiller.State.SUPPORT or robot.rig.mode != HK09.Mode.WALK:
		return
	var local := robot.global_basis.inverse() * robot.get_real_velocity().slide(Vector3.UP)
	if local.length_squared() < 0.0001:
		return
	var length := _extension(robot, local.length())
	var step := local.normalized() * length - Vector3.BACK
	if step.is_zero_approx():
		return
	var drop := (length - 1.0) * cfg.stride_drop
	var pelvis := sk.find_bone("Pelvis")
	var hips := sk.get_bone_global_pose(pelvis)
	hips.origin.y -= drop
	sk.set_bone_global_pose(pelvis, hips)
	for side: int in [-1, 1]:
		var bearing := sk.find_bone("Spring.L" if side > 0 else "Spring.R")
		var at := sk.get_bone_global_pose(bearing).origin
		at += step * at.z + Vector3.UP * drop
		# Shorten the inside step to keep the spring blades apart.
		at.x = side * clampf(at.x * side, 0.1, 0.56)
		LimbPose.reach(sk, bearing, at, Vector3(side * 0.28, 0, 1))


func charging(robot: HunterKiller) -> bool:
	return robot.rig.mode == HK09.Mode.SPRINT and robot.is_on_floor() and _run_up >= cfg.ram_run_up


## Called after move_and_slide. A stalled chassis cannot store a ram by
## pushing on a wall. A collision can spend momentum from the preceding step.
func ram(robot: HunterKiller) -> bool:
	if robot.rig.mode != HK09.Mode.SPRINT or not robot.is_on_floor():
		_run_up = 0.0
		return false
	var forward := robot.global_basis.z
	var moving := robot.get_real_velocity().dot(forward) >= cfg.ram_min_speed
	if moving:
		_run_up += robot.get_position_delta().dot(forward)
	var hit := charging(robot) and _sweep(robot, Blow.RAM)
	if not moving:
		_run_up = 0.0
	if hit:
		robot.impulse(0.93)
		Sfx.play_at(&"hk09_run", robot.chest_position(), 4.0)
	return hit


func cleave(robot: HunterKiller) -> void:
	if _sweep(robot, Blow.SAW):
		robot.impulse(0.72)


func can_stomp(robot: HunterKiller) -> bool:
	return stomp_left <= 0.0 and robot.is_on_floor() and robot.operational() and \
			robot.state in [HunterKiller.State.SUPPORT, HunterKiller.State.PURSUIT]


func stomp(robot: HunterKiller, elapsed: float, delta: float) -> bool:
	if stomp_left <= 0.0:
		stomp_left = cfg.stomp_cooldown
	if elapsed >= cfg.stomp_windup and elapsed - delta < cfg.stomp_windup:
		robot.rig.walk()
		if robot.is_on_floor():
			var normal := robot.get_floor_normal()
			var at := robot.global_position + normal * 0.035
			if Fx.enabled:
				Fx.explosion_fx().shockwave(at, normal, cfg.stomp_radius)
				Fx.blade_strike(at, normal, robot.global_basis.z)
			Sfx.play_at(&"hk09_run", at, 5.0)
			Sfx.play_at(&"impact_concrete", at, 4.0)
			robot.impulse(1.0)
			EventBus.blast_heard.emit(robot, at, robot.config.command_radius)
			_sweep(robot, Blow.STOMP)
	return elapsed >= cfg.stomp_windup + cfg.stomp_recovery


## Where a stomp lands. It never reaches through a wall.
func _epicentre(robot: HunterKiller) -> Vector3:
	return robot.global_position


func _sweep(robot: HunterKiller, blow: Blow) -> bool:
	var hit := false
	var player := robot.player
	if not robot.hacked and is_instance_valid(player) and not player.dead and not player.piloting:
		hit = _contact(robot, player, blow)
	var group := &"enemies" if robot.hacked else &"hacked_hunters"
	for target: Node3D in robot.get_tree().get_nodes_in_group(group):
		if target is HunterKiller and (target as HunterKiller).hacked == robot.hacked:
			continue
		if _contact(robot, target, blow):
			hit = true
	return hit


func _contact(robot: HunterKiller, target: Node3D, blow: Blow) -> bool:
	var from := robot.global_position if blow != Blow.STOMP else _epicentre(robot)
	var offset := target.global_position - from
	var flat := offset.slide(Vector3.UP)
	var away := flat.normalized()
	var facing := robot.global_basis.z.dot(away)
	var height := cfg.stomp_height if blow == Blow.STOMP else 1.35
	if absf(offset.y) > height:
		return false
	var damage := robot.config.damage
	var push := robot.config.shove
	var lift := 0.0
	match blow:
		Blow.RAM:
			if facing < 0.65 or flat.length() > robot.contact_range() or _rammed.has(target.get_instance_id()):
				return false
			damage = cfg.ram_damage
			push = cfg.ram_push
			lift = cfg.ram_lift
		Blow.SAW:
			if facing < cos(deg_to_rad(cfg.saw_arc_deg * 0.5)) or flat.length() > robot.config.reach:
				return false
		Blow.STOMP:
			if flat.length() > cfg.stomp_radius:
				return false
			var force := 1.0 - 0.65 * smoothstep(0.0, cfg.stomp_radius, flat.length())
			damage = cfg.stomp_damage * force
			push = cfg.stomp_push * force
			lift = cfg.stomp_lift * force

	damage *= robot.damage_scale()
	var part := _chest(target)
	if not part and target != robot.player:
		return false
	var at := part.global_position if part else robot.player.camera().global_position
	var origin := robot.chest_position()
	if blow == Blow.STOMP:
		origin = from + Vector3.UP * 0.28
	if not robot.clear_path(origin, at):
		return false
	if blow == Blow.RAM:
		_rammed[target.get_instance_id()] = true
	if target == robot.player:
		var player := robot.player
		if player.on_melee_hit(robot, damage, away, push) > 0.0 and not player.dead:
			if lift > 0.0:
				player.velocity.y = maxf(player.velocity.y, lift)
	else:
		_strike(robot, target, part, blow, damage, away * push + Vector3.UP * lift)
	return true


func _chest(target: Node3D) -> HitboxPart:
	if target is Enemy:
		return (target as Enemy).parts.get(&"chest")
	if target is HunterKiller:
		var other := target as HunterKiller
		return other.chest if other.operational() else null
	if target is AttackDog:
		return (target as AttackDog).part(&"chest")
	if target is TargetDummy:
		return (target as TargetDummy).parts.get(&"chest")
	return null


func _strike(robot: HunterKiller, target: Node3D, part: HitboxPart, blow: Blow, damage: float, push: Vector3) -> void:
	var cut := blow == Blow.SAW
	var kind := DamageInfo.Type.BLADE if cut else DamageInfo.Type.BLUNT
	var at := part.global_position
	var dir := push.normalized()
	AugHit.strike(part, _blade if cut else _drive, robot, at - dir * 0.12, dir, damage,
			push.length(), cfg.saw_energy_j if cut else damage, kind, cut)
	if target is HunterKiller:
		(target as HunterKiller).shield_impact(dir, push.length())
		Sfx.play_at(&"impact_metal", at, 3.0)
	elif target is Enemy:
		var man := target as Enemy
		if cut:
			man.knock_back(push, robot, 0.0, 0.3)
		elif not man.alive:
			man.body.fling_spin(push, Vector3.UP.cross(dir) * 3.6)
		elif not man.boss:
			man.launch(push, robot, 0.4, cfg.gravity, cfg.tumble_deg, cfg.stun_seconds,
					0.0, push.length(), cfg.wall_damage)
		Sfx.play_at(&"impact_flesh", at, 3.0)
