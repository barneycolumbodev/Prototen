class_name ArrowFlight
extends Node3D
## Every arrow the Ironstave has loosed (docs/design.md §4.19): in the air, in
## a wall, in a man, lying on the floor, or on its way back to the hand.
##
## An arrow is a long thing with a heavy tip. It bends round the riser as it
## leaves and fishtails until the vanes settle it, spins on them, drops and
## slows. Where it lands decides the rest: the head pays for every centimetre
## it cuts and the shaft drags after it, so the same arrow stands in concrete
## by its head, hangs out of both sides of a man, or goes clean through a
## thin door. Steel turns it away.
##
## Kills carry: a hard shot takes the man with it to whatever is behind him
## (ArrowPin). The Call (`call_home`) pulls them all out again.
##
## One instance at the tree root, made on the first shot.

signal came_home(arrow: Arrow)
signal pinned(victim: Enemy, at: Vector3)

enum State { FLYING, STUCK, LOOSE, LYING, HOMING, GONE }

## Arrows left out before the oldest is let go of. Each is one draw call.
const MAX_OUT: int = 22
const SCENE: String = "res://assets/weapons/arrows/arrows.gltf"
const MASK: int = Ballistics.BULLET_MASK
const SOLID: int = Ballistics.LAYER_WORLD | Ballistics.LAYER_PROPS
## Shallowest hold: less than this and it falls out again.
const MIN_HOLD: float = 0.012
const MAX_THICKNESS: float = 1.0
## The shaft past the head drags on whatever it's pulled through, share of the head's cost per centimetre.
const FLETCH_LEFT: float = 0.2
const STREAK_TIME: float = 0.13
const CATCH_RADIUS: float = 0.55


class Arrow:
	extends RefCounted
	var node: Node3D
	var head: ArrowData
	var bow: BowData
	var weapon: WeaponData
	var shooter: Node
	var state: State = State.FLYING
	## The tip, its velocity, and which way the shaft points (not always the same way).
	var pos: Vector3
	var last: Vector3
	var vel: Vector3
	var axis: Vector3 = Vector3.FORWARD
	var yaw_v: Vector3 = Vector3.ZERO
	var roll: float = 0.0
	var age: float = 0.0
	var travelled: float = 0.0
	var origin: Vector3
	var men: int = 0
	var id: int = 0
	var exclude: Array[RID] = []
	var near_missed: Array[int] = []
	## What it stands in. A man or a dog moves, a wall doesn't.
	var host: Node3D
	var enemy: Enemy
	var part: HitboxPart
	var zone: StringName = &""
	var pin: ArrowPin
	var rest: Transform3D
	var thrum: float = 0.0
	var thrum_amp: float = 0.0
	var spin: Vector3 = Vector3.ZERO
	## Seconds until the charge goes off, or the call reaches it.
	var fuse: float = -1.0
	var beep: float = 0.0
	var delay: float = 0.0
	var home_age: float = 0.0
	var via: Vector3 = Vector3.INF
	var cut: Array[Object] = []
	var streak: PackedVector3Array = PackedVector3Array()
	var streak_age: PackedFloat32Array = PackedFloat32Array()

	func length() -> float:
		return bow.arrow_length

	func power() -> float:
		return vel.length() / maxf(bow.full_speed * head.speed_scale, 1.0)

	func out() -> bool:
		return state == State.STUCK or state == State.LYING or state == State.LOOSE


static var _instance: ArrowFlight

var arrows: Array[Arrow] = []
var launched: int = 0
## For tests and the overlay.
var last_hit: BallisticHit
var last_pin: ArrowPin
var ripped: int = 0
var return_hits: int = 0
var home_to: Callable = Callable()

var _serial: int = 900000
var _meshes: Dictionary[StringName, Mesh] = {}
var _streak_mesh: ImmediateMesh
var _streak_node: MeshInstance3D
var _streak_mat: StandardMaterial3D
var _whistle: AudioStreamPlayer3D
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


static func get_for(from: Node) -> ArrowFlight:
	if not is_instance_valid(_instance):
		_instance = ArrowFlight.new()
		_instance.name = "ArrowFlight"
		from.get_tree().root.add_child(_instance)
	return _instance


## Null when nothing has been loosed yet.
static func current() -> ArrowFlight:
	return _instance if is_instance_valid(_instance) else null


## What one head is fired with: the bow's own data with the arrow's mass and speed.
static func build_round(data: WeaponData, head: ArrowData) -> WeaponData:
	var r: WeaponData = data.duplicate() as WeaponData
	r.arrow = head
	r.muzzle_velocity = data.bow.full_speed * head.speed_scale
	r.bullet_mass_g = head.mass_g
	return r


func _ready() -> void:
	_rng.randomize()
	get_tree().scene_changed.connect(clear)
	_streak_mesh = ImmediateMesh.new()
	_streak_node = MeshInstance3D.new()
	_streak_node.mesh = _streak_mesh
	_streak_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_streak_node.top_level = true
	_streak_node.extra_cull_margin = 16384.0
	add_child(_streak_node)
	_streak_mat = StandardMaterial3D.new()
	_streak_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_streak_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_streak_mat.vertex_color_use_as_albedo = true
	_streak_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_whistle = AudioStreamPlayer3D.new()
	_whistle.bus = &"SFX"
	_whistle.max_distance = 40.0
	add_child(_whistle)


## The mesh of a head (also what the bow draws on the string).
func mesh_of(head: ArrowData) -> Mesh:
	if _meshes.is_empty():
		_load_meshes()
	return _meshes.get(head.mesh_node, _meshes.get(&"", null))


