extends GutTest
## Two-person MG42 heavy-weapons team (docs/design.md §8.8f):
## Gunner carries the bare MG42 out, Loader carries the Patronenkasten ammo
## crate; neither fires while carrying or deploying; once set down on the
## tripod both are stationary targets pouring high-rate 7.62×51mm fire across
## open areas. Covers carry->deploy->fire, flanking repack, ammo dependency,
## Loader takeover, and sandbox/survival spawning.

var room: TestRoom
var player: Player
var squad: Squad
var gunner_cfg: EnemyConfig = preload("res://data/enemies/mg42_gunner.tres")
var loader_cfg: EnemyConfig = preload("res://data/enemies/mg42_loader.tres")


func before_each() -> void:
	room = (load("res://src/levels/test_room.tscn") as PackedScene).instantiate() as TestRoom
	add_child_autofree(room)
	player = room.player
	await wait_physics_frames(10)
	room.shooting_range.clear_targets()
	room.wave_mode._build_navigation()
	squad = Squad.new()
	room.add_child(squad)
	squad.set_player(player)
	squad.build_cover(Vector3.ZERO, 15.5, room.get_world_3d())
	player.invulnerable = false
	player.input_enabled = false
	player.body_config = player.body_config.duplicate() as PlayerBodyConfig
	player.body_config.max_health = 5000.0
	player.health = 5000.0
	player.suppression = 0.0
	await wait_physics_frames(2)


func _spawn_pair(at: Vector3, passive_mode: bool = false) -> Array:
	var g: Enemy = Enemy.new()
	g.config = gunner_cfg
	g.passive = passive_mode
	g.look_seed = 11
	squad.add(g)
	room.add_child(g)
	g.global_position = at
	var to: Vector3 = player.global_position - at
	var yaw: float = atan2(to.x, to.z)
	g.face(yaw)

	var l: Enemy = Enemy.new()
	l.config = loader_cfg
	l.passive = passive_mode
	l.look_seed = 23
	squad.add(l)
	room.add_child(l)
	l.global_position = MgTeam.partner_offset(room.get_world_3d().direct_space_state, at, yaw, 0.9)
	l.face(yaw)

	var team: MgTeam = MgTeam.link(g, l)
	if not passive_mode:
		for e: Enemy in [g, l]:
			e.awareness = 1.0
			e.last_known = player.global_position
			e._enter(Enemy.State.COMBAT)
	return [g, l, team]


func _place_player(at: Vector3, look: Vector3) -> void:
	player.global_position = at
	player.velocity = Vector3.ZERO
	var to: Vector3 = look - at
	player.set_view(atan2(-to.x, -to.z), 0.0)


func _wait_for(cond: Callable, seconds: float) -> bool:
	for i: int in int(seconds * 60.0):
		if cond.call():
			return true
		await wait_physics_frames(1)
	return cond.call()


func test_mg42_team_assets_and_map_spawns() -> void:
	assert_eq(gunner_cfg.mg_role, EnemyConfig.MgRole.GUNNER)
	assert_eq(loader_cfg.mg_role, EnemyConfig.MgRole.LOADER)
	_place_player(Vector3(0, 0, -8), Vector3(0, 1, 8))
	var pair: Array = _spawn_pair(Vector3(0, 0, 8), true)
	var g: Enemy = pair[0]
	var l: Enemy = pair[1]
	var team: MgTeam = pair[2]
	await wait_physics_frames(2)
	assert_not_null(g.mg, "Gunner MgBrain initialized")
	assert_not_null(l.mg, "Loader MgBrain initialized")
	assert_eq(g.mg.team, team)
	assert_eq(l.mg.team, team)
	assert_true(g.body.gun.scene_file_path.ends_with("mg42.gltf"), "Gunner carries bare MG42")
	assert_true(l.body.gun.scene_file_path.ends_with("mg42_ammo_box.gltf"), "Loader carries Patronenkasten ammo crate")
	assert_true(ResourceLoader.exists("res://assets/weapons/enemy/mg42_tripod.gltf"), "tripod asset exists")
	# Sandbox spawns across all three maps + pick_role weight check.
	var c: RollingSpawnConfig = RollingSpawnConfig.new()
	c.gunman_weight = 0.0
	c.enforcer_weight = 0.0
	c.red_pole_weight = 0.0
	c.mg42_team_weight = 1.0
	assert_eq(c.pick_role(0.5), "mg42_gunner")
	for lv: String in ["chinatown", "hotel", "jungle", "island"]:
		var sc: RollingSpawnConfig = load("res://data/levels/%s_spawns.tres" % lv) as RollingSpawnConfig
		assert_gt(sc.mg42_team_weight, 0.0, "%s spawns MG42 teams" % lv)


