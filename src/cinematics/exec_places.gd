class_name ExecPlaces
extends RefCounted
## Executions with what's around them: a drop, a wall, an edge, a fire, the
## ground (docs/design.md §5.10). Each one turns the stage so its +Z points at
## the thing, and walks the operative round the man to where he has to be;
## `t` in them is when he gets there.

const THROAT: Vector3 = Vector3(0.0, 0.0, 0.08)
const NAPE: Vector3 = Vector3(0.0, 0.12, -0.08)


static func moves() -> Array[ExecMove]:
	var p: ExecMove.Pillar = ExecMove.Pillar.PLACE
	return [
		ExecMove.make(&"ledge_kick", p, _ledge, _ledge_kick, 3.0),
		ExecMove.make(&"ledge_hang", p, _ledge, _ledge_hang, 3.0),
		ExecMove.make(&"wall_smash", p, _wall, _wall_smash),
		ExecMove.make(&"wall_pin", p, _tall_wall, _wall_pin),
		ExecMove.make(&"wall_paint", p, _wall_and_sidearm, _wall_paint),
		ExecMove.make(&"edge_slam", p, _edge, _edge_slam, 1.5),
		ExecMove.make(&"fire_face", p, _fire, _fire_face, 4.0),
		ExecMove.make(&"prone_grind", p, _prone, _prone_grind),
		ExecMove.make(&"prone_wrench", p, _prone, _prone_wrench),
	]


static func _ledge(c: ExecContext) -> bool:
	return c.ledge != Vector3.ZERO and not c.prone


static func _wall(c: ExecContext) -> bool:
	return c.wall != Vector3.ZERO and c.wall_distance < 1.4 and not c.prone


static func _tall_wall(c: ExecContext) -> bool:
	return _wall(c) and c.wall_tall


static func _wall_and_sidearm(c: ExecContext) -> bool:
	return _tall_wall(c) and c.gun != null and c.gun.sidearm


static func _edge(c: ExecContext) -> bool:
	return c.edge != Vector3.ZERO and c.edge_distance < 1.4 and not c.prone


static func _fire(c: ExecContext) -> bool:
	return c.fire != Vector3.INF and not c.prone


static func _prone(c: ExecContext) -> bool:
	return c.prone


# ------------------------------------------------------------------ getting there

## Turns the stage so its +Z is `way` (flat, world).
static func _turn(c: ExecContext, way: Vector3) -> void:
	c.stage.yaw = atan2(way.x, way.z)
	c.stage.xf = Transform3D(Basis(Vector3.UP, c.stage.yaw), c.stage.xf.origin)


## Walks him from where RB was pressed to `to`, round the man if he's in the
## way, facing `yaw` at the end. Returns when he gets there.
static func _come(c: ExecContext, to: Vector3, yaw: float, pose: Dictionary) -> float:
	var from: Vector3 = c.stage.xf.affine_inverse() * c.player.global_position
	from.y = 0.0
	var path: PackedVector3Array = PackedVector3Array([from])
	var near: Vector3 = Geometry3D.get_closest_point_to_segment(Vector3.ZERO, from, to)
	if near.length() < 0.5 and from.distance_to(to) > 0.7:
		var side: Vector3 = (to - from).cross(Vector3.UP).normalized()
		if near.dot(side) < 0.0:
			side = -side
		path.append(side * 0.72)
	path.append(to)
	var length: float = 0.0
	for i: int in path.size() - 1:
		length += path[i].distance_to(path[i + 1])
	var until: float = clampf(0.16 + length * 0.26, 0.28, 0.85)
	var start: float = rad_to_deg(atan2(-from.x, -from.z))
	pose[&"root"] = from
	pose[&"yaw"] = yaw + wrapf(start - yaw, -180.0, 180.0)
	var tr: PoseTrack = c.a.track
	tr.key(0.0, pose)
	tr.move(0.0, until, {&"yaw": yaw})
	var done: float = 0.0
	for i: int in path.size() - 1:
		var t0: float = until * done / maxf(length, 0.01)
		done += path[i].distance_to(path[i + 1])
		tr.move(t0, until * done / maxf(length, 0.01), {&"root": path[i + 1]}, &"lin" if i < path.size() - 2 else &"out")
	# Feet where the path will be, one after the other.
	var steps: int = clampi(roundi(length / 0.55), 2, 6)
	var facing: Basis = Basis(Vector3.UP, deg_to_rad(yaw))
	for i: int in steps:
		var left: bool = i % 2 == steps % 2
		var at: Vector3 = _along(path, length * (i + 1.5) / steps)
		if i >= steps - 2:
			at = to + facing * Vector3(0.14 if left else -0.16, 0.0, 0.16 if left else -0.12)
		else:
			at += facing * Vector3(0.13 if left else -0.13, 0.0, 0.0)
		var span: float = until / steps
		tr.step(span * i, minf(span * (i + 1.15), until + 0.05), &"foot_l" if left else &"foot_r", CineRef.at(at), 0.1)
	return until


static func _along(path: PackedVector3Array, far: float) -> Vector3:
	for i: int in path.size() - 1:
		var leg: float = path[i].distance_to(path[i + 1])
		if far <= leg:
			return path[i].move_toward(path[i + 1], far)
		far -= leg
	return path[path.size() - 1]


## The man on his knees as he was, pulled round to face `yaw` by `until`.
static func _knees(c: ExecContext, until: float, yaw: float = 180.0) -> void:
	var way: Vector3 = c.victim.global_basis.z
	var now: float = rad_to_deg(atan2(way.x, way.z) - c.stage.yaw)
	c.v.track.key(0.0, CinePose.kneel({&"yaw": yaw + wrapf(now - yaw, -180.0, 180.0)}))
	c.v.track.move(until - 0.2, until, {&"yaw": yaw})


## He falls the rest of the way; the water or the ground takes him.
static func _let_fall(c: ExecContext, at: float, push: Vector3, spin: Vector3) -> void:
	var s: CineStage = c.stage
	s.at(at, func() -> void:
		s.drop(c.v, push, spin)
		c.v.enemy.vocal(&"death_scream"))
	if not c.ledge_water:
		return
	var wet: Array[bool] = [false]
	s.during(at + 0.05, s.length, func(_k: float, _d: float) -> void:
		var chest: Vector3 = c.v.point(&"chest")
		if not wet[0] and chest.y < c.water_level + 0.15:
			wet[0] = true
			CineKit.splash(Vector3(chest.x, c.water_level, chest.z))
			s.cam.shake(0.25))


## On his feet because someone else wants him to be.
static func _hauled(a: Puppet) -> Dictionary:
	return {&"hips": Vector3(0.0, 0.92, 0.0), &"hips_r": Vector3.ZERO, &"bend": Vector3(-8.0, 0.0, 0.0), &"head_r": Vector3(-10.0, 0.0, 6.0), &"neck_r": Vector3.ZERO,
		&"foot_l": Vector3(0.12, 0.0, 0.04), &"foot_r": Vector3(-0.13, 0.0, -0.06), &"toe_l": Vector3(8.0, 10.0, 0.0), &"toe_r": Vector3(12.0, -10.0, 0.0), &"knee_l": 0.0, &"knee_r": 0.0,
		&"hand_l": a.ref(&"forearm.R", Vector3.ZERO), &"hand_r": a.ref(&"forearm.L", Vector3.ZERO), &"elbow_l": null, &"elbow_r": null, &"fist_l": 0.7, &"fist_r": 0.7}


# ------------------------------------------------------------------ the drop

