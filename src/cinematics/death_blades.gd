class_name DeathBlades
extends RefCounted
## Finishers with a blade or bare hands (docs/design.md §5.11).

## Where a chop goes in: the collar, the side of the neck, the chest.
const COLLAR: Vector3 = Vector3(0.1, 0.13, 0.05)
const RIBS: Vector3 = Vector3(-0.03, 0.05, 0.13)


static func acts() -> Array[DeathAct]:
	return [
		DeathAct.finisher(&"hack_kneel", DeathContext.Ends.KNEES, _hatchet, _hack_kneel, 2.0),
		DeathAct.finisher(&"hack_down", DeathContext.Ends.LIMP, _any_blade, _hack_down, 1.0),
		DeathAct.finisher(&"butcher", DeathContext.Ends.BACK, _cleaver, _butcher, 2.0),
		DeathAct.finisher(&"take_head", DeathContext.Ends.KNEES, _headsman, _take_head, 2.0),
		DeathAct.finisher(&"gauntlet", DeathContext.Ends.KNEES, _brawler, _gauntlet, 2.0),
		DeathAct.finisher(&"stomp", DeathContext.Ends.BACK, _brawler, _stomp, 2.0),
		DeathAct.finisher(&"stomp_down", DeathContext.Ends.LIMP, _brawler, _stomp_down, 1.0),
	]


static func _near(c: DeathContext) -> bool:
	return c.enemy != null and c.enemy.global_position.distance_to(c.player.global_position) < c.cfg.stand_in_range and c.way_in > 1.4


static func _any_blade(c: DeathContext) -> bool:
	return _near(c) and c.enemy.config.melee and c.k_blade() != &""


static func _hatchet(c: DeathContext) -> bool:
	return _any_blade(c) and c.k_blade() == &"hatchet"


static func _cleaver(c: DeathContext) -> bool:
	return _any_blade(c) and c.k_blade() == &"cleaver" and c.enemy.boss == null


## The Straw Sandal does it in one. So does a man with a cleaver, now and then.
static func _headsman(c: DeathContext) -> bool:
	return _any_blade(c) and c.k_blade() == &"cleaver" and c.player.operative.appearance.helmet_on


## The Incense Master needs nothing in his hands.
static func _brawler(c: DeathContext) -> bool:
	return _near(c) and c.enemy.boss != null and c.enemy.boss.cfg.style == BossConfig.Style.BRAWLER


# ------------------------------------------------------------------ parts

## Up over the shoulder and down into `target`. The edge arrives at `hit`.
static func _chop(c: DeathContext, up_at: float, hit: float, target: CineRef, edge: Vector3, handle: Vector3, bend: Vector3) -> void:
	var k: PoseTrack = c.k.track
	var top: float = maxf(hit - 0.13, up_at + 0.05)
	k.move(up_at, top, {&"hand_r": Vector3(-0.24, 1.82, -0.02), &"tool": CineTool.point(Vector3(0.0, 0.8, 0.6), Vector3(0.05, 0.6, -0.8)), &"bend": Vector3(-14.0, -22.0, 0.0),
			&"hand_l": Vector3(0.36, 1.25, 0.36)}, &"out")
	k.move(top, hit, {&"tool": CineTool.press(target, edge, -0.05, handle), &"bend": bend, &"hand_l": Vector3(0.34, 0.95, -0.05)}, &"in")


static func _bite(c: DeathContext, bone: StringName, offset: Vector3, along: Vector3, strength: float, cleaver: bool) -> void:
	var s: CineStage = c.stage
	c.cut(bone, offset, s.dir(along), strength)
	s.sound(&"cleaver_chop" if cleaver else &"axe_hit", c.a.point(bone), 2.0, 0.1)
	s.sound(&"cleaver_embed" if cleaver else &"axe_embed", c.a.point(bone), 0.0, 0.1)
	s.punch(0.06, 0.55 * strength)


## Pulls it out in a sheet of blood.
static func _rip(c: DeathContext, bone: StringName, offset: Vector3, cleaver: bool) -> void:
	var s: CineStage = c.stage
	var at: Vector3 = c.a.point(bone, offset)
	s.sound(&"cleaver_rip" if cleaver else &"axe_wrench", at, 1.0, 0.1)
	Gore.spray(at, s.dir(Vector3(0.1, 1.0, 0.6)), 2.0, 34)
	Gore.mist(at, Vector3.UP, 1.2)


# ------------------------------------------------------------------ hatchet

