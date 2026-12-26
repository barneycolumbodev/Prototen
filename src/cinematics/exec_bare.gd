class_name ExecBare
extends RefCounted
## Executions with nothing but his hands and boots (docs/design.md §5.10).
## They fit anyone, so there's always one.

static func moves() -> Array[ExecMove]:
	var b: ExecMove.Pillar = ExecMove.Pillar.BARE
	return [
		ExecMove.make(&"neck_snap", b, _behind, _neck_snap, 2.0),
		ExecMove.make(&"knee_skull", b, _knees, _knee_skull),
		ExecMove.make(&"fist_cave", b, _knees, _fist_cave),
		ExecMove.make(&"prone_stomp", b, _prone, _prone_stomp),
	]


static func _knees(c: ExecContext) -> bool:
	return not c.prone and c.approach != ExecContext.Approach.REAR


static func _behind(c: ExecContext) -> bool:
	return c.behind and not c.prone


static func _prone(c: ExecContext) -> bool:
	return c.prone


## The left cups the jaw from the side. The right holds the crown down.
## Turn the shoulders with the snap so neither forearm crosses his face.
static func _neck_snap(c: ExecContext) -> void:
	var s: CineStage = c.stage
	var a: Puppet = c.a
	var v: Puppet = c.v
	var jaw: CineRef = v.ref(&"head", Vector3(0.085, 0.004, 0.077))
	var crown: CineRef = v.ref(&"head", Vector3(-0.043, 0.202, 0.027))
	s.length = 1.86
	a.stow()
	a.track.key(0.0, CinePose.fight({&"root": Vector3(0.0, 0.0, -1.18), &"look": v.ref(&"head")}))
	a.track.move(0.0, 0.38, {&"root": Vector3(0.0, 0.0, -0.5), &"hips": Vector3(0.04, 0.83, -0.03), &"hips_r": Vector3(6, -8, 0), &"bend": Vector3(13, -9, -6)})
	a.track.step(0.0, 0.25, &"foot_l", Vector3(0.31, 0, 0.36))
	a.track.step(0.19, 0.42, &"foot_r", Vector3(-0.24, 0, -0.33))
	a.track.move(0.04, 0.27, {&"hand_l": Vector3(0.29, 1.26, 0.49), &"hand_r": Vector3(-0.2, 1.53, 0.37),
		&"palm_l": [Vector3(-1, 0.4, -0.3), Vector3(-0.35, 0, 1)], &"palm_r": [Vector3(0.4, -1, 0), Vector3(0.32, 0, 1)],
		&"elbow_l": Vector3(1, -0.4, 0), &"elbow_r": Vector3(-1, 0.22, 0), &"fist_l": 0.08, &"fist_r": 0.08})
	a.track.move(0.27, 0.42, {&"hand_l": jaw, &"hand_r": crown, &"fist_l": 0.55, &"fist_r": 0.44}, &"out")
	a.track.move(0.42, 0.68, {&"bend": Vector3(8, -10, -8), &"hips": Vector3(0.025, 0.91, -0.02)}, &"out")
	a.track.move(0.69, 0.82, {&"hips_r": Vector3(3, 9, 0), &"bend": Vector3(13, 18, 3),
		&"palm_l": [Vector3(-1, 0.3, 0.5), Vector3(0.3, 0, 1)], &"palm_r": [Vector3(0.15, -1, 0.1), Vector3(0.45, 0, 1)]}, &"in")
	a.track.move(0.97, 1.16, {&"hand_l": Vector3(0.38, 1.04, 0.23), &"hand_r": Vector3(-0.32, 1.36, 0.49),
		&"elbow_l": null, &"elbow_r": null, &"palm_l": null, &"palm_r": null, &"fist_l": 0.12, &"fist_r": 0.14, &"bend": Vector3(12, 5, 0)}, &"out")
	a.track.move(1.16, 1.65, {&"hand_l": Vector3(0.29, 0.93, 0.15), &"hand_r": Vector3(-0.29, 0.91, 0.17),
		&"hips": Vector3(0, 0.94, 0), &"hips_r": Vector3.ZERO, &"bend": Vector3(4, -5, 0), &"look": null})

	v.track.key(0.0, CinePose.kneel())
	v.track.move(0.13, 0.36, {&"hand_l": Vector3(0.32, 0.93, 0.25), &"hand_r": Vector3(-0.32, 0.95, 0.18), &"elbow_l": null, &"elbow_r": null})
	v.track.move(0.4, 0.65, {&"hips": Vector3(0, 0.54, -0.02), &"bend": Vector3(-4, -5, 0), &"head_r": Vector3(-9, -13, 2),
		&"neck_r": Vector3(-4, 0, 0), &"hand_l": Vector3(0.25, 1.18, 0.09), &"hand_r": Vector3(-0.26, 1.13, 0.08),
		&"elbow_l": Vector3(1, -1, 0.5), &"elbow_r": Vector3(-1, -1, 0.5), &"fist_l": 0.68, &"fist_r": 0.6, &"tremble": 1.4}, &"out")
	v.track.move(0.715, 0.82, {&"bend": Vector3(-4, 28, -3), &"hips_r": Vector3(1, 8, 0), &"neck_r": Vector3(-2, 17, -3), &"head_r": Vector3(-5, 31, -10), &"tremble": 0.0}, &"in")
	v.track.move(0.84, 1.13, {&"hips": Vector3(0.02, 0.45, 0), &"head_r": Vector3(10, 27, -13), &"neck_r": Vector3(3, 13, -5),
		&"hand_l": Vector3(0.33, 0.47, 0.11), &"hand_r": Vector3(-0.27, 0.49, 0.18), &"fist_l": 0.1, &"fist_r": 0.1}, &"in")
	s.at(0.4, func() -> void:
		s.sound(&"exec_grab", v.point(&"head"))
		v.enemy.vocal(&"enemy_pain"))
	s.contact(0.82, func() -> void:
		s.sound(&"clinch_crunch", v.point(&"neck"), 4.0)
		s.kill(v, &"head", s.dir(Vector3.RIGHT), DamageInfo.Type.BLUNT)
		s.punch(0.095, 0.54, Vector3(0.85, 1.0, 0.12)))
	s.slow(0.82, 0.46, 0.32)
	s.at(1.12, func() -> void:
		s.drop(v, s.dir(Vector3(0.6, -0.25, 1)) * 0.84, s.dir(Vector3(1, 0.3, -0.55)) * 1.6))
	s.cam.lead = 1.0
	s.cam.shot(0, Vector3(-1.22, 1.48, 1.14), Vector3(0, 1.32, -0.45), 49)
	s.cam.shot(0.44, Vector3(-0.55, 1.32, 1.31), Vector3(0, 1.39, -0.21), 42)
	s.cam.shot(0.78, Vector3(0.08, 1.28, 1.15), Vector3(0, 1.41, -0.12), 39, -2)
	s.cam.shot(1.07, Vector3(0.57, 1.3, 1.12), Vector3(0.03, 1.38, -0.1), 41, 1)
	s.cam.shot(1.8, Vector3(1.55, 1.06, 1.52), Vector3(0.06, 0.95, -0.03), 50)


