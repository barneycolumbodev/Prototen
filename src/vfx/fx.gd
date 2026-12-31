extends Node3D
## Shot and impact effects (docs/design.md §5.3), all pooled and capped
## (CLAUDE.md §8). Autoloaded as Fx. Listens to EventBus.ballistic_hit.
##
## - Muzzle flash: tiny for the suppressed pistol, plus a puff from the can
##   and one shared muzzle light (≤ 4 dynamic lights in the scene).
## - Shell casings: simple ballistic sim with bounces against the world.
## - Bullet holes: on static geometry they live in one MultiMesh (one draw
##   call for all of them); on anything that moves (targets marked with
##   metadata `dynamic_holes`, rigid bodies) they are quads parented to the
##   hit node so they ride along. Entry and exit holes. Both work in both
##   renderers (Decal nodes don't in Compatibility).
## - Impact particles by surface: dust, chalk, sparks, splinters, blood, glass.
## - Debris chunks: small rigid bodies for destruction, capped.
## - Dragon's Breath: a flame jet from the muzzle, orange sparks where embers
##   land, and small fires (pooled, capped) on flammable surfaces and on
##   targets that burn. Fires on targets ride along with them.
## - 12-gauge shells: their own small pool, hull tinted per load.
## - GX-4 arm cannon beams: a core and a corkscrew helix (GaussBeam), 3 pooled.
## - Blasts (grenades, the drone): fireball, smoke, dust ring, scorch (ExplosionFx).

const MAX_HOLES: int = 24
const MAX_STATIC_HOLES: int = 256
## SurfaceMaterial.mark of torn wood.
const SPLINTER: int = 1
const MAX_SHELLS: int = 24
const MAX_HULLS: int = 10
const MAX_FIRES: int = 6
const MAX_EMITTERS: int = 12
const MAX_DEBRIS: int = 28
const DEBRIS_LIFETIME: float = 5.0
const SHELL_LIFETIME: float = 6.0
const SHELL_RESTITUTION: float = 0.35

## Effects on/off per kind (tests turn them off to stay deterministic).
var enabled: bool = true

var _holes: Array[MeshInstance3D] = []
var _hole_next: int = 0
var _hole_mesh: QuadMesh
var _hole_tex: ImageTexture
var _hole_mats: Dictionary[Color, StandardMaterial3D] = {}
var _static_mm: MultiMesh
var _static_pos: PackedVector3Array = PackedVector3Array()
var _static_next: int = 0

var _emitters: Array[CPUParticles3D] = []
var _emit_next: int = 0
var _puff_mesh := QuadMesh.new()
var _impact_meshes: Dictionary[StringName, ArrayMesh] = {}
var _particle_mats: Dictionary[StringName, StandardMaterial3D] = {}

const Flash = preload("res://src/vfx/muzzle_flash.gd")
var _flashes: Array[Flash] = []
var _next_flash: int = 0
var _light: OmniLight3D
var _light_time: float = 0.0
var _light_energy: float = 0.0
var _light_full: float = 0.06
var _last_smoke: float = -1.0
var _last_steam: float = -1.0

var _shells: Array[Shell] = []
var _shell_next: int = 0
var _hull_next: int = 0
var _brass: ShellBatch
var _hulls: ShellBatch
var _shell_ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		Vector3.ZERO, Vector3.ZERO, Ballistics.LAYER_WORLD | Ballistics.LAYER_PROPS)
var _fires: Array[CPUParticles3D] = []
var _fire_left: Array[float] = []
var _fire_next: int = 0
var _last_fire_ms: int = -1000
var _fire_ramp: Gradient
var _flame: CPUParticles3D
var _last_ember_spark: int = -1
var _fire_shrink: Curve

var _debris: Array[RigidBody3D] = []
var _debris_age: Dictionary[RigidBody3D, float] = {}
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _fade: Gradient
var _grow: Curve
var _gravity: float = 9.8


class Shell:
	extends RefCounted
	var pose: Transform3D
	## Where the last physics step had it: drawn in between.
	var was: Transform3D
	var slot: int = -1
	var tint: Color
	var velocity: Vector3
	var spin: Vector3
	var age: float = 999.0
	var bounces: int = 0
	var resting: bool = true
	var bank: StringName = &"shell"


## The physical pool stays in ejection order. Pack only the live cases
## into the three draws (rifle/pistol brass, plastic hulls, brass heads).
## Resting shells need no uploads until a neighbour expires or is recycled.
class ShellBatch:
	var cases: MultiMesh
	var heads: MultiMesh
	var live: Array[Shell] = []

	func show_shell(s: Shell) -> void:
		if s.slot < 0:
			s.slot = live.size()
			live.append(s)
			_set_count()
		if heads:
			cases.set_instance_color(s.slot, s.tint)
		move(s, s.pose)

	func move(s: Shell, at: Transform3D) -> void:
		cases.set_instance_transform(s.slot, at)
		if heads:
			heads.set_instance_transform(s.slot, at.translated_local(Vector3(0, -0.035, 0)))

	func draw(f: float) -> void:
		for s: Shell in live:
			if s.was != s.pose:
				move(s, s.was.interpolate_with(s.pose, f))

	func retire(s: Shell) -> void:
		var last: Shell = live.pop_back()
		if last != s:
			last.slot = s.slot
			live[last.slot] = last
			show_shell(last)
		s.slot = -1
		_set_count()

	func _set_count() -> void:
		cases.visible_instance_count = live.size()
		if heads:
			heads.visible_instance_count = live.size()

	func clear() -> void:
		for s: Shell in live:
			s.slot = -1
		live.clear()
		_set_count()


