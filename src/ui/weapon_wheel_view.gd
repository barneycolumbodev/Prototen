class_name WeaponWheelView
extends Control
## The weapon wheel (hold Y), laid out like GTA V's (owner, 2026-11-20): one
## wedge per category (WeaponData.WheelCategory: pistols at the top, then
## clockwise SMGs, shotguns, rifles, heavy, special; PlayerWeapon.wheel_slot).
## The right stick highlights a category; D-pad left / right scrolls the guns
## in it; letting go of Y draws the gun shown. Each wedge shows its category,
## the gun it would draw (WeaponData.icon, rendered from the model by
## raw_assets/ui/weapon_icons) and a pip per gun in it; categories you carry
## nothing in are dimmed and skipped. The centre shows the highlighted gun in
## full and where it sits in its category. Amber for selection, seaglass for ready. Fades in
## and out in real time (the game is slowed while it's open).

const Instrument := preload("res://src/ui/instrument.gd")
const FADE_SEC: float = 0.10
const GAP_RAD: float = 0.017
const FACE := Instrument.FACE

var weapon: PlayerWeapon
var _open: float = 0.0
var _last_ms: int = 0
var _pick := -1
var _settle := 0.0


func _ready() -> void:
	add_to_group(&"weapon_wheel")
	resized.connect(queue_redraw)
	Settings.hud_insets_changed.connect(queue_redraw)
	Settings.prompts_changed.connect(queue_redraw)


func _process(_delta: float) -> void:
	var now: int = TimeControl.now_ms()
	var dt: float = (now - _last_ms) * 0.001 if _last_ms > 0 else 0.0
	_last_ms = now
	var target: float = 1.0 if weapon and weapon.wheel_open else 0.0
	var last_open := _open
	_open = move_toward(_open, target, dt / FADE_SEC)
	visible = _open > 0.001
	if not visible or not weapon:
		_pick = -1
		return
	if _pick != weapon.wheel_pick:
		_pick = weapon.wheel_pick
		_settle = 1.0
	if _open != last_open or _settle > 0.0:
		_settle = maxf(_settle - dt * 7.0, 0.0)
		queue_redraw()


## 0..1 how far the wheel has faded in (tests).
func amount() -> float:
	return _open


static func radius(vp: Vector2) -> float:
	var pad := Settings.hud_insets
	return minf(vp.x - 2.0 * maxf(pad.x, pad.z), vp.y - 2.0 * maxf(pad.y, pad.w)) * 0.425


## Leave room for the selected sector's travel and the screen margin.
static func side_width(vp: Vector2, inset: float) -> float:
	return floorf(vp.x * 0.5 - radius(vp) - 44.0 - inset)