## Up on his feet with his heels over nothing. A boot.
static func _ledge_kick(c: ExecContext) -> void:
	var s: CineStage = c.stage
	var a: Puppet = c.a
	var v: Puppet = c.v
	_turn(c, c.ledge)
	var lip: float = c.ledge_distance - 0.14
	a.stow()
	var t: float = _come(c, Vector3(0.0, 0.0, -0.6), 0.0, CinePose.stand({&"look": v.ref(&"head")}))
	s.length = t + 2.4
	# By the vest, up, and walked back to the edge.
	a.track.move(t - 0.16, t + 0.06, {&"hand_l": v.ref(&"chest", Vector3(-0.09, 0.2, 0.1)), &"hand_r": v.ref(&"chest", Vector3(0.09, 0.2, 0.1)), &"fist_l": 0.9, &"fist_r": 0.9, &"bend": Vector3(18.0, 0.0, 0.0), &"hips": Vector3(0.0, 0.88, 0.0)}, &"hit")
	a.track.move(t + 0.1, t + 0.36, {&"bend": Vector3(4.0, 0.0, 0.0), &"hips": Vector3(0.0, 0.95, 0.0)}, &"out")
	a.track.move(t + 0.3, t + 0.66, {&"root": Vector3(0.0, 0.0, lip - 0.66)})
	a.track.step(t + 0.3, t + 0.48, &"foot_l", CineRef.at(Vector3(0.15, 0.0, lip - 0.46)))
	a.track.step(t + 0.46, t + 0.66, &"foot_r", CineRef.at(Vector3(-0.17, 0.0, lip - 0.82)))
	# Lets go. Half a second of his arms going round.
	a.track.move(t + 0.68, t + 0.82, {&"hand_l": Vector3(0.36, 1.22, 0.3), &"hand_r": Vector3(-0.36, 1.2, 0.3), &"fist_l": 0.2, &"fist_r": 0.2, &"root": Vector3(0.0, 0.0, lip - 0.9)}, &"out")
	a.track.move(t + 0.8, t + 0.98, {&"foot_r": Vector3(-0.08, 0.74, 0.16), &"toe_r": Vector3(-20.0, 0.0, 0.0), &"hips": Vector3(0.02, 0.965, -0.05), &"bend": Vector3(4.0, 0.0, 0.0), &"hand_l": Vector3(0.42, 1.16, 0.1), &"hand_r": Vector3(-0.44, 1.1, 0.0)}, &"out")
	a.track.move(t + 1.02, t + 1.1, {&"foot_r": v.ref(&"chest", Vector3(0.0, -0.02, 0.13)), &"toe_r": Vector3(-78.0, 0.0, 0.0), &"hips": Vector3(0.03, 0.96, 0.12), &"bend": Vector3(-14.0, 0.0, 0.0)}, &"in")
	a.track.move(t + 1.1, t + 1.2, {&"foot_r": Vector3(-0.06, 1.12, 0.84)}, &"out")
	a.track.move(t + 1.36, t + 1.62, {&"foot_r": Vector3(-0.17, 0.0, 0.02), &"toe_r": Vector3(0.0, -12.0, 0.0), &"hips": Vector3(0.0, 0.94, 0.0), &"bend": Vector3(10.0, 0.0, 0.0), &"hand_l": Vector3(0.3, 0.9, 0.12), &"hand_r": Vector3(-0.3, 0.9, 0.12)})
	_knees(c, t)
	v.track.move(t + 0.08, t + 0.36, _hauled(a), &"out")
	v.track.move(t + 0.3, t + 0.66, {&"root": Vector3(0.0, 0.0, lip)})
	v.track.step(t + 0.32, t + 0.48, &"foot_l", CineRef.at(Vector3(-0.12, 0.0, lip - 0.02)), 0.05)
	v.track.step(t + 0.5, t + 0.66, &"foot_r", CineRef.at(Vector3(0.13, 0.0, lip + 0.03)), 0.05)
	v.track.move(t + 0.68, t + 0.84, {&"hand_l": Vector3(0.6, 1.5, 0.1), &"hand_r": Vector3(-0.6, 1.1, 0.24), &"elbow_l": null, &"elbow_r": null, &"fist_l": 0.0, &"fist_r": 0.0, &"bend": Vector3(-14.0, 0.0, 8.0), &"head_r": Vector3(18.0, 0.0, 0.0), &"hips": Vector3(0.0, 0.93, -0.06)}, &"out")
	v.track.move(t + 0.84, t + 1.04, {&"hand_l": Vector3(0.58, 1.02, 0.2), &"hand_r": Vector3(-0.58, 1.54, 0.0), &"bend": Vector3(6.0, 0.0, -8.0), &"hips": Vector3(0.0, 0.92, 0.04)})
	s.at(t + 0.06, func() -> void:
		s.sound(&"clinch_grab", v.point(&"chest"), 2.0)
		v.enemy.vocal(&"enemy_pain"))
	s.at(t + 1.1, func() -> void:
		s.sound(&"dropkick_hit", v.point(&"chest"), 6.0)
		s.sound(&"clinch_crunch", v.point(&"chest"), 2.0)
		v.hit(s.dir(Vector3.BACK), 1.8)
		Gore.spray(v.point(&"head", Vector3(0.0, 0.05, 0.12)), s.dir(Vector3(0.8, 0.7, 0.1)), 1.3, 18)
		s.punch(0.12, 1.1, Vector3(1.0, 1.0, 0.2)))
	s.slow(t + 1.11, 0.35, 0.4)
	_let_fall(c, t + 1.14, s.dir(Vector3.BACK) * 5.6 + Vector3.UP * 1.6, s.dir(Vector3.RIGHT) * -3.0)
	s.cam.shot(t, Vector3(1.7, 1.2, -0.9), Vector3(0.0, 1.15, -0.1), 52.0, &"out")
	s.cam.shot(t + 0.7, Vector3(1.9, 0.95, lip - 0.6), Vector3(0.0, 1.15, lip - 0.3), 54.0)
	s.cam.shot(t + 1.15, Vector3(2.0, 0.8, lip - 0.4), Vector3(0.0, 1.1, lip - 0.1), 56.0)
	# Over his shoulder, after him.
	s.cam.cut(t + 1.34, Vector3(1.0, 1.95, lip - 1.75), Vector3(0.0, -0.2, lip + 1.4), 62.0)
	s.cam.shot(t + 2.35, Vector3(0.85, 2.05, lip - 1.6), Vector3(0.0, -0.7, lip + 1.7), 60.0)


## By the throat, out over the drop, at arm's length. Then the hand opens.
static func _ledge_hang(c: ExecContext) -> void:
	var s: CineStage = c.stage
	var a: Puppet = c.a
	var v: Puppet = c.v
	_turn(c, c.ledge)
	var lip: float = c.ledge_distance
	a.stow()
	var t: float = _come(c, Vector3(0.0, 0.0, -0.6), 0.0, CinePose.stand({&"look": v.ref(&"head")}))
	s.length = t + 2.65
	var brink: float = lip - 0.34
	var up: CineRef = CineRef.at(Vector3(0.05, 1.74, -0.02))
	var out: CineRef = CineRef.at(Vector3(0.05, 1.74, brink + 0.58))
	a.track.move(t - 0.16, t + 0.06, {&"hand_l": v.ref(&"neck", THROAT), &"palm_l": [Vector3(0.0, 0.0, 1.0), Vector3(-0.3, 1.0, 0.0)], &"fist_l": 0.3, &"bend": Vector3(16.0, 0.0, 0.0), &"hips": Vector3(0.0, 0.9, 0.0)}, &"hit")
	a.track.key(t + 0.12, {&"fist_l": 0.8})
	a.track.move(t + 0.12, t + 0.5, {&"bend": Vector3(-6.0, -12.0, 0.0), &"hips": Vector3(0.0, 0.95, -0.05), &"hand_r": Vector3(-0.36, 1.0, -0.06), &"fist_r": 0.9}, &"out")
	# Two steps with him to the edge.
	a.track.move(t + 0.5, t + 0.98, {&"root": Vector3(0.0, 0.0, brink)})
	a.track.step(t + 0.48, t + 0.72, &"foot_r", CineRef.at(Vector3(-0.17, 0.0, brink - 0.16)))
	a.track.step(t + 0.7, t + 0.96, &"foot_l", CineRef.at(Vector3(0.15, 0.0, brink + 0.16)))
	a.track.move(t + 1.36, t + 1.6, {&"head_r": Vector3(0.0, 0.0, 10.0)})
	a.track.key(t + 1.74, {&"fist_l": 0.85})
	a.track.key(t + 1.76, {&"hand_l": v.ref(&"neck", THROAT)})
	a.track.key(t + 1.77, {&"hand_l": out}, &"cut")
	a.track.move(t + 1.74, t + 1.8, {&"fist_l": -0.1}, &"out")
	a.track.move(t + 2.1, t + 2.5, {&"hand_l": Vector3(0.3, 0.92, 0.14), &"palm_l": null, &"fist_l": 0.3, &"hand_r": Vector3(-0.3, 0.88, 0.1), &"bend": Vector3(8.0, 0.0, 0.0), &"hips": Vector3(0.0, 0.965, 0.0), &"head_r": Vector3(12.0, 0.0, 0.0)})
	_knees(c, t)
	v.track.key(t + 0.1, {&"pin": null, &"ground": 1.0}, &"cut")
	v.track.key(t + 0.12, {&"pin": [&"neck", THROAT, CineRef.at(Vector3(0.0, 1.02, 0.0))]}, &"cut")
	v.track.key(t + 0.14, {&"ground": 0.0}, &"cut")
	v.track.key(t + 0.5, {&"pin": [&"neck", THROAT, up]}, &"out")
	v.track.key(t + 0.98, {&"pin": [&"neck", THROAT, out]})
	v.track.move(t + 0.12, t + 0.44, {&"hips": Vector3(0.0, 0.985, 0.0), &"hips_r": Vector3(-6.0, 0.0, 0.0), &"bend": Vector3(-6.0, 0.0, 0.0), &"head_r": Vector3(-16.0, 0.0, 6.0), &"hand_l": a.ref(&"forearm.L", Vector3(0.0, -0.08, 0.02)), &"hand_r": a.ref(&"forearm.L", Vector3(0.0, -0.02, 0.03)), &"elbow_l": null, &"elbow_r": null, &"fist_l": 0.8, &"fist_r": 0.8,
		&"foot_l": Vector3(0.12, 0.04, -0.1), &"foot_r": Vector3(-0.14, 0.1, -0.2), &"toe_l": Vector3(44.0, 0.0, 0.0), &"toe_r": Vector3(44.0, 0.0, 0.0), &"tremble": 2.0}, &"out")
	for k: int in 5:
		var fwd: bool = k % 2 == 0
		v.track.move(t + 0.6 + 0.22 * k, t + 0.8 + 0.22 * k, {&"foot_l": Vector3(0.14, 0.2 if fwd else 0.02, 0.24 if fwd else -0.34), &"foot_r": Vector3(-0.15, 0.03 if fwd else 0.22, -0.36 if fwd else 0.22)})
	s.at(t + 0.06, func() -> void:
		s.sound(&"clinch_grab", v.point(&"neck"), 3.0)
		v.hit(s.dir(Vector3.BACK), 0.8)
		v.enemy.vocal(&"death_choke")
		s.punch(0.04, 0.35))
	s.at(t + 1.1, func() -> void: v.enemy.vocal(&"enemy_pain"))
	s.at(t + 1.76, func() -> void: s.sound(&"exec_flick", a.point(&"hand.L"), 1.0))
	_let_fall(c, t + 1.78, s.dir(Vector3.BACK) * 0.9, s.dir(Vector3.RIGHT) * -1.6)
	s.slow(t + 1.79, 0.4, 0.35)
	s.cam.shot(t, Vector3(1.7, 1.1, -0.9), Vector3(0.0, 1.2, -0.1), 52.0, &"out")
	s.cam.shot(t + 0.95, Vector3(1.7, 0.75, lip - 0.9), Vector3(0.0, 1.35, lip), 60.0)
	# From out over the drop, looking back up at the pair of them.
	s.cam.cut(t + 1.02, Vector3(2.15, 0.2, lip + 1.15), Vector3(0.0, 1.05, lip - 0.05), 60.0)
	s.cam.shot(t + 1.74, Vector3(1.9, 0.1, lip + 1.1), Vector3(0.0, 1.0, lip), 58.0)
	s.cam.cut(t + 1.86, Vector3(0.95, 2.1, lip - 1.45), Vector3(0.0, -0.3, lip + 0.7), 64.0)
	s.cam.shot(t + 2.6, Vector3(0.85, 2.2, lip - 1.3), Vector3(0.0, -0.8, lip + 0.8), 62.0)


