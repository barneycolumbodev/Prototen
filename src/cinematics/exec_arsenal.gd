class_name ExecArsenal
extends RefCounted
## Executions Overhaul 2.5. Each entry uses the equipped weapon's real grip,
## muzzle and effects, including finite-ammo Survival and snatched builds.

static func moves() -> Array[ExecMove]:
	var gun: ExecMove.Pillar = ExecMove.Pillar.GUN
	return [
		ExecMove.make(&"magnum_draw", gun, _duel, _draw, 3.5),
		ExecMove.make(&"pistol_wrist", gun, _wrist, _peel, 3.0),
		ExecMove.make(&"smg_slide", gun, _slide, _strafe, 3.0),
		ExecMove.make(&"shotgun_yoke", gun, _rear, _yoke, 3.0),
		ExecMove.make(&"shotgun_snap", gun, _side, _snap, 3.0),
		ExecMove.make(&"rifle_charge", gun, _charge, _drive, 3.0),
		ExecMove.make(&"rifle_vault", gun, _vault, _cross, 3.0),
		ExecMove.make(&"axe_crook", ExecMove.Pillar.BLADE, _hook, _crook, 3.0),
		ExecMove.make(&"cleaver_rise", ExecMove.Pillar.BLADE, _rise, _carve, 3.0),
	]


static func _duel(c: ExecContext) -> bool:
	return ExecGuns._magnum(c) and c.approach == ExecContext.Approach.FRONT


static func _wrist(c: ExecContext) -> bool:
	return ExecGuns._semi_sidearm(c) and c.state == Enemy.State.COWER


static func _slide(c: ExecContext) -> bool:
	return c.gun_is(WeaponData.WeaponClass.HANDGUN) and not c.gun.sidearm and not c.prone and c.approach == ExecContext.Approach.FLANK and c.room(-1.9, 1.45, 2.1, 2.62)


static func _rear(c: ExecContext) -> bool:
	return c.gun_is(WeaponData.WeaponClass.SHOTGUN) and not c.prone and c.approach == ExecContext.Approach.REAR and c.room(-1.48, 1.82, 2.06, 1.8)


static func _side(c: ExecContext) -> bool:
	return c.gun_is(WeaponData.WeaponClass.SHOTGUN) and not c.prone and c.approach == ExecContext.Approach.FLANK and c.room(-1.65, 1.6, 2.85)


static func _charge(c: ExecContext) -> bool:
	return ExecGuns._rifle(c) and c.state == Enemy.State.GUT and c.room(-1.74, 1.98, 2.22)


static func _vault(c: ExecContext) -> bool:
	return c.gun_is(WeaponData.WeaponClass.RIFLE) and c.prone and c.approach == ExecContext.Approach.REAR and c.room(-1.93, 2.34, 2.91, 1.94)


static func _hook(c: ExecContext) -> bool:
	return ExecBlades._axe(c) and c.approach == ExecContext.Approach.REAR


static func _rise(c: ExecContext) -> bool:
	return ExecBlades._cleaver_front(c) and c.state in [Enemy.State.GUT, Enemy.State.COWER]


## The final shot always follows the bore, even into a moving target.
static func _finish(c: ExecContext, time: float, kick: float, spin: float = 0.0) -> void:
	var s: CineStage = c.stage
	s.contact(time, func() -> void:
		var d: Vector3 = c.a.muzzle_dir()
		s.fire(c.a, kick)
		s.behead(c.v, d * (3 + 2 * kick), true)
		ExecKit.neck_fountain(c, 1.07, 1.1)
		s.punch(0.043 + 0.018 * kick, 0.43 + 0.17 * kick)
		s.drop(c.v, d * (0.52 + kick * 0.85) + Vector3.UP * 0.47, s.xf.basis.y * spin - s.xf.basis.x * 2.4))
	s.slow(time, 0.39, 0.38)


static func _round(c: ExecContext, time: float, mark: CineRef, kick: float = 1.0) -> void:
	c.stage.contact(time, func() -> void:
		c.stage.fire(c.a, kick)
		var d: Vector3 = c.a.muzzle_dir()
		c.stage.wound(c.v, &"chest", mark.world(c.stage.xf), d, 0.042, 0.84)
		c.v.hit(d, 0.49 * kick)
		c.stage.cam.shake(0.32 * kick))


