class_name RavagerVictim
extends RefCounted
## The second performance in an HK-50 execution. Pose the same man the grip
## carried, then put the solved contact point on the moving claw. Even a dead
## man stays on the clip's clock until the hand opens. No forces through a
## collisionless ragdoll, and no dependence on the last rendered bone attachments.

const TOPS: Array[String] = ["high", "high2", "high3", "sling"]

var _rig: HK50
var _stage: CineStage
var _actor: Puppet
var _body: EnemyBody
var _entry: Vector3
var _catch_l := CineRef.at(Vector3.ZERO)
var _catch_r := CineRef.at(Vector3.ZERO)
var _toss := Vector3.ZERO
var _wall := Vector3.ZERO


func _init(rig: HK50, man: Enemy, stage: CineStage) -> void:
	_rig = rig
	_stage = stage
	_body = man.body
	# Keep the incoming pose across the cut, including a catch straight
	# from the floor. The animation tree underneath a grip is not that pose.
	var sk := _body.skeleton
	var shown := _body.shown_bones()
	if rig.clip == &"Hanging":
		_entry = shown[sk.find_bone(&"spine")] * Vector3(0, 0.08, 0)
	else:
		_entry = shown[sk.find_bone(&"neck")] * Vector3(0, 0.035, 0)
	_body.end_tumble()
	man.enter_scene()
	_body.set_puppet(true)
	for i: int in sk.get_bone_count():
		var parent := sk.get_bone_parent(i)
		if parent >= 0:
			var local := shown[parent].basis.inverse() * shown[i].basis
			sk.set_bone_pose_rotation(i, local.orthonormalized().get_rotation_quaternion())
	_actor = Puppet.for_enemy(man)
	_actor.blend_time = 0.15
	var p := _actor.track
	p.key(0.0, {&"ground": 0.0, &"yaw": 36.0 if rig.clip == &"Hanging" else 180.0, &"hips": Vector3(0, 1, 0),
		&"bend": Vector3(12, -4, 3), &"head_r": Vector3(-23, 7, -9),
		&"hand_l": Vector3(0.14, 1.53, 0.24), &"hand_r": Vector3(-0.1, 1.48, 0.20),
		&"foot_l": Vector3(0.22, 0.08, 0.05), &"foot_r": Vector3(-0.12, 0.18, -0.25),
		&"toe_l": Vector3(24, 12, 0), &"toe_r": Vector3(37, -9, 0), &"tremble": 1.6})
	match rig.clip:
		&"Wishbone", &"Ragdoll":
			_invert(p)
		&"Drum":
			_flatten(p)
		&"Hanging":
			_noose(p)
		&"Skullcap":
			_twist(p)
		&"Ornament":
			_pin_wall(p)
		&"Headhunter":
			_set_up(p)


func _at(mark: String) -> float:
	return HK50.SHEET.at(_rig.clip, mark)


