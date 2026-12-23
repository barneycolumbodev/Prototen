class_name FuelFire
extends Node3D
## Burning fuel in the world (the flamethrower, docs/design.md §4.18). One
## node under the scene root (`FuelFire.get_for(node)`), hard caps on all of
## it: gobs in the air, pools, coated targets. FuelFx draws it.
##
## - Gobs fly an arc, one ray each a tick. On a man they coat him; glancing a
##   wall they skid on (fuel banked round a corner); square on, they splash.
## - Pools: where gobs land. Gobs near a pool feed it. Lit, it burns whoever
##   stands in it, and men who aren't on fire yet won't walk into it (`steer`).
##   Unlit, it lies there until something lights it: a lit gob, a burning man,
##   a grenade, plasma, a Dragon's Breath ember. The fire then runs from pool
##   to pool at `FuelData.front_speed`.
## - Coats: fuel on people. Lit, it is what they burn with; unlit, one spark
##   (their own muzzle flash will do) sets off all of it at once.

const MAX_GOBS: int = 64
const MAX_POOLS: int = 40
const MAX_COATS: int = 16
## Slow work (pools, coats, spreading) runs this often, game seconds.
const TICK: float = 0.1

class Gob:
	extends RefCounted
	var live: bool = false
	var lit: bool = false
	var pos: Vector3
	var vel: Vector3
	var age: float = 0.0
	var skids: int = 0
	var tick: int = 0
	var shooter: Node
	var weapon: WeaponData
	var fx: PackedInt64Array = PackedInt64Array()

class Pool:
	extends RefCounted
	var live: bool = false
	var lit: bool = false
	var at: Vector3
	var normal: Vector3
	## Burning seconds left (lit), or held (unlit).
	var fuel: float = 0.0
	var radius: float = 0.5
	## Unlit: seconds until it has dried. Lit: seconds it has burned.
	var wet: float = 0.0
	var burned: float = 0.0
	var shooter: Node
	var weapon: WeaponData
	## Which quads and which stain are its own (FuelFx), and since when.
	var index: int = 0
	var fx: int = -1
	var drawn: float = 0.0

class Coat:
	extends RefCounted
	var who: Node3D
	## 0..1: how soaked. `lit`: it burns.
	var soak: float = 0.0
	var lit: bool = false
	var after: float = 0.0
	var owed: float = 0.0
	var drip: float = 0.0
	var shooter: Node
	var weapon: WeaponData

static var _instance: FuelFire


static func get_for(from: Node) -> FuelFire:
	if _instance == null or not is_instance_valid(_instance) or not _instance.is_inside_tree():
		_instance = FuelFire.new()
		_instance.name = "FuelFire"
		from.get_tree().root.add_child(_instance)
	return _instance


## The one in the tree, or null (nothing has been sprayed yet).
static func current() -> FuelFire:
	return _instance if _instance != null and is_instance_valid(_instance) and _instance.is_inside_tree() else null


var fx: FuelFx
var gobs: Array[Gob] = []
var pools: Array[Pool] = []
var coats: Dictionary[int, Coat] = {}
## For tests and the overlay.
var sprayed: int = 0
var ignitions: int = 0
var skids: int = 0
var _next_gob: int = 0
var _next_pool: int = 0
var _tick: float = 0.0
var _live_gobs: int = 0
var _lit_pools: int = 0
var _live_pools: int = 0
var _props: Dictionary[int, float] = {}
var _bodies: Array[Node3D] = []
var _bodies_at: PackedVector3Array = PackedVector3Array()
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _fd: FuelData
var _roar: AudioStreamPlayer3D
var _splash_cd: float = 0.0


func _ready() -> void:
	process_physics_priority = 20
	for i: int in MAX_GOBS:
		gobs.append(Gob.new())
	for i: int in MAX_POOLS:
		var p: Pool = Pool.new()
		p.index = i
		pools.append(p)
	fx = FuelFx.new()
	fx.name = "FuelFx"
	add_child(fx)
	_roar = AudioStreamPlayer3D.new()
	_roar.bus = &"World" if AudioServer.get_bus_index(&"World") >= 0 else &"SFX"
	_roar.unit_size = 7.0
	_roar.max_distance = 45.0
	add_child(_roar)
	get_tree().scene_changed.connect(clear)
	EventBus.heat.connect(light_at)
	EventBus.shot_fired.connect(_on_shot_fired)


