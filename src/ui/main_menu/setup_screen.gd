class_name SetupScreen
extends CanvasLayer
## The first minute of a fresh install (docs/polish-plan.md F2): the picture,
## the sound, the gore, the controller, then Boot camp. A goes on, B goes
## back, Y skips the rest. Left and right change the lit row. It shows once;
## Options → "First-time setup" brings it back. Tests and captures never see it.

signal finished(boot_camp: bool)

enum Page { PICTURE, SOUND, GORE, CONTROLLER, READY }
const TITLES: Array[String] = ["PICTURE", "SOUND", "GORE", "CONTROLLER", "READY"]
const SEEN: StringName = &"setup_done"
## The lines Ming recorded for "contact" (assets/audio/voice/ming).
const SAMPLE_LINES: Array[int] = [0, 1, 2, 4, 5]
const GORE_WORDS: Array[String] = [
	"No blood. Men fall and stay whole.",
	"Blood on people and walls. Bodies stay whole.",
	"Heavy blood. Heads and limbs come off.",
]

class Row:
	extends RefCounted
	var panel: PanelContainer
	var shown: Label
	var step: Callable
	var value: Callable

var page: Page = Page.PICTURE
var _rows: Array[Row] = []
var _row: int = 0
var _root: Control
var _title: Label
var _steps: HBoxContainer
var _body: VBoxContainer
var _list: VBoxContainer
var _help: Label
var _next: Button
var _skip: Button
var _change_hint: HBoxContainer
var _pad: PadCheck
var _picture: TextureRect
var _shot: AudioStreamPlayer
var _voice: AudioStreamPlayer
var _said: int = 0


## A fresh install: nothing shown or finished yet.
static func wanted() -> bool:
	return TutorialStore.persistent() and not TutorialStore.seen(SEEN) and TutorialStore.is_fresh()


func _init() -> void:
	layer = 44
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	_root.add_child(RunUi.wash(0.9))
	var safe := RunUi.SafeArea.new(80, 34, 26)
	_root.add_child(safe)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	safe.add_child(column)
	var head := HBoxContainer.new()
	column.add_child(head)
	_title = RunUi.heading("", 40)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_title)
	_steps = HBoxContainer.new()
	_steps.add_theme_constant_override("separation", 6)
	_steps.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_steps)
	for i: int in TITLES.size():
		var bar := ColorRect.new()
		bar.custom_minimum_size = Vector2(46, 5)
		_steps.add_child(bar)
	_help = RunUi.label("", 20, RunUi.C_TEXT, true)
	column.add_child(_help)
	_body = VBoxContainer.new()
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.alignment = BoxContainer.ALIGNMENT_CENTER
	_body.add_theme_constant_override("separation", 14)
	column.add_child(_body)
	_picture = TextureRect.new()
	_picture.texture = load("res://assets/ui/setup/dark.webp") as Texture2D  # Only while this is open.
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_picture.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.add_child(_picture)
	_pad = PadCheck.new()
	_body.add_child(_pad)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 6)
	_body.add_child(_list)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 26)
	column.add_child(foot)
	_change_hint = HBoxContainer.new()
	RunUi.command(_change_hint, "‹  ›", "Change")
	foot.add_child(_change_hint)
	RunUi.command(foot, "B", "Back")
	var space := Control.new()
	space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(space)
	_skip = _button("Y", "Skip setup", _finish.bind(false))
	foot.add_child(_skip)
	_next = _button("A", "Continue", _on_next)
	foot.add_child(_next)
	_shot = AudioStreamPlayer.new()
	_shot.bus = &"SFX"
	_shot.volume_db = -6.0
	add_child(_shot)
	_voice = AudioStreamPlayer.new()
	_voice.bus = &"Voice"
	add_child(_voice)
	Settings.changed.connect(_refresh)
	Input.joy_connection_changed.connect(func(_d: int, _c: bool) -> void: _refresh())
	show_page(Page.PICTURE)


func _button(key: String, words: String, action: Callable) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(210, 48)
	b.add_theme_font_size_override("font_size", 20)
	RunUi.action(b, key == "A", RunUi.C_FOCUS, 12)
	RunUi.key_text(b, key, words)
	b.pressed.connect(action)
	return b


