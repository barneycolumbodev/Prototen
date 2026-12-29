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


## Bias within a pool only. A profile can favour a particular use of a
## weapon without losing access to the other builds' gun techniques.
func weight_for(c: ExecContext) -> float:
	match id:
		&"magnum_draw", &"smg_slide", &"rifle_vault", &"heel_arc":
			return weight * (1.6 if c.profile == ExecContext.Profile.LIGHT else 1.0)
		&"rifle_charge", &"shotgun_yoke", &"axe_crook", &"prone_hoist":
			return weight * (1.6 if c.profile == ExecContext.Profile.HEAVY else 1.0)
		&"neck_snap", &"fist_cave", &"ear_box":
			return weight * (1.7 if c.state == Enemy.State.COWER else 1.0)
		&"knee_skull", &"front_lock":
			return weight * (1.7 if c.state == Enemy.State.GUT else 1.0)
		&"german_suplex":
			return weight * (1.4 if c.state == Enemy.State.SURRENDER else 1.0)
	return weight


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
