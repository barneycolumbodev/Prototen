class_name WhipFeedback
extends RefCounted
## Contacts remain individual. Sound, hit-stop and motors share one short
## impact window, independent of how many substeps ran this render frame.
var cfg: WhipData
var flash: float
var _swish: float
var _crack: float
var _scrape: float
var _window: float
var _grade: int
var _motor: Vector3
var _motor_left: float
var _strength: float


func _init(data: WhipData) -> void:
	cfg = data


func tick(real: float) -> void:
	_swish -= real
	_crack -= real
	_scrape -= real
	_window -= real
	_motor_left -= real
	flash = maxf(0.0, flash - real / cfg.crack_flash_s)


func pulse(v: Vector3) -> void:
	if v.x + v.y > _motor.x + _motor.y:
		_motor = v


func motion(c: WhipController, sim: WhipSimulation) -> void:
	if c.started:
		_swish = 0.30
		Sfx.play_ui(&"mw7_swish", -2.0, 0.08)
		pulse(cfg.rumble_lash)
	if c.reversed:
		Sfx.play_ui(&"mw7_stow", -14.0, 0.12)
		pulse(cfg.rumble_reverse)
	if not c.damaging():
		return
	if sim.speed > cfg.min_cut_speed and _swish <= 0.0:
		_swish = 0.22
		var voice: AudioStreamPlayer = Sfx.play_ui(&"mw7_swish", linear_to_db(clampf(sim.speed / 80.0, 0.12, 0.9)), 0.04)
		if voice:
			voice.pitch_scale *= lerpf(0.72, 1.14, minf(sim.speed / cfg.crack_speed, 1.0))
	if sim.speed >= cfg.crack_speed and _crack <= 0.0:
		_crack = 0.35
		Sfx.play_at(&"mw7_crack", sim.points[-1], -2.0, 0.05)
	if sim.scrape_speed >= cfg.min_cut_speed and _scrape <= 0.0:
		_scrape = 0.10
		var hard: bool = sim.scrape_speed > 26.0
		Fx._emit(&"sparks", sim.scrape, sim.normal, Color(1.0, 0.85, 0.6), 4 if hard else 1, 1.0)
		Sfx.play_at(&"mw7_scrape", sim.scrape, -7.0 if hard else -15.0, 0.18)
		if hard:
			pulse(cfg.rumble_surface)


func contact(at: Vector3, speed: float, precision: bool, metal: bool) -> void:
	if metal:
		Fx._emit(&"sparks", at, Vector3.UP, Color(1, 0.83, 0.58), 3, 0.8)
	if precision:
		flash = 1.0
		Fx._emit(&"sparks", at, Vector3.UP, cfg.filament_color, 3, 0.7)
	if _window > 0.0:
		return
	if _grade == 0:
		Sfx.play_at(&"mw7_scrape" if metal else &"mw7_cut", at, 1.0, 0.1)
	_grade = maxi(_grade, 3 if precision else (2 if speed > 26.0 else 1))
	pulse(cfg.rumble_crack if precision else cfg.rumble_cut)


func flush(part: ActivePart) -> void:
	if _grade > 0:
		TimeControl.hitstop(cfg.hitstop_s[_grade - 1], 0.25)
		_window = cfg.feedback_window_s
		_grade = 0
	if _motor.z > 0.0 and (_motor_left <= 0.0 or _motor.x + _motor.y >= _strength):
		part.rumble(_motor.x, _motor.y, _motor.z)
		_motor_left = _motor.z
		_strength = _motor.x + _motor.y
	_motor = Vector3.ZERO
