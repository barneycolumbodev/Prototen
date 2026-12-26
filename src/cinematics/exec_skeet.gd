class_name ExecSkeet
extends RefCounted
## The two shotgun launches. The mesh throws him away from the operative.
## Switchback exchanges places at the apex, reversing the line of fire.


## Shoulder into the punch, reel him in under the chin, then throw over
## the opened hand. The right hand goes for the shotgun during the throw.
static func mesh(c: ExecContext) -> void:
	var a: Puppet = c.a
	var v: Puppet = c.v
	var s: CineStage = c.stage
	var collar: CineRef = v.ref(&"chest", Vector3(0, 0.14, 0.135))
	var centre: CineRef = v.ref(&"chest", Vector3(0, 0.064, 0.016))
	s.length = 2.45
	ExecKit.close_in(c, CinePose.fight({&"sling": 1.0, &"look": collar, &"fist_l": 1.0, &"fist_r": 0.35,
		&"hand_l": Vector3(0.39, 1.16, 0.12), &"hand_r": Vector3(-0.24, 1.35, 0.33)}), -1.21, 0.34, 0.0, -1.54)
	a.track.move(0.02, 0.23, {&"hips": Vector3(0, 0.82, -0.04), &"bend": Vector3(7, 26, 0),
		&"hand_l": Vector3(0.38, 1.06, -0.04), &"hand_r": Vector3(-0.18, 1.31, 0.42)})
	a.track.move(0.23, 0.36, {&"hips": Vector3(0, 0.86, 0.11), &"bend": Vector3(16, -21, 1), &"hand_l": Vector3(0.075, 1.05, 0.84),
		&"palm_l": [Vector3.DOWN, Vector3(0, -0.08, 1)], &"hand_r": Vector3(-0.32, 1.19, 0.07)}, &"in")
	a.track.move(0.42, 0.65, {&"hips": Vector3(0, 0.72, 0.06), &"hips_r": Vector3(6, 9, 0), &"bend": Vector3(23, 10, -7),
		&"hand_l": Vector3(0.36, 0.82, 0.4), &"palm_l": [Vector3.UP, Vector3(-0.2, 0.28, 1)],
		&"hand_r": Vector3(-0.38, 1.41, -0.17)}, &"io")
	a.track.move(0.65, 0.86, {&"hips": Vector3(0, 0.98, 0.08), &"hips_r": Vector3(-6, -12, 0), &"bend": Vector3(-8, -13, 4),
		&"hand_l": Vector3(0.12, 1.92, 0.62), &"fist_l": 0.09, &"hand_r": Vector3(-0.33, 1.57, -0.22), &"fist_r": 1.0}, &"in")
	a.track.move(0.78, 1.01, {&"sling": 0.0, &"hand_r": Vector3(-0.52, 1.46, 0.15),
		&"tool": CineTool.point(Vector3(-0.52, -0.53, 0.72)), &"look": centre})
	a.track.step(0.88, 1.18, &"foot_r", Vector3(-0.18, 0, -0.36), 0.09)
	a.track.move(0.89, 1.18, {&"hips": Vector3(0, 0.87, 0), &"hips_r": Vector3(-2, 5, 0), &"bend": Vector3(0, 3, 0),
		&"hand_l": Vector3(0.24, 1.52, 0.54), &"palm_l": null}, &"out")
	a.track.move(1.01, 1.26, {&"tool": CineTool.aim(centre), &"hand_r": Vector3(-0.17, 1.26, 0.29), &"support": 1.0, &"fist_l": 1.0}, &"out")
	a.track.move(1.4, 1.62, {&"tool": CineTool.point(Vector3(0.04, 0.68, 1)), &"hand_r": Vector3(-0.2, 1.29, 0.24)}, &"out")
	a.track.move(1.68, 2.36, {&"hips": Vector3(0, 0.94, 0), &"bend": Vector3(7, -6, 0), &"look": null,
		&"hand_r": Vector3(-0.22, 1.04, 0.2), &"tool": CineTool.point(Vector3(0.23, -0.52, 1))})

	v.track.key(0.0, CinePose.kneel({&"yaw": 180.0, &"root": Vector3.ZERO, &"ground": 1.0, &"altitude": 0.0}))
	v.track.move(0.14, 0.35, {&"hand_l": Vector3(0.27, 1.22, 0.28), &"hand_r": Vector3(-0.32, 1.03, 0.32), &"elbow_l": null, &"elbow_r": null})
	v.track.move(0.38, 0.5, {&"root": Vector3(0, 0, 0.22), &"bend": Vector3(-19, 7, 4), &"head_r": Vector3(-16, 8, 4),
		&"hand_l": Vector3(0.49, 1.17, -0.11), &"hand_r": Vector3(-0.54, 1.07, -0.09)}, &"out")
	v.track.move(0.51, 0.67, {&"root": Vector3(0, 0, -0.09), &"bend": Vector3(18, 6, 0), &"head_r": Vector3(18, 3, 4),
		&"hand_l": Vector3(0.14, 1.02, 0.22), &"hand_r": Vector3(-0.17, 0.97, 0.24), &"hips": Vector3(0, 0.58, 0.03)}, &"in")
	v.track.move(0.67, 0.82, {&"hips": Vector3(0, 0.94, 0), &"bend": Vector3(-12, 0, 0), &"head_r": Vector3(-17, 0, 0),
		&"foot_l": Vector3(0.2, 0.03, -0.29), &"foot_r": Vector3(-0.22, 0.07, -0.31), &"toe_l": Vector3(36, 9, 0), &"toe_r": Vector3(42, -6, 0)}, &"in")
	v.track.key(0.82, {&"ground": 0.0}, &"cut")
	ExecKit.launch(v, 0.82, 1.43)
	v.track.move(0.82, 1.49, {&"root": Vector3(0.04, 0, 1.08), &"flip": -43.0, &"yaw": 217.0}, &"lin")
	v.track.move(0.82, 1.33, {&"bend": Vector3(9, 3, -9), &"head_r": Vector3(14, 5, 8), &"hand_l": Vector3(0.59, 1.55, 0.08),
		&"hand_r": Vector3(-0.42, 0.98, 0.31), &"foot_l": Vector3(0.27, 0.42, -0.28), &"foot_r": Vector3(-0.2, 0.14, 0.24),
		&"toe_l": Vector3(46, 0, 0), &"toe_r": Vector3(5, -18, 0)}, &"out")
	ExecKit.mesh_grab(c, collar, 0.28, 0.38, 0.82)
	s.contact(0.38, func() -> void:
		s.sound(&"exec_punch", collar.world(s.xf), 2)
		v.enemy.vocal(&"enemy_pain")
		s.punch(0.046, 0.47))
	s.contact(0.82, func() -> void:
		s.cam.shake(0.46)
		c.player._rumble_pad(Vector3(0.5, 0.82, 0.13)))
	s.at(1.04, func() -> void: s.sound(&"exec_grab", a.point(&"hand.R"), -3.0))
	s.slow(1.23, 0.45, 0.42)
	s.contact(1.38, func() -> void:
		var dir: Vector3 = a.muzzle_dir()
		s.fire(a, 3.1)
		s.wound(v, &"chest", centre.world(s.xf), dir, 0.115, 1.7)
		s.kill(v, &"chest", dir * 9.0)
		s.cut_off(v, &"upper_arm_L", dir * 3.0 + s.xf.basis.x * -3.0)
		s.drop(v, s.xf.basis.z * 2.4 + Vector3.UP * 1.35, s.dir(Vector3(1, 0.2, -0.38)) * 5.8)
		s.punch(0.096, 0.91, Vector3(1, 1, 0.2)))
	s.slow(1.38, 0.33, 0.39)
	s.cam.lead = 1.0
	s.tight = true
	s.cam.shot(0, Vector3(1.97, 1.39, -0.14), Vector3(0, 1.17, -0.72), 46, 1)
	s.cam.shot(0.43, Vector3(1.72, 1.17, -0.59), Vector3(0, 1.15, -0.59), 48, -3)
	s.cam.shot(0.73, Vector3(1.95, 0.83, -1.12), Vector3(0, 1.16, -0.56), 52)
	s.cam.shot(1.21, Vector3(2.55, 0.87, -2.05), Vector3(0, 1.98, 0.07), 60, 3)
	s.cam.shot(1.54, Vector3(2.48, 1.02, -2.34), Vector3(0, 2.04, 0.31), 58, 1)
	s.cam.shot(1.94, Vector3(3.06, 1.1, -2.45), Vector3(0, 1.93, 0.72), 56)
	s.cam.shot(2.41, Vector3(3.4, 1.07, -2.46), Vector3(0, 0.95, 1.01), 51)


