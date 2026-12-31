class_name RollingSpawner
extends Node
## Rolling enemy spawns for open maps (owner, 2026-11-04). Starts with
## `config.start_count` triad members; whenever fewer than `config.low_water`
## are still fighting (the dead, surrendered and crawling don't count),
## `config.batch` more come in. Each one appears at a spawn point the player
## can't see (line of sight from the camera blocked at chest and head
## height), not too close, preferably behind the player, and knows roughly
## where the player is. Dying restarts the round.
##
## The level sets `level`, `player`, `spawn_points` and `cover_regions`
## ([origin, half_extent] pairs for Squad.build_cover) before `start()`.
## Named "WaveMode" in the scene so the pause menu's toggle works on it.

signal spawned(e: Enemy)
signal dog_spawned(d: AttackDog)
signal hunter_spawned(robot: HunterKiller)

var config: RollingSpawnConfig
var level: Node3D
var player: Player
var spawn_points: Array[Vector3] = []
var cover_regions: Array = []
var squad: Squad
var running: bool = false
var kills: int = 0
var spawned_total: int = 0
var enemies: Array[Enemy] = []
## Attack dogs (docs/design.md §8.8b) aren't men: kept apart, counted with them.
var dogs: Array[AttackDog] = []
var hunter: HunterKiller
## Lets the HK-50 Ravager in when you're being buried (docs/design.md §8.8l).
var resort := LastResort.new()
var _next_hunter: int
var _hunter_role: String
var _turn := HunterKiller.AIR_ROLE
var _roster: SandboxRoster
## Arrivals between two machines on a map that sends none of its own, when the
## player has picked some to come among its men (Spin Cycle).
const PICKED_ROBOT_GAP: int = 12
## Most dead dogs left lying about (oldest go first).
const MAX_DOG_BODIES: int = 4
## One draw for every man's contact shadow.
var blobs: BlobShadows = BlobShadows.new()

var _configs: Dictionary[String, EnemyConfig] = {}
var _queue: int = 0
var _timer: float = 0.0
var _restart: float = -1.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _recent: Array[int] = []
## Looks picked ahead per role, their meshes building in the background
## (TriadMeshBaker), so a spawn costs no merge on the main thread.
var _looks: Dictionary[String, Array] = {}
## A body per role, for the first look in `_looks`, being built or ready.
var _reserve: Dictionary[String, EnemyBody] = {}
## The resource cache uses weak references. Retain the warm model between
## spawns, including when the last dog dies, only for this map.
var _dog_scene: PackedScene
var _stock_pending: bool = false
const LOOKS_AHEAD: int = 2
## Men left to place in the pack being spawned, and where it came in
## (INF: the next man starts a new pack, away from the others).
var _pack_left: int = 0
var _pack_anchor: Vector3 = Vector3.INF
var _emitted_kills: int = -1
var _emitted_left: int = -1


func _ready() -> void:
	_rng.randomize()
	add_child(blobs)
	resort.name = "LastResort"
	resort.spawner = self
	add_child(resort)
	EventBus.player_died.connect(_on_player_died)


## The same arrivals every time (BenchFight).
func use_seed(value: int) -> void:
	_rng.seed = value


