class_name Glyphs
extends RefCounted
## Buttons in prompts (docs/polish-plan.md F3). The game's text is written
## with the default Xbox names; these turn "LB" into whatever that action is
## on now, in the words and pictures of the connected controller. A menu's
## buttons are never remapped, so menus only change the wording.
##
## Answers are kept until Settings calls forget() (another controller, other
## buttons), so a HUD can ask every frame. `Settings.prompts_changed` tells
## views that only draw once.

enum Style { AUTO, XBOX, PLAYSTATION, SWITCH }

## The default button's name -> the action it stands for in a fight.
const ACTIONS: Dictionary[String, StringName] = {
	"A": &"jump", "B": &"slide", "X": &"reload", "Y": &"switch_weapon",
	"LB": &"active_use", "RB": &"clinch", "LT": &"aim", "RT": &"fire",
	"L3": &"sprint", "R3": &"melee", "View": &"body_status", "Menu": &"pause",
	"D-pad left": &"active_select_1", "D-pad down": &"active_select_2", "D-pad right": &"active_select_3", "D-pad up": &"item_next",
}
## Joypad buttons by position, as Xbox names them.
const BUTTONS: Dictionary[int, String] = {
	JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y",
	JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB",
	JOY_BUTTON_LEFT_STICK: "L3", JOY_BUTTON_RIGHT_STICK: "R3",
	JOY_BUTTON_BACK: "View", JOY_BUTTON_START: "Menu",
	JOY_BUTTON_DPAD_UP: "D-pad up", JOY_BUTTON_DPAD_DOWN: "D-pad down",
	JOY_BUTTON_DPAD_LEFT: "D-pad left", JOY_BUTTON_DPAD_RIGHT: "D-pad right",
	JOY_BUTTON_MISC1: "Share", JOY_BUTTON_TOUCHPAD: "Touchpad",
	JOY_BUTTON_PADDLE1: "P1", JOY_BUTTON_PADDLE2: "P2", JOY_BUTTON_PADDLE3: "P3", JOY_BUTTON_PADDLE4: "P4",
	ControlMap.LT: "LT", ControlMap.RT: "RT",
}
const PLAYSTATION: Dictionary[String, String] = {
	"A": "Cross", "B": "Circle", "X": "Square", "Y": "Triangle", "LB": "L1", "RB": "R1", "LT": "L2", "RT": "R2",
	"View": "Create", "Menu": "Options",
}
## Nintendo prints A and B, X and Y the other way round.
const SWITCH: Dictionary[String, String] = {
	"A": "B", "B": "A", "X": "Y", "Y": "X", "LB": "L", "RB": "R", "LT": "ZL", "RT": "ZR", "View": "-", "Menu": "+",
}
## Wide pictures: a cap is made this many times as wide as it's tall.
const WIDE: Dictionary[String, float] = {"LB": 1.35, "RB": 1.35, "LT": 1.35, "RT": 1.35, "L1": 1.35, "R1": 1.35, "L2": 1.35, "R2": 1.35,
	"ZL": 1.35, "ZR": 1.35, "‹  ›": 1.5, "Options": 2.3, "Create": 2.1, "Share": 1.9, "Touchpad": 2.8}

static var _words: RegEx
static var _style: int = -1
static var _names: Dictionary[StringName, String] = {}
static var _said: Dictionary[String, String] = {}
static var _discs: Dictionary[int, PackedVector2Array] = {}


## Another controller, wording or layout: work the answers out again.
static func forget() -> void:
	_style = -1
	_names.clear()
	_said.clear()


## The connected controller's own wording.
static func style() -> Style:
	if _style < 0:
		_style = Settings.button_glyphs
		if _style == Style.AUTO:
			var pads: Array[int] = Input.get_connected_joypads()
			_style = style_of(Input.get_joy_name(pads[0])) if not pads.is_empty() else Style.XBOX
	return _style as Style


static func style_of(joy_name: String) -> Style:
	var n: String = joy_name.to_lower()
	for word: String in ["playstation", "dualsense", "dualshock", "sony", "ps3", "ps4", "ps5"]:
		if n.contains(word):
			return Style.PLAYSTATION
	# What a DualShock 4 calls itself over Bluetooth.
	if n == "wireless controller":
		return Style.PLAYSTATION
	for word: String in ["nintendo", "switch", "joy-con", "joycon", "pro controller"]:
		if n.contains(word):
			return Style.SWITCH
	return Style.XBOX


