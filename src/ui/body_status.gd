class_name BodyStatus
extends CanvasLayer
## Body status and loadout (View button, CLAUDE.md §9.4; also Pause → Body
## status; docs/design.md §3.6). Left: the operative on a turntable, wearing
## whatever is being previewed. Middle: every part laid out at once (owner,
## 2026-11-11: "all the options laid out and you can just click on the one
## you want"): the presets, the actives, then the passives row by row
## under their body location. Right: the selected part's card (what it does,
## what it costs, what it needs and which parts supply that) and the whole
## stat sheet with the change it would make.
##
## Controls: the D-pad or the stick moves over the tiles (the body and every
## number preview the one under the cursor); A installs it, or takes it out
## if it's in (a preset: applies it); X moves an installed active to the next
## D-pad direction; RB jumps to a part that supplies what the selected part
## (or an offline one) is missing; Y helmet; LT zoom; RS turns the model and scrolls the stats; B or
## View closes and puts the loadout on the player (saved for next time).
## Touch: tap a tile to select it, tap it again (or the button under the
## card) to install or remove; tap a part named in the card to go to it.
##
## Main-menu mode (`open_for_menu`, owner 2026-11-14): no player. The
## loadout comes from LoadoutStore and goes back to it on close; the
## screen's left third is left clear and `appearance` is the menu's own
## figure leaning on the wall, so every change shows on him in the scene.
##
## LB switches to the Colours page (docs/design.md §3.7): one row per suit
## piece and per installed part with hardware. Left/right steps through the
## palette, A opens the sliders (hue, saturation, brightness, finish), X
## puts the piece back the way it was built. RB previews a livery for the
## outfit, just the suit or just the hardware. A applies, B cancels.

const STUDIO_SKY: Shader = preload("res://src/ui/studio_sky.gdshader")
## Passive rows, top to bottom.
const ORDER: Array[int] = [
	PartData.Location.HEAD, PartData.Location.EYES, PartData.Location.EARS,
	PartData.Location.NERVOUS, PartData.Location.SKELETON, PartData.Location.MUSCLE, PartData.Location.ORGANS,
	PartData.Location.TORSO, PartData.Location.ARMS, PartData.Location.HANDS, PartData.Location.LEGS,
	PartData.Location.SPINE, PartData.Location.BACK, PartData.Location.SKIN, PartData.Location.BLOOD,
]
## Tiles per row in the grid.
const COLUMNS: int = 4
enum Page { LOADOUT, COLOURS }
const SLIDERS: Array[String] = ["Hue", "Saturation", "Brightness", "Finish"]
const LIVERIES: Array[BodyColors] = [
	preload("res://data/body/liveries/ghost.tres"),
	preload("res://data/body/liveries/juggernaut.tres"),
	preload("res://data/body/liveries/marksman.tres"),
	preload("res://data/body/liveries/reaper.tres"),
	preload("res://data/body/liveries/handler.tres"),
	preload("res://data/body/liveries/wraith.tres"),
]
const SCOPES: Array[String] = ["Whole outfit", "Suit only", "Hardware only"]
const COLOUR_ROWS: int = 18
const C_GOOD: String = "#67dfc5"
const C_BAD: String = "#ff8d73"
const C_DIM: String = "#b0bec1"
const C_NAME: String = "#ffbf62"
const C_OFF: String = "#9a9fa3"
const C_ACTIVE: String = "#ffda8a"
const C_FIX: String = "#ffda8a"

var player: Player
var appearance: BodyAppearance
## Main-menu mode: no player (see the header).
var menu_mode: bool = false
## Survival (docs/design.md §8.2): the body is looked at, not changed. A, X
## and presets do nothing; RB and the colours still work.
var locked: bool = false
## Closed (either mode).
signal closed
const DEFAULT_BODY: PlayerBodyConfig = preload("res://data/player/body_default.tres")
var _bg: ColorRect
var _row_box: HBoxContainer
var _booth: TextureRect
var _stage_box: SubViewportContainer
var library: PartLibrary = LoadoutStore.LIBRARY
## The loadout being built (applied to the player on close).
var working: BodyLoadout
## What the selection would make of it, and its numbers.
var preview: BodyLoadout
var preview_body: BodyModel
var working_body: BodyModel
## The tile under the cursor: a part id, or a preset (selected_preset >= 0).
var selected: StringName = &""
var selected_preset: int = -1
var changed: bool = false
## Which page is showing, and the Colours page's state.
var page: Page = Page.LOADOUT
var working_colors: BodyColors
var colors_changed: bool = false
var color_row: int = 0
## The sliders are open on the channel under the cursor.
var editing: bool = false
var slider: int = 0
var _channels: Array[StringName] = []
var _channel_labels: Array[String] = []
## A separate preview keeps browsing, cancelling and closing non-destructive.
var _livery_preview: BodyColors
var _livery_index: int = 0
var _scope: BodyColors.Scope = BodyColors.Scope.OUTFIT

var _presets: Array[BodyLoadout] = []
var _viewport: SubViewport
var _pivot: Node3D
var _cam: Camera3D
## 0 = whole body, 1 = close on the upper body (LT held).
var zoom: float = 0.0
var _zoom_held: bool = false
## Right stick turns the model; the turntable resumes when it's let go.
var _manual_turn: float = 0.0
## Colours page text (the loadout page uses the grid).
var _list: RichTextLabel
var _list_box: MarginContainer
var _text: RichTextLabel
var _grid_page: Control
var _scroll: ScrollContainer
var _header: RichTextLabel
var _tiles: Dictionary[StringName, Button] = {}
var _preset_tiles: Array[Button] = []
## Parts that would fix what the selection is missing (outlined in the grid).
var fix_ids: Array[StringName] = []
var _act_button: Button
var _button_bar: HBoxContainer
var _jump_button: Button
## A tile selected by this very tap (touch): the tap selects, the next one acts.
var _tap_selected: String = ""
## When the cursor last moved to a tile (process frame): a press in the same
## frame is the press that selected it.
var _focus_frame: int = -1
var _styles: Dictionary[String, StyleBoxFlat] = {}
var _building: bool = false


func _ready() -> void:
	layer = 105  # above the debug overlay
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_presets = LoadoutStore.presets()
	_make_styles()
	var bg: ColorRect = ColorRect.new()
	bg.color = Color("080f15")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	_bg = bg
	# A soft backdrop behind the transparent turntable keeps the black suit
	# readable without a second 3D pass. Hidden over the title's own scene.
	_booth = TextureRect.new()
	_booth.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_booth.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	var pool := GradientTexture2D.new()
	pool.gradient = Gradient.new()
	pool.gradient.colors = PackedColorArray([Color("40535a"), Color("19272f"), Color("080f15")])
	pool.gradient.offsets = PackedFloat32Array([0, 0.68, 1])
	pool.fill = GradientTexture2D.FILL_RADIAL
	pool.fill_from = Vector2(0.5, 0.43)
	pool.fill_to = Vector2(1.015, 0.43)
	pool.width = 160
	pool.height = 256
	_booth.texture = pool
	add_child(_booth)
	var row_box := HBoxContainer.new()
	_row_box = row_box
	row_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	row_box.add_theme_constant_override("separation", 16)
	add_child(row_box)
	Settings.hud_insets_changed.connect(_safe_area)
	_safe_area()
	var svc: SubViewportContainer = SubViewportContainer.new()
	svc.stretch = true
	svc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	svc.size_flags_stretch_ratio = 0.45
	svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row_box.add_child(svc)
	_stage_box = svc
	svc.resized.connect(_place_booth)
	row_box.sort_children.connect(_place_booth)
	_viewport = SubViewport.new()
	_viewport.own_world_3d = true
	_viewport.transparent_bg = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	Settings.smooth_edges(_viewport)
	svc.add_child(_viewport)
	# Middle: the grid (loadout) or the colour list.
	var middle: Control = Control.new()
	middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	middle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	middle.size_flags_stretch_ratio = 1.3
	row_box.add_child(middle)
	_grid_page = _build_grid()
	_grid_page.set_anchors_preset(Control.PRESET_FULL_RECT)
	middle.add_child(_grid_page)
	_list = _label(14)
	_list_box = _margin(_list, 1.0)
	_list_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	middle.add_child(_list_box)
	# Right: the card and the stat sheet, with touch buttons under it.
	var right: VBoxContainer = VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_stretch_ratio = 0.85
	var sheet := PanelContainer.new()
	sheet.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sheet.size_flags_stretch_ratio = right.size_flags_stretch_ratio
	var backing := StyleBoxFlat.new()
	backing.bg_color = RunUi.C_INK
	backing.border_color = RunUi.C_LINE
	backing.border_width_left = 1
	backing.content_margin_left = 14
	sheet.add_theme_stylebox_override("panel", backing)
	row_box.add_child(sheet)
	sheet.add_child(right)
	_text = _label(14)
	_text.scroll_active = true
	_text.meta_clicked.connect(_on_meta)
	right.add_child(_margin(_text, 1.0))
	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 6)
	right.add_child(buttons)
	_button_bar = buttons
	_act_button = _bar_button("A", "Install", activate)
	buttons.add_child(_act_button)
	_jump_button = _bar_button("RB", "Go to fix", func() -> void: jump_to_fix())
	buttons.add_child(_jump_button)
	buttons.add_child(_bar_button("B", "Done", close))
	var pad: Control = Control.new()
	pad.custom_minimum_size = Vector2(0, 6)
	right.add_child(pad)


