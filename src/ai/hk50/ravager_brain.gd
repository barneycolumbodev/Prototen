class_name RavagerBrain
extends RefCounted
## The Ravager on its own (docs/design.md §8.8l). It presses the same buttons a
## pilot does (RavagerOrders). It drops into a fight you're already losing,
## roars, and comes at you: long, straight, telegraphed runs you can step out
## of, a flurry, then it circles for a breath. That breath, the roar, a buckled
## limb and its own hand round your throat are the four times to get the RK-8 on
## it. Out of its reach you're not out of anybody else's: it throws them at you.

enum Mood { ARRIVE, ROAR, HUNT, STARE, CHARGE, FLURRY, CIRCLE, FETCH, AIM, HAVE_YOU }

const REPATH := 0.22
const STUCK_S := 0.55

var r: Ravager
var cfg: RavagerConfig
var mood := Mood.ARRIVE

var _time := 0.0
var _wait := 0.0
var _path_in := 0.0
var _to := Vector3.INF
var _way := Vector3.ZERO
var _side := 1.0
var _stuck := 0.0
var _throw_wait := 4.0
var _grab_wait := 5.0
var _blows := 0
var _next := 0.0
var _quarry: Enemy
var _missile: Enemy
var _missile_left := 0.0
var _lock := Vector3.INF
var _jump_in := -1.0
var _leapt_from := Vector3.INF
var _leap_wait := 0.0
## Going round something it couldn't get over.
var _round_left := 0.0
var _roared := false
var _held_s := 0.0
var _presses := 0
var _squeezes := 0
var _throwing := false
var _gun_was := false
## Seconds out of anybody's reach.
var _lost := 0.0


func _init(robot: Ravager) -> void:
	r = robot
	cfg = robot.ravager


func has_you() -> bool:
	return mood == Mood.HAVE_YOU


func _turn_to(next: Mood) -> void:
	mood = next
	_time = 0.0
	_stuck = 0.0


# ------------------------------------------------------------------ one step

func think(delta: float) -> void:
	_time += delta
	_throw_wait -= delta
	_grab_wait -= delta
	_leap_wait -= delta
	var o := r.orders
	o.move = Vector3.ZERO
	_release_jump(delta)
	_follow_missile(delta)
	if mood == Mood.HAVE_YOU:
		_hold_you(delta)
		return
	if r.moves.doing == RavagerMoves.Doing.STAGGER:
		return
	var foe := _foe()
	if foe == null:
		return
	var at := r.heart(foe)
	_face(at)
	o.aim = at
	var gap := (at - r.global_position).slide(Vector3.UP).length()
	match mood:
		Mood.ARRIVE:
			_arrive(foe, at, gap, delta)
		Mood.ROAR:
			if not _roared and r.body.clip == &"Roar" and r.body.at > HK50.SHEET.at(&"Roar", "hit") - 0.2:
				_roared = true
				Sfx.play_at(&"hk50_roar", r.head_position(), 9.0, 0.02)
				r._shake(r.global_position, 0.9, 26.0)
				EventBus.blast_heard.emit(r, r.global_position, 40.0)
			if r.body.clip != &"Roar" or r.body.at >= HK50.SHEET.at(&"Roar", "free"):
				r.moves._free(0.2)
				_turn_to(Mood.STARE)
		Mood.HUNT:
			_hunt(foe, at, gap, delta)
		Mood.STARE:
			if _time > cfg.stare_seconds:
				_turn_to(Mood.CHARGE)
				_way = (at - r.global_position).slide(Vector3.UP).normalized()
				r.moves.galloping = true
		Mood.CHARGE:
			_charge(foe, at, gap, delta)
		Mood.FLURRY:
			_flurry(at, gap)
		Mood.CIRCLE:
			_circle(at, gap, delta)
		Mood.FETCH:
			_fetch(delta)
		Mood.AIM:
			_aim_throw(delta)


## You, or whoever it's been turned on.
func _foe() -> Node3D:
	if not r.hacked:
		var rival := r.get_tree().get_first_node_in_group(&"hacked_hunters") as HunterKiller
		if rival and rival.operational():
			return rival
		return r.player if is_instance_valid(r.player) and not r.player.dead else null
	var best: Node3D
	var least := INF
	for who: Node3D in r.foes():
		if not r.heart(who).is_finite() or who is TargetDummy:
			continue
		var man := who as Enemy
		if man and man.out_of_fight():
			continue
		var d := who.global_position.distance_to(r.global_position)
		if d < least:
			least = d
			best = who
	return best