func _load_meshes() -> void:
	var rod: CylinderMesh = CylinderMesh.new()
	rod.top_radius = 0.004
	rod.bottom_radius = 0.004
	rod.height = 0.72
	_meshes[&""] = rod
	if not ResourceLoader.exists(SCENE):
		return
	var scene: PackedScene = load(SCENE) as PackedScene
	if scene == null:
		return
	var root: Node = scene.instantiate()
	for n: Node in root.find_children("*", "MeshInstance3D", true, false):
		_meshes[StringName(String(n.name))] = (n as MeshInstance3D).mesh
		dull((n as MeshInstance3D).mesh, 0.18)
	root.free()


## Black stays black under an open sky: carbon and rubber take less of it.
## Bare steel isn't touched (metals don't use this value).
static func dull(mesh: Mesh, specular: float) -> void:
	for i: int in mesh.get_surface_count() if mesh else 0:
		var m: BaseMaterial3D = mesh.surface_get_material(i) as BaseMaterial3D
		if m:
			m.metallic_specular = specular


# ------------------------------------------------------------------ out and back

## Looses one arrow from `tip` along `dir` at `speed`. `from`: where the ray
## starts when that isn't the tip (someone standing inside the arrow's length).
func loose(round_data: WeaponData, head: ArrowData, tip: Vector3, dir: Vector3, speed: float, shooter: Node,
		fishtail: float = 1.0, from: Vector3 = Vector3.INF) -> Arrow:
	_trim()
	var a: Arrow = Arrow.new()
	_serial += 1
	a.id = _serial
	a.head = head
	a.bow = round_data.bow
	a.weapon = round_data
	a.shooter = shooter
	a.pos = tip if from == Vector3.INF else from
	a.last = a.pos
	a.origin = a.pos
	a.vel = dir.normalized() * speed
	a.axis = dir.normalized()
	# It bends round the riser and comes off yawing (the archer's paradox).
	var side: Vector3 = a.axis.cross(Vector3.UP).normalized()
	a.yaw_v = side * 11.0 * fishtail + Vector3.UP * _rng.randf_range(-4.0, 4.0) * fishtail
	a.roll = _rng.randf() * TAU
	if shooter and shooter.has_method(&"ballistic_exclude"):
		a.exclude = shooter.call(&"ballistic_exclude")
	elif shooter is CollisionObject3D:
		a.exclude.append((shooter as CollisionObject3D).get_rid())
	a.node = _make_node(head)
	arrows.append(a)
	launched += 1
	# The first tick now: a man at arm's length is hit on the frame the string goes.
	_fly(a, 1.0 / Engine.physics_ticks_per_second * Engine.time_scale)
	return a


func _make_node(head: ArrowData) -> Node3D:
	var m: MeshInstance3D = MeshInstance3D.new()
	m.name = "Arrow"
	m.mesh = mesh_of(head)
	m.visibility_range_end = 60.0
	m.physics_interpolation_mode = SmoothMotion.OFF
	m.visible = false
	add_child(m)
	return m


## Arrows standing or lying where the Call can reach them.
func out_count(near: Vector3 = Vector3.INF, reach: float = INF) -> int:
	var n: int = 0
	for a: Arrow in arrows:
		if a.out() and a.head.recallable and (near == Vector3.INF or a.pos.distance_to(near) <= reach):
			n += 1
	return n


func charges() -> int:
	var n: int = 0
	for a: Arrow in arrows:
		if a.state == State.STUCK and a.head.grenade:
			n += 1
	return n


func homing_count() -> int:
	var n: int = 0
	for a: Arrow in arrows:
		if a.state == State.HOMING:
			n += 1
	return n


## The Call: charges go off, everything else tears loose and comes home, the
## nearest first. Returns how many answered. `home`: gives the point they fly to.
func call_home(by: Node3D, home: Callable, room: int = 99) -> int:
	home_to = home
	var at: Vector3 = home.call()
	var list: Array[Arrow] = []
	var answered: int = 0
	for a: Arrow in arrows:
		if a.state == State.STUCK and a.head.grenade:
			a.fuse = minf(a.fuse, 0.02 + 0.07 * answered)
			answered += 1
		elif a.out() and a.head.recallable and a.pos.distance_to(at) <= a.bow.call_range:
			list.append(a)
	list.sort_custom(func(x: Arrow, y: Arrow) -> bool: return x.pos.distance_squared_to(at) < y.pos.distance_squared_to(at))
	for i: int in mini(list.size(), room):
		var a: Arrow = list[i]
		a.shooter = by
		a.delay = a.bow.call_stagger * float(i) + 0.001
		answered += 1
	return answered


## Every arrow gone (a new map, a new run).
func clear() -> void:
	home_to = Callable()
	_whistle.stop()
	for child: Node in get_children():
		if child is WinchLine:
			(child as WinchLine).cancel()
	for a: Arrow in arrows:
		_drop(a)
	arrows.clear()
	_meshes.clear()
	if _streak_mesh:
		_streak_mesh.clear_surfaces()


func _trim() -> void:
	var standing: int = 0
	for a: Arrow in arrows:
		if a.state != State.GONE:
			standing += 1
	for a: Arrow in arrows:
		if standing < MAX_OUT:
			break
		if (a.state == State.STUCK and a.fuse < 0.0) or a.state == State.LYING:
			_drop(a)
			standing -= 1
	_sweep()


func _sweep() -> void:
	for i: int in range(arrows.size() - 1, -1, -1):
		if arrows[i].state == State.GONE:
			arrows.remove_at(i)


func _drop(a: Arrow) -> void:
	if a.state == State.GONE:
		return
	_let_go(a, false)
	a.state = State.GONE
	if is_instance_valid(a.node):
		a.node.queue_free()
	a.node = null


# ------------------------------------------------------------------ simulation

