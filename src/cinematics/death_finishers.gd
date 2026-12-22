class_name DeathFinishers
extends RefCounted
## Whoever killed him makes sure (docs/design.md §5.11): the ones with guns.
## Blades are in DeathBlades, dogs and machines in DeathBeasts. `c.spot` is
## where the operative's hips are by then, the finisher stands at +Z of it.

static var _all: Array[DeathAct] = []


static func all() -> Array[DeathAct]:
	if _all.is_empty():
		_all = [
			DeathAct.finisher(&"burst", DeathContext.Ends.KNEES, _rifle, _burst, 2.0),
			DeathAct.finisher(&"burst_down", DeathContext.Ends.LIMP, _rifle, _burst_down, 1.0),
			DeathAct.finisher(&"officer", DeathContext.Ends.KNEES, _officer, _officer_kick, 4.0),
			DeathAct.finisher(&"magnum", DeathContext.Ends.KNEES, _revolver, _magnum, 2.0),
			DeathAct.finisher(&"magnum_down", DeathContext.Ends.LIMP, _revolver, _magnum_down, 1.0),
			DeathAct.finisher(&"boot_shell", DeathContext.Ends.BACK, _pump, _boot_shell, 2.0),
			DeathAct.finisher(&"shell_down", DeathContext.Ends.LIMP, _pump, _shell_down, 1.0),
			DeathAct.finisher(&"hose", DeathContext.Ends.KNEES, _flamer, _hose, 2.0),
			DeathAct.finisher(&"hose_down", DeathContext.Ends.LIMP, _flamer, _hose, 1.0),
			DeathAct.finisher(&"dance", DeathContext.Ends.LIMP, _far_gun, _dance, 1.0),
			DeathAct.finisher(&"second_shot", DeathContext.Ends.KNEES, _far_single, _second_shot, 3.0),
			DeathAct.finisher(&"one_more_shell", DeathContext.Ends.LIMP, _launcher, _one_more_shell, 3.0),
			DeathAct.finisher(&"belt", DeathContext.Ends.LIMP, _belt_boss, _belt, 3.0),
		]
		_all.append_array(DeathBlades.acts())
		_all.append_array(DeathBeasts.acts())
	return _all


static func find(id: StringName) -> DeathAct:
	for f: DeathAct in all():
		if f.id == id:
			return f
	return null


## On his feet, near enough to come over, with a gun he can carry.
static func _walks(c: DeathContext) -> bool:
	return c.enemy != null and c.enemy.config.weapon != null and c.enemy.config.mg_role == EnemyConfig.MgRole.NONE and c.enemy.jet == null \
			and not c.enemy.config.grenadier and c.enemy.config.glint_time <= 0.0 \
			and c.enemy.global_position.distance_to(c.player.global_position) < c.cfg.stand_in_range and c.way_in > 1.6


static func _gun(c: DeathContext) -> StringName:
	return StringName(c.enemy.config.weapon.resource_path.get_file().get_basename()) if c.enemy != null and c.enemy.config.weapon != null else &""


## A gun that keeps firing, on a man who can walk up with it.
static func _rifle(c: DeathContext) -> bool:
	return _walks(c) and c.enemy.boss == null and c.enemy.config.fire_interval < 0.2 and c.enemy.config.weapon.pellets <= 1


static func _officer(c: DeathContext) -> bool:
	return _rifle(c) and c.enemy.config.officer


static func _revolver(c: DeathContext) -> bool:
	return _walks(c) and _gun(c) == &"magnum44"


static func _pump(c: DeathContext) -> bool:
	return _walks(c) and c.enemy.config.weapon.pellets > 1


static func _flamer(c: DeathContext) -> bool:
	return c.enemy != null and c.enemy.flamer != null and c.enemy.global_position.distance_to(c.player.global_position) < c.cfg.stand_in_range and c.way_in > 1.8


## He stays where he is and keeps shooting: too far, up in the air, behind a machine gun.
static func _far_gun(c: DeathContext) -> bool:
	return c.enemy != null and c.enemy.config.weapon != null and not c.enemy.config.grenadier and not _walks(c) and c.enemy.config.mg_role != EnemyConfig.MgRole.LOADER \
			and c.enemy.config.fire_interval < 0.35 and c.enemy.config.weapon.pellets <= 1


static func _far_single(c: DeathContext) -> bool:
	return c.enemy != null and c.enemy.config.weapon != null and not c.enemy.config.grenadier and not _walks(c) and c.enemy.config.mg_role == EnemyConfig.MgRole.NONE \
			and (c.enemy.config.glint_time > 0.0 or c.enemy.config.fire_interval >= 0.2)


static func _launcher(c: DeathContext) -> bool:
	return c.enemy != null and c.enemy.config.grenadier


static func _belt_boss(c: DeathContext) -> bool:
	return _walks(c) and c.enemy.boss != null and _gun(c) == &"mg42"


# ------------------------------------------------------------------ the picture

## Out of the back of his head and over his shoulder: him, and who's killing him.
static func _open(c: DeathContext) -> void:
	var cam: CineCamera = c.stage.cam
	cam.shot(0.34, Vector3(1.0, 1.72, -2.35), Vector3(0.0, 1.05, 0.7), 60.0, &"out")
	cam.shot(0.75, Vector3(1.75, 1.45, -2.0), Vector3(0.0, 0.95, 0.4), 58.0)


## A shot placed from where he lies or kneels.
static func _from(c: DeathContext, t: float, at: Vector3, look: Vector3, fov: float = 50.0, ease: StringName = &"io", roll: float = 0.0) -> void:
	c.stage.cam.shot(t, c.spot + at, c.spot + look, fov, ease, roll)


## The same, but never from the other side: for the ones where he works from
## one side of the body and the camera belongs on the other.
static func _across(c: DeathContext, t: float, at: Vector3, look: Vector3, fov: float = 50.0, ease: StringName = &"io") -> void:
	c.stage.cam.shot(t, CineRef.at(c.spot + at), CineRef.at(c.spot + look), fov, ease)