func _face(at: Vector3) -> void:
	var to := at - r.global_position
	r.orders.yaw = atan2(-to.x, -to.z)
	r.orders.pitch = clampf(atan2(to.y - 1.5, to.slide(Vector3.UP).length()), -0.6, 0.7)


func _sees(at: Vector3) -> bool:
	return r.clear_path(r.head_position(), at)


## Nothing knee high in the way of half a ton at full tilt.
func _open_run(at: Vector3) -> bool:
	var from := r.global_position + Vector3.UP * 0.55
	var to := Vector3(at.x, from.y, at.z)
	var side := (to - from).normalized().cross(Vector3.UP) * 0.55
	var space := r.get_world_3d().direct_space_state
	for off: Vector3 in [side, -side]:
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(from + off, to + off, RavagerMoves.SOLID)).is_empty():
			return false
	return true


# ------------------------------------------------------------------ getting there

## Along the floor it can walk on, straight when it can.
func _go_to(at: Vector3, delta: float, speed := 1.0) -> void:
	var o := r.orders
	_path_in -= delta
	if _path_in <= 0.0 or not _to.is_finite():
		_path_in = REPATH
		_to = at
		r.nav.target_position = at
	var gap := (at - r.global_position).slide(Vector3.UP)
	var way := gap
	if absf(at.y - r.global_position.y - 1.2) > 1.6 or gap.length() > 11.0 or not _sees(at):
		way = (r.nav.get_next_path_position() - r.global_position).slide(Vector3.UP)
		if way.length() < 0.15:
			way = gap
	if _round_left > 0.0:
		_round_left -= delta
		if way.angle_to(gap) < 0.35:
			way = gap.rotated(Vector3.UP, _side * 1.45)
	o.move = way.normalized() * speed
	# Something in the way it can go over but not round.
	if r.velocity.slide(Vector3.UP).length() < 1.2 and r.moves.doing == RavagerMoves.Doing.FREE:
		_stuck += delta
		if _stuck > STUCK_S:
			_stuck = 0.0
			_leap_at(at)
	else:
		_stuck = maxf(0.0, _stuck - delta * 2.0)


func _leap_at(at: Vector3, wound := 0.42) -> void:
	# From the same spot as last time: that one didn't get it anywhere.
	if _leapt_from.distance_to(r.global_position) < 1.5:
		_round_left = 2.2
		_side = -_side
		_leap_wait = 4.0
		_leapt_from = Vector3.INF
		return
	_leapt_from = r.global_position
	_leap_wait = 1.5
	r.orders.aim = at - Vector3.UP * 1.2
	r.orders.press(RavagerMoves.JUMP)
	_jump_in = wound


func _release_jump(delta: float) -> void:
	if _jump_in >= 0.0:
		_jump_in -= delta
		if _jump_in < 0.0:
			r.orders.let_go(RavagerMoves.JUMP)


# ------------------------------------------------------------------ moods

## In at a gallop. Then it rears up where you can all see it.
func _arrive(foe: Node3D, at: Vector3, gap: float, delta: float) -> void:
	r.moves.galloping = gap > 7.0
	if r.hacked:
		_turn_to(Mood.HUNT)
		return
	if gap < 9.5 and _sees(at) and r.is_on_floor():
		_turn_to(Mood.ROAR)
		r.velocity *= 0.2
		r.moves._blow = null
		r.moves._struck = false
		r.moves._go(RavagerMoves.Doing.BLOW)
		r.moves._lunge = Vector3.ZERO
		r.body.act(&"Roar", 0.12)
		_roared = false
		Sfx.play_at(&"hk50_huff", r.head_position(), 4.0)
		Sfx.play_at(&"hk50_creak", r.chest_position(), 2.0)
		return
	_go_to(at if foe else r.global_position, delta)