## Hold over the belt, clear the cylinder, fire from the hip. Thumb the
## hammer with the off hand and climb from the ribs to the brow.
static func _draw(c: ExecContext) -> void:
	var a: Puppet = c.a
	var v: Puppet = c.v
	var s: CineStage = c.stage
	var ribs: CineRef = v.ref(&"spine", Vector3(0, 0.11, 0.11))
	var eye: CineRef = v.ref(&"head", Vector3(0, 0.09, 0.08))
	var hip: CineTool = CineTool.point(Vector3(0, -1, 0.05), Vector3.BACK)
	s.length = 2.42
	v.track.key(0, ExecKit.broken(c))
	ExecKit.open_guard(c, 0.19, 0.57)
	a.track.key(0, CinePose.stand({&"root": Vector3(0, 0, -1.49), &"holster": 1.0, &"tool": hip,
		&"hand_r": Vector3(-0.47, 1.09, -0.09), &"hand_l": Vector3(0.38, 0.99, 0.13),
		&"fist_r": 0.06, &"elbow_r": Vector3(-1, 0, -0.6), &"look": eye}))
	a.track.step(0, 0.29, &"foot_r", Vector3(-0.31, 0, -0.16))
	a.track.move(0.09, 0.43, {&"hips": Vector3(0, 0.91, 0), &"hips_r": Vector3(0, -16, 0), &"bend": Vector3(4, -7, 0),
		&"hand_r": Vector3(-0.36, 1.04, 0.03), &"hand_l": Vector3(0.35, 1.12, 0.14)})
	a.track.move(0.49, 0.59, {&"hand_r": Vector3(-0.26, 0.89, 0.045), &"fist_r": 1.0}, &"in")
	a.track.move(0.56, 0.6, {&"holster": 0.0})
	a.track.move(0.6, 0.67, {&"hand_r": Vector3(-0.3, 1.12, 0.08), &"tool": CineTool.point(Vector3(0, -0.83, 0.59))}, &"out")
	a.track.move(0.67, 0.76, {&"hand_r": Vector3(-0.23, 1.02, 0.36), &"tool": CineTool.aim(ribs),
		&"hips_r": Vector3(4, 7, 0), &"bend": Vector3(1, 14, -3), &"elbow_r": null}, &"out")
	v.track.move(0.76, 0.95, {&"bend": Vector3(15, 13, 5), &"head_r": Vector3(12, 7, 0),
		&"hand_l": Vector3(-0.06, 0.76, 0.25), &"hand_r": Vector3(-0.38, 1.21, 0.12)}, &"out")
	a.track.move(0.77, 0.94, {&"hand_l": Vector3(-0.11, 1.23, 0.33), &"hand_r": Vector3(-0.15, 1.12, 0.39),
		&"tool": CineTool.point(Vector3(0.04, 0.26, 1)), &"palm_l": [Vector3.DOWN, Vector3.FORWARD]}, &"out")
	a.track.move(0.94, 1.09, {&"hand_l": Vector3(0.21, 1.32, 0.12), &"hand_r": Vector3(-0.12, 1.2, 0.62),
		&"bend": Vector3(7, 17, 1), &"tool": CineTool.aim(eye), &"palm_l": null}, &"out")
	a.track.move(1.12, 1.31, {&"tool": CineTool.point(Vector3(0.12, 0.74, 0.72)), &"hand_r": Vector3(-0.19, 1.57, 0.45),
		&"bend": Vector3(-7, 10, -3), &"look": null, &"hand_l": Vector3(0.33, 1, -0.05)}, &"out")
	a.track.move(1.54, 1.92, {&"hand_r": Vector3(-0.37, 1.22, 0.21), &"tool": CineTool.point(Vector3(-0.46, -0.86, 0.2), Vector3.BACK)})
	a.track.move(1.92, 2.14, {&"hand_r": Vector3(-0.26, 0.89, 0.045), &"tool": hip, &"hips_r": Vector3.ZERO, &"bend": Vector3.ZERO})
	a.track.move(2.12, 2.16, {&"holster": 1.0})
	a.track.move(2.16, 2.4, {&"hand_r": Vector3(-0.38, 1, -0.14), &"fist_r": 0.16})
	s.at(0.57, func() -> void: s.sound(&"dropkick_draw", a.point(&"hand.R"), -1))
	_round(c, 0.76, ribs, 1.66)
	s.at(0.94, func() -> void: s.sound(&"magnum44_slide_release", a.point(&"hand.R"), -2))
	_finish(c, 1.1, 2.13)
	s.at(2.14, func() -> void: s.sound(&"exec_grab", a.point(&"hips"), -2))
	s.cam.lead = 1
	s.tight = true
	s.cam.shot(0, Vector3(-1.12, 1.01, -2.47), Vector3(0, 1.25, -0.89), 51)
	s.cam.shot(0.55, Vector3(-1.29, 0.84, -1.69), Vector3(-0.08, 1.08, -0.96), 44)
	s.cam.shot(0.88, Vector3(-1.64, 0.91, -0.93), Vector3(0, 1.15, -0.74), 50)
	s.cam.shot(1.34, Vector3(-1.92, 1, -0.53), Vector3(0, 1.12, -0.63), 54, 2)
	s.cam.shot(2.4, Vector3(-1.74, 1.03, 0.52), Vector3(0, 1.06, -1.03), 53)