## Up and away from the body, on the side he isn't standing; it stays there
## until the operative's back. Where they both ended up is only known by then.
static func _rise(c: DeathContext, t: float, length: float) -> void:
	c.stage.length = length
	c.stage.at(t - 0.45, func() -> void: Gore.pool_under(c.a.point(&"chest"), c.cfg.pool_radius))
	c.stage.at(t - 0.02, func() -> void:
		var cam: CineCamera = c.stage.cam
		cam.keep.clear()
		var l: Array[Vector3] = _lie(c)
		var body: Vector3 = l[0]
		var away: Vector3 = l[1].rotated(Vector3.UP, 0.5 * cam.side)
		cam.cut(t, CineRef.at(body + away * 1.25 + Vector3(0.0, 1.75, 0.0)), c.a.ref(&"chest"), 52.0)
		cam.shot(length + 1.5, CineRef.at(body + away * 0.95 + Vector3(0.0, 3.0, 0.0)), c.a.ref(&"chest"), 50.0, &"out"))


## Nobody comes: he goes down and the camera leaves him there.
static func alone(c: DeathContext) -> void:
	c.watch()
	_open(c)
	var cam: CineCamera = c.stage.cam
	cam.shot(c.down + 0.25, c.spot + Vector3(1.5, 0.55, 1.3), c.a.ref(&"chest"), 52.0)
	cam.shot(c.down + 2.6, c.spot + Vector3(0.6, 2.9, 0.7), c.a.ref(&"chest"), 50.0)
	c.stage.length = c.down + 1.9


## He's on fire: licks of it off him wherever he is, and its light.
static func flames(c: DeathContext, delta: float, strength: float) -> void:
	if not Fx.enabled or randf() > delta * 60.0 * strength:
		return
	var bone: StringName = [&"chest", &"spine", &"hips", &"upper_arm.L", &"upper_arm.R", &"thigh.L", &"thigh.R", &"head"][randi() % 8]
	Fx._emit(&"flame", c.a.point(bone, Vector3(randf_range(-0.1, 0.1), randf_range(-0.05, 0.12), randf_range(-0.08, 0.12))), Vector3.UP,
			Color(1.0, 0.62, 0.24), 9, 0.15 * strength)


# ------------------------------------------------------------------ rifles and submachine guns

## Walks up while he's on his knees, looks at him, empties the rest into him.
static func _burst(c: DeathContext) -> void:
	var s: CineStage = c.stage
	var k: PoseTrack = c.k.track
	c.arrive = c.down + 0.25
	var t: float = c.arrive
	var step: float = clampf(c.enemy.config.fire_interval, 0.06, 0.1)
	var at: Vector3 = c.spot + Vector3(0.06, 0.0, 1.8)
	_open(c)
	c.bring(c.k, at, t)
	k.key(t, CinePose.low_ready({&"root": at, &"yaw": 180.0, &"look": c.head(), &"hand_r": Vector3(-0.17, 1.16, 0.2), &"tool": CineTool.aim(c.chest()),
			&"foot_l": Vector3(0.15, 0.0, 0.2), &"foot_r": Vector3(-0.16, 0.0, -0.18)}))
	k.move(t, t + 0.3, {&"hand_r": Vector3(-0.14, 1.3, 0.24), &"bend": Vector3(11.0, -6.0, 0.0)})
	# He looks up at it.
	c.a.track.move(c.down, t + 0.2, {&"look": c.k.ref(&"head", Vector3(0.0, 0.1, 0.0)), &"bend": Vector3(4.0, 0.0, 4.0)})
	s.at(t, func() -> void:
		s.cam.keep.append(c.k.ref(&"head", Vector3(0.0, 0.2, 0.0)))
		c.enemy.speak(&"contact"))
	var fire: float = t + 0.42
	for i: int in 4:
		s.at(fire + i * step, c.shoot.bind(c.k, &"chest", 1.0))
	s.slow(fire + 0.02, 0.5, 0.4)
	s.at(fire + 3.5 * step, func() -> void:
		s.open_wound(c.a, &"chest", Vector3(0.02, 0.02, 0.13), Vector3(0.0, 0.3, 1.0), 1.4, 2.4)
		s.drop(c.a, s.dir(Vector3(0.1, 0.0, -1.0)) * 1.9, s.dir(Vector3.LEFT) * 1.6))
	# A step in, and the rest of the magazine into what's lying there.
	var more: float = fire + 0.75
	k.move(fire + 0.3, more, {&"root": at + Vector3(0.0, 0.0, -0.45), &"bend": Vector3(17.0, -4.0, 0.0)})
	k.step(fire + 0.3, more - 0.05, &"foot_r", CineRef.at(c.ground(at + Vector3(0.18, 0.0, -0.62))))
	for i: int in 9:
		s.at(more + i * step, c.shoot.bind(c.k, [&"chest", &"spine", &"chest", &"head", &"hips"][i % 5], 1.2))
	var end: float = more + 9 * step
	k.move(end + 0.1, end + 0.5, {&"tool": CineTool.point(Vector3(0.4, -0.6, 0.7)), &"hand_r": Vector3(-0.18, 1.08, 0.18), &"bend": Vector3(6.0, 0.0, 0.0)})
	_from(c, t - 0.05, Vector3(2.35, 1.15, 0.35), Vector3(0.0, 0.95, 0.75), 50.0)
	_from(c, fire + 0.55, Vector3(2.2, 1.0, 0.1), Vector3(0.0, 0.85, 0.7), 50.0)
	s.cam.cut(more - 0.04, c.spot + Vector3(0.85, 0.32, -1.5), c.spot + Vector3(0.0, 0.85, 0.8), 56.0, 5.0)
	_from(c, end + 0.15, Vector3(1.0, 0.36, -1.6), Vector3(0.0, 0.8, 0.8), 54.0)
	_rise(c, end + 0.45, end + 1.25)


