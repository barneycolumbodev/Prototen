class_name DeathBeasts
extends RefCounted
## Finishers by what isn't a man (docs/design.md §5.11): the attack dogs and
## the hunter-killers keep their own rigs and clips; the scene moves them.

static func acts() -> Array[DeathAct]:
	return [
		DeathAct.finisher(&"maul", DeathContext.Ends.BACK, _dog, _maul, 2.0),
		DeathAct.finisher(&"maul_down", DeathContext.Ends.LIMP, _dog, _maul, 1.0),
		DeathAct.finisher(&"saw", DeathContext.Ends.KNEES, _baseline, _saw, 2.0),
		DeathAct.finisher(&"rail", DeathContext.Ends.LIMP, _railed, _rail, 1.0),
		DeathAct.finisher(&"hammer", DeathContext.Ends.LIMP, _heavy, _hammer, 2.0),
	]


static func _dog(c: DeathContext) -> bool:
	return c.killer is AttackDog and c.killer.global_position.distance_to(c.player.global_position) < c.cfg.stand_in_range


static func _baseline(c: DeathContext) -> bool:
	return c.killer is HunterKiller and not c.killer is HeavyDestroyer and (c.killer as HunterKiller).flight == null


## The one with turbines shoots from up there.
static func _railed(c: DeathContext) -> bool:
	return c.killer is HunterKiller and not c.killer is HeavyDestroyer


static func _heavy(c: DeathContext) -> bool:
	return c.killer is HeavyDestroyer and c.way_in > 2.0


## The scene has it: its own mind and the steps between frames are off.
static func hold(n: Node3D) -> void:
	n.set_physics_process(false)
	SmoothMotion.off(n)
	var bot: HunterKiller = n as HunterKiller
	if bot:
		bot.velocity = Vector3.ZERO
	if bot and bot.flight == null:
		bot._enter(HunterKiller.State.SUPPORT)


static func let_go(n: Node3D) -> void:
	n.rotation = Vector3(0.0, n.rotation.y, 0.0)
	SmoothMotion.on(n)
	n.reset_physics_interpolation()
	n.set_physics_process(true)
	var bot: HunterKiller = n as HunterKiller
	if bot and bot.alive and bot.flight == null:
		bot.kit.motor.stop()
		bot.rig.walk()
		bot._enter(HunterKiller.State.SUPPORT)
	var dog: AttackDog = n as AttackDog
	if dog and dog.alive:
		dog._play(&"idle_snarl", 0.3)


## From where it is, if that's near, else from just out of the picture.
static func _start(c: DeathContext, to: Vector3, reach: float) -> Vector3:
	var here: Vector3 = c.local(c.killer.global_position)
	here.y = 0.0
	if here.distance_to(to) <= reach and absf(c.local(c.killer.global_position).y) < 0.8:
		return here
	return to + Vector3(0.0, 0.0, minf(reach, maxf(c.way_in - to.z, 0.5)))


static func _put(c: DeathContext, at: Vector3, face: Vector3) -> void:
	var p: Vector3 = c.world(at)
	var y: float = c.stage.floor_under(p + Vector3.UP * 0.4)
	p.y = y if is_finite(y) else p.y
	c.killer.global_position = p
	var d: Vector3 = face - at
	c.killer.global_rotation = Vector3(0.0, c.stage.yaw + atan2(d.x, d.z), 0.0)


# ------------------------------------------------------------------ the dog

