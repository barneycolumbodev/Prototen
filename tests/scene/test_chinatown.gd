extends GutTest
## Chinatown docks map: loads, has solid ground and walls, and the rolling
## spawn rule (8 at the start, 3 more whenever fewer than 4 are fighting,
## always out of the player's sight) holds.

var map: ChinatownMap
var cfg: RollingSpawnConfig


func before_all() -> void:
	cfg = load("res://data/levels/chinatown_spawns.tres") as RollingSpawnConfig


func before_each() -> void:
	map = (load("res://src/levels/chinatown/chinatown.tscn") as PackedScene).instantiate() as ChinatownMap
	map.autostart_spawns = false
	add_child_autofree(map)
	await wait_physics_frames(20)


func test_birds_leave_at_the_first_shot_and_come_back() -> void:
	var life: Wildlife = map.atmos.get_node("Wildlife") as Wildlife
	assert_not_null(life.get_node_or_null("Moths"), "moths at the lamps")
	life._since_shot = Wildlife.QUIET
	EventBus.shot_fired.emit(map.player, map.player.global_position, Vector3.FORWARD)
	assert_true(life.flying(), "they go")
	life._process(Wildlife.FLIGHT + 1.0)
	assert_false(life.flying(), "and are gone")
	EventBus.shot_fired.emit(map.player, map.player.global_position, Vector3.FORWARD)
	assert_false(life.flying(), "not again in the same fight")


func test_only_the_players_rounds_put_lamps_out() -> void:
	var lamps: BreakableLamps = map.atmos.get_node("BreakableLamps") as BreakableLamps
	assert_gt(lamps._at.size(), 40, "lamps on the docks")
	var at: Vector3 = lamps._at[0]
	var from: Vector3 = at + Vector3(0.0, -0.5, 0.6)
	EventBus.shot_fired.emit(map, from, (at - from).normalized())
	assert_eq(lamps.out(), 0, "an enemy's round")
	EventBus.shot_fired.emit(map.player, from, (at + Vector3.RIGHT - from).normalized())
	assert_eq(lamps.out(), 0, "a miss")
	EventBus.shot_fired.emit(map.player, from, (at - from).normalized())
	assert_eq(lamps.out(), 1, "a hit")
	EventBus.shot_fired.emit(map.player, from, (at - from).normalized())
	assert_eq(lamps.out(), 1, "only once")


func test_config_matches_the_owners_rule() -> void:
	assert_eq(cfg.start_count, 8)
	assert_eq(cfg.low_water, 4)
	assert_eq(cfg.batch, 3)


func test_batch_rule() -> void:
	assert_true(RollingSpawner.wants_batch(3, 0, cfg), "3 fighting: send more")
	assert_true(RollingSpawner.wants_batch(0, 0, cfg))
	assert_false(RollingSpawner.wants_batch(4, 0, cfg), "4 fighting: not yet")
	assert_false(RollingSpawner.wants_batch(2, 3, cfg), "a batch is already on its way")


func test_cover_in_the_last_partial_block_and_on_uneven_ground() -> void:
	var squad := Squad.new()
	map.add_child(squad)
	# Five rows and columns. Only the two outside corners can reach a
	# barrier. One scan starts just above the floor, the other below it.
	var base := Vector3(0.0, 50.0, 0.0)
	var floor_body := StaticBody3D.new()
	floor_body.collision_layer = Ballistics.LAYER_WORLD
	floor_body.position = base
	for i: int in 3:
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(10, 0.2, 10) if i == 0 else Vector3(0.08, 0.84, 0.1)
		cs.shape = box
		cs.position = Vector3(0, -0.1, 0) if i == 0 else Vector3(3.3, 0.42, 2.4 if i == 2 else -2.4)
		floor_body.add_child(cs)
	map.add_child(floor_body)
	await wait_physics_frames(2)
	for height: float in [0.47, -0.27]:
		squad.build_cover(base + Vector3.UP * height, 2.4, map.get_world_3d())
		assert_eq(squad.cover_points.size(), 2)
		if squad.cover_points.size() == 2:
			assert_almost_eq(squad.cover_points[0], base + Vector3(2.71, 0, -2.4), Vector3.ONE * 0.01)
			assert_almost_eq(squad.cover_points[1], base + Vector3(2.71, 0, 2.4), Vector3.ONE * 0.01)


