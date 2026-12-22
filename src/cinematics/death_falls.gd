class_name DeathFalls
extends RefCounted
## How the operative goes down (docs/design.md §5.11): one per way of being
## killed. Each writes what the hit does to him and then `_finish`es on his
## knees, on his back or limp, whichever the finisher asked for
## (DeathContext.ends). He faces +Z; a blow sends him to -Z.

static var _all: Array[DeathAct] = []


static func all() -> Array[DeathAct]:
	if _all.is_empty():
		_all = [
			DeathAct.make(&"tumble", func(c: DeathContext) -> bool: return c.airborne or c.sliding, _tumble, 50.0),
			DeathAct.make(&"over_edge", func(c: DeathContext) -> bool: return c.edge, _over_edge, 30.0),
			DeathAct.make(&"blown_up", func(c: DeathContext) -> bool: return c.hurt.kind == &"blast", _blown_up, 20.0),
			DeathAct.make(&"burning", func(c: DeathContext) -> bool: return c.hurt.kind == &"fire", _burning, 20.0),
			DeathAct.make(&"hacked", func(c: DeathContext) -> bool: return c.hurt.kind == &"melee" and not _fists(c), _hacked, 10.0),
			DeathAct.make(&"floored", _fists, _floored, 20.0),
			DeathAct.make(&"mauled", func(c: DeathContext) -> bool: return c.hurt.kind == &"dog", _mauled, 20.0),
			DeathAct.make(&"cut_down", func(c: DeathContext) -> bool: return c.hurt.kind == &"saw", _cut_down, 20.0),
			DeathAct.make(&"blasted", func(c: DeathContext) -> bool: return c.shotgun() or _heavy(c), _blasted, 12.0),
			DeathAct.make(&"headshot", func(c: DeathContext) -> bool: return _shot(c) and c.zone() == &"head", _headshot, 12.0),
			DeathAct.make(&"throat", func(c: DeathContext) -> bool: return _small(c) and c.zone() in [&"neck", &"chest"], _throat, 1.3),
			DeathAct.make(&"gut_shot", func(c: DeathContext) -> bool: return _small(c) and c.zone() in [&"chest", &"belly", &"legs"], _gut_shot, 1.6),
			DeathAct.make(&"riddled", func(c: DeathContext) -> bool: return _small(c) and c.is_auto(), _riddled, 4.0),
		]
	return _all


static func find(id: StringName) -> DeathAct:
	for f: DeathAct in all():
		if f.id == id:
			return f
	return null


static func _shot(c: DeathContext) -> bool:
	return c.hurt.kind == &"shot"


## A round that drops him where he stands. A shotgun, a .44 or a cannon throws him.
static func _small(c: DeathContext) -> bool:
	return _shot(c) and not c.shotgun() and not _heavy(c)


static func _heavy(c: DeathContext) -> bool:
	return _shot(c) and c.hurt.weapon != null and c.hurt.weapon.resource_path.get_file().get_basename() in ["magnum44", "autocannon_20mm", "rail_cannon"]


## A boss's fists and boots, not a blade.
static func _fists(c: DeathContext) -> bool:
	return c.hurt.kind == &"melee" and c.enemy != null and not c.enemy.config.melee


# ------------------------------------------------------------------ parts of a fall

## On his feet, his gun up at whoever's killing him.
static func _stand(c: DeathContext, more: Dictionary = {}) -> void:
	var pose: Dictionary = CinePose.low_ready({&"hand_r": Vector3(-0.15, 1.17, 0.25), &"tool": CineTool.point(Vector3(0.05, 0.0, 1.0)), &"bend": Vector3(6.0, 0.0, 0.0)})
	pose.merge(more, true)
	c.a.track.key(0.0, pose)


## The end of every fall. `root` is where his feet are when he starts to go.
static func _finish(c: DeathContext, t0: float, t1: float, root: Vector3, v: Vector3 = Vector3(0.0, 0.0, -0.5)) -> void:
	match c.ends:
		DeathContext.Ends.KNEES:
			_knees(c, t0, t1, root)
		DeathContext.Ends.BACK:
			_onto_back(c, t0, t1, root)
		_:
			_limp(c, lerpf(t0, t1, 0.35), v, root)
			# The knees go first.
			c.a.track.move(t0, lerpf(t0, t1, 0.4), {&"hips": Vector3(0.0, 0.76, 0.0), &"bend": Vector3(20.0, 6.0, 4.0), &"head_r": Vector3(18.0, 0.0, 8.0)}, &"in")


