class_name ExecGrapples
extends RefCounted
## Executions Overhaul 2.5. The operative's build changes his strikes.
## Leverage, a clear landing and a suitable entry are enough for the throws.

static func moves() -> Array[ExecMove]:
	var b: ExecMove.Pillar = ExecMove.Pillar.BARE
	return [
		ExecMove.make(&"german_suplex", b, _behind, _suplex, 3.5),
		ExecMove.make(&"flash_flurry", b, _light, _flurry, 3.2),
		ExecMove.make(&"ear_box", b, _standard, _clap, 2.5),
		ExecMove.make(&"choke_slam", b, _heavy, _slam, 3.5),
		ExecMove.make(&"heel_arc", b, _flank, _heel, 3.0),
		ExecMove.make(&"front_lock", b, _folded, _driver, 3.2),
		ExecMove.make(&"prone_hoist", b, _ankles, _hoist, 2.5),
	]


static func _behind(c: ExecContext) -> bool:
	return not c.prone and c.approach == ExecContext.Approach.REAR and c.room(-2.66, 0.52, 2.64, 1.58)


static func _light(c: ExecContext) -> bool:
	return c.profile == ExecContext.Profile.LIGHT and c.approach == ExecContext.Approach.FRONT and not c.prone


static func _standard(c: ExecContext) -> bool:
	return c.profile == ExecContext.Profile.STANDARD and c.approach != ExecContext.Approach.REAR and c.state in [Enemy.State.SURRENDER, Enemy.State.COWER]


static func _heavy(c: ExecContext) -> bool:
	return c.profile == ExecContext.Profile.HEAVY and not c.prone and c.approach == ExecContext.Approach.FRONT and c.room(-1.5, 1.62, 2.8, 1.65)


static func _flank(c: ExecContext) -> bool:
	return c.approach == ExecContext.Approach.FLANK and not c.prone and c.room(-1.68, 0.6, 2.1, 2.1)


static func _folded(c: ExecContext) -> bool:
	return c.approach != ExecContext.Approach.REAR and c.state in [Enemy.State.GUT, Enemy.State.COWER] and c.room(-1.83, 1.05, 2.1, 1.66)


static func _ankles(c: ExecContext) -> bool:
	return c.prone and c.approach == ExecContext.Approach.REAR and c.room(-1.6, 1.6, 2.36, 1.36)