func _ready() -> void:
	_gravity = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)
	_rng.randomize()
	_fade = Gradient.new()
	_fade.set_color(0, Color(1, 1, 1, 1))
	_fade.set_color(1, Color(1, 1, 1, 0))
	_grow = _grow_curve()
	_build_holes()
	_build_flash()
	_build_shells()
	_build_fires()
	# One shared mesh per material. Narrow hot fragments are brightest at
	# the leading end. Cold shards keep their hard, uneven broken edges.
	_impact_meshes[&"sparks"] = _fragment_mesh(6.3, 1.3, true)
	_impact_meshes[&"spall"] = _fragment_mesh(4.0, 1.0, true)
	_impact_meshes[&"splinters"] = _fragment_mesh(2.25, 0.47, false)
	_impact_meshes[&"glass"] = _fragment_mesh(1.6, 0.96, false)
	_puff_mesh.size = Vector2.ONE
	for i: int in MAX_EMITTERS:
		var e: CPUParticles3D = CPUParticles3D.new()
		e.emitting = false
		e.one_shot = true
		e.explosiveness = 0.95
		e.local_coords = false
		e.mesh = _puff_mesh
		e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(e)
		_emitters.append(e)
	_flame = _emitters[0].duplicate() as CPUParticles3D
	add_child(_flame)
	EventBus.ballistic_hit.connect(_on_hit)
	get_tree().scene_changed.connect(clear)


func clear() -> void:
	# The ring fills from zero, writing both transform and colour before
	# making each slot visible. Only the CPU positions need clearing.
	_static_mm.visible_instance_count = 0
	_static_next = 0
	_static_pos.fill(Vector3(0, -1000, 0))
	for q: MeshInstance3D in _holes:
		if is_instance_valid(q):
			q.visible = false
			if q.get_parent() != self:
				if q.get_parent():
					q.get_parent().remove_child(q)
				add_child(q)
	_brass.clear()
	_hulls.clear()
	for b: RigidBody3D in _debris:
		if is_instance_valid(b):
			b.visible = false
			b.freeze = true
			b.collision_layer = 0
			b.collision_mask = 0
			b.global_position = Vector3(0, -500, 0)
	_debris_age.clear()
	for i: int in MAX_FIRES:
		_fire_left[i] = 0.0
		var f: CPUParticles3D = _fires[i]
		if is_instance_valid(f):
			f.emitting = false
			if f.get_parent() != self:
				if f.get_parent():
					f.get_parent().remove_child(f)
				add_child(f)
	for e: CPUParticles3D in _emitters:
		e.emitting = false
	if _flame:
		_flame.emitting = false
	for flash: Flash in _flashes:
		flash.stop()
	_light_time = 0.0
	_light.visible = false
	if _explosions != null:
		_explosions.clear()
	if _dents != null:
		_dents.clear()
	if _craters != null:
		_craters.clear()
	for beam: GaussBeam in _beams:
		beam.visible = false
		beam.age = beam.life


# ------------------------------------------------------------------ blasts

var _explosions: ExplosionFx


## A blast's fireball, smoke, dust ring and scorch (ExplosionFx).
func explosion(at: Vector3, normal: Vector3, radius: float, airburst: bool) -> void:
	if not enabled:
		return
	explosion_fx().spawn(at, normal, radius, airburst)


func explosion_fx() -> ExplosionFx:
	if _explosions == null:
		_explosions = ExplosionFx.new()
		_explosions.name = "Explosions"
		add_child(_explosions)
	return _explosions


var _dents: WallDents


## What men leave in walls (WallDents).
func dents() -> WallDents:
	if _dents == null:
		_dents = WallDents.new()
		add_child(_dents)
	return _dents


var _craters: WallCraters


## What the HK-50 Ravager leaves in them (WallCraters).
func craters() -> WallCraters:
	if _craters == null:
		_craters = WallCraters.new()
		add_child(_craters)
	return _craters


## Dust, crumbs or splinters off a surface something heavy hit.
func puff(kind: StringName, at: Vector3, normal: Vector3, color: Color, count: int, strength: float) -> void:
	if enabled:
		_emit(kind, at, normal, color, count, strength)


# ------------------------------------------------------------------ muzzle

const MAX_BEAMS: int = 3
var _beams: Array[GaussBeam] = []
var _beam_next: int = 0


## The GX-4's beam from `from` to `to` (Fx keeps 3; the oldest is reused).
func gauss_beam(from: Vector3, to: Vector3, color: Color) -> void:
	if _beams.is_empty():
		for i: int in MAX_BEAMS:
			var b: GaussBeam = GaussBeam.new()
			add_child(b)
			_beams.append(b)
	var beam: GaussBeam = _beams[_beam_next]
	_beam_next = (_beam_next + 1) % _beams.size()
	beam.fire(from, to, color)


func live_beams() -> int:
	var n: int = 0
	for b: GaussBeam in _beams:
		if b.is_live():
			n += 1
	return n


