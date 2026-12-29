class_name HK09Armament
extends RefCounted
## The walk and sprint animate the whole body. Solve the two arm chains on top
## of that pose, keeping their original lengths and each hardpoint at the elbow.

const GUN := preload("res://assets/characters/hk09/rail_cannon.glb")
const SAW := preload("res://assets/characters/hk09/folding_saw.glb")

var skeleton: Skeleton3D
var rail: Node3D
var cassette: Node3D
var hinge: Node3D
var disc: Node3D
var coil := ShaderMaterial.new()
var motor := AudioStreamPlayer3D.new()
var _deploy := 0.0
var _raise := 0.0
var _kick := 0.0
var _aim := Vector3.ZERO
var _look := 0.0
var _scanner: int
var _scanner_down: Basis


# The moving parent bones can leave tiny scale errors in the pose. Interpolate
# only rotations, and skip the blend entirely once the hardpoint is in place.
static func _rotate(current: Basis, target: Basis, weight: float) -> Basis:
	if weight >= 1.0:
		return target
	return current.orthonormalized().slerp(target, weight)


class Arm:
	var upper: int
	var lower: int
	var upper_length: float
	var upper_dir: Vector3
	var upper_rest: Basis
	var socket: Basis
	var aim_offset: Basis
	var skeleton: Skeleton3D

	func _init(sk: Skeleton3D, side: String, kit: Node3D) -> void:
		skeleton = sk
		upper = sk.find_bone("Biceps" + side)
		lower = sk.find_bone("Forearm" + side)
		var wrist := sk.find_bone("Claw" + side)
		var elbow := sk.get_bone_global_rest(lower)
		var shoulder := sk.get_bone_global_rest(upper)
		upper_rest = shoulder.basis.orthonormalized()
		upper_length = shoulder.origin.distance_to(elbow.origin)
		upper_dir = shoulder.origin.direction_to(elbow.origin)
		var lower_dir := elbow.origin.direction_to(sk.get_bone_global_rest(wrist).origin)
		socket = elbow.basis.inverse() * Basis(Quaternion(Vector3.BACK, lower_dir))
		aim_offset = socket.inverse().orthonormalized()
		var mount := BoneAttachment3D.new()
		sk.add_child(mount)
		mount.bone_idx = lower
		mount.add_child(kit)
		kit.basis = socket

	func pose(elbow_dir: Vector3, forward: Vector3, weight: float) -> void:
		var bicep := skeleton.get_bone_global_pose(upper)
		var turned := Basis(Quaternion(upper_dir, elbow_dir.normalized()))
		bicep.basis = HK09Armament._rotate(bicep.basis, turned * upper_rest, weight)
		skeleton.set_bone_global_pose(upper, bicep)
		var elbow := skeleton.get_bone_global_pose(lower)
		var aim := Basis.looking_at(forward, Vector3.UP, true)
		elbow.basis = HK09Armament._rotate(elbow.basis, aim * aim_offset, weight)
		skeleton.set_bone_global_pose(lower, elbow)

	## BoneAttachment updates at the end of the frame. Fire from this tick's pose.
	func mount_pose() -> Transform3D:
		var elbow := skeleton.get_bone_global_pose(lower)
		return skeleton.global_transform * Transform3D(elbow.basis * socket, elbow.origin)


var left: Arm
var right: Arm


func _init(sk: Skeleton3D) -> void:
	skeleton = sk
	_scanner = sk.find_bone("Scanner")
	_scanner_down = Basis(Vector3.RIGHT, 0.41) * sk.get_bone_global_rest(_scanner).basis.orthonormalized()
	motor.bus = &"SFX"
	motor.unit_size = 10.0
	motor.max_distance = 65.0
	sk.add_child(motor)
	_fit()