## He's already down. That doesn't stop anybody: he walks up to wherever the
## body ended and empties into it.
static func _burst_down(c: DeathContext) -> void:
	var s: CineStage = c.stage
	_open(c)
	var t: float = c.down + 0.5
	var step: float = clampf(c.enemy.config.fire_interval, 0.06, 0.1)
	_over_body(c, c.k, t, 1.5, CinePose.low_ready({&"hand_r": Vector3(-0.15, 1.26, 0.22), &"bend": Vector3(15.0, -6.0, 0.0), &"tool": CineTool.aim(c.chest()), &"look": c.chest()}))
	_side_shot(c, c.down + 0.1, t - 0.15)
	var fire: float = t + 0.3
	for i: int in 12:
		s.at(fire + i * step + (0.22 if i >= 4 else 0.0), c.shoot.bind(c.k, _hurt_bone(i), 1.25))
	s.slow(fire + 0.02, 0.5, 0.35)
	var end: float = fire + 12 * step + 0.22
	c.k.track.move(end + 0.1, end + 0.5, {&"tool": CineTool.point(Vector3(0.4, -0.6, 0.7)), &"hand_r": Vector3(-0.18, 1.08, 0.18), &"bend": Vector3(6.0, 0.0, 0.0)})
	_low_shot(c, fire + 0.34, end)
	_rise(c, end + 0.3, end + 1.1)


static func _hurt_bone(i: int) -> StringName:
	var bones: Array[StringName] = [&"chest", &"spine", &"chest", &"head", &"hips", &"thigh.L"]
	return bones[i % bones.size()]


## `who` comes to `off` metres from wherever the limp body is, and gets `pose`
## there. The body's still moving when he starts, so this looks as it goes.
static func _over_body(c: DeathContext, who: Puppet, t: float, off: float, pose: Dictionary) -> void:
	c.bring(who, c.spot + Vector3(0.1, 0.0, off + 0.35), t)
	c.stage.at(t - 0.01, func() -> void:
		var here: Vector3 = c.local(who.node().global_position)
		var body: Vector3 = c.local(c.a.point(&"chest"))
		var way: Vector3 = body - here
		way.y = 0.0
		var to: Vector3 = here + way.normalized() * clampf(way.length() - off, -0.5, 1.2)
		var yaw: float = rad_to_deg(atan2(way.x, way.z))
		here.y = 0.0
		to.y = 0.0
		pose[&"root"] = here
		pose[&"yaw"] = yaw
		who.track.key(t, pose)
		if here.distance_to(to) > 0.1:
			var face: Basis = Basis(Vector3.UP, deg_to_rad(yaw))
			who.track.move(t, t + 0.34, {&"root": to}, &"out")
			who.track.key(t + 0.18, {&"foot_r": CineRef.at(c.ground(here + face * Vector3(-0.15, 0.0, 0.0)))}, &"cut")
			who.track.step(t, t + 0.2, &"foot_l", CineRef.at(c.ground(to + face * Vector3(0.15, 0.0, 0.16))))
			who.track.step(t + 0.18, t + 0.4, &"foot_r", CineRef.at(c.ground(to + face * Vector3(-0.17, 0.0, -0.12))))
		c.stage.cam.keep.append(who.ref(&"head", Vector3(0.0, 0.2, 0.0))))


## Where the body really is and the flat way from his killer to it, for the
## shots that can't be planned: a ragdoll lands where it lands.
static func _lie(c: DeathContext) -> Array[Vector3]:
	var body: Vector3 = c.local(c.a.point(&"chest"))
	body.y = 0.0
	var away: Vector3 = Vector3(0.0, 0.0, -1.0)
	if is_instance_valid(c.killer):
		away = body - c.local(c.killer.global_position)
		away.y = 0.0
		away = away.normalized() if away.length_squared() > 0.01 else Vector3(0.0, 0.0, -1.0)
	return [body, away]


## Of `at` and its mirror image across the line between them, the one that sees more.
static func _clearer(c: DeathContext, body: Vector3, away: Vector3, back: float, out: float, up: float) -> Vector3:
	var across: Vector3 = away.cross(Vector3.UP) * c.stage.cam.side
	var best: Vector3 = body + away * back + across * out + Vector3.UP * up
	var other: Vector3 = body + away * back - across * out + Vector3.UP * up
	var eye: Vector3 = c.world(body + Vector3.UP * 0.5)
	return other if c.stage.cam._open(c.stage, eye, c.world(other)) > c.stage.cam._open(c.stage, eye, c.world(best)) + 0.15 else best


## From the side, both of them in it, following the body.
static func _side_shot(c: DeathContext, from: float, to: float) -> void:
	c.stage.cam.shot(maxf(from, 0.8), c.spot * 0.6 + Vector3(2.1, 1.2, -0.7), c.a.ref(&"chest"), 54.0)
	c.stage.at(maxf(from, 0.8), func() -> void:
		var l: Array[Vector3] = _lie(c)
		c.stage.cam.shot(to, CineRef.at(_clearer(c, l[0], l[1], 0.3, 2.3, 1.05)), CineRef.at(l[0] - l[1] * 0.55 + Vector3.UP * 0.7), 52.0))


## From the floor behind him, looking up at the man with the gun.
static func _low_shot(c: DeathContext, from: float, to: float) -> void:
	c.stage.at(from - 0.02, func() -> void:
		var l: Array[Vector3] = _lie(c)
		var at: Vector3 = _clearer(c, l[0], l[1], 1.5, 1.05, 0.44)
		var look: CineRef = CineRef.at(l[0] - l[1] * 0.8 + Vector3.UP * 0.74)
		c.stage.cam.cut(from, CineRef.at(at), look, 56.0, 5.0)
		c.stage.cam.shot(to + 0.2, CineRef.at(at + l[1] * 0.12 + Vector3.UP * 0.05), look, 54.0))


