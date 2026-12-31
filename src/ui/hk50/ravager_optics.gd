class_name RavagerOptics
extends HK09Optics
## The Ravager's own sight (docs/design.md §8.8l). No gun, so no gun sight: four
## claws round a dot that close on whoever's in reach. Under them the name of
## what RB would do with the man in its hand from here, and the rage in the
## wires. The keys along the bottom change with what its hands are full of. The
## ring of a great leap lies on the ground where it will land.

const RED := Color("ff5b37")
const REPORT_S := 1.7
const LENS_EVERY := 0.1

var beast: Ravager
var _ring: MeshInstance3D
var _ring_mat: StandardMaterial3D
var _through: Array[Vector3] = []
var _through_in := 0.0
var _near := 0.0
var _report := ""
var _report_left := 0.0
var _told := &""


func _ready() -> void:
	beast = robot as Ravager
	super()
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_ring_mat.albedo_color = Color(AMBER, 0.8)
	var mesh := TorusMesh.new()
	mesh.inner_radius = 0.93
	mesh.outer_radius = 1.0
	mesh.rings = 28
	mesh.ring_segments = 4
	_ring = MeshInstance3D.new()
	_ring.mesh = mesh
	_ring.material_override = _ring_mat
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.top_level = true
	_ring.hide()
	add_child(_ring)


func _process(delta: float) -> void:
	super(delta)
	if beast == null or _ring == null or not robot.pilot:
		return
	var to := beast.moves.landing
	_ring.visible = visible and to.is_finite() and beast.moves.doing == RavagerMoves.Doing.COIL
	if _ring.visible:
		var k := beast.moves.charge
		_ring.global_transform = Transform3D(Basis.from_scale(Vector3(1, 0.4, 1) * lerpf(1.5, beast.ravager.leap_blow.reach, k)), to + Vector3.UP * 0.06)
		_ring_mat.albedo_color = Color(AMBER.lerp(RED, k), 0.55 + 0.35 * k)
	var goal := 1.0 if beast.grip.hand == null and beast.moves._nearest(beast.ravager.jab.reach + 0.4, 34.0) else 0.0
	_near = move_toward(_near, goal, delta * 7.0)
	if beast.kills.busy():
		_told = beast.kills.last
	elif _told != &"":
		_report = RavagerKills.NAMES[_told]
		_report_left = REPORT_S
		_told = &""
	_report_left = maxf(0.0, _report_left - delta)
	_through_in -= delta
	if _through_in <= 0.0:
		_through_in = LENS_EVERY
		_look_through()


## A man it has hold of is out of the fight, but he's still warm.
func _refresh_signatures() -> void:
	for man: Enemy in [beast.grip.hand, beast.grip.tail]:
		if man and man.alive and man.body:
			if not _warm.has(man.body.material):
				man.body.material.set_shader_parameter(&"hk09_ir", true)
			_warm[man.body.material] = _age + 0.6
	super()


## Eight lenses do more than one: men behind walls, for a few seconds.
func _look_through() -> void:
	_through.clear()
	if beast.moves.lens_left <= 0.0:
		return
	for who: Node3D in beast.foes():
		var at := beast.heart(who)
		if at.is_finite() and at.distance_to(robot.global_position) < beast.ravager.lens_range and not beast.grip.has(who) and not who is TargetDummy:
			_through.append(at)


func _on_exit() -> String:
	return "BURNS OUT"


func _instruments() -> void:
	super()
	if not robot.pilot or not is_instance_valid(_cam):
		return
	for at: Vector3 in _through:
		if _cam.is_position_behind(at):
			continue
		var on := _cam.unproject_position(at) * _glass.size / Vector2(get_viewport().get_visible_rect().size)
		var h := clampf(620.0 / maxf(1.0, _cam.global_position.distance_to(at)), 13.0, 150.0)
		var w := h * 0.42
		var fade := minf(1.0, beast.moves.lens_left * 2.0)
		for side: int in [-1, 1]:
			for up: int in [-1, 1]:
				var tip := on + Vector2(side * w, up * h * 0.62)
				_glass.draw_polyline(PackedVector2Array([tip - Vector2(side * w * 0.45, 0), tip, tip - Vector2(0, up * h * 0.22)]), Color(RED, 0.9 * fade), 2.0)


