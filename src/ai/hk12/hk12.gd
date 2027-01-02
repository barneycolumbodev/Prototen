class_name HK12
extends HK09
## The heavy destroyer's body. Boots instead of springs, both hands on a
## hammer: every close attack is a whole-body clip (motion.py), not arm IK.

## Seconds into each clip that the hammer lands, as authored in motion.py.
const BLOWS: Dictionary[StringName, float] = {
	&"Sweep": 0.72, &"Slam": 0.95, &"SweepDrive": 0.72, &"SlamDrive": 0.95,
}
## When the knee hits the floor in Collapse.
const KNEEL := 0.62

## The end of Sweep, from where the hammer is back in front of it.
const RETURN := 0.52
## The driven clips take one whole step. Both feet are still down, and flat, at
## this many seconds; the last of them is home again by this share of the wind-up.
const STANCE := 0.26
const HOME := 2.04
## Metres a boot may be put out of the clip's way to keep it where it stands.
const GIVE := 0.45

var clip := &""
var _tempo := 1.0
## The ankles with both boots down, left then right, and where each boot's
## ground contact is from its ankle.
var _spring: Array[int] = []
var _stood: Array[Transform3D] = []
var _sole: Array[Vector3] = []
var _flat: Array[Quaternion] = []
## Each boot's contact in the last frame, and how far it's been held back.
var _trod: Array[Vector3] = [Vector3.INF, Vector3.INF]
var _slip: Array[float] = [0.0, 0.0]
var _step_share := -1.0


func _init() -> void:
	paces = [0.95, 0.0, 5.4, 5.4]
	releases = [10.0 / 60, 0.0, 12.0 / 60, 12.0 / 60]
	landings = [&"hk12_step", &"", &"hk12_step", &"hk12_step"]
	_jet_at = Vector3(0.06, -0.26, -0.20)
	_cell_at = Vector3(0.0535, -0.037, 0.350)
	_shell_name = "HK-12"


func _ready() -> void:
	super()
	Sfx.bank(&"hk12_step")
	_player.play(&"SlamDrive", 0.0)
	_player.seek(STANCE, true)
	_spring.assign([_skeleton.find_bone("Spring.L"), _skeleton.find_bone("Spring.R")])
	for i: int in 2:
		var ankle := _skeleton.get_bone_global_pose(_spring[i])
		_stood.append(ankle)
		_sole.append(ankle.affine_inverse() * _skeleton.get_bone_global_pose(_toes[i]).origin)
		_flat.append(_skeleton.get_bone_pose_rotation(_toes[i]))
	_play(Mode.WALK)


func busy() -> bool:
	return super() or not clip.is_empty()


## Start a hammer blow so that it lands `windup` seconds from now.
func strike(blow: StringName, windup: float) -> void:
	_play(Mode.WALK)
	clip = blow
	_tempo = BLOWS[blow] / windup
	_trod.fill(Vector3.INF)
	_slip.fill(0.0)
	_step_share = -1.0
	_player.play(blow, 0.14)
	_player.advance(0.0)


## The legs of a driven blow, after the chassis has moved. The clip takes a
## whole step; this one is `share` of it, `moved` metres of it just now and `u`
## of the wind-up in. A boot that's down stays down where it is.
func tread(moved: float, share: float, u: float, delta: float) -> void:
	_step_share = share if _step_share < 0.0 else move_toward(_step_share, share, delta * 5.0)
	# Out of the walk and back into it the boots are the clip's own.
	var k := maxf(_step_share, 1.0 - smoothstep(0.16, 0.3, u) * (1.0 - smoothstep(HOME, HOME + 0.2, u)))
	for i: int in 2:
		var ankle := _stood[i].interpolate_with(_skeleton.get_bone_global_pose(_spring[i]), k)
		var toe := ankle * _sole[i]
		var down := toe.y < (_stood[i] * _sole[i]).y + 0.015
		if down and _trod[i].is_finite():
			_slip[i] = clampf(_slip[i] - moved - (toe.z - _trod[i].z), -GIVE, GIVE)
		else:
			_slip[i] = move_toward(_slip[i], 0.0, delta * 3.0)
		_trod[i] = toe if down else Vector3.INF
		ankle.origin.z += _slip[i]
		var turn := _skeleton.get_bone_pose_rotation(_toes[i])
		_skeleton.set_bone_global_pose(_spring[i], Transform3D(ankle.basis, _skeleton.get_bone_global_pose(_spring[i]).origin))
		LimbPose.reach(_skeleton, _spring[i], ankle.origin, Vector3(0.2 if i == 0 else -0.2, 0, 1))
		_skeleton.set_bone_pose_rotation(_toes[i], _flat[i].slerp(turn, k))


## The head met something that doesn't move: it comes back off it, and the
## arms get the hammer home on this side of the wall in the `left` seconds.
func jam(left: float) -> void:
	var back := _player.get_animation(&"Sweep")
	_player.play(&"Sweep", 0.16)
	_player.seek(back.length - RETURN, false)
	_tempo = RETURN / maxf(left, 0.1)


func walk() -> void:
	clip = &""
	super()


func advance_gait(delta: float, travel: bool = false) -> void:
	if clip.is_empty():
		super(delta, travel)
	elif delta > 0.0:
		_elapsed += delta
		_player.advance(delta * _tempo)


## Down on one knee behind the hammer. Shut down or dead, it goes the same way.
func collapse() -> void:
	blackout()
	rotation.x = 0.0
	_folded.clear()
	_play(Mode.WALK)
	clip = &"Collapse"
	_tempo = 1.0
	_player.play(clip, 0.12)
	_player.advance(0.0)
	_vent()
	Sfx.play_at(&"impact_metal", global_position + Vector3.UP, 3.0)


func fold(delta: float) -> void:
	var length := _player.get_animation(&"Collapse").length
	if _elapsed >= length:
		return
	var before := _elapsed
	advance_gait(delta)
	if before < KNEEL and _elapsed >= KNEEL:
		Sfx.play_at(&"hk12_slam", global_position, -1.0)
	if _elapsed >= length:
		for i: int in _skeleton.get_bone_count():
			_folded.append(_skeleton.get_bone_pose(i))
		# Rise to a neutral walk.
		_player.play(&"Walk", 0.0)
		_player.advance(0.0)
		_upright.clear()
		for i: int in _skeleton.get_bone_count():
			_upright.append(_skeleton.get_bone_pose(i))
		_blend_fold(1.0)
