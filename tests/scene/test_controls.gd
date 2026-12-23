extends GutTest
## Remapping (docs/polish-plan.md F3) and the F4 options, with a controller:
## every action can move, a shared button asks first, and prompts follow.


func after_each() -> void:
	Settings.button_glyphs = 0
	Settings.aim_mode = 0
	Settings.crouch_mode = 0
	Settings.sprint_mode = 0
	Settings.hud_text = 0
	Settings.safe_margin = 0
	Settings.use_control_preset(ControlMap.Preset.DEFAULT)
	if PauseMenu.is_open():
		PauseMenu.close()


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame


func _pad(button: JoyButton, down: Variant = null) -> void:
	for pressed: bool in ([true, false] if down == null else [down]):
		var ev := InputEventJoypadButton.new()
		ev.button_index = button
		ev.pressed = pressed
		Input.parse_input_event(ev)
		await _frames(2)


func test_presets_put_every_action_on_its_own_button() -> void:
	for p: ControlMap.Preset in [ControlMap.Preset.DEFAULT, ControlMap.Preset.LEFT_HANDED, ControlMap.Preset.BUMPER_JUMPER] as Array[ControlMap.Preset]:
		Settings.use_control_preset(p)
		assert_eq(Settings.control_preset(), p)
		for action: StringName in ControlMap.ACTIONS:
			assert_eq(ControlMap.clashes(Settings.controls, action), [] as Array[StringName], "%s in %s" % [action, ControlMap.PRESET_NAMES[p]])
			assert_eq(Glyphs.bound(action), Glyphs.code_name(Settings.controls[action]), String(action))
	Settings.use_control_preset(ControlMap.Preset.LEFT_HANDED)
	assert_eq(Glyphs.say("Aim with LT, look with the right stick, press B."), "Aim with RT, look with the left stick, press B.")


func test_a_taken_button_asks_and_swaps() -> void:
	PauseMenu.open_options()
	PauseMenu._show_page(PauseMenu.Page.CONTROLS)
	PauseMenu._buttons["buttons"].grab_focus()
	await _pad(JOY_BUTTON_A)
	var screen: ControlsScreen = PauseMenu._buttons_screen
	assert_not_null(screen)
	for b: Button in screen._rows.values():
		assert_true(get_viewport().get_visible_rect().encloses(b.get_global_rect()), b.text)
	screen._rows[&"jump"].grab_focus()
	await _pad(JOY_BUTTON_A)
	assert_true(screen.is_listening())
	await _pad(JOY_BUTTON_RIGHT_SHOULDER)
	assert_true(screen._dialog.visible, "RB is the Clinch's: it asks")
	assert_string_contains(screen._why.text, "Clinch")
	await _pad(JOY_BUTTON_A)
	assert_eq(Settings.controls[&"jump"], int(JOY_BUTTON_RIGHT_SHOULDER))
	assert_eq(Settings.controls[&"clinch"], int(JOY_BUTTON_A))
	assert_eq(Glyphs.say("Press A to jump, RB to grab"), "Press RB to jump, A to grab")
	# Menus still work the same way.
	await _pad(JOY_BUTTON_B)
	assert_null(PauseMenu._buttons_screen)
	assert_true(PauseMenu.is_open())
	await _pad(JOY_BUTTON_B)
	assert_false(PauseMenu.is_open())
	await _pad(JOY_BUTTON_RIGHT_SHOULDER, true)
	assert_true(Input.is_action_pressed(&"jump"))
	assert_false(Input.is_action_pressed(&"clinch"))
	# Moving it while it's down can't leave it stuck.
	Settings.use_control_preset(ControlMap.Preset.DEFAULT)
	assert_false(Input.is_action_pressed(&"jump"))
	await _pad(JOY_BUTTON_RIGHT_SHOULDER, false)
	assert_false(Input.is_action_pressed(&"jump"))


func test_prompts_use_the_controllers_own_names() -> void:
	assert_eq(Glyphs.style_of("DualSense Wireless Controller"), Glyphs.Style.PLAYSTATION)
	assert_eq(Glyphs.style_of("Nintendo Switch Pro Controller"), Glyphs.Style.SWITCH)
	var card := PromptCard.new()
	add_child_autofree(card)
	card.body = "Hold LT, tap X. A relay."
	card.refresh()
	watch_signals(Settings)
	Settings.cycle(&"button_glyphs", 1)
	Settings.cycle(&"button_glyphs", 1)
	assert_signal_emit_count(Settings, "prompts_changed", 1)
	assert_eq(card._body.text, "Hold L2, tap Square. A relay.")


func test_toggles_and_hud_options_reach_the_game() -> void:
	var room := (load("res://src/levels/test_room.tscn") as PackedScene).instantiate() as TestRoom
	add_child_autofree(room)
	await wait_physics_frames(5)
	var p: Player = room.player
	Settings.aim_mode = 1
	Settings.crouch_mode = 1
	Settings.hud_text = 2
	Settings.safe_margin = 2
	Settings.apply()
	Input.action_press(&"aim")
	Input.action_press(&"slide")
	await wait_physics_frames(3)
	Input.action_release(&"aim")
	Input.action_release(&"slide")
	await wait_physics_frames(10)
	assert_true(p.weapon().aim_held, "still aiming")
	assert_true(p.is_crouching(), "still down")
	Input.action_press(&"aim")
	Input.action_press(&"slide")
	await wait_physics_frames(3)
	Input.action_release(&"aim")
	Input.action_release(&"slide")
	await wait_physics_frames(3)
	assert_false(p.weapon().aim_held)
	assert_false(p.is_crouching())
	var hud := room.combat_hud
	assert_almost_eq(hud._health.scale.x, 1.4, 0.001)
	assert_almost_eq(hud._health.position.x, 24.0 + 34.0 * 1.4 + 32.0, 0.1)
