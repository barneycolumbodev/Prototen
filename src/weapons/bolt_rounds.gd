class_name BoltRounds
extends Node3D
## Mass-reactive bolts in flight (the bolter, docs/design.md §4.15). One node
## under the scene root (`BoltRounds.get_for(node)`; not an autoload: it
## depends on Enemy), a pool of MAX_BOLTS and one mesh for every smoke trail.
##
## A bolt is a rocket (BoltData). The propellant in its case throws it out of
## the barrel at a few hundred metres a second; its motor lights about a metre
## out (the flare and the roar start in front of the gun) and drives it on for
## a sixth of a second to over 900 m/s; then it coasts. Stepped every physics
## tick with rays, like a Ballistics round: gravity, drag, near misses that
## suppress. World time, so RX-9 slow motion lets you watch one fly.
##
## The fuse is mass-reactive. It fires when the bolt strikes something dense
## (a body, or material at least `BoltData.fuse_resistance` J/cm) and the
## warhead goes off `fuse_delay_m` further on:
## - in a man (Enemy.on_bolt_hit): it went off inside him, and the zone it
##   went off in is destroyed;
## - through thin cover it could cross in that distance (a drywall partition,
##   a car door, a pane): it bursts just behind it, on whoever hides there;
## - in the face of anything thicker: a surface burst, crater and scorch.
## Soft things (cloth, leaves) don't set it off: it tears through them. One
## that hits nothing self-destructs in the air at `max_flight_time`.
##
## The burst: a small blast and the casing's fragments (Explosion.detonate,
## Explosion.fragments with BoltData.warhead), a fireball, the crack, a flash.

signal detonated(at: Vector3, kills: int)

const MAX_BOLTS: int = 16
const MAX_TRAILS: int = 20
const TRAIL_SAMPLES: int = 40
## The round seen in flight (loaded on first use; a stand-in until it exists).
const ROUND_PATH: String = "res://assets/weapons/bolter/bolt_round.gltf"
## Nothing is drawn this close to the camera (the first ticks would put the
## bolt and its exhaust across the view).
const HIDE_NEAR: float = 0.7
## Burst flash: seconds and range (one shared light).
const FLASH_TIME: float = 0.12


class Trail:
	extends RefCounted
	var points: PackedVector3Array = PackedVector3Array()
	var born: PackedFloat32Array = PackedFloat32Array()
	## 1 where the motor was burning when the point was laid.
	var hot: PackedByteArray = PackedByteArray()
	var laying: bool = false
	var bd: BoltData

	func add(p: Vector3, t: float, burning: bool) -> void:
		points.append(p)
		born.append(t)
		hot.append(1 if burning else 0)
		if points.size() > TRAIL_SAMPLES:
			points.remove_at(0)
			born.remove_at(0)
			hot.remove_at(0)

	func trim(now: float) -> void:
		var keep: float = bd.trail_time if bd else 0.5
		while born.size() > 0 and now - born[0] > keep:
			points.remove_at(0)
			born.remove_at(0)
			hot.remove_at(0)

	func empty() -> bool:
		return points.size() < 2 and not laying


class Bolt:
	extends RefCounted
	var id: int = 0
	var live: bool = false
	var pos: Vector3
	var vel: Vector3
	var age: float = 0.0
	var travelled: float = 0.0
	var bd: BoltData
	var weapon: WeaponData
	var shooter: Node
	var exclude: Array[RID] = []
	var near_missed: Array[int] = []
	var node: Node3D
	var flare: MeshInstance3D
	var trail: Trail


static var _instance: BoltRounds


## The one BoltRounds in `from`'s tree (made on first use).
static func get_for(from: Node) -> BoltRounds:
	if _instance == null or not is_instance_valid(_instance) or not _instance.is_inside_tree():
		_instance = BoltRounds.new()
		_instance.name = "BoltRounds"
		from.get_tree().root.add_child(_instance)
	return _instance


var bolts: Array[Bolt] = []
var trails: Array[Trail] = []
## For tests and the overlay.
var launched: int = 0
var bursts: int = 0
var body_bursts: int = 0
var through_bursts: int = 0
var air_bursts: int = 0
var last_burst: Vector3 = Vector3.INF
var last_kills: int = 0
## Highest speed any bolt reached (tests: the motor works).
var top_speed: float = 0.0

