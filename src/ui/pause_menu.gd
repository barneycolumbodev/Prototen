extends CanvasLayer
## Start (or wherever Pause is) pauses a session or opens Options from the title screen. LB / RB
## switch pages, D-pad up / down moves, left / right changes a setting.
## A still cycles through values for players using a single button or touch.

const RECORDINGS = preload("res://src/audio/sound_credits.gd")
enum Page { SESSION, PREFERENCES, CONTROLS, HUD, DISPLAY, CREDITS }
const TABS: Array[String] = ["SESSION", "PREFERENCES", "CONTROLS", "HUD", "DISPLAY", "CREDITS"]
const HELP: Dictionary[String, String] = {
	"resume": "Return to the action.",
	"skip_step": "Continue to the next Boot camp exercise.",
	"tuning": "Adjust individual weapons, movement and assistance.",
	"map": "Leave this session and start the next map in Sandbox.",
	"waves": "Switch enemy spawns on or off.",
	"roster": "Choose which enemies, bosses and robots can spawn in Sandbox.",
	"drill": "Borrow an RK-8. Aim at the scanner and tap LB to take over. Stop Wave mode to end the drill.",
	"bench": "Watch a 90-second fight on each of five maps, then a worst case. Allow about 10 minutes. Results are saved and copied, ready to paste.",
	"sweep": "Compare the cost of each visual effect. This moves your character.",
	"main_menu": "Return to the title screen. Your current session will end.",
	"quit": "Close GRAFT. Your current session will end.",
	"music": "Adjust the score during play.",
	"effects": "Adjust guns, impacts and other effects independently of speech and music.",
	"voice": "Adjust enemy callouts.",
	"radio": "Adjust the Handler’s transmissions.",
	"look": "Linear follows stick movement directly. Precise gives finer control near the centre.",
	"look_speed": "Adjust how fast the stick turns your view.",
	"layout": "Left-handed swaps the sticks, triggers and bumpers. Bumper jumper puts Jump on the left bumper.",
	"buttons": "Put any action on any button.",
	"sticks": "Which stick moves you and which one looks.",
	"aim_mode": "Hold aims while you press. Toggle aims until you press again or sprint.",
	"sprint_mode": "Toggle runs until you stop. Hold runs only while you press.",
	"crouch_mode": "Hold crouches while you press. Toggle stays down until you press again, jump or sprint.",
	"button_glyphs": "Auto matches the connected controller.",
	"hud_text": "Size of the HUD: health, ammo, prompts, markers and tips.",
	"subtitle_size": "Size of callouts and radio messages.",
	"subtitle_back": "What subtitles sit on.",
	"mark_colors": "Colours of hits, kills and enemy markers.",
	"safe_margin": "Moves the HUD in from the edges, on top of the room left for the camera.",
	"setup": "Go through the picture, sound, gore and controller again.",
	"gore": "Standard shows blood. Maximum also enables dismemberment.",
	"tips": "Replay Survival tips when they next apply. Keeps your Boot camp progress.",
	"fps": "On a 120 Hz phone, try 40 fps if 60 feels uneven.",
	"steady": "Drops to an even 40 or 30 fps when the phone can't hold the frame cap, and goes back up when it can.",
	"adaptive": "Auto lowers the 3D resolution when frames take too long.",
	"scale": "Lower values reduce GPU load. Menus and the HUD stay sharp.",
	"bloom": "Add a glow around bright lights. This uses more GPU time.",
	"renderer": "The renderer changes when you restart the app.",
	"pacing": "Fixed follows the frame cap. Auto can lower it. Restart the app to apply.",
	"brightness": "Raise it if you can't make out men in the shade.",
	"picture": "Deep has darker shadows and a clearer view. Open shows more in the dark.",
	"anti_aliasing": "Smooths jagged edges. Turn it off if the frame rate drops.",
	"speaker": "The phone's speaker has no bass, so it gets its own mix. Auto notices headphones.",
	"vibration": "How strongly the controller shakes.",
	"camera_motion": "How much the view shakes and sways. Recoil stays the same.",
	"overlay": "Show frame times, memory, draw calls and benchmark results while playing.",
	"recording": "Use left and right to browse the recordings. Select a link to open it in your browser.",
}

