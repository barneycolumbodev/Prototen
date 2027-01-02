class_name HunterKiller
extends CharacterBody3D
## Combat wrapper for the baseline spring chassis. No human morale, carry,
## dismemberment or launch states. The combatant owns the rig's travel clock.

signal died

enum State { SUPPORT, PURSUIT, CUT, STRUGGLE, STAGGER, DOWN, RESTART, DEAD, FLIGHT, STOMP }

const RIG := preload("res://src/ai/hk09/hk09.tscn")
const AIR_RIG := preload("res://src/ai/hk09/hk09f.tscn")
## The hooded ground machine (Executioner), docs/design.md §8.8h.
const ROLE := "hk09"
## The gunship: this class as it stands, with its turbines on.
const AIR_ROLE := "hk09f"
## The HK-12 heavy destroyer (HeavyDestroyer), docs/design.md §8.8k.
const HEAVY_ROLE := "hk12"
## The HK-50 Ravager (Ravager), docs/design.md §8.8l. Never on the usual clock:
## src/levels/last_resort.gd decides when.
const RAVAGER_ROLE := "hk50"
const ROLES: Array[String] = [ROLE, AIR_ROLE, HEAVY_ROLE, RAVAGER_ROLE]
const COVER := Ballistics.LAYER_WORLD | Ballistics.LAYER_PROPS
const CONTACT := 1.14

@export var config: HunterConfig = preload("res://data/enemies/hk09f_body.tres")
var _cover_ray := PhysicsRayQueryParameters3D.create(Vector3.ZERO, Vector3.ZERO, COVER)
var player: Player
var squad: Squad
var rig: HK09
var kit: HK09Armament
var flight: HK09Flight
var ground := HK09Ground.new()
var _own_drive: HK09GroundConfig
var pilot: HK09Pilot
## Seconds, or INF while nothing but the machine or its pilot ends the link.
var link_duration := 0.0
var link_left := 0.0
var link_mark := 0
var hacked: bool:
	get: return link_mark > 0
var piloted: bool:
	get: return pilot != null and not pilot.transfer
## The gun is on the target or under the crosshair.
var on_target := false
var _focus: CharacterBody3D
var _scan_in := 0.0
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
## Capsule radius and height. Every chassis fits the same doors and routes.
var hull := Vector2(0.41, 2.38)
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
## The gunship's body instead of the ground machine's. Set before it enters the tree.
var airframe := false


static func spawn(level: Node3D, team: Squad, at: Vector3, role := ROLE) -> HunterKiller:
	var robot: HunterKiller
	match role:
		HEAVY_ROLE:
			robot = HeavyDestroyer.new()
		RAVAGER_ROLE:
			robot = Ravager.new()
		AIR_ROLE:
			robot = HunterKiller.new()
		_:
			robot = Executioner.new()
	robot.airframe = role == AIR_ROLE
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
	rig.plating.dress(chest)
	for side: int in [-1, 1]:
		_zone("Thorax", Vector3(side * 0.598, 0.28, -0.355), Vector3(0.30, 0.77, 0.33))
	_enter(State.FLIGHT)


func _ready() -> void:
	health = config.health
	add_to_group(&"enemies")
	add_to_group(&"hunters")
	SmoothMotion.on(self)
	add_to_group(&"aim_assist_targets")
	collision_layer = Ballistics.LAYER_ENEMY
	collision_mask = COVER | Ballistics.LAYER_CLIP | Ballistics.LAYER_ENEMY | Ballistics.LAYER_PLAYER
	var capsule := CapsuleShape3D.new()
	capsule.radius = hull.x
	capsule.height = hull.y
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
	_assemble()
	rig.plating.dress(rig)


