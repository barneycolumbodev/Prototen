extends "res://tests/scene/survival_fixture.gd"


func test_each_boss_has_its_own_entrance_rage_and_kneel_lines() -> void:
	var seen: Array[String] = []
	for role: String in CFG.bosses:
		var config := load("res://data/enemies/%s.tres" % role) as EnemyConfig
		var prefix: String = config.boss.callout_prefix
		assert_false(seen.has(prefix), role)
		seen.append(prefix)
		for situation: String in ["intro", "rage", "kneel"]:
			assert_has(VoiceLines.LINES, StringName(prefix + "_" + situation))


func test_straw_sandal_exposes_himself_on_damage_thermal_and_throw() -> void:
	var e := spawn("straw_sandal")
	var b := e.boss as StrawSandal
	await wait_physics_frames(3)
	b.act(0.1)
	assert_true(b.cloaked)
	shoot(e.body.chest_position())
	assert_false(b.cloaked, "a hit breaks the shroud")
	b.act(b.cfg.reveal_seconds + 0.1)
	assert_true(b.cloaked)
	var kit: BodyLoadout = player.loadout.copy()
	kit.install(LoadoutStore.LIBRARY.find(&"ir3_thermographic_retinas"))
	player.apply_loadout(kit)
	b.act(0.1)
	assert_false(b.cloaked, "thermal retinas track him")
	b._cool_cannon = 0.0
	b.decide()
	assert_eq(b.phase, BossBrain.Phase.THROW)
	b.act(0.7)
	assert_eq(b.shots, 1)
	e.die(null, &"chest")
	assert_true(b.is_down())
	assert_false(b.cloaked)
	await wait_physics_frames(2)


func test_overwatch_reports_contact_and_breaking_link_disorients_escorts() -> void:
	var e := spawn("white_paper_fan")
	var ally := spawn("gunman", Vector3(5, 0, 10))
	ally.sees_player = false
	ally.last_known = Vector3.INF
	var b := e.boss as WhitePaperFan
	await wait_physics_frames(3)
	b.act(0.1)
	assert_true(b.drone.beam.visible)
	assert_eq(ally.last_known, player.global_position)
	assert_lt(b.damage_scale(), 1.0)
	b.act(1.0)
	assert_gt(b.drone.shots, 0)
	await wait_physics_frames(2)
	shoot(b.drone.global_position, preload("res://data/weapons/rail_carbine.tres"))
	assert_false(b.linked())
	assert_eq(b.damage_scale(), 1.0)
	assert_gt(ally.stun_left, 0.0)
	assert_false(b.drone.beam.visible)


func test_vanguard_blocks_light_rounds_and_opens_after_burst() -> void:
	var e := spawn("vanguard")
	var b := e.boss as Vanguard
	await wait_physics_frames(3)
	var hp: float = e.health
	shoot(e.body.chest_position())
	var blocked: float = hp - e.health
	assert_gt(blocked, 0.0, "blunt impact")
	assert_lt(blocked, 3.0)
	b.decide()
	assert_eq(b.phase, BossBrain.Phase.BURST)
	for i: int in 160:
		e._act(1.0 / 60.0)
		if b.phase == BossBrain.Phase.VENT:
			break
	assert_eq(b.phase, BossBrain.Phase.VENT)
	assert_false(b.plate.raised)
	shoot(e.body.chest_position())
	assert_gt(hp - e.health, blocked + 5.0)
	b.act(b.cfg.vent_seconds + 0.1)
	await wait_physics_frames(2)
	assert_true(b.plate.raised)
	hp = e.health
	var eye: Vector3 = player.camera().global_position
	Ballistics.fire(e.config.weapon, eye, eye.direction_to(e.body.chest_position()), player,
			Vector3.INF, 0, 0.85, Color.CYAN, 1.0, 1.0, true)
	assert_gt(hp - e.health, blocked + 5.0, "a returned burst penetrates the closed plate")


func test_vanguard_execution_unlocks_victory_and_records_the_run() -> void:
	var run := start_run()
	run.state.wave = 19
	run._next_wave()
	var boss: Enemy = run.director.boss
	run.director.queue.clear()
	boss.die(null, &"chest")
	assert_true(boss.boss.is_down())
	assert_eq(run.director.left(), 1, "the execution is still required")
	boss.boss.execution.script_start()
	await wait_until(func() -> bool: return run.terminal_screen.deciding, 15.0)
	assert_true(run.terminal_screen.deciding)
	assert_false(RadioDirector.terminal_open, "the Handler waits for the Endless choice")
	assert_false(player.invulnerable, "the execution released the camera")
	run.terminal_screen.deploy_next_wave()
	assert_true(get_tree().paused, "Start cannot bypass the choice")
	run.terminal_screen.choose_end(false)
	assert_true(run.over and run.state.victory)
	assert_true(run.over_screen.visible)
	assert_false(player.dead)
	var profile := RunProfile.new(PROFILE)
	assert_eq(profile.map_best_wave("test_room"), 20)
	assert_gt(profile.map_records["test_room"].fastest_wave20_sec, 0.0)


func test_endless_keeps_the_core_and_kit_and_deploys_21() -> void:
	var run := start_run()
	run.state.wave = 20
	run._on_wave_cleared(20)
	run._wait = -1.0
	run._open_terminal()
	var term: TerminalScreen = run.terminal_screen
	term._open_time -= 500
	var press := InputEventAction.new()
	press.pressed = true
	press.action = &"ui_right"
	term._input(press)
	press.action = &"ui_accept"
	term._input(press)
	assert_true(run.state.endless and term.visible)
	assert_true(RadioDirector.terminal_open)
	assert_eq(term.boss_offer.item.id(), &"lc6_lorentz_catcher")
	assert_true(term.salvage_boss_core())
	term.deploy_next_wave()
	run._process(4.0)
	assert_eq(run.director.wave, 21)
	assert_true(run.director.in_wave)
	assert_false(run.over)
	await wait_physics_frames(2)
