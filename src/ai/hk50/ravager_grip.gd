class_name RavagerGrip
extends RefCounted
## Whoever it has hold of (docs/design.md §8.8l): one man by the neck in its
## left hand, another in its tail. A held man is a real body, limp and kicking,
## hung by the neck from the hand's own bones, so everything the arm does he
## feels: every punch swings him, a sprint trails him, and at the end of a throw
## he already has the hand's speed.

enum Phase { NONE, REACH, HOLD, PUNCH, WIND, THROW, CLUB, CHOKE_AIR, CHOKE_LAND, TAIL, ROAR, DROP, RAM }

const BLOWS: Array[StringName] = [&"HoldGut", &"HoldGut", &"HoldJaw"]
const NECK_UP := 0.17
## How high on a wall a hurled man goes in, at least (m, his middle).
const WALL_HEIGHT := 1.15
const TRUNK: Array[StringName] = [&"chest", &"spine", &"hips"]
## Carried, he goes with the machine and hangs, instead of flying round its hand
## and across the pilot's sight. A blow still swings him.
const CARRIED: Array[Phase] = [Phase.REACH, Phase.HOLD, Phase.PUNCH, Phase.TAIL, Phase.ROAR]
const SETTLE := 5.5
const LEGS: Array[StringName] = [&"thigh.L", &"thigh.R", &"shin.L", &"shin.R"]
## How hard the run blows his legs out and back (m/s², at a gallop).
const TRAIL := Vector2(4.0, 5.0)
## Seconds a body it let go of can't be hit by the hand that threw it.
const CLEAR_S := 0.25

var r: Ravager
var cfg: RavagerConfig
var rig: HK50
var hand: Enemy
var tail: Enemy
var phase := Phase.NONE
## What RB would do right now, and how far it's over-wound.
var kind := &"hurl"
var over := 0.0

var _done := false
var _blow := 0
var _blow_left := 0.0
var _club_back := false
var _target: Node3D
var _lunge := Vector3.ZERO
var _kind_in := 0.0
var _masks: Dictionary[PhysicalBone3D, int] = {}
## Where the hand (or the tail) that has him was a step ago, and how far it went.
var _hand_was: Dictionary[Enemy, Vector3] = {}
var _hand_went: Dictionary[Enemy, Vector3] = {}
var _ease: Dictionary[Enemy, float] = {}
var _crush_n := Vector3.ZERO
var _spun := 0.0
var _last_yaw := 0.0
var _went := Vector3.ZERO
var _turned := 0.0
var _yaw_was := 0.0
var _turned_was := 0.0


func _init(robot: Ravager) -> void:
	r = robot
	cfg = robot.ravager
	rig = robot.body


func has(who: Node) -> bool:
	return who != null and (who == hand or who == tail)


func idle() -> bool:
	return phase == Phase.NONE or phase == Phase.HOLD


## Whatever it was doing has happened: something else may begin.
func may_cut() -> bool:
	return idle() or _done


func legs() -> float:
	match phase:
		Phase.THROW:
			return 0.45 if not _done else 0.7
		Phase.REACH:
			return 0.5
		Phase.CHOKE_LAND, Phase.ROAR:
			return 0.2
		Phase.CLUB, Phase.PUNCH:
			return 0.65
	return 1.0


# ------------------------------------------------------------------ buttons

## Takes a waiting button if it can do something with it now.
func pick(o: RavagerOrders) -> bool:
	if hand == null:
		if o.take(RavagerMoves.GRAB):
			# Nobody in reach: the one in its tail goes over its head at them.
			if tail and _pick_man() == null:
				_throw()
			else:
				_reach()
			return true
		if tail and o.take(RavagerMoves.KNIFE):
			r.kills.ask(tail)
			return true
		if tail and (o.take(RavagerMoves.TAIL) or o.take(&"active_select_1") or o.take(&"active_select_3")):
			_from_tail()
			return true
		return false
	var ready := idle() or rig.at >= HK50.SHEET.at(rig.clip, "free", 0.2)
	if o.take(RavagerMoves.GRAB):
		_throw()
		return true
	if not ready:
		return false
	if o.take(RavagerMoves.FIRE):
		_punch()
	elif o.take(RavagerMoves.HEAVY):
		_club()
	elif o.take(RavagerMoves.KNIFE):
		r.kills.ask(hand)
	elif o.take(RavagerMoves.TAIL) or o.take(&"active_select_1") or o.take(&"active_select_3"):
		_to_tail()
	elif o.take(RavagerMoves.ROAR):
		_begin(Phase.ROAR, &"RoarFace")
	elif o.take(&"active_select_2"):
		_begin(Phase.DROP, &"Drop")
	else:
		return false
	return true


func _begin(next: Phase, clip: StringName, blend := 0.06) -> void:
	phase = next
	_done = false
	rig.act(clip, blend, r.moves.pace())


# ------------------------------------------------------------------ taking hold

