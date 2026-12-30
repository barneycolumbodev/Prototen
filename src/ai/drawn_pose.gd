class_name DrawnPose
extends RefCounted
## The last word on how a man is drawn (docs/design.md §5.8). It runs when the
## skeleton is done and his hit zones, gun and plates have taken their places
## from it, just before the mesh is posed: what it changes is seen, never hit.
## The skeleton gets its own pose back right after.
##
## - A falling body moves on physics steps: its bones are drawn in between.
## - The aim is set on physics steps against his facing, which is drawn in
##   between them (SmoothMotion). The torso and the gun take up the difference,
##   or they would shiver against his legs while he turns.
## - What he does between actions, up close (EnemyLife).

## Aim differences below this (radians) aren't worth a pose.
const AIM_SKIP: float = 0.003
const TORSO_SHARE: float = EnemyPose.YAW_SHARE[0] + EnemyPose.YAW_SHARE[1]

## What he does between actions; null for the ones who don't stand about (bosses).
var life: EnemyLife
## Blinking and pain; null when his face is covered.
var face: EnemyFace
var _body: EnemyBody
var _sk: Skeleton3D
var _spine: int = -1
var _neck: int = -1
var _aim_was: float = 0.0
var _aim_now: float = 0.0
var _aim_tick: int = -1
## The gun's drawn pieces and where they belong; its node is the muzzle's and stays put.
var _gun: Node3D
var _pieces: Array[Node3D] = []
var _rests: Array[Transform3D] = []
var _gun_off: bool = false
var _falling: Array[PhysicalBone3D] = []
var _to_bone: Array[Transform3D] = []
var _ids: PackedInt32Array = PackedInt32Array()
var _was: Array[Transform3D] = []
var _now: Array[Transform3D] = []


func _init(body: EnemyBody) -> void:
	_body = body
	_sk = body.skeleton
	_spine = _sk.find_bone(&"spine")
	_neck = _sk.find_bone(&"neck")
	if body.owner_node is Enemy and body.config.boss == null:
		life = EnemyLife.new(body)
	face = EnemyFace.of(body)
	go_last()


## Call after anything new was hung on a bone, so that it's placed first.
func go_last() -> void:
	if _sk.skeleton_updated.is_connected(_draw):
		_sk.skeleton_updated.disconnect(_draw)
	_sk.skeleton_updated.connect(_draw)


## The aim for this step, as the pose takes it.
func aim(yaw: float) -> void:
	var tick: int = Engine.get_physics_frames()
	if tick != _aim_tick:
		# A step without a new aim in between: nothing to draw from.
		_aim_was = _aim_now if tick == _aim_tick + 1 else yaw
		_aim_tick = tick
	_aim_now = yaw


## His gun is leaving his hands (dropped, swapped, thrown): whole again.
func let_go() -> void:
	_set_gun(Transform3D.IDENTITY)
	_gun = null


func start_fall(bones: Dictionary[StringName, PhysicalBone3D]) -> void:
	let_go()
	_falling.assign(bones.values())
	_ids.clear()
	_to_bone.clear()
	for bone: StringName in bones:
		_ids.append(_sk.find_bone(bone))
		# The joint offset is fixed for the lifetime of the physical bone.
		_to_bone.append(bones[bone].body_offset.affine_inverse())
	_was.resize(_ids.size())
	_now.resize(_ids.size())
	_sample()
	_was.assign(_now)
	if not _sk.get_tree().physics_frame.is_connected(_sample):
		_sk.get_tree().physics_frame.connect(_sample)


func end_fall() -> void:
	_falling.clear()
	if _sk.is_inside_tree() and _sk.get_tree().physics_frame.is_connected(_sample):
		_sk.get_tree().physics_frame.disconnect(_sample)


func _sample() -> void:
	if not _sk.is_inside_tree():
		return
	var inv: Transform3D = _sk.global_transform.affine_inverse()
	for i: int in _falling.size():
		var pb: PhysicalBone3D = _falling[i]
		_was[i] = _now[i]
		_now[i] = inv * pb.global_transform * _to_bone[i]


func _draw() -> void:
	# A pending skeleton update can finish after a map change has removed
	# the actor from the tree. There is no pose left to draw in that case.
	if not _sk.is_inside_tree():
		return
	var f: float = SmoothMotion.fraction(_sk.get_tree())
	var changed: bool = f < 1.0 and _draw_between(f)
	if life and not _body.ragdolling and not _body.puppet:
		changed = life.draw() or changed
	if face:
		face.draw(_body.owner_node as Enemy)
	if changed:
		# All of it, and last: a bone set in here can leave the skeleton waiting
		# for an update that never comes. It then skips every second frame, and
		# the hit zones with it.
		_sk.force_update_all_bone_transforms()


## Whether it changed anything.
func _draw_between(f: float) -> bool:
	if not _falling.is_empty():
		for i: int in _ids.size():
			_sk.set_bone_global_pose(_ids[i], _was[i].interpolate_with(_now[i], f))
		return true
	return not _body.ragdolling and _draw_aim((_aim_was - _aim_now) * (1.0 - f))


func _draw_aim(yaw: float) -> bool:
	if absf(yaw) < AIM_SKIP or _aim_tick < Engine.get_physics_frames() - 1:
		_set_gun(Transform3D.IDENTITY)
		return false
	# The chest, the arms and the gun take the torso's share of the aim, the neck the rest.
	var spine: Transform3D = _sk.get_bone_global_pose(_spine)
	var turn: Transform3D = _about(spine.origin, yaw * TORSO_SHARE)
	if _body.gun:
		var held: Transform3D = _sk.global_transform.affine_inverse() * _body.gun.global_transform
		_set_gun(held.affine_inverse() * turn * held)
	_sk.set_bone_global_pose(_spine, turn * spine)
	var neck: Transform3D = _sk.get_bone_global_pose(_neck)
	_sk.set_bone_global_pose(_neck, _about(neck.origin, yaw * (1.0 - TORSO_SHARE)) * neck)
	return true


static func _about(at: Vector3, yaw: float) -> Transform3D:
	var turn: Basis = Basis(Vector3.UP, yaw)
	return Transform3D(turn, at - turn * at)


func _set_gun(off: Transform3D) -> void:
	var none: bool = off == Transform3D.IDENTITY
	if none and not _gun_off:
		return
	if _gun != _body.gun or not is_instance_valid(_gun):
		_gun = _body.gun
		_pieces.clear()
		_rests.clear()
		if _gun:
			for n: Node in _gun.get_children():
				if n is Node3D and n is not CollisionObject3D:
					_pieces.append(n as Node3D)
					_rests.append((n as Node3D).transform)
	_gun_off = not none
	for i: int in _pieces.size():
		if is_instance_valid(_pieces[i]):
			_pieces[i].transform = off * _rests[i]
