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
	_box = VBoxContainer.new()
	_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_box.add_theme_constant_override("separation", 8)
	root.add_child(_box)


func show_run(r: RunState, new_record: bool = false) -> void:
	for c: Node in _box.get_children():
		c.queue_free()
	_buttons.clear()
	selected = 0
	var t: Label = RunUi.label("VICTORY" if r.victory else "RUN OVER", 46, RunUi.C_GOLD if r.victory else RunUi.C_WARN)
	t.add_theme_font_override("font", RunUi.title_font())
	_center(t)
	if new_record:
		_center(RunUi.label("★  NEW RECORD!  ★", 20, RunUi.C_GOLD))
	var outcome: String = "Extracted after wave" if r.victory else ("Endless  ·  Fell on wave" if r.endless else "Fell on wave")
	_center(RunUi.label("%s %d  ·  %d kills" % [outcome, r.wave, r.kills], 22))
	var guns: PackedStringArray = PackedStringArray()
	for g: WeaponData in r.guns:
		guns.append(g.display_name)
	var acts: PackedStringArray = PackedStringArray()
	for a: ActivePartData in r.loadout.actives():
		acts.append(a.display_name)
	var passives: int = 0
	for p: PartData in r.loadout.parts:
		if not p.fixed and not p.is_active():
			passives += 1
	_center(RunUi.label("%s  ·  %s" % [r.doctrine.display_name, ", ".join(guns)], 16, RunUi.C_ACCENT))
	_center(RunUi.label("%s  ·  %d passives" % [", ".join(acts), passives], 16, RunUi.C_ACCENT))
	var hist: Array[String] = r.history.slice(maxi(r.history.size() - 8, 0))
	if not hist.is_empty():
		_center(RunUi.label("\n".join(hist), 14, RunUi.C_DIM))
	var gap: Control = Control.new()
	gap.custom_minimum_size = Vector2(0, 12)
	_box.add_child(gap)
	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 18)
	_box.add_child(row)
	_add_button(row, "RETRY RUN", 0, _do_retry)
	_add_button(row, "MAIN MENU", 1, _do_menu)
	_center(RunUi.label("A  confirm / retry      ◀ ▶  select      B  main menu", 14, RunUi.C_DIM))
	_refresh_buttons()
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_open_time = Time.get_ticks_msec()


func _add_button(parent: Control, text: String, idx: int, cb: Callable) -> void:
	var b: Button = Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(210, 44)
	b.add_theme_font_size_override("font_size", 18)
	b.pressed.connect(cb)
	b.mouse_entered.connect(func() -> void:
		selected = idx
		_refresh_buttons())
	parent.add_child(b)
	_buttons.append(b)


func _refresh_buttons() -> void:
	for i: int in _buttons.size():
		var lit: bool = i == selected
		var accent: Color = RunUi.C_ACCENT if i == 0 else RunUi.C_DIM
		_buttons[i].add_theme_stylebox_override("normal", RunUi.box(lit, accent))
		_buttons[i].add_theme_stylebox_override("hover", RunUi.box(true, accent))
		_buttons[i].add_theme_stylebox_override("focus", RunUi.box(true, accent))
		_buttons[i].add_theme_stylebox_override("pressed", RunUi.box(true, accent))
		_buttons[i].add_theme_color_override("font_color", Color.WHITE if lit else RunUi.C_TEXT)


func _do_retry() -> void:
	visible = false
	retry.emit()


func _do_menu() -> void:
	visible = false
	done.emit()


func _center(l: Label) -> void:
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_box.add_child(l)


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		return
	if Time.get_ticks_msec() - _open_time < 900:
		return
	if event.is_action_pressed(&"ui_left") or event.is_action_pressed(&"ui_up"):
		selected = 0
		_refresh_buttons()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"ui_right") or event.is_action_pressed(&"ui_down"):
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