func muzzle_flash(muzzle: Transform3D, data: WeaponData, held: bool = false) -> void:
	if not enabled:
		return
	var size: float = data.flash_scale * _rng.randf_range(0.8, 1.2)
	_flashes[_next_flash].fire(muzzle, data.flash_color, size, _rng.randf() * TAU, 0.035, held)
	_next_flash = (_next_flash + 1) % _flashes.size()
	if data.flash_light_energy > 0.0:
		_light.global_position = muzzle.origin + muzzle.basis.x * 0.05
		_light_energy = data.flash_light_energy
		_light.light_energy = _light_energy
		_light.light_color = data.flash_color
		_light.omni_range = 4.0 if data.flash_light_time < 0.1 else 9.0
		_light.visible = true
		_light_time = data.flash_light_time
		_light_full = data.flash_light_time
	if data.spall_count > 0:
		# The RC-6 spits a few hot flecks from the ends of the rails.
		_emit(&"spall", muzzle.origin, muzzle.basis.x, Color(1.0, 0.69, 0.38), data.spall_count, 0.85)
	if data.embers:
		# Dragon's Breath: a jet of burning metal a couple of metres long, then the embers fly on.
		# Its own emitter: the embers' impact sparks would recycle a pooled one the same frame.
		_emit_on(_flame, &"flame", muzzle.origin, muzzle.basis.x, Color(1.0, 0.55, 0.16, 0.9), 34, 1.0)
	# Suppressor puff / propellant smoke, rate-limited so automatic fire doesn't
	# take every pooled emitter away from impacts.
	var now: float = TimeControl.now_ms() * 0.001
	if data.smoke_per_shot > 0 and now - _last_smoke > 0.12:
		_last_smoke = now
		_emit(&"smoke", muzzle.origin, muzzle.basis.x, Color(0.7, 0.7, 0.7, 0.16), data.smoke_per_shot, 0.6)


## A brief fan of grit swept back along the HK-09's contact plane.
func blade_strike(at: Vector3, normal: Vector3, forward: Vector3) -> void:
	if not enabled:
		return
	var kick := normal * 0.65 - forward
	_emit(&"dust", at, kick, Color(0.72, 0.69, 0.61, 0.46), 14, 0.81)
	_emit(&"splinters", at, kick, Color(0.45, 0.42, 0.38), 8, 0.76)


## A lamp shot out (BreakableLamps): its filament flares, and glass comes down.
func lamp_burst(at: Vector3, dir: Vector3, color: Color) -> void:
	if not enabled:
		return
	_emit(&"sparks", at, (dir + Vector3.UP * 0.4).normalized(), color.lerp(Color(1.0, 0.9, 0.7), 0.6), 22, 0.7)
	_emit(&"glass", at, (dir * 0.6 + Vector3.DOWN).normalized(), Color(0.85, 0.88, 0.9), 16, 0.5)
	_emit(&"smoke", at, Vector3.UP, Color(0.7, 0.7, 0.7, 0.2), 4, 0.8)


## Railgun vent: steam and heat haze rising off the rails (rate-limited).
func vent_steam(at: Vector3, up: Vector3, strength: float = 1.0) -> void:
	if not enabled:
		return
	var now: float = TimeControl.now_ms() * 0.001
	if now - _last_steam < 0.09:
		return
	_last_steam = now
	_emit(&"smoke", at, up, Color(0.85, 0.9, 0.95, 0.22 * strength), 6, 1.2)


# ------------------------------------------------------------------ shells

## `hull`: a 12-gauge shell with this hull colour (alpha 0 = a brass pistol/rifle case).
func eject_shell(at: Vector3, velocity: Vector3, gun_basis: Basis, hull: Color = Color(0, 0, 0, 0)) -> void:
	if not enabled or (hull.a <= 0.0 and not EffectLoad.brass(live_shells())):
		return
	var s: Shell
	if hull.a > 0.0:
		s = _shells[MAX_SHELLS + _hull_next]
		_hull_next = (_hull_next + 1) % MAX_HULLS
		s.tint = hull
	else:
		s = _shells[_shell_next]
		_shell_next = (_shell_next + 1) % MAX_SHELLS
	s.pose = Transform3D(gun_basis * Basis(Vector3.FORWARD, PI * 0.5), at)
	s.was = s.pose
	s.velocity = velocity + Vector3(_rng.randf_range(-0.3, 0.3), _rng.randf_range(-0.2, 0.4), _rng.randf_range(-0.3, 0.3))
	s.spin = Vector3(_rng.randf_range(-30, 30), _rng.randf_range(-10, 10), _rng.randf_range(15, 40))
	if hull.a > 0.0:
		s.spin *= 0.55  # a fat hull tumbles end over end slowly enough to follow
	s.age = 0.0
	s.bounces = 0
	s.resting = false
	var batch: ShellBatch = _hulls if hull.a > 0.0 else _brass
	batch.show_shell(s)


func live_shells() -> int:
	return _brass.live.size() + _hulls.live.size()


func _physics_process(delta: float) -> void:
	if live_shells() > 0:
		_step_shells(delta)
	if not _debris_age.is_empty():
		_age_debris(delta)
	_age_fires(delta)