## Into the collar to the haft. A boot to get it back, and once more on the floor.
static func _hack_kneel(c: DeathContext) -> void:
	var s: CineStage = c.stage
	var k: PoseTrack = c.k.track
	c.arrive = c.down + 0.15
	var t: float = c.arrive
	var at: Vector3 = c.spot + Vector3(0.1, 0.0, 0.92)
	DeathFinishers._open(c)
	c.bring(c.k, at, t, false)
	k.key(t, CinePose.fight({&"root": at, &"yaw": 180.0, &"look": c.head(), &"hand_r": Vector3(-0.3, 1.3, 0.1), &"tool": CineTool.point(Vector3(0.0, 0.2, 1.0), Vector3(0.1, 1.0, -0.2))}))
	s.at(t, func() -> void:
		s.cam.keep.append(c.k.ref(&"head", Vector3(0.0, 0.2, 0.0)))
		c.enemy.speak(&"hatchet_charge"))
	var hit: float = t + 0.42
	_chop(c, t + 0.02, hit, c.a.ref(&"chest", COLLAR), Vector3(0.12, -0.92, 0.3), Vector3(-0.15, 0.35, 0.9), Vector3(26.0, 14.0, 0.0))
	s.at(hit, func() -> void:
		_bite(c, &"chest", COLLAR, Vector3(-0.2, -1.0, -0.3), 1.5, false)
		s.open_wound(c.a, &"chest", COLLAR, Vector3(0.4, 1.0, 0.6), 2.0, 3.4))
	s.slow(hit + 0.01, c.cfg.slow_speed, c.cfg.slow_seconds)
	c.a.track.move(hit, hit + 0.1, {&"bend": Vector3(20.0, 6.0, -22.0), &"hips": Vector3(0.0, 0.36, -0.12), &"head_r": Vector3(8.0, 0.0, -26.0)}, &"out")
	c.a.track.move(hit + 0.14, hit + 0.42, {&"hand_l": c.k.ref(&"hand.R", Vector3(0.0, 0.06, 0.0)), &"fist_l": 0.6, &"tremble": 3.0})
	# The boot against his chest.
	var boot: float = hit + 0.36
	k.move(boot, boot + 0.2, {&"foot_r": c.a.ref(&"chest", Vector3(-0.04, -0.04, 0.14)), &"toe_r": Vector3(-58.0, 0.0, 0.0), &"hips": Vector3(0.05, 0.92, -0.04), &"bend": Vector3(12.0, 8.0, 0.0)}, &"out")
	var free: float = boot + 0.32
	s.at(free, func() -> void:
		_rip(c, &"chest", COLLAR, false)
		s.sound(&"clinch_knee", c.a.point(&"chest"), 0.0)
		s.drop(c.a, s.dir(Vector3(0.0, 0.1, -1.0)) * 2.4, s.dir(Vector3.LEFT) * 3.0))
	k.move(free - 0.02, free + 0.16, {&"tool": CineTool.point(Vector3(0.0, 0.8, 0.6), Vector3(0.05, 0.6, -0.8)), &"hand_r": Vector3(-0.3, 1.62, 0.05), &"bend": Vector3(-10.0, -18.0, 0.0)}, &"out")
	# A step after him.
	k.move(free + 0.02, free + 0.38, {&"root": at + Vector3(-0.05, 0.0, -0.5), &"hips": Vector3(0.0, 0.88, 0.05)})
	k.move(free + 0.02, free + 0.3, {&"foot_r": CineRef.at(c.ground(at + Vector3(0.18, 0.0, -0.62))), &"toe_r": Vector3(0.0, -12.0, 0.0)})
	k.step(free + 0.24, free + 0.46, &"foot_l", CineRef.at(c.ground(at + Vector3(-0.24, 0.0, -0.32))))
	var last: float = free + 0.66
	_floor_chop(c, free + 0.36, last, c.a.ref(&"chest", RIBS))
	s.at(last, func() -> void:
		_bite(c, &"chest", RIBS, Vector3(0.0, -1.0, -0.2), 1.8, false)
		Gore.burst_chunks(c.a.point(&"chest"), Vector3.UP, 4, 4.0)
		Gore.pool_under(c.a.point(&"chest"), 0.7))
	s.slow(last + 0.01, 0.5, 0.25)
	DeathFinishers._from(c, t - 0.05, Vector3(2.0, 1.15, 0.35), Vector3(0.0, 0.95, 0.4), 50.0)
	DeathFinishers._from(c, hit - 0.08, Vector3(1.5, 0.95, -0.25), Vector3(0.0, 0.95, 0.35), 48.0)
	DeathFinishers._from(c, free - 0.05, Vector3(1.6, 0.9, -0.1), Vector3(0.0, 0.85, 0.3), 50.0)
	s.cam.cut(free + 0.36, c.spot + Vector3(1.0, 0.42, -2.0), c.spot + Vector3(0.0, 0.85, 0.1), 56.0, 4.0)
	DeathFinishers._from(c, last + 0.3, Vector3(1.0, 0.4, -1.8), Vector3(0.0, 0.7, 0.0), 54.0)
	DeathFinishers._rise(c, last + 0.55, last + 1.35)


