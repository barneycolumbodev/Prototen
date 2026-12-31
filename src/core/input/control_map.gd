class_name ControlMap
extends RefCounted
## Which button each action is on (docs/polish-plan.md F3). A button is one
## number: a JoyButton, or TRIGGER + its axis for LT and RT. Today's layout
## (InputBindings, CLAUDE.md §9.4) is the Default preset. Settings keeps the
## player's own and calls apply().
##
## Menus are never remapped: they ask InputBindings.menu_pressed() for the
## default button of an action, so A, B and the bumpers work on every screen.

enum Preset { DEFAULT, LEFT_HANDED, BUMPER_JUMPER, CUSTOM }
const PRESET_NAMES: Array[String] = ["Default", "Left-handed", "Bumper jumper", "Custom"]

const TRIGGER: int = 1000
const LT: int = TRIGGER + JOY_AXIS_TRIGGER_LEFT
const RT: int = TRIGGER + JOY_AXIS_TRIGGER_RIGHT

## Every action that can be moved, in the order the screen lists them, with
## the one name it has everywhere (docs/ui-rules.md).
const ACTIONS: Dictionary[StringName, String] = {
	&"fire": "Fire",
	&"aim": "Aim",
	&"active_use": "Active part",
	&"clinch": "Clinch / Snatch / execute",
	&"jump": "Jump / dropkick",
	&"slide": "Slide / crouch",
	&"reload": "Reload / hold to interact",
	&"switch_weapon": "Last gun / hold for wheel",
	&"sprint": "Sprint",
	&"melee": "Knife",
	&"active_select_1": "Pick active 1",
	&"active_select_2": "Pick active 2",
	&"active_select_3": "Pick active 3",
	&"item_next": "Shell type / second barrel",
	&"body_status": "Body status",
	&"pause": "Pause",
}

## Where actions are live together. Two of them on one button there both
## happen at once. The menus have their own fixed buttons and aren't listed.
const CONTEXTS: Dictionary[String, Array] = {
	"on foot": [&"fire", &"aim", &"active_use", &"clinch", &"jump", &"slide", &"reload", &"switch_weapon", &"sprint", &"melee",
			&"active_select_1", &"active_select_2", &"active_select_3", &"item_next", &"body_status", &"pause"],
	"in the Clinch": [&"clinch", &"jump", &"slide", &"reload", &"melee", &"active_use", &"fire", &"aim", &"pause"],
	"using an active": [&"active_use", &"fire", &"aim", &"jump", &"slide", &"clinch", &"pause"],
	"piloting a robot": [&"fire", &"aim", &"jump", &"slide", &"clinch", &"melee", &"sprint", &"active_use", &"reload", &"switch_weapon",
			&"item_next", &"active_select_1", &"active_select_2", &"active_select_3", &"pause"],
	"in the weapon wheel": [&"switch_weapon", &"active_select_1", &"active_select_3"],
}

## Left-handed: everything a trigger finger or a stick thumb does changes
## side. Bumper jumper: jump without the thumb leaving the stick. The active
## part stays on a bumper, because some are held while you look.
const CHANGES: Array[Dictionary] = [
	{},
	{&"fire": LT, &"aim": RT, &"active_use": JOY_BUTTON_RIGHT_SHOULDER, &"clinch": JOY_BUTTON_LEFT_SHOULDER,
			&"sprint": JOY_BUTTON_RIGHT_STICK, &"melee": JOY_BUTTON_LEFT_STICK},
	{&"jump": JOY_BUTTON_LEFT_SHOULDER, &"active_use": JOY_BUTTON_RIGHT_SHOULDER, &"clinch": JOY_BUTTON_A},
]

const STICKS: Array[StringName] = [&"move_forward", &"move_back", &"move_left", &"move_right", &"look_up", &"look_down", &"look_left", &"look_right"]
const OTHER_STICK: Dictionary[JoyAxis, JoyAxis] = {
	JOY_AXIS_LEFT_X: JOY_AXIS_RIGHT_X, JOY_AXIS_LEFT_Y: JOY_AXIS_RIGHT_Y,
	JOY_AXIS_RIGHT_X: JOY_AXIS_LEFT_X, JOY_AXIS_RIGHT_Y: JOY_AXIS_LEFT_Y,
}


static func preset(which: Preset) -> Dictionary[StringName, int]:
	var out: Dictionary[StringName, int] = {}
	for b: InputBindings.Binding in InputBindings.defaults():
		if ACTIONS.has(b.action):
			out[b.action] = TRIGGER + b.joy_axis if b.joy_axis != JOY_AXIS_INVALID else int(b.joy_button)
	for action: StringName in CHANGES[which]:
		out[action] = CHANGES[which][action]
	return out


## The preset these buttons are, or CUSTOM.
static func which(map: Dictionary[StringName, int], swapped: bool) -> Preset:
	for p: Preset in [Preset.DEFAULT, Preset.LEFT_HANDED, Preset.BUMPER_JUMPER] as Array[Preset]:
		if map == preset(p) and swapped == (p == Preset.LEFT_HANDED):
			return p
	return Preset.CUSTOM


## Puts the buttons and sticks in the InputMap. Keys and the mouse stay.
static func apply(map: Dictionary[StringName, int], swapped: bool) -> void:
	for action: StringName in map:
		_put(action, event_for(map[action]))
	for b: InputBindings.Binding in InputBindings.defaults():
		if b.action not in STICKS:
			continue
		var ev := InputEventJoypadMotion.new()
		ev.axis = OTHER_STICK[b.joy_axis] if swapped else b.joy_axis
		ev.axis_value = b.axis_sign
		_put(b.action, ev)


static func _put(action: StringName, ev: InputEvent) -> void:
	ev.device = InputBindings.ALL_DEVICES
	var old: InputEvent = null
	for e: InputEvent in InputMap.action_get_events(action):
		if e is InputEventJoypadButton or e is InputEventJoypadMotion:
			old = e
	if old:
		if old.is_match(ev):
			return
		InputMap.action_erase_event(action, old)
	InputMap.action_add_event(action, ev)
	# Its old button may still be down. The release will never reach it.
	Input.action_release(action)


static func event_for(code: int) -> InputEvent:
	if code >= TRIGGER:
		var axis := InputEventJoypadMotion.new()
		axis.axis = (code - TRIGGER) as JoyAxis
		axis.axis_value = 1.0
		return axis
	var button := InputEventJoypadButton.new()
	button.button_index = code as JoyButton
	return button


## The button this event presses, or -1. Sticks don't count.
static func pressed(event: InputEvent) -> int:
	var jb := event as InputEventJoypadButton
	if jb and jb.pressed:
		return jb.button_index
	var jm := event as InputEventJoypadMotion
	if jm and jm.axis in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT] and jm.axis_value > 0.6:
		return TRIGGER + jm.axis
	return -1


static func valid(code: int) -> bool:
	return code in [LT, RT] or (code >= 0 and code < JOY_BUTTON_MAX)


## Other actions on the same button that are live at the same time.
static func clashes(map: Dictionary[StringName, int], action: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	for other: StringName in map:
		if other != action and map[other] == map[action] and not shared_context(action, other).is_empty():
			out.append(other)
	return out


## The first place both are live ("on foot"), or "".
static func shared_context(a: StringName, b: StringName) -> String:
	for where: String in CONTEXTS:
		if a in CONTEXTS[where] and b in CONTEXTS[where]:
			return where
	return ""


## Some actives are held while you look round: a thumb can't do both.
static func awkward(map: Dictionary[StringName, int]) -> bool:
	return map[&"active_use"] in [JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_X, JOY_BUTTON_Y, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN,
			JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]