## Both hands behind his head, and a knee. And again.
static func _knee_skull(c: ExecContext) -> void:
	var s: CineStage = c.stage
	var a: Puppet = c.a
	var v: Puppet = c.v
	s.length = 2.5
	a.stow()
	ExecKit.close_in(c, CinePose.stand({&"look": v.ref(&"head")}), -0.62, 0.36)
	a.track.move(0.06, 0.38, {&"hand_l": v.ref(&"head", Vector3(-0.09, 0.12, -0.05)), &"hand_r": v.ref(&"head", Vector3(0.09, 0.12, -0.05)), &"fist_l": 0.5, &"fist_r": 0.5, &"bend": Vector3(16.0, 0.0, 0.0), &"hips": Vector3(0.0, 0.94, 0.0)}, &"hit")
	for at: float in [0.66, 1.16]:
		var hard: bool = at > 1.0
		a.track.move(at - 0.26, at - 0.1, {&"foot_r": Vector3(-0.12, 0.22, -0.5), &"toe_r": Vector3(40.0, 0.0, 0.0), &"hips": Vector3(0.0, 0.95, -0.1), &"bend": Vector3(20.0, 0.0, 0.0)}, &"out")
		a.track.move(at - 0.1, at, {&"foot_r": Vector3(-0.05, 0.72, 0.02), &"toe_r": Vector3(50.0, 0.0, 0.0), &"hips": Vector3(0.0, 0.98, 0.08), &"bend": Vector3(26.0, 0.0, 0.0), &"hips_r": Vector3(-14.0, 0.0, 0.0)}, &"in")
		a.track.move(at + 0.04, at + 0.2, {&"foot_r": Vector3(-0.15, 0.0, -0.26), &"toe_r": Vector3(0.0, -14.0, 0.0), &"hips": Vector3(0.0, 0.94, 0.0), &"hips_r": Vector3.ZERO, &"bend": Vector3(12.0, 0.0, 0.0)})
		v.track.move(at - 0.24, at - 0.02, {&"bend": Vector3(26.0, 0.0, 0.0), &"neck_r": Vector3(14.0, 0.0, 0.0), &"head_r": Vector3(18.0, 0.0, 0.0), &"hips": Vector3(0.0, 0.5, 0.0)}, &"in")
		v.track.move(at, at + 0.12, {&"bend": Vector3(-10.0, 0.0, 0.0), &"neck_r": Vector3(-14.0, 0.0, 0.0), &"head_r": Vector3(-24.0, 0.0, 0.0)}, &"out")
		s.at(at, func() -> void:
			s.sound(&"clinch_knee", v.point(&"head"), 2.0)
			s.sound(&"exec_skull", v.point(&"head"), 1.0 if hard else -4.0)
			Gore.spray(v.point(&"head", Vector3(0.0, 0.04, 0.12)), s.dir(Vector3(0.3, 0.9, -0.5)), 1.4 if hard else 0.9, 34 if hard else 18)
			v.enemy.body.set_bloodied(0.55 if hard else 0.3)
			if hard:
				s.behead(v, s.dir(Vector3(0.0, 0.8, 0.6)) * 3.5, true, DamageInfo.Type.BLUNT)
				ExecKit.neck_fountain(c, 1.0, 1.5)
			else:
				v.enemy.vocal(&"enemy_pain")
			s.punch(0.14 if hard else 0.07, 1.1 if hard else 0.6, Vector3(1.0, 1.0, 0.2)))
	a.track.move(1.2, 1.5, {&"hand_l": Vector3(0.36, 1.06, 0.36), &"hand_r": Vector3(-0.36, 1.06, 0.36), &"fist_l": 0.1, &"fist_r": 0.1}, &"out")
	v.track.key(0.0, CinePose.kneel({&"yaw": 180.0}))
	v.track.move(0.38, 0.55, {&"hand_l": Vector3(0.24, 0.9, 0.36), &"hand_r": Vector3(-0.24, 0.9, 0.36), &"elbow_l": null, &"elbow_r": null, &"fist_l": 0.0, &"fist_r": 0.0}, &"out")
	v.track.move(1.2, 1.4, {&"hand_l": Vector3(0.36, 0.5, 0.0), &"hand_r": Vector3(-0.36, 0.5, 0.0)})
	s.at(0.38, func() -> void: s.sound(&"exec_grab", v.point(&"head")))
	s.slow(1.17, 0.3, 0.45)
	s.at(1.5, func() -> void: s.drop(v, s.dir(Vector3.BACK) * 1.5, s.dir(Vector3.RIGHT) * -2.0))
	s.cam.shot(0, Vector3(1.5, 1.0, -0.5), Vector3(0.0, 1.1, -0.3), 52.0)
	s.cam.shot(1.12, Vector3(1.15, 0.95, -0.2), Vector3(0.0, 1.12, -0.25), 48.0)
	s.cam.shot(2.2, Vector3(1.6, 0.8, 0.1), Vector3(0.0, 0.9, -0.1), 54.0)


