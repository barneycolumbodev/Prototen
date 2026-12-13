class_name WhipContact
extends RefCounted
## Sweep the moving wire in time order. Thin special hitboxes require
## exact contact. Only ordinary body zones get the small swept radius.
signal landed(part: StaticBody3D, point: Vector3, velocity: Vector3, outer: bool)

class Touch:
	var part: StaticBody3D
	var point: Vector3
	var velocity: Vector3
	var time: float
	var outer: bool

var cfg: WhipData
var _ray := PhysicsRayQueryParameters3D.new()
var _shape := PhysicsShapeQueryParameters3D.new()
var _sphere := SphereShape3D.new()
var _hits: Array[Touch] = []
var _count: int
var _ids := PackedInt64Array()
var _expiry := PackedFloat32Array()
var _clock: float
var _space: PhysicsDirectSpaceState3D
var _eye: Vector3
var _root: Vector3
var _player: Player
var _radius: float


func _init(data: WhipData) -> void:
	cfg = data
	_shape.shape = _sphere
	_shape.collision_mask = Ballistics.LAYER_HITBOX
	_ray.hit_from_inside = true
	for i: int in cfg.max_contacts_per_step:
		_hits.append(Touch.new())


func advance() -> void:
	_clock += WhipSimulation.STEP
	while not _expiry.is_empty() and _expiry[0] <= _clock + 0.00001:
		_ids.remove_at(0)
		_expiry.remove_at(0)


func _blocked(from: Vector3, to: Vector3, mask: int) -> bool:
	_ray.from = from
	_ray.to = to
	_ray.collision_mask = mask
	return not _space.intersect_ray(_ray).is_empty()


func _offer(part: StaticBody3D, at: Vector3, v: Vector3, time: float, outer: bool) -> void:
	if part == null or not (part is HitboxPart or part is AerosolCan or part.get_meta(&"armor", false)):
		return
	if part.get(&"target") == _player or _ids.has(part.get_instance_id()):
		return
	var d: float = _root.distance_to(at)
	if d < cfg.inner_safe_length or d > cfg.length + 0.001:
		return
	if _blocked(_root, at, WhipSimulation.SOLID) or _blocked(_eye, at, WhipSimulation.SOLID):
		return
	# A plate in front of a body zone must not become transparent to the
	# radius fallback or to a ray starting inside the character.
	if part is HitboxPart:
		_ray.from = _root
		_ray.to = at
		_ray.collision_mask = Ballistics.LAYER_HITBOX
		var front: Dictionary = _space.intersect_ray(_ray)
		var ahead: Object = front.get("collider")
		if ahead is StaticBody3D and ahead.get_meta(&"armor", false) and ahead.get(&"target") == part.get(&"target"):
			part = ahead as StaticBody3D
			at = front.position
			if _root.distance_to(at) < cfg.inner_safe_length or _ids.has(part.get_instance_id()):
				return
	var slot: int = _count
	for i: int in _count:
		if _hits[i].part == part:
			if _hits[i].time <= time:
				return
			slot = i
			break
	if slot == _hits.size() and time >= _hits[slot - 1].time:
		return
	slot = mini(slot, _hits.size() - 1)
	var entry: Touch = _hits[slot]
	if slot == _count:
		_count += 1
	while slot > 0 and _hits[slot - 1].time > time:
		_hits[slot] = _hits[slot - 1]
		slot -= 1
	_hits[slot] = entry
	entry.part = part
	entry.point = at
	entry.velocity = v
	entry.time = time
	entry.outer = outer


func _trace(a: Vector3, b: Vector3, velocity: Vector3, outer: bool, along: bool) -> void:
	if a.distance_squared_to(b) < 0.000001:
		return
	_ray.from = a
	_ray.to = b
	_ray.collision_mask = Ballistics.LAYER_HITBOX | WhipSimulation.SOLID
	var hit: Dictionary = _space.intersect_ray(_ray)
	if not hit.is_empty():
		var at: Vector3 = hit.position
		var collider: Object = hit.collider
		_offer(collider as StaticBody3D, at, velocity, 1.0 if along else a.distance_to(at) / a.distance_to(b), outer)
		return
	if along or _radius <= 0.0:
		return
	_shape.transform = Transform3D(Basis.IDENTITY, a)
	_shape.motion = b - a
	var fractions: PackedFloat32Array = _space.cast_motion(_shape)
	if fractions.size() != 2 or fractions[0] >= 1.0:
		return
	_shape.transform = Transform3D(Basis.IDENTITY, a.lerp(b, fractions[1]))
	_shape.motion = Vector3.ZERO
	var near: Dictionary = _space.get_rest_info(_shape)
	if not near.is_empty():
		var collider_id: int = near.collider_id
		var zone: HitboxPart = instance_from_id(collider_id) as HitboxPart
		if zone:
			var point: Vector3 = near.point
			_offer(zone, point, velocity, fractions[1], outer)


func sweep(sim: WhipSimulation, player: Player, eye: Vector3, radius: float) -> void:
	_count = 0
	_space = player.get_world_3d().direct_space_state
	_player = player
	_eye = eye
	_root = sim.points[0]
	_radius = radius
	if radius > 0.0 and not is_equal_approx(_sphere.radius, radius):
		_sphere.radius = radius
	# A change of root position alone (dash, teleport) cannot arm a link.
	var translation: Vector3 = _root - sim.previous[0]
	var length: float = 0.0
	for i: int in range(1, sim.points.size()):
		var a: Vector3 = sim.points[i - 1]
		var b: Vector3 = sim.points[i]
		var prev_a: Vector3 = sim.previous[i - 1]
		var prev_b: Vector3 = sim.previous[i]
		var seg: float = a.distance_to(b)
		var start: float = maxf(0.0, cfg.inner_safe_length - length)
		length += seg
		if seg <= start:
			continue
		var outer: bool = i * 3 >= cfg.segments * 2
		var samples: int = maxi(1, ceili((seg - start) / cfg.contact_sample_spacing))
		var first: float = start / seg
		var v: Vector3 = (b - prev_b - translation) / WhipSimulation.STEP
		if v.length() >= cfg.min_cut_speed:
			_trace(a.lerp(b, first), b, v, outer, true)
		for j: int in range(0 if first > 0.0 else 1, samples + 1):
			var k: float = lerpf(first, 1.0, float(j) / samples)
			var src: Vector3 = prev_a.lerp(prev_b, k)
			var dst: Vector3 = a.lerp(b, k)
			v = (dst - src - translation) / WhipSimulation.STEP
			if v.length() >= cfg.min_cut_speed:
				_trace(src, dst, v, outer, false)
	for i: int in _count:
		var h: Touch = _hits[i]
		if not is_instance_valid(h.part) or h.part.collision_layer == 0 or h.part.is_queued_for_deletion():
			continue
		var id: int = h.part.get_instance_id()
		if not _ids.has(id):
			_ids.append(id)
			_expiry.append(_clock + cfg.recut_time)
			landed.emit(h.part, h.point, h.velocity, h.outer)