## Options → "First-time setup": the main menu opens it.
signal setup_requested

var options_only: bool = false
var _root: Control
var _title: Label
var _context: Label
var _tab_row: HBoxContainer
var _tabs: Array[Button] = []
var _pages: Array[VBoxContainer] = []
var _page: int = Page.SESSION
var _notice: Label
var _buttons: Dictionary[String, Button] = {}
var _values: Dictionary[String, Label] = {}
var _choices: Array[StringName] = []
var _return_focus: Control
var _confirm: VBoxContainer
var _pending: String = ""
var _cancel: Button
var _leave: Button
var _back: Button
var _adjust_hint: HBoxContainer
var _recording: int = 0
var _credit: Label
var _changes: Label
var _source_link: LinkButton
var _license_link: LinkButton
var _sample_player: AudioStreamPlayer
var _sample_index: int = 0
var _preview: HudPreview
var _buttons_screen: ControlsScreen
var _sandbox: SandboxMenu


func _ready() -> void:
	layer = 101  # Above the debug overlay even when it is switched on.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	_root.visible = false
	if OS.has_feature("mobile"):
		Input.joy_connection_changed.connect(_on_pad_change)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED and is_node_ready() and OS.has_feature("mobile"):
		_pause_interrupted_session("Paused while GRAFT was in the background.")


func _on_pad_change(_device: int, connected: bool) -> void:
	if not connected and Input.get_connected_joypads().is_empty():
		_pause_interrupted_session("Paused because the controller disconnected.")


func _pause_interrupted_session(reason: String) -> void:
	# Never replace a terminal, loadout, end card or an existing pause.
	if get_tree().paused or Settings.adaptive.held:
		return
	# This autoload is parsed before the weapons and player resources.
	var player: Node = get_tree().get_first_node_in_group(&"player")
	if not player or player.get(&"input_enabled") != true or player.get(&"dead") == true:
		return
	open()
	_notice.text = reason


func is_open() -> bool:
	return _root.visible or _buttons_screen != null or (_sandbox != null and _sandbox.visible)


func open() -> void:
	options_only = false
	var scene: Node = get_tree().current_scene
	var survival: bool = scene != null and scene.has_node(^"Survival")
	var camp: bool = _boot_camp() != null
	_buttons["skip_step"].visible = camp
	_buttons["map"].visible = not survival
	_buttons["waves"].visible = not survival and not camp
	_buttons["roster"].visible = not survival and not camp and _scene_path() in MAPS and not Settings.adaptive.held
	# Running a second benchmark would overwrite the first one's saved settings.
	_buttons["bench"].visible = not Settings.adaptive.held
	_buttons["sweep"].visible = not survival and not Settings.adaptive.held and scene != null and scene.has_node(^"FeatureSweep")
	_context.text = "%s   /   %s" % [
		"SURVIVAL" if survival else ("BOOT CAMP" if camp else "SANDBOX"),
		str(MAPS.get(_scene_path(), "Range")).to_upper()]
	_open()


func open_options() -> void:
	options_only = true
	_context.text = ""
	_open()


func _open() -> void:
	_return_focus = get_viewport().gui_get_focus_owner()
	_title.text = "OPTIONS" if options_only else "PAUSED"
	RunUi.key_text(_back, "B", "Back" if options_only else "Resume")
	_tabs[Page.SESSION].visible = not options_only
	_buttons["setup"].visible = options_only
	_refresh()
	_root.visible = true
	RunUi.reveal(_root)
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_show_page(Page.PREFERENCES if options_only else Page.SESSION)