func start() -> void:
	if running:
		return
	_roster = null if BenchFight.wanted_on(level.scene_file_path) else Settings.sandbox_roster
	if _roster and _roster.roles.is_empty():
		return
	running = true
	_build_squad()
	kills = 0
	spawned_total = 0
	_next_hunter = 1
	_hunter_role = HunterKiller.AIR_ROLE
	_emitted_kills = -1
	_emitted_left = -1
	_queue = config.start_count
	# The first wave: enough of each role in the oven for the opening spawns.
	var roles: Array[String] = config.men()
	if _roster:
		if _roster.regular.is_empty():
			_queue = int(not _roster.bosses.is_empty()) + int(not _roster.robots.is_empty())
		roles = _roster.regular.duplicate()
		roles.erase(AttackDog.ROLE)
		if "mg42_gunner" in roles:
			roles.append("mg42_loader")
		roles.append_array(_roster.bosses)
	resort.asked_for = _roster != null and HunterKiller.RAVAGER_ROLE in _roster.robots
	if resort.asked_for and not _roster.regular.is_empty():
		# Even picked by hand it waits until you're losing.
		_roster = SandboxRoster.new(_roster.roles)
		_roster.robots.erase(HunterKiller.RAVAGER_ROLE)
	resort.set_physics_process(_roster == null or resort.asked_for)
	resort.begin()
	AttackDog.prefetch()
	_warm_up(roles)
	for role: String in roles:
		_fill_looks(role, LOOKS_AHEAD + (config.start_count if role == "gunman" else 1))
	VoiceBank.preload_all()
	_timer = 0.5
	_emit()


## Whatever a loading screen hasn't prepared for these roles yet.
func _warm_up(roles: Array[String]) -> void:
	var configs: Array[EnemyConfig] = []
	for role: String in roles:
		configs.append(enemy_config(role))
	RoleWarmup.run(configs)
	_dog_scene = RoleWarmup.dog()


## The squad every spawn joins, with cover sampled over `cover_regions`.
func _build_squad() -> void:
	squad = Squad.new()
	squad.name = "Squad"
	add_child(squad)
	squad.set_player(player)
	# They come to him: lookouts, pin and flank (docs/design.md §5.6a).
	squad.enable_hunt()
	squad.relocate = _relocate
	var first: bool = true
	for region: Array in cover_regions:
		var origin: Vector3 = region[0]
		var half: float = region[1]
		squad.build_cover(origin, half, level.get_world_3d(), not first)
		first = false


func stop() -> void:
	running = false
	_clear_reserve()
	_looks.clear()
	_pack_left = 0
	_emitted_kills = -1
	_emitted_left = -1
	for e: Enemy in enemies:
		if is_instance_valid(e):
			e.queue_free()
	enemies.clear()
	for d: AttackDog in dogs:
		if is_instance_valid(d):
			d.queue_free()
	dogs.clear()
	if is_instance_valid(hunter):
		hunter.end_hack()
		hunter.queue_free()
	hunter = null
	if is_inside_tree():
		for n: Node in get_tree().get_nodes_in_group(&"mg_emplacements"):
			if is_instance_valid(n):
				n.queue_free()
	_queue = 0
	if squad:
		squad.queue_free()
		squad = null
	EventBus.wave_changed.emit(0, 0)


func toggle() -> void:
	if running:
		stop()
	else:
		start()


func fighting() -> int:
	return (squad.fighting_count() if squad else 0) + dogs_alive() + int(_hunter_alive() and not hunter.hacked)


func alive() -> int:
	var n: int = dogs_alive() + int(_hunter_alive())
	for e: Enemy in enemies:
		if is_instance_valid(e) and e.alive:
			n += 1
	return n


func _hunter_alive() -> bool:
	return is_instance_valid(hunter) and hunter.alive


func dogs_alive() -> int:
	var n: int = 0
	for d: AttackDog in dogs:
		if is_instance_valid(d) and d.alive:
			n += 1
	return n


## The rule: below `low_water` fighters and nothing already on its way → send a batch.
static func wants_batch(fighting_now: int, queued: int, cfg: RollingSpawnConfig) -> bool:
	return queued == 0 and fighting_now < cfg.low_water


