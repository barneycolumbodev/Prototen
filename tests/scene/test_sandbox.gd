extends GutTest
## Exercise both Sandbox spawners with an explicit selection.

var previous_scene: Node
var previous_roster: SandboxRoster


func before_each() -> void:
	previous_scene = get_tree().current_scene
	previous_roster = Settings.sandbox_roster


func after_each() -> void:
	if PauseMenu.is_open():
		PauseMenu.close()
	if get_tree().current_scene != previous_scene:
		get_tree().current_scene.queue_free()
		get_tree().current_scene = previous_scene
	Settings.sandbox_roster = previous_roster
	Settings.save_settings()
	await wait_process_frames(2)


func test_only_selected_boss_and_robot_spawn_and_respawn_on_the_docks() -> void:
	var map := (load("res://src/levels/chinatown/chinatown.tscn") as PackedScene).instantiate() as ChinatownMap
	map.autostart_spawns = false
	add_child_autofree(map)
	await NavWait.ready(map)
	map.player.invulnerable = true
	Settings.sandbox_roster = SandboxRoster.new(["vanguard", "hk12"])
	var spawner := map.wave_mode
	spawner.start()
	await wait_seconds(3.0)
	assert_eq(spawner.spawned_total, 2, "one of each, no opening jets or escorts")
	assert_eq(spawner.enemies.size(), 1)
	assert_true(spawner.enemies[0].boss is Vanguard)
	assert_true(spawner.hunter is HeavyDestroyer)
	var robot := spawner.hunter
	robot.queue_free()
	await wait_seconds(1.5)
	assert_true(spawner.hunter is HeavyDestroyer, "no need for 15 intervening soldiers")
	assert_eq(spawner.spawned_total, 3)
	spawner.stop()
	await wait_process_frames(2)
	Settings.sandbox_roster = SandboxRoster.new(["hk09"])
	spawner.start()
	await wait_seconds(1.5)
	assert_eq(spawner.spawned_total, 1)
	assert_true(is_instance_valid(spawner.hunter))
	assert_true(spawner.enemies.is_empty())


func test_freighter_exclusions_cover_the_forced_officer_and_odd_team_slots() -> void:
	var ship := (load("res://src/levels/freighter/freighter.tscn") as PackedScene).instantiate() as FreighterMap
	ship.autostart_spawns = false
	add_child_autofree(ship)
	await NavWait.ready(ship)
	Settings.sandbox_roster = SandboxRoster.new(["mg42_gunner"])
	var spawner := ship.wave_mode
	spawner.start()
	spawner._queue = 3
	spawner._process(1.0)
	spawner._process(1.0)
	assert_null(ship.broker)
	assert_eq(spawner.spawned_total, 2, "the spare slot doesn't turn into a gunman")
	assert_eq(spawner.enemies[0].config.mg_role, EnemyConfig.MgRole.GUNNER)
	assert_eq(spawner.enemies[1].config.mg_role, EnemyConfig.MgRole.LOADER)
	assert_eq(spawner._queue, 0)


func test_pause_replaces_range_waves_saves_choices_and_restores_defaults() -> void:
	var room := (load("res://src/levels/test_room.tscn") as PackedScene).instantiate() as TestRoom
	get_tree().root.add_child(room)
	get_tree().current_scene = room
	await wait_physics_frames(6)
	var waves := room.wave_mode
	waves.start()
	PauseMenu.open()
	assert_true(PauseMenu._buttons["roster"].is_visible_in_tree())
	PauseMenu._buttons["roster"].pressed.emit()
	var picker := PauseMenu._sandbox
	picker._select_all()
	picker._groups["Robots"].pressed.emit()
	assert_does_not_have(picker._enabled, "hk09f")
	picker._set_roles([], false)
	picker._buttons["attack_dog"].pressed.emit()
	picker._apply.pressed.emit()
	assert_true(get_tree().paused)
	assert_eq(get_viewport().gui_get_focus_owner(), PauseMenu._buttons["roster"])
	Settings.sandbox_roster = null
	Settings.load_settings()
	assert_eq(Settings.sandbox_roster.roles, ["attack_dog"])
	PauseMenu.close()
	await wait_seconds(2.0)
	assert_gt(waves.dogs.size(), 0)
	assert_true(waves.enemies.is_empty())
	assert_eq(waves._alive(), waves.dogs.size())
	PauseMenu.open()
	PauseMenu._on_roster()
	picker._set_roles([], false)
	picker._confirm()
	assert_false(waves.running, "empty roster stops the fight")
	assert_true(waves.dogs.is_empty())
	Settings.load_settings()
	assert_true(Settings.sandbox_roster.roles.is_empty(), "empty is distinct from the defaults")
	PauseMenu._on_roster()
	picker._reset()
	picker._confirm()
	assert_null(Settings.sandbox_roster)
	PauseMenu._on_waves()
	assert_eq(waves._queue, WaveMode.composition(1))