# ------------------------------------------------------------------ the wall

## The nearest point of the wall to `p`.
static func _on_wall(c: ExecContext, p: Vector3) -> Vector3:
	var hit: Dictionary = c.stage.ray(p - c.stage.dir(Vector3.BACK) * 0.5, p + c.stage.dir(Vector3.BACK) * 1.0)
	if hit.is_empty():
		return p
	var on: Vector3 = hit[&"position"]
	return on


## The back of his head in one hand, and the wall. Three times.
static func _wall_smash(c: ExecContext) -> void:
	var s: CineStage = c.stage
	var a: Puppet = c.a
	var v: Puppet = c.v
	_turn(c, c.wall)
	var d: float = c.wall_distance
	a.stow()
	var t: float = _come(c, Vector3(-0.3, 0.0, d - 1.14), 9.0, CinePose.stand({&"look": v.ref(&"head")}))
	s.length = t + 2.5
	s.cam.lead = 1.0
	a.track.move(t - 0.14, t + 0.08, {&"hand_l": v.ref(&"head", NAPE), &"palm_l": [Vector3(0.0, -0.1, 1.0), Vector3(-0.2, 1.0, 0.2)], &"fist_l": 0.6, &"elbow_l": Vector3(1.0, 0.1, -0.4), &"bend": Vector3(14.0, -10.0, 0.0), &"hips": Vector3(0.0, 0.92, 0.0), &"hand_r": Vector3(-0.32, 0.98, 0.1), &"fist_r": 0.8}, &"hit")
	# Dragged round to face it.
	_knees(c, t + 0.3, 0.0)
	v.track.move(t + 0.04, t + 0.34, {&"root": Vector3(0.0, 0.0, d - 0.5), &"hand_l": Vector3(0.3, 1.0, 0.3), &"hand_r": Vector3(-0.3, 1.0, 0.3), &"elbow_l": null, &"elbow_r": null, &"fist_l": 0.0, &"fist_r": 0.0, &"bend": Vector3(-10.0, 0.0, 0.0)})
	var hits: Array[float] = [t + 0.54, t + 0.94, t + 1.42]
	for i: int in 3:
		var at: float = hits[i]
		var last: bool = i == 2
		var back: float = 0.26 if last else 0.18
		a.track.move(at - back, at - 0.08, {&"bend": Vector3(-8.0, 16.0, 0.0), &"hips": Vector3(0.0, 0.94, -0.06)}, &"out")
		a.track.move(at - 0.08, at, {&"bend": Vector3(24.0, -16.0, 0.0), &"hips": Vector3(0.0, 0.88, 0.1)}, &"in")
		v.track.move(at - back, at - 0.08, {&"bend": Vector3(-18.0, 0.0, 0.0), &"neck_r": Vector3(-20.0, 0.0, 0.0), &"head_r": Vector3(-16.0, 0.0, 0.0), &"hips": Vector3(0.0, 0.52, -0.06)}, &"out")
		v.track.move(at - 0.08, at, {&"bend": Vector3(26.0, 0.0, 0.0), &"neck_r": Vector3(8.0, 0.0, 0.0), &"head_r": Vector3(-14.0, 0.0, 0.0), &"hips": Vector3(0.0, 0.52, 0.03)}, &"in")
		s.at(at, func() -> void:
			var on: Vector3 = _on_wall(c, v.point(&"head", Vector3(0.0, 0.08, 0.0)))
			s.sound(&"impact_concrete", on, 3.0)
			s.sound(&"exec_skull", on, 4.0 if last else 0.0)
			Gore.splat(on, s.dir(Vector3.FORWARD), 0.3 + 0.16 * i, Vector3.UP)
			Gore.spray(on + s.dir(Vector3.FORWARD) * 0.06, s.dir(Vector3(0.7 if i == 1 else -0.7, 0.4, -0.6)), 1.0 + 0.6 * i, 14 + 10 * i)
			CineKit.dust(on, 8, 0.8)
			v.enemy.body.set_bloodied(0.35 * (i + 1))
			if last:
				s.sound(&"clinch_crunch", on, 4.0)
				s.behead(v, s.dir(Vector3(0.0, 0.7, -0.5)) * 2.4, true, DamageInfo.Type.BLUNT)
				ExecKit.neck_fountain(c, 1.0, 1.2)
				for k: int in 5:
					Gore.splat(on + s.xf.basis * Vector3(cos(k * 1.3) * 0.28, sin(k * 1.3) * 0.24, 0.0), s.dir(Vector3.FORWARD), 0.3, Vector3.UP)
			else:
				v.enemy.vocal(&"enemy_pain")
			s.punch(0.14 if last else 0.06, 1.2 if last else 0.6, Vector3(1.0, 1.0, 0.2)))
	# What's left goes down the wall.
	a.track.move(t + 1.62, t + 1.8, {&"hand_l": Vector3(0.36, 1.2, 0.3), &"palm_l": null, &"fist_l": 0.0, &"elbow_l": null, &"bend": Vector3(4.0, 0.0, 0.0), &"hips": Vector3(0.0, 0.95, -0.02)}, &"out")
	a.track.move(t + 1.9, t + 2.06, {&"hand_l": Vector3(0.42, 0.86, 0.12)}, &"hit")
	v.track.move(t + 1.44, t + 1.62, {&"hand_l": Vector3(0.36, 0.5, 0.2), &"hand_r": Vector3(-0.36, 0.5, 0.2)}, &"in")
	v.track.move(t + 1.6, t + 2.0, {&"hips": Vector3(0.0, 0.3, -0.04), &"bend": Vector3(20.0, 6.0, 0.0)}, &"in")
	s.at(t + 1.62, func() -> void: Gore.smear(_on_wall(c, v.point(&"neck", Vector3(0.0, 0.12, 0.0))), s.dir(Vector3.FORWARD), Vector3.DOWN, 0.75, 0.24))
	s.at(t + 1.98, func() -> void:
		s.sound(&"exec_flick", a.point(&"hand.L"))
		s.drop(v, s.dir(Vector3(-0.3, 0.0, -0.4)) * 0.6))
	s.slow(t + 1.43, 0.3, 0.45)
	s.at(t + 0.08, func() -> void: s.sound(&"exec_grab", v.point(&"head")))
	s.cam.shot(t, Vector3(1.6, 1.25, d - 1.7), Vector3(-0.1, 1.15, d - 0.6), 54.0, &"out")
	s.cam.shot(t + 0.9, Vector3(1.45, 1.05, d - 0.85), Vector3(-0.1, 1.15, d - 0.5), 54.0)
	s.cam.shot(t + 1.45, Vector3(1.3, 1.0, d - 0.95), Vector3(-0.05, 1.12, d - 0.4), 50.0)
	s.cam.shot(t + 2.4, Vector3(1.5, 0.95, d - 1.9), Vector3(-0.1, 0.9, d - 0.4), 56.0, &"out")