func _step_shells(delta: float) -> void:
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var g: float = _gravity
	for s: Shell in _shells:
		if s.slot < 0:
			continue
		s.age += delta
		var batch: ShellBatch = _brass if s.bank == &"shell" else _hulls
		if s.age > SHELL_LIFETIME:
			batch.retire(s)
			continue
		if s.resting:
			if s.was != s.pose:
				s.was = s.pose
				batch.move(s, s.pose)
			continue
		s.was = s.pose
		s.velocity.y -= g * delta
		var from: Vector3 = s.pose.origin
		var to: Vector3 = from + s.velocity * delta
		_shell_ray.from = from
		_shell_ray.to = to
		var res: Dictionary = space.intersect_ray(_shell_ray)
		if res.is_empty():
			s.pose.origin = to
			s.pose = s.pose.rotated_local(Vector3.RIGHT, s.spin.x * delta)
			s.pose = s.pose.rotated_local(Vector3.UP, s.spin.y * delta)
			s.pose = s.pose.rotated_local(Vector3.FORWARD, s.spin.z * delta)
			continue
		var n: Vector3 = res["normal"]
		var p: Vector3 = res["position"]
		var vn: Vector3 = n * s.velocity.dot(n)
		var vt: Vector3 = s.velocity - vn
		s.velocity = vt * 0.6 - vn * SHELL_RESTITUTION
		s.spin *= 0.5
		s.pose.origin = p + n * 0.004
		# Only the first landing ticks, and quietly: a ringing casing after
		# every shot was the "metal ding" (owner, 2026-11-07).
		if s.bounces == 0 and s.velocity.length() > 0.5:
			Sfx.play_casing(s.bank, p)
		s.bounces += 1
		if s.velocity.length() < 0.35 or s.bounces > 6:
			s.resting = true
			# Lie on its side, rotated randomly about the surface normal.
			var axis: Vector3 = n.cross(Vector3.FORWARD if absf(n.z) < 0.9 else Vector3.RIGHT).normalized()
			axis = axis.rotated(n, _rng.randf() * TAU)
			s.pose.basis = Basis(n.cross(axis), axis, n).orthonormalized() * Basis(Vector3.RIGHT, PI * 0.5)


## The cases in the air, between the last two steps.
func _draw_shells() -> void:
	if live_shells() == 0:
		return
	var f: float = SmoothMotion.fraction(get_tree())
	_brass.draw(f)
	_hulls.draw(f)


func _process(delta: float) -> void:
	_draw_shells()
	if _light_time > 0.0:
		_light_time -= delta
		_light.light_energy = _light_energy * clampf(_light_time / maxf(_light_full, 0.01), 0.0, 1.0)
		if _light_time <= 0.0:
			_light.visible = false


# ------------------------------------------------------------------ impacts

func _on_hit(hit: BallisticHit) -> void:
	if not enabled:
		return
	var s: SurfaceMaterial = hit.surface
	var target: Node3D = hit.collider as Node3D
	var reflect: Vector3 = hit.direction.bounce(hit.normal).normalized()
	# Enemy bodies: Gore paints the wounds and throws the blood. The player
	# feels hits through the HUD, not as blood in front of the camera.
	if target and (target.is_in_group(&"player") or (target.is_in_group(&"gore_body") and not hit.weapon.embers)):
		return
	if hit.weapon.embers:
		_ember_hit(hit, target, reflect)
		return
	# Hypervelocity rounds (railgun) throw more, faster, and flash on contact.
	var k: float = hit.weapon.impact_fx_scale if hit.weapon else 1.0
	var count: int = roundi(s.particle_count * k)
	match hit.result:
		BallisticHit.Result.RICOCHET:
			_emit(&"sparks", hit.point, reflect, Color(1.0, 0.8, 0.45), roundi(10 * k), k)
			bullet_hole(target, hit.point, hit.normal, s, 0.7 * k)
		_:
			bullet_hole(target, hit.point, hit.normal, s, k)
			var spray: Vector3 = (hit.normal * 0.7 + reflect * 0.3).normalized()
			_emit(s.particle_kind, hit.point, spray, s.particle_color, count, k)
			if s.particle_kind == &"dust" or s.particle_kind == &"chalk":
				_emit(&"sparks" if s.id == &"concrete" else &"chalk", hit.point, spray, s.particle_color.lightened(0.3), roundi(3 * k), 0.6 * k)
	if hit.weapon.spall_count > 0 and not s.is_flesh and hit.result == BallisticHit.Result.PENETRATED:
		# A tight cone of spall leaves the far face, clear of the dust.
		_emit(&"spall", hit.exit_point, hit.direction, Color(1.0, 0.77, 0.52), hit.weapon.spall_count, k)
	elif k > 1.5 and not s.is_flesh:
		# Impact flash: the slug's energy turns part of the target to glowing vapour.
		_emit(&"sparks", hit.point, hit.normal, Color(0.8, 0.95, 1.0), 14, k * 0.8)
	if hit.result == BallisticHit.Result.PENETRATED:
		bullet_hole(target, hit.exit_point, hit.exit_normal, s, 1.6 * k)
		# Exit spall flies along the round's path.
		_emit(s.particle_kind, hit.exit_point, hit.direction, s.particle_color, count + 4, 1.3 * k)


## Ember lands: a shower of orange sparks and a scorch; flammable surfaces catch.
func _ember_hit(hit: BallisticHit, target: Node3D, reflect: Vector3) -> void:
	var s: SurfaceMaterial = hit.surface
	var spray: Vector3 = (hit.normal * 0.6 + reflect * 0.4).normalized()
	# A shell's embers land together: one shower per frame keeps the pool for everything else.
	var frame: int = Engine.get_physics_frames()
	if frame != _last_ember_spark:
		_last_ember_spark = frame
		_emit(&"sparks", hit.point, spray, Color(1.0, 0.55, 0.18), 14, 0.8)
	if _rng.randf() < 0.4:
		bullet_hole(target, hit.point, hit.normal, s, 1.4)
	if s.flammable and hit.result != BallisticHit.Result.RICOCHET:
		burn_at(target, hit.point, hit.normal, hit.weapon.burn_time * 0.6)


