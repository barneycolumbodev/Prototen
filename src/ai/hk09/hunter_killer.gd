class_name HunterKiller
extends CharacterBody3D
## Combat wrapper for the baseline spring chassis. No human morale, carry,
## dismemberment or launch states. The combatant owns the rig's travel clock.

signal died

enum State { SUPPORT, PURSUIT, CUT, STRUGGLE, STAGGER, DOWN, RESTART, DEAD, FLIGHT }

const RIG := preload("res://src/ai/hk09/hk09.tscn")
const ROLE := "hk09"
const AIR_ROLE := "hk09f"
const COVER := Ballistics.LAYER_WORLD | Ballistics.LAYER_PROPS
const CONTACT := 1.14

@export var config: HunterConfig = preload("res://data/enemies/hk09.tres")
var player: Player
var squad: Squad
var rig: HK09
var kit: HK09Armament
var flight: HK09Flight
var nav := NavigationAgent3D.new()
var state := State.SUPPORT
var alive := true
var health: float
var restarted := false
var ripcord: HK09Ripcord
var _shutdown_hit: BallisticHit
var _since_hit := 0.0
var _shield_push := Vector3.ZERO
var hitboxes: Array[HitboxPart] = []
var _time := 0.0
var _orders := 0.0
var _repath := 0.0
var _last_known := Vector3.INF
var _charge := 0.0
var _cooldown := 0.0
var _lock := Vector3.INF
var _committed := false
var _displaced_tick := -1
var _stagger := Vector3.ZERO
var _pressure := 0.0
var _eye: HitboxPart
var chest: HitboxPart


static func spawn(level: Node3D, team: Squad, at: Vector3, role := ROLE) -> HunterKiller:
	var robot := HunterKiller.new()
	robot.player = team.player()
	robot.squad = team
	level.add_child(robot)
	robot.global_position = at
	var offset := robot.player.global_position - at
	robot.rotation.y = atan2(offset.x, offset.z)
	if role == AIR_ROLE:
		robot.fit_turbines()
	return robot


func fit_turbines() -> void:
	flight = HK09Flight.new(chest, kit.skeleton)
	for side: int in [-1, 1]:
		_zone("Thorax", Vector3(side * 0.598, 0.28, -0.355), Vector3(0.30, 0.77, 0.33))
	_enter(State.FLIGHT)


func _ready() -> void:
	health = config.health
	add_to_group(&"enemies")
	add_to_group(&"hunters")
	add_to_group(&"aim_assist_targets")
	collision_layer = Ballistics.LAYER_ENEMY
	collision_mask = COVER | Ballistics.LAYER_CLIP | Ballistics.LAYER_ENEMY | Ballistics.LAYER_PLAYER
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.41
	capsule.height = 2.38
	var shape := CollisionShape3D.new()
	shape.name = "Capsule"
	shape.shape = capsule
	shape.position.y = capsule.height * 0.5
	add_child(shape)
	floor_snap_length = 0.38
	nav.path_desired_distance = 0.55
	nav.target_desired_distance = 0.8
	nav.radius = capsule.radius
	add_child(nav)
	rig = RIG.instantiate() as HK09
	add_child(rig)
	rig.set_physics_process(false)
	kit = HK09Armament.new(rig._skeleton)
	_eye = _zone("Scanner", Vector3(0, 0.04, 0.04), Vector3(0.29, 0.35, 0.33))
	chest = _zone("Thorax", Vector3(0, 0.20, 0), Vector3(0.64, 0.5, 0.39))
	_zone("Pelvis", Vector3(0, 0.09, 0), Vector3(0.38, 0.51, 0.28))
	for side: String in [".L", ".R"]:
		_zone("Biceps" + side, Vector3(0, -0.21, 0), Vector3(0.21, 0.56, 0.22))
		_zone("Forearm" + side, Vector3(0, -0.26, 0.05), Vector3(0.2, 0.55, 0.24))
		_zone("Thigh" + side, Vector3(0, -0.30, 0), Vector3(0.21, 0.62, 0.22))
		_zone("Shin" + side, Vector3(0, -0.20, 0), Vector3(0.18, 0.46, 0.24))
	for cue: StringName in [&"hk09_coil", &"hk09_cannon", &"hk09_saw", &"hk09_order", &"hk09_ripcord"]:
		Sfx.bank(cue)


