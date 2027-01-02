class_name HK09Optics
extends CanvasLayer
## The scanner belongs to one pilot session. The hull, locks and command
## link are read directly from the machine. The sight never picks a target.

const LETTERS: Font = preload("res://assets/ui/hk09/scanner.ttf")
const AMBER := Color("ffbe50")
const WHITE := Color("effdf8")
const GRAY := Color("aec6c7")
const ALERT := Color("ff5b37")
const INK := Color("070e13")
const SHADE := Color(0.012, 0.025, 0.032, 0.81)

var robot: HunterKiller
var _cam: Camera3D
var _feed := ShaderMaterial.new()
var _glass := Control.new()
var _hidden: Array[CanvasLayer] = []
var _warm: Dictionary[ShaderMaterial, float] = {}
var _scan_left := 0.0
var _age := 0.0
var _health := 0.0
var _damage := 0.0
var _hit := 0.0
var _kill := false
var _warning_s := 0.0
var _expiring := false
## A gun that's back before you could read about it: the jaws show the beat,
## and nothing flashes over the target.
var _quick: bool:
	get: return robot.cycle() < 0.6
var _atlases: Dictionary[int, Lettering] = {}


## Keep the scale labels and key legends together by font size. Drawing
## them between the ticks and keycaps would switch textures at every tick.
class Lettering:
	var at := PackedVector2Array()
	var strings := PackedStringArray()
	var colors := PackedColorArray()
	var count := 0

	func write(position: Vector2, value: String, color: Color) -> void:
		if count == at.size():
			at.resize(count + 8)
			strings.resize(count + 8)
			colors.resize(count + 8)
		at[count] = position
		strings[count] = value
		colors[count] = color
		count += 1

	func flush(glass: Control, size: int) -> void:
		for i: int in count:
			glass.draw_string(LETTERS, at[i], strings[i], HORIZONTAL_ALIGNMENT_CENTER, 360, size, colors[i])
		count = 0


func _ready() -> void:
	layer = 8
	_cam = robot.player.camera()
	_health = robot.health
	var key := robot.player.loadout.find(&"rk8_requisition_key") as RequisitionKeyData
	_warning_s = key.warning_s if key else 0.0 if robot.untimed() else robot.link_duration * 0.1
	for node: CanvasLayer in get_tree().get_nodes_in_group(&"operative_hud"):
		if node.visible:
			node.hide()
			_hidden.append(node)
	_feed.shader = preload("res://src/ui/hk09/scanner.gdshader")
	var screen := ColorRect.new()
	screen.material = _feed
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(screen)
	_glass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glass.set_anchors_preset(Control.PRESET_FULL_RECT)
	_glass.draw.connect(_instruments)
	add_child(_glass)
	EventBus.target_hit.connect(_confirm)
	_process(0.0)


func _exit_tree() -> void:
	_clear_signatures()
	for hud: CanvasLayer in _hidden:
		if is_instance_valid(hud):
			hud.show()
	_hidden.clear()


func _clear_signatures() -> void:
	for material: ShaderMaterial in _warm:
		material.set_shader_parameter(&"hk09_ir", false)
	_warm.clear()


## Each body already has its own material. Only send a uniform on entry or
## exit. No extra skinned draws, outline meshes or camera pass.
func _refresh_signatures() -> void:
	for n: Node in get_tree().get_nodes_in_group(&"enemies"):
		var surface: ShaderMaterial
		if n is Enemy:
			var man := n as Enemy
			if man.alive and man.body:
				surface = man.body.material
		elif n is AttackDog:
			surface = (n as AttackDog).coat
		if surface:
			if not _warm.has(surface):
				surface.set_shader_parameter(&"hk09_ir", true)
			# Hold the last heat signature through the wake. A rail kill
			# leaves the enemies group before its first frame in flight.
			# At least past the next scan: the HK-12's rounds leave no wake.
			_warm[surface] = _age + maxf(robot.config.cannon.beam_trail_time, 0.4)
	for surface: ShaderMaterial in _warm.keys():
		if _age >= _warm[surface]:
			surface.set_shader_parameter(&"hk09_ir", false)
			_warm.erase(surface)


func _confirm(kind: StringName, hit: BallisticHit) -> void:
	if not hit or hit.shooter != robot:
		return
	_kill = kind == &"kill" or (_kill and _hit > 0.0)
	_hit = 1.0


