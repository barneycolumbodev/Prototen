class_name BloodDrops
extends MultiMeshInstance3D
## Blood in the air (docs/design.md §5.5). Owned by Gore.
##
## Every drop is a small mass on a ballistic path: gravity plus air drag that
## is stronger the smaller the drop, so a fine spray stops within half a
## metre and sinks while the heavy drops carry on in an arc. The path has a
## closed form (linear drag):
##     vt   = g / k                      (terminal velocity)
##     p(t) = p0 + vt·t + (v0 − vt)·(1 − e^(−kt)) / k
##     v(t) = vt + (v0 − vt)·e^(−kt)
## so nothing is integrated per frame. The shader (blood_drop.gdshader) draws
## each drop from its launch state and the clock; this script only works out,
## once, when the drop is launched, where its path meets the level:
## - Drops that stain are traced against the world with a ray per STEP of
##   flight. Where one lands, a Landing (point, surface normal, velocity at
##   impact, size) is queued for the moment it gets there; Gore turns it into
##   a stain shaped by the impact angle.
## - The rest end on the floor found under the wound (one ray per burst),
##   without a trace.
## One MultiMesh, one draw call, MAX_DROPS instances; the oldest slot is
## reused. The clock is game time, so slow motion slows the drops with
## everything else (design: "blood... still look right at 25 % speed").

const MAX_DROPS: int = 768
const GRAVITY: float = 9.8
## Seconds of flight between ray samples (the chord sags 12 mm).
const STEP: float = 0.1
const MAX_FLIGHT: float = 1.8
## Trace rays allowed per frame; past it, drops fall back to the floor rule.
const RAYS_PER_FRAME: int = 150
## Launches a frame. A burst bigger than that puts its fine drops in the air over
## the next few frames, each where it would be by then: its path is known in
## closed form, so all that changes is that no single frame pays for all of it.
const LAUNCHES_PER_FRAME: int = 90
## `recent` past which crowding() starts to thin what the next hit throws.
const BUSY: float = 420.0
const SHADER: Shader = preload("res://src/gore/blood_drop.gdshader")
## What a drop is: blood, or a bit of tissue torn out with it (darker, duller,
## lumpy; owner, 2026-11-13).
const KIND_BLOOD: int = 0
const KIND_CHUNK: int = 1
const KIND_STREAM: int = 2


## A drop reaching a surface.
class Landing:
	extends RefCounted
	var time: float = 0.0
	var point: Vector3
	var normal: Vector3
	var velocity: Vector3
	var size: float = 0.01
	## Metres across of the stain it leaves, when it isn't a single drop's
	## (a gout: the bulk of what left a wound). 0: from the drop's size.
	var stain: float = 0.0

	func _init(t: float, p: Vector3, n: Vector3, v: Vector3, s: float, big: float = 0.0) -> void:
		time = t
		point = p
		normal = n
		velocity = v
		size = s
		stain = big


## Game time, seconds (scaled by Engine.time_scale through delta).
var clock: float = 0.0
## Landings that haven't happened yet.
var landings: Array[Landing] = []
var _next_landing: float = INF
## Counters for the overlay and tests.
var emitted: int = 0
var rays_cast: int = 0
## Drops launched lately (about the last half second).
var recent: float = 0.0

var _mm: MultiMesh
var _mat: ShaderMaterial
var _lamp: Color = Color(0, 0, 0)
var _next: int = 0
var _last_end: float = 0.0
var _ends: PackedFloat32Array = PackedFloat32Array()
var _rays_left: int = RAYS_PER_FRAME
var _launches_left: int = LAUNCHES_PER_FRAME
## Drops still to be put in the air: where from, how fast, (left at, size, drag,
## kind), (floor, life).
var _late_from: PackedVector3Array = PackedVector3Array()
var _late_velocity: PackedVector3Array = PackedVector3Array()
var _late_what: PackedVector4Array = PackedVector4Array()
var _late_end: PackedVector2Array = PackedVector2Array()
var _late_first: int = 0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _query: PhysicsRayQueryParameters3D


func _init() -> void:
	name = "BloodDrops"
	_rng.randomize()
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	quad.material = _mat
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.mesh = quad
	_mm.instance_count = MAX_DROPS
	_mm.visible_instance_count = 0
	_ends.resize(MAX_DROPS)
	multimesh = _mm
	top_level = true
	layers = 1 << 15  # Gore.BLOOD_LAYER: lit by set_lamp, not by the map's lamps
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-400, -100, -400), Vector3(800, 200, 800))
	_query = PhysicsRayQueryParameters3D.new()
	_query.collision_mask = Ballistics.LAYER_WORLD | Ballistics.LAYER_PROPS
	_query.collide_with_areas = false