## Waist lock, squat, hip drive, bridge, release. The opponent rotates as
## a unit about the pelvis. His legs trail the lift and carry over on impact.
static func _suplex(c: ExecContext) -> void:
	var s: CineStage = c.stage
	var a: Puppet = c.a
	var v: Puppet = c.v
	s.length = 2.58
	a.stow()
	ExecKit.close_in(c, CinePose.fight({&"look": v.ref(&"spine")}), -0.42, 0.38)
	a.track.move(0.04, 0.28, {&"hips": Vector3(0, 0.67, -0.03), &"hips_r": Vector3(18, 0, 0), &"bend": Vector3(14, 0, 0),
		&"hand_l": Vector3(0.39, 0.78, 0.53), &"hand_r": Vector3(-0.39, 0.78, 0.53)})
	a.track.move(0.28, 0.45, {&"hand_l": v.ref(&"hips", Vector3(0.07, 0.19, 0.16)), &"hand_r": v.ref(&"hips", Vector3(-0.06, 0.16, 0.16)),
		&"elbow_l": Vector3(1, -0.52, 0), &"elbow_r": Vector3(-1, -0.52, 0), &"fist_l": 0.91, &"fist_r": 0.91,
		&"foot_l": Vector3(0.32, 0, 0.2), &"foot_r": Vector3(-0.32, 0, 0.15), &"look": null})
	a.track.move(0.45, 0.66, {&"hips": Vector3(0, 0.54, -0.12), &"hips_r": Vector3(16, 0, 0), &"bend": Vector3(10, 0, 0)})
	a.track.move(0.66, 0.88, {&"hips": Vector3(0, 0.98, 0.07), &"hips_r": Vector3(-15, 0, 0), &"bend": Vector3(-18, 0, 0), &"head_r": Vector3(-20, 0, 0)}, &"rise")
	a.track.move(0.88, 1.13, {&"hips": Vector3(0, 0.69, -0.33), &"hips_r": Vector3(-61, 0, 0), &"bend": Vector3(-37, 0, 0)}, &"lin")
	a.track.move(1.13, 1.3, {&"hips": Vector3(0, 0.54, -0.47), &"hips_r": Vector3(-94, 0, 0), &"bend": Vector3(-36, 0, 0), &"head_r": Vector3(17, 0, 0)}, &"fall")
	a.track.move(1.16, 1.39, {&"hand_l": Vector3(0.42, 0.54, -0.86), &"hand_r": Vector3(-0.42, 0.53, -0.83), &"fist_r": 0.08, &"fist_l": 0.08})
	a.track.move(1.41, 1.67, {&"hips": Vector3(0, 0.2, -0.23), &"hips_r": Vector3(-77, 0, 0), &"bend": Vector3(25, 0, 0),
		&"hand_l": Vector3(0.36, 0.08, -0.41), &"hand_r": Vector3(-0.36, 0.08, -0.42), &"head_r": Vector3(23, 0, 0)})
	a.track.move(1.67, 2.05, {&"hips": Vector3(0, 0.42, -0.18), &"hips_r": Vector3(12, 0, 0), &"bend": Vector3(26, 9, 0),
		&"hand_l": Vector3(0.35, 0.56, 0.39), &"hand_r": Vector3(-0.35, 0.61, 0.31), &"head_r": Vector3.ZERO}, &"out")
	a.track.move(2.05, 2.51, CinePose.stand({&"yaw": 68.0, &"head_r": Vector3(21, 42, 0), &"elbow_l": null, &"elbow_r": null}))
	v.track.key(0, ExecKit.broken(c, 0))
	ExecKit.open_guard(c, 0.17, 0.39)
	v.track.move(0.41, 0.66, {&"hips": Vector3(0, 0.64, -0.11), &"bend": Vector3(16, 0, 0), &"hand_l": Vector3(0.17, 0.78, 0.16),
		&"hand_r": Vector3(-0.19, 0.82, 0.14), &"foot_l": Vector3(0.13, 0, -0.36), &"foot_r": Vector3(-0.16, 0, -0.33)})
	v.track.move(0.66, 0.88, {&"hips": Vector3(0, 1, 0), &"altitude": 0.32, &"ground": 0.0, &"flip": -22.0,
		&"bend": Vector3(-6, 0, 0), &"hand_l": Vector3(0.52, 1.37, 0.27), &"hand_r": Vector3(-0.56, 1.36, 0.25),
		&"foot_l": Vector3(0.18, 0.01, -0.12), &"foot_r": Vector3(-0.19, 0.12, -0.25), &"toe_l": Vector3(29, 8, 0), &"toe_r": Vector3(41, -9, 0)}, &"rise")
	v.track.move(0.75, 1.3, {&"root": Vector3(0, 0, -1.52)}, &"io")
	v.track.move(0.88, 1.04, {&"altitude": 0.46}, &"rise")
	v.track.move(1.04, 1.3, {&"altitude": -0.23}, &"fall")
	v.track.move(0.88, 1.3, {&"flip": -151.0, &"bend": Vector3(8, 0, 0), &"head_r": Vector3(14, 18, 0),
		&"foot_l": Vector3(0.23, 0.37, 0.48), &"foot_r": Vector3(-0.24, 0.5, 0.49)}, &"lin")
	v.track.move(1.3, 1.56, {&"flip": -228.0, &"root": Vector3(0, 0, -2.12), &"altitude": -0.44}, &"out")
	ExecKit.grab(c, 0.45)
	s.at(0.7, func() -> void: s.sound(&"clinch_heave", a.point(&"hips"), 2))
	ExecKit.crush(c, 1.3, Vector3(0.4, 0.12, -1), false)
	ExecKit.thud(c, 1.3)
	s.at(1.38, func() -> void: s.drop(v, s.dir(Vector3(0.13, 0.55, -1)) * 1.8, -s.xf.basis.x * 5))
	s.cam.lead = 1
	s.cam.shot(0, Vector3(1.62, 1.18, 0.8), Vector3(0, 1.13, -0.52), 54)
	s.cam.shot(0.56, Vector3(1.54, 0.72, -0.03), Vector3(0, 0.93, -0.28), 52, -3)
	s.cam.shot(1.01, Vector3(2.96, 0.74, -0.99), Vector3(0, 1.19, -0.74), 59)
	s.cam.shot(1.39, Vector3(2.52, 0.39, -1.6), Vector3(0, 0.79, -1.18), 61, 3)
	s.cam.shot(2.54, Vector3(1.97, 1.06, -2.1), Vector3(0, 0.97, -0.99), 54)