func _safe_area() -> void:
	var pad := Settings.hud_insets
	_row_box.offset_left = pad.x
	_row_box.offset_top = pad.y
	_row_box.offset_right = -pad.z - 12
	_row_box.offset_bottom = -pad.w - 6


func _place_booth() -> void:
	_booth.position = _stage_box.global_position
	_booth.size = _stage_box.size


func _label(size: int) -> RichTextLabel:
	var l: RichTextLabel = RichTextLabel.new()
	l.bbcode_enabled = true
	l.fit_content = false
	l.scroll_active = false
	l.add_theme_color_override("default_color", RunUi.C_TEXT)
	l.add_theme_font_override("bold_font", RunUi.DISPLAY)
	l.add_theme_font_size_override("normal_font_size", size)
	l.add_theme_font_size_override("bold_font_size", size + 1)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return l


func _margin(c: Control, ratio: float) -> MarginContainer:
	var m: MarginContainer = MarginContainer.new()
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m.size_flags_vertical = Control.SIZE_EXPAND_FILL
	m.size_flags_stretch_ratio = ratio
	m.add_theme_constant_override("margin_top", 14)
	m.add_theme_constant_override("margin_bottom", 4)
	m.add_theme_constant_override("margin_right", 14)
	m.add_child(c)
	return m


func _bar_button(key: String, words: String, cb: Callable) -> Button:
	var b: Button = Button.new()
	RunUi.key_text(b, key, words)
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(0, 40)
	b.add_theme_font_size_override("font_size", 16)
	RunUi.action(b, key == "A", RunUi.C_FOCUS, 6)
	b.pressed.connect(cb)
	return b


func _make_styles() -> void:
	var spec: Dictionary[String, Array] = {
		# fill, border, border width
		"empty": [Color("18232b"), RunUi.C_LINE, 0],
		"installed": [Color("16353a"), RunUi.C_ACCENT, 3],
		"offline": [Color("42242a"), RunUi.C_WARN, 3],
		"fix": [Color("372d20"), RunUi.C_GOLD, 2],
		"focus": [RunUi.C_FOCUS, RunUi.C_FOCUS, 1],
		"bar": [Color("243039"), RunUi.C_LINE, 0],
	}
	for k: String in spec:
		var sb: StyleBoxFlat = StyleBoxFlat.new()
		var fill: Color = spec[k][0]
		var edge: Color = spec[k][1]
		var width: int = spec[k][2]
		sb.bg_color = fill
		sb.border_color = edge
		if k == "fix":
			sb.set_border_width_all(width)
		else:
			sb.border_width_left = width
		sb.content_margin_left = 6
		sb.content_margin_right = 4
		sb.content_margin_top = 2
		sb.content_margin_bottom = 2
		_styles[k] = sb


## The tile grid: header, presets, actives, then a row per body location.
func _build_grid() -> Control:
	var outer: MarginContainer = MarginContainer.new()
	outer.add_theme_constant_override("margin_top", 10)
	outer.add_theme_constant_override("margin_bottom", 6)
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	outer.add_child(v)
	_header = _label(14)
	_header.fit_content = true
	_header.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	v.add_child(_header)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	v.add_child(_scroll)
	var rows: VBoxContainer = VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 3)
	_scroll.add_child(rows)
	# Presets.
	var preset_ids: Array[String] = []
	for i: int in _presets.size():
		preset_ids.append("preset:%d" % i)
	_add_rows(rows, "Presets", preset_ids, C_NAME)
	# Actives (any three, on the D-pad).
	var act_ids: Array[String] = []
	for a: ActivePartData in library.actives():
		act_ids.append(String(a.id))
	_add_rows(rows, "Actives", act_ids, C_ACTIVE)
	for loc: int in ORDER:
		var ids: Array[String] = []
		for p: PartData in library.at(loc):
			if not p.is_active() and not p.fixed:
				ids.append(String(p.id))
		if not ids.is_empty():
			_add_rows(rows, PartData.location_name(loc), ids, C_DIM)
	return outer


func _add_rows(parent: VBoxContainer, title: String, ids: Array[String], color: String) -> void:
	var i: int = 0
	while i < ids.size():
		var h: HBoxContainer = HBoxContainer.new()
		h.add_theme_constant_override("separation", 4)
		parent.add_child(h)
		var lab: Label = Label.new()
		lab.text = title if i == 0 else ""
		lab.custom_minimum_size = Vector2(105, 0)
		lab.clip_text = true
		lab.add_theme_font_override("font", RunUi.DISPLAY)
		lab.add_theme_font_size_override("font_size", 16)
		lab.add_theme_color_override("font_color", Color.html(color))
		lab.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		h.add_child(lab)
		for c: int in COLUMNS:
			if i + c < ids.size():
				h.add_child(_make_tile(ids[i + c]))
			else:
				var gap: Control = Control.new()
				gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
				h.add_child(gap)
		i += COLUMNS


func _make_tile(key: String) -> Button:
	var b: Button = Button.new()
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(60, 28)
	b.clip_text = true
	b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.focus_mode = Control.FOCUS_ALL
	b.add_theme_font_override("font", RunUi.DISPLAY)
	b.add_theme_font_size_override("font_size", 16)
	b.add_theme_stylebox_override("focus", _styles["focus"])
	b.focus_entered.connect(_on_tile_focus.bind(key))
	b.pressed.connect(_on_tile_pressed.bind(key))
	b.gui_input.connect(_on_tile_input.bind(key))
	if key.begins_with("preset:"):
		var pi: int = key.get_slice(":", 1).to_int()
		b.text = _presets[pi].display_name
		_preset_tiles.append(b)
	else:
		var p: PartData = library.find(StringName(key))
		b.text = p.display_name
		b.tooltip_text = p.display_name
		_tiles[StringName(key)] = b
	return b


func _build_stage() -> void:
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.65, 0.72, 0.76)
	env.ambient_light_energy = 1.15
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.glow_enabled = true
	# A studio sky that is only reflected (the background stays transparent):
	# softbox strips give the gloss plates their highlights.
	var sky_mat: ShaderMaterial = ShaderMaterial.new()
	sky_mat.shader = STUDIO_SKY
	env.sky = Sky.new()
	env.sky.sky_material = sky_mat
	env.sky.radiance_size = Sky.RADIANCE_SIZE_128
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	var we: WorldEnvironment = WorldEnvironment.new()
	we.environment = env
	_viewport.add_child(we)
	_cam = Camera3D.new()
	_cam.fov = 30.0
	_viewport.add_child(_cam)
	_place_camera()
	# Key (warm, front right), two cool rims from behind, a faint fill.
	for spec: Array in [[Vector3(-35, 35, 0), Color(1.0, 0.91, 0.79), 1.95], [Vector3(-20, 145, 0), Color(0.55, 0.85, 1.0), 1.5],
			[Vector3(-15, -140, 0), Color(0.8, 0.9, 1.0), 0.95], [Vector3(-5, -50, 0), Color(0.78, 0.89, 1.0), 0.76]]:
		var l: DirectionalLight3D = DirectionalLight3D.new()
		l.rotation_degrees = spec[0]
		l.light_color = spec[1]
		l.light_energy = spec[2]
		_viewport.add_child(l)
	_pivot = Node3D.new()
	_viewport.add_child(_pivot)
	appearance = BodyAppearance.new()
	_pivot.add_child(appearance)
	var floor_mesh: MeshInstance3D = MeshInstance3D.new()
	var disc: CylinderMesh = CylinderMesh.new()
	disc.top_radius = 0.386
	disc.bottom_radius = 0.402
	disc.height = 0.03
	floor_mesh.mesh = disc
	var fm: StandardMaterial3D = StandardMaterial3D.new()
	fm.albedo_color = Color(0.05, 0.055, 0.06)
	fm.roughness = 0.48
	fm.emission_enabled = true
	fm.emission = Color(0.36, 0.86, 0.78) * 0.08
	floor_mesh.material_override = fm
	floor_mesh.position.y = -0.015
	_viewport.add_child(floor_mesh)