## Peel the shielding wrist away, twist it down and pull him across
## the muzzle. The first round opens his stance for the second.
static func _peel(c: ExecContext) -> void:
	var a: Puppet = c.a
	var v: Puppet = c.v
	var s: CineStage = c.stage
	var shoulder: CineRef = v.ref(&"chest", Vector3(0.13, 0.14, 0.08))
	var cheek: CineRef = v.ref(&"head", Vector3(0.09, 0.06, 0.06))
	s.length = 2.12
	ExecKit.close_in(c, CinePose.fight({&"look": v.ref(&"hand.R"), &"tool": CineTool.point(Vector3(-0.59, -0.71, 0.46))}), -0.82, 0.39)
	v.track.key(0, ExecKit.broken(c))
	a.track.move(0.09, 0.37, {&"hips": Vector3(0, 0.74, 0.05), &"bend": Vector3(18, -17, 0), &"hand_l": v.ref(&"hand.R"),
		&"fist_l": 0.78, &"hand_r": Vector3(-0.44, 1.38, -0.06), &"elbow_l": Vector3(1, -0.6, 0)})
	v.track.move(0.37, 0.66, {&"hand_r": Vector3(-0.57, 1.41, 0.37), &"hand_l": Vector3(0.35, 0.91, 0.22),
		&"hips": Vector3(0, 0.57, 0), &"bend": Vector3(3, 19, -7), &"head_r": Vector3(-6, -21, 0), &"elbow_r": null, &"elbow_l": null}, &"out")
	a.track.move(0.37, 0.66, {&"bend": Vector3(5, 7, 0), &"hips": Vector3(0.08, 0.95, 0.04), &"look": cheek,
		&"tool": CineTool.aim(shoulder), &"hand_r": Vector3(-0.21, 1.12, 0.41)}, &"out")
	ExecKit.grab(c, 0.37, &"hand.R")
	_round(c, 0.69, shoulder)
	v.track.move(0.7, 0.86, {&"bend": Vector3(-9, 36, -4), &"hand_r": Vector3(-0.47, 1.12, 0.31), &"hand_l": Vector3(0.38, 1.24, -0.09)}, &"out")
	v.track.move(0.86, 1.19, {&"root": Vector3(0.09, 0, -0.08), &"bend": Vector3(20, -27, 14),
		&"hand_r": Vector3(-0.25, 0.69, 0.55), &"head_r": Vector3(2, 14, 3)}, &"in")
	a.track.move(0.76, 1.19, {&"hips": Vector3(0.04, 0.84, -0.12), &"hips_r": Vector3(6, 13, 0), &"bend": Vector3(9, 17, -6),
		&"hand_r": Vector3(-0.29, 1.25, 0.26), &"tool": CineTool.aim(cheek, Vector3(0.76, 0.6, 0))})
	a.track.move(1.18, 1.42, {&"hand_l": Vector3(0.4, 0.62, 0.12), &"fist_l": 0.12, &"look": null,
		&"tool": CineTool.point(Vector3(0.69, 0.35, 0.72)), &"hand_r": Vector3(-0.14, 1.4, 0.31)}, &"in")
	_finish(c, 1.2, 1.46, -4)
	a.track.move(1.51, 2.04, CinePose.stand({&"tool": CineTool.point(Vector3(0.26, -1, 0.43)), &"elbow_l": null}))
	s.cam.lead = 1
	s.cam.shot(0, Vector3(1.64, 1.44, 0.24), Vector3(0, 1.03, -0.55), 53)
	s.cam.shot(0.64, Vector3(1.09, 1.64, -1.27), Vector3(0, 1.15, -0.17), 50, -2)
	s.cam.shot(1.21, Vector3(0.61, 1.75, -1.69), Vector3(0, 1.14, -0.33), 44)
	s.cam.shot(2.06, Vector3(1.92, 1.2, -0.91), Vector3(0, 1, -0.12), 55)


## Slide past the flank on a folded knee. Track across the ribs while
## the trailing leg swings round and catches the weight.
static func _strafe(c: ExecContext) -> void:
	var a: Puppet = c.a
	var v: Puppet = c.v
	var s: CineStage = c.stage
	var ribs: CineRef = v.ref(&"chest", Vector3(0, 0.09, 0))
	var eye: CineRef = v.ref(&"head", Vector3(0, 0.1, 0))
	s.length = 2.19
	v.track.key(0, ExecKit.broken(c, c.facing))
	ExecKit.open_guard(c, 0.13, 0.45)
	a.track.key(0, CinePose.low_ready({&"root": Vector3(0, 0, -1.6), &"look": ribs}))
	a.track.step(0.01, 0.31, &"foot_l", Vector3(0.3, 0, 0.49))
	a.track.move(0, 0.36, {&"root": Vector3(0.77, 0, -0.99), &"hips": Vector3(0, 0.64, 0.02), &"yaw": -21.0,
		&"tool": CineTool.aim(ribs), &"hand_r": Vector3(-0.13, 1.05, 0.24), &"bend": Vector3(14, -23, 0)}, &"fall")
	a.track.move(0.36, 1.31, {&"root": Vector3(0.93, 0, 0.93), &"yaw": -131.0}, &"rise")
	a.track.move(0.36, 0.55, {&"foot_l": Vector3(0.57, 0, 0.54), &"toe_l": Vector3(-21, 52, 0),
		&"foot_r": Vector3(-0.01, 0, -0.61), &"toe_r": Vector3(71, -19, 0), &"hips": Vector3(0, 0.38, 0),
		&"bend": Vector3(-7, -12, 6), &"hand_r": Vector3(-0.21, 0.75, 0.25)}, &"out")
	s.at(0.36, func() -> void: s.sound(&"clinch_surf", a.point(&"foot.R")))
	for i: int in 5:
		_round(c, 0.53 + i * 0.09, ribs, 0.62)
	v.track.move(0.54, 1.04, {&"hips_r": Vector3(-13, 23, 0), &"bend": Vector3(-15, 23, 12),
		&"hand_l": Vector3(0.56, 1.19, -0.17), &"hand_r": Vector3(-0.49, 0.69, 0), &"head_r": Vector3(-12, 11, 0)}, &"out")
	a.track.move(0.9, 1.12, {&"tool": CineTool.aim(eye), &"look": eye, &"hand_r": Vector3(-0.14, 0.87, 0.25),
		&"foot_l": Vector3(0.34, 0, 0.36), &"hips": Vector3(0, 0.48, 0), &"bend": Vector3(6, 16, 0)})
	_finish(c, 1.13, 1.05, 3.1)
	a.track.move(1.15, 1.49, {&"tool": CineTool.point(Vector3(0.18, 0.52, 1)), &"hand_r": Vector3(-0.17, 1.08, 0.28), &"look": null})
	a.track.move(1.49, 2.09, CinePose.low_ready({&"toe_l": Vector3.ZERO, &"toe_r": Vector3.ZERO}))
	s.cam.lead = 1
	s.cam.shot(0, Vector3(-1.78, 1.07, -1.45), Vector3(0, 1.05, -0.59), 56)
	s.cam.shot(0.5, Vector3(-0.35, 0.53, -2.32), Vector3(0.38, 0.93, -0.38), 54, -4)
	s.cam.shot(1.04, Vector3(1.43, 0.51, -1.63), Vector3(0.39, 0.89, 0.31), 48)
	s.cam.shot(1.64, Vector3(2.18, 0.76, -0.47), Vector3(0.25, 0.76, 0.45), 55, 2)
	s.cam.shot(2.16, Vector3(2.41, 1.12, 0.38), Vector3(0.38, 1, 0.47), 54)


