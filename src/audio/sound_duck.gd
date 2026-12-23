class_name SoundDuck
extends RefCounted
## One thing making room for another: drops by up to `push`ed dB, holds, and
## comes back. Real seconds, so slow motion doesn't stretch it.

var db: float = 0.0
var _want: float = 0.0
var _left: float = 0.0


## Down by `to_db` for `hold` seconds. A deeper duck under way keeps its depth.
func push(to_db: float, hold: float) -> void:
	_want = minf(_want, to_db) if _left > 0.0 else to_db
	_left = maxf(_left, hold)


## Returns true while it's moving or down.
func step(dt: float, attack: float, release: float) -> bool:
	_left = maxf(0.0, _left - dt)
	var target: float = _want if _left > 0.0 else 0.0
	var seconds: float = attack if target < db else release
	db = lerpf(db, target, 1.0 - exp(-3.0 * dt / maxf(seconds, 0.001)))
	if target == 0.0 and db > -0.05:
		db = 0.0
	return db < 0.0 or _left > 0.0


func clear() -> void:
	db = 0.0
	_want = 0.0
	_left = 0.0
