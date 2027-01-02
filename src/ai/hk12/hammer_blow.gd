class_name HammerBlow
extends RefCounted
## One swing of a piloted HK-12's hammer, from the press to the end of the
## recovery (docs/design.md §8.8k): who it's for, how the hull comes round to
## him and how far the chassis steps into it. The machine throws it away the
## moment the swing ends, however it ends, so nothing of it can land later.
##
## It picks one man at the press and never another. It turns the hull, never the
## sight. At `lunge_commit` the bearing and what's left of the step are fixed:
## from there he can still get out of the way.

const SOLID := HunterKiller.COVER | Ballistics.LAYER_CLIP
## The chassis' own shape, off the ground so that a kerb isn't a wall.
const KERB := 0.34
const SKIN := 0.03

var robot: HeavyDestroyer
var cfg: HeavyConfig
var slam := false
## Seconds to the blow, and since the press: the clip's own clock. Everything
## in the swing happens as this passes it.
var windup := 0.0
var clock := 0.0
## Who it's for. He can be freed under it: ask `aimed()`.
var target: Enemy
## Why it stopped following him (&"": it hasn't).
var released := &""
var committed := false
## Metres it set out to go, went, and may still go.
var intended := 0.0
var travelled := 0.0
var due := 0.0
## Everybody it has hit, by instance, and what's been heard and felt of it.
var struck: Dictionary[int, bool] = {}
var _told: Dictionary[StringName, bool] = {}
var _before := 0.0
var _assist := 0.0
## Metres a second of last tick's step, and of whatever it has to brake from.
var _pace := 0.0
var _carry := 0.0
var _spent := 0.0
var _planned := 0.0
var _was := Vector3.ZERO
var _ahead := Vector3.BACK
var _body := PhysicsShapeQueryParameters3D.new()
var _floor := PhysicsRayQueryParameters3D.new()

static var _hull: CapsuleShape3D


func _init(machine: HeavyDestroyer, overhead: bool) -> void:
	robot = machine
	cfg = machine.heavy
	slam = overhead
	windup = machine.ground.cfg.stomp_windup if overhead else cfg.windup
	if _hull == null:
		_hull = CapsuleShape3D.new()
		_hull.radius = machine.hull.x - SKIN
		_hull.height = machine.hull.y - KERB - 0.06
	_body.shape = _hull
	_body.collision_mask = machine.collision_mask
	_body.exclude = [machine.get_rid()]
	_floor.collision_mask = SOLID
	_ahead = machine.global_basis.z
	_was = machine.global_position
	# It doesn't stop dead: what it was doing already goes into the step.
	_carry = clampf(machine.velocity.slide(Vector3.UP).dot(_ahead), 0.0, cfg.lunge_speed)
	target = _choose()


# ------------------------------------------------------------------ the clock

## Has the swing just gone past `at` seconds?
func passed(at: float) -> bool:
	return _before < at and clock >= at


## True the first time anybody asks.
func once(what: StringName) -> bool:
	if _told.has(what):
		return false
	_told[what] = true
	return true


func aimed() -> bool:
	return is_instance_valid(target) and released == &""


# ------------------------------------------------------------------ one man

func _choose() -> Enemy:
	var seen := robot.pilot.contact as Enemy
	if seen and _fair(seen):
		return seen
	var best: Enemy
	var score := Vector3.INF
	for n: Node in robot.get_tree().get_nodes_in_group(&"enemies"):
		var man := n as Enemy
		if man == null:
			continue
		var way := _to(man)
		var off := rad_to_deg(robot.pilot.direction.angle_to(way.normalized()))
		if off > cfg.track_cone_deg or not _fair(man):
			continue
		var mine := Vector3(snappedf(off, 0.5), way.length(), 0.0)
		if best == null or mine < score or (mine == score and man.get_instance_id() < best.get_instance_id()):
			best = man
			score = mine
	return best


func reach() -> float:
	return cfg.lunge_reach.y if slam else cfg.lunge_reach.x


## Flat, from the chassis to where he is. Off his feet, that's his own weight.
func _to(man: Enemy) -> Vector3:
	var at := man.body.mass_centre() if man.tumble.is_loose() else man.global_position
	return (at - robot.global_position).slide(Vector3.UP)


## Somebody it can go for: on his own two feet or down, and nobody else's.
## Bosses, dogs and machines are hit like before, if they're in the way.
static func there(man: Enemy) -> bool:
	return is_instance_valid(man) and man.alive and man.boss == null and not man.in_scene and not man.held \
			and not man.clinched and not man.engulfed and not man.melee_embedded


func _fair(man: Enemy) -> bool:
	if not there(man) or man.tumble.phase == Tumble.Phase.FLY:
		return false
	var way := _to(man)
	var tall := robot.ground.cfg.stomp_height if slam else 1.35
	if way.length() > reach() or absf(man.global_position.y - robot.global_position.y) > tall:
		return false
	if robot.global_basis.z.angle_to(way) > robot.config.pilot_turn_rate * windup * cfg.lunge_commit:
		return false
	# A sweep goes over anybody who's down.
	if not slam and _low(man):
		return false
	return _sees(man) and _footing(way.normalized(), _gap_to(man))


func _low(man: Enemy) -> bool:
	return man.body.chest_position().y - robot.global_position.y < HammerContact.LOW


func _sees(man: Enemy) -> bool:
	return robot.clear_path(robot.chest_position(), man.body.chest_position())


## How far it has to step to have him where it wants him.
func _gap_to(man: Enemy) -> float:
	return clampf(_to(man).length() - cfg.lunge_gap, 0.0, cfg.lunge_step)