static func _knees(c: DeathContext, t0: float, t1: float, root: Vector3) -> void:
	var tr: PoseTrack = c.a.track
	var hit: float = lerpf(t0, t1, 0.62)
	tr.move(t0, hit, {&"hips": Vector3(0.0, 0.5, 0.05), &"hips_r": Vector3(4.0, 0.0, 0.0),
			&"foot_l": Vector3(0.13, -0.05, -0.58), &"foot_r": Vector3(-0.14, -0.05, -0.62),
			&"toe_l": Vector3(80.0, 0.0, 0.0), &"toe_r": Vector3(80.0, 0.0, 0.0), &"knee_l": 12.0, &"knee_r": -12.0}, &"in")
	tr.move(t0, t1, {&"root": root + Vector3(0.0, 0.0, 0.12)})
	# Sits back on his heels as the breath goes out of him.
	tr.move(hit, t1 + 0.15, {&"hips": Vector3(0.0, 0.41, -0.12)}, &"over")
	tr.move(hit, t1, {&"bend": Vector3(18.0, 0.0, 5.0), &"head_r": Vector3(16.0, 0.0, 6.0)}, &"over")
	tr.move(t0, t1, {&"support": 0.0, &"hand_l": Vector3(0.3, 0.4, 0.12), &"hand_r": Vector3(-0.31, 0.38, 0.1), &"fist_l": 0.25, &"fist_r": 0.25,
			&"elbow_l": null, &"elbow_r": null})
	c.stage.at(hit, func() -> void: _thud(c, 0.22, -3.0))
	c.down = t1
	c.spot = root + Vector3(0.0, 0.0, 0.05)


static func _onto_back(c: DeathContext, t0: float, t1: float, root: Vector3, slide: float = 0.15) -> void:
	var tr: PoseTrack = c.a.track
	var hit: float = lerpf(t0, t1, 0.72)
	var back: float = minf(0.62, maxf(c.behind - 1.35, 0.1))
	tr.move(t0, hit, {&"root": root + Vector3(0.0, 0.0, -back), &"hips": Vector3(0.0, 0.14, 0.1), &"hips_r": Vector3(-84.0, 0.0, 0.0), &"bend": Vector3(12.0, 0.0, 0.0),
			&"neck_r": Vector3(20.0, 0.0, 0.0), &"head_r": Vector3(14.0, 0.0, 0.0)}, &"in")
	tr.move(t0, hit, {&"foot_l": Vector3(0.2, 0.22, 0.75), &"foot_r": Vector3(-0.22, 0.34, 0.68), &"toe_l": Vector3(-30.0, 14.0, 0.0), &"toe_r": Vector3(-26.0, -14.0, 0.0)}, &"in")
	tr.move(t0, hit, {&"support": 0.0, &"hand_l": Vector3(0.52, 0.72, 0.1), &"hand_r": Vector3(-0.54, 0.76, 0.15), &"fist_l": 0.05, &"fist_r": 0.05,
			&"elbow_l": Vector3(1.0, -0.5, 0.0), &"elbow_r": Vector3(-1.0, -0.5, 0.0)}, &"io")
	# The floor.
	tr.move(hit, t1, {&"root": root + Vector3(0.0, 0.0, -back - slide), &"foot_l": Vector3(0.2, 0.0, 0.72), &"foot_r": Vector3(-0.26, 0.0, 0.5),
			&"toe_l": Vector3(-8.0, 24.0, 0.0), &"toe_r": Vector3(0.0, -22.0, 0.0), &"bend": Vector3(2.0, 0.0, 0.0), &"head_r": Vector3(-4.0, 10.0, 0.0),
			&"neck_r": Vector3(6.0, 0.0, 0.0)}, &"out")
	tr.move(hit, t1 + 0.1, {&"hand_l": Vector3(0.62, 0.08, -0.35), &"hand_r": Vector3(-0.6, 0.08, -0.28)}, &"in")
	c.stage.at(hit, func() -> void:
		_thud(c, 0.5, 2.0)
		Gore.spray(c.a.point(&"chest"), Vector3.UP, 1.0, 14))
	c.down = t1
	c.spot = root + Vector3(0.0, 0.0, -back - slide + 0.1)