func _zone(bone: String, center: Vector3, size: Vector3) -> HitboxPart:
	var sk := kit.skeleton
	var mount := BoneAttachment3D.new()
	sk.add_child(mount)
	mount.bone_name = bone
	var part := HitboxPart.new()
	part.target = self
	part.collision_layer = Ballistics.LAYER_HITBOX
	part.collision_mask = 0
	part.set_meta(&"bone", bone)
	part.set_meta(&"zone", &"head" if bone == "Scanner" else &"armor")
	part.set_meta(&"surface", &"armor_plate")
	part.set_meta(&"stops_rounds", true)
	var rest := sk.get_bone_global_rest(mount.bone_idx)
	part.transform = Transform3D(rest.basis.inverse(), rest.basis.inverse() * center)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	part.add_child(shape)
	mount.add_child(part)
	hitboxes.append(part)
	return part


func aim_points() -> PackedVector3Array:
	return PackedVector3Array([_eye.global_position, chest.global_position]) if operational() else PackedVector3Array()


func head_position() -> Vector3:
	return _eye.global_position


func chest_position() -> Vector3:
	return chest.global_position


func is_threat() -> bool:
	return operational() and state != State.STAGGER


func operational() -> bool:
	return alive and state not in [State.DOWN, State.RESTART]


func ballistic_exclude() -> Array[RID]:
	var rids: Array[RID] = []
	for part: HitboxPart in hitboxes:
		rids.append(part.get_rid())
	return rids


func on_part_hit(part: HitboxPart, hit: BallisticHit) -> void:
	if not operational() or hit.shooter == self or hit.result == BallisticHit.Result.RICOCHET:
		return
	hit.damage.amount *= config.optic_scale if part == _eye else config.armor_scale
	if hit.damage.amount <= 0.0:
		return
	_since_hit = 0.0
	rig.healing(false)
	_set_health(health - hit.damage.amount)
	EventBus.damage_applied.emit(hit.damage, self)
	if health <= 0.0:
		if not _can_rescue(part, hit):
			_die(hit)
			return
		_shutdown(hit)
	EventBus.target_hit.emit(&"headshot" if part == _eye else &"armor", hit)


func _can_rescue(part: HitboxPart, hit: BallisticHit) -> bool:
	return not restarted and part != _eye and hit.damage.type == DamageInfo.Type.BALLISTIC \
			and hit.damage.amount < config.catastrophic_damage and randf() < config.rescue_chance


func _set_health(value: float) -> void:
	health = clampf(value, 0.0, config.health)
	# Centre is main power. The outer indicators mark thirds of the current pool.
	rig.set_reserves(chest, ceili(health * 3.0 / config.health) - 1)


func _regenerate(delta: float) -> void:
	if health >= config.health:
		return
	_since_hit += delta
	var active := _since_hit - config.regen_delay
	if active > 0.0:
		_set_health(health + config.regen_rate * minf(active, delta))
		rig.healing(health < config.health, fmod(active, 3.0) / 3.0)


func shield_impact(direction: Vector3, push: float) -> void:
	# A short skid, without cancelling the saw or the cannon windup.
	if operational():
		_shield_push = direction.slide(Vector3.UP) * push * 0.16


func _shutdown(hit: BallisticHit) -> void:
	# Keep the physical armour and the wave slot. Let aim assist, RB and kicks
	# pick the exposed human even when he's right up against the chassis.
	remove_from_group(&"enemies")
	remove_from_group(&"aim_assist_targets")
	velocity = Vector3.ZERO
	kit.power_off()
	_shield_push = Vector3.ZERO
	_shutdown_hit = hit
	_enter(State.DOWN)
	ripcord = HK09Ripcord.new()
	add_child(ripcord)
	rig.collapse()