## The chassis, its weapons and its armour.
func _assemble() -> void:
	rig = (AIR_RIG if airframe else RIG).instantiate() as HK09
	add_child(rig)
	rig.set_physics_process(false)
	kit = _fit_arms()
	_eye = _zone("Scanner", Vector3(0, 0.04, 0.04), Vector3(0.29, 0.35, 0.33))
	chest = _zone("Thorax", Vector3(0, 0.20, 0), Vector3(0.64, 0.5, 0.39))
	_zone("Pelvis", Vector3(0, 0.09, 0), Vector3(0.38, 0.51, 0.28))
	for side: String in [".L", ".R"]:
		_zone("Biceps" + side, Vector3(0, -0.21, 0), Vector3(0.21, 0.56, 0.22))
		_zone("Forearm" + side, Vector3(0, -0.26, 0.05), Vector3(0.2, 0.55, 0.24))
		_zone("Thigh" + side, Vector3(0, -0.30, 0), Vector3(0.21, 0.62, 0.22))
		_zone("Shin" + side, Vector3(0, -0.20, 0), Vector3(0.18, 0.46, 0.24))
	for cue: StringName in [&"hk09_coil", &"hk09_cannon", &"hk09_rail_shot", &"hk09_breech", &"hk09_saw", &"hk09_order", &"hk09_ripcord"]:
		Sfx.bank(cue)


func _fit_arms() -> HK09Armament:
	return HK09Armament.new(rig._skeleton)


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


func hackable() -> bool:
	return operational() and not hacked and state != State.STRUGGLE and not is_queued_for_deletion() \
			and is_instance_valid(player) and not player.dead and not player.piloting


## Replace the operator in the existing chassis. Keep its damage, spent
## restart and weapon cooldowns. A held enemy lock must never carry across.
func hack(mark: int, duration: float, transfer: RequisitionTransfer = null) -> bool:
	if not hackable() or mark < 1 or mark > 3 or duration <= 0.0:
		return false
	link_mark = mark
	link_duration = duration
	link_left = duration
	remove_from_group(&"enemies")
	remove_from_group(&"aim_assist_targets")
	add_to_group(&"hacked_hunters")
	_reset_orders()
	_enter(State.FLIGHT if state == State.FLIGHT else State.SUPPORT)
	if mark > 1:
		_retime(config.pilot_cycle, flight.CFG.pilot_reload if flight else 1.0)
		_own_drive = ground.cfg
		if config.pilot_drive:
			ground.cfg = config.pilot_drive
		pilot = make_pilot()
		pilot.robot = self
		pilot.transfer = transfer
		add_child(pilot)
	else:
		Sfx.play_at(&"hk09_order", head_position(), 2.0)
	return true


## A Mk III link: no clock on it.
func untimed() -> bool:
	return is_inf(link_left)


## How much of the link is left, 0..1.
func link_share() -> float:
	return 1.0 if untimed() else clampf(link_left / maxf(link_duration, 0.01), 0.0, 1.0)


## The guns cycle faster under a pilot. Whatever was left of a reload when he
## took over, or let go, is the same share of the new one.
func _retime(cannon: float, pods: float) -> void:
	_cooldown *= cannon
	if flight:
		flight.salvo_left *= pods


func make_pilot() -> HK09Pilot:
	return HK09Pilot.new()


## The machine as its pilot sees it.
func pilot_view() -> PilotView:
	return PilotView.new()


func _reset_orders() -> void:
	_focus = null
	_scan_in = 0.0
	_last_known = Vector3.INF
	_repath = 0.0
	_stagger = Vector3.ZERO
	_shield_push = Vector3.ZERO


func end_hack() -> void:
	if not hacked:
		return
	link_mark = 0
	link_left = 0.0
	if pilot:
		pilot.release()
		pilot = null
		ground.cfg = _own_drive
		_retime(1.0 / config.pilot_cycle, 1.0 / flight.CFG.pilot_reload if flight else 1.0)
	remove_from_group(&"hacked_hunters")
	if operational() and not is_queued_for_deletion() and is_inside_tree():
		add_to_group(&"enemies")
		add_to_group(&"aim_assist_targets")
		_reset_orders()
		_enter(State.STAGGER)


func _exit_tree() -> void:
	if pilot and is_instance_valid(player) and player.is_inside_tree():
		pilot.release()
		pilot = null


