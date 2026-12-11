extends CanvasLayer
## Pause menu (Menu/Start button): resume, gun tuning, renderer, render scale, frame cap,
## look curve, look speed, debug overlay, benchmark, quit. Controller: D-pad/stick to
## move, A to press, B to close (A/B are bound by InputBindings.register_ui_buttons).
## Autoloaded as PauseMenu.

const BENCH_SECONDS: float = 20.0

var _root: Control
var _list: VBoxContainer
var _notice: Label
var _buttons: Dictionary[String, Button] = {}
var _title: Label
## Opened from the main menu's Options: only the settings (owner, 2026-11-14).
var options_only: bool = false
## Buttons that only make sense in a running game.
const GAME_ONLY: Array[String] = ["skip_step", "tuning", "map", "waves", "bench", "sweep", "main_menu"]


func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	_root.visible = false


func is_open() -> bool:
	return _root.visible


func open() -> void:
	options_only = false
	_show_game_buttons(true)
	_open()


## The settings, from the main menu.
func open_options() -> void:
	options_only = true
	_show_game_buttons(false)
	_open()


func _show_game_buttons(on: bool) -> void:
	# A Survival run (docs/design.md §8) has no map switch or enemy toggle.
	var survival: bool = get_tree().current_scene != null and get_tree().current_scene.get_node_or_null(^"Survival") != null
	for id: String in GAME_ONLY:
		_buttons[id].visible = on and not (survival and id in ["map", "waves", "sweep"])
	# Boot camp (docs/design.md §8.11): skip the step; no wave toggle.
	var camp: bool = _boot_camp() != null
	_buttons["skip_step"].visible = on and camp
	if camp:
		_buttons["waves"].visible = false
	_title.text = "PAUSED" if on else "OPTIONS"


func _open() -> void:
	_refresh()
	_root.visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_buttons["resume"].grab_focus()


func close() -> void:
	_root.visible = false
	get_tree().paused = false