func _physics_process(delta: float) -> void:
	if arrows.is_empty():
		return
	var gone: bool = false
	# A charge or a kill can add to the list while it's walked.
	for a: Arrow in arrows.duplicate():
		match a.state:
			State.FLYING:
				_fly(a, delta)
			State.STUCK:
				_stand(a, delta)
			State.LOOSE:
				_tumble(a, delta)
			State.LYING:
				_answer(a, delta)
			State.HOMING:
				_come_home(a, delta)
		gone = gone or a.state == State.GONE
	if gone:
		_sweep()


func _fly(a: Arrow, delta: float) -> void:
	if delta <= 0.0:
		return
	a.age += delta
	if a.age > a.head.max_flight_time or a.pos.y < -60.0:
		_drop(a)
		return
	var g: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)
	a.vel = a.head.step_velocity(a.vel, delta, g)
	_weathervane(a, delta)
	a.last = a.pos
	var remaining: float = a.vel.length() * delta
	var start: Vector3 = a.pos
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var contacts: int = 0
	while remaining > 0.0005 and a.state == State.FLYING and contacts < 8:
		var dir: Vector3 = a.vel.normalized()
		var to: Vector3 = a.pos + dir * remaining
		var res: Dictionary = _ray(space, a.pos, to, MASK, a.exclude)
		if res.is_empty():
			a.travelled += remaining
			a.pos = to
			break
		contacts += 1
		var point: Vector3 = res["position"]
		var d: float = a.pos.distance_to(point)
		a.travelled += d
		remaining -= d
		a.pos = point
		_contact(a, res, dir, space)
		remaining = minf(remaining, a.vel.length() * delta)
	if a.state != State.GONE:
		_near_misses(a, start, a.pos)
	if a.state == State.FLYING:
		_trail(a)


## The vanes swing the tail back into line: a damped spring whose stiffness
## is the airspeed. `axis` leads the drawing and costs a crooked arrow some of its bite.
func _weathervane(a: Arrow, delta: float) -> void:
	var speed: float = a.vel.length()
	var want: Vector3 = a.vel / maxf(speed, 0.01)
	var off: Vector3 = (want - a.axis).slide(want)
	var w: float = 62.0 * clampf(speed / 100.0, 0.25, 1.4)
	var k: int = 3
	var h: float = delta / float(k)
	for i: int in k:
		off = (want - a.axis).slide(want)
		a.yaw_v += (off * w * w - a.yaw_v * 0.55 * w) * h
		a.axis = (a.axis + a.yaw_v * h).normalized()
	if a.axis.dot(want) < 0.7:
		a.axis = want
		a.yaw_v = Vector3.ZERO
	a.roll = wrapf(a.roll + speed * delta * 2.6, 0.0, TAU)


## 1 flying straight, less when it lands crooked.
func _bite(a: Arrow) -> float:
	return clampf(1.15 - 1.6 * a.axis.angle_to(a.vel), 0.7, 1.0)


static func _ray(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, mask: int, exclude: Array[RID]) -> Dictionary:
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to, mask, exclude)
	q.hit_back_faces = false
	q.collide_with_areas = false
	return space.intersect_ray(q)


## How thick `collider` is along `dir` from `point`: cast back from beyond it.
static func thickness(space: PhysicsDirectSpaceState3D, collider: Object, point: Vector3, dir: Vector3, most: float) -> float:
	var exclude: Array[RID] = []
	var far: Vector3 = point + dir * most
	for i: int in 8:
		var res: Dictionary = _ray(space, far, point + dir * 0.0005, MASK, exclude)
		if res.is_empty():
			return INF
		if res["collider"] == collider:
			var far_side: Vector3 = res["position"]
			return point.distance_to(far_side)
		exclude.append(res["rid"])
	return INF


func _contact(a: Arrow, res: Dictionary, dir: Vector3, space: PhysicsDirectSpaceState3D) -> void:
	var collider: Object = res["collider"]
	var part: HitboxPart = collider as HitboxPart
	if part:
		_into_body(a, part, res, dir, space)
		return
	var point: Vector3 = res["position"]
	var normal: Vector3 = res["normal"]
	var surface: SurfaceMaterial = SurfaceLibrary.shared().for_collider(collider)
	var speed: float = a.vel.length()
	var energy: float = a.head.energy(speed) * _bite(a)
	var cost: float = maxf(a.head.cost_per_m(surface), 1.0)
	var depth: float = energy / cost
	var hard: bool = surface.resistance_j_per_cm >= 600.0
	var graze: float = asin(clampf(-dir.dot(normal), 0.0, 1.0))
	if hard and graze < deg_to_rad(surface.ricochet_max_angle_deg) and a.head.kind != ArrowData.Kind.WINCH:
		_strike(a, collider, point, normal, dir, surface, BallisticHit.Result.RICOCHET, point, energy, energy * 0.35)
		a.vel = dir.bounce(normal) * a.head.speed_for(energy * 0.35)
		a.pos = point + normal * 0.004
		a.yaw_v += Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)) * 40.0
		Sfx.play_at(&"arrow_metal" if _is_metal(surface) else &"arrow_clatter", point, -2.0, 0.08)
		return
	var stops: bool = collider is Node and (collider as Node).has_meta(&"stops_rounds")
	var charge: bool = a.head.grenade != null or a.head.winch_range > 0.0
	var thick: float = INF if stops else thickness(space, collider, point, dir, minf(depth, MAX_THICKNESS) + 0.02)
	if thick < depth and not charge:
		# Through it, if the shaft can be dragged after the head.
		var after: float = energy - thick * cost
		var shaft: float = a.length() * (1.0 - FLETCH_LEFT) * cost * _shaft_share(a.head)
		if after > shaft + 4.0:
			_strike(a, collider, point, normal, dir, surface, BallisticHit.Result.PENETRATED, point + dir * thick, energy, after - shaft)
			_play_surface(surface, point, -3.0)
			a.vel = Ballistics.random_in_cone(dir, surface.exit_deflection_deg * 0.4, _rng) * a.head.speed_for(after - shaft)
			a.yaw_v += Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)) * 9.0
			a.pos = point + dir * (thick + 0.002)
			return
		_strike(a, collider, point, normal, dir, surface, BallisticHit.Result.STOPPED, point, energy, 0.0)
		_stick(a, collider as Node3D, point + dir * minf(thick + after / maxf(cost * _shaft_share(a.head), 1.0), a.length() * 0.8), dir)
		_play_surface(surface, point, 1.0)
		return
	_strike(a, collider, point, normal, dir, surface, BallisticHit.Result.STOPPED, point, energy, 0.0)
	if (depth < MIN_HOLD or surface.id == &"armor_plate") and not charge:
		# Steel: it can't hold. It clatters off, bent out of line.
		Sfx.play_at(&"arrow_metal", point, 2.0, 0.06)
		_knock_loose(a, dir.bounce(normal) * minf(speed * 0.05, 5.0) + normal * 1.5 + Vector3.UP * 1.2)
		return
	_stick(a, collider as Node3D, point + dir * clampf(depth, 0.03 if charge else MIN_HOLD, a.length() * 0.6), dir)
	_play_surface(surface, point, 2.0)


