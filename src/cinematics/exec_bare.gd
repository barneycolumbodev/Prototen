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
	return not c.prone


static func _behind(c: ExecContext) -> bool:
	return c.behind and not c.prone


static func _prone(c: ExecContext) -> bool:
	return c.prone


## Chin and crown, and a quarter turn too far.
static func _neck_snap(c: ExecContext) -> void:
	var s: CineStage = c.stage
	var a: Puppet = c.a
	var v: Puppet = c.v
	s.length = 2.1
	a.stow()
	ExecKit.close_in(c, CinePose.stand({&"look": v.ref(&"head")}), -0.36, 0.4, 0.0, -1.0)
	a.track.move(0.06, 0.42, {&"hand_l": v.ref(&"head", Vector3(-0.03, 0.02, 0.11)), &"hand_r": v.ref(&"head", Vector3(-0.03, 0.19, -0.05)), &"fist_l": 0.5, &"fist_r": 0.5,
		&"elbow_l": Vector3(1.0, 0.1, 0.0), &"elbow_r": Vector3(-1.0, 0.3, 0.0), &"bend": Vector3(20.0, 0.0, 0.0), &"hips": Vector3(0.0, 0.92, -0.08), &"hips_r": Vector3(6.0, 0.0, 0.0)}, &"hit")
	a.track.move(0.5, 0.8, {&"bend": Vector3(20.0, -14.0, 0.0)}, &"io")
	a.track.move(0.86, 0.95, {&"bend": Vector3(16.0, 22.0, 0.0)}, &"in")
	a.track.move(1.2, 1.5, {&"hand_l": Vector3(0.34, 1.0, 0.36), &"hand_r": Vector3(-0.34, 1.0, 0.36), &"fist_l": 0.1, &"fist_r": 0.1, &"elbow_l": null, &"elbow_r": null, &"bend": Vector3(6.0, 0.0, 0.0), &"hips_r": Vector3.ZERO}, &"out")
	v.track.key(0.0, CinePose.kneel())
	v.track.move(0.42, 0.62, {&"hand_l": a.ref(&"forearm.L"), &"hand_r": a.ref(&"forearm.R"), &"elbow_l": null, &"elbow_r": null, &"fist_l": 0.8, &"fist_r": 0.8, &"bend": Vector3(-8.0, 0.0, 0.0), &"tremble": 3.0}, &"out")
	v.track.move(0.5, 0.8, {&"head_r": Vector3(-6.0, -30.0, 0.0), &"neck_r": Vector3(0.0, -14.0, 0.0)}, &"io")
	v.track.move(0.86, 0.95, {&"head_r": Vector3(-14.0, 78.0, 16.0), &"neck_r": Vector3(-6.0, 34.0, 10.0), &"tremble": 0.0}, &"in")
	v.track.move(0.96, 1.2, {&"hand_l": Vector3(0.28, 0.5, 0.05), &"hand_r": Vector3(-0.28, 0.5, 0.05), &"fist_l": 0.1, &"fist_r": 0.1}, &"in")
	s.at(0.42, func() -> void:
		s.sound(&"exec_grab", v.point(&"head"))
		v.enemy.vocal(&"enemy_pain"))
	s.at(0.94, func() -> void:
		s.sound(&"clinch_crunch", v.point(&"neck"), 4.0)
		s.kill(v, &"head", s.dir(Vector3.RIGHT), DamageInfo.Type.BLUNT)
		s.punch(0.14, 0.7, Vector3(0.9, 1.0, 0.12)))
	s.slow(0.95, 0.35, 0.4)
	s.at(1.3, func() -> void: s.drop(v, s.dir(Vector3(0.3, 0.0, 1.0)) * 0.7, s.dir(Vector3.RIGHT) * 1.2))
	s.cam.shot(0.4, Vector3(-0.9, 1.15, 1.15), Vector3(0.0, 1.3, -0.1), 48.0, &"out")
	s.cam.shot(0.9, Vector3(-0.65, 1.1, 0.95), Vector3(0.0, 1.32, -0.08), 44.0)
	s.cam.shot(1.9, Vector3(-1.1, 0.9, 1.4), Vector3(0.0, 1.0, -0.1), 52.0, &"out")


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
	s.cam.shot(0.36, Vector3(1.5, 1.0, -0.5), Vector3(0.0, 1.1, -0.3), 52.0, &"out")
	s.cam.shot(1.12, Vector3(1.15, 0.95, -0.2), Vector3(0.0, 1.12, -0.25), 48.0)
	s.cam.shot(2.2, Vector3(1.6, 0.8, 0.1), Vector3(0.0, 0.9, -0.1), 54.0, &"out")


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
	s.cam.shot(0.34, Vector3(-1.45, 1.25, -0.6), Vector3(0.0, 1.2, -0.2), 50.0, &"out")
	s.cam.shot(1.3, Vector3(-1.15, 1.15, -0.15), Vector3(0.0, 1.22, -0.2), 48.0)
	s.cam.shot(1.8, Vector3(-0.95, 1.1, 0.0), Vector3(0.0, 1.22, -0.2), 44.0)
	s.cam.shot(2.5, Vector3(-1.5, 0.95, 0.1), Vector3(0.0, 0.95, -0.1), 54.0, &"out")


