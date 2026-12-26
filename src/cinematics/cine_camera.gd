class_name CineCamera
extends Camera3D
## One continuous take. The stage picks a side before the first frame and
## follows a smooth path through all the marks, including the lens and roll.

class Shot:
	var t: float
	var from: Vector3
	var at: Vector3
	var lens: Vector2
	# Velocities per second. Start and finish at rest.
	var travel: Vector3
	var pan: Vector3
	var zoom: Vector2
	var clear: float = 1.0

	func position_to(b: Shot, w: float) -> Vector3:
		var k: float = (b.t - t) / 3.0
		return from.bezier_interpolate(from + travel * k, b.from - b.travel * k, b.from, w)

	func target_to(b: Shot, w: float) -> Vector3:
		var k: float = (b.t - t) / 3.0
		return at.bezier_interpolate(at + pan * k, b.at - b.pan * k, b.at, w)

	func lens_to(b: Shot, w: float) -> Vector2:
		var k: float = (b.t - t) / 3.0
		return lens.bezier_interpolate(lens + zoom * k, b.lens - b.zoom * k, b.lens, w)


const WALL_GAP: float = 0.22
const CLEARANCE_RADIUS: float = 0.14
const CLEARANCE_STEP: float = 0.16
const NEAREST: float = 0.7
const PROP_RADIUS: float = 0.25
var shots: Array[Shot] = []
## +1, or -1 to film from the other side.
var side: float = 1.0
## Preferred side for a weapon or an arm. A value of 0 accepts either.
## A clearer view can override this before the first frame.
var lead: float = 0.0
## Points to keep in the picture, usually both heads. The lens eases
## toward them. Leave the array empty for tightly choreographed shots.
var keep: Array[CineRef] = []
## How far off the middle they may get, as a share of half the picture (the
## black bars take the top and bottom 0.17).
var keep_x: float = 0.84
var keep_y: float = 0.72
var _fix: Vector3 = Vector3(0.0, 0.0, 1.0)
## Hand-held drift, metres.
var drift: float = 0.012
var _shake: float = 0.0
var _impulse: float = 0.0
var _clear: float = 1.0
var _lens_scale: float = 1.0
var _time: float = 0.0
var _cfg: ExecutionConfig
var _sweep: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
var _guard: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
var _dodge: Vector3 = Vector3.ZERO
var _ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()


func _init() -> void:
	near = 0.04
	far = 600.0
	top_level = true
	_ray.collision_mask = Ballistics.LAYER_WORLD
	var sphere: SphereShape3D = SphereShape3D.new()
	sphere.radius = CLEARANCE_RADIUS
	_sweep.shape = sphere
	_sweep.collision_mask = _ray.collision_mask | Ballistics.LAYER_PROPS
	var guard: SphereShape3D = SphereShape3D.new()
	guard.radius = PROP_RADIUS
	_guard.shape = guard
	_guard.collision_mask = Ballistics.LAYER_PROPS


## Stage metres. Each instant has one position, target and lens.
func shot(t: float, from: Vector3, at: Vector3, p_fov: float = 50.0, roll: float = 0.0) -> CineCamera:
	var s: Shot = Shot.new()
	s.t = t
	s.from = from
	s.at = at
	s.lens = Vector2(p_fov, roll)
	var i: int = shots.size()
	while i > 0 and shots[i - 1].t >= t:
		i -= 1
	if i < shots.size() and shots[i].t == t:
		shots[i] = s
	else:
		shots.insert(i, s)
	return self


## Match the incoming and outgoing velocity on each axis. The harmonic mean
## keeps the curve between its marks even when the timing is very uneven.
static func _slope(left: float, right: float) -> float:
	return 2.0 * left * right / (left + right) if left * right > 0.0 else 0.0


func _smooth() -> void:
	for i: int in range(1, shots.size() - 1):
		var a: Shot = shots[i - 1]
		var b: Shot = shots[i]
		var c: Shot = shots[i + 1]
		var dt: float = b.t - a.t
		var next: float = c.t - b.t
		for k: int in 3:
			b.travel[k] = _slope((b.from[k] - a.from[k]) / dt, (c.from[k] - b.from[k]) / next)
			b.pan[k] = _slope((b.at[k] - a.at[k]) / dt, (c.at[k] - b.at[k]) / next)
		for k: int in 2:
			b.zoom[k] = _slope((b.lens[k] - a.lens[k]) / dt, (c.lens[k] - b.lens[k]) / next)


## A blow the viewer feels: 1 is a shotgun at arm's length.
func shake(amount: float) -> void:
	_shake = minf(_shake + amount, 1.6)