## Cross the stock behind his shoulders. Haul him upright, drive the
## knee into his back, and shoulder the gun as he pitches away.
static func _yoke(c: ExecContext) -> void:
	var s: CineStage = c.stage
	var a: Puppet = c.a
	var v: Puppet = c.v
	var spine: CineRef = v.ref(&"chest", Vector3(0, 0.12, -0.12))
	s.length = 2.28
	v.track.key(0, ExecKit.broken(c, 0))
	ExecKit.open_guard(c, 0.12, 0.41)
	ExecKit.close_in(c, CinePose.low_ready({&"look": spine}), -0.65, 0.39)
	a.track.move(0.1, 0.43, {&"hand_r": Vector3(-0.31, 1, 0.47), &"tool": CineTool.point(Vector3(1, 0.16, 0.12)),
		&"hips": Vector3(0, 0.77, 0.02), &"bend": Vector3(17, 6, 0)})
	a.track.move(0.43, 0.81, {&"hand_r": Vector3(-0.26, 1.44, 0.34), &"tool": CineTool.point(Vector3(1, -0.15, 0.14)),
		&"hips": Vector3(0, 0.99, 0), &"bend": Vector3(-4, -4, 0), &"foot_r": Vector3(-0.14, 0.32, -0.43)})
	v.track.move(0.43, 0.81, {&"root": Vector3(0, 0, -0.17), &"hips": Vector3(0, 0.89, 0),
		&"bend": Vector3(-5, 4, 0), &"head_r": Vector3(-16, 9, 4), &"hand_l": Vector3(0.43, 1.54, 0.18),
		&"hand_r": Vector3(-0.39, 1.61, 0.2), &"foot_l": Vector3(0.14, 0, 0.21), &"foot_r": Vector3(-0.21, 0, -0.05)})
	a.track.move(0.81, 0.97, {&"foot_r": Vector3(-0.09, 0.65, 0.06), &"hips_r": Vector3(-11, 16, 0),
		&"hips": Vector3(0, 0.98, 0.14), &"hand_r": Vector3(-0.34, 1.49, 0.44)}, &"in")
	v.track.move(0.97, 1.42, {&"root": Vector3(0, 0, 0.84), &"bend": Vector3(39, 12, 0), &"head_r": Vector3(22, 5, 0),
		&"hand_r": Vector3(-0.42, 0.92, 0.67), &"hand_l": Vector3(0.32, 1.06, 0.57), &"foot_r": Vector3(-0.25, 0.34, -0.56)}, &"out")
	a.track.step(1, 1.33, &"foot_r", Vector3(-0.21, 0, -0.23))
	a.track.move(0.99, 1.39, {&"hips": Vector3(0, 0.87, 0), &"hips_r": Vector3(7, -8, 0), &"bend": Vector3(7, 0, 0),
		&"tool": CineTool.aim(spine), &"hand_r": Vector3(-0.14, 1.31, 0.29)}, &"out")
	ExecKit.grab(c, 0.43)
	s.contact(0.97, func() -> void:
		s.sound(&"clinch_knee", v.point(&"spine"), 3)
		s.punch(0.049, 0.54))
	s.contact(1.43, func() -> void:
		s.fire(a, 3)
		s.wound(v, &"chest", spine.world(s.xf), a.muzzle_dir(), 0.13, 1.9)
		s.kill(v, &"chest", a.muzzle_dir() * 8)
		s.drop(v, s.dir(Vector3(0.12, 0.25, 1)) * 4.6, s.xf.basis.x * 4)
		s.punch(0.086, 0.85))
	s.slow(1.43, 0.35, 0.39)
	a.track.move(1.45, 2.19, CinePose.low_ready({&"look": null}))
	s.cam.lead = 1
	s.cam.shot(0, Vector3(1.72, 1.26, 1.17), Vector3(0, 1.1, -0.41), 49)
	s.cam.shot(0.76, Vector3(1.58, 1.29, 0.28), Vector3(0, 1.31, -0.34), 55)
	s.cam.shot(1.15, Vector3(1.91, 0.87, -0.76), Vector3(0, 1.12, -0.12), 57, -3)
	s.cam.shot(1.55, Vector3(1.46, 1.31, -1.98), Vector3(0, 1.26, 0.37), 52)
	s.cam.shot(2.26, Vector3(1.9, 1.24, -2.27), Vector3(0, 0.99, 0.68), 52)


