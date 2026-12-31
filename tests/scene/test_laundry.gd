extends GutTest
## Spin Cycle (docs/design.md §7.6): the checks of docs/spin-cycle/check_layout.gd
## on the finished room, and what the room adds to a fight.

const TARGET: Vector3 = Vector3(1.6, 0.0, -6.0)
const STOP: BallisticHit.Result = BallisticHit.Result.STOPPED
const THROUGH: BallisticHit.Result = BallisticHit.Result.PENETRATED

var map: LaundryMap
var first_hits: Dictionary[int, BallisticHit] = {}
var previous_roster: SandboxRoster


func before_each() -> void:
	previous_roster = Settings.sandbox_roster
	map = (load("res://src/levels/laundry/laundry.tscn") as PackedScene).instantiate() as LaundryMap
	map.autostart_spawns = false
	add_child_autofree(map)
	await NavWait.ready(map)


func after_each() -> void:
	Settings.sandbox_roster = previous_roster
	first_hits.clear()


func test_the_way_round_and_every_way_in_connect() -> void:
	assert_true(map.player.is_on_floor())
	assert_eq(map.spawn_points.size(), 18)
	assert_eq(map.spawns_fixed, 0, "every man stands where the plan put him")
	assert_eq(map.bays.size(), 6)
	var nav: RID = map.get_world_3d().navigation_map
	var points: PackedVector3Array = map.spawn_points.duplicate()
	for p: Array in [[1.6, -9, 0], [-1.6, -4, 0], [-1.6, 4, 0], [1.6, 6, 0], [-12, -3, 0], [11, 5, 0], [14, 11.5, 0], [14, -11.5, 0]]:
		points.append(ChinatownMap.b2g(p))
	for to: Vector3 in points:
		var path: PackedVector3Array = NavigationServer3D.map_get_path(nav, map.player_start, to, true)
		assert_false(path.is_empty())
		if not path.is_empty():
			assert_lt(path[-1].distance_to(to), 0.6, "path to %s" % to)


func test_the_turn_hides_a_man_until_you_round_it() -> void:
	var space: PhysicsDirectSpaceState3D = map.get_world_3d().direct_space_state
	assert_true(RollingSpawner.sees(space, Vector3(1.6, 1.65, 9), TARGET), "down the lane from Intake")
	assert_true(RollingSpawner.sees(space, Vector3(14, 1.65, 11.5), Vector3(14, 0, -11.5)), "down Dispatch")
	for north: float in [-4.0, 0.0, 3.3, 3.4, 4.0]:
		assert_eq(RollingSpawner.sees(space, Vector3(-1.6, 1.65, -north), TARGET), north >= 3.4, "from north %.1f" % north)


## Wherever you stand, standing, crouched or in the air: ten places out of sight and 12 m off, in four bays.
func test_nobody_appears_in_front_of_you() -> void:
	var space: PhysicsDirectSpaceState3D = map.get_world_3d().direct_space_state
	var nav: RID = map.get_world_3d().navigation_map
	var probe: RollingSpawner = RollingSpawner.new()
	for height: float in [1.65, 0.95, 3.05]:
		var samples: int = 0
		var hidden_min: int = 18
		var tall_min: int = 18
		var bays_min: int = 6
		for x: int in range(-21, 22):
			for z: int in range(-17, 18):
				var feet: Vector3 = Vector3(x, 0, z)
				if NavigationServer3D.map_get_closest_point(nav, feet).distance_to(feet + Vector3.UP * 0.2) > 0.02:
					continue
				samples += 1
				var hidden: int = 0
				var tall: int = 0
				var covered: Dictionary[String, bool] = {}
				for p: Vector3 in map.spawn_points:
					if p.distance_to(feet) < 12.0 or RollingSpawner.sees(space, feet + Vector3.UP * height, p):
						continue
					hidden += 1
					covered[map.bay_at(p)] = true
					tall += int(probe._hunter_fits(space, feet + Vector3.UP * height, p))
				hidden_min = mini(hidden_min, hidden)
				tall_min = mini(tall_min, tall)
				bays_min = mini(bays_min, covered.size())
		assert_gt(samples, 900, "the floor was sampled")
		assert_gte(hidden_min, 10, "men, eye %.2f" % height)
		assert_gte(tall_min, 10, "a hunter-killer, eye %.2f" % height)
		assert_gte(bays_min, 4, "bays, eye %.2f" % height)
	probe.blobs.free()
	probe.free()


