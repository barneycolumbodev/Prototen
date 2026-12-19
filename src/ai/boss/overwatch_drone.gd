class_name OverwatchDrone
extends StaticBody3D
## Destroyable hardware. Follows the counsellor, ducking under low ceilings.
## Paint must be continuous for the full warning before each burst.

signal destroyed

const ROUND: WeaponData = preload("res://data/enemies/weapons/smg.tres")
var escort: Enemy
var health: float
var beam := TargetBeam.new()
var paint: float = 0.0
var shots: int = 0
var _remaining: int = 0
var _delay: float = 0.0
var _clock: float = 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	add_to_group(&"overwatch")
	health = escort.config.boss.drone_health
	collision_layer = Ballistics.LAYER_HITBOX
	collision_mask = 0
	set_meta(&"surface", &"armor_plate")
	set_meta(&"stops_rounds", true)
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.42, 0.52, 0.55)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	add_child(cs)
	FieldKit.fit(self, &"Overwatch")
	add_child(beam)
	escort.body.add_plate(self)
	position = Vector3.UP * 2.95


func on_ballistic_hit(hit: BallisticHit) -> void:
	if hit.shooter == escort or hit.result == BallisticHit.Result.RICOCHET:
		return
	hurt(hit.damage.amount)
	EventBus.target_hit.emit(&"armor", hit)


func hurt(amount: float) -> void:
	if health <= 0 or escort.boss.phase == BossBrain.Phase.INTRO:
		return
	health = maxf(0, health - amount)
	if health <= 0:
		disable()
		destroyed.emit()


func disable() -> void:
	health = 0.0
	collision_layer = 0
	hide()
	Fx._emit(&"sparks", global_position, Vector3.UP, FieldKit.BLUE, 15, 1.2)
	Sfx.play_at(&"gx4_zap", global_position)


func reset_lock() -> void:
	paint = 0.0
	_remaining = 0
	beam.hide()


func track(p: CharacterBody3D, delta: float) -> void:
	_clock += delta
	_delay -= delta
	var head: Vector3 = escort.body.head_position()
	var goal: Vector3 = head + Vector3(0.75 * sin(_clock * 1.6), 1.12 + 0.15 * sin(_clock * 2.6), 0)
	var space := get_world_3d().direct_space_state
	var roof: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(head, goal + Vector3.UP * 0.35, Ballistics.LAYER_WORLD))
	if not roof.is_empty():
		var ceiling: Vector3 = roof["position"]
		goal = ceiling - Vector3.UP * 0.35
	global_position = goal
	var target: Vector3 = Enemy.aim_point(p, 0.32)
	var dist: float = goal.distance_to(target)
	if dist > escort.config.sight_range or (p is Player and (p as Player).body.hidden_at(dist)) or not space.intersect_ray(
			PhysicsRayQueryParameters3D.create(goal, target, Ballistics.LAYER_WORLD | Ballistics.LAYER_PROPS)).is_empty():
		reset_lock()
		return
	look_at(target, Vector3.RIGHT if absf(goal.direction_to(target).y) > 0.99 else Vector3.UP, true)
	var muzzle: Vector3 = goal + global_basis.z * 0.48
	var cfg: EnemyConfig = escort.config
	if _remaining == 0:
		if _delay > 0.0:
			return
		if paint == 0:
			escort.squad.report_contact(escort, p.global_position)
		paint += delta
		beam.aim(muzzle, target, paint / cfg.boss.cannon_charge)
		if paint < cfg.boss.cannon_charge:
			return
		escort.squad.report_contact(escort, p.global_position)
		_remaining = cfg.burst_max
	else:
		beam.aim(muzzle, target, 1.0)
	if _delay <= 0.0:
		var dir: Vector3 = Ballistics.random_in_cone(muzzle.direction_to(target), cfg.aim_error_deg, _rng)
		Ballistics.fire(ROUND, muzzle, dir, escort, muzzle)
		Sfx.play_at(&"smg_shot" if Sfx.bank(&"enemy_smg_shot").is_empty() else &"enemy_smg_shot", muzzle)
		EventBus.shot_fired.emit(escort, muzzle, dir)
		shots += 1
		_remaining -= 1
		_delay = cfg.fire_interval
		if _remaining == 0:
			reset_lock()
			_delay = cfg.burst_pause
