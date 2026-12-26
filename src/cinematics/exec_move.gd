class_name ExecMove
extends RefCounted
## One execution (docs/design.md §5.10): when it fits, and the scene it plays.

## What it's built on.
enum Pillar { GUN, BLADE, PART, PLACE, BARE }

var id: StringName
var pillar: Pillar
## Hardware needed in any installed slot. Also used to dress the preview.
var part_id: StringName = &""
var weight: float = 1.0
## (ExecContext) -> bool
var fits: Callable
## (ExecContext) -> void: writes the keys, the camera and the beats.
var build: Callable


func matches(c: ExecContext) -> bool:
	return fits.call(c)


static func make(p_id: StringName, p_pillar: Pillar, p_fits: Callable, p_build: Callable, p_weight: float = 1.0) -> ExecMove:
	var m: ExecMove = ExecMove.new()
	m.id = p_id
	m.pillar = p_pillar
	m.fits = p_fits
	m.build = p_build
	m.weight = p_weight
	return m


## A combo is a single entry in the part pool. Selection and cooldown have
## no bearing on the choreography. No augment is activated to play it.
static func combo(p_id: StringName, part: StringName, weapon_and_position: Callable, p_build: Callable,
		p_weight: float = 1.0) -> ExecMove:
	var eligible: Callable = func(c: ExecContext) -> bool:
		return c.has_part(part) and weapon_and_position.call(c)
	var m: ExecMove = make(p_id, Pillar.PART, eligible, p_build, p_weight)
	m.part_id = part
	return m
