class_name RunUi
extends RefCounted
## The same type, instrument colors and selection language across menus.
## Amber marks the cursor. Seaglass identifies live values and positive feedback.
const DISPLAY: Font = preload("res://assets/ui/type/BarlowSemiCondensed-Bold.ttf")
const C_INK: Color = Color("0c141a")
const C_GLASS: Color = Color("0c141af2")
const C_LINE: Color = Color("344249")
const C_TEXT: Color = Color("f4f3e9")
const C_DIM: Color = Color("b0bec1")
const C_FOCUS: Color = Color("ffbf62")
const C_ACCENT: Color = Color("67dfc5")
const C_WARN: Color = Color("ff8d61")
const C_GOLD: Color = Color("ffda8a")


static func label(text: String, size: int, color: Color = C_TEXT, wrap: bool = false) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Slanted, for a subtitle that translates what was said.
static func italic(base: Font) -> FontVariation:
	var fv: FontVariation = FontVariation.new()
	fv.base_font = base
	fv.variation_transform = Transform2D(Vector2(1.0, 0.22), Vector2(0.0, 1.0), Vector2.ZERO)
	return fv


static func title_font() -> FontVariation:
	var fv: FontVariation = FontVariation.new()
	fv.base_font = DISPLAY
	fv.spacing_glyph = 2
	return fv


static func box(lit: bool, accent: Color = C_FOCUS) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = C_INK.lerp(accent, 0.12) if lit else C_GLASS
	sb.border_color = accent if lit else C_LINE
	sb.set_border_width_all(1)
	sb.border_width_left = 4 if lit else 1
	sb.set_content_margin_all(18)
	return sb


## A solid cursor marks the current action. Hover is deliberately quieter
## so a stationary pointer cannot obscure a controller selection.
static func action(b: Button, selected: bool = false, accent: Color = C_FOCUS, pad: int = 8) -> void:
	b.add_theme_font_override("font", DISPLAY)
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		var lit: bool = selected if state in ["normal", "hover"] else state != "disabled"
		var sb := StyleBoxFlat.new()
		sb.set_content_margin_all(pad)
		sb.bg_color = accent if lit else Color("1b282f")
		if state == "pressed" or state == "hover_pressed":
			sb.bg_color = accent.lerp(Color.WHITE, 0.35)
		if state == "hover" and not selected:
			sb.bg_color = C_INK.lerp(accent, 0.24)
		if state == "disabled":
			sb.bg_color = Color("152026")
		b.add_theme_stylebox_override(state, sb)
		var prop: String = "font_color" if state == "normal" else "font_" + state + "_color"
		b.add_theme_color_override(prop, C_INK if lit else (C_DIM if state == "disabled" else C_TEXT))


static func heading(caption: String, size: int, tint: Color = C_TEXT) -> Label:
	var l := label(caption, size, tint)
	l.add_theme_font_override("font", DISPLAY)
	return l


static func keycap(key: String) -> Label:
	var cap := heading(key, 16)
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cap.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cap.custom_minimum_size = Vector2(25, 25)
	cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var sb := StyleBoxFlat.new()
	sb.set_border_width_all(1)
	sb.border_color = Color("a6b2b7")
	sb.bg_color = Color(C_INK, 0.8)
	sb.set_corner_radius_all(12 if key.length() == 1 else 4)
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	cap.add_theme_stylebox_override("normal", sb)
	return cap


static func command(row: HBoxContainer, key: String, caption: String) -> void:
	var pair := HBoxContainer.new()
	pair.add_theme_constant_override("separation", 7)
	pair.add_child(keycap(key))
	pair.add_child(label(caption, 15))
	row.add_child(pair)


## Short reveals never capture input. Restart at a readable opacity if the
## user tabs again mid-animation. Paused game time must not stall the UI.
static func reveal(c: Control, duration: float = 0.17) -> void:
	var previous: Tween = c.get_meta(&"reveal") if c.has_meta(&"reveal") else null
	if previous and previous.is_valid():
		previous.kill()
	var t := c.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_ignore_time_scale(true)
	c.set_meta(&"reveal", t)
	t.tween_property(c, "modulate:a", 1.0, duration).from(0.48).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