var _serial: int = 700000
var _clock: float = 0.0
var _round_scene: PackedScene
var _round_tried: bool = false
var _trail_mesh: ImmediateMesh
var _trail_node: MeshInstance3D
var _smoke_mat: StandardMaterial3D
var _exhaust_mat: StandardMaterial3D
var _motor_light: OmniLight3D
var _flash_light: OmniLight3D
var _flash_left: float = 0.0
var _flash_energy: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	get_tree().scene_changed.connect(clear)
	_trail_mesh = ImmediateMesh.new()
	_trail_node = MeshInstance3D.new()
	_trail_node.name = "Trails"
	_trail_node.mesh = _trail_mesh
	_trail_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The ImmediateMesh is rebuilt in world space every frame: the node stays at the origin.
	_trail_node.top_level = true
	_trail_node.extra_cull_margin = 16384.0
	add_child(_trail_node)
	_smoke_mat = StandardMaterial3D.new()
	_smoke_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_smoke_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_smoke_mat.vertex_color_use_as_albedo = true
	_smoke_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_smoke_mat.albedo_texture = _strip_texture()
	_exhaust_mat = _smoke_mat.duplicate() as StandardMaterial3D
	_exhaust_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_motor_light = OmniLight3D.new()
	_motor_light.shadow_enabled = false
	_motor_light.omni_attenuation = 1.6
	_motor_light.omni_range = 5.0
	_motor_light.visible = false
	add_child(_motor_light)
	_flash_light = OmniLight3D.new()
	_flash_light.shadow_enabled = false
	_flash_light.light_color = Color(1.0, 0.72, 0.4)
	_flash_light.visible = false
	add_child(_flash_light)


func _ensure() -> void:
	if not bolts.is_empty():
		return
	for i: int in MAX_BOLTS:
		var b: Bolt = Bolt.new()
		b.node = Node3D.new()
		b.node.visible = false
		add_child(b.node)
		var shape: Node3D = _round_node()
		b.node.add_child(shape)
		b.flare = MeshInstance3D.new()
		var q: QuadMesh = QuadMesh.new()
		q.size = Vector2.ONE
		var m: StandardMaterial3D = StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.albedo_texture = Fx._soft_dot()
		m.no_depth_test = false
		q.material = m
		b.flare.mesh = q
		b.flare.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Behind the bolt: the nozzle.
		b.flare.position = Vector3(-0.05, 0.0, 0.0)
		b.node.add_child(b.flare)
		bolts.append(b)


## The bolt itself: the modelled round, or a dark cylinder until it exists.
func _round_node() -> Node3D:
	if not _round_tried:
		_round_tried = true
		if ResourceLoader.exists(ROUND_PATH):
			_round_scene = load(ROUND_PATH) as PackedScene
	if _round_scene:
		var n: Node3D = _round_scene.instantiate() as Node3D
		for g: Node in n.find_children("*", "GeometryInstance3D", true, false):
			(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		return n
	var mi: MeshInstance3D = MeshInstance3D.new()
	var c: CylinderMesh = CylinderMesh.new()
	c.top_radius = 0.006
	c.bottom_radius = 0.0095
	c.height = 0.062
	c.radial_segments = 10
	c.rings = 1
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.24, 0.18, 0.1)
	mat.metallic = 0.9
	mat.roughness = 0.35
	c.material = mat
	mi.mesh = c
	# The cylinder's axis is Y; the bolt flies along +X.
	mi.rotation = Vector3(0.0, 0.0, -PI * 0.5)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Fires a bolt of `weapon` (its BoltData) from `from` along `dir`. `inherit`:
