class_name PoseBlend
extends SkeletonModifier3D
## Carries a body from the pose it was found in (a ragdoll on the floor) into
## the clip that takes over, instead of a jump between the two (docs/design.md §5.7f).

var _from: Array[Transform3D] = []
var _left: float = 0.0
var _secs: float = 0.0


## `world`: every bone where it was (EnemyBody.shown_bones), for a skeleton
## that may have been moved since.
func start(sk: Skeleton3D, world: Array[Transform3D], seconds: float) -> void:
	var inv: Transform3D = sk.global_transform.affine_inverse()
	_from.resize(world.size())
	for i: int in world.size():
		var p: int = sk.get_bone_parent(i)
		_from[i] = (inv if p < 0 else world[p].affine_inverse()) * world[i]
	_secs = maxf(seconds, 0.01)
	_left = _secs
	influence = 1.0
	active = true


func stop() -> void:
	_left = 0.0
	active = false


func is_running() -> bool:
	return _left > 0.0


func step(delta: float) -> void:
	if _left <= 0.0:
		return
	_left -= delta
	if _left <= 0.0:
		active = false
		return
	influence = smoothstep(0.0, 1.0, _left / _secs)


func _process_modification_with_delta(_delta: float) -> void:
	var sk: Skeleton3D = get_skeleton()
	if sk == null or _from.size() != sk.get_bone_count():
		return
	for i: int in _from.size():
		sk.set_bone_pose_position(i, _from[i].origin)
		sk.set_bone_pose_rotation(i, _from[i].basis.get_rotation_quaternion())
