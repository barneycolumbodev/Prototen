class_name FuelFx
extends Node3D
## How the flamethrower's fuel looks (docs/design.md §4.18): the burning rod
## with flames rolling off it, splashes, burning men, fire standing on pools,
## smoke, wet and burnt ground, and the light it all throws. Two MultiMeshes
## (one draw call each) flown on the GPU from the moment of birth, the flames
## from a gas simulation (raw_assets/vfx/flame_flipbook), and two lights
## without shadows. Owned by FuelFire, which says what burns where.

const FLAME: Shader = preload("res://src/vfx/fuel_flame.gdshader")
const GROUND: Shader = preload("res://src/vfx/fuel_ground.gdshader")
const BURST: Texture2D = preload("res://assets/vfx/fire/fire_burst.png")
const POOL: Texture2D = preload("res://assets/vfx/fire/fire_pool.png")
## The first PER_POOL × FuelFire.MAX_POOLS quads stand on pools; the rest go round.
const PER_POOL: int = 2
const LOOSE: int = 240
const STAINS: int = 56
## "Not yet", for a stain: later than any run, small enough for a half float.
const NEVER: float = 60000.0
enum Kind { ROD, GOUT, SMOKE, STANDING, WET }

## Game seconds since this node started (the shaders' clock).
var now: float = 0.0
var _quads: MultiMeshInstance3D
var _mat: ShaderMaterial
var _stains: MultiMeshInstance3D
var _stain_mat: ShaderMaterial
var _birth: PackedFloat32Array = PackedFloat32Array()
var _life: PackedFloat32Array = PackedFloat32Array()
var _kind: PackedInt32Array = PackedInt32Array()
var _seed: PackedFloat32Array = PackedFloat32Array()
var _next: int = 0
## Which use of its slot each quad is: a gob only ends what is still its own.
var _use: PackedInt64Array = PackedInt64Array()
var _uses: int = 0
var _next_stain: int = 0
var _until: float = -1.0
var _stains_until: float = -1.0
var _smoke_turn: int = 0
var _stream_light: OmniLight3D
var _pool_light: OmniLight3D
var _stream_glow: float = 0.0
var _stream_at: Vector3
var _warm: int = 0
var _last_vel: Vector3
var _last_from: Vector3
var _last_poured: float = -10.0
var _light_energy: Vector2 = Vector2(5.0, 4.0)
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_rng.randomize()
	var total: int = PER_POOL * FuelFire.MAX_POOLS + LOOSE
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
	_mat = ShaderMaterial.new()
	_mat.shader = FLAME
	_mat.set_shader_parameter(&"burst", BURST)
	_mat.set_shader_parameter(&"pool", POOL)
	quad.material = _mat
	_quads = _field(quad, total)
	_birth.resize(total)
	_life.resize(total)
	_seed.resize(total)
	_kind.resize(total)
	_use.resize(total)
	var flat: QuadMesh = QuadMesh.new()
	flat.size = Vector2(2.0, 2.0)
	flat.orientation = PlaneMesh.FACE_Y
	_stain_mat = ShaderMaterial.new()
	_stain_mat.shader = GROUND
	_stain_mat.render_priority = -1
	flat.material = _stain_mat
	_stains = _field(flat, STAINS)
	_stream_light = _lamp()
	_pool_light = _lamp()
	clear()


func _field(mesh: Mesh, count: int) -> MultiMeshInstance3D:
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = count
	var mi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-600, -600, -600), Vector3(1200, 1200, 1200))
	mi.visible = false
	add_child(mi)
	return mi


func _lamp() -> OmniLight3D:
	var l: OmniLight3D = OmniLight3D.new()
	l.shadow_enabled = false
	l.omni_attenuation = 1.3
	l.light_energy = 0.0
	l.visible = false
	add_child(l)
	return l