func close() -> void:
	_sample_player.stop()
	if _sandbox:
		_sandbox.hide()
	_root.visible = false
	get_tree().paused = false
	if is_instance_valid(_return_focus) and _return_focus.is_visible_in_tree():
		_return_focus.grab_focus()
	_return_focus = null


func _unhandled_input(event: InputEvent) -> void:
	if TuningMenu.is_open() or _buttons_screen or Loading.active or (_sandbox and _sandbox.visible):
		return
	# It opens with the button Pause is on now, and closes with a menu's own.
	if InputBindings.menu_pressed(event, &"pause") if is_open() else event.is_action_pressed(&"pause"):
		if is_open():
			_go_back()
		elif get_tree().get_first_node_in_group(&"main_menu"):
			open_options()
		elif not get_tree().paused:
			open()
	elif not is_open():
		return
	elif event.is_action_pressed(&"ui_cancel"):
		_go_back()
	elif _pending.is_empty() and (InputBindings.menu_pressed(event, &"active_use") or InputBindings.menu_pressed(event, &"menu_jump")):
		var step: int = -1 if InputBindings.menu_pressed(event, &"active_use") else 1
		var first: int = Page.PREFERENCES if options_only else Page.SESSION
		_show_page(first + posmod(_page + step - first, TABS.size() - first))
	else:
		return
	get_viewport().set_input_as_handled()


func _show_page(page: int) -> void:
	_pending = ""
	_sample_player.stop()
	_page = page
	_adjust_hint.visible = page != Page.SESSION
	RunUi.reveal(_pages[page])
	_confirm.visible = false
	_tab_row.visible = true
	for i: int in _tabs.size():
		_pages[i].visible = i == page
		RunUi.action(_tabs[i], i == page)
	var first: Button = _pages[page].get_child(0) as Button
	first.grab_focus()


func _ask_to_leave(id: String) -> void:
	_pending = id
	_tab_row.visible = false
	_pages[_page].visible = false
	_confirm.visible = true
	RunUi.reveal(_confirm)
	RunUi.key_text(_back, "B", "Cancel")
	_leave.text = {"quit": "Quit GRAFT", "bench": "Start the benchmark"}.get(id, "Return to main menu")
	_notice.text = "This will end your session. You won’t be able to resume it."
	_cancel.grab_focus()


func _go_back() -> void:
	Sfx.play_menu(&"menu_back")
	if _pending.is_empty():
		close()
		return
	var previous: Button = _buttons[_pending]
	_show_page(_page)
	RunUi.key_text(_back, "B", "Resume")
	previous.grab_focus()


func _end_session() -> void:
	if _pending == "quit":
		get_tree().quit()
	elif _pending == "main_menu":
		_on_main_menu()
	elif _pending == "bench":
		close()
		BenchFight.begin(get_tree())


