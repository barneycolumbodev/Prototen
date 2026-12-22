class_name Glyphs
extends RefCounted
## Button names for prompts (docs/polish-plan.md F3). The game's text is
## written with the default Xbox names; these turn "LB" into whatever that
## action is bound to now, in the words printed on the connected controller.
## A menu's buttons are never remapped, so menus only change the wording.

enum Style { AUTO, XBOX, PLAYSTATION, SWITCH }

## The default button's name -> the action it stands for in a fight.
const ACTIONS: Dictionary[String, StringName] = {
	"A": &"jump", "B": &"slide", "X": &"reload", "Y": &"switch_weapon",
	"LB": &"active_use", "RB": &"clinch", "LT": &"aim", "RT": &"fire",
	"L3": &"sprint", "R3": &"melee",
}
## Joypad buttons by position, as Xbox names them.
const BUTTONS: Dictionary[int, String] = {
	JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y",
	JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB",
	JOY_BUTTON_LEFT_STICK: "L3", JOY_BUTTON_RIGHT_STICK: "R3",
	JOY_BUTTON_BACK: "View", JOY_BUTTON_START: "Menu",
	JOY_BUTTON_DPAD_UP: "D-pad up", JOY_BUTTON_DPAD_DOWN: "D-pad down",
	JOY_BUTTON_DPAD_LEFT: "D-pad left", JOY_BUTTON_DPAD_RIGHT: "D-pad right",
}
const PLAYSTATION: Dictionary[String, String] = {
	"A": "Cross", "B": "Circle", "X": "Square", "Y": "Triangle", "LB": "L1", "RB": "R1", "LT": "L2", "RT": "R2",
	"View": "Create", "Menu": "Options",
}
## Nintendo prints A and B, X and Y the other way round.
const SWITCH: Dictionary[String, String] = {
	"A": "B", "B": "A", "X": "Y", "Y": "X", "LB": "L", "RB": "R", "LT": "ZL", "RT": "ZR", "View": "-", "Menu": "+",
}

static var _words: RegEx


## The connected controller's own wording.
static func style() -> Style:
	if Settings.button_glyphs != Style.AUTO:
		return Settings.button_glyphs as Style
	var pads: Array[int] = Input.get_connected_joypads()
	return style_of(Input.get_joy_name(pads[0])) if not pads.is_empty() else Style.XBOX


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
	return menu(bound(action))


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
		return BUTTONS.get(jb.button_index, "Button %d" % jb.button_index)
	var jm: InputEventJoypadMotion = ev as InputEventJoypadMotion
	if jm:
		if jm.axis == JOY_AXIS_TRIGGER_LEFT:
			return "LT"
		if jm.axis == JOY_AXIS_TRIGGER_RIGHT:
			return "RT"
	return ""


## A default name in a fight prompt ("LB") as it is now.
static func play(button: String) -> String:
	return of(ACTIONS[button]) if ACTIONS.has(button) else menu(button)


## Whole sentences. Two-letter names always change. A, B, X and Y only after
## a verb ("Tap X", "Hold Y") or in braces ("{A}"), so "A relay" stays.
static func say(text: String) -> String:
	if _words == null:
		_words = RegEx.create_from_string("\\{(A|B|X|Y)\\}|\\b(LB|RB|LT|RT|L3|R3)\\b|(?<=[Tt]ap |[Hh]old |[Pp]ress )(A|B|X|Y)\\b")
	var out: String = ""
	var at: int = 0
	for m: RegExMatch in _words.search_all(text):
		out += text.substr(at, m.get_start() - at) + play(m.get_string().trim_prefix("{").trim_suffix("}"))
		at = m.get_end()
	return out + text.substr(at)


## A keycap's face, centred in `area`. PlayStation's four are shapes.
static func draw(view: CanvasItem, area: Rect2, shown: String, font: Font, px: int, ink: Color) -> void:
	var c: Vector2 = area.get_center()
	var r: float = px * 0.42
	match shown:
		"Cross":
			view.draw_line(c - Vector2(r, r) * 0.8, c + Vector2(r, r) * 0.8, ink, 2.0, true)
			view.draw_line(c + Vector2(-r, r) * 0.8, c + Vector2(r, -r) * 0.8, ink, 2.0, true)
		"Circle":
			view.draw_arc(c, r, 0.0, TAU, 24, ink, 2.0, true)
		"Square":
			view.draw_rect(Rect2(c - Vector2(r, r) * 0.85, Vector2(r, r) * 1.7), ink, false, 2.0)
		"Triangle":
			view.draw_polyline(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, r * 0.75), c + Vector2(-r, r * 0.75), c + Vector2(0, -r)]), ink, 2.0, true)
		"D-pad left", "D-pad right", "D-pad up", "D-pad down":
			var d: Vector2 = {"left": Vector2.LEFT, "right": Vector2.RIGHT, "up": Vector2.UP, "down": Vector2.DOWN}[shown.get_slice(" ", 1)]
			view.draw_colored_polygon(PackedVector2Array([c + d * r, c - d * r * 0.6 + d.orthogonal() * r, c - d * r * 0.6 - d.orthogonal() * r]), ink)
		_:
			var size: int = px
			while size > 8 and font.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > area.size.x - 2.0:
				size -= 1
			view.draw_string(font, Vector2(area.position.x, c.y + size * 0.35).round(), shown, HORIZONTAL_ALIGNMENT_CENTER, area.size.x, size, ink)
