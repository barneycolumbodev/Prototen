class_name RunOverScreen
extends CanvasLayer
## The end of a Survival run (docs/design.md §8.2): the wave reached, the
## kills, the kit, what was picked up. A retries the run immediately (same map
## + track/kit), B or the second option returns to the main menu.

signal retry
signal done

var selected: int = 0
var _box: VBoxContainer
var _open_time: int = 0
var _buttons: Array[Button] = []


func _init() -> void:
	layer = 107
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false


func _ready() -> void:
	var root: Control = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)
	root.add_child(RunUi.wash(0.90))
	var safe := RunUi.SafeArea.new(36, 22, 22)
	root.add_child(safe)
	var center := CenterContainer.new()
	safe.add_child(center)
	_box = VBoxContainer.new()
	_box.custom_minimum_size.x = 900
	_box.add_theme_constant_override("separation", 15)
	center.add_child(_box)


func show_run(r: RunState, new_record: bool = false) -> void:
	for c: Node in _box.get_children():
		c.queue_free()
	_buttons.clear()
	selected = 0
	var heading := HBoxContainer.new()
	_box.add_child(heading)
	var title := RunUi.heading("VICTORY" if r.victory else "RUN OVER", 56, RunUi.C_GOLD if r.victory else RunUi.C_WARN)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(title)
	if new_record:
		heading.add_child(RunUi.heading("NEW RECORD", 24, RunUi.C_GOLD))

	var guns := PackedStringArray()
	for g: WeaponData in r.guns:
		guns.append(g.display_name)
	var acts := PackedStringArray()
	for a: ActivePartData in r.loadout.actives():
		acts.append(a.display_name)
	var passives: int = 0
	for p: PartData in r.loadout.parts:
		if not p.fixed and not p.is_active():
			passives += 1

	var scores := HBoxContainer.new()
	scores.add_theme_constant_override("separation", 8)
	_box.add_child(scores)
	_score(scores, "EXTRACTED AFTER WAVE" if r.victory else ("ENDLESS WAVE" if r.endless else "WAVE REACHED"), r.wave)
	_score(scores, "KILLS", r.kills)
	_score(scores, "PASSIVES", passives)

	var report := HBoxContainer.new()
	report.add_theme_constant_override("separation", 28)
	_box.add_child(report)
	var kit := VBoxContainer.new()
	kit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kit.add_theme_constant_override("separation", 6)
	report.add_child(kit)
	kit.add_child(RunUi.heading("TRACK   /   " + r.doctrine.display_name.to_upper(), 19, r.doctrine.badge_color))
	kit.add_child(RunUi.heading("WEAPONS", 16, RunUi.C_DIM))
	kit.add_child(RunUi.label(", ".join(guns), 16, RunUi.C_TEXT, true))
	kit.add_child(RunUi.heading("ACTIVES", 16, RunUi.C_DIM))
	kit.add_child(RunUi.label("\n".join(acts), 16, RunUi.C_TEXT, true))
	var hist: Array[String] = r.history.slice(maxi(r.history.size() - 8, 0))
	if not hist.is_empty():
		var logbook := VBoxContainer.new()
		logbook.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		report.add_child(logbook)
		logbook.add_child(RunUi.heading("RECENT UPGRADES AND SALVAGE", 19, RunUi.C_DIM))
		logbook.add_child(RunUi.label("\n".join(hist), 15, RunUi.C_TEXT, true))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_box.add_child(row)
	_add_button(row, "RETRY RUN", 0, _do_retry)
	_add_button(row, "MAIN MENU", 1, _do_menu)
	var commands := HBoxContainer.new()
	commands.add_theme_constant_override("separation", 24)
	_box.add_child(commands)
	RunUi.command(commands, "‹  ›", "Select")
	RunUi.command(commands, "A", "Confirm")
	RunUi.command(commands, "B", "Main menu")
	_refresh_buttons()
	visible = true
	RunUi.reveal(_box, 0.28)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_open_time = Time.get_ticks_msec()


static func _score(parent: Control, caption: String, value: int) -> void:
	var plate := PanelContainer.new()
	plate.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var style := RunUi.box(false)
	style.set_content_margin_all(13)
	plate.add_theme_stylebox_override("panel", style)
	parent.add_child(plate)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	plate.add_child(col)
	col.add_child(RunUi.heading(caption, 16, RunUi.C_DIM))
	col.add_child(RunUi.heading(str(value), 36))


func _add_button(parent: Control, text: String, idx: int, cb: Callable) -> void:
	var b: Button = Button.new()
	b.text = text
	b.custom_minimum_size.y = 50
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 18)
	b.pressed.connect(cb)
	b.mouse_entered.connect(func() -> void:
		selected = idx
		_refresh_buttons())
	parent.add_child(b)
	_buttons.append(b)


func _refresh_buttons() -> void:
	for i: int in _buttons.size():
		RunUi.action(_buttons[i], i == selected)


func _do_retry() -> void:
	Sfx.play_menu(&"menu_accept")
	visible = false
	retry.emit()


func _do_menu() -> void:
	Sfx.play_menu(&"menu_back")
	visible = false
	done.emit()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		return
	if Time.get_ticks_msec() - _open_time < 900:
		return
	if event.is_action_pressed(&"ui_left") or event.is_action_pressed(&"ui_up"):
		if selected != 0:
			Sfx.play_menu(&"wheel_tick")
		selected = 0
		_refresh_buttons()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"ui_right") or event.is_action_pressed(&"ui_down"):
		if selected != 1:
			Sfx.play_menu(&"wheel_tick")
		selected = 1
		_refresh_buttons()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"ui_accept"):
		get_viewport().set_input_as_handled()
		if selected == 0:
			_do_retry()
		else:
			_do_menu()
	elif event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_do_menu()
