class_name ControlsScreen
extends CanvasLayer
## Every action and the button it's on (docs/polish-plan.md F3). A on a row
## waits for the new button. If something else uses it at the same time, a
## question comes first: swap them, keep both, or leave it. The word
## "shared" marks the actions on one button. The menus' own buttons never move.

signal closed

const WAIT: float = 5.0

var _rows: Dictionary[StringName, Button] = {}
var _caps: Dictionary[StringName, RunUi.KeyCap] = {}
var _shared: Dictionary[StringName, Label] = {}
var _list: GridContainer
var _preset: Label
var _note: Label
var _dialog: PanelContainer
var _ask: Label
var _why: Label
var _answers: VBoxContainer
var _bar: ColorRect
## The action waiting for a button, or being asked about.
var _action: StringName = &""
var _code: int = -1
var _waiting: bool = false
var _left: float = 0.0
var _root: Control


func _init() -> void:
	layer = 103
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	_root.add_child(RunUi.wash(0.94))
	var safe := RunUi.SafeArea.new(60, 20, 16)
	_root.add_child(safe)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	safe.add_child(column)
	var heading := HBoxContainer.new()
	column.add_child(heading)
	var title := RunUi.heading("BUTTONS", 34)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(title)
	_preset = RunUi.heading("", 20, RunUi.C_ACCENT)
	heading.add_child(_preset)
	_list = GridContainer.new()
	_list.columns = 2
	_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("h_separation", 18)
	_list.add_theme_constant_override("v_separation", 6)
	column.add_child(_list)
	# Down the left column, then the right.
	var ids: Array[StringName] = ControlMap.ACTIONS.keys()
	var half: int = ceili(ids.size() * 0.5)
	for i: int in half:
		_row(ids[i])
		if i + half < ids.size():
			_row(ids[i + half])
	_note = RunUi.label("", 17, RunUi.C_DIM, true)
	_note.custom_minimum_size.y = 26
	column.add_child(_note)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 26)
	column.add_child(foot)
	RunUi.command(foot, "A", "Change")
	RunUi.command(foot, "X", "Reset this one")
	RunUi.command(foot, "Y", "Reset all")
	RunUi.command(foot, "B", "Back")
	_build_dialog()
	Settings.prompts_changed.connect(_refresh)
	_refresh()
	var first: Button = _rows[ids[0]]
	first.grab_focus()
	RunUi.reveal(_root)


func _row(action: StringName) -> void:
	var b := RunUi.row_button(ControlMap.ACTIONS[action], 20)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_EXPAND_FILL
	b.pressed.connect(listen.bind(action))
	b.focus_entered.connect(_describe.bind(action))
	b.mouse_entered.connect(b.grab_focus)
	_list.add_child(b)
	_rows[action] = b
	var right := HBoxContainer.new()
	right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right.alignment = BoxContainer.ALIGNMENT_END
	right.add_theme_constant_override("separation", 12)
	b.add_child(right)
	right.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	right.offset_right = -16
	var mark := RunUi.label("shared", 16, RunUi.C_WARN)
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	right.add_child(mark)
	_shared[action] = mark
	var cap := RunUi.KeyCap.new(Glyphs.bound(action))
	right.add_child(cap)
	_caps[action] = cap


func _build_dialog() -> void:
	_dialog = PanelContainer.new()
	var glass: StyleBoxFlat = RunUi.box(true)
	glass.bg_color = Color(RunUi.C_INK, 0.99)
	glass.shadow_color = Color(0, 0, 0, 0.5)
	glass.shadow_size = 18
	glass.set_content_margin_all(24)
	_dialog.add_theme_stylebox_override("panel", glass)
	_dialog.custom_minimum_size = Vector2(620, 0)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(center)
	center.add_child(_dialog)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	_dialog.add_child(v)
	_ask = RunUi.heading("", 26)
	v.add_child(_ask)
	_why = RunUi.label("", 18, RunUi.C_DIM, true)
	v.add_child(_why)
	_bar = ColorRect.new()
	_bar.color = RunUi.C_FOCUS
	_bar.custom_minimum_size = Vector2(0, 4)
	v.add_child(_bar)
	_answers = VBoxContainer.new()
	_answers.add_theme_constant_override("separation", 6)
	v.add_child(_answers)
	for words: String in ["Swap them", "Keep both on it", "Leave it as it was"]:
		var b := RunUi.row_button(words, 20)
		_answers.add_child(b)
	(_answers.get_child(0) as Button).pressed.connect(_answer.bind(true))
	(_answers.get_child(1) as Button).pressed.connect(_answer.bind(false))
	(_answers.get_child(2) as Button).pressed.connect(_done)
	_dialog.hide()
	set_process(false)