## It doesn't let go. Forepaws on his chest, his throat in its teeth, shaking.
static func _maul(c: DeathContext) -> void:
	var s: CineStage = c.stage
	var dog: AttackDog = c.killer as AttackDog
	DeathFinishers._open(c)
	var posed: bool = c.ends == DeathContext.Ends.BACK
	var t: float = c.down + 0.12
	# Alongside him, head in, so its side is to the camera and he can be seen.
	var side: Vector3 = Vector3(0.78, 0.0, -0.05)
	var from: Vector3 = _start(c, c.spot + side, 6.0)
	var out: float = t + 2.0
	dog._play(&"run", 0.1, 1.2)
	s.at(0.02, func() -> void: s.sound(&"dog_snarl", dog.head_position(), 2.0))
	s.during(0.05, t, func(w: float, _d: float) -> void:
		if dog.alive:
			_put(c, from.lerp(c.spot + side, w * w * (3.0 - 2.0 * w)), c.local(c.a.point(&"chest"))))
	s.at(t, func() -> void:
		s.cam.keep.append(CineRef.at(c.spot + Vector3(0.6, 0.6, 0.0)))
		dog._play(&"bite", 0.08, 1.0)
		s.sound(&"dog_bite", dog.head_position(), 3.0)
		s.punch(0.05, 0.5)
		s.open_wound(c.a, &"neck", DeathContext.THROAT, Vector3(0.5, 0.8, 0.5), 2.0, 3.4))
	var bones: Array[int] = [dog.skeleton.find_bone("tripo__Spine_4"), dog.skeleton.find_bone("tripo__Head_0")]
	s.during(t, out, func(_w: float, delta: float) -> void:
		if not dog.alive:
			return
		var on: float = s.t - t
		var worry: float = sin(on * 34.0) * (0.6 + 0.4 * sin(on * 5.0))
		var throat: Vector3 = c.a.point(&"neck", DeathContext.THROAT)
		var mouth: Vector3 = dog.head_position() + dog.global_basis.z * 0.1
		var fix: Vector3 = throat - mouth
		dog.global_position += Vector3(fix.x, 0.0, fix.z) * minf(1.0, delta * 14.0)
		# Down on its elbows over him: the front of it drops as far as it has to.
		var low: float = clampf(asin(clampf((mouth.y - throat.y) / 0.95 + sin(dog.global_rotation.x), -0.6, 0.6)), -0.5, 0.62)
		dog.global_rotation = Vector3(lerpf(dog.global_rotation.x, low, minf(1.0, delta * 12.0)), dog.global_rotation.y + worry * 0.06, worry * 0.2)
		for b: int in bones:
			if b >= 0:
				var g: Transform3D = dog.skeleton.get_bone_global_pose(b)
				g.basis = Basis((dog.skeleton.global_basis.inverse() * Vector3.UP).normalized(), worry * 0.24) * g.basis
				dog.skeleton.set_bone_global_pose(b, g))
	for i: int in 8:
		var b: float = t + 0.14 + i * 0.22
		s.at(b, func() -> void:
			var at: Vector3 = c.a.point(&"neck", DeathContext.THROAT)
			var way: Vector3 = s.xf.basis.x * (1.0 if i % 2 == 0 else -1.0)
			Gore.spray(at, (way + Vector3.UP * 0.7).normalized(), 1.3, 20)
			c.soak(0.05)
			s.sound(&"dog_growl" if i % 3 == 0 else &"impact_flesh", at, 1.0, 0.12)
			s.cam.shake(0.12)
			if dog.anim.current_animation != &"bite":
				dog._play(&"bite", 0.05, 1.3)
			else:
				dog.anim.seek(0.2)
			if c.a.limp:
				c.a.fall.push(&"head", way * 9.0, at)
				c.a.fall.push(&"chest", way * 16.0, at)
			else:
				c.a.jolt(&"head", Vector3(0.0, 0.0, 170.0 if i % 2 == 0 else -170.0))
				c.a.jolt(&"chest", Vector3(0.0, 0.0, 70.0 if i % 2 == 0 else -70.0)))
	if posed:
		# He gets both hands on it. For a while.
		c.a.track.move(t, t + 0.2, {&"hand_l": Vector3(0.34, 0.5, -0.42), &"hand_r": Vector3(-0.1, 0.52, -0.4), &"fist_l": 0.7, &"fist_r": 0.7, &"tremble": 3.0,
				&"foot_l": Vector3(0.2, 0.0, 0.42), &"foot_r": Vector3(-0.24, 0.06, 0.62)}, &"out")
		c.a.track.move(t + 0.5, t + 0.9, {&"foot_l": Vector3(0.24, 0.0, 0.72), &"foot_r": Vector3(-0.22, 0.0, 0.4)})
		c.a.track.move(t + 1.0, t + 1.4, {&"hand_l": Vector3(0.6, 0.08, -0.25), &"hand_r": Vector3(-0.56, 0.08, -0.3), &"fist_l": 0.1, &"fist_r": 0.1, &"tremble": 0.0, &"foot_r": Vector3(-0.26, 0.0, 0.66)}, &"in")
		s.at(out - 0.35, func() -> void: s.drop(c.a))
	# The last one comes away with something.
	s.at(out - 0.3, func() -> void:
		var at: Vector3 = c.a.point(&"neck", DeathContext.THROAT)
		Gore.burst_chunks(at, (Vector3.UP + s.xf.basis.x * 0.6).normalized(), 4, 4.0)
		Gore.spray(at, (Vector3.UP + s.xf.basis.x).normalized(), 2.2, 40)
		s.sound(&"dog_snarl", at, 2.0)
		Gore.pool_under(at, 0.8))
	s.slow(out - 0.29, c.cfg.slow_speed, c.cfg.slow_seconds)
	s.at(out, func() -> void:
		if dog.alive:
			dog._play(&"idle_snarl", 0.3))
	s.during(out, out + 0.4, func(_w: float, delta: float) -> void:
		if dog.alive:
			dog.global_rotation = Vector3(move_toward(dog.global_rotation.x, 0.0, delta * 2.0), dog.global_rotation.y, move_toward(dog.global_rotation.z, 0.0, delta * 2.0)))
	DeathFinishers._from(c, t, Vector3(1.2, 0.75, -2.0), Vector3(0.2, 0.4, -0.3), 54.0)
	DeathFinishers._from(c, t + 0.6, Vector3(-1.0, 0.45, -1.65), Vector3(0.25, 0.32, -0.45), 48.0)
	DeathFinishers._from(c, out - 0.2, Vector3(-1.25, 0.4, -1.25), Vector3(0.25, 0.3, -0.45), 44.0)
	DeathFinishers._rise(c, out + 0.45, out + 1.15)