## the shooter's velocity, carried by the bolt.
func launch(weapon: WeaponData, from: Vector3, dir: Vector3, shooter: Node, inherit: Vector3 = Vector3.ZERO) -> Bolt:
	_ensure()
	var bd: BoltData = weapon.bolt
	var b: Bolt = null
	var oldest: Bolt = null
	for c: Bolt in bolts:
		if not c.live:
			b = c
			break
		if oldest == null or c.age > oldest.age:
			oldest = c
	if b == null:
		# Every bolt is in the air: the oldest goes off where it is.
		b = oldest
		_detonate(b, b.pos, -b.vel.normalized(), null, true)
	_serial += 1
	b.id = _serial
	b.live = true
	b.pos = from
	b.vel = dir.normalized() * bd.launch_speed + inherit
	b.age = 0.0
	b.travelled = 0.0
	b.bd = bd
	b.weapon = weapon
	b.shooter = shooter
	b.exclude.clear()
	b.near_missed.clear()
	if shooter and shooter.has_method(&"ballistic_exclude"):
		b.exclude = shooter.call(&"ballistic_exclude")
	elif shooter is CollisionObject3D:
		b.exclude.append((shooter as CollisionObject3D).get_rid())
	b.trail = _claim_trail(bd)
	var fm: StandardMaterial3D = (b.flare.mesh as QuadMesh).material as StandardMaterial3D
	fm.albedo_color = Color(bd.flare_color.r * 1.8, bd.flare_color.g * 1.8, bd.flare_color.b * 1.8, 1.0)
	b.node.visible = false
	launched += 1
	# The first tick now: a point-blank bolt lands on the trigger frame.
	_step(b, 1.0 / Engine.physics_ticks_per_second * Engine.time_scale, get_world_3d().direct_space_state)
	_place(b)
	return b


func live_count() -> int:
	var n: int = 0
	for b: Bolt in bolts:
		if b.live:
			n += 1
	return n


## Trails still drawn (laying or fading).
func trail_count() -> int:
	var n: int = 0
	for t: Trail in trails:
		if not t.empty():
			n += 1
	return n


func clear() -> void:
	for b: Bolt in bolts:
		_end(b)
	for t: Trail in trails:
		t.points.clear()
		t.born.clear()
		t.hot.clear()
		t.laying = false
	if _trail_mesh:
		_trail_mesh.clear_surfaces()
	_flash_left = 0.0
	if _flash_light:
		_flash_light.visible = false


func _physics_process(delta: float) -> void:
	if bolts.is_empty():
		return
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	for b: Bolt in bolts:
		if b.live:
			_step(b, delta, space)


func _step(b: Bolt, delta: float, space: PhysicsDirectSpaceState3D) -> void:
	if not b.live or delta <= 0.0:
		return
	var bd: BoltData = b.bd
	if b.age >= bd.max_flight_time:
		# Burned out and flown its course: it destroys itself in the air.
		_detonate(b, b.pos, -b.vel.normalized(), null, true)
		return
	var g: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)
	b.vel = bd.step_velocity(b.vel, b.age, delta, g)
	b.age += delta
	top_speed = maxf(top_speed, b.vel.length())
	var remaining: float = b.vel.length() * delta
	var start: Vector3 = b.pos
	var contacts: int = 0
	while remaining > 0.0005 and b.live and contacts < 6:
		var dir: Vector3 = b.vel.normalized()
		var to: Vector3 = b.pos + dir * remaining
		var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(b.pos, to, Ballistics.BULLET_MASK, b.exclude)
		q.hit_back_faces = false
		q.collide_with_areas = false
		var res: Dictionary = space.intersect_ray(q)
		if res.is_empty():
			b.travelled += remaining
			b.pos = to
			break
		contacts += 1
		var point: Vector3 = res["position"]
		var d: float = b.pos.distance_to(point)
		b.travelled += d
		remaining -= d
		b.pos = point
		var go_on: Vector3 = _contact(b, res, dir, space)
		if not b.live:
			break
		# Tore through something soft: on from the far side.
		remaining = maxf(0.0, remaining - b.pos.distance_to(go_on))
		b.pos = go_on
	if b.live:
		_near_misses(b, start, b.pos)
		if b.trail and b.age >= bd.ignition_delay:
			b.trail.add(b.pos, _clock, bd.burning(b.age - delta))
		# Placed and shown here too: physics can step twice between drawn frames.
		_place(b)
		if not b.node.visible and b.travelled > HIDE_NEAR * 2.0:
			b.node.visible = true