func _process(delta: float) -> void:
	if _restart >= 0.0:
		_restart -= delta
		if _restart < 0.0:
			_restart = -1.0
			player.respawn()
			if running:
				stop()
				start()
		return
	if not running:
		return
	var fighters: int = fighting()
	if _roster and _roster.regular.is_empty():
		# With no escorts there is only one living slot of each kind.
		_queue = int(_boss_due()) + int(_robot_due())
	elif wants_batch(fighters, _queue, config):
		_queue = config.batch
		_pack_left = 0  # a batch is a pack of its own
		_timer = minf(_timer, 0.8)
	if _queue > 0:
		_timer -= delta
		if _timer <= 0.0 and alive() < config.max_alive:
			var role := _next_role()
			var tall := role in HunterKiller.ROLES
			var i := pick_spawn(true, tall) if not role.is_empty() else -1
			if i < 0 and tall:
				role = _regular_role()
				if not role.is_empty():
					i = pick_spawn()
			if i >= 0:
				if not _roster and role == "mg42_gunner" and (_queue < 2 or alive() + 2 > config.max_alive):
					role = "gunman"
				_spawn_role(role, spawn_points[i])
				fighters = fighting()
				_queue -= 2 if role == "mg42_gunner" else 1
				_timer = config.spawn_gap
			elif role.is_empty() and _queue == 1 and _roster and not _roster.regular.is_empty():
				_queue = 0  # a team cannot fill the last place on its own
			else:
				_timer = 0.3  # nowhere hidden right now: try again shortly
	_stock_up()
	_emit(fighters)


func _next_role() -> String:
	if spawned_total == 0:
		var opener := config.opening_role(_rng.randf())
		if not _roster or (opener in _roster.regular and opener != "mg42_gunner"):
			return opener
	if _roster:
		if _boss_due():
			return _roster.bosses[_rng.randi_range(0, _roster.bosses.size() - 1)]
		if _robot_due():
			if _hunter_role not in _roster.robots:
				return _roster.robots[_rng.randi_range(0, _roster.robots.size() - 1)]
			return _hunter_role
		return _regular_role()
	if _next_is_hunter():
		return _hunter_role
	return _regular_role()


func _regular_role() -> String:
	if not _roster:
		return config.pick_role(_rng.randf())
	return config.pick_allowed(_roster.regular, _rng, _queue >= 2 and alive() + 2 <= config.max_alive)


func _boss_due() -> bool:
	return not _roster.bosses.is_empty() and not get_tree().has_group(&"boss") and not get_tree().has_group(&"boss_cinematic")


func _robot_due() -> bool:
	if _roster.robots.is_empty():
		return false
	if _roster.regular.is_empty():
		return not _hunter_alive() and _navigation_ready()
	return _next_is_hunter()


func _emit(fighters: int = -1) -> void:
	var left: int = (fighting() if fighters < 0 else fighters) + _queue
	if kills == _emitted_kills and left == _emitted_left:
		return
	_emitted_kills = kills
	_emitted_left = left
	EventBus.score_changed.emit(kills, left)


## Index of the best hidden spawn point, or -1. `for_pack`: a new pack
## comes in away from the men already up; the rest of a pack next to its
## first man (owner, 2026-11-21: spawns further apart, no massing).
func pick_spawn(for_pack: bool = true, tall: bool = false) -> int:
	var cam: Camera3D = player.camera()
	var eye: Vector3 = cam.global_position
	var fwd: Vector3 = -cam.global_basis.z
	var space: PhysicsDirectSpaceState3D = level.get_world_3d().direct_space_state
	var best: Array[int] = []
	var scores: Array[float] = []
	for i: int in spawn_points.size():
		var p: Vector3 = spawn_points[i]
		var d: float = p.distance_to(player.global_position)
		if d < config.min_distance:
			continue
		if _occupied(p):
			continue
		if sees(space, eye, p):
			continue
		if tall and not _hunter_fits(space, eye, p):
			continue
		var to: Vector3 = (p - eye).normalized()
		var behind: float = 1.0 - clampf(fwd.dot(to), -1.0, 1.0)  # 0 ahead .. 2 behind
		var band: float = 0.0 if d >= config.preferred_min and d <= config.preferred_max else minf(absf(d - clampf(d, config.preferred_min, config.preferred_max)) / 10.0, 1.5)
		var score: float = behind - band - (0.8 if i in _recent else 0.0) + _rng.randf() * 0.6
		if for_pack:
			if _pack_left <= 0 or _pack_anchor == Vector3.INF:
				score -= 1.6 * clampf(1.0 - _nearest_man(p) / 18.0, 0.0, 1.0)
			else:
				score += 1.2 * clampf(1.0 - p.distance_to(_pack_anchor) / 15.0, 0.0, 1.0)
		best.append(i)
		scores.append(score + _spawn_bias(p))
	if best.is_empty():
		return -1
	var top: int = 0
	for k: int in scores.size():
		if scores[k] > scores[top]:
			top = k
	var pick: int = best[top]
	_recent.append(pick)
	if _recent.size() > 4:
		_recent.pop_front()
	return pick


