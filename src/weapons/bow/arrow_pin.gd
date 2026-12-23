class_name ArrowPin
extends Node3D
## A dead man on the end of an arrow (docs/design.md §4.19). The bone the
## arrow went through is driven along its flight, the rest of him trailing
## after it, until it meets a wall; there a joint holds that bone to the wall
## and he hangs off it. The arrow is drawn through him the whole way.
##
## His own ragdoll does the rest: it settles and freezes where it hangs like
## any other (EnemyBody.freeze keeps the pose), and wakes if he's shot. The
## Call, or anything that takes him apart, lets him fall.

enum Phase { CARRIED, PINNED, HANGING, DONE }

## Middle of the bone to the wall behind it, m.
const BACK: Dictionary[StringName, float] = {
	&"head": 0.11, &"neck": 0.1, &"chest": 0.15, &"stomach": 0.14, &"pelvis": 0.15,
	&"l_thigh": 0.09, &"r_thigh": 0.09,
}
const LIMB_BACK: float = 0.07
## Men who've already taken him in don't take fright twice.
const LOOK_EVERY: float = 0.4

var phase: Phase = Phase.DONE
var enemy: Enemy
var arrow: ArrowFlight.Arrow
var flight: ArrowFlight
var zone: StringName
var anchor: Vector3
var normal: Vector3
var dir: Vector3
var bone: PhysicalBone3D
var bow: BowData

var _joint: PinJoint3D
var _target: Vector3
var _speed: float
var _time: float = 0.0
var _limit: float = 1.0
var _landing: bool = false
var _look: float = 0.0
var _twitch: int = 2
var _seen: Array[int] = []
var _struck: Array[int] = []
var _panes: Array[Dictionary] = []
var _tip: Vector3
var _tip_local: Vector3
var _age: float = 0.0


## Looks for something to nail him to along `along`; false if there's nothing
## in reach. He's already dead and falling.
func begin(owner_flight: ArrowFlight, a: ArrowFlight.Arrow, e: Enemy, at_zone: StringName, entry: Vector3, along: Vector3,
		reach: float) -> bool:
	var wall: Dictionary = find_wall(e.get_world_3d().direct_space_state, entry, along, reach, _panes)
	if wall.is_empty() or not e.body.ragdolling or e.body.gibbed:
		return false
	flight = owner_flight
	arrow = a
	bow = a.bow
	enemy = e
	zone = at_zone
	dir = along
	anchor = wall["position"]
	normal = wall["normal"]
	bone = e.body.pin_bone(at_zone, entry)
	if bone == null:
		return false
	_target = _rest_point()
	_speed = a.head.carry_speed
	var far: float = bone.global_position.distance_to(_target)
	_limit = far / _speed * 1.5 + 0.25
	phase = Phase.CARRIED
	# Taken off his feet: all of him goes, the bone it went through leads.
	e.body.hold_awake = true
	e.body.fling(dir * _speed * 0.62 + Vector3.UP * 0.5)
	return true


## A living man already nailed there by `at_zone` has died: hold what's left.
func begin_nailed(owner_flight: ArrowFlight, a: ArrowFlight.Arrow, e: Enemy, at_zone: StringName, wall: Vector3, n: Vector3,
		along: Vector3) -> bool:
	flight = owner_flight
	arrow = a
	if a:
		bow = a.bow
	enemy = e
	zone = at_zone
	dir = along
	anchor = wall
	normal = n
	bone = e.body.pin_bone(at_zone, wall)
	if bone == null or not e.body.ragdolling:
		return false
	_target = bone.global_position
	phase = Phase.CARRIED
	_hold()
	return true


## Hung there by something else (the winch): no arrow through him to the wall.
func begin_hung(owner_flight: ArrowFlight, e: Enemy, at_zone: StringName, at: Vector3, n: Vector3, of: BowData) -> bool:
	bow = of
	return begin_nailed(owner_flight, null, e, at_zone, at, n, -n)