## Bent right down over him: into what's on the floor.
static func _floor_chop(c: DeathContext, up_at: float, hit: float, target: CineRef, side: float = 0.0) -> void:
	var k: PoseTrack = c.k.track
	var top: float = maxf(hit - 0.14, up_at + 0.05)
	k.move(up_at, top, {&"hand_r": Vector3(-0.26, 1.7, 0.0), &"tool": CineTool.point(Vector3(0.0, 0.8, 0.6), Vector3(0.05, 0.6, -0.8)), &"bend": Vector3(4.0, -20.0 + side, 0.0),
			&"hips": Vector3(0.0, 0.86, 0.0), &"hand_l": Vector3(0.36, 1.15, 0.4)}, &"out")
	k.move(top, hit, {&"tool": CineTool.press(target, Vector3(side * 0.012, -0.94, 0.2), -0.05, Vector3(-0.1, 0.2, 0.95)), &"bend": Vector3(62.0, 12.0 + side, 0.0),
			&"hips": Vector3(0.0, 0.7, -0.14), &"hand_l": Vector3(0.36, 0.72, 0.1)}, &"in")


## Limp already: three of them, and he leaves it in for the last.
static func _hack_down(c: DeathContext) -> void:
	var s: CineStage = c.stage
	DeathFinishers._open(c)
	var cleaver: bool = c.k_blade() == &"cleaver"
	var t: float = c.down + 0.4
	DeathFinishers._over_body(c, c.k, t, 0.68, CinePose.fight({&"hand_r": Vector3(-0.28, 1.6, 0.05), &"tool": CineTool.point(Vector3(0.0, 0.8, 0.6), Vector3(0.05, 0.6, -0.8)), &"look": c.chest()}))
	DeathFinishers._side_shot(c, c.down + 0.1, t)
	var bones: Array[StringName] = [&"chest", &"spine", &"chest"]
	var sides: Array[float] = [0.0, -12.0, 8.0]
	var hit: float = t + 0.44
	for i: int in 3:
		var bone: StringName = bones[i]
		_floor_chop(c, hit - 0.34, hit, c.a.ref(bone, RIBS), sides[i])
		s.at(hit, func() -> void:
			_bite(c, bone, RIBS, Vector3(0.0, -1.0, -0.2), 1.3 + 0.25 * i, cleaver)
			Gore.pool_under(c.a.point(bone), 0.45 + 0.15 * i))
		if i < 2:
			s.at(hit + 0.12, func() -> void: _rip(c, bone, RIBS, cleaver))
			hit += 0.46
	s.slow(hit + 0.01, c.cfg.slow_speed, c.cfg.slow_seconds)
	s.cam.cut(t + 0.6, c.spot + Vector3(0.95, 0.4, -1.75), c.spot + Vector3(0.0, 0.75, 0.3), 58.0, 4.0)
	DeathFinishers._from(c, hit + 0.3, Vector3(1.05, 0.38, -1.6), Vector3(0.0, 0.62, 0.2), 54.0)
	DeathFinishers._rise(c, hit + 0.5, hit + 1.3)


# ------------------------------------------------------------------ cleaver