## Arrivals between two machines.
func _hunter_gap() -> int:
	if config.hunter_interval == 0 and _roster and not _roster.robots.is_empty():
		return PICKED_ROBOT_GAP
	return config.hunter_interval


func _next_is_hunter() -> bool:
	return _hunter_gap() > 0 and spawned_total >= _next_hunter and not _hunter_alive() and _navigation_ready()


func _navigation_ready() -> bool:
	# The async navigation bake can still be moving disconnected starts
	# onto walkable ground. Leave the Hunter due until its route is ready.
	return not (level is ChinatownMap) or (level as ChinatownMap).spawns_fixed >= 0


## The next machine: ground and air take turns, and now and then the heavy
## destroyer comes in between.
func _after(role: String) -> String:
	if role == HunterKiller.RAVAGER_ROLE:
		return _hunter_role  # it isn't one of the turns
	if role != HunterKiller.HEAVY_ROLE:
		_turn = HunterKiller.ROLE if role == HunterKiller.AIR_ROLE else HunterKiller.AIR_ROLE
		if _rng.randf() < config.heavy_chance:
			return HunterKiller.HEAVY_ROLE
	return _turn


func _hunter_fits(space: PhysicsDirectSpaceState3D, eye: Vector3, at: Vector3) -> bool:
	var head := at + Vector3.UP * 2.7
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP, head, Ballistics.LAYER_WORLD)).is_empty() \
			and not space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, head, Ballistics.LAYER_WORLD)).is_empty()


func _spawn_bias(_at: Vector3) -> float:
	return 0.0


func enemy_config(role: String) -> EnemyConfig:
	if not _configs.has(role):
		_configs[role] = load("res://data/enemies/%s.tres" % role) as EnemyConfig
	return _configs[role]


## Can the player's eye see a man standing at `p` (chest or head)?
static func sees(space: PhysicsDirectSpaceState3D, eye: Vector3, p: Vector3) -> bool:
	for h: float in [1.0, 1.65]:
		var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(eye, p + Vector3.UP * h, Ballistics.LAYER_WORLD)
		if space.intersect_ray(q).is_empty():
			return true
	return false


## Distance from `p` to the nearest living man.
func _nearest_man(p: Vector3) -> float:
	var best: float = INF
	for e: Enemy in enemies:
		if is_instance_valid(e) and e.alive:
			best = minf(best, e.global_position.distance_to(p))
	return best


func _occupied(p: Vector3) -> bool:
	if _hunter_alive() and hunter.global_position.distance_to(p) < 1.6:
		return true
	for e: Enemy in enemies:
		if is_instance_valid(e) and e.alive and e.global_position.distance_to(p) < 1.6:
			return true
	for d: AttackDog in dogs:
		if is_instance_valid(d) and d.alive and d.global_position.distance_to(p) < 1.6:
			return true
	return false