func _reach() -> void:
	_target = _pick_man()
	var broken := _target as Enemy
	if broken and (broken.tumble.is_broken() or PlayerExecution.is_broken(broken)):
		r.kills.ask(broken)
		return
	_begin(Phase.REACH, &"Grab" if _target else &"GrabMiss", 0.05)
	_lunge = Vector3.ZERO
	if _target:
		var to := (r.heart(_target) - r.global_position).slide(Vector3.UP)
		_lunge = to.normalized() * clampf((to.length() - 1.0) / maxf(rig.until("hit"), 0.03), -2.0, 17.0)
	else:
		_lunge = r.orders.heading() * 6.0
	Sfx.play_at(&"hk50_swing", r.chest_position(), -5.0)
	Sfx.play_at(&"hk50_servo", r.chest_position(), 0.0)


## Nearest the crosshair in reach. A jet trooper overhead too.
func _pick_man() -> Node3D:
	var best: Node3D
	var least := INF
	var look := r.orders.line() if r.piloted else r.global_basis.z
	var eye := r.global_position + Vector3.UP * 1.6
	for who: Node3D in r.foes(not r.hacked):
		var at := r.heart(who)
		if not at.is_finite() or has(who) or who is TargetDummy:
			continue
		var off := at - eye
		var flat := off.slide(Vector3.UP)
		if flat.length() > cfg.grab_reach or absf(off.y) > 2.7:
			continue
		var turn := rad_to_deg(look.slide(Vector3.UP).angle_to(flat)) if flat.length() > 0.7 else 0.0
		if turn > cfg.grab_arc_deg * 0.5 or not r.clear_path(r.chest_position(), at):
			continue
		var cost := flat.length() + turn * 0.045
		if cost < least:
			least = cost
			best = who
	return best


func _close_hand() -> void:
	var who := _target if is_instance_valid(_target) and r.heart(_target).is_finite() else _pick_man()
	_target = null
	if who == null or (r.heart(who) - r.global_position).slide(Vector3.UP).length() > cfg.grab_reach:
		return
	var man := who as Enemy
	if man and man.boss == null and take(man):
		Sfx.play_at(&"hk50_grab", rig.grasp(), 3.0)
		r.impulse(0.4)
		if r.piloted:
			TimeControl.hitstop(0.035, 0.12)
		return
	var you := who as Player
	if you and not r.hacked:
		r.brain.take_you()
		return
	# Too big for one hand, or too small: it hits it instead.
	var out := (r.heart(who) - r.global_position).slide(Vector3.UP).normalized()
	r.smash(who, cfg.jab, out * cfg.jab.push + Vector3.UP * cfg.jab.lift)
	Sfx.play_at(&"hk50_blow", r.heart(who) if r.heart(who).is_finite() else r.chest_position(), 1.0)
	r.impulse(cfg.jab.shock)


## Up by the neck.
func take(man: Enemy) -> bool:
	if not _hold_of(man):
		return false
	if hand:
		_lose(hand)
	hand = man
	phase = Phase.HOLD if phase != Phase.REACH else phase
	_blow = 0
	return true


## The tail's own reflex: whoever the lash finds, it keeps.
func tail_takes(man: Enemy) -> bool:
	if tail or man.boss or not man.alive or has(man) or not _hold_of(man):
		return false
	tail = man
	Sfx.play_at(&"hk50_grab", rig.tail_grasp(), 0.0)
	return true


func _hold_of(man: Enemy) -> bool:
	if not man.clinch_grab(r):
		return false
	var body := man.body
	body.begin_tumble(9.8)
	body.tumble_stance(&"choked", 0.0)
	body.crater_from = 0.0
	for bone: StringName in EnemyBody.RAGDOLL:
		var pb := body.ragdoll_body(bone)
		if pb and pb.collision_layer != 0:
			_masks[pb] = pb.collision_mask
			pb.collision_mask = 0
			PhysicsServer3D.body_set_enable_continuous_collision_detection(pb.get_rid(), true)
	_ease[man] = 0.0
	_hand_was.erase(man)
	_hand_went.erase(man)
	return true


## The scene has taken him from the grip.
func lend(man: Enemy) -> void:
	# The puppet already stopped the simulation. Restore the saved masks
	# now so a second hostage can stay in the tail and this one can fall.
	_lose(man)
	phase = Phase.NONE
	over = 0.0
	_done = false


## Out of its hands, however that happened. `man` is loose in the world again.
func _lose(man: Enemy) -> void:
	if man == hand:
		hand = null
	if man == tail:
		tail = null
	_ease.erase(man)
	_hand_was.erase(man)
	_hand_went.erase(man)
	if not is_instance_valid(man):
		return
	for bone: StringName in EnemyBody.RAGDOLL:
		var pb := man.body.ragdoll_body(bone)
		if pb and _masks.has(pb):
			if pb.collision_layer != 0:
				pb.collision_mask = _masks[pb]
			_masks.erase(pb)
	man.body.hold_awake = false
	_out_of_the_wall(man)