## On one knee beside him, holding him down by the face, until he's tired of it.
static func _butcher(c: DeathContext) -> void:
	var s: CineStage = c.stage
	var k: PoseTrack = c.k.track
	c.arrive = c.down + 0.3
	var t: float = c.arrive
	var at: Vector3 = c.spot + Vector3(0.62, 0.0, -0.3)
	DeathFinishers._open(c)
	c.bring(c.k, at, t, false)
	k.key(t, CinePose.fight({&"root": at, &"yaw": -95.0, &"look": c.chest(), &"hand_r": Vector3(-0.28, 1.5, 0.1), &"tool": CineTool.point(Vector3(0.0, 0.8, 0.6), Vector3(0.05, 0.6, -0.8))}))
	s.at(t, func() -> void: s.cam.keep.append(c.k.ref(&"head", Vector3(0.0, 0.2, 0.0))))
	# Down onto a knee, the left hand flat on his visor.
	k.move(t, t + 0.3, {&"hips": Vector3(0.0, 0.52, -0.08), &"foot_l": Vector3(0.18, 0.0, 0.2), &"foot_r": Vector3(-0.14, -0.04, -0.55), &"toe_r": Vector3(80.0, 0.0, 0.0), &"knee_r": -8.0,
			&"bend": Vector3(20.0, 0.0, 0.0), &"hand_l": c.a.ref(&"head", Vector3(0.05, 0.12, 0.13)), &"fist_l": 0.35}, &"in")
	s.at(t + 0.3, func() -> void: s.sound(&"clinch_grab", c.a.point(&"head"), 0.0))
	c.a.track.move(t + 0.2, t + 0.42, {&"hand_l": c.k.ref(&"forearm.L", Vector3(0.0, 0.12, 0.0)), &"fist_l": 0.7, &"head_r": Vector3(-14.0, 24.0, 0.0), &"tremble": 3.0,
			&"foot_l": Vector3(0.2, 0.0, 0.42), &"hand_r": Vector3(-0.5, 0.42, 0.1)})
	var spots: Array[Vector3] = [Vector3(0.06, 0.08, 0.12), Vector3(-0.04, 0.02, 0.13), Vector3(0.04, 0.13, 0.09), Vector3(0.0, 0.05, 0.12), Vector3(0.02, 0.06, 0.06)]
	var bones: Array[StringName] = [&"chest", &"chest", &"chest", &"chest", &"neck"]
	var hit: float = t + 0.52
	for i: int in 5:
		var bone: StringName = bones[i]
		var last: bool = i == 4
		var top: float = hit - 0.1
		k.move(hit - 0.27 if i > 0 else t + 0.3, top, {&"hand_r": Vector3(-0.28 - 0.03 * i, 1.12 + (0.12 if last else 0.0), 0.12), &"tool": CineTool.point(Vector3(0.0, 0.7, 0.7), Vector3(0.05, 0.7, -0.7)),
				&"bend": Vector3(8.0, -14.0, 0.0)}, &"out")
		k.move(top, hit, {&"tool": CineTool.press(c.a.ref(bone, spots[i]), Vector3(0.1 * (i % 3 - 1), -0.95, 0.15), -0.04, Vector3(0.1, 0.15, 0.98)), &"bend": Vector3(36.0, 10.0, 0.0)}, &"in")
		s.at(hit, func() -> void:
			_bite(c, bone, spots[i], Vector3(0.0, -1.0, 0.1), 1.0 + 0.12 * i, true)
			c.a.jolt(&"chest", Vector3(randf_range(-60.0, 60.0), 0.0, randf_range(-80.0, 80.0)))
			Gore.pool_under(c.a.point(bone), 0.4 + 0.08 * i))
		if not last:
			# The arc off the blade as it comes up.
			s.at(hit + 0.1, func() -> void: _rip(c, bone, spots[i], true))
			hit += 0.3 if i < 3 else 0.42
	s.at(hit, func() -> void:
		c.behead(s.dir(Vector3(-0.3, 0.5, -1.0)) * 2.0)
		s.open_wound(c.a, &"neck", Vector3(0.0, 0.05, 0.0), Vector3(0.0, 1.0, 0.3), 1.8, 2.4))
	s.slow(hit + 0.01, c.cfg.slow_speed, c.cfg.slow_seconds)
	c.a.track.move(t + 0.95, t + 1.25, {&"hand_l": Vector3(0.6, 0.08, 0.0), &"fist_l": 0.1, &"tremble": 0.0, &"foot_l": Vector3(0.22, 0.0, 0.7)}, &"in")
	k.move(hit + 0.02, hit + 0.2, {&"hand_l": Vector3(0.3, 0.7, 0.3)})
	k.move(hit + 0.4, hit + 0.8, {&"tool": CineTool.point(Vector3(0.2, -0.6, 0.7), Vector3(0.0, 0.7, 0.6)), &"hand_r": Vector3(-0.3, 0.7, 0.25), &"bend": Vector3(12.0, 0.0, 0.0), &"hand_l": Vector3(0.24, 0.55, 0.3)})
	s.at(hit + 0.35, func() -> void: s.drop(c.a))
	DeathFinishers._across(c, t, Vector3(-1.7, 0.95, -1.7), Vector3(0.15, 0.7, -0.3), 54.0)
	DeathFinishers._across(c, t + 0.6, Vector3(-1.45, 0.55, -1.35), Vector3(0.2, 0.55, -0.4), 50.0)
	DeathFinishers._across(c, hit - 0.1, Vector3(-1.35, 0.45, -1.5), Vector3(0.2, 0.5, -0.45), 46.0)
	DeathFinishers._rise(c, hit + 0.75, hit + 1.45)