func show_page(to: Page) -> void:
	page = to
	_row = 0
	for c: Node in _list.get_children():
		c.queue_free()
	_rows.clear()
	match page:
		Page.PICTURE:
			_add("Brightness", func(d: int) -> void: Settings.cycle(&"brightness", d), func() -> String: return Settings.choice_name(&"brightness"))
		Page.SOUND:
			_add("Listening on", func(d: int) -> void: Settings.cycle(&"speaker", d), func() -> String: return Settings.choice_name(&"speaker"))
			_add("Sound effects", func(d: int) -> void: Settings.cycle_effects_level(d), Settings.effects_name)
			_add("Voices", func(d: int) -> void: Settings.cycle_voice_level(d), Settings.voice_name)
			_add("Music", func(d: int) -> void: Settings.cycle_music_level(d), Settings.music_name)
		Page.GORE:
			_add("Gore", func(d: int) -> void: Settings.cycle_gore_level(d), Settings.gore_name)
		Page.CONTROLLER:
			_add("Layout", func(d: int) -> void: Settings.cycle_control_preset(d), func() -> String: return ControlMap.PRESET_NAMES[Settings.control_preset()])
			_add("Vibration", func(d: int) -> void:
				Settings.cycle(&"vibration", d)
				Rumble.preview(), func() -> String: return Settings.choice_name(&"vibration"))
	_title.text = TITLES[page]
	for i: int in TITLES.size():
		(_steps.get_child(i) as ColorRect).color = RunUi.C_FOCUS if i == page else (RunUi.C_ACCENT if i < page else RunUi.C_LINE)
	_picture.visible = page == Page.PICTURE
	_pad.visible = page == Page.CONTROLLER
	_change_hint.visible = not _rows.is_empty()
	_pad.set_process_input(_pad.visible)
	RunUi.key_text(_next, "A", "Start Boot camp" if page == Page.READY else "Continue")
	RunUi.key_text(_skip, "Y", "Main menu" if page == Page.READY else "Skip setup")
	_refresh()
	RunUi.reveal(_body)


func _add(title: String, step: Callable, value: Callable) -> void:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(760, 52)
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var h := HBoxContainer.new()
	panel.add_child(h)
	var name_label := RunUi.label(title, 21)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(name_label)
	var index: int = _rows.size()
	h.add_child(_arrow("‹", index, -1))
	var shown := RunUi.heading("", 21, RunUi.C_ACCENT)
	shown.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	shown.custom_minimum_size.x = 190
	h.add_child(shown)
	h.add_child(_arrow("›", index, 1))
	_list.add_child(panel)
	var row := Row.new()
	row.panel = panel
	row.step = step
	row.value = value
	row.shown = shown
	_rows.append(row)


func _arrow(text: String, index: int, direction: int) -> Button:
	var b := Button.new()
	b.flat = true
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size.x = 48
	b.add_theme_font_size_override("font_size", 26)
	b.add_theme_color_override("font_color", RunUi.C_ACCENT)
	b.pressed.connect(func() -> void:
		_row = index
		_change(direction))
	return b


func _refresh() -> void:
	for i: int in _rows.size():
		var row: Row = _rows[i]
		row.panel.add_theme_stylebox_override("panel", RunUi.row_style(i == _row))
		row.shown.text = str(row.value.call())
	match page:
		Page.PICTURE:
			_help.text = "Raise it until you can just make out the ladder on the wall behind him."
			var gain: float = Settings.brightness_gain()
			_picture.modulate = Color(gain, gain, gain)
		Page.SOUND:
			_help.text = Glyphs.hint("{X} plays a shot and a voice. Pick what you're listening on and set what's too loud.")
		Page.GORE:
			_help.text = GORE_WORDS[clampi(Settings.gore_level, 0, 2)]
		Page.CONTROLLER:
			var pads: Array[int] = Input.get_connected_joypads()
			_help.text = "%s. Try the sticks, triggers, bumpers and D-pad: each lights as it works." % Input.get_joy_name(pads[0]) if not pads.is_empty() \
					else "No controller yet. Connect one by Bluetooth or USB-C: the game is played with one."
		Page.READY:
			_help.text = "Boot camp takes about 3 minutes and teaches the moves, the guns and your first two active parts. After it comes Survival: waves, new gear after each, and a boss every fifth."


func _change(direction: int) -> void:
	if _rows.is_empty():
		return
	RunUi.click()
	_rows[_row].step.call(direction)


func _on_next() -> void:
	Sfx.play_menu(&"menu_accept")
	if page == Page.READY:
		_finish(true)
	else:
		show_page((page + 1) as Page)


## A shot, then a man's voice, at the levels set here.
func play_sample() -> void:
	var shots: Array = Sfx.bank(&"mp5_shot")
	if not shots.is_empty():
		_shot.stream = shots[_said % shots.size()]
		_shot.play()
	VoiceBank.preload_voice(&"ming")
	_voice.stream = VoiceBank.get_clip(&"ming", &"contact", SAMPLE_LINES[_said % SAMPLE_LINES.size()])
	_said += 1
	var wait := create_tween()
	wait.tween_interval(0.35)
	wait.tween_callback(_voice.play)


func _finish(boot_camp: bool) -> void:
	TutorialStore.mark(SEEN)
	finished.emit(boot_camp)
	queue_free()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_accept"):
		_on_next()
	elif event.is_action_pressed(&"ui_cancel"):
		Sfx.play_menu(&"menu_back")
		if page == Page.PICTURE:
			_finish(false)
		else:
			show_page((page - 1) as Page)
	elif InputBindings.menu_pressed(event, &"switch_weapon"):
		Sfx.play_menu(&"menu_back")
		_finish(false)
	elif InputBindings.menu_pressed(event, &"reload") and page == Page.SOUND:
		play_sample()
	elif event.is_action_pressed(&"ui_left"):
		_change(-1)
	elif event.is_action_pressed(&"ui_right"):
		_change(1)
	elif event.is_action_pressed(&"ui_up") or event.is_action_pressed(&"ui_down"):
		if _rows.size() > 1:
			_row = clampi(_row + (1 if event.is_action_pressed(&"ui_down") else -1), 0, _rows.size() - 1)
			RunUi.tick()
			_refresh()
	elif InputBindings.menu_pressed(event, &"pause") or InputBindings.menu_pressed(event, &"body_status"):
		pass  # The menu under it mustn't open Options or the loadout.
	else:
		return
	get_viewport().set_input_as_handled()