func _process(delta: float) -> void:
	if not robot.pilot:
		return
	# The infrared pass belongs to the pilot's camera alone. A cutaway
	# camera must still see the intact shell and natural target materials.
	if not _cam.current:
		if visible:
			hide()
			_clear_signatures()
		return
	if not visible:
		show()
		_scan_left = 0.0
	_age += delta
	_scan_left -= delta
	if _scan_left <= 0.0:
		_scan_left = 0.12
		_refresh_signatures()
	_damage = 1.0 if robot.health < _health else maxf(0.0, _damage - delta * 3.3)
	_health = robot.health
	_hit = maxf(0.0, _hit - delta * 4.8)
	if not _expiring and robot.link_left <= _warning_s:
		_expiring = true
		Sfx.play_ui(&"sd3_alarm", -6.0, 0.0)
	_feed.set_shader_parameter(&"signal_state", Vector4(_age, robot.pilot.shock, _damage, robot.link_share()))
	_glass.queue_redraw()


func _box(x: float, y: float, width: float, height: float, color: Color) -> void:
	_glass.draw_rect(Rect2(roundf(x), roundf(y), width, height), color)


## Coordinates are at the optical centre of the capital letters.
func _text(x: float, y: float, text: String, size: int, color: Color) -> void:
	var at := Vector2(roundf(x) - 180.0, roundf(y + size * 0.39))
	if not _atlases.has(size):
		_atlases[size] = Lettering.new()
	_atlases[size].write(at, text, color)


func _instruments() -> void:
	if not robot.pilot or not is_instance_valid(_cam):
		return
	var vp := _glass.size
	var c := vp * 0.5
	var pad := Settings.hud_insets
	var left := pad.x + 42.0
	var right := vp.x - pad.z - 42.0
	var top := pad.y + 34.0
	var bottom := vp.y - pad.w - 39.0
	var air := robot.state == HunterKiller.State.FLIGHT
	var view := -_cam.global_basis.z
	var bearing := fposmod(rad_to_deg(atan2(view.x, -view.z)), 360.0)
	_status(left, right, top, air)
	_compass(c.x, top, bearing)
	var speed := robot.get_real_velocity().slide(Vector3.UP).length()
	_tape(left, c.y, false, robot.flight.altitude if air else speed, 1.0, "AGL M" if air else "M/S")
	_tape(right, c.y, true, rad_to_deg(asin(clampf(view.y, -1.0, 1.0))), 5.0, "ELEV")
	_controls(left, right, bottom, air)
	_sight(c)
	for size: int in _atlases:
		_atlases[size].flush(_glass, size)


func _status(left: float, right: float, y: float, air: bool) -> void:
	_box(left, y - 14, 62, 28, AMBER)
	_text(left + 31, y, "红外", 23, INK)
	_text(left + 125, y, robot.designation(), 27, WHITE)
	_text(left + 221, y, "AIR" if air else "GND", 20, AMBER)
	var hull := clampf(_health / robot.config.health, 0.0, 1.0)
	var hull_color := ALERT if hull < 0.33 else WHITE
	_text(left + 27, y + 31, "HULL", 18, GRAY)
	_text(left + 216, y + 31, "%3d%%" % ceili(hull * 100.0), 20, hull_color)
	# Three banks correspond to the three live lamps on the thorax.
	for i: int in 15:
		var x := left + 62.0 + 8.0 * i + floorf(i / 5.0) * 3.0
		_box(x, y + 26, 6, 10, hull_color if i < hull * 15.0 else Color(GRAY, 0.22))

	var link := robot.link_share()
	var color := ALERT if _expiring else AMBER
	_text(right - 194, y, "RK-8 MK " + "I".repeat(robot.link_mark), 18, WHITE)
	if robot.untimed():
		_text(right - 53, y, "LINKED", 28, color)
		_text(right - 72, y + 31, "NO TIME LIMIT", 18, GRAY)
		return
	_text(right - 53, y, "%04.1f S" % maxf(0.0, robot.link_left), 28, color)
	_text(right - 223, y + 31, "LINK", 18, color if _expiring else GRAY)
	_box(right - 189, y + 27, 189, 8, Color(GRAY, 0.22))
	_box(right - 189, y + 27, 189 * link, 8, color)
	for i: int in range(1, 10):
		_box(right - 189 + i * 18.9, y + 27, 2, 8, INK)
	if _expiring:
		_box(right - 184, y + 50, 184, 24, ALERT)
		_text(right - 92, y + 62, _on_exit(), 17, INK)


## What the machine does when the link runs out.
func _on_exit() -> String:
	return "HOSTILE ON EXIT"