## Look between marks too. Move in before a pillar or a corner would force
## a sudden push. In the open, prefer the side that shows the working hand.
func pick_side(stage: CineStage) -> void:
	_cfg = stage.player.execution_config
	_smooth()
	if shots.is_empty():
		return
	var first: float = lead if lead != 0.0 else (1.0 if randf() < 0.5 else -1.0)
	var best: float = -1.0
	var better: float = 0.04 if lead == 0.0 else 0.2
	for sign_x: float in [first, -first]:
		side = sign_x
		var gaps: PackedFloat32Array = PackedFloat32Array()
		gaps.resize(shots.size())
		gaps.fill(1.0)
		var least: float = 1.0
		var total: float = 0.0
		for i: int in shots.size() - 1:
			var gap: float = _clearance(stage, shots[i], shots[i + 1])
			gaps[i] = minf(gaps[i], gap)
			gaps[i + 1] = gap
		for gap: float in gaps:
			least = minf(least, gap)
			total += gap
		var score: float = (least + total / shots.size()) * 0.5
		if score > best + better:
			best = score
			first = sign_x
			for i: int in shots.size():
				shots[i].clear = gaps[i]
			if score >= 1.0:
				break
	side = first
	# Start moving in before reaching a tight mark on a short segment.
	for i: int in range(shots.size() - 2, -1, -1):
		shots[i].clear = minf(shots[i].clear, shots[i + 1].clear + (shots[i + 1].t - shots[i].t) * 0.73)


## Sweep a ball along the sight lines. Its radius catches obstructions
## between samples and leaves space for the near plane and camera shake.
func _clearance(stage: CineStage, a: Shot, b: Shot) -> float:
	var space: PhysicsDirectSpaceState3D = stage.get_world_3d().direct_space_state
	var distance: float = maxf(a.from.distance_to(b.from), a.at.distance_to(b.at))
	var steps: int = maxi(1, ceili(distance / CLEARANCE_STEP))
	var gap: float = 1.0
	for j: int in steps + 1:
		var w: float = float(j) / steps
		var aim: Vector3 = _world(stage, a.target_to(b, w))
		_sweep.transform = Transform3D(Basis.IDENTITY, aim)
		_sweep.motion = Vector3.ZERO
		# A sweep starting against an obstacle ignores that obstacle.
		if not space.intersect_shape(_sweep, 1).is_empty():
			return 0.0
		_sweep.motion = _world(stage, a.position_to(b, w)) - aim
		var reach: PackedFloat32Array = space.cast_motion(_sweep)
		if not reach.is_empty() and reach[0] < 1.0:
			var margin: float = WALL_GAP / maxf(0.01, _sweep.motion.length())
			gap = minf(gap, maxf(0.0, reach[0] - margin))
	return gap


func _world(stage: CineStage, v: Vector3) -> Vector3:
	return stage.xf * Vector3(v.x * side, v.y, v.z)


## How much of the line from `a` to `b` is clear, 0 to 1.
func _open(stage: CineStage, a: Vector3, b: Vector3) -> float:
	_ray.from = a
	_ray.to = b
	var h: Dictionary = stage.get_world_3d().direct_space_state.intersect_ray(_ray)
	if h.is_empty():
		return 1.0
	var hit_at: Vector3 = h[&"position"]
	return clampf((a.distance_to(hit_at) - WALL_GAP) / maxf(a.distance_to(b), 0.01), 0.0, 1.0)


## Let a loose object cross the picture. Ease around it only if it reaches
## the lens. Query from the previous correction so we stay on the same side.
func _avoid_props(stage: CineStage, position_wanted: Vector3, real: float) -> Vector3:
	var goal: Vector3 = _dodge.move_toward(Vector3.ZERO, real * _cfg.camera_recover)
	_guard.transform = Transform3D(Basis.IDENTITY, position_wanted + goal)
	var hit: Dictionary = stage.get_world_3d().direct_space_state.get_rest_info(_guard)
	if not hit.is_empty():
		var p: Vector3 = hit[&"point"]
		var n: Vector3 = hit[&"normal"]
		goal = p + n * PROP_RADIUS - position_wanted
	_dodge = _dodge.move_toward(goal, real * _cfg.camera_avoid)
	return position_wanted + _dodge