## Advances the clock. Returns the landings that are due (removed from the queue).
func advance(delta: float) -> Array[Landing]:
	clock += delta
	recent *= exp(-2.5 * delta)
	_rays_left = RAYS_PER_FRAME
	_launches_left = LAUNCHES_PER_FRAME
	if not _late_from.is_empty():
		_launch_late()
	# Landings can outlive their recycled slots. Still deliver them when
	# there is nothing in flight and the renderer can skip this batch.
	if _last_end > 0.0:
		if clock >= _last_end:
			_mm.visible_instance_count = 0
			_next = 0
			_last_end = 0.0
		else:
			# The shader skips now >= end. Trim only that suffix so the
			# ring, draw order and lifetime of every live drop stay intact.
			var count := _mm.visible_instance_count
			while count > 0 and clock >= _ends[count - 1]:
				count -= 1
			if count != _mm.visible_instance_count:
				_mm.visible_instance_count = count
			_mat.set_shader_parameter(&"now", clock)
	var due: Array[Landing] = []
	if clock < _next_landing:
		return due
	# Keep launch order for splats due in the same frame. Their order also
	# determines which atlas cell each one gets.
	var keep: int = 0
	_next_landing = INF
	for i: int in landings.size():
		var l: Landing = landings[i]
		if l.time <= clock:
			due.append(l)
		else:
			_next_landing = minf(_next_landing, l.time)
			if i != keep:
				landings[keep] = l
			keep += 1
	landings.resize(keep)
	return due


func _schedule(l: Landing) -> void:
	landings.append(l)
	_next_landing = minf(_next_landing, l.time)


## Lamp light on what is in the air (Gore.lamp_light where it left).
func set_lamp(lit: Color) -> void:
	if lit != _lamp:
		_lamp = lit
		_mat.set_shader_parameter(&"lamp", Vector3(lit.r, lit.g, lit.b))


func live_count() -> int:
	var n: int = 0
	for e: float in _ends:
		if e > clock:
			n += 1
	return n


## × for what the next wound throws at Maximum: 1 in an ordinary exchange,
## less under a machine gun, so new blood doesn't cut the last hit's short.
func crowding() -> float:
	return clampf(BUSY / maxf(recent, 1.0), 0.3, 1.0)


func clear() -> void:
	recent = 0.0
	landings.clear()
	_next_landing = INF
	_clear_late()
	_ends.fill(0.0)
	_last_end = 0.0
	_mm.visible_instance_count = 0
	_next = 0


## Where a drop launched from `p0` at `v0` with drag `k` is after `t` seconds.
static func position_at(p0: Vector3, v0: Vector3, k: float, t: float) -> Vector3:
	var vt: Vector3 = Vector3(0.0, -GRAVITY / k, 0.0)
	return p0 + vt * t + (v0 - vt) * ((1.0 - exp(-k * t)) / k)


## Its velocity then.
static func velocity_at(v0: Vector3, k: float, t: float) -> Vector3:
	var vt: Vector3 = Vector3(0.0, -GRAVITY / k, 0.0)
	return vt + (v0 - vt) * exp(-k * t)


## Air drag (1/s) for a drop `size` metres across: `base` for a 12 mm drop,
## more for smaller ones (their area-to-mass ratio).
static func drag_for(size: float, base: float) -> float:
	return clampf(base * 0.012 / maxf(size, 0.001), 0.05, 30.0)


## When a drop reaches height `floor_y` (seconds; `life` if it doesn't in time).
## Newton from the fall without drag. The height curves downward all the way,
## so past the first step it closes in from one side; three are enough.
static func time_to_height(p0: Vector3, v0: Vector3, k: float, floor_y: float, life: float) -> float:
	var h: float = p0.y - floor_y
	var fall: float = v0.y * v0.y + 2.0 * GRAVITY * h
	if fall <= 0.0 or (h <= 0.0 and v0.y <= 0.0):
		return 0.0
	var t: float = (v0.y + sqrt(fall)) / GRAVITY
	var vt: float = -GRAVITY / k
	var rel: float = v0.y - vt
	for i: int in 3:
		var e: float = exp(-k * t)
		var slope: float = vt + rel * e
		if slope > -0.01:
			break
		t -= (h + vt * t + rel * (1.0 - e) / k) / slope
	return clampf(t, 0.0, life)


## Launches one drop. `stain`: trace it and queue a Landing where it comes
## down. `floor_y`: the floor under the wound, where untraced drops end
## (-INF: unknown, they live out `life`). `stain_size`: see Landing.stain.
## Returns the flight time.
func emit(origin: Vector3, velocity: Vector3, size: float, drag: float, stain: bool, floor_y: float = -INF,
		life: float = MAX_FLIGHT, stain_size: float = 0.0, kind: int = KIND_BLOOD) -> float:
	var k: float = maxf(drag, 0.05)
	var end: float = life
	var traced: bool = false
	if stain and _rays_left > 0 and is_inside_tree():
		traced = true
		var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
		var a: Vector3 = origin
		var t: float = 0.0
		while t < life and _rays_left > 0:
			var t2: float = minf(t + STEP, life)
			var b: Vector3 = position_at(origin, velocity, k, t2)
			_query.from = a
			_query.to = b
			_rays_left -= 1
			rays_cast += 1
			var res: Dictionary = space.intersect_ray(_query)
			if not res.is_empty():
				var p: Vector3 = res["position"]
				var n: Vector3 = res["normal"]
				end = t + (t2 - t) * clampf(a.distance_to(p) / maxf(a.distance_to(b), 0.0001), 0.0, 1.0)
				_schedule(Landing.new(clock + end, p, n, velocity_at(velocity, k, end), size, stain_size))
				t = life
				break
			a = b
			t = t2
		# Out of rays part-way: finish it by the floor rule.
		traced = t >= life
	if not traced and floor_y > -INF:
		end = time_to_height(origin, velocity, k, floor_y, life)
		if stain and end < life:
			var p: Vector3 = position_at(origin, velocity, k, end)
			_schedule(Landing.new(clock + end, Vector3(p.x, floor_y, p.z), Vector3.UP, velocity_at(velocity, k, end), size, stain_size))
	_launch(origin, velocity, clock, end, size, k, kind)
	emitted += 1
	recent += 1.0
	return end