## Starts a small fire at `point` for `seconds`. On a moving target it rides
## along. One new fire per 90 ms at most (a shell's embers land together)
## unless `force` (a target catching fire always shows it).
func burn_at(target: Node3D, point: Vector3, normal: Vector3, seconds: float, force: bool = false) -> void:
	if seconds > 0.0:
		EventBus.heat.emit(point, 0.45)
	if not enabled or seconds <= 0.0:
		return
	var now: int = TimeControl.now_ms()
	if now - _last_fire_ms < 90 and not force:
		return
	_last_fire_ms = now
	var e: CPUParticles3D = _fires[_fire_next]
	if not is_instance_valid(e):
		e = _new_fire()  # its target was freed along with it
		_fires[_fire_next] = e
	_fire_left[_fire_next] = seconds
	_fire_next = (_fire_next + 1) % MAX_FIRES
	var parent: Node = target if target != null and target.is_inside_tree() and _is_dynamic(target) else self
	if e.get_parent() != parent:
		e.get_parent().remove_child(e)
		parent.add_child(e)
	e.global_position = point + normal * 0.03
	e.emitting = true
	Sfx.play_at(&"burn", point, -6.0)


## The Dragon's Breath flame jet is playing (tests).
func flame_emitting() -> bool:
	return _flame != null and _flame.emitting


func fire_count() -> int:
	var n: int = 0
	for t: float in _fire_left:
		if t > 0.0:
			n += 1
	return n


func _age_fires(delta: float) -> void:
	for i: int in MAX_FIRES:
		if _fire_left[i] <= 0.0:
			continue
		_fire_left[i] -= delta
		var e: CPUParticles3D = _fires[i]
		if _fire_left[i] <= 0.0 or not is_instance_valid(e) or not e.is_inside_tree():
			_fire_left[i] = 0.0
			if is_instance_valid(e):
				e.emitting = false
				if e.get_parent() != self:
					e.get_parent().remove_child(e)
					add_child(e)


## Puts a bullet hole on `target` at `point`.
func bullet_hole(target: Node3D, point: Vector3, normal: Vector3, s: SurfaceMaterial, size_scale: float) -> void:
	if not enabled or target == null or not target.is_inside_tree():
		return
	var up: Vector3 = Vector3.UP if absf(normal.y) < 0.95 else Vector3.RIGHT
	var x: Vector3 = up.cross(normal).normalized().rotated(normal, _rng.randf() * TAU)
	var y: Vector3 = normal.cross(x)
	var across: float = size_scale * _rng.randf_range(0.85, 1.2) * 2.0
	if not _is_dynamic(target):
		if s.mark == SPLINTER:
			x = up.cross(normal).normalized().rotated(normal, _rng.randf_range(-0.12, 0.12))  # along the grain
			y = normal.cross(x)
		var w: float = s.mark_radius * across
		var i: int = _static_next
		_static_next = (_static_next + 1) % MAX_STATIC_HOLES
		_static_mm.set_instance_transform(i, Transform3D(Basis(x * w, y * w, normal), point + normal * 0.002))
		var bare: Color = s.mark_color.srgb_to_linear() * Gore.lamp_light(point + normal * 0.3)
		_static_mm.set_instance_color(i, Color(bare, 1.0))
		_static_mm.set_instance_custom_data(i, Color(s.mark, 0, 0, 0))
		if i + 1 > _static_mm.visible_instance_count:
			_static_mm.visible_instance_count = i + 1
		_static_pos[i] = point
		return
	var r: float = s.decal_radius * across
	var xform: Transform3D = Transform3D(Basis(x * r, y * r, normal), point + normal * 0.0015)
	var q: MeshInstance3D = _holes[_hole_next]
	if not is_instance_valid(q):
		q = _new_hole()
		_holes[_hole_next] = q
	_hole_next = (_hole_next + 1) % MAX_HOLES
	if q.get_parent() != target:
		if q.get_parent():
			q.get_parent().remove_child(q)
		target.add_child(q)
	q.material_override = _hole_material(s.decal_color)
	q.global_transform = xform
	q.visible = true


## Removes static holes within `radius` of `center` (a wall cell broke away).
func clear_holes_near(center: Vector3, radius: float) -> void:
	for i: int in _static_mm.visible_instance_count:
		if _static_pos[i].distance_squared_to(center) < radius * radius:
			_static_mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO))
			_static_pos[i] = Vector3(0, -1000, 0)


func hole_count() -> int:
	var n: int = 0
	for q: MeshInstance3D in _holes:
		if is_instance_valid(q) and q.visible and q.is_inside_tree() and q.get_parent() != self:
			n += 1
	for p: Vector3 in _static_pos:
		if p.y > -999.0:
			n += 1
	return n


static func _is_dynamic(node: Node) -> bool:
	var n: Node = node
	for i: int in 4:
		if n == null:
			return false
		if n is RigidBody3D or n.has_meta(&"dynamic_holes"):
			return true
		n = n.get_parent()
	return false


# ------------------------------------------------------------------ debris