static func _limp(c: DeathContext, t: float, v: Vector3, root: Vector3, spin: Vector3 = Vector3.ZERO) -> void:
	c.stage.at(t, func() -> void: c.stage.drop(c.a, c.stage.xf.basis * v, c.stage.xf.basis * spin))
	c.stage.at(t + 0.42, func() -> void: _thud(c, 0.3, 0.0))
	c.down = t + 0.55
	c.spot = root + Vector3(v.x, 0.0, v.z) * 0.35


static func _thud(c: DeathContext, shake: float, db: float) -> void:
	var at: Vector3 = c.a.point(&"hips")
	c.stage.sound(&"body_fall", at, db)
	c.stage.cam.shake(shake)
	c.player._rumble_pad(Vector3(0.5, 0.7, 0.12))
	Gore.pool_under(c.a.point(&"chest"), c.cfg.pool_radius)
	if Fx.enabled:
		Fx._emit(&"dust", at + Vector3.DOWN * 0.1, Vector3.UP, Color(0.5, 0.47, 0.43, 0.5), 10, 0.5)


# ------------------------------------------------------------------ shot

## Every round of the burst jerks him; three steps back, arms flung about, his
## own finger still pulling.
static func _riddled(c: DeathContext) -> void:
	_stand(c)
	var s: CineStage = c.stage
	var tr: PoseTrack = c.a.track
	c.volley(c.enemy, [0.02, 0.1, 0.19, 0.29, 0.38, 0.49, 0.62])
	var back: Vector3 = Vector3(0.0, 0.0, -minf(0.8, c.behind * 0.45))
	c.reel(c.a, 0.06, 0.68, Vector3.ZERO, back, 3)
	tr.move(0.0, 0.22, {&"bend": Vector3(-14.0, 14.0, 0.0), &"support": 0.0, &"hand_l": Vector3(0.55, 1.3, 0.2), &"fist_l": 0.05,
			&"hand_r": Vector3(-0.44, 1.32, 0.24), &"tool": CineTool.point(Vector3(-0.35, 0.5, 0.8))}, &"out")
	tr.move(0.22, 0.44, {&"bend": Vector3(-6.0, -18.0, 6.0), &"hand_l": Vector3(0.46, 1.02, -0.18), &"hand_r": Vector3(-0.5, 1.12, 0.3), &"tool": CineTool.point(Vector3(-0.8, 0.1, 0.6))})
	tr.move(0.44, 0.68, {&"bend": Vector3(10.0, 8.0, -6.0), &"hand_l": Vector3(0.38, 0.95, 0.16), &"hand_r": Vector3(-0.42, 0.92, 0.2), &"head_r": Vector3(-10.0, 0.0, 10.0)})
	c.wild([0.13, 0.26, 0.4])
	c.drop_gun(0.52, Vector3(-1.0, 0.8, 0.4))
	s.at(0.2, func() -> void: s.open_wound(c.a, &"chest", Vector3(0.09, 0.08, 0.13), Vector3(0.25, 0.25, 1.0), 1.2, 3.4))
	s.at(0.4, func() -> void: s.open_wound(c.a, &"spine", Vector3(-0.08, 0.04, 0.12), Vector3(-0.3, 0.1, 1.0), 0.8, 2.6))
	_finish(c, 0.66, 1.18, back, Vector3(0.0, 0.0, -1.2))


## His head goes back and the rest of him just stops.
static func _headshot(c: DeathContext) -> void:
	_stand(c)
	var s: CineStage = c.stage
	var tr: PoseTrack = c.a.track
	s.at(0.03, func() -> void:
		c.hole(&"head", Vector3(0.0, 0.12, 0.05), s.dir(Vector3(0.0, 0.25, -1.0)), 1.6)
		c.a.jolt(&"head", Vector3(-420.0, 90.0, 0.0))
		c.a.jolt(&"neck", Vector3(-260.0, 0.0, 0.0))
		Gore.spray(c.a.point(&"head", Vector3(0.0, 0.14, -0.1)), s.dir(Vector3(0.0, 0.5, -1.0)), 2.0, 34)
		s.punch(0.05, 0.5)
		s.open_wound(c.a, &"head", Vector3(0.0, 0.1, 0.08), Vector3(0.0, 0.1, 1.0), 1.0, 2.8))
	c.drop_gun(0.14, Vector3(-0.3, 0.2, 0.2))
	tr.move(0.05, 0.3, {&"support": 0.0, &"hand_l": Vector3(0.3, 0.9, 0.12), &"hand_r": Vector3(-0.3, 0.9, 0.1), &"fist_l": 0.1, &"fist_r": 0.1})
	if c.ends == DeathContext.Ends.LIMP:
		tr.move(0.08, 0.3, {&"hips": Vector3(0.0, 0.8, 0.02)}, &"in")
		_limp(c, 0.2, Vector3(0.0, -0.8, -0.35), Vector3.ZERO)
	elif c.ends == DeathContext.Ends.BACK:
		# Stiff as a plank.
		tr.move(0.12, 0.2, {&"hips_r": Vector3(-8.0, 0.0, 0.0)}, &"in")
		_onto_back(c, 0.2, 0.86, Vector3.ZERO, 0.06)
	else:
		_knees(c, 0.12, 0.62, Vector3.ZERO)