## Floor under it all the way.
func _footing(way: Vector3, far: float) -> bool:
	var at := 0.5
	while at < far:
		if not _ground(way * at):
			return false
		at += 0.5
	return far <= 0.0 or _ground(way * (far + robot.hull.x))


func _ground(off: Vector3) -> bool:
	_floor.from = robot.global_position + off + Vector3.UP * 0.6
	_floor.to = robot.global_position + off + Vector3.DOWN * cfg.lunge_drop
	return not robot.get_world_3d().direct_space_state.intersect_ray(_floor).is_empty()


## What made it give him up, if anything has.
func _lost() -> StringName:
	if not is_instance_valid(target) or not there(target):
		return &"gone"
	if not slam and _low(target):
		return &"went down"
	var way := _to(target)
	var facing := robot.pilot.direction
	if rad_to_deg(facing.angle_to(way.normalized())) > cfg.track_lose_deg:
		return &"looked away"
	if robot.pilot.move.dot(facing) < -0.3:
		return &"pulled back"
	if way.length() > reach() - _spent + cfg.track_slack:
		return &"out of reach"
	return &"" if _sees(target) else &"behind cover"


# ------------------------------------------------------------------ the hull

## The way the hull turns to face while the pilot faces `dir`.
func steer(dir: Vector3, delta: float) -> float:
	if committed:
		return robot.rotation.y
	if clock >= windup * cfg.lunge_commit:
		_commit()
		return robot.rotation.y
	if target and released == &"":
		released = _lost()
		if released != &"":
			_carry = _pace
	var own := atan2(dir.x, dir.z)
	var want := 0.0
	if aimed():
		var way := _to(target)
		var most := deg_to_rad(cfg.track_limit_deg)
		want = clampf(wrapf(atan2(way.x, way.z) - own, -PI, PI), -most, most)
	_assist = move_toward(_assist, want, deg_to_rad(cfg.track_rate_deg) * delta)
	return own + _assist


func turn_rate() -> float:
	return 0.0 if committed else robot.config.pilot_turn_rate


func _commit() -> void:
	committed = true
	due = _wanted()
	_ahead = robot.global_basis.z


# ------------------------------------------------------------------ the step

## Metres it would still like to go.
func _wanted() -> float:
	var left := cfg.lunge_step - _spent
	if aimed():
		return minf(_gap_to(target), left)
	if target or released != &"":
		return 0.0
	# Nobody there. Held forward, it still walks into it a little.
	return clampf(cfg.lunge_free * clampf(robot.pilot.move.dot(_ahead), 0.0, 1.0) - travelled, 0.0, left)


func _share(at: float) -> float:
	return smoothstep(cfg.lunge_window.x, cfg.lunge_window.y, at / windup)


## This tick's part of the step, as a velocity. Call before the chassis moves.
func drive(delta: float) -> Vector3:
	_was = robot.global_position
	_planned = 0.0
	if not committed:
		_ahead = robot.global_basis.z
		due = _wanted()
		intended = maxf(intended, travelled + due)
	var now := _share(clock)
	var part := _share(clock + delta) - now
	var full := cfg.lunge_step if target else cfg.lunge_free
	var go := minf(due * part / maxf(1.0 - now, 0.001), full * part)
	if aimed() and not committed:
		# Still coming round: not yet, or it'd walk past him.
		go *= smoothstep(0.55, 0.9, _ahead.dot(_to(target).normalized()))
	# No dead stops. Out of a run, or let go of him, it brakes.
	_carry = maxf(0.0, _carry - robot.ground.cfg.braking * delta)
	var coast := _carry * delta
	if is_instance_valid(target):
		coast = minf(coast, maxf(due, _to(target).length() - cfg.lunge_gap * 0.6))
	_planned = minf(minf(maxf(go, coast), cfg.lunge_speed * delta), cfg.lunge_step - _spent)
	if _planned <= 0.0001:
		_planned = 0.0
		_pace = 0.0
		return Vector3.ZERO
	var clear := _room(_planned)
	if clear < _planned - 0.001:
		_told[&"blocked"] = true
	_pace = clear / delta
	return _ahead * _pace


## How much of a whole step this one is, as far as it can tell.
func share() -> float:
	return clampf((travelled + due) / cfg.lunge_step, 0.0, 1.0)


func blocked() -> bool:
	return _told.has(&"blocked")


## How much of the next `far` metres the chassis can have: nothing solid,
## nobody standing there, and floor to put the boot on.
func _room(far: float) -> float:
	if not _ground(_ahead * (robot.hull.x + far)):
		return 0.0
	_body.transform = Transform3D(Basis.IDENTITY, robot.global_position + Vector3.UP * (KERB + _hull.height * 0.5))
	_body.motion = _ahead * (far + SKIN)
	var free := robot.get_world_3d().direct_space_state.cast_motion(_body)
	return far if free[0] >= 1.0 else clampf(free[0] * (far + SKIN) - SKIN, 0.0, far)


## The chassis has moved and the clip has run on.
func settle(delta: float) -> void:
	_before = clock
	clock += delta
	var gone := maxf(0.0, (robot.global_position - _was).dot(_ahead))
	travelled += gone
	# Whatever something stood in the way of is lost, not saved up.
	var used := maxf(gone, _planned)
	_spent += used
	if committed:
		due = maxf(0.0, due - used)


## For the log, the demo and the tests.
func report() -> Dictionary[String, Variant]:
	return {
		"blow": "slam" if slam else "sweep",
		"target": target.name if is_instance_valid(target) else &"none",
		"intended": snappedf(intended, 0.01),
		"travelled": snappedf(travelled, 0.01),
		"released": released,
		"blocked": blocked(),
		"struck": struck.size(),
	}