## Throws `count` small chunks (destruction). Oldest chunks are recycled.
func debris(at: Vector3, push: Vector3, color: Color, size: float, count: int, spread: float = 1.0, surface: StringName = &"concrete") -> void:
	if not enabled:
		return
	for i: int in count:
		var body: RigidBody3D
		if _debris.size() < MAX_DEBRIS:
			body = _new_debris()
		else:
			body = _debris.pop_front()
			if not is_instance_valid(body):
				body = _new_debris()
		_debris.append(body)
		var mesh: MeshInstance3D = body.get_child(0) as MeshInstance3D
		var shape: CollisionShape3D = body.get_child(1) as CollisionShape3D
		var dims: Vector3 = Vector3(_rng.randf_range(0.5, 1.0), _rng.randf_range(0.3, 0.8), _rng.randf_range(0.5, 1.2)) * size
		(mesh.mesh as BoxMesh).size = dims
		(shape.shape as BoxShape3D).size = dims
		var mat: StandardMaterial3D = mesh.material_override as StandardMaterial3D
		mat.albedo_color = color.darkened(_rng.randf_range(0.0, 0.25))
		body.global_position = at + Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)) * size * spread
		body.rotation = Vector3(_rng.randf() * TAU, _rng.randf() * TAU, _rng.randf() * TAU)
		body.mass = maxf(0.02, dims.x * dims.y * dims.z * 600.0)
		body.linear_velocity = push + Vector3(_rng.randf_range(-1, 1), _rng.randf_range(0, 1.5), _rng.randf_range(-1, 1)) * push.length() * 0.35 * spread
		body.angular_velocity = Vector3(_rng.randf_range(-12, 12), _rng.randf_range(-12, 12), _rng.randf_range(-12, 12))
		body.freeze = false
		body.sleeping = false
		body.visible = true
		body.collision_layer = Ballistics.LAYER_DEBRIS
		body.collision_mask = Ballistics.LAYER_WORLD | Ballistics.LAYER_PROPS | Ballistics.LAYER_DEBRIS
		body.process_mode = Node.PROCESS_MODE_INHERIT
		body.set_meta(&"surface", surface)
		body.reset_physics_interpolation()
		_debris_age[body] = 0.0


func debris_count() -> int:
	var n: int = 0
	for b: RigidBody3D in _debris:
		if is_instance_valid(b) and b.visible:
			n += 1
	return n


func _age_debris(delta: float) -> void:
	for b: RigidBody3D in _debris:
		if not b.visible:
			continue
		var age: float = _debris_age.get(b, 0.0) + delta
		_debris_age[b] = age
		if age > DEBRIS_LIFETIME:
			_debris_age.erase(b)
			b.visible = false
			b.freeze = true
			b.collision_layer = 0
			b.collision_mask = 0
			b.global_position = Vector3(0, -500, 0)


# ------------------------------------------------------------------ builders

func _emit(kind: StringName, at: Vector3, dir: Vector3, color: Color, count: int, strength: float) -> void:
	var eye: Camera3D = get_viewport().get_camera_3d()
	if eye:
		count = EffectLoad.particles(kind, count, eye.global_position.distance_to(at))
	var e: CPUParticles3D = _emitters[_emit_next]
	_emit_next = (_emit_next + 1) % _emitters.size()
	_emit_on(e, kind, at, dir, color, count, strength)


func _emit_on(e: CPUParticles3D, kind: StringName, at: Vector3, dir: Vector3, color: Color, count: int, strength: float) -> void:
	e.global_position = at
	e.amount = clampi(count, 1, 40)
	e.direction = Vector3(0, 0, 1)
	e.global_basis = _basis_facing(dir)
	e.color = color
	e.color_ramp = _fade
	var aligned := _impact_meshes.has(kind)
	var shape: Mesh = _impact_meshes[kind] if aligned else _puff_mesh
	if e.mesh != shape:
		e.mesh = shape
	e.particle_flag_align_y = aligned
	e.material_override = _particle_material(kind)
	e.gravity = Vector3(0, -9.8, 0)
	e.damping_min = 0.0
	e.damping_max = 0.0
	e.scale_amount_curve = null
	match kind:
		&"spall":
			e.lifetime = 0.14
			e.spread = 11.0
			e.initial_velocity_min = 5.0 * strength
			e.initial_velocity_max = 14.0 * strength
			e.scale_amount_min = 0.003
			e.scale_amount_max = 0.009
			e.damping_min = 12.0
			e.damping_max = 24.0
		&"sparks":
			e.lifetime = 0.35
			e.spread = 55.0
			e.initial_velocity_min = 3.0 * strength
			e.initial_velocity_max = 9.0 * strength
			e.scale_amount_min = 0.006
			e.scale_amount_max = 0.014
		&"splinters":
			e.lifetime = 0.9
			e.spread = 40.0
			e.initial_velocity_min = 1.5 * strength
			e.initial_velocity_max = 5.0 * strength
			e.scale_amount_min = 0.008
			e.scale_amount_max = 0.022
		&"blood":
			e.lifetime = 0.6
			e.spread = 30.0
			e.initial_velocity_min = 1.0 * strength
			e.initial_velocity_max = 4.5 * strength
			e.scale_amount_min = 0.012
			e.scale_amount_max = 0.05
			e.gravity = Vector3(0, -7.0, 0)
		&"glass":
			e.lifetime = 0.7
			e.spread = 60.0
			e.initial_velocity_min = 2.0 * strength
			e.initial_velocity_max = 6.0 * strength
			e.scale_amount_min = 0.006
			e.scale_amount_max = 0.02
		&"flame":
			e.lifetime = 0.32
			e.spread = 6.0
			e.initial_velocity_min = 9.0 * strength
			e.initial_velocity_max = 26.0 * strength
			e.scale_amount_min = 0.05
			e.scale_amount_max = 0.14
			e.gravity = Vector3(0, 1.5, 0)
			e.damping_min = 30.0
			e.damping_max = 55.0
			e.scale_amount_curve = _grow
		&"smoke":
			e.lifetime = 0.7
			e.spread = 15.0
			e.initial_velocity_min = 0.3
			e.initial_velocity_max = 0.9
			e.scale_amount_min = 0.012
			e.scale_amount_max = 0.03
			e.gravity = Vector3(0, 0.3, 0)
			e.damping_min = 1.5
			e.damping_max = 2.5
			e.scale_amount_curve = _grow
		_:  # dust, chalk
			e.lifetime = 1.1 if kind == &"chalk" else 0.9
			e.spread = 35.0
			e.initial_velocity_min = 1.0 * strength
			e.initial_velocity_max = 4.0 * strength
			e.scale_amount_min = 0.025
			e.scale_amount_max = 0.07 if kind == &"chalk" else 0.055
			e.gravity = Vector3(0, -1.5, 0)
			e.damping_min = 2.0
			e.damping_max = 4.0
			e.scale_amount_curve = _grow
	e.restart()