## Up against the wall by the throat, his toes off the floor.
static func _against(c: ExecContext, t: float, d: float) -> void:
	var s: CineStage = c.stage
	var a: Puppet = c.a
	var v: Puppet = c.v
	a.track.move(t - 0.14, t + 0.06, {&"hand_l": v.ref(&"neck", THROAT), &"palm_l": [Vector3(0.0, 0.0, 1.0), Vector3(-0.3, 1.0, 0.0)], &"fist_l": 0.3, &"bend": Vector3(16.0, 0.0, 0.0), &"hips": Vector3(0.0, 0.9, 0.0)}, &"hit")
	a.track.key(t + 0.12, {&"fist_l": 0.8})
	a.track.move(t + 0.12, t + 0.46, {&"root": Vector3(0.0, 0.0, d - 0.74), &"bend": Vector3(4.0, -14.0, 0.0), &"hips": Vector3(0.0, 0.95, 0.0)}, &"in")
	a.track.step(t + 0.14, t + 0.42, &"foot_l", CineRef.at(Vector3(0.15, 0.0, d - 0.56)))
	a.track.step(t + 0.3, t + 0.52, &"foot_r", CineRef.at(Vector3(-0.17, 0.0, d - 1.02)))
	_knees(c, t)
	v.track.key(t + 0.1, {&"ground": 1.0}, &"cut")
	v.track.key(t + 0.12, {&"ground": 0.0}, &"cut")
	v.track.move(t + 0.1, t + 0.46, {&"root": Vector3(0.0, 0.1, d - 0.17), &"hips": Vector3(0.0, 0.985, 0.0), &"hips_r": Vector3.ZERO, &"bend": Vector3(-3.0, 0.0, 0.0), &"neck_r": Vector3.ZERO, &"head_r": Vector3(-6.0, 0.0, 5.0),
		&"foot_l": Vector3(0.13, 0.0, 0.02), &"foot_r": Vector3(-0.13, 0.03, 0.05), &"toe_l": Vector3(44.0, 0.0, 0.0), &"toe_r": Vector3(44.0, 0.0, 0.0),
		&"hand_l": a.ref(&"forearm.L", Vector3(0.0, -0.06, 0.02)), &"hand_r": a.ref(&"forearm.L", Vector3(0.0, 0.0, 0.03)), &"elbow_l": null, &"elbow_r": null, &"fist_l": 0.8, &"fist_r": 0.8, &"tremble": 2.0}, &"in")
	s.at(t + 0.06, func() -> void:
		s.sound(&"clinch_grab", v.point(&"neck"), 2.0)
		v.enemy.vocal(&"death_choke"))
	s.at(t + 0.46, func() -> void:
		var on: Vector3 = _on_wall(c, v.point(&"chest"))
		s.sound(&"body_fall", on, 4.0)
		s.sound(&"impact_concrete", on, 0.0)
		v.hit(s.dir(Vector3.FORWARD), 1.0)
		CineKit.dust(on, 14, 1.0)
		s.punch(0.06, 0.6))


## Down the wall on his back, leaving a stripe. The operative steps off to
## `aside`, out of the way of it.
static func _slide_down(c: ExecContext, from: float, until: float, d: float, aside: float) -> void:
	var s: CineStage = c.stage
	var v: Puppet = c.v
	c.a.track.move(from, until + 0.1, {&"root": Vector3(aside, 0.0, d - 1.12), &"yaw": -14.0 * signf(aside)})
	c.a.track.step(from, from + 0.26, &"foot_l" if aside > 0.0 else &"foot_r", CineRef.at(Vector3(aside + 0.16 * signf(aside), 0.0, d - 1.05)))
	c.a.track.step(from + 0.24, until + 0.1, &"foot_r" if aside > 0.0 else &"foot_l", CineRef.at(Vector3(aside - 0.15 * signf(aside), 0.0, d - 1.2)))
	v.track.move(from - 0.35, from, {&"hand_l": Vector3(0.3, 0.8, 0.02), &"hand_r": Vector3(-0.3, 0.8, 0.02), &"fist_l": 0.1, &"fist_r": 0.1, &"tremble": 0.0}, &"in")
	v.track.move(from, until, {&"root": Vector3(0.0, 0.0, d - 0.19), &"hips": Vector3(0.0, 0.17, 0.02), &"hips_r": Vector3(-8.0, 0.0, 0.0), &"bend": Vector3(16.0, 0.0, 8.0), &"foot_l": Vector3(0.18, 0.05, 0.78), &"foot_r": Vector3(-0.2, 0.05, 0.7), &"toe_l": Vector3(-20.0, 20.0, 0.0), &"toe_r": Vector3(-20.0, -26.0, 0.0), &"hand_l": Vector3(0.3, 0.06, 0.2), &"hand_r": Vector3(-0.34, 0.06, 0.16)}, &"in")
	s.at(from + 0.06, func() -> void: Gore.smear(_on_wall(c, v.point(&"neck", Vector3(0.0, 0.1, 0.0))), s.dir(Vector3.FORWARD), Vector3.DOWN, 1.05, 0.26))
	s.at(until - 0.02, func() -> void:
		s.sound(&"body_fall", v.point(&"hips"), 1.0)
		s.drop(v))


## Two knees where it hurts, and the heel of his hand at the wall. His head's
## in between.
static func _wall_pin(c: ExecContext) -> void:
	var s: CineStage = c.stage
	var a: Puppet = c.a
	var v: Puppet = c.v
	_turn(c, c.wall)
	var d: float = c.wall_distance
	a.stow()
	var t: float = _come(c, Vector3(0.0, 0.0, minf(-0.6, d - 1.0)), 0.0, CinePose.stand({&"look": v.ref(&"head")}))
	s.length = t + 2.6
	s.cam.lead = 1.0
	_against(c, t, d)
	for i: int in 2:
		var at: float = t + 0.78 + 0.3 * i
		a.track.move(at - 0.2, at - 0.08, {&"foot_r": Vector3(-0.14, 0.14, -0.42), &"toe_r": Vector3(40.0, 0.0, 0.0), &"hips": Vector3(0.03, 0.95, -0.08)}, &"out")
		a.track.move(at - 0.08, at, {&"foot_r": Vector3(-0.07, 0.6, -0.02), &"toe_r": Vector3(50.0, 0.0, 0.0), &"hips": Vector3(0.03, 0.975, 0.1), &"hips_r": Vector3(-10.0, 0.0, 0.0)}, &"in")
		v.track.move(at, at + 0.07, {&"bend": Vector3(20.0, 0.0, 0.0), &"head_r": Vector3(8.0, 0.0, 0.0)}, &"out")
		v.track.move(at + 0.09, at + 0.2, {&"bend": Vector3(4.0, 0.0, 0.0), &"head_r": Vector3(-4.0, 0.0, 0.0)})
		s.at(at, func() -> void:
			s.sound(&"clinch_knee", v.point(&"hips"), 4.0)
			v.enemy.vocal(&"enemy_pain")
			Gore.spray(v.point(&"head", Vector3(0.0, 0.04, 0.12)), s.dir(Vector3(0.2, 0.1, -1.0)), 0.7 + 0.3 * i, 10)
			s.punch(0.05, 0.55))
	a.track.move(t + 1.14, t + 1.3, {&"foot_r": Vector3(-0.2, 0.0, -0.3), &"toe_r": Vector3(10.0, -14.0, 0.0), &"hips": Vector3(0.0, 0.94, 0.0), &"hips_r": Vector3.ZERO})
	a.track.move(t + 1.16, t + 1.42, {&"hand_r": Vector3(-0.34, 1.5, -0.14), &"palm_r": [Vector3(0.0, 0.0, 1.0), Vector3(0.0, 1.0, 0.0)], &"fist_r": 0.1, &"elbow_r": Vector3(-1.0, 0.1, -0.5), &"bend": Vector3(0.0, -34.0, 0.0)}, &"out")
	a.track.move(t + 1.46, t + 1.54, {&"hand_r": v.ref(&"head", Vector3(0.0, 0.09, 0.06)), &"bend": Vector3(14.0, 20.0, 0.0), &"hips": Vector3(0.0, 0.94, 0.08)}, &"in")
	a.track.move(t + 1.9, t + 2.06, {&"hand_r": Vector3(-0.34, 1.24, 0.24), &"palm_r": null, &"elbow_r": null, &"hand_l": Vector3(0.34, 1.2, 0.3), &"palm_l": null, &"fist_l": 0.0, &"bend": Vector3(4.0, 0.0, 0.0), &"hips": Vector3(0.0, 0.95, -0.04)}, &"out")
	a.track.move(t + 2.16, t + 2.32, {&"hand_r": Vector3(-0.42, 0.84, 0.16)}, &"hit")
	s.at(t + 1.54, func() -> void:
		var on: Vector3 = _on_wall(c, v.point(&"head", Vector3(0.0, 0.1, 0.0)))
		s.sound(&"exec_skull", on, 6.0)
		s.sound(&"clinch_spike", on, 2.0)
		s.sound(&"impact_concrete", on, 4.0)
		s.behead(v, s.dir(Vector3(0.0, 0.7, -0.5)) * 2.6, true, DamageInfo.Type.BLUNT)
		ExecKit.neck_fountain(c, 1.1, 1.2)
		Gore.splat(on, s.dir(Vector3.FORWARD), 0.75, Vector3.UP)
		for k: int in 6:
			var out: Vector3 = s.dir(Vector3(cos(TAU * k / 6.0), sin(TAU * k / 6.0), 0.0))
			Gore.splat(on + out * 0.34, s.dir(Vector3.FORWARD), 0.34, out)
			Gore.spray(on + s.dir(Vector3.FORWARD) * 0.08, (out + s.dir(Vector3.FORWARD) * 0.3).normalized(), 1.7, 12)
		CineKit.dust(on, 22, 1.4)
		s.punch(0.15, 1.4, Vector3(1.0, 1.0, 0.24)))
	s.slow(t + 1.55, 0.28, 0.45)
	_slide_down(c, t + 1.92, t + 2.4, d, -0.55)
	s.cam.shot(t, Vector3(1.6, 1.2, minf(-1.0, d - 1.7)), Vector3(0.0, 1.2, d - 0.6), 54.0, &"out")
	s.cam.shot(t + 0.7, Vector3(1.55, 0.95, d - 0.95), Vector3(0.0, 1.2, d - 0.45), 54.0)
	s.cam.shot(t + 1.42, Vector3(1.4, 1.35, d - 1.0), Vector3(0.0, 1.35, d - 0.4), 50.0)
	s.cam.shot(t + 1.8, Vector3(1.35, 1.3, d - 1.2), Vector3(0.0, 1.35, d - 0.35), 52.0)
	s.cam.shot(t + 2.5, Vector3(1.15, 1.2, d - 2.3), Vector3(-0.05, 1.05, d - 0.3), 58.0, &"out")