func _die(hit: BallisticHit) -> void:
	alive = false
	if is_in_group(&"enemies"):
		remove_from_group(&"enemies")
		remove_from_group(&"aim_assist_targets")
	_enter(State.DEAD)
	remove_from_group(&"hunters")
	collision_layer = 0
	for box: HitboxPart in hitboxes:
		box.collision_layer = 0
	Fx.explosion(chest_position(), Vector3.UP, 1.4, false)
	Sfx.play_at(&"hk09_purge", chest_position(), 3.0)
	# An abandoned unit can outlive the shooter credited for disabling it.
	if is_instance_valid(hit.shooter):
		EventBus.target_hit.emit(&"kill", hit)
	EventBus.killed.emit(self, hit.damage)
	died.emit()


func _recover(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= 22.0 * delta
		move_and_slide()
	match state:
		State.DOWN:
			rig.fold(delta)
			var expired := _time >= config.shutdown_seconds or (_time >= config.ripcord_seconds and
					(not is_instance_valid(squad) or squad.fighting_count() == 0))
			if expired or ripcord.step(delta):
				ripcord.release()
				ripcord.queue_free()
				ripcord = null
				if expired:
					_die(_shutdown_hit)
				else:
					_enter(State.RESTART)
					Sfx.play_at(&"hk09_load", chest_position(), 2.0)
				_shutdown_hit = null
		State.RESTART:
			rig.rise(_time / config.rise_seconds)
			if _time >= config.rise_seconds:
				restarted = true
				_set_health(config.health * config.restart_fraction)
				_since_hit = 0.0
				_cooldown = 0.0
				_repath = 0.0
				add_to_group(&"enemies")
				add_to_group(&"aim_assist_targets")
				_enter(State.SUPPORT)


func _enter(next: State) -> void:
	if state == State.FLIGHT:
		flight.cut_power()
		floor_snap_length = 0.38
		if next not in [State.DOWN, State.DEAD]:
			rig.walk()
	state = next
	_time = 0.0
	_charge = 0.0
	_lock = Vector3.INF
	_committed = false
	kit.motor.stop()
	if rig.mode != HK09.Mode.WALK and state not in [State.RESTART, State.DEAD]:
		rig.walk()
	match state:
		State.FLIGHT:
			floor_snap_length = 0.0
			flight.launch()
			Sfx.play_at(&"hk09_purge", global_position + Vector3.UP * 1.8, 0.0)
		State.SUPPORT:
			_orders = 0.0
		State.PURSUIT:
			rig.prepare_sprint()
		State.CUT, State.STRUGGLE:
			kit.sound(&"hk09_saw", config.struggle_seconds + 0.3)
		State.DEAD:
			kit.power_off()
			rig.blackout()
		State.STAGGER:
			Sfx.play_at(&"impact_metal", chest_position(), 2.0)


func dropkick(away: Vector3, mass: float, strength: float, impact: float) -> bool:
	if not operational() or mass < config.min_mass_kg or strength < config.min_strength or impact < config.min_impact:
		return false
	_stagger = away * config.stagger_speed
	_enter(State.STAGGER)
	return true


func struggle(pressure: float) -> void:
	if not operational():
		return
	if state != State.STRUGGLE:
		_enter(State.STRUGGLE)
	_pressure = pressure


func release(escaped: bool) -> void:
	if state != State.STRUGGLE:
		return
	if escaped:
		_stagger = -global_basis.z * config.escape_push
		_enter(State.STAGGER)
	else:
		_enter(State.SUPPORT)


func clear_path(a: Vector3, b: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a, b, COVER)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _steer(target: Vector3, delta: float) -> Vector3:
	var offset := (target - global_position).slide(Vector3.UP)
	if offset.length() < config.reach and clear_path(chest_position(), target + Vector3.UP):
		return offset.normalized()
	var map := nav.get_navigation_map()
	if map.is_valid() and NavigationServer3D.map_get_iteration_id(map) > 0:
		_repath -= delta
		if _repath <= 0.0:
			nav.target_position = target
			_repath = 0.18
		if not nav.is_navigation_finished():
			var step := nav.get_next_path_position() - global_position
			if step.length_squared() > 0.01:
				return step.slide(Vector3.UP).normalized()
	return offset.normalized()


func _physics_process(delta: float) -> void:
	# This chassis collides with the player. Jolt keeps the old player
	# capsule until the end of the exchange tick, so resume motion next tick.
	if _displaced_tick == Engine.get_physics_frames():
		return
	_time += TimeControl.real_delta(delta) if state == State.STRUGGLE else delta
	if not alive:
		if flight and not is_on_floor():
			velocity.y = minf(0.0, velocity.y) - 22.0 * delta
			move_and_slide()
		rig.rotation.x = -smoothstep(0.0, 0.72, _time) * PI * 0.5
		rig.position.y = 0.24 * absf(sin(rig.rotation.x))
		if _time >= 0.72 and (not flight or is_on_floor() or _time >= 3.0):
			Sfx.play_at(&"hk09_run", global_position, 4.0)
			set_physics_process(false)
			get_tree().create_timer(6.0).timeout.connect(queue_free)
		return
	if not operational():
		_recover(delta)
		return
	_regenerate(delta)
	if not is_instance_valid(player) or player.dead:
		if state != State.SUPPORT or _charge > 0:
			_enter(State.SUPPORT)
		if flight and not is_on_floor():
			velocity = Vector3.DOWN * (maxf(0.0, -velocity.y) + 22.0 * delta)
			move_and_slide()
		kit.update(delta, Vector3.INF, 0.0, Vector3.INF)
		return

	_cooldown = maxf(0.0, _cooldown - delta)
	var eye := player.camera().global_position
	var target := player.global_position
	var offset := (target - global_position).slide(Vector3.UP)
	var distance := offset.length()
	var hidden := player.body.cloak > 0.6
	var visible_now := not hidden and clear_path(chest_position(), eye)
	if visible_now:
		_last_known = target
	elif squad and squad.has_active_decoy():
		_last_known = squad.decoy_pos
	elif squad and squad.intel.is_finite():
		_last_known = squad.intel
	elif not hidden:
		_last_known = target
	var dir := Vector3.ZERO
	if flight and state == State.SUPPORT and distance > 5.0 and _time > 1.0 and _charge <= 0.0:
		_enter(State.FLIGHT)
	if state == State.FLIGHT:
		if _last_known.is_finite():
			dir = (_last_known - global_position).slide(Vector3.UP).normalized()
	elif state == State.STRUGGLE:
		dir = offset.normalized()
	elif _last_known.is_finite():
		dir = _steer(_last_known, delta)
	if state != State.STAGGER and dir.length_squared() > 0.01:
		var yaw := atan2(dir.x, dir.z)
		rotation.y = yaw if state == State.STRUGGLE else rotate_toward(rotation.y, yaw,
				delta * (config.sprint_turn_rate if state == State.PURSUIT else 2.8))
	var front := global_basis.z
	var facing := front.dot(offset.normalized())
	var in_reach := visible_now and distance <= config.reach and absf(target.y - global_position.y) < 1.35
	var motion := Vector3.ZERO
	var blade := Vector3.INF
	var shoot := false
	if state in [State.SUPPORT, State.PURSUIT] and in_reach and facing > 0.64:
		_enter(State.CUT)

	if state in [State.SUPPORT, State.FLIGHT]:
		_orders -= delta
		if visible_now and _orders <= 0.0 and squad and squad.hunt:
			_orders = config.command_interval
			if squad.direct_attack(global_position, target, config.command_radius):
				Sfx.play_at(&"hk09_order", head_position(), 1.0)

	match state:
		State.FLIGHT:
			var destination := _last_known if _last_known.is_finite() else global_position
			motion = flight.steer(self, destination, visible_now, delta)
			shoot = _charge_cannon(delta, visible_now and facing > 0.88 and not flight.diving,
					eye - Vector3.UP * 0.29)
		State.SUPPORT:
			if _time >= config.support_seconds and _charge <= 0.0 and dir != Vector3.ZERO:
				_enter(State.PURSUIT)
			else:
				motion = front * HK09.SPEED[HK09.Mode.WALK] * maxf(0.0, front.dot(dir))
				shoot = _charge_cannon(delta, visible_now and facing > 0.88 and distance > config.reach,
						eye - Vector3.UP * 0.29)
		State.PURSUIT:
			if rig.mode == HK09.Mode.SPRINT:
				if _time >= config.pursuit_seconds + 1.0 or dir == Vector3.ZERO:
					_enter(State.SUPPORT)
				else:
					motion = front * HK09.SPEED[HK09.Mode.SPRINT] * maxf(0, front.dot(dir))
		State.CUT:
			var sweep := smoothstep(config.windup - 0.18, config.windup + 0.16, _time)
			blade = to_global(Vector3(lerpf(-0.74, 0.47, sweep), 1.68 - sweep * 0.49, 1.02))
			if _time >= config.windup and _time - delta < config.windup and in_reach and facing > 0.45:
				player.on_melee_hit(self, config.damage, front, config.shove)
			if _time > config.windup + 0.29:
				blade = Vector3.INF
			if _time >= config.windup + config.recovery:
				_enter(State.SUPPORT)
		State.STRUGGLE:
			motion = front * clampf((distance - CONTACT) * 14.0, -4.0, 5.0) / maxf(Engine.time_scale, 0.1)
			blade = player.camera().to_global(Vector3(0.055 + 0.009 * sin(_time * 43.0),
					-0.045 + 0.011 * cos(_time * 39.0), lerpf(-0.56, -0.25, _pressure)))
		State.STAGGER:
			motion = _stagger * (1.0 - _time / config.stagger_seconds)
			if _time >= config.stagger_seconds:
				_enter(State.SUPPORT)

	if state != State.FLIGHT:
		motion.y = minf(velocity.y, 0.0) - 22.0 * delta
	velocity = motion + _shield_push
	_shield_push = _shield_push.move_toward(Vector3.ZERO, 13.0 * delta)
	move_and_slide()
	var pace := clampf(get_real_velocity().slide(Vector3.UP).length() / maxf(HK09.SPEED[rig.mode], 0.1), 0, 1)
	if rig.mode == HK09.Mode.BRACE or state == State.STAGGER:
		pace = 1.0
	if state == State.FLIGHT:
		flight.pose(rig, global_basis.inverse() * velocity)
		if flight.diving and is_on_floor():
			_enter(State.PURSUIT)
			shoot = false
	else:
		rig.advance_gait(delta * pace)
	var flinch := sin(PI * _time / config.stagger_seconds) if state == State.STAGGER else 0.0
	rig.rotation.x = flinch * 0.19
	var motor_delta := TimeControl.real_delta(delta) if state == State.STRUGGLE else delta
	kit.update(motor_delta, _lock, _charge / config.cannon.charge_time, blade)
	if shoot:
		_fire()
		if state == State.FLIGHT:
			flight.fired()


func tracking(at: Vector3) -> bool:
	return _charge > 0.0 and _lock.distance_squared_to(at) < 1.0


## The XS-4 leaves the old signature in a charging cannon's sights.
## Finish that shot on its existing aim point, at the normal firing time.
func commit_tracking() -> void:
	if _charge > 0.0:
		_committed = true


func displace() -> void:
	_displaced_tick = Engine.get_physics_frames()
	_repath = 0.0
	_shield_push = Vector3.ZERO
	_stagger = Vector3.ZERO
	_enter(State.STAGGER)


func _charge_cannon(delta: float, can_track: bool, at: Vector3) -> bool:
	if _cooldown > 0:
		return false
	var weapon := config.cannon
	if not _committed and _charge < weapon.charge_time - config.lock_seconds:
		if not can_track:
			_charge = 0.0
			_lock = Vector3.INF
			kit.motor.stop()
			return false
		if _charge == 0.0:
			kit.sound(&"hk09_coil", weapon.charge_time)
		_lock = at
	_charge += delta
	return _charge >= weapon.charge_time


func _fire() -> void:
	var weapon := config.cannon
	var muzzle := kit.left.mount_pose() * weapon.muzzle_point
	var dir := (_lock - muzzle).normalized()
	_charge = 0
	_lock = Vector3.INF
	_committed = false
	_cooldown = weapon.fire_interval - weapon.charge_time
	# Don't let a long barrel poke through cover and spawn a round on the far side.
	if not clear_path(chest_position(), muzzle):
		return
	Ballistics.fire(weapon, muzzle, dir, self, muzzle)
	Fx.muzzle_flash(Transform3D(Basis(Quaternion(Vector3.RIGHT, dir)), muzzle), weapon)
	Sfx.play_at(&"hk09_cannon", muzzle, 4.0, 0.03)
	EventBus.shot_fired.emit(self, muzzle, dir)
	kit.recoil()