func _grow_curve() -> Curve:
	var c: Curve = Curve.new()
	c.add_point(Vector2(0, 0.4))
	c.add_point(Vector2(1, 1.6))
	c.max_value = 2.0
	return c


static func _basis_facing(dir: Vector3) -> Basis:
	var z: Vector3 = dir.normalized()
	var up: Vector3 = Vector3.UP if absf(z.y) < 0.95 else Vector3.RIGHT
	var x: Vector3 = up.cross(z).normalized()
	return Basis(x, z.cross(x), z)


# Crossed fins stay visible from either side of the trajectory. The CPU
# emitter points +Y along each fragment's evolving velocity, including gravity.
static func _fragment_mesh(length: float, width: float, hot: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: Vector3 in [Vector3.RIGHT, Vector3.BACK]:
		for p: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.ZERO, Vector2.ONE, Vector2.DOWN]:
			# Offset the back edge to make a tapered trail or jagged shard.
			var tip: float = (p.x - 0.5) * width
			var tail: float = tip * 0.27 + (0.0 if hot else width * 0.13)
			var y: float = (0.32 - p.y) * length
			if not hot:
				y += (p.x - 0.5) * length * 0.38
			st.set_uv(p)
			st.add_vertex(Vector3.UP * y + side * lerpf(tip, tail, p.y))
	return st.commit()


func _particle_material(kind: StringName) -> StandardMaterial3D:
	if _particle_mats.has(kind):
		return _particle_mats[kind]
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if _impact_meshes.has(kind):
		m.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if kind != &"splinters" and kind != &"glass":
		m.albedo_texture = _soft_dot()
	if kind == &"sparks" or kind == &"spall":
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.albedo_color = Color(2.5, 2.0, 1.4)
	elif kind == &"flame" or kind == &"fire":
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.albedo_color = Color(2.0, 1.05, 0.5)
	_particle_mats[kind] = m
	return m


func _build_holes() -> void:
	_hole_tex = ImageTexture.create_from_image(_hole_image(64))
	_hole_mesh = QuadMesh.new()
	_hole_mesh.size = Vector2.ONE
	for i: int in MAX_HOLES:
		_holes.append(_new_hole())
	_static_mm = MultiMesh.new()
	_static_mm.transform_format = MultiMesh.TRANSFORM_3D
	_static_mm.use_colors = true
	_static_mm.use_custom_data = true
	_static_mm.mesh = _hole_mesh
	_static_mm.instance_count = MAX_STATIC_HOLES
	_static_mm.visible_instance_count = 0
	_static_pos.resize(MAX_STATIC_HOLES)
	_static_pos.fill(Vector3(0, -1000, 0))
	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi.multimesh = _static_mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.top_level = true
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = preload("res://src/vfx/impact_marks.gdshader")
	m.set_shader_parameter(&"atlas", preload("res://assets/vfx/impact_marks.png"))
	mmi.material_override = m
	add_child(mmi)


func _new_hole() -> MeshInstance3D:
	var q: MeshInstance3D = MeshInstance3D.new()
	q.mesh = _hole_mesh
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	q.visible = false
	add_child(q)
	return q


func _hole_material(color: Color) -> StandardMaterial3D:
	if _hole_mats.has(color):
		return _hole_mats[color]
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT
	m.albedo_texture = _hole_tex
	m.albedo_color = color
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.4
	m.roughness = 1.0
	m.cull_mode = BaseMaterial3D.CULL_BACK
	_hole_mats[color] = m
	return m


## Bullet hole: black core, darker scorched ring, a few radial cracks.
static func _hole_image(size: int) -> Image:
	var img: Image = Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 57
	var cracks: PackedFloat32Array = PackedFloat32Array()
	for i: int in 7:
		cracks.append(rng.randf() * TAU)
	var c: float = (size - 1) * 0.5
	for y: int in size:
		for x: int in size:
			var dx: float = (x - c) / c
			var dy: float = (y - c) / c
			var r: float = sqrt(dx * dx + dy * dy)
			var ang: float = atan2(dy, dx)
			var crack: float = 0.0
			for a: float in cracks:
				var d: float = absf(angle_difference(ang, a))
				crack = maxf(crack, (1.0 - smoothstep(0.0, 0.07, d)) * (1.0 - smoothstep(0.3, 0.95, r)))
			var core: float = 1.0 - smoothstep(0.18, 0.26, r)
			var ring: float = (1.0 - smoothstep(0.26, 0.6, r)) * 0.8
			var alpha: float = clampf(maxf(maxf(core, ring), crack * 0.9), 0.0, 1.0)
			var shade: float = lerpf(1.0, 0.15, core)  # tinted by the surface colour; core near black
			img.set_pixel(x, y, Color(shade, shade, shade, alpha))
	return img