## The arm goes through things a body doesn't: nobody's let go of inside a wall.
func _out_of_the_wall(man: Enemy) -> void:
	if man.body.gibbed or not man.body.ragdolling:
		return
	var from := r.global_position + Vector3.UP * 1.5
	var at := man.body.mass_centre()
	var ray := PhysicsRayQueryParameters3D.create(from, at + (at - from).normalized() * 0.25, RavagerMoves.SOLID)
	var hit := r.get_world_3d().direct_space_state.intersect_ray(ray)
	var shift := Vector3.ZERO
	if not hit.is_empty():
		var on: Vector3 = hit["position"]
		shift = (on - at) + (from - on).normalized() * 0.32
	var down := man.body.bone_position(&"hips")
	if down.y + shift.y < r.global_position.y + 0.3:
		shift.y += r.global_position.y + 0.3 - down.y - shift.y
	if shift.length() < 0.02:
		return
	for bone: StringName in EnemyBody.RAGDOLL:
		var pb := man.body.ragdoll_body(bone)
		if pb:
			pb.global_position += shift


func drop_all() -> void:
	for man: Enemy in [hand, tail]:
		if man == null:
			continue
		_lose(man)
		if is_instance_valid(man):
			_let_fall(man, Vector3.ZERO)
	phase = Phase.NONE
	over = 0.0


func _let_fall(man: Enemy, v: Vector3) -> void:
	if man.alive:
		man.clinch_release()
		man.send_flying(v + Vector3.UP * 0.4, Vector3.ZERO, r, 0.1, 9.8, 1.8)
		man.tumble.gentle = true
	elif not man.body.gibbed:
		man.body.fling(v)


# ------------------------------------------------------------------ one step

func step(delta: float) -> void:
	for man: Enemy in [hand, tail]:
		if man and (not is_instance_valid(man) or man.body.gibbed or man.in_scene):
			_lose(man)
	if hand == null and phase in [Phase.HOLD, Phase.PUNCH, Phase.WIND, Phase.CHOKE_AIR]:
		phase = Phase.NONE
	_blow_left -= delta
	if _blow_left < 0.0:
		_blow = 0
	_spun = lerpf(_spun, wrapf(r.orders.yaw - _last_yaw, -PI, PI) / maxf(delta, 0.001), 0.2)
	_last_yaw = r.orders.yaw
	if hand or tail:
		_kind_in -= delta
		if _kind_in <= 0.0 and phase != Phase.THROW:
			_kind_in = 0.1
			kind = _choose()
	if not r.kills.busy():
		_run_phase(delta)
	_turned = wrapf(r.rotation.y - _yaw_was, -PI, PI) / maxf(delta, 0.001)
	if hand:
		_hang(hand, rig.grasp(true), delta, true)
	if tail:
		_hang(tail, rig.tail_grasp(), delta, false)
	_yaw_was = r.rotation.y
	_turned_was = _turned
	_went = r.velocity


func _run_phase(delta: float) -> void:
	match phase:
		Phase.REACH:
			if not _done:
				r.velocity = Vector3(_lunge.x, r.velocity.y, _lunge.z)
				if rig.passed("hit"):
					_done = true
					_close_hand()
			elif rig.done() or rig.at >= HK50.SHEET.at(rig.clip, "free", 0.3):
				_settle()
		Phase.PUNCH:
			if rig.passed("hit"):
				_done = true
				_land_blow()
			if _done and hand and r.orders.held(RavagerMoves.FIRE) > 0.17 and rig.clip != &"HoldBlast" and rig.at > HK50.SHEET.at(rig.clip, "hit") + 0.06:
				_begin(Phase.WIND, &"HoldWind", 0.08)
				over = 0.0
				return
			if rig.done() or (_done and rig.at > HK50.SHEET.at(rig.clip, "free") + 0.08):
				_settle()
		Phase.WIND:
			if rig.clip == &"HoldWind" and rig.done():
				rig.act(&"HoldWindLoop", 0.08)
			over = minf(1.0, over + delta / cfg.haymaker_full)
			if r.orders.held(RavagerMoves.FIRE) < 0.0:
				_begin(Phase.PUNCH, &"HoldBlast", 0.04)
				r.moves.landing = Vector3.INF
				Sfx.play_at(&"hk50_swing", r.chest_position(), 2.0)
		Phase.THROW:
			_run_throw(delta)
		Phase.CLUB:
			if rig.passed("hit"):
				_done = true
				_club_lands()
			if rig.done() or (_done and rig.at > HK50.SHEET.at(rig.clip, "free")):
				_settle()
		Phase.CHOKE_LAND:
			_done = rig.at > HK50.SHEET.at(rig.clip, "hit") + 0.1
			if rig.done() or rig.at > HK50.SHEET.at(rig.clip, "free") + 0.1:
				_settle()
		Phase.TAIL:
			if rig.passed("go"):
				_done = true
				_swap()
			if rig.done():
				_settle()
		Phase.ROAR:
			if rig.passed("hit"):
				_done = true
				_roar_at_him()
			if rig.done() or rig.at > HK50.SHEET.at(rig.clip, "free"):
				_settle()
		Phase.DROP:
			if rig.passed("go"):
				_done = true
				var man := hand
				if man:
					_lose(man)
					_let_fall(man, r.velocity * 0.6 + r.global_basis.z * 1.2)
			if rig.done() or rig.at > HK50.SHEET.at(rig.clip, "free"):
				_settle()
		Phase.RAM:
			if rig.done() or rig.at > 0.25:
				_settle()


