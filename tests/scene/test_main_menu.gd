extends GutTest
## Main menu (owner, 2026-11-14): the game opens on the operative, helmet
## off, leaning on the restaurant front smoking; the loadout screen dresses
## him in the scene; Begin starts Chinatown on the same map.

var map: ChinatownMap
var menu: MainMenu


func before_each() -> void:
	map = (load("res://src/levels/chinatown/chinatown.tscn") as PackedScene).instantiate() as ChinatownMap
	map.autostart_spawns = false
	map.force_menu = true
	add_child_autofree(map)
	menu = map.menu
	await wait_physics_frames(10)


func after_each() -> void:
	if PauseMenu.is_open():
		PauseMenu.close()
	get_tree().paused = false


func test_opens_on_the_menu_not_the_game() -> void:
	assert_not_null(menu, "the menu is up")
	assert_null(map.player, "no player yet")
	assert_true(menu.camera.current, "the menu camera")
	assert_false(menu.smoker.appearance.helmet_on, "helmet off: his face")
	assert_false(DebugOverlay.visible, "no debug numbers over the picture")


func test_he_smokes() -> void:
	var s: MenuSmoker = menu.smoker
	s.hold_t = 1.6  # drawing on it
	await wait_process_frames(4)
	var lips: Vector3 = s.global_transform * s.lips()
	var filter_end: Vector3 = s.cig.global_position
	assert_lt(filter_end.distance_to(lips), 0.03, "filter on his lips (%.3f m)" % filter_end.distance_to(lips))
	assert_gt(s.drawing, 0.9, "drawing")
	var drag_energy: float = s.ember_light.light_energy
	s.hold_t = 6.0  # idle
	await wait_process_frames(4)
	assert_gt(s.cig.global_position.distance_to(s.global_transform * s.lips()), 0.2, "down from his mouth")
	assert_gt(drag_energy, s.ember_light.light_energy * 2.0, "the ember flares on a drag")
	s.hold_t = 3.4  # breathing out
	await wait_process_frames(2)
	assert_true(s.breath_smoke.emitting, "smoke out of his mouth")


func test_he_wears_the_open_face_balaclava() -> void:
	var a: BodyAppearance = menu.smoker.appearance
	assert_eq(a.balaclava.size(), 2, "the wool and the face")
	for m: MeshInstance3D in a.balaclava:
		assert_true(m.visible, "%s shows" % m.name)
		assert_eq(m.get_node(m.skeleton), a.skeleton, "%s rides his skeleton" % m.name)
		assert_not_null(m.skin, "%s is skinned" % m.name)
	assert_false(a.part_mesh("operative_head").visible, "the bare head (neck, ears, hair) is hidden")
	a.helmet_on = true  # Y on the loadout screen
	assert_false(a.balaclava[0].visible, "the helmet replaces it")
	assert_false(a.part_mesh("operative_head").visible, "no bare head under the helmet")
	a.helmet_on = false
	assert_true(a.balaclava[0].visible, "back on with the helmet off")


func test_he_leans_on_the_wall() -> void:
	var s: MenuSmoker = menu.smoker
	var left: Vector3 = s.bone_pose(&"foot.L").origin
	var right: Vector3 = s.bone_pose(&"foot.R").origin
	assert_lt(left.y, 0.15, "left boot on the pavement")
	assert_gt(right.y, 0.3, "right boot up")
	assert_almost_eq(right.z, MenuSmoker.WALL_Z + 0.1, 0.05, "against the wall")
	var chest: Vector3 = s.bone_pose(&"chest").origin
	assert_lt(chest.z, -0.15, "shoulders back on the wall")


func test_the_loadout_screen_dresses_him() -> void:
	menu.open_loadout()
	await wait_process_frames(2)
	assert_true(menu.status.visible, "loadout open")
	assert_false(get_tree().paused, "the scene keeps moving behind it")
	var before: int = menu.smoker.appearance.mounted.size()
	var jug: BodyLoadout = LoadoutStore.presets()[2]
	menu.status.select_preset(2)
	await wait_process_frames(2)
	assert_eq(menu.smoker.appearance.loadout.ids(), jug.ids(), "he wears the preset under the cursor")
	assert_ne(menu.smoker.appearance.mounted.size(), before, "and looks different")
	menu.status.activate()  # A: apply it
	menu.status.close()
	await wait_process_frames(2)
	assert_eq(menu.loadout.ids(), jug.ids(), "the menu keeps what was built")
	assert_eq(menu.smoker.appearance.loadout.ids(), jug.ids())
	assert_false(menu.status.visible)


func test_begin_starts_chinatown_here() -> void:
	menu.open_sandbox()
	await _pad(JOY_BUTTON_A)
	var t: int = 0
	while map.player == null and t < 120:
		await wait_process_frames(1)
		t += 1
	assert_not_null(map.player, "the game started")
	# The game's navigation bake warns about voxel rounding (as in test_chinatown's setup).
	for e: GutTrackedError in get_errors():
		if str(e.code).contains("cell_height") or str(e.rationale).contains("cell_height"):
			e.handled = true
	await wait_process_frames(2)
	assert_false(is_instance_valid(menu), "the menu is gone")
	assert_true(map.player.camera().current, "through his eyes")
	assert_true(DebugOverlay.visible, "debug overlay back")