func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	_root.add_child(RunUi.wash(0.62))
	var safe := RunUi.SafeArea.new(22, 12, 12)
	_root.add_child(safe)
	var center := CenterContainer.new()
	safe.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(980, 644)
	var glass: StyleBoxFlat = RunUi.box(false)
	glass.bg_color = Color(RunUi.C_INK, 0.98)
	glass.border_width_top = 3
	glass.border_color = RunUi.C_FOCUS
	glass.border_width_left = 0
	glass.border_width_bottom = 0
	glass.border_width_right = 0
	glass.shadow_color = Color(0, 0, 0, 0.3)
	glass.shadow_size = 10
	glass.set_content_margin_all(22)
	panel.add_theme_stylebox_override("panel", glass)
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	panel.add_child(column)
	var heading := HBoxContainer.new()
	column.add_child(heading)
	_title = RunUi.label("", 34)
	_title.add_theme_font_override("font", RunUi.title_font())
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(_title)
	_context = RunUi.heading("", 18, RunUi.C_DIM)
	heading.add_child(_context)
	_tab_row = HBoxContainer.new()
	_tab_row.add_theme_constant_override("separation", 10)
	column.add_child(_tab_row)
	_tab_row.add_child(RunUi.keycap("LB"))
	for i: int in TABS.size():
		var tab: Button = RunUi.row_button(TABS[i], 18)
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.alignment = HORIZONTAL_ALIGNMENT_CENTER
		tab.focus_mode = Control.FOCUS_NONE
		tab.pressed.connect(_show_page.bind(i))
		_tab_row.add_child(tab)
		_tabs.append(tab)
		var list := VBoxContainer.new()
		list.add_theme_constant_override("separation", 4)
		list.size_flags_vertical = Control.SIZE_EXPAND_FILL
		column.add_child(list)
		_pages.append(list)
	_tab_row.add_child(RunUi.keycap("RB"))

	_add(Page.SESSION, "resume", "Resume", close)
	_add(Page.SESSION, "skip_step", "Skip this step", _on_skip_step)
	_add(Page.SESSION, "tuning", "Gun tuning", _on_tuning)
	_add(Page.SESSION, "map", "Switch map", _on_map)
	_add(Page.SESSION, "waves", "Enemies", _on_waves)
	_add(Page.SESSION, "roster", "Enemy selection", _on_roster)
	_add(Page.SESSION, "drill", "Hunter-Killer drill", _on_drill)
	_add(Page.SESSION, "bench", "Benchmark", _ask_to_leave.bind("bench"))
	_add(Page.SESSION, "sweep", "Map cost test", _on_sweep)
	_add(Page.SESSION, "main_menu", "Main menu", _ask_to_leave.bind("main_menu"))
	_add(Page.SESSION, "quit", "Quit", _ask_to_leave.bind("quit"))

	_add(Page.PREFERENCES, "music", "Music", Settings.cycle_music_level)
	_add(Page.PREFERENCES, "effects", "Sound effects", Settings.cycle_effects_level)
	_add(Page.PREFERENCES, "voice", "Voices", Settings.cycle_voice_level)
	_add(Page.PREFERENCES, "radio", "Radio", Settings.cycle_radio_level)
	_choice(Page.PREFERENCES, "speaker", "Listening on")
	_add(Page.PREFERENCES, "gore", "Gore", Settings.cycle_gore_level)
	_choice(Page.PREFERENCES, "camera_motion", "Camera motion")
	_add(Page.PREFERENCES, "tips", "Show first-time tips again", _on_tips)

	_add(Page.PREFERENCES, "setup", "First-time setup", _on_setup)

	_add(Page.CONTROLS, "layout", "Layout", Settings.cycle_control_preset)
	_add(Page.CONTROLS, "buttons", "Change buttons", _on_buttons)
	_add(Page.CONTROLS, "sticks", "Sticks", Settings.toggle_sticks)
	_add(Page.CONTROLS, "look", "Look curve", Settings.cycle_look_preset)
	_add(Page.CONTROLS, "look_speed", "Look speed", Settings.cycle_look_sensitivity)
	_choice(Page.CONTROLS, "aim_mode", "Aim")
	_choice(Page.CONTROLS, "sprint_mode", "Sprint")
	_choice(Page.CONTROLS, "crouch_mode", "Crouch")
	_choice(Page.CONTROLS, "vibration", "Vibration")
	_choice(Page.CONTROLS, "button_glyphs", "Button pictures")

	_choice(Page.HUD, "hud_text", "HUD size")
	_choice(Page.HUD, "subtitle_size", "Subtitle size")
	_choice(Page.HUD, "subtitle_back", "Subtitle background")
	_choice(Page.HUD, "mark_colors", "Hit and enemy colours")
	_choice(Page.HUD, "safe_margin", "Space at the edges")
	_preview = HudPreview.new()
	_pages[Page.HUD].add_child(_preview)

	_add(Page.DISPLAY, "fps", "Frame cap", Settings.cycle_max_fps)
	_add(Page.DISPLAY, "steady", "Steady frames", Settings.toggle_steady_frames)
	_add(Page.DISPLAY, "adaptive", "Resolution", Settings.toggle_adaptive_resolution)
	_add(Page.DISPLAY, "scale", "Render scale", Settings.cycle_render_scale)
	_add(Page.DISPLAY, "bloom", "Bloom", Settings.toggle_bloom)
	_choice(Page.DISPLAY, "brightness", "Brightness")
	_choice(Page.DISPLAY, "picture", "Picture")
	_choice(Page.DISPLAY, "anti_aliasing", "Edge smoothing")
	_add(Page.DISPLAY, "renderer", "Renderer", _on_renderer)
	_add(Page.DISPLAY, "pacing", "Frame pacing", _on_pacing)
	_add(Page.DISPLAY, "overlay", "Debug overlay", _toggle_overlay)
	# Ten rows or more: a little lower each, or the bottom row falls off the screen.
	for page: Page in [Page.DISPLAY, Page.PREFERENCES] as Array[Page]:
		for b: Node in _pages[page].get_children():
			(b as Button).custom_minimum_size.y = 39

	_add(Page.CREDITS, "recording", "Weapon recordings", _change_recording)
	var credits := _pages[Page.CREDITS]
	credits.add_theme_constant_override("separation", 16)
	_credit = RunUi.label("", 20, Color.WHITE, true)
	credits.add_child(_credit)
	_changes = RunUi.label("", 17, RunUi.C_TEXT, true)
	credits.add_child(_changes)
	# Give previews a separate voice. Gameplay audio stays paused and keeps
	# its position in the pool, including any shots playing on the way in.
	_sample_player = AudioStreamPlayer.new()
	_sample_player.bus = &"SFX"
	_sample_player.volume_db = -8.0
	add_child(_sample_player)
	var listen := RunUi.row_button("Play in-game sample")
	listen.pressed.connect(_play_sample)
	listen.focus_entered.connect(func() -> void: _notice.text = Glyphs.hint("Press {A} again to hear the next variation."))
	listen.mouse_entered.connect(listen.grab_focus)
	credits.add_child(listen)
	_source_link = _link(credits)
	_license_link = _link(credits)
	_change_recording(0)

	_confirm = VBoxContainer.new()
	_confirm.alignment = BoxContainer.ALIGNMENT_CENTER
	_confirm.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_confirm.add_theme_constant_override("separation", 10)
	column.add_child(_confirm)
	_confirm.add_child(RunUi.heading("END THIS SESSION?", 28, RunUi.C_WARN))
	_cancel = RunUi.row_button("Cancel")
	_cancel.pressed.connect(_go_back)
	_confirm.add_child(_cancel)
	_leave = RunUi.row_button("")
	_leave.pressed.connect(_end_session)
	_confirm.add_child(_leave)

	_notice = RunUi.label("", 16, RunUi.C_DIM, true)
	column.add_child(_notice)
	var footer := HBoxContainer.new()
	column.add_child(footer)
	footer.add_theme_constant_override("separation", 22)
	RunUi.command(footer, "D-PAD", "Navigate")
	RunUi.command(footer, "A", "Select")
	_adjust_hint = HBoxContainer.new()
	RunUi.command(_adjust_hint, "‹  ›", "Adjust")
	footer.add_child(_adjust_hint)
	var space := Control.new()
	space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(space)
	_back = RunUi.row_button("", 16)
	_back.focus_mode = Control.FOCUS_NONE
	_back.pressed.connect(_go_back)
	RunUi.action(_back, false, RunUi.C_FOCUS, 12)
	footer.add_child(_back)
	Settings.changed.connect(_refresh)