func is_open() -> bool:
	return visible


## The body the numbers are worked out for.
func body_config() -> PlayerBodyConfig:
	return player.body_config if player else DEFAULT_BODY


## Opens over the main menu: `figure` is the menu's operative (he wears the
## preview); the loadout and colours are the saved ones.
func open_for_menu(figure: BodyAppearance, lo: BodyLoadout, colors: BodyColors) -> void:
	menu_mode = true
	_booth.hide()
	appearance = figure
	_menu_loadout = lo
	_menu_colors = colors
	# Leave the left of the screen to the scene: a fade instead of the panel.
	_stage_box.size_flags_stretch_ratio = 0.6
	var sub: SubViewport = _stage_box.get_child(0) as SubViewport
	if sub:
		sub.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_bg.anchor_left = 0.22
	_bg.color = Color(RunUi.C_INK, 0.97)
	if _fade == null:
		_fade = TextureRect.new()
		var g: Gradient = Gradient.new()
		g.set_color(0, Color(RunUi.C_INK, 0.0))
		g.set_color(1, Color(RunUi.C_INK, 0.97))
		var gt: GradientTexture2D = GradientTexture2D.new()
		gt.gradient = g
		gt.width = 64
		gt.height = 4
		_fade.texture = gt
		_fade.stretch_mode = TextureRect.STRETCH_SCALE
		_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_fade.anchor_left = 0.15
		_fade.anchor_right = 0.22
		_fade.anchor_bottom = 1.0
		add_child(_fade)
		move_child(_fade, _bg.get_index() + 1)
	open()


var _menu_loadout: BodyLoadout
var _menu_colors: BodyColors
var _fade: TextureRect


## The loadout being shown in the menu (after close: what was built).
func menu_loadout() -> BodyLoadout:
	return _menu_loadout


func menu_colors() -> BodyColors:
	return _menu_colors


func open() -> void:
	if player == null and not menu_mode:
		return
	if appearance == null:
		_build_stage()
	if player:
		appearance.sync_weapon(player.weapon())
	var src_lo: BodyLoadout = player.loadout if player else _menu_loadout
	var src_colors: BodyColors = player.colors if player else _menu_colors
	working = src_lo.copy()
	working_colors = src_colors.copy() if src_colors else BodyColors.new()
	appearance.colors = working_colors
	colors_changed = false
	editing = false
	_livery_preview = null
	changed = false
	page = Page.LOADOUT
	# Start where the trouble is: an offline part (the HUD said it needs
	# something), else the first active installed, else where we were.
	var wb: BodyModel = BodyModel.new(body_config(), working)
	var start: StringName = selected
	for p: PartData in working.parts:
		if wb.offline.has(p.id):
			start = p.id
			break
	if start == &"" or not _tiles.has(start):
		var acts: Array[ActivePartData] = working.actives()
		start = acts[0].id if not acts.is_empty() else library.actives()[0].id
	visible = true
	if not menu_mode:
		get_tree().paused = true
	select_part(start)
	# On the first frame, focus can scroll to the active before the rows
	# have a size, hiding the presets above it.
	if selected_part().is_active():
		_scroll.set_deferred(&"scroll_vertical", 0)
	if _pivot:
		_pivot.rotation.y = 0.35


## Holds the close-up (cloud captures; LT does it in play).
func set_zoom(on: bool) -> void:
	_zoom_held = on
	zoom = 1.0 if on else 0.0
	_place_camera()


## Turns the model on its turntable (cloud captures).
func set_yaw(rad: float) -> void:
	if _pivot:
		_pivot.rotation.y = rad


## Helmet off (the operative's face) or back on.
func toggle_helmet() -> void:
	if appearance:
		appearance.helmet_on = not appearance.helmet_on


func close() -> void:
	visible = false
	_livery_preview = null
	if menu_mode:
		# The figure goes back to what was built (not the last tile browsed).
		_menu_loadout = working
		_menu_colors = working_colors
		if changed:
			LoadoutStore.save(working)
		if colors_changed:
			LoadoutStore.save_colors(working_colors)
		if appearance:
			appearance.loadout = working
			appearance.colors = working_colors
			appearance.rebuild()
		changed = false
		colors_changed = false
		closed.emit()
		return
	get_tree().paused = false
	if changed and player and not locked:
		player.apply_loadout(working)
		LoadoutStore.save(working)
	changed = false
	if colors_changed and player:
		player.set_colors(working_colors)
		LoadoutStore.save_colors(working_colors)
	colors_changed = false
	closed.emit()


## Whole body or LT close-up. On the Colours page frame the piece being painted.
func _place_camera() -> void:
	if _cam == null:
		return
	var z: float = zoom * zoom * (3.0 - 2.0 * zoom)
	# Both shoulder hardpoints must fit side by side in the narrow preview.
	var part: PartData = library.find(selected)
	var distance: float = 2.92 if part and part.location == PartData.Location.BACK else 2.15
	var height: float = 1.3
	if page == Page.COLOURS:
		distance = 2.65 if _livery_preview or channel() not in BodyColors.SUIT_CHANNELS else 2.35
		if not _livery_preview:
			match channel():
				&"helmet", &"visor":
					height = 1.55
				&"hands":
					height = 0.9
				&"legs":
					height = 0.62
				&"boots":
					height = 0.38
	var full: float = 4.35 if page == Page.COLOURS else 5.6
	var pos: Vector3 = Vector3(0, 1.02, full).lerp(Vector3(0, height + 0.06, distance), z)
	var look: Vector3 = Vector3(0, 0.98, 0).lerp(Vector3(0, height, 0), z)
	_cam.look_at_from_position(pos, look)


func _process(delta: float) -> void:
	if not visible:
		return
	var real: float = TimeControl.real_delta(delta) if not get_tree().paused else delta
	# Vertical right stick reaches the lower stats on smaller displays.
	var scroll := Input.get_axis(&"menu_scroll_up", &"menu_scroll_down")
	if absf(scroll) > 0.22:
		_text.get_v_scroll_bar().value += scroll * real * 460.0
	if _pivot == null:
		return
	var want: float = 1.0 if _zoom_held or Input.is_action_pressed(&"menu_zoom") else 0.0
	if not is_equal_approx(zoom, want):
		zoom = move_toward(zoom, want, real * 3.0)
		_place_camera()
	var turn: float = Input.get_axis(&"menu_turn_left", &"menu_turn_right")
	if absf(turn) > 0.2:
		_pivot.rotation.y += turn * real * 2.5
		_manual_turn = 2.0
	elif _manual_turn > 0.0:
		_manual_turn -= real
	elif not CaptureDirector.is_capturing():
		# Cloud screenshots hold the view they were given.
		_pivot.rotation.y += real * 0.6