## Carry a leg through a full arc by its ankle. The other leg and the arms
## trail the change of direction, then overtake it when the body stops.
func _invert(p: PoseTrack) -> void:
	var flip := _at("flip")
	var take := _at("take")
	p.key(flip, {&"bend": Vector3(33, 8, -3), &"head_r": Vector3(17, 12, 4),
		&"foot_l": Vector3(0.23, 0.37, 0.41), &"foot_r": Vector3(-0.18, 0.27, 0.26),
		&"hand_l": Vector3(0.42, 1.56, 0.41), &"hand_r": Vector3(-0.34, 1.22, 0.53)})
	p.key(take, {&"bend": Vector3(21, -6, 5), &"head_r": Vector3(17, -13, -4),
		&"hand_l": Vector3(0.58, 1.73, 0.25), &"hand_r": Vector3(-0.56, 1.53, 0.26)})
	if _rig.clip == &"Wishbone":
		p.key(take, {&"foot_l": _catch_l, &"foot_r": _catch_r, &"toe_l": Vector3.ZERO,
			&"toe_r": Vector3.ZERO})
		p.key(_at("lift"), {&"bend": Vector3(-12, 14, -8), &"head_r": Vector3(-24, 25, 0),
			&"hand_l": Vector3(0.31, 2.11, -0.12), &"hand_r": Vector3(-0.23, 2.19, 0.11)})
		p.key(_at("hit") - 0.06, {&"bend": Vector3(23, -10, 4), &"head_r": Vector3(22, 0, 8),
			&"hand_l": Vector3(0.55, 1.20, 0.41), &"hand_r": Vector3(-0.36, 1.37, 0.53), &"tremble": 3.5})
		p.key(_at("hit") + 0.12, {&"bend": Vector3(-17, 19, -16), &"head_r": Vector3(-32, 17, 12),
			&"hand_l": Vector3(0.74, 1.88, 0.06), &"hand_r": Vector3(-0.65, 1.89, -0.25), &"tremble": 0.0}, &"out")
		p.key(_at("go"), {&"bend": Vector3(12, -11, 4), &"head_r": Vector3(18, -25, -10),
			&"hand_l": Vector3(0.45, 1.75, 0.32), &"hand_r": Vector3(-0.43, 1.81, 0.25)})
		return
	p.key(take, {&"foot_r": Vector3(-0.13, 0.02, 0), &"toe_r": Vector3(3, -4, 0)})
	for i: int in 3:
		var high := _at(TOPS[i])
		var hit := _at(RavagerKills.BEATS[i])
		var s := 1.0 if i % 2 == 0 else -1.0
		p.key(high, {&"bend": Vector3(7, -13 * s, -17 * s), &"head_r": Vector3(12, 13 * s, -18 * s),
			&"hand_l": Vector3(0.34 + 0.4 * s, 1.94, 0.16), &"hand_r": Vector3(-0.39 + 0.4 * s, 2.07, 0.10),
			&"foot_l": Vector3(0.31 + 0.24 * s, 0.27, -0.32)})
		# The free knee folds over the held leg on the rightward strikes.
		# An outward kick there would drive the boot into the floor.
		p.key(hit, {&"bend": Vector3(-4, 8 * s, 5 * s), &"head_r": Vector3(-10, -24 * s, 6 * s),
			&"hand_l": Vector3(0.60, 1.80, 0.05), &"hand_r": Vector3(-0.51, 1.95, -0.04),
			&"foot_l": Vector3(-0.07 if s > 0 else 0.24, 0.14, 0.29), &"tremble": 0.0}, &"in")
		p.key(hit + 0.09, {&"bend": Vector3(21, 5 * s, 12 * s), &"head_r": Vector3(24, 30 * s, 8 * s),
			&"hand_l": Vector3(0.65, 1.57, 0.43), &"hand_r": Vector3(-0.50, 1.64, 0.35),
			&"foot_l": Vector3(-0.15 if s > 0 else 0.48, 0.23, 0.44)}, &"out")
	p.key(_at("sling"), {&"bend": Vector3(-17, 9, 13), &"head_r": Vector3(-25, 0, 10),
		&"hand_l": Vector3(0.62, 1.93, 0.1), &"hand_r": Vector3(-0.38, 2.12, 0.04),
		&"foot_l": Vector3(0.28, 0.19, -0.32)})


