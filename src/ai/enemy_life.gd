class_name EnemyLife
extends RefCounted
## What a man does with himself between actions (docs/design.md §5.6d): his feet
## step round as he turns, his weight goes from one leg to the other, his head
## goes to a noise before his body does, and in cover his free hand holds a wound.
##
## DrawnPose draws it: it's seen, never hit. His hit zones, his gun and what he
## knows stay where they were. Only for a man close by and on screen.

const SET: EnemyLifeConfig = preload("res://data/enemies/enemy_life.tres")
const AT_REST: Array[StringName] = [&"idle", &"loco", &"cover", &"crouch_aim", &"blind_fire"]
const LEGS: Array[StringName] = [&"thigh.L", &"shin.L", &"foot.L", &"thigh.R", &"shin.R", &"foot.R"]
## How long EnemyBody takes from one stance to the next (its xfade_time).
const STANCE_FADE: float = 0.3
## Where the hand goes for a wound: the bone, and the place on it.
const HOLD: Dictionary[StringName, Array] = {
	&"chest": [&"chest", Vector3(-0.03, -0.04, 0.15)], &"neck": [&"chest", Vector3(0.02, 0.16, 0.12)],
	&"stomach": [&"spine", Vector3(0.0, 0.0, 0.15)], &"pelvis": [&"hips", Vector3(0.05, 0.02, 0.15)],
	&"r_upper_arm": [&"chest", Vector3(-0.17, 0.02, 0.09)],
}

var _body: EnemyBody
var _sk: Skeleton3D
var _man: Enemy
var _hips: int
var _spine: int
var _neck: int
var _head: int
var _hand: int
var _leg: PackedInt32Array = PackedInt32Array()
var _near: bool = false
var _check: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
# The head: where to, how long yet, and yaw and pitch past the clip (radians).
var _look_at: Vector3 = Vector3.ZERO
var _look_left: float = 0.0
var _anyway: bool = false
var _look: Vector2 = Vector2.ZERO
var _look_v: Vector2 = Vector2.ZERO
var _glance: float = 1.0
# The feet: where each stands in the world, and the step it's in (-1: none).
var _planted: bool = false
var _plant: float = 0.0
var _at: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _yaw: Array[float] = [0.0, 0.0]
var _from: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _from_yaw: Array[float] = [0.0, 0.0]
var _step: Array[float] = [-1.0, -1.0]
var _body_yaw: float = 0.0
var _rate: float = 0.0
var _was: Vector3 = Vector3.INF
var _still: float = 0.0
## His stance is changing: the clip has the feet until it's in it.
var _stance: StringName = &""
var _changing: float = 0.0
# The hips: -1 on the right leg, 1 on the left.
var _side: float = 0.0
var _side_to: float = 0.0
var _side_left: float = 0.0
# The free hand on the wound.
var _wound: int = -1
var _wound_at: Vector3 = Vector3.ZERO
var _hold: float = 0.0


func _init(body: EnemyBody) -> void:
	_body = body
	_sk = body.skeleton
	_man = body.owner_node as Enemy
	_hips = _sk.find_bone(&"hips")
	_spine = _sk.find_bone(&"spine")
	_neck = _sk.find_bone(&"neck")
	_head = _sk.find_bone(&"head")
	_hand = _sk.find_bone(&"hand.L")
	for b: StringName in LEGS:
		_leg.append(_sk.find_bone(b))
	_rng.randomize()
	_check = _rng.randf() * 0.25
	_glance = _rng.randf_range(SET.glance_every.x, SET.glance_every.y)


## Something there is worth a look (a noise). `anyway`: even off his sights,
## between two bursts (a friend going down).
func look(at: Vector3, seconds: float, anyway: bool = false) -> void:
	_look_at = at
	_look_left = seconds
	_anyway = anyway