func _settle() -> void:
	phase = Phase.HOLD if hand else Phase.NONE
	over = 0.0
	_done = false


## He hangs from the point `at` by his neck (or his middle, from the tail),
## turned to face it. The rest of him is weight.
func _hang(man: Enemy, at: Vector3, delta: float, by_neck: bool) -> void:
	var body := man.body
	if not man.alive and body.tumbling:
		body.let_tumble_go()
	if not man.alive:
		body.hold_awake = true
		if body.frozen:
			body.unfreeze()
	var bone: StringName = &"chest" if by_neck else &"spine"
	var pb := body.ragdoll_body(bone)
	if pb == null or pb.collision_layer == 0:
		bone = &"hips"
		pb = body.ragdoll_body(bone)
	if pb == null:
		return
	var k: float = _ease.get(man, 1.0)
	k = minf(1.0, k + delta * 7.0)
	_ease[man] = k
	var held := pb.global_position + pb.global_basis.y.normalized() * (NECK_UP if by_neck else 0.0)
	# Where the hand will be when he's drawn, a step from now, not where it is.
	var seen: Vector3 = _hand_was.get(man, at)
	var before: Vector3 = _hand_went.get(man, Vector3.ZERO)
	var went := at - seen - r.velocity * delta
	if went.length() > 2.5:
		went = Vector3.ZERO
	_hand_was[man] = at
	_hand_went[man] = went
	var quick := clampf((went.length() - 0.05) / 0.1, 0.0, 1.0)
	at += (went + (went - before).limit_length(0.5) * 0.7) * quick
	var go := r.velocity + (at - held) / maxf(delta, 0.001) * lerpf(0.25, 0.92, k)
	var was := pb.linear_velocity
	pb.linear_velocity = go.limit_length(64.0)
	var change := pb.linear_velocity - was
	# The trunk comes with it: a neck isn't a rope. When the arm really goes, all
	# of him does, or his own weight holds him back out of the hand.
	var whip := clampf((change.length() - 3.0) / 7.0, 0.0, 1.0)
	for part: StringName in EnemyBody.RAGDOLL:
		var other := body.ragdoll_body(part)
		if other and other != pb and other.collision_layer != 0:
			var share := lerpf(0.55, 0.97, whip) if part in TRUNK else 0.86 * whip
			other.linear_velocity += change * share
	var face := Basis(Vector3.UP, r.rotation.y + (PI if by_neck else 0.0)) * Basis(Vector3.RIGHT, 0.12 if by_neck else 0.9)
	if by_neck and phase in CARRIED:
		_carry(body, pb, face, delta)
	var slammed := by_neck and phase == Phase.CHOKE_LAND and rig.at < HK50.SHEET.at(rig.clip, "free")
	if slammed:
		# On his back under its arm, his feet between its own.
		var front := r.global_basis.z
		face = Basis(front.cross(Vector3.UP), front, Vector3.UP).orthonormalized()
		var seat := body.ragdoll_body(&"hips")
		if seat and seat.collision_layer != 0:
			var goal := Vector3(at.x, r.global_position.y + 0.14, at.z) - front * 0.55
			seat.linear_velocity = ((goal - seat.global_position) / maxf(delta, 0.001) * 0.6).limit_length(34.0)
	var rest := body.skeleton.get_bone_global_rest(body.skeleton.find_bone(bone)).basis.orthonormalized()
	var turn := (face * rest * pb.global_basis.orthonormalized().inverse()).get_rotation_quaternion()
	if turn.w < 0.0:
		turn = -turn
	var err := turn.get_axis() * turn.get_angle() if turn.get_angle() > 0.001 else Vector3.ZERO
	pb.angular_velocity = pb.angular_velocity.lerp(err * (24.0 if slammed else 11.0 if man.alive else 7.0), 0.8 if slammed else 0.5)
	if man.alive:
		var t := TumbleConfig.shared()
		body.flex(t.tone_air * (1.4 if by_neck else 0.8), t.muscle_rate, delta)
		man.velocity = Vector3.ZERO
	var hips := body.ragdoll_body(&"hips").global_position
	man.global_position = Vector3(hips.x, hips.y - 0.95 * man.config.body_scale, hips.z)


func _carry(body: EnemyBody, held: PhysicalBone3D, face: Basis, delta: float) -> void:
	var calm := 1.0 - exp(-SETTLE * delta)
	var fast := clampf(r.velocity.length() / 12.0, 0.0, 1.0)
	var trail := (r.global_basis.x * TRAIL.x - r.global_basis.z * TRAIL.y) * fast * delta
	for part: StringName in EnemyBody.RAGDOLL:
		var other := body.ragdoll_body(part)
		if other == null or other == held or other.collision_layer == 0:
			continue
		var out := other.global_position - r.global_position
		var now := r.velocity + Vector3.UP.cross(out) * _turned
		var then := _went + Vector3.UP.cross(out) * _turned_was
		var v := other.linear_velocity + (now - then).limit_length(6.0) * 0.9
		other.linear_velocity = v.lerp(now, calm) + (trail if part in LEGS else Vector3.ZERO)
	var seat := body.ragdoll_body(&"hips")
	if seat and seat != held and seat.collision_layer != 0:
		var rest := body.skeleton.get_bone_global_rest(body.skeleton.find_bone(&"hips")).basis.orthonormalized()
		var turn := (face * rest * seat.global_basis.orthonormalized().inverse()).get_rotation_quaternion()
		if turn.w < 0.0:
			turn = -turn
		if turn.get_angle() > 0.05:
			seat.angular_velocity = seat.angular_velocity.lerp(turn.get_axis() * turn.get_angle() * 6.0, 0.22)


