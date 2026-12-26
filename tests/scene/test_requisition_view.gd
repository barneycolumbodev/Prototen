extends "res://tests/scene/survival_fixture.gd"
## What a pilot sees of his machine and how fast its guns come back
## (owner, 2026-12-25; docs/design.md §8.8j).


func after_each() -> void:
	for action: StringName in [&"move_forward", &"sprint", &"aim", &"fire"]:
		Input.action_release(action)
	if is_instance_valid(player.piloting):
		player.piloting.end_hack()
	BoltRounds.get_for(room).clear()
	super.after_each()


func _fly(mark: int) -> HunterKiller:
	player.input_enabled = true
	var bot := HunterKiller.spawn(room, squad, Vector3(0, 5, 12), HunterKiller.AIR_ROLE)
	bot.rotation.y = PI
	assert_true(bot.hack(mark, 30.0))
	return bot


func test_nothing_of_the_machine_is_drawn_round_the_scanner() -> void:
	var bot := _fly(3)
	var plate := bot.rig.shell()
	Input.action_press(&"move_forward")
	await wait_physics_frames(50)
	var cam := get_viewport().get_camera_3d()
	assert_gt(bot.get_real_velocity().length(), 5.0, "flat out, where the frame used to close over the camera")
	for piece: GeometryInstance3D in bot.rig.find_children("*", "GeometryInstance3D", true, false):
		assert_eq(piece.layers & cam.cull_mask, 0, "%s would be in the pilot's face" % piece.name)
	var gun := bot.pilot.view.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	assert_ne(gun.layers & cam.cull_mask, 0, "but he sees the gun he's firing")
	bot.end_hack()
	assert_eq(plate.layers, 1, "back in everyone's view when he lets go")


func test_guns_come_back_faster_for_a_pilot_only() -> void:
	var bot := _fly(3)
	var gun := bot.config.cannon
	var own := gun.fire_interval - gun.charge_time
	assert_almost_eq(bot.cycle(), own * 0.15, 0.001, "the rail gun: 85% less")
	watch_signals(EventBus)
	Input.action_press(&"fire")
	await wait_physics_frames(65)
	Input.action_release(&"fire")
	var shots: int = get_signal_emit_count(EventBus, "shot_fired")
	assert_between(shots, 3, 4, "about three a second with RT held")
	Input.action_press(&"aim")
	await wait_physics_frames(3)
	assert_almost_eq(bot.flight.salvo_left, 4.5 * 0.75, 0.1, "the pods: 25% less")
	var pods := bot.flight.salvo_left
	bot.end_hack()
	assert_almost_eq(bot.cycle(), own, 0.001)
	assert_almost_eq(bot.flight.salvo_left, pods / 0.75, 0.1, "the same share of its own reload is left")


func test_a_mark_one_machine_keeps_its_own_timing() -> void:
	var bot := _fly(1)
	assert_almost_eq(bot.cycle(), bot.config.cannon.fire_interval - bot.config.cannon.charge_time, 0.001)
	assert_false(bot.piloted)


func test_men_show_up_hot_from_the_heavy_too() -> void:
	var guard := spawn("gunman", Vector3(1, 0, -3))
	player.input_enabled = true
	var bot := HunterKiller.spawn(room, squad, Vector3(0, 0, 12), HunterKiller.HEAVY_ROLE)
	assert_true(bot.hack(3, 30.0))
	await wait_physics_frames(20)
	var hot: bool = guard.body.material.get_shader_parameter(&"hk09_ir")
	assert_true(hot)
