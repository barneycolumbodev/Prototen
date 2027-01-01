class_name ExecutionerOptics
extends HK09Optics
## The hooded HK-09's sight (docs/design.md §8.8j). From the hip, the scanner's
## jaws and the rack, forty blades. With the arm up at the lens the gun's own
## dot is the sight and nothing else is drawn over it.

var exec: Executioner


func _ready() -> void:
	exec = robot as Executioner
	super()


func _controls(left: float, right: float, y: float, _air: bool) -> void:
	var p := robot.pilot as ExecutionerPilot
	var rushing := robot.state == HunterKiller.State.PURSUIT
	var count := 8
	var width := minf(right - left, count * 168.0)
	var step := width / count
	var x := (left + right - width) * 0.5 + 12.0
	_box(x - 12.0, y - 27, width, 1, Color(GRAY, 0.46))
	_key(x, y, "RT", robot.config.gun_label, p.rail and robot._cooldown <= 0.0, robot._cooldown)
	_key(x + step, y, "LT", "SIGHTS", p.sighting)
	_key(x + step * 2, y, "R3", "PUNCH", exec.punching())
	_key(x + step * 3, y, "A", "STEP", exec.stepping(), 0.0 if exec.step_ready() > 0.99 else exec._step_wait)
	_key(x + step * 4, y, "RB", robot.config.melee_label, robot.state == HunterKiller.State.CUT)
	_key(x + step * 5, y, "B", robot.config.heavy_label, robot.state == HunterKiller.State.STOMP, robot.ground.stomp_left)
	_key(x + step * 6, y, "L3", "BRAKE" if rushing else "RAM", rushing)
	_key(x + step * 7, y, "LB", "EXIT", false)


func _sight(c: Vector2) -> void:
	var p := robot.pilot as ExecutionerPilot
	if p.sights < 0.35:
		super(c)
		return
	# Only what he can't get off the gun: that it hit, and that it killed.
	if _hit > 0.0:
		for side: int in [-1, 1]:
			for vertical: int in [-1, 1]:
				var axis := Vector2(side, vertical)
				_glass.draw_line(c + axis * 9, c + axis * 18, Color(ALERT if _kill else WHITE, _hit), 3.0)


## The blades left, in fours.
func _rail(c: Vector2, _ready_share: float) -> void:
	var dry := robot._cooldown > 0.0
	var left := exec.gauge()
	var color := ALERT if dry or left < 0.21 else AMBER
	var mode := ""
	if dry:
		mode = "FEED"
	if robot.state == HunterKiller.State.STOMP:
		mode = robot.config.heavy_label
	elif robot.state == HunterKiller.State.CUT:
		mode = robot.config.melee_label
	elif robot.state == HunterKiller.State.PURSUIT:
		mode = "RAM" if robot.ground.charging(robot) else "RUN"
	_box(c.x - 62, c.y + 40, 124, 11, SHADE)
	for i: int in 10:
		var x := c.x - 60 + i * 12
		_box(x, c.y + 42, 10, 7, Color(GRAY, 0.3))
		_box(x, c.y + 42, 10.0 * clampf(left * 10.0 - i, 0.0, 1.0), 7, color)
	if not mode.is_empty():
		_box(c.x - 51, c.y + 55, 102, 23, color)
		_text(c.x, c.y + 66, mode, 16, INK)