## A machine fighting for the enemy is turned down a little. One you have
## taken over hits at full strength (owner, 2026-12-22).
func damage_scale() -> float:
	return 1.0 if hacked else config.npc_damage


func designation() -> String:
	return config.designation + ("F" if flight else "")


## Whether RB can meet its weapon bare-handed.
func grappleable() -> bool:
	return true


## How close a charge has to bring it to hit.
func contact_range() -> float:
	return CONTACT


func impulse(amount: float) -> void:
	if pilot:
		pilot.impulse(amount)


## The Mk I reroutes the autonomous fire-control computer. Prefer a clean
## sight line and keep a good track rather than switching on every crossing.
func _opponent(delta: float) -> CharacterBody3D:
	if not hacked:
		if player.piloting:
			return player.piloting
		var rival := get_tree().get_first_node_in_group(&"hacked_hunters") as HunterKiller
		if rival and global_position.distance_squared_to(rival.global_position) < global_position.distance_squared_to(player.global_position) \
				and clear_path(chest_position(), rival.chest_position()):
			return rival
		return player
	_scan_in -= delta
	if _scan_in > 0:
		if not is_instance_valid(_focus):
			return null
		if _attack_point(_focus).is_finite():
			return _focus
	_scan_in = 0.2
	var best: CharacterBody3D
	var score := INF
	for n: Node in get_tree().get_nodes_in_group(&"enemies"):
		var who := n as CharacterBody3D
		if not who or who.is_queued_for_deletion():
			continue
		var point := _attack_point(who)
		if not point.is_finite():
			continue
		var cost := chest_position().distance_to(point)
		if who == _focus:
			cost *= 0.65
		if cost < score and not clear_path(chest_position(), point):
			cost += 60.0
		if cost < score:
			best = who
			score = cost
	_focus = best
	return best


func _attack_point(who: CharacterBody3D) -> Vector3:
	if who is HunterKiller:
		var other := who as HunterKiller
		return other.chest_position() if other.operational() and other.hacked != hacked else Vector3.INF
	if who is Enemy and (who as Enemy).out_of_fight():
		return Vector3.INF
	return FieldImpact.center(who)


func aim_points() -> PackedVector3Array:
	return PackedVector3Array([_eye.global_position, chest.global_position]) if operational() else PackedVector3Array()


func head_position() -> Vector3:
	return _eye.global_position


func chest_position() -> Vector3:
	return chest.global_position


func is_threat() -> bool:
	return not hacked and operational() and state != State.STAGGER


func operational() -> bool:
	return alive and state != State.DOWN and state != State.RESTART


func ballistic_exclude() -> Array[RID]:
	var rids: Array[RID] = []
	if hacked:
		rids.append(player.get_rid())
	for part: HitboxPart in hitboxes:
		rids.append(part.get_rid())
	return rids


func on_part_hit(part: HitboxPart, hit: BallisticHit) -> void:
	if not operational() or hit.shooter == self or hit.result == BallisticHit.Result.RICOCHET:
		return
	hit.damage.amount *= config.optic_scale if part == _eye else config.armor_scale
	if hit.weapon and hit.weapon.shard:
		hit.damage.amount *= hit.weapon.shard.machine_scale
	if hit.damage.amount <= 0.0:
		return
	_since_hit = 0.0
	rig.healing(false)
	_set_health(health - hit.damage.amount)
	impulse(clampf(hit.damage.amount / config.health * 3.0, 0.05, 0.7))
	EventBus.damage_applied.emit(hit.damage, self)
	if health <= 0.0:
		end_hack()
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
	if rig.busy() and state not in [State.RESTART, State.DEAD]:
		rig.walk()
	_begin()


func _begin() -> void:
	match state:
		State.FLIGHT:
			floor_snap_length = 0.0
			flight.launch()
			Sfx.play_at(&"hk09_purge", global_position + Vector3.UP * 1.8, 0.0)
		State.SUPPORT:
			_orders = 0.0
		State.PURSUIT, State.STOMP:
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
	_cover_ray.from = a
	_cover_ray.to = b
	return get_world_3d().direct_space_state.intersect_ray(_cover_ray).is_empty()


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