func _hunt(foe: Node3D, at: Vector3, gap: float, delta: float) -> void:
	var o := r.orders
	var seen := _sees(at)
	var level := absf(at.y - 1.2 - r.global_position.y) < 1.7
	_lost = 0.0 if seen and gap < 14.0 else _lost + delta
	r.moves.galloping = gap > 8.0 and r.hacked
	if gap < 3.4 and seen and level:
		_begin_flurry(foe)
		return
	# Up somewhere it can't walk to, or keeping its distance: somebody goes over instead.
	if not r.hacked and _throw_wait <= 0.0 and gap > cfg.throw_range.x and gap < cfg.throw_range.y and (seen or not level):
		_quarry = _somebody()
		if _quarry:
			_turn_to(Mood.FETCH)
			return
	if not level and seen and gap < 13.0 and _time > 0.7 and _leap_wait <= 0.0:
		_leap_at(at, 0.6)
		_time = 0.0
		return
	if seen and level and gap > 5.5 and not _open_run(at):
		# Crates, a car, a bar: it goes over them, and you can see it's about to.
		if _time > 0.45 and _leap_wait <= 0.0 and r.is_on_floor():
			_time = -0.6
			_leap_at(at, 0.5)
			return
	elif seen and level and gap > 7.0:
		if r.hacked:
			_turn_to(Mood.CHARGE)
			_way = (at - r.global_position).slide(Vector3.UP).normalized()
			r.moves.galloping = true
			return
		Sfx.play_at(&"hk50_huff", r.head_position(), 4.0)
		_turn_to(Mood.STARE)
		return
	if seen and gap > 4.2 and gap < 9.0 and _time > 0.5 and _leap_wait <= 0.0 and r.is_on_floor():
		_time = 0.0
		if r._rng.randf() < 0.4:
			_leap_at(at, 0.45)
			return
	_go_to(at, delta)
	if o.move == Vector3.ZERO and _lost > 4.0:
		_leap_at(at, 0.6)


## Head down and straight. It steers like half a ton: step aside.
func _charge(foe: Node3D, at: Vector3, gap: float, delta: float) -> void:
	var o := r.orders
	var to := (at - r.global_position).slide(Vector3.UP).normalized()
	var most := deg_to_rad(38.0 if gap > 6.0 else 9.0) * delta * (2.5 if r.hacked else 1.0)
	_way = _way.rotated(Vector3.UP, clampf(_way.signed_angle_to(to, Vector3.UP), -most, most))
	r.moves.galloping = true
	o.move = _way
	o.yaw = atan2(-_way.x, -_way.z)
	var past := _way.dot(to) < 0.2
	if gap < 4.3 and not past and r.moves.doing == RavagerMoves.Doing.FREE:
		var roll := r._rng.randf()
		if _grab_wait <= 0.0 and roll < 0.45 and foe is Player:
			_grab_wait = cfg.grab_player_pause
			o.tap(RavagerMoves.GRAB)
			_turn_to(Mood.FLURRY)
			_blows = 0
			_next = 0.9
		elif roll < 0.75:
			_begin_flurry(foe)
		return  # else straight through you
	if past or _time > 3.2 or (_time > 0.4 and r.velocity.slide(Vector3.UP).length() < 2.0):
		_turn_to(Mood.CIRCLE)
		_wait = r._rng.randf_range(cfg.npc_pause.x, cfg.npc_pause.y)


func _begin_flurry(foe: Node3D) -> void:
	_turn_to(Mood.FLURRY)
	_next = 0.0
	_blows = 2 + int(r._rng.randf() * 2.4)
	if foe is Player and _grab_wait <= 0.0 and r._rng.randf() < 0.55:
		_grab_wait = cfg.grab_player_pause
		r.orders.tap(RavagerMoves.GRAB)
		_blows = 1
		_next = 0.7


func _flurry(at: Vector3, gap: float) -> void:
	var o := r.orders
	if gap > 2.2:
		o.move = (at - r.global_position).slide(Vector3.UP).normalized()
	_next -= r.get_physics_process_delta_time()
	if _next > 0.0:
		return
	if _blows <= 0 or gap > 5.0:
		if r.moves.doing == RavagerMoves.Doing.FREE:
			_turn_to(Mood.CIRCLE)
			_wait = r._rng.randf_range(cfg.npc_pause.x, cfg.npc_pause.y) * (0.35 if r.hacked else 1.0)
			_side = -1.0 if r._rng.randf() < 0.5 else 1.0
		return
	_blows -= 1
	var roll := r._rng.randf()
	if roll < 0.58:
		o.tap(RavagerMoves.FIRE)
		_next = 0.44
	elif roll < 0.8:
		o.tap(RavagerMoves.KNIFE)
		_next = 0.62
	else:
		# Both fists up where you can see them, then down.
		o.press(RavagerMoves.HEAVY)
		o.let_go(RavagerMoves.HEAVY)
		_next = 0.95


