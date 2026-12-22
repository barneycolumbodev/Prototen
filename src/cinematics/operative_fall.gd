class_name OperativeFall
extends RefCounted
## The operative gone limp (docs/design.md §5.9): the enemies' ragdoll on his
## own skeleton, built when he first needs it.

var bones: Dictionary[StringName, PhysicalBone3D] = {}
var running: bool = false
var _skeleton: Skeleton3D
var _sim: PhysicalBoneSimulator3D


func _init(skeleton: Skeleton3D) -> void:
	_skeleton = skeleton
	_sim = PhysicalBoneSimulator3D.new()
	_sim.name = "Fall"
	SmoothMotion.off(_sim)
	skeleton.add_child(_sim)
	for b: StringName in EnemyBody.RAGDOLL:
		var pb: PhysicalBone3D = EnemyBody.ragdoll_bone(b)
		_sim.add_child(pb)
		bones[b] = pb
	_sim.active = false


## Limp from the pose he's in, the whole body moving at `velocity` and turning
## over at `spin` (rad/s, world).
func start(velocity: Vector3, spin: Vector3 = Vector3.ZERO) -> void:
	if not running:
		running = true
		_sim.active = true
		_sim.influence = 1.0
		_sim.physical_bones_start_simulation()
		RagdollBudget.started(_sim)
	throw(velocity, spin)


func throw(velocity: Vector3, spin: Vector3 = Vector3.ZERO) -> void:
	var c: Vector3 = bones[&"chest"].global_position
	for pb: PhysicalBone3D in bones.values():
		pb.linear_velocity = velocity + spin.cross(pb.global_position - c)
		pb.angular_velocity = spin


func push(name: StringName, impulse: Vector3, at: Vector3) -> void:
	var pb: PhysicalBone3D = bones.get(name, bones[&"chest"])
	pb.apply_impulse(impulse, at - pb.global_position)


## A bone's transform as it lies. Bones without a body hang on the one above.
func bone(name: StringName) -> Transform3D:
	if bones.has(name):
		return bones[name].global_transform * bones[name].body_offset.affine_inverse()
	var i: int = _skeleton.find_bone(name)
	var p: int = _skeleton.get_bone_parent(i)
	if p < 0:
		return _skeleton.global_transform * _skeleton.get_bone_global_pose(i)
	return bone(_skeleton.get_bone_name(p)) * _skeleton.get_bone_pose(i)


## Keeps the skeleton drawing: nothing else moves it, and it only applies the
## simulation when something has.
func touch() -> void:
	var i: int = _skeleton.find_bone(&"fingers.R")
	_skeleton.set_bone_pose_rotation(i, _skeleton.get_bone_pose_rotation(i))


func stop() -> void:
	if not running:
		return
	running = false
	RagdollBudget.stopped(_sim)
	_sim.physical_bones_stop_simulation()
	_sim.active = false


## Out of the skeleton altogether (the next fall builds its own).
func remove() -> void:
	stop()
	if is_instance_valid(_sim):
		_sim.queue_free()
