class_name MainMenu
extends Node3D
## The main menu (owner, 2026-11-14): the game opens on the operative,
## helmet off, leaning on the front of the Sea View restaurant on the
## Chinatown docks at night, smoking. Left: Survival, Boot camp, Sandbox,
## Loadout, Map, Options, Quit. Boot camp (docs/design.md §8.11) has the
## cursor until it has been finished once. Survival (docs/design.md §8) opens the kit screen
## and starts a run on this map. Sandbox is the open mode: Loadout opens the
## loadout screen over the scene with him in the clear left quarter, wearing
## every part as it's browsed and installed; what's built is saved and goes
## into Sandbox. Sandbox opens enemy selection and starts the chosen map (Chinatown
## starts right here, on this map).
##
## Lives under ChinatownMap (which builds the map, the atmosphere and the
## lights first and holds the game back until Begin). Staging values in
## data/levels/main_menu.tres.

signal begin_requested(scene_path: String)
## Survival (docs/design.md §8): the kit picked on the kit screen.
signal survival_requested(doctrine: Doctrine, gun: WeaponData, active: ActivePartData)

const CONFIG_PATH: String = "res://data/levels/main_menu.tres"
static var DEFAULT_LOADOUT: BodyLoadout = load("res://data/body/loadout_default.tres") as BodyLoadout
## Maps Begin can start (scene path, name).
const MAPS: Array[Array] = [
	["res://src/levels/chinatown/chinatown.tscn", "Chinatown docks"],
	["res://src/levels/hotel/hotel.tscn", "Golden Dragon hotel"],
	["res://src/levels/jungle/jungle.tscn", "Red Teak camp"],
	["res://src/levels/island/island.tscn", "Deep Water"],
	["res://src/levels/freighter/freighter.tscn", "Deadweight"],
	["res://src/levels/laundry/laundry.tscn", "Spin Cycle"],
	["res://src/levels/test_room.tscn", "Test range"],
]
## Boot camp's end card picked Survival: the menu opens on the kit screen.
static var open_kit_on_load: bool = false
var config: MenuSceneConfig
var smoker: MenuSmoker
var camera: Camera3D
var status: BodyStatus
var loadout: BodyLoadout
var colors: BodyColors
var map_index: int = 0
## 0 = the main framing, 1 = the loadout framing (eased between).
var framing: float = 0.0
var _framing_to: float = 0.0
var _clock: float = 0.0
var _sign: SpotLight3D
var _lens: ShaderMaterial
var _starting: bool = false
var _ui: CanvasLayer
var _panel: Control
var _list: VBoxContainer
var _buttons: Dictionary[String, Button] = {}
var _selected: String = ""
var _kit_blend: float = 0.0
var _context: Label
var _commands: HBoxContainer
var _summary: Label
var _hints: Label
var _black: ColorRect
var _loadout_return: Control
var sandbox: SandboxMenu


