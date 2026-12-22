extends Node
## The one place that runs the controller's motors (docs/design.md §5.3b).
## Autoloaded as Rumble.
##
## The engine keeps a single command per controller, so a footstep used to
## cut off an explosion. Events are mixed here instead: each keeps its own
## strength and length, the strongest wins on each motor, and events of
## another rank add a little on top. Runs in real time, so slow motion
## doesn't stretch or drop a pulse. Silent while the game is paused.

enum Rank { STEP, GEAR, GUN, HIT, HURT }

const CONFIG: RumbleConfig = preload("res://data/input/rumble.tres")


class Pulse:
	var weak: float
	var strong: float
	var from_ms: int
	var until_ms: int
	var rank: int


var _pulses: Array[Pulse] = []
var _flush_queued: bool = false
var _paused: bool = false
## What the motors were last told (weak, strong), before the Vibration setting.
var output: Vector2 = Vector2.ZERO
var _output_until: int = 0
## Commands sent, for tests: a steady hum is one command, not one a frame.
var commands: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().scene_changed.connect(stop)
	Settings.changed.connect(_on_settings_changed)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		stop()


## One event: `r` is (weak motor, strong motor, seconds), as the weapon and
## part data keep it.
func pulse(r: Vector3, rank: Rank = Rank.GEAR) -> void:
	if not get_tree().paused:
		_add(r, rank, 0)


## A pattern from the library, `gain` times as strong.
func play(pattern: StringName, gain: float = 1.0) -> void:
	if not get_tree().paused:
		_add_pattern(pattern, gain)


## The Vibration option's sample: also felt in the paused menu.
func preview(pattern: StringName = &"heavy_thud") -> void:
	stop()
	_add_pattern(pattern, 1.0)


func stop() -> void:
	_pulses.clear()
	if output != Vector2.ZERO:
		output = Vector2.ZERO
		for pad: int in Input.get_connected_joypads():
			Input.stop_joy_vibration(pad)


func _add_pattern(pattern: StringName, gain: float) -> void:
	var p: RumblePattern = CONFIG.patterns.get(pattern)
	if p == null:
		push_warning("Rumble: no pattern %s" % pattern)
		return
	var wait: int = 0
	for step: Vector3 in p.steps:
		_add(Vector3(step.x * gain, step.y * gain, step.z), p.rank, wait)
		wait += int(step.z * 1000.0)


func _add(r: Vector3, rank: int, wait_ms: int) -> void:
	if r.z <= 0.0 or (r.x <= 0.0 and r.y <= 0.0):
		return
	var p := Pulse.new()
	p.weak = clampf(r.x, 0.0, 1.0)
	p.strong = clampf(r.y, 0.0, 1.0)
	p.from_ms = Time.get_ticks_msec() + wait_ms
	p.until_ms = p.from_ms + int(r.z * 1000.0)
	p.rank = rank
	_pulses.append(p)
	if _pulses.size() > CONFIG.max_events:
		_drop_least()
	# Several events of one shot land in the same frame: one command for all.
	if not _flush_queued:
		_flush_queued = true
		_flush.call_deferred()


func _drop_least() -> void:
	var least: Pulse = _pulses[0]
	for p: Pulse in _pulses:
		if p.rank < least.rank or (p.rank == least.rank and p.weak + p.strong < least.weak + least.strong):
			least = p
	_pulses.erase(least)


func _process(_delta: float) -> void:
	var paused: bool = get_tree().paused
	if paused and not _paused:
		stop()
	_paused = paused
	if not _pulses.is_empty() or output != Vector2.ZERO:
		_flush()


func _on_settings_changed() -> void:
	_output_until = 0
	if output != Vector2.ZERO:
		_flush()


## The motors' strength from the events running at `now` (ms): x weak, y strong.
func mix(now: int) -> Vector2:
	var best := PackedVector2Array()
	best.resize(Rank.size())
	for p: Pulse in _pulses:
		if p.from_ms <= now and now < p.until_ms:
			best[p.rank] = best[p.rank].max(Vector2(p.weak, p.strong))
	var top := Vector2.ZERO
	var sum := Vector2.ZERO
	for v: Vector2 in best:
		top = top.max(v)
		sum += v
	return (top + (sum - top) * CONFIG.stack_share).min(Vector2.ONE)


func _flush() -> void:
	_flush_queued = false
	var now: int = Time.get_ticks_msec()
	_pulses = _pulses.filter(func(p: Pulse) -> bool: return p.until_ms > now)
	var want: Vector2 = mix(now)
	# If a frame hitches, the motors still stop when the last event is over.
	var until: int = now
	for p: Pulse in _pulses:
		if p.from_ms <= now:
			until = maxi(until, p.until_ms)
	if want == Vector2.ZERO:
		if output != Vector2.ZERO:
			output = Vector2.ZERO
			_send(Vector2.ZERO, 0.0)
		return
	var step: Vector2 = (want - output).abs()
	if maxf(step.x, step.y) < CONFIG.min_change and until <= _output_until:
		return
	output = want
	_output_until = until
	_send(want, (until - now) * 0.001)


func _send(level: Vector2, seconds: float) -> void:
	commands += 1
	var k: float = Settings.vibration_scale()
	for pad: int in Input.get_connected_joypads():
		if level * k == Vector2.ZERO:
			Input.stop_joy_vibration(pad)
		else:
			Input.start_joy_vibration(pad, level.x * k, level.y * k, seconds)
