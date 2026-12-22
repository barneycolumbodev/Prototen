class_name Switchback
extends PulsePart
## Trades places with a marked man (docs/design.md §3.4f). An active like any
## other since 2026-12-22 (owner: "it should only pop up when I have that
## active equipped and I'm actively pressing the button and then I select a
## player"). Hold LB: the cuff comes up and marks whoever is nearest the
## crosshair. Let go and the two of you swap. Let go with nobody marked and
## nothing is spent. The gun stays in the right hand throughout.

const SOLID := Ballistics.LAYER_WORLD | Ballistics.LAYER_PROPS | Ballistics.LAYER_CLIP
var cfg: SwitchbackData
var target: CharacterBody3D
## The man under the crosshair is in reach, but one of you wouldn't fit.
var no_room := false
var feedback: SwitchbackFeedback
var sight: SwitchbackSight
var _fit_query := PhysicsShapeQueryParameters3D.new()
var _script_hold := false


func _ready() -> void:
	super._ready()
	cfg = data as SwitchbackData
	_fit_query.collision_mask = SOLID | Ballistics.LAYER_ENEMY
	feedback = SwitchbackFeedback.new()
	feedback.part = self
	add_child(feedback)
	sight = SwitchbackSight.new()
	sight.part = self
	add_child(sight)
	player.respawned.connect(_reset)


func _reset() -> void:
	charge = charge_capacity()
	target = null


func interrupt() -> void:
	super.interrupt()
	target = null
	feedback.clear()


## Free hands or not, the cuff needs the operative standing on their own feet.
func _available() -> bool:
	return can_input() and not player.move_lock and not player.is_mantling() and not player.piloting \
			and not player.weapon().wheel_open and player.clinch.phase == PlayerClinch.Phase.IDLE


## LB went down. A second press while it's up (tests, demos) lets go.
func toggle() -> void:
	if is_running():
		_let_go()
	elif _available():
		super.toggle()
	else:
		_on_denied()


func _on_start() -> void:
	# The pip is spent when two people change places, not on looking.
	target = null
	Sfx.play_ui(&"wheel_tick", -9.0, 0.02)


func _on_active(_delta: float) -> void:
	pass


## Keeps marking without the button (tests, demos).
func script_hold(on: bool) -> void:
	_script_hold = on


## Mark and let go in the physics step, before any actor moves in it.
func _physics_process(_delta: float) -> void:
	if not is_running():
		return
	if not _available():
		target = null
		stop()
		return
	acquire()
	if not _script_hold and not Input.is_action_pressed(Augments.USE):
		_let_go()


func _let_go() -> void:
	if acquire():
		charge = maxf(charge - 1.0, 0.0)
		SwitchbackSight.swaps += 1
		_exchange(target)
		stop()
	else:
		# Called off: the cuff is ready again at once.
		sight.miss(no_room)
		_enter(State.COOLDOWN)


func _on_stop() -> void:
	target = null


## The nearest man to the crosshair who can be swapped, or null. Compares the
## whole head-to-chest segment, so a near miss between those
## points counts too. Slight hysteresis keeps crossing enemies from flickering.
func acquire() -> CharacterBody3D:
	no_room = false
	var cam := player.camera()
	var eye := cam.global_position
	var forward := -cam.global_basis.z
	var scale := minf(1.0, cam.fov / Settings.vertical_fov)
	var best_score := cfg.cone_deg * scale
	var slope := tan(deg_to_rad(best_score + cfg.retain_deg * scale))
	var best: CharacterBody3D
	for node: Node in get_tree().get_nodes_in_group(&"enemies"):
		var candidate := node as CharacterBody3D
		if not candidate or not _eligible(candidate):
			continue
		var gap := candidate.global_position.distance_squared_to(player.global_position)
		if gap > cfg.reach * cfg.reach or gap < cfg.min_gap * cfg.min_gap:
			continue
		var to := candidate.global_position + Vector3.UP - eye
		var depth := to.dot(forward)
		# Cheap rejection before fetching animated bone positions.
		var radius := 1.6 + depth * slope
		if depth < 0 or to.length_squared() - depth * depth > radius * radius:
			continue
		var points: PackedVector3Array = candidate.call(&"aim_points")
		if points.size() < 2:
			continue
		var point := Geometry3D.get_closest_points_between_segments(eye, eye + forward * cfg.reach, points[0], points[1])[1]
		var score := rad_to_deg(forward.angle_to(point - eye))
		if candidate == target:
			score -= cfg.retain_deg * scale
		if score >= best_score or not _clear(eye, point, candidate):
			continue
		best = candidate
		best_score = score
	# Never silently substitute a more distant man when the marked one won't fit.
	no_room = best != null and not _can_exchange(best)
	target = null if no_room else best
	return target