static func _soft_dot() -> ImageTexture:
	var size: int = 32
	var img: Image = Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	var c: float = (size - 1) * 0.5
	for y: int in size:
		for x: int in size:
			var r: float = Vector2(x - c, y - c).length() / c
			img.set_pixel(x, y, Color(1, 1, 1, clampf(1.0 - r, 0.0, 1.0) ** 1.5))
	return ImageTexture.create_from_image(img)


func _build_flash() -> void:
	# Two barrels and a simultaneous drone shot can share the light but
	# each needs a distinct visible impulse at its own muzzle.
	for i: int in 3:
		var flash := Flash.new()
		_flashes.append(flash)
		add_child(flash)
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.78, 0.5)
	_light.omni_range = 4.0
	_light.shadow_enabled = false
	_light.visible = false
	add_child(_light)


func _build_fires() -> void:
	for i: int in MAX_FIRES:
		_fires.append(_new_fire())
		_fire_left.append(0.0)


func _new_fire() -> CPUParticles3D:
	if _fire_ramp == null:
		_fire_ramp = Gradient.new()
		_fire_ramp.set_color(0, Color(1.0, 0.85, 0.45, 0.9))
		_fire_ramp.add_point(0.35, Color(1.0, 0.45, 0.1, 0.7))
		_fire_ramp.set_color(_fire_ramp.get_point_count() - 1, Color(0.4, 0.08, 0.02, 0.0))
		_fire_shrink = Curve.new()
		_fire_shrink.add_point(Vector2(0, 0.6))
		_fire_shrink.add_point(Vector2(0.3, 1.0))
		_fire_shrink.add_point(Vector2(1, 0.2))
	var e: CPUParticles3D = CPUParticles3D.new()
	e.emitting = false
	e.amount = 18
	e.lifetime = 0.6
	e.local_coords = false
	var q: QuadMesh = QuadMesh.new()
	q.size = Vector2.ONE
	e.mesh = q
	e.material_override = _particle_material(&"fire")
	e.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	e.emission_sphere_radius = 0.05
	e.direction = Vector3.UP
	e.spread = 18.0
	e.gravity = Vector3(0, 1.8, 0)
	e.initial_velocity_min = 0.3
	e.initial_velocity_max = 0.9
	e.scale_amount_min = 0.06
	e.scale_amount_max = 0.13
	e.scale_amount_curve = _fire_shrink
	e.color_ramp = _fire_ramp
	add_child(e)
	return e


func _shell_mesh(mesh: PrimitiveMesh, material: ShaderMaterial, count: int) -> MultiMesh:
	mesh.material = material
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = material.get_shader_parameter(&"tinted") == true
	mm.mesh = mesh
	mm.instance_count = count
	mm.visible_instance_count = 0
	var node: MultiMeshInstance3D = MultiMeshInstance3D.new()
	node.multimesh = mm
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return mm


func _build_shells() -> void:
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.top_radius = 0.0032  # 5.7×28: 7.9 mm rim, 6.4 mm shoulder-ish body, 28.8 mm long
	mesh.bottom_radius = 0.0039
	mesh.height = 0.0288
	mesh.radial_segments = 8
	mesh.rings = 1
	var brass: ShaderMaterial = ShaderMaterial.new()
	brass.shader = preload("res://src/vfx/shell_case.gdshader")
	brass.set_shader_parameter(&"albedo", Color(0.85, 0.66, 0.33))
	brass.set_shader_parameter(&"metallic", 1.0)
	brass.set_shader_parameter(&"roughness", 0.32)
	_brass = ShellBatch.new()
	_brass.cases = _shell_mesh(mesh, brass, MAX_SHELLS)
	# 12-gauge: plastic hull (tinted per load) with a brass head, 70 mm long.
	var hull: CylinderMesh = CylinderMesh.new()
	hull.top_radius = 0.0102
	hull.bottom_radius = 0.0102
	hull.height = 0.056
	hull.radial_segments = 10
	hull.rings = 1
	var head: CylinderMesh = CylinderMesh.new()
	head.top_radius = 0.0108
	head.bottom_radius = 0.0111
	head.height = 0.014
	head.radial_segments = 10
	head.rings = 1
	var plastic: ShaderMaterial = ShaderMaterial.new()
	plastic.shader = brass.shader
	plastic.set_shader_parameter(&"tinted", true)
	_hulls = ShellBatch.new()
	_hulls.cases = _shell_mesh(hull, plastic, MAX_HULLS)
	_hulls.heads = _shell_mesh(head, brass, MAX_HULLS)
	for i: int in MAX_SHELLS + MAX_HULLS:
		var s: Shell = Shell.new()
		if i >= MAX_SHELLS:
			s.bank = &"shotshell"
		_shells.append(s)


func _new_debris() -> RigidBody3D:
	var body: RigidBody3D = RigidBody3D.new()
	body.collision_layer = Ballistics.LAYER_DEBRIS
	body.collision_mask = Ballistics.LAYER_WORLD | Ballistics.LAYER_PROPS | Ballistics.LAYER_DEBRIS
	body.continuous_cd = false
	body.can_sleep = true
	var mesh: MeshInstance3D = MeshInstance3D.new()
	mesh.mesh = BoxMesh.new()
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT
	mat.roughness = 0.9
	mesh.material_override = mat
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(mesh)
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	body.add_child(shape)
	body.set_meta(&"surface", &"concrete")
	SmoothMotion.on(body)
	add_child(body)
	return body
