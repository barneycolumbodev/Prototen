extends GutTest
## Real player, capsules, shoulder input, grenades and rail rounds in Range 7.

var room: TestRoom
var player: Player
var team: Squad
var cuff: Switchback


func before_each() -> void:
	room = preload("res://src/levels/test_room.tscn").instantiate() as TestRoom
	add_child_autofree(room)
	room.shooting_range.clear_targets()
	player = room.player
	cuff = player.augments.switchback
	player.global_position = Vector3(0, 0, 9)
	player.set_view(0.0, -0.045)
	player.reset_camera_smoothing()
	team = Squad.new()
	room.add_child(team)
	team.set_player(player)
	await wait_physics_frames(5)


func after_each() -> void:
	Input.action_release(&"clinch")
	TimeControl.reset()
	Ballistics.clear()
	Grenades.clear()


func _man(z: float, role := "gunman") -> Enemy:
	var man := Enemy.new()
	man.config = load("res://data/enemies/%s.tres" % role) as EnemyConfig
	man.passive = true
	man.look_seed = 8
	team.add(man)
	room.add_child(man)
	man.global_position = Vector3(0, 0, z)
	man.face(0.0)
	return man


func _rb() -> void:
	Input.action_press(&"clinch")
	await wait_physics_frames(2)
	Input.action_release(&"clinch")
	await wait_physics_frames(2)


func test_full_loadout_retains_both_hands_and_selection_across_swap() -> void:
	var lo := preload("res://data/body/loadout_default.tres").copy()
	lo.install(LoadoutStore.LIBRARY.find(&"bw6_fan_shield"))
	player.apply_loadout(lo)
	var aug := player.augments
	assert_eq(aug.parts.size(), 3)
	aug.select(2)
	aug.use_selected()
	aug.select(3)
	aug.use_selected()
	var man := _man(0.0)
	await wait_physics_frames(4)
	assert_eq(player.clinch.prompt, &"swap")
	await _rb()
	assert_almost_eq(player.global_position.z, 0.0, 0.01)
	assert_almost_eq(man.global_position.z, 9.0, 0.01)
	assert_eq(aug.selected, 3)
	assert_same(player.hands[&"left"], aug.part(3))
	assert_same(player.hands[&"right"], aug.part(2))
	assert_lt(player.camera_lag.length(), 0.01)
	assert_lt(player.look_velocity.length(), 1.0)
	assert_gt(-player.camera().global_basis.z.dot(Vector3.BACK), 0.98)
	assert_false(cuff.feedback.arm.visible)
	player.apply_loadout(lo.copy())
	await _rb()
	assert_almost_eq(player.global_position.z, 0.0, 0.01)
	assert_false(cuff.can_start())


func test_no_selected_actives_and_a_second_swap_after_refill() -> void:
	player.apply_loadout(BodyLoadout.new())
	assert_eq(player.augments.selected, 0)
	assert_true(player.augments.parts.is_empty())
	var man := _man(0.0)
	await wait_physics_frames(3)
	await _rb()
	assert_almost_eq(man.global_position.z, 9.0, 0.01)
	assert_false(cuff.can_start())
	await wait_physics_frames(40)
	cuff.advance_cooldown(4.0)
	assert_true(cuff.can_start())
	await _rb()
	assert_almost_eq(player.global_position.z, 9.0, 0.01)
	assert_almost_eq(man.global_position.z, 0.0, 0.01)


func test_obstruction_unsafe_arrival_and_emp_spend_nothing() -> void:
	var man := _man(0.0)
	var block := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.4, 2, 0.5)
	collision.shape = shape
	block.add_child(collision)
	block.position = Vector3(0, 1, 4)
	room.add_child(block)
	await wait_physics_frames(2)
	assert_null(cuff.acquire())
	await _rb()
	assert_null(cuff.target)
	assert_eq(cuff.charge_fraction(), 1.0)
	# Clear sight, but only the man's 30 cm radius fits by the wall.
	block.global_position = Vector3(0.54, 1, 0)
	await wait_physics_frames(2)
	assert_null(cuff.acquire())
	await _rb()
	assert_null(cuff.target)
	assert_eq(cuff.charge_fraction(), 1.0)
	block.queue_free()
	player.augments.emp(2.0, 0.0)
	await _rb()
	assert_eq(cuff.charge_fraction(), 1.0)
	assert_almost_eq(player.global_position.z, 9.0, 0.01)
	assert_almost_eq(man.global_position.z, 0.0, 0.01)


