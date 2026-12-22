class_name CineRef
extends RefCounted
## A live target for a hand, a boot, an eye or a gun in a scene
## (docs/design.md §5.9): a point on somebody's bone, or a point on the
## stage. Read every frame, so a grip stays on a man who moves.

var who: Puppet
var bone: StringName
## On a bone: rest-pose axes at his size (x = his left, y = up, z = the way he
## faces). On the stage: the point itself, in metres.
var offset: Vector3


static func on(p_who: Puppet, p_bone: StringName, p_offset: Vector3 = Vector3.ZERO) -> CineRef:
	var r: CineRef = CineRef.new()
	r.who = p_who
	r.bone = p_bone
	r.offset = p_offset
	return r


static func at(point: Vector3) -> CineRef:
	var r: CineRef = CineRef.new()
	r.offset = point
	return r


func world(stage: Transform3D) -> Vector3:
	return who.point(bone, offset) if who else stage * offset