## A second man comes up on the other side and shoots along.
static func join(c: DeathContext, t: float, rounds: int) -> void:
	if c.m == null:
		return
	var at: Vector3 = c.spot + Vector3(-1.35, 0.0, 1.35)
	c.bring(c.m, at, t)
	c.m.track.key(t, CinePose.low_ready({&"root": at, &"yaw": 135.0, &"hand_r": Vector3(-0.15, 1.22, 0.22), &"bend": Vector3(13.0, -6.0, 0.0),
			&"tool": CineTool.aim(c.chest()), &"look": c.chest()}))
	var step: float = clampf(c.mate.config.fire_interval, 0.07, 0.6)
	var n: int = rounds if step < 0.2 else 2
	for i: int in n:
		c.stage.at(t + 0.3 + i * step, c.shoot.bind(c.m, _hurt_bone(i + 1), 1.0))
	c.m.track.move(t + 0.5 + n * step, t + 0.9 + n * step, {&"tool": CineTool.point(Vector3(0.4, -0.6, 0.7))})


## The officer doesn't waste a magazine on a kneeling man: a boot in the
## face, then the whole of it from above.
static func _officer_kick(c: DeathContext) -> void:
	var s: CineStage = c.stage
	var k: PoseTrack = c.k.track
	c.arrive = c.down + 0.25
	var t: float = c.arrive
	var step: float = clampf(c.enemy.config.fire_interval, 0.06, 0.1)
	var at: Vector3 = c.spot + Vector3(0.12, 0.0, 1.05)
	_open(c)
	c.bring(c.k, at, t)
	k.key(t, CinePose.low_ready({&"root": at, &"yaw": 180.0, &"look": c.head()}))
	c.a.track.move(c.down, t + 0.1, {&"look": c.k.ref(&"head", Vector3(0.0, 0.1, 0.0)), &"bend": Vector3(2.0, 0.0, 4.0)})
	s.at(t, func() -> void: s.cam.keep.append(c.k.ref(&"head", Vector3(0.0, 0.2, 0.0))))
	# The boot.
	k.move(t + 0.05, t + 0.28, {&"hips": Vector3(0.05, 0.96, -0.06), &"bend": Vector3(-10.0, 0.0, 0.0), &"foot_r": Vector3(-0.08, 0.6, 0.16), &"toe_r": Vector3(-20.0, 0.0, 0.0)}, &"out")
	k.move(t + 0.28, t + 0.4, {&"foot_r": c.a.ref(&"chest", Vector3(0.0, 0.16, 0.13)), &"toe_r": Vector3(-64.0, 0.0, 0.0), &"hips": Vector3(0.05, 0.94, 0.06), &"bend": Vector3(-16.0, 0.0, 0.0)}, &"in")
	var kick: float = t + 0.39
	s.at(kick, func() -> void:
		s.sound(&"dropkick_hit", c.a.point(&"chest"), 0.0)
		s.punch(0.06, 0.7)
		c.hole(&"chest", DeathContext.CHEST, s.dir(Vector3(0.0, 0.2, -1.0)), 1.0)
		s.drop(c.a, s.dir(Vector3(0.0, 0.25, -1.0)) * 3.6, s.dir(Vector3.LEFT) * 4.0))
	k.move(kick + 0.06, kick + 0.4, {&"root": at + Vector3(0.0, 0.0, -0.35), &"hips": Vector3(0.0, 0.93, 0.0), &"foot_r": Vector3(-0.16, 0.0, 0.22), &"toe_r": Vector3(0.0, -12.0, 0.0),
			&"foot_l": Vector3(0.15, 0.0, -0.2), &"bend": Vector3(14.0, -4.0, 0.0), &"hand_r": Vector3(-0.15, 1.24, 0.22), &"tool": CineTool.aim(c.chest()), &"look": c.chest()})
	var fire: float = kick + 0.62
	for i: int in 14:
		s.at(fire + i * step, c.shoot.bind(c.k, _hurt_bone(i), 1.3))
	join(c, fire - 0.2, 6)
	s.slow(kick, 0.45, 0.3)
	var end: float = fire + 14 * step
	k.move(end + 0.1, end + 0.5, {&"tool": CineTool.point(Vector3(0.4, -0.6, 0.7)), &"hand_r": Vector3(-0.18, 1.08, 0.18), &"bend": Vector3(4.0, 0.0, 0.0)})
	_from(c, t - 0.05, Vector3(2.1, 1.0, 0.0), Vector3(0.0, 0.95, 0.5), 50.0)
	_from(c, kick + 0.4, Vector3(2.1, 0.8, -0.2), Vector3(0.0, 0.75, 0.2), 54.0)
	s.cam.cut(fire - 0.05, c.spot + Vector3(0.95, 0.34, -2.2), c.spot + Vector3(0.0, 0.85, 0.5), 56.0, 5.0)
	_from(c, end + 0.2, Vector3(1.15, 0.38, -2.3), Vector3(0.0, 0.8, 0.5), 54.0)
	_rise(c, end + 0.45, end + 1.25)


# ------------------------------------------------------------------ the .44

