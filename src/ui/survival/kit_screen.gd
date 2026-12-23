class_name KitScreen
extends CanvasLayer
## Survival's start screen (docs/design.md §8.2): pick a doctrine (the
## baseline body and the drops it favours), one gun and one active at Mk I
## from those the doctrine's body can run. D-pad up/down picks the row,
## left/right changes it; A deploys, B goes back.

signal confirmed(doctrine: Doctrine, gun: WeaponData, active: ActivePartData)
signal cancelled
## The pick changed: the body it starts with (the menu dresses the operative in it).
signal preview(body: BodyLoadout)

const ROWS: Array[String] = ["TRACK", "WEAPON", "ACTIVE"]

var config: SurvivalConfig
var map_label: String = "Chinatown docks"
var profile: RunProfile
var row: int = 0
var doctrine_i: int = 0
var gun_i: int = 0
var active_i: int = 0

var _rows: Array[PanelContainer] = []
var _values: Array[Label] = []
var _weapon_icon: TextureRect
var _banner: Label
var _record_lbl: Label
var _detail: Label
var _detail_title: Label
var _root: Control
var _range_notice: Label
# Browsing a row or changing guns does not affect the frame. Reuse its
# identity so MainMenu._dress can skip rebuilding the operative's meshes.
var _body: BodyLoadout
var _body_doctrine: Doctrine
var _body_active: ActivePartData


func _init(p_config: SurvivalConfig = null) -> void:
	config = p_config if p_config else load("res://data/run/survival.tres") as SurvivalConfig
	layer = 42
	# Start opens Options. Ignore the D-pad, A and B until that screen closes.
	process_mode = Node.PROCESS_MODE_PAUSABLE


func set_map_name(name_text: String, range_selected: bool = false) -> void:
	map_label = name_text.strip_edges() if not name_text.strip_edges().is_empty() else "Chinatown docks"
	if _banner:
		_banner.text = _map_banner()
		_range_notice.visible = range_selected
	_refresh()


func _map_banner() -> String:
	return "%s  ·  20 WAVES  /  OPTIONAL ENDLESS" % map_label.to_upper()


func _ready() -> void:
	if profile == null:
		profile = RunProfile.new()
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	var g: Gradient = Gradient.new()
	g.set_color(0, Color(RunUi.C_INK, 0.98))
	g.set_color(1, Color(RunUi.C_INK, 0))
	# Keep the whole text column legible against the bright restaurant wall.
	g.add_point(0.81, Color(RunUi.C_INK, 0.91))
	var gt: GradientTexture2D = GradientTexture2D.new()
	gt.gradient = g
	gt.width = 128
	gt.height = 4
	var tr: TextureRect = TextureRect.new()
	tr.texture = gt
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.offset_right = 875.0
	tr.anchor_bottom = 1.0
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(tr)
	var safe := RunUi.SafeArea.new(64, 27, 24)
	_root.add_child(safe)
	var col := VBoxContainer.new()
	col.custom_minimum_size.x = 596
	col.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.add_theme_constant_override("separation", 6)
	safe.add_child(col)
	var title: Label = RunUi.label("SURVIVAL", 47)
	title.add_theme_font_override("font", RunUi.title_font())
	col.add_child(title)
	_banner = RunUi.heading(_map_banner(), 18, RunUi.C_FOCUS)
	col.add_child(_banner)
	_range_notice = RunUi.label("The test range is Sandbox only. Survival will start at the docks.", 16, RunUi.C_WARN)
	_range_notice.visible = false
	col.add_child(_range_notice)
	_record_lbl = RunUi.label("", 16, RunUi.C_GOLD, true)
	_record_lbl.visible = false
	col.add_child(_record_lbl)
	var gap: Control = Control.new()
	gap.custom_minimum_size = Vector2(0, 10)
	col.add_child(gap)
	for i: int in ROWS.size():
		var pc: PanelContainer = PanelContainer.new()
		pc.custom_minimum_size = Vector2(580, 0)
		var hb: HBoxContainer = HBoxContainer.new()
		var name_label := RunUi.heading(ROWS[i], 17, RunUi.C_DIM)
		name_label.custom_minimum_size.x = 80
		hb.add_child(name_label)
		hb.add_child(_action("‹", _step_row.bind(i, -1)))
		if i == 1:
			_weapon_icon = TextureRect.new()
			_weapon_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			_weapon_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			_weapon_icon.custom_minimum_size = Vector2(90, 40)
			_weapon_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
			hb.add_child(_weapon_icon)
		var v := RunUi.heading("", 22)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hb.add_child(v)
		hb.add_child(_action("›", _step_row.bind(i, 1)))
		pc.add_child(hb)
		col.add_child(pc)
		_rows.append(pc)
		_values.append(v)
	var gap2: Control = Control.new()
	gap2.custom_minimum_size = Vector2(0, 8)
	col.add_child(gap2)
	var slots := HBoxContainer.new()
	slots.add_theme_constant_override("separation", 8)
	col.add_child(slots)
	for pick: PackedStringArray in [PackedStringArray(["D-pad left", "RX-9 Mk I, built in"]), PackedStringArray(["D-pad down", "Your starter"]), PackedStringArray(["D-pad right", "Open"])] as Array[PackedStringArray]:
		slots.add_child(RunUi.KeyCap.new(pick[0], true))
		slots.add_child(RunUi.label(pick[1] + "      ", 16, RunUi.C_DIM))
	_detail_title = RunUi.heading("", 19, RunUi.C_ACCENT)
	col.add_child(_detail_title)
	_detail = RunUi.label("", 16, RunUi.C_TEXT, true)
	_detail.custom_minimum_size = Vector2(580, 0)
	_detail.add_theme_constant_override("line_spacing", 1)
	_detail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(_detail)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 14)
	col.add_child(actions)
	RunUi.command(actions, "D-PAD", "Select row")
	RunUi.command(actions, "‹  ›", "Change")
	var space := Control.new()
	space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(space)
	var back := _action("BACK", cancelled.emit)
	RunUi.key_text(back, "B", "BACK")
	actions.add_child(back)
	var deploy := _action("DEPLOY", confirm, true)
	RunUi.key_text(deploy, "A", "DEPLOY")
	actions.add_child(deploy)
	_refresh()


