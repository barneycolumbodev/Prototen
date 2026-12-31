class_name WaveMode
extends Node
## Wave mode in the test room (CLAUDE.md §12, M1): the range targets clear
## away and triad squads come in waves from the edges of the room. Each wave
## is bigger (up to 12 at once, CLAUDE.md §8): Gunmen first, Enforcers from
## wave 2, a Red Pole leading from wave 3. A wave is over when nobody is left
## fighting (the dead, the surrendered and the crawling don't count). Dying
## restarts from wave 1. Pause menu → Wave mode starts and stops it.

const MAX_ACTIVE: int = 12
const MAX_BODIES: int = 10
const BREAK_TIME: float = 5.0
const SPAWN_GAP: float = 0.7
## Edges of the room, ground floor and mezzanine.
const SPAWNS: Array[Vector3] = [
	Vector3(-13.0, 0.0, -5.0), Vector3(12.5, 0.0, -1.5), Vector3(-6.0, 3.5, -13.5), Vector3(6.0, 3.5, -13.5),
	Vector3(-13.5, 0.0, 6.0), Vector3(14.0, 0.0, 4.0), Vector3(0.0, 3.5, -14.0), Vector3(-2.0, 0.0, -7.5),
]

## A wave cleared (one-wave mode only: boot camp's live fire).
signal one_wave_cleared

var room: TestRoom
## Set: a single wave of exactly these roles, then it stops (boot camp, docs/design.md §8.11).
## Dying restarts that wave.
var one_wave: Array[String] = []
var squad: Squad
var wave: int = 0
var running: bool = false
var kills: int = 0
var enemies: Array[Enemy] = []
var dogs: Array[AttackDog] = []
var hunter: HunterKiller
var _roster: SandboxRoster
## The machine waiting in the next drill: each one in turn.
const DRILLS: Array[String] = [HunterKiller.AIR_ROLE, HunterKiller.ROLE, HunterKiller.HEAVY_ROLE, HunterKiller.RAVAGER_ROLE]
var drill_role := DRILLS[0]
var _previous_kit: BodyLoadout
var _previous_slot := 0
var _previous_cells: Dictionary[StringName, float] = {}
var _stored_cell := -1.0
var _awaiting_link := false

var _queue: Array[String] = []
var _spawn_timer: float = 0.0
var _break: float = 0.0
var _nav: NavigationRegion3D
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _restart: float = -1.0


func _ready() -> void:
	_rng.randomize()
	EventBus.player_died.connect(_on_player_died)


func start() -> void:
	if running:
		return
	# Boot camp and the loaner drill have scripted opponents.
	_roster = Settings.sandbox_roster if one_wave.is_empty() and not drilling() else null
	if _roster and _roster.roles.is_empty():
		return
	running = true
	room.shooting_range.clear_targets()
	_build_navigation()
	squad = Squad.new()
	squad.name = "WaveSquad"
	add_child(squad)
	squad.set_player(room.player)
	squad.enable_hunt()
	squad.build_cover(Vector3(0, 0, 0), 15.5, room.get_world_3d())
	squad.build_cover(Vector3(0, TestRoom.MEZZ_TOP, -12.0), 15.5, room.get_world_3d(), true)
	wave = 0
	_break = 0.0
	kills = 0
	_next_wave()


func drilling() -> bool:
	return _previous_kit != null


## A loaner in Range 7, without changing the saved loadout. The captured
## chassis faces the firing lane. Start the live wave on acknowledgement.
func start_drill() -> void:
	if running or room.player.dead or room.player.piloting:
		return
	var operator := room.player
	_previous_kit = operator.loadout
	_previous_slot = operator.augments.selected
	for part: ActivePart in operator.augments.parts.values():
		_previous_cells[part.data.id] = part.charge
	_stored_cell = operator.get_meta(&"rk8_charge", -1.0)
	var loaner := (load("res://data/body/loadout_default.tres") as BodyLoadout).copy()
	var radio := load("res://data/body/parts/rk8_requisition_key.tres") as RequisitionKeyData
	loaner.install(radio)
	operator.apply_loadout(loaner)
	operator.augments.select(loaner.slot_of(radio.id))
	operator.augments.selected_part().charge = radio.charge_max
	operator.global_position = TestRoom.SPAWN
	operator.velocity = Vector3.ZERO
	operator.set_view(0.0, 0.0)
	operator.reset_camera_smoothing()
	start()
	_queue.assign(["gunman", "hatchet_man", "enforcer", "gunman", "bruiser", "gunman", "enforcer", "gunman"])
	_spawn(drill_role)
	hunter.global_position = Vector3(0, 0.04, 5.5)
	hunter.rotation.y = PI
	hunter.set_physics_process(false)
	_awaiting_link = true
	drill_role = DRILLS[(DRILLS.find(drill_role) + 1) % DRILLS.size()]


