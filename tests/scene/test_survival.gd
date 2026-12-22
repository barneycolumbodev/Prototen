extends GutTest
## Survival 2.0 on the Chinatown docks (docs/design.md §8; Plan 2026 W2), played
## through: the Track kit & finite reserve ammo go on the player, wave 1 comes
## in out of sight, clearing it opens the 3-offer Field Terminal, claiming an
## offer changes the run, deploying starts wave 2, wave 5 brings the Incense
## Master and his Boss Core (with Frame Adapter), and death ends the run.

const TEST_PROFILE: String = "user://test_survival_scene_profile.cfg"

var map: ChinatownMap
var cfg: SurvivalConfig = preload("res://data/run/survival.tres")


func before_all() -> void:
	# The Field Terminal pauses the tree: GUT's waits must keep running, the map must not.
	process_mode = Node.PROCESS_MODE_ALWAYS


func before_each() -> void:
	if FileAccess.file_exists(TEST_PROFILE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PROFILE))
	map = (load("res://src/levels/chinatown/chinatown.tscn") as PackedScene).instantiate() as ChinatownMap
	map.autostart_spawns = false
	map.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child_autofree(map)
	await wait_physics_frames(10)


func after_each() -> void:
	get_tree().paused = false
	if FileAccess.file_exists(TEST_PROFILE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PROFILE))


func _start() -> SurvivalRun:
	var phantom: Doctrine = cfg.doctrine_named("Phantom")
	var mp5: WeaponData = cfg.starter_weapons[1]
	await map.start_survival(phantom, mp5, phantom.starter_actives[0], 42)
	await wait_physics_frames(2)
	map.survival.profile_path = TEST_PROFILE
	return map.survival


func _kill_all(run: SurvivalRun) -> void:
	for e: Enemy in run.director.enemies:
		if is_instance_valid(e) and e.alive:
			e.die(null, &"chest")


func test_kit_goes_on_the_player() -> void:
	var run: SurvivalRun = await _start()
	assert_not_null(run)
	assert_null(map.wave_mode, "no Sandbox spawner in a run")
	var w: PlayerWeapon = map.player.weapon()
	assert_eq(w.slots.size(), 1, "one gun")
	assert_eq(w.data.display_name, cfg.starter_weapons[1].display_name)
	assert_false(w.data.infinite_reserve, "Survival uses finite reserve ammo")
	assert_true(cfg.starter_weapons[1].infinite_reserve, "original .tres stays infinite for Sandbox")
	var acts: Array[ActivePartData] = map.player.loadout.actives()
	assert_eq(acts.size(), 2)
	assert_eq(acts[0].id, RunState.REFLEX)
	assert_eq(map.player.augments.selected, 2)
	assert_true(map.player.augments.part(1).can_start())
	assert_eq(acts[1].charge_max, 4.0, "TC-4 Mk I: 4 s")
	assert_true(map.player.body.is_online(&"tc4_thermoptic_shroud"), "Phantom body runs TC-4")
	assert_true(map.player.augments.status.locked, "the loadout screen can't change the body")


func test_a_wave_clears_into_a_drop_then_the_next_wave() -> void:
	var run: SurvivalRun = await _start()
	await wait_until(func() -> bool: return run.director.in_wave, 5.0)
	assert_eq(run.state.wave, 1)
	var expected: int = run.director.queue.size()
	assert_between(expected, 3, 5)
	await wait_until(func() -> bool: return run.director.queue.is_empty(), 15.0)
	assert_eq(run.director.spawned_total, expected, "the whole wave came in")
	var cam: Vector3 = map.player.camera().global_position
	for e: Enemy in run.director.enemies:
		assert_gte(e.global_position.distance_to(map.player.global_position), run.spawn_config.min_distance - 1.0)
	gut.p("wave 1: %d men, camera at %s" % [expected, cam])
	map.player.augments.part(2).charge = 0.0
	_kill_all(run)
	await wait_until(func() -> bool: return run.terminal_screen.visible, 6.0)
	assert_true(run.terminal_screen.visible, "the Field Terminal opens")
	assert_eq(map.player.augments.part(2).charge_fraction(), 1.0)
	assert_eq(run.terminal_screen.offers.size(), 3, "always 3 targeted offers")
	assert_true(get_tree().paused)
	var o: RunState.Offer = run.terminal_screen.offers[0]
	gut.p("offered: %s | %s | %s" % [o.title(), run.terminal_screen.offers[1].title(), run.terminal_screen.offers[2].title()])
	assert_true(run.terminal_screen.pick_offer(0))
	assert_eq(run.state.drops, 1)
	assert_true(run.state.owns(o.item), "the run has it")
	if o.item.kind() == RunItem.Kind.WEAPON:
		assert_eq(map.player.weapon().slots.size(), 2, "the gun is on the wheel")
	else:
		assert_true(map.player.loadout.has_part(o.item.id()), "the part is in the body")
	run.terminal_screen.deploy_next_wave()
	assert_false(get_tree().paused)
	await wait_until(func() -> bool: return run.director.in_wave, 6.0)
	assert_eq(run.state.wave, 2)