## The muzzle against his visor. He takes his time.
static func _magnum(c: DeathContext) -> void:
	var s: CineStage = c.stage
	var k: PoseTrack = c.k.track
	c.arrive = c.down + 0.3
	var t: float = c.arrive
	var fan: bool = c.enemy.boss != null
	var at: Vector3 = c.spot + Vector3(0.22, 0.0, 1.12)
	_open(c)
	c.bring(c.k, at, t, false)
	k.key(t, CinePose.stand({&"root": at, &"yaw": 180.0, &"look": c.head(), &"hand_r": Vector3(-0.24, 0.98, 0.2), &"tool": CineTool.point(Vector3(0.0, -0.7, 0.7)), &"fist_l": 0.3}))
	k.move(t + 0.05, t + 0.42, {&"hand_r": Vector3(-0.16, 1.3, 0.44), &"tool": CineTool.press(c.a.ref(&"head", Vector3(0.0, 0.13, 0.12)), Vector3(0.05, -0.42, 0.9), 0.0), &"bend": Vector3(8.0, 12.0, 0.0),
			&"hips_r": Vector3(2.0, 14.0, 0.0)}, &"over")
	c.a.track.move(c.down, t + 0.15, {&"look": c.k.ref(&"head", Vector3(0.0, 0.1, 0.0)), &"bend": Vector3(2.0, 0.0, 3.0)})
	# The muzzle pushes his head back.
	c.a.track.move(t + 0.38, t + 0.6, {&"head_r": Vector3(-16.0, 0.0, 0.0), &"neck_r": Vector3(-10.0, 0.0, 0.0)}, &"over")
	s.at(t, func() -> void: s.cam.keep.append(c.k.ref(&"head", Vector3(0.0, 0.2, 0.0))))
	var fire: float = t + 0.95
	if fan:
		# He looks away for it. It's only business.
		k.move(fire - 0.4, fire - 0.12, {&"look": null, &"head_r": Vector3(-6.0, 52.0, 0.0), &"neck_r": Vector3(0.0, 16.0, 0.0)})
	s.at(fire, func() -> void:
		c.shoot(c.k, &"head", 1.8, 2.6)
		Gore.spray(c.a.point(&"head", Vector3(0.0, 0.14, -0.12)), s.dir(Vector3(0.0, 0.35, -1.0)), 2.4, 46)
		Gore.burst_chunks(c.a.point(&"head", Vector3(0.0, 0.12, -0.1)), s.dir(Vector3(0.0, 0.4, -1.0)), 5, 5.0)
		s.sound(&"exec_skull", c.a.point(&"head"), 2.0)
		s.punch(0.12, 1.1)
		s.open_wound(c.a, &"head", Vector3(0.0, 0.12, 0.1), Vector3(0.0, 0.3, 1.0), 1.4, 2.6))
	s.slow(fire + 0.01, c.cfg.slow_speed, c.cfg.slow_seconds)
	s.at(fire + 0.07, func() -> void: s.drop(c.a, s.dir(Vector3(0.1, 0.0, -1.0)) * 1.5, s.dir(Vector3.LEFT) * 2.4))
	k.move(fire + 0.06, fire + 0.5, {&"tool": CineTool.point(Vector3(0.1, 0.35, 0.9)), &"hand_r": Vector3(-0.18, 1.42, 0.36)}, &"out")
	k.move(fire + 0.7, fire + 1.15, {&"tool": CineTool.point(Vector3(0.0, -0.8, 0.5)), &"hand_r": Vector3(-0.27, 0.9, 0.12), &"bend": Vector3(3.0, 0.0, 0.0), &"hips_r": Vector3.ZERO})
	join(c, fire + 0.5, 5)
	_from(c, t - 0.05, Vector3(2.0, 1.1, 0.1), Vector3(0.0, 1.0, 0.5), 50.0)
	_from(c, fire - 0.1, Vector3(1.45, 1.02, 0.25), Vector3(0.0, 1.05, 0.42), 44.0)
	_from(c, fire + 0.5, Vector3(1.9, 0.75, -0.3), Vector3(0.0, 0.85, 0.3), 54.0, &"out")
	_rise(c, fire + 1.2, fire + 2.0)


## Two into the body, one into the head, walking.
static func _magnum_down(c: DeathContext) -> void:
	var s: CineStage = c.stage
	_open(c)
	var t: float = c.down + 0.5
	_over_body(c, c.k, t, 1.15, CinePose.stand({&"hand_r": Vector3(-0.12, 1.2, 0.5), &"tool": CineTool.aim(c.chest()), &"bend": Vector3(14.0, 12.0, 0.0), &"look": c.chest()}))
	_side_shot(c, c.down + 0.1, t - 0.1)
	var fire: float = t + 0.36
	s.at(fire, c.shoot.bind(c.k, &"chest", 1.7, 2.4))
	s.at(fire + 0.42, c.shoot.bind(c.k, &"spine", 1.7, 2.4))
	c.k.track.move(fire + 0.5, fire + 0.82, {&"tool": CineTool.aim(c.head()), &"look": c.head(), &"bend": Vector3(24.0, 12.0, 0.0)})
	var last: float = fire + 1.0
	s.at(last, func() -> void:
		c.shoot(c.k, &"head", 2.0, 2.8)
		s.sound(&"exec_skull", c.a.point(&"head"), 2.0)
		Gore.burst_chunks(c.a.point(&"head"), Vector3.UP, 5, 4.0)
		s.punch(0.1, 0.9)
		Gore.pool_under(c.a.point(&"head"), 0.5))
	s.slow(last + 0.01, c.cfg.slow_speed, c.cfg.slow_seconds)
	c.k.track.move(last + 0.5, last + 0.9, {&"tool": CineTool.point(Vector3(0.0, -0.8, 0.5)), &"hand_r": Vector3(-0.27, 0.9, 0.12), &"bend": Vector3(4.0, 0.0, 0.0)})
	_low_shot(c, fire - 0.12, last)
	_rise(c, last + 0.55, last + 1.3)


# ------------------------------------------------------------------ the pump gun