## Dead weight: over on its back, then the wreck stays for a few seconds.
func _fall(_delta: float) -> void:
	rig.rotation.x = -smoothstep(0.0, 0.72, _time) * PI * 0.5
	rig.position.y = 0.24 * absf(sin(rig.rotation.x))
	if _time >= 0.72 and (not flight or is_on_floor() or _time >= 3.0):
		Sfx.play_at(&"hk09_run", global_position, 4.0)
		set_physics_process(false)
		get_tree().create_timer(6.0).timeout.connect(queue_free)


func _turn_rate() -> float:
	if piloted and config.pilot_turn_rate > 0.0:
		return config.pilot_turn_rate
	return config.sprint_turn_rate if state == State.PURSUIT else config.turn_rate


## Close-in decisions, from a walk or a charge.
func _pick_blow(sight: bool, in_reach: bool, distance: float, rise: float, facing: float) -> void:
	if state in [State.SUPPORT, State.PURSUIT] and in_reach and facing > 0.64 and not ground.charging(self):
		_enter(State.CUT)
	elif state == State.SUPPORT and sight and _cooldown > 0.0 and distance > config.reach and distance <= ground.cfg.stomp_radius * 0.85 \
			and rise < ground.cfg.stomp_height and ground.can_stomp(self):
		_enter(State.STOMP)


## Seconds before the saw lands, and after.
func _saw_times() -> Vector2:
	return Vector2(config.windup, config.recovery)


## One tick of the close attack. Returns where the saw should be.
func _cut(delta: float) -> Vector3:
	var times := _saw_times()
	var sweep := smoothstep(times.x - 0.18, times.x + 0.16, _time)
	var blade := to_global(Vector3(lerpf(-0.74, 0.47, sweep), 1.68 - sweep * 0.49, 1.02))
	if _time >= times.x and _time - delta < times.x:
		ground.cleave(self)
	if _time > times.x + 0.29:
		blade = Vector3.INF
	if _time >= times.x + times.y:
		_enter(State.SUPPORT)
	return blade


## What the pilot's buttons ask for. `dir`: the way he faces.
func _obey(dir: Vector3) -> void:
	if state not in [State.SUPPORT, State.PURSUIT]:
		return
	if flight and pilot.lift > 0.0:
		_enter(State.FLIGHT)
	elif pilot.saw:
		_enter(State.CUT)
	elif pilot.secondary and ground.can_stomp(self):
		_enter(State.STOMP)
	elif pilot.boost and state == State.SUPPORT:
		_enter(State.PURSUIT)
	elif state == State.PURSUIT and (pilot.boost or pilot.move.dot(dir) < -0.3):
		_enter(State.SUPPORT)


## The springs can only hold a run so long.
func _winded() -> bool:
	return _time >= config.pursuit_seconds + 1.0


## The last word on this tick's travel: lunges, steps to the side.
func _maneuver(motion: Vector3, _delta: float) -> Vector3:
	return motion


## The way the hull turns to face, told to face `dir`.
func _heading(dir: Vector3, _delta: float) -> float:
	return atan2(dir.x, dir.z)