## Both hands to his throat; it comes out between the fingers.
static func _throat(c: DeathContext) -> void:
	_stand(c)
	var s: CineStage = c.stage
	var tr: PoseTrack = c.a.track
	var back: Vector3 = Vector3(0.0, 0.0, -minf(0.45, c.behind * 0.3))
	s.at(0.03, func() -> void:
		c.hole(&"neck", DeathContext.THROAT, s.dir(Vector3(0.1, 0.0, -1.0)), 1.1)
		s.punch(0.03, 0.3)
		s.open_wound(c.a, &"neck", Vector3(0.03, 0.05, 0.07), Vector3(0.45, 0.5, 1.0), 1.7, 4.2))
	s.at(0.5, func() -> void: s.sound(&"death_choke", c.a.point(&"head"), 0.0))
	c.drop_gun(0.12, Vector3(-0.7, 0.3, 0.7))
	c.reel(c.a, 0.12, 0.9, Vector3.ZERO, back, 2)
	tr.move(0.06, 0.3, {&"support": 0.0, &"hand_l": c.a.ref(&"neck", Vector3(0.03, 0.05, 0.1)), &"hand_r": c.a.ref(&"neck", Vector3(-0.04, 0.02, 0.1)),
			&"palm_l": [Vector3(-0.2, 0.0, -1.0), Vector3(-0.7, 0.6, 0.0)], &"palm_r": [Vector3(0.2, 0.0, -1.0), Vector3(0.7, 0.6, 0.0)],
			&"fist_l": 0.55, &"fist_r": 0.55, &"elbow_l": Vector3(0.7, -0.8, 0.4), &"elbow_r": Vector3(-0.7, -0.8, 0.4)}, &"out")
	tr.move(0.06, 0.4, {&"bend": Vector3(20.0, -8.0, 0.0), &"head_r": Vector3(14.0, 0.0, -8.0), &"tremble": 2.0})
	tr.move(0.4, 0.9, {&"bend": Vector3(8.0, 10.0, 6.0), &"head_r": Vector3(-14.0, 0.0, 10.0)})
	_finish(c, 0.88, 1.42, back)
	if c.ends == DeathContext.Ends.KNEES:
		# He doesn't let go of it.
		tr.move(0.9, 1.4, {&"hand_l": c.a.ref(&"neck", Vector3(0.03, 0.05, 0.1)), &"hand_r": c.a.ref(&"neck", Vector3(-0.04, 0.02, 0.1)), &"fist_l": 0.6, &"fist_r": 0.6})


## Folds over it, holds himself in, sits down.
static func _gut_shot(c: DeathContext) -> void:
	_stand(c)
	var s: CineStage = c.stage
	var tr: PoseTrack = c.a.track
	var back: Vector3 = Vector3(0.0, 0.0, -minf(0.35, c.behind * 0.3))
	var rounds: Array[float] = [0.03]
	if c.is_auto():
		rounds.append(0.15)
	c.volley(c.enemy, rounds, &"spine")
	s.at(0.05, func() -> void:
		s.punch(0.04, 0.35)
		s.open_wound(c.a, &"spine", Vector3(0.02, 0.0, 0.14), Vector3(0.1, 0.1, 1.0), 1.3, 3.8))
	c.wild([0.18, 0.3])
	c.drop_gun(0.38, Vector3(-0.9, 0.2, 0.3))
	c.reel(c.a, 0.1, 0.72, Vector3.ZERO, back, 2)
	tr.move(0.02, 0.24, {&"bend": Vector3(52.0, 6.0, 0.0), &"hips": Vector3(0.0, 0.88, -0.16), &"head_r": Vector3(-24.0, 0.0, 0.0), &"support": 0.0,
			&"hand_r": Vector3(-0.42, 0.9, 0.3), &"tool": CineTool.point(Vector3(-0.3, -0.7, 0.6))}, &"out")
	tr.move(0.08, 0.36, {&"hand_l": c.a.ref(&"spine", Vector3(0.05, 0.0, 0.17)), &"palm_l": [Vector3(-0.2, 0.0, -1.0), Vector3(-1.0, 0.1, 0.0)], &"fist_l": 0.4}, &"out")
	tr.move(0.42, 0.66, {&"hand_r": c.a.ref(&"spine", Vector3(-0.05, -0.04, 0.18)), &"palm_r": [Vector3(0.2, 0.0, -1.0), Vector3(1.0, 0.1, 0.0)], &"fist_r": 0.4})
	_finish(c, 0.7, 1.22, back)
	if c.ends == DeathContext.Ends.KNEES:
		tr.move(0.72, 1.2, {&"hand_l": c.a.ref(&"spine", Vector3(0.05, 0.0, 0.17)), &"hand_r": c.a.ref(&"spine", Vector3(-0.05, -0.04, 0.18)), &"tremble": 1.5})


