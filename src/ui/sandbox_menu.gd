class_name SandboxMenu
extends Control
## Shared by the title and Pause. Edit a draft so Back never changes a fight.
signal confirmed(changed: bool)
signal cancelled

const LABELS: Dictionary[String, String] = {
	"emp_specialist": "EMP Specialist", "mg42_gunner": "MG42 Team",
	"hk09": "HK-09   /   Ground", "hk09f": "HK-09F   /   Flight", "hk12": "HK-12   /   Heavy", "hk50": "HK-50   /   Ravager",
}

var _apply: Button
var _map: Label
var _count: Label
var _hint: Label
var _groups: Dictionary[String, Button] = {}
var _buttons: Dictionary[String, Button] = {}
var _enabled: Array[String] = []
var _defaults: Array[String] = []
var _use_defaults := true
var _in_session := false
var _running := false
var _range := false


func open(path: String, map_name: String, in_session := false, running := false) -> void:
	_in_session = in_session
	_running = running
	_range = path.get_file() == "test_room.tscn"
	_defaults = _map_roles(path)
	_map.text = map_name.to_upper()
	_use_defaults = Settings.sandbox_roster == null
	_enabled = _defaults.duplicate() if _use_defaults else Settings.sandbox_roster.roles.duplicate()
	_refresh()
	show()
	_apply.grab_focus()
	RunUi.reveal(self)


## Show the roles that can actually arrive with the selected map's normal rules.
func _map_roles(path: String) -> Array[String]:
	var roles: Array[String] = []
	if _range:
		roles = ["gunman", "enforcer", "bruiser", "red_pole", "grenadier", "mg42_gunner", "kite", "hornet"]
		roles.append_array(SandboxRoster.GROUPS["Robots"])
	else:
		var config := load("res://data/levels/%s_spawns.tres" % path.get_file().get_basename()) as RollingSpawnConfig
		roles = config.men()
		roles.erase("mg42_loader")
		if config.attack_dog_weight > 0.0:
			roles.append("attack_dog")
		if config.hunter_interval > 0:
			roles.append_array(SandboxRoster.GROUPS["Robots"])
	return roles


func _ready() -> void:
	hide()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(RunUi.wash(0.62))
	var safe := RunUi.SafeArea.new(32, 16, 16)
	add_child(safe)
	var center := CenterContainer.new()
	safe.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 1000
	var glass := RunUi.box(false)
	glass.set_border_width_all(0)
	glass.border_width_top = 3
	glass.border_color = RunUi.C_FOCUS
	glass.set_content_margin_all(22)
	panel.add_theme_stylebox_override("panel", glass)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)
	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation", 16)
	box.add_child(heading)
	heading.add_child(RunUi.heading("SANDBOX", 36))
	_map = RunUi.heading("", 20, RunUi.C_FOCUS)
	_map.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(_map)
	_count = RunUi.heading("", 18, RunUi.C_ACCENT)
	heading.add_child(_count)

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 10)
	box.add_child(actions)
	_apply = _button(actions, "", _confirm)
	_apply.size_flags_stretch_ratio = 1.5
	_button(actions, "SELECT ALL", _select_all)
	_button(actions, "CLEAR ALL", _set_roles.bind([], false))
	_button(actions, "MAP DEFAULTS", _reset)

	var grid := HBoxContainer.new()
	grid.add_theme_constant_override("separation", 14)
	box.add_child(grid)
	var column: VBoxContainer
	for group: String in SandboxRoster.GROUPS:
		if group != "Robots":
			column = VBoxContainer.new()
			column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			column.add_theme_constant_override("separation", 4)
			grid.add_child(column)
		var head := _button(column, "", _toggle_group.bind(group))
		_groups[group] = head
		for role: String in SandboxRoster.GROUPS[group]:
			var title: String = LABELS.get(role, role.capitalize())
			var b := _button(column, title, _toggle.bind(role))
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			for state: String in ["normal", "hover", "focus", "pressed", "hover_pressed"]:
				b.get_theme_stylebox(state).content_margin_left = 48
			b.draw.connect(_draw_check.bind(b, role))
			_buttons[role] = b
	# The wider action buttons sit close to the headings. Keep horizontal
	# D-pad steps on the same row instead of jumping diagonally up to them.
	_apply.focus_neighbor_bottom = _apply.get_path_to(_groups["Infantry"])
	for i: int in range(1, grid.get_child_count()):
		var left := grid.get_child(i - 1)
		var right := grid.get_child(i)
		for j: int in mini(left.get_child_count(), right.get_child_count()):
			var a := left.get_child(j) as Button
			var b := right.get_child(j) as Button
			a.focus_neighbor_right = a.get_path_to(b)
			b.focus_neighbor_left = b.get_path_to(a)

	_hint = RunUi.label("", 17, RunUi.C_DIM)
	box.add_child(_hint)
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 22)
	box.add_child(footer)
	RunUi.command(footer, "D-PAD", "Move")
	RunUi.command(footer, "A", "Select")
	RunUi.command(footer, "START", "Confirm")
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(spacer)
	var back := _button(footer, "B    Back", _cancel)
	back.size_flags_horizontal = Control.SIZE_SHRINK_END
	back.custom_minimum_size.x = 120
	back.focus_mode = Control.FOCUS_NONE