func test_map_builds() -> void:
	assert_gt(map.spawn_points.size(), 12, "spawn points")
	var skyline := map.atmos.get_node("Skyline") as MeshInstance3D
	var shore: AABB = skyline.get_aabb()
	assert_gt(map.player.camera().far, shore.end.z, "the distant city is inside the player camera range")
	var haze := map.atmos.get_node("LampHaze") as MultiMeshInstance3D
	assert_gt(haze.multimesh.instance_count, 0, "physical lamps share one haze batch")
	var shapes: int = 0
	for b: StaticBody3D in map.static_bodies.values():
		shapes += b.get_child_count()
	assert_gt(shapes, 300, "colliders")
	var meshes: Array[Node] = map.map_root.find_children("*", "MeshInstance3D", true, false)
	assert_gt(meshes.size(), 10, "map chunks")
	for n: Node in meshes:
		var mi: MeshInstance3D = n as MeshInstance3D
		assert_eq(mi.layers, ChinatownMap.MAP_LAYER)
		assert_not_null(mi.material_override)
	# The halos are separate geometry. Their lanterns must still be there
	# when the rest of the street switches to its coarsest LOD.
	var street := map.map_root.get_node("ct_x-03_z-01_main") as MeshInstance3D
	var arrays := street.mesh.surface_get_arrays(0)
	var light: PackedByteArray = arrays[Mesh.ARRAY_CUSTOM0]
	var full: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var lods: Array = RenderingServer.mesh_get_surface(street.mesh.get_rid(), 0)["lods"]
	assert_false(lods.is_empty())
	var indices: PackedByteArray = lods[-1]["index_data"]
	var stride := 2 if (street.mesh as ArrayMesh).surface_get_array_len(0) <= 65535 else 4
	var paper := {}
	var distant := {}
	for i: int in range(0, full.size(), 3):
		var a := points[full[i]]
		var b := points[full[i + 1]]
		var c := points[full[i + 2]]
		if a == b or b == c or c == a:
			fail_test("the street still submits collapsed triangles")
			break
		if absf(light.decode_half(4 * full[i]) - 2.6) < 0.01:
			_paper_edges(paper, a, b, c)
	for i: int in range(0, indices.size(), 3 * stride):
		var vertex := indices.decode_u16(i) if stride == 2 else indices.decode_u32(i)
		if absf(light.decode_half(4 * vertex) - 2.6) < 0.01:
			var b := indices.decode_u16(i + 2) if stride == 2 else indices.decode_u32(i + 4)
			var c := indices.decode_u16(i + 4) if stride == 2 else indices.decode_u32(i + 8)
			_paper_edges(distant, points[vertex], points[b], points[c])
	assert_false(paper.is_empty())
	assert_true(distant == paper, "each distant lantern keeps its rims and has no new gaps")


## Neighbouring triangles share an edge in opposite directions. Cancelling
## these pairs leaves only the openings at the top and bottom of each lantern.
func _paper_edges(edges: Dictionary, a: Vector3, b: Vector3, c: Vector3) -> void:
	var ring := [a, b, c, a]
	for j: int in 3:
		if not edges.erase([ring[j + 1], ring[j]]):
			edges[[ring[j], ring[j + 1]]] = true


func test_player_stands_on_the_quay() -> void:
	await wait_physics_frames(30)
	assert_true(map.player.is_on_floor())
	assert_almost_eq(map.player.global_position.y, 0.0, 0.1)


func test_walls_stop_bullets_but_clip_walls_do_not() -> void:
	var space: PhysicsDirectSpaceState3D = map.get_world_3d().direct_space_state
	# Through the warehouse's north wall (Blender y = 2): world layer
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		ChinatownMap.b2g([-30.0, 6.0, 1.2]), ChinatownMap.b2g([-30.0, -2.0, 1.2]), Ballistics.LAYER_WORLD)
	assert_false(space.intersect_ray(q).is_empty(), "warehouse wall blocks bullets")
	# Out over the water: only a clip wall, invisible to bullets
	var w: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		ChinatownMap.b2g([0.0, -20.0, 1.5]), ChinatownMap.b2g([0.0, -40.0, 1.5]), Ballistics.LAYER_WORLD)
	assert_true(space.intersect_ray(w).is_empty(), "nothing solid over the water")
	w.collision_mask = Ballistics.LAYER_CLIP
	assert_false(space.intersect_ray(w).is_empty(), "the clip wall keeps people out of the water")