func _flatten(p: PoseTrack) -> void:
	var slam := _at("slam")
	p.key(slam - 0.19, {&"flip": -13.0, &"bend": Vector3(-8, 0, -3),
		&"hand_l": Vector3(0.46, 1.46, 0.35), &"hand_r": Vector3(-0.54, 1.58, 0.38)})
	p.key(slam, {&"flip": -90.0, &"bend": Vector3.ZERO, &"head_r": Vector3(-4, 20, 0),
		&"hand_l": Vector3(0.74, 1.68, -0.04), &"hand_r": Vector3(-0.72, 1.22, -0.05),
		&"foot_l": Vector3(0.21, 0.08, 0.13), &"foot_r": Vector3(-0.24, 0.26, 0.16),
		&"toe_l": Vector3(0, 36, 0), &"toe_r": Vector3(0, -17, 0), &"tremble": 0.0})
	p.key(slam + 0.09, {&"bend": Vector3(14, 0, -5), &"head_r": Vector3(13, -18, 3),
		&"hand_l": Vector3(0.56, 1.75, 0.40), &"hand_r": Vector3(-0.69, 1.53, 0.32)}, &"out")
	for i: int in RavagerKills.BEATS.size():
		var t := _at(RavagerKills.BEATS[i])
		var s := 1.0 if i % 2 == 0 else -1.0
		var kick := 0.21 if i < 4 else 0.1
		p.key(t, {&"bend": Vector3(1, 3 * s, 0), &"head_r": Vector3(-3, 19 * s, 4 * s),
			&"hand_l": Vector3(0.68, 1.29 + 0.08 * s, -0.07), &"hand_r": Vector3(-0.59, 1.12, -0.05)}, &"in")
		p.key(t + 0.064, {&"bend": Vector3(6, -6 * s, 2 * s), &"head_r": Vector3(5, -35 * s, -9 * s),
			&"hand_l": Vector3(0.68, 1.33, kick * (1.0 - s)), &"hand_r": Vector3(-0.59, 1.12, kick * (1.0 + s)),
			&"foot_r": Vector3(-0.28, 0.19 - 0.015 * i, kick * s * 0.5 + 0.07)}, &"out")
	p.key(_at("end") - 0.24, {&"bend": Vector3.ZERO, &"head_r": Vector3(-3, 25, 3),
		&"hand_l": Vector3(0.65, 1.19, -0.10), &"hand_r": Vector3(-0.66, 1.03, -0.1),
		&"foot_l": Vector3(0.23, 0.04, -0.01), &"foot_r": Vector3(-0.28, 0.05, -0.03)})


func _noose(p: PoseTrack) -> void:
	p.key(0.20, {&"bend": Vector3(30, -19, 8), &"foot_l": Vector3(0.31, 0.53, 0.32),
		&"foot_r": Vector3(-0.15, 0.48, -0.21), &"hand_l": Vector3(0.24, 1.28, 0.29)})
	p.key(0.57, {&"yaw": 80.0, &"bend": Vector3(-18, 16, 12), &"head_r": Vector3(-16, -14, 14),
		&"foot_l": Vector3(0.18, 0.03, 0.12), &"foot_r": Vector3(-0.34, 0.18, -0.32),
		&"hand_l": Vector3(0.13, 1.55, 0.23), &"hand_r": Vector3(-0.13, 1.59, 0.08)})
	p.key(_at("crack") - 0.06, {&"yaw": 65.0, &"bend": Vector3(18, 7, -6), &"head_r": Vector3(2, 14, -18),
		&"foot_l": Vector3(0.27, 0.25, -0.17), &"foot_r": Vector3(-0.12, 0.4, 0.36), &"tremble": 3.0})
	p.key(_at("hit"), {&"bend": Vector3(-17, -10, -11), &"neck_r": Vector3(-24, 17, 20),
		&"head_r": Vector3(-29, 35, 29), &"foot_l": Vector3(0.23, 0.02, 0.2),
		&"foot_r": Vector3(-0.19, 0.03, 0.1), &"tremble": 0.0}, &"in")
	p.key(_at("go") - 0.12, {&"yaw": 98.0, &"head_r": Vector3(43, 10, 31), &"neck_r": Vector3(17, -8, 13),
		&"bend": Vector3(14, -8, 5), &"hand_l": Vector3(0.27, 0.81, 0.02),
		&"hand_r": Vector3(-0.27, 0.78, -0.04)}, &"out")