func _input(event: InputEvent) -> void:
	# A hidden menu preview has no player. Let MainMenu handle View on the title screen.
	if not visible and player == null:
		return
	# It opens with the button it's on now, and closes with a menu's own.
	if InputBindings.menu_pressed(event, &"body_status") if visible else event.is_action_pressed(&"body_status"):
		if visible:
			close()
		elif not get_tree().paused and not menu_mode:
			open()
		get_viewport().set_input_as_handled()
		return
	if not visible:
		return
	var handled: bool = true
	if InputBindings.menu_pressed(event, &"active_use"):
		set_page(Page.COLOURS if page == Page.LOADOUT else Page.LOADOUT)
	elif page == Page.COLOURS:
		handled = _colour_input(event)
	elif InputBindings.menu_pressed(event, &"switch_weapon"):
		toggle_helmet()
	elif event.is_action_pressed(&"ui_cancel") or InputBindings.menu_pressed(event, &"pause"):
		close()
	elif InputBindings.menu_pressed(event, &"menu_jump"):
		jump_to_fix()
	elif InputBindings.menu_pressed(event, &"reload"):
		secondary()
	else:
		# The D-pad, the stick and A go to the tiles (focus and press).
		handled = false
	if handled:
		get_viewport().set_input_as_handled()


# ------------------------------------------------------------------ editing

## Puts the cursor on a part's tile (the body and the numbers preview it).
## Returns whether the part is on the screen.
func select_part(id: StringName) -> bool:
	if not _tiles.has(id):
		return false
	selected = id
	selected_preset = -1
	var b: Button = _tiles[id]
	if visible and b.is_inside_tree() and not b.has_focus():
		_building = true
		b.grab_focus()
		_building = false
	_refresh()
	return true


## Puts the cursor on a preset.
func select_preset(i: int) -> void:
	if i < 0 or i >= _presets.size():
		return
	selected_preset = i
	selected = &""
	var b: Button = _preset_tiles[i]
	if visible and b.is_inside_tree() and not b.has_focus():
		_building = true
		b.grab_focus()
		_building = false
	_refresh()


## The part under the cursor (null on a preset).
func selected_part() -> PartData:
	# A Survival installation can have a different mark, capacity and
	# requirements from the corresponding Sandbox part.
	if locked and working and working.has_part(selected):
		return working.find(selected)
	return library.find(selected) if selected != &"" else null


func _on_tile_focus(key: String) -> void:
	if _building:
		return
	_focus_frame = Engine.get_process_frames()
	if key.begins_with("preset:"):
		select_preset(key.get_slice(":", 1).to_int())
	else:
		select_part(StringName(key))
	RunUi.tick()


## A finger or mouse coming down on a tile that this same press just moved
## the cursor to: it only selects (the press is let through to the button,
## and _on_tile_pressed ignores it).
func _on_tile_input(event: InputEvent, key: String) -> void:
	var down: bool = false
	var mb: InputEventMouseButton = event as InputEventMouseButton
	if mb and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		down = true
	var touch: InputEventScreenTouch = event as InputEventScreenTouch
	if touch and touch.pressed:
		down = true
	if down and _focus_frame == Engine.get_process_frames():
		_tap_selected = key


func _on_tile_pressed(key: String) -> void:
	if _tap_selected == key:
		# This tap only selected it; the next one acts.
		_tap_selected = ""
		return
	_tap_selected = ""
	activate()


func _on_meta(meta: Variant) -> void:
	var id: StringName = StringName(str(meta))
	if select_part(id):
		RunUi.tick()


## A: install the selected part, or take it out if it's in; on a preset,
## apply the preset.
func activate() -> void:
	if locked:
		RunUi.tick()
		return
	if selected_preset >= 0:
		working = _presets[selected_preset].copy()
		changed = true
		Sfx.play_menu(&"menu_accept", -6.0)
		_refresh()
		return
	var p: PartData = selected_part()
	if p == null or p.fixed:
		return
	if working.has_part(p.id):
		working.remove(p.id)
		Sfx.play_menu(&"menu_back", -6.0)
	else:
		working.install(p)
		Sfx.play_menu(&"menu_accept", -6.0)
	working.display_name = "Custom"
	changed = true
	_refresh()


## X: an installed active moves to the next D-pad direction; any other
## installed part comes out.
func secondary() -> void:
	if locked:
		return
	var p: PartData = selected_part()
	if p == null or not working.has_part(p.id):
		return
	if p.is_active() and working.actives().size() >= 2:
		working.cycle_slot(p.id)
		RunUi.click()
	elif not p.fixed:
		working.remove(p.id)
		Sfx.play_menu(&"menu_back", -6.0)
	else:
		return
	working.display_name = "Custom"
	changed = true
	_refresh()


## Takes the selected part out (tests and X).
func remove_selected() -> bool:
	if locked:
		return false
	var p: PartData = selected_part()
	if p and working.remove(p.id):
		working.display_name = "Custom"
		changed = true
		_refresh()
		return true
	return false


## Loadout or Colours.
func set_page(p: Page) -> void:
	page = p
	editing = false
	_livery_preview = null
	RunUi.click()
	_refresh()
	if page == Page.LOADOUT:
		if selected_preset >= 0:
			select_preset(selected_preset)
		elif selected != &"":
			select_part(selected)


# ------------------------------------------------------------------ what fixes it

## Parts in `lib` that raise (or, for an upper limit, lower) `stat`,
## strongest first.
static func providers(lib: PartLibrary, req: StatRequirement) -> Array[PartData]:
	var want_up: bool = req.at_least > -INF
	var scored: Array[Array] = []
	var base: float = Stats.default_base(req.stat)
	for p: PartData in lib.parts:
		if p == null or p.fixed:
			continue
		for m: StatModifier in p.modifiers:
			if m.stat != req.stat:
				continue
			var gain: float = (base + m.add) * m.mul - base
			if (gain > 0.0001 and want_up) or (gain < -0.0001 and not want_up):
				scored.append([absf(gain), p])
	scored.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var out: Array[PartData] = []
	for e: Array in scored:
		out.append(e[1])
	return out


## Short hint for the HUD: which parts supply what `p` is missing on body
## `b` ("fit SA-2 or TG-6"). Empty if nothing is missing.
static func fix_hint(lib: PartLibrary, p: PartData, b: BodyModel) -> String:
	var names: PackedStringArray = PackedStringArray()
	for r: StatRequirement in p.requirements:
		if r == null or r.met(b.stat(r.stat)):
			continue
		for q: PartData in providers(lib, r):
			var code: String = q.display_name.get_slice(" ", 0)
			if not names.has(code) and names.size() < 3:
				names.append(code)
	return "" if names.is_empty() else "fit " + " or ".join(names)


## The part RB goes to: one that supplies what the selection is missing
## (else what an offline part is missing). One that fixes it on its own
## first, then the strongest; one that's already in (but offline) last.
func fix_target() -> StringName:
	var p: PartData = selected_part()
	var body: BodyModel = preview_body if preview_body else working_body
	var who: PartData = null
	if p and body and body.unmet(p) != "":
		who = p
	elif working_body:
		for q: PartData in working.parts:
			if working_body.offline.has(q.id):
				who = q
				break
	if who == null:
		return &""
	var fallback: StringName = &""
	for r: StatRequirement in who.requirements:
		if r == null or r.met(body.stat(r.stat)):
			continue
		var first: StringName = &""
		for q: PartData in providers(library, r):
			if working.has_part(q.id):
				if fallback == &"":
					fallback = q.id
				continue
			if first == &"":
				first = q.id
			var lo: BodyLoadout = working.copy()
			if not working.has_part(who.id):
				lo.install(who)
			lo.install(q)
			var tb: BodyModel = BodyModel.new(body_config(), lo)
			if r.met(tb.stat(r.stat)):
				return q.id
		if first != &"":
			return first
	return fallback


## RB: go to the part that fixes it. Returns where it went (&"" = nowhere).
func jump_to_fix() -> StringName:
	var to: StringName = fix_target()
	if to != &"":
		select_part(to)
		RunUi.click()
	return to


## The loadout with the selection on it: a preset as it is; a part that
## isn't in yet, installed (what it would replace comes out).
func _make_preview() -> BodyLoadout:
	if page == Page.COLOURS:
		return working.copy()
	if selected_preset >= 0:
		return _presets[selected_preset].copy()
	var lo: BodyLoadout = working.copy()
	var p: PartData = selected_part()
	if p and not working.has_part(p.id):
		lo.install(p)
	return lo


