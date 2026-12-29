class_name InjuryPose
extends RefCounted
## Procedural adjustments above the existing clips. Skeleton space faces +Z.
## Side is +1 for left, -1 for right. Never solve against last frame's
## attachment nodes: use the pose currently being built by the modifier.

var arm_side := 0.0
var leg_side := 0.0
var cut: StringName = &""
var both_hands := false
var spinal := false
var breath_side := 0.0
var limping := false
var buckle := 0.0
var stance: StringName = &""
var time := 0.0
var stride := 0.0
var speed := 0.0
var _guard := 0.0
var _prone := 0.0
var _kneel := 0.0
var _winded := 0.0


func step(delta: float) -> void:
	time += delta
	stride += delta * speed * TAU / 1.08  # 2.4 s crawl loop at 0.45 m/s
	var guarding := arm_side != 0.0 and stance in [&"flee", &"cower", &"surrender", &"gut"]
	_guard = move_toward(_guard, 1.0 if guarding else 0.0, delta * 4.5)
	_prone = move_toward(_prone, 1.0 if stance == &"crawl" else 0.0, delta * 3.0)
	_kneel = move_toward(_kneel, 1.0 if stance == &"surrender" else 0.0, delta * 3.0)
	_winded = move_toward(_winded, 1.0 if breath_side != 0.0 else 0.0, delta * 3.5)


func apply(sk: Skeleton3D) -> void:
	if stance == &"choked":
		return
	var loading_leg := _prone < 0.5 and leg_side != 0.0 and (buckle > 0.0 or limping) and _kneel == 0.0 and stance != &"gut"
	if not loading_leg and _guard == 0.0 and _kneel == 0.0 and _winded == 0.0 and _prone == 0.0:
		return
	var breath := sin(time * 6.8 + 0.45 * sin(time * 2.7))
	var catch := pow(maxf(0.0, sin(time * 4.1)), 4.0)
	var bend := _guard * (0.18 + 0.09 * catch) + _kneel * (0.085 + 0.042 * breath)
	var roll := -arm_side * _guard * (0.11 + 0.025 * sin(time * 13.0))
	if _winded > 0.0:
		bend += _winded * (0.07 + 0.07 * catch + 0.025 * breath)
		roll -= breath_side * _winded * (0.07 + 0.04 * breath)
	# Ease the shift of weight out as the crawl clip takes over.
	if loading_leg:
		var load := maxf(buckle, 0.18 + minf(speed, 1.0) * 0.19 * (1.0 + sin(stride)))
		load *= 1.0 - smoothstep(0.0, 0.5, _prone)
		_sink(sk, load)
		roll += leg_side * load * 0.18
		bend += load * 0.22
	if _prone > 0.0:
		# Weight rolls across the elbows with each haul. The injured leg
		# trails instead of flexing and pushing off like its partner.
		roll += _prone * (leg_side * 0.10 + 0.07 * sin(stride))
		bend += _prone * (0.07 + 0.04 * breath)
		if _prone >= 0.5 and (leg_side != 0.0 or spinal):
			_drag(sk, leg_side if leg_side != 0.0 else 1.0)
			if spinal:
				_drag(sk, -leg_side if leg_side != 0.0 else -1.0)
	if absf(bend) + absf(roll) > 0.0001:
		_rotate(sk, &"spine", Vector3(bend, 0, roll))
		_rotate(sk, &"head", Vector3(0.14 * _guard + 0.08 * _kneel + 0.04 * breath * _prone,
				_arm_look() + _kneel * 0.12 * sin(time * 2.4), -roll * 0.4))
	if _guard > 0.0:
		_cradle(sk, arm_side, breath)
		if both_hands:
			_fold(sk, -arm_side, -0.07, breath)
	elif _prone > 0.0 and cut != &"":
		# Keep the sound arm free to pull. Tuck the injured side in.
		_fold(sk, arm_side, 0.0, breath, _prone)
		if both_hands:
			_fold(sk, -arm_side, -0.07, breath, _prone)


func _arm_look() -> float:
	return arm_side * _guard * (0.21 + 0.07 * sin(time * 3.7))


func _rotate(sk: Skeleton3D, bone: StringName, angles: Vector3) -> void:
	var i := sk.find_bone(bone)
	var xf := sk.get_bone_global_pose(i)
	xf.basis = Basis.from_euler(angles) * xf.basis
	sk.set_bone_global_pose(i, xf)


func _sink(sk: Skeleton3D, load: float) -> void:
	var hips := sk.find_bone(&"hips")
	var left := sk.find_bone(&"foot.L")
	var right := sk.find_bone(&"foot.R")
	var l := sk.get_bone_global_pose(left).origin
	var r := sk.get_bone_global_pose(right).origin
	var root := sk.get_bone_global_pose(hips)
	root.origin += Vector3(-leg_side * 0.055, -0.13, -0.018) * load
	sk.set_bone_global_pose(hips, root)
	LimbPose.reach(sk, left, l, Vector3(0.22, 0, 1))
	LimbPose.reach(sk, right, r, Vector3(-0.22, 0, 1))


func _drag(sk: Skeleton3D, side: float) -> void:
	var foot := sk.find_bone(&"foot.L" if side > 0.0 else &"foot.R")
	var ankle := sk.get_bone_global_pose(foot).origin
	var hips := sk.get_bone_global_pose(sk.find_bone(&"hips")).origin
	var goal := Vector3(hips.x + side * 0.215, 0.078, hips.z - 0.814)
	LimbPose.reach(sk, foot, ankle.lerp(goal, smoothstep(0.5, 1.0, _prone)), Vector3(side, -0.75, 0.0))


func _fold(sk: Skeleton3D, side: float, offset: float, breath: float, weight: float = -1.0) -> void:
	var wrist := sk.find_bone(&"hand.L" if side > 0.0 else &"hand.R")
	var chest := sk.get_bone_global_pose(sk.find_bone(&"chest"))
	var target := chest * Vector3(0.018 * side, -0.068 + offset + breath * 0.014, 0.211)
	var from := sk.get_bone_global_pose(wrist).origin
	LimbPose.reach(sk, wrist, from.lerp(target, _guard if weight < 0.0 else weight), Vector3(side * 0.64, -1, -0.35))


func _cradle(sk: Skeleton3D, side: float, breath: float) -> void:
	_fold(sk, side, 0.0, breath)
	# Surrender with a wounded but intact arm: keep the good hand raised.
	if both_hands or stance == &"surrender" or cut == &"":
		return
	var spec: Array = EnemyBody.SEGMENTS[cut]
	var start: StringName = spec[3]
	var end: StringName = spec[4]
	var fraction: float = spec[5]
	var a := sk.get_bone_global_pose(sk.find_bone(start)).origin
	var b := sk.get_bone_global_pose(sk.find_bone(end)).origin
	var stump := a.lerp(b, fraction)
	var wrist := sk.find_bone(&"hand.R" if side > 0.0 else &"hand.L")
	var from := sk.get_bone_global_pose(wrist)
	var target := stump + Vector3(-side * 0.059, -0.024 + breath * 0.007, 0.041)
	LimbPose.reach(sk, wrist, from.origin.lerp(target, _guard), Vector3(-side, -1, -0.24))
	# Point the palm across the wound instead of preserving the running fist.
	var hand := sk.get_bone_global_pose(wrist)
	var toward := hand.origin.direction_to(stump)
	if not toward.is_zero_approx():
		var turn := Quaternion(hand.basis.y.normalized(), toward)
		hand.basis = Basis(Quaternion.IDENTITY.slerp(turn, _guard)) * hand.basis
		sk.set_bone_global_pose(wrist, hand)