## The controller drawn flat: every button lights while it's down, the sticks move.
class PadCheck:
	extends Control
	const TINT := Color("33424b")
	## Button -> where, in units of the drawing's half width.
	const AT: Dictionary[int, Vector2] = {
		JOY_BUTTON_A: Vector2(0.56, 0.16), JOY_BUTTON_B: Vector2(0.68, 0.0), JOY_BUTTON_X: Vector2(0.44, 0.0), JOY_BUTTON_Y: Vector2(0.56, -0.16),
		JOY_BUTTON_DPAD_UP: Vector2(-0.28, 0.18), JOY_BUTTON_DPAD_DOWN: Vector2(-0.28, 0.42), JOY_BUTTON_DPAD_LEFT: Vector2(-0.38, 0.30), JOY_BUTTON_DPAD_RIGHT: Vector2(-0.18, 0.30),
		JOY_BUTTON_LEFT_SHOULDER: Vector2(-0.56, -0.40), JOY_BUTTON_RIGHT_SHOULDER: Vector2(0.56, -0.40),
		ControlMap.LT: Vector2(-0.56, -0.60), ControlMap.RT: Vector2(0.56, -0.60),
		JOY_BUTTON_BACK: Vector2(-0.14, -0.04), JOY_BUTTON_START: Vector2(0.14, -0.04),
	}
	var _down: Dictionary[int, bool] = {}
	var _seen: Dictionary[int, bool] = {}
	var _sticks: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]

	func _init() -> void:
		custom_minimum_size = Vector2(0, 300)
		mouse_filter = MOUSE_FILTER_IGNORE

	func _ready() -> void:
		Settings.prompts_changed.connect(queue_redraw)

	func _input(event: InputEvent) -> void:
		var jb := event as InputEventJoypadButton
		if jb:
			_down[jb.button_index] = jb.pressed
			_seen[jb.button_index] = true
			queue_redraw()
		var jm := event as InputEventJoypadMotion
		if jm:
			if jm.axis in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]:
				_down[ControlMap.TRIGGER + jm.axis] = jm.axis_value > 0.3
				if jm.axis_value > 0.3:
					_seen[ControlMap.TRIGGER + jm.axis] = true
			elif jm.axis <= JOY_AXIS_RIGHT_Y:
				_sticks[jm.axis / 2][jm.axis % 2] = jm.axis_value
			queue_redraw()

	func _draw() -> void:
		var c := size * 0.5 + Vector2(0, 8)
		var s := 250.0
		var body := PackedVector2Array()
		for p: Vector2 in [Vector2(-0.62, -0.30), Vector2(0.62, -0.30), Vector2(0.86, -0.06), Vector2(0.98, 0.52), Vector2(0.80, 0.56), Vector2(0.52, 0.40),
				Vector2(0.10, 0.52), Vector2(-0.10, 0.52), Vector2(-0.52, 0.40), Vector2(-0.80, 0.56), Vector2(-0.98, 0.52), Vector2(-0.86, -0.06)]:
			body.append(c + p * s)
		draw_colored_polygon(body, Color("18242c"))
		body.append(body[0])
		draw_polyline(body, RunUi.C_LINE, 2.0, true)
		for i: int in 2:
			var at := c + (Vector2(-0.56, 0.0) if i == 0 else Vector2(0.26, 0.28)) * s
			var click: bool = _down.get(JOY_BUTTON_LEFT_STICK if i == 0 else JOY_BUTTON_RIGHT_STICK, false)
			draw_circle(at, 36, TINT, true, -1, true)
			draw_circle(at + _sticks[i] * 16.0, 23, RunUi.C_FOCUS if click else (RunUi.C_ACCENT if _sticks[i].length() > 0.2 else Color("6c7c84")), true, -1, true)
		for code: int in AT:
			var shown := Glyphs.menu(Glyphs.code_name(code))
			var h := 30.0 if not shown.begins_with("D-pad") else 24.0
			var w := Glyphs.cap_width(shown, h)
			var lit: bool = _down.get(code, false)
			var tint := RunUi.C_FOCUS if lit else (RunUi.C_ACCENT if _seen.has(code) else Color("8b9aa1"))
			if shown.begins_with("D-pad"):
				draw_rect(Rect2(c + AT[code] * s - Vector2(12, 12), Vector2(24, 24)), tint)
			else:
				Glyphs.draw_cap(self, Rect2(c + AT[code] * s - Vector2(w, h) * 0.5, Vector2(w, h)), shown, RunUi.DISPLAY, 18, tint, RunUi.C_INK)