func test_carts_are_soft_cover_and_machines_are_hard() -> void:
	var note: Callable = func(hit: BallisticHit) -> void:
		if not first_hits.has(hit.shot_id):
			first_hits[hit.shot_id] = hit
	EventBus.ballistic_hit.connect(note)
	for gun: String in ["pistol_57", "mp5", "aug", "snatched/type56"]:
		var weapon: WeaponData = load("res://data/weapons/%s.tres" % gun) as WeaponData
		_shot(weapon, Vector3(9, 0.75, 1), Vector3.FORWARD, &"crate", THROUGH if gun in ["aug", "snatched/type56"] else STOP)
		_shot(weapon, Vector3(6.65, 0.75, -2.6), Vector3.RIGHT, &"crate", STOP)
		_shot(weapon, Vector3(-2.4, 1.4, 0), Vector3.RIGHT, &"steel_post", STOP)
	EventBus.ballistic_hit.disconnect(note)
	await wait_physics_frames(6)


func _shot(weapon: WeaponData, at: Vector3, dir: Vector3, surface: StringName, result: BallisticHit.Result) -> void:
	var hit: BallisticHit = first_hits.get(Ballistics.fire(weapon, at, dir))
	assert_not_null(hit, "%s hit something" % weapon.display_name)
	if hit:
		assert_eq(hit.surface.id, surface, weapon.display_name)
		assert_eq(hit.result, result, "%s on %s" % [weapon.display_name, surface])


func test_a_boss_throws_a_shutter_up() -> void:
	var boss: Enemy = Enemy.new()
	boss.config = load("res://data/enemies/gunman.tres") as EnemyConfig
	boss.passive = true
	map.add_child(boss)
	boss.global_position = Vector3(0, 40, 0)
	for from: Array in [[1.6, -9, 0.05], [-12, -3, 0.05], [14, 2, 0.05], [-1.6, 8, 0.05]]:
		map.player.global_position = ChinatownMap.b2g(from)
		await wait_physics_frames(3)
		var at: Vector3 = map.boss_arrival(map.player, boss)
		assert_true(at.is_finite(), "a way in from %s" % [from])
		if not at.is_finite():
			continue
		assert_ne(map.bay_at(at), "", "he comes out of a bay")
		assert_gte(at.distance_to(map.player.global_position), 10.0)
		assert_false(RollingSpawner.sees(map.get_world_3d().direct_space_state, map.player.camera().global_position, at), "unseen")
	boss.queue_free()


func test_robots_come_only_when_you_ask_for_them() -> void:
	map.player.invulnerable = true
	Settings.sandbox_roster = null
	var spawner: RollingSpawner = map.wave_mode
	spawner.start()
	spawner.spawned_total = 60
	assert_false(spawner._next_is_hunter(), "none by default, however long it runs")
	spawner.stop()
	await wait_process_frames(2)
	# Picked beside gunmen: both come.
	Settings.sandbox_roster = SandboxRoster.new(["gunman", "hk09"])
	spawner.start()
	await wait_until(func() -> bool: return is_instance_valid(spawner.hunter) and not spawner.enemies.is_empty(), 12.0)
	assert_true(is_instance_valid(spawner.hunter), "the machine")
	assert_false(spawner.enemies.is_empty(), "and the men")
	spawner.stop()


func test_survival_brings_the_first_wave_out_of_the_bays() -> void:
	var cfg: SurvivalConfig = load(map.survival_config_path()) as SurvivalConfig
	var ghost: Doctrine = cfg.base.doctrine_named("Ghost")
	var from: Array[String] = []
	map.player.invulnerable = true
	await map.start_survival(ghost, cfg.base.starter_weapons[0], ghost.starter_actives[0], 7)
	map.survival.director.spawned.connect(func(e: Enemy) -> void: from.append(map.bay_at(e.global_position)))
	await wait_until(func() -> bool: return from.size() >= 3, 20.0)
	assert_gte(from.size(), 3, "men came in")
	assert_does_not_have(from, "", "each out of a bay")