func test_never_fires_while_carrying_then_stationary_and_pins_open_area() -> void:
	# Start player in the open; spawn pair 18 m away with clear lane.
	_place_player(Vector3(0, 0, -6), Vector3(0, 1, 12))
	var pair: Array = _spawn_pair(Vector3(0, 0, 12))
	var g: Enemy = pair[0]
	var l: Enemy = pair[1]
	var team: MgTeam = pair[2]
	# Immediately after spawn (CARRYING / DEPLOYING), ZERO rounds may be fired!
	await wait_physics_frames(45)
	assert_ne(team.phase, MgTeam.Phase.DEPLOYED, "still setting up (setup_time = %.2f s)" % gunner_cfg.mg_setup_time)
	assert_eq(team.rounds_fired, 0, "never fires before the MG42 is set down")
	# Wait until set down and firing sustained bursts.
	var deployed: bool = await _wait_for(func() -> bool: return team.phase == MgTeam.Phase.DEPLOYED, 5.0)
	assert_true(deployed, "crew set down the tripod and deployed (phase=%d)" % team.phase)
	assert_not_null(team.emplacement, "MgEmplacement spawned on the ground")
	assert_true(team.emplacement.belt_connected, "brass feed belt connected from ammo crate")
	var g_pos_deployed: Vector3 = g.global_position
	var l_pos_deployed: Vector3 = l.global_position
	var start_hp: float = player.health
	var fired: bool = await _wait_for(func() -> bool: return team.rounds_fired >= 15, 4.0)
	assert_true(fired, "ripped sustained MG42 fire once deployed (rounds=%d)" % team.rounds_fired)
	# Both men are stationary targets while deployed!
	assert_lt(g.global_position.distance_to(g_pos_deployed), 0.25, "Gunner is stationary while firing")
	assert_lt(l.global_position.distance_to(l_pos_deployed), 0.45, "Loader stays kneeling beside the gun")
	assert_true(player.health < start_hp or player.suppression > 0.15,
			"sustained MG42 fire pressures the operative in open ground (hp=%.1f supp=%.2f)" % [player.health, player.suppression])


func test_flanking_outside_firing_arc_stops_fire_and_forces_pack_up() -> void:
	_place_player(Vector3(0, 0, -6), Vector3(0, 1, 10))
	var pair: Array = _spawn_pair(Vector3(0, 0, 10))
	var g: Enemy = pair[0]
	var team: MgTeam = pair[2]
	assert_true(await _wait_for(func() -> bool: return team.rounds_fired >= 5, 6.0), "deployed and firing")
	# Flank directly behind the tripod's ±55 deg firing sector!
	_place_player(Vector3(0, 0, 14.5), Vector3(0, 1, 10))
	await wait_physics_frames(15)
	var rounds_after_flank: int = team.rounds_fired
	await wait_physics_frames(60)
	assert_eq(team.rounds_fired, rounds_after_flank, "cannot fire behind its bipod/tripod traverse arc")
	assert_true(await _wait_for(func() -> bool: return team.phase == MgTeam.Phase.PACKING or team.packs > 0, 4.5),
			"flanked crew packs up to reposition (phase=%d packs=%d)" % [team.phase, team.packs])
	assert_true(g.alive)


func test_crew_interplay_loader_death_and_takeover() -> void:
	# Part A: Killing Loader BEFORE setup denies immediate ammo -> Gunner enters RETRIEVING_AMMO.
	_place_player(Vector3(0, 0, -8), Vector3(0, 1, 11))
	var pair_a: Array = _spawn_pair(Vector3(0, 0, 11))
	var g_a: Enemy = pair_a[0]
	var l_a: Enemy = pair_a[1]
	var team_a: MgTeam = pair_a[2]
	await wait_physics_frames(4)
	l_a.die(null, &"head")
	await wait_physics_frames(10)
	assert_eq(team_a.phase, MgTeam.Phase.RETRIEVING_AMMO, "Gunner must retrieve dropped ammo crate when Loader dies in transit")
	assert_eq(team_a.rounds_fired, 0, "cannot fire without ammo")
	g_a.queue_free()
	l_a.queue_free()
	await wait_physics_frames(4)

	# Part B: Killing Gunner AFTER setup leaves MG42 mounted on tripod -> Loader takes over!
	var pair_b: Array = _spawn_pair(Vector3(0, 0, 11))
	var g_b: Enemy = pair_b[0]
	var l_b: Enemy = pair_b[1]
	var team_b: MgTeam = pair_b[2]
	assert_true(await _wait_for(func() -> bool: return team_b.phase == MgTeam.Phase.DEPLOYED, 5.5), "team B deployed")
	g_b.die(null, &"head")
	await wait_physics_frames(4)
	assert_not_null(team_b.emplacement, "tripod remains on ground")
	assert_true(team_b.emplacement.abandoned, "MG42 stays mounted on tripod after Gunner dies")
	assert_true(team_b.takeover_pending, "surviving Loader moves to take over the MG42")
	var took_over: bool = await _wait_for(func() -> bool: return team_b.takeovers >= 1, 4.0)
	assert_true(took_over, "Loader climbed onto the abandoned MG42 and took over")
	assert_eq(team_b.gunner, l_b, "Loader is now the active Gunner")
	assert_false(team_b.emplacement.abandoned, "abandoned static copy hidden once Loader mans it")
	var before_r: int = team_b.rounds_fired
	assert_true(await _wait_for(func() -> bool: return team_b.rounds_fired > before_r + 3, 4.0),
			"Loader resumes firing the mounted MG42 solo")