## Pinned by the throat, the muzzle under his jaw. The wall gets the rest.
static func _wall_paint(c: ExecContext) -> void:
	var s: CineStage = c.stage
	var a: Puppet = c.a
	var v: Puppet = c.v
	_turn(c, c.wall)
	var d: float = c.wall_distance
	var t: float = _come(c, Vector3(0.0, 0.0, minf(-0.6, d - 1.0)), 0.0, CinePose.low_ready({&"look": v.ref(&"head"), &"support": 0.0}))
	s.length = t + 2.45
	_against(c, t, d)
	a.track.move(t + 0.5, t + 0.78, {&"tool": CineTool.press(v.ref(&"head", Vector3(-0.02, 0.0, 0.05)), Vector3(0.12, 0.72, 0.7), 0.01), &"elbow_r": Vector3(-1.0, -0.5, 0.0), &"bend": Vector3(8.0, 8.0, 0.0)}, &"in")
	v.track.move(t + 0.74, t + 0.86, {&"head_r": Vector3(-22.0, 0.0, 8.0)}, &"out")
	v.track.move(t + 0.9, t + 1.2, {&"tremble": 5.0})
	a.track.move(t + 1.7, t + 1.86, {&"hand_l": Vector3(0.34, 1.2, 0.3), &"palm_l": null, &"fist_l": 0.0, &"bend": Vector3(4.0, 0.0, 0.0)}, &"out")
	a.track.move(t + 1.66, t + 2.0, {&"tool": CineTool.point(Vector3(0.0, -0.8, 0.6), Vector3.UP), &"hand_r": Vector3(-0.3, 1.0, 0.24), &"elbow_r": null})
	s.at(t + 0.78, func() -> void: s.sound(&"clinch_check", v.point(&"head"), -4.0))
	s.at(t + 1.24, func() -> void:
		var head: Vector3 = v.point(&"head", Vector3(0.0, 0.14, 0.0))
		var on: Vector3 = _on_wall(c, head) + Vector3.UP * 0.2
		s.fire(a, 1.3)
		s.sound(&"exec_skull", head, 3.0)
		s.behead(v, s.dir(Vector3(0.0, 1.0, 0.1)) * 4.0, true)
		ExecKit.neck_fountain(c, 1.2, 1.3)
		Gore.splat(on, s.dir(Vector3.FORWARD), 0.8, Vector3.UP)
		for k: int in 5:
			var out: Vector3 = s.dir(Vector3(lerpf(-0.6, 0.6, k / 4.0), 1.0, 0.0)).normalized()
			Gore.splat(on + out * 0.42, s.dir(Vector3.FORWARD), 0.34, out)
			Gore.spray(head, (out + s.dir(Vector3.FORWARD) * 0.2).normalized(), 2.0, 14)
		s.punch(0.12, 1.0, Vector3(0.9, 1.0, 0.18)))
	s.slow(t + 1.25, 0.28, 0.45)
	_slide_down(c, t + 1.74, t + 2.22, d, 0.55)
	s.cam.lead = -1.0
	s.cam.shot(t, Vector3(1.6, 1.2, minf(-1.0, d - 1.7)), Vector3(0.0, 1.2, d - 0.6), 54.0, &"out")
	s.cam.shot(t + 0.7, Vector3(1.45, 1.05, d - 0.8), Vector3(0.0, 1.35, d - 0.4), 52.0)
	s.cam.shot(t + 1.24, Vector3(1.2, 1.15, d - 0.85), Vector3(0.0, 1.5, d - 0.35), 48.0)
	s.cam.shot(t + 2.4, Vector3(1.1, 1.2, d - 2.3), Vector3(-0.05, 1.1, d - 0.3), 58.0, &"out")


# ------------------------------------------------------------------ an edge