## One contact. Returns where the bolt carries on from (when it does).
func _contact(b: Bolt, res: Dictionary, dir: Vector3, space: PhysicsDirectSpaceState3D) -> Vector3:
	var bd: BoltData = b.bd
	var collider: Object = res["collider"]
	var point: Vector3 = res["position"]
	var normal: Vector3 = res["normal"]
	var armed: bool = b.travelled >= bd.arming_distance
	var part: HitboxPart = collider as HitboxPart
	if part:
		if armed:
			_body_hit(b, part, point, normal, dir)
		else:
			_slug_hit(b, collider, point, normal, dir, null)
		return point
	var surface: SurfaceMaterial = SurfaceLibrary.shared().for_collider(collider)
	var energy: float = bd.energy(b.vel.length())
	var stops: bool = collider is Node and (collider as Node).has_meta(&"stops_rounds")
	var exit: Dictionary = {} if stops else _find_exit(space, collider, point, dir, energy, b.weapon, surface, b.vel.length())
	if not armed:
		_slug_hit(b, collider, point, normal, dir, surface)
		return point
	if surface.resistance_j_per_cm < bd.fuse_resistance and not stops:
		# Too soft to set the fuse off: it tears through and flies on.
		if not exit.is_empty():
			var out: Vector3 = exit["position"]
			var lost: float = b.weapon.penetration_cost(surface, point.distance_to(out), b.vel.length())
			var keep: float = maxf(energy - lost, 0.0)
			_surface_hit(b, collider, point, normal, dir, surface, BallisticHit.Result.PENETRATED, exit, energy, keep)
			if keep > 1.0:
				b.vel = dir * sqrt(2.0 * keep / bd.mass_kg)
				return out + dir * 0.002
	if not exit.is_empty():
		var out_at: Vector3 = exit["position"]
		var thick: float = point.distance_to(out_at)
		if thick < bd.fuse_delay_m:
			# Punched through thin cover; the warhead goes off just behind it.
			var keep2: float = maxf(energy - b.weapon.penetration_cost(surface, thick, b.vel.length()), 0.0)
			_surface_hit(b, collider, point, normal, dir, surface, BallisticHit.Result.PENETRATED, exit, energy, keep2)
			var beyond: float = bd.fuse_delay_m - thick
			var at: Vector3 = out_at + dir * beyond
			# Someone right behind it: it goes off in him.
			var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(out_at + dir * 0.002, at + dir * 0.02,
					Ballistics.BULLET_MASK, b.exclude)
			q.collide_with_areas = false
			var behind: Dictionary = space.intersect_ray(q)
			if not behind.is_empty():
				var behind_obj: Object = behind["collider"]
				var behind_at: Vector3 = behind["position"]
				var behind_n: Vector3 = behind["normal"]
				var behind_part: HitboxPart = behind_obj as HitboxPart
				if behind_part:
					_body_hit(b, behind_part, behind_at, behind_n, dir)
					return point
				at = behind_at - dir * 0.03
			through_bursts += 1
			_detonate(b, at, -dir, null, true)
			return point
	# Too thick to cross before it goes off: a burst in the face of it.
	_surface_hit(b, collider, point, normal, dir, surface, BallisticHit.Result.STOPPED, {}, energy, 0.0)
	_detonate(b, point + normal * 0.04, normal, null, false)
	return point


## Into a body: the fuse fires as it goes in; the warhead goes off inside.
func _body_hit(b: Bolt, part: HitboxPart, point: Vector3, normal: Vector3, dir: Vector3) -> void:
	var bd: BoltData = b.bd
	var speed: float = b.vel.length()
	var hit: BallisticHit = _make_hit(b, part, point, normal, dir, BallisticHit.Result.STOPPED, bd.energy(speed), 0.0)
	hit.damage.type = DamageInfo.Type.EXPLOSIVE
	hit.damage.amount = bd.body_damage
	hit.damage.impulse = bd.push * 6.0
	hit.damage.flags |= DamageInfo.Flags.HEAVY
	var target: Node = part.target
	var inside: Vector3 = point + dir * minf(bd.fuse_delay_m, 0.1)
	var enemy: Enemy = target as Enemy
	if enemy:
		enemy.on_bolt_hit(part, hit, bd)
	else:
		part.on_ballistic_hit(hit)
		if target is AttackDog:
			Gore.burst_chunks(inside, dir + Vector3.UP * 0.3, 5, 5.0)
			Gore.spray(inside, dir + Vector3.UP * 0.4, 2.0, 22)
	EventBus.ballistic_hit.emit(hit)
	body_bursts += 1
	_detonate(b, inside, -dir, target, true, true)


