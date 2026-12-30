class_name DeathStart
extends Node
## The first 0.2 to 0.4 s of a death (docs/design.md §5.5a): the injury decides
## how he starts to go, physics does the rest. He's a ragdoll from the instant
## he dies, as always (nothing about being hit, blocking or freezing changes);
## this only steers its bones along a short move, 20 times a second, and is gone.

const SET: DeathStarts = preload("res://data/gore/death_starts.tres")
## Bones in order, parents first, and each one's parent.
const BONES: Array[StringName] = [&"hips", &"spine", &"chest", &"head", &"upper_arm.L", &"upper_arm.R",
	&"forearm.L", &"forearm.R", &"thigh.L", &"thigh.R", &"shin.L", &"shin.R"]
const PARENT: Array[int] = [-1, 0, 1, 2, 2, 2, 4, 5, 0, 0, 8, 9]
const SHIN: float = 0.42
## Physics steps between two corrections.
const EVERY: int = 3

var _body: EnemyBody
var _move: FallMove
var _pb: Array[PhysicalBone3D] = []
var _rot0: Array[Quaternion] = []
var _off: Array[Vector3] = []
var _turn: Array[Quaternion] = []
var _loose: PackedByteArray = PackedByteArray()
var _hips: Vector3
var _shin: float = SHIN
var _feet: Vector3
var _floor: float = 0.0
var _drift: Vector3
var _t: float = 0.0
var _len: float = 0.3
var _tick: int = 0
## What the last death used (tests, films).
static var last: StringName = &""


## Picks the start for a kill by the player and runs it. `body` was just made a ragdoll.
static func begin(body: EnemyBody, hit: BallisticHit, zone: StringName, velocity: Vector3) -> void:
	last = &""
	if hit == null or hit.shooter is not Player or hit.damage == null or hit.damage.type != DamageInfo.Type.BALLISTIC \
			or (hit.weapon and hit.weapon.ragdoll_push > SET.max_push) or not body.severed.is_empty():
		return
	var cam: Camera3D = body.get_viewport().get_camera_3d()
	var at: Vector3 = body.chest_position()
	if cam == null or cam.global_position.distance_squared_to(at) > SET.reach * SET.reach or not cam.is_position_in_frustum(at):
		return
	var d: DeathStart = DeathStart.new()
	d.name = "DeathStart"
	if d._set_up(body, hit, zone, velocity):
		body.add_child(d)
	else:
		d.free()


func _set_up(body: EnemyBody, hit: BallisticHit, zone: StringName, velocity: Vector3) -> bool:
	_body = body
	for b: StringName in BONES:
		var pb: PhysicalBone3D = body.ragdoll_part(b)
		if pb == null:
			return false
		_pb.append(pb)
		var x: Transform3D = _bone(pb)
		_rot0.append(x.basis.get_rotation_quaternion())
		_off.append(x.origin)
	var up_line: Vector3 = _off[2] - _off[0]
	_shin = SHIN * body.global_basis.get_scale().y
	var feet: Array[Vector3] = [_foot(10, _off[10], Quaternion.IDENTITY), _foot(11, _off[11], Quaternion.IDENTITY)]
	_floor = minf(feet[0].y, feet[1].y)
	# Kneeling, crawling, thrown or already on the way down: that's its own fall.
	if up_line.normalized().y < 0.75 or _off[0].y - _floor < 1.2 * _shin:
		return false
	var face: Basis = body.skeleton.global_basis.orthonormalized()
	var away: Vector3 = hit.direction.slide(Vector3.UP).normalized()
	var from_behind: bool = away.dot(face.z) > 0.25
	var side: float = 1.0 if randf() < 0.5 else -1.0
	var hurt: float = body.pose.injury.leg_side if body.pose.injury else 0.0
	# The same cut of the spine that takes a living man's legs.
	var spinal: bool = (hit.tissues & WoundTrack.Tissue.SPINE and hit.deposited() >= Gore.config.support_loss_j) \
			or (body.pose.injury != null and body.pose.injury.spinal)
	var travel: float = 1.0
	var name_is: StringName = &"chest"
	if zone in Enemy.LEG_ZONES:
		name_is = &"leg"
		side = 1.0 if zone.begins_with("l_") else -1.0
	elif zone == &"head" or spinal:
		name_is = &"head"
	elif velocity.slide(Vector3.UP).length() > SET.running:
		name_is = &"run"
		away = velocity.slide(Vector3.UP).normalized()
	elif zone == &"neck":
		name_is = &"neck"
	elif from_behind:
		name_is = &"back"
	elif zone == &"stomach" or zone == &"pelvis":
		name_is = &"belly"
	elif hurt != 0.0:
		name_is = &"leg"  # The leg that was failing him gives first.
		side = hurt
	else:
		var gap: float = _wall_behind(body, _off[2], away)
		if gap < SET.wall:
			name_is = &"against_wall"
			travel = maxf(gap - 0.2, 0.0)
	_move = SET.get(name_is)
	last = name_is
	var vary: float = randf_range(1.0 - SET.spread, 1.0 + SET.spread)
	_len = _move.time * randf_range(1.0 - SET.spread * 0.6, 1.0 + SET.spread * 0.6)
	_drift = away * _move.travel * travel * vary
	if name_is == &"run":
		_drift = velocity.slide(Vector3.UP) * _len
	_feet = (feet[0] + feet[1]) * 0.5
	_plan(face, away, side, vary)
	# From here on each bone's place is kept against its parent's.
	_hips = _off[0]
	for i: int in range(BONES.size() - 1, 0, -1):
		_off[i] -= _off[PARENT[i]]
	return true


