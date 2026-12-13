class_name WhipController
extends RefCounted
## Screen-space stick (+Y down), handle angles in radians (+pitch up).
## One mailbox for edges between solver steps. Cooldown survives manual takeover.
enum Phase { READY, PREPARE, ACCELERATE, CROSSING, FOLLOW, RECOVER, MANUAL }

var cfg: WhipData
var phase: Phase = Phase.READY
var aim: Vector2
var stick: Vector2
var axis: Vector2
var directional: bool
var steering: bool
var manual: bool
var buffered: bool
var started: bool
var reversed: bool
var took_over: bool
var reversal_left: float
var attack_count: int
var grace: float
var _queued_axis: Vector2
var _next_side: float = -1.0
var _elapsed: float
var _driving: bool
var _origin: Vector2
var _sweep: Vector2
var _at_press: Vector2
var _target: Vector2
var _entry: float
var _entry_time: float
var _manual_motion: bool
var _last_stick: Vector2
var _last_extreme: Vector2
var _extreme_age: float
var _rest_from: Vector2
var _idle: float
var _repeat_armed: bool


func _init(data: WhipData) -> void:
	cfg = data
	aim = cfg.rest_aim_deg * (PI / 180.0)
	_rest_from = aim
	_elapsed = cfg.auto_lash_interval
	axis = Vector2.LEFT


func ready() -> bool:
	return _elapsed >= cfg.cycle() - 0.00001


func progress() -> float:
	return clampf(_elapsed / cfg.cycle(), 0.0, 1.0)


func damaging() -> bool:
	return phase == Phase.CROSSING or phase == Phase.FOLLOW or grace > 0.0


func cancel() -> void:
	cancel_trigger()
	steering = false
	stick = Vector2.ZERO
	_last_stick = Vector2.ZERO
	_last_extreme = Vector2.ZERO
	manual = false
	phase = Phase.READY


func cancel_trigger() -> void:
	buffered = false
	_repeat_armed = false
	grace = 0.0
	reversal_left = 0.0
	if _driving or manual:
		_rest()
	_driving = false
	phase = Phase.MANUAL if manual else Phase.READY


func request(direction: Vector2 = Vector2.ZERO) -> void:
	if buffered or cfg.cycle() - _elapsed > cfg.input_buffer_s + 0.00001:
		return
	buffered = true
	_queued_axis = direction.normalized() if direction.length() >= cfg.direction_threshold else Vector2.ZERO


func sample(held: bool, value: Vector2, half_view: Vector2, curve: float, pressed: bool, repeat: bool) -> void:
	stick = value if held else Vector2.ZERO
	if held != steering:
		steering = held
		if not held:
			if manual:
				_rest()
			manual = false
			_last_extreme = Vector2.ZERO
		elif not _driving:
			_enter_manual(cfg.steer_enter_s)
	if not repeat or held:
		_repeat_armed = false
	if pressed:
		request(stick)
		_repeat_armed = repeat and not held
	elif _repeat_armed and _elapsed >= cfg.auto_lash_interval - 0.00001:
		request()
	if held and not stick.is_zero_approx():
		var unit: Vector2 = stick.normalized()
		var limits := Vector2(cfg.max_yaw_deg, cfg.max_pitch_deg) * (PI / 180.0)
		var visible: Vector2 = (half_view * 0.90).min(limits)
		var r: float = minf(stick.length(), 1.0)
		var split: float = cfg.visible_steer_share
		var extent: Vector2 = visible * pow(r / split, curve) if r < split else visible.lerp(limits, (r - split) / (1.0 - split))
		_target = unit * extent * Vector2(1, -1)


func _start() -> void:
	buffered = false
	_driving = true
	started = true
	manual = false
	attack_count += 1
	_elapsed = 0.0
	grace = 0.0
	reversal_left = 0.0
	_last_extreme = Vector2.ZERO
	_at_press = stick
	_origin = aim
	directional = not _queued_axis.is_zero_approx()
	axis = _queued_axis if directional else Vector2(_next_side, 0)
	_next_side = -signf(axis.x) if absf(axis.x) > 0.1 else -_next_side
	var span: float = minf(cfg.lash_sweep_deg * 0.5, cfg.max_pitch_deg / maxf(absf(axis.y), 0.01))
	_sweep = axis * Vector2(1, -1) * deg_to_rad(span)