func _launch(origin: Vector3, velocity: Vector3, at: float, end: float, size: float, k: float, kind: int) -> void:
	_launches_left -= 1
	var i: int = _next
	_next = (_next + 1) % MAX_DROPS
	# The shader reads the launch state out of the instance transform:
	# X = launch velocity, Y = (launch time, end time, size), Z = (drag, seed, kind).
	_mm.set_instance_transform(i, Transform3D(Basis(velocity, Vector3(at, at + end, size),
			Vector3(k, _rng.randf(), float(kind))), origin))
	_ends[i] = at + end
	_last_end = maxf(_last_end, at + end)
	if _mm.visible_instance_count == 0:
		_mat.set_shader_parameter(&"now", clock)
	if i >= _mm.visible_instance_count:
		_mm.visible_instance_count = i + 1


## A fine drop for a frame with more room, from here and now.
func _launch_later(origin: Vector3, velocity: Vector3, size: float, drag: float, floor_y: float, life: float, kind: int) -> void:
	_late_from.append(origin)
	_late_velocity.append(velocity)
	_late_what.append(Vector4(clock, size, maxf(drag, 0.05), float(kind)))
	_late_end.append(Vector2(floor_y, life))
	emitted += 1
	recent += 1.0


func _launch_late() -> void:
	var stop: int = mini(_late_from.size(), _late_first + LAUNCHES_PER_FRAME)
	for i: int in range(_late_first, stop):
		var what: Vector4 = _late_what[i]
		var end: float = _late_end[i].y
		if _late_end[i].x > -INF:
			end = time_to_height(_late_from[i], _late_velocity[i], what.z, _late_end[i].x, end)
		if what.x + end > clock:
			_launch(_late_from[i], _late_velocity[i], what.x, end, what.y, what.z, int(what.w))
	_late_first = stop
	if stop == _late_from.size():
		_clear_late()
	elif stop >= LAUNCHES_PER_FRAME * 2 and stop * 2 >= _late_from.size():
		# A sustained burst can add more every frame. Reclaim the consumed
		# prefix occasionally instead of copying the entire backlog each tick.
		_late_from = _late_from.slice(stop)
		_late_velocity = _late_velocity.slice(stop)
		_late_what = _late_what.slice(stop)
		_late_end = _late_end.slice(stop)
		_late_first = 0


func _clear_late() -> void:
	_late_from.clear()
	_late_velocity.clear()
	_late_what.clear()
	_late_end.clear()
	_late_first = 0


## A cone of `count` drops from `at` along `dir`. Speeds between the two
## given, most of them slow; sizes between the two given, the big ones few;
## the `stains` biggest are traced and leave stains. `inherit`: the velocity
## of what they left (a flying limb, a moving stump).
func cone(at: Vector3, dir: Vector3, count: int, speed_min: float, speed_max: float, spread_deg: float,
		size_min: float, size_max: float, drag_base: float, stains: int, inherit: Vector3 = Vector3.ZERO,
		floor_y: float = -INF, life: float = MAX_FLIGHT, kind: int = KIND_BLOOD) -> void:
	if count <= 0:
		return
	var z: Vector3 = dir.normalized() if dir.length_squared() > 0.0001 else Vector3.UP
	var up: Vector3 = Vector3.UP if absf(z.y) < 0.95 else Vector3.RIGHT
	var x: Vector3 = up.cross(z).normalized()
	var y: Vector3 = z.cross(x)
	var tan_spread: float = tan(deg_to_rad(clampf(spread_deg, 0.0, 85.0)))
	for i: int in count:
		var big: bool = i < stains
		var u: float = _rng.randf()
		# Few big drops, many small: the stainers come from the top of the range.
		var size: float = lerpf(size_min, size_max, (0.55 + 0.45 * u) if big else u * u)
		var a: float = _rng.randf() * TAU
		var r: float = sqrt(_rng.randf()) * tan_spread
		var d: Vector3 = (z + (x * cos(a) + y * sin(a)) * r).normalized()
		var s: float = lerpf(speed_min, speed_max, pow(_rng.randf(), 1.6))
		if big or _launches_left > 0:
			emit(at, d * s + inherit, size, drag_for(size, drag_base), big, floor_y, life, 0.0, kind)
		else:
			_launch_later(at, d * s + inherit, size, drag_for(size, drag_base), floor_y, life, kind)