## Nothing it walks into goes through the man in front of it.
func guard(v: Vector3) -> Vector3:
	if hand == null:
		return v
	var flat := v.slide(Vector3.UP)
	if flat.length() < 0.3:
		return v
	var way := flat.normalized()
	if way.dot(r.global_basis.z) < 0.35:
		return v
	var from := r.global_position + Vector3.UP * 1.35
	var ray := PhysicsRayQueryParameters3D.create(from, from + way * (1.42 + flat.length() / 60.0), RavagerMoves.SOLID)
	var hit := r.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty():
		return v
	var n: Vector3 = hit["normal"]
	if absf(n.y) > 0.4:
		return v
	var into := -flat.dot(n)
	if into > cfg.trample_speed:
		ram_wall(n, into)
	return v + n * maxf(0.0, into)


# ------------------------------------------------------------------ while it has him

func _punch() -> void:
	var clip := BLOWS[_blow % BLOWS.size()]
	_blow += 1
	_blow_left = 1.0
	_begin(Phase.PUNCH, clip, 0.04)
	Sfx.play_at(&"hk50_swing", r.chest_position(), -5.0)
	Sfx.play_at(&"hk50_piston", r.chest_position(), -6.0)


func _land_blow() -> void:
	if hand == null:
		return
	if rig.clip == &"HoldBlast":
		_blast()
		return
	var jaw := rig.clip == &"HoldJaw"
	beat(hand, cfg.hold_jaw if jaw else cfg.hold_gut, &"head" if jaw else &"chest")


## A fist into a man who can't go anywhere.
func beat(man: Enemy, blow: RavagerBlow, zone: StringName, scale := 1.0) -> void:
	var way := (r.global_basis.z + Vector3.UP * blow.lift / maxf(blow.push, 1.0)).normalized()
	var at := man.body.head_position() if zone == &"head" else man.body.chest_position() - Vector3.UP * 0.18
	var part := man.body.ragdoll_body(zone if zone == &"head" else &"spine")
	if part:
		part.linear_velocity += way * blow.push * 1.6
		part.angular_velocity += r.global_basis.x * (-14.0 if zone == &"head" else 6.0)
	man.body.flinch(way, 3.0, zone == &"head")
	hurt(man, blow.damage * scale, zone)
	Sfx.play_at(&"hk50_blow", at, 1.0 if zone != &"head" else 4.0, 0.07)
	Sfx.play_at(&"impact_flesh", at, 2.0)
	r.impulse(blow.shock)
	rig.jolt(Vector3(0, 0, -0.1))
	r.moves.stop(blow)
	if zone == &"head":
		mouth_blood(man, way, 1.0)
		Gore.spray(at, way + Vector3.UP * 0.2, 1.2, 9)
	else:
		mouth_blood(man, -way * 0.4 + Vector3.UP * 0.5, 0.45)
	if not man.alive and r._rng.randf() < blow.tear and zone == &"head" and Gore.is_maximum():
		man.sever(&"head", way * 7.0 + Vector3.UP * 3.0, true)


## What comes out of him when the air's knocked out of him.
static func mouth_blood(man: Enemy, way: Vector3, much: float) -> void:
	var head := man.body.head_position()
	if man.body.severed.has(&"head"):
		return
	var facing := man.body.chest_facing()
	var mouth := head + facing * 0.09 - Vector3.UP * 0.03
	Gore.spray(mouth, (way + facing * 0.6).normalized(), 0.55 * much, 3 + int(6.0 * much))
	Gore.mist(mouth, way.normalized(), 0.5 * much)


## True if it killed him.
func hurt(man: Enemy, damage: float, zone: StringName) -> bool:
	if not man.alive:
		return true
	var hit := BallisticHit.new()
	hit.shooter = r
	hit.weapon = r._hands
	hit.point = man.body.chest_position()
	hit.direction = r.global_basis.z
	hit.normal = -hit.direction
	hit.damage = DamageInfo.new()
	hit.damage.type = DamageInfo.Type.BLUNT
	hit.damage.amount = damage
	hit.damage.source = r
	hit.damage.zone = zone
	hit.damage.point = hit.point
	EventBus.damage_applied.emit(hit.damage, man)
	var dead := man.struck(damage, r, zone)
	if man.alive or man == hand or man == tail:
		EventBus.target_hit.emit(&"kill" if dead else &"body", hit)
	return dead


