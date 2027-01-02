class_name HK12Ground
extends HK09Ground
## The heavy's charge and hammer. Slower than the spring drive, wider and
## harder: a sweep to back out of, a slam to jump.

## Where a piloted slam came down (HammerContact), for the shock round it.
var landing := Vector3.INF


func _init() -> void:
	cfg = preload("res://data/enemies/hk12_ground.tres")
	_blade = AugHit.weapon_named("HK-12 impact hammer")
	_drive = AugHit.weapon_named("HK-12 heavy chassis")


func support_throttle(_robot: HunterKiller) -> float:
	return 0.76


func gait_pace(robot: HunterKiller) -> float:
	return 1.0 if not (robot.rig as HK12).clip.is_empty() else super(robot)


func _epicentre(robot: HunterKiller) -> Vector3:
	if landing.is_finite():
		return landing
	var from := robot.global_position + Vector3.UP * 0.6
	var to := from + robot.global_basis.z * cfg.stomp_ahead
	var space := robot.get_world_3d().direct_space_state
	var wall := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, HunterKiller.COVER))
	if wall:
		var face: Vector3 = wall["position"]
		to = face - robot.global_basis.z * 0.2
	var floor_ray := PhysicsRayQueryParameters3D.create(to, to + Vector3.DOWN * 1.4, HunterKiller.COVER)
	var under := space.intersect_ray(floor_ray)
	if not under:
		return to + Vector3.DOWN * 0.6
	var at: Vector3 = under["position"]
	return at


func cleave(robot: HunterKiller) -> void:
	var hit := _sweep(robot, Blow.SAW)
	robot.impulse(1.0 if hit else 0.45)
	if hit:
		Sfx.play_at(&"hk12_smash", (robot.kit as HK12Armament).head(), 5.0)


func stomp(robot: HunterKiller, elapsed: float, delta: float) -> bool:
	if stomp_left <= 0.0:
		stomp_left = cfg.stomp_cooldown
	# A pilot's hammer is followed down to where it really lands (HammerContact).
	if (robot as HeavyDestroyer).blow == null and elapsed >= cfg.stomp_windup and elapsed - delta < cfg.stomp_windup and robot.is_on_floor():
		var at := _epicentre(robot) + Vector3.UP * 0.035
		if Fx.enabled:
			Fx.explosion_fx().shockwave(at, Vector3.UP, cfg.stomp_radius)
			Fx.blade_strike(at, Vector3.UP, robot.global_basis.z)
			Fx.debris(at + Vector3.UP * 0.1, Vector3.UP * 4.5, Color(0.34, 0.33, 0.31), 0.09, 9, 2.4)
		Sfx.play_at(&"hk12_slam", at, 6.0)
		robot.impulse(1.0)
		if is_instance_valid(robot.player):
			var gap := at.distance_to(robot.player.global_position)
			robot.player.add_shake(maxf(0.0, 1.0 - gap / (cfg.stomp_radius * 2.5)))
		EventBus.blast_heard.emit(robot, at, robot.config.command_radius)
		_sweep(robot, Blow.STOMP)
	return elapsed >= cfg.stomp_windup + cfg.stomp_recovery


## Nothing on this machine cuts. Everything it hits flies.
func _strike(robot: HunterKiller, target: Node3D, part: HitboxPart, blow: Blow, damage: float, push: Vector3) -> void:
	super(robot, target, part, Blow.RAM if blow == Blow.SAW else blow, damage, push)