## It has moved and the body is where this tick leaves it: what it's swinging
## can hit something now.
func _settle(_delta: float) -> void:
	pass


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
		_fall(delta)
		return
	if not operational():
		_recover(delta)
		return
	if hacked:
		if not pilot or piloted:
			link_left -= delta
		if link_left <= 0.0 or not is_instance_valid(player) or player.dead or (pilot and Input.is_action_just_pressed(&"active_use")):
			end_hack()
		elif pilot and pilot.transfer:
			# The operator has left play. Neither AI nor pilot owns the
			# actuators until the last packet arrives.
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

	var cooling := _cooldown
	_cooldown = maxf(0.0, _cooldown - delta)
	if piloted and config.reload_cue > 0.0 and cooling > config.reload_cue and _cooldown <= config.reload_cue:
		# The breech closes as the rails come back.
		Sfx.play_ui(&"hk09_breech", -7.0, 0.03)
	ground.tick(self, delta)
	if flight:
		flight.tick(self, delta)
	if piloted:
		pilot.read(TimeControl.real_delta(delta))
	var opponent: CharacterBody3D = null if piloted else _opponent(delta)
	var target := opponent.global_position if opponent else global_position
	var eye := Vector3.INF
	if opponent:
		eye = player.camera().global_position if opponent == player else _attack_point(opponent)
	var offset := (target - global_position).slide(Vector3.UP)
	var distance := offset.length()
	var hidden := opponent == player and player.body.cloak > 0.6
	var visible_now := eye.is_finite() and not hidden and clear_path(chest_position(), eye)
	if piloted or not opponent:
		_last_known = Vector3.INF
	elif visible_now or opponent != player:
		_last_known = target
	elif squad and squad.has_active_decoy():
		_last_known = squad.decoy_pos
	elif squad and squad.intel.is_finite():
		_last_known = squad.intel
	elif not hidden:
		_last_known = target
	var dir := Vector3.ZERO
	if piloted:
		dir = pilot.direction
		_obey(dir)
	else:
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
		var yaw := _heading(dir, delta)
		rotation.y = yaw if state == State.STRUGGLE else rotate_toward(rotation.y, yaw,
				delta * _turn_rate())
	var front := global_basis.z
	var facing := front.dot(dir if piloted else offset.normalized())
	var in_reach := visible_now and distance <= config.reach and absf(target.y - global_position.y) < 1.35
	_pick_blow(visible_now, in_reach, distance, absf(target.y - global_position.y), facing)

	if not hacked and state in [State.SUPPORT, State.FLIGHT]:
		_orders -= delta
		if visible_now and _orders <= 0.0 and squad and squad.hunt:
			_orders = config.command_interval
			if squad.direct_attack(global_position, target, config.command_radius):
				Sfx.play_at(&"hk09_order", head_position(), 1.0)

	var motion := Vector3.ZERO
	var blade := Vector3.INF
	var shoot := false
	var aim := pilot.aim if piloted else eye
	if opponent == player:
		aim -= Vector3.UP * 0.29
	on_target = facing > (config.pilot_arc if piloted else config.fire_arc) and (pilot.rail if piloted else visible_now)
	match state:
		State.FLIGHT:
			if piloted:
				motion = flight.pilot(self, pilot.move, pilot.lift, pilot.boost, pilot.secondary, aim, delta)
			else:
				var destination := _last_known if _last_known.is_finite() else global_position
				motion = flight.steer(self, destination, visible_now, delta)
			shoot = _charge_cannon(delta, on_target and not flight.diving, aim)
		State.SUPPORT:
			if not piloted and _time >= config.support_seconds and _charge <= 0.0 and dir != Vector3.ZERO:
				_enter(State.PURSUIT)
			else:
				var walk := pilot.move if piloted else front * ground.support_throttle(self) * maxf(0.0, front.dot(dir))
				motion = ground.drive(self, walk, delta)
				shoot = _charge_cannon(delta, on_target and (piloted or distance > config.reach), aim)
		State.PURSUIT:
			if rig.mode == HK09.Mode.SPRINT:
				if _winded() or dir == Vector3.ZERO:
					_enter(State.SUPPORT)
				else:
					motion = ground.drive(self, front if piloted else dir, delta)
		State.STOMP:
			if ground.stomp(self, _time, delta):
				_enter(State.SUPPORT)
		State.CUT:
			blade = _cut(delta)
		State.STRUGGLE:
			motion = front * clampf((distance - CONTACT) * 14.0, -4.0, 5.0) / maxf(Engine.time_scale, 0.1)
			blade = player.camera().to_global(Vector3(0.055 + 0.009 * sin(_time * 43.0),
					-0.045 + 0.011 * cos(_time * 39.0), lerpf(-0.56, -0.25, _pressure)))
		State.STAGGER:
			motion = _stagger * (1.0 - _time / config.stagger_seconds)
			if _time >= config.stagger_seconds:
				_enter(State.SUPPORT)

	motion = _maneuver(motion, delta)
	if state != State.FLIGHT:
		motion.y = minf(velocity.y, 0.0) - 22.0 * delta
	velocity = motion + _shield_push
	_shield_push = _shield_push.move_toward(Vector3.ZERO, 13.0 * delta)
	move_and_slide()
	if state == State.FLIGHT:
		flight.pose(rig, global_basis.inverse() * velocity)
		if is_on_floor() and (flight.diving or (pilot and pilot.lift < 0.0)):
			flight.land(self)
			_enter(State.SUPPORT if piloted else State.PURSUIT)
			shoot = false
	else:
		if state == State.PURSUIT and ground.ram(self) and not piloted:
			_enter(State.CUT)
		rig.advance_gait(delta * ground.gait_pace(self))
		ground.pose(self)
		_settle(delta)
	var flinch := sin(PI * _time / config.stagger_seconds) if state == State.STAGGER else 0.0
	rig.rotation.x = flinch * 0.19
	var motor_delta := TimeControl.real_delta(delta) if state == State.STRUGGLE else delta
	if piloted:
		# The gun stays up on the pilot's aim, so the slug leaves on the trigger.
		var up := state == State.SUPPORT or (state == State.FLIGHT and not flight.diving)
		kit.update(motor_delta, pilot.aim if up else Vector3.INF, rail_ready(), blade)
	else:
		kit.update(motor_delta, _lock, _charge / config.cannon.charge_time, blade)
	# The view first: a shot leaves the gun where it's drawn this tick.
	if pilot:
		pilot.frame(delta)
	if shoot:
		_fire()
		if state == State.FLIGHT and not piloted:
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