## He's hit there, and will hold it when he has a hand to spare.
func hurt(zone: StringName) -> void:
	if HOLD.has(zone):
		var bone: StringName = HOLD[zone][0]
		_wound = _sk.find_bone(bone)
		_wound_at = HOLD[zone][1]


func _seen() -> bool:
	var cam: Camera3D = _sk.get_viewport().get_camera_3d()
	if cam == null or _man == null:
		return false
	var at: Vector3 = _body.global_position + Vector3.UP
	return cam.global_position.distance_squared_to(at) < SET.reach * SET.reach and cam.is_position_in_frustum(at)


## DrawnPose, once a drawn frame, with everything else about his pose decided.
## Whether it changed anything.
func draw() -> bool:
	var dt: float = _sk.get_process_delta_time()
	_check -= dt
	if _check <= 0.0:
		_check = 0.25
		_near = _seen()
	if not _near:
		_planted = false
		_plant = 0.0
		return false
	var rests: bool = AT_REST.has(_body.stance)
	var aiming: bool = _body.pose.aim_weight >= 1.0
	var head: bool = _step_head(dt, rests, aiming)
	var feet: bool = _step_feet(dt, rests)
	return _step_hand(dt, aiming) or head or feet


# ------------------------------------------------------------------ head

func _step_head(dt: float, rests: bool, aiming: bool) -> bool:
	_look_left -= dt
	if _look_left <= 0.0 and rests and not aiming:
		_glance -= dt
		if _glance <= 0.0:
			_glance = _rng.randf_range(SET.glance_every.x, SET.glance_every.y)
			var a: float = deg_to_rad(_rng.randf_range(SET.glance_yaw.x, SET.glance_yaw.y)) * (1.0 if _rng.randf() < 0.5 else -1.0)
			look(_body.global_transform * (Vector3(sin(a), 0.0, cos(a)) * 6.0 + Vector3.UP * _rng.randf_range(1.0, 1.9)),
					_rng.randf_range(0.5, 1.5))
	var to: Vector2 = Vector2.ZERO
	if _look_left > 0.0 and (not aiming or (_anyway and _man._burst_left <= 0)):
		var p: Vector3 = _body.global_transform.affine_inverse() * _look_at - Vector3(0.0, 1.6, 0.0)
		var most: float = deg_to_rad(SET.look_yaw)
		to.x = clampf(wrapf(atan2(p.x, p.z) - _body.pose.aim_yaw * _body.pose.aim_weight, -PI, PI), -most, most)
		to.y = clampf(-atan2(p.y, Vector2(p.x, p.z).length()), -deg_to_rad(SET.look_pitch), deg_to_rad(SET.look_pitch))
	elif _look.length_squared() < 1e-6:
		_look = Vector2.ZERO
		_look_v = Vector2.ZERO
		return false
	# There quickly, without going past it.
	var w: float = SET.look_speed
	var step: float = minf(dt, 0.05)
	_look_v += ((to - _look) * w * w - _look_v * 2.0 * w) * step
	_look += _look_v * step
	var neck: Transform3D = _sk.get_bone_global_pose(_neck)
	neck.basis = Basis(Vector3.UP, _look.x * 0.35) * neck.basis
	_sk.set_bone_global_pose(_neck, neck)
	var head: Transform3D = _sk.get_bone_global_pose(_head)
	head.basis = Basis(Vector3.UP, _look.x * 0.65) * Basis(Vector3.RIGHT, _look.y) * head.basis
	_sk.set_bone_global_pose(_head, head)
	return true


# ------------------------------------------------------------------ feet and weight