func test_spawns_start_with_eight_out_of_sight() -> void:
	# The HK-09F can finish an unmoving player before the last arrival,
	# which pauses the spawn clock for respawn. Keep the observer alive.
	map.player.invulnerable = true
	var seen: Array[bool] = []
	var dist: Array[float] = []
	var space: PhysicsDirectSpaceState3D = map.get_world_3d().direct_space_state
	map.wave_mode.spawned.connect(func(e: Enemy) -> void:
		seen.append(RollingSpawner.sees(space, map.player.camera().global_position, e.global_position))
		dist.append(e.global_position.distance_to(map.player.global_position)))
	# Attack dogs are in the docks mix too (design §8.8b): the same rules.
	map.wave_mode.dog_spawned.connect(func(d: AttackDog) -> void:
		seen.append(RollingSpawner.sees(space, map.player.camera().global_position, d.global_position))
		dist.append(d.global_position.distance_to(map.player.global_position)))
	map.wave_mode.hunter_spawned.connect(func(h: HunterKiller) -> void:
		seen.append(RollingSpawner.sees(space, map.player.camera().global_position, h.global_position))
		dist.append(h.global_position.distance_to(map.player.global_position)))
	map.wave_mode.use_seed(4)  # the same eight every run: none of them shoots another
	map.wave_mode.start()
	await wait_seconds(cfg.spawn_gap * cfg.start_count + 2.0)
	assert_eq(map.wave_mode.spawned_total, cfg.start_count)
	assert_eq(seen.size(), cfg.start_count)
	assert_not_null(map.wave_mode.enemies[0].jet, "opening jet trooper")
	assert_not_null(map.wave_mode.hunter)
	if is_instance_valid(map.wave_mode.hunter):
		assert_not_null(map.wave_mode.hunter.flight)
	assert_eq(map.wave_mode.alive(), cfg.start_count)
	assert_false(true in seen, "no one appeared in plain sight")
	# Measured as each one arrives: afterwards they advance on the player.
	for d: float in dist:
		assert_gt(d, cfg.min_distance - 0.5, "arrived far enough away")


func test_flying_and_ground_hunters_share_the_cooldown_and_living_slot() -> void:
	await NavWait.ready(map)
	var wave := map.wave_mode
	wave.config = wave.config.duplicate() as RollingSpawnConfig
	wave.config.heavy_chance = 0.0
	wave.start()
	wave.set_process(false)
	wave._spawn_role("gunman", wave.spawn_points[0])
	assert_eq(wave._next_role(), HunterKiller.AIR_ROLE)
	wave._spawn_role(wave._next_role(), wave.spawn_points[1])
	var robot := wave.hunter
	assert_not_null(robot.flight)
	assert_eq(wave.fighting(), 2)
	assert_false(wave._next_is_hunter())
	wave.spawned_total = 1 + cfg.hunter_interval
	assert_false(wave._next_is_hunter())
	AugHit.strike(robot.chest, robot.config.cannon, map.player, robot.chest_position(),
			Vector3.FORWARD, 10000.0, 0.0, 500.0, DamageInfo.Type.BALLISTIC, false)
	assert_eq(wave.kills, 1)
	assert_eq(wave.fighting(), 1)
	assert_eq(wave._next_role(), HunterKiller.ROLE)
	wave._spawn_role(wave._next_role(), wave.spawn_points[1])
	assert_null(wave.hunter.flight)
	# The heavy destroyer comes between two turns and doesn't use one up.
	wave.config.heavy_chance = 1.0
	assert_eq(wave._after(HunterKiller.ROLE), HunterKiller.HEAVY_ROLE)
	assert_eq(wave._after(HunterKiller.HEAVY_ROLE), HunterKiller.AIR_ROLE)
	wave.stop()