## Drag of the shaft against that of the head: the wound it cut is wider than the shaft.
static func _shaft_share(head: ArrowData) -> float:
	return 0.24 if head.pierce_men > 0 else 0.5


static func _is_metal(s: SurfaceMaterial) -> bool:
	return s.particle_kind == &"sparks"


func _play_surface(surface: SurfaceMaterial, at: Vector3, db: float) -> void:
	Sfx.play_at(&"arrow_metal" if _is_metal(surface) else &"arrow_wall", at, db, 0.07)


func _strike(a: Arrow, collider: Object, point: Vector3, normal: Vector3, dir: Vector3, surface: SurfaceMaterial,
		result: BallisticHit.Result, exit: Vector3, e_in: float, e_out: float) -> BallisticHit:
	var hit: BallisticHit = make_hit(a, collider, point, normal, dir, result, exit, e_in, e_out)
	hit.surface = surface
	var body: RigidBody3D = collider as RigidBody3D
	if body:
		var push: Vector3 = dir * (a.head.speed_for(e_in) - a.head.speed_for(e_out)) * a.head.mass_kg() * a.weapon.impulse_scale
		body.apply_impulse(push.limit_length(body.mass * Ballistics.MAX_PROP_DV), point - body.global_position)
	if collider.has_method(&"on_ballistic_hit"):
		collider.call(&"on_ballistic_hit", hit)
	EventBus.ballistic_hit.emit(hit)
	last_hit = hit
	return hit


func make_hit(a: Arrow, collider: Object, point: Vector3, normal: Vector3, dir: Vector3, result: BallisticHit.Result,
		exit: Vector3, e_in: float, e_out: float) -> BallisticHit:
	var hit: BallisticHit = BallisticHit.new()
	hit.shot_id = a.id
	hit.volley_id = a.id
	hit.weapon = a.weapon
	hit.shooter = a.shooter if is_instance_valid(a.shooter) else null
	hit.collider = collider
	hit.point = point
	hit.normal = normal
	hit.direction = dir
	hit.result = result
	hit.exit_point = exit
	hit.exit_normal = dir
	hit.thickness = point.distance_to(exit)
	hit.energy_in = e_in
	hit.energy_out = e_out
	hit.speed_in = a.head.speed_for(e_in)
	hit.speed_out = a.head.speed_for(e_out)
	hit.distance = a.travelled
	hit.prior_penetrations = a.men
	var info: DamageInfo = DamageInfo.new()
	info.type = DamageInfo.Type.BALLISTIC
	info.amount = a.head.damage(a.power(), a.bow.snap_power)
	info.penetration = e_in
	info.impulse = a.head.impulse * clampf(a.power(), 0.2, 1.2)
	info.point = point
	info.normal = normal
	info.source = hit.shooter
	var node: Node = collider as Node
	if node and node.has_meta(&"zone"):
		info.zone = node.get_meta(&"zone")
	if info.zone == &"head" or info.zone == &"neck":
		info.flags |= DamageInfo.Flags.HEADSHOT
	if a.power() > 0.75:
		info.flags |= DamageInfo.Flags.HEAVY
	if result == BallisticHit.Result.PENETRATED:
		info.flags |= DamageInfo.Flags.PASS_THROUGH
	hit.damage = info
	return hit


# ------------------------------------------------------------------ men