func clear() -> void:
	for g: Gob in gobs:
		g.live = false
	for p: Pool in pools:
		p.live = false
		p.lit = false
	coats.clear()
	_props.clear()
	_bodies.clear()
	_live_gobs = 0
	_lit_pools = 0
	_live_pools = 0
	_roar.stop()
	fx.clear()


func live_gobs() -> int:
	return _live_gobs


func lit_pools() -> int:
	return _lit_pools


func wet_pools() -> int:
	return _live_pools - _lit_pools


func soak_of(who: Node) -> float:
	var c: Coat = coats.get(who.get_instance_id())
	return c.soak if c else 0.0


# ------------------------------------------------------------------ the stream

## One gob of fuel out of the nozzle. `from`: where it is flown from (the
## eye side of a wall the muzzle pokes through); `nozzle`: where it is drawn from.
func spray(weapon: WeaponData, from: Vector3, nozzle: Vector3, velocity: Vector3, lit: bool, shooter: Node) -> void:
	_fd = weapon.fuel
	var g: Gob = gobs[_next_gob]
	_next_gob = (_next_gob + 1) % MAX_GOBS
	g.live = true
	g.lit = lit
	g.pos = from
	g.vel = velocity
	g.age = 0.0
	g.skids = 0
	g.tick = _next_gob
	g.shooter = shooter
	g.weapon = weapon
	g.fx = fx.stream(nozzle, g.vel, _fd, lit, weapon.fire_interval)
	sprayed += 1
	_live_gobs += 1


func _physics_process(delta: float) -> void:
	_splash_cd -= delta
	if _live_gobs > 0:
		_step_gobs(delta)
	_tick += delta
	if _tick < TICK:
		return
	var dt: float = _tick
	_tick = 0.0
	if _live_pools == 0 and coats.is_empty():
		if _roar.playing:
			_roar.stop()
		if not _bodies.is_empty() and _live_gobs == 0:
			_bodies.clear()
		return
	_gather()
	_tick_pools(dt)
	_tick_coats(dt)
	_mix_roar(dt)


func _gather() -> void:
	_bodies.clear()
	_bodies_at.clear()
	for n: Node in get_tree().get_nodes_in_group(&"triad"):
		var e: Enemy = n as Enemy
		if e and e.alive and not e.held:
			_bodies.append(e)
			_bodies_at.append(e.body.chest_position())
	for n: Node in get_tree().get_nodes_in_group(&"dogs"):
		var d: AttackDog = n as AttackDog
		if d and d.alive:
			_bodies.append(d)
			_bodies_at.append(d.chest_position())


func _step_gobs(delta: float) -> void:
	_live_gobs = 0
	var space: PhysicsDirectSpaceState3D = null
	var fresh: bool = false
	for g: Gob in gobs:
		if not g.live:
			continue
		if space == null:
			space = get_world_3d().direct_space_state
		_live_gobs += 1
		g.age += delta
		g.tick += 1
		if g.age > g.weapon.fuel.lifetime:
			_end_gob(g)
			continue
		var fd: FuelData = g.weapon.fuel
		g.vel.y -= fd.gravity * delta
		g.vel *= 1.0 - fd.drag * delta
		var to: Vector3 = g.pos + g.vel * delta
		var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(g.pos, to, Ballistics.BULLET_MASK & ~Ballistics.LAYER_DEBRIS)
		if g.shooter is CollisionObject3D:
			q.exclude = [(g.shooter as CollisionObject3D).get_rid()]
		var res: Dictionary = space.intersect_ray(q)
		if not res.is_empty():
			_land(g, res)
			continue
		g.pos = to
		if g.tick % 2 == 0 and g.age > 0.02:
			if not fresh:
				_gather()
				fresh = true
			for i: int in _bodies.size():
				if _bodies_at[i].distance_squared_to(to) < fd.reach * fd.reach:
					_drench(g, _bodies[i], null, to)
					_end_gob(g)
					break


func _end_gob(g: Gob) -> void:
	g.live = false
	fx.cut(g.fx)