## A man of `role`, a dog, or a two-person MG42 team (Gunner + Ammo Bearer).
func _spawn_role(role: String, at: Vector3) -> void:
	if role in HunterKiller.ROLES:
		if is_instance_valid(hunter):
			hunter.queue_free()
		hunter = HunterKiller.spawn(level, squad, at + Vector3.UP * 0.05, role)
		_hunter_role = _after(role)
		_next_hunter = spawned_total + _hunter_gap()
		spawned_total += 1
		hunter.died.connect(func() -> void:
			kills += 1
			_emit())
		hunter_spawned.emit(hunter)
		return
	if role == AttackDog.ROLE:
		_spawn_dog(at)
		return
	var size: int = squad.hunt.pack_size if squad and squad.hunt else 3
	if role == "mg42_gunner":
		# Keep the 2-man heavy weapons crew together in one pack.
		if _pack_left < 2:
			if squad:
				squad.new_pack()
			_pack_left = maxi(size, 2)
			_pack_anchor = at
		_pack_left -= 2
		var g: Enemy = _spawn("mg42_gunner", at)
		var space: PhysicsDirectSpaceState3D = level.get_world_3d().direct_space_state
		var l_at: Vector3 = MgTeam.partner_offset(space, g.global_position, g._yaw)
		if sees(space, player.camera().global_position, l_at):
			l_at = at
		var l: Enemy = _spawn("mg42_loader", l_at)
		MgTeam.link(g, l)
		return
	if _pack_left <= 0:
		if squad:
			squad.new_pack()
		_pack_left = size
		_pack_anchor = at
	_pack_left -= 1
	_spawn(role, at)


## An attack dog: it knows where the operative is (by scent) and comes straight in.
func _spawn_dog(at: Vector3) -> AttackDog:
	var d: AttackDog = AttackDog.new()
	d.model_scene = _dog_scene
	d.player = player
	level.add_child(d)
	var jit: Vector3 = at + Vector3(_rng.randf_range(-0.3, 0.3), 0.0, _rng.randf_range(-0.3, 0.3))
	if sees(level.get_world_3d().direct_space_state, player.camera().global_position, jit):
		jit = at
	d.global_position = jit + Vector3(0, 0.05, 0)
	var to: Vector3 = player.global_position - d.global_position
	d.face(atan2(to.x, to.z))
	d.died.connect(func(_x: AttackDog) -> void:
		kills += 1
		_emit())
	dogs.append(d)
	blobs.track(d)
	spawned_total += 1
	_cleanup()
	dog_spawned.emit(d)
	return d


func _spawn(role: String, at: Vector3) -> Enemy:
	var e: Enemy = Enemy.new()
	_dress(e, role)
	squad.add(e)
	level.add_child(e)
	# A little jitter so repeat spawns don't stack, but never into view: at a
	# doorway or corner 0.3 m can be enough to step out from cover.
	var jit: Vector3 = at + Vector3(_rng.randf_range(-0.3, 0.3), 0.0, _rng.randf_range(-0.3, 0.3))
	if sees(level.get_world_3d().direct_space_state, player.camera().global_position, jit):
		jit = at
	e.global_position = jit + Vector3(0, 0.05, 0)
	var to: Vector3 = player.global_position - e.global_position
	e.face(atan2(to.x, to.z))
	e.awareness = config.arrival_awareness
	e.last_known = player.global_position + Vector3(_rng.randf_range(-4, 4), 0, _rng.randf_range(-4, 4))
	e._enter(Enemy.State.COMBAT if e.boss else Enemy.State.ALERT)
	blobs.track(e)
	e.died.connect(func(_x: Enemy) -> void:
		kills += 1
		_emit())
	enemies.append(e)
	spawned_total += 1
	_cleanup()
	spawned.emit(e)
	return e