## A running instep under the ribs lifts a sideways target into the
## sight line. The heel plants before the shotgun goes off.
static func _snap(c: ExecContext) -> void:
	var s: CineStage = c.stage
	var a: Puppet = c.a
	var v: Puppet = c.v
	var ribs: CineRef = v.ref(&"spine", Vector3(0, 0.06, 0))
	var chin: CineRef = v.ref(&"head", Vector3(0, 0.04, 0))
	s.length = 2.15
	v.track.key(0, ExecKit.broken(c, c.facing))
	ExecKit.close_in(c, CinePose.low_ready({&"look": ribs}), -0.82, 0.38)
	a.track.move(0.04, 0.38, {&"hand_r": Vector3(-0.27, 1.38, 0.06), &"tool": CineTool.point(Vector3(0.68, 0.89, 0.16)),
		&"hips_r": Vector3(-8, -23, 0), &"bend": Vector3(-7, -13, -11), &"foot_r": Vector3(-0.17, 0.36, -0.58), &"toe_r": Vector3(65, 0, 0)})
	a.track.move(0.38, 0.57, {&"foot_r": ribs, &"toe_r": Vector3(-42, 0, 0), &"hips": Vector3(0, 0.95, 0.14),
		&"hips_r": Vector3(-19, 21, -8), &"hand_r": Vector3(-0.33, 1.39, 0.19), &"look": chin}, &"in")
	a.track.move(0.57, 0.71, {&"foot_r": Vector3(-0.06, 1.33, 0.74), &"toe_r": Vector3(-75, 5, 0)}, &"out")
	a.track.move(0.71, 1.01, {&"foot_r": Vector3(-0.24, 0, -0.26), &"toe_r": Vector3.ZERO, &"hips": Vector3(0, 0.81, 0),
		&"hips_r": Vector3(3, -7, 0), &"bend": Vector3(0, 6, 0), &"hand_r": Vector3(-0.16, 1.21, 0.28), &"tool": CineTool.aim(chin)})
	v.track.move(0.57, 0.98, {&"hips": Vector3(0, 0.88, 0), &"bend": Vector3(-14, 13, 5), &"head_r": Vector3(-14, -8, 0),
		&"hand_l": Vector3(0.54, 1.28, -0.22), &"hand_r": Vector3(-0.51, 1.42, 0.12), &"elbow_l": null, &"elbow_r": null,
		&"foot_r": Vector3(-0.11, 0.22, -0.37), &"foot_l": Vector3(0.17, 0.12, -0.31), &"ground": 0.0, &"tremble": 0.0}, &"out")
	v.track.move(0.57, 1.19, {&"root": Vector3(0, 0, 0.78), &"flip": -56.0}, &"lin")
	ExecKit.launch(v, 0.57, 1.02)
	s.contact(0.57, func() -> void:
		s.sound(&"dropkick_hit", v.point(&"spine"), 2)
		s.punch(0.052, 0.65))
	_finish(c, 1.07, 3.05, 5)
	a.track.move(1.09, 1.24, {&"tool": CineTool.point(Vector3(0, 0.91, 0.52)), &"bend": Vector3(-8, -3, 0), &"look": null}, &"out")
	a.track.move(1.33, 2.08, CinePose.low_ready())
	s.cam.lead = 1
	s.cam.shot(0, Vector3(-1.96, 0.73, 0.36), Vector3(0, 1.02, -0.54), 56)
	s.cam.shot(0.49, Vector3(-1.81, 0.38, -0.42), Vector3(0, 0.85, -0.36), 55, -3)
	s.cam.shot(1.11, Vector3(-2.82, 0.68, -1.9), Vector3(0, 1.67, 0.08), 61)
	s.cam.shot(1.62, Vector3(-2.8, 1.13, -2.4), Vector3(0, 1.49, 0.52), 59, 2)
	s.cam.shot(2.11, Vector3(-2.15, 1.24, -2.64), Vector3(0, 1, 0.81), 52)


## Shoulder the folded target backwards, keeping the muzzle planted
## through two driving steps. Pull clear and fire as he reels away.
static func _drive(c: ExecContext) -> void:
	var s: CineStage = c.stage
	var a: Puppet = c.a
	var v: Puppet = c.v
	var gut: CineRef = v.ref(&"spine", Vector3(0.02, 0.08, 0.12))
	var sternum: CineRef = v.ref(&"chest", Vector3(0, 0.1, 0.12))
	s.length = 2.33
	v.track.key(0, ExecKit.broken(c))
	a.track.key(0, CinePose.low_ready({&"root": Vector3(0, 0, -1.58), &"look": gut}))
	a.track.walk(0, 0.45, Vector3(0, 0, -0.91), 0, 0.51, 0.78)
	a.track.move(0.05, 0.26, {&"hand_r": Vector3(-0.3, 0.82, -0.14), &"bend": Vector3(8, -19, 0), &"tool": CineTool.aim(gut)})
	a.track.move(0.26, 0.45, {&"hand_r": Vector3(-0.14, 0.91, 0.4), &"bend": Vector3(22, 12, 0),
		&"tool": CineTool.press(gut, Vector3(0.17, 0.04, 1), -0.04)}, &"in")
	v.track.move(0.45, 0.76, {&"hips": Vector3(0, 0.83, 0), &"bend": Vector3(19, 0, 0), &"head_r": Vector3(-7, 0, 0),
		&"foot_l": Vector3(0.25, 0, 0.19), &"foot_r": Vector3(-0.25, 0, -0.18), &"toe_l": Vector3.ZERO, &"toe_r": Vector3.ZERO,
		&"hand_l": Vector3(0.15, 1.1, 0.28), &"hand_r": Vector3(-0.18, 1.13, 0.34)}, &"out")
	a.track.walk(0.45, 1.12, Vector3(0, 0, 0.02), 0, 0.45, 0.84)
	v.track.move(0.45, 1.12, {&"root": Vector3(0, 0, 0.98)}, &"lin")
	v.track.step(0.81, 1.11, &"foot_l", Vector3(0.18, 0, -0.32))
	a.track.move(0.81, 1.12, {&"bend": Vector3(16, 22, 0), &"tool": CineTool.press(gut, Vector3(0, 0.21, 1), -0.04)}, &"in")
	v.track.move(1.12, 1.48, {&"root": Vector3(0, 0, 1.48), &"hips_r": Vector3(-14, 0, 0), &"bend": Vector3(-16, 27, 0),
		&"hand_l": Vector3(0.52, 1.37, -0.17), &"hand_r": Vector3(-0.5, 1.29, 0.09)}, &"out")
	a.track.move(1.12, 1.39, {&"tool": CineTool.aim(sternum), &"hand_r": Vector3(-0.12, 1.2, 0.22), &"look": sternum, &"bend": Vector3(8, 1, 0)})
	s.contact(0.45, func() -> void:
		s.sound(&"clinch_check", gut.world(s.xf), 2)
		v.enemy.vocal(&"enemy_pain")
		s.punch(0.044, 0.53))
	s.contact(1.12, func() -> void:
		s.sound(&"dropkick_hit", gut.world(s.xf))
		s.punch(0.042, 0.44))
	_round(c, 1.4, sternum, 1.3)
	_round(c, 1.53, sternum, 1.3)
	s.contact(1.68, func() -> void:
		var d: Vector3 = a.muzzle_dir()
		s.fire(a, 1.57)
		s.kill(v, &"chest", d * 5)
		s.cut_off(v, &"upper_arm_L", d * 3 - s.xf.basis.x * 2)
		s.drop(v, d * 3.5, s.xf.basis.y * 4)
		s.punch(0.069, 0.63))
	a.track.move(1.69, 2.29, CinePose.low_ready({&"look": null}))
	s.cam.shot(0, Vector3(-1.74, 0.96, -1.42), Vector3(0, 1.07, -0.5), 52)
	s.cam.shot(0.45, Vector3(-1.83, 0.79, -0.26), Vector3(0, 1.09, -0.41), 54)
	s.cam.shot(1.17, Vector3(-2.16, 1.13, 0.81), Vector3(0, 1.19, 0.58), 55, -3)
	s.cam.shot(1.71, Vector3(-2.09, 1.2, 0.34), Vector3(0, 1.14, 0.91), 54)
	s.cam.shot(2.3, Vector3(-2.33, 1.06, -0.59), Vector3(0, 0.95, 1.06), 53)


