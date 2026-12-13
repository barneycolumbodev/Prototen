class_name RollCall
extends RefCounted
## The Governor's sight keeps a firing order, never a list of guaranteed hits.
## Follow the point originally painted, even if another point would be closer now.

class Mark:
	var target: Node3D
	var index: int
	var point: Vector3

	func _init(node: Node3D, zone: int, at: Vector3) -> void:
		target = node
		index = zone
		point = at

	func refresh(player: Player, cam: Camera3D, reach: float) -> bool:
		if not is_instance_valid(target) or not target.is_in_group(AimAssist.GROUP):
			return false
		var points: PackedVector3Array = target.call(&"aim_points")
		if index >= points.size():
			return false
		point = points[index]
		var eye: Vector3 = cam.global_position
		return eye.distance_squared_to(point) <= reach * reach and cam.is_position_in_frustum(point) \
				and AimAssist.has_line_of_sight(player, eye, point, target)


var marks: Array[Mark] = []
var active: bool = false
var firing: bool = false


func clear() -> void:
	active = false
	marks.clear()
	firing = false


## Request one press only on a ready action. A buffered synthetic press could
## otherwise fire after LT was released or a target disappeared behind cover.
func trigger(player: Player, gun: GunMechanism, pull: bool) -> bool:
	active = true
	var cam: Camera3D = player.camera()
	var d: WeaponData = gun.data
	for i: int in range(marks.size() - 1, -1, -1):
		if not marks[i].refresh(player, cam, d.overdrive_mark_range):
			marks.remove_at(i)
	if firing and marks.is_empty():
		firing = false
		return false
	if gun.state != GunMechanism.State.READY:
		return pull and not firing
	if not firing and marks.size() < mini(d.overdrive_marks, gun.overdrive_rounds):
		_paint(player, cam, d)
	if pull and not marks.is_empty():
		firing = true
	return firing or pull


func take_point() -> Vector3:
	var mark: Mark = marks.pop_front()
	firing = not marks.is_empty()
	return mark.point


func _paint(player: Player, cam: Camera3D, d: WeaponData) -> void:
	var eye: Vector3 = cam.global_position
	var forward: Vector3 = -cam.global_basis.z
	var best: float = cos(deg_to_rad(d.overdrive_mark_deg))
	var coarse_reach: float = d.overdrive_mark_range + 3.0
	var chosen: Node3D
	var zone: int
	var point: Vector3
	for node: Node in player.get_tree().get_nodes_in_group(AimAssist.GROUP):
		var target := node as Node3D
		if not target or not target.has_method(&"aim_points"):
			continue
		# Reject distant and off-axis actors before asking the rig for bone positions.
		var to_target: Vector3 = target.global_position - eye
		if to_target.length_squared() > coarse_reach * coarse_reach:
			continue
		if to_target.length_squared() > 16.0 and forward.dot(to_target) < 0.75 * to_target.length():
			continue
		var points: PackedVector3Array = target.call(&"aim_points")
		for i: int in points.size():
			var offset: Vector3 = points[i] - eye
			var distance: float = offset.length()
			if distance < 0.3 or distance > d.overdrive_mark_range:
				continue
			var alignment: float = forward.dot(offset) / distance
			if alignment > best and AimAssist.has_line_of_sight(player, eye, points[i], target):
				best = alignment
				chosen = target
				zone = i
				point = points[i]
	if not chosen:
		return
	# Sitting on one silhouette must not paint everyone beside it.
	for mark: Mark in marks:
		if mark.target == chosen:
			return
	marks.append(Mark.new(chosen, zone, point))
	Sfx.play_ui(&"wheel_tick", -6.0, 0.02)