func stop() -> void:
	running = false
	for e: Enemy in enemies:
		if is_instance_valid(e):
			e.queue_free()
	enemies.clear()
	_clear_dogs()
	if is_instance_valid(hunter):
		hunter.end_hack()
		hunter.queue_free()
	hunter = null
	_awaiting_link = false
	if _previous_kit:
		room.player.apply_loadout(_previous_kit)
		# Return the original cells, including a radio stowed before the drill.
		for part: ActivePart in room.player.augments.parts.values():
			part.charge = _previous_cells.get(part.data.id, part.charge)
		_previous_cells.clear()
		if _stored_cell >= 0.0:
			room.player.set_meta(&"rk8_charge", _stored_cell)
		else:
			room.player.remove_meta(&"rk8_charge")
		room.player.augments.select(_previous_slot)
		_previous_kit = null
	if is_inside_tree():
		for n: Node in get_tree().get_nodes_in_group(&"mg_emplacements"):
			if is_instance_valid(n):
				n.queue_free()
	_queue.clear()
	if squad:
		squad.queue_free()
		squad = null
	EventBus.wave_changed.emit(0, 0)
	room.shooting_range.restore_targets()


func toggle() -> void:
	if running:
		stop()
	else:
		start()


## Who's in wave `n`: role names.
static func composition(n: int) -> Array[String]:
	var count: int = mini(3 + n, MAX_ACTIVE)
	var out: Array[String] = []
	if n >= 3:
		out.append("red_pole")
	for i: int in mini(n / 2, 3):
		out.append("enforcer" if i % 2 == 0 else "bruiser")
	if n >= 2:
		out.append("grenadier")
	if n >= 4:
		out.append("mg42_gunner")
	# The jet troopers (docs/design.md §8.8g): a Kite from wave 4, a Hornet every third wave from 6.
	if n >= 4:
		out.append("kite")
	if n >= 6 and n % 3 == 0:
		out.append("hornet")
	if n >= 5:
		# The heavy destroyer every seventh wave.
		if n % 7 == 0:
			out.append(HunterKiller.HEAVY_ROLE)
		else:
			out.append(HunterKiller.AIR_ROLE if n % 2 == 0 else HunterKiller.ROLE)
	while out.size() < count:
		out.append("gunman")
	return out


func _next_wave() -> void:
	wave += 1
	if _roster:
		_queue = _roster.wave(wave, mini(3 + wave, MAX_ACTIVE), _rng)
	elif not one_wave.is_empty():
		_queue = one_wave.duplicate()
	else:
		_queue = composition(wave)
	_spawn_timer = 1.5
	EventBus.wave_changed.emit(wave, -1)


func _process(delta: float) -> void:
	if _restart >= 0.0:
		_restart -= delta
		if _restart < 0.0:
			_restart = -1.0
			room.player.respawn()
			if running:
				var drill := _previous_kit != null
				stop()
				if not drill:
					start()
		return
	if not running:
		return
	if _awaiting_link:
		if is_instance_valid(hunter) and not hunter.piloted and hunter.operational():
			return
		_awaiting_link = false
		if is_instance_valid(hunter):
			hunter.set_physics_process(true)
		_spawn_one("gunman", Vector3(0, 0.05, -5.5))
		_spawn_one("hatchet_man", Vector3(-5.5, 0.05, -2))
	if not _queue.is_empty():
		_spawn_timer -= delta
		var need: int = 2 if _queue[0] == "mg42_gunner" else 1
		if _spawn_timer <= 0.0 and _alive() + need <= MAX_ACTIVE:
			var role: String = _queue.pop_front()
			_spawn(role)
			_spawn_timer = SPAWN_GAP
		return
	var left: int = squad.fighting_count() + _dogs_alive() + int(is_instance_valid(hunter) and hunter.alive and not hunter.hacked)
	if left == 0:
		if get_tree().has_group(&"boss_cinematic"):
			return
		if is_instance_valid(hunter) and hunter.hacked:
			hunter.end_hack()
			hunter.queue_free()
			hunter = null
		if _previous_kit:
			stop()
			return
		if not one_wave.is_empty():
			running = false
			EventBus.wave_changed.emit(wave, 0)
			one_wave_cleared.emit()
			return
		if _break <= 0.0:
			_break = BREAK_TIME
			EventBus.wave_changed.emit(wave, 0)
		_break -= delta
		if _break <= 0.0:
			_break = 0.0
			_cleanup(true)
			_clear_dogs()
			_next_wave()
	else:
		EventBus.wave_changed.emit(wave, left)


func _alive() -> int:
	var n := _dogs_alive() + int(is_instance_valid(hunter) and hunter.alive)
	for e: Enemy in enemies:
		if is_instance_valid(e) and e.alive:
			n += 1
	return n


func _dogs_alive() -> int:
	var n := 0
	for dog: AttackDog in dogs:
		if is_instance_valid(dog) and dog.alive:
			n += 1
	return n