func _blast() -> void:
	var man := hand
	var blow := cfg.hold_blast
	var line := _aim_from(man)
	var push := line * blow.push * lerpf(0.75, 1.05, over) + Vector3.UP * blow.lift
	_lose(man)
	hurt(man, blow.damage * lerpf(0.7, 1.1, over), &"chest")
	mouth_blood(man, line, 1.4)
	_send(man, push, line.cross(Vector3.UP).normalized() * blow.spin, 9.8, 2.8, over < 0.8)
	Gore.spray(man.body.chest_position(), line + Vector3.UP * 0.2, 1.6, 12)
	Sfx.play_at(&"hk50_blow", rig.grasp(false), 7.0, 0.04)
	Fx.explosion_fx().wall_ring(man.body.chest_position(), -line, 1.3)
	r.impulse(1.0)
	rig.jolt(Vector3(0, 0, -0.3))
	r.moves.stop(blow)


func _aim_from(man: Enemy) -> Vector3:
	var from := man.body.mass_centre() if man.body.ragdolling else man.body.chest_position()
	if r.orders.aim.is_finite() and r.orders.aim.distance_to(from) > 1.5 and (r.orders.aim - from).dot(r.orders.line()) > 0.0:
		return (r.orders.aim - from).normalized()
	return r.orders.line()


## Swung by the neck at everybody else.
func _club() -> void:
	_begin(Phase.CLUB, &"ClubBack" if _club_back else &"Club", 0.05)
	_club_back = not _club_back
	Sfx.play_at(&"hk50_swing", r.chest_position(), 3.0)


func _club_lands() -> void:
	var line := r.global_basis.z
	var side := r.global_basis.x * (1.0 if _club_back else -1.0)
	var got := 0
	for who: Node3D in r.moves._reached(cfg.club):
		var out := (line * 0.7 + side * 0.6).normalized()
		r.smash(who, cfg.club, out * cfg.club.push + Vector3.UP * cfg.club.lift)
		r.moves._blood(who, out, cfg.club)
		got += 1
	if hand == null:
		return
	if got == 0:
		var from := r.chest_position()
		var ray := PhysicsRayQueryParameters3D.create(from, from + line * 2.0, RavagerMoves.SOLID)
		var hit := r.get_world_3d().direct_space_state.intersect_ray(ray)
		if hit.is_empty():
			return
		var n: Vector3 = hit["normal"]
		var at: Vector3 = hit["position"]
		var on: Object = hit["collider"]
		WallEmbed.crack(on, at, n, 0.7)
		Gore.splat(at, n, 0.5, side * 4.0)
	Sfx.play_at(&"hk50_blow", hand.body.chest_position(), 4.0)
	Sfx.play_at(&"clinch_crunch", hand.body.chest_position(), 1.0)
	r.impulse(cfg.club.shock)
	r.moves.stop(cfg.club)
	_wear(cfg.club_wear)


## A man isn't much of a club for long.
func _wear(much: float) -> void:
	var man := hand
	mouth_blood(man, -r.global_basis.z, 0.7)
	if man.alive:
		hurt(man, much, &"chest")
	elif Gore.is_maximum() and r._rng.randf() < 0.45:
		var loose: Array[StringName] = [&"shin_L", &"shin_R", &"forearm_L", &"forearm_R", &"upper_arm_R"]
		var seg := loose[r._rng.randi() % loose.size()]
		man.sever(seg, r.global_basis.z * 7.0 + Vector3.UP * 3.0, false)


## Run into somebody with him in front.
func battered() -> void:
	if hand:
		_wear(12.0)


## Into a wall at a run, him first.
func ram_wall(n: Vector3, into: float) -> bool:
	var man := hand
	if man == null or phase == Phase.RAM:
		return false
	_begin(Phase.RAM, &"Crush", 0.05)
	rig.at = HK50.SHEET.at(&"Crush", "go") - 0.02
	_done = true
	var way := (-n).normalized()
	_lose(man)
	hurt(man, cfg.ram.damage * 0.6, &"chest")
	_send(man, way * maxf(into * 1.5, cfg.crater_speed + 3.0) + Vector3.UP * 0.6, Vector3.ZERO, 9.8, 2.6, true)
	r.impulse(cfg.ram.shock)
	r.moves.stop(cfg.ram)
	Sfx.play_at(&"hk50_blow", man.body.chest_position(), 5.0)
	r.velocity *= 0.1
	return true


func choke_air() -> void:
	_begin(Phase.CHOKE_AIR, &"ChokeAir", 0.06)


## Out of the air with him underneath.
func choke_land() -> void:
	if hand == null:
		phase = Phase.NONE
		return
	_begin(Phase.CHOKE_LAND, &"ChokeLand", 0.03)
	var man := hand
	Sfx.play_at(&"clinch_crunch", man.body.chest_position(), 5.0)
	mouth_blood(man, Vector3.UP, 1.5)
	Gore.splat(r.global_position + r.global_basis.z * 1.0 + Vector3.UP * 0.03, Vector3.UP, 0.8)
	hurt(man, cfg.choke_blow.damage, &"chest")


# ------------------------------------------------------------------ the tail

func _to_tail() -> void:
	_begin(Phase.TAIL, &"ToTail", 0.08)


func _from_tail() -> void:
	_begin(Phase.TAIL, &"FromTail", 0.08)