func _refresh() -> void:
	if working == null or (player == null and not menu_mode):
		return
	working_body = BodyModel.new(body_config(), working)
	preview = _make_preview()
	if _pivot:
		_stage_box.size_flags_stretch_ratio = 0.97 if page == Page.COLOURS else 0.45
	preview_body = BodyModel.new(body_config(), preview)
	preview_body.heat_j = player.body.heat_j if player else 0.0
	if appearance:
		appearance.loadout = preview
		appearance.colors = working_colors
		appearance.rebuild()
	_grid_page.visible = page == Page.LOADOUT
	_list_box.visible = page == Page.COLOURS
	_button_bar.visible = page == Page.LOADOUT
	_text.get_v_scroll_bar().value = 0
	if page == Page.COLOURS:
		_build_channels()
		_refresh_colour_text()
		return
	_place_camera()
	_update_fix_ids()
	_paint_tiles()
	_header.text = _header_text()
	_text.text = describe(preview_body, working_body, _card())
	var p: PartData = selected_part()
	if locked:
		_act_button.text = "Edit at Field Terminal"
	elif selected_preset >= 0:
		RunUi.key_text(_act_button, "A", "Apply preset")
	elif p and working.has_part(p.id):
		if p.fixed:
			_act_button.text = "Built in"
		else:
			RunUi.key_text(_act_button, "A", "Remove")
	else:
		RunUi.key_text(_act_button, "A", "Install")
	_act_button.disabled = locked
	_jump_button.disabled = fix_ids.is_empty()


func _update_fix_ids() -> void:
	fix_ids.clear()
	var p: PartData = selected_part()
	if p == null or preview_body == null or preview_body.unmet(p) == "":
		return
	for r: StatRequirement in p.requirements:
		if r and not r.met(preview_body.stat(r.stat)):
			for q: PartData in providers(library, r):
				if not fix_ids.has(q.id):
					fix_ids.append(q.id)


## Colours and badges: installed (teal), installed but offline (red), a part
## that would fix the selection (amber outline); actives show their D-pad
## direction.
func _paint_tiles() -> void:
	for id: StringName in _tiles:
		var b: Button = _tiles[id]
		var p: PartData = library.find(id)
		var inn: bool = working.has_part(id)
		var style: String = "empty"
		if fix_ids.has(id):
			style = "fix"
		elif inn and working_body.offline.has(id):
			style = "offline"
		elif inn:
			style = "installed"
		for st: String in ["normal", "hover", "pressed", "disabled"]:
			b.add_theme_stylebox_override(st, _styles[style])
		var label: String = _tile_name(p.display_name)
		if p.is_active() and inn:
			label = "%s %s" % [["←", "↓", "→"][working.slot_of(id) - 1], label]
		elif inn:
			label = "+ " + label
		b.text = label
		var col: Color = RunUi.C_ACCENT if inn else RunUi.C_DIM
		if style == "offline":
			col = RunUi.C_WARN
		if p.is_active() and not inn:
			col = Color.html(C_ACTIVE)
		if style == "fix":
			col = Color.html(C_FIX)
		for c: String in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
			b.add_theme_color_override(c, RunUi.C_INK if id == selected else col)
	for i: int in _preset_tiles.size():
		var b: Button = _preset_tiles[i]
		var same: bool = _presets[i].ids() == working.ids()
		for st: String in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(st, _styles["installed" if same else "bar"])
		for c: String in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
			b.add_theme_color_override(c, RunUi.C_INK if selected_preset == i else RunUi.C_TEXT)


## Keep identifiers and short, distinct nouns on the compact tiles. The full
## technical name is always displayed at the top of the selected part's card.
static func _tile_name(full: String) -> String:
	var code := full.get_slice(" ", 0)
	const SHORT := {
		"AB-1": "Polymer", "AD-2": "Projector", "AF-1": "Shroud", "BW-6": "Shield",
		"CB-1": "Sheathing", "CB-4": "Cryo core", "CH-2": "Pump", "CM-1": "Skin mesh",
		"CT-7": "Plating", "DG-3": "Dexterity", "DL-1": "Load frame", "DS-2": "Lattice",
		"DT-2": "Dual-band", "EM-2": "Myofibrils", "ER-2": "Reflex arc", "FB-1": "Bladder",
		"FC-1": "Fire control", "FR-2": "Rails", "FT-1": "Twitch", "GP-1": "Grip pads",
		"GX-4": "Gauss", "HM-5": "Myomer", "HN-1": "Nanites", "HP-4": "Lung lining",
		"HS-5": "Heat sinks", "HV-3": "Hive", "IR-3": "Retinas", "KD-2": "Dampers",
		"KD-4": "Gyro-knee", "KM-1": "Dynamo", "KR-5": "Thrusters", "KS-2": "Rams",
		"LC-6": "Catcher", "LF-8": "Leg frame", "MR-1": "Relay", "MW-7": "Whip",
		"NL-3": "Uplink", "NT-5": "Mesh arm", "NW-4": "Fiber vest", "OB-5": "Ballistics",
		"OC-2": "Respirocyte", "PC-3": "Power cell", "PC-5": "Heat sink", "PS-2": "Lure",
		"QL-2": "Holsters", "RK-8": "Key", "RP-2": "Ram plate", "RX-9": "Reflex",
		"SA-2": "Synaptic", "SB-2": "Bus", "SB-4": "Baffle", "SD-3": "Drone",
		"SP-6": "Pistons", "SR-3": "Struts", "SR-7": "Stim", "SV-3": "Scanner",
		"SX-8": "Setae", "TC-4": "Shroud", "TG-6": "Threat", "TL-3": "Titanium",
		"TN-9": "Tungsten", "VJ-4": "Vector", "VS-1": "Stabilizer",
	}
	return code + " " + SHORT[code] if SHORT.has(code) else full


func _header_text() -> String:
	var acts: PackedStringArray = PackedStringArray()
	for a: ActivePartData in working.actives():
		var off: bool = working_body.offline.has(a.id)
		acts.append("[color=%s]%s %s[/color]" % [C_BAD if off else C_ACTIVE, ["←", "↓", "→"][working.slot_of(a.id) - 1], a.display_name.get_slice(" ", 0)])
	var off_n: int = working_body.offline.size()
	var warn: String = Glyphs.hint("   [color=%s]%d offline: {RB} finds the fix[/color]" % [C_BAD, off_n]) if off_n > 0 else ""
	var controls := Glyphs.hint("D-pad  Browse    " + ("" if locked else "{X}  Active slot    ") + "{LB}  Colours    {Y}  Helmet    Right stick  Scroll" + ("" if menu_mode else "    {LT}  Zoom"))
	var title := "[font_size=24][b]LOADOUT[/b][/font_size]    [color=%s]%s[/color]    [color=%s]%d / %d capacity  ·  %.0f kg[/color]" % [
			C_NAME, working.display_name, C_DIM, working_body.capacity_used, working_body.capacity_total(), working_body.mass_kg]
	var kit := "  ".join(acts) + warn
	return title + "\n" + kit + "\n[color=%s]%s[/color]" % [C_DIM, controls]


# ------------------------------------------------------------------ text