## A southpaw lead, three alternating crosses and a loaded rising right.
static func _flurry(c: ExecContext) -> void:
	var s: CineStage = c.stage
	var a: Puppet = c.a
	var v: Puppet = c.v
	s.length = 2.05
	a.stow()
	ExecKit.close_in(c, CinePose.fight({&"look": v.ref(&"head"), &"fist_l": 1.0, &"fist_r": 1.0,
		&"hand_l": Vector3(0.22, 1.51, 0.31), &"hand_r": Vector3(-0.25, 1.42, 0.32)}), -0.72, 0.32)
	v.track.key(0, ExecKit.broken(c))
	ExecKit.open_guard(c, 0.07, 0.33)
	for i: int in 4:
		var t: float = 0.37 + i * 0.158
		var left: bool = i % 2 == 1
		var sign_x: float = 1 if left else -1
		var hand: StringName = &"hand_l" if left else &"hand_r"
		var contact: CineRef = v.ref(&"head", Vector3(-sign_x * 0.065, 0.076, 0.108))
		a.track.move(t - 0.115, t, {hand: contact, &"bend": Vector3(13, -sign_x * 24, sign_x * 7),
			&"hips_r": Vector3(5, -sign_x * 8, 0), &"hips": Vector3(sign_x * 0.045, 0.86, 0.04)}, &"in")
		a.track.move(t + 0.024, t + 0.15, {hand: Vector3(0.29 * sign_x, 1.44, 0.23)}, &"out")
		v.track.move(t, t + 0.077, {&"head_r": Vector3(-9, sign_x * 28, sign_x * 11), &"bend": Vector3(-3, sign_x * 13, -sign_x * 5)}, &"out")
		s.contact(t, func() -> void:
			var d: Vector3 = s.dir(Vector3(-sign_x, 0.28, 0.41))
			s.sound(&"exec_punch", contact.world(s.xf), 1, 0.12)
			Gore.spray(contact.world(s.xf), d, 0.62, 13)
			v.hit(d, 0.47)
			s.cam.shake(0.32))
	a.track.move(0.86, 1.09, {&"hand_r": Vector3(-0.37, 0.75, 0.02), &"hips": Vector3(-0.08, 0.69, -0.04),
		&"bend": Vector3(13, -32, 8), &"hand_l": Vector3(0.21, 1.27, 0.31), &"palm_r": [Vector3.UP, Vector3.BACK]})
	v.track.move(0.95, 1.19, {&"head_r": Vector3(12, 4, 6), &"bend": Vector3(12, 3, 0), &"hand_r": Vector3(-0.32, 0.47, 0.1)})
	a.track.move(1.09, 1.24, {&"hand_r": v.ref(&"head", Vector3(0, -0.01, 0.087)), &"hips": Vector3(0, 0.91, 0.08),
		&"bend": Vector3(9, 24, -7), &"hips_r": Vector3(0, 19, 0)}, &"in")
	a.track.move(1.24, 1.43, {&"hand_r": Vector3(-0.05, 1.97, 0.47), &"bend": Vector3(-11, 35, -5),
		&"hips": Vector3(0, 0.99, 0.07), &"palm_r": null, &"look": null}, &"out")
	a.track.move(1.48, 1.96, CinePose.fight({&"fist_l": 0.33, &"fist_r": 0.23}))
	s.contact(1.24, func() -> void:
		s.sound(&"exec_skull", v.point(&"head"), 3)
		s.behead(v, s.dir(Vector3(0.28, 1, 0.56)) * 6.3, false, DamageInfo.Type.BLUNT)
		ExecKit.neck_fountain(c)
		s.punch(0.07, 0.72))
	s.slow(1.24, 0.36, 0.4)
	s.at(1.3, func() -> void: s.drop(v, Vector3.UP + s.xf.basis.z * 1.85, -s.xf.basis.x * 3))
	s.cam.lead = 1
	s.cam.shot(0, Vector3(-1.48, 1.23, 0.72), Vector3(0, 1.25, -0.44), 50)
	s.cam.shot(0.76, Vector3(-1.3, 1.24, -0.25), Vector3(0, 1.32, -0.28), 45)
	s.cam.shot(1.21, Vector3(-1.4, 0.82, -0.61), Vector3(0, 1.18, -0.23), 52, -4)
	s.cam.shot(1.53, Vector3(-1.83, 0.74, -0.84), Vector3(0, 1.65, 0.1), 58)
	s.cam.shot(2, Vector3(-2.25, 1.04, -0.94), Vector3(0, 1.08, 0.04), 52)