## Off his feet.
static func _blasted(c: DeathContext) -> void:
	_stand(c)
	var s: CineStage = c.stage
	var tr: PoseTrack = c.a.track
	if c.enemy and c.enemy.config.weapon and c.shotgun():
		s.at(0.02, func() -> void:
			if c.enemy.alive and c.enemy.body.gun:
				c.enemy._fire_at(c.a.point(&"chest"), 1.0))
	s.at(0.03, func() -> void:
		for bone: StringName in [&"chest", &"spine", &"chest", &"upper_arm.L"]:
			c.hole(bone, Vector3(randf_range(-0.1, 0.1), randf_range(-0.05, 0.08), 0.08), s.dir(Vector3(randf_range(-0.3, 0.3), 0.1, -1.0)), 1.2)
		Gore.burst_chunks(c.a.point(&"chest"), s.dir(Vector3(0.0, 0.3, -1.0)), 5, 5.0)
		s.punch(0.07, 0.9, Vector3(0.9, 1.0, 0.2))
		s.open_wound(c.a, &"chest", Vector3(0.02, 0.04, 0.13), Vector3(0.0, 0.3, 1.0), 1.6, 3.6)
		s.open_wound(c.a, &"spine", Vector3(-0.06, 0.02, 0.12), Vector3(-0.3, 0.2, 1.0), 1.0, 2.8))
	c.drop_gun(0.08, Vector3(-1.6, 2.2, 0.8))
	tr.move(0.02, 0.16, {&"support": 0.0, &"bend": Vector3(34.0, 0.0, 0.0), &"head_r": Vector3(22.0, 0.0, 0.0), &"hips": Vector3(0.0, 0.98, -0.14),
			&"hand_l": Vector3(0.4, 1.1, 0.62), &"hand_r": Vector3(-0.4, 1.12, 0.6), &"fist_l": 0.05, &"fist_r": 0.05}, &"out")
	if c.ends == DeathContext.Ends.KNEES:
		var back: Vector3 = Vector3(0.0, 0.0, -minf(0.9, c.behind * 0.5))
		c.reel(c.a, 0.06, 0.5, Vector3.ZERO, back, 2)
		_knees(c, 0.46, 0.96, back)
	elif c.ends == DeathContext.Ends.BACK:
		var far: Vector3 = Vector3(0.0, 0.0, -minf(0.75, maxf(c.behind - 1.3, 0.1)))
		tr.move(0.02, 0.2, {&"ground": 0.0, &"foot_l": Vector3(0.16, 0.3, 0.5), &"foot_r": Vector3(-0.16, 0.42, 0.42)}, &"out")
		_onto_back(c, 0.14, 0.62, far, 0.35)
		tr.move(0.5, 0.62, {&"ground": 1.0})
	else:
		_limp(c, 0.1, Vector3(0.0, 2.3, -minf(4.8, 1.8 + c.behind * 1.6)), Vector3.ZERO, Vector3(-3.4, 0.0, randf_range(-1.0, 1.0)))


# ------------------------------------------------------------------ everything else