func clear() -> void:
	for i: int in _birth.size():
		_birth[i] = -100.0
		_life[i] = 0.0
		_quads.multimesh.set_instance_custom_data(i, Color(-100.0, 0.0, 0.0, 0.0))
	for i: int in STAINS:
		_stains.multimesh.set_instance_custom_data(i, Color(-1000.0, 0.0, -1000.0, -1000.0))
		_stains.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3(0, -500, 0)))
	_until = -1.0
	_stains_until = -1.0
	_last_poured = -10.0
	_stream_glow = 0.0
	# Keep one empty slot for warm(). Submit the rest only as they are
	# used, keeping the same pool indices and transparent draw order.
	_quads.multimesh.visible_instance_count = 1
	_stains.multimesh.visible_instance_count = 1
	_quads.visible = false
	_stains.visible = false
	_stream_light.visible = false
	_pool_light.visible = false


## Quads alive now (tests, the overlay).
func live() -> int:
	var n: int = 0
	for i: int in _birth.size():
		if now >= _birth[i] and now < _birth[i] + _life[i]:
			n += 1
	return n


func _process(delta: float) -> void:
	now += delta
	_warm = maxi(_warm - 1, 0)
	var fire: bool = Fx.enabled and (now < _until or _warm > 0)
	if _quads.visible != fire:
		if fire:
			_match_picture()
		_quads.visible = fire
	if fire:
		_mat.set_shader_parameter(&"now", now)
	var ground: bool = Fx.enabled and (now < _stains_until or _warm > 0)
	if _stains.visible != ground:
		_stains.visible = ground
	if ground:
		_stain_mat.set_shader_parameter(&"now", now)
	_update_lights(delta)


## Draws both fields with nothing in them for a few frames, so that their
## shaders are ready before the first squeeze (the gun is just coming up).
func warm() -> void:
	_warm = 4


## The maps grade through AgX, the test range doesn't: the flames follow.
func _match_picture() -> void:
	var env: Environment = get_viewport().find_world_3d().environment
	_mat.set_shader_parameter(&"agx", 1.0 if env and env.tonemap_mode == Environment.TONE_MAPPER_AGX else 0.0)


func _put(i: int, kind: Kind, at: Vector3, vel: Vector3, dim: Vector3, mov: Vector3, birth: float, life: float) -> int:
	var seed: float = _rng.randf()
	_quads.multimesh.set_instance_transform(i, Transform3D(Basis(vel, dim, mov), at))
	_quads.multimesh.set_instance_custom_data(i, Color(birth, seed, float(kind), life))
	if i >= _quads.multimesh.visible_instance_count:
		_quads.multimesh.visible_instance_count = i + 1
	_birth[i] = birth
	_life[i] = life
	_uses += 1
	_use[i] = _uses
	_kind[i] = kind
	_seed[i] = seed
	_until = maxf(_until, birth + life)
	return i


func _loose(kind: Kind, at: Vector3, vel: Vector3, dim: Vector3, mov: Vector3, birth: float, life: float) -> int:
	# A burnt-out slot first; with none left, the one that has gone longest.
	var first: int = PER_POOL * FuelFire.MAX_POOLS
	for k: int in LOOSE:
		var s: int = first + (_next + k) % LOOSE
		if _life[s] <= 0.0 or _birth[s] + _life[s] <= now:
			_next = (_next + k) % LOOSE
			break
	var i: int = first + _next
	_next = (_next + 1) % LOOSE
	return _put(i, kind, at, vel, dim, mov, birth, life)


## A quad's slot and which use of it this is, for `cut`.
func _ticket(i: int) -> int:
	return _use[i] * _life.size() + i


func _set_life(i: int, life: float) -> void:
	_life[i] = life
	_quads.multimesh.set_instance_custom_data(i, Color(_birth[i], _seed[i], float(_kind[i]), life))
	if i >= _quads.multimesh.visible_instance_count:
		_quads.multimesh.visible_instance_count = i + 1
	_until = maxf(_until, _birth[i] + life)


# ------------------------------------------------------------------ the stream