# ------------------------------------------------------------------ the hunter-killers

## Walks the machine to `to` by `t`, its own feet doing it.
static func _march(c: DeathContext, bot: HunterKiller, to: Vector3, t: float, upto: float) -> void:
	var from: Vector3 = _start(c, to, 3.4)
	c.stage.during(0.03, upto, func(_w: float, delta: float) -> void:
		if not bot.alive:
			return
		var w: float = smoothstep(0.0, 1.0, clampf(c.stage.t / t, 0.0, 1.0))
		_put(c, from.lerp(to, w), c.spot)
		if w < 1.0:
			bot.rig.advance_gait(delta * clampf(from.distance_to(to) / t / bot.rig.paces[HK09.Mode.WALK], 0.0, 3.0)))


## The saw comes down through his collar and doesn't stop at it.
static func _saw(c: DeathContext) -> void:
	var s: CineStage = c.stage
	var bot: HunterKiller = c.killer as HunterKiller
	c.arrive = maxf(c.down + 0.3, 1.5)
	var t: float = c.arrive
	var to: Vector3 = c.spot + Vector3(-0.06, 0.0, 0.7)
	# The saw is on its right arm.
	s.cam.lead = 1.0
	DeathFinishers._open(c)
	_march(c, bot, to, t, 20.0)
	var bite: float = t + 0.5
	var out: float = bite + 0.95
	s.at(t - 0.1, func() -> void:
		s.cam.keep.append(CineRef.at(to + Vector3(0.0, 2.0, 0.0)))
		bot.kit.sound(&"hk09_saw", 1.6))
	c.a.track.move(c.down, t + 0.2, {&"look": CineRef.at(to + Vector3(0.0, 1.8, 0.0)), &"bend": Vector3(0.0, 0.0, 3.0)})
	s.during(0.03, 20.0, func(_w: float, delta: float) -> void:
		if not bot.alive:
			return
		var blade: Vector3 = Vector3.INF
		if s.t > t - 0.1 and s.t < out + 0.5:
			var high: Vector3 = c.world(c.spot + Vector3(0.38, 1.95, 0.42))
			var neck: Vector3 = c.a.point(&"chest", Vector3(0.12, 0.2, 0.05))
			var belly: Vector3 = c.a.point(&"spine", Vector3(-0.02, 0.02, 0.05))
			if s.t < bite:
				blade = high.lerp(neck, smoothstep(bite - 0.22, bite, s.t))
			elif s.t < out:
				blade = neck.lerp(belly, (s.t - bite) / (out - bite))
			else:
				blade = belly.lerp(c.world(c.spot + Vector3(0.6, 1.5, 0.8)), smoothstep(out, out + 0.3, s.t))
		bot.kit.update(delta, Vector3.INF, 0.0, blade))
	s.at(bite, func() -> void:
		s.punch(0.07, 0.8)
		s.sound(&"axe_hit", c.a.point(&"chest"), 2.0)
		s.open_wound(c.a, &"chest", Vector3(0.1, 0.16, 0.06), Vector3(0.3, 1.0, 0.4), 2.2, 3.4))
	s.during(bite, out, func(w: float, delta: float) -> void:
		var at: Vector3 = c.a.point(&"chest", Vector3(0.1, lerpf(0.18, -0.12, w), 0.08))
		if randf() < delta * 26.0:
			# Off the teeth, back over the machine.
			Gore.spray(at, s.dir(Vector3(randf_range(-0.2, 0.5), 1.0, randf_range(0.1, 0.9))), 2.0, 14)
			c.a.jolt(&"chest", Vector3(randf_range(-70.0, 70.0), randf_range(-70.0, 70.0), randf_range(-70.0, 70.0)))
			s.cam.shake(0.1)
			c.soak(0.04)
		if randf() < delta * 9.0:
			Fx._emit(&"sparks", at, s.dir(Vector3(-0.3, 1.0, 0.5)), Color(1.0, 0.75, 0.4), 6, 0.7)
			Gore.burst_chunks(at, s.dir(Vector3(-0.2, 1.0, 0.4)), 1, 4.0))
	c.a.track.move(bite, bite + 0.12, {&"bend": Vector3(6.0, 0.0, -24.0), &"hips": Vector3(0.0, 0.36, -0.1), &"head_r": Vector3(-10.0, 0.0, -26.0), &"look": null, &"hand_l": Vector3(0.4, 0.9, 0.35), &"hand_r": Vector3(-0.42, 0.86, 0.3), &"tremble": 7.0}, &"out")
	c.a.track.move(out - 0.3, out, {&"hand_l": Vector3(0.36, 0.45, 0.1), &"hand_r": Vector3(-0.36, 0.42, 0.1), &"tremble": 2.0})
	s.slow(bite + 0.3, 0.5, 0.35)
	s.at(out + 0.04, func() -> void:
		Gore.burst_chunks(c.a.point(&"spine"), Vector3.UP, 6, 5.0)
		Gore.pool_under(c.a.point(&"hips"), 1.0)
		s.drop(c.a, s.dir(Vector3(-0.6, 0.0, -0.5)) * 1.5, s.dir(Vector3(0.0, 0.0, -1.0)) * 2.0))
	DeathFinishers._from(c, t, Vector3(2.1, 1.2, -0.7), Vector3(0.0, 1.3, 0.5), 54.0)
	DeathFinishers._from(c, bite - 0.05, Vector3(1.55, 1.0, -0.3), Vector3(0.05, 1.15, 0.45), 54.0)
	DeathFinishers._from(c, out + 0.1, Vector3(1.4, 0.75, -0.75), Vector3(0.0, 1.05, 0.4), 58.0)
	DeathFinishers._rise(c, out + 0.75, out + 1.45)