## A breath, off to one side, watching.
func _circle(at: Vector3, gap: float, delta: float) -> void:
	r.moves.galloping = false
	var away := (r.global_position - at).slide(Vector3.UP).normalized()
	var round := away.cross(Vector3.UP) * _side
	var want := 0.0
	if gap < cfg.circle_range.x:
		want = 1.0
	elif gap > cfg.circle_range.y:
		want = -1.0
	r.orders.move = (round + away * want).normalized() * 0.62
	if r.is_on_wall():
		_side = -_side
	_wait -= delta
	if _wait <= 0.0:
		_turn_to(Mood.HUNT)


# ------------------------------------------------------------------ other people

## The nearest man it could pick up and throw.
func _somebody() -> Enemy:
	var best: Enemy
	var least := 13.0
	for n: Node in r.get_tree().get_nodes_in_group(&"enemies"):
		var man := n as Enemy
		if man == null or not man.alive or man.boss or man.jet or man.clinched or man.tumble.active():
			continue
		var d := man.global_position.distance_to(r.global_position)
		if d < least and absf(man.global_position.y - r.global_position.y) < 1.4 and r.clear_path(r.chest_position(), man.body.chest_position()):
			least = d
			best = man
	return best


func _fetch(delta: float) -> void:
	if r.grip.hand:
		_turn_to(Mood.AIM)
		_lock = Vector3.INF
		return
	if not is_instance_valid(_quarry) or not _quarry.alive or _quarry.clinched or _time > 3.0:
		_throw_wait = 3.0
		_turn_to(Mood.HUNT)
		return
	var at := _quarry.body.chest_position()
	_face(at)
	r.moves.galloping = true
	var gap := (at - r.global_position).slide(Vector3.UP).length()
	if gap > 1.9:
		_go_to(at, delta)
	if gap < 2.7 and r.moves.doing == RavagerMoves.Doing.FREE:
		r.orders.tap(RavagerMoves.GRAB)


## Him over its head, its eyes on you, and a ring on the ground where he's going.
func _aim_throw(_delta: float) -> void:
	if r.grip.hand == null:
		if _time > 0.3:
			_turn_to(Mood.CIRCLE)
			_wait = cfg.npc_pause.x
		return
	var you := r.player
	if not _lock.is_finite():
		if _time < 0.35:
			return
		_lock = you.camera().global_position - Vector3.UP * 0.4 + you.velocity * 0.12
		GrenadierLob.mark(r.get_parent(), GrenadierLob.ground(r.get_world_3d().direct_space_state, _lock), 1.1, cfg.throw_warning + 0.5)
		Sfx.play_at(&"hk50_huff", r.head_position(), 5.0)
		_time = 0.35
	_face(_lock)
	r.orders.aim = _lock
	if _time > 0.35 + cfg.throw_warning and r.grip.idle():
		_missile = r.grip.hand
		_missile_left = 1.9
		_throw_wait = r._rng.randf_range(9.0, 15.0)
		r.orders.tap(RavagerMoves.GRAB)
		_time = -0.6
		_lock = _lock + Vector3.UP * 0.0


## Is he going to hit you with him? He hits like a man thrown at you.
func _follow_missile(delta: float) -> void:
	if _missile == null:
		return
	_missile_left -= delta
	if _missile_left <= 0.0 or not is_instance_valid(_missile) or _missile.body.gibbed or _missile.body.embedded():
		_missile = null
		return
	if _missile == r.grip.hand or not _missile.body.ragdolling:
		return
	var v := _missile.body.mass_velocity()
	var you := r.player
	if v.length() < 8.0 or you.dead or you.piloting:
		return
	var at := _missile.body.mass_centre()
	var mid := you.global_position + Vector3.UP * 0.95
	if Geometry3D.get_closest_point_to_segment(mid, at, at + v * delta).distance_to(mid) > 1.0:
		return
	you.on_melee_hit(r, cfg.missile_damage, v.normalized(), cfg.missile_push)
	you.add_shake(0.9)
	Sfx.play_at(&"hk50_blow", at, 3.0)
	Sfx.play_at(&"impact_flesh", at, 4.0)
	_missile.body.fling(v * 0.25 + Vector3.UP * 1.5)
	_missile = null


# ------------------------------------------------------------------ its hand round your throat