func _land(g: Gob, res: Dictionary) -> void:
	var at: Vector3 = res["position"]
	var n: Vector3 = res["normal"]
	var what: Object = res["collider"]
	var fd: FuelData = g.weapon.fuel
	var part: HitboxPart = what as HitboxPart
	if part:
		_drench(g, part.target as Node3D, part, at)
		_end_gob(g)
		return
	if what is Enemy or what is AttackDog or what is HunterKiller:
		_drench(g, what as Node3D, null, at)
		_end_gob(g)
		return
	if what.has_method(&"on_ballistic_hit"):
		_press(g, what, at, n)
	var dir: Vector3 = g.vel.normalized()
	var glance: float = rad_to_deg(asin(clampf(-dir.dot(n), 0.0, 1.0)))
	fx.splash(at, n, g.vel, g.lit, fd)
	if g.lit and _splash_cd <= 0.0:
		_splash_cd = 0.16
		Sfx.play_at(&"flamethrower_splash", at, -7.0, 0.12)
	_pool(at, n, fd.pool_per_gob * (0.6 if glance < fd.skid_angle_deg else 1.0), g.lit, g.shooter, g.weapon)
	if glance < fd.skid_angle_deg and g.skids < 2 and g.vel.length() > 9.0:
		# Skids on along the wall, a little off it, weaker each time.
		g.skids += 1
		skids += 1
		g.pos = at + n * 0.05
		g.vel = (g.vel.slide(n) + n * 0.9) * fd.skid_keep
		fx.cut(g.fx)
		g.fx = fx.stream(g.pos, g.vel, fd, g.lit, g.weapon.fire_interval, false)
		return
	_end_gob(g)
	if n.y < 0.5:
		# Off a wall or a ceiling the rest runs down onto whatever is below.
		var down: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(at + n * 0.3, at + n * 0.3 + Vector3.DOWN * 4.0, Ballistics.LAYER_WORLD)
		var floor_hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(down)
		if floor_hit.is_empty():
			return
		var below: Vector3 = floor_hit["position"]
		var below_n: Vector3 = floor_hit["normal"]
		if below_n.y > 0.5:
			_pool(below, below_n, fd.pool_per_gob * 0.6, g.lit, g.shooter, g.weapon)


## Things that take bullets (glass, steel plates, props) feel the jet a few times a second.
func _press(g: Gob, what: Object, at: Vector3, n: Vector3) -> void:
	var id: int = what.get_instance_id()
	var last: float = _props.get(id, -1.0)
	if fx.now - last < 0.25 and last >= 0.0:
		return
	if _props.size() > 24:
		_props.clear()
	_props[id] = fx.now
	what.call(&"on_ballistic_hit", _hit(g.weapon, g.shooter, what, at, n, g.vel.normalized(), g.weapon.fuel.contact_damage * 5.0, 6.0))


# ------------------------------------------------------------------ people

func _drench(g: Gob, who: Node3D, part: HitboxPart, at: Vector3) -> void:
	if who == null:
		return
	var fd: FuelData = g.weapon.fuel
	fx.splash(at, -g.vel.normalized(), g.vel * 0.3, g.lit, fd)
	coat(who, fd.soak_per_gob, g.lit, g.weapon, g.shooter, g.vel.normalized(), part, at)


## Puts fuel on `who`. `lit`: it's burning (or he already is), and it lights all he has on him.
func coat(who: Node3D, amount: float, lit: bool, weapon: WeaponData, shooter: Node, dir: Vector3,
		part: HitboxPart = null, at: Vector3 = Vector3.INF) -> void:
	var fd: FuelData = weapon.fuel
	var id: int = who.get_instance_id()
	var c: Coat = coats.get(id)
	if c == null:
		if coats.size() >= MAX_COATS:
			return
		c = Coat.new()
		c.who = who
		coats[id] = c
	c.shooter = shooter
	c.weapon = weapon
	var was_lit: bool = c.lit
	c.soak = minf(c.soak + amount, 1.0)
	var e: Enemy = who as Enemy
	if e:
		var on: HitboxPart = part if part else e.parts.get(&"chest")
		var hit: BallisticHit = _hit(weapon, shooter, on, at if at.is_finite() else e.body.chest_position(),
				-dir, dir, fd.contact_damage, 1.5)
		if lit or was_lit or e.is_burning():
			c.lit = true
			c.after = 5.0
			e.on_burning_fuel(hit, c.soak, amount / maxf(fd.soak_per_gob, 0.01), not was_lit, fd)
		else:
			e.on_fuel(hit, c.soak)
		return
	c.lit = c.lit or lit
	c.after = 4.0
	if not c.lit:
		return
	# Dogs and machines: damage builds up and lands a few times a second.
	c.owed += (fd.dog_damage if who is AttackDog else fd.machine_damage) * amount / maxf(fd.soak_per_gob, 0.01)