## A menu's button: fixed, in the controller's wording.
static func menu(button: String) -> String:
	match style():
		Style.PLAYSTATION:
			return PLAYSTATION.get(button, button)
		Style.SWITCH:
			return SWITCH.get(button, button)
	return button


## What to press for `action` right now.
static func of(action: StringName) -> String:
	if not _names.has(action):
		_names[action] = menu(bound(action))
	return _names[action]


## The Xbox name of the button or trigger `action` is on.
static func bound(action: StringName) -> String:
	if InputMap.has_action(action):
		for ev: InputEvent in InputMap.action_get_events(action):
			var name: String = name_of(ev)
			if not name.is_empty():
				return name
	return "-"


static func name_of(ev: InputEvent) -> String:
	var jb: InputEventJoypadButton = ev as InputEventJoypadButton
	if jb:
		return code_name(jb.button_index)
	var jm: InputEventJoypadMotion = ev as InputEventJoypadMotion
	return BUTTONS.get(ControlMap.TRIGGER + jm.axis, "") if jm else ""


static func code_name(code: int) -> String:
	return BUTTONS.get(code, "Button %d" % code)


## A default name in a fight prompt ("LB") as it is now.
static func play(button: String) -> String:
	return of(ACTIONS[button]) if ACTIONS.has(button) else menu(button)


## Menu help with the menu's own buttons in braces: "{A}   Sliders".
static func hint(text: String) -> String:
	for button: String in ["A", "B", "X", "Y", "LB", "RB", "LT", "RT"]:
		text = text.replace("{%s}" % button, menu(button))
	return text


## Whole sentences in the words for now. Names of two letters, "D-pad left"
## and "the right stick" always change. A, B, X and Y only after a verb ("Tap
## X", "Hold Y") or in braces ("{A}"), so "A relay" stays. "{sprint}" is any
## action, "{move}" and "{look}" the sticks ("{Move}" at the start), "{menu Y}"
## a menu's own button and "{how sprint}" spells out a stick click.
static func say(text: String) -> String:
	if _said.has(text):
		return _said[text]
	if _words == null:
		_words = RegEx.create_from_string("\\{((?:menu |how )?\\w+)\\}|\\b(LB|RB|LT|RT|L3|R3)\\b|\\bD-pad (?:up|down|left|right)\\b"
				+ "|\\b(?:left|right) stick\\b|(?<=[Tt]ap |[Hh]old |[Pp]ress )(A|B|X|Y)\\b")
	var out: String = ""
	var at: int = 0
	for m: RegExMatch in _words.search_all(text):
		out += text.substr(at, m.get_start() - at) + _word(m.get_string().trim_prefix("{").trim_suffix("}"))
		at = m.get_end()
	out += text.substr(at)
	# Counters and distances would pile up here for ever.
	if _said.size() > 400:
		_said.clear()
	_said[text] = out
	return out


static func _word(token: String) -> String:
	if token.begins_with("menu "):
		return menu(token.trim_prefix("menu "))
	if token.begins_with("how "):
		var name: String = of(token.trim_prefix("how "))
		return {"L3": "the left stick in (L3)", "R3": "the right stick in (R3)"}.get(name, name)
	match token:
		"move", "left stick":
			return "right stick" if Settings.sticks_swapped else "left stick"
		"look", "right stick":
			return "left stick" if Settings.sticks_swapped else "right stick"
		"Move":
			return "Right stick" if Settings.sticks_swapped else "Left stick"
		"Look":
			return "Left stick" if Settings.sticks_swapped else "Right stick"
	return of(token) if InputMap.has_action(token) else play(token)


## How wide a cap this tall should be for the name printed on it.
static func cap_width(shown: String, height: float) -> float:
	return roundf(height * (WIDE[shown] if WIDE.has(shown) else 1.0))


