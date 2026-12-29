class_name FramePacer
extends RefCounted
## Picks the frame rate the phone can hold evenly (polish plan C3): a steady
## 40 or 30 reads better than a 50 that stumbles. AdaptiveResolution owns it
## and feeds it one window of measurements at a time.
##
## Down only when fewer pixels can't help any more: the resolution is at its
## floor, or the GPU isn't what's late. Up only when the heaviest work seen
## lately would fit the faster rate with room to spare, outside a fight, after
## a wait that doubles each time the faster rate didn't last.

## Fallback rates, fastest first. 40 needs a screen it divides (120 Hz).
const RATES: Array[int] = [60, 40, 30]
## A window is late when its average frame runs this far over the slot.
const LATE: float = 1.06
## Late windows (of AdaptiveResolution.WINDOW) in a row before slowing down.
const LATE_WINDOWS: int = 5
## Seconds between two changes: in a fight, and outside one.
const FIGHT_GAP: float = 60.0
const CALM_GAP: float = 12.0
## The first wait before trying the faster rate again, and the longest.
const RETRY: float = 60.0
const RETRY_MAX: float = 900.0
## The heaviest work may fill this much of the faster slot.
const FITS: float = 0.8
## How fast the memory of heavy work fades (share left after a minute).
const FADE: float = 0.85

## The player's own cap.
var limit: int = 60
## The rate in force: `limit`, or slower.
var rate: int = 60
## The screen's refresh rate (0: unknown, taken as the phone's 120).
var refresh: float = 0.0

var _late: int = 0
var _since: float = 1000.0
var _retry: float = RETRY
## Milliseconds a frame's work took in the heaviest recent window.
var _heaviest: float = 0.0


func reset(p_limit: int) -> void:
	limit = p_limit
	rate = p_limit
	_late = 0
	_since = 1000.0
	_retry = RETRY
	_heaviest = 0.0


## One window: `seconds` long, the average frame, the busier of CPU and GPU
## (`work_ms`, 0: not known), whether fewer pixels could still help, and
## whether there's a fight on. Returns true when `rate` changed.
func window(seconds: float, frame_ms: float, work_ms: float, pixels_help: bool, fight: bool) -> bool:
	_since += seconds
	_heaviest = maxf(_heaviest * pow(FADE, seconds / 60.0), work_ms)
	var slot: float = 1000.0 / rate
	_late = _late + 1 if frame_ms > slot * LATE and not pixels_help else 0
	if _late >= LATE_WINDOWS:
		var slower: int = _slower(frame_ms)
		if slower != rate and _since >= (FIGHT_GAP if fight else CALM_GAP):
			# Back down soon after going up: that rate wasn't there yet.
			_retry = minf(_retry * 2.0, RETRY_MAX) if _since < _retry * 2.0 else RETRY
			return _change(slower)
		return false
	if rate < limit and not fight and _since >= _retry and work_ms > 0.0:
		var faster: int = _faster()
		if _heaviest <= 1000.0 / faster * FITS:
			return _change(faster)
	return false


func _change(to: int) -> bool:
	rate = to
	_since = 0.0
	_late = 0
	return true


## The fastest rate below this one that `frame_ms` of frame fits in.
func _slower(frame_ms: float) -> int:
	var out: int = rate
	for r: int in RATES:
		if r >= rate or not _even(r):
			continue
		out = r
		if frame_ms <= 1000.0 / r:
			break
	return out


func _faster() -> int:
	var out: int = limit
	for r: int in RATES:
		if r > rate and r <= limit and _even(r):
			out = r
	return out


## Does every frame at `r` last a whole number of the screen's refreshes?
func _even(r: int) -> bool:
	var hz: float = refresh if refresh > 1.0 else 120.0
	var n: float = hz / r
	return absf(n - roundf(n)) < 0.04