## Bound over a crawler, quarter-turn in the air, complete the turn on
## landing. The burst tracks back across the stage from the far end.
static func _cross(c: ExecContext) -> void:
	var s: CineStage = c.stage
	var a: Puppet = c.a
	var v: Puppet = c.v
	var back: CineRef = v.ref(&"chest", Vector3(0, 0.12, -0.13))
	s.length = 2.29
	v.track.key(0, ExecKit.on_face({&"bend": Vector3(-23, 0, 0)}))
	v.track.move(0.05, 0.68, {&"hand_l": Vector3(0.23, 0, 0.95), &"foot_r": Vector3(-0.29, 0, -0.63),
		&"root": Vector3(0, 0, 0.14), &"bend": Vector3(-12, 5, 0)})
	a.track.key(0, CinePose.low_ready({&"root": Vector3(0, 0, -1.59)}))
	a.track.move(0, 0.36, {&"root": Vector3(0, 0, -0.99), &"hips": Vector3(0, 0.66, 0.14), &"bend": Vector3(23, -21, 0),
		&"foot_r": Vector3(-0.18, 0.08, -0.54), &"tool": CineTool.point(Vector3(0.76, -0.23, 0.66))}, &"fall")
	a.track.step(0, 0.34, &"foot_l", Vector3(0.17, 0, 0.34))
	s.at(0.36, func() -> void: s.sound(&"clinch_spring", a.point(&"foot.L")))
	ExecKit.launch(a, 0.36, 0.79)
	a.track.move(0.36, 1.22, {&"root": Vector3(0, 0, 1.68), &"yaw": 174.0}, &"lin")
	a.track.move(0.36, 0.73, {&"ground": 0.0, &"hips": Vector3(0, 0.89, 0), &"bend": Vector3(19, 27, 0),
		&"foot_l": Vector3(0.35, 0.48, 0.23), &"foot_r": Vector3(-0.28, 0.25, -0.37), &"hand_r": Vector3(-0.2, 1.21, 0.17),
		&"tool": CineTool.point(Vector3(0.54, -0.69, 0.47))}, &"rise")
	a.track.move(0.73, 1.02, {&"tool": CineTool.aim(back), &"look": back, &"hand_r": Vector3(-0.14, 1.04, 0.21),
		&"hips_r": Vector3(8, 0, 0), &"bend": Vector3(31, 6, 0)})
	a.track.move(0.83, 1.22, {&"foot_l": Vector3(0.32, 0, 0.17), &"foot_r": Vector3(-0.24, 0, -0.41),
		&"ground": 1.0, &"hips": Vector3(0, 0.65, 0.03)}, &"fall")
	s.slow(0.74, 0.49, 0.42)
	_round(c, 1.03, back)
	_round(c, 1.15, back)
	s.contact(1.22, func() -> void:
		s.sound(&"hk12_step", a.point(&"foot.L"), 2)
		s.cam.shake(0.46))
	s.contact(1.3, func() -> void:
		s.fire(a, 1.54)
		s.kill(v, &"chest", a.muzzle_dir() * 6)
		s.wound(v, &"chest", back.world(s.xf), Vector3.UP, 0.09, 1.74)
		s.drop(v, -s.xf.basis.z * 2.1)
		s.punch(0.073, 0.68))
	a.track.move(1.34, 1.94, CinePose.low_ready({&"yaw": 180.0, &"look": null, &"head_r": Vector3(25, 0, 0)}))
	s.cam.lead = 1
	s.tight = true
	s.cam.shot(0, Vector3(2.45, 0.48, 0.74), Vector3(0, 0.85, -0.56), 56)
	s.cam.shot(0.36, Vector3(2.27, 0.41, -0.06), Vector3(0, 0.79, -0.48), 59)
	s.cam.shot(0.8, Vector3(3.23, 0.61, -0.56), Vector3(0, 1.39, 0.19), 60, -3)
	s.cam.shot(1.27, Vector3(2.74, 0.44, -0.03), Vector3(0, 0.79, 0.9), 57, 3)
	s.cam.shot(2.23, Vector3(1.94, 0.75, -0.99), Vector3(0, 0.83, 0.83), 54)


