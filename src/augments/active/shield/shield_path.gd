class_name ShieldPath
extends RefCounted
## Shared by the windup sight and the flying shield. No steering before
## contact, and no homing in flight. A moving target can dodge the next leg.

class Contact:
	var distance: float
	var point: Vector3
	var normal: Vector3
	var target: Node
	var outgoing: Vector3
	var assisted: bool = false


var player: Player
var cfg: FanShieldData
var struck: Array[Node] = []


func _init(owner_player: Player, tuning: FanShieldData) -> void:
	player = owner_player
	cfg = tuning


## Only the shield can bank off a hunter. Other field effects keep their own target lists.
static func contact_center(n: Node) -> Vector3:
	if n is HunterKiller:
		var robot := n as HunterKiller
		return robot.chest_position() if robot.operational() else Vector3.INF
	return FieldImpact.center(n)


## Sweep the hub against solids and the spinning rim against living targets.
## Scale the vertical axis so a throw from eye level can catch a shoulder.
func trace(start: Vector3, dir: Vector3, reach: float) -> Contact:
	var hit: Contact = Contact.new()
	hit.distance = reach
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(start, start + dir * reach, FieldImpact.SOLID)
	ray.hit_from_inside = true
	var wall: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(ray)
	if not wall.is_empty():
		var point: Vector3 = wall.position
		hit.distance = start.distance_to(point)
		hit.normal = wall.normal
	var candidates: Array[Node] = player.get_tree().get_nodes_in_group(&"enemies")
	for n: Node in candidates:
		if n in struck:
			continue
		var center: Vector3 = contact_center(n)
		if not center.is_finite():
			continue
		var scale_y: float = 1.0 if n is AttackDog else 0.78
		var offset: Vector3 = center - start
		var axis: Vector3 = dir
		axis.y *= scale_y
		offset.y *= scale_y
		var along: float = offset.dot(axis)
		if along <= 0.0:
			continue
		var a: float = axis.length_squared()
		var disc: float = along * along - a * (offset.length_squared() - cfg.contact_radius * cfg.contact_radius)
		if disc < 0.0:
			continue
		var entry: float = maxf(0.0, (along - sqrt(disc)) / a)
		if entry >= hit.distance or not FieldImpact.clear_path(player, start + dir * entry, center):
			continue
		hit.distance = entry
		hit.target = n
	if not hit.target and wall.is_empty():
		return null
	hit.point = start + dir * hit.distance
	var cone: float = cfg.wall_assist_deg
	if hit.target:
		# A right shoulder hit goes right. Centre hits carry straight through.
		var right: Vector3 = dir.cross(Vector3.UP).normalized()
		var miss: Vector3 = hit.point - contact_center(hit.target)
		var side: float = clampf(miss.dot(right) / cfg.contact_radius, -1.0, 1.0)
		hit.outgoing = dir.rotated(Vector3.UP, -side * deg_to_rad(cfg.deflection_deg))
		cone = cfg.enemy_assist_deg
	else:
		if hit.normal.is_zero_approx():
			return hit
		hit.outgoing = dir.bounce(hit.normal)
		hit.point += hit.normal * 0.015
	_assist(hit, candidates, cone)
	return hit


## Prefer alignment, then proximity. Walls allow only a small correction
## around the mirror angle. Never pull a grazing bank back into the wall.
func _assist(hit: Contact, candidates: Array[Node], cone: float) -> void:
	if cone <= 0.0:
		return
	var best: float = INF
	var ideal: Vector3 = hit.outgoing
	for n: Node in candidates:
		if n == hit.target or n in struck:
			continue
		var center: Vector3 = contact_center(n)
		if not center.is_finite():
			continue
		var to: Vector3 = center - hit.point
		var distance: float = to.length()
		if distance < 0.01 or distance > cfg.assist_range:
			continue
		var dir: Vector3 = to / distance
		var angle: float = rad_to_deg(ideal.angle_to(dir))
		if angle > cone or (not hit.target and dir.dot(hit.normal) <= 0.0):
			continue
		var score: float = angle / cone + 0.25 * distance / cfg.assist_range
		if score < best and FieldImpact.clear_path(player, hit.point, center):
			hit.outgoing = dir
			hit.assisted = true
			best = score