func _step_feet(dt: float, rests: bool) -> bool:
	if _body.stance != _stance:
		_stance = _body.stance
		_changing = STANCE_FADE
	_changing -= dt
	var here: Transform3D = SmoothMotion.drawn(_sk)
	var moved: float = here.origin.distance_to(_was)
	_was = here.origin
	var stands: bool = rests and moved < 0.25 * dt + 0.0005 and not _man.launched and _man.stun_left <= 0.0 \
			and _changing <= 0.0 and _body.stands_still()
	_plant = move_toward(_plant, 1.0 if stands else 0.0, dt * (6.0 if stands else 9.0))
	if _plant <= 0.0:
		_planted = false
		return false
	var facing: float = atan2(here.basis.z.x, here.basis.z.z)
	var hips: Transform3D = _sk.get_bone_global_pose(_hips)
	var feet: Array[Transform3D] = [_sk.get_bone_global_pose(_leg[2]), _sk.get_bone_global_pose(_leg[5])]
	if not _planted:
		_planted = true
		_body_yaw = facing
		_rate = 0.0
		_side = 0.0
		for i: int in 2:
			_at[i] = here * feet[i].origin
			_yaw[i] = facing
			_step[i] = -1.0
	if dt > 0.0:
		_rate = lerpf(_rate, wrapf(facing - _body_yaw, -PI, PI) / dt, 0.35)
	_body_yaw = facing
	_still = 0.0 if absf(_rate) > 0.3 else _still + dt
	_walk_round(dt, here, feet, facing)
	_side_left -= dt
	if _side_left <= 0.0:
		_side_left = _rng.randf_range(SET.hold.x, SET.hold.y)
		_side_to = (-1.0 if _side_to > 0.0 else 1.0) * _rng.randf_range(0.45, 1.0)
	# A foot in the air: the other one has the weight. Holding a wound he keeps still.
	var over: float = 0.0 if _hold > 0.0 else _side_to if _step[0] < 0.0 and _step[1] < 0.0 else (-1.0 if _step[0] >= 0.0 else 1.0)
	_side += (over - _side) * minf(1.0, dt * (3.2 if _still > 0.0 else 9.0))
	var back: Transform3D = here.affine_inverse()
	var off: bool = absf(_side) > 0.03
	var want: Array[Transform3D] = [feet[0], feet[1]]
	for i: int in 2:
		var at: Vector3 = back * _at[i]
		at.y = feet[i].origin.y
		if _step[i] >= 0.0:
			at.y += sin(PI * _step[i]) * SET.step_lift
		var turn: float = wrapf(_yaw[i] - facing, -PI, PI) * _plant
		want[i].origin = feet[i].origin.lerp(at, _plant)
		want[i].basis = Basis(Vector3.UP, turn) * feet[i].basis
		off = off or absf(turn) > 0.01 or want[i].origin.distance_squared_to(feet[i].origin) > 0.00001
	if not off:
		return false
	# The hips go, the chest stays where it was: so do the arms and the gun.
	var spine: Transform3D = _sk.get_bone_global_pose(_spine)
	var lean: float = _side * _plant
	var root: Transform3D = hips
	root.origin += Vector3(lean * SET.shift, -absf(lean) * 0.006, 0.0)
	root.basis = Basis(Vector3.BACK, lean * deg_to_rad(SET.hip_drop)) * hips.basis
	var under: Transform3D = root * hips.affine_inverse()
	var up: Array[Transform3D] = [_sk.get_bone_global_pose(_leg[0]), _sk.get_bone_global_pose(_leg[3])]
	var low: Array[Transform3D] = [_sk.get_bone_global_pose(_leg[1]), _sk.get_bone_global_pose(_leg[4])]
	_sk.set_bone_global_pose(_hips, root)
	_sk.set_bone_global_pose(_spine, spine)
	for i: int in 2:
		_place(i, under * up[i].origin, up[i], low[i], feet[i], want[i])
	return true