## The card for the part (or preset) under the cursor.
func _card() -> String:
	var lines: PackedStringArray = PackedStringArray()
	if selected_preset >= 0:
		var lo: BodyLoadout = _presets[selected_preset]
		lines.append("[b][color=%s]PRESET: %s[/color][/b]   [color=%s]%s[/color]" % [C_NAME, lo.display_name, C_DIM, "Sandbox preview" if locked else Glyphs.hint("{A}   Apply")])
		lines.append(lo.description)
		return "\n".join(lines)
	var c: PartData = selected_part()
	if c == null:
		return ""
	var inn: bool = working.has_part(c.id)
	var state: String = ""
	if inn:
		state = "  [color=%s]INSTALLED[/color]" % C_GOOD
	if preview_body.offline.has(c.id):
		state += "  [color=%s]OFFLINE[/color]" % C_BAD
	var kind: String = "passive"
	if c.is_active():
		var s_c: int = preview.slot_of(c.id)
		kind = "ACTIVE (%s)" % Augments.slot_key(s_c) if s_c > 0 else "ACTIVE"
	lines.append("[font_size=21][b][color=%s]%s[/color][/b][/font_size]%s" % [C_NAME, c.display_name, state])
	lines.append("[color=%s]%s · %s · %.1f kg · %+.0f W · %+.0f W heat · capacity %d[/color]" % [C_DIM, PartData.location_name(c.location), kind, c.mass_kg, c.power_draw_w, c.heat_w, c.capacity])
	if not inn:
		var lo: BodyLoadout = working.copy()
		var out: Array[PartData] = lo.install(c)
		if not out.is_empty():
			var names: PackedStringArray = PackedStringArray()
			for q: PartData in out:
				names.append(q.display_name)
			lines.append("[color=%s]Installing it takes out: %s[/color]" % [C_BAD, ", ".join(names)])
	var description: String = c.description
	if locked and c.is_active():
		var cfg := load("res://data/run/survival.tres") as SurvivalConfig
		var it: RunItem = cfg.item_by_id(c.id)
		if it:
			description = it.description()
	lines.append(Glyphs.say(description))
	if c is RequisitionKeyData and (inn or not locked):
		var radio := (working.find(c.id) if inn else c) as RequisitionKeyData
		var mode := "Ally" if radio.mark == 1 else "Pilot"
		var link := "no time limit" if is_inf(radio.duration) else "link %.0f s" % radio.duration
		lines.append("[color=%s]%s · range %.0f m · lock %.2f s · %s[/color]" % [
			C_GOOD, mode, radio.reach, radio.deploy_time, link])
	var effects: PackedStringArray = PackedStringArray()
	for m: StatModifier in c.modifiers:
		var sgn: int = Stats.modifier_sign(m)
		effects.append("[color=%s]%s[/color]" % [C_GOOD if sgn > 0 else (C_BAD if sgn < 0 else C_DIM), Stats.describe_modifier(m)])
	if not effects.is_empty():
		lines.append(" · ".join(effects))
	for r: StatRequirement in c.requirements:
		var ok: bool = r.met(preview_body.stat(r.stat))
		lines.append("[color=%s][b]%s[/b]  %s  ·  current %s\n%s[/color]" % [C_GOOD if ok else C_BAD,
				"MET" if ok else "NEEDS", r.describe(), Stats.format(r.stat, preview_body.stat(r.stat)), r.reason])
		if not ok:
			var links: PackedStringArray = PackedStringArray()
			for q: PartData in providers(library, r):
				var tag: String = " (in)" if working.has_part(q.id) else ""
				links.append("[url=%s][color=%s]%s[/color][/url] [color=%s]%s%s[/color]" % [q.id, C_FIX, q.display_name, C_DIM, PartData.location_name(q.location), tag])
			if not links.is_empty():
				lines.append(Glyphs.hint("[b][color=%s]{RB}   Go to fix[/color][/b]\n" % C_NAME) + "\n".join(links))
	if c.synergy != "":
		lines.append("[color=%s]%s[/color]" % ["#9ec7ff", Glyphs.say(c.synergy)])
	return "\n".join(lines)


static func _bar(fraction: float, ink: String = C_GOOD) -> String:
	# Short, non-breaking runs keep the fill proportional in a variable font.
	var n := clampi(roundi(fraction * 48.0), 0, 48)
	var bar := "[font_size=8]"
	if n > 0:
		bar += "[bgcolor=%s]%s[/bgcolor]" % [ink, "\u00a0".repeat(n)]
	if n < 48:
		bar += "[bgcolor=#304048]%s[/bgcolor]" % "\u00a0".repeat(48 - n)
	return bar + "[/font_size]"


static func _meter(label: String, used: float, capacity: float, unit: String) -> String:
	var fraction := used / maxf(capacity, 1.0)
	return "[cell padding=0,4,8,4][color=%s]%s[/color][/cell][cell padding=4,4,12,4]%s[/cell][cell padding=0,4,0,4][b]%.0f[/b] / %.0f%s[/cell]" % [
			C_DIM, label, _bar(fraction, C_BAD if fraction > 1.0 else C_GOOD), used, capacity, unit]


static func _delta(s: StringName, v: float, was: float) -> String:
	if absf(v - was) < 0.005:
		return ""
	var better: bool = (v > was) == (Stats.better(s) > 0)
	var num: String = ("%+.2f" % (v - was)) if Stats.format_kind(s) == Stats.MULT else ("%+.0f" % (v - was))
	return " [color=%s](%s)[/color]" % [C_GOOD if better else C_BAD, num]


static func _plain_delta(v: float, was: float, fmt: String = "%+.0f") -> String:
	return "" if absf(v - was) < 0.05 else " [color=%s](%s)[/color]" % [C_DIM, fmt % (v - was)]


## The status text (BBCode): summary, the card, problems, derived values
## and every stat with its change from `was` (the current loadout). Static
## so tests can check it without a screen.
static func describe(b: BodyModel, was: BodyModel = null, card: String = "") -> String:
	if was == null:
		was = b
	var lines: PackedStringArray = PackedStringArray()
	lines.append("[font_size=24][b]BODY STATUS[/b][/font_size]    [color=%s]%s[/color]" % [C_NAME, b.loadout.display_name])
	lines.append("Mass %.0f kg%s   Load %.0f kg → mobility ×%.2f%s" % [b.mass_kg, _plain_delta(b.mass_kg, was.mass_kg),
		b.load_kg(), b.load_scale(), _delta(&"move_speed", b.load_scale(), was.load_scale())])
	var gauges := "[table=3]"
	gauges += _meter("Capacity", b.capacity_used, b.capacity_total(), "")
	gauges += _meter("Power", b.current_draw_w(), b.stat(&"power_supply_w"), " W")
	gauges += _meter("Heat / cooling", b.heat_w, b.stat(&"heat_dissipation_w"), " W")
	lines.append(gauges + "[/table]")
	if card != "":
		lines.append("")
		lines.append(card)
	var problems: PackedStringArray = b.problems()
	if not problems.is_empty():
		lines.append("")
		for p: String in problems:
			lines.append("[color=%s]! %s[/color]" % [C_BAD, p])
	lines.append("")
	var cap: String = " (capped by structure)" if b.strength_capped() else ""
	lines.append("[color=%s]Usable strength ×%.2f%s · drone link %.0f m · detection ×%.2f · slide hit %.1f m/s[/color]" % [C_DIM,
		b.usable_strength(), cap, b.link_range_m(), b.detection_scale(), b.mass_kg / 100.0 * b.usable_strength() * b.stat(&"impact") * 6.5])
	for g: int in Stats.GROUP_NAMES.size():
		lines.append("[b][color=%s]%s[/color][/b]" % [C_GOOD, Stats.GROUP_NAMES[g]])
		var grid := "[table=2]"
		for s: StringName in Stats.in_group(g):
			grid += "[cell padding=0,0,9,2][color=%s]%s[/color]  [b]%s[/b]%s[/cell]" % [
					C_DIM, Stats.label(s), Stats.format(s, b.stat(s)), _delta(s, b.stat(s), was.stat(s))]
		lines.append(grid + "[/table]")
	lines.append("")
	lines.append("[font_size=19][b]INSTALLED[/b][/font_size]")
	for p: PartData in b.loadout.parts:
		var kind: String = "ACTIVE (%s)" % Augments.slot_key(clampi(b.loadout.slot_of(p.id), 1, 3)) if p.is_active() else "passive"
		var off: String = "  [color=%s]OFFLINE: %s[/color]" % [C_BAD, b.offline[p.id]] if b.offline.has(p.id) else ""
		lines.append("[color=%s]%s[/color]  [color=%s]%s · %s[/color]%s" % [C_NAME, p.display_name, C_DIM, PartData.location_name(p.location).to_lower(), kind, off])
	return "\n".join(lines)


# ------------------------------------------------------------------ colours

## The channels of the Colours page: every suit piece, then each installed
## part that shows hardware (its paint, then its lights).
func _build_channels() -> void:
	_channels.clear()
	_channel_labels.clear()
	for i: int in BodyColors.SUIT_CHANNELS.size():
		_channels.append(BodyColors.SUIT_CHANNELS[i])
		_channel_labels.append(BodyColors.SUIT_LABELS[i])
	for p: PartData in working.parts:
		if p.visuals.is_empty() or p.fixed:
			continue
		var short: String = p.display_name.get_slice(" ", 0)
		_channels.append(BodyColors.part_key(p.id))
		_channel_labels.append(short + " hardware")
		_channels.append(BodyColors.glow_key(p.id))
		_channel_labels.append(short + " lights")
	color_row = clampi(color_row, 0, _channels.size() - 1)


func channel() -> StringName:
	return _channels[color_row] if color_row < _channels.size() else &""