func test_options_opens_the_settings_only() -> void:
	PauseMenu._on_pad_change(0, false)
	assert_false(PauseMenu.is_open(), "there is no game to pause on the title screen")
	PauseMenu.open_options()
	PauseMenu._on_pad_change(0, false)
	PauseMenu._on_pad_change(0, true)
	assert_true(PauseMenu.is_open())
	assert_true(PauseMenu.options_only)
	PauseMenu.close()


func test_boot_camp_comes_first_until_it_is_done() -> void:
	TutorialStore.clear_for_tests()
	menu._focus()
	assert_eq(get_viewport().gui_get_focus_owner(), menu._buttons["boot_camp"], "first time: the cursor on boot camp")
	TutorialStore.mark(&"boot_camp_done")
	menu._focus()
	assert_eq(get_viewport().gui_get_focus_owner(), menu._buttons["survival"], "after: on Survival")
	TutorialStore.clear_for_tests()


func test_title_and_kit_follow_the_display_cutout() -> void:
	var saved := Settings.hud_insets
	Settings.hud_insets = Vector4(91, 12, 85, 16)
	Settings.hud_insets_changed.emit()
	menu._buttons["map"].grab_focus()
	menu.cycle_map(1)
	await wait_process_frames(2)
	var safe := get_viewport().get_visible_rect().grow_individual(-91, -12, -85, -16)
	assert_true(safe.encloses(menu._list.get_global_rect()), "the map selector clears the cutout")
	assert_true(safe.encloses(menu._commands.get_global_rect()), "the controls stay readable")
	menu.open_kit()
	await wait_process_frames(2)
	assert_true(safe.encloses(menu.kit._rows[1].get_global_rect()), "the selected weapon remains visible")
	assert_eq(menu.kit._weapon_icon.texture, menu.kit.gun().icon)
	Settings.hud_insets = saved
	Settings.hud_insets_changed.emit()


func _pad(button: JoyButton) -> void:
	for pressed: bool in [true, false]:
		var ev := InputEventJoypadButton.new()
		ev.device = 0
		ev.button_index = button
		ev.pressed = pressed
		ev.pressure = 1.0 if pressed else 0.0
		Input.parse_input_event(ev)
		for i: int in 3:
			await get_tree().process_frame


func test_view_opens_loadout_and_options_does_not_control_the_kit_underneath() -> void:
	menu._buttons["loadout"].grab_focus()
	await _pad(JOY_BUTTON_BACK)
	assert_true(menu.status.visible, "View reaches the loadout even before the first visit")
	await _pad(JOY_BUTTON_B)
	assert_false(menu.status.visible)
	assert_eq(get_viewport().gui_get_focus_owner(), menu._buttons["loadout"])
	menu.cycle_map(-1)
	menu.open_kit()
	assert_true(menu.kit._range_notice.visible, "test range falls back to Chinatown")
	await _pad(JOY_BUTTON_START)
	assert_true(PauseMenu.is_open())
	await _pad(JOY_BUTTON_DPAD_DOWN)
	assert_eq(menu.kit.row, 0, "the kit cursor cannot move behind Options")
	await _pad(JOY_BUTTON_B)
	assert_false(PauseMenu.is_open())
	assert_true(menu.kit.visible)
	await _pad(JOY_BUTTON_B)
	assert_false(menu.kit.visible)
	assert_eq(get_viewport().gui_get_focus_owner(), menu._buttons["survival"])


func test_sandbox_controller_groups_individuals_and_back() -> void:
	menu._buttons["begin"].grab_focus()
	await _pad(JOY_BUTTON_A)
	var picker := menu.sandbox
	assert_true(picker.visible)
	assert_eq(get_viewport().gui_get_focus_owner(), picker._apply)
	assert_has(picker._enabled, "hk09")
	assert_does_not_have(picker._enabled, "vanguard")
	await _pad(JOY_BUTTON_DPAD_DOWN)
	assert_eq(get_viewport().gui_get_focus_owner(), picker._groups["Infantry"])
	await _pad(JOY_BUTTON_DPAD_RIGHT)
	assert_eq(get_viewport().gui_get_focus_owner(), picker._groups["Specialists"])
	await _pad(JOY_BUTTON_DPAD_RIGHT)
	assert_eq(get_viewport().gui_get_focus_owner(), picker._groups["Bosses"])
	await _pad(JOY_BUTTON_A)
	await _pad(JOY_BUTTON_DPAD_DOWN)
	await _pad(JOY_BUTTON_A)
	assert_has(picker._enabled, "vanguard")
	assert_does_not_have(picker._enabled, "incense_master")
	for b: Button in picker._buttons.values():
		assert_true(get_viewport().get_visible_rect().encloses(b.get_global_rect()), b.text)
	await _pad(JOY_BUTTON_B)
	assert_null(Settings.sandbox_roster, "Back discards the draft")
	assert_eq(get_viewport().gui_get_focus_owner(), menu._buttons["begin"])