## One foot at a time, the one the turn goes towards first.
func _walk_round(dt: float, here: Transform3D, feet: Array[Transform3D], facing: float) -> void:
	var worst: int = -1
	var most: float = 1.0
	var takes: float = SET.step_time / (1.0 + absf(_rate) * SET.step_hurry)
	for i: int in 2:
		var home: Vector3 = here * feet[i].origin
		if _step[i] >= 0.0:
			_step[i] += dt / takes
			var k: float = minf(_step[i], 1.0)
			var e: float = k * k * (3.0 - 2.0 * k)
			# Set down where he'll be facing by then.
			var ahead: float = clampf(_rate * takes * (1.5 - k), -0.5, 0.5)
			_at[i] = _from[i].lerp(home, e)
			_yaw[i] = lerp_angle(_from_yaw[i], facing + ahead, e)
			if k >= 1.0:
				_step[i] = -1.0
			most = INF
			continue
		var turned: float = absf(wrapf(facing - _yaw[i], -PI, PI))
		var bad: float = maxf(turned / deg_to_rad(SET.turn_max), _at[i].distance_to(home) / SET.slip_max)
		if _still > 0.25:
			bad = maxf(bad, turned / deg_to_rad(SET.turn_rest))
		bad *= 1.15 if (_rate > 0.0) == (i == 0) else 1.0
		if bad > most:
			most = bad
			worst = i
	if worst < 0 or _step[1 - worst] >= 0.0:
		return
	_step[worst] = 0.0
	_from[worst] = _at[worst]
	_from_yaw[worst] = _yaw[worst]


## Two links to where the foot is, the knee towards where hip and foot face.
func _place(i: int, hip: Vector3, up: Transform3D, low: Transform3D, foot: Transform3D, want: Transform3D) -> void:
	var a: Vector3 = low.origin - up.origin
	var b: Vector3 = foot.origin - low.origin
	var to: Vector3 = want.origin - hip
	var la: float = a.length()
	var lb: float = b.length()
	var d: float = clampf(to.length(), absf(la - lb) + 0.001, la + lb - 0.001)
	var axis: Vector3 = to.normalized()
	# The way this leg was bent, turned half as far as the foot.
	var bent: Vector3 = low.origin - (up.origin + foot.origin) * 0.5
	var bend: Vector3 = (bent.normalized() * 0.5 + (want.basis * foot.basis.inverse()) * Vector3.BACK).slide(axis).normalized()
	var along: float = (la * la + d * d - lb * lb) / (2.0 * d)
	var knee: Vector3 = axis * along + bend * sqrt(maxf(0.0, la * la - along * along))
	_sk.set_bone_global_pose(_leg[i * 3], Transform3D(Basis(Quaternion(a / la, knee.normalized())) * up.basis, hip))
	_sk.set_bone_global_pose(_leg[i * 3 + 1], Transform3D(Basis(Quaternion(b / lb, (axis * d - knee).normalized())) * low.basis, hip + knee))
	_sk.set_bone_global_pose(_leg[i * 3 + 2], Transform3D(want.basis, hip + axis * d))


# ------------------------------------------------------------------ hand

func _step_hand(dt: float, aiming: bool) -> bool:
	if _wound < 0:
		return false
	var free: bool = not aiming and _body.stance == &"cover" and _man._reloading <= 0.0 and _body.severed.is_empty()
	_hold = move_toward(_hold, 1.0 if free else 0.0, dt * (2.6 if free else 7.0))
	if _hold <= 0.0:
		return false
	var at: Vector3 = _sk.get_bone_global_pose(_wound) * _wound_at
	var hand: Transform3D = _sk.get_bone_global_pose(_hand)
	var e: float = smoothstep(0.0, 1.0, _hold)
	LimbPose.reach(_sk, _hand, hand.origin.lerp(at + Vector3(0.06, -0.02, 0.015), e), Vector3(0.7, -1.0, -0.3))
	# Flat across it, fingers to the other side.
	hand = _sk.get_bone_global_pose(_hand)
	var turn: Quaternion = Quaternion(hand.basis.y.normalized(), hand.origin.direction_to(at))
	hand.basis = Basis(Quaternion.IDENTITY.slerp(turn, e)) * hand.basis
	_sk.set_bone_global_pose(_hand, hand)
	return true