func _twist(p: PoseTrack) -> void:
	p.key(_at("take"), {&"bend": Vector3(-5, 8, 2), &"head_r": Vector3(-10, -9, -7),
		&"foot_l": Vector3(0.24, 0.27, -0.17), &"foot_r": Vector3(-0.19, 0.06, 0.06)})
	p.move(_at("crack") - 0.12, _at("crack"), {&"neck_r": Vector3(0, 35, -14),
		&"head_r": Vector3(12, 53, 14), &"bend": Vector3(8, 23, 7), &"tremble": 0.0}, &"in")
	p.key(_at("hit"), {&"bend": Vector3(-8, 6, -8), &"head_r": Vector3(-14, 48, -10),
		&"hand_l": Vector3(0.52, 1.09, 0.35), &"hand_r": Vector3(-0.37, 1.19, 0.27),
		&"foot_l": Vector3(0.14, 0.02, 0.05), &"foot_r": Vector3(-0.16, 0.02, -0.12)})
	p.key(_at("hit") + 0.11, {&"foot_l": Vector3(0.17, 0.23, -0.09), &"foot_r": Vector3(-0.19, 0.20, -0.15)})
	p.key(_at("hit") + 0.32, {&"bend": Vector3(15, -7, 6), &"neck_r": Vector3(12, 0, 6),
		&"head_r": Vector3(27, 12, 15), &"hand_l": Vector3(0.26, 0.82, 0.16),
		&"hand_r": Vector3(-0.19, 0.76, 0.04)}, &"out")


func _pin_wall(p: PoseTrack) -> void:
	p.key(_at("slam"), {&"bend": Vector3.ZERO, &"head_r": Vector3(-9, -18, 4),
		&"hand_l": Vector3(0.74, 1.64, -0.05), &"hand_r": Vector3(-0.71, 1.28, -0.07),
		&"foot_l": Vector3(0.30, 0.14, 0.12), &"foot_r": Vector3(-0.17, 0.25, 0.31)}, &"in")
	p.key(_at("slam") + 0.10, {&"bend": Vector3(13, 4, 0), &"head_r": Vector3(23, -4, -5),
		&"hand_l": Vector3(0.53, 1.55, 0.31), &"hand_r": Vector3(-0.57, 1.31, 0.27)}, &"out")
	p.key(_at("hit"), {&"bend": Vector3(0, 0, 2), &"head_r": Vector3(-4, 13, 0),
		&"hand_l": Vector3(0.33, 0.84, 0.02), &"hand_r": Vector3(-0.48, 1.04, 0.08), &"tremble": 0.0})
	p.key(_at("hit") + 0.11, {&"head_r": Vector3(37, 22, 6), &"bend": Vector3(13, -4, 1),
		&"hand_l": Vector3(0.53, 1.22, 0.39), &"hand_r": Vector3(-0.53, 1.26, 0.31)}, &"out")
	p.key(_at("go"), {&"bend": Vector3(8, 5, 0), &"head_r": Vector3(38, -18, -14),
		&"hand_l": Vector3(0.26, 0.73, 0.23), &"hand_r": Vector3(-0.27, 0.72, 0.15)})


func _set_up(p: PoseTrack) -> void:
	p.key(_at("release"), {&"bend": Vector3(-3, 0, 2), &"head_r": Vector3(-4, -12, 0),
		&"hand_l": Vector3(0.39, 1.12, 0.34), &"hand_r": Vector3(-0.35, 1.04, 0.46),
		&"foot_l": Vector3(0.25, 0.19, -0.26), &"foot_r": Vector3(-0.22, 0.02, 0.06)})
	p.key(_at("hit"), {&"bend": Vector3(3, 5, 0), &"head_r": Vector3(6, 2, 0),
		&"hand_l": Vector3(0.48, 1.03, 0.24), &"hand_r": Vector3(-0.54, 0.95, 0.34)})


# ------------------------------------------------------------------ contacts