func _draw() -> void:
	if weapon == null or weapon.slots.is_empty():
		return
	var a := smoothstep(0.0, 1.0, _open)
	var c := (size * 0.5).round()
	var n: int = PlayerWeapon.wheel_categories()
	var r1 := radius(size)
	var r0 := r1 * 0.435
	var ext := (1.0 - a) * 11.0
	draw_rect(Rect2(Vector2.ZERO, size), Color(Instrument.INK, 0.49 * a))
	var step: float = TAU / n
	var amber := Color(Instrument.AMBER, a)
	var paper := Color(Instrument.PAPER, a)
	var steel := Color(Instrument.STEEL, a)
	# Clockwise categories. The highlighted wedge travels outwards, but the
	# centre and stick sectors never rotate or move under the player's hand.
	for cat: int in n:
		var mid: float = cat * step - PI * 0.5
		var guns: Array[int] = weapon.wheel_guns(cat)
		var empty: bool = guns.is_empty()
		var lit: bool = cat == weapon.wheel_category and not empty
		var dir := Vector2.from_angle(mid)
		var origin := c + dir * (ext + (6.0 + _settle * _settle * 6.0 if lit else 0.0))
		var start := mid - step * 0.5 + GAP_RAD
		var end := mid + step * 0.5 - GAP_RAD
		var pts := _wedge(origin, r0, r1, start, end)
		var fill := Color("473629") if lit else Instrument.INK
		draw_colored_polygon(pts, Color(fill, (0.95 if lit else (0.48 if empty else 0.86)) * a))
		pts.append(pts[0])
		draw_polyline(pts, amber if lit else Color(steel, a * (0.17 if empty else 0.39)), 1.5 if lit else 1.0, true)
		if lit:
			draw_arc(origin, r1 - 3, start, end, 40, amber, 6.0, true)
			draw_arc(c, r0 - 8, start, end, 36, amber, 3.0, true)
		var p := (origin + dir * (r0 + r1) * 0.5).round()
		var title: String = WeaponData.WHEEL_NAMES[cat]
		if empty:
			_centered(FACE, p, title.to_upper(), 16, Color(steel, 0.5 * a))
			_centered(FACE, p + Vector2.DOWN * 19, "EMPTY", 13, Color(steel, 0.42 * a))
			continue
		var shown: int = clampi(weapon.wheel_pick if lit else weapon.wheel_shown(cat), 0, weapon.slots.size() - 1)
		var d: WeaponData = weapon.slots[shown].data
		var tint := paper if lit else Color("c2d3d4", 0.9 * a)
		_centered(FACE, p - Vector2(0, 38), title.to_upper(), 16, amber if lit else steel)
		if d.icon:
			var tex := d.icon.get_size()
			var dim := tex * minf(147.0 / tex.x, 62.0 / tex.y)
			draw_texture_rect(d.icon, Rect2(p - dim * 0.5 - Vector2(0, 4), dim), false, tint)
		_centered(FACE, p + Vector2(0, 42), d.display_name, 17, tint)
		# Thicker, brighter segment for the current gun, independent of color.
		var x := p.x - (guns.size() * 15.0 - 3.0) * 0.5
		for g: int in guns.size():
			var on: bool = guns[g] == shown
			draw_rect(Rect2(roundf(x + g * 15.0), p.y + 50, 12, 4 if on else 2),
					(amber if lit else paper) if on else Color(steel, 0.32 * a))
	# The centre stays anchored and legible even when cycling rapidly.
	draw_circle(c, r0 - 13, Color(Instrument.INK, 0.96 * a), true, -1.0, true)
	draw_arc(c, r0 - 13, 0.0, TAU, 96, Color(steel, 0.38 * a), 1.2, true)
	var pick_i := clampi(weapon.wheel_pick, 0, weapon.slots.size() - 1)
	var pick: WeaponData = weapon.slots[pick_i].data
	var loaded := weapon.slots[pick_i].mechanism.loaded()
	var status := "IN HAND" if pick_i == weapon.current else Glyphs.say("RELEASE {switch_weapon} TO EQUIP").to_upper()
	_centered(FACE, c + Vector2(0, -60), status, 15, amber)
	_centered(FACE, c + Vector2(0, -18), pick.display_name, 25, paper)
	_centered(ThemeDB.fallback_font, c + Vector2(0, 6), pick.caliber, 15, steel)
	_centered(FACE, c + Vector2(0, 36), "%d  LOADED" % loaded, 18,
			Color(Instrument.SEA if loaded else Instrument.ALERT, a))
	var in_cat: Array[int] = weapon.wheel_guns(weapon.wheel_category)
	if in_cat.size() > 1:
		var hint := "%s    %d / %d" % [_scroll_keys(), in_cat.find(pick_i) + 1, in_cat.size()]
		_centered(FACE, c + Vector2(0, 74), hint, 16, amber)
		for side: float in [-1.0, 1.0]:
			_chevron(c + Vector2(side * 52.0, 68), side, amber)


## The two buttons that scroll a category: the D-pad unless they were moved.
static func _scroll_keys() -> String:
	var back := Glyphs.of(&"active_select_1")
	var on := Glyphs.of(&"active_select_3")
	return "D-PAD" if back.begins_with("D-pad") and on.begins_with("D-pad") else ("%s / %s" % [back, on]).to_upper()


## A small arrow pointing left (side -1) or right (+1).
func _chevron(at: Vector2, side: float, color: Color) -> void:
	var pts: PackedVector2Array = PackedVector2Array([at + Vector2(-side * 4.0, -6.0), at + Vector2(side * 3.0, 0.0),
			at + Vector2(-side * 4.0, 6.0)])
	draw_polyline(pts, color, 2.0, true)


func _centered(font: Font, at: Vector2, text: String, font_size: int, color: Color) -> void:
	var w: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string(font, (at - Vector2(w * 0.5, 0)).round(), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


static func _wedge(c: Vector2, r0: float, r1: float, a0: float, a1: float) -> PackedVector2Array:
	var pts: PackedVector2Array = PackedVector2Array()
	var steps: int = 18
	for k: int in steps + 1:
		var ang: float = lerpf(a0, a1, float(k) / steps)
		pts.append(c + Vector2(cos(ang), sin(ang)) * r1)
	for k: int in steps + 1:
		var ang: float = lerpf(a1, a0, float(k) / steps)
		pts.append(c + Vector2(cos(ang), sin(ang)) * r0)
	return pts