func _ready() -> void:
	add_to_group(&"main_menu")
	# The debug numbers stay out of the menu's picture (back on Begin).
	DebugOverlay.visible = false
	config = load(CONFIG_PATH) as MenuSceneConfig
	loadout = LoadoutStore.load_saved(DEFAULT_LOADOUT)
	colors = LoadoutStore.load_colors()
	smoker = MenuSmoker.new()
	smoker.name = "Operative"
	smoker.config = config
	add_child(smoker)
	smoker.global_position = config.figure_position
	smoker.rotation.y = deg_to_rad(config.figure_yaw_deg)
	smoker.appearance.loadout = loadout
	smoker.appearance.colors = colors
	smoker.appearance.rebuild()
	camera = Camera3D.new()
	camera.name = "MenuCam"
	camera.fov = config.fov
	camera.near = 0.05
	add_child(camera)
	camera.current = true
	camera.add_to_group(&"capture_cameras")
	_place_camera()
	_build_key_light()
	_build_ui()
	status = BodyStatus.new()
	add_child(status)
	status.closed.connect(_on_loadout_closed)
	_refresh()
	_focus.call_deferred()
	PauseMenu.setup_requested.connect(open_setup)
	if SetupScreen.wanted():
		open_setup.call_deferred()
	if open_kit_on_load:
		open_kit_on_load = false
		open_kit.call_deferred()
	# Cloud captures: --capture-menu-loadout opens the loadout screen;
	# --capture-menu-preset=N also puts the cursor on preset N (he wears it);
	# --pose-t=<s> holds his cigarette cycle at that time.
	# --capture-kit=<row>,<doctrine>,<gun>,<active> opens the Survival kit screen.
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--capture-kit"):
			var k: PackedStringArray = a.get_slice("=", 1).split(",") if a.contains("=") else PackedStringArray()
			(func() -> void:
				open_kit()
				if k.size() > 1:
					kit.doctrine_i = k[1].to_int()
				if k.size() > 2:
					kit.gun_i = k[2].to_int()
				if k.size() > 3:
					kit.active_i = k[3].to_int()
				kit.row = k[0].to_int() if k.size() > 0 else 0
				kit.move(0)).call_deferred()
		elif a == "--capture-menu-loadout":
			open_loadout.call_deferred()
		elif a == "--capture-sandbox":
			open_sandbox.call_deferred()
		elif a.begins_with("--pose-t="):
			smoker.hold_t = a.get_slice("=", 1).to_float()
		elif a.begins_with("--capture-menu-preset="):
			var n: int = a.get_slice("=", 1).to_int()
			(func() -> void:
				open_loadout()
				status.select_preset(n)).call_deferred()


func _exit_tree() -> void:
	DebugOverlay.visible = true


func _build_key_light() -> void:
	var key: SpotLight3D = SpotLight3D.new()
	key.name = "MenuKey"
	key.light_color = config.key_color
	key.light_energy = config.key_energy
	key.spot_range = 7.0
	key.spot_angle = 28.0
	key.spot_attenuation = 0.8
	key.light_cull_mask = 0xFFFFF & ~ChinatownMap.MAP_LAYER
	key.light_specular = 0.7
	add_child(key)
	key.look_at_from_position(config.key_position, config.figure_position + Vector3.UP * 1.3)

	# Red spill from the restaurant sign catches the hair and shoulder.
	_sign = SpotLight3D.new()
	_sign.name = "SignLight"
	_sign.light_color = Color(1.0, 0.23, 0.09)
	_sign.light_cull_mask = key.light_cull_mask
	_sign.spot_range = 3.0
	_sign.spot_angle = 40.0
	add_child(_sign)
	_sign.look_at_from_position(config.figure_position + Vector3(-1.25, 2.2, -0.65),
			config.figure_position + Vector3(0, 1.55, -0.2))


# ------------------------------------------------------------------ camera

func _place_camera() -> void:
	var k: float = framing * framing * (3.0 - 2.0 * framing)
	var pos: Vector3 = config.main_cam_position.lerp(config.loadout_cam_position, k)
	var look: Vector3 = config.main_cam_target.lerp(config.loadout_cam_target, k)
	# Ease into the portrait, keeping the full outfit visible in the kit picker.
	var portrait: float = smoothstep(0.0, 1.0, _kit_blend)
	pos += (pos - look) * 0.16 * exp(-_clock * 0.8) * (1.0 - k)
	pos = pos.lerp(config.kit_cam_position, portrait)
	if portrait > 0.0:
		# Keep the outfit on the right and the street hydrant outside the
		# frame as landscape displays gain horizontal field of view.
		var kit_look := config.kit_cam_target
		var aspect: float = get_viewport().get_visible_rect().size.aspect()
		var half_height: float = (config.kit_cam_position.z - kit_look.z) * tan(deg_to_rad(camera.fov * 0.5))
		var extra_width := half_height * clampf(aspect - 16.0 / 9.0, 0, 0.5)
		# The oblique angle also moves the near boot down the screen.
		kit_look -= Vector3(0.86, 0.11, 0.0) * extra_width
		look = look.lerp(kit_look, portrait)
	var dr: float = config.cam_drift
	pos += Vector3(sin(_clock * 0.21) * dr, sin(_clock * 0.17 + 1.0) * dr * 0.5, cos(_clock * 0.13) * dr)
	camera.look_at_from_position(pos, look)
	smoker.look_from = camera.global_position