## A boot on his chest. One shell, rack it, one more.
static func _boot_shell(c: DeathContext) -> void:
	var s: CineStage = c.stage
	var k: PoseTrack = c.k.track
	c.arrive = c.down + 0.3
	var t: float = c.arrive
	var at: Vector3 = c.spot + Vector3(0.0, 0.0, 0.72)
	_open(c)
	c.bring(c.k, at + Vector3(0.0, 0.0, 0.3), t)
	k.key(t, CinePose.low_ready({&"root": at + Vector3(0.0, 0.0, 0.3), &"yaw": 180.0, &"look": c.head()}))
	s.at(t, func() -> void: s.cam.keep.append(c.k.ref(&"head", Vector3(0.0, 0.2, 0.0))))
	var boot: CineRef = c.a.ref(&"spine", Vector3(0.0, 0.1, 0.13))
	k.move(t + 0.02, t + 0.24, {&"root": at, &"foot_r": Vector3(-0.1, 0.52, 0.3), &"toe_r": Vector3(-16.0, 0.0, 0.0), &"hips": Vector3(0.03, 0.96, 0.0)}, &"out")
	k.key(t + 0.02, {&"foot_l": Vector3(0.15, 0.0, 0.16)}, &"cut")
	k.move(t + 0.02, t + 0.24, {&"foot_l": CineRef.at(c.ground(c.spot + Vector3(-0.3, 0.0, 0.62)))})
	k.move(t + 0.24, t + 0.38, {&"foot_r": boot, &"toe_r": Vector3(6.0, 0.0, 0.0), &"hips": Vector3(0.0, 0.9, 0.12), &"bend": Vector3(24.0, 0.0, 0.0)}, &"in")
	k.move(t + 0.2, t + 0.62, {&"hand_r": Vector3(-0.2, 1.08, 0.1), &"tool": CineTool.aim(c.a.ref(&"chest", Vector3(0.0, 0.14, 0.1)), Vector3(0.0, 0.6, -0.6))}, &"over")
	s.at(t + 0.38, func() -> void:
		s.sound(&"clinch_knee", c.a.point(&"chest"), 1.0)
		s.punch(0.04, 0.5)
		c.a.hit(Vector3.DOWN, 0.6)
		Gore.spray(c.a.point(&"head", DeathContext.FACE), Vector3.UP, 0.9, 14))
	# His hands come up at the boot.
	c.a.track.move(t + 0.4, t + 0.62, {&"hand_l": c.k.ref(&"shin.R", Vector3(-0.06, -0.24, 0.0)), &"hand_r": c.k.ref(&"shin.R", Vector3(0.06, -0.3, 0.04)), &"fist_l": 0.7, &"fist_r": 0.7,
			&"head_r": Vector3(20.0, 0.0, 0.0), &"neck_r": Vector3(16.0, 0.0, 0.0), &"tremble": 2.5})
	var fire: float = t + 0.98
	s.at(fire, func() -> void: _shell(c, &"chest", 2.4))
	s.slow(fire + 0.01, c.cfg.slow_speed, c.cfg.slow_seconds)
	c.a.track.move(fire + 0.02, fire + 0.16, {&"hand_l": Vector3(0.62, 0.1, -0.3), &"hand_r": Vector3(-0.6, 0.1, -0.2), &"fist_l": 0.1, &"fist_r": 0.1, &"head_r": Vector3(-6.0, 14.0, 0.0), &"tremble": 0.0}, &"in")
	_rack(c, fire + 0.24)
	var again: float = fire + 0.78
	k.move(fire + 0.4, again - 0.08, {&"tool": CineTool.aim(c.head(), Vector3(0.0, 0.6, -0.6)), &"look": c.head(), &"bend": Vector3(28.0, 0.0, 0.0)})
	s.at(again, func() -> void:
		_shell(c, &"head", 2.6)
		c.behead(s.dir(Vector3(0.25, 0.75, -1.0)) * 5.0)
		s.open_wound(c.a, &"neck", Vector3(0.0, 0.05, 0.0), Vector3(0.0, 1.0, 0.3), 1.8, 2.6)
		Gore.pool_under(c.a.point(&"neck"), 0.8))
	s.at(again + 0.05, func() -> void: s.drop(c.a))
	k.move(again + 0.35, again + 0.75, {&"foot_r": Vector3(-0.16, 0.0, -0.16), &"toe_r": Vector3(0.0, -10.0, 0.0), &"hips": Vector3(0.0, 0.95, 0.0), &"bend": Vector3(6.0, 0.0, 0.0),
			&"tool": CineTool.point(Vector3(0.35, -0.5, 0.8)), &"root": at + Vector3(0.0, 0.0, 0.2)})
	_from(c, t - 0.05, Vector3(2.2, 1.05, 0.0), Vector3(0.0, 0.8, 0.3), 50.0)
	_from(c, fire - 0.1, Vector3(1.75, 0.7, -0.35), Vector3(0.0, 0.7, 0.2), 48.0)
	s.cam.cut(again - 0.22, c.spot + Vector3(0.8, 0.3, -1.55), c.spot + Vector3(0.0, 0.85, 0.4), 58.0, 5.0)
	_from(c, again + 0.5, Vector3(0.95, 0.34, -1.75), Vector3(0.0, 0.8, 0.4), 56.0)
	_rise(c, again + 0.75, again + 1.5)


static func _shell_down(c: DeathContext) -> void:
	var s: CineStage = c.stage
	_open(c)
	var t: float = c.down + 0.5
	_over_body(c, c.k, t, 1.3, CinePose.low_ready({&"hand_r": Vector3(-0.17, 1.2, 0.18), &"bend": Vector3(16.0, -6.0, 0.0), &"tool": CineTool.aim(c.chest()), &"look": c.chest()}))
	_side_shot(c, c.down + 0.1, t - 0.1)
	var fire: float = t + 0.38
	s.at(fire, func() -> void: _shell(c, &"chest", 2.6))
	_rack(c, fire + 0.24)
	var again: float = fire + 0.78
	s.at(again, func() -> void: _shell(c, &"spine", 2.8))
	s.slow(again + 0.01, c.cfg.slow_speed, c.cfg.slow_seconds)
	_rack(c, again + 0.3)
	_low_shot(c, fire - 0.12, again)
	_rise(c, again + 0.6, again + 1.4)


static func _shell(c: DeathContext, bone: StringName, strength: float) -> void:
	c.shoot(c.k, bone, strength, 3.0)
	for i: int in 3:
		c.hole(bone, Vector3(randf_range(-0.12, 0.12), randf_range(-0.08, 0.1), 0.08), c.a.point(bone) - c.k.muzzle(), 1.1)
	Gore.burst_chunks(c.a.point(bone), (Vector3.UP - c.stage.xf.basis.z * 0.4).normalized(), 6, 5.0)
	c.stage.punch(0.1, 1.1, Vector3(0.9, 1.0, 0.2))


## The left hand runs the fore-end back and home.
static func _rack(c: DeathContext, t: float) -> void:
	var s: CineStage = c.stage
	c.k.track.move(t, t + 0.12, {&"chest_r": Vector3(-4.0, -7.0, 0.0)}, &"out")
	c.k.track.move(t + 0.14, t + 0.28, {&"chest_r": Vector3.ZERO}, &"in")
	s.at(t, func() -> void:
		s.sound(&"spas12_pump_back", c.k.muzzle(), 0.0)
		var gun: Transform3D = c.k.held_transform()
		Fx.eject_shell(gun * Vector3(0.03, 0.05, 0.03), gun.basis * Vector3(-0.3, 1.5, 1.9), gun.basis, Color(0.55, 0.06, 0.05)))
	s.at(t + 0.16, func() -> void: s.sound(&"spas12_pump_forward", c.k.muzzle(), 0.0))


