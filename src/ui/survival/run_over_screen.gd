class_name RunOverScreen
extends CanvasLayer
## The end of a Survival run (docs/design.md §8.2): what killed you and from
## where, the run in five numbers against the best so far on this map, the kit.
## A retries the run immediately (same map + track/kit), B returns to the main menu.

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
	_box.custom_minimum_size.x = 1080
	_box.add_theme_constant_override("separation", 15)
	center.add_child(_box)


## `r.killed_by` and `r.best_before` fill in what they know; without them the
## screen still stands.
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
		heading.add_child(RunUi.heading("NEW RECORD", 28, RunUi.C_GOLD))
	if r.killed_by and not r.victory:
		_box.add_child(_killer(r.killed_by))

	var scores := HBoxContainer.new()
	scores.add_theme_constant_override("separation", 8)
	_box.add_child(scores)
	var best: RunProfile.MapRecord = r.best_before
	_score(scores, "WAVE", str(r.wave), r.wave, best.best_wave if best else -1)
	_score(scores, "KILLS", str(r.kills), r.kills, best.best_kills if best else -1)
	_score(scores, "HEADSHOTS", str(r.economy.run_headshot_kills), r.economy.run_headshot_kills, best.best_headshots if best else -1)
	_score(scores, "CLINCH + SNATCH", str(r.economy.run_clinch_snatch_kills), r.economy.run_clinch_snatch_kills, best.best_hand_kills if best else -1)
	_score(scores, "TIME", clock(r.seconds), roundi(r.seconds), roundi(best.longest_sec) if best else -1, true)

	var kit := HBoxContainer.new()
	kit.add_theme_constant_override("separation", 28)
	_box.add_child(kit)
	var guns := PackedStringArray()
	for g: WeaponData in r.guns:
		guns.append(g.display_name)
	var acts := PackedStringArray()
	for a: ActivePartData in r.loadout.actives():
		acts.append(a.display_name)
	var passives := PackedStringArray()
	for p: PartData in r.loadout.parts:
		if not p.fixed and not p.is_active():
			passives.append(p.display_name.get_slice(" ", 0))
	_column(kit, r.doctrine.display_name.to_upper(), ", ".join(guns), r.doctrine.badge_color)
	_column(kit, "ACTIVES", ", ".join(acts))
	_column(kit, "%d PASSIVES" % passives.size(), ", ".join(passives))

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_box.add_child(row)
	# Retry sits on the right, on A: one press where the thumb already is.
	_add_button(row, "RETRY RUN", 0, _do_retry)
	_add_button(row, "MAIN MENU", 1, _do_menu)
	row.move_child(_buttons[0].get_parent(), 1)
	_refresh_buttons()
	visible = true
	RunUi.reveal(_box, 0.28)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_open_time = TimeControl.now_ms()


static func clock(seconds: float) -> String:
	var s: int = maxi(roundi(seconds), 0)
	return "%d:%02d" % [s / 60, s % 60]


static func _killer(k: KillReport) -> Control:
	var plate := PanelContainer.new()
	var style := RunUi.box(true, RunUi.C_WARN)
	style.set_content_margin_all(12)
	plate.add_theme_stylebox_override("panel", style)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	plate.add_child(row)
	if not is_nan(k.bearing):
		row.add_child(Dial.new(k.bearing))
	var col := VBoxContainer.new()
	col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	col.add_theme_constant_override("separation", 2)
	row.add_child(col)
	var who: String = k.killer if k.killer != "" else (k.how if k.how != "" else "Unknown")
	col.add_child(RunUi.heading("KILLED BY", 17, RunUi.C_WARN))
	col.add_child(RunUi.heading(who.to_upper(), 34))
	var where := PackedStringArray()
	if k.how != "" and k.killer != "":
		where.append(k.how)
	var place: String = k.place()
	if place != "":
		where.append(place)
	if not where.is_empty():
		col.add_child(RunUi.label("  ·  ".join(where), 20))
	return plate


static func _column(parent: Control, caption: String, text: String, tint: Color = RunUi.C_DIM) -> void:
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 2)
	parent.add_child(col)
	col.add_child(RunUi.heading(caption, 17, tint))
	var words := RunUi.label(text if text != "" else "None", 17, RunUi.C_TEXT, true)
	words.max_lines_visible = 2
	words.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	col.add_child(words)


## `best`: the best before this run, -1 when it isn't known.
static func _score(parent: Control, caption: String, shown: String, value: int, best: int, time: bool = false) -> void:
	var plate := PanelContainer.new()
	plate.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var style := RunUi.box(false)
	style.set_content_margin_all(12)
	plate.add_theme_stylebox_override("panel", style)
	parent.add_child(plate)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	plate.add_child(col)
	col.add_child(RunUi.heading(caption, 17, RunUi.C_DIM))
	col.add_child(RunUi.heading(shown, 40))
	if best < 0:
		return
	var beaten: bool = value > best
	col.add_child(RunUi.label("New best" if beaten else "Best  %s" % (clock(best) if time else str(best)), 17,
			RunUi.C_GOLD if beaten else RunUi.C_DIM))


## Seen from above: you in the middle facing up, and where it came from.
class Dial:
	extends Control
	var bearing: float

	func _init(p_bearing: float) -> void:
		bearing = p_bearing
		custom_minimum_size = Vector2(92, 92)
		size_flags_vertical = SIZE_SHRINK_CENTER
		mouse_filter = MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size * 0.5
		draw_circle(c, 42, Color(RunUi.C_INK, 0.8), true, -1, true)
		draw_arc(c, 42, 0, TAU, 48, RunUi.C_LINE, 2, true)
		var at: float = bearing - PI * 0.5
		draw_arc(c, 42, at - 0.42, at + 0.42, 12, RunUi.C_WARN, 6, true)
		var out := Vector2.from_angle(at)
		draw_line(c + out * 34, c + out * 17, RunUi.C_WARN, 3, true)
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -10), c + Vector2(8, 9), c + Vector2(0, 5), c + Vector2(-8, 9)]), RunUi.C_TEXT)


## The key's picture and the word share one slab (B on the left, A on the right).
func _add_button(parent: Control, text: String, idx: int, cb: Callable) -> void:
	var holder := HBoxContainer.new()
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	holder.size_flags_stretch_ratio = 1.6 if idx == 0 else 1.0
	holder.add_theme_constant_override("separation", 10)
	parent.add_child(holder)
	holder.add_child(RunUi.keycap("A" if idx == 0 else "B"))
	var b: Button = Button.new()
	b.text = text
	b.custom_minimum_size.y = 58
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 24 if idx == 0 else 20)
	b.pressed.connect(cb)
	b.mouse_entered.connect(func() -> void:
		selected = idx
		_refresh_buttons())
	holder.add_child(b)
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
	if InputBindings.menu_pressed(event, &"pause"):
		get_viewport().set_input_as_handled()
		return
	if TimeControl.now_ms() - _open_time < 900:
		return
	if event.is_action_pressed(&"ui_right") or event.is_action_pressed(&"ui_up"):
		if selected != 0:
			RunUi.tick()
		selected = 0
		_refresh_buttons()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"ui_left") or event.is_action_pressed(&"ui_down"):
		if selected != 1:
			RunUi.tick()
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