## Hook the shoulder from behind. Pull him onto the raised thigh,
## wrench the axe out sideways and reverse it through the neck.
static func _crook(c: ExecContext) -> void:
	var a: Puppet = c.a
	var s: CineStage = c.stage
	var v: Puppet = c.v
	var shoulder: CineRef = v.ref(&"chest", Vector3(-0.16, 0.19, 0.09))
	var neck: CineRef = v.ref(&"neck", Vector3(0, 0.04, -0.04))
	s.length = 2.45
	ExecKit.close_in(c, ExecBlades._carry(c, {&"support": 0.0}), -0.58, 0.42)
	v.track.key(0, ExecKit.broken(c, 0))
	ExecKit.open_guard(c, 0.19, 0.52)
	a.track.move(0.07, 0.35, {&"hand_r": Vector3(-0.32, 1.74, 0.32), &"tool": CineTool.point(Vector3(0, -1, 0.21), Vector3(0, 0.21, 1)),
		&"hand_l": Vector3(0.32, 1.31, 0.36), &"bend": Vector3(2, 12, -4)})
	a.track.move(0.35, 0.55, {&"tool": CineTool.press(shoulder, Vector3(0, -1, -0.26), -0.02, Vector3.BACK),
		&"hand_l": v.ref(&"chest", Vector3(0.18, 0.13, -0.09)), &"bend": Vector3(12, 18, 0), &"fist_l": 0.69}, &"in")
	s.at(0.36, func() -> void: s.sound(&"axe_swing", a.point(&"hand.R")))
	s.contact(0.55, func() -> void:
		s.sound(&"axe_embed", shoulder.world(s.xf), 2)
		v.enemy.vocal(&"enemy_pain")
		s.wound(v, &"chest", shoulder.world(s.xf), Vector3.UP)
		s.punch(0.048, 0.51))
	a.track.move(0.57, 0.96, {&"hips": Vector3(0, 0.95, -0.03), &"bend": Vector3(-11, -14, 0),
		&"foot_l": Vector3(0.12, 0.48, 0.04), &"toe_l": Vector3(36, 7, 0)}, &"in")
	v.track.move(0.57, 0.96, {&"root": Vector3(0, 0, -0.09), &"bend": Vector3(-31, -15, 0), &"head_r": Vector3(-27, 11, 0),
		&"hand_r": Vector3(-0.45, 1.38, 0.21), &"hand_l": Vector3(0.39, 1.31, 0.28)}, &"in")
	s.contact(0.96, func() -> void:
		s.sound(&"clinch_knee", v.point(&"spine"), 1)
		s.sound(&"axe_wrench", v.point(&"neck"))
		s.punch(0.044, 0.48))
	a.track.move(0.96, 1.32, {&"tool": CineTool.point(Vector3(1, -0.26, 0), Vector3(0, 0.45, 1)),
		&"hand_r": Vector3(-0.76, 1.35, 0.12), &"hand_l": Vector3(0.39, 1.13, 0.12), &"hips_r": Vector3(2, -24, 0),
		&"bend": Vector3(6, -21, 0)}, &"out")
	a.track.step(1, 1.35, &"foot_l", Vector3(0.27, 0, 0.19))
	v.track.move(1.03, 1.47, {&"bend": Vector3(12, 16, 0), &"head_r": Vector3(22, 0, 0),
		&"hand_l": Vector3(0.34, 0.69, 0.2), &"hand_r": Vector3(-0.4, 0.65, 0.27)})
	a.track.move(1.32, 1.55, {&"tool": CineTool.press(neck, Vector3(1, -0.21, 0.07), 0, Vector3.BACK),
		&"hips_r": Vector3(4, 12, 0), &"bend": Vector3(14, 24, 0), &"toe_l": Vector3.ZERO}, &"in")
	a.track.move(1.55, 1.79, {&"tool": CineTool.point(Vector3(0.48, -0.34, -0.79), Vector3(1, 0.34, 0.4)),
		&"hand_r": Vector3(0.44, 1.09, 0.46), &"bend": Vector3(15, 38, 0), &"look": null}, &"out")
	a.track.move(1.86, 2.39, CinePose.stand({&"tool": CineTool.point(Vector3(0.5, -1, 0.09), Vector3.BACK)}))
	s.at(1.37, func() -> void: s.sound(&"axe_power", a.point(&"hand.R")))
	s.contact(1.55, func() -> void:
		s.sound(&"axe_hit", neck.world(s.xf), 3)
		s.behead(v, s.dir(Vector3(1, 0.51, 0.34)) * 5.5, false, DamageInfo.Type.BLADE)
		s.punch(0.086, 0.76)
		ExecKit.neck_fountain(c))
	s.slow(1.55, 0.37, 0.37)
	s.at(1.66, func() -> void: s.drop(v, s.dir(Vector3(0.47, 0, 1)) * 1.3))
	s.cam.lead = 1
	s.cam.shot(0, Vector3(-1.79, 1.41, -0.51), Vector3(0, 1.18, -0.45), 51)
	s.cam.shot(0.58, Vector3(-1.64, 1.46, 0.34), Vector3(0, 1.38, -0.21), 52)
	s.cam.shot(1.01, Vector3(-1.44, 1.06, 0.71), Vector3(0, 1.22, -0.35), 54, -3)
	s.cam.shot(1.61, Vector3(-0.29, 1.21, 1.51), Vector3(0, 1.23, -0.2), 44)
	s.cam.shot(2.42, Vector3(1.47, 1.27, 1.37), Vector3(0, 1.03, -0.27), 54)