## Draws one gob's stretch of the rod and the flames that will roll off it on
## its way. Returns its quads: `cut` ends them where the gob lands. A gob
## that skids or lights in the air (`from_nozzle` false) starts a rod of its own.
func stream(from: Vector3, vel: Vector3, fd: FuelData, lit: bool, interval: float, from_nozzle: bool = true) -> PackedInt64Array:
	var ids: PackedInt64Array = PackedInt64Array()
	var mov: Vector3 = Vector3(fd.gravity, fd.drag, 0.0)
	# The lengths between this gob and the last one, turned from its line to
	# this one's: a sweep bends the jet instead of breaking it.
	var joined: bool = from_nozzle and now - _last_poured < interval * 2.5
	var parts: int = 3 if lit else 6
	for k: int in parts:
		var u: float = float(k) / parts
		var v0: Vector3 = vel.lerp(_last_vel, u) if joined else vel
		var at0: Vector3 = from.lerp(_last_from, u) if joined else from
		var birth: float = now - interval * u
		if lit:
			ids.append(_ticket(_loose(Kind.ROD, at0, v0, Vector3(0.12, 0.5, 4.0), mov, birth, fd.lifetime)))
		else:
			ids.append(_ticket(_loose(Kind.WET, at0, v0, Vector3(0.075, 0.18, 2.6), mov, birth, fd.lifetime)))
	if from_nozzle:
		# Until the next gob brings its own, the nozzle's end of it.
		for k: int in range(1, 3 if lit else 4):
			var soon: float = interval * float(k) / (3.0 if lit else 4.0)
			var dim: Vector3 = Vector3(0.12, 0.5, 4.0) if lit else Vector3(0.075, 0.18, 2.6)
			ids.append(_ticket(_loose(Kind.ROD if lit else Kind.WET, from, vel, dim, mov, now + soon, interval * 1.6 - soon)))
		_last_vel = vel
		_last_from = from
		_last_poured = now
	if not lit:
		return ids
	_stream_glow = 1.0
	_light_energy = Vector2(fd.stream_light, fd.pool_light)
	for l: OmniLight3D in [_stream_light, _pool_light]:
		l.light_color = fd.light_color
		l.omni_range = fd.light_range
	_stream_at = from + vel * 0.14
	# Flames peel off the rod all along it: born where the gob will be then.
	for k: int in 3:
		var t: float = 0.03 + (float(k) + _rng.randf()) * 0.3
		var at: Vector3 = from + vel * t + Vector3.DOWN * 0.5 * fd.gravity * t * t
		var v: Vector3 = (vel + Vector3.DOWN * fd.gravity * t) * _rng.randf_range(0.45, 0.75)
		var s: float = lerpf(0.36, 1.2, clampf(t / 0.7, 0.0, 1.0)) * _rng.randf_range(0.8, 1.25)
		ids.append(_ticket(_loose(Kind.GOUT, at, v, Vector3(s, s * 2.4, 1.0), Vector3(-2.6, 2.4, _rng.randf_range(-1.5, 1.5)), now + t,
				_rng.randf_range(0.42, 0.75))))
	_smoke_turn += 1
	if _smoke_turn % 3 == 0:
		var t2: float = _rng.randf_range(0.35, 1.0)
		var at2: Vector3 = from + vel * t2 + Vector3.DOWN * 0.5 * fd.gravity * t2 * t2 + Vector3.UP * 0.4
		ids.append(_ticket(_loose(Kind.SMOKE, at2, vel * 0.22 + Vector3.UP * 0.8, Vector3(0.5, 1.7, 1.0), Vector3(-1.1, 1.4, _rng.randf_range(-0.6, 0.6)),
				now + t2, _rng.randf_range(1.3, 1.9))))
	return ids


## A short burst between two near points (the execution, §4.18): no gob flies it.
func gush(from: Vector3, to: Vector3, fd: FuelData) -> void:
	var vel: Vector3 = (to - from).normalized() * 9.0
	var life: float = from.distance_to(to) / 9.0
	for k: int in 3:
		_loose(Kind.ROD, from, vel, Vector3(0.1, 0.5, 2.4), Vector3(1.0, 0.1, 0.0), now + 0.017 * float(k), life)
	_stream_glow = 1.0
	_light_energy = Vector2(fd.stream_light, fd.pool_light)
	_stream_light.light_color = fd.light_color
	_stream_light.omni_range = fd.light_range
	_stream_at = to + Vector3.UP * 0.5


## The gob is gone: its rod ends, and the flames it hadn't shed yet never are.
func cut(ids: PackedInt64Array) -> void:
	for ticket: int in ids:
		var i: int = ticket % _life.size()
		if _ticket(i) != ticket:
			continue
		if _birth[i] > now:
			_set_life(i, 0.0)
		elif _kind[i] == Kind.ROD or _kind[i] == Kind.WET:
			_set_life(i, minf(_life[i], now - _birth[i]))


