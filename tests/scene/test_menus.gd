extends GutTest
## Pause and tuning menus driven with controller buttons, the way the phone
## does it (playtest 2026-11-01: "Gun tuning" could be highlighted but A did nothing).

var room: TestRoom


func before_each() -> void:
	room = (load("res://src/levels/test_room.tscn") as PackedScene).instantiate() as TestRoom
	add_child_autofree(room)
	await wait_physics_frames(5)


func after_each() -> void:
	if TuningMenu.is_open():
		TuningMenu.close()
	if PauseMenu.is_open():
		PauseMenu.close()
	get_tree().paused = false


## Process frames even while the tree is paused (GUT's own waits pause with it).
func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame


func _pad(button: JoyButton) -> void:
	for pressed: bool in [true, false]:
		var ev: InputEventJoypadButton = InputEventJoypadButton.new()
		ev.device = 0
		ev.button_index = button
		ev.pressed = pressed
		ev.pressure = 1.0 if pressed else 0.0
		Input.parse_input_event(ev)
		await _frames(3)


func test_start_opens_pause_and_a_opens_gun_tuning() -> void:
	await _pad(JOY_BUTTON_START)
	assert_true(PauseMenu.is_open(), "Start opens the pause menu")
	await _pad(JOY_BUTTON_DPAD_DOWN)
	var focused: Control = get_viewport().gui_get_focus_owner()
	assert_not_null(focused)
	assert_eq((focused as Button).text if focused is Button else "", "Gun tuning", "D-pad down highlights Gun tuning")
	await _pad(JOY_BUTTON_A)
	assert_true(TuningMenu.is_open(), "A opens the tuning menu")
	assert_false(PauseMenu.is_open(), "pause menu hides under it")
	assert_true(get_tree().paused, "game stays paused")


func test_tuning_slider_moves_with_dpad_and_b_goes_back() -> void:
	await _pad(JOY_BUTTON_START)
	await _pad(JOY_BUTTON_DPAD_DOWN)
	await _pad(JOY_BUTTON_A)
	assert_true(TuningMenu.is_open())
	# Walk down to the first slider and nudge it right.
	var slider: HSlider = null
	for i: int in 12:
		await _pad(JOY_BUTTON_DPAD_DOWN)
		slider = get_viewport().gui_get_focus_owner() as HSlider
		if slider:
			break
	assert_not_null(slider, "D-pad reaches the sliders")
	if slider:
		var before: float = slider.value
		await _pad(JOY_BUTTON_DPAD_RIGHT)
		assert_gt(slider.value, before, "D-pad right raises the value")
	await _pad(JOY_BUTTON_B)
	assert_false(TuningMenu.is_open(), "B closes tuning")
	assert_true(PauseMenu.is_open(), "B returns to the pause menu")


func test_all_pause_pages_fit_and_sound_can_be_stepped_both_ways() -> void:
	await _pad(JOY_BUTTON_START)
	for first: String in ["resume", "music", "layout", "hud_text", "fps", "recording"]:
		assert_eq(get_viewport().gui_get_focus_owner(), PauseMenu._buttons[first])
		var viewport: Rect2 = get_viewport().get_visible_rect()
		for b: Button in PauseMenu._buttons.values():
			if b.is_visible_in_tree():
				assert_true(viewport.encloses(b.get_global_rect()), "%s fits on screen" % b.text)
		if first == "music":
			var level: int = Settings.music_level
			var step_down: bool = level > 0
			await _pad(JOY_BUTTON_DPAD_LEFT if step_down else JOY_BUTTON_DPAD_RIGHT)
			assert_eq(Settings.music_level, level - 1 if step_down else level + 1)
			await _pad(JOY_BUTTON_DPAD_RIGHT if step_down else JOY_BUTTON_DPAD_LEFT)
			assert_eq(Settings.music_level, level)
		if first == "recording":
			var effects: int = Settings.effects_level
			Settings.effects_level = 3
			Settings.apply()
			for entry: Dictionary in PauseMenu.RECORDINGS.ENTRIES:
				var sample: StringName = entry.sample
				assert_eq(PauseMenu._source_link.uri, str(entry.source))
				assert_true(PauseMenu._license_link.uri.begins_with("https://"))
				assert_true(viewport.encloses(PauseMenu._license_link.get_global_rect()))
				await _pad(JOY_BUTTON_DPAD_DOWN)
				await _pad(JOY_BUTTON_A)
				assert_true(PauseMenu._sample_player.stream in Sfx.bank(sample), str(entry.title))
				assert_false(PauseMenu._sample_player.stream_paused, "preview plays while paused")
				await _pad(JOY_BUTTON_DPAD_UP)
				await _pad(JOY_BUTTON_DPAD_RIGHT)
			Settings.effects_level = effects
			Settings.apply()
		await _pad(JOY_BUTTON_RIGHT_SHOULDER)
	assert_eq(get_viewport().gui_get_focus_owner(), PauseMenu._buttons["resume"], "tabs wrap")
	await _pad(JOY_BUTTON_B)
	assert_false(PauseMenu.is_open())


func test_interruption_and_leaving_a_session_default_to_safety() -> void:
	PauseMenu._pause_interrupted_session("Controller lost")
	assert_true(get_tree().paused)
	assert_eq(PauseMenu._notice.text, "Controller lost")
	PauseMenu._buttons["main_menu"].grab_focus()
	await _pad(JOY_BUTTON_A)
	PauseMenu._pause_interrupted_session("Application in background")
	assert_eq(get_viewport().gui_get_focus_owner(), PauseMenu._cancel)
	await _pad(JOY_BUTTON_B)
	assert_true(get_tree().paused)
	assert_eq(get_viewport().gui_get_focus_owner(), PauseMenu._buttons["main_menu"])


func test_pad_disconnect_preserves_focus_and_requires_explicit_resume() -> void:
	# An extra controller connected to the test host keeps the game live.
	PauseMenu._on_pad_change(0, false)
	if not Input.get_connected_joypads().is_empty():
		assert_false(get_tree().paused)
		await _pad(JOY_BUTTON_START)
	else:
		assert_true(get_tree().paused)
		assert_string_contains(PauseMenu._notice.text, "disconnected")
		assert_eq(get_viewport().gui_get_focus_owner(), PauseMenu._buttons["resume"])
	PauseMenu._on_pad_change(0, true)
	assert_true(get_tree().paused, "reconnecting must not resume play on its own")
	await _pad(JOY_BUTTON_RIGHT_SHOULDER)
	await _pad(JOY_BUTTON_DPAD_DOWN)
	PauseMenu._on_pad_change(0, false)
	assert_true(PauseMenu.is_open())
	assert_eq(get_viewport().gui_get_focus_owner(), PauseMenu._buttons["effects"])
	PauseMenu._on_pad_change(0, true)
	await _pad(JOY_BUTTON_B)
	assert_false(PauseMenu.is_open())
	assert_false(get_tree().paused)
