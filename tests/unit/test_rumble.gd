extends GutTest
## Rumble (docs/design.md §5.3b): events mix instead of cutting each other off.


func after_each() -> void:
	get_tree().paused = false
	Rumble.stop()


func _real_ms(ms: int) -> void:
	var end: int = Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < end:
		await get_tree().process_frame


func test_a_footstep_does_not_cut_off_an_explosion() -> void:
	Rumble.pulse(Vector3(0.6, 1.0, 0.5), Rumble.Rank.HURT)
	Rumble.pulse(Vector3(0.06, 0.22, 0.05), Rumble.Rank.STEP)
	var now: int = Time.get_ticks_msec()
	assert_eq(Rumble.mix(now).y, 1.0, "the blast keeps its strength")
	assert_eq(Rumble.mix(now + 300), Vector2(0.6, 1.0), "and its length")
	assert_eq(Rumble.mix(now + 520), Vector2.ZERO, "then it's over")


func test_one_event_is_exactly_what_the_data_says() -> void:
	Rumble.pulse(Vector3(0.35, 0.25, 0.05), Rumble.Rank.GUN)
	assert_almost_eq(Rumble.mix(Time.get_ticks_msec()), Vector2(0.35, 0.25), Vector2.ONE * 0.001)


func test_slow_motion_leaves_the_length_alone_and_pause_stops_it() -> void:
	Engine.time_scale = 0.2
	Rumble.play(&"heavy_thud")
	await _real_ms(60)
	assert_eq(Rumble.output, Vector2(0.8, 1.0))
	await _real_ms(230)
	assert_eq(Rumble.output, Vector2.ZERO, "0.22 s in real time")
	Engine.time_scale = 1.0
	Rumble.play(&"heavy_thud")
	await wait_process_frames(2)
	get_tree().paused = true
	await wait_process_frames(2)
	assert_eq(Rumble.output, Vector2.ZERO, "silent in the pause menu")


func test_a_steady_hum_is_not_a_command_every_frame() -> void:
	var before: int = Rumble.commands
	Rumble.pulse(Vector3(0.2, 0.2, 0.3), Rumble.Rank.GEAR)
	await wait_process_frames(8)
	assert_eq(Rumble.commands - before, 1)