func update(stage: CineStage, t: float, real: float) -> void:
	if shots.is_empty():
		return
	var a: Shot = shots[0]
	var b: Shot = a
	for s: Shot in shots:
		b = s
		if s.t > t:
			break
		a = s
	var w: float = (t - a.t) / (b.t - a.t) if b.t > a.t else 0.0
	var from: Vector3 = _world(stage, a.position_to(b, w))
	var at: Vector3 = _world(stage, a.target_to(b, w))
	var lens: Vector2 = a.lens_to(b, w)
	# The live ray handles doors and lifts that move during the shot.
	var planned: float = lerpf(a.clear, b.clear, smoothstep(0.0, 1.0, w))
	var open: float = minf(planned, _open(stage, at, from))
	var distance: float = maxf(at.distance_to(from), 0.01)
	open = maxf(open, minf(1.0, NEAREST / distance))
	if real <= 0.0:
		_dodge = Vector3.ZERO
		_clear = open
	else:
		# A door can cross the whole line of sight in one frame.
		# Limit the correction in metres so a wide view can't jump farther.
		var goal: float = open if open < _clear else lerpf(_clear, open, 1.0 - exp(-4.0 * real))
		_clear = move_toward(_clear, goal, _cfg.camera_avoid * real / distance)
	from = at.lerp(from, _clear)
	_time += real
	_shake = maxf(0.0, _shake - real * (1.6 + _shake * 3.2))
	var motion: float = Settings.motion_scale()
	_impulse = lerpf(_impulse, _shake * _shake, 1.0 - exp(-52.0 * real))
	var s2: float = _impulse * motion
	var n: Vector3 = Vector3(sin(_time * 45.0), sin(_time * 39.0 + 1.3), sin(_time * 49.0 + 2.1))
	var slow: Vector3 = Vector3(sin(_time * 1.3), sin(_time * 1.7 + 1.0), sin(_time * 1.1 + 2.0)) * drift * motion
	global_position = _avoid_props(stage, from + n * 0.055 * s2 + slow, real)
	var to: Vector3 = at + n * 0.03 * s2 + slow * 0.4 - global_position
	if to.length_squared() > 0.0001:
		var up: Vector3 = Vector3.UP if absf(to.normalized().y) < 0.985 else stage.xf.basis.z
		global_basis = Basis.looking_at(to, up)
	# Keep the field of view smooth even when a passing prop enters the ray.
	var frame: float = maxf(_clear, 0.65)
	_lens_scale = frame if real <= 0.0 else move_toward(_lens_scale, frame, real * _cfg.camera_zoom)
	fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(lens.x) * 0.5) / _lens_scale))
	_keep_in(stage, real)
	rotate_object_local(Vector3.BACK, deg_to_rad(lens.y) * side + n.z * 0.03 * s2)


## Turns and widens until every point of `keep` is inside the margins.
func _keep_in(stage: CineStage, real: float) -> void:
	var size: Vector2 = get_viewport().get_visible_rect().size
	var tan_y: float = tan(deg_to_rad(fov) * 0.5)
	var tan_x: float = tan_y * size.x / maxf(size.y, 1.0)
	var low: Vector2 = Vector2.INF
	var high: Vector2 = -Vector2.INF
	var inv: Transform3D = global_transform.affine_inverse()
	for r: CineRef in keep:
		# A chest stands for a body on the floor: there's more of it below.
		var p: Vector3 = inv * (r.world(stage.xf) - (Vector3.UP * 0.3 if r.bone == &"chest" else Vector3.ZERO))
		if p.z > -0.25:
			continue
		var q: Vector2 = Vector2(p.x / (-p.z * tan_x), p.y / (-p.z * tan_y))
		low = low.min(q)
		high = high.max(q)
	var want: Vector3 = Vector3(0.0, 0.0, 1.0)
	if low.is_finite():
		var span: Vector2 = high - low
		want.z = clampf(maxf(span.x / (2.0 * keep_x), span.y / (2.0 * keep_y)), 1.0, 1.7)
		low /= want.z
		high /= want.z
		want.x = (maxf(high.x - keep_x, 0.0) + minf(low.x + keep_x, 0.0)) * tan_x * want.z
		want.y = (maxf(high.y - keep_y, 0.0) + minf(low.y + keep_y, 0.0)) * tan_y * want.z
	# A head can leave the frame in one tick. Let the lens settle toward
	# the falling body without snapping down or zooming out on that tick.
	if real <= 0.0:
		_fix = want
	else:
		var eased: Vector3 = _fix.lerp(want, 1.0 - exp(-8.0 * real))
		_fix = _fix.move_toward(eased, _cfg.camera_follow * real)
	fov = rad_to_deg(2.0 * atan(tan_y * _fix.z))
	rotate_object_local(Vector3.UP, -atan(_fix.x))
	rotate_object_local(Vector3.RIGHT, atan(_fix.y))