func _fit() -> void:
	var sk := skeleton
	rail = GUN.instantiate() as Node3D
	cassette = SAW.instantiate() as Node3D
	# glTF imports the finish in COLOR_0 but does not enable it on untextured PBR materials.
	for weapon: Node3D in [rail, cassette]:
		for mesh: MeshInstance3D in weapon.find_children("*", "MeshInstance3D", true, false):
			var mat := mesh.get_active_material(0) as StandardMaterial3D
			mat.vertex_color_use_as_albedo = true
	left = Arm.new(sk, ".L", rail)
	right = Arm.new(sk, ".R", cassette)
	hinge = cassette.find_child("Hinge", true, false) as Node3D
	disc = hinge.get_node("Disc")
	hinge.visible = false
	coil.shader = preload("res://src/ai/hk09/induction.gdshader")
	(rail.find_child("Induction", true, false) as MeshInstance3D).material_override = coil


func sound(cue: StringName, duration: float) -> void:
	motor.stop()
	var bank := Sfx.bank(cue)
	if bank.is_empty():
		return
	motor.stream = bank[0]
	motor.position = Vector3(0, 1.67, 0.45)
	motor.pitch_scale = clampf(motor.stream.get_length() / duration, 0.6, 1.5)
	motor.play()


func recoil() -> void:
	_kick = 1.0


func power_off() -> void:
	_deploy = 0.0
	_raise = 0.0
	_look = 0.0
	_kick = 0.0
	hinge.hide()
	coil.set_shader_parameter(&"charge", 0.0)


func update(delta: float, target: Vector3, charge: float, blade: Vector3) -> void:
	# The scanner dips to follow a close target. Use an absolute orientation
	# when the feet stop and the walk clip is no longer writing new poses.
	_look = move_toward(_look, float(blade.is_finite()), delta * 4.5)
	if _look > 0.0:
		var pose := skeleton.get_bone_global_pose(_scanner)
		pose.basis = _rotate(pose.basis, _scanner_down, _look)
		skeleton.set_bone_global_pose(_scanner, pose)
	coil.set_shader_parameter(&"charge", charge)
	_raise = move_toward(_raise, float(target.is_finite()), delta * 4.0)
	_kick = move_toward(_kick, 0.0, delta * 4.5)
	if target.is_finite():
		_aim = skeleton.to_local(target)
	if _raise > 0.0:
		var upper := Vector3(0.18, -0.83, 0.48 - _kick * 0.38).normalized()
		var elbow := skeleton.get_bone_global_pose(left.upper).origin + upper * left.upper_length
		var dir := (_aim - elbow).normalized()
		var offset := Basis.looking_at(dir, Vector3.UP, true).x * 0.205
		left.pose(upper, (_aim - elbow - offset).normalized() + Vector3.UP * _kick * 0.19, _raise)

	_deploy = move_toward(_deploy, float(blade.is_finite()), delta * 3.8)
	hinge.visible = _deploy > 0.0
	if not hinge.visible:
		return
	hinge.rotation.x = PI * (1.0 - smoothstep(0.0, 1.0, _deploy))
	disc.rotate_x(delta * 1340.0 * _deploy)
	if blade.is_finite():
		_pose_saw(skeleton.to_local(blade))


func _pose_saw(at: Vector3) -> void:
	# Triangle from shoulder to spindle, corrected for the outboard cassette.
	# Lead with the right elbow so the broad side of the disc faces the player.
	var shoulder := skeleton.get_bone_global_pose(right.upper).origin
	var length := right.upper_length
	var reach := hinge.position.z + disc.position.z
	var offset := Vector3.RIGHT * hinge.position.x
	var upper := Vector3.ZERO
	var forward := Vector3.BACK
	for i: int in 3:
		var axis := at - offset - shoulder
		var d := clampf(axis.length(), 0.22, length + reach - 0.001)
		var along := (length * length + d * d - reach * reach) / (2.0 * d)
		axis = axis.normalized()
		var bend := Vector3(-1, -0.8, 0).slide(axis).normalized()
		upper = axis * along + bend * sqrt(maxf(0.0, length * length - along * along))
		forward = (axis * d - upper).normalized()
		offset = Basis.looking_at(forward, Vector3.UP, true).x * hinge.position.x
	right.pose(upper, forward, _deploy)