## A crate, a table, a low wall: anything with a corner. His face on the top
## of it, once to hold him there, once more with an elbow behind it.
static func _edge_slam(c: ExecContext) -> void:
	var s: CineStage = c.stage
	var a: Puppet = c.a
	var v: Puppet = c.v
	_turn(c, c.edge)
	var d: float = c.edge_distance
	var h: float = c.edge_height
	a.stow()
	s.cam.lead = 1.0
	var t: float = _come(c, Vector3(-0.44, 0.0, d - 0.72), 24.0, CinePose.stand({&"look": v.ref(&"head")}))
	s.length = t + 2.5
	# Collar and hair, up off his knees and over.
	a.track.move(t - 0.14, t + 0.08, {&"hand_l": v.ref(&"head", NAPE), &"palm_l": [Vector3(0.0, -0.3, 1.0), Vector3(-0.2, 1.0, 0.2)], &"fist_l": 0.7, &"elbow_l": Vector3(1.0, 0.4, -0.3), &"bend": Vector3(16.0, -10.0, 0.0), &"hips": Vector3(0.0, 0.9, 0.0), &"hand_r": Vector3(-0.32, 1.0, 0.1), &"fist_r": 0.9}, &"hit")
	_knees(c, t + 0.3, 0.0)
	# Bent at the hips over the top of it: his face gets there when his back is
	# about level. Lower things take him from his knees.
	var stand: float = clampf(inverse_lerp(0.55, 1.05, h), 0.0, 1.0)
	var hip: float = lerpf(0.5, 0.86, stand)
	var far: float = lerpf(0.5, 0.56, stand)
	var up: Dictionary = {&"root": Vector3(0.0, 0.0, d - far), &"hips": Vector3(0.0, hip, 0.0), &"bend": Vector3(-6.0, 0.0, 0.0), &"neck_r": Vector3(-16.0, 0.0, 0.0), &"head_r": Vector3(-18.0, 0.0, 0.0),
		&"hand_l": CineRef.at(Vector3(0.36, h + 0.02, d + 0.06)), &"hand_r": CineRef.at(Vector3(-0.34, h + 0.02, d + 0.06)), &"palm_l": [Vector3(0.0, -1.0, 0.0), Vector3(0.0, 0.0, 1.0)], &"palm_r": [Vector3(0.0, -1.0, 0.0), Vector3(0.0, 0.0, 1.0)], &"elbow_l": Vector3(1.0, 0.3, -0.3), &"elbow_r": Vector3(-1.0, 0.3, -0.3), &"fist_l": 0.0, &"fist_r": 0.0}
	if stand > 0.4:
		up.merge({&"hips_r": Vector3(10.0, 0.0, 0.0), &"foot_l": Vector3(0.14, 0.0, -0.1), &"foot_r": Vector3(-0.15, 0.0, -0.3), &"toe_l": Vector3(6.0, 8.0, 0.0), &"toe_r": Vector3(26.0, -8.0, 0.0), &"knee_l": 0.0, &"knee_r": 0.0}, true)
	v.track.move(t + 0.06, t + 0.38, up)
	# How far he has to fold to put his face on it.
	var trunk: float = lerpf(0.68, 0.74, stand)
	var fold: float = rad_to_deg(acos(clampf((h + 0.06 - hip) / trunk, -0.2, 0.96)))
	var down: Dictionary = {&"bend": Vector3(fold * 0.74, 0.0, 0.0), &"hips_r": Vector3(fold * 0.26, 0.0, 0.0), &"neck_r": Vector3(6.0, 0.0, 0.0), &"head_r": Vector3(0.0, 0.0, 0.0)}
	v.track.move(t + 0.54, t + 0.62, down, &"in")
	v.track.move(t + 0.68, t + 0.94, {&"bend": Vector3(fold * 0.3, 0.0, 0.0), &"hips_r": Vector3(fold * 0.1, 0.0, 0.0), &"neck_r": Vector3(-24.0, 0.0, 0.0), &"head_r": Vector3(-20.0, 0.0, 0.0)}, &"out")
	v.track.move(t + 1.02, t + 1.1, down, &"in")
	a.track.move(t + 0.38, t + 0.52, {&"bend": Vector3(4.0, -4.0, 0.0), &"hips": Vector3(0.0, 0.93, -0.04)}, &"out")
	a.track.move(t + 0.54, t + 0.62, {&"bend": Vector3(38.0, -16.0, 0.0), &"hips": Vector3(0.0, 0.84, 0.06)}, &"in")
	a.track.move(t + 0.68, t + 0.94, {&"bend": Vector3(4.0, -4.0, 0.0), &"hips": Vector3(0.0, 0.93, -0.04)}, &"out")
	a.track.move(t + 1.02, t + 1.1, {&"bend": Vector3(38.0, -16.0, 0.0), &"hips": Vector3(0.0, 0.84, 0.06)}, &"in")
	# Holds him there, and the elbow goes up.
	a.track.move(t + 1.2, t + 1.44, {&"hand_r": Vector3(-0.3, 1.66, 0.1), &"fist_r": 1.0, &"elbow_r": Vector3(-0.5, 0.6, 1.0), &"bend": Vector3(14.0, 26.0, 0.0), &"hips": Vector3(0.0, 0.95, -0.02), &"palm_l": null, &"hand_l": v.ref(&"chest", Vector3(0.0, 0.12, -0.15))}, &"out")
	a.track.move(t + 1.48, t + 1.57, {&"hand_r": Vector3(0.06, 1.02, 0.3), &"elbow_r": Vector3(-0.3, -1.0, 0.8), &"bend": Vector3(52.0, -18.0, 0.0), &"hips": Vector3(0.0, 0.76, 0.1)}, &"in")
	a.track.move(t + 1.95, t + 2.3, {&"hand_r": Vector3(-0.32, 0.92, 0.12), &"hand_l": Vector3(0.32, 0.92, 0.12), &"elbow_l": null, &"elbow_r": null, &"fist_l": 0.2, &"bend": Vector3(6.0, 0.0, 0.0), &"hips": Vector3(0.0, 0.95, 0.0)})
	s.at(t + 0.08, func() -> void: s.sound(&"exec_grab", v.point(&"head")))
	for i: int in 3:
		var last: bool = i == 2
		s.at(t + (1.57 if last else 0.62 + 0.48 * i), func() -> void:
			var face: Vector3 = v.point(&"head", Vector3(0.0, 0.08, 0.06))
			var on: Vector3 = s.xf.affine_inverse() * face
			on = s.world(Vector3(on.x, h + 0.01, maxf(on.z, d + 0.05)))
			s.sound(&"body_fall", on, 2.0)
			s.sound(&"exec_skull", on, 5.0 if last else 0.0)
			Gore.splat(on, Vector3.UP, 0.26 + 0.14 * i, s.dir(Vector3.BACK))
			for k: int in 3 + i:
				Gore.spray(on + Vector3.UP * 0.05, (Vector3.RIGHT.rotated(Vector3.UP, TAU * k / (3.0 + i)) + Vector3.UP * 0.4).normalized(), 0.9 + 0.5 * i, 10)
			v.enemy.body.set_bloodied(0.35 * (i + 1))
			if last:
				s.sound(&"clinch_crunch", on, 4.0)
				s.behead(v, s.dir(Vector3(0.0, 0.7, 1.0)) * 3.0, true, DamageInfo.Type.BLUNT)
				ExecKit.neck_fountain(c, 1.0, 1.2)
				# Down the front of it.
				Gore.smear(s.world(Vector3(0.0, h - 0.04, d - 0.005)), s.dir(Vector3.FORWARD), Vector3.DOWN, minf(h * 0.7, 0.6), 0.22)
			else:
				v.enemy.vocal(&"enemy_pain")
			s.punch(0.14 if last else 0.06, 1.2 if last else 0.6, Vector3(1.0, 1.0, 0.2)))
	s.slow(t + 1.58, 0.28, 0.45)
	s.at(t + 1.86, func() -> void: s.drop(v, s.dir(Vector3.FORWARD) * 0.5))
	s.cam.shot(t, Vector3(1.6, 1.35, d - 1.6), Vector3(-0.1, 1.05, d - 0.4), 54.0, &"out")
	s.cam.shot(t + 0.62, Vector3(1.5, h + 0.45, d - 0.2), Vector3(-0.1, h + 0.2, d - 0.2), 54.0)
	s.cam.shot(t + 1.2, Vector3(1.3, h + 0.35, d + 0.5), Vector3(-0.1, h + 0.25, d - 0.15), 52.0)
	s.cam.shot(t + 1.6, Vector3(1.2, h + 0.3, d + 0.7), Vector3(-0.1, h + 0.25, d - 0.15), 50.0)
	s.cam.shot(t + 2.4, Vector3(1.7, h + 0.6, d + 0.6), Vector3(-0.1, h - 0.1, d - 0.4), 58.0, &"out")


# ------------------------------------------------------------------ the campfire

