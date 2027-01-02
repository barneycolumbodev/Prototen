extends "res://tests/scene/survival_fixture.gd"
## Real loadout, reticle, handoff and loss of control on the Range 7 lane.


func after_each() -> void:
	Input.action_release(&"active_use")
	Input.action_release(&"fire")
	super.after_each()


func _install(mark: int) -> RequisitionKey:
	player.input_enabled = true
	var kit := preload("res://data/body/loadout_default.tres").copy()
	var radio := CFG.item_by_id(&"rk8_requisition_key").active_at(mark)
	kit.install(radio)
	player.apply_loadout(kit)
	player.augments.select(kit.slot_of(radio.id))
	return player.augments.selected_part() as RequisitionKey


func test_mark_one_retargets_without_moving_the_operator_then_reverts() -> void:
	var key := _install(1)
	var bot := HunterKiller.spawn(room, squad, Vector3(2, 0, 11))
	var man := spawn("gunman", Vector3(2, 0, 5))
	var at := player.global_position
	await wait_physics_frames(3)
	key.toggle()
	await wait_until(func() -> bool: return bot.hacked, 1.2)
	assert_true(bot.hacked)
	assert_false(bot.is_in_group(&"enemies"))
	assert_false(bot.is_threat())
	assert_null(player.piloting)
	assert_eq(bot.link_duration, 30.0)
	assert_eq(key.charge, 0.0)
	await wait_until(func() -> bool: return not man.alive, 2.8)
	assert_false(man.alive)
	assert_lt(player.global_position.distance_to(at), 0.1)
	bot.link_left = 0.01
	await wait_physics_frames(3)
	assert_false(bot.hacked)
	assert_true(bot.is_in_group(&"aim_assist_targets"))
	assert_eq(bot.state, HunterKiller.State.STAGGER)


func test_lost_lock_costs_nothing_then_mark_two_drives_the_actual_cannon() -> void:
	var key := _install(2)
	var bot := HunterKiller.spawn(room, squad, Vector3(2, 0, 11))
	bot.set_physics_process(false)
	await wait_physics_frames(3)
	key.toggle()
	assert_eq(key.state, ActivePart.State.DEPLOYING)
	assert_true(player.weapon().stowed)
	player.set_view(0, 0)
	await wait_physics_frames(16)
	assert_false(bot.hacked)
	assert_false(player.weapon().stowed)
	assert_eq(key.charge, 1.0)
	player.set_view(PI, 0)
	var man := spawn("gunman", Vector3(2, 0, 1))
	await wait_physics_frames(5)
	Input.action_press(&"active_use")
	await wait_physics_frames(3)
	Input.action_release(&"active_use")
	var transfer := key._transfer
	await wait_until(func() -> bool: return transfer.arm.is_visible_in_tree(), 1.2)
	assert_not_null(transfer.arm.anim)
	assert_true(transfer.arm.is_visible_in_tree())
	assert_false(transfer.screen.visible)
	assert_false(bot.piloted)
	await wait_until(func() -> bool: return transfer.screen.visible, 0.8)
	assert_true(transfer.screen.visible)
	assert_false(transfer.arm.visible)
	assert_false(bot.piloted)
	await wait_until(func() -> bool: return bot.piloted, 0.9)
	assert_true(bot.piloted)
	assert_false(transfer.screen.visible)
	assert_null(transfer.cloud)
	assert_eq(player.piloting, bot)
	assert_false(room.combat_hud.visible)
	var warm: bool = man.body.material.get_shader_parameter(&"hk09_ir")
	assert_true(warm)
	assert_eq(bot.link_duration, 45.0)
	bot.set_physics_process(true)
	Input.action_press(&"fire")
	# Two or three blades as a rule. One in an arm, and it's four.
	await wait_until(func() -> bool: return not man.alive, 0.5)
	assert_false(man.alive)
	assert_lt((bot as Executioner).rack, 40.0, "the arm gun has spent blades")
	Input.action_press(&"active_use")
	await wait_physics_frames(4)
	assert_null(player.piloting)
	assert_true(room.combat_hud.visible)
	assert_false(player.weapon().stowed)
	assert_true(player.visible)
	assert_lt(key.charge, 0.1)
	assert_false(key.is_running())