# ------------------------------------------------------------------ fire

## Two metres off with the can and the lighter, until nothing moves.
static func _hose(c: DeathContext) -> void:
	var s: CineStage = c.stage
	var k: PoseTrack = c.k.track
	c.arrive = c.down + 0.15
	var t: float = c.arrive
	var at: Vector3 = c.spot + Vector3(0.1, 0.0, 2.0)
	var limp: bool = c.ends == DeathContext.Ends.LIMP
	_open(c)
	c.bring(c.k, at, t, false)
	k.key(t, CinePose.fight({&"root": at, &"yaw": 180.0, &"look": c.chest(), &"hand_r": Vector3(-0.12, 1.3, 0.42), &"hand_l": Vector3(0.05, 1.27, 0.55), &"tool": CineTool.aim(c.chest()), &"fist_l": 0.8}))
	s.at(t, func() -> void:
		s.cam.keep.append(c.k.ref(&"head", Vector3(0.0, 0.2, 0.0)))
		c.enemy.speak(&"flamer_spray")
		s.sound(&"flamer_ignite", c.k.muzzle(), 2.0))
	var fire: float = t + 0.22
	var out: float = fire + 1.75
	s.at(fire, func() -> void: s.sound(&"flamer_spray", c.k.muzzle(), 2.0))
	s.at(fire + 0.9, func() -> void: s.sound(&"flamer_spray", c.k.muzzle(), 1.0))
	s.during(fire, out + 0.5, func(_w: float, delta: float) -> void:
		var jet: FlameJet = c.enemy.flamer.flame_jet if is_instance_valid(c.enemy) and c.enemy.flamer else null
		if jet == null:
			return
		var from: Vector3 = c.k.muzzle()
		var to: Vector3 = c.a.point(&"chest")
		jet.set_stream(s.t < out, from, to - from, from.distance_to(to) + 0.5)
		jet.step(delta))
	s.during(fire + 0.15, 20.0, func(_w: float, delta: float) -> void: flames(c, delta, 1.4 if s.t < out + 0.8 else 0.7))
	s.during(fire + 0.2, out, func(_w: float, _d: float) -> void: c.coat.soak(c.coat.amount, s.xf.origin))
	if not limp:
		# He gets as far as one hand on the floor.
		c.a.track.move(fire, fire + 0.2, {&"hand_l": Vector3(0.2, 1.0, 0.45), &"hand_r": Vector3(-0.22, 1.02, 0.42), &"fist_l": 0.0, &"fist_r": 0.0, &"bend": Vector3(-14.0, 10.0, 0.0), &"tremble": 5.0}, &"out")
		c.a.track.move(fire + 0.2, fire + 0.5, {&"bend": Vector3(30.0, -20.0, 0.0), &"hand_l": c.a.ref(&"head", Vector3(0.05, 0.1, 0.16)), &"hand_r": Vector3(-0.5, 0.9, 0.2)})
		c.a.track.move(fire + 0.5, fire + 0.8, {&"bend": Vector3(4.0, 24.0, 10.0), &"hand_r": c.a.ref(&"head", Vector3(-0.06, 0.12, 0.14)), &"hand_l": Vector3(0.55, 0.8, 0.0)})
		c.a.track.move(fire + 0.8, fire + 1.05, {&"bend": Vector3(44.0, 0.0, 0.0), &"hand_l": Vector3(0.2, 0.3, 0.5), &"hand_r": Vector3(-0.2, 0.3, 0.46)}, &"in")
		s.at(fire + 1.08, func() -> void: s.drop(c.a, s.dir(Vector3(0.2, 0.0, 1.0)) * 1.0, s.dir(Vector3.RIGHT) * 1.6))
	k.move(out + 0.1, out + 0.5, {&"tool": null, &"hand_r": Vector3(-0.28, 0.95, 0.16), &"hand_l": Vector3(0.26, 1.02, 0.24), &"bend": Vector3(4.0, 0.0, 0.0)})
	_from(c, t - 0.05, Vector3(2.7, 1.15, 0.6), Vector3(0.0, 0.85, 0.9), 50.0)
	_from(c, out - 0.5, Vector3(2.3, 0.85, -0.5), Vector3(0.0, 0.75, 0.7), 54.0)
	_from(c, out + 0.5, Vector3(1.7, 0.6, -1.4), Vector3(0.0, 0.6, 0.5), 54.0)
	c.stage.length = out + 1.2


# ------------------------------------------------------------------ from where they are

## A machine gun, a rifle in a window, a Hornet overhead: nobody comes, the
## rounds do. They keep him up longer than he'd stay by himself.
static func _dance(c: DeathContext) -> void:
	var s: CineStage = c.stage
	c.watch()
	var step: float = clampf(c.enemy.config.fire_interval, 0.055, 0.12)
	_open(c)
	var from: float = c.down + 0.15
	for i: int in 16:
		s.at(from + i * step, func() -> void:
			if is_instance_valid(c.enemy) and c.enemy.alive:
				far_round(c, _hurt_bone(i), 1.2))
	s.at(from + 0.3, func() -> void: s.cam.shake(0.4))
	var end: float = from + 16 * step
	# From behind him, up the line it's coming down.
	s.cam.shot(from, c.spot + Vector3(1.25, 0.62, -2.5), c.spot + Vector3(0.0, 0.75, 1.4), 54.0)
	s.cam.shot(end + 0.2, c.spot + Vector3(1.05, 0.5, -2.3), c.spot + Vector3(0.0, 0.65, 1.0), 50.0)
	_rise(c, end + 0.3, end + 1.3)