## It stands off, charges the rail at what's left of him and lets it go.
static func _rail(c: DeathContext) -> void:
	var s: CineStage = c.stage
	var bot: HunterKiller = c.killer as HunterKiller
	DeathFinishers._open(c)
	var fire: float = c.down + 1.15
	s.at(c.down + 0.15, func() -> void: bot.kit.sound(&"hk09_coil", 1.0))
	s.during(0.03, 20.0, func(_w: float, delta: float) -> void:
		if bot.alive:
			var target: Vector3 = c.a.point(&"chest") if s.t < fire + 0.5 else Vector3.INF
			var to: Vector3 = target - bot.global_position if target.is_finite() else Vector3.ZERO
			if to.length_squared() > 0.1:
				bot.global_rotation = Vector3(0.0, rotate_toward(bot.global_rotation.y, atan2(to.x, to.z), delta * 3.0), 0.0)
			bot.kit.update(delta, target, clampf((s.t - c.down) / (fire - c.down), 0.0, 1.0) if s.t < fire else 0.0, Vector3.INF))
	s.at(fire, func() -> void:
		if not bot.alive:
			return
		var from: Vector3 = bot.kit.left.mount_pose() * Vector3(0.0, 0.0, 0.8)
		var at: Vector3 = c.a.point(&"chest")
		var d: Vector3 = (at - from).normalized()
		bot.kit.recoil()
		s.sound(&"hk09_rail_shot", from, 5.0)
		Fx.gauss_beam(from, at + d * 0.6, Color(0.55, 0.78, 1.0))
		s.punch(0.12, 1.4, Vector3(1.0, 1.0, 0.3))
		for bone: StringName in [&"chest", &"spine", &"hips"]:
			c.hole(bone, Vector3.ZERO, d, 2.0)
		Gore.burst_chunks(at, (d + Vector3.UP).normalized(), 12, 7.5)
		Gore.pool_under(at, 1.0)
		c.behead((d * 1.4 + Vector3.UP).normalized() * 6.5)
		s.open_wound(c.a, &"neck", Vector3(0.0, 0.06, 0.0), Vector3(0.0, 1.0, 0.1), 2.0, 2.6)
		if c.a.limp:
			c.a.fall.throw(d * 3.4 + Vector3.UP * 2.8, s.xf.basis.x * -5.0))
	s.slow(fire + 0.03, c.cfg.slow_speed, 0.5)
	s.cam.shot(c.down + 0.3, c.spot + Vector3(1.5, 0.75, -2.2), c.spot + Vector3(0.0, 0.9, 1.2), 56.0)
	s.cam.shot(fire, c.spot + Vector3(1.35, 0.7, -2.4), c.spot + Vector3(0.0, 0.8, 1.0), 54.0)
	DeathFinishers._rise(c, fire + 1.1, fire + 1.9)