func _link(parent: VBoxContainer) -> LinkButton:
	var b := LinkButton.new()
	b.focus_mode = Control.FOCUS_ALL
	b.add_theme_font_size_override("font_size", 16)
	b.add_theme_color_override("font_color", RunUi.C_ACCENT)
	b.custom_minimum_size = Vector2(0, 40)
	b.mouse_entered.connect(b.grab_focus)
	b.focus_entered.connect(func() -> void: _notice.text = b.uri)
	parent.add_child(b)
	return b


func _change_recording(direction: int = 1) -> void:
	_sample_player.stop()
	_sample_index = 0
	var count: int = RECORDINGS.ENTRIES.size()
	_recording = posmod(_recording + direction, count)
	var entry: Dictionary = RECORDINGS.ENTRIES[_recording]
	_value("recording", "%d / %d" % [_recording + 1, count])
	_credit.text = "%s\n%s" % [entry.title, entry.credit]
	_changes.text = entry.changes
	_source_link.text = "Open original recording"
	_source_link.uri = entry.source
	_license_link.text = "Licence   /   %s" % entry.license
	_license_link.uri = entry.license_url


func _play_sample() -> void:
	if Settings.effects_level == 0:
		_notice.text = "Turn up Sound effects in Preferences to hear samples."
		return
	var entry: Dictionary = RECORDINGS.ENTRIES[_recording]
	var bank_name: StringName = entry.sample
	var samples: Array = Sfx.bank(bank_name)
	if samples.is_empty():
		_notice.text = "Sample unavailable."
		return
	_sample_player.stream = samples[_sample_index]
	_sample_player.play()
	_sample_index = (_sample_index + 1) % samples.size()


