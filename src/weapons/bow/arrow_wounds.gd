class_name ArrowWounds
extends RefCounted
## What arrows left in a living man do to him (docs/design.md §4.19): he
## bleeds round them, they get in the way of his arms and legs, and one that
## went through a limb into the wall behind it keeps him there until he tears
## himself off it. Made by Enemy the first time one stands in him.

const LEGS: Array[StringName] = [&"l_thigh", &"l_shin", &"l_foot", &"r_thigh", &"r_shin", &"r_foot"]
const FEET: Array[StringName] = [&"l_shin", &"l_foot", &"r_shin", &"r_foot"]

var enemy: Enemy
var standing: Array[ArrowFlight.Arrow] = []
## Nailed to a wall: by which arrow, for how long, and where.
var nail: ArrowFlight.Arrow
var nail_left: float = 0.0
var nail_wall: Vector3
var nail_normal: Vector3
## A foot nailed to the ground.
var root_left: float = 0.0
var root_arrow: ArrowFlight.Arrow

var _from: Vector3
var _to: Vector3
var _slide: float = 1.0
var _thrash: float = 0.0
var _cry: float = 0.0


func _init(e: Enemy) -> void:
	enemy = e


## 1 unhurt; each one slows him.
func pace() -> float:
	if root_left > 0.0:
		return 0.0
	if standing.is_empty():
		return 1.0
	var k: float = 1.0
	for a: ArrowFlight.Arrow in standing:
		k -= a.bow.arrow_drag * (1.8 if a.zone in LEGS else 1.0)
	return maxf(k, 0.35)


func stood(a: ArrowFlight.Arrow, _hit: BallisticHit, power: float, dir: Vector3) -> void:
	standing.append(a)
	enemy.bleed_dps += a.head.bleed_dps * clampf(power, 0.3, 1.2)
	if a.head.grenade:
		# He knows what it is.
		enemy.on_dread(1.0, 0.3)
		enemy.speak(&"cower")
		return
	if a.head.winch_range > 0.0:
		return
	if a.zone in FEET and dir.y < -0.12 and _root(a, dir):
		return
	if enemy.can_be_melee_embedded() and enemy.is_on_floor() and power >= 0.5 and a.zone != &"head" and a.zone != &"neck":
		_nail(a, dir)


## The point of the arrow in the ground under his foot.
func _root(a: ArrowFlight.Arrow, dir: Vector3) -> bool:
	var space: PhysicsDirectSpaceState3D = enemy.get_world_3d().direct_space_state
	var wall: Dictionary = ArrowPin.find_wall(space, a.pos - dir * 0.3, dir, 1.2, [])
	if wall.is_empty():
		return false
	var up: Vector3 = wall["normal"]
	var ground: Vector3 = wall["position"]
	if up.y < 0.7:
		return false
	root_left = a.bow.root_time
	root_arrow = a
	a.pos = ground + dir * 0.08
	a.axis = dir
	a.host = null
	ArrowFlight.get_for(enemy)._attach(a, null)
	Sfx.play_at(&"arrow_wall", a.pos, 0.0, 0.08)
	enemy.vocal(&"enemy_pain", 2.0, 0.1)
	return true