func test_death_ends_the_run() -> void:
	var run: SurvivalRun = await _start()
	await wait_until(func() -> bool: return run.director.in_wave, 5.0)
	map.player.take_damage(99999.0, Vector3.FORWARD)
	await wait_physics_frames(2)
	assert_true(run.over)
	assert_true(run.director.queue.is_empty(), "no more men come")
	await wait_seconds(2.3)
	assert_true(map.player.death.is_playing() and not run.over_screen.visible, "his death first")
	await wait_until(func() -> bool: return run.over_screen.visible, 8.0)
	assert_true(run.over_screen.visible, "run over")


func test_wave_5_brings_the_incense_master_and_his_drop() -> void:
	var run: SurvivalRun = await _start()
	await wait_until(func() -> bool: return run.director.in_wave, 5.0)
	# Skip to the end of wave 4.
	run.director.queue.clear()
	_kill_all(run)
	run._wait = -1.0
	run.terminal_screen.visible = false
	get_tree().paused = false
	run.state.wave = 4
	run._next_wave()
	assert_eq(run.state.wave, 5)
	var boss: Enemy = run.director.boss
	assert_not_null(boss, "the boss came with wave 5")
	assert_eq(boss.config.boss.title, "THE INCENSE MASTER")
	assert_false(map.player.input_enabled, "his entrance is playing")
	var landed: bool = await wait_until(func() -> bool: return boss.boss.phase == BossBrain.Phase.HUNT, 8.0)
	assert_true(landed, "the entrance ends and he fights")
	assert_true(map.player.input_enabled)
	assert_gt(run.director.queue.size() + run.director.alive() - 1, 0, "with escorts")
	# Clear his escorts first so the last kill lands during the execution.
	run.director.queue.clear()
	for e: Enemy in run.director.enemies:
		if is_instance_valid(e) and e != boss and e.alive:
			e.die(null, &"chest")
	boss.die(null, &"chest")
	assert_true(boss.alive and boss.boss.is_down(), "on his knee")
	await wait_physics_frames(5)
	assert_true(run.director.in_wave, "the wave isn't over while he kneels")
	boss.boss.execution.script_start()
	await wait_until(func() -> bool: return boss.boss.execution.done, 9.0)
	assert_false(boss.alive)
	assert_true(boss.boss.execution.done)
	assert_false(run.terminal_screen.visible, "the terminal never interrupts the execution")
	await wait_until(func() -> bool: return run.terminal_screen.visible, 8.0)
	assert_true(run.terminal_screen.visible, "Terminal opens with Boss Core choice")
	assert_has(RadioDirector.played_this_run, &"boss_incense_dead")
	assert_false(run.terminal_screen.boss_resolved)
	var o: RunState.Offer = run.terminal_screen.boss_offer
	assert_not_null(o)
	assert_eq(o.item.id(), &"gx4_gauss_arm", "his Gauss arm")
	assert_eq(o.mark, 1)
	assert_true(o.adapter_bypass, "Phantom receives Built-In Frame Adapter so GX-4 works online")
	# D-pad up twice from the rack reaches install, once reaches salvage.
	var term: TerminalScreen = run.terminal_screen
	assert_eq(term._nav_actions[-1], term.salvage_boss_core)
	assert_eq(term._nav_actions[-2], term.take_boss_core)
	term._nav_actions[-2].call()
	assert_true(term.boss_resolved)
	assert_eq(map.player.loadout.slot_of(RunState.REFLEX), 1)
	assert_eq(map.player.loadout.slot_of(o.item.id()), 3)
	assert_true(map.player.loadout.has_part(&"gx4_gauss_arm"), "on the body")
	assert_true(map.player.body.is_online(&"gx4_gauss_arm"), "online via Built-In Frame Adapter")


func test_first_run_shows_its_first_tip() -> void:
	TutorialStore.clear_for_tests()
	var run: SurvivalRun = await _start()
	assert_not_null(run.tips, "first-time tips in a run")
	await wait_until(func() -> bool: return run.tips.showing == &"run_start", run.tips.config.run_start_delay + 2.0)
	assert_eq(run.tips.showing, &"run_start")
	assert_has(run.tips.queue, &"mark_one", "the Mk I tip waits its turn")