## A soaked man goes up: his own muzzle flash, a burning friend, a splinter.
func light(who: Node3D, dir: Vector3 = Vector3.UP) -> void:
	var c: Coat = coats.get(who.get_instance_id())
	if c == null or c.lit or c.soak <= 0.02:
		return
	ignitions += 1
	coat(who, 0.0, true, c.weapon, c.shooter, dir)


func _on_shot_fired(shooter: Node, _origin: Vector3, _dir: Vector3) -> void:
	if coats.is_empty() or shooter == null:
		return
	var c: Coat = coats.get(shooter.get_instance_id())
	if c and not c.lit and shooter is Enemy and _rng.randf() < c.soak * c.weapon.fuel.self_ignite:
		light(shooter as Node3D)


func _tick_coats(dt: float) -> void:
	for id: int in coats.keys():
		var c: Coat = coats[id]
		if not is_instance_valid(c.who) or not c.who.is_inside_tree():
			coats.erase(id)
			continue
		var fd: FuelData = c.weapon.fuel
		var e: Enemy = c.who as Enemy
		var d: AttackDog = c.who as AttackDog
		var alive: bool = e.alive if e else (d.alive if d else true)
		var at: Vector3 = e.body.chest_position() if e else (d.chest_position() if d else c.who.global_position + Vector3.UP * 1.2)
		if not c.lit:
			c.soak = maxf(0.0, c.soak - fd.soak_drain * dt)
			if not alive or c.soak <= 0.0:
				coats.erase(id)
				if e:
					e.body.set_char(e.charred)
			elif e and e.is_burning():
				light(e)
			continue
		if e == null and alive and c.owed > 0.0:
			_burn_other(c, at)
		if e and alive and not e.is_burning():
			coats.erase(id)
			continue
		if not alive or e == null:
			c.after -= dt
			c.soak = maxf(0.0, c.soak - dt * 0.2)
			if c.after <= 0.0:
				coats.erase(id)
				continue
		var vel: Vector3 = (c.who as CharacterBody3D).velocity if alive and c.who is CharacterBody3D else Vector3.ZERO
		fx.body_flames(at, vel, maxf(c.soak, 0.35), 0.55 if d else (1.0 if alive else 0.8))
		light_at(at + Vector3.DOWN * 0.7, 0.7)
		# He runs, and what drips off him burns where it falls.
		c.drip -= dt
		if c.drip <= 0.0 and c.soak > 0.45 and vel.length() > 1.0:
			c.drip = 0.45
			_drip(c.who.global_position, c)


func _drip(from: Vector3, c: Coat) -> void:
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from + Vector3.UP * 0.5, from + Vector3.DOWN * 0.6, Ballistics.LAYER_WORLD)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		var at: Vector3 = hit["position"]
		var n: Vector3 = hit["normal"]
		_pool(at, n, 1.2, true, c.shooter, c.weapon)


func _burn_other(c: Coat, at: Vector3) -> void:
	var dir: Vector3 = Vector3.FORWARD
	var from: Node3D = c.shooter as Node3D
	if from and is_instance_valid(from):
		dir = (at - from.global_position).normalized()
	var amount: float = c.owed
	c.owed = 0.0
	var dog: AttackDog = c.who as AttackDog
	if dog:
		dog.strike(amount, Vector3.ZERO, c.shooter, DamageInfo.Type.FIRE)
		c.owed = 1.4 if dog.alive else 0.0      # it goes on burning
		return
	var hk: HunterKiller = c.who as HunterKiller
	if hk and is_instance_valid(hk.chest):
		hk.on_part_hit(hk.chest, _hit(c.weapon, c.shooter, hk.chest, at, -dir, dir, amount, 2.0))