func _eligible(who: CharacterBody3D) -> bool:
	if who.is_queued_for_deletion():
		return false
	if who is Enemy:
		return (who as Enemy).can_displace()
	if who is HunterKiller:
		var bot := who as HunterKiller
		return bot.operational() and bot.state != HunterKiller.State.STRUGGLE
	if who is AttackDog:
		var dog := who as AttackDog
		return dog.alive and not dog.engulfed and not dog.clinched and not dog.thrown
	return false


func _clear(eye: Vector3, point: Vector3, who: CharacterBody3D) -> bool:
	var q := PhysicsRayQueryParameters3D.create(eye, point, SOLID | Ballistics.LAYER_ENEMY, [who.get_rid()])
	return player.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _can_exchange(who: CharacterBody3D) -> bool:
	_fit_query.exclude = [player.get_rid(), who.get_rid()]
	return _fits(player._collision, who.global_position) and _fits(who.get_node("Capsule") as CollisionShape3D, player.global_position)


## Current stance and real capsule sizes, including the taller Hunter.
## Lift the query just clear of the floor contact tolerance.
func _fits(capsule: CollisionShape3D, feet: Vector3) -> bool:
	if not capsule or capsule.disabled:
		return false
	_fit_query.shape = capsule.shape
	_fit_query.transform = Transform3D(Basis.IDENTITY, feet + capsule.position + Vector3.UP * 0.012)
	return player.get_world_3d().direct_space_state.intersect_shape(_fit_query, 1).is_empty()


## Warn about live landing marks and cannon locks at the departing end.
func hazard() -> String:
	for ring: MeshInstance3D in get_tree().get_nodes_in_group(&"lob_markers"):
		var radius_squared: float = ring.get_meta(&"radius_squared")
		if player.global_position.distance_squared_to(ring.global_position) < radius_squared:
			return "INCOMING"
	for hunter: HunterKiller in get_tree().get_nodes_in_group(&"hunters"):
		if hunter != target and hunter.tracking(player.camera().global_position):
			return "RAIL LOCK"
	return ""


## Called in the same physics tick as acquire(), before any actor moves.
func _exchange(who: CharacterBody3D) -> void:
	var old := player.global_position
	var destination := who.global_position
	var aim: PackedVector3Array = who.call(&"aim_points")
	var chest := aim[1] - destination
	who.global_position = old
	who.velocity = Vector3.ZERO
	who.reset_physics_interpolation()
	if who is Enemy:
		(who as Enemy).displace(cfg.disorient_s)
	elif who is AttackDog:
		(who as AttackDog).disorient(cfg.disorient_s)
	elif who is HunterKiller:
		(who as HunterKiller).displace()
	for hunter: HunterKiller in get_tree().get_nodes_in_group(&"hunters"):
		hunter.commit_tracking()
	player.exchange_position(destination, old + chest)
	feedback.fire(old, destination)
	rumble(cfg.rumble_fire.x, cfg.rumble_fire.y, cfg.rumble_fire.z)