## Both palms box the ears. Hold the recoil, then shove off the shoulders.
static func _clap(c: ExecContext) -> void:
	var s: CineStage = c.stage
	var a: Puppet = c.a
	var v: Puppet = c.v
	s.length = 1.96
	a.stow()
	ExecKit.close_in(c, CinePose.stand({&"look": v.ref(&"head")}), -0.55, 0.44)
	v.track.key(0, ExecKit.broken(c))
	ExecKit.open_guard(c, 0.2, 0.59)
	a.track.move(0.08, 0.52, {&"hand_l": Vector3(0.86, 1.54, -0.09), &"hand_r": Vector3(-0.86, 1.54, -0.09),
		&"palm_l": [Vector3.LEFT, Vector3.BACK], &"palm_r": [Vector3.RIGHT, Vector3.BACK], &"bend": Vector3(-7, 0, 0),
		&"fist_l": 0.05, &"fist_r": 0.05, &"elbow_l": Vector3(1, -0.1, -1), &"elbow_r": Vector3(-1, -0.1, -1)})
	a.track.move(0.56, 0.73, {&"hand_l": v.ref(&"head", Vector3(-0.105, 0.071, 0)), &"hand_r": v.ref(&"head", Vector3(0.105, 0.071, 0)),
		&"hips": Vector3(0, 0.83, 0.07), &"bend": Vector3(19, 0, 0)}, &"in")
	v.track.move(0.73, 0.85, {&"hand_l": Vector3(0.53, 1.16, -0.02), &"hand_r": Vector3(-0.46, 1.22, 0.14),
		&"head_r": Vector3(-8, 0, 0), &"tremble": 4.0}, &"out")
	a.track.move(0.91, 1.19, {&"hand_l": v.ref(&"chest", Vector3(-0.14, 0.14, 0.08)), &"hand_r": v.ref(&"chest", Vector3(0.14, 0.14, 0.08)),
		&"palm_l": null, &"palm_r": null, &"bend": Vector3(9, 0, 0), &"look": null})
	a.track.move(1.19, 1.34, {&"hand_l": Vector3(0.22, 1.01, 0.85), &"hand_r": Vector3(-0.22, 1.01, 0.85), &"bend": Vector3(23, 0, 0)}, &"in")
	a.track.move(1.35, 1.86, CinePose.stand({&"elbow_l": null, &"elbow_r": null}))
	ExecKit.crush(c, 0.73, Vector3(0, 0.8, 0.4), false)
	s.contact(1.29, func() -> void:
		s.sound(&"clinch_check", v.point(&"chest"))
		s.drop(v, s.dir(Vector3(0.2, 0.18, 1)) * 3.6, -s.xf.basis.x * 4))
	s.cam.lead = 1
	s.cam.shot(0, Vector3(0.94, 1.16, 1.62), Vector3(0, 1.17, -0.51), 53)
	s.cam.shot(0.51, Vector3(0.31, 1.65, 1.52), Vector3(0, 1.35, -0.29), 48)
	s.cam.shot(0.94, Vector3(-0.56, 1.4, 1.25), Vector3(0, 1.29, -0.18), 39)
	s.cam.shot(1.4, Vector3(-1.73, 0.98, 0.64), Vector3(0, 1, 0), 53)
	s.cam.shot(1.94, Vector3(-2.2, 0.74, -0.09), Vector3(0, 0.88, 0.55), 56)