# ------------------------------------------------------------------ pools

func _pool(at: Vector3, n: Vector3, seconds: float, lit: bool, shooter: Node, weapon: WeaponData) -> void:
	var fd: FuelData = weapon.fuel
	_fd = fd
	var ground: bool = n.y > 0.5
	if not ground:
		seconds *= fd.wall_share
	var free: Pool = null
	for p: Pool in pools:
		if not p.live:
			if free == null:
				free = p
			continue
		if p.normal.dot(n) > 0.8 and p.at.distance_squared_to(at) < fd.pool_merge * fd.pool_merge:
			p.fuel = minf(p.fuel + seconds, fd.pool_max)
			p.wet = fd.wet_time
			_size(p, fd)
			if lit and not p.lit:
				_light_pool(p)
			elif p.lit:
				fx.feed_pool(p)
			else:
				fx.draw_pool(p)
			return
	if free == null:
		free = pools[_next_pool]
		_next_pool = (_next_pool + 1) % MAX_POOLS
		fx.drop_pool(free)
		if free.lit:
			_lit_pools -= 1
		_live_pools -= 1
	free.live = true
	free.lit = false
	free.at = at
	free.normal = n
	free.fuel = seconds
	free.wet = fd.wet_time
	free.burned = 0.0
	free.shooter = shooter
	free.weapon = weapon
	free.fx = -1
	_live_pools += 1
	_size(free, fd)
	if lit:
		_light_pool(free)
	else:
		fx.draw_pool(free)


func _size(p: Pool, fd: FuelData) -> void:
	p.radius = lerpf(fd.pool_radius.x, fd.pool_radius.y, sqrt(clampf(p.fuel / fd.pool_max, 0.0, 1.0)))
	if p.normal.y <= 0.5:
		p.radius *= 0.7


func _light_pool(p: Pool) -> void:
	if p.lit:
		return
	p.lit = true
	p.burned = 0.0
	_lit_pools += 1
	fx.light_pool(p)


## Fire at `at`: lights unlit fuel (pools and soaked men) within `radius`.
func light_at(at: Vector3, radius: float) -> void:
	if wet_pools() > 0:
		for p: Pool in pools:
			if p.live and not p.lit and p.at.distance_to(at) < radius + p.radius:
				ignitions += 1
				_light_pool(p)
				Sfx.play_at(&"flamethrower_whoosh", p.at, -2.0, 0.08)
	for id: int in coats.keys():
		var c: Coat = coats[id]
		if not c.lit and is_instance_valid(c.who) and (c.who.global_position + Vector3.UP).distance_to(at) < radius + 1.0:
			light(c.who)


func _tick_pools(dt: float) -> void:
	var player: Player = get_tree().get_first_node_in_group(&"player") as Player
	var player_in: float = 0.0
	if wet_pools() > 0:
		# Anyone already burning (a Dragon's Breath hit, the Flamer) lights what he runs through.
		for who: Node3D in _bodies:
			if who is Enemy and (who as Enemy).is_burning():
				light_at(who.global_position, 0.3)
	for i: int in MAX_POOLS:
		var p: Pool = pools[i]
		if not p.live:
			continue
		var fd: FuelData = p.weapon.fuel
		if not p.lit:
			p.wet -= dt
			if p.wet <= 0.0:
				p.live = false
				_live_pools -= 1
				fx.drop_pool(p)
			continue
		p.burned += dt
		p.fuel -= dt
		if p.fuel <= 0.0:
			p.live = false
			p.lit = false
			_live_pools -= 1
			_lit_pools -= 1
			fx.drop_pool(p)
			continue
		# The flame front: neighbours catch once it has had time to get there.
		if wet_pools() > 0:
			for q: Pool in pools:
				if q.live and not q.lit:
					var gap: float = q.at.distance_to(p.at)
					if gap < p.radius + q.radius + 0.7 and p.burned * fd.front_speed >= gap:
						ignitions += 1
						_light_pool(q)
		for b: int in _bodies.size():
			var who: Node3D = _bodies[b]
			if is_instance_valid(who) and _inside(p, who.global_position, 0.25):
				# He takes on a little fuel and burns with it.
				var e: Enemy = who as Enemy
				if e and not e.alive:
					continue
				coat(who, fd.soak_per_gob * 2.5 * dt, true, p.weapon, p.shooter, Vector3.UP)
				if e and e.alive:
					e.scorch(fd.pool_dps * dt * (fd.boss_scale if e.boss else 1.0))
		if player and _inside(p, player.global_position, 0.1):
			player_in = maxf(player_in, fd.pool_player_dps)
	if player_in > 0.0 and _fd:
		player.on_fire_hit(null, player_in * dt, Vector3.UP, _fd.player_burn_time, _fd.player_burn_dps)