## One cut, flat, from the hip.
static func _take_head(c: DeathContext) -> void:
	var s: CineStage = c.stage
	var k: PoseTrack = c.k.track
	c.arrive = c.down + 0.35
	var t: float = c.arrive
	var at: Vector3 = c.spot + Vector3(0.3, 0.0, 0.86)
	var throat: CineRef = c.a.ref(&"neck", Vector3(0.0, 0.05, 0.04))
	DeathFinishers._open(c)
	c.bring(c.k, at, t, false)
	k.key(t, CinePose.stand({&"root": at, &"yaw": 192.0, &"look": c.head(), &"hand_r": Vector3(-0.3, 0.95, 0.16), &"tool": CineTool.point(Vector3(0.0, -0.7, 0.7), Vector3(0.0, 0.7, 0.7))}))
	s.at(t, func() -> void: s.cam.keep.append(c.k.ref(&"head", Vector3(0.0, 0.2, 0.0))))
	# The flat of it under his chin, to have a look at him.
	k.move(t, t + 0.3, {&"tool": CineTool.press(c.a.ref(&"neck", Vector3(0.0, 0.06, 0.1)), Vector3(0.2, 0.5, 0.85), 0.0, Vector3(0.9, 0.3, -0.2)), &"bend": Vector3(14.0, 10.0, 0.0)}, &"over")
	c.a.track.move(t + 0.16, t + 0.4, {&"head_r": Vector3(-20.0, 0.0, 0.0), &"neck_r": Vector3(-12.0, 0.0, 0.0), &"bend": Vector3(4.0, 0.0, 0.0)}, &"over")
	var hit: float = t + 1.0
	k.move(t + 0.55, hit - 0.12, {&"hand_r": Vector3(-0.56, 1.24, -0.12), &"tool": CineTool.point(Vector3(-0.2, 0.0, 1.0), Vector3(-0.9, 0.35, -0.3)), &"bend": Vector3(6.0, -46.0, 0.0), &"hips_r": Vector3(0.0, -18.0, 0.0),
			&"hand_l": Vector3(0.3, 1.1, 0.36)}, &"out")
	k.move(hit - 0.12, hit, {&"tool": CineTool.press(throat, Vector3(0.9, 0.0, 0.4), -0.03, Vector3(0.3, 0.12, 0.95)), &"bend": Vector3(20.0, 6.0, 0.0), &"hips_r": Vector3.ZERO}, &"in")
	k.move(hit, hit + 0.14, {&"tool": CineTool.point(Vector3(0.9, 0.0, -0.3), Vector3(0.6, 0.2, 0.8)), &"hand_r": Vector3(0.42, 1.12, 0.36), &"bend": Vector3(16.0, 44.0, 0.0), &"hips_r": Vector3(0.0, 16.0, 0.0), &"hand_l": Vector3(0.5, 1.0, -0.2)}, &"out")
	s.at(hit - 0.1, func() -> void: s.sound(&"cleaver_swing", c.k.point(&"hand.R"), 2.0))
	s.at(hit, func() -> void:
		c.cut(&"neck", Vector3(0.0, 0.05, 0.05), s.dir(Vector3(-1.0, 0.1, 0.0)), 1.6)
		s.sound(&"cleaver_chop", c.a.point(&"neck"), 3.0)
		c.behead(s.dir(Vector3(-0.35, 1.0, 0.1)) * 3.2)
		s.open_wound(c.a, &"neck", Vector3(0.0, 0.06, 0.0), Vector3(0.0, 1.0, 0.05), 2.6, 3.4)
		s.punch(0.09, 0.6))
	s.slow(hit + 0.02, 0.3, 0.6)
	# The body hasn't heard yet.
	c.a.track.move(hit, hit + 0.12, {&"hand_l": Vector3(0.36, 0.6, 0.2), &"hand_r": Vector3(-0.36, 0.58, 0.2), &"bend": Vector3(-4.0, 0.0, -4.0)}, &"out")
	s.at(hit + 0.7, func() -> void: s.drop(c.a, s.dir(Vector3(0.25, 0.0, 1.0)) * 0.6, s.dir(Vector3.RIGHT) * 0.9))
	k.move(hit + 0.45, hit + 0.8, {&"tool": CineTool.point(Vector3(0.3, -0.8, 0.4), Vector3(0.0, 0.5, 0.8)), &"hand_r": Vector3(-0.32, 0.9, 0.2), &"bend": Vector3(4.0, 0.0, 0.0), &"hips_r": Vector3.ZERO, &"hand_l": Vector3(0.28, 0.9, 0.08)})
	DeathFinishers._from(c, t - 0.05, Vector3(1.9, 1.15, -0.1), Vector3(0.0, 1.0, 0.4), 48.0)
	DeathFinishers._from(c, hit - 0.1, Vector3(1.4, 1.0, -0.55), Vector3(0.0, 1.0, 0.3), 46.0)
	DeathFinishers._from(c, hit + 0.7, Vector3(1.85, 0.75, -0.9), Vector3(0.0, 0.95, 0.2), 54.0, &"out")
	DeathFinishers._rise(c, hit + 1.35, hit + 2.0)