## One arm drives the lift. The heels lag, then the back hits first.
## Spring from the crouch into a second, much shorter landing.
static func _slam(c: ExecContext) -> void:
	var s: CineStage = c.stage
	var a: Puppet = c.a
	var v: Puppet = c.v
	s.length = 2.77
	a.stow()
	ExecKit.close_in(c, CinePose.fight({&"look": v.ref(&"neck")}), -0.63, 0.38, -0.12)
	v.track.key(0, ExecKit.broken(c))
	ExecKit.open_guard(c, 0.06, 0.35)
	a.track.move(0.12, 0.43, {&"hand_l": v.ref(&"neck", Vector3(0, 0, 0.1)), &"hips": Vector3(0, 0.78, 0.04),
		&"hand_r": Vector3(-0.36, 1, -0.15), &"bend": Vector3(15, -17, 0), &"fist_l": 0.75})
	v.track.move(0.43, 0.85, {&"hips": Vector3(0, 0.96, 0), &"altitude": 0.42, &"ground": 0.0, &"bend": Vector3(-4, 0, 0),
		&"hand_l": a.ref(&"forearm.L", Vector3(0.04, 0.16, 0)), &"hand_r": a.ref(&"hand.L"), &"head_r": Vector3(-24, 4, 0),
		&"foot_l": Vector3(0.15, 0.19, -0.36), &"foot_r": Vector3(-0.18, 0.02, -0.12)}, &"io")
	a.track.move(0.43, 0.85, {&"hips": Vector3(0, 1, 0.11), &"hips_r": Vector3(-2, -14, 0), &"bend": Vector3(-4, -9, -3),
		&"hand_r": Vector3(-0.47, 1.22, -0.16)}, &"io")
	v.track.move(0.85, 1.09, {&"foot_l": Vector3(0.2, 0.1, 0.04), &"foot_r": Vector3(-0.17, 0.26, -0.27), &"tremble": 1.4})
	a.track.step(0.94, 1.29, &"foot_l", Vector3(0.48, 0, 0.76))
	a.track.move(1.04, 1.36, {&"root": Vector3(-0.19, 0, -0.14), &"hips": Vector3(0, 0.53, 0.14), &"hips_r": Vector3(31, -7, 0),
		&"bend": Vector3(31, -12, 5), &"hand_r": Vector3(-0.47, 1.38, 0.09), &"foot_r": Vector3(-0.32, 0, -0.44)}, &"fall")
	v.track.move(1.04, 1.36, ExecKit.on_back({&"root": Vector3(0, 0, 0.2), &"altitude": 0.0, &"ground": 1.0, &"tremble": 0.0,
		&"hips_r": Vector3(-90, 0, 0), &"bend": Vector3.ZERO, &"neck_r": Vector3.ZERO, &"head_r": Vector3.ZERO}), &"fall")
	a.track.move(1.23, 1.39, {&"hand_l": Vector3(0.23, 0.22, 0.92), &"fist_l": 0.16}, &"in")
	a.track.move(1.39, 1.64, {&"hips": Vector3(0, 0.92, 0), &"hips_r": Vector3.ZERO, &"bend": Vector3(12, 0, 0),
		&"hand_l": Vector3(0.34, 1.55, 0.23), &"hand_r": Vector3(-0.32, 1.5, 0.24)}, &"rise")
	ExecKit.launch(a, 1.56, 1.85)
	a.track.move(1.56, 2.14, {&"root": Vector3(-0.04, 0, 0.56)}, &"lin")
	a.track.move(1.56, 1.86, {&"ground": 0.0, &"foot_l": Vector3(0.24, 0.41, 0.33), &"foot_r": Vector3(-0.14, 0.48, 0.26),
		&"hand_r": Vector3(-0.38, 1.8, 0.07), &"hand_l": Vector3(0.39, 1.67, 0.15)})
	a.track.move(1.86, 2.14, {&"foot_l": Vector3(0.31, 0, 0.04), &"foot_r": v.ref(&"head", Vector3(0.04, 0.1, 0.13)),
		&"hips": Vector3(0, 0.75, 0.07), &"bend": Vector3(22, 16, 0), &"hand_l": Vector3(0.31, 0.94, 0.13), &"hand_r": Vector3(-0.21, 0.86, 0.35)}, &"in")
	a.track.move(2.14, 2.23, {&"foot_r": Vector3(-0.11, 0, 0.35), &"hips": Vector3(0, 0.65, 0.14), &"look": null, &"ground": 1.0}, &"out")
	a.track.move(2.25, 2.72, CinePose.stand({&"foot_r": Vector3(-0.19, 0, 0.32), &"head_r": Vector3(26, 0, 0)}))
	ExecKit.grab(c, 0.43, &"neck")
	s.at(0.55, func() -> void: s.sound(&"clinch_heave", a.point(&"hand.L")))
	ExecKit.thud(c, 1.36)
	s.contact(1.36, func() -> void:
		s.sound(&"dropkick_hit", v.point(&"chest"), 2)
		v.jolt(&"chest", Vector3(-12, 7, 0))
		s.punch(0.061, 0.67))
	s.at(1.56, func() -> void: s.sound(&"clinch_spring", a.point(&"foot.L")))
	ExecKit.crush(c, 2.14, Vector3(0.72, 0.21, 0.8))
	s.at(2.23, func() -> void: s.drop(v))
	s.cam.lead = 1
	s.cam.shot(0, Vector3(1.56, 1.18, 0.8), Vector3(0, 1.21, -0.5), 53)
	s.cam.shot(0.86, Vector3(2.29, 0.56, 0.13), Vector3(0, 1.48, -0.28), 58, -3)
	s.cam.shot(1.41, Vector3(2.31, 0.51, 0.28), Vector3(0, 0.82, 0.16), 58)
	s.cam.shot(1.86, Vector3(2.53, 0.76, 0.76), Vector3(0, 1.06, 0.44), 60, 2)
	s.cam.shot(2.23, Vector3(1.88, 0.32, 1.56), Vector3(0, 0.51, 0.74), 54)
	s.cam.shot(2.72, Vector3(1.96, 0.85, 1.88), Vector3(0, 0.93, 0.53), 53)