## Into a body, part by part (an arm in front of a chest is two wounds), then
## the shaft after it: out the back and away, or left standing in him.
func _into_body(a: Arrow, first: HitboxPart, res: Dictionary, dir: Vector3, space: PhysicsDirectSpaceState3D) -> void:
	var target: Node = first.target
	var enemy: Enemy = target as Enemy
	var was_alive: bool = enemy != null and enemy.alive
	var speed_in: float = a.vel.length()
	var power: float = a.power()
	var energy: float = a.head.energy(speed_in) * _bite(a)
	var entry: Vector3 = res["position"]
	var part: HitboxPart = first
	var point: Vector3 = entry
	var normal: Vector3 = res["normal"]
	var cost: float = a.head.flesh_j_per_cm * 100.0
	var deepest: HitboxPart = first
	var tip: Vector3 = entry
	var main_hit: BallisticHit
	var ignore: Array[RID] = a.exclude.duplicate()
	for i: int in 4:
		var chord: float = thickness(space, part, point, dir, 0.7)
		if chord == INF:
			chord = 0.12
		var before: float = energy
		var got: float = minf(chord, energy / cost)
		energy = maxf(energy - chord * cost, 0.0)
		var out: bool = energy > 1.0
		tip = point + dir * got
		deepest = part
		var hit: BallisticHit = make_hit(a, part, point, normal, dir,
				BallisticHit.Result.PENETRATED if out else BallisticHit.Result.STOPPED, tip, before, energy)
		hit.surface = SurfaceLibrary.shared().for_collider(part)
		if i > 0:
			hit.damage.amount *= 0.5
		if enemy == null:
			hit.damage.amount = _beast_damage(a, target, hit.damage.amount)
		elif enemy.boss:
			hit.damage.amount *= a.head.boss_scale
		part.on_ballistic_hit(hit)
		EventBus.ballistic_hit.emit(hit)
		last_hit = hit
		if main_hit == null:
			main_hit = hit
		ignore.append(part.get_rid())
		if not out:
			break
		a.vel = dir * a.head.speed_for(energy)
		# The rest of him is behind it (an arm, then the ribs).
		var more: Dictionary = _ray(space, tip, tip + dir * 0.4, MASK, ignore)
		if more.is_empty():
			break
		var more_on: Object = more["collider"]
		var next: HitboxPart = more_on as HitboxPart
		if next == null or next.target != target:
			break
		part = next
		point = more["position"]
		normal = more["normal"]
	Sfx.play_at(&"arrow_flesh", entry, 3.0, 0.08)
	a.men += 1
	var body: Node3D = target as Node3D
	var shaft_cost: float = cost * _shaft_share(a.head)
	var beyond: float = energy / shaft_cost
	var inside: float = entry.distance_to(tip)
	var clear: bool = beyond > a.length() * (1.0 - FLETCH_LEFT) - inside
	var dead_now: bool = enemy != null and was_alive and not enemy.alive
	if enemy and not enemy.boss and not enemy.body.gibbed:
		var takes_him: bool = (dead_now or (not enemy.alive and enemy.body.ragdolling and not enemy.body.frozen)) \
				and power >= a.head.pin_power and a.head.carry_range > 0.0
		if takes_him and not (clear and a.men <= a.head.pierce_men and _man_behind(a, tip, dir, ignore, space)):
			a.exclude = ignore
			if _carry(a, enemy, deepest if enemy.alive else first, entry, tip, dir, power, space):
				return
			if dead_now:
				enemy.body.fling(dir.slide(Vector3.UP).normalized() * a.head.throw_speed * power + Vector3.UP * 1.6 * power)
	if clear and a.men <= a.head.pierce_men or (clear and beyond > a.length() * 1.6):
		# Out the other side and on.
		var left: float = maxf(energy - (a.length() * (1.0 - FLETCH_LEFT) - inside) * shaft_cost, 1.0)
		a.vel = Ballistics.random_in_cone(dir, 1.2, _rng) * a.head.speed_for(left)
		a.pos = tip + dir * 0.004
		a.exclude = ignore
		if enemy and enemy.alive:
			enemy.arrow_passed(a, main_hit)
		return
	var stand: Vector3 = tip + dir * clampf(beyond, 0.0, maxf(a.length() * (1.0 - FLETCH_LEFT) - inside, 0.0))
	# Left in him. A slack shot still goes in by its head.
	if entry.distance_to(stand) < 0.07:
		stand = entry + dir * 0.07
	var on: Node3D = deepest.get_parent() as Node3D
	_stick(a, on if on else body, stand, dir)
	a.enemy = enemy
	a.part = deepest
	a.zone = deepest.get_meta(&"zone", &"")
	if enemy and enemy.alive:
		enemy.arrow_stood(a, main_hit, power, dir)


## Dogs and machines take the head's own number, not a man's.
func _beast_damage(a: Arrow, target: Node, amount: float) -> float:
	if target is HunterKiller:
		return a.head.machine_damage * clampf(a.power(), 0.2, 1.2)
	return amount


func _man_behind(a: Arrow, tip: Vector3, dir: Vector3, ignore: Array[RID], space: PhysicsDirectSpaceState3D) -> bool:
	var res: Dictionary = _ray(space, tip, tip + dir * a.head.carry_range, MASK, ignore)
	return not res.is_empty() and res["collider"] is HitboxPart


## A dead man goes with the arrow to whatever stops it.
func _carry(a: Arrow, enemy: Enemy, part: HitboxPart, entry: Vector3, tip: Vector3, dir: Vector3, power: float,
		_space: PhysicsDirectSpaceState3D) -> bool:
	var pin: ArrowPin = ArrowPin.new()
	add_child(pin)
	var zone: StringName = part.get_meta(&"zone", &"chest")
	if not pin.begin(self, a, enemy, zone, entry, dir, a.head.carry_range * power):
		pin.queue_free()
		return false
	last_pin = pin
	a.pin = pin
	a.enemy = enemy
	a.part = part
	a.zone = zone
	a.state = State.STUCK
	a.vel = Vector3.ZERO
	a.axis = dir
	a.thrum = 0.0
	# Through him to the vanes: the head leads him to the wall.
	var lead: float = clampf(entry.distance_to(tip) + 0.16, 0.3, a.length() * 0.75)
	pin.hold_arrow(entry + dir * lead)
	return true


# ------------------------------------------------------------------ standing

## Leaves the arrow with its tip at `tip`, on `host` if that moves.
func _stick(a: Arrow, host: Node3D, tip: Vector3, dir: Vector3) -> void:
	a.state = State.STUCK
	a.pos = tip
	# It stops as it flew: a crooked arrow stands crooked.
	a.axis = (dir * 2.0 + a.axis).normalized()
	a.vel = Vector3.ZERO
	a.thrum = 1.0
	a.thrum_amp = clampf(0.02 + 0.05 * a.head.energy(a.bow.full_speed) / 600.0, 0.02, 0.09)
	if a.head.grenade:
		a.fuse = a.head.fuse_time
	_attach(a, host)
	if a.head.winch_range > 0.0:
		WinchLine.start(self, a)