# ------------------------------------------------------------------ the Incense Master

## Has him up by the helmet, and puts the Gauss fist through it.
static func _gauntlet(c: DeathContext) -> void:
	var s: CineStage = c.stage
	var k: PoseTrack = c.k.track
	c.arrive = c.down + 0.35
	var t: float = c.arrive
	var at: Vector3 = c.spot + Vector3(0.05, 0.0, 1.0)
	DeathFinishers._open(c)
	c.bring(c.k, at, t, false)
	k.key(t, CinePose.fight({&"root": at, &"yaw": 180.0, &"look": c.head()}))
	s.at(t, func() -> void:
		s.cam.keep.append(c.k.ref(&"head", Vector3(0.0, 0.2, 0.0)))
		s.sound(&"boss_roar", c.k.point(&"head"), 0.0))
	k.move(t, t + 0.26, {&"hand_l": c.a.ref(&"head", Vector3(0.09, 0.17, 0.02)), &"fist_l": 0.55, &"bend": Vector3(24.0, -10.0, 0.0)}, &"out")
	s.at(t + 0.26, func() -> void:
		s.sound(&"clinch_grab", c.a.point(&"head"), 2.0)
		c.a.hit(s.dir(Vector3.BACK), 0.8))
	c.a.track.move(t + 0.26, t + 0.6, {&"hips": Vector3(0.0, 0.52, 0.02), &"bend": Vector3(-4.0, 0.0, 0.0), &"head_r": Vector3(-18.0, 0.0, 0.0), &"neck_r": Vector3(-8.0, 0.0, 0.0),
			&"hand_l": c.k.ref(&"forearm.L", Vector3(0.0, 0.16, 0.0)), &"hand_r": Vector3(-0.34, 0.6, 0.25), &"fist_l": 0.7, &"tremble": 2.0})
	var hit: float = t + 1.1
	k.move(t + 0.4, hit - 0.11, {&"hand_r": Vector3(-0.42, 1.3, -0.34), &"fist_r": 1.0, &"bend": Vector3(10.0, -42.0, 0.0), &"hips_r": Vector3(0.0, -16.0, 0.0), &"elbow_r": Vector3(-0.8, 0.1, -1.0)}, &"io")
	s.at(t + 0.5, func() -> void: s.sound(&"boss_charge", c.k.point(&"hand.R"), 2.0))
	k.move(hit - 0.11, hit, {&"hand_r": c.a.ref(&"head", Vector3(0.0, 0.1, 0.1)), &"bend": Vector3(28.0, 26.0, 0.0), &"hips_r": Vector3(0.0, 12.0, 0.0)}, &"in")
	k.move(hit, hit + 0.12, {&"hand_r": Vector3(0.06, 0.96, 1.05), &"bend": Vector3(36.0, 40.0, 0.0), &"hand_l": Vector3(0.5, 1.2, -0.1)}, &"out")
	s.at(hit, func() -> void:
		s.sound(&"boss_pound", c.a.point(&"head"), 3.0)
		s.sound(&"exec_skull", c.a.point(&"head"), 3.0)
		Gore.burst_chunks(c.a.point(&"head"), s.dir(Vector3(0.0, 0.3, -1.0)), 9, 7.0)
		Gore.spray(c.a.point(&"head"), s.dir(Vector3(0.0, 0.35, -1.0)), 3.0, 60)
		c.behead(s.dir(Vector3(0.1, 0.35, -1.0)) * 9.0)
		s.open_wound(c.a, &"neck", Vector3(0.0, 0.06, 0.0), Vector3(0.0, 1.0, -0.2), 2.4, 3.0)
		s.punch(0.13, 1.5, Vector3(1.0, 1.0, 0.3)))
	s.slow(hit + 0.02, c.cfg.slow_speed, 0.55)
	c.a.track.key(hit - 0.03, {&"hand_l": Vector3(0.42, 0.75, 0.3), &"hand_r": Vector3(-0.42, 0.7, 0.3), &"fist_l": 0.1}, &"cut")
	s.at(hit + 0.06, func() -> void: s.drop(c.a, s.dir(Vector3(0.1, 0.15, -1.0)) * 3.4, s.dir(Vector3.LEFT) * 3.5))
	# Shakes it off his knuckles.
	k.move(hit + 0.5, hit + 0.8, {&"hand_r": Vector3(-0.3, 1.15, 0.45), &"bend": Vector3(8.0, 4.0, 0.0), &"hips_r": Vector3.ZERO, &"elbow_r": null})
	k.move(hit + 0.85, hit + 0.97, {&"hand_r": Vector3(-0.42, 0.72, 0.4)}, &"in")
	s.at(hit + 0.97, func() -> void: s.sound(&"exec_flick", c.k.point(&"hand.R"), 0.0))
	DeathFinishers._from(c, t - 0.05, Vector3(2.4, 1.2, 0.1), Vector3(0.0, 1.15, 0.5), 52.0)
	DeathFinishers._from(c, hit - 0.12, Vector3(1.75, 1.05, -0.25), Vector3(0.0, 1.15, 0.4), 50.0)
	DeathFinishers._from(c, hit + 0.7, Vector3(2.3, 0.8, -0.7), Vector3(0.0, 1.0, 0.3), 58.0, &"out")
	DeathFinishers._rise(c, hit + 1.15, hit + 1.9)


