class_name LimbPose
extends RefCounted
## Two rigid links in skeleton space. Keep the wrist or foot orientation
## from the source clip, and bend the elbow or knee towards the pole.

static func reach(sk: Skeleton3D, tip: int, target: Vector3, pole: Vector3) -> void:
	var lower := sk.get_bone_parent(tip)
	var upper := sk.get_bone_parent(lower)
	var root := sk.get_bone_global_pose(upper)
	var joint := sk.get_bone_global_pose(lower)
	var end := sk.get_bone_global_pose(tip)
	var a := joint.origin - root.origin
	var b := end.origin - joint.origin
	var offset := target - root.origin
	if offset.length_squared() < 0.00001:
		return
	var axis := offset.normalized()
	var bend := pole.slide(axis).normalized()
	if bend.is_zero_approx():
		bend = axis.cross(Vector3.RIGHT).normalized()
	var d := clampf(offset.length(), absf(a.length() - b.length()) + 0.001, a.length() + b.length() - 0.001)
	var along := (a.length_squared() + d * d - b.length_squared()) / (2.0 * d)
	var elbow := axis * along + bend * sqrt(maxf(0.0, a.length_squared() - along * along))
	root.basis = Basis(Quaternion(a.normalized(), elbow.normalized())) * root.basis
	sk.set_bone_global_pose(upper, root)
	joint.origin = root.origin + elbow
	joint.basis = Basis(Quaternion(b.normalized(), (axis * d - elbow).normalized())) * joint.basis
	sk.set_bone_global_pose(lower, joint)
	end.origin = root.origin + axis * d
	sk.set_bone_global_pose(tip, end)