## Plant the lead foot, draw the other knee across the body and unfold
## the shin through the near temple. Follow the heel through the turn.
static func _heel(c: ExecContext) -> void:
	var s: CineStage = c.stage
	var a: Puppet = c.a
	var v: Puppet = c.v
	s.length = 1.91
	a.stow()
	v.track.key(0, ExecKit.broken(c, c.facing))
	ExecKit.open_guard(c, 0.13, 0.51)
	ExecKit.close_in(c, CinePose.fight({&"look": v.ref(&"head")}), -0.83, 0.36, 0.07)
	a.track.move(0.26, 0.59, {&"hips": Vector3(0.13, 0.94, 0.08), &"hips_r": Vector3(0, -22, -17), &"bend": Vector3(-7, -25, -5),
		&"foot_r": Vector3(-0.64, 0.83, 0.24), &"toe_r": Vector3(16, 32, -32), &"toe_l": Vector3(0, 64, 0),
		&"hand_l": Vector3(0.33, 1.38, 0.38), &"hand_r": Vector3(-0.44, 1.27, -0.31)})
	a.track.move(0.59, 0.78, {&"foot_r": v.ref(&"head", Vector3(0, 0.09, 0)), &"toe_r": Vector3(0, 71, 6),
		&"hips_r": Vector3(-9, 39, -31), &"bend": Vector3(-11, 22, 4), &"hand_l": Vector3(0.52, 1.21, -0.36),
		&"hand_r": Vector3(-0.03, 1.52, 0.34)}, &"in")
	a.track.move(0.78, 1.02, {&"foot_r": Vector3(0.88, 0.94, 0.28), &"hips_r": Vector3(-6, 102, -17),
		&"bend": Vector3(14, -9, 0), &"toe_r": Vector3(12, 108, 12), &"look": null}, &"out")
	a.track.move(1.02, 1.42, {&"foot_r": Vector3(0.47, 0, 0.09), &"hips": Vector3(0.28, 0.84, 0.18), &"hips_r": Vector3(7, 148, 0),
		&"hand_l": Vector3(0.28, 1.06, -0.33), &"hand_r": Vector3(0.52, 1.25, 0.19), &"toe_r": Vector3(0, 128, 0)})
	a.track.move(1.42, 1.88, CinePose.stand({&"yaw": 133.0, &"toe_l": Vector3.ZERO, &"toe_r": Vector3.ZERO, &"head_r": Vector3(12, -44, 0)}))
	ExecKit.crush(c, 0.78, Vector3(1, 0.35, 0.34), false)
	s.at(0.8, func() -> void: s.drop(v, s.dir(Vector3(1, 0.35, 0.52)) * 3.5, -s.xf.basis.z * 6))
	s.at(1.42, func() -> void: s.sound(&"hk12_step", a.point(&"foot.R")))
	s.cam.lead = 1
	s.cam.shot(0, Vector3(-1.56, 1.07, 1.07), Vector3(0, 1.01, -0.55), 54)
	s.cam.shot(0.73, Vector3(-1.64, 0.8, 0.37), Vector3(0, 1.09, -0.26), 56, -3)
	s.cam.shot(1.25, Vector3(-1.58, 0.76, -0.96), Vector3(0.35, 0.97, -0.17), 56)
	s.cam.shot(1.9, Vector3(-1.38, 1.13, -1.88), Vector3(0.58, 0.89, -0.06), 53)