func _enter_manual(duration: float) -> void:
	manual = true
	_driving = false
	_manual_motion = false
	_entry = 0.0
	_entry_time = duration
	_target = aim
	_last_stick = Vector2.ZERO


func _rest() -> void:
	_idle = 0.0
	_rest_from = aim


func _play_sweep() -> void:
	var cross: float = cfg.cross_start()
	var follow: float = cfg.follow_start()
	if _elapsed < cfg.lash_prepare_s:
		phase = Phase.PREPARE
		aim = _origin.lerp(_sweep, smoothstep(0.0, cfg.lash_prepare_s, _elapsed))
	elif _elapsed < cross:
		phase = Phase.ACCELERATE
		var k: float = (_elapsed - cfg.lash_prepare_s) / cfg.lash_accelerate_s
		aim = _sweep * (1.0 - 0.45 * k * k)
	elif _elapsed < follow:
		phase = Phase.CROSSING
		aim = _sweep * lerpf(0.55, -1.0, (_elapsed - cross) / cfg.lash_cross_s)
	else:
		phase = Phase.FOLLOW
		aim = -_sweep
		if _elapsed >= follow + cfg.follow_through_s:
			_driving = false
			_rest()
			if steering:
				_enter_manual(cfg.steer_enter_s)
				_last_stick = stick


func _steer(dt: float, rate: float, extension: float, speed: float) -> void:
	phase = Phase.MANUAL
	_entry += dt
	_extreme_age += dt
	if stick.distance_to(_last_stick) > 0.012:
		_manual_motion = not stick.is_zero_approx()
		if not _manual_motion:
			_target = Vector2.ZERO
		_last_stick = stick
	if stick.length() >= cfg.reversal_min_stick:
		if _extreme_age <= cfg.reversal_window_s and extension >= cfg.reversal_min_extension and speed >= cfg.min_cut_speed \
				and _last_extreme.dot(stick.normalized()) <= cos(deg_to_rad(cfg.reversal_angle_deg)):
			reversed = true
			reversal_left = cfg.reversal_response_s
			grace = cfg.momentum_grace_s
		_last_extreme = stick.normalized()
		_extreme_age = 0.0
	# A fast flick may take longer than the grace period to traverse the screen.
	# Only deliberate input arms this travel, never the return after a lash.
	if _manual_motion:
		grace = cfg.momentum_grace_s
	var blend: float = smoothstep(0.0, _entry_time, _entry)
	aim = aim.move_toward(_target, rate * dt * blend)
	if aim.is_equal_approx(_target):
		_manual_motion = false


func step(dt: float, speed_scale: float, extension: float, speed: float) -> void:
	started = false
	reversed = false
	took_over = false
	grace = maxf(0.0, grace - dt)
	reversal_left = maxf(0.0, reversal_left - dt)
	if buffered and ready():
		_start()
	_elapsed += dt * speed_scale
	if _driving:
		_play_sweep()
		if _driving and steering and _elapsed >= cfg.cross_start() and stick.distance_to(_at_press) >= cfg.takeover_threshold:
			var destination: Vector2 = _target
			_enter_manual(cfg.takeover_blend_s)
			_target = destination if not stick.is_zero_approx() else Vector2.ZERO
			took_over = true
			grace = cfg.momentum_grace_s
	if manual:
		_steer(dt, deg_to_rad(cfg.swing_rate_deg) * speed_scale, extension, speed)
	elif not _driving:
		phase = Phase.READY if ready() else Phase.RECOVER
		_idle += dt
		var rest: Vector2 = cfg.rest_aim_deg * (PI / 180.0)
		aim = _rest_from.lerp(rest, smoothstep(cfg.ready_hold_s, cfg.ready_hold_s + cfg.relax_s, _idle))