func test_grenadier_inherits_his_own_landing_ring() -> void:
	var hp := player.health
	var man := _man(-6.0, "grenadier")
	man.config = man.config.duplicate() as EnemyConfig
	man.config.lob_scatter = 0.0
	await wait_physics_frames(4)
	man.sees_player = true
	man._seen_for = 3.0
	man._try_lob(player)
	assert_eq(man.lobs, 1)
	await wait_physics_frames(65)
	assert_eq(cuff.hazard(), "INCOMING")
	await _rb()
	assert_true(cuff.feedback.arm.visible)
	assert_true(man.alive)
	await wait_physics_frames(43)
	assert_false(man.alive)
	assert_lt(Grenades.last_burst.distance_to(man.last_lob_target), 0.5)
	assert_almost_eq(player.global_position.z, -6.0, 0.01)
	assert_eq(player.health, hp)


func test_warning_does_not_flicker_at_the_edge_of_a_pulsing_ring() -> void:
	var ring := GrenadierLob.mark(room, player.global_position + Vector3.RIGHT * 1.9, 2.0, 1.0)
	ring.scale = Vector3(1.6, 0.02, 1.6)
	assert_eq(cuff.hazard(), "INCOMING")
	ring.position.x += 0.2
	assert_eq(cuff.hazard(), "")


func test_airborne_hunter_finishes_its_charge_on_the_swapped_guard() -> void:
	var guard := _man(0.0)
	var bot := HunterKiller.spawn(room, team, Vector3(5, 0, -4.5), HunterKiller.AIR_ROLE)
	var hp := player.health
	await wait_physics_frames(57)
	assert_eq(cuff.hazard(), "RAIL LOCK")
	assert_eq(bot.state, HunterKiller.State.FLIGHT)
	assert_lt(bot._charge, bot.config.cannon.charge_time - bot.config.lock_seconds)
	await _rb()
	assert_true(guard.alive)
	await wait_physics_frames(40)
	assert_false(guard.alive)
	assert_eq(player.health, hp)


func test_swapping_the_flyer_takes_its_altitude_and_breaks_its_charge() -> void:
	var bot := HunterKiller.spawn(room, team, Vector3(0, 0, -3), HunterKiller.AIR_ROLE)
	await wait_physics_frames(45)
	var old := player.global_position
	var aim := player.camera().global_position.direction_to(bot.chest_position())
	player.set_view(atan2(-aim.x, -aim.z), asin(aim.y))
	# The player can stand here and see the flyer. Its 2.38 m body can't fit.
	var roof := StaticBody3D.new()
	var ceiling := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.6, 0.2, 0.6)
	ceiling.shape = shape
	roof.add_child(ceiling)
	room.add_child(roof)
	roof.global_position = old + Vector3.UP * 2.15
	await _rb()
	assert_almost_eq(player.global_position.z, old.z, 0.01)
	assert_eq(cuff.charge_fraction(), 1.0)
	roof.queue_free()
	await wait_physics_frames(2)
	var at := bot.global_position
	await _rb()
	assert_gt(at.y, 2.0)
	assert_lt(player.global_position.distance_to(at), 0.3)
	assert_lt(bot.global_position.distance_to(old), 0.2, "%s -> %s" % [old, bot.global_position])
	assert_eq(bot.state, HunterKiller.State.STAGGER)
	assert_eq(bot._charge, 0.0)
	assert_true(Engine.time_scale == 1.0)