func _nail(a: ArrowFlight.Arrow, dir: Vector3) -> bool:
	if a.head.pin_power <= 0.0 or a.head.carry_range <= 0.0:
		return false
	var space: PhysicsDirectSpaceState3D = enemy.get_world_3d().direct_space_state
	var part: HitboxPart = a.part
	var at: Vector3 = part.global_position
	var wall: Dictionary = ArrowPin.find_wall(space, at, dir, a.bow.nail_reach, [])
	if wall.is_empty():
		return false
	var face: Vector3 = wall["normal"]
	if absf(face.y) > 0.5:
		return false
	nail = a
	nail_left = a.bow.nail_time
	nail_wall = wall["position"]
	nail_normal = face
	var back: float = ArrowPin.BACK.get(a.zone, ArrowPin.LIMB_BACK) + 0.02
	var shift: Vector3 = nail_wall + nail_normal * back - at
	shift.y = 0.0
	_from = enemy.global_position
	_to = _from + shift
	_slide = 0.0
	enemy.nail_down(a.shooter if is_instance_valid(a.shooter) else null)
	a.axis = dir
	a.pos = nail_wall + dir * 0.1
	a.host = null
	ArrowFlight.get_for(enemy)._attach(a, null)
	a.thrum = 1.0
	Sfx.play_at(&"arrow_pin", nail_wall, 2.0, 0.06)
	if Gore.is_on():
		Gore.splat(nail_wall + nail_normal * 0.015, nail_normal, 0.5)
		Gore.spray(nail_wall + nail_normal * 0.08, nail_normal, 1.1, 8)
	var p: Player = a.shooter as Player if is_instance_valid(a.shooter) else null
	if p:
		TimeControl.hitstop(a.bow.hitstop_pin * 0.7, 0.15)
		p.add_shake(a.bow.shake_pin * 0.6)
		Rumble.pulse(a.bow.rumble_pin * Vector3(0.8, 0.8, 1.0), Rumble.Rank.HIT)
	if enemy.squad:
		enemy.squad.on_pinned(enemy, nail_wall + nail_normal * 0.3, a.bow)
	return true


## A frame on the wall: pulling at it, screaming, bleeding.
func frame(delta: float) -> void:
	if _slide < 1.0:
		_slide = minf(1.0, _slide + delta / 0.07)
		enemy.global_position = _from.lerp(_to, _slide)
	_thrash -= delta
	if _thrash <= 0.0:
		_thrash = randf_range(0.1, 0.24)
		enemy.body.flinch(Vector3(randf_range(-1, 1), randf_range(-0.3, 0.5), randf_range(-1, 1)).normalized(),
				randf_range(1.2, 2.6), randf() < 0.35)
	_cry -= delta
	if _cry <= 0.0:
		_cry = randf_range(0.9, 1.6)
		enemy.vocal(&"death_scream" if randf() < 0.4 else &"enemy_pain", 1.0, 0.12)
	enemy.body.set_motion(Vector3.ZERO)
	nail_left -= delta
	if nail_left <= 0.0:
		_tear_free()


## He pulls himself off it. It costs him, and he's done fighting for now.
func _tear_free() -> void:
	var a: ArrowFlight.Arrow = nail
	var hurt: float = a.bow.nail_free_damage
	Sfx.play_at(&"arrow_rip", nail_wall, 0.0, 0.08)
	Gore.spray(nail_wall + nail_normal * 0.12, nail_normal, 1.2, 10)
	free_nail()
	enemy.arrow_gone(a)
	a.enemy = null
	enemy.tore_free(hurt)


## Off the wall, whatever did it. The arrow stays in the wall.
func free_nail() -> void:
	if nail == null:
		return
	nail = null
	enemy.nail_up()


func step(delta: float) -> void:
	if root_left > 0.0:
		root_left -= delta
		if root_left <= 0.0 and root_arrow:
			Sfx.play_at(&"arrow_rip", root_arrow.pos, -3.0, 0.08)
			var a: ArrowFlight.Arrow = root_arrow
			root_arrow = null
			enemy.arrow_gone(a)
			a.enemy = null


func gone(a: ArrowFlight.Arrow) -> void:
	standing.erase(a)
	if a == nail:
		free_nail()
	if a == root_arrow:
		root_arrow = null
		root_left = 0.0


## Dead on the wall: what's left of him hangs there.
func on_death() -> void:
	root_left = 0.0
	if nail == null:
		return
	var a: ArrowFlight.Arrow = nail
	nail = null
	var flight: ArrowFlight = ArrowFlight.get_for(enemy)
	var pin: ArrowPin = ArrowPin.new()
	flight.add_child(pin)
	if pin.begin_nailed(flight, a, enemy, a.zone, nail_wall, nail_normal, a.axis):
		a.pin = pin
		flight.last_pin = pin
	else:
		pin.queue_free()