func _swap() -> void:
	var was := hand
	hand = tail
	tail = was
	for man: Enemy in [hand, tail]:
		if man:
			_ease[man] = 0.0
	Sfx.play_at(&"hk50_grab", rig.grasp() if hand else rig.tail_grasp(), -2.0)


func _roar_at_him() -> void:
	Sfx.play_at(&"hk50_roar", r.head_position(), 7.0, 0.03)
	if hand and hand.alive:
		hand.morale = 0.0
		hand.vocal(&"death_scream", 2.0, 0.08)
	r.moves.scare(cfg.watch_radius, 1.35)


# ------------------------------------------------------------------ ten throws

## What RB does with him here, looking there.
func _choose() -> StringName:
	if hand and tail:
		return &"heads"
	if tail and hand == null:
		return &"scorpion"
	var pitch := rad_to_deg(r.orders.pitch)
	var here := r.global_position
	var front := r.orders.heading()
	if pitch < -36.0:
		return &"edge" if _drop_ahead(here, front) else &"spike"
	if pitch > 36.0:
		return &"sky"
	var from := here + Vector3.UP * 1.4
	var ray := PhysicsRayQueryParameters3D.create(from, from + front * (cfg.crush_reach + 0.4), Ballistics.LAYER_WORLD)
	var wall := r.get_world_3d().direct_space_state.intersect_ray(ray)
	if not wall.is_empty():
		var n: Vector3 = wall["normal"]
		if n.dot(-front) > 0.72:
			_crush_n = n
			return &"crush"
	if absf(rad_to_deg(_spun)) > 150.0:
		return &"discus"
	if _drop_ahead(here, front):
		return &"edge"
	var ahead := _ahead(front)
	if r.velocity.slide(Vector3.UP).length() > cfg.trample_speed and ahead.size() >= 2:
		return &"bowl"
	if ahead.size() >= 1 and ahead[0].global_position.distance_to(here) > cfg.fastball_range:
		var to := (ahead[0].body.chest_position() - r.head_position()).normalized()
		if rad_to_deg(to.angle_to(r.orders.line())) < 7.0:
			return &"fastball"
	return &"hurl"


func _drop_ahead(here: Vector3, front: Vector3) -> bool:
	var space := r.get_world_3d().direct_space_state
	var over := here + Vector3.UP * 1.2
	for far: float in [1.8, 3.2]:
		var out := over + front * far
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(over, out, RavagerMoves.SOLID)).is_empty():
			return false
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(out, out + Vector3.DOWN * (1.2 + cfg.edge_drop), RavagerMoves.SOLID)).is_empty():
			return true
	return false


func _ahead(front: Vector3) -> Array[Enemy]:
	var out: Array[Enemy] = []
	for who: Node3D in r.foes(not r.hacked):
		var man := who as Enemy
		if man == null or not man.alive or has(man):
			continue
		var off := (man.global_position - r.global_position).slide(Vector3.UP)
		if off.length() < 34.0 and rad_to_deg(front.angle_to(off)) < 13.0:
			var i := 0
			while i < out.size() and out[i].global_position.distance_to(r.global_position) < off.length():
				i += 1
			out.insert(i, man)
	return out


## The name the ring shows, or nothing.
func label() -> String:
	if not (hand or tail) or not cfg.throws.has(kind):
		return ""
	return cfg.throws[kind].label


func _throw() -> void:
	kind = _choose()
	over = 0.0
	_begin(Phase.THROW, cfg.throws[kind].clip, 0.05)
	Sfx.play_at(&"hk50_creak", r.chest_position(), 0.0)
	Sfx.play_at(&"hk50_piston", r.chest_position(), -3.0)


func _run_throw(delta: float) -> void:
	if _done:
		if rig.done() or rig.at >= HK50.SHEET.at(rig.clip, "free"):
			_settle()
		return
	# RB still down at the top of the wind-up: it goes on winding.
	var held := r.orders.held(RavagerMoves.GRAB)
	var left := HK50.SHEET.at(rig.clip, "go") - rig.at
	if held > cfg.over_after * 0.4 and left < 0.13 and over < 1.0:
		rig.rate = 0.09
		over = minf(1.0, over + delta / cfg.over_full)
		if r.pilot:
			Rumble.pulse(Vector3(0.12 + 0.25 * over, 0.0, 0.06), Rumble.Rank.GEAR)
		if over >= 1.0:
			Sfx.play_at(&"hk50_servo", r.chest_position(), 3.0)
	elif rig.rate < 0.5:
		rig.rate = r.moves.pace() * 1.25
	if rig.passed("go"):
		_done = true
		rig.rate = r.moves.pace() * 1.25
		_release()