## Held up by the collar. Three of the prosthetic fist; the third goes in.
static func _fist_cave(c: ExecContext) -> void:
	var s: CineStage = c.stage
	var a: Puppet = c.a
	var v: Puppet = c.v
	s.length = 2.7
	a.stow()
	ExecKit.close_in(c, CinePose.fight({&"look": v.ref(&"head"), &"fist_r": 1.0}), -0.62, 0.36)
	a.track.move(0.06, 0.36, {&"hand_l": v.ref(&"chest", Vector3(0.05, 0.22, 0.07)), &"fist_l": 0.95, &"bend": Vector3(12.0, 0.0, 0.0), &"hips": Vector3(0.0, 0.92, 0.0)}, &"hit")
	var back: Dictionary = {&"hand_r": Vector3(-0.36, 1.42, -0.12), &"palm_r": [Vector3(0.0, -1.0, 0.0), Vector3(0.1, 0.1, 1.0)], &"elbow_r": Vector3(-1.0, 0.0, -0.8), &"chest_r": Vector3(-4.0, -38.0, 0.0)}
	var times: Array[float] = [0.62, 0.98, 1.44]
	for i: int in 3:
		var at: float = times[i]
		var hard: bool = i == 2
		a.track.move(at - (0.36 if hard else 0.24), at - 0.1, back, &"io")
		a.track.move(at - 0.08, at, {&"hand_r": v.ref(&"head", Vector3(0.0, 0.07, 0.09 if not hard else 0.02)), &"palm_r": [Vector3(0.2, -1.0, 0.0), Vector3(0.1, -0.35, 1.0)], &"chest_r": Vector3(10.0, 26.0, 0.0), &"elbow_r": Vector3(-1.0, 0.1, 0.0)}, &"in")
		var way: float = -1.0 if i == 0 else (1.0 if i == 1 else 0.0)
		v.track.move(at, at + 0.09, {&"head_r": Vector3(-16.0, 34.0 * way, 14.0 * way), &"neck_r": Vector3(-10.0, 12.0 * way, 0.0), &"bend": Vector3(-6.0, 14.0 * way, 0.0)}, &"out")
		if not hard:
			v.track.move(at + 0.12, at + 0.3, {&"head_r": Vector3(6.0, 8.0 * way, 4.0), &"neck_r": Vector3.ZERO, &"bend": Vector3(4.0, 0.0, 0.0)})
		s.at(at, func() -> void:
			s.sound(&"exec_punch", v.point(&"head"), 2.0)
			Gore.spray(v.point(&"head", Vector3(0.0, 0.05, 0.12)), s.dir(Vector3(way * 0.9, 0.4, -0.3 if hard else 0.5)), 0.7 + 0.35 * i, 14 + 10 * i)
			v.enemy.body.set_bloodied(0.2 * (i + 1))
			if hard:
				s.sound(&"exec_skull", v.point(&"head"), 3.0)
				s.kill(v, &"head", s.dir(Vector3.BACK) * 2.0, DamageInfo.Type.BLUNT)
				s.wound(v, &"head", v.point(&"head", Vector3(0.0, 0.07, 0.1)), s.dir(Vector3(0.0, 0.5, -1.0)), 0.1, 1.5)
				s.open_wound(v, &"head", Vector3(0.0, 0.06, 0.1), Vector3(0.0, 0.2, 1.0), 0.9, 1.4)
			else:
				v.hit(s.dir(Vector3(way, 0.0, 0.6)), 0.8)
				v.enemy.vocal(&"enemy_pain")
			s.punch(0.15 if hard else 0.05, 1.1 if hard else 0.45, Vector3(1.0, 1.0, 0.2) if hard else Vector3(0.5, 0.8, 0.12)))
	# Out of what's left of it, and off the hand.
	a.track.move(1.86, 2.0, {&"hand_r": Vector3(-0.3, 1.15, 0.1), &"palm_r": null, &"chest_r": Vector3.ZERO, &"elbow_r": null, &"hand_l": Vector3(0.32, 1.05, 0.4), &"fist_l": 0.1}, &"out")
	a.track.move(2.1, 2.3, {&"hand_r": Vector3(-0.36, 0.84, 0.2), &"fist_r": 0.1}, &"hit")
	v.track.key(0.0, CinePose.kneel({&"yaw": 180.0}))
	v.track.move(0.36, 0.55, {&"hips": Vector3(0.0, 0.6, 0.04), &"hand_l": a.ref(&"forearm.L"), &"hand_r": Vector3(-0.32, 0.85, 0.2), &"elbow_l": null, &"elbow_r": null, &"fist_l": 0.7}, &"out")
	v.track.move(1.46, 1.7, {&"hand_l": Vector3(0.34, 0.6, 0.1), &"hand_r": Vector3(-0.34, 0.55, 0.05), &"fist_l": 0.1, &"tremble": 7.0}, &"in")
	v.track.move(1.7, 1.86, {&"tremble": 0.0})
	s.at(0.36, func() -> void: s.sound(&"clinch_grab", v.point(&"chest")))
	s.slow(1.45, 0.25, 0.55)
	s.at(1.9, func() -> void:
		s.sound(&"exec_flick", v.point(&"head"))
		Gore.spray(v.point(&"head", Vector3(0.0, 0.05, 0.1)), s.dir(Vector3(0.1, 0.4, -1.0)), 1.0, 20)
		s.drop(v, s.dir(Vector3.BACK) * 1.0, s.dir(Vector3.RIGHT) * -1.4))
	s.cam.shot(0, Vector3(-1.45, 1.25, -0.6), Vector3(0.0, 1.2, -0.2), 50.0)
	s.cam.shot(1.3, Vector3(-1.15, 1.15, -0.15), Vector3(0.0, 1.22, -0.2), 48.0)
	s.cam.shot(1.8, Vector3(-0.95, 1.1, 0.0), Vector3(0.0, 1.22, -0.2), 44.0)
	s.cam.shot(2.5, Vector3(-1.5, 0.95, 0.1), Vector3(0.0, 0.95, -0.1), 54.0)