func _attach(a: Arrow, host: Node3D) -> void:
	if not is_instance_valid(a.node):
		return
	var moves: bool = host != null and (host is RigidBody3D or host is AnimatableBody3D or host is BoneAttachment3D
			or (host.get_parent() is Node3D and host is HitboxPart))
	a.host = host if moves else null
	var x: Transform3D = _pose(a)
	a.node.reparent(host if moves else self, false)
	a.node.global_transform = x
	a.node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_INHERIT if moves else SmoothMotion.OFF
	a.node.reset_physics_interpolation()
	a.rest = a.node.transform
	a.node.visible = true


## Where the mesh goes: its origin is the nock, +X the tip.
func _pose(a: Arrow, tip: Vector3 = Vector3.INF) -> Transform3D:
	var x: Vector3 = a.axis
	var up: Vector3 = Vector3.UP if absf(x.y) < 0.98 else Vector3.RIGHT
	var z: Vector3 = x.cross(up).normalized()
	var b: Basis = Basis(x, z.cross(x), z).rotated(x, a.roll)
	return Transform3D(b, (a.pos if tip == Vector3.INF else tip) - x * a.length())


func _stand(a: Arrow, delta: float) -> void:
	if not is_instance_valid(a.node):
		_replace(a)
		return
	if a.pin == null:
		a.pos = a.node.global_transform * Vector3(a.length(), 0.0, 0.0)
	if a.enemy != null:
		if not is_instance_valid(a.enemy):
			a.enemy = null
		elif a.pin == null and _cut_away(a):
			a.axis = a.node.global_basis.x.normalized()
			_knock_loose(a, Vector3(_rng.randf_range(-1.5, 1.5), 2.0, _rng.randf_range(-1.5, 1.5)))
			return
	if a.fuse >= 0.0:
		a.fuse -= delta
		a.beep -= delta
		if a.beep <= 0.0:
			a.beep = clampf(a.fuse * 0.22, 0.05, 0.4)
			Sfx.play_at(&"arrow_beep", a.pos, -4.0, 0.0)
		if a.fuse < 0.0:
			_blow(a)
			return
	_answer(a, delta)


## Its limb came off, or he came apart: nothing left to stand in.
func _cut_away(a: Arrow) -> bool:
	var b: EnemyBody = a.enemy.body
	if b.gibbed:
		return true
	return a.zone != &"" and not b.severed.is_empty() and a.enemy.zone_severed(a.zone)


## The man it stood in was cleared away and took the mesh with him.
func _replace(a: Arrow) -> void:
	a.node = _make_node(a.head)
	a.enemy = null
	a.host = null
	a.pin = null
	_knock_loose(a, Vector3.ZERO)


func _knock_loose(a: Arrow, v: Vector3) -> void:
	_let_go(a, false)
	a.state = State.LOOSE
	a.fuse = -1.0
	a.vel = v
	a.age = 0.0
	a.spin = Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)).normalized() * _rng.randf_range(7.0, 15.0)
	if is_instance_valid(a.node):
		if a.node.get_parent() != self:
			a.node.reparent(self, false)
		a.node.physics_interpolation_mode = SmoothMotion.OFF
		a.node.visible = true


## Falling end over end until it lies on something. `pos` is its middle here.
func _tumble(a: Arrow, delta: float) -> void:
	a.age += delta
	a.last = a.pos
	a.vel.y -= 9.8 * delta
	var ang: float = a.spin.length() * delta
	if ang > 0.0001:
		a.axis = a.axis.rotated(a.spin.normalized(), ang).normalized()
	var to: Vector3 = a.pos + a.vel * delta
	var res: Dictionary = _ray(get_world_3d().direct_space_state, a.pos, to, SOLID, [])
	if res.is_empty():
		a.pos = to
		if a.age > 6.0:
			_drop(a)
		return
	var n: Vector3 = res["normal"]
	var at: Vector3 = res["position"]
	if a.vel.length() > 1.6:
		Sfx.play_at(&"arrow_clatter", at, -5.0, 0.1)
	a.pos = at + n * 0.012
	a.vel = a.vel.bounce(n) * 0.34
	a.spin *= 0.55
	if n.y > 0.6 and a.vel.length() < 0.9:
		var flat: Vector3 = a.axis.slide(n)
		a.axis = flat.normalized() if flat.length() > 0.05 else n.cross(Vector3.RIGHT).normalized()
		a.pos = at + n * 0.008 + a.axis * a.length() * 0.5
		a.state = State.LYING
		a.node.global_transform = _pose(a)
	elif a.age > 6.0:
		_drop(a)


func _blow(a: Arrow) -> void:
	var g: GrenadeData = a.head.grenade
	var at: Vector3 = a.pos - a.axis * 0.12
	var shooter: Node = a.shooter if is_instance_valid(a.shooter) else null
	var n: Vector3 = -a.axis
	var w: WeaponData = a.weapon
	var inside: Enemy = a.enemy if is_instance_valid(a.enemy) else null
	_drop(a)
	var world: Node3D = get_tree().current_scene as Node3D
	if inside and inside.alive and not inside.boss and Gore.is_maximum():
		inside.burst(n * 4.0 + Vector3.UP * 3.0)
	Explosion.grenade(world if world else self, at, n, g, w, shooter, inside != null)


# ------------------------------------------------------------------ the Call

## Waiting to be called; then out it comes.
func _answer(a: Arrow, delta: float) -> void:
	if a.delay <= 0.0:
		return
	a.delay -= delta
	if a.delay > 0.0:
		return
	a.delay = 0.0
	_rip(a)