## The turn each bone makes over the whole move (world axes).
func _plan(face: Basis, away: Vector3, side: float, vary: float) -> void:
	var m: FallMove = _move
	var over: Vector3 = Vector3.UP.cross(away) if m.by_shot and away != Vector3.ZERO else face.x
	var roll: Quaternion = Quaternion(face.z, -deg_to_rad(m.lean) * side * vary)
	for i: int in 4:
		_turn.append(roll * Quaternion(over, deg_to_rad(m.bend[i]) * vary))
		_loose.append(0)
	var limp: bool = m.arms == Vector3.ZERO
	for i: int in range(4, 8):
		var s: float = 1.0 if i % 2 == 0 else -1.0
		var dir: Vector3 = _swing(face, m.arms.x * vary, m.arms.y * s)
		if i >= 6:
			dir = _swing(face, m.arms.x * vary + m.arms.z, -m.arms.y * s * 1.6)
		# Held against the chest, which bends under them.
		_turn.append(_turn[2] * _to(i, dir))
		_loose.append(1 if limp else 0)
	for i: int in range(8, 12):
		var hurt: bool = (i % 2 == 0) == (side > 0.0)
		var leg: Vector2 = (m.hurt_leg if hurt else m.other_leg) * vary
		var out: float = 7.0 if i % 2 == 0 else -7.0
		_turn.append(_to(i, _swing(face, leg.x if i < 10 else -leg.y, out)))
		_loose.append(0)


## A limb hanging straight, swung `ahead` and `out` to his left (degrees).
static func _swing(face: Basis, ahead: float, out: float) -> Vector3:
	return Basis(face.z, deg_to_rad(out)) * (Basis(face.x, -deg_to_rad(ahead)) * Vector3.DOWN)


func _to(i: int, dir: Vector3) -> Quaternion:
	return Quaternion((_rot0[i] * Vector3.UP).normalized(), dir.normalized())


static func _bone(pb: PhysicalBone3D) -> Transform3D:
	return pb.global_transform * pb.body_offset.affine_inverse()


func _foot(i: int, at: Vector3, turn: Quaternion) -> Vector3:
	return at + (turn * _rot0[i]) * (Vector3.UP * _shin)


static func _wall_behind(body: EnemyBody, chest: Vector3, away: Vector3) -> float:
	if away == Vector3.ZERO:
		return INF
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(chest, chest + away * SET.wall, Ballistics.LAYER_WORLD)
	var r: Dictionary = body.get_world_3d().direct_space_state.intersect_ray(q)
	if r.is_empty():
		return INF
	var p: Vector3 = r["position"]
	return chest.distance_to(p)


func _physics_process(delta: float) -> void:
	if not _body.is_simulating() or _body.gibbed or _body.hold_awake or _t >= _len:
		queue_free()
		return
	if _tick % EVERY == 0:
		_steer(minf(_t + delta * EVERY, _len), delta * EVERY)
	_tick += 1
	_t += delta


func _steer(t: float, dt: float) -> void:
	var k: float = t / _len
	# The hit shows in the trunk at once; the legs give as fast as he can fall.
	var jolt: float = 1.0 - (1.0 - k) * (1.0 - k)
	var e: float = pow(k, 1.6)
	var grip: float = SET.grip * (1.0 - smoothstep(0.7, 1.05, k))
	var turn: Array[Quaternion] = []
	var at: Array[Vector3] = []
	for i: int in BONES.size():
		turn.append(Quaternion.IDENTITY.slerp(_turn[i], jolt if i < 8 else e))
		at.append(_hips if i == 0 else at[PARENT[i]] + turn[PARENT[i]] * _off[i])
	# The bent legs let the trunk down; the feet hold.
	var a: Vector3 = _foot(10, at[10], turn[10])
	var b: Vector3 = _foot(11, at[11], turn[11])
	var shift: Vector3 = _drift * jolt + (_feet - (a + b) * 0.5).slide(Vector3.UP) * _move.planted
	shift.y = _floor - minf(a.y, b.y)
	var fall: Vector3 = Vector3.UP * 4.9 * dt
	for i: int in BONES.size():
		var pb: PhysicalBone3D = _pb[i]
		if _loose[i] == 1:
			continue
		var want: Transform3D = Transform3D(Basis(turn[i] * _rot0[i]), at[i] + shift) * pb.body_offset
		var now: Transform3D = pb.global_transform
		var v: Vector3 = ((want.origin - now.origin) / dt).limit_length(SET.max_speed) + fall
		var q: Quaternion = want.basis.get_rotation_quaternion() * now.basis.get_rotation_quaternion().inverse()
		if q.w < 0.0:
			q = -q
		var w: Vector3 = Vector3(q.x, q.y, q.z) * (2.0 / dt)
		pb.linear_velocity = pb.linear_velocity.lerp(v, grip)
		pb.angular_velocity = pb.angular_velocity.lerp(w.limit_length(SET.max_turn), grip)