func _add(page: int, id: String, title: String, action: Callable) -> void:
	var b: Button = RunUi.row_button(title)
	b.pressed.connect(action)
	b.focus_entered.connect(func() -> void:
		_notice.text = Glyphs.say(HELP[id])
		RunUi.reveal(_notice, 0.12))
	b.mouse_entered.connect(b.grab_focus)
	_pages[page].add_child(b)
	_buttons[id] = b
	var value := RunUi.heading("", 20, RunUi.C_ACCENT)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_values[id] = value
	if page == Page.SESSION or id in ["tips", "buttons", "setup"]:
		value.set_anchors_preset(Control.PRESET_FULL_RECT)
		value.offset_right = -18
		b.add_child(value)
		return
	var stepper := HBoxContainer.new()
	stepper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(stepper)
	stepper.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	stepper.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	stepper.add_theme_constant_override("separation", 0)
	stepper.add_child(_arrow(id, action, -1))
	value.custom_minimum_size.x = 100
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if id in ["music", "effects", "voice", "radio"]:
		value.draw.connect(_draw_level.bind(value))
	stepper.add_child(value)
	stepper.add_child(_arrow(id, action, 1))
	b.gui_input.connect(_adjust.bind(id, action))


## A row for one of Settings.CHOICES.
func _choice(page: int, id: StringName, title: String) -> void:
	_add(page, id, title, func(direction: int = 1) -> void:
		Settings.cycle(id, direction)
		if id == &"vibration":
			Rumble.preview())
	_choices.append(id)


func _draw_level(value: Label) -> void:
	var level: int = ["Off", "Low", "Medium", "Full"].find(value.text)
	for i: int in 3:
		var height: float = 7 + i * 5
		value.draw_rect(Rect2(-84 + i * 9, roundf(value.size.y * 0.5) + 8 - height, 6, height),
				RunUi.C_ACCENT if i < level else RunUi.C_LINE)


func _arrow(id: String, action: Callable, step: int) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.text = "‹" if step < 0 else "›"
	b.flat = true
	b.custom_minimum_size.x = 44
	b.add_theme_color_override("font_color", RunUi.C_ACCENT)
	b.add_theme_font_size_override("font_size", 21)
	b.pressed.connect(_step.bind(id, action, step))
	return b