## North is -Z. Tick positions wrap continuously across 359 / 000.
func _compass(x: float, y: float, degrees: float) -> void:
	var base := floori(degrees * 0.5)
	for i: int in range(base - 12, base + 14):
		var offset := (i * 2.0 - degrees) * 8.6
		var color := Color(GRAY, 1.0 - smoothstep(186.0, 220.0, absf(offset)))
		if i % 5 == 0:
			_box(x + offset - 1, y + 5, 2, 12, color)
			_text(x + offset, y - 8, "%03d" % posmod(i * 2, 360), 15, color)
		else:
			_box(x + offset, y + 5, 1, 6, color)
	_box(x - 1, y + 2, 3, 20, AMBER)
	_box(x - 27, y + 22, 54, 24, AMBER)
	_text(x, y + 34, "%03d" % (roundi(degrees) % 360), 20, INK)


func _tape(x: float, y: float, pitch: bool, value: float, step: float, unit: String) -> void:
	var side := -1.0 if pitch else 1.0
	var scale := value / step
	for i: int in range(floori(scale) - 5, floori(scale) + 7):
		if (not pitch and i < 0) or (pitch and absi(i) > 18):
			continue
		var offset := (scale - i) * 19.0
		var opacity := smoothstep(18.0, 28.0, absf(offset)) * (1.0 - smoothstep(68.0, 104.0, absf(offset)))
		if opacity <= 0.0:
			continue
		var width := 15.0 if i % 2 == 0 else 8.0
		var color := Color(GRAY, opacity)
		_box(x + side * (78.0 - width * 0.5) - width * 0.5, y + offset, width, 2, color)
		if i % 2 == 0:
			_text(x + side * 36, y + offset, "%d" % roundi(i * step), 15, color)
	_text(x + side * 36, y - 116, unit, 16, AMBER)
	_box(x + side * 36 - 36, y - 14, 72, 28, SHADE)
	_box(x + side * 80 - 8, y - 1, 16, 2, AMBER)
	var digits := "%+03d" % roundi(value) if pitch else "%04.1f" % value
	_text(x + side * 36, y, digits, 22, WHITE)


func _controls(left: float, right: float, y: float, air: bool) -> void:
	var pilot := robot.pilot
	var count := 6 if robot.flight else 5
	var width := minf(right - left, count * 184.0)
	var step := width / count
	var x := (left + right - width) * 0.5 + 18.0
	_box(x - 18.0, y - 27, width, 1, Color(GRAY, 0.46))
	_key(x, y, "RT", robot.config.gun_label, pilot.rail and (_quick or robot._cooldown <= 0.0), 0.0 if _quick else robot._cooldown)
	if air:
		_key(x + step, y, "LT", "SALVO", pilot.secondary, robot.flight.salvo_left)
		_key(x + step * 2, y, "L3", "DIVE", robot.flight.diving)
		_key(x + step * 3, y, "A", "ASCEND", pilot.lift > 0.0)
		_key(x + step * 4, y, "B", "DESCEND", pilot.lift < 0.0)
	else:
		var rushing := robot.state == HunterKiller.State.PURSUIT
		_key(x + step, y, "LT", robot.config.heavy_label, robot.state == HunterKiller.State.STOMP, robot.ground.stomp_left)
		_key(x + step * 2, y, "RB", robot.config.melee_label, robot.state == HunterKiller.State.CUT)
		_key(x + step * 3, y, "L3", "BRAKE" if rushing else "RAM", rushing)
		if robot.flight:
			_key(x + step * 4, y, "A", "LAUNCH", pilot.lift > 0.0)
	_key(x + step * (count - 1), y, "LB", "EXIT", false)


## `button` is a default name; the box shows what it is on now, up to three letters.
func _key(x: float, y: float, button: String, action: String, active: bool, cooldown := 0.0) -> void:
	var available := cooldown <= 0.0 or active
	var fg := AMBER if available else GRAY
	_box(x, y - 14, 38, 28, fg)
	if not active:
		_box(x + 2, y - 12, 34, 24, INK)
	button = _short(Glyphs.play(button))
	_text(x + 19, y, button, 18 if button.length() < 3 else 14, INK if active else fg)
	if not available:
		action += " %.1f" % cooldown
	_text(x + 49.0 + 5.4 * action.length(), y, action, 18, WHITE if available else GRAY)