func test_three_more_when_fewer_than_four_fight() -> void:
	map.player.invulnerable = true
	map.wave_mode.start()
	await wait_seconds(cfg.spawn_gap * cfg.start_count + 1.5)
	assert_eq(map.wave_mode.spawned_total, 8)
	# take five out of the fight: three are left, below the low-water mark of four
	var gone: int = 0
	for e: Enemy in map.wave_mode.enemies.duplicate():
		if gone == 5:
			break
		map.wave_mode.squad.members.erase(e)
		map.wave_mode.enemies.erase(e)
		e.queue_free()
		gone += 1
	# Dogs in the mix (design §8.8b) count as fighters too.
	for d: AttackDog in map.wave_mode.dogs.duplicate():
		if gone == 5:
			break
		map.wave_mode.dogs.erase(d)
		d.queue_free()
		gone += 1
	# The rest stand still: one of them hurt or running by the end isn't fighting.
	for e: Enemy in map.wave_mode.enemies:
		e.passive = true
	var left: int = map.wave_mode.fighting()
	# They shoot past each other, and now and then one is hit: he isn't missing.
	var shot: Array[Node] = []
	var on_killed: Callable = func(victim: Node, _info: DamageInfo) -> void: shot.append(victim)
	EventBus.killed.connect(on_killed)
	# The batch: a spawn point that's in view or taken is tried again 0.3 s later.
	await wait_until(func() -> bool: return map.wave_mode.spawned_total >= 11, cfg.spawn_gap * cfg.batch + 5.0)
	await wait_seconds(0.5)
	EventBus.killed.disconnect(on_killed)
	for e: Enemy in map.wave_mode.enemies:
		if is_instance_valid(e) and e.alive and e.out_of_fight():
			shot.append(e)
	assert_eq(map.wave_mode.spawned_total, 11, "one batch of three")
	assert_eq(map.wave_mode.fighting() + shot.size(), left + 3, "three more in the fight")


## A man is put together before he's called for, one job a frame.
func test_men_are_built_before_they_come() -> void:
	var waves: RollingSpawner = map.wave_mode
	waves.start()
	waves._timer = INF  # nobody comes on his own
	TriadMeshBaker.finish_all()
	for i: int in 400:
		var next: EnemyBody = waves._reserve.get("gunman")
		if next and next.is_built():
			break
		await wait_process_frames(1)
	var ready: EnemyBody = waves._reserve.get("gunman")
	assert_not_null(ready)
	var man: Enemy = waves._spawn("gunman", map.spawn_points[0])
	assert_same(man.body, ready, "he comes in the body that was waiting")
	assert_same(man.look, ready.look)
	for part: HitboxPart in man.parts.values():
		assert_same(part.target, man, "his hit zones know whose they are")
	await wait_physics_frames(5)
	assert_ne(man.body.bone_position(&"head"), Vector3.ZERO)
	assert_almost_eq(man.body.head_position().y - man.global_position.y, 1.75 * man.config.body_scale, 0.35, "standing")
	assert_true(ResourceLoader.has_cached(AttackDog.SCENE), "the warmed dog survived before its first spawn")
	var dog := waves._spawn_dog(map.spawn_points[1])
	assert_same(dog.model_scene, waves._dog_scene)
	waves.stop()
	assert_eq(waves._reserve.size(), 0, "none left over")


func test_enemies_find_their_way_to_the_player() -> void:
	map.player.invulnerable = true
	await NavWait.ready(map)
	map.wave_mode.start()
	await wait_seconds(cfg.spawn_gap * cfg.start_count + 1.0)
	assert_gt(map.nav_region.navigation_mesh.get_polygon_count(), 100, "navmesh baked")
	# By id: a man who dies on the way (one of his own hit him) may be gone by
	# the end, and a loop over men stops dead at one who isn't there.
	var start: Dictionary[int, float] = {}
	for e: Enemy in map.wave_mode.enemies:
		start[e.get_instance_id()] = e.global_position.distance_to(map.player.global_position)
	await wait_seconds(14.0)
	var closer: int = 0
	var engaged: int = 0
	var report: String = ""
	for id: int in start:
		var e: Enemy = instance_from_id(id) as Enemy
		if e == null:
			report += " gone;"
			continue
		var d: float = e.global_position.distance_to(map.player.global_position)
		report += " %s %.0f→%.0f m;" % [e.state_name(), start[id], d]
		if d < start[id] - 3.0:
			closer += 1
		if e.state_name() in ["COMBAT", "combat"]:
			engaged += 1
	gut.p("enemies:" + report)
	assert_gt(closer + engaged, start.size() / 2, "most close in or engage")