func _adjust(event: InputEvent, id: String, action: Callable) -> void:
	if not (event.is_action_pressed(&"ui_left") or event.is_action_pressed(&"ui_right")):
		return
	_step(id, action, 1 if event.is_action_pressed(&"ui_right") else -1)
	_buttons[id].accept_event()


func _step(id: String, action: Callable, direction: int) -> void:
	_buttons[id].grab_focus()
	RunUi.click()
	if id == "look_speed":
		Settings.step_look_sensitivity(direction)
	elif id in ["steady", "adaptive", "bloom", "renderer", "overlay", "sticks"]:
		action.call()
	else:
		action.call(direction)


func _value(id: String, value: String) -> void:
	if _values[id].text != value:
		_values[id].text = value
		if _values[id].is_visible_in_tree():
			RunUi.reveal(_values[id], 0.14)


func _refresh() -> void:
	var wm: Node = get_tree().current_scene.get_node_or_null(^"WaveMode") if get_tree().current_scene else null
	var running: Variant = wm.get(&"running") if wm else false
	var maps: Array = MAPS.keys()
	_values["map"].text = MAPS[maps[(maps.find(_scene_path()) + 1) % maps.size()]]
	_buttons["waves"].text = "Enemies" if wm is RollingSpawner else "Wave mode"
	_values["waves"].text = "Stop" if running == true else "Start"
	var roster := Settings.sandbox_roster
	_values["roster"].text = "Map defaults"
	if roster:
		_values["roster"].text = "1 type" if roster.roles.size() == 1 else "%d types" % roster.roles.size()
	if wm and wm.has_method(&"drilling") and wm.call(&"drilling"):
		_buttons["roster"].hide()
	if _buttons["roster"].visible:
		_buttons["waves"].visible = running == true or not roster or not roster.roles.is_empty()
	_buttons["drill"].visible = wm and wm.has_method(&"start_drill") and not _boot_camp() and running != true
	if _buttons["drill"].visible:
		_values["drill"].text = {
			HunterKiller.AIR_ROLE: "HK-09F   /   Flight",
			HunterKiller.ROLE: "HK-09   /   Ground",
			HunterKiller.HEAVY_ROLE: "HK-12   /   Heavy",
		}[wm.get(&"drill_role")]
	_values["bench"].text = "All maps"
	for id: StringName in _choices:
		_value(id, Settings.choice_name(id))
	_value("layout", ControlMap.PRESET_NAMES[Settings.control_preset()])
	_value("sticks", "Look left, move right" if Settings.sticks_swapped else "Move left, look right")
	_preview.queue_redraw()
	_values["sweep"].text = "%d s" % roundi(FeatureSweep.total_seconds())
	_value("gore", Settings.gore_name())
	_value("music", Settings.music_name())
	_value("effects", Settings.effects_name())
	_value("voice", Settings.voice_name())
	_value("radio", Settings.radio_name())
	_value("look", Settings.look_config().display_name)
	_value("look_speed", "%d%%" % roundi(Settings.look_sensitivity * 100.0))
	var now: String = Settings.current_renderer()
	var next: String = Settings.next_start_renderer()
	_value("renderer", _pretty(now) if now == next else "%s → %s on restart" % [_pretty(now), _pretty(next)])
	_value("scale", ("Up to %d%%" if Settings.adaptive_resolution else "%d%%") % roundi(Settings.render_scale * 100.0))
	_value("adaptive", "Auto" if Settings.adaptive_resolution else "Fixed")
	_value("fps", "%d fps" % Settings.max_fps)
	_value("steady", "On" if Settings.steady_frames else "Off")
	var pace_now: int = Settings.current_pacing_mode()
	var pace_next: int = Settings.next_start_pacing_mode()
	_value("pacing", Settings.pacing_name(pace_next) + (" on restart" if pace_next != pace_now else ""))
	_value("bloom", "On" if Settings.bloom else "Off")
	_value("overlay", "On" if Settings.overlay_visible else "Off")