## A bolt that struck before its fuse armed: a heavy slug, no burst.
func _slug_hit(b: Bolt, collider: Object, point: Vector3, normal: Vector3, dir: Vector3, surface: SurfaceMaterial) -> void:
	var e: float = b.bd.energy(b.vel.length())
	var hit: BallisticHit = _make_hit(b, collider, point, normal, dir, BallisticHit.Result.STOPPED, e, 0.0)
	hit.surface = surface if surface else SurfaceLibrary.shared().for_collider(collider)
	if collider.has_method(&"on_ballistic_hit"):
		collider.call(&"on_ballistic_hit", hit)
	EventBus.ballistic_hit.emit(hit)
	_end(b)


func _surface_hit(b: Bolt, collider: Object, point: Vector3, normal: Vector3, dir: Vector3, surface: SurfaceMaterial,
		result: BallisticHit.Result, exit: Dictionary, energy_in: float, energy_out: float) -> void:
	var hit: BallisticHit = _make_hit(b, collider, point, normal, dir, result, energy_in, energy_out)
	hit.surface = surface
	if not exit.is_empty():
		hit.exit_point = exit["position"]
		hit.exit_normal = exit["normal"]
		hit.thickness = point.distance_to(hit.exit_point)
	var body: RigidBody3D = collider as RigidBody3D
	if body:
		var lost: Vector3 = dir * (sqrt(2.0 * energy_in / b.bd.mass_kg) - sqrt(2.0 * energy_out / b.bd.mass_kg))
		body.apply_impulse((lost * b.bd.mass_kg * b.weapon.impulse_scale).limit_length(body.mass * Ballistics.MAX_PROP_DV),
				point - body.global_position)
	if collider.has_method(&"on_ballistic_hit"):
		collider.call(&"on_ballistic_hit", hit)
	EventBus.ballistic_hit.emit(hit)


## Where the bolt would leave `collider` (casts back from the farthest it
## could get inside the material), or {} if it can't.
func _find_exit(space: PhysicsDirectSpaceState3D, collider: Object, point: Vector3, dir: Vector3, energy: float,
		w: WeaponData, surface: SurfaceMaterial, speed: float) -> Dictionary:
	if surface.resistance_j_per_cm <= 0.0:
		return {"position": point + dir * 0.001, "normal": -dir}
	var max_t: float = minf(energy / maxf(w.penetration_cost(surface, 1.0, speed), 0.001), Ballistics.MAX_THICKNESS_PROBE)
	if max_t < 0.0005:
		return {}
	var far: Vector3 = point + dir * (max_t + 0.002)
	var near: Vector3 = point + dir * 0.0005
	var exclude: Array[RID] = []
	for i: int in 6:
		var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(far, near, Ballistics.BULLET_MASK, exclude)
		q.hit_back_faces = false
		q.collide_with_areas = false
		var res: Dictionary = space.intersect_ray(q)
		if res.is_empty():
			return {}
		if res["collider"] == collider:
			return res
		exclude.append(res["rid"])
	return {}


## The warhead goes off at `at`. `normal`: the face it burst on (or back
## along its flight). `inside`: the man it went off in (the blast leaves him
## to Enemy.on_bolt_hit). `airburst`: no scorch on a surface.
func _detonate(b: Bolt, at: Vector3, normal: Vector3, inside: Node, airburst: bool, in_body: bool = false) -> void:
	var bd: BoltData = b.bd
	var w: WeaponData = b.weapon
	var shooter: Node = b.shooter if is_instance_valid(b.shooter) else null
	_end(b)
	bursts += 1
	if airburst and not in_body and inside == null:
		air_bursts += 1
	last_burst = at
	var world: Node3D = get_tree().current_scene as Node3D
	if world == null:
		world = self
	var n: Vector3 = normal.normalized() if normal.length() > 0.01 else Vector3.UP
	var kills: int = 0
	var g: GrenadeData = bd.warhead
	if g:
		kills += Explosion.detonate(world, at, g.blast_radius, g.blast_damage, shooter, w, g.self_blast_scale, false, inside)
		kills += Explosion.fragments(world, at, n, g, shooter, airburst)
	last_kills = kills
	_look(at, n, airburst, in_body, g)
	_feel(at, g)
	detonated.emit(at, kills)