## The first thing solid enough to nail a man to. Glass isn't: `panes` gets
## what he goes through on the way.
static func find_wall(space: PhysicsDirectSpaceState3D, from: Vector3, along: Vector3, reach: float,
		panes: Array[Dictionary]) -> Dictionary:
	var exclude: Array[RID] = []
	for i: int in 6:
		var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, from + along * reach,
				Ballistics.LAYER_WORLD | Ballistics.LAYER_PROPS, exclude)
		q.hit_back_faces = false
		var res: Dictionary = space.intersect_ray(q)
		if res.is_empty():
			return {}
		var c: Object = res["collider"]
		var body: RigidBody3D = c as RigidBody3D
		if c is GlassPanes.Pane:
			panes.append({"pane": c, "at": res["position"]})
		elif body == null or body.freeze:
			return res
		exclude.append(res["rid"])
	return {}


## Where the middle of the bone ends up.
func _rest_point() -> Vector3:
	var back: float = BACK.get(zone, LIMB_BACK)
	# Along the wall's own normal, so a slanting shot doesn't bury him.
	return anchor + normal * back


## The arrow through him: its tip in the world now, kept on the bone while he flies.
func hold_arrow(tip: Vector3) -> void:
	_tip = tip
	_tip_local = bone.global_transform.affine_inverse() * tip
	arrow.node.visible = true
	_draw_arrow()


func _physics_process(delta: float) -> void:
	if phase == Phase.DONE:
		return
	if not is_instance_valid(enemy) or not is_instance_valid(bone) or enemy.body.gibbed or not enemy.body.ragdolling \
			or enemy.zone_severed(zone):
		_lost()
		return
	_age += delta
	match phase:
		Phase.CARRIED:
			_ride(delta)
		Phase.PINNED:
			_time += delta
			if _twitch > 0 and _time > (0.5 if _twitch == 2 else 1.05) and not enemy.body.frozen:
				_twitch -= 1
				for z: StringName in [&"l_forearm", &"r_shin"]:
					enemy.body.push_bone(z, Vector3(randf_range(-1, 1), randf_range(0, 1.4), randf_range(-1, 1)) * 5.0,
							enemy.body.bone_position(&"chest"))
			if _time > 1.5:
				# From here he settles and freezes like anyone else.
				enemy.body.hold_awake = false
				phase = Phase.HANGING
		Phase.HANGING:
			_look -= delta
			if _look <= 0.0 and _age < 45.0:
				_look = LOOK_EVERY
				_haunt()


func _ride(delta: float) -> void:
	_time += delta
	var at: Vector3 = bone.global_position
	var to: Vector3 = _target - at
	for p: Dictionary in _panes.duplicate():
		var pane_at: Vector3 = p["at"]
		if (pane_at - at).dot(dir) < 0.35:
			var pane: GlassPanes.Pane = p["pane"]
			if is_instance_valid(pane) and pane.panes:
				pane.panes.shatter(pane.index, dir, pane_at)
			_panes.erase(p)
	_bowl(at)
	var step: float = _speed * delta
	if _landing:
		_slam()
		return
	if to.length() <= step * 1.1:
		# The last of the way in one tick; he's nailed there on the next.
		bone.linear_velocity = to / maxf(delta, 0.001)
		_landing = true
		return
	if _time > _limit:
		if to.length() < 0.45:
			# A shoulder or a foot reached the wall first: that's near enough.
			_target = at
			_slam()
		else:
			release()
		return
	bone.linear_velocity = to.normalized() * _speed
	bone.angular_velocity *= 0.7


## Anyone in his way goes down with him.
func _bowl(at: Vector3) -> void:
	for n: Node in enemy.get_tree().get_nodes_in_group(&"enemies"):
		var e: Enemy = n as Enemy
		if e == null or e == enemy or not e.alive or e.get_instance_id() in _struck:
			continue
		if e.body.chest_position().distance_to(at) < 0.8:
			_struck.append(e.get_instance_id())
			e.knock_back(dir * 7.0 + Vector3.UP * 1.8, arrow.shooter if is_instance_valid(arrow.shooter) else null, 40.0, 0.4)
			Sfx.play_at(&"impact_flesh", at, 1.0, 0.1)