## Trap a bowed head under the right arm and fall back with it.
static func _driver(c: ExecContext) -> void:
	var s: CineStage = c.stage
	var a: Puppet = c.a
	var v: Puppet = c.v
	s.length = 2.24
	a.stow()
	v.track.key(0, ExecKit.broken(c))
	ExecKit.close_in(c, CinePose.fight({&"hand_r": Vector3(-0.46, 1.43, 0.31)}), -0.67, 0.39, 0.31)
	a.track.move(0.18, 0.47, {&"hips": Vector3(0, 0.81, 0.04), &"bend": Vector3(16, -14, 12),
		&"hand_r": v.ref(&"neck", Vector3(0, 0, 0.08)), &"elbow_r": Vector3(-1, 0.63, 0),
		&"hand_l": v.ref(&"head", Vector3(-0.07, 0.13, -0.05)), &"fist_r": 0.8})
	v.track.move(0.21, 0.54, {&"hips": Vector3(0, 0.67, 0), &"hips_r": Vector3(24, 0, 0), &"bend": Vector3(28, 0, 0),
		&"head_r": Vector3(26, 0, 0), &"hand_l": Vector3(0.18, 0.8, 0.47), &"hand_r": Vector3(-0.36, 0.71, 0.3),
		&"elbow_l": null, &"elbow_r": null, &"tremble": 0.0})
	a.track.move(0.58, 0.88, {&"hips": Vector3(0, 0.71, -0.06), &"hips_r": Vector3(-17, -6, 0), &"bend": Vector3(3, -4, 8),
		&"foot_l": Vector3(0.31, 0.34, 0.5), &"foot_r": Vector3(-0.06, 0.24, 0.36)})
	v.track.move(0.57, 0.88, {&"root": Vector3(0, 0, -0.27), &"hips": Vector3(0, 0.93, 0), &"hips_r": Vector3(52, 0, 0),
		&"bend": Vector3(23, 0, 0), &"foot_r": Vector3(-0.13, 0.11, -0.31), &"foot_l": Vector3(0.2, 0.09, -0.27)})
	a.track.move(0.88, 1.18, ExecKit.on_back({&"hips_r": Vector3(-82, 0, 0), &"foot_l": Vector3(0.27, 0.31, 0.87),
		&"foot_r": Vector3(-0.09, 0.14, 0.88), &"hand_r": Vector3(-0.48, 0.18, -0.59)}), &"fall")
	v.track.move(0.88, 1.18, ExecKit.on_face({&"root": Vector3(-0.09, 0, -0.54), &"hips": Vector3(0, 0.47, 0),
		&"hips_r": Vector3(111, 0, 0), &"bend": Vector3(14, 0, 0), &"head_r": Vector3(6, 0, 0),
		&"foot_l": Vector3(0.27, 1.08, -0.52), &"foot_r": Vector3(-0.19, 1.23, -0.34)}), &"fall")
	a.track.move(1.29, 1.67, {&"hips_r": Vector3(-34, 0, 0), &"bend": Vector3(27, 18, 0), &"hand_r": Vector3(-0.29, 0.09, -0.16),
		&"hand_l": Vector3(0.35, 0.15, -0.14), &"foot_l": Vector3(0.24, 0, 0.47), &"foot_r": Vector3(-0.08, 0, 0.46)})
	a.track.move(1.67, 2.19, CinePose.fight({&"root": Vector3(0.53, 0, -0.38), &"elbow_r": null, &"elbow_l": null, &"head_r": Vector3(26, -46, 0)}))
	ExecKit.grab(c, 0.47, &"neck")
	ExecKit.thud(c, 1.18)
	ExecKit.crush(c, 1.18, Vector3(-1, 0.17, -0.16))
	s.at(1.22, func() -> void: s.drop(v, -s.xf.basis.x * 1.32, s.xf.basis.z * 2))
	s.cam.shot(0, Vector3(-1.55, 1.54, 0.19), Vector3(0, 1, -0.52), 55)
	s.cam.shot(0.61, Vector3(-1.3, 1.08, -0.47), Vector3(0, 1.02, -0.51), 49)
	s.cam.shot(1.24, Vector3(-2, 0.48, -1.23), Vector3(0, 0.55, -0.72), 56, 3)
	s.cam.shot(2.18, Vector3(-1.95, 1.56, -1.77), Vector3(0, 0.76, -0.56), 54)