## The blast takes him: up, over and away from it.
static func _blown_up(c: DeathContext) -> void:
	_stand(c)
	var s: CineStage = c.stage
	var out: Vector3 = s.xf.basis.inverse() * c.hurt.direction
	out.y = 0.0
	out = out.normalized() if out.length_squared() > 0.01 else Vector3.FORWARD
	c.drop_gun(0.03, out * 3.0 + Vector3(1.4, 3.4, 0.0))
	s.at(0.02, func() -> void:
		for bone: StringName in [&"chest", &"spine", &"thigh.L", &"upper_arm.R", &"thigh.R"]:
			c.hole(bone, Vector3.ZERO, s.dir(out + Vector3.UP * 0.4), 1.2)
		Gore.burst_chunks(c.a.point(&"spine"), s.dir(out + Vector3.UP), 7, 6.5)
		s.punch(0.08, 1.1, Vector3(1.0, 1.0, 0.3))
		s.open_wound(c.a, &"thigh.L", Vector3(0.0, -0.1, 0.08), Vector3(0.3, 0.0, 1.0), 1.4, 3.6)
		s.open_wound(c.a, &"chest", Vector3(0.05, 0.02, 0.13), Vector3(0.0, 0.3, 1.0), 1.2, 3.2)
		c.soak(0.35))
	c.a.track.move(0.0, 0.08, {&"bend": Vector3(26.0, 0.0, 0.0), &"support": 0.0, &"hand_l": Vector3(0.6, 1.3, 0.2), &"hand_r": Vector3(-0.6, 1.35, 0.2)}, &"out")
	_limp(c, 0.07, out * 4.6 + Vector3(0.0, 5.0, 0.0), Vector3.ZERO, Vector3(out.z, 0.0, -out.x) * 6.5 + Vector3(0.0, 2.0, 0.0))
	c.down = 1.25
	c.spot = out * 3.2


## Shot out of the air or in the middle of a slide: he keeps going without
## himself in it.
static func _tumble(c: DeathContext) -> void:
	var low: Dictionary = {&"hips": Vector3(0.0, 0.42, -0.1), &"hips_r": Vector3(-34.0, 0.0, 0.0), &"foot_l": Vector3(0.12, 0.02, 0.8), &"foot_r": Vector3(-0.16, 0.0, 0.3),
			&"toe_l": Vector3(-30.0, 0.0, 0.0)} if c.sliding else {&"ground": 0.0, &"foot_l": Vector3(0.14, 0.2, 0.2), &"foot_r": Vector3(-0.14, 0.1, -0.3), &"toe_r": Vector3(40.0, 0.0, 0.0)}
	_stand(c, low)
	var s: CineStage = c.stage
	var v: Vector3 = s.xf.basis.inverse() * c.velocity
	v = v.limit_length(9.0)
	c.volley(c.enemy if c.hurt.kind == &"shot" else null, [0.02, 0.12, 0.24])
	s.at(0.04, func() -> void:
		s.punch(0.05, 0.6)
		s.open_wound(c.a, &"chest", Vector3(0.06, 0.05, 0.13), Vector3(0.2, 0.3, 1.0), 1.4, 3.4))
	c.drop_gun(0.1, v * 0.7 + Vector3(-1.2, 1.6, 0.0))
	c.a.track.move(0.0, 0.12, {&"support": 0.0, &"bend": Vector3(-20.0, 16.0, 0.0), &"hand_l": Vector3(0.6, 1.3, 0.2), &"hand_r": Vector3(-0.5, 1.3, 0.2)}, &"out")
	var flat: Vector3 = Vector3(v.x, 0.0, v.z)
	_limp(c, 0.12, v + Vector3(0.0, 0.8, -0.8), Vector3.ZERO, Vector3(flat.z, 0.0, -flat.x) * 0.7 + Vector3(-0.6, 0.6, 0.0))
	c.down = 1.0
	c.spot = flat * 0.55


## Two steps back, and the second one isn't there.
static func _over_edge(c: DeathContext) -> void:
	_stand(c)
	var s: CineStage = c.stage
	c.volley(c.enemy if c.hurt.kind == &"shot" else null, [0.02, 0.12, 0.24, 0.36])
	s.at(0.04, func() -> void:
		s.punch(0.04, 0.5)
		s.open_wound(c.a, &"chest", Vector3(0.04, 0.05, 0.13), Vector3(0.1, 0.3, 1.0), 1.4, 4.0))
	c.reel(c.a, 0.06, 0.62, Vector3.ZERO, Vector3(0.0, 0.0, -0.8), 2)
	c.a.track.move(0.0, 0.5, {&"support": 0.0, &"bend": Vector3(-22.0, 0.0, 0.0), &"hand_l": Vector3(0.68, 1.34, 0.1), &"hand_r": Vector3(-0.66, 1.4, 0.14), &"fist_l": 0.0, &"fist_r": 0.0,
			&"head_r": Vector3(-12.0, 0.0, 0.0)})
	c.drop_gun(0.3, Vector3(-0.8, 1.6, 1.0))
	_limp(c, 0.6, Vector3(0.0, 0.3, -2.3), Vector3(0.0, 0.0, -0.8), Vector3(-2.0, 0.0, 0.3))
	c.down = 1.6