func _look(at: Vector3, n: Vector3, airburst: bool, in_body: bool, g: GrenadeData) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	var far: float = cam.global_position.distance_to(at) if cam else 10.0
	Sfx.play_at(&"bolt_burst_flesh" if in_body else &"bolt_burst", at, 4.0 if in_body else 6.0, 0.08)
	if far > 30.0:
		Sfx.play_ui(&"bolt_burst_far", linear_to_db(clampf(30.0 / far, 0.08, 1.0)) - 6.0, 0.06)
	_flash(at, 1.6 if in_body else 2.6)
	if not Fx.enabled:
		return
	var r: float = g.fireball_radius if g else 0.3
	if in_body:
		# Inside a man most of the fire is spent in him: a flash, a puff.
		Fx.explosion(at, n, r * 0.55, true)
		Fx._emit(&"sparks", at, n, Color(1.0, 0.7, 0.4, 1.0), 10, 1.4)
		return
	Fx.explosion(at, n, r, airburst)
	Fx._emit(&"sparks", at, n, Color(1.0, 0.75, 0.42, 1.0), 22, 2.0)
	Fx._emit(&"smoke", at, n, Color(0.25, 0.24, 0.22, 0.4), 3, 0.9)
	if not airburst:
		Fx.debris(at + n * 0.06, n * 4.0, Color(0.32, 0.31, 0.3), 0.035, 4, 1.4)


## Shake and rumble near it; stunned hearing very close.
func _feel(at: Vector3, g: GrenadeData) -> void:
	if g == null:
		return
	var p: Player = get_tree().get_first_node_in_group(&"player") as Player
	if p == null or p.dead:
		return
	var d: float = p.camera().global_position.distance_to(at)
	if d < g.shake_range:
		var k: float = 1.0 - d / g.shake_range
		p.add_shake(g.shake_strength * k * k)
	if d < g.concussion_range:
		Sfx.concuss(1.0 - d / g.concussion_range)


func _flash(at: Vector3, radius: float) -> void:
	_flash_light.global_position = at
	_flash_light.omni_range = radius * 2.4
	_flash_energy = 9.0
	_flash_light.light_energy = _flash_energy
	_flash_light.visible = true
	_flash_left = FLASH_TIME


## Tells anyone in group "suppressible" a bolt passed close by.
func _near_misses(b: Bolt, a: Vector3, c: Vector3) -> void:
	var seg: Vector3 = c - a
	var len2: float = seg.length_squared()
	if len2 < 1e-6:
		return
	var r2: float = Ballistics.NEAR_MISS_RADIUS * Ballistics.NEAR_MISS_RADIUS * 1.6
	for n: Node in get_tree().get_nodes_in_group(&"suppressible"):
		if n == b.shooter or not n.has_method(&"suppress_point"):
			continue
		var id: int = n.get_instance_id()
		if id in b.near_missed:
			continue
		var p: Vector3 = n.call(&"suppress_point")
		var t: float = clampf((p - a).dot(seg) / len2, 0.0, 1.0)
		var closest: Vector3 = a + seg * t
		var d2: float = closest.distance_squared_to(p)
		if d2 < r2:
			b.near_missed.append(id)
			var shooter: Node = b.shooter if is_instance_valid(b.shooter) else null
			n.call(&"on_near_miss", shooter, b.weapon, sqrt(d2), closest)


func _end(b: Bolt) -> void:
	b.live = false
	if b.node:
		b.node.visible = false
	if b.trail:
		b.trail.laying = false
		b.trail = null