## Red Teak's cooking fire, and his face in it.
static func _fire_face(c: ExecContext) -> void:
	var s: CineStage = c.stage
	var a: Puppet = c.a
	var v: Puppet = c.v
	var way: Vector3 = c.fire - s.xf.origin
	way.y = 0.0
	_turn(c, way.normalized())
	var d: float = way.length()
	var hot: Color = Color(1.0, 0.55, 0.2)
	a.stow()
	var t: float = _come(c, Vector3(-0.3, 0.0, minf(-0.3, d - 1.3)), 10.0, CinePose.stand({&"look": v.ref(&"head")}))
	s.length = t + 2.75
	var lamp: OmniLight3D = CineKit.lamp(c, hot, 4.5)
	a.track.move(t - 0.14, t + 0.08, {&"hand_l": v.ref(&"head", NAPE), &"palm_l": [Vector3(0.0, -0.3, 1.0), Vector3(-0.2, 1.0, 0.2)], &"fist_l": 0.7, &"elbow_l": Vector3(1.0, 0.4, -0.3), &"bend": Vector3(18.0, -8.0, 0.0), &"hips": Vector3(0.0, 0.88, 0.0), &"hand_r": Vector3(-0.32, 1.0, 0.1), &"fist_r": 0.8}, &"hit")
	# Dragged to it on his knees.
	_knees(c, t + 0.3, 0.0)
	var there: float = d - 0.78
	v.track.move(t + 0.12, t + 0.55, {&"root": Vector3(0.0, 0.0, there), &"bend": Vector3(10.0, 0.0, 0.0), &"hand_l": Vector3(0.34, 0.8, 0.3), &"hand_r": Vector3(-0.34, 0.8, 0.3), &"elbow_l": null, &"elbow_r": null, &"fist_l": 0.0, &"fist_r": 0.0})
	a.track.move(t + 0.12, t + 0.55, {&"root": Vector3(-0.3, 0.0, there - 0.22)})
	a.track.step(t + 0.12, t + 0.34, &"foot_l", CineRef.at(Vector3(-0.12, 0.0, there)))
	a.track.step(t + 0.32, t + 0.54, &"foot_r", CineRef.at(Vector3(-0.5, 0.0, there - 0.36)))
	# Held off it for a moment.
	v.track.move(t + 0.55, t + 0.7, {&"bend": Vector3(24.0, 0.0, 0.0), &"neck_r": Vector3(-24.0, 0.0, 0.0), &"head_r": Vector3(-16.0, 0.0, 0.0), &"tremble": 4.0, &"hand_l": Vector3(0.36, 0.3, 0.62), &"hand_r": Vector3(-0.36, 0.3, 0.62), &"palm_l": [Vector3(0.0, -1.0, 0.0), Vector3(0.0, 0.0, 1.0)], &"palm_r": [Vector3(0.0, -1.0, 0.0), Vector3(0.0, 0.0, 1.0)]}, &"out")
	a.track.move(t + 0.94, t + 1.06, {&"bend": Vector3(66.0, -10.0, 0.0), &"hips": Vector3(0.02, 0.6, 0.06), &"hips_r": Vector3(18.0, 0.0, 0.0)}, &"in")
	v.track.move(t + 0.94, t + 1.06, {&"hips": Vector3(0.0, 0.5, 0.1), &"hips_r": Vector3(36.0, 0.0, 0.0), &"bend": Vector3(76.0, 0.0, 0.0), &"neck_r": Vector3(-6.0, 0.0, 0.0), &"head_r": Vector3(-12.0, 0.0, 0.0)}, &"in")
	v.track.move(t + 1.1, t + 1.5, {&"tremble": 13.0})
	v.track.move(t + 1.8, t + 2.0, {&"tremble": 0.0})
	# A boot on the back of his neck to finish.
	a.track.move(t + 1.5, t + 1.72, {&"foot_r": Vector3(-0.02, 0.66, 0.3), &"toe_r": Vector3(-14.0, 0.0, 0.0), &"hips": Vector3(0.0, 0.96, -0.04), &"hips_r": Vector3.ZERO, &"bend": Vector3(12.0, 0.0, 0.0), &"hand_l": Vector3(0.42, 1.1, 0.12), &"palm_l": null, &"fist_l": 0.2, &"elbow_l": null}, &"out")
	a.track.move(t + 1.8, t + 1.88, {&"foot_r": v.ref(&"head", Vector3(0.0, 0.08, -0.1)), &"toe_r": Vector3(4.0, 0.0, 0.0), &"hips": Vector3(0.0, 0.88, 0.1), &"bend": Vector3(20.0, 0.0, 0.0)}, &"in")
	a.track.move(t + 2.3, t + 2.6, {&"foot_r": Vector3(-0.18, 0.0, -0.1), &"toe_r": Vector3(0.0, -12.0, 0.0), &"hips": Vector3(0.0, 0.96, 0.0), &"bend": Vector3(4.0, 0.0, 0.0), &"hand_l": Vector3(0.3, 0.9, 0.1), &"hand_r": Vector3(-0.3, 0.9, 0.1)})
	s.at(t + 0.08, func() -> void:
		s.sound(&"exec_grab", v.point(&"head"))
		v.enemy.vocal(&"enemy_pain"))
	s.at(t + 1.05, func() -> void:
		var head: Vector3 = v.point(&"head", Vector3(0.0, 0.08, 0.06))
		s.sound(&"body_fall", head, 3.0)
		v.enemy.vocal(&"death_scream")
		CineKit.sparks(head, Vector3.UP, hot, 34, 2.6)
		CineKit.smoke(head, 10, 0.3)
		s.punch(0.08, 0.8))
	s.during(t + 1.05, s.length, func(_k: float, _d: float) -> void:
		var head: Vector3 = v.point(&"head", Vector3(0.0, 0.08, 0.04))
		var on: float = clampf((s.t - t - 1.05) / 0.7, 0.0, 1.0)
		v.enemy.body.set_char(on * 0.8)
		lamp.global_position = c.fire + Vector3.UP * 0.35
		lamp.light_energy = randf_range(3.0, 6.0)
		if randf() < 0.5:
			Fx._emit(&"flame", head, Vector3.UP, Color(1.0, 0.6, 0.25), 3, 0.7)
		if randf() < 0.25:
			CineKit.smoke(head + Vector3.UP * 0.2, 3, 0.2))
	s.at(t + 1.88, func() -> void:
		var head: Vector3 = v.point(&"head", Vector3(0.0, 0.08, 0.0))
		s.sound(&"exec_skull", head, 5.0)
		s.sound(&"clinch_crunch", head, 3.0)
		CineKit.sparks(head, Vector3.UP, hot, 44, 3.4)
		s.behead(v, s.dir(Vector3(0.0, 0.8, 0.5)) * 3.0, true, DamageInfo.Type.BLUNT)
		s.punch(0.14, 1.3, Vector3(1.0, 1.0, 0.22)))
	s.slow(t + 1.89, 0.3, 0.42)
	s.at(t + 2.0, func() -> void: s.drop(v))
	s.cam.shot(t, Vector3(1.7, 1.2, -0.9), Vector3(0.0, 1.0, 0.1), 54.0, &"out")
	# Low, from the side: under the pot.
	s.cam.shot(t + 0.8, Vector3(1.7, 0.5, d - 0.5), Vector3(-0.1, 0.65, d - 0.5), 54.0)
	s.cam.shot(t + 1.4, Vector3(1.55, 0.36, d - 0.25), Vector3(-0.1, 0.5, d - 0.4), 52.0)
	s.cam.shot(t + 1.9, Vector3(1.7, 0.36, d - 0.2), Vector3(-0.1, 0.6, d - 0.45), 54.0)
	s.cam.shot(t + 2.7, Vector3(2.0, 0.6, d + 0.1), Vector3(-0.1, 0.7, d - 0.5), 56.0, &"out")


# ------------------------------------------------------------------ the ground

## The stage along the man, his head at +Z.
static func _along_him(c: ExecContext) -> void:
	var way: Vector3 = c.victim.global_basis.z
	way.y = 0.0
	_turn(c, way.normalized())


## A knee in his back and his face in the ground until there isn't one.
static func _prone_grind(c: ExecContext) -> void:
	var s: CineStage = c.stage
	var a: Puppet = c.a
	var v: Puppet = c.v
	_along_him(c)
	a.stow()
	var t: float = _come(c, Vector3(-0.22, 0.0, -0.05), 0.0, CinePose.stand({&"look": v.ref(&"head")}))
	s.length = t + 2.45
	a.track.move(t - 0.12, t + 0.14, {&"hips": Vector3(0.12, 0.5, 0.0), &"hips_r": Vector3(16.0, 0.0, 0.0), &"bend": Vector3(44.0, 0.0, 0.0), &"foot_l": Vector3(0.52, 0.0, 0.1), &"foot_r": Vector3(-0.16, 0.0, -0.28), &"toe_r": Vector3(46.0, 0.0, 0.0), &"knee_l": 20.0,
		&"hand_r": v.ref(&"head", Vector3(0.0, 0.13, -0.09)), &"palm_r": [Vector3(0.0, -0.5, 0.6), Vector3(0.0, 0.6, 0.8)], &"fist_r": 0.6, &"hand_l": v.ref(&"chest", Vector3(0.06, 0.16, -0.14)), &"fist_l": 0.3}, &"in")
	v.track.key(0.0, ExecKit.on_face({&"neck_r": Vector3(-14.0, 0.0, 0.0), &"head_r": Vector3(-14.0, 0.0, 0.0)}))
	v.track.move(0.05, t, {&"hand_l": Vector3(0.3, 0.05, 0.8), &"foot_r": Vector3(-0.26, 0.02, -0.66)})
	v.track.move(t + 0.02, t + 0.16, {&"hand_l": Vector3(0.46, 0.05, 0.56), &"foot_r": Vector3(-0.2, 0.02, -0.92)})
	var hits: Array[float] = [t + 0.5, t + 0.86, t + 1.36]
	for i: int in 3:
		var at: float = hits[i]
		var last: bool = i == 2
		var back: float = 0.34 if last else 0.24
		a.track.move(at - back, at - 0.09, {&"bend": Vector3(26.0, 0.0, 0.0), &"hips": Vector3(0.12, 0.54, -0.06)}, &"out")
		a.track.move(at - 0.09, at, {&"bend": Vector3(56.0, 0.0, 0.0), &"hips": Vector3(0.12, 0.47, 0.06)}, &"in")
		v.track.move(at - back, at - 0.09, {&"bend": Vector3(-26.0, 0.0, 0.0), &"neck_r": Vector3(-34.0, 0.0, 0.0), &"head_r": Vector3(-34.0, 0.0, 0.0)}, &"out")
		v.track.move(at - 0.09, at, {&"bend": Vector3.ZERO, &"neck_r": Vector3(4.0, 0.0, 0.0), &"head_r": Vector3(-4.0, 0.0, 0.0)}, &"in")
		s.at(at, func() -> void:
			var face: Vector3 = v.point(&"head", Vector3(0.0, 0.08, 0.1))
			var on: Vector3 = Vector3(face.x, s.floor_under(face) + 0.01, face.z)
			s.sound(&"exec_skull", on, 5.0 if last else 1.0)
			s.sound(&"impact_concrete", on, 0.0)
			Gore.splat(on, Vector3.UP, 0.35 + 0.2 * i, s.dir(Vector3.BACK))
			for k: int in 3 + i:
				Gore.spray(on + Vector3.UP * 0.05, (Vector3.RIGHT.rotated(Vector3.UP, TAU * k / (3.0 + i)) + Vector3.UP * 0.35).normalized(), 0.9 + 0.5 * i, 10)
			v.enemy.body.set_bloodied(0.35 * (i + 1))
			if last:
				s.sound(&"clinch_crunch", on, 4.0)
				s.behead(v, s.dir(Vector3(0.0, 0.6, 0.8)) * 2.5, true, DamageInfo.Type.BLUNT)
				ExecKit.neck_fountain(c, 1.0, 1.2)
				Gore.smear(on, Vector3.UP, s.dir(Vector3.BACK), 0.8, 0.3)
			else:
				v.enemy.vocal(&"enemy_pain")
			CineKit.dust(on, 8, 0.7)
			s.punch(0.14 if last else 0.06, 1.2 if last else 0.6, Vector3(1.0, 1.0, 0.2)))
	s.at(t + 0.14, func() -> void:
		s.sound(&"clinch_knee", v.point(&"chest"), 2.0)
		v.hit(Vector3.DOWN, 0.8)
		s.cam.shake(0.25))
	s.slow(t + 1.37, 0.3, 0.45)
	s.at(t + 1.5, func() -> void: s.drop(v))
	a.track.move(t + 1.66, t + 2.1, {&"hips": Vector3(0.0, 0.94, 0.0), &"hips_r": Vector3.ZERO, &"bend": Vector3(12.0, 0.0, 0.0), &"foot_l": Vector3(0.52, 0.0, 0.02), &"toe_r": Vector3(0.0, -12.0, 0.0), &"knee_l": 6.0, &"hand_r": Vector3(-0.3, 1.06, 0.36), &"palm_r": null, &"fist_r": 0.0, &"hand_l": Vector3(0.34, 0.92, 0.14)})
	a.track.move(t + 2.16, t + 2.3, {&"hand_r": Vector3(-0.42, 0.84, 0.14)}, &"hit")
	s.at(t + 2.28, func() -> void: s.sound(&"exec_flick", a.point(&"hand.R")))
	s.cam.shot(t, Vector3(2.2, 0.8, -0.3), Vector3(0.0, 0.7, 0.1), 54.0, &"out")
	s.cam.shot(t + 0.8, Vector3(1.35, 0.42, 1.35), Vector3(0.0, 0.42, 0.45), 52.0)
	s.cam.shot(t + 1.36, Vector3(0.95, 0.34, 1.6), Vector3(0.0, 0.42, 0.45), 48.0)
	s.cam.shot(t + 2.4, Vector3(1.4, 0.6, 2.0), Vector3(0.0, 0.7, 0.3), 56.0, &"out")