## A boot like a bollard, on his chest and then on his head.
static func _stomp(c: DeathContext) -> void:
	var s: CineStage = c.stage
	var k: PoseTrack = c.k.track
	c.arrive = c.down + 0.3
	var t: float = c.arrive
	var at: Vector3 = c.spot + Vector3(0.5, 0.0, -0.2)
	DeathFinishers._open(c)
	c.bring(c.k, at, t, false)
	k.key(t, CinePose.stand({&"root": at, &"yaw": -110.0, &"look": c.chest(), &"fist_l": 0.8, &"fist_r": 1.0}))
	s.at(t, func() -> void: s.cam.keep.append(c.k.ref(&"head", Vector3(0.0, 0.2, 0.0))))
	var first: float = t + 0.5
	_boot(c, t + 0.04, first, c.a.ref(&"chest", Vector3(0.0, 0.04, 0.12)))
	s.at(first, func() -> void:
		s.sound(&"clinch_crunch", c.a.point(&"chest"), 3.0)
		s.punch(0.07, 0.9)
		c.a.hit(Vector3.DOWN, 1.6)
		Gore.spray(c.a.point(&"head", DeathContext.FACE), Vector3.UP, 1.5, 26)
		c.soak(0.1))
	c.a.track.move(first, first + 0.08, {&"bend": Vector3(26.0, 0.0, 0.0), &"foot_l": Vector3(0.22, 0.34, 0.66), &"foot_r": Vector3(-0.24, 0.3, 0.52), &"hand_l": Vector3(0.5, 0.42, -0.1), &"hand_r": Vector3(-0.5, 0.42, -0.05)}, &"out")
	c.a.track.move(first + 0.08, first + 0.4, {&"bend": Vector3(0.0, 0.0, 0.0), &"foot_l": Vector3(0.22, 0.0, 0.7), &"foot_r": Vector3(-0.26, 0.0, 0.55), &"hand_l": Vector3(0.6, 0.08, -0.2), &"hand_r": Vector3(-0.58, 0.08, -0.2)}, &"in")
	# Half a step up, to his head.
	var by: Vector3 = at + Vector3(0.0, 0.0, -0.36)
	k.move(first + 0.2, first + 0.5, {&"root": by})
	k.step(first + 0.3, first + 0.5, &"foot_l", CineRef.at(c.ground(by + Vector3(0.05, 0.0, -0.18))))
	var last: float = first + 1.0
	_boot(c, first + 0.36, last, c.a.ref(&"head", Vector3(0.0, 0.1, 0.06)))
	s.at(last, func() -> void:
		s.sound(&"boss_pound", c.a.point(&"head"), 2.0)
		s.sound(&"exec_skull", c.a.point(&"head"), 4.0)
		s.punch(0.14, 1.6, Vector3(1.0, 1.0, 0.3))
		Gore.burst_chunks(c.a.point(&"head"), Vector3.UP, 9, 5.0)
		Gore.spray(c.a.point(&"head"), Vector3.UP, 2.6, 60)
		Gore.pool_under(c.a.point(&"head"), 0.9)
		c.behead(s.dir(Vector3(-0.5, 0.5, -1.0)) * 5.0)
		s.open_wound(c.a, &"neck", Vector3(0.0, 0.05, 0.0), Vector3(0.0, 1.0, 0.3), 2.0, 2.6))
	s.slow(last + 0.02, c.cfg.slow_speed, c.cfg.slow_seconds)
	s.at(last + 0.12, func() -> void: s.drop(c.a))
	k.move(last + 0.45, last + 0.8, {&"foot_r": Vector3(-0.17, 0.0, 0.05), &"toe_r": Vector3(0.0, -12.0, 0.0), &"hips": Vector3(0.0, 0.95, 0.0), &"bend": Vector3(4.0, 0.0, 0.0)})
	DeathFinishers._across(c, t, Vector3(-2.2, 1.0, -1.9), Vector3(0.1, 1.05, -0.2), 56.0)
	DeathFinishers._across(c, first - 0.05, Vector3(-2.1, 0.65, -1.7), Vector3(0.1, 0.95, -0.3), 56.0)
	DeathFinishers._across(c, last - 0.08, Vector3(-1.9, 0.4, -1.9), Vector3(0.15, 0.85, -0.5), 56.0)
	DeathFinishers._rise(c, last + 0.7, last + 1.45)