## The button list sits on top. Only its B comes back here.
func _on_buttons() -> void:
	_buttons_screen = ControlsScreen.new()
	_buttons_screen.closed.connect(func() -> void:
		_buttons_screen = null
		_root.show()
		_buttons["buttons"].grab_focus())
	_root.hide()
	add_child(_buttons_screen)


func _toggle_overlay() -> void:
	Settings.set_overlay_visible(not Settings.overlay_visible)


func _on_renderer() -> void:
	Settings.cycle_next_start_renderer()
	_refresh()


func _on_pacing(direction: int = 1) -> void:
	Settings.cycle_next_start_pacing_mode(direction)
	_refresh()


## Maps the pause menu cycles through (scene path -> name).
const MAPS: Dictionary[String, String] = {
	"res://src/levels/chinatown/chinatown.tscn": "Chinatown docks",
	"res://src/levels/hotel/hotel.tscn": "Golden Dragon hotel",
	"res://src/levels/jungle/jungle.tscn": "Red Teak camp",
	"res://src/levels/island/island.tscn": "Deep Water",
	"res://src/levels/freighter/freighter.tscn": "Deadweight",
	"res://src/levels/test_room.tscn": "Test range",
}


func _scene_path() -> String:
	var sc: Node = get_tree().current_scene
	return sc.scene_file_path if sc else ""


func _on_map() -> void:
	var keys: Array = MAPS.keys()
	var i: int = keys.find(_scene_path())
	var next: String = keys[(i + 1) % keys.size()]
	close()
	Loading.go(next)


## Back to the main menu: Chinatown, opening on the menu again.
func _on_main_menu() -> void:
	close()
	ChinatownMap.menu_on_load = true
	Loading.go("res://src/levels/chinatown/chinatown.tscn", "")


## Boot camp's node (untyped: this autoload loads before the game's classes).
func _boot_camp() -> Node:
	var sc: Node = get_tree().current_scene
	return sc.get_node_or_null(^"BootCamp") if sc else null


func _on_skip_step() -> void:
	var camp: Node = _boot_camp()
	close()
	if camp and camp.has_method(&"skip_step"):
		camp.call(&"skip_step")


func _on_tips() -> void:
	TutorialStore.reset_tips()
	_notice.text = "Every Survival tip will show again, once each."


func _on_setup() -> void:
	close()
	setup_requested.emit()


func _on_drill() -> void:
	close()
	var waves := get_tree().current_scene.get_node_or_null(^"WaveMode")
	if waves and waves.has_method(&"start_drill"):
		waves.call(&"start_drill")


func _on_waves() -> void:
	close()
	EventBus.wave_mode_requested.emit()


func _on_roster() -> void:
	if not _sandbox:
		_sandbox = SandboxMenu.new()
		add_child(_sandbox)
		_sandbox.confirmed.connect(_back_from_roster)
		_sandbox.cancelled.connect(_back_from_roster)
	_root.hide()
	var wm := get_tree().current_scene.get_node_or_null(^"WaveMode")
	var running: bool = wm != null and wm.get(&"running") == true
	_sandbox.open(_scene_path(), MAPS[_scene_path()], true, running)


func _back_from_roster(changed := false) -> void:
	var wm := get_tree().current_scene.get_node_or_null(^"WaveMode")
	if changed and wm and wm.get(&"running") == true:
		wm.call(&"stop")
		wm.call(&"start")
	_refresh()
	_root.show()
	_buttons["roster"].grab_focus()


func _on_tuning() -> void:
	TuningMenu.open()
	if TuningMenu.is_open():
		_root.visible = false
	else:
		_notice.text = "Gun tuning is unavailable right now."


func _on_sweep() -> void:
	close()
	EventBus.feature_sweep_requested.emit()


static func _pretty(method: String) -> String:
	return "Compatibility" if method == "gl_compatibility" else "Mobile"