func _joint(bone: StringName, local := Vector3.ZERO) -> Vector3:
	var sk := _body.skeleton
	return sk.global_transform * (sk.get_bone_global_pose(sk.find_bone(bone)) * local)


## All points in this step are read from the current solve, including on a
## phone that has to take two physics steps between pictures.
func step(delta: float) -> void:
	var t := _rig.at
	_body.transform = Transform3D.IDENTITY
	if _rig.clip == &"Wishbone":
		_spread()
	_actor.solve(_stage, t, delta)
	var neck := _joint(&"neck", Vector3(0, 0.035, 0))
	var hold := _rig.grasp()
	var from := neck
	var turn := Basis.IDENTITY
	match _rig.clip:
		&"Wishbone", &"Ragdoll":
			var flip := _at("flip")
			var take := _at("take")
			if t >= take:
				from = _joint(&"foot.R")
				turn = _by_ankle(from, hold)
			elif t >= flip:
				# The hand is winding back for the catch. Let the hips
				# travel independently until the ankle reaches the claw.
				from = _joint(&"hips")
				if _rig.passed("flip"):
					_toss = hold + from - neck
				var u := inverse_lerp(flip, take, t)
				turn = Basis(_stage.xf.basis.x, deg_to_rad(116.0 * smoothstep(0.0, 1.0, u)))
				var x := 0.08 if _rig.clip == &"Wishbone" else -0.04
				var end := _stage.xf * Vector3(x, 0.76, 2.16)
				var arc := _toss.lerp(end, u) + Vector3.UP * (2.15 * u * (1.0 - u))
				var catch := hold + turn * (from - _joint(&"foot.R"))
				hold = arc.lerp(catch, smoothstep(0.78, 1.0, u))
		&"Hanging":
			hold = _rig.tail_grasp()
			from = _joint(&"spine", Vector3(0, 0.08, 0)).lerp(neck, smoothstep(0.13, 0.48, t))
		&"Drum":
			if t >= _at("slam"):
				var rise := 0.0
				for beat: String in RavagerKills.BEATS:
					var age := t - _at(beat)
					if age >= 0.0 and age < 0.13:
						rise = 0.05 * sin(PI * age / 0.13)
				hold = _stage.xf * Vector3(0, 0.17 + rise, 1.15)
		&"Ornament":
			if _rig.passed("slam"):
				_wall = hold
			if t >= _at("slam"):
				hold = _wall + _stage.xf.basis.z * (0.055 * smoothstep(_at("hit"), _at("hit") + 0.055, t))
		&"Headhunter":
			if _rig.passed("release"):
				_toss = hold
			if t >= _at("release"):
				var air := t - _at("release")
				hold = _toss + Vector3.UP * (0.33 - 4.9 * air) * air
	if t < _actor.blend_time:
		hold = _entry.lerp(hold, smoothstep(0.0, _actor.blend_time, t))
	var placed := Transform3D(turn, hold - turn * from)
	var root := placed * _joint(&"hips")
	root.y = _stage.xf.origin.y
	var pose := placed * _body.global_transform
	_actor.enemy.global_position = root
	_body.global_transform = pose
	# A sever or a wound on this very step must read the new pose too.
	for att: BoneAttachment3D in _body._attach.values():
		att.on_skeleton_update()


## Pythagoras at the hips. The soles move apart as the claws do, taking
## height out of the legs instead of lengthening the shins.
func _spread() -> void:
	var sk := _body.skeleton
	var scale := sk.global_basis.get_scale().y
	var half := _rig.grasp().distance_to(_rig.grasp(false)) * 0.5 / scale
	var hip := sk.get_bone_global_rest(sk.find_bone(&"thigh.L")).origin
	var foot_y := sk.get_bone_global_rest(sk.find_bone(&"foot.L")).origin.y
	var length := hip.y - foot_y - 0.012
	var split := smoothstep(_at("hit"), _at("hit") + 0.32, _rig.at)
	half = lerpf(minf(half, 0.69), 0.19, split)
	var y := length - sqrt(maxf(0.0, length * length - (half - hip.x) ** 2))
	_catch_l.offset = Vector3(-half, y, 0.0) * scale
	_catch_r.offset = Vector3(half, y, 0.0) * scale