func _clear_dogs() -> void:
	for dog: AttackDog in dogs:
		if is_instance_valid(dog):
			dog.queue_free()
	dogs.clear()


func _spawn(role: String) -> Enemy:
	var at: Vector3 = _pick_spawn()
	if role == AttackDog.ROLE:
		var dog := AttackDog.new()
		dog.player = room.player
		room.add_child(dog)
		dog.global_position = at
		var to := room.player.global_position - at
		dog.face(atan2(to.x, to.z))
		dog.died.connect(func(_dog: AttackDog) -> void: kills += 1)
		dogs.append(dog)
		return null
	if role in HunterKiller.ROLES:
		if is_instance_valid(hunter):
			hunter.queue_free()
		hunter = HunterKiller.spawn(room, squad, at, role)
		hunter.died.connect(func() -> void: kills += 1)
		return null
	var e: Enemy = _spawn_one(role, at)
	if role == "mg42_gunner":
		var space: PhysicsDirectSpaceState3D = room.get_world_3d().direct_space_state
		var l_at: Vector3 = MgTeam.partner_offset(space, e.global_position, e._yaw)
		var l: Enemy = _spawn_one("mg42_loader", l_at)
		MgTeam.link(e, l)
	return e


func _spawn_one(role: String, at: Vector3) -> Enemy:
	var e: Enemy = Enemy.new()
	e.config = load("res://data/enemies/%s.tres" % role) as EnemyConfig
	squad.add(e)
	room.add_child(e)
	e.global_position = at
	var to: Vector3 = room.player.global_position - e.global_position
	e.face(atan2(to.x, to.z))
	e.awareness = 0.6
	e.last_known = room.player.global_position
	e._enter(Enemy.State.COMBAT if e.boss else Enemy.State.ALERT)
	e.died.connect(func(_x: Enemy) -> void: kills += 1)
	enemies.append(e)
	_cleanup(false)
	return e


var _last_spawns: Array[int] = []


## A spawn point away from the player, not one of the last few used.
func _pick_spawn() -> Vector3:
	var p: Vector3 = room.player.global_position
	var picks: Array[int] = []
	for i: int in SPAWNS.size():
		if SPAWNS[i].distance_to(p) > 9.0 and i not in _last_spawns:
			picks.append(i)
	if picks.is_empty():
		picks.append(_rng.randi() % SPAWNS.size())
	var i: int = picks[_rng.randi() % picks.size()]
	_last_spawns.append(i)
	if _last_spawns.size() > 3:
		_last_spawns.pop_front()
	return SPAWNS[i] + Vector3(_rng.randf_range(-0.6, 0.6), 0.05, _rng.randf_range(-0.6, 0.6))


## Keeps the body count down (oldest first); `all_out` also removes the
## surrendered and crawling at the end of a wave.
func _cleanup(all_out: bool) -> void:
	var bodies: Array[Enemy] = []
	var keep: Array[Enemy] = []
	for e: Enemy in enemies:
		if not is_instance_valid(e):
			continue
		if not e.alive:
			bodies.append(e)
		elif all_out and e.out_of_fight():
			e.queue_free()
			continue
		keep.append(e)
	while bodies.size() > MAX_BODIES:
		var old: Enemy = bodies.pop_front()
		keep.erase(old)
		old.queue_free()
	enemies = keep


func _on_player_died() -> void:
	_restart = room.player.body_config.respawn_time


func _build_navigation() -> void:
	if _nav:
		return
	_nav = NavigationRegion3D.new()
	_nav.name = "Navigation"
	var nm: NavigationMesh = NavigationMesh.new()
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_collision_mask = Ballistics.LAYER_WORLD
	nm.agent_radius = 0.5
	nm.agent_height = 1.75
	nm.agent_max_climb = 0.25
	nm.agent_max_slope = 40.0
	room.add_child(_nav)
	var source: NavigationMeshSourceGeometryData3D = NavigationMeshSourceGeometryData3D.new()
	# The range's static bodies are parsed as collision shapes; the greybox
	# (CSG) is added from its block table, so no render meshes are read back.
	NavigationServer3D.parse_source_geometry_data(nm, source, room.shooting_range)
	for block: Array in TestRoom.BLOCKS:
		var size: Vector3 = block[1]
		var centre: Vector3 = block[2]
		var yaw_deg: float = block[3]
		var pitch_deg: float = block[4]
		var box: BoxMesh = BoxMesh.new()
		box.size = size
		var xform: Transform3D = Transform3D(Basis.from_euler(Vector3(deg_to_rad(pitch_deg), deg_to_rad(yaw_deg), 0.0)), centre)
		source.add_faces(box.get_faces(), xform)
	NavigationServer3D.bake_from_source_geometry_data(nm, source)
	_nav.navigation_mesh = nm