## Snatch the ankles from behind, stand up with them, then whip the
## shoulders down. The hips travel in an arc around the trapped feet.
static func _hoist(c: ExecContext) -> void:
	var a: Puppet = c.a
	var v: Puppet = c.v
	var s: CineStage = c.stage
	s.length = 2.19
	a.stow()
	v.track.key(0, ExecKit.on_face({&"bend": Vector3(-18, 0, 0)}))
	ExecKit.close_in(c, CinePose.stand({&"look": v.ref(&"foot.L")}), -1.16, 0.36)
	a.track.move(0.1, 0.49, {&"hips": Vector3(0, 0.56, -0.07), &"hips_r": Vector3(42, 0, 0), &"bend": Vector3(21, 0, 0),
		&"hand_l": v.ref(&"foot.L"), &"hand_r": v.ref(&"foot.R"), &"fist_l": 0.86, &"fist_r": 0.86})
	a.track.move(0.55, 0.99, {&"hips": Vector3(0, 1, 0.04), &"hips_r": Vector3(-7, 0, 0), &"bend": Vector3(-5, 0, 0),
		&"look": v.ref(&"hips")}, &"rise")
	v.track.move(0.49, 0.95, {&"root": Vector3(0, 0, -0.28), &"hips": Vector3(0, 0.75, 0), &"hips_r": Vector3(128, 0, 0),
		&"foot_l": Vector3(0.18, 1.39, -0.54), &"foot_r": Vector3(-0.18, 1.38, -0.55),
		&"hand_l": Vector3(0.23, 0, 0.67), &"hand_r": Vector3(-0.26, 0, 0.78), &"bend": Vector3(13, 0, 0)}, &"rise")
	a.track.move(0.99, 1.17, {&"hips_r": Vector3(14, 0, 0), &"bend": Vector3(2, 0, 0), &"hips": Vector3(0, 0.99, 0.1)})
	v.track.move(0.95, 1.19, {&"root": Vector3(0, 0, 0.02), &"hips": Vector3(0, 1.35, 0), &"hips_r": Vector3(113, 0, 0),
		&"foot_l": Vector3(0.19, 1.8, -0.78), &"foot_r": Vector3(-0.19, 1.79, -0.77),
		&"hand_l": Vector3(0.46, 0.66, 0.42), &"hand_r": Vector3(-0.37, 0.72, 0.61)}, &"out")
	a.track.move(1.17, 1.52, {&"hips": Vector3(0, 0.69, 0.09), &"hips_r": Vector3(28, 0, 0), &"bend": Vector3(18, 0, 0)}, &"fall")
	v.track.move(1.19, 1.52, ExecKit.on_face({&"root": Vector3(0, 0, 0.24), &"foot_l": Vector3(0.15, 0.31, -0.92),
		&"foot_r": Vector3(-0.18, 0.3, -0.91), &"bend": Vector3(1, 0, 0)}), &"fall")
	a.track.move(1.49, 1.63, {&"hand_l": Vector3(0.4, 0.18, 0.58), &"hand_r": Vector3(-0.4, 0.18, 0.58),
		&"fist_l": 0.07, &"fist_r": 0.07, &"look": null})
	a.track.move(1.63, 2.14, CinePose.stand({&"head_r": Vector3(23, 0, 0)}))
	ExecKit.grab(c, 0.49, &"foot.L")
	s.at(0.73, func() -> void: s.sound(&"clinch_heave", a.point(&"chest")))
	ExecKit.crush(c, 1.52, Vector3(0.4, 0.13, 1), false)
	ExecKit.thud(c, 1.52)
	s.at(1.54, func() -> void: s.drop(v, s.dir(Vector3(-0.21, 0.26, 1)) * 1.6))
	s.cam.shot(0, Vector3(1.87, 0.48, 1.17), Vector3(0, 0.73, -0.58), 55)
	s.cam.shot(0.58, Vector3(2.01, 0.54, 0.27), Vector3(0, 0.69, -0.51), 56)
	s.cam.shot(1.18, Vector3(2.71, 0.65, -0.21), Vector3(0, 1.07, -0.29), 59, -4)
	s.cam.shot(1.6, Vector3(1.86, 0.34, 0.62), Vector3(0, 0.46, -0.06), 55)
	s.cam.shot(2.17, Vector3(2.31, 0.81, 1.39), Vector3(0, 0.84, -0.17), 53)