## He runs nowhere, beating at himself, and goes down still lit.
static func _burning(c: DeathContext) -> void:
	_stand(c)
	var s: CineStage = c.stage
	var tr: PoseTrack = c.a.track
	s.at(0.0, func() -> void: s.sound(&"player_burn", c.a.point(&"chest"), 2.0))
	s.at(0.05, func() -> void: s.sound(&"burn", c.a.point(&"chest"), 2.0))
	s.during(0.0, 9.0, func(_w: float, delta: float) -> void: DeathFinishers.flames(c, delta, 1.0))
	c.drop_gun(0.16, Vector3(-1.4, 1.2, 0.8))
	var side: Vector3 = Vector3(0.35, 0.0, -minf(0.5, c.behind * 0.3))
	c.reel(c.a, 0.05, 0.95, Vector3.ZERO, side, 4)
	tr.move(0.0, 0.7, {&"yaw": 70.0})
	tr.move(0.7, 1.2, {&"yaw": 10.0})
	tr.move(0.0, 0.2, {&"support": 0.0, &"hand_l": Vector3(0.5, 1.5, 0.3), &"hand_r": Vector3(-0.45, 1.45, 0.35), &"bend": Vector3(16.0, 20.0, 0.0), &"fist_l": 0.05, &"fist_r": 0.05, &"tremble": 4.0}, &"out")
	tr.move(0.2, 0.42, {&"hand_l": c.a.ref(&"chest", Vector3(-0.08, 0.06, 0.16)), &"hand_r": Vector3(-0.6, 1.2, 0.2), &"bend": Vector3(28.0, -22.0, 0.0), &"head_r": Vector3(20.0, 0.0, 14.0)})
	tr.move(0.42, 0.62, {&"hand_l": Vector3(0.5, 1.62, 0.1), &"hand_r": c.a.ref(&"chest", Vector3(0.1, 0.02, 0.16)), &"bend": Vector3(4.0, 24.0, 0.0), &"head_r": Vector3(-22.0, 0.0, -10.0)})
	tr.move(0.62, 0.84, {&"hand_l": c.a.ref(&"head", Vector3(0.06, 0.1, 0.16)), &"hand_r": c.a.ref(&"head", Vector3(-0.06, 0.1, 0.16)), &"bend": Vector3(30.0, -10.0, 0.0), &"head_r": Vector3(20.0, 0.0, 0.0)})
	_finish(c, 0.94, 1.5, side, Vector3(0.0, 0.0, 0.7))


## Folds round the blade: his shoulder goes down with it, his hand comes up to it.
static func _hacked(c: DeathContext) -> void:
	_stand(c)
	var s: CineStage = c.stage
	var tr: PoseTrack = c.a.track
	var neck: Vector3 = Vector3(0.1, 0.12, 0.04)
	s.at(0.02, func() -> void:
		c.cut(&"chest", neck, s.dir(Vector3(-0.4, -1.0, -0.5)), 1.3)
		s.sound(&"axe_hit", c.a.point(&"chest"), 2.0)
		s.punch(0.06, 0.6)
		s.open_wound(c.a, &"chest", neck, Vector3(0.7, 0.8, 0.5), 1.8, 3.8))
	c.drop_gun(0.14, Vector3(-1.0, 0.4, 0.4))
	var back: Vector3 = Vector3(0.0, 0.0, -minf(0.4, c.behind * 0.3))
	c.reel(c.a, 0.06, 0.6, Vector3.ZERO, back, 2)
	tr.move(0.0, 0.2, {&"bend": Vector3(22.0, 16.0, -20.0), &"head_r": Vector3(10.0, 0.0, -24.0), &"hips": Vector3(0.0, 0.86, -0.05), &"support": 0.0,
			&"hand_l": Vector3(0.4, 0.86, 0.2)}, &"out")
	tr.move(0.18, 0.5, {&"hand_r": c.a.ref(&"chest", Vector3(0.12, 0.12, 0.12)), &"palm_r": [Vector3(0.0, -0.4, -1.0), Vector3(1.0, 0.4, 0.0)], &"fist_r": 0.4, &"bend": Vector3(26.0, 4.0, -12.0)})
	_finish(c, 0.56, 1.06, back)
	if c.ends == DeathContext.Ends.KNEES:
		tr.move(0.58, 1.0, {&"hand_r": c.a.ref(&"chest", Vector3(0.12, 0.12, 0.12)), &"fist_r": 0.45})


