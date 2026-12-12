class_name VectorThrusters
extends PulsePart

var cfg: VectorThrustersData
var _graze_left: float = 0.0
var _flash: BurnFlash


class BurnFlash:
	extends Control
	var amount: float = 0.0
	var axis: Vector2

	func _draw() -> void:
		var mid: Vector2 = get_viewport_rect().size * 0.5
		var origin: Vector2 = mid - axis * mid * 0.4
		for i: int in 44:
			var ray: Vector2 = Vector2.RIGHT.rotated(TAU * i / 44.0)
			var edge: Vector2 = mid + ray * mid * 1.22
			var power: float = clampf(0.54 + ray.dot(axis) * 0.47, 0.1, 1.0)
			var start: Vector2 = edge.lerp(origin, amount * (0.18 + 0.06 * (i % 5)) * power)
			draw_line(start, edge, Color(0.55, 0.96, 1, amount * power * 0.62), 1.5)


func _ready() -> void:
	super._ready()
	cfg = data as VectorThrustersData
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = 3
	add_child(layer)
	_flash = BurnFlash.new()
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.hide()
	layer.add_child(_flash)


func regen_scale() -> float:
	return body.stat(&"agility") if body else 1.0


func offline_reason() -> String:
	var why: String = super.offline_reason()
	if why != "" or not body or not cfg:
		return why
	if body.power_j < cfg.energy_j:
		return "low reserve"
	return "overheated" if body.overheated() else ""


func _on_start() -> void:
	super._on_start()
	var stick: Vector2 = Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back", player.movement.move_inner_deadzone)
	var axis: Vector2 = stick.normalized() if stick.length_squared() > 0.001 else Vector2.UP
	var dir: Vector3 = player.global_basis * Vector3(axis.x, 0, axis.y)
	var v: Vector3 = dir * cfg.dash_speed * clampf(sqrt(105.0 / maxf(body.load_kg(), 1.0)), 0.9, 1.08)
	if not player.is_on_floor():
		v.y = cfg.lift
	player.start_vector_dash(v, cfg.dash_time)
	body.power_j -= cfg.energy_j
	body.heat_j = minf(body.heat_j + cfg.heat_j, body.stat(&"heat_capacity_j"))
	_graze_left = cfg.graze_s
	if _graze_left > 0.0 and not player.hit_interceptors.has(_graze):
		player.hit_interceptors.append(_graze)
	_flash.axis = axis
	_flash.amount = 1.0
	_flash.show()
	player.fov_punch_deg = cfg.fov_punch_deg
	Sfx.play_ui(&"vj4_burn", -1.0, 0.04)
	rumble(0.27, 0.11, 0.09)


func _graze(_hit: BallisticHit, amount: float) -> float:
	return 0.0 if _graze_left > 0.0 else amount


func _on_active(_delta: float) -> void:
	if not player.is_dashing():
		stop()


func _process(delta: float) -> void:
	super._process(delta)
	var dt: float = TimeControl.real_delta(delta)
	if _graze_left > 0.0:
		_graze_left -= dt
		if _graze_left <= 0.0:
			player.hit_interceptors.erase(_graze)
	if _flash.amount > 0.0:
		_flash.amount = maxf(0.0, _flash.amount - dt * 6.5)
		player.fov_punch_deg = cfg.fov_punch_deg * _flash.amount
		_flash.visible = _flash.amount > 0.0
		_flash.queue_redraw()


func interrupt() -> void:
	if is_instance_valid(player):
		if is_running():
			player.cancel_vector_dash()
		player.hit_interceptors.erase(_graze)
		if _flash and _flash.amount > 0.0:
			player.fov_punch_deg = 0.0
			_flash.amount = 0.0
			_flash.hide()
	_graze_left = 0.0
	super.interrupt()


func _exit_tree() -> void:
	interrupt()
	super._exit_tree()