## A button's picture, centred in `area`: a disc for a face button or a stick,
## the D-pad with one arm lit, a plate for bumpers and triggers. `tint` fills
## it, `ink` is what's printed on it. One polygon and one word: the cost of
## the plate it replaced.
static func draw_cap(view: CanvasItem, area: Rect2, shown: String, font: Font, px: int, tint: Color, ink: Color) -> void:
	var c: Vector2 = area.get_center().round()
	var h: float = area.size.y
	if shown.begins_with("D-pad ") or shown == "D-PAD":
		_dpad(view, c, h, shown, tint, ink)
		return
	var round_cap: bool = shown.length() == 1 or shown in ["Cross", "Circle", "Square", "Triangle", "L3", "R3"]
	if round_cap and shown not in ["L", "R"]:
		view.draw_colored_polygon(Transform2D(0.0, c) * _disc(ceili(h * 0.5) + 1), tint)
	else:
		var w: float = maxf(area.size.x, 1.0)
		var a: Vector2 = c - Vector2(w, h) * 0.5
		var b: Vector2 = c + Vector2(w, h) * 0.5
		var cut: float = h * 0.3
		# A trigger slopes away at the top on its outer side, a bumper on both.
		var left: bool = shown in ["LB", "L1", "L", "LT", "L2", "ZL"]
		var trigger: bool = shown in ["LT", "L2", "ZL", "RT", "R2", "ZR"]
		var cl: float = cut * (2.0 if trigger and left else (0.6 if trigger else 1.0))
		var cr: float = cut * (2.0 if trigger and not left else (0.6 if trigger else 1.0))
		view.draw_colored_polygon(PackedVector2Array([a + Vector2(cl, 0), Vector2(b.x - cr, a.y), Vector2(b.x, a.y + cr),
				b - Vector2(0, 3), b - Vector2(3, 0), Vector2(a.x + 3, b.y), Vector2(a.x, b.y - 3), Vector2(a.x, a.y + cl)]), tint)
	face(view, Rect2(c - area.size * 0.5, area.size), shown, font, px, ink)


static func _disc(r: int) -> PackedVector2Array:
	if not _discs.has(r):
		var pts := PackedVector2Array()
		for i: int in 24:
			pts.append(Vector2.from_angle(i * TAU / 24.0) * r)
		_discs[r] = pts
	return _discs[r]


static func _dpad(view: CanvasItem, c: Vector2, h: float, shown: String, tint: Color, ink: Color) -> void:
	var r: float = h * 0.56
	var t: float = roundf(h * 0.19)
	view.draw_colored_polygon(PackedVector2Array([c + Vector2(-t, -r), c + Vector2(t, -r), c + Vector2(t, -t), c + Vector2(r, -t), c + Vector2(r, t),
			c + Vector2(t, t), c + Vector2(t, r), c + Vector2(-t, r), c + Vector2(-t, t), c + Vector2(-r, t), c + Vector2(-r, -t), c + Vector2(-t, -t)]), tint)
	var way: String = shown.get_slice(" ", 1)
	var d: Vector2 = {"left": Vector2.LEFT, "right": Vector2.RIGHT, "up": Vector2.UP, "down": Vector2.DOWN}.get(way, Vector2.ZERO)
	if d != Vector2.ZERO:
		var tip: Vector2 = c + d * (r - 1.5)
		var foot: Vector2 = c + d * (t * 0.6)
		view.draw_colored_polygon(PackedVector2Array([tip, foot + d.orthogonal() * t, foot - d.orthogonal() * t]), ink)


## What's printed on a cap, centred in `area`. PlayStation's four are shapes.
static func face(view: CanvasItem, area: Rect2, shown: String, font: Font, px: int, ink: Color) -> void:
	var c: Vector2 = area.get_center()
	var r: float = px * 0.42
	match shown:
		"Cross":
			view.draw_multiline(PackedVector2Array([c - Vector2(r, r) * 0.8, c + Vector2(r, r) * 0.8,
					c + Vector2(-r, r) * 0.8, c + Vector2(r, -r) * 0.8]), ink, 2.2, true)
		"Circle":
			view.draw_arc(c, r, 0.0, TAU, 24, ink, 2.2, true)
		"Square":
			view.draw_rect(Rect2(c - Vector2(r, r) * 0.8, Vector2(r, r) * 1.6), ink, false, 2.2)
		"Triangle":
			view.draw_polyline(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, r * 0.7), c + Vector2(-r, r * 0.7), c + Vector2(0, -r),
					c + Vector2(r * 0.5, -r * 0.15)]), ink, 2.2, true)
		"Menu":
			for y: float in [-4.0, 0.0, 4.0]:
				view.draw_rect(Rect2(c + Vector2(-6, y - 1), Vector2(12, 2)), ink)
		"View":
			view.draw_rect(Rect2(c + Vector2(-6, -5), Vector2(8, 7)), ink, false, 1.6)
			view.draw_rect(Rect2(c + Vector2(-2, -1), Vector2(8, 7)), ink, false, 1.6)
		_:
			var size: int = px
			while size > 8 and font.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > area.size.x - 3.0:
				size -= 1
			view.draw_string(font, Vector2(area.position.x, c.y + size * 0.35).round(), shown, HORIZONTAL_ALIGNMENT_CENTER, area.size.x, size, ink)