func _button(parent: Container, title: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = title
	b.custom_minimum_size.y = 43
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", 19)
	RunUi.action(b)
	b.pressed.connect(action)
	b.mouse_entered.connect(b.grab_focus)
	b.focus_entered.connect(func() -> void: Sfx.play_menu(&"wheel_tick", -12.0))
	parent.add_child(b)
	return b


func _draw_check(b: Button, role: String) -> void:
	var at := Vector2(16, roundf((b.size.y - 18) * 0.5))
	var lit := b.has_focus() or b.button_pressed
	var ink := RunUi.C_INK if lit else RunUi.C_DIM
	if role in _enabled:
		b.draw_rect(Rect2(at, Vector2(18, 18)), RunUi.C_INK if lit else RunUi.C_ACCENT)
		b.draw_polyline([at + Vector2(3, 9), at + Vector2(7, 13), at + Vector2(15, 5)],
				RunUi.C_FOCUS if lit else RunUi.C_INK, 2.5, true)
	else:
		b.draw_rect(Rect2(at, Vector2(18, 18)), ink, false, 2)


func _refresh() -> void:
	for role: String in _buttons:
		var b := _buttons[role]
		b.accessibility_name = b.text + (", on" if role in _enabled else ", off")
		b.add_theme_color_override("font_color", RunUi.C_TEXT if role in _enabled else RunUi.C_DIM)
		b.queue_redraw()
	for group: String in _groups:
		var roles: Array = SandboxRoster.GROUPS[group]
		var n := 0
		for role: String in roles:
			n += int(role in _enabled)
		var head := _groups[group]
		head.text = "%s     %d / %d" % [group.to_upper(), n, roles.size()]
		head.add_theme_color_override("font_color", RunUi.C_ACCENT if n else RunUi.C_DIM)
	_count.text = "%s    /    %d OF %d ENEMY TYPES" % ["MAP DEFAULTS" if _use_defaults else "CUSTOM", _enabled.size(), _buttons.size()]
	_apply.text = "APPLY" if _in_session else "START SANDBOX"
	if _enabled.is_empty():
		_hint.text = "No enemies will spawn. Explore freely or select a group to enable it."
	elif _running:
		_hint.text = "Applying a new selection clears the current enemies and restarts spawns."
	elif _range:
		_hint.text = "Start Wave mode from the pause menu to fight your selection. Practice targets and drills stay the same."
	elif _in_session:
		_hint.text = "Spawns are stopped. Choose Enemies in the pause menu to start them."
	else:
		_hint.text = "Select a heading to toggle a whole group. Only one boss and one robot can be active at a time."


func _toggle(role: String) -> void:
	if role in _enabled:
		_enabled.erase(role)
	else:
		_enabled.append(role)
	_use_defaults = false
	_refresh()


func _toggle_group(group: String) -> void:
	var roles: Array = SandboxRoster.GROUPS[group]
	var all_on := roles.all(func(role: String) -> bool: return role in _enabled)
	for role: String in roles:
		if all_on:
			_enabled.erase(role)
		elif role not in _enabled:
			_enabled.append(role)
	_use_defaults = false
	_refresh()


func _select_all() -> void:
	_set_roles(_buttons.keys(), false)


func _reset() -> void:
	_set_roles(_defaults, true)


func _set_roles(roles: Array, defaults: bool) -> void:
	_enabled.assign(roles)
	_use_defaults = defaults
	_refresh()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_cancel()
	elif event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		_confirm()


func _cancel() -> void:
	hide()
	Sfx.play_menu(&"menu_back")
	cancelled.emit()


func _confirm() -> void:
	var roster := null if _use_defaults else SandboxRoster.new(_enabled)
	var previous := Settings.sandbox_roster
	var changed := (previous == null) != (roster == null) or (roster != null and previous.roles != roster.roles)
	if changed:
		Settings.sandbox_roster = roster
		Settings.save_settings()
	hide()
	Sfx.play_menu(&"menu_accept")
	confirmed.emit(changed)