func _rip(a: Arrow) -> void:
	if not home_to.is_valid():
		return
	var home: Vector3 = home_to.call()
	var lying: bool = a.state == State.LYING or a.state == State.LOOSE
	var mid: Vector3 = a.pos - a.axis * a.length() * (0.0 if a.state == State.LOOSE else 0.5)
	var toward: Vector3 = (home - mid).normalized()
	if not lying:
		_let_go(a, true)
		Fx.debris(a.pos - a.axis * 0.1, toward * 2.5 + Vector3.UP, Color(0.35, 0.34, 0.32), 0.02, 3, 0.9)
		ripped += 1
	if not is_instance_valid(a.node):
		a.node = _make_node(a.head)
	if a.node.get_parent() != self:
		a.node.reparent(self, false)
	a.node.physics_interpolation_mode = SmoothMotion.OFF
	a.host = null
	a.enemy = null
	a.state = State.HOMING
	a.home_age = 0.0
	a.pos = mid
	a.last = mid
	a.cut.clear()
	# Backwards out of whatever it's in, then round toward the hand.
	a.vel = (-a.axis if not lying else Vector3.UP) * a.bow.call_speed * 0.22
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	a.via = Vector3.INF
	if not _ray(space, mid + toward * 0.1, home, Ballistics.LAYER_WORLD, []).is_empty():
		# Something between: back the way it came first.
		a.via = a.origin
	a.node.visible = true


## Lets go of whoever it's in or whatever it holds up. `torn`: the Call pulled it.
func _let_go(a: Arrow, torn: bool) -> void:
	var e: Enemy = a.enemy if is_instance_valid(a.enemy) else null
	if a.pin:
		var pin: ArrowPin = a.pin
		a.pin = null
		if is_instance_valid(pin):
			pin.release()
	if e:
		if torn:
			_torn_out(a, e)
		e.arrow_gone(a)
	a.enemy = null


## Barbs first, out of a man: it hurts more than going in.
func _torn_out(a: Arrow, e: Enemy) -> void:
	var home: Vector3 = home_to.call() if home_to.is_valid() else a.origin
	var at: Vector3 = a.pos - a.axis * minf(0.2, a.length() * 0.4)
	var dir: Vector3 = (home - at).normalized()
	Sfx.play_at(&"arrow_rip", at, 2.0, 0.08)
	Gore.spray(at, dir + Vector3.UP * 0.2, 1.4, 12)
	Gore.spurt(at, dir, 4.2, 8, 3)
	var part: HitboxPart = a.part if is_instance_valid(a.part) else null
	if not e.alive or part == null:
		if e.body.ragdolling and not e.body.gibbed:
			e.body.push_bone(a.zone, dir * 14.0, at)
		return
	var speed: float = a.bow.call_speed
	var hit: BallisticHit = make_hit(a, part, at, -dir, dir, BallisticHit.Result.PENETRATED, at + dir * 0.1,
			a.head.energy(speed) * 2.0, a.head.energy(speed) * 0.4)
	hit.surface = SurfaceLibrary.shared().for_collider(part)
	hit.damage.amount = a.head.rip_damage
	hit.damage.type = DamageInfo.Type.BLADE
	hit.damage.impulse = a.head.impulse
	var limb: bool = a.zone in [&"l_forearm", &"r_forearm", &"l_hand", &"r_hand"]
	e.unnail()
	part.on_ballistic_hit(hit)
	if e.alive and not e.boss:
		if limb and Gore.is_maximum() and _rng.randf() < a.head.rip_sever_chance:
			e.arrow_tears_off(a.zone, hit)
		if e.alive:
			e.knock_back(dir * a.head.rip_pull + Vector3.UP * 0.8, hit.shooter, 0.0, 0.2)


func _come_home(a: Arrow, delta: float) -> void:
	if not home_to.is_valid():
		_knock_loose(a, a.vel * 0.1)
		return
	a.home_age += delta
	var home: Vector3 = home_to.call()
	var goal: Vector3 = a.via if a.via != Vector3.INF else home
	if a.via != Vector3.INF and a.pos.distance_to(a.via) < 1.6:
		a.via = Vector3.INF
		goal = home
	var to: Vector3 = goal - a.pos
	var speed: float = a.bow.call_speed * clampf(0.25 + 0.75 * a.home_age / a.bow.call_accel, 0.25, 1.0)
	# The pull gets stiffer as it comes: a sweep at first, dead straight at the end.
	var turn: float = clampf((9.0 + 40.0 * a.home_age) * delta, 0.0, 1.0)
	a.vel = a.vel.lerp(to.normalized() * speed, turn)
	a.last = a.pos
	var step: Vector3 = a.vel * delta
	if a.via == Vector3.INF and to.length() <= maxf(step.length() * 1.2, CATCH_RADIUS) or a.home_age > 3.0:
		a.state = State.GONE
		if is_instance_valid(a.node):
			a.node.queue_free()
		a.node = null
		came_home.emit(a)
		return
	# It comes nock first, blades trailing, spinning.
	if a.vel.length() > 1.0:
		a.axis = a.axis.lerp(-a.vel.normalized(), clampf(14.0 * delta, 0.0, 1.0)).normalized()
	a.roll = wrapf(a.roll + 34.0 * delta, 0.0, TAU)
	_cut_through(a, a.pos, a.pos + step)
	a.pos += step
	_trail(a)


