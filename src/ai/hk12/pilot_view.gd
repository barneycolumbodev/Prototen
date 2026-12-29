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
## How far the barrel may point off the sight while it catches up.
const OFF_AXIS := 0.16

var _arms: MeshInstance3D
var _hammer: Node3D
var _barrel: Node3D
var _hinge_at := Vector3.ZERO
var _tuck := 0.0
var _lift := 0.0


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
	_lift = lerpf(_lift, float(body.clip == &"Sweep"), 0.12)
	var carry := carried(SWEEP_LIFT * _lift)
	_hammer.global_transform = carry * kit.hammer_pose()
	# Lifted, the ends of the upper arms would come into the frame: the hammer alone.
	_arms.visible = _lift < 0.05
	_arms.global_transform = carry * robot.rig._model.global_transform