func _claim_trail(bd: BoltData) -> Trail:
	var pick: Trail = null
	for t: Trail in trails:
		if t.empty():
			pick = t
			break
	if pick == null:
		if trails.size() < MAX_TRAILS:
			pick = Trail.new()
			trails.append(pick)
		else:
			# The oldest fading trail gives way.
			var oldest: float = INF
			for t: Trail in trails:
				if not t.laying and t.born.size() > 0 and t.born[0] < oldest:
					oldest = t.born[0]
					pick = t
			if pick == null:
				pick = trails[0]
	pick.points.clear()
	pick.born.clear()
	pick.hot.clear()
	pick.laying = true
	pick.bd = bd
	return pick


func _process(delta: float) -> void:
	_clock += delta
	var cam: Camera3D = get_viewport().get_camera_3d()
	var newest: Bolt = null
	for b: Bolt in bolts:
		if not b.live:
			continue
		_place(b)
		var near: bool = cam != null and b.pos.distance_to(cam.global_position) < HIDE_NEAR
		b.node.visible = not near
		var burning: bool = b.bd.burning(b.age)
		b.flare.visible = burning or b.age < b.bd.ignition_delay + b.bd.burn_time + 0.04
		var s: float = b.bd.flare_size * (1.0 if burning else 0.4) * _rng.randf_range(0.8, 1.2)
		b.flare.scale = Vector3.ONE * s
		if burning and (newest == null or b.age < newest.age):
			newest = b
	if newest and newest.bd.light_energy > 0.0:
		_motor_light.visible = true
		_motor_light.global_position = newest.pos
		_motor_light.light_color = newest.bd.flare_color
		_motor_light.light_energy = newest.bd.light_energy * _rng.randf_range(0.75, 1.15)
	else:
		_motor_light.visible = false
	if _flash_left > 0.0:
		_flash_left -= delta
		_flash_light.light_energy = _flash_energy * maxf(_flash_left / FLASH_TIME, 0.0)
		if _flash_left <= 0.0:
			_flash_light.visible = false
	_draw_trails(cam)


func _place(b: Bolt) -> void:
	var dir: Vector3 = b.vel.normalized() if b.vel.length() > 0.5 else Vector3.FORWARD
	var up: Vector3 = Vector3.UP if absf(dir.y) < 0.98 else Vector3.RIGHT
	var z: Vector3 = dir.cross(up).normalized()
	var y: Vector3 = z.cross(dir).normalized()
	b.node.global_transform = Transform3D(Basis(dir, y, z), b.pos)


## Every trail as camera-facing ribbons: the smoke (fading and spreading as
## it ages) and, where the motor was burning a moment ago, the hot exhaust.
func _draw_trails(cam: Camera3D) -> void:
	_trail_mesh.clear_surfaces()
	if cam == null:
		return
	var eye: Vector3 = cam.global_position
	var any_smoke: bool = false
	for t: Trail in trails:
		t.trim(_clock)
		if t.points.size() >= 2:
			any_smoke = _ribbon(t, eye, false, any_smoke)
	if not any_smoke:
		return
	_trail_mesh.surface_end()
	var hot: bool = false
	for t: Trail in trails:
		if t.laying and t.hot.size() >= 2 and t.hot[-1] == 1:
			hot = _ribbon(t, eye, true, hot)
	if hot:
		_trail_mesh.surface_end()