func splash(at: Vector3, n: Vector3, vel: Vector3, lit: bool, fd: FuelData) -> void:
	var along: Vector3 = vel.slide(n) * 0.16
	if not lit:
		for k: int in 2:
			var v: Vector3 = along + n * _rng.randf_range(0.8, 2.4) + Vector3(_rng.randf_range(-1, 1), 0.3, _rng.randf_range(-1, 1)) * 1.2
			_loose(Kind.WET, at + n * 0.03, v, Vector3(0.03, 0.05, 2.0), Vector3(9.8, 0.4, 0.0), now, 0.3)
		return
	_stream_at = _stream_at.lerp(at + n * 0.5, 0.5)
	_stream_glow = maxf(_stream_glow, 0.8)
	for k: int in 2:
		var v2: Vector3 = along + n * _rng.randf_range(0.6, 2.2) + Vector3(_rng.randf_range(-1, 1), 0.0, _rng.randf_range(-1, 1)) * 0.9
		var s: float = _rng.randf_range(0.55, 0.95)
		_loose(Kind.GOUT, at + n * 0.15, v2, Vector3(s, s * 2.1, 1.0), Vector3(-3.4, 2.2, _rng.randf_range(-2, 2)), now, _rng.randf_range(0.4, 0.7))
	_smoke_turn += 1
	if _smoke_turn % 4 == 0:
		_loose(Kind.SMOKE, at + n * 0.3 + Vector3.UP * 0.5, along * 0.4 + Vector3.UP * 1.4, Vector3(0.5, 1.6, 1.0),
				Vector3(-0.8, 1.0, _rng.randf_range(-0.5, 0.5)), now + 0.15, _rng.randf_range(1.4, 2.0))


## Flames on a burning body (10 times a second): they stay where he was, so a
## running man trails fire.
func body_flames(at: Vector3, vel: Vector3, soak: float, size: float) -> void:
	for k: int in 2:
		var off: Vector3 = Vector3(_rng.randf_range(-0.2, 0.2), (0.25 if k == 0 else -0.45) * size + _rng.randf_range(-0.15, 0.15), _rng.randf_range(-0.2, 0.2))
		var s: float = lerpf(0.42, 0.8, soak) * size * _rng.randf_range(0.8, 1.2)
		_loose(Kind.GOUT, at + off, vel * 0.7 + Vector3.UP * 0.6, Vector3(s, s * 1.9, 1.0), Vector3(-4.2, 1.8, _rng.randf_range(-1.5, 1.5)),
				now + 0.05 * float(k), _rng.randf_range(0.38, 0.6))
	_smoke_turn += 1
	if _smoke_turn % 5 == 0:
		_loose(Kind.SMOKE, at + Vector3.UP * 0.8 * size, vel * 0.3 + Vector3.UP * 1.2, Vector3(0.35, 1.2, 1.0),
				Vector3(-0.7, 1.0, 0.4), now + 0.1, _rng.randf_range(1.2, 1.7))


# ------------------------------------------------------------------ pools

## Wet fuel on the ground (or more of it).
func draw_pool(p: FuelFire.Pool) -> void:
	_stain(p, NEVER, NEVER)


## It catches.
func light_pool(p: FuelFire.Pool) -> void:
	_stain(p, now, now + p.fuel)
	_stand(p, true)


## More fuel on a burning one.
func feed_pool(p: FuelFire.Pool) -> void:
	_stain(p, now - p.burned, now + p.fuel)
	_stand(p, false)


## Out: the flames go, the burnt ground stays and fades by itself; dried fuel goes at once.
func drop_pool(p: FuelFire.Pool) -> void:
	for k: int in PER_POOL:
		var i: int = p.index * PER_POOL + k
		if _birth[i] + _life[i] > now:
			_set_life(i, now - _birth[i])
	if p.fx >= 0 and not p.lit and p.burned <= 0.0:
		_stains.multimesh.set_instance_custom_data(p.fx, Color(-1000.0, 0.0, -1000.0, -1000.0))
	p.fx = -1