## The hammer goes up, lights, and comes down where he's lying.
static func _hammer(c: DeathContext) -> void:
	var s: CineStage = c.stage
	var bot: HeavyDestroyer = c.killer as HeavyDestroyer
	DeathFinishers._open(c)
	var t: float = c.down + 0.45
	var hit: float = t + 0.95
	var ahead: float = bot.ground.cfg.stomp_ahead
	var pos: Array[Vector3] = [_start(c, c.spot + Vector3(0.0, 0.0, ahead), 5.0)]
	s.at(t, func() -> void:
		s.cam.keep.append(CineRef.at(pos[0] + Vector3(0.0, 2.3, 0.0)))
		if bot.alive:
			(bot.rig as HK12).strike(&"Slam", 0.95))
	s.during(0.03, 20.0, func(_w: float, delta: float) -> void:
		if not bot.alive:
			return
		bot.arms.heat = 1.0 if s.t > hit - 0.4 and s.t < hit + 0.1 else 0.0
		var pace: float = 0.0
		if s.t < hit - 0.12:
			# To wherever he's come to rest, near enough for the hammer.
			var body: Vector3 = c.local(c.a.point(&"chest")) if s.t > c.down * 0.7 else c.spot
			body.y = 0.0
			var way: Vector3 = body - pos[0]
			var goal: Vector3 = body - way.normalized() * ahead
			var left: float = maxf((t if s.t < t else hit - 0.12) - s.t, 0.08)
			pace = minf(pos[0].distance_to(goal) / left, 5.0)
			pos[0] = pos[0].move_toward(goal, pace * delta)
			_put(c, pos[0], body)
		if s.t >= t:
			bot.rig.advance_gait(delta)
		elif pace > 0.05:
			bot.rig.advance_gait(delta * clampf(pace / bot.rig.paces[HK09.Mode.WALK], 0.4, 2.6))
		bot.arms.update(delta, Vector3.INF, 0.0, Vector3.INF))
	s.at(hit - 0.4, func() -> void: s.sound(&"hk12_swing", bot.arms.head(), 4.0))
	s.at(hit, func() -> void:
		var at: Vector3 = c.a.point(&"chest")
		s.sound(&"hk12_slam", at, 5.0)
		s.sound(&"hk12_smash", at, 4.0)
		s.punch(0.16, 1.8, Vector3(1.0, 1.0, 0.4))
		if Fx.enabled:
			Fx.explosion_fx().shockwave(at + Vector3.DOWN * 0.08, Vector3.UP, 2.6)
			Fx.debris(at, Vector3.UP * 4.5, Color(0.34, 0.33, 0.31), 0.09, 9, 2.4)
		Gore.burst_chunks(at, Vector3.UP, 14, 7.0)
		for i: int in 5:
			var a: float = TAU * i / 5.0
			Gore.spray(at, Vector3(cos(a), 0.7, sin(a)).normalized(), 2.6, 26)
		Gore.pool_under(at, 1.3)
		c.soak(0.6)
		c.behead(s.dir(Vector3(-0.6, 0.7, -1.0)) * 6.0)
		s.open_wound(c.a, &"neck", Vector3(0.0, 0.06, 0.0), Vector3(0.0, 1.0, 0.1), 2.0, 2.4)
		if c.a.limp:
			c.a.fall.push(&"chest", Vector3.DOWN * 60.0, at)
			c.a.fall.push(&"thigh.L", Vector3.UP * 34.0, at)
			c.a.fall.push(&"thigh.R", Vector3.UP * 30.0, at))
	s.slow(hit + 0.03, c.cfg.slow_speed, 0.5)
	s.at(c.down + 0.05, func() -> void:
		var l: Array[Vector3] = DeathFinishers._lie(c)
		var at: Vector3 = DeathFinishers._clearer(c, l[0], l[1], 1.0, 2.5, 0.8)
		var look: CineRef = CineRef.at(l[0] - l[1] * 0.75 + Vector3.UP * 1.1)
		s.cam.shot(t, CineRef.at(at), look, 62.0)
		s.cam.shot(hit + 0.8, CineRef.at(at - Vector3.UP * 0.25), look, 60.0))
	DeathFinishers._rise(c, hit + 1.2, hit + 1.95)