## The heel, once, from as high as it goes.
static func _prone_stomp(c: ExecContext) -> void:
	var s: CineStage = c.stage
	var a: Puppet = c.a
	var v: Puppet = c.v
	s.length = 2.2
	a.track.key(0.0, CinePose.stand({&"root": Vector3(-0.15, 0.0, -1.2), &"look": v.ref(&"head"), &"support": 0.0}))
	a.track.walk(0.0, 0.55, Vector3(-0.2, 0.0, 0.28), 0.0, 0.75, 0.96)
	a.track.move(0.45, 0.6, {&"yaw": -18.0})
	a.track.move(0.56, 0.84, {&"foot_r": Vector3(-0.06, 0.66, 0.34), &"toe_r": Vector3(-18.0, 0.0, 0.0), &"hips": Vector3(0.02, 1.0, -0.06), &"bend": Vector3(6.0, 0.0, 0.0), &"hand_l": Vector3(0.44, 1.05, 0.12), &"hand_r": Vector3(-0.4, 1.0, 0.0)}, &"io")
	a.track.move(0.88, 0.97, {&"foot_r": v.ref(&"head", Vector3(0.0, 0.1, -0.02)), &"toe_r": Vector3(4.0, 0.0, 0.0), &"hips": Vector3(0.0, 0.87, 0.1), &"bend": Vector3(20.0, 0.0, 0.0)}, &"in")
	a.track.move(0.97, 1.03, {&"foot_r": Vector3(-0.06, 0.03, 0.42)}, &"out")
	a.track.move(1.4, 1.62, {&"foot_r": Vector3(-0.2, 0.0, 0.0), &"toe_r": Vector3(0.0, -12.0, 0.0), &"hips": Vector3(0.0, 0.96, 0.0), &"bend": Vector3(4.0, 0.0, 0.0), &"hand_l": Vector3(0.3, 0.88, 0.1), &"hand_r": Vector3(-0.3, 0.88, 0.1)})
	v.track.key(0.0, ExecKit.on_face({&"root": Vector3(0.0, 0.0, -0.35)}))
	v.track.move(0.05, 0.5, {&"root": Vector3(0.0, 0.0, -0.2), &"hand_l": Vector3(0.24, 0.05, 0.84), &"foot_r": Vector3(-0.26, 0.02, -0.64), &"bend": Vector3(-12.0, 8.0, 0.0)})
	v.track.move(0.5, 0.8, {&"root": Vector3(0.0, 0.0, -0.1), &"hand_l": Vector3(0.26, 0.05, 0.66), &"foot_r": Vector3(-0.2, 0.02, -0.92), &"bend": Vector3(-6.0, 0.0, 0.0), &"head_r": Vector3(-4.0, 60.0, 0.0)})
	s.at(0.96, func() -> void:
		s.sound(&"exec_skull", v.point(&"head"), 4.0)
		s.sound(&"hk12_step", v.point(&"head"), -4.0)
		s.behead(v, s.dir(Vector3(0.0, 0.6, 0.8)) * 3.0, true, DamageInfo.Type.BLUNT)
		Gore.splat(s.world(Vector3(0.0, 0.01, 0.6)), Vector3.UP, 1.0, s.dir(Vector3.BACK))
		s.punch(0.15, 1.3, Vector3(1.0, 1.0, 0.24))
		ExecKit.neck_fountain(c, 0.8, 1.2))
	s.slow(0.97, 0.3, 0.45)
	s.at(1.25, func() -> void: s.drop(v))
	s.cam.shot(0.4, Vector3(1.1, 0.4, 1.7), Vector3(-0.1, 0.85, 0.1), 56.0, &"out")
	s.cam.shot(0.95, Vector3(0.85, 0.25, 1.5), Vector3(-0.1, 0.72, 0.15), 58.0)
	s.cam.shot(2.0, Vector3(1.3, 0.75, 1.6), Vector3(-0.1, 0.8, 0.1), 54.0, &"out")
