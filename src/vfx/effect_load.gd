class_name EffectLoad
## What a fight's effects may cost (docs/polish-plan.md C4). While frames come
## in time nothing here does anything. When several in a row are late, the
## things missed least are thinned out first, in this order: sparks and chips
## far away, then dust and smoke, then small brass. Everything is back about a
## second and a half after the frames are in time again. Blood is never cut.

enum Cut { NONE, FAR_SPARKS, SMOKE, BRASS }

## Late: the last frames took this much longer than their slot on average.
const LATE: float = 1.2
const FRAMES: float = 8.0
## Seconds between two cuts, and in time before one is taken back.
const DOWN: float = 0.15
const UP: float = 1.5
## Metres from which a spark is far.
const FAR: float = 9.0
## What's left of a thing that is cut.
const KEEP: float = 0.35
const SMOKE_KEEP: float = 0.5
## Small cases in the air or on the ground while brass is cut.
const FEW_CASES: int = 8

static var cut: Cut = Cut.NONE
## Captures, which draw slower than they play, turn this off.
static var on: bool = true
static var _average: float = 0.0
static var _late: float = 0.0
static var _fine: float = 0.0


## One real frame of `seconds` where `slot` was planned.
static func watch(seconds: float, slot: float) -> void:
	if not on or DisplayServer.get_name() == "headless":
		return
	step(seconds, slot)


static func step(seconds: float, slot: float) -> void:
	var s: float = minf(seconds, 0.1)
	_average = lerpf(_average, s / slot, 1.0 / FRAMES)
	if _average > LATE:
		_fine = 0.0
		_late += s
		if _late >= DOWN and cut < Cut.BRASS:
			cut = (cut + 1) as Cut
			_late = 0.0
	else:
		_late = 0.0
		_fine += s
		if _fine >= UP and cut > Cut.NONE:
			cut = (cut - 1) as Cut
			_fine = 0.0


static func reset() -> void:
	cut = Cut.NONE
	_average = 1.0
	_late = 0.0
	_fine = 0.0


## How many of `count` particles of this kind to throw, `far` metres away.
static func particles(kind: StringName, count: int, far: float) -> int:
	if cut == Cut.NONE:
		return count
	match kind:
		&"sparks", &"spall", &"splinters", &"glass":
			return ceili(count * KEEP) if far > FAR else count
		&"dust", &"chalk", &"smoke":
			return ceili(count * SMOKE_KEEP) if cut >= Cut.SMOKE else count
	return count


static func brass(live: int) -> bool:
	return cut < Cut.BRASS or live < FEW_CASES


## The share of its puffs a hot barrel sends up.
static func smoke() -> float:
	return SMOKE_KEEP if cut >= Cut.SMOKE else 1.0