func _by_ankle(foot: Vector3, hand: Vector3) -> Basis:
	var t := _rig.at
	var frame := _stage.xf.basis
	var line := _joint(&"head", Vector3(0, 0.10, 0)) - foot
	var pitch := 116.0
	var roll := 0.0
	if _rig.clip == &"Wishbone":
		pitch += 64.0 * smoothstep(_at("take") + 0.06, _at("lift"), t)
		roll = -28.0 * smoothstep(_at("hit"), _at("hit") + 0.19, t) + 34.0 * smoothstep(_at("hit") + 0.19, _at("go"), t)
		var lift := hand.y - _stage.xf.origin.y - 0.22
		pitch = minf(pitch, rad_to_deg(acos(clampf(-lift / line.length(), -1.0, 0.0))))
		var turn := frame * Basis(Vector3.BACK, deg_to_rad(roll)) * Basis(Vector3.RIGHT, deg_to_rad(pitch)) * frame.inverse()
		if t < _at("hit"):
			var across := turn * (foot - _joint(&"foot.L"))
			var spread := hand - _rig.grasp(false)
			if across.length() > 0.05 and spread.length() > 0.05:
				turn = Basis(Quaternion(across.normalized(), spread.normalized())) * turn
		return turn
	# Swing out on alternate sides. Once the hand comes down, the floor
	# sets the minimum arc. The shoulder and head arrive together.
	pitch += 57.0 * smoothstep(_at("take"), _at("high"), t)
	var side := 1.0
	var hit := _at("hit")
	for i: int in 3:
		var high := _at(TOPS[i])
		var next := _at(TOPS[i + 1])
		hit = _at(RavagerKills.BEATS[i])
		side = -1.0 if i == 1 else 1.0
		if t <= next:
			roll = side * 84.0 * (smoothstep(high, hit, t) - smoothstep(hit + 0.075, next, t))
			break
	var arc := Basis(Vector3.BACK, deg_to_rad(roll)) * Basis(Vector3.RIGHT, deg_to_rad(pitch))
	var turn := frame * arc * frame.inverse()
	var aim := turn * line
	var strike := smoothstep(hit - 0.13, hit, t) * (1.0 - smoothstep(hit + 0.04, hit + 0.23, t))
	# The back arches in recoil, lifting the head off the deck.
	var recoil := smoothstep(hit, hit + 0.065, t) * (1.0 - smoothstep(hit + 0.13, hit + 0.23, t))
	var height := _stage.xf.origin.y + 0.17 + 0.105 * recoil - hand.y
	var y := lerpf(maxf(aim.y, height), height, strike)
	var flat := aim.slide(Vector3.UP).lerp(frame * Vector3(side * line.length(), 0.0, 0.35), strike)
	var goal := flat.normalized() * sqrt(maxf(0.0, line.length_squared() - y * y)) + Vector3.UP * y
	# The ankle turns in the claw. Roll onto the back before the floor
	# catches the shoulders, so the lower arm never sweeps through it.
	var flat_time := smoothstep(hit - 0.20, hit - 0.04, t) * (1.0 - smoothstep(hit + 0.20, hit + 0.35, t))
	var back := Basis(goal.normalized(), deg_to_rad(-side * 91.0 * flat_time))
	return back * Basis(Quaternion(aim.normalized(), goal.normalized())) * turn


func release() -> void:
	_actor.limp = true
	_actor.release()
	if not is_instance_valid(_actor.enemy):
		return
	if not _actor.enemy.alive and not _body.gibbed:
		_body.drop_puppet()
	_actor.enemy.leave_scene()
