class_name HeatGuard
extends RefCounted
## Keeps minute 20 playing like minute 2 (polish plan C5). A phone that gets
## hot slows its chips down, so the same fight takes longer to draw. When the
## work per frame has crept up over minutes, or Android says it's throttling,
## this gives something up: one step at a time, never in a fight, in a fixed
## order from what's missed least. AdaptiveResolution owns it and feeds it.
##
## Only Android tells how warm it is (`thermal_status()`); elsewhere, and on a
## phone that doesn't answer, the creeping work alone decides.

enum Step { NONE, GLOW, SCALE, FOLIAGE }
const STEP_NAMES: Array[String] = ["none", "glow off", "one resolution step lower", "less foliage"]

## Seconds of measurements in one bucket, and the buckets that must all be high.
const BUCKET: float = 60.0
const CREEP_BUCKETS: int = 3
## High: this much over what the first minutes took...
const CREEP: float = 1.15
## ...and enough of the frame to matter.
const MATTERS: float = 0.7
## Seconds between two steps down, and a cool phone's wait for a step back up.
const STEP_GAP: float = 60.0
const COOL_FOR: float = 240.0

## PowerManager.THERMAL_STATUS_*.
const THERMAL_NAMES: Array[String] = ["none", "light", "moderate", "severe", "critical", "emergency", "shutdown"]
const THROTTLING: int = 2

var level: Step = Step.NONE

var _since: float = 1000.0
var _t: float = 0.0
var _sum: float = 0.0
var _n: int = 0
var _baseline: float = 0.0
var _high: int = 0
var _cool: float = 0.0

static var _power: Object
static var _asked: bool = false


## How hard Android is throttling: 0 (not) to 6 (about to shut down), see
## THERMAL_NAMES. -1 where nobody can say: another system, Android below 10,
## or a phone that doesn't report it. Main thread; cheap, but not per frame.
static func thermal_status() -> int:
	var pm: Object = _power_manager()
	if pm == null or not pm.call(&"has_java_method", &"getCurrentThermalStatus"):
		return -1
	var v: Variant = pm.call(&"getCurrentThermalStatus")
	return v if v is int else -1


## How close the phone is to severe throttling `seconds` from now: 1.0 is
## there, 0.5 is comfortable. NAN where it isn't known (Android below 11).
## Android refuses to answer more than about once a second.
static func thermal_headroom(seconds: int = 10) -> float:
	var pm: Object = _power_manager()
	if pm == null or not pm.call(&"has_java_method", &"getThermalHeadroom"):
		return NAN
	var v: Variant = pm.call(&"getThermalHeadroom", seconds)
	return v if v is float else NAN


static func thermal_name(status: int) -> String:
	return THERMAL_NAMES[status] if status >= 0 and status < THERMAL_NAMES.size() else "unknown"


static func _power_manager() -> Object:
	if _asked:
		return _power
	_asked = true
	if not Engine.has_singleton(&"AndroidRuntime"):
		return null
	var runtime: Object = Engine.get_singleton(&"AndroidRuntime")
	var context: Object = runtime.call(&"getApplicationContext")
	if context:
		_power = context.call(&"getSystemService", "power")
	return _power


## A new map: what its frames cost has to be learnt again. What was given up
## stays given up, the phone is as warm as it was.
func new_map() -> void:
	_forget()


## `load_ms`: the busier of CPU and GPU, at full resolution's price. `glow_on`:
## is there any glow to give up. Returns true when `level` changed.
func window(seconds: float, load_ms: float, budget_ms: float, fight: bool, glow_on: bool, status: int = -1) -> bool:
	_since += seconds
	_cool = _cool + seconds if status == 0 else 0.0
	_t += seconds
	_sum += load_ms
	_n += 1
	if _t >= BUCKET:
		var mean: float = _sum / _n
		_t = 0.0
		_sum = 0.0
		_n = 0
		if _baseline <= 0.0:
			_baseline = mean
		else:
			_baseline = minf(_baseline, mean)
			_high = _high + 1 if mean > _baseline * CREEP and mean > budget_ms * MATTERS else 0
	if fight or _since < STEP_GAP:
		return false
	if status >= THROTTLING or _high >= CREEP_BUCKETS:
		if level == Step.FOLIAGE:
			return false
		level = (level + 1) as Step
		if level == Step.GLOW and not glow_on:
			level = Step.SCALE
		_since = 0.0
		_forget()
		return true
	if level != Step.NONE and _cool >= COOL_FOR:
		level = (level - 1) as Step
		if level == Step.GLOW and not glow_on:
			level = Step.NONE
		_since = 0.0
		_cool = 0.0
		_forget()
		return true
	return false


func _forget() -> void:
	_t = 0.0
	_sum = 0.0
	_n = 0
	_baseline = 0.0
	_high = 0