func _process(delta: float) -> void:
	_clock += delta
	if not _starting:
		_kit_blend = move_toward(_kit_blend, 1.0 if kit and kit.visible else 0.0, delta / 0.42)
	_sign.light_energy = 3.2 + 0.28 * sin(_clock * 2.3) + 0.12 * sin(_clock * 13.7)
	if not is_equal_approx(framing, _framing_to):
		framing = move_toward(framing, _framing_to, delta / maxf(config.cam_move_time, 0.05))
	_place_camera()
	if _panel.visible:
		var tip := camera.unproject_position(smoker.ember_position())
		_lens.set_shader_parameter(&"ember_uv", tip / get_viewport().get_visible_rect().size)
	# Back from Options (the pause menu) or the loadout: the cursor on the list.
	if _panel.visible and not _starting and get_viewport().gui_get_focus_owner() == null and not PauseMenu.is_open():
		_focus()


# ------------------------------------------------------------------ UI

func _build_ui() -> void:
	_ui = CanvasLayer.new()
	_ui.layer = 40
	add_child(_ui)
	_panel = Control.new()
	_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_panel)
	# Apply the lens to the street only, before drawing the menu type.
	var lens := ColorRect.new()
	_lens = ShaderMaterial.new()
	_lens.shader = preload("res://src/ui/main_menu/menu_lens.gdshader")
	lens.material = _lens
	lens.set_anchors_preset(Control.PRESET_FULL_RECT)
	lens.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(lens)
	var safe := RunUi.SafeArea.new(64, 48, 32)
	_panel.add_child(safe)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	box.custom_minimum_size.x = 430
	box.add_theme_constant_override("separation", 4)
	safe.add_child(box)
	var title := TextureRect.new()
	title.texture = preload("res://src/ui/main_menu/graft.svg")
	title.stretch_mode = TextureRect.STRETCH_KEEP
	box.add_child(title)
	var sub := RunUi.heading("AUGMENTED INFANTRY", 17, RunUi.C_FOCUS)
	var spaced := RunUi.title_font()
	spaced.spacing_glyph = 5
	sub.add_theme_font_override("font", spaced)
	box.add_child(sub)
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(gap)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 2)
	box.add_child(_list)
	_add("survival", "SURVIVAL", open_kit)
	_add("boot_camp", "BOOT CAMP", begin_boot_camp)
	_add("begin", "SANDBOX", open_sandbox)
	_add("loadout", "LOADOUT", open_loadout)
	_add("map", "MAP", func() -> void: cycle_map(1))
	_buttons["map"].gui_input.connect(_on_map_input)
	_add("options", "OPTIONS", _on_options)
	_add("quit", "QUIT", func() -> void: get_tree().quit())
	var gap2 := Control.new()
	gap2.custom_minimum_size.y = 14
	box.add_child(gap2)
	_context = RunUi.heading("", 17, RunUi.C_FOCUS)
	box.add_child(_context)
	_summary = RunUi.label("", 16, RunUi.C_TEXT, true)
	# Keep the list at the same height when the selection changes.
	_summary.custom_minimum_size.y = 78
	box.add_child(_summary)
	var gap3 := Control.new()
	gap3.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gap3.size_flags_stretch_ratio = 0.5
	box.add_child(gap3)
	_commands = HBoxContainer.new()
	_commands.add_theme_constant_override("separation", 20)
	box.add_child(_commands)
	RunUi.command(_commands, "A", "Select")
	RunUi.command(_commands, "D-PAD", "Move")
	RunUi.command(_commands, "View", "Loadout")
	_hints = RunUi.label("Connect a controller to play.", 16, RunUi.C_WARN)
	box.add_child(_hints)
	Input.joy_connection_changed.connect(_update_hints)
	_update_hints()
	RunUi.reveal(box, 0.4)
	_black = ColorRect.new()
	_black.color = Color(0, 0, 0, 0)
	_black.set_anchors_preset(Control.PRESET_FULL_RECT)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_black)