static func _action(text: String, action: Callable, primary: bool = false) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.text = text
	b.custom_minimum_size = Vector2(44, 44)
	b.add_theme_font_size_override("font_size", 29 if text.length() == 1 else 18)
	RunUi.action(b, primary, RunUi.C_FOCUS, 2 if text.length() == 1 else 12)
	b.pressed.connect(action)
	return b


func _step_row(index: int, direction: int) -> void:
	row = index
	cycle(direction)


func doctrine() -> Doctrine:
	return config.doctrines[doctrine_i]


func gun() -> WeaponData:
	return config.starter_weapons[gun_i]


func active() -> ActivePartData:
	var acts: Array[ActivePartData] = doctrine().starter_actives
	return acts[clampi(active_i, 0, acts.size() - 1)]


## Changes the focused row's pick by `step`.
func cycle(step: int) -> void:
	match row:
		0:
			doctrine_i = posmod(doctrine_i + step, config.doctrines.size())
			active_i = 0
		1:
			gun_i = posmod(gun_i + step, config.starter_weapons.size())
		2:
			active_i = posmod(active_i + step, doctrine().starter_actives.size())
	RunUi.click()
	_refresh()


func move(step: int) -> void:
	row = clampi(row + step, 0, ROWS.size() - 1)
	RunUi.tick()
	_refresh()


## The starting body of the current pick: the Track's frame and the active at Mk I.
func start_body() -> BodyLoadout:
	if _body_doctrine != doctrine() or _body_active != active():
		_body_doctrine = doctrine()
		_body_active = active()
		var r: RunState = RunState.new(config, 1)
		r.start(_body_doctrine, gun(), _body_active)
		_body = r.loadout
	return _body


func confirm() -> void:
	Sfx.play_menu(&"menu_accept")
	confirmed.emit(doctrine(), gun(), active())


func _input(event: InputEvent) -> void:
	if not visible:
		return
	var handled: bool = true
	if event.is_action_pressed(&"ui_up"):
		move(-1)
	elif event.is_action_pressed(&"ui_down"):
		move(1)
	elif event.is_action_pressed(&"ui_left"):
		cycle(-1)
	elif event.is_action_pressed(&"ui_right"):
		cycle(1)
	elif event.is_action_pressed(&"ui_accept"):
		confirm()
	elif event.is_action_pressed(&"ui_cancel"):
		cancelled.emit()
	else:
		handled = false
	if handled:
		get_viewport().set_input_as_handled()


func _refresh() -> void:
	if _values.is_empty():
		return
	var d: Doctrine = doctrine()
	var accent: Color = d.badge_color
	_values[0].text = d.display_name.to_upper()
	_values[1].text = gun().display_name
	_weapon_icon.texture = gun().icon
	_weapon_icon.visible = gun().icon != null
	var it: RunItem = config.item_for(active())
	_values[2].text = "%s  Mk I" % active().display_name
	for i: int in _rows.size():
		var style := RunUi.box(i == row)
		style.content_margin_top = 4
		style.content_margin_bottom = 4
		_rows[i].add_theme_stylebox_override("panel", style)
		_values[i].add_theme_color_override("font_color", RunUi.C_FOCUS if i == row else RunUi.C_TEXT)
	RunUi.reveal(_values[row])
	RunUi.reveal(_detail)
	if _record_lbl and profile:
		var rec: String = profile.summary_for(map_label, d.display_name)
		_record_lbl.text = rec
		_record_lbl.visible = not rec.is_empty()
	if is_inside_tree():
		preview.emit(start_body())
	match row:
		0:
			var parts: PackedStringArray = PackedStringArray()
			for p: PartData in d.parts:
				parts.append(p.display_name)
			var chain: PackedStringArray = PackedStringArray()
			for cid: StringName in d.core_chain:
				var cit: RunItem = config.item_by_id(cid)
				if cit:
					chain.append(cit.display_name())
				if chain.size() >= 4:
					break
			_detail_title.text = "REQUISITION TRACK  ·  %s / %s" % [String(d.primary_tag).to_upper(), String(d.secondary_tag).to_upper()]
			_detail_title.add_theme_color_override("font_color", accent)
			_detail.text = "%s\n\nFrame: %s\nCore chain: %s" % [d.description, ", ".join(parts), " → ".join(chain)]
		1:
			var wi: RunItem = config.item_for(gun())
			_detail_title.text = RunUi.tags_text(wi.tags) if wi else ""
			_detail_title.add_theme_color_override("font_color", RunUi.C_ACCENT)
			var res_n: int = PlayerWeapon.survival_reserve_for(gun())
			_detail.text = "%s\n\nSurvival ammo: %d mag / %d reserve" % [Glyphs.say(wi.description()) if wi else "", gun().magazine_size, res_n]
		2:
			_detail_title.text = "MK I  ·  " + (RunUi.tags_text(it.tags) if it else "")
			_detail_title.add_theme_color_override("font_color", RunUi.C_ACCENT)
			var desc: String = Glyphs.say(it.description() if it else active().description)
			_detail.text = "%s\nMk I: %s" % [desc, RunUi.mark_changes(it, 0, 1).replace("\n", ",  ")] if it else desc