func _stain(p: FuelFire.Pool, lit_at: float, out_at: float) -> void:
	var born: float = now
	if p.fx < 0:
		p.fx = _next_stain
		_next_stain = (_next_stain + 1) % STAINS
		p.drawn = now
	born = p.drawn
	var across: float = p.radius * 1.25
	var b: Basis = Basis(p.normal, float(p.fx) * 1.7) * ExplosionFx._flat_basis(p.normal, across, 1.0)
	_stains.multimesh.set_instance_transform(p.fx, Transform3D(b, p.at + p.normal * (0.012 + 0.0004 * float(p.fx % 8))))
	_stains.multimesh.set_instance_custom_data(p.fx, Color(born, fmod(float(p.fx) * 0.377, 1.0), lit_at, out_at))
	if p.fx >= _stains.multimesh.visible_instance_count:
		_stains.multimesh.visible_instance_count = p.fx + 1
	_stains_until = maxf(_stains_until, minf(out_at, now + 200.0) + 26.0)


func _stand(p: FuelFire.Pool, fresh: bool) -> void:
	for k: int in PER_POOL:
		var i: int = p.index * PER_POOL + k
		var a: float = float(p.index) * 2.4 + PI * float(k)
		var off: Vector3 = Vector3(cos(a), 0.0, sin(a)) * p.radius * 0.38
		var half: float = p.radius * (0.92 if k == 0 else 0.74)
		var tall: float = 0.95 if k == 0 else 1.15
		var at: Vector3 = p.at + off.slide(p.normal) + p.normal * 0.02
		if p.normal.y <= 0.5:
			at = p.at + off.slide(p.normal) + p.normal * 0.14 + Vector3.DOWN * half * 0.4
		var birth: float = now + 0.08 * float(k) if fresh else _birth[i]
		var seed: float = _rng.randf() if fresh else _seed[i]
		_quads.multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.ZERO, Vector3(half, half, tall), Vector3.ZERO), at))
		_birth[i] = birth
		_seed[i] = seed
		_kind[i] = Kind.STANDING
		_set_life(i, now - birth + p.fuel)


# ------------------------------------------------------------------ light

func _update_lights(delta: float) -> void:
	var owner_fire: FuelFire = get_parent() as FuelFire
	var pools := owner_fire != null and owner_fire.lit_pools() > 0
	if not pools and _stream_glow == 0.0 and _pool_light.light_energy == 0.0 and not _pool_light.visible:
		return
	_stream_glow = maxf(0.0, _stream_glow - delta * 5.0)
	var flick: float = 0.86 + 0.09 * sin(now * 31.0) + 0.07 * sin(now * 53.0 + 1.3)
	_stream_light.visible = _stream_glow > 0.01 and Fx.enabled
	if _stream_light.visible:
		_stream_light.global_position = _stream_light.global_position.lerp(_stream_at, clampf(delta * 14.0, 0.0, 1.0)) \
				if _stream_light.global_position.distance_to(_stream_at) < 12.0 else _stream_at
		_stream_light.light_energy = _light_energy.x * _stream_glow * flick
	var cam: Camera3D = get_viewport().get_camera_3d()
	if not pools or cam == null or not Fx.enabled:
		_pool_light.light_energy = move_toward(_pool_light.light_energy, 0.0, delta * 12.0)
		_pool_light.visible = _pool_light.light_energy > 0.02
		return
	# One lamp for all the pools: at their middle, weighted to the ones near you.
	var sum: Vector3 = Vector3.ZERO
	var weight: float = 0.0
	var much: float = 0.0
	for p: FuelFire.Pool in owner_fire.pools:
		if not p.lit:
			continue
		var w: float = p.radius / maxf(p.at.distance_squared_to(cam.global_position), 4.0)
		sum += (p.at + p.normal * 0.8) * w
		weight += w
		much += clampf(p.fuel / 1.6, 0.0, 1.0) * p.radius
	if weight <= 0.0:
		return
	var goal: Vector3 = sum / weight
	_pool_light.global_position = goal if not _pool_light.visible else _pool_light.global_position.lerp(goal, clampf(delta * 5.0, 0.0, 1.0))
	_pool_light.visible = true
	_pool_light.light_energy = move_toward(_pool_light.light_energy, _light_energy.y * clampf(much / 3.0, 0.25, 1.0) * flick, delta * 16.0)