## Use the face as a springboard. Exchange at the top of the backflip.
static func switchback(c: ExecContext) -> void:
	var s: CineStage = c.stage
	var a: Puppet = c.a
	var v: Puppet = c.v
	s.length = 2.35
	a.track.key(0.0, CinePose.fight({&"root": Vector3(0, 0, -1.4), &"yaw": 0.0, &"ground": 1.0, &"sling": 1.0, &"fist_r": 0.42}))
	v.track.key(0.0, CinePose.kneel({&"yaw": 180.0, &"root": Vector3.ZERO, &"ground": 1.0, &"altitude": 0.0}))
	var face: CineRef = v.ref(&"head", Vector3(0, 0.083, 0.037))
	var up: Vector3 = Vector3(0, 0, -1.96)
	var down: Vector3 = Vector3(0, 0, 0.04)
	var snap: float = 1.01
	var lift: float = 0.5 * 9.81 * (snap - 0.46) * (snap - 0.46)
	# A running step into the kick. The boot's ball is 13 cm in front
	# of the sole key as the toes turn up.
	a.track.move(0.02, 0.34, {&"root": Vector3(0, 0, -0.89), &"hips": Vector3(0, 0.82, 0.05),
		&"bend": Vector3(13, 8, 0), &"hand_l": Vector3(0.38, 1.17, -0.09), &"hand_r": Vector3(-0.22, 1.37, 0.29)})
	a.track.step(0.0, 0.24, &"foot_l", Vector3(0.16, 0, 0.16))
	a.track.move(0.11, 0.32, {&"foot_r": Vector3(-0.18, 0.61, 0.21), &"toe_r": Vector3(-25, 2, 0)}, &"out")
	a.track.move(0.32, 0.44, {&"foot_r": v.ref(&"head", Vector3(0.02, 0.043, 0.24)), &"toe_r": Vector3(-84, 1, 0),
		&"hips_r": Vector3(-17, 8, 0), &"hips": Vector3(0, 1, 0.04), &"bend": Vector3(2, 7, 0),
		&"hand_l": Vector3(0.26, 1.6, 0.21), &"hand_r": Vector3(-0.29, 1.19, -0.12)}, &"in")
	v.track.move(0.19, 0.41, {&"bend": Vector3(1, 0, 0), &"head_r": Vector3(-11, 0, 0),
		&"hand_l": Vector3(0.31, 1.02, 0.27), &"hand_r": Vector3(-0.36, 0.89, 0.23), &"elbow_l": null, &"elbow_r": null})
	v.track.move(0.44, 0.6, {&"hips": Vector3(0, 0.48, -0.08), &"bend": Vector3(-24, 13, 4), &"head_r": Vector3(-29, 12, 6),
		&"hand_l": Vector3(0.46, 0.76, 0.1), &"hand_r": Vector3(-0.39, 0.96, -0.06)}, &"out")
	v.track.move(0.62, 0.95, {&"hips": Vector3(0, 0.42, -0.04), &"bend": Vector3(2, 8, 0), &"head_r": Vector3(-23, 10, -7),
		&"hand_l": Vector3(0.26, 0.93, 0.32), &"hand_r": Vector3(-0.19, 0.6, 0.18)})
	s.contact(0.44, func() -> void:
		s.sound(&"dropkick_hit", face.world(s.xf), 1)
		s.sound(&"clinch_crunch", face.world(s.xf), -3)
		v.enemy.vocal(&"enemy_pain")
		Gore.spray(face.world(s.xf), s.dir(Vector3(-0.34, 0.7, 1)), 0.69, 12)
		s.punch(0.062, 0.63))

	# Coil around the pelvis, clear the face, hit the left cuff in mid-air.
	a.track.key(0.46, {&"ground": 0.0, &"look": null}, &"cut")
	a.track.move(0.46, snap, {&"root": up}, &"lin")
	a.track.move(0.46, snap, {&"altitude": lift}, &"rise")
	a.track.move(0.46, 0.61, {&"flip": -72.0, &"hips_r": Vector3(-11, 0, 0), &"hips": Vector3(0, 0.93, 0),
		&"foot_r": Vector3(-0.16, 0.49, 0.43), &"foot_l": Vector3(0.15, 0.2, 0.04),
		&"toe_r": Vector3(-18, 0, 0), &"hand_l": Vector3(0.27, 1.76, -0.07), &"hand_r": Vector3(-0.34, 1.73, 0.05)}, &"lin")
	a.track.move(0.61, 0.88, {&"flip": -294.0}, &"lin")
	a.track.move(0.62, 0.77, {&"foot_l": Vector3(0.18, 0.58, 0.17), &"foot_r": Vector3(-0.18, 0.61, 0.25),
		&"toe_l": Vector3(26, 0, 0), &"toe_r": Vector3(18, 0, 0), &"bend": Vector3(31, 0, 0), &"head_r": Vector3(20, 0, 0),
		&"hand_l": Vector3(0.1, 1.19, 0.55), &"hand_r": Vector3(-0.26, 1.08, 0.52)}, &"out")
	a.track.move(0.83, 0.955, {&"hand_l": Vector3(-0.08, 1.24, 0.44), &"hand_r": Vector3(0.052, 1.29, 0.47),
		&"palm_l": [Vector3.DOWN, Vector3.LEFT], &"palm_r": [Vector3.DOWN, Vector3(1, -0.44, 0)],
		&"elbow_l": Vector3(1, -0.62, 0), &"elbow_r": Vector3(-1, -0.12, 0), &"fist_r": 0.16,
		&"bend": Vector3(17, 0, 0), &"foot_l": Vector3(0.2, 0.3, 0.23), &"foot_r": Vector3(-0.2, 0.27, -0.22)}, &"in")
	a.track.move(0.88, 1.0, {&"flip": -352.0}, &"out")
	s.slow(0.71, 0.58, 0.34)
	s.at(0.92, func() -> void:
		var cuff: Vector3 = a.point(&"hand.L")
		s.sound(&"clinch_beep", cuff, -3)
		Fx._emit(&"sparks", cuff, Vector3.UP, Color(0.1, 0.8, 1), 6, 0.48))
	# Both discontinuities occur on the very same key. No travelling
	# between positions and no call to the live targeting / debit code.
	a.track.key(snap, CinePose.fight({&"root": down, &"yaw": 180.0, &"altitude": 0.0, &"ground": 1.0, &"flip": -360.0,
		&"hips": Vector3(0, 0.58, -0.06), &"bend": Vector3(22, -8, 0), &"head_r": Vector3(-17, 0, 0),
		&"hand_l": Vector3(0.18, 1.02, 0.4), &"hand_r": Vector3(-0.39, 1.13, -0.14), &"fist_r": 1.0,
		&"elbow_l": null, &"elbow_r": null, &"palm_l": null, &"palm_r": null, &"toe_l": Vector3.ZERO}), &"cut")
	v.track.key(snap, CinePose.stand({&"root": up, &"yaw": -9.0, &"ground": 0.0, &"altitude": lift, &"bend": Vector3(-8, 7, 5),
		&"hand_l": Vector3(0.19, 1.34, 0.29), &"hand_r": Vector3(-0.36, 1.04, 0.25), &"head_r": Vector3(20, 0, 0),
		&"foot_l": Vector3(0.16, 0.34, 0.29), &"foot_r": Vector3(-0.22, 0.27, -0.22), &"toe_l": Vector3.ZERO, &"toe_r": Vector3(32, 0, 0)}), &"cut")
	v.track.move(snap, snap + 0.55, {&"altitude": 0.0}, &"fall")
	v.track.move(snap, 1.34, {&"hand_l": Vector3(0.54, 1.76, -0.03), &"hand_r": Vector3(-0.56, 1.49, 0.26),
		&"foot_l": Vector3(0.24, 0.1, 0.04), &"foot_r": Vector3(-0.24, 0.32, 0.45), &"hips_r": Vector3(7, 12, -10),
		&"bend": Vector3(4, -4, 11), &"head_r": Vector3(18, 3, 0)}, &"out")
	s.contact(snap, func() -> void:
		var part: Switchback = c.parts[&"xs4_switchback"] as Switchback
		part.feedback.fire(s.world(up + Vector3.UP * lift), s.world(down))
		a.node().reset_physics_interpolation()
		v.node().reset_physics_interpolation()
		s.punch(0.046, 0.46))
	s.slow(snap, 0.53, 0.38)
	a.track.move(snap, 1.17, {&"hand_r": Vector3(-0.46, 1.09, 0.22), &"tool": CineTool.point(Vector3(-0.36, 0.3, 1)), &"sling": 0.0,
		&"hips": Vector3(0, 0.68, 0), &"hips_r": Vector3(-5, 3, 0), &"bend": Vector3(-7, 3, 0), &"look": face}, &"out")
	a.track.move(1.17, 1.32, {&"hand_r": Vector3(-0.15, 1.18, 0.31), &"tool": CineTool.aim(face), &"support": 1.0, &"fist_l": 1.0,
		&"hips": Vector3(0, 0.77, 0)}, &"out")
	a.track.move(1.41, 1.56, {&"tool": CineTool.point(Vector3(-0.03, 0.79, 1)), &"hand_r": Vector3(-0.19, 1.16, 0.24)}, &"out")
	a.track.move(1.58, 2.29, {&"hips": Vector3(0, 0.95, -0.02), &"hips_r": Vector3(2, -5, 0), &"bend": Vector3(7, 4, 0),
		&"look": null, &"head_r": Vector3(4, 0, 0), &"tool": CineTool.point(Vector3(0.26, -0.47, 1)), &"hand_r": Vector3(-0.21, 1.09, 0.16)})
	s.contact(1.39, func() -> void:
		s.fire(a, 3.1)
		s.behead(v, a.muzzle_dir() * 7.5, true)
		ExecKit.neck_fountain(c, 0.8, 0.9)
		s.drop(v, s.xf.basis.z * -2.5 + Vector3.DOWN * 1.8, s.dir(Vector3(-1, 0.44, -0.34)) * 5.1)
		s.punch(0.086, 0.91, Vector3(1, 1, 0.17)))
	s.slow(1.39, 0.36, 0.34)
	# Keep both ends of the swap in one continuous shot until he fires.
	s.tight = true
	s.cam.lead = 1.0
	s.cam.shot(0, Vector3(-2.1, 1.16, -0.73), Vector3(0, 1.1, -0.55), 52)
	s.cam.shot(0.4, Vector3(-2.06, 1.21, -0.39), Vector3(0, 1.21, -0.54), 52, -2)
	s.cam.shot(0.78, Vector3(-3.02, 1.16, -0.84), Vector3(0, 1.65, -0.9), 63, 2)
	s.cam.shot(1.04, Vector3(-3.17, 1.02, -1.04), Vector3(0, 1.72, -1), 64, 1)
	s.cam.shot(1.28, Vector3(-3.04, 0.93, -0.94), Vector3(0, 1.74, -1), 61)
	s.cam.shot(1.56, Vector3(-2.72, 0.73, -0.53), Vector3(0, 1.71, -1.08), 55, -2)
	s.cam.shot(1.99, Vector3(-2.73, 0.54, -0.53), Vector3(0, 1.02, -1.56), 52)
	s.cam.shot(2.34, Vector3(-2.8, 0.68, -0.41), Vector3(0, 0.95, -1.32), 51)