## Push down on the nape, bring the edge up from below the belt,
## then kick the body off the blade.
static func _carve(c: ExecContext) -> void:
	var a: Puppet = c.a
	var s: CineStage = c.stage
	var v: Puppet = c.v
	var jaw: CineRef = v.ref(&"head", Vector3(0, -0.01, 0.08))
	s.length = 2.13
	ExecKit.close_in(c, CinePose.fight({&"tool": CineTool.point(Vector3(1, 0.22, 0.11), Vector3.BACK), &"look": jaw}), -0.78, 0.36)
	v.track.key(0, ExecKit.broken(c))
	a.track.move(0.1, 0.43, {&"hand_l": v.ref(&"head", Vector3(-0.06, 0.17, -0.08)), &"fist_l": 0.75,
		&"bend": Vector3(18, -19, 3), &"hips": Vector3(0, 0.76, 0.1), &"hand_r": Vector3(-0.41, 0.68, 0.11),
		&"tool": CineTool.point(Vector3(0.42, 0.95, 0.12), Vector3.BACK)})
	v.track.move(0.42, 0.71, {&"hips": Vector3(0, 0.5, 0), &"bend": Vector3(37, 0, 0), &"head_r": Vector3(-5, 0, 0),
		&"hand_l": Vector3(0.21, 0.52, 0.24), &"hand_r": Vector3(-0.41, 0.68, 0.31), &"elbow_l": null, &"elbow_r": null})
	a.track.move(0.44, 0.7, {&"hips": Vector3(0, 0.68, 0.02), &"bend": Vector3(17, -34, 10), &"hand_r": Vector3(-0.31, 0.49, 0)})
	ExecKit.grab(c, 0.43, &"head")
	a.track.move(0.7, 0.87, {&"tool": CineTool.press(jaw, Vector3(0.2, 1, 0.1), -0.02, Vector3.BACK),
		&"hand_r": Vector3(-0.05, 0.87, 0.48), &"hips": Vector3(0, 0.88, 0.05), &"hips_r": Vector3(2, 16, 0), &"bend": Vector3(4, 16, 0)}, &"in")
	a.track.move(0.82, 1.08, {&"hand_l": Vector3(0.45, 1.54, 0.03), &"fist_l": 0.09}, &"out")
	v.track.move(0.87, 1.14, {&"hips": Vector3(0, 0.66, 0.08), &"bend": Vector3(-9, 9, 0), &"head_r": Vector3(-31, 0, 0),
		&"hand_r": Vector3(-0.43, 1.04, -0.21), &"hand_l": Vector3(0.39, 1.1, 0.11), &"tremble": 0.0}, &"out")
	s.at(0.69, func() -> void: s.sound(&"cleaver_swing", a.point(&"hand.R")))
	s.contact(0.87, func() -> void:
		s.sound(&"cleaver_chop", jaw.world(s.xf), 2)
		s.kill(v, &"head", Vector3.UP * 4, DamageInfo.Type.BLADE)
		s.wound(v, &"head", jaw.world(s.xf), Vector3.UP, 0.063, 1.58)
		s.punch(0.074, 0.78))
	s.slow(0.87, 0.44, 0.3)
	a.track.move(1.04, 1.33, {&"foot_r": Vector3(-0.11, 0.56, 0.14), &"hips_r": Vector3(-11, 5, 0), &"toe_r": Vector3(-27, 5, 0)})
	a.track.move(1.33, 1.5, {&"foot_r": v.ref(&"chest", Vector3(0.04, 0, 0.17)), &"toe_r": Vector3(-79, 4, 0),
		&"bend": Vector3(-13, 9, 0), &"tool": CineTool.point(Vector3(-0.34, 0.81, 0.17), Vector3.BACK),
		&"hand_r": Vector3(-0.36, 1.58, 0.13), &"look": null}, &"in")
	s.contact(1.5, func() -> void:
		s.sound(&"dropkick_hit", v.point(&"chest"), 2)
		s.open_wound(v, &"neck", Vector3(0, 0.06, 0.05), Vector3.BACK, 0.82, 0.72)
		s.drop(v, s.dir(Vector3(0.13, 0.26, 1)) * 4.32, -s.xf.basis.x * 4)
		s.punch(0.05, 0.64))
	a.track.move(1.53, 2.09, CinePose.stand({&"toe_r": Vector3.ZERO, &"tool": CineTool.point(Vector3(0.86, -0.41, 0), Vector3(0, -0.4, 1))}))
	s.cam.lead = 1
	s.cam.shot(0, Vector3(-1.69, 1.08, 0.26), Vector3(0, 1.1, -0.49), 52)
	s.cam.shot(0.64, Vector3(-1.22, 0.71, -0.32), Vector3(0, 0.89, -0.43), 52, -2)
	s.cam.shot(1.12, Vector3(-1.31, 1.09, -0.69), Vector3(0, 1.26, -0.35), 53)
	s.cam.shot(1.62, Vector3(-1.98, 0.89, -0.96), Vector3(0, 1.08, -0.16), 56, 3)
	s.cam.shot(2.08, Vector3(-2.48, 1.09, -0.82), Vector3(0, 0.88, 0.14), 51)
