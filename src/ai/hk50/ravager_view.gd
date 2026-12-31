class_name RavagerView
extends PilotView
## Its pilot's own two arms (docs/design.md §8.8l): the machine's real ones,
## drawn from where its head really is. A blow follows the sight up and down;
## on the run they mostly stay with the ground. With a man in its hand they're
## drawn where they are, at their true depth, because he is.

const STRIDE_PITCH := 0.30
## A blow is thrown at chest height. Show it nearer the sight.
const RAISE := Vector3(0.0, 0.17, -0.10)
## On the run its hands land under the bottom of the frame. Bring the reach up
## into it: the ground coming at you between two forearms is the gallop.
const STRIDE_RAISE: Array[Vector3] = [Vector3(0, 0.10, -0.06), Vector3(0, 0.26, -0.14), Vector3(0, 0.36, -0.20)]

## Round blows bring the shoulder end of the arm past the eye. They stay where they are.
const OPEN_ARMED: Array[StringName] = [&"Backhand", &"Lash", &"RoarQuick"]

var _arms: MeshInstance3D
var _tail: MeshInstance3D
var _with := 0.3
var _real := 0.0
var _up := 0.0
var _run := Vector3.ZERO


func _build() -> void:
	_arms = _twin("HK-50 Arms")
	_draw_held(_arms)
	_tail = _twin("HK-50 Tail")
	_tail.hide()


func _twin(piece: String) -> MeshInstance3D:
	var source := robot.rig._model.find_child(piece, true, false) as MeshInstance3D
	var out := MeshInstance3D.new()
	out.mesh = source.mesh
	out.skin = source.skin
	for i: int in source.mesh.get_surface_count():
		out.set_surface_override_material(i, source.get_active_material(i))
	add_child(out)
	out.skeleton = out.get_path_to(source.get_node(source.skeleton))
	return out


## 0..1: how far the arms are where they really are.
func real() -> float:
	return _real


func muzzle(point: Vector3) -> Vector3:
	return point


func _place(_aim: Vector3) -> void:
	var beast := robot as Ravager
	# The tail coming round is really there: it's where it looks to be.
	_tail.visible = beast.body.whirl > 0.0
	# Winding up the discus its own arm comes right round through the pilot's eyes.
	var round := beast.body.clip == &"Discus" and beast.body.at > 0.13 and beast.body.at < HK50.SHEET.at(&"Discus", "go") - 0.05
	_arms.visible = not _tail.visible and not round
	_tail.global_transform = robot.rig._skeleton.global_transform
	var pilot := robot.pilot as RavagerPilot
	var striking := beast.moves.doing in [RavagerMoves.Doing.BLOW, RavagerMoves.Doing.WIND, RavagerMoves.Doing.SUPER, RavagerMoves.Doing.DIVE] \
			or beast.grip.phase == RavagerGrip.Phase.REACH
	_with = lerpf(_with, 0.85 if striking else STRIDE_PITCH, 0.2)
	_real = move_toward(_real, 1.0 if beast.grip.hand or beast.grip.phase == RavagerGrip.Phase.THROW else 0.0, 0.11)
	var yaw := robot.rotation.y + PI
	var seat := Transform3D(Basis(Vector3.UP, yaw), pilot.head)
	var pitch := clampf(pilot._pitch, -1.1, 0.9) * _with * (1.0 - _real)
	_up = lerpf(_up, float(striking and beast.body.clip not in OPEN_ARMED), 0.25)
	var stride := STRIDE_RAISE[beast.body.gait] if beast.body.gait >= 0 and not beast.moves.airborne() else Vector3.ZERO
	_run = _run.lerp(stride, 0.07)
	var sway := (Vector3(_swing.x - _slip.x, _swing.y - _slip.y, 0.0) + _run.lerp(RAISE, _up)) * (1.0 - _real)
	var eye := _cam.global_position + _cam.global_basis * sway
	var carry := Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch), eye.lerp(pilot.head, _real)) * seat.affine_inverse()
	_arms.global_transform = carry * robot.rig._skeleton.global_transform
	_arms.set_instance_shader_parameter(FirstPersonDepth.PARAM, lerpf(FirstPersonDepth.SCALE, 1.0, _real))