## The next look for `role` (picked ahead), and another put in the oven.
## A stuck man (Squad.unstick): moved to a spawn point the player can't
## see, if he can't see the man where he is now either.
func _relocate(e: Enemy) -> bool:
	var space: PhysicsDirectSpaceState3D = level.get_world_3d().direct_space_state
	if sees(space, player.camera().global_position, e.global_position):
		return false
	var i: int = pick_spawn(false)
	if i < 0:
		return false
	e.global_position = spawn_points[i] + Vector3(0, 0.05, 0)
	e.reset_physics_interpolation()
	e.velocity = Vector3.ZERO
	e._stop()
	return true


## What `e` wears and carries, and his body if there's one ready.
func _dress(e: Enemy, role: String) -> void:
	e.config = enemy_config(role)
	var ready: EnemyBody = _reserve.get(role)
	e.look = _take_look(role)
	if ready == null:
		return
	_reserve.erase(role)
	if ready.look == e.look:
		e.body = ready
	else:
		ready.free()


## Men are put together before they're called for (EnemyBody.build_step), one
## job a frame, so a spawn doesn't hold up the frame it lands in.
func _stock_up() -> void:
	if not _stock_pending:
		return
	var waiting: bool = false
	for role: String in _stock_roles():
		if not _looks.has(role) or _looks[role].is_empty():
			continue
		var next: EnemyBody = _reserve.get(role)
		if next == null:
			var look: TriadLook = _looks[role][0]
			if not EnemyBody.can_build(look):
				waiting = true
				continue
			next = EnemyBody.new()
			next.setup(null, enemy_config(role), look)
			_reserve[role] = next
			next.build_step()
			return
		if not next.is_built():
			if not next.build_step():
				next.ready_pieces()
			return
	# Once all roles are ready, only a new queue or a consumed look can
	# create another job. Keep polling outstanding texture and mesh loads.
	_stock_pending = waiting


## Whose bodies are worth having ready.
func _stock_roles() -> Array:
	return _looks.keys()


func _clear_reserve() -> void:
	for b: EnemyBody in _reserve.values():
		b.free()
	_reserve.clear()
	_stock_pending = false


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_clear_reserve()


func _take_look(role: String) -> TriadLook:
	_fill_looks(role, LOOKS_AHEAD + 1)
	var list: Array = _looks[role]
	var look: TriadLook = list.pop_front()
	_fill_looks(role, LOOKS_AHEAD)
	return look


func _fill_looks(role: String, count: int) -> void:
	if role == AttackDog.ROLE or role in HunterKiller.ROLES:
		return  # no human wardrobe
	_stock_pending = true
	if not _looks.has(role):
		_looks[role] = []
	var list: Array = _looks[role]
	var cfg: EnemyConfig = enemy_config(role)
	for voice: StringName in cfg.voice_pool:
		VoiceBank.preload_voice(voice)
	while list.size() < count:
		var look: TriadLook = TriadLook.pick(cfg.outfits, _rng)
		TriadMeshBaker.prefetch(look, EnemyBody.source_meshes())
		list.append(look)


## Oldest bodies go once there are too many.
func _cleanup() -> void:
	var bodies: Array[Enemy] = []
	var keep: Array[Enemy] = []
	for e: Enemy in enemies:
		if not is_instance_valid(e):
			continue
		if not e.alive:
			bodies.append(e)
		keep.append(e)
	while bodies.size() > config.max_bodies:
		var old: Enemy = bodies.pop_front()
		keep.erase(old)
		old.queue_free()
	enemies = keep
	var dead_dogs: Array[AttackDog] = []
	var keep_dogs: Array[AttackDog] = []
	for d: AttackDog in dogs:
		if not is_instance_valid(d):
			continue
		if not d.alive:
			dead_dogs.append(d)
		keep_dogs.append(d)
	while dead_dogs.size() > MAX_DOG_BODIES:
		var od: AttackDog = dead_dogs.pop_front()
		keep_dogs.erase(od)
		od.queue_free()
	dogs = keep_dogs


func _on_player_died() -> void:
	_restart = player.body_config.respawn_time
