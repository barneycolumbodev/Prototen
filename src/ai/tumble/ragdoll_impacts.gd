class_name RagdollImpacts
extends RefCounted
## What a ragdoll ran into on the last physics step, and how hard
## (docs/design.md §5.7f). Real contacts from the physics engine, bone by
## bone: the speed is what the bone had into the surface *before* the step
## took it away, spin included, so a head that whips round hits harder than
## the shoulders it's on.

class Hit:
	var bone: StringName
	var collider: Object
	var at: Vector3
	## Out of what he hit, toward him.
	var normal: Vector3
	## Into it, m/s.
	var speed: float
	## The bone's whole velocity before it.
	var velocity: Vector3

	func is_floor() -> bool:
		return normal.y > 0.55


const MAX_CONTACTS: int = 4

var _names: Array[StringName] = []
var _bodies: Array[PhysicalBone3D] = []
var _lin: PackedVector3Array = PackedVector3Array()
var _ang: PackedVector3Array = PackedVector3Array()
var _fastest: float = 0.0


func watch(bones: Dictionary[StringName, PhysicalBone3D]) -> void:
	_names.assign(bones.keys())
	_bodies.assign(bones.values())
	_lin.resize(_bodies.size())
	_ang.resize(_bodies.size())
	for pb: PhysicalBone3D in _bodies:
		PhysicsServer3D.body_set_max_contacts_reported(pb.get_rid(), MAX_CONTACTS)
	remember()


## The speeds the next step starts with. Call it last in the tick.
func remember() -> void:
	_fastest = 0.0
	for i: int in _bodies.size():
		_lin[i] = _bodies[i].linear_velocity
		_ang[i] = _bodies[i].angular_velocity
		_fastest = maxf(_fastest, _lin[i].length_squared())
	_fastest = sqrt(_fastest)


## The hardest contact of each bone on the last step at `least` m/s or more,
## hardest first.
func read(least: float) -> Array[Hit]:
	var out: Array[Hit] = []
	if _fastest < least * 0.7:
		return out
	for i: int in _bodies.size():
		var pb: PhysicalBone3D = _bodies[i]
		if pb.collision_layer == 0:
			continue
		var st: PhysicsDirectBodyState3D = PhysicsServer3D.body_get_direct_state(pb.get_rid())
		if st == null:
			continue
		var best: Hit = null
		for c: int in st.get_contact_count():
			var n: Vector3 = st.get_contact_local_normal(c)
			var at: Vector3 = st.get_contact_local_position(c)
			var v: Vector3 = _lin[i] + _ang[i].cross(at - pb.global_position)
			var sp: float = -v.dot(n)
			if sp < least or (best and sp <= best.speed):
				continue
			var other: Object = st.get_contact_collider_object(c)
			if other == null:
				continue
			best = Hit.new()
			best.bone = _names[i]
			best.collider = other
			best.at = at
			best.normal = n
			best.speed = sp
			best.velocity = v
		if best:
			out.append(best)
	out.sort_custom(func(a: Hit, b: Hit) -> bool: return a.speed > b.speed)
	return out


## Standing on something, or lying on it.
func touching_floor(bones: Array[StringName]) -> bool:
	for i: int in _bodies.size():
		if _names[i] not in bones or _bodies[i].collision_layer == 0:
			continue
		var st: PhysicsDirectBodyState3D = PhysicsServer3D.body_get_direct_state(_bodies[i].get_rid())
		if st == null:
			continue
		for c: int in st.get_contact_count():
			if st.get_contact_local_normal(c).y > 0.55 and not (st.get_contact_collider_object(c) is PhysicalBone3D):
				return true
	return false
