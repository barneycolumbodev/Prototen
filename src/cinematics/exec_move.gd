class_name ExecMove
extends RefCounted
## One execution (docs/design.md §5.10): when it fits, and the scene it plays.

## What it's built on.
enum Pillar { GUN, BLADE, PART, PLACE, BARE }

var id: StringName
var pillar: Pillar
var weight: float = 1.0
## (ExecContext) -> bool
var fits: Callable
## (ExecContext) -> void: writes the keys, the camera and the beats.
var build: Callable


static func make(p_id: StringName, p_pillar: Pillar, p_fits: Callable, p_build: Callable, p_weight: float = 1.0) -> ExecMove:
	var m: ExecMove = ExecMove.new()
	m.id = p_id
	m.pillar = p_pillar
	m.fits = p_fits
	m.build = p_build
	m.weight = p_weight
	return m