## Anyone standing between the arrow and the hand.
func _cut_through(a: Arrow, from: Vector3, to: Vector3) -> void:
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var exclude: Array[RID] = a.exclude.duplicate()
	var dir: Vector3 = (to - from).normalized()
	for i: int in 4:
		var res: Dictionary = _ray(space, from, to, Ballistics.LAYER_HITBOX, exclude)
		if res.is_empty():
			return
		var on: Object = res["collider"]
		var part: HitboxPart = on as HitboxPart
		exclude.append(res["rid"])
		if part == null or part.target == null or part.target in a.cut:
			continue
		a.cut.append(part.target)
		var at: Vector3 = res["position"]
		var e: float = a.head.energy(a.vel.length())
		var hit: BallisticHit = make_hit(a, part, at, -dir, dir, BallisticHit.Result.PENETRATED, at + dir * 0.16, e * 2.0, e)
		hit.surface = SurfaceLibrary.shared().for_collider(part)
		hit.damage.amount = _beast_damage(a, part.target, a.head.return_damage)
		part.on_ballistic_hit(hit)
		EventBus.ballistic_hit.emit(hit)
		Sfx.play_at(&"arrow_flesh", at, 2.0, 0.1)
		return_hits += 1


# ------------------------------------------------------------------ looks

func _trail(a: Arrow) -> void:
	a.streak.append(a.pos)
	a.streak_age.append(0.0)
	while a.streak.size() > 12:
		a.streak.remove_at(0)
		a.streak_age.remove_at(0)


func _process(delta: float) -> void:
	if arrows.is_empty():
		_sing(null)
		if _streak_mesh and _streak_mesh.get_surface_count() > 0:
			_streak_mesh.clear_surfaces()
		return
	var f: float = SmoothMotion.fraction(get_tree())
	var cam: Camera3D = get_viewport().get_camera_3d()
	var eye: Vector3 = cam.global_position if cam else Vector3.INF
	_streak_mesh.clear_surfaces()
	var drawing: bool = false
	var homing: Arrow = null
	for a: Arrow in arrows:
		if not is_instance_valid(a.node):
			continue
		match a.state:
			State.FLYING, State.HOMING, State.LOOSE:
				var at: Vector3 = a.last.lerp(a.pos, f)
				var x: Transform3D = _pose(a, at)
				if a.state != State.FLYING:
					x.origin = at - a.axis * a.length() * 0.5
				a.node.global_transform = x
				# Not in the operative's face the frame it leaves.
				a.node.visible = a.state != State.FLYING or a.travelled > a.length()
				if a.state == State.HOMING and (homing == null or a.pos.distance_squared_to(eye) < homing.pos.distance_squared_to(eye)):
					homing = a
			State.STUCK:
				if a.thrum > 0.0 and a.pin == null:
					# The tail goes on humming after the head has stopped.
					a.thrum = maxf(0.0, a.thrum - delta * 1.7)
					var k: float = a.thrum * a.thrum * a.thrum_amp * sin(a.thrum * 150.0)
					var tip: Vector3 = Vector3(a.length(), 0.0, 0.0)
					var b: Basis = Basis(Vector3.BACK, k)
					a.node.transform = a.rest * Transform3D(b, tip - b * tip)
		drawing = _draw_streak(a, delta, eye, drawing)
	if drawing:
		_streak_mesh.surface_end()
	_sing(homing)


## The nearest one coming home sings.
func _sing(a: Arrow) -> void:
	if a == null:
		if _whistle.playing:
			_whistle.stop()
		return
	_whistle.global_position = a.pos
	if not _whistle.playing:
		_whistle.stream = FuelHose.looped(Sfx.next_take(&"arrow_return"))
		if _whistle.stream:
			_whistle.play()


## Disturbed air behind the vanes: a thin fading line, faint going out and
## brighter coming back.
func _draw_streak(a: Arrow, delta: float, eye: Vector3, open: bool) -> bool:
	for i: int in a.streak_age.size():
		a.streak_age[i] += delta
	while a.streak_age.size() > 0 and a.streak_age[0] > STREAK_TIME:
		a.streak.remove_at(0)
		a.streak_age.remove_at(0)
	if a.streak.size() < 2 or eye == Vector3.INF:
		return open
	if not open:
		_streak_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _streak_mat)
	var c: Color = a.head.color
	var most: float = 0.5 if a.state == State.HOMING else 0.26
	var w: float = 0.012 if a.state == State.HOMING else 0.008
	for i: int in a.streak.size() - 1:
		var p: Vector3 = a.streak[i]
		var q: Vector3 = a.streak[i + 1]
		var side: Vector3 = (q - p).cross(eye - p).normalized() * w
		var ca: Color = Color(c.r, c.g, c.b, most * (1.0 - a.streak_age[i] / STREAK_TIME))
		var cb: Color = Color(c.r, c.g, c.b, most * (1.0 - a.streak_age[i + 1] / STREAK_TIME))
		_corner(p - side, ca)
		_corner(p + side, ca)
		_corner(q + side, cb)
		_corner(p - side, ca)
		_corner(q + side, cb)
		_corner(q - side, cb)
	return true


func _corner(at: Vector3, c: Color) -> void:
	_streak_mesh.surface_set_color(c)
	_streak_mesh.surface_add_vertex(at)


## Anyone it passes hears it.
func _near_misses(a: Arrow, from: Vector3, to: Vector3) -> void:
	var seg: Vector3 = to - from
	var len2: float = seg.length_squared()
	if len2 < 1e-6:
		return
	var r2: float = Ballistics.NEAR_MISS_RADIUS * Ballistics.NEAR_MISS_RADIUS
	for n: Node in get_tree().get_nodes_in_group(&"suppressible"):
		if n == a.shooter or not n.has_method(&"suppress_point") or n.get_instance_id() in a.near_missed:
			continue
		var p: Vector3 = n.call(&"suppress_point")
		var t: float = clampf((p - from).dot(seg) / len2, 0.0, 1.0)
		var closest: Vector3 = from + seg * t
		if closest.distance_squared_to(p) < r2:
			a.near_missed.append(n.get_instance_id())
			Sfx.play_at(&"arrow_flyby", closest, -2.0, 0.08)
			n.call(&"on_near_miss", a.shooter if is_instance_valid(a.shooter) else null, a.weapon,
					closest.distance_to(p), closest)
