class_name PilotView
extends Node3D
## What a pilot sees of his own machine (docs/design.md §8.8j).
##
## The scanner is steadied: it looks where the pilot looks while the hull
## under it leans up to 28 degrees into a run and turns after it. Drawn where
## they really are, the turbine frame closes over the camera at full speed and
## the gun arm swings through the sight. So the pilot's camera draws nothing of
## the real machine. It gets copies of the weapons, mounted to the view, in
## front of the world like any held gun (§5.7e). Every other camera, and
## everything that shoots back, still has the machine itself.

## The elbow of the gun, from the eye. The rails hang 0.2 m outboard of it.
const MOUNT := Vector3(-0.17, -0.40, -0.20)
## Out of the frame, for the moves that need the arms.
const STOWED := Vector3(-0.10, -0.55, 0.22)
## The gun turns in to the point under the sight, but not past these ranges.
const CONVERGE := Vector2(7.0, 60.0)
## The cut is made at chest height, under the frame. Show it nearer the sight.
const SAW_LIFT := Vector3(0, 0.13, 0)
const DRIFT := 0.0035
const LAG := 0.016

var robot: HunterKiller
var _cam: Camera3D
var _own: Dictionary[GeometryInstance3D, int] = {}
var _gun: Node3D
var _saw: Node3D
var _hinge: Node3D
var _disc: Node3D
var _kick := 0.0
## The copies' own materials. Freed with this node, after the meshes that wear them.
var _finish: Array[Material] = []
var _look := Vector2.ZERO
var _swing := Vector2.ZERO
var _slip := Vector3.ZERO


func setup(machine: HunterKiller, camera: Camera3D) -> void:
	robot = machine
	_cam = camera
	# The power shutters are only made once something changes them.
	robot._set_health(robot.health)
	for piece: GeometryInstance3D in robot.rig.find_children("*", "GeometryInstance3D", true, false):
		_own[piece] = piece.layers
		piece.layers = OperativeBody.EXTERNAL_LAYER
	_build()
	FirstPersonDepth.cover(self)
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		for i: int in mesh.mesh.get_surface_count():
			_finish.append(mesh.get_active_material(i))


func release() -> void:
	for piece: GeometryInstance3D in _own:
		if is_instance_valid(piece):
			piece.layers = _own[piece]
	_own.clear()


func _build() -> void:
	_gun = _copy(robot.kit.rail)
	_saw = _copy(robot.kit.cassette)
	_hinge = _saw.find_child("Hinge", true, false) as Node3D
	_disc = _hinge.get_node("Disc")


func _copy(source: Node3D) -> Node3D:
	var held := source.duplicate() as Node3D
	add_child(held)
	for piece: GeometryInstance3D in held.find_children("*", "GeometryInstance3D", true, false):
		_draw_held(piece)
	if held is GeometryInstance3D:
		_draw_held(held as GeometryInstance3D)
	return held


func _draw_held(piece: GeometryInstance3D) -> void:
	piece.layers = 1
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Whether the pilot is looking through the scanner, not a cutaway camera.
func live() -> bool:
	return _cam.current


## Where a shot leaves the gun the pilot can see.
func muzzle(point: Vector3) -> Vector3:
	return _gun.global_transform * point


func recoil() -> void:
	_kick = 1.0


## After the camera has moved this tick.
func frame(delta: float, look: Vector2, aim: Vector3) -> void:
	visible = live()
	if not visible:
		return
	_kick = move_toward(_kick, 0.0, delta * 5.5)
	var ease_in := 1.0 - exp(-delta * 11.0)
	var turned := Vector2(wrapf(look.x - _look.x, -PI, PI), look.y - _look.y) / maxf(delta, 0.001)
	_look = look
	_swing = _swing.lerp((turned * LAG).limit_length(0.05), ease_in)
	_slip = _slip.lerp(_cam.global_basis.inverse() * robot.get_real_velocity() * DRIFT, ease_in)
	_place(aim)


## The hull's own pose as it looks with the head facing front, carried round
## with the view (`lift` in its axes). For anything an animation moves. `off`
## and `up`: how far round and above the view to show it, radians.
func carried(lift := Vector3.ZERO, off := 0.0, up := 0.0) -> Transform3D:
	var seat := Transform3D(Basis(Vector3.UP, robot.rotation.y + PI),
			robot.global_position + Vector3.UP * robot.config.scanner_height)
	return _cam.global_transform * Transform3D(Basis(Vector3.RIGHT, up) * Basis(Vector3.UP, off), lift) * seat.affine_inverse()


## How far the scanner looks away from the sight, radians, while it's at `pitch`.
func nod(_pitch: float) -> float:
	return 0.0


## A mount fixed to the view, dragging a little behind every move.
func _hung(at: Vector3) -> Vector3:
	return at - Vector3(_slip.x, _slip.y, _slip.z * 0.5) + Vector3(_swing.x, _swing.y, 0.0)


func _toward(from: Vector3, aim: Vector3) -> Basis:
	var reach := CONVERGE.y
	if aim.is_finite():
		reach = clampf(_cam.global_position.distance_to(aim), CONVERGE.x, CONVERGE.y)
	return Basis.looking_at(Vector3(0, 0, -reach) - from, Vector3.UP, true)


func _place(aim: Vector3) -> void:
	var kit := robot.kit
	var at := _hung(MOUNT + STOWED * (1.0 - smoothstep(0.0, 1.0, kit._raise)))
	at.z += 0.12 * _kick
	var bore := at + Vector3.LEFT * 0.205
	var turn := _toward(bore, aim) * Basis(Vector3.RIGHT, -0.10 * _kick)
	_gun.global_transform = _cam.global_transform * Transform3D(turn, at)
	_saw.visible = kit.hinge.visible
	if _saw.visible:
		_hinge.transform = kit.hinge.transform
		_disc.transform = kit.disc.transform
		_saw.global_transform = carried(SAW_LIFT) * kit.right.mount_pose()
