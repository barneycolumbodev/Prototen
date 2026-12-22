class_name CineCamera
extends Camera3D
## The camera of a scene (docs/design.md §5.9). Keys on the stage, eased or
## cut between; it swings to the open side, comes in front of a wall, and
## shakes. Whips out of the operative's eyes at the start and back at the end.

class Shot:
	var t: float
	## A point on the stage, or a CineRef.
	var from: Variant
	var at: Variant
	var fov: float
	var roll: float
	var ease: StringName


const WALL_GAP: float = 0.22
const NEAREST: float = 0.7
var shots: Array[Shot] = []
## +1, or -1 to film from the other side.
var side: float = 1.0
## The side a scene is best seen from (+1 as written, -1 mirrored), where which
## hand does it matters; 0 takes either. A blocked view still wins.
var lead: float = 0.0
## Points that stay in the picture whatever the keys say (by default the
## heads): the camera turns and widens for them. Empty it for a tight shot.
var keep: Array[CineRef] = []
## How far off the middle they may get, as a share of half the picture (the
## black bars take the top and bottom 0.17).
var keep_x: float = 0.84
var keep_y: float = 0.72
var _fix: Vector3 = Vector3(0.0, 0.0, 1.0)
var _last_key: int = -1
## Hand-held drift, metres.
var drift: float = 0.012
var _shake: float = 0.0
var _clear: float = 1.0
var _time: float = 0.0
var _ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()


func _init() -> void:
	# Any closer and the blood on the floor fights with the floor from two metres up.
	near = 0.12
	far = 600.0
	top_level = true
	_ray.collision_mask = Ballistics.LAYER_WORLD | Ballistics.LAYER_PROPS


## The camera gets to `from`, looking at `at`, at `t`. Points are on the stage
## (x to its left, z ahead of the one who strikes) in metres, or CineRefs.
func shot(t: float, from: Variant, at: Variant, p_fov: float = 50.0, ease: StringName = &"io", roll: float = 0.0) -> CineCamera:
	var s: Shot = Shot.new()
	s.t = t
	s.from = from
	s.at = at
	s.fov = p_fov
	s.roll = roll
	s.ease = ease
	var i: int = shots.size()
	while i > 0 and shots[i - 1].t > t:
		i -= 1
	shots.insert(i, s)
	return self


func cut(t: float, from: Variant, at: Variant, p_fov: float = 50.0, roll: float = 0.0) -> CineCamera:
	return shot(t, from, at, p_fov, &"cut", roll)


## A blow the viewer feels: 1 is a shotgun at arm's length.
func shake(amount: float) -> void:
	_shake = minf(_shake + amount, 1.6)


## Films from whichever side has the clearer view of the whole scene.
func pick_side(stage: CineStage) -> void:
	var best: float = -1.0
	var first: float = lead if lead != 0.0 else (1.0 if randf() < 0.5 else -1.0)
	var better: float = 0.04 if lead == 0.0 else 0.2
	for sign_x: float in [first, -first]:
		side = sign_x
		var open: float = 0.0
		var n: int = 0
		for s: Shot in shots:
			if s.from is Vector3 and s.at is Vector3:
				var a: Vector3 = _world(stage, s.at)
				open += _open(stage, a, _world(stage, s.from))
				n += 1
		open = open / n if n > 0 else 1.0
		if open > best + better:
			best = open
			first = sign_x
	side = first


func _world(stage: CineStage, p: Variant) -> Vector3:
	if p is CineRef:
		var r: CineRef = p
		return r.world(stage.xf)
	var v: Vector3 = p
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


func update(stage: CineStage, t: float, delta: float, real: float) -> void:
	if shots.is_empty():
		return
	var a: Shot = shots[0]
	var b: Shot = a
	for s: Shot in shots:
		b = s
		if s.t > t:
			break
		a = s
	var w: float = 1.0
	if b.t > t and b.t > a.t:
		w = PoseTrack.curve(b.ease, (t - a.t) / (b.t - a.t))
	var from: Vector3 = _world(stage, a.from).lerp(_world(stage, b.from), w)
	var at: Vector3 = _world(stage, a.at).lerp(_world(stage, b.at), w)
	# In front of whatever is in the way: at once going in, slowly coming out.
	var open: float = maxf(_open(stage, at, from), minf(1.0, NEAREST / maxf(at.distance_to(from), 0.01)))
	_clear = open if open < _clear else lerpf(_clear, open, 1.0 - exp(-4.0 * real))
	from = at.lerp(from, _clear)
	_time += real
	_shake = maxf(0.0, _shake - real * (1.6 + _shake * 3.2))
	var motion: float = Settings.motion_scale()
	var s2: float = _shake * _shake * motion
	var n: Vector3 = Vector3(sin(_time * 61.0), sin(_time * 53.0 + 1.3), sin(_time * 71.0 + 2.1))
	var slow: Vector3 = Vector3(sin(_time * 1.3), sin(_time * 1.7 + 1.0), sin(_time * 1.1 + 2.0)) * drift * motion
	global_position = from + n * 0.055 * s2 + slow
	var to: Vector3 = at + n * 0.03 * s2 + slow * 0.4 - global_position
	if to.length_squared() > 0.0001:
		var up: Vector3 = Vector3.UP if absf(to.normalized().y) < 0.985 else stage.xf.basis.z
		global_basis = Basis.looking_at(to, up)
	fov = lerpf(a.fov, b.fov, w)
	_keep_in(stage, real, shots.find(a))
	rotate_object_local(Vector3.BACK, deg_to_rad(lerpf(a.roll, b.roll, w)) * side + n.z * 0.03 * s2)


## Turns and widens until every point of `keep` is inside the margins.
func _keep_in(stage: CineStage, real: float, key: int) -> void:
	var cut_now: bool = key != _last_key and key > 0 and shots[key].ease == &"cut"
	_last_key = key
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
	_fix = want if cut_now or real <= 0.0 else _fix.lerp(want, 1.0 - exp(-14.0 * real))
	fov = rad_to_deg(2.0 * atan(tan_y * _fix.z))
	rotate_object_local(Vector3.UP, -atan(_fix.x))
	rotate_object_local(Vector3.RIGHT, atan(_fix.y))