func test_mark_three_holds_until_the_pilot_lets_go_or_the_machine_goes_down() -> void:
	for down: bool in [false, true]:
		var key := _install(3)
		key.charge = 1.0
		var bot := HunterKiller.spawn(room, squad, Vector3(2, 0, 11))
		player.set_view(PI, 0)
		await wait_physics_frames(3)
		key.toggle()
		await wait_until(func() -> bool: return bot.piloted, 1.8)
		assert_eq(player.piloting, bot)
		assert_eq(key.hud_name(), "RK-8   PILOT", "no clock to read")
		# Two minutes of it. A Mk II is over in 45 seconds.
		bot.link_left -= 120.0
		await wait_physics_frames(30)
		assert_eq(player.piloting, bot)
		assert_eq(bot.link_share(), 1.0)
		if down:
			bot.restarted = true
			AugHit.strike(bot.chest, bot.config.cannon, player, bot.chest_position(), Vector3.FORWARD,
					90000.0, 0.0, 500.0, DamageInfo.Type.BALLISTIC, false)
			assert_false(bot.alive)
		else:
			Input.action_press(&"active_use")
			await wait_physics_frames(4)
			Input.action_release(&"active_use")
			assert_true(bot.alive)
			assert_false(bot.hacked)
		assert_null(player.piloting)
		await wait_physics_frames(4)
		assert_false(key.is_running())
		bot.queue_free()
		await wait_physics_frames(3)


func test_external_transfer_stays_in_the_world_and_emp_aborts_it() -> void:
	var key := _install(3)
	var bot := HunterKiller.spawn(room, squad, Vector3(2, 0, 11))
	var observer := Camera3D.new()
	room.add_child(observer)
	observer.make_current()
	await wait_physics_frames(4)
	key.toggle()
	var transfer := key._transfer
	await wait_until(func() -> bool: return is_instance_valid(transfer.cloud) and transfer.cloud.visible, 1.3)
	assert_true(observer.current)
	assert_false(transfer.screen.visible)
	assert_false(transfer.arm.visible)
	assert_gt(transfer._shell.get_child_count(), 0)
	assert_true(transfer.cloud.is_visible_in_tree())
	assert_eq(transfer.cloud.layers & player.camera().cull_mask, 0)
	assert_false(bot.piloted)
	assert_eq(bot.link_left, key.cfg.duration)
	player.augments.emp(0.2, 0.0)
	assert_false(bot.hacked)
	assert_null(transfer.cloud)
	assert_eq(transfer._shell.get_child_count(), 0)
	assert_true(player.visible and player.can_process())
	await wait_physics_frames(32)
	assert_null(player.piloting)
	assert_true(observer.current)


func test_drill_loans_the_key_and_releases_on_machine_loss_or_wave_stop() -> void:
	var installed := _install(1)
	installed.charge = 0.4
	var waves := room.wave_mode
	var kit := player.loadout
	for role: String in [HunterKiller.AIR_ROLE, HunterKiller.ROLE]:
		waves.start_drill()
		var bot := waves.hunter
		assert_eq(bot.flight != null, role == HunterKiller.AIR_ROLE)
		await wait_physics_frames(5)
		player.augments.use_selected()
		await wait_until(func() -> bool: return bot.piloted, 1.8)
		assert_eq(player.piloting, bot)
		assert_eq(bot.link_mark, 3)
		if bot.flight:
			AugHit.strike(bot._eye, bot.config.cannon, player, bot.head_position(), Vector3.UP,
					2000.0, 0.0, 500.0, DamageInfo.Type.BALLISTIC, false)
			assert_null(player.piloting)
			assert_false(bot.alive)
		waves.stop()
		assert_null(player.piloting)
		assert_eq(player.loadout, kit)
		assert_almost_eq(player.augments.selected_part().charge, 0.4, 0.02)
		await wait_physics_frames(4)


func test_survival_shares_one_slot_and_releases_the_pilot_before_the_drop() -> void:
	var director := SurvivalDirector.new()
	director.survival = CFG
	director.config = RollingSpawnConfig.new()
	director.config.min_distance = 5.0
	director.level = room
	director.player = player
	# The full-height west wall hides the entire frame.
	director.spawn_points = [Vector3(-12.0, 0.0, 6.0)]
	room.add_child(director)
	director.start()
	for wave: int in [6, 7]:
		director.begin_wave(wave)
		assert_eq(director.queue.count(HunterKiller.ROLE), 1)
		director.queue.assign([HunterKiller.ROLE])
		director._process(1.3)
		var machine := director.hunter
		assert_not_null(machine)
		if not machine:
			return
		assert_eq(machine.flight != null, wave == 7)
		assert_true(machine.hack(3, INF))
		# Another one due while you're in this one waits. It never takes the slot.
		machine.global_position = Vector3(2, 0.05, 11)
		machine.pilot.frame(0.0)
		assert_gte(director.pick_spawn(true, true), 0, "there's room for it")
		director.queue.assign([HunterKiller.ROLE])
		director._process(1.3)
		assert_eq(director.hunter, machine)
		assert_eq(player.piloting, machine)
		director.queue.clear()
		assert_eq(director.alive(), 1)
		assert_eq(director.left(), 0)
		director._process(0.1)
		assert_false(director.in_wave)
		assert_null(player.piloting)
		assert_eq(director.kills, 0)
		await wait_physics_frames(3)
