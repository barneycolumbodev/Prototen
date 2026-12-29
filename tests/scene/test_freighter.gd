extends GutTest
## Play the routes, test the throws at the rail and sabotage the consignment.
var ship: FreighterMap
var crossed: int
var splashed: int


func before_each() -> void:
	ship = (load("res://src/levels/freighter/freighter.tscn") as PackedScene).instantiate() as FreighterMap
	ship.autostart_spawns = false
	add_child_autofree(ship)
	await wait_physics_frames(10)
	ship.overboard.connect(func(_e: Enemy) -> void: crossed += 1)
	ship.splash.connect(func(_p: Vector3) -> void: splashed += 1)
	crossed = 0
	splashed = 0


func after_each() -> void:
	Input.action_release(&"clinch")
	TimeControl.set_slowmo(1.0)
	TimeControl.set_dilation(1.0, 1.0)
	TimeControl.set_window(1.0)


func test_deck_and_swells_can_be_culled_in_sections() -> void:
	var deck := ship.map_root.find_children("*_main", "MeshInstance3D", true, false)
	assert_gt(deck.size(), 8, "subdivide the original full-length batches")
	var triangles := 0
	for cell: MeshInstance3D in deck:
		var mesh := cell.mesh as ArrayMesh
		triangles += mesh.surface_get_array_index_len(0) / 3
	assert_eq(triangles, 91006, "retain every deck triangle")
	var ocean := ship.atmos.water as StormSea
	var tiles := ocean.find_children("*", "MeshInstance3D", false, false)
	assert_gt(tiles.size(), 1)
	var samples := 0
	for tile: MeshInstance3D in tiles:
		var plane := tile.mesh as PlaneMesh
		samples += (plane.subdivide_width + 1) * (plane.subdivide_depth + 1)
		assert_same(tile.material_override, ocean.mat)
		assert_true(tile.custom_aabb.has_point(plane.center_offset + Vector3.UP * 1.92))
		assert_true(tile.custom_aabb.has_point(plane.center_offset - Vector3.UP * 1.92))
	assert_eq(samples, 160 * 200, "same wave grid")


func test_both_levels_of_the_port_spine_and_starboard_passages_connect() -> void:
	await NavWait.ready(ship)
	assert_true(ship.player.is_on_floor())
	assert_eq(ship.spawn_points.size(), 26)
	assert_eq(ship.spawns_fixed, 0)
	var nav: RID = ship.get_world_3d().navigation_map
	for target: Array in [[-7.65,0,0],[-7.65,0,2.6],[7.65,-12,0],[7.65,12,0],
			[-13.6,3,0],[13.6,3,0],[0,0,0],[0,27,0],[0,36.5,0],[0,-34,0]]:
		var to := ChinatownMap.b2g(target)
		var path := NavigationServer3D.map_get_path(nav, ship.player_start, to, true)
		assert_false(path.is_empty())
		if not path.is_empty():
			assert_lt(path[-1].distance_to(to), 0.65, "path to %s" % [target])


func _man(at: Vector3) -> Enemy:
	var e := Enemy.new()
	e.position = at
	e.passive = true
	ship.add_child(e)
	return e


func test_launch_clears_the_clip_but_the_player_stays_aboard() -> void:
	var e := _man(Vector3(14,0.06,-7))
	await wait_physics_frames(5)
	ship.player.global_position = Vector3(14,0.05,-9)
	var stop := ship.player.move_and_collide(Vector3.RIGHT * 3.0)
	assert_not_null(stop)
	assert_lt(ship.player.global_position.x, 16.0)
	e.launch(Vector3(11,4,0), ship.player, 0.4, 12, 160, 1.0)
	await wait_physics_frames(35)
	assert_eq(crossed, 1)
	assert_eq(splashed, 0)
	assert_gt(e.global_position.x, 16.0)
	await wait_physics_frames(110)
	assert_eq(splashed, 1)
	assert_false(is_instance_valid(e))


func _tap_clinch() -> void:
	Input.action_press(&"clinch")
	await wait_physics_frames(2)
	Input.action_release(&"clinch")
	await wait_physics_frames(2)