## He goes.
func _release() -> void:
	var t := cfg.throws[kind]
	var man := tail if kind == &"scorpion" else hand
	if man == null:
		return
	var other: Enemy = tail if kind == &"heads" else null
	var speed := lerpf(t.speed, t.speed_full, over)
	var from := man.body.mass_centre()
	var line := _aim_from(man)
	var front := r.orders.heading()
	var spared := over < 0.5
	match kind:
		&"crush":
			line = (-_crush_n + Vector3.UP * 0.02).normalized()
		&"bowl":
			# At knee height, into the middle of them.
			var ahead := _ahead(front)
			var to := from + front * 14.0
			if not ahead.is_empty():
				to = ahead[mini(1, ahead.size() - 1)].global_position.lerp(ahead[0].global_position, 0.5)
			line = (to + Vector3.UP * 0.75 - from).normalized()
		&"sky":
			line = (front * 0.34 + Vector3.UP).normalized()
		&"spike":
			line = (front * 0.42 + Vector3.DOWN).normalized()
		&"edge":
			line = front
		&"scorpion":
			line = (front + Vector3.UP * 0.12).normalized()
		&"heads":
			line = front
	var v := line * speed + Vector3.UP * t.lift
	# Lob him just enough to land where the sight is.
	if kind in [&"hurl", &"fastball", &"discus", &"scorpion"] and r.orders.aim.is_finite():
		var to := _up_the_wall(from, r.orders.aim)
		var far := from.distance_to(to)
		if far < 38.0:
			v = (to - from) / maxf(far, 0.1) * speed + Vector3.UP * (0.5 * t.gravity * far / speed)
	v += r.velocity.slide(Vector3.UP) * 0.35
	var flat := v.slide(Vector3.UP).normalized() if v.slide(Vector3.UP).length() > 0.5 else front
	var spin := flat.cross(Vector3.UP) * t.tumble + Vector3.UP * t.whirl
	_lose(man)
	if other:
		_lose(other)
		_heads(man, other, v, spin, t)
		return
	if t.damage > 0.0:
		hurt(man, t.damage, &"chest")
	_send(man, v, spin, t.gravity, t.stun, spared)
	if kind == &"spike" and man.alive:
		man.tumble.spared = spared
	var shock := lerpf(0.55, 1.0, over)
	r.impulse(shock)
	rig.jolt(Vector3(0, 0, 0.2))
	Sfx.play_at(&"hk50_swing", from, lerpf(2.0, 6.0, over))
	Sfx.play_at(&"hk50_leap", r.chest_position(), lerpf(-5.0, 1.0, over))
	if over > 0.6:
		Fx.explosion_fx().wall_ring(from, -line, 1.6)
	if man.alive and Sfx.claim_death_voice():
		man.vocal(&"death_scream", 2.0, 0.08)
	EventBus.blast_heard.emit(r, r.global_position, 14.0)


## Aimed at the foot of a wall he'd scrape along the floor into it. Thrown at a
## wall a man goes in at the height of a man.
func _up_the_wall(from: Vector3, at: Vector3) -> Vector3:
	var space := r.get_world_3d().direct_space_state
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, at + (at - from).normalized() * 0.4, Ballistics.LAYER_WORLD))
	if hit.is_empty():
		return at
	var on: Vector3 = hit["position"]
	var n: Vector3 = hit["normal"]
	if absf(n.y) > 0.4 or on.distance_to(at) > 1.5:
		return at
	var foot := on + n * 0.5 + Vector3.UP * 0.2
	var below := space.intersect_ray(PhysicsRayQueryParameters3D.create(foot, foot + Vector3.DOWN * (WALL_HEIGHT + 0.2), Ballistics.LAYER_WORLD))
	if below.is_empty():
		return at
	var ground: Vector3 = below["position"]
	return Vector3(at.x, maxf(at.y, ground.y + WALL_HEIGHT), at.z)


## Off he goes, for real: what he meets decides the rest (Tumble, WallEmbed).
func _send(man: Enemy, v: Vector3, spin: Vector3, gravity: float, stun: float, spared: bool) -> void:
	if man.alive:
		man.clinch_release()
		man.send_flying(v, spin, r, 0.0, gravity, stun)
		man.tumble.hurled = true
		man.tumble.spared = spared
		man.tumble.men_lethal = 14.0
		man.tumble.wall_least = 24.0
		man.morale = minf(man.morale, 0.1)
	else:
		man.clinched = false
		man.throw_corpse(v, r)
		man.body.fling_spin(v, spin)
	man.body.crater_from = cfg.crater_speed
	man.body.crater_hold = cfg.pinned


## Two skulls and not enough room.
func _heads(a: Enemy, b: Enemy, v: Vector3, spin: Vector3, t: RavagerThrow) -> void:
	var at := rig.grasp(true).lerp(rig.grasp(false), 0.5)
	for man: Enemy in [a, b]:
		hurt(man, t.damage, &"head")
		var side := r.global_basis.x * (1.0 if man == a else -1.0)
		_send(man, v.rotated(Vector3.UP, 0.32 if man == a else -0.32) + side * 1.5, spin, t.gravity, t.stun, false)
		if Gore.is_maximum():
			man.sever(&"head", side * 3.0 + Vector3.UP * 4.0, true)
	Gore.spray(at, Vector3.UP, 1.8, 16)
	Sfx.play_at(&"clinch_crunch", at, 7.0)
	Sfx.play_at(&"hk50_blow", at, 6.0)
	r.impulse(1.0)
	r.moves.stop(cfg.haymaker)