## Seconds from one shot to the next charge, or to a pilot's next shot.
func cycle() -> float:
	var own := config.cannon.fire_interval - config.cannon.charge_time
	return own * config.pilot_cycle if pilot else own


## The rails between shots: 0 just after one, 1 ready.
func rail_ready() -> float:
	return 1.0 - _cooldown / maxf(0.01, cycle())


## What the pilot's six-cell gauge shows.
func gauge() -> float:
	return rail_ready()


## A machine under its own control charges for 1.4 s and warns you with the
## coil. A pilot's shot goes on the trigger (owner, 2026-12-22): "you don't
## have to charge up the attack". He also waits far less between them: `cycle`.
func _charge_cannon(delta: float, can_track: bool, at: Vector3) -> bool:
	if _cooldown > 0:
		return false
	if piloted:
		if can_track:
			_lock = at
		return can_track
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
	var from := muzzle
	if piloted:
		# What's under the sight is what gets hit, as with a gun in the hands.
		from = pilot.eye()
		muzzle = pilot.muzzle(muzzle)
	var dir := (_lock - from).normalized()
	_charge = 0
	_lock = Vector3.INF
	_committed = false
	_cooldown = cycle()
	# Don't let a long barrel poke through cover and spawn a round on the far side.
	if not piloted and not clear_path(chest_position(), muzzle):
		return
	Ballistics.fire(weapon, from, dir, self, muzzle, 0, 1.0, Color(0, 0, 0, 0), 1.0, damage_scale())
	Fx.muzzle_flash(Transform3D(Basis(Quaternion(Vector3.RIGHT, dir)), muzzle), weapon, piloted)
	if piloted:
		pilot.fired()
		# The chassis pickup uses the pilot's dedicated gun voices. A volley
		# of impacts can't steal the voice or pan it away with the elbow.
		# The report already contains its own metallic decay.
		Sfx.play_shot(weapon, false)
	else:
		Sfx.play_at(&"hk09_cannon", muzzle, 4.0, 0.03)
	EventBus.shot_fired.emit(self, muzzle, dir)
	kit.recoil()