func test_aiming_down_at_the_rail_picks_over_the_edge() -> void:
	var player := ship.player
	player.global_position = Vector3(14.1, 0.04, -7.0)
	player.set_view(-PI * 0.5, 0.0)
	player.reset_camera_smoothing()
	var e := _man(Vector3(15.5, 0.04, -7.0))
	await wait_physics_frames(5)
	await _tap_clinch()
	assert_eq(player.clinch.victim, e)
	await wait_physics_frames(12)
	player.global_position.x = 15.45
	player.set_view(-PI * 0.5, deg_to_rad(-40.0))
	await wait_physics_frames(3)
	assert_eq(player.clinch.throw_kind(), &"spike_ledge")
	await _tap_clinch()
	await wait_physics_frames(35)
	assert_eq(player.clinch.last_move, &"spike_ledge")
	assert_eq(crossed, 1)
	assert_true(e.tumble.is_loose())
	assert_true(e.alive)
	await wait_physics_frames(115)
	assert_eq(splashed, 1)
	assert_eq(player.clinch.kills, 1)
	assert_true(player.is_on_floor())


func test_living_throw_scores_once_when_it_hits_a_wave() -> void:
	await NavWait.ready(ship)
	ship.wave_mode.start()
	var e := ship.wave_mode._spawn("gunman", Vector3(-14,0.03,7))
	e.passive = true
	await wait_physics_frames(5)
	assert_true(e.clinch_grab(ship.player))
	e.clinch_hurl(Vector3(-12,4,0), Vector3(0,1,3), ship.player, load("res://data/player/clinch_default.tres") as ClinchConfig)
	await wait_physics_frames(38)
	assert_eq(crossed, 1)
	assert_true(e.alive)
	assert_true(e.tumble.is_loose())
	assert_eq(splashed, 0)
	await wait_physics_frames(119)
	assert_eq(splashed, 1)
	assert_eq(ship.wave_mode.kills, 1)
	assert_false(is_instance_valid(e))


func test_mesh_arm_throw_and_chip_case_impact() -> void:
	var e := _man(Vector3(14.3, 0.03, 3))
	var cargo := ship.cases[1]
	var target := _man(cargo.position + Vector3(0, -0.95, 3))
	await wait_physics_frames(5)
	assert_true(e.seize(ship.player))
	e.release(Vector3(13, 3, 0), ship.player)
	assert_true(target.clinch_grab(ship.player))
	target.clinch_hurl(Vector3(0, 1.5, -13), Vector3.RIGHT * 2.0, ship.player,
			load("res://data/player/clinch_default.tres") as ClinchConfig)
	await wait_physics_frames(35)
	assert_false(cargo.intact)
	assert_true(ship.cases[0].intact)
	assert_eq(crossed, 1)
	await wait_physics_frames(110)
	assert_eq(splashed, 1)
	assert_false(is_instance_valid(e))


func test_shooting_both_cases_and_killing_lam_then_restarting() -> void:
	await NavWait.ready(ship)
	ship.player.invulnerable = true
	ship.wave_mode.use_seed(102)
	ship.wave_mode.start()
	await wait_physics_frames(44)
	assert_not_null(ship.broker)
	assert_eq(ship.cases.size(), 2)
	if ship.broker == null:
		return
	assert_true(ship.broker.config.officer)
	var gun := load("res://data/weapons/pistol_57.tres") as WeaponData
	for cargo: ChipCase in ship.cases:
		var origin := cargo.position + Vector3(0,.3,2)
		assert_true(cargo.intact)
		Ballistics.fire(gun, origin, Vector3.FORWARD, ship.player)
		await wait_physics_frames(3)
		assert_false(cargo.intact)
	ship.broker.die(null, &"chest", &"impact", ship.player)
	assert_true(ship.broker_dead)
	assert_true(ship.wave_mode.running)
	ship.wave_mode.stop()
	ship.wave_mode.start()
	await wait_physics_frames(42)
	assert_false(ship.broker_dead)
	assert_true(ship.cases[0].intact and ship.cases[1].intact)


func test_survival_uses_the_gantry_and_keeps_the_normal_director() -> void:
	await NavWait.ready(ship)
	var cfg := load(ship.survival_config_path()) as SurvivalConfig
	var d := cfg.base.doctrines[0]
	await ship.start_survival(d, cfg.base.starter_weapons[0], d.starter_actives[0], 586)
	await wait_until(func() -> bool: return ship.survival.director.spawned_total > 0, 5.0)
	assert_eq(ship.survival.config.landmark, "THE GANTRY")
	assert_null(ship.broker)
	assert_gt(ship.survival.director.spawned_total, 0)