func _slam() -> void:
	_hold()
	var power: float = clampf(_speed / 20.0, 0.5, 1.2)
	Sfx.play_at(&"arrow_pin", anchor, 2.0, 0.06)
	Sfx.play_at(&"body_fall", anchor, 2.0, 0.1)
	if Gore.is_on():
		Gore.splat(anchor + normal * 0.015, normal, 0.75 * power)
		Gore.spray(anchor + normal * 0.1, normal, 1.5, 14)
		Gore.smear(anchor + normal * 0.012, normal, Vector3.DOWN.slide(normal).normalized() if absf(normal.y) < 0.9 else dir.slide(normal).normalized(),
				0.7, 0.16)
	Fx.debris(anchor + normal * 0.08, normal * 2.5, Color(0.4, 0.38, 0.35), 0.03, 5, 1.2)
	var p: Player = enemy.get_tree().get_first_node_in_group(&"player") as Player
	if p and not p.dead and arrow.shooter == p:
		var far: float = p.camera().global_position.distance_to(anchor)
		TimeControl.hitstop(bow.hitstop_pin, 0.12)
		p.add_shake(bow.shake_pin * clampf(1.0 - far / 40.0, 0.15, 1.0))
		Rumble.pulse(bow.rumble_pin, Rumble.Rank.HIT)
	flight.pinned.emit(enemy, anchor)
	if enemy.squad:
		enemy.squad.on_pinned(enemy, anchor + normal * 0.3, bow)


## The joint: that bone stays where it is now, the rest of him hangs.
func _hold() -> void:
	bone.linear_velocity = Vector3.ZERO
	bone.angular_velocity = Vector3.ZERO
	_joint = PinJoint3D.new()
	add_child(_joint)
	_joint.global_position = bone.global_position
	_joint.node_a = _joint.get_path_to(bone)
	phase = Phase.PINNED
	_time = 0.0
	enemy.body.hold_awake = true
	if arrow:
		arrow.axis = dir
		arrow.pos = anchor + dir * 0.09
		arrow.thrum = 1.0
		arrow.thrum_amp = 0.03
		var x: Transform3D = flight._pose(arrow)
		if is_instance_valid(arrow.node):
			arrow.node.global_transform = x
			arrow.rest = arrow.node.transform


## He goes where he will. The arrow stays with him, or comes with the Call.
func release() -> void:
	if phase == Phase.DONE:
		return
	var was: Phase = phase
	phase = Phase.DONE
	if is_instance_valid(_joint):
		_joint.queue_free()
	if is_instance_valid(enemy) and is_instance_valid(enemy.body):
		enemy.body.hold_awake = false
		if enemy.body.ragdolling and not enemy.body.gibbed and was != Phase.CARRIED:
			enemy.body.push_bone(zone, normal * 9.0, enemy.body.bone_position(&"chest"))
	if arrow and arrow.pin == self:
		# Still through him: it rides on the bone now.
		arrow.pin = null
		if is_instance_valid(enemy) and is_instance_valid(bone) and is_instance_valid(arrow.node):
			var part: HitboxPart = enemy.parts.get(zone)
			if part and part.get_parent() is Node3D:
				arrow.pos = arrow.node.global_transform * Vector3(arrow.length(), 0.0, 0.0)
				arrow.axis = arrow.node.global_basis.x.normalized()
				flight._attach(arrow, part.get_parent() as Node3D)
	queue_free()


## He came apart or was cleared away: the arrow is all that's left there.
func _lost() -> void:
	phase = Phase.DONE
	if arrow and arrow.pin == self:
		arrow.pin = null
		arrow.enemy = null
	if is_instance_valid(enemy) and is_instance_valid(enemy.body):
		enemy.body.hold_awake = false
	queue_free()


## Men who come across him later.
func _haunt() -> void:
	if bow == null or enemy.squad == null:
		return
	for n: Node in enemy.get_tree().get_nodes_in_group(&"enemies"):
		var e: Enemy = n as Enemy
		if e == null or not e.alive or e.get_instance_id() in _seen:
			continue
		if e.global_position.distance_to(anchor) < bow.corpse_range and Squad._can_see(e, anchor + normal * 0.3):
			_seen.append(e.get_instance_id())
			e.on_dread(bow.corpse_dread, 0.0)


func _process(_delta: float) -> void:
	if phase == Phase.CARRIED:
		_draw_arrow()


## On the bone as it's drawn, always pointing the way it was shot.
func _draw_arrow() -> void:
	if arrow == null or not is_instance_valid(arrow.node) or not is_instance_valid(bone):
		return
	var tip: Vector3 = SmoothMotion.drawn(bone) * _tip_local
	# He turns over as he goes; the arrow stays on its line.
	var c: Vector3 = SmoothMotion.drawn(bone).origin
	tip = c + dir * maxf((tip - c).dot(dir), 0.12)
	arrow.pos = tip
	arrow.node.global_transform = flight._pose(arrow, tip)