func _update_hints(_device: int = -1, _connected: bool = false) -> void:
	_hints.visible = OS.has_feature("mobile") and Input.get_connected_joypads().is_empty()
	_commands.visible = not _hints.visible


func _add(id: String, text: String, cb: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size.y = 46
	b.add_theme_font_override("font", RunUi.title_font())
	b.add_theme_font_size_override("font_size", 24)
	var plain := StyleBoxFlat.new()
	plain.bg_color = Color(RunUi.C_INK, 0.10)
	plain.content_margin_left = 55
	var lit := plain.duplicate() as StyleBoxFlat
	lit.bg_color = RunUi.C_FOCUS
	lit.skew = Vector2(0.07, 0)
	# Mouse movement transfers focus. Merely resting the pointer on a
	# different row must never leave two rows lit when using a controller.
	b.add_theme_stylebox_override("normal", plain)
	b.add_theme_stylebox_override("hover", plain)
	b.add_theme_color_override("font_color", RunUi.C_TEXT)
	b.add_theme_color_override("font_hover_color", RunUi.C_TEXT)
	for state: String in ["focus", "pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(state, lit)
		b.add_theme_color_override("font_" + state + "_color", RunUi.C_INK)
	b.pressed.connect(_activate.bind(id, cb))
	b.mouse_entered.connect(b.grab_focus)
	b.focus_entered.connect(_select.bind(id))
	b.draw.connect(_draw_row.bind(b, id))
	_list.add_child(b)
	_buttons[id] = b


func _activate(id: String, cb: Callable) -> void:
	if _starting:
		return
	if id != "map":
		Sfx.play_menu(&"menu_accept")
	cb.call()


func _select(id: String) -> void:
	if _selected != "" and _selected != id:
		RunUi.tick()
	_selected = id
	_refresh()
	RunUi.reveal(_summary)


## Stroked silhouettes stay sharp at any canvas scale. The cursor shares
## the selected row's transform and never lags a rapid D-pad movement.
func _draw_row(b: Button, id: String) -> void:
	var lit: bool = b.has_focus()
	var ink: Color = RunUi.C_INK if lit else RunUi.C_DIM
	b.draw_set_transform(Vector2(15, roundf(b.size.y * 0.5) - 12))
	match id:
		"survival":
			b.draw_polyline([Vector2(3, 3), Vector2(12, 1), Vector2(21, 3), Vector2(20, 14), Vector2(12, 22), Vector2(4, 14), Vector2(3, 3)], ink, 2, true)
			b.draw_polyline([Vector2(7, 9), Vector2(12, 14), Vector2(17, 9)], ink, 2, true)
		"boot_camp":
			for i: int in 2:
				var y: float = 5 + i * 7
				b.draw_polyline([Vector2(2, y), Vector2(12, y + 6), Vector2(22, y)], ink, 3, true)
		"begin":
			b.draw_circle(Vector2(12, 12), 8, ink, false, 2, true)
			for i: int in 4:
				var axis := Vector2.RIGHT.rotated(i * PI * 0.5)
				b.draw_line(Vector2(12, 12) + axis * 5, Vector2(12, 12) + axis * 12, ink, 2)
		"loadout":
			b.draw_polyline([Vector2(2, 7), Vector2(12, 2), Vector2(22, 7), Vector2(12, 12), Vector2(2, 7)], ink, 2, true)
			for y: int in [12, 17]:
				b.draw_polyline([Vector2(2, y), Vector2(12, y + 5), Vector2(22, y)], ink, 2, true)
		"map":
			b.draw_polyline([Vector2(2, 6), Vector2(9, 3), Vector2(15, 6), Vector2(22, 3), Vector2(22, 18), Vector2(15, 21), Vector2(9, 18), Vector2(2, 21), Vector2(2, 6)], ink, 2, true)
			b.draw_line(Vector2(9, 3), Vector2(9, 18), ink, 2)
			b.draw_line(Vector2(15, 6), Vector2(15, 21), ink, 2)
		"options":
			for y: int in [5, 12, 19]:
				b.draw_line(Vector2(2, y), Vector2(22, y), ink, 2)
				b.draw_rect(Rect2(14 if y == 12 else 6, y - 3, 4, 6), ink)
		"quit":
			b.draw_arc(Vector2(12, 12), 9, -PI * 0.3, PI * 1.3, 24, ink, 2, true)
			b.draw_line(Vector2(12, 1), Vector2(12, 12), ink, 2)
	b.draw_set_transform(Vector2.ZERO)
	if id == "map":
		b.draw_string(RunUi.DISPLAY, Vector2(123, 30), "‹    %s    ›" % map_name().to_upper(),
				HORIZONTAL_ALIGNMENT_RIGHT, b.size.x - 142, 19, ink if lit else RunUi.C_ACCENT)
	elif lit:
		for i: int in 3:
			var x: float = b.size.x - 18 - i * 8
			b.draw_line(Vector2(x, 14), Vector2(x - 6, 32), Color(ink, 1.0 - i * 0.34), 4, true)


func _focus() -> void:
	if _panel.visible and is_inside_tree():
		# First time in: the cursor starts on boot camp.
		_buttons["survival" if TutorialStore.boot_camp_done() else "boot_camp"].grab_focus()


func map_path() -> String:
	var p: String = MAPS[map_index][0]
	return p


func map_name() -> String:
	var n: String = MAPS[map_index][1]
	return n


func _refresh() -> void:
	_buttons["map"].accessibility_name = "Map, " + map_name()
	_buttons["map"].queue_redraw()
	match _selected:
		"boot_camp":
			_context.text = "TRAINING   /   3 MIN"
			_summary.text = "Learn the controls, fire your weapons and try your first active part in the test range."
		"begin", "loadout":
			var acts := PackedStringArray()
			for a: ActivePartData in loadout.actives():
				acts.append(a.display_name)
			_context.text = "%s   /   %d PARTS" % [loadout.display_name.to_upper(), loadout.parts.size()]
			_summary.text = ("  ·  ".join(acts) if not acts.is_empty() else "No actives installed")
			if _selected == "begin":
				_summary.text = "Choose enemies at %s\n%s" % [map_name(), _summary.text]
		"map":
			_context.text = "LOCATION   /   %02d OF %02d" % [map_index + 1, MAPS.size()]
			_summary.text = "Use left and right to change maps. The test range is available in Sandbox only."
		"options":
			_context.text = "SYSTEM"
			_summary.text = "Adjust sound, controls and display settings, or listen to weapon recordings."
		"quit":
			_context.text = "END SESSION"
			_summary.text = "Close GRAFT and return to your device."
		_:
			var location: String = map_name() if map_path() in ChinatownMap.SURVIVAL_MAPS else String(MAPS[0][1])
			_context.text = "%s   /   20 WAVES" % location.to_upper()
			_summary.text = "Choose your starting kit and upgrade between waves. Extract after wave 20 or keep fighting."


func _on_map_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_left") or event.is_action_pressed(&"ui_right"):
		cycle_map(1 if event.is_action_pressed(&"ui_right") else -1)
		_buttons["map"].accept_event()


func cycle_map(step: int) -> void:
	map_index = posmod(map_index + step, MAPS.size())
	RunUi.click()
	_refresh()


func _on_options() -> void:
	PauseMenu.open_options()


func _unhandled_input(event: InputEvent) -> void:
	if _starting or not _panel.visible:
		return
	if InputBindings.menu_pressed(event, &"body_status"):
		open_loadout()
		get_viewport().set_input_as_handled()


# ------------------------------------------------------------------ loadout and begin

func open_loadout() -> void:
	if status.visible or _starting:
		return
	_loadout_return = get_viewport().gui_get_focus_owner()
	_panel.visible = false
	_framing_to = 1.0
	status.open_for_menu(smoker.appearance, loadout, colors)


func _on_loadout_closed() -> void:
	Sfx.play_menu(&"menu_back")
	loadout = status.menu_loadout()
	colors = status.menu_colors()
	_panel.visible = true
	_framing_to = 0.0
	_refresh()
	if is_instance_valid(_loadout_return):
		_loadout_return.grab_focus()
	else:
		_focus()


## The first minute of a fresh install (docs/polish-plan.md F2), then boot camp.
var setup: SetupScreen


func open_setup() -> void:
	if _starting or setup:
		return
	setup = SetupScreen.new()
	setup.finished.connect(_on_setup_done)
	_panel.visible = false
	add_child(setup)


func _on_setup_done(boot_camp: bool) -> void:
	setup = null
	_panel.visible = true
	_focus()
	if boot_camp:
		begin_boot_camp()


## Survival: the kit screen over the scene (a doctrine, a gun, an active).
var kit: KitScreen


func open_kit() -> void:
	if _starting or (kit and kit.visible):
		return
	if kit == null:
		kit = KitScreen.new()
		kit.confirmed.connect(_on_kit_confirmed)
		kit.cancelled.connect(_on_kit_cancelled)
		kit.preview.connect(_dress)
		add_child(kit)
	var range_selected: bool = map_path() not in ChinatownMap.SURVIVAL_MAPS
	kit.set_map_name(String(MAPS[0][1]) if range_selected else map_name(), range_selected)
	kit.visible = true
	_dress(kit.start_body())
	_panel.visible = false
	get_viewport().gui_release_focus()


## The operative wears `body` (the kit screen's pick; back to the Sandbox loadout after).
var _dressed: BodyLoadout


func _dress(body: BodyLoadout) -> void:
	if body == _dressed:
		return
	_dressed = body
	smoker.appearance.loadout = body
	smoker.appearance.rebuild()


func _on_kit_cancelled() -> void:
	Sfx.play_menu(&"menu_back")
	_dress(loadout)
	kit.visible = false
	_panel.visible = true
	_buttons["survival"].grab_focus()


func _on_kit_confirmed(doctrine: Doctrine, gun: WeaponData, active: ActivePartData) -> void:
	if _starting:
		return
	_starting = true
	kit.visible = false
	var tw: Tween = create_tween()
	tw.tween_property(_black, "color:a", 1.0, 0.45)
	tw.tween_callback(func() -> void: survival_requested.emit(doctrine, gun, active))


## Boot camp (docs/design.md §8.11): the test range, with the guided sequence.
func begin_boot_camp() -> void:
	if _starting:
		return
	_starting = true
	get_viewport().gui_release_focus()
	TestRoom.boot_camp_pending = true
	var tw: Tween = create_tween()
	tw.tween_property(_black, "color:a", 1.0, 0.45)
	tw.tween_callback(func() -> void: begin_requested.emit("res://src/levels/test_room.tscn"))


func open_sandbox() -> void:
	if _starting or not _panel.visible:
		return
	if not sandbox:
		sandbox = SandboxMenu.new()
		_ui.add_child(sandbox)
		sandbox.confirmed.connect(func(_changed: bool) -> void: begin())
		sandbox.cancelled.connect(func() -> void:
			_panel.show()
			_buttons["begin"].grab_focus())
	_panel.hide()
	sandbox.open(map_path(), map_name())


func begin() -> void:
	if _starting:
		return
	_starting = true
	get_viewport().gui_release_focus()
	var tw: Tween = create_tween()
	tw.tween_property(_black, "color:a", 1.0, 0.45)
	tw.tween_callback(func() -> void: begin_requested.emit(map_path()))