## A fist like an anvil.
static func _floored(c: DeathContext) -> void:
	_stand(c)
	var s: CineStage = c.stage
	var tr: PoseTrack = c.a.track
	s.at(0.02, func() -> void:
		s.sound(&"clinch_crunch", c.a.point(&"head"), 3.0)
		c.a.jolt(&"head", Vector3(-300.0, 420.0, 60.0))
		c.hole(&"head", DeathContext.FACE, s.dir(Vector3(0.6, 0.3, -1.0)), 1.4)
		s.punch(0.09, 1.0)
		s.open_wound(c.a, &"head", Vector3(0.02, 0.05, 0.1), Vector3(0.2, 0.1, 1.0), 1.0, 3.0))
	c.drop_gun(0.06, Vector3(-1.8, 1.8, 0.4))
	tr.move(0.02, 0.16, {&"support": 0.0, &"bend": Vector3(-16.0, 34.0, 0.0), &"hand_l": Vector3(0.6, 1.2, -0.1), &"hand_r": Vector3(-0.4, 1.3, 0.4), &"fist_l": 0.05, &"fist_r": 0.05}, &"out")
	if c.ends == DeathContext.Ends.LIMP:
		_limp(c, 0.12, Vector3(0.6, 1.8, -minf(4.5, 1.5 + c.behind * 1.5)), Vector3.ZERO, Vector3(-2.5, 3.5, 0.0))
	else:
		var far: Vector3 = Vector3(0.0, 0.0, -minf(0.6, maxf(c.behind - 1.3, 0.1)))
		if c.ends == DeathContext.Ends.BACK:
			_onto_back(c, 0.12, 0.66, far, 0.3)
		else:
			c.reel(c.a, 0.06, 0.5, Vector3.ZERO, far, 2)
			_knees(c, 0.46, 0.94, far)


## Forty kilos of dog in his chest.
static func _mauled(c: DeathContext) -> void:
	_stand(c)
	var s: CineStage = c.stage
	var tr: PoseTrack = c.a.track
	c.drop_gun(0.2, Vector3(-1.6, 1.0, 0.3))
	tr.move(0.0, 0.18, {&"support": 0.0, &"bend": Vector3(-10.0, 8.0, 0.0), &"hand_l": Vector3(0.16, 1.4, 0.42), &"hand_r": Vector3(-0.3, 1.35, 0.4)}, &"out")
	s.at(0.05, func() -> void: s.open_wound(c.a, &"neck", DeathContext.THROAT, Vector3(0.5, 0.4, 0.7), 1.0, 1.4))
	_finish(c, 0.24, 0.78, Vector3.ZERO, Vector3(0.0, 0.6, -2.4))


## The saw goes through him.
static func _cut_down(c: DeathContext) -> void:
	_stand(c)
	var s: CineStage = c.stage
	var tr: PoseTrack = c.a.track
	s.at(0.02, func() -> void:
		c.cut(&"spine", Vector3(0.0, 0.05, 0.12), s.dir(Vector3(-1.0, 0.1, -0.3)), 1.6)
		Gore.burst_chunks(c.a.point(&"spine"), s.dir(Vector3(-1.0, 0.4, 0.2)), 5, 5.0)
		s.punch(0.08, 0.8)
		s.open_wound(c.a, &"spine", Vector3(0.05, 0.02, 0.13), Vector3(0.5, 0.2, 1.0), 1.8, 4.0))
	c.drop_gun(0.08, Vector3(-2.0, 1.4, 0.4))
	tr.move(0.0, 0.2, {&"support": 0.0, &"bend": Vector3(24.0, -30.0, 10.0), &"hand_l": Vector3(0.4, 1.2, 0.4), &"hand_r": Vector3(-0.6, 1.2, 0.0), &"hips": Vector3(0.0, 0.88, -0.12)}, &"out")
	tr.move(0.24, 0.5, {&"hand_l": c.a.ref(&"spine", Vector3(0.06, 0.0, 0.17)), &"fist_l": 0.4, &"bend": Vector3(36.0, 0.0, 0.0)})
	_finish(c, 0.44, 0.96, Vector3(0.0, 0.0, -minf(0.3, c.behind * 0.2)))