## Margins follow a landscape screen rotation even if the viewport does not resize.
class SafeArea:
	extends MarginContainer
	var base: Vector4

	func _init(horizontal: float, top: float, bottom: float) -> void:
		base = Vector4(horizontal, top, horizontal, bottom)
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _ready() -> void:
		Settings.hud_insets_changed.connect(_apply)
		_apply()

	func _apply() -> void:
		var m: Vector4 = base.max(Settings.hud_insets + Vector4(16, 5, 16, 5))
		add_theme_constant_override("margin_left", ceili(m.x))
		add_theme_constant_override("margin_top", ceili(m.y))
		add_theme_constant_override("margin_right", ceili(m.z))
		add_theme_constant_override("margin_bottom", ceili(m.w))


## A full-screen dark wash (a layer for the screens to sit on).
static func wash(alpha: float = 0.72) -> ColorRect:
	var r: ColorRect = ColorRect.new()
	r.color = Color("050b11", alpha)
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


static func tags_text(tags: Array[StringName]) -> String:
	var out: PackedStringArray = PackedStringArray()
	for t: StringName in tags:
		out.append(String(t).to_upper())
	return "  ·  ".join(out)


## Plain names for the tuning values a mark changes.
const NAMES: Dictionary[StringName, String] = {
	&"charge_max": "Charge", &"world_scale": "World speed", &"regen_per_s": "Refill per second",
	&"base_marks": "Marks", &"max_marks": "Most marks", &"strength_ref": "Strength for full damage",
	&"cavity_damage": "Cavitation damage", &"length": "Length (m)", &"damage": "Damage",
	&"dash_speed": "Burn speed (m/s)", &"ram_multiplier": "Ram force", &"reveal_m": "Seen within (m)",
	&"shot_reveal_time": "Shown after a shot (s)", &"break_cooldown": "Recovery after a break (s)",
	&"bash_bonus": "Bash", &"reach": "Reach (m)", &"max_throw": "Throw (m/s)", &"battery": "Battery (s)",
	&"blast_radius": "Blast radius (m)", &"blast_damage": "Blast damage", &"chains": "Chains",
	&"max_chains": "Most chains", &"base_capacity": "Rounds held", &"min_capacity": "Fewest rounds held",
	&"max_capacity": "Most rounds held", &"graze_s": "Graze window (s)", &"drive_range": "Push distance (m)",
	&"max_hits": "Shot limit", &"duration": "Duration (s)", &"slam_radius": "Full slam radius (m)",
	&"slam_damage": "Full slam damage", &"burst_radius": "Burst radius (m)",
	&"punch_damage": "Punch damage", &"pulse_damage": "Wire damage", &"burst_damage": "Detonation damage",
	&"base_damage": "Push damage", &"flash_radius": "Flash radius (m)",
	&"deploy_time": "Lock time (s)",
}


static func _num(v: Variant) -> String:
	if v is float:
		var f: float = v
		return ("%.0f" % f) if absf(f - roundf(f)) < 0.001 else ("%.2f" % f).trim_suffix("0")
	return str(v)


## What a mark changes: "Charge max  4 → 6" per overridden property.
static func mark_changes(it: RunItem, from_mark: int, to_mark: int) -> String:
	var part: ActivePartData = it.item as ActivePartData
	if part == null:
		return ""
	var keys: Array[StringName] = []
	for k: StringName in it.overrides(from_mark):
		keys.append(k)
	for k: StringName in it.overrides(to_mark):
		if k not in keys:
			keys.append(k)
	var a: ActivePartData = it.active_at(from_mark) if from_mark > 0 else null
	var b: ActivePartData = it.active_at(to_mark)
	var lines: PackedStringArray = PackedStringArray()
	for k: StringName in keys:
		if k == &"mark" and b is RequisitionKeyData:
			if from_mark == 1 and to_mark >= 2:
				lines.append("Control  Ally → Pilot")
			elif not a:
				lines.append("Control  Ally" if to_mark == 1 else "Control  Pilot")
			continue
		var name: String = NAMES[k] if NAMES.has(k) else String(k).replace("_", " ").capitalize()
		if a:
			if a.get(k) == b.get(k):
				continue
			lines.append("%s  %s → %s" % [name, _num(a.get(k)), _num(b.get(k))])
		else:
			lines.append("%s  %s" % [name, _num(b.get(k))])
	return "\n".join(lines)