## The colour shown for a channel that hasn't been set yet (where the
## sliders start from).
func _start_color(ch: StringName) -> Color:
	if working_colors.has(ch):
		return working_colors.color(ch)
	if ch == &"lights" or String(ch).begins_with("glow:"):
		return Color(0.36, 0.86, 0.78)
	if ch == &"trim":
		return Color(0.3, 0.32, 0.34)
	return Color(0.035, 0.036, 0.04)


func _is_light(ch: StringName) -> bool:
	return ch == &"lights" or String(ch).begins_with("glow:")


## Puts a colour on the channel under the cursor.
func paint(c: Color) -> void:
	working_colors.set_color(channel(), c)
	_apply_colours()


func _apply_colours() -> void:
	colors_changed = true
	if appearance:
		appearance.colors = working_colors
		appearance.repaint()
	_refresh_colour_text()


func _refresh_colour_text() -> void:
	_place_camera()
	_list.text = _colour_list_text()
	_text.text = _colour_card()


## Nearest palette entry to the channel's colour (-1: not set).
func _palette_index(ch: StringName) -> int:
	if not working_colors.has(ch):
		return -1
	var c: Color = working_colors.color(ch)
	var best: int = 0
	var best_d: float = INF
	for i: int in BodyColors.PALETTE.size():
		var q: Color = BodyColors.PALETTE[i][1]
		var d: float = Vector3(c.r - q.r, c.g - q.g, c.b - q.b).length_squared()
		if d < best_d:
			best_d = d
			best = i
	return best


## Left/right on a channel: the next palette colour ("as built" sits before the first).
func step_palette(step: int) -> void:
	var ch: StringName = channel()
	var i: int = wrapi(_palette_index(ch) + step, -1, BodyColors.PALETTE.size())
	if i < 0:
		working_colors.colors.erase(ch)
		_apply_colours()
		return
	var swatch: Color = BodyColors.PALETTE[i][1]
	paint(swatch)


## Left/right on a slider.
func step_slider(step: int) -> void:
	var ch: StringName = channel()
	if slider == 3:
		if _is_light(ch):
			return
		working_colors.set_finish(ch, wrapi(working_colors.finish(ch) + step, 0, BodyColors.FINISH_NAMES.size()))
		_apply_colours()
		return
	var c: Color = _start_color(ch)
	var h: float = c.h
	var sat: float = c.s
	var val: float = c.v
	match slider:
		0:
			h = wrapf(h + step / 36.0, 0.0, 1.0)
			if sat < 0.05:
				sat = 0.6
		1:
			sat = clampf(sat + step * 0.05, 0.0, 1.0)
		2:
			val = clampf(val + step * 0.04, 0.0, 1.0)
	paint(Color.from_hsv(h, sat, val))


## X: the channel goes back to the way it was built.
func reset_channel() -> void:
	working_colors.clear(channel())
	_apply_colours()


func _colour_input(event: InputEvent) -> bool:
	if InputBindings.menu_pressed(event, &"switch_weapon"):
		toggle_helmet()
	elif InputBindings.menu_pressed(event, &"pause"):
		close()
	elif _livery_preview:
		return _livery_input(event)
	elif InputBindings.menu_pressed(event, &"menu_jump"):
		editing = false
		_scope = BodyColors.Scope.OUTFIT
		for i: int in LIVERIES.size():
			if LIVERIES[i].resource_name == working.display_name:
				_livery_index = i
				break
		_preview_livery(_livery_index)
	elif event.is_action_pressed(&"ui_cancel"):
		if editing:
			editing = false
			_refresh_colour_text()
		else:
			close()
	elif event.is_action_pressed(&"ui_accept"):
		editing = not editing
		slider = 0
		Sfx.play_menu(&"menu_accept", -8.0)
		_refresh_colour_text()
	elif InputBindings.menu_pressed(event, &"reload"):
		reset_channel()
		Sfx.play_menu(&"menu_back", -6.0)
	elif event.is_action_pressed(&"ui_up", true) or event.is_action_pressed(&"ui_down", true):
		var step: int = -1 if event.is_action_pressed(&"ui_up", true) else 1
		if editing:
			slider = wrapi(slider + step, 0, 3 if _is_light(channel()) else SLIDERS.size())
		else:
			color_row = wrapi(color_row + step, 0, _channels.size())
		RunUi.tick()
		_refresh_colour_text()
	elif event.is_action_pressed(&"ui_left", true) or event.is_action_pressed(&"ui_right", true):
		var step: int = -1 if event.is_action_pressed(&"ui_left", true) else 1
		if editing:
			step_slider(step)
		else:
			step_palette(step)
		RunUi.click()
	else:
		return false
	return true


func _livery_input(event: InputEvent) -> bool:
	if event.is_action_pressed(&"ui_cancel") or InputBindings.menu_pressed(event, &"menu_jump"):
		_livery_preview = null
		appearance.colors = working_colors
		appearance.repaint()
		_refresh_colour_text()
	elif event.is_action_pressed(&"ui_accept"):
		working_colors = _livery_preview
		_livery_preview = null
		colors_changed = true
		_refresh_colour_text()
		Sfx.play_menu(&"menu_accept", -8.0)
	elif InputBindings.menu_pressed(event, &"reload"):
		_preview_livery(LIVERIES.size())
	elif event.is_action_pressed(&"ui_up", true) or event.is_action_pressed(&"ui_down", true):
		var step: int = -1 if event.is_action_pressed(&"ui_up", true) else 1
		_preview_livery(wrapi(_livery_index + step, 0, LIVERIES.size() + 1))
	elif event.is_action_pressed(&"ui_left", true) or event.is_action_pressed(&"ui_right", true):
		var step: int = -1 if event.is_action_pressed(&"ui_left", true) else 1
		_scope = wrapi(_scope + step, 0, SCOPES.size()) as BodyColors.Scope
		_preview_livery(_livery_index)
	else:
		return false
	return true


func _preview_livery(index: int) -> void:
	_livery_index = index
	var livery: BodyColors = LIVERIES[index] if index < LIVERIES.size() else null
	_livery_preview = working_colors.with_livery(livery, _channels, _scope)
	_place_camera()
	appearance.colors = _livery_preview
	appearance.repaint()
	_list.text = _livery_list()
	_text.text = _livery_card(livery)
	RunUi.tick()


func _livery_list() -> String:
	var lines: PackedStringArray = PackedStringArray()
	lines.append("[font_size=21][b]LIVERIES[/b][/font_size]     [color=%s]LOADOUT   %s[/color]" % [C_DIM, working.display_name.to_upper()])
	lines.append("")
	var scopes: PackedStringArray = PackedStringArray()
	for i: int in SCOPES.size():
		scopes.append("[color=%s]%s[/color]" % [C_GOOD if i == _scope else C_DIM, SCOPES[i].to_upper()])
	lines.append("‹    " + "      ".join(scopes) + "    ›")
	lines.append("")
	var table: String = "[table=3]"
	for i: int in LIVERIES.size() + 1:
		var selected_row: bool = _livery_index == i
		var ink: String = C_NAME if selected_row else C_DIM
		var cell: String = "[cell padding=6,10,6,10" + (" bg=#594021" if selected_row else "") + "]"
		var label: String = "As built"
		var swatches: String = "[color=%s]Restore original materials[/color]" % C_DIM
		if i < LIVERIES.size():
			var livery: BodyColors = LIVERIES[i]
			label = livery.resource_name
			swatches = ""
			for ch: StringName in [&"undersuit", &"torso", &"arms", &"helmet", &"trim", &"lights"]:
				swatches += "[bgcolor=#%s]         [/bgcolor]" % livery.color(ch).to_html(false)
		var marker: String = ">" if selected_row else " "
		table += "%s[color=%s]%s  %02d[/color][/cell]" % [cell, ink, marker, i + 1]
		table += "%s[b][color=%s]%s[/color][/b]    [/cell]" % [cell, C_NAME if selected_row else "#ffffff", label.to_upper()]
		table += "%s%s[/cell]" % [cell, swatches]
	lines.append(table + "[/table]")
	lines.append("")
	lines.append(Glyphs.hint("[color=%s]Up/down   Livery      Left/right   What to paint      {X}   As built[/color]" % C_DIM))
	lines.append(Glyphs.hint("[b]{A}   Apply      {B}   Cancel[/b]      {Y}   Helmet" + ("" if menu_mode else "      {LT}   Zoom      Right stick   Turn")))
	return "\n".join(lines)