## Go round his legs. The left boot takes the weight while the heel
## drops straight onto the temple, then follows it down to the floor.
static func _prone_stomp(c: ExecContext) -> void:
	var s: CineStage = c.stage
	var a: Puppet = c.a
	var v: Puppet = c.v
	s.length = 1.94
	a.stow()
	a.track.key(0.0, CinePose.fight({&"root": Vector3(0.33, 0, -1.26), &"look": v.ref(&"head"),
		&"hand_l": Vector3(0.29, 1.02, 0.18), &"hand_r": Vector3(-0.29, 1.05, 0.24)}))
	a.track.walk(0.0, 0.62, Vector3(0.48, 0, 0.21), -15.0, 0.55, 0.89)
	a.track.move(0.34, 0.62, {&"hand_r": Vector3(-0.31, 1.26, 0.34), &"hand_l": Vector3(0.31, 0.95, -0.09), &"fist_r": 0.83})
	a.track.move(0.62, 0.85, {&"foot_r": Vector3(-0.21, 0.73, 0.43), &"toe_r": Vector3(-12, -2, 0),
		&"hips": Vector3(0.04, 0.98, 0.09), &"hips_r": Vector3(-5, 4, 0), &"bend": Vector3(13, 5, -5),
		&"hand_l": Vector3(0.32, 1.32, 0.34), &"hand_r": Vector3(-0.39, 1.12, -0.1), &"fist_l": 0.84}, &"out")
	a.track.move(0.86, 1.0, {&"foot_r": v.ref(&"head", Vector3(-0.104, 0.085, 0.008)), &"toe_r": Vector3(0, -5, 0),
		&"hips": Vector3(-0.09, 0.82, 0.16), &"hips_r": Vector3(9, 3, 5), &"bend": Vector3(17, 9, 4),
		&"hand_l": Vector3(0.4, 1.07, 0.15), &"hand_r": Vector3(-0.26, 0.97, 0.48)}, &"in")
	a.track.move(1.0, 1.085, {&"foot_r": Vector3(-0.34, 0.01, 0.4), &"hips": Vector3(-0.13, 0.77, 0.19),
		&"bend": Vector3(21, 13, 5), &"hand_r": Vector3(-0.22, 0.86, 0.52)}, &"out")
	a.track.step(1.31, 1.63, &"foot_r", Vector3(-0.22, 0, 0.14), 0.21)
	a.track.move(1.28, 1.74, {&"hips": Vector3(0, 0.94, 0.07), &"hips_r": Vector3.ZERO, &"bend": Vector3(6, -10, 0),
		&"hand_l": Vector3(0.28, 0.92, 0.15), &"hand_r": Vector3(-0.28, 0.92, 0.12), &"fist_r": 0.25, &"fist_l": 0.25})
	v.track.key(0.0, ExecKit.on_face({&"root": Vector3(0, 0, -0.35), &"neck_r": Vector3(-10, -15, 0), &"head_r": Vector3(-8, -36, 0)}))
	v.track.move(0.03, 0.53, {&"root": Vector3(0, 0, -0.19), &"hand_l": Vector3(0.23, 0.06, 0.72),
		&"foot_r": Vector3(-0.27, 0.02, -0.66), &"hand_r": Vector3(-0.3, 0.06, 0.82), &"bend": Vector3(-11, 4, 0)})
	v.track.move(0.54, 0.89, {&"root": Vector3(0, 0, -0.11), &"hips_r": Vector3(90, 0, 0), &"hand_l": Vector3(0.22, 0.05, 0.45),
		&"foot_r": Vector3(-0.21, 0.02, -0.94), &"bend": Vector3(-1, 0, 0), &"neck_r": Vector3(-3, -25, 0), &"head_r": Vector3(-2, -51, 0)})
	v.track.move(1.0, 1.09, {&"bend": Vector3(5, 0, 0), &"hand_r": Vector3(-0.46, 0.16, 0.74), &"foot_l": Vector3(0.27, 0.18, -0.8)}, &"out")
	s.at(0.59, func() -> void: s.sound(&"hk12_step", a.point(&"foot.L"), -6.0))
	s.contact(1.0, func() -> void:
		var floor_mark: Vector3 = v.point(&"head", Vector3(0, 0.09, 0))
		floor_mark.y = s.floor_under(floor_mark) + 0.01
		s.sound(&"exec_skull", v.point(&"head"), 4.0)
		s.sound(&"dropkick_hit", v.point(&"head"), -1.0)
		s.behead(v, s.dir(Vector3(-0.5, 0.3, 0.6)) * 2.9, true, DamageInfo.Type.BLUNT)
		if floor_mark.is_finite():
			Gore.splat(floor_mark, Vector3.UP, 1.0, s.dir(Vector3.BACK))
		s.punch(0.082, 0.81, Vector3(1, 1, 0.2))
		ExecKit.neck_fountain(c, 0.8, 0.9))
	s.slow(1.0, 0.44, 0.32)
	s.at(1.12, func() -> void: s.drop(v))
	s.cam.lead = 1.0
	s.tight = true
	s.cam.shot(0, Vector3(-1.65, 0.56, 1.12), Vector3(0.12, 0.79, -0.25), 59)
	s.cam.shot(0.57, Vector3(-1.56, 0.42, 1.27), Vector3(0.12, 0.81, 0.28), 58, 2)
	s.cam.shot(0.86, Vector3(-1.14, 0.3, 1.3), Vector3(0.04, 0.53, 0.47), 55)
	s.cam.shot(1.1, Vector3(-0.88, 0.19, 1.25), Vector3(0, 0.28, 0.54), 45, -2)
	s.cam.shot(1.9, Vector3(-1.85, 0.67, 1.28), Vector3(0.25, 0.85, 0.28), 56)