## Waits for the button `action` should go on.
func listen(action: StringName) -> void:
	_action = action
	_waiting = true
	_left = WAIT
	_ask.text = "PRESS A BUTTON"
	_why.text = "For %s. Any button or trigger. Wait to leave it as it is." % ControlMap.ACTIONS[action]
	_answers.hide()
	_bar.show()
	_dialog.show()
	_rows[action].release_focus()
	RunUi.reveal(_dialog)
	set_process(true)


func is_listening() -> bool:
	return _waiting


func _process(delta: float) -> void:
	_left -= delta
	_bar.scale.x = maxf(_left / WAIT, 0.0)
	if _left <= 0.0:
		_done()


func _input(event: InputEvent) -> void:
	if _waiting:
		var code: int = ControlMap.pressed(event)
		var key := event as InputEventKey
		if key and key.pressed and key.physical_keycode == KEY_ESCAPE:
			_done()
		elif code >= 0:
			_offer(code)
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"ui_cancel") or InputBindings.menu_pressed(event, &"pause"):
		Sfx.play_menu(&"menu_back")
		if _dialog.visible:
			_done()
		else:
			_leave()
	elif _dialog.visible:
		return
	elif InputBindings.menu_pressed(event, &"reload"):
		_reset_focused()
	elif InputBindings.menu_pressed(event, &"switch_weapon"):
		Settings.use_control_preset(ControlMap.Preset.DEFAULT)
		Sfx.play_menu(&"menu_accept")
		_note.text = "Every button is back where it was."
	else:
		return
	get_viewport().set_input_as_handled()


## `code` was pressed for the waiting action.
func _offer(code: int) -> void:
	_waiting = false
	set_process(false)
	if code == Settings.controls[_action]:
		_done()
		return
	_code = code
	var with: Array[StringName] = Settings.would_clash(_action, code)
	if with.is_empty():
		_answer(false)
		return
	var other: StringName = with[0]
	_ask.text = "%s IS TAKEN" % Glyphs.menu(Glyphs.code_name(code)).to_upper()
	_why.text = "It's %s. With both on it, one press does both while you're %s." % [ControlMap.ACTIONS[other], ControlMap.shared_context(_action, other)]
	_bar.hide()
	_answers.show()
	_dialog.reset_size()
	(_answers.get_child(0) as Button).grab_focus()
	Sfx.play_menu(&"menu_back", -4.0)


func _answer(swap: bool) -> void:
	Settings.set_control(_action, _code, swap)
	Sfx.play_menu(&"menu_accept")
	_done()


func _done() -> void:
	_waiting = false
	set_process(false)
	_dialog.hide()
	if _rows.has(_action):
		_rows[_action].grab_focus()


## X: this action goes back to its default button.
func _reset_focused() -> void:
	for action: StringName in _rows:
		if not _rows[action].has_focus():
			continue
		var code: int = ControlMap.preset(ControlMap.Preset.DEFAULT)[action]
		_action = action
		if code != Settings.controls[action]:
			_dialog.show()
			_offer(code)


func _describe(action: StringName) -> void:
	var with: Array[StringName] = ControlMap.clashes(Settings.controls, action)
	if not with.is_empty():
		_note.text = "Shares its button with %s while you're %s." % [ControlMap.ACTIONS[with[0]], ControlMap.shared_context(action, with[0])]
	elif action == &"active_use":
		_note.text = "Some parts are held while you look. A thumb can't do both, so a bumper or a trigger works best."
	elif action == &"clinch":
		_note.text = "Grabs a man, catches a loose weapon, executes a man who gave up."
	elif action in [&"fire", &"aim"]:
		_note.text = "An active in your hands takes over Fire and Aim."
	else:
		_note.text = "Menus keep their own buttons."


func _refresh() -> void:
	_preset.text = ControlMap.PRESET_NAMES[Settings.control_preset()].to_upper()
	for action: StringName in _rows:
		_caps[action].show_key(Glyphs.bound(action))
		_shared[action].visible = not ControlMap.clashes(Settings.controls, action).is_empty()
		if _rows[action].has_focus():
			_describe(action)


func _leave() -> void:
	closed.emit()
	queue_free()