func _ribbon(t: Trail, eye: Vector3, exhaust: bool, started: bool) -> bool:
	var n: int = t.points.size()
	if n < 2 or t.bd == null:
		return started
	var bd: BoltData = t.bd
	var life: float = maxf(bd.trail_time, 0.01)
	for i: int in n - 1:
		var a: Vector3 = t.points[i]
		var c: Vector3 = t.points[i + 1]
		var age_a: float = _clock - t.born[i]
		var age_c: float = _clock - t.born[i + 1]
		var wa: float
		var wc: float
		var ca: Color
		var cc: Color
		if exhaust:
			# Only the last stretch, where the motor is still burning.
			if t.hot[i + 1] == 0 or age_c > 0.06:
				continue
			wa = bd.trail_width.x * 1.6
			wc = bd.trail_width.x * 2.2
			var fa: float = clampf(1.0 - age_a / 0.06, 0.0, 1.0)
			var fc: float = clampf(1.0 - age_c / 0.06, 0.0, 1.0)
			ca = Color(bd.exhaust_color.r * 2.0, bd.exhaust_color.g * 2.0, bd.exhaust_color.b * 2.0, fa)
			cc = Color(bd.exhaust_color.r * 2.0, bd.exhaust_color.g * 2.0, bd.exhaust_color.b * 2.0, fc)
		else:
			var ua: float = clampf(age_a / life, 0.0, 1.0)
			var uc: float = clampf(age_c / life, 0.0, 1.0)
			wa = lerpf(bd.trail_width.x, bd.trail_width.y, sqrt(ua))
			wc = lerpf(bd.trail_width.x, bd.trail_width.y, sqrt(uc))
			ca = bd.smoke_color
			cc = bd.smoke_color
			ca.a = bd.smoke_color.a * (1.0 - ua) * (1.0 - ua) * (1.4 if t.hot[i] == 1 else 1.0)
			cc.a = bd.smoke_color.a * (1.0 - uc) * (1.0 - uc) * (1.4 if t.hot[i + 1] == 1 else 1.0)
		var seg: Vector3 = c - a
		if seg.length_squared() < 1e-6:
			continue
		var mid: Vector3 = (a + c) * 0.5
		var side: Vector3 = seg.cross(mid - eye).normalized()
		if not side.is_finite() or side.length_squared() < 0.5:
			continue
		# A fresh pod can light while only the previous rocket has a trail.
		# Open each shared surface at its first drawable segment.
		if not started:
			_trail_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _exhaust_mat if exhaust else _smoke_mat)
			started = true
		var a0: Vector3 = a - side * wa
		var a1: Vector3 = a + side * wa
		var c0: Vector3 = c - side * wc
		var c1: Vector3 = c + side * wc
		_vert(a0, ca, Vector2(0.0, 0.0))
		_vert(a1, ca, Vector2(0.0, 1.0))
		_vert(c1, cc, Vector2(1.0, 1.0))
		_vert(a0, ca, Vector2(0.0, 0.0))
		_vert(c1, cc, Vector2(1.0, 1.0))
		_vert(c0, cc, Vector2(1.0, 0.0))
	return started


func _vert(p: Vector3, c: Color, uv: Vector2) -> void:
	_trail_mesh.surface_set_color(c)
	_trail_mesh.surface_set_uv(uv)
	_trail_mesh.surface_add_vertex(p)


## Soft across the ribbon, so it reads as a puff of smoke, not a strip.
static func _strip_texture() -> ImageTexture:
	var img: Image = Image.create(4, 32, false, Image.FORMAT_RGBA8)
	for y: int in 32:
		var v: float = (float(y) + 0.5) / 32.0
		var a: float = pow(sin(v * PI), 1.6)
		for x: int in 4:
			img.set_pixel(x, y, Color(1, 1, 1, a))
	return ImageTexture.create_from_image(img)


func _make_hit(b: Bolt, collider: Object, point: Vector3, normal: Vector3, dir: Vector3, result: BallisticHit.Result,
		energy_in: float, energy_out: float) -> BallisticHit:
	var h: BallisticHit = BallisticHit.new()
	h.shot_id = b.id
	h.volley_id = b.id
	h.weapon = b.weapon
	h.shooter = b.shooter if is_instance_valid(b.shooter) else null
	h.collider = collider
	h.surface = SurfaceLibrary.shared().for_collider(collider)
	h.point = point
	h.normal = normal
	h.direction = dir
	h.speed_in = b.vel.length()
	h.speed_out = sqrt(2.0 * energy_out / b.bd.mass_kg)
	h.energy_in = energy_in
	h.energy_out = energy_out
	h.distance = b.travelled
	h.result = result
	var d: DamageInfo = DamageInfo.new()
	d.type = DamageInfo.Type.BALLISTIC
	d.amount = b.weapon.damage_for(maxf(energy_in - energy_out, 0.0))
	d.penetration = energy_in
	d.impulse = b.bd.mass_kg * (h.speed_in - h.speed_out) * b.weapon.impulse_scale
	var node: Node = collider as Node
	if node and node.has_meta(&"zone"):
		var zone: StringName = node.get_meta(&"zone")
		d.zone = zone
		if zone == &"head" or zone == &"neck":
			d.flags |= DamageInfo.Flags.HEADSHOT
	d.point = point
	d.normal = normal
	d.source = h.shooter
	h.damage = d
	return h