static func _inside(p: Pool, at: Vector3, more: float) -> bool:
	var r: float = p.radius + more
	if p.normal.y > 0.5:
		return absf(at.y - p.at.y) < 1.0 and Vector2(at.x - p.at.x, at.z - p.at.z).length_squared() < r * r
	return at.y < p.at.y + 0.6 and at.y > p.at.y - 2.0 and Vector2(at.x - p.at.x, at.z - p.at.z).length_squared() < r * r * 0.5


## Nobody walks into a fire he can see: takes the part of `want` that goes
## into the flames out of it and turns it along their edge. Free when nothing burns.
static func steer(at: Vector3, want: Vector3) -> Vector3:
	var f: FuelFire = current()
	if f == null or f._lit_pools == 0 or f._fd == null:
		return want
	var out: Vector3 = want
	for p: Pool in f.pools:
		if not p.lit or p.normal.y <= 0.5 or absf(at.y - p.at.y) > 1.5:
			continue
		var away: Vector3 = Vector3(at.x - p.at.x, 0.0, at.z - p.at.z)
		var gap: float = away.length() - p.radius
		if gap > f._fd.fear or away.length_squared() < 0.0001:
			continue
		var n: Vector3 = away.normalized()
		if gap < 0.15:
			out += n * maxf(want.length(), 2.5)       # he's in it: out
			continue
		var into: float = -out.dot(n)
		if into > 0.0:
			var side: Vector3 = Vector3(-n.z, 0.0, n.x)
			if side.dot(out) < 0.0:
				side = -side
			out += n * into + side * into * 0.6
	return out.limit_length(maxf(want.length(), 2.5))


## Fire between `a` and `b` (tests, and men picking a way).
func burning_between(a: Vector3, b: Vector3) -> bool:
	for p: Pool in pools:
		if p.lit and Geometry3D.get_closest_point_to_segment(p.at, a, b).distance_to(p.at) < p.radius:
			return true
	return false


## One voice for every pool: it sits at the nearest fire, louder with more of it.
func _mix_roar(_dt: float) -> void:
	if _lit_pools == 0:
		if _roar.playing:
			_roar.stop()
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	var best: Pool = null
	var near: float = INF
	for p: Pool in pools:
		if p.lit:
			var d: float = p.at.distance_squared_to(cam.global_position)
			if d < near:
				near = d
				best = p
	_roar.global_position = best.at + Vector3.UP * 0.4
	_roar.volume_db = -11.0 + 6.0 * clampf(_lit_pools / 12.0, 0.0, 1.0)
	_roar.pitch_scale = clampf(Engine.time_scale, 0.4, 1.0)
	if not _roar.playing:
		var takes: Array = Sfx.bank(&"flamethrower_pool")
		if not takes.is_empty():
			var take: AudioStream = takes[0]
			_roar.stream = FuelHose.looped(take)
			_roar.play(_rng.randf() * 3.0)


static func _hit(weapon: WeaponData, shooter: Node, what: Object, at: Vector3, n: Vector3, dir: Vector3, amount: float, impulse: float) -> BallisticHit:
	var h: BallisticHit = BallisticHit.new()
	h.weapon = weapon
	h.shooter = shooter
	h.collider = what
	h.point = at
	h.normal = n
	h.direction = dir
	h.speed_in = weapon.fuel.speed
	h.energy_in = amount * 8.0
	h.result = BallisticHit.Result.STOPPED
	var d: DamageInfo = DamageInfo.new()
	d.type = DamageInfo.Type.FIRE
	d.amount = amount
	d.impulse = impulse
	d.point = at
	d.normal = n
	d.source = shooter
	d.zone = &"chest"
	h.damage = d
	return h
