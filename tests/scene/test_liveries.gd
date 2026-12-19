extends GutTest
## LB Colours → RB Liveries. The preview must stay separate from both the
## working paint and the player's kit, including on a locked Survival body.


func _press(status: BodyStatus, action: StringName) -> void:
	var event: InputEventAction = InputEventAction.new()
	event.action = action
	event.pressed = true
	status._input(event)


func test_preview_cancel_mix_and_edit_on_a_locked_loadout() -> void:
	var room: TestRoom = (load("res://src/levels/test_room.tscn") as PackedScene).instantiate() as TestRoom
	add_child_autofree(room)
	var player: Player = room.player
	var status: BodyStatus = player.augments.status
	var parts: PackedStringArray = player.loadout.ids()
	var initial: BodyColors = BodyColors.new()
	var fitted: StringName = &"part:hs5_heat_sinks"
	var stowed: StringName = &"part:ct7_trauma_plating"
	initial.set_color(fitted, Color.WHITE)
	initial.set_color(stowed, Color.RED)
	player.set_colors(initial)
	status.locked = true
	status.open()
	_press(status, &"active_use")
	_press(status, &"menu_jump")
	assert_true(status.appearance.colors.has(&"helmet"))
	assert_eq(status.working_colors.to_dict(), initial.to_dict())
	_press(status, &"ui_cancel")
	assert_eq(status.appearance.colors.to_dict(), initial.to_dict())
	assert_false(status.colors_changed)

	_press(status, &"menu_jump")
	_press(status, &"ui_right") # Suit only
	_press(status, &"ui_accept")
	var helmet: Color = BodyStatus.LIVERIES[0].color(&"helmet")
	assert_eq(status.working_colors.color(&"helmet"), helmet)
	assert_eq(status.working_colors.color(fitted), Color.WHITE)

	_press(status, &"menu_jump")
	_press(status, &"ui_down")
	_press(status, &"ui_left") # Hardware only
	_press(status, &"ui_accept")
	var next: BodyColors = BodyStatus.LIVERIES[1]
	assert_eq(status.working_colors.color(&"helmet"), helmet)
	assert_eq(status.working_colors.color(fitted), next.color(&"hardware"))
	assert_eq(status.working_colors.color(&"glow:hs5_heat_sinks"), next.color(&"lights"))
	assert_eq(status.working_colors.color(stowed), Color.RED)
	assert_eq(status.working.ids(), parts)
	assert_false(status.changed)
	_press(status, &"reload") # X resets just the selected piece
	assert_false(status.working_colors.has(&"helmet"))
	assert_eq(status.working_colors.finish(&"helmet"), BodyColors.Finish.DEFAULT)
	_press(status, &"ui_left")
	assert_same(player.colors, initial)
	status.close()
	assert_eq(player.loadout.ids(), parts)
	var saved: BodyColors = BodyColors.from_dict(player.colors.to_dict())
	assert_eq(saved.color(&"helmet"), Color.WHITE, "palette wraps backwards from as built")
	assert_eq(saved.color(fitted).to_html(), next.color(&"hardware").to_html())
	assert_false(saved.has(&"hardware"), "the template key never enters the save")
	await wait_process_frames(1) # Drain the previous preview's queued meshes.


func test_reset_repaints_in_place_including_lights_and_mounted_hardware() -> void:
	var figure: BodyAppearance = BodyAppearance.new()
	add_child_autofree(figure)
	var status: BodyStatus = BodyStatus.new()
	add_child_autofree(status)
	status.open_for_menu(figure, LoadoutStore.presets()[0], BodyColors.new())
	status.set_page(BodyStatus.Page.COLOURS)
	var index: int = figure.mounted_ids.find(&"hs5_heat_sinks")
	assert_gte(index, 0)
	var sinks: MeshInstance3D = figure.mounted[index] as MeshInstance3D
	var suit: ShaderMaterial = figure.part_mesh("operative").get_surface_override_material(0) as ShaderMaterial
	_press(status, &"menu_jump")
	_press(status, &"ui_accept")
	assert_true(sinks.get_surface_override_material(0) is ShaderMaterial)
	var glow: Vector4 = suit.get_shader_parameter(&"glow_paint")
	assert_ne(glow, Vector4.ZERO)
	_press(status, &"menu_jump")
	_press(status, &"reload")
	assert_false(status.working_colors.is_default(), "reset is also a preview")
	_press(status, &"ui_accept")
	assert_true(status.working_colors.is_default())
	assert_same(figure.mounted[index], sinks)
	assert_null(sinks.get_surface_override_material(0))
	var region: int = suit.get_shader_parameter(&"single_region")
	glow = suit.get_shader_parameter(&"glow_paint")
	assert_eq(region, 0)
	assert_eq(glow, Vector4.ZERO)
	status.close()
	await wait_process_frames(1)