const SHORT: Dictionary[String, String] = {"Cross": "X", "Circle": "O", "Square": "SQ", "Triangle": "TRI", "View": "VW", "Menu": "MN",
	"Options": "OPT", "Create": "CRE", "Share": "SHR", "Touchpad": "PAD", "D-pad up": "D-U", "D-pad down": "D-D", "D-pad left": "D-L", "D-pad right": "D-R"}

static func _short(shown: String) -> String:
	return SHORT[shown] if SHORT.has(shown) else shown.left(3)


## The firing solution uses the aim ray's first hit. Marking a target adds
## no ray tests and never asks for the position of a hidden combatant.
func _classify(contact: Node) -> String:
	if not is_instance_valid(contact):
		return ""
	if contact is Enemy and (contact as Enemy).alive:
		return "HUMAN"
	if contact is AttackDog and (contact as AttackDog).alive:
		return "K9"
	if contact is HunterKiller:
		return "HK"
	if contact is TargetDummy:
		return "TEST"
	return ""


func _sight(c: Vector2) -> void:
	var pilot := robot.pilot
	var cannon := robot.config.cannon
	# The jaws fly open on the shot and close as the rails come back.
	var ready := robot.rail_ready()
	var ident := _classify(pilot.contact)
	var color := AMBER if not ident.is_empty() else WHITE
	if ready < 1.0 and not _quick:
		color = Color(color, 0.55)
	var spread := 38.0 - 20.0 * ready * ready + 14.0 * pilot.shock
	if _quick:
		spread = lerpf(18.0, spread, 0.6)
	var gate := Vector2(spread, spread * 0.72)
	for side: int in [-1, 1]:
		var bar_x := c.x + side * 72.0
		_box(bar_x - 21, c.y - 2, 42, 4, SHADE)
		_box(bar_x - 20, c.y - 1, 40, 2, color)
		for i: int in 3:
			_box(bar_x + side * (i * 12.0 - 12.0) - 1.0, c.y - 4, 2, 8, color)
		for vertical: int in [-1, 1]:
			var tip := c + gate * Vector2(side, vertical)
			var jaw := PackedVector2Array([tip - Vector2(side * 11, 0), tip, tip - Vector2(0, vertical * 8)])
			_glass.draw_polyline(jaw, SHADE, 4.0)
			_glass.draw_polyline(jaw, color, 2.0)
			if _hit > 0.0:
				var axis := Vector2(side, vertical)
				_glass.draw_line(c + axis * 6, c + axis * 14, Color(ALERT if _kill else WHITE, _hit), 3.0)
	_box(c.x - 3, c.y - 3, 6, 6, INK)
	_box(c.x - 2, c.y - 2, 4, 4, color)
	var point := pilot.aim
	if not ident.is_empty():
		_box(c.x - 173, c.y - 11, 70, 22, AMBER)
		_text(c.x - 138, c.y, ident, 16, INK)
	if point.is_finite():
		var distance := _cam.global_position.distance_to(point)
		var reading := "%05.1f M" % distance if distance < cannon.max_range - 0.1 else "--- M"
		_box(c.x + 103, c.y - 11, 86, 22, SHADE)
		_text(c.x + 146, c.y, reading, 16, WHITE)
	_rail(c, ready)


func _rail(c: Vector2, ready: float) -> void:
	var color := AMBER
	var mode := ""
	if ready < 1.0 and not _quick:
		color = GRAY
		mode = "CYCLE"
	elif robot.pilot.rail and not robot.on_target:
		mode = "ALIGN"
	# Show the movement under way even while the rails are cycling.
	if robot.state == HunterKiller.State.STOMP:
		mode = robot.config.heavy_label
	elif robot.state == HunterKiller.State.CUT:
		mode = robot.config.melee_label
	elif robot.state == HunterKiller.State.PURSUIT:
		mode = "RAM" if robot.ground.charging(robot) else "BRACE"
	elif robot.flight and robot.flight.diving:
		mode = "DIVE"
	# Six gaps correspond to the physical windows along each rail.
	var filled := robot.gauge()
	_box(c.x - 44, c.y + 40, 88, 9, SHADE)
	for i: int in 6:
		var x := c.x - 41 + i * 14
		_box(x, c.y + 42, 12, 5, Color(GRAY, 0.4))
		_box(x, c.y + 42, 12.0 * clampf(filled * 6.0 - i, 0.0, 1.0), 5, color)
	if not mode.is_empty():
		_box(c.x - 51, c.y + 53, 102, 23, color)
		_text(c.x, c.y + 64, mode, 16, INK)