## One real round from his gun, wherever he is, into a bone.
static func far_round(c: DeathContext, bone: StringName, strength: float) -> void:
	var from: Vector3 = c.enemy.body.muzzle_transform().origin
	var at: Vector3 = c.a.point(bone)
	c.enemy._fire_at(at + Vector3(randf_range(-0.2, 0.2), -0.1, randf_range(-0.2, 0.2)), 0.6)
	c.hole(bone, Vector3(randf_range(-0.08, 0.08), randf_range(-0.05, 0.1), 0.06), at - from, strength)


## The glint, the wait, the head.
static func _second_shot(c: DeathContext) -> void:
	var s: CineStage = c.stage
	c.watch()
	_open(c)
	var fire: float = c.down + 0.85
	c.a.track.move(c.down + 0.1, c.down + 0.6, {&"head_r": Vector3(-8.0, 0.0, 0.0), &"bend": Vector3(6.0, 0.0, -4.0)})
	s.at(fire, func() -> void:
		far_round(c, &"head", 1.8)
		Gore.spray(c.a.point(&"head", Vector3(0.0, 0.14, -0.12)), s.dir(Vector3(0.0, 0.35, -1.0)), 2.4, 46)
		Gore.burst_chunks(c.a.point(&"head"), s.dir(Vector3(0.0, 0.4, -1.0)), 5, 5.0)
		s.sound(&"exec_skull", c.a.point(&"head"), 2.0)
		c.behead(s.dir(Vector3(0.2, 0.7, -1.0)) * 4.5)
		s.open_wound(c.a, &"neck", Vector3(0.0, 0.06, 0.0), Vector3(0.0, 1.0, 0.1), 2.0, 2.8)
		s.punch(0.12, 1.0))
	s.slow(fire + 0.01, c.cfg.slow_speed, c.cfg.slow_seconds)
	s.at(fire + 0.5, func() -> void: s.drop(c.a, s.dir(Vector3(0.2, 0.0, -1.0)) * 0.7, s.dir(Vector3.LEFT) * 1.0))
	_from(c, c.down + 0.1, Vector3(1.6, 1.0, 1.4), Vector3(0.0, 0.8, 0.0), 48.0)
	_from(c, fire - 0.1, Vector3(1.25, 0.95, 1.15), Vector3(0.0, 0.85, 0.0), 44.0)
	_from(c, fire + 0.7, Vector3(1.7, 0.8, 1.0), Vector3(0.0, 0.6, -0.2), 52.0, &"out")
	_rise(c, fire + 1.25, fire + 2.1)


## The next one lands where he's lying.
static func _one_more_shell(c: DeathContext) -> void:
	var s: CineStage = c.stage
	c.watch()
	_open(c)
	var hit: float = c.down + 0.95
	s.at(hit - 0.6, func() -> void:
		if is_instance_valid(c.enemy) and c.enemy.alive:
			var m: Transform3D = c.enemy.body.muzzle_transform()
			s.sound(&"m32_shot", m.origin, 4.0)
			c.enemy._show_flash(m)
			c.enemy.speak(&"grenadier_lob"))
	s.at(hit - 0.25, func() -> void: s.sound(&"whizz", c.a.point(&"chest"), 4.0))
	s.at(hit, func() -> void:
		var at: Vector3 = c.a.point(&"hips") + Vector3.DOWN * 0.05 + s.xf.basis.x * 0.35
		Fx.explosion(at, Vector3.UP, 4.0, false)
		s.sound(&"grenade_blast", at, 4.0)
		s.punch(0.1, 1.6, Vector3(1.0, 1.0, 0.4))
		Gore.burst_chunks(c.a.point(&"spine"), Vector3.UP, 12, 7.0)
		Gore.spray(c.a.point(&"spine"), Vector3.UP, 3.0, 60)
		c.soak(0.6)
		c.behead(Vector3(randf_range(-1.5, 1.5), 7.0, randf_range(-1.5, 1.5)))
		s.open_wound(c.a, &"neck", Vector3(0.0, 0.06, 0.0), Vector3(0.0, 1.0, 0.1), 2.0, 2.4)
		if c.a.limp:
			c.a.fall.throw(Vector3(randf_range(-1.2, 1.2), 6.2, 0.0) - s.xf.basis.z * 1.6, Vector3(randf_range(-6.0, 6.0), 3.0, randf_range(-6.0, 6.0))))
	s.slow(hit + 0.05, c.cfg.slow_speed, 0.5)
	s.at(hit + 1.35, func() -> void: s.sound(&"body_fall", c.a.point(&"chest"), 2.0))
	# Well back, or there's nothing but smoke in the picture.
	s.cam.shot(c.down + 0.3, c.spot + Vector3(4.2, 1.2, -3.4), c.a.ref(&"chest"), 44.0)
	s.cam.shot(hit + 0.5, c.spot + Vector3(4.6, 1.5, -3.9), c.a.ref(&"chest", Vector3(0.0, 0.3, 0.0)), 48.0, &"out")
	s.cam.shot(hit + 2.0, c.spot + Vector3(3.0, 1.7, -2.8), c.a.ref(&"chest"), 46.0)
	c.stage.length = hit + 2.0


## The Vanguard's machine gun from two metres, held down.
static func _belt(c: DeathContext) -> void:
	var s: CineStage = c.stage
	_open(c)
	var t: float = c.down + 0.45
	_over_body(c, c.k, t, 2.0, CinePose.low_ready({&"hand_r": Vector3(-0.22, 1.02, 0.08), &"bend": Vector3(8.0, -10.0, 0.0), &"tool": CineTool.aim(c.chest()), &"look": c.chest()}))
	_side_shot(c, c.down + 0.1, t - 0.1)
	var fire: float = t + 0.3
	for i: int in 26:
		s.at(fire + i * 0.055, func() -> void:
			c.shoot(c.k, _hurt_bone(i), 1.5, 0.9)
			s.cam.shake(0.12))
	var end: float = fire + 26 * 0.055
	_low_shot(c, fire + 0.4, end)
	c.k.track.move(end + 0.1, end + 0.5, {&"tool": CineTool.point(Vector3(0.3, 0.1, 0.9)), &"bend": Vector3(2.0, 0.0, 0.0)})
	_rise(c, end + 0.35, end + 1.2)