func _unhandled_input(event: InputEvent) -> void:
	if TuningMenu.is_open():
		return
	if event.is_action_pressed(&"pause"):
		if is_open():
			close()
		elif get_tree().get_first_node_in_group(&"main_menu"):
			open_options()
		else:
			open()
		get_viewport().set_input_as_handled()
	elif is_open() and event.is_action_pressed(&"ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var dim: ColorRect = ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)
	_list = VBoxContainer.new()
	_list.custom_minimum_size = Vector2(420, 0)
	_list.add_theme_constant_override("separation", 6)
	center.add_child(_list)
	var title: Label = Label.new()
	_title = title
	title.text = "PAUSED"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	_list.add_child(title)
	_add("resume", close)
	_add("skip_step", _on_skip_step)
	_add("tuning", _on_tuning)
	_add("map", _on_map)
	_add("waves", _on_waves)
	_add("gore", Settings.cycle_gore_level)
	_add("music", Settings.cycle_music_level)
	_add("voice", Settings.cycle_voice_level)
	_add("radio", Settings.cycle_radio_level)
	_add("renderer", _on_renderer)
	_add("scale", Settings.cycle_render_scale)
	_add("adaptive", Settings.toggle_adaptive_resolution)
	_add("fps", Settings.cycle_max_fps)
	_add("pacing", _on_pacing)
	_add("bloom", Settings.toggle_bloom)
	_add("look", Settings.cycle_look_preset)
	_add("look_speed", Settings.cycle_look_sensitivity)
	# Left/right on the look-speed button steps it down/up.
	_buttons["look_speed"].gui_input.connect(func(event: InputEvent) -> void:
		if event.is_action_pressed(&"ui_left") or event.is_action_pressed(&"ui_right"):
			Settings.step_look_sensitivity(1 if event.is_action_pressed(&"ui_right") else -1)
			_buttons["look_speed"].accept_event())
	_add("overlay", func() -> void: Settings.set_overlay_visible(not Settings.overlay_visible))
	_add("tips", _on_tips)
	_add("bench", _on_bench)
	_add("sweep", _on_sweep)
	_add("main_menu", _on_main_menu)
	_add("quit", func() -> void: get_tree().quit())
	_notice = Label.new()
	_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_notice.add_theme_font_size_override("font_size", 14)
	_list.add_child(_notice)
	Settings.changed.connect(_refresh)


func _add(id: String, action: Callable) -> void:
	var b: Button = Button.new()
	b.custom_minimum_size = Vector2(0, 40)
	b.pressed.connect(action)
	b.pressed.connect(_refresh)
	_list.add_child(b)
	_buttons[id] = b


func _label(id: String, text: String) -> void:
	_buttons[id].text = text


func _refresh() -> void:
	_label("resume", "Back" if options_only else "Resume")
	_label("main_menu", "Main menu")
	var wm: Node = get_tree().current_scene.get_node_or_null(^"WaveMode") if get_tree().current_scene else null
	var running: Variant = wm.get(&"running") if wm else false
	var on: bool = running == true
	_label("map", "Map: %s" % MAPS.get(_scene_path(), "?"))
	var rolling: bool = wm is RollingSpawner
	_label("waves", ("Enemies: %s" if rolling else "Wave mode: %s") % (("stop" if on else "start") if not rolling else ("on" if on else "off")))
	_label("gore", "Gore: %s" % Settings.gore_name())
	_label("music", "Music: %s" % Settings.music_name())
	_label("voice", "Voices: %s" % Settings.voice_name())
	_label("radio", "Radio: %s" % Settings.radio_name())
	_label("tuning", "Gun tuning")
	var now: String = Settings.current_renderer()
	var next: String = Settings.next_start_renderer()
	_label("renderer", "Renderer: %s%s" % [_pretty(now), "" if next == now else "  →  %s after restart" % _pretty(next)])
	_label("scale", ("Render scale: up to %d%%" if Settings.adaptive_resolution else "Render scale: %d%%") % roundi(Settings.render_scale * 100.0))
	_label("adaptive", "Resolution: %s" % ("auto (holds the frame rate)" if Settings.adaptive_resolution else "fixed"))
	_label("fps", "Frame cap: %d fps" % Settings.max_fps)
	var pace_now: int = Settings.current_pacing_mode()
	var pace_next: int = Settings.next_start_pacing_mode()
	_label("pacing", "Frame pacing: %s%s" % [Settings.pacing_name(pace_now), "" if pace_next == pace_now else "  →  %s after restart" % Settings.pacing_name(pace_next)])
	_label("bloom", "Bloom: %s" % ("on (costs ~3 ms)" if Settings.bloom else "off"))
	_label("look", "Look curve: %s" % Settings.look_config().display_name)
	_label("look_speed", "Look speed: %d%%   (< >)" % roundi(Settings.look_sensitivity * 100.0))
	_label("overlay", "Debug overlay: %s" % ("on" if Settings.overlay_visible else "off"))
	_label("bench", "Run benchmark (%d s)" % roundi(BENCH_SECONDS))
	_label("sweep", "Map cost test (~%d s, Chinatown)" % roundi(FeatureSweep.total_seconds()))
	_label("quit", "Quit")
	_label("skip_step", "Skip this step")
	_label("tips", "First-time tips: show again")


func _on_renderer() -> void:
	var method: String = Settings.cycle_next_start_renderer()
	_notice.text = "Close the app and open it again to start with the %s renderer." % _pretty(method)


func _on_pacing() -> void:
	var mode: int = Settings.cycle_next_start_pacing_mode()
	_notice.text = "Close the app and open it again to use frame pacing: %s." % Settings.pacing_name(mode)


## Maps the pause menu cycles through (scene path -> name).
const MAPS: Dictionary[String, String] = {
	"res://src/levels/chinatown/chinatown.tscn": "Chinatown docks",
	"res://src/levels/hotel/hotel.tscn": "Golden Dragon hotel",
	"res://src/levels/jungle/jungle.tscn": "Red Teak camp",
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
	get_tree().change_scene_to_file.call_deferred(next)


## Back to the main menu: Chinatown, opening on the menu again.
func _on_main_menu() -> void:
	close()
	ChinatownMap.menu_on_load = true
	get_tree().change_scene_to_file.call_deferred("res://src/levels/chinatown/chinatown.tscn")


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


func _on_waves() -> void:
	close()
	EventBus.wave_mode_requested.emit()


func _on_tuning() -> void:
	_root.visible = false
	TuningMenu.open()


func _on_sweep() -> void:
	close()
	EventBus.feature_sweep_requested.emit()


func _on_bench() -> void:
	close()
	EventBus.benchmark_requested.emit(BENCH_SECONDS)


static func _pretty(method: String) -> String:
	return "Compatibility" if method == "gl_compatibility" else "Mobile"
