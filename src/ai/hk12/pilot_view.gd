class_name HK12PilotView
extends PilotView
## The heavy's: the 20 mm over the left shoulder, and his own two hands on the
## hammer. The clips move the arms; the view carries them.

## The slew ring, from the eye.
const RING := Vector3(-0.50, 0.03, -0.20)
## Up and out of the way of a hammer blow.
const CLEAR := Vector3(-0.16, 0.24, 0.1)
## A sweep comes round at hip height. Bring it up where he can see it land.
const SWEEP_LIFT := Vector3(0, 0.30, -0.12)
## A slam goes up over his head and comes down under his chin: lower while it's
## up, so that it doesn't hide who it's for, and out where he sees it land.
const RAISED := Vector3(0.10, -0.34, 0.06)
const LANDED := Vector3(0.0, 0.16, -0.24)
## The head goes down after it, this far below level, radians.
const NOD := -0.44
## How far the barrel may point off the sight while it catches up.
const OFF_AXIS := 0.16

var _arms: MeshInstance3D
var _hammer: Node3D
var _barrel: Node3D
var _hinge_at := Vector3.ZERO
var _tuck := 0.0
var _lift := 0.0
## How far the hull's bearing shows in the view: none of it walking, all of it
## once a blow is committed. Radians, and the hammer coming back off a hit.
var _turned := 0.0
var _jolt := 0.0
var _down := 0.0
var _kept := 0.0


func _build() -> void:
	var kit := robot.kit as HK12Armament
	_gun = _copy(kit.turret)
	_gun.transform = Transform3D.IDENTITY
	var cradle := _gun.find_child("Cradle", true, false) as Node3D
	cradle.rotation = Vector3.ZERO
	_hinge_at = cradle.position
	_barrel = cradle.find_child("Barrel", true, false) as Node3D
	_hammer = _copy(kit.hammer)
	var source := robot.rig._model.find_child("HK-12 Arms", true, false) as MeshInstance3D
	_arms = MeshInstance3D.new()
	_arms.mesh = source.mesh
	_arms.skin = source.skin
	add_child(_arms)
	_arms.skeleton = _arms.get_path_to(source.get_node(source.skeleton))
	_draw_held(_arms)


func muzzle(point: Vector3) -> Vector3:
	return _gun.global_transform * (_hinge_at + point)


func jolt() -> void:
	_jolt = 1.0


## He looks where it lands. The sight he shoots and steers with doesn't. What
## the camera motion setting keeps back of that, the hammer makes up for, so it
## comes down in the same place on the screen.
func nod(pitch: float) -> float:
	var blow := (robot as HeavyDestroyer).blow
	var want := 0.0
	if blow and blow.slam:
		var after := blow.clock - blow.windup
		want = smoothstep(-0.16, -0.01, after) * (1.0 - smoothstep(0.34, 0.95, after))
	# Broken off, it comes back up by itself.
	_down = want if want > _down else move_toward(_down, want, 0.05)
	var full := minf(0.0, NOD - pitch) * _down
	_kept = full * (1.0 - Settings.motion_scale())
	return full - _kept


func _place(_aim: Vector3) -> void:
	var kit := robot.kit as HK12Armament
	var body := robot.rig as HK12
	_tuck = lerpf(_tuck, float(not body.clip.is_empty()), 0.16)
	var at := _hung(RING + CLEAR * _tuck)
	# The rounds follow the real turret, so show it swinging on to the sight.
	var line := _cam.global_basis.inverse() * kit.line()
	var off := Vector2(line.x, line.y).limit_length(OFF_AXIS)
	_gun.global_transform = _cam.global_transform \
			* Transform3D(Basis.looking_at(Vector3(off.x, off.y, -1.0), Vector3.UP, true), at)
	_barrel.position = kit.barrel.position
	_lift = lerpf(_lift, float(body.clip.begins_with("Sweep")), 0.12)
	# The blow goes where the hull is committed to, not where he has looked since.
	var blow := (robot as HeavyDestroyer).blow
	var gap := wrapf(robot.rotation.y + PI - _look.x, -PI, PI) if blow else 0.0
	_turned = lerp_angle(_turned, gap, 0.35 if blow else 0.12)
	_jolt = move_toward(_jolt, 0.0, 0.09)
	var kick := Vector3(0, 0.035, 0.11) * _jolt * _jolt * Settings.motion_scale()
	var offset := SWEEP_LIFT * _lift + kick
	var level := 0.0
	if blow and blow.slam:
		# Against the real floor, not hung from the view.
		var u := blow.clock / blow.windup
		level = smoothstep(0.5, 0.8, u) * (1.0 - smoothstep(1.4, 1.9, u))
		var raised := smoothstep(0.15, 0.45, u) * (1.0 - smoothstep(0.84, 0.95, u))
		offset += RAISED * raised + LANDED * level * (1.0 - raised)
	var carry := carried(offset, _turned, -(_cam.global_rotation.x + _kept) * level)
	_hammer.global_transform = carry * kit.hammer_pose()
	# Lifted, or looked down on, the ends of the upper arms would come into the
	# frame: the hammer alone.
	_arms.visible = _lift < 0.05 and level <= 0.0
	_arms.global_transform = carry * robot.rig._model.global_transform