func _livery_card(livery: BodyColors) -> String:
	var lines: PackedStringArray = PackedStringArray()
	var name_text: String = livery.resource_name if livery else "As built"
	lines.append("[font_size=21][b][color=%s]%s[/color][/b][/font_size]    [color=%s]PREVIEW[/color]" % [C_NAME, name_text.to_upper(), C_GOOD])
	lines.append("[color=%s]%s[/color]" % [C_DIM, SCOPES[_scope]])
	lines.append("")
	var table: String = "[table=3]"
	for i: int in _channels.size():
		var ch: StringName = _channels[i]
		var suit: bool = ch in BodyColors.SUIT_CHANNELS
		if not BodyColors.in_scope(ch, _scope):
			continue
		var label: String = _channel_labels[i]
		if not suit:
			# The same shell and lamp paints are applied to every mounted part.
			label = "Part lights" if _is_light(ch) else "Hardware"
		var finish: int = _livery_preview.finish(ch)
		var detail: String = "as built"
		if _livery_preview.has(ch):
			detail = "#" + _livery_preview.color(ch).to_html(false).to_upper()
			if finish != BodyColors.Finish.DEFAULT:
				detail += "   " + BodyColors.FINISH_NAMES[finish]
		table += "[cell padding=0,3,0,3]%s  [/cell][cell]%s  [/cell][cell][color=%s]%s[/color][/cell]" % [
			label, _chip(ch), C_DIM, detail]
		if not suit and _is_light(ch):
			break
	lines.append(table + "[/table]")
	lines.append("")
	if _scope == BodyColors.Scope.HARDWARE and _channels.size() == BodyColors.SUIT_CHANNELS.size():
		lines.append("No paintable hardware fitted.")
	else:
		lines.append("Apply to replace these colours and finishes. You can still edit each piece separately.")
	lines.append("")
	lines.append("[color=%s]To mix families, apply one to the suit and another to the hardware. Your equipped parts stay in place.[/color]" % C_DIM)
	return "\n".join(lines)


func _chip(ch: StringName) -> String:
	var shown: BodyColors = _livery_preview if _livery_preview else working_colors
	if not shown.has(ch):
		return "[bgcolor=#293943]      [/bgcolor]"
	return "[bgcolor=#%s]      [/bgcolor]" % shown.color(ch).to_html(false)


## Recognise the exact swatch even after saving to eight-bit channels.
## Mixing families needs no separate preset state in the save file.
func _colour_name(ch: StringName) -> String:
	var c: Color = working_colors.color(ch)
	var key: StringName = BodyColors.livery_key(ch)
	for livery: BodyColors in LIVERIES:
		if livery.color(key).to_rgba32() == c.to_rgba32():
			return livery.resource_name
	var pi: int = _palette_index(ch)
	var q: Color = BodyColors.PALETTE[pi][1]
	if Vector3(c.r - q.r, c.g - q.g, c.b - q.b).length() < 0.02:
		return BodyColors.PALETTE[pi][0]
	return "#" + c.to_html(false).to_upper()


func _colour_list_text() -> String:
	var lines: PackedStringArray = PackedStringArray()
	lines.append("[font_size=24][b]COLOURS[/b][/font_size]    [color=%s]%s[/color]    [color=%s]%02d / %02d[/color]" % [
		C_NAME, working.display_name, C_DIM, color_row + 1, _channels.size()])
	lines.append(Glyphs.hint("[b][color=%s]{RB}   LIVERIES[/color][/b]     Preview suit and hardware colours." % C_GOOD))
	lines.append("")
	var table: String = "[table=3]"
	# The list can be longer than the phone screen with a full loadout.
	var start: int = maxi(0, color_row - COLOUR_ROWS + 1)
	for i: int in range(start, mini(start + COLOUR_ROWS, _channels.size())):
		var ch: StringName = _channels[i]
		var sel: bool = i == color_row
		var what: String = _colour_name(ch) if working_colors.has(ch) else "as built"
		var fin: int = working_colors.finish(ch)
		if fin != BodyColors.Finish.DEFAULT:
			what += ", " + BodyColors.FINISH_NAMES[fin]
		var cell := "[cell padding=8,2,8,2 bg=%s]" % ("#594021" if sel else ("#15232b" if i % 2 else "#102029"))
		table += "%s[b][color=%s]%s[/color][/b][/cell]" % [cell, C_NAME if sel else "#f4f3e9", _channel_labels[i]]
		table += "%s%s[/cell]" % [cell, _chip(ch)]
		table += "%s[color=%s]%s[/color][/cell]" % [cell, C_NAME if sel else C_DIM, what]
	lines.append(table + "[/table]")
	lines.append("")
	if editing:
		lines.append(Glyphs.hint("[color=%s]Up/down   Slider    Left/right   Change    {A} or {B}   Back    {X}   As built[/color]" % C_DIM))
	else:
		lines.append(Glyphs.hint("[color=%s]Up/down   Piece    Left/right   Palette    {A}   Sliders    {X}   As built[/color]" % C_DIM))
	var view: String = "" if menu_mode else "    {LT}   Zoom    Right stick   Turn"
	lines.append(Glyphs.hint("[color=%s]{LB}   Loadout    {Y}   Helmet%s    {B}   Done[/color]" % [C_DIM, view]))
	return "\n".join(lines)


func _colour_card() -> String:
	var lines: PackedStringArray = PackedStringArray()
	var ch: StringName = channel()
	if ch == &"":
		return ""
	var c: Color = _start_color(ch)
	var hex: String = "#" + c.to_html(false).to_upper() if working_colors.has(ch) else ""
	lines.append("[font_size=20][b][color=%s]%s[/color][/b][/font_size]   %s   %s" % [C_NAME, _channel_labels[color_row].to_upper(), _chip(ch), hex])
	if not working_colors.has(ch):
		lines.append(Glyphs.hint("[color=%s]As built. Use left or right to pick a colour or {A} to open the sliders.[/color]" % C_DIM))
	lines.append("")
	var values: Array[float] = [c.h, c.s, c.v]
	var sliders := "[table=2]"
	for i: int in SLIDERS.size():
		var sel: bool = editing and i == slider
		var body_text: String
		if i < 3:
			body_text = "%s    %d%%" % [_bar(values[i], C_NAME if sel else C_GOOD), roundi(values[i] * 100.0)]
		elif _is_light(ch):
			body_text = "[color=%s]lights only take a colour[/color]" % C_DIM
		else:
			var names: PackedStringArray = PackedStringArray()
			for k: int in BodyColors.FINISH_NAMES.size():
				var on: bool = k == working_colors.finish(ch)
				names.append("[color=%s]%s[/color]" % [C_GOOD if on else C_DIM, BodyColors.FINISH_NAMES[k]])
			body_text = " ".join(names)
		var cell := "[cell padding=3,4,4,4" + (" bg=#594021" if sel else "") + "]"
		sliders += "%s[b][color=%s]%s[/color][/b][/cell]%s%s[/cell]" % [cell, C_NAME if sel else C_DIM, SLIDERS[i], cell, body_text]
	lines.append(sliders + "[/table]")
	lines.append("")
	lines.append("[font_size=20][b]PALETTE[/b][/font_size]")
	var palette := "[table=9]"
	var at: int = _palette_index(ch)
	for i: int in BodyColors.PALETTE.size():
		var q: Color = BodyColors.PALETTE[i][1]
		var ink := "#0c141a" if q.get_luminance() > 0.6 else "#ffffff"
		var mark := "[center][b][color=%s]+[/color][/b][/center]" % ink if i == at else "    "
		palette += "[cell padding=6,5,6,5 bg=#%s]%s[/cell]" % [q.to_html(false), mark]
	lines.append(palette + "[/table]")
	if at >= 0:
		lines.append("[color=%s]%s[/color]" % [C_NAME, _colour_name(ch)])
	lines.append("")
	lines.append("[color=%s]Your first-person arms use the suit's arm, hand, undersuit, trim and light colours. Each fitted part has its own hardware and light colours.[/color]" % C_DIM)
	return "\n".join(lines)