func _controls(left: float, right: float, y: float, _air: bool) -> void:
	var m := beast.moves
	var o := beast.orders
	var keys: Array[Array] = []
	if beast.grip.hand:
		keys = [["RT", "PUNCH", RavagerMoves.FIRE, 0.0], ["LT", "CLUB", RavagerMoves.HEAVY, 0.0], ["RB", "THROW", RavagerMoves.GRAB, 0.0],
			["R3", "FINISH", RavagerMoves.KNIFE, 0.0], ["A", "LEAP", RavagerMoves.JUMP, 0.0], ["B", "SLAM" if m.airborne() else "DASH", RavagerMoves.DODGE, m.dash_wait],
			["X", "TAIL", RavagerMoves.TAIL, 0.0], ["Y", "ROAR", RavagerMoves.ROAR, 0.0]]
	elif m.airborne():
		keys = [["RT", "PUNCH", RavagerMoves.FIRE, 0.0], ["RB", "GRAB", RavagerMoves.GRAB, 0.0], ["A", "SUPERMAN", RavagerMoves.JUMP, 0.0],
			["B", "DROP", RavagerMoves.DODGE, 0.0], ["X", "TAIL", RavagerMoves.TAIL, 0.0]]
	else:
		keys = [["RT", "PUNCH", RavagerMoves.FIRE, 0.0], ["LT", "SLAM", RavagerMoves.HEAVY, 0.0], ["RB", "GRAB", RavagerMoves.GRAB, 0.0],
			["R3", "SWEEP", RavagerMoves.KNIFE, 0.0], ["A", "LEAP", RavagerMoves.JUMP, 0.0], ["B", "DASH", RavagerMoves.DODGE, m.dash_wait],
			["X", "TAIL", RavagerMoves.TAIL, 0.0], ["Y", "ROAR", RavagerMoves.ROAR, m.rage_wait if m.rage_left <= 0.0 else 0.0]]
	keys.append(["LB", "EXIT", &"active_use", 0.0])
	var width := minf(right - left, keys.size() * 164.0)
	var step := width / keys.size()
	var x := (left + right - width) * 0.5 + 12.0
	_box(x - 12.0, y - 27, width, 1, Color(GRAY, 0.46))
	for i: int in keys.size():
		var button: String = keys[i][0]
		var action: String = keys[i][1]
		var input: StringName = keys[i][2]
		var wait: float = keys[i][3]
		_key(x + step * i, y, button, action, o.held(input) >= 0.0, wait if wait > 0.25 else 0.0)


func _sight(c: Vector2) -> void:
	var pilot := robot.pilot
	var man := beast.grip.hand
	var ident := _classify(pilot.contact) if is_instance_valid(pilot.contact) else ""
	var color := AMBER if _near > 0.5 or man else WHITE
	if beast.moves.rage_left > 0.0:
		color = RED
	# Four claws, open or closed.
	var open := lerpf(23.0, 14.0, _near) + 13.0 * pilot.shock
	for side: int in [-1, 1]:
		for up: int in [-1, 1]:
			var way := Vector2(side, up * 0.82).normalized()
			var across := way.orthogonal()
			var tip := c + way * open
			var line := PackedVector2Array([tip + way * 15.0 + across * 5.0 * side * up, tip + way * 7.0 + across * 2.5 * side * up, tip])
			_glass.draw_polyline(line, SHADE, 5.0)
			_glass.draw_polyline(line, color, 2.5)
			if _hit > 0.0:
				var axis := Vector2(side, up)
				_glass.draw_line(c + axis * 5, c + axis * 12, Color(ALERT if _kill else WHITE, _hit), 3.0)
	_box(c.x - 3, c.y - 3, 6, 6, INK)
	_box(c.x - 2, c.y - 2, 4, 4, color)
	if not ident.is_empty() and pilot.aim.is_finite():
		_box(c.x + 62, c.y - 11, 62, 22, SHADE)
		_text(c.x + 93, c.y, "%04.1f M" % _cam.global_position.distance_to(pilot.aim), 15, WHITE)
	_wound(c, color)
	_rail(c, 1.0)


## How far whatever it's holding back is wound: a pair of arcs that close round the sight.
func _wound(c: Vector2, color: Color) -> void:
	var k := maxf(beast.moves.charge, beast.grip.over)
	if k <= 0.02:
		return
	for side: int in [-1, 1]:
		var mid := 0.0 if side > 0 else PI
		_glass.draw_arc(c, 46.0, mid - 1.25 * k, mid + 1.25 * k, 24, SHADE, 7.0)
		_glass.draw_arc(c, 46.0, mid - 1.25 * k, mid + 1.25 * k, 24, RED if k >= 1.0 else color, 4.0)


func _rail(c: Vector2, _ready: float) -> void:
	var m := beast.moves
	var raging := m.rage_left > 0.0
	var color := RED if raging else AMBER
	var mode := beast.grip.label()
	if mode.is_empty() and raging:
		mode = "RAMPAGE"
	elif mode.is_empty() and m.doing == RavagerMoves.Doing.CLIMB:
		mode = "CLIMB"
	if _report_left > 0.0:
		mode = _report
		color = RED
	var filled := robot.gauge()
	_box(c.x - 44, c.y + 60, 88, 9, SHADE)
	for i: int in 6:
		var x := c.x - 41 + i * 14
		_box(x, c.y + 62, 12, 5, Color(GRAY, 0.4))
		_box(x, c.y + 62, 12.0 * clampf(filled * 6.0 - i, 0.0, 1.0), 5, color if raging or filled >= 1.0 else GRAY)
	if not mode.is_empty():
		var wide := maxf(102.0, mode.length() * 12.0 + 22.0)
		_box(c.x - wide * 0.5, c.y + 74, wide, 23, color)
		_text(c.x, c.y + 85, mode, 16, INK)
