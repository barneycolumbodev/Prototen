extends GutTest
## Real player, capsules, LB, grenades and rail rounds in Range 7.

var room: TestRoom
var player: Player
var team: Squad
var cuff: Switchback


func before_each() -> void:
	room = preload("res://src/levels/test_room.tscn").instantiate() as TestRoom
	add_child_autofree(room)
	room.shooting_range.clear_targets()
	player = room.player
	_wear([&"xs4_switchback"])
	player.global_position = Vector3(0, 0, 9)
	player.set_view(0.0, -0.045)
	player.reset_camera_smoothing()
	team = Squad.new()
	room.add_child(team)
	team.set_player(player)
	await wait_physics_frames(5)


func after_each() -> void:
	Input.action_release(&"active_use")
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


func _wear(actives: Array[StringName]) -> void:
	var lo := BodyLoadout.new()
	for id: StringName in [&"sa2_synaptic_accelerator"] + actives:
		lo.install(LoadoutStore.LIBRARY.find(id))
	player.apply_loadout(lo)
	cuff = player.augments.switchback


## Hold LB long enough to mark, then let go.
func _lb(held := 10) -> void:
	Input.action_press(&"active_use")
	await wait_physics_frames(held)
	Input.action_release(&"active_use")
	await wait_physics_frames(3)


func test_nothing_shows_until_lb_is_held_and_rb_never_swaps() -> void:
	var man := _man(0.0)
	await wait_physics_frames(5)
	assert_eq(player.clinch.prompt, &"")
	assert_false(cuff.sight.visible)
	assert_null(cuff.target)
	Input.action_press(&"clinch")
	await wait_physics_frames(3)
	Input.action_release(&"clinch")
	await wait_physics_frames(3)
	assert_almost_eq(man.global_position.z, 0.0, 0.05, "RB does nothing at range")
	Input.action_press(&"active_use")
	await wait_physics_frames(12)
	assert_true(cuff.sight.visible)
	assert_eq(cuff.target, man)
	assert_eq(cuff.charge_fraction(), 1.0, "looking is free")
	# Look away before letting go: the swap is called off for nothing.
	player.set_view(PI * 0.5, 0.0)
	await wait_physics_frames(3)
	Input.action_release(&"active_use")
	await wait_physics_frames(3)
	assert_almost_eq(man.global_position.z, 0.0, 0.05)
	assert_eq(cuff.charge_fraction(), 1.0)
	_wear([])
	await wait_physics_frames(2)
	assert_null(player.augments.switchback, "not equipped, not there")


func test_a_busy_left_hand_and_the_selection_survive_a_swap() -> void:
	var lo := preload("res://data/body/loadout_default.tres").copy()
	lo.remove(&"gx4_gauss_arm")
	lo.install(LoadoutStore.LIBRARY.find(&"bw6_fan_shield"))
	lo.install(LoadoutStore.LIBRARY.find(&"xs4_switchback"))
	player.apply_loadout(lo)
	var aug := player.augments
	cuff = aug.switchback
	assert_eq(aug.parts.size(), 3)
	aug.select(2)
	aug.use_selected()
	aug.select(3)
	var man := _man(0.0)
	await wait_physics_frames(4)
	await _lb()
	assert_almost_eq(player.global_position.z, 0.0, 0.01)
	assert_almost_eq(man.global_position.z, 9.0, 0.01)
	assert_eq(aug.selected, 3)
	assert_same(player.hands[&"left"], aug.part(2))
	assert_lt(player.camera_lag.length(), 0.01)
	assert_lt(player.look_velocity.length(), 1.0)
	assert_gt(-player.camera().global_basis.z.dot(Vector3.BACK), 0.98)
	assert_false(cuff.feedback.arm.visible)
	player.apply_loadout(lo.copy())
	cuff = aug.switchback
	await _lb()
	assert_almost_eq(player.global_position.z, 0.0, 0.01)
	assert_false(cuff.can_start(), "changing kit doesn't refill it")


func test_a_second_swap_after_refill() -> void:
	var man := _man(0.0)
	await wait_physics_frames(3)
	await _lb()
	assert_almost_eq(man.global_position.z, 9.0, 0.01)
	assert_false(cuff.can_start())
	await wait_physics_frames(40)
	cuff.advance_cooldown(4.0)
	assert_true(cuff.can_start())
	await _lb()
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
	await _lb()
	assert_null(cuff.target)
	assert_eq(cuff.charge_fraction(), 1.0)
	# Clear sight, but only the man's 30 cm radius fits by the wall.
	block.global_position = Vector3(0.54, 1, 0)
	await wait_physics_frames(2)
	assert_null(cuff.acquire())
	assert_true(cuff.no_room)
	await _lb()
	assert_null(cuff.target)
	assert_eq(cuff.charge_fraction(), 1.0)
	block.queue_free()
	player.augments.emp(2.0, 0.0)
	await _lb()
	assert_eq(cuff.charge_fraction(), 1.0)
	assert_almost_eq(player.global_position.z, 9.0, 0.01)
	assert_almost_eq(man.global_position.z, 0.0, 0.01)


func test_grenadier_inherits_his_own_landing_ring() -> void:
	var hp := player.health
	var man := _man(-6.0, "grenadier")
	man.config = man.config.duplicate() as EnemyConfig
	man.config.lob_scatter = 0.0
	Explosion.rng().seed = 5  # no stray fragment twelve metres out
	await wait_physics_frames(4)
	man.sees_player = true
	man._seen_for = 3.0
	man._try_lob(player)
	assert_eq(man.lobs, 1)
	await wait_physics_frames(65)
	assert_eq(cuff.hazard(), "INCOMING")
	await _lb(3)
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
	await _lb(3)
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
	await _lb(3)
	assert_almost_eq(player.global_position.z, old.z, 0.01)
	assert_eq(cuff.charge_fraction(), 1.0)
	roof.queue_free()
	await wait_physics_frames(2)
	var at := bot.global_position
	await _lb(3)
	assert_gt(at.y, 2.0)
	assert_lt(player.global_position.distance_to(at), 0.3)
	assert_lt(bot.global_position.distance_to(old), 0.2, "%s -> %s" % [old, bot.global_position])
	assert_eq(bot.state, HunterKiller.State.STAGGER)
	assert_eq(bot._charge, 0.0)
	assert_true(Engine.time_scale == 1.0)
