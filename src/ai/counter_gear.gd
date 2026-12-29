class_name CounterGear
extends RefCounted
## Extra equipment for the three specialists. Movement, tokens, suppression,
## ammo, reloads and disarming still belong to Enemy.

var e: Enemy
var plate: FrontPlate
var sight: TargetBeam
var glint: float = 0.0
var _target: Vector3
var _lob_delay: float = 0.0


func _init(enemy: Enemy) -> void:
	e = enemy
	if e.config.riot_shield:
		plate = FrontPlate.fit(e, false)
	elif e.config.glint_time > 0:
		sight = TargetBeam.new()
		e.add_child(sight)
		FieldKit.fit(e.body.gun, &"Scope", Vector3(0.14, 0.11, 0))
	elif e.config.jammer_range > 0:
		e.add_to_group(&"mini_jammers")
		FieldKit.fit(e.body.bone_attachment(&"chest"), &"Jammer", Vector3(0, 0.08, -0.2))


func reset_glint() -> void:
	if sight and (sight.visible or e._has_token):
		sight.hide()
		glint = 0.0
		e._release_token()


func tick(delta: float) -> void:
	_lob_delay -= delta
	var ready: bool = e.state in [Enemy.State.COMBAT, Enemy.State.ALERT] and e.has_gun and not e.held and not e.clinched \
			and not e.engulfed and not e.melee_embedded and not e.nailed and e.stun_left <= 0.0 and not e.in_air()
	if not ready or not e.sees_player or e._aim_off_left > 0:
		reset_glint()
	if plate:
		plate.set_raised(ready)
		plate.visible = plate.raised


func combat(p: CharacterBody3D, d: float) -> bool:
	if sight and e.sees_player and d <= e.config.max_range:
		e.tactic = Enemy.Tactic.HOLD
		e._stop()
		return true
	if plate and e.sees_player:
		if d > 4.5:
			e.tactic = Enemy.Tactic.ADVANCE
			e._go(p.global_position)
		else:
			e.tactic = Enemy.Tactic.HOLD
			e._stop()
		return true
	return false


func try_emp(target: CharacterBody3D) -> bool:
	if e.config.jammer_range <= 0 or _lob_delay > 0 or not e.sees_player or e._shot_timer > 0:
		return false
	# EMP can interrupt a live takeover. An autonomous unit has no operator on board.
	var p := target as Player
	if target is HunterKiller and (target as HunterKiller).piloted:
		p = (target as HunterKiller).player
	if not p:
		return false
	var dist: float = e.global_position.distance_to(target.global_position)
	if dist < e.config.lob_min_range or dist > e.config.lob_max_range:
		return false
	_lob_delay = 0.6
	if not EmpCharge.lob(e, p):
		return false
	_lob_delay = e.config.emp_cooldown
	e._shot_timer = e.config.lob_flight_time.y
	e.lobs += 1
	e._release_token()
	return true


func aim(p: CharacterBody3D, delta: float) -> void:
	if not e.sees_player or e._shot_timer > 0 or e._seen_for < e.config.reaction_time:
		reset_glint()
		return
	if not e._has_token:
		e._has_token = e.squad.request_token(e)
		if not e._has_token:
			return
	var origin: Vector3 = e.body.muzzle_transform().origin + Vector3.UP * 0.075
	if glint < e.config.glint_time * 0.75:
		_target = Enemy.aim_point(p, 0.28)
	if not e.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(
			origin, _target, Ballistics.LAYER_WORLD | Ballistics.LAYER_PROPS)).is_empty():
		reset_glint()
		return
	glint += delta
	sight.aim(origin, _target, glint / e.config.glint_time)
	if glint >= e.config.glint_time:
		e._fire_at(_target, e.config.aim_error_deg * (1.0 + e.suppression))
		e._shot_timer = e.config.burst_pause
		reset_glint()


func on_death() -> void:
	reset_glint()
	if plate:
		plate.set_raised(false)
		plate.hide()
	if e.is_in_group(&"mini_jammers"):
		e.remove_from_group(&"mini_jammers")
