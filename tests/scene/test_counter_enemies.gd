extends "res://tests/scene/survival_fixture.gd"


func test_marksman_must_reacquire_a_full_glint_after_losing_sight() -> void:
	var e := spawn("marksman")
	await wait_physics_frames(2)
	e._seen_for = 1.0
	e._shot_timer = 0.0
	e._try_fire(player, 0.8)
	assert_true(e.gear.sight.visible)
	assert_eq(e.ammo, e.config.magazine)
	e.sees_player = false
	e.gear.tick(0.1)
	assert_false(e.gear.sight.visible)
	e.sees_player = true
	e._try_fire(player, 0.8)
	assert_eq(e.ammo, e.config.magazine)
	e._try_fire(player, 0.06)
	assert_eq(e.ammo, e.config.magazine - 1)
	assert_false(e.gear.sight.visible)


func test_shield_blocks_the_front_and_leaves_the_back_open() -> void:
	var e := spawn("shield_man")
	await wait_physics_frames(3)
	shoot(e.body.chest_position())
	assert_eq(e.health, e.config.health)
	e.face(0.0)
	await wait_physics_frames(2)
	shoot(e.body.chest_position())
	assert_lt(e.health, e.config.health)
	var plate: FrontPlate = e.gear.plate
	AugHit.strike_surface(plate, PISTOL, player, plate.global_position, Vector3.BACK,
			10, 1, 500, DamageInfo.Type.BLADE, false)
	assert_false(plate.raised, "the whip pulls the shield aside")
	assert_gt(e.stun_left, 0.0)
	e.die(null, &"chest")
	assert_eq(plate.collision_layer, 0)


func test_emp_lob_static_drain_and_restart_lockout() -> void:
	var e := spawn("emp_specialist")
	await wait_physics_frames(3)
	assert_true(player.augments.link_jammed(player.global_position))
	assert_false(player.augments.link_jammed(e.global_position + Vector3.RIGHT * 16))
	var part: ActivePart = player.augments.part(1)
	part.toggle()
	assert_true(part.is_running())
	var reserve: float = player.body.power_j
	assert_true(EmpCharge.lob(e, player))
	var charge := get_tree().get_first_node_in_group(&"emp_charges") as EmpCharge
	assert_not_null(charge)
	assert_eq(player.body.emp_left, 0.0, "blue ring warns before discharge")
	player.global_position.x += 7.0
	charge._physics_process(charge.time)
	assert_true(part.is_running(), "leaving the ring avoids the pulse")
	assert_eq(player.body.power_j, reserve)
	player.global_position.x -= 7.0
	assert_true(EmpCharge.lob(e, player))
	charge = get_tree().get_nodes_in_group(&"emp_charges")[-1] as EmpCharge
	charge._physics_process(charge.time)
	assert_false(part.is_running())
	assert_eq(player.body.emp_left, 3.5)
	assert_eq(player.body.power_j, maxf(0.0, reserve - 25000))
	part.advance_cooldown(10.0)
	assert_false(part.can_start())
	for i: int in 36:
		player.augments._process(0.1)
	assert_eq(player.body.emp_left, 0.0)
	e.die(null, &"chest")
	assert_false(player.augments.link_jammed(e.global_position))


func test_jammer_stops_refill_until_shot_and_hold_accumulates_across_visits() -> void:
	var config := CFG.duplicate() as SurvivalConfig
	config.jammer_at = Vector3(2, 0, 10)
	config.drop_at = player.global_position
	var obj := WaveObjective.new()
	obj.setup(12, config, player)
	room.add_child(obj)
	await wait_physics_frames(3)
	var part: ActivePart = player.augments.part(1)
	part.charge = 0.0
	part.advance_cooldown(10)
	assert_eq(part.charge, 0.0)
	shoot(obj.global_position + Vector3.UP * 0.5, preload("res://data/weapons/rail_carbine.tres"))
	assert_true(obj.completed)
	part.advance_cooldown(10)
	assert_gt(part.charge, 0.0)
	var zone := WaveObjective.new()
	zone.setup(16, config, player)
	room.add_child(zone)
	zone._process(12.0)
	player.global_position.x += 8.0
	zone._process(20.0)
	assert_eq(zone.held, 12.0)
	player.global_position.x -= 8.0
	zone._process(13.0)
	assert_true(zone.completed)


func test_objective_settlement_clears_interference_and_pays_once() -> void:
	var run := start_run()
	var director: SurvivalDirector = run.director
	director.survival = CFG.duplicate() as SurvivalConfig
	director.survival.jammer_at = player.global_position + Vector3.BACK * 5.0
	director.survival.drop_at = player.global_position
	run.state.wave = 11
	run._next_wave()
	director.objective._process(0.1)
	assert_true(player.body.recharge_jammed)
	director.queue.clear()
	director._process(0.1)
	assert_false(player.body.recharge_jammed)
	assert_eq(run.state.economy.last_breakdown.objective, 0, "uncompleted jammer is optional")
	run.state.wave = 15
	run._next_wave()
	director.objective._process(25.0)
	director.queue.clear()
	director._process(0.1)
	assert_eq(run.state.economy.last_breakdown.objective, 120)
	var paid: int = run.state.economy.creds
	director._process(1.0)
	assert_eq(run.state.economy.creds, paid)
	await wait_physics_frames(2)