static func _boot(c: DeathContext, from: float, hit: float, target: CineRef) -> void:
	c.k.track.move(from, hit - 0.12, {&"foot_r": Vector3(-0.12, 0.66, 0.3), &"toe_r": Vector3(-14.0, 0.0, 0.0), &"hips": Vector3(0.05, 0.96, -0.03), &"bend": Vector3(-6.0, 0.0, 0.0),
			&"hand_l": Vector3(0.5, 1.15, 0.1), &"hand_r": Vector3(-0.5, 1.15, 0.05)}, &"out")
	c.k.track.move(hit - 0.12, hit, {&"foot_r": target, &"toe_r": Vector3(4.0, 0.0, 0.0), &"hips": Vector3(0.0, 0.86, 0.1), &"bend": Vector3(30.0, 0.0, 0.0)}, &"in")


static func _stomp_down(c: DeathContext) -> void:
	var s: CineStage = c.stage
	DeathFinishers._open(c)
	var t: float = c.down + 0.5
	DeathFinishers._over_body(c, c.k, t, 0.62, CinePose.stand({&"look": c.chest(), &"fist_l": 0.8, &"fist_r": 1.0}))
	DeathFinishers._side_shot(c, c.down + 0.1, t)
	var hit: float = t + 0.8
	for i: int in 2:
		_boot(c, hit - 0.44, hit, c.a.ref(&"chest", Vector3(0.0, 0.06, 0.1)))
		s.at(hit, func() -> void:
			s.sound(&"clinch_crunch", c.a.point(&"chest"), 3.0)
			s.punch(0.09, 1.1)
			c.hole(&"chest", DeathContext.CHEST, Vector3.DOWN, 1.8)
			Gore.burst_chunks(c.a.point(&"chest"), Vector3.UP, 4, 4.0)
			Gore.pool_under(c.a.point(&"chest"), 0.6 + 0.3 * i))
		if i == 0:
			hit += 0.6
	s.slow(hit + 0.02, c.cfg.slow_speed, c.cfg.slow_seconds)
	c.k.track.move(hit + 0.45, hit + 0.8, {&"foot_r": Vector3(-0.17, 0.0, 0.0), &"toe_r": Vector3(0.0, -12.0, 0.0), &"hips": Vector3(0.0, 0.95, 0.0), &"bend": Vector3(4.0, 0.0, 0.0)})
	s.cam.cut(t + 0.3, c.spot + Vector3(1.05, 0.38, -2.1), c.spot + Vector3(0.0, 0.95, 0.2), 58.0, 4.0)
	DeathFinishers._from(c, hit + 0.3, Vector3(1.15, 0.36, -1.9), Vector3(0.0, 0.85, 0.2), 56.0)
	DeathFinishers._rise(c, hit + 0.6, hit + 1.35)