## A boot between his shoulders and both hands under his chin. It takes two
## goes: the first breaks it, the second keeps it.
static func _prone_wrench(c: ExecContext) -> void:
	var s: CineStage = c.stage
	var a: Puppet = c.a
	var v: Puppet = c.v
	_along_him(c)
	a.stow()
	var t: float = _come(c, Vector3(0.0, 0.0, 0.02), 0.0, CinePose.stand({&"look": v.ref(&"head")}))
	s.length = t + 2.5
	# Astride him, a boot on his spine.
	a.track.move(t - 0.12, t + 0.12, {&"foot_l": Vector3(0.3, 0.0, 0.02), &"foot_r": v.ref(&"chest", Vector3(0.0, 0.06, -0.15)), &"toe_r": Vector3(-14.0, 0.0, 0.0), &"hips": Vector3(0.05, 0.84, -0.02), &"bend": Vector3(34.0, 0.0, 0.0), &"hand_l": Vector3(0.24, 0.72, 0.56), &"hand_r": Vector3(-0.24, 0.72, 0.56)}, &"in")
	a.track.move(t + 0.16, t + 0.38, {&"hips": Vector3(0.05, 0.68, 0.0), &"hips_r": Vector3(14.0, 0.0, 0.0), &"bend": Vector3(56.0, 0.0, 0.0), &"hand_l": v.ref(&"head", Vector3(0.05, -0.01, 0.08)), &"hand_r": v.ref(&"head", Vector3(-0.05, -0.01, 0.08)), &"fist_l": 0.7, &"fist_r": 0.7, &"elbow_l": Vector3(1.0, 0.2, -0.2), &"elbow_r": Vector3(-1.0, 0.2, -0.2)}, &"in")
	a.track.move(t + 0.44, t + 0.98, {&"hips": Vector3(0.05, 0.76, -0.16), &"bend": Vector3(24.0, 0.0, 0.0)})
	a.track.move(t + 1.0, t + 1.08, {&"hips": Vector3(0.05, 0.8, -0.26), &"bend": Vector3(4.0, 0.0, 0.0), &"hips_r": Vector3.ZERO}, &"in")
	# And again, with his back in it.
	a.track.move(t + 1.24, t + 1.4, {&"bend": Vector3(16.0, 0.0, 0.0), &"hips": Vector3(0.05, 0.74, -0.18)}, &"out")
	a.track.move(t + 1.48, t + 1.6, {&"bend": Vector3(-14.0, 0.0, 0.0), &"hips": Vector3(0.05, 0.9, -0.24), &"hand_l": Vector3(0.1, 1.3, 0.34), &"hand_r": Vector3(-0.1, 1.3, 0.34)}, &"in")
	a.track.move(t + 1.95, t + 2.3, {&"hand_l": Vector3(0.3, 0.9, 0.12), &"hand_r": Vector3(-0.3, 0.9, 0.12), &"elbow_l": null, &"elbow_r": null, &"fist_l": 0.3, &"fist_r": 0.3, &"bend": Vector3(8.0, 0.0, 0.0), &"hips": Vector3(0.04, 0.95, 0.0)})
	v.track.key(0.0, ExecKit.on_face({&"neck_r": Vector3(-14.0, 0.0, 0.0), &"head_r": Vector3(-14.0, 0.0, 0.0)}))
	v.track.move(t + 0.08, t + 0.14, {&"bend": Vector3(2.0, 0.0, 0.0), &"neck_r": Vector3(-20.0, 0.0, 0.0)}, &"out")
	v.track.move(t + 0.44, t + 0.98, {&"bend": Vector3(-38.0, 0.0, 0.0), &"neck_r": Vector3(-30.0, 0.0, 0.0), &"head_r": Vector3(-30.0, 0.0, 0.0), &"hand_l": a.ref(&"hand.L", Vector3(0.0, -0.05, 0.0)), &"hand_r": Vector3(-0.42, 0.05, 0.44), &"tremble": 5.0, &"foot_l": Vector3(0.18, 0.14, -0.9), &"foot_r": Vector3(-0.2, 0.05, -0.92)})
	v.track.move(t + 1.0, t + 1.08, {&"bend": Vector3(-46.0, 0.0, 0.0), &"neck_r": Vector3(-46.0, 10.0, 0.0), &"head_r": Vector3(-44.0, 12.0, 0.0), &"tremble": 0.0}, &"in")
	v.track.move(t + 1.12, t + 1.3, {&"hand_l": Vector3(0.44, 0.05, 0.4), &"foot_l": Vector3(0.16, 0.02, -0.98), &"fist_l": 0.0}, &"in")
	s.at(t + 0.1, func() -> void:
		s.sound(&"clinch_knee", v.point(&"chest"), 3.0)
		v.hit(Vector3.DOWN, 0.9)
		v.enemy.vocal(&"enemy_pain")
		s.cam.shake(0.3))
	s.at(t + 0.4, func() -> void:
		s.sound(&"exec_grab", v.point(&"head"))
		v.enemy.vocal(&"death_choke"))
	s.at(t + 1.07, func() -> void:
		s.sound(&"clinch_crunch", v.point(&"neck"), 6.0)
		s.sound(&"exec_skull", v.point(&"neck"), -2.0)
		s.kill(v, &"head", Vector3.UP, DamageInfo.Type.BLUNT)
		s.open_wound(v, &"neck", Vector3(0.0, 0.03, 0.07), Vector3(0.0, 0.2, 1.0), 0.9, 0.6)
		s.punch(0.1, 0.7))
	s.at(t + 1.57, func() -> void:
		var neck: Vector3 = v.point(&"neck", Vector3(0.0, 0.06, 0.0))
		s.sound(&"gore_sever", neck, 6.0)
		s.sound(&"axe_wrench", neck, 2.0)
		s.close_wounds(v)
		s.behead(v, s.dir(Vector3(0.12, 1.0, -0.12)) * 4.2, false, DamageInfo.Type.BLUNT)
		ExecKit.neck_fountain(c, 1.6, 1.3)
		Gore.spray(neck, s.dir(Vector3(0.0, 0.7, 0.8)), 2.4, 34)
		s.punch(0.12, 1.0, Vector3(1.0, 1.0, 0.22)))
	s.slow(t + 1.58, 0.28, 0.5)
	s.at(t + 1.7, func() -> void: s.drop(v))
	s.cam.shot(t, Vector3(2.3, 0.75, 0.0), Vector3(0.0, 0.65, 0.15), 54.0, &"out")
	s.cam.shot(t + 0.9, Vector3(1.4, 0.45, 1.25), Vector3(0.0, 0.62, 0.3), 54.0)
	s.cam.shot(t + 1.55, Vector3(0.9, 0.4, 1.75), Vector3(0.0, 0.75, 0.25), 52.0)
	s.cam.shot(t + 2.4, Vector3(1.2, 0.6, 2.2), Vector3(0.0, 0.8, 0.2), 54.0, &"out")