## Lifted to its face. The RK-8 takes at once from here. Without it you hammer
## RT; without that, you're thrown.
func take_you() -> void:
	var you := r.player
	if has_you() or you.dead or you.piloting or you.invulnerable or you.seized_by:
		return
	you.clinch.cancel()
	you._end_dropkick_immediate()
	you.move_state = Player.MoveState.NORMAL
	you.stop_sprint()
	you.velocity = Vector3.ZERO
	you.move_lock = true
	you.seized_by = r
	you.add_shake(0.8)
	Rumble.pulse(Vector3(0.6, 0.9, 0.2), Rumble.Rank.GUN)
	r.grip.phase = RavagerGrip.Phase.NONE
	r.moves._go(RavagerMoves.Doing.HANDS)
	r.body.act(&"Hold", 0.16)
	_turn_to(Mood.HAVE_YOU)
	_held_s = 0.0
	_presses = 0
	_squeezes = 0
	_throwing = false
	Sfx.play_at(&"hk50_grab", r.body.grasp(), 5.0)
	Sfx.play_at(&"hk50_huff", r.head_position(), 5.0)


## 0..1 of the way to breaking its grip, and how much of the time is left (HUD).
func escape() -> Vector2:
	return Vector2(float(_presses) / cfg.hold_player_presses, clampf(1.0 - _held_s / cfg.hold_player_seconds, 0.0, 1.0))


func _hold_you(delta: float) -> void:
	var you := r.player
	if not is_instance_valid(you) or you.dead or you.seized_by != r:
		let_you_go()
		_turn_to(Mood.CIRCLE)
		return
	var real := TimeControl.real_delta(delta)
	_held_s += real
	r.velocity = Vector3(0, r.velocity.y, 0)
	r.moves._go(RavagerMoves.Doing.HANDS)
	r.grip.phase = RavagerGrip.Phase.ROAR if not _throwing else RavagerGrip.Phase.THROW
	# Your throat in its hand, your eyes a hand above it, looking into its.
	var front := r.global_basis.z
	var eye := you.camera().global_position
	var goal := r.body.grasp() + Vector3.UP * 0.20 + front * 0.16
	you.velocity = Vector3.ZERO
	you.global_position += (goal - eye) * minf(1.0, delta * lerpf(9.0, 26.0, clampf(_held_s * 4.0, 0.0, 1.0)))
	if not _throwing:
		var look := r.head_position() - you.camera().global_position
		you.set_view(lerp_angle(you.yaw, atan2(-look.x, -look.z), minf(1.0, real * 8.0)),
				lerpf(you.pitch, atan2(look.y, look.slide(Vector3.UP).length()), minf(1.0, real * 8.0)))
		if you.input_enabled and Input.is_action_just_pressed(&"fire"):
			_presses += 1
			you.add_shake(0.22)
			r.body.jolt(Vector3(0.1, 0, -0.12))
			Rumble.pulse(Vector3(0.3, 0.55, 0.06), Rumble.Rank.GUN)
			Sfx.play_at(&"hk50_creak", r.body.grasp(), -4.0)
		var due := int(_held_s / (cfg.hold_player_seconds / 3.0))
		if due > _squeezes and due < 3:
			_squeezes = due
			you.take_damage(cfg.hold_player_damage * 0.25, -front)
			you.add_shake(0.6)
			Sfx.play_at(&"hk50_servo", r.chest_position(), 3.0)
			Sfx.play_at(&"clinch_crunch", r.body.grasp(), -4.0)
		if _presses >= cfg.hold_player_presses:
			let_you_go()
			you.velocity = front * 5.0 + Vector3.UP * 3.0
			r.moves.stagger(-front * 3.0)
			Sfx.play_at(&"impact_metal", r.body.grasp(), 5.0)
			_turn_to(Mood.CIRCLE)
			_wait = cfg.npc_pause.y
			return
		if _held_s >= cfg.hold_player_seconds:
			_throwing = true
			r.body.act(&"Hurl", 0.05)
			Sfx.play_at(&"hk50_huff", r.head_position(), 6.0)
		return
	if r.body.passed("go"):
		var way := front
		let_you_go()
		you.velocity = way * cfg.hold_player_throw + Vector3.UP * 5.5
		you.take_damage(cfg.hold_player_damage * 0.5, -way)
		you.add_shake(1.0)
		Rumble.pulse(Vector3(0.8, 1.0, 0.25), Rumble.Rank.GUN)
		Sfx.play_at(&"hk50_swing", r.chest_position(), 6.0)
		_turn_to(Mood.CIRCLE)
		_wait = cfg.npc_pause.y


## However that ended, you have your legs back.
func let_you_go() -> void:
	if is_instance_valid(r.player) and r.player.seized_by == r:
		r.player.seized_by = null
		r.player.move_lock = false
		r.player.velocity = Vector3.ZERO
	if has_you():
		r.grip.phase = RavagerGrip.Phase.NONE
		_turn_to(Mood.CIRCLE)
		_wait = 1.0
