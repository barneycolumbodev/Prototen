class_name ExecSidearms
extends RefCounted
## One-handed executions. A right-arm mount puts the sidearm in the
## operative's left hand for the scene, with its own grip and recoil.


## A round under the collar turns him into the charged right arm.
static func gauss(c: ExecContext) -> void:
	var a: Puppet = c.a
	var v: Puppet = c.v
	var s: CineStage = c.stage
	var arm: GaussArm = c.parts[&"gx4_gauss_arm"] as GaussArm
	var shoulder: CineRef = v.ref(&"chest", Vector3(-0.13, 0.13, 0.08))
	var eye: CineRef = v.ref(&"head", Vector3(0, 0.096, 0.07))
	s.length = 1.93
	a.hold_left()
	ExecKit.close_in(c, CinePose.fight({&"tool": CineTool.point(Vector3(0.14, -0.84, 0.69)), &"look": eye,
		&"hand_l": Vector3(0.28, 1.01, 0.22), &"fist_r": 0.85}), -1.31, 0.32, 0, -1.55)
	a.track.move(0.07, 0.34, {&"hand_l": Vector3(0.18, 1.04, 0.58), &"tool": CineTool.aim(shoulder),
		&"hand_r": Vector3(-0.36, 1.03, -0.12), &"bend": Vector3(6, -14, 0)}, &"out")
	a.track.move(0.48, 0.75, {&"hand_l": Vector3(0.51, 1.44, 0.28), &"tool": CineTool.point(Vector3(0.31, 0.94, 0.25), Vector3(0, 0, -1)),
		&"hand_r": Vector3(-0.37, 1.24, 0.18), &"palm_r": [Vector3.DOWN, Vector3.BACK],
		&"elbow_r": Vector3(-1, 0, -0.24), &"fist_r": 1.0, &"hips_r": Vector3(2, 7, 0), &"bend": Vector3(7, 5, 0)})
	a.track.move(0.67, 0.95, {&"root": Vector3(0, 0, -0.99), &"hips": Vector3(0, 0.89, 0.08),
		&"bend": Vector3(10, 19, 0), &"hand_r": Vector3(-0.068, 1.23, 0.79), &"elbow_r": Vector3(-0.55, -1, 0),
		&"hand_l": Vector3(0.37, 1.11, -0.06), &"tool": CineTool.point(Vector3(0.26, -0.9, 0.5))}, &"in")
	a.track.step(0.62, 0.95, &"foot_r", Vector3(-0.19, 0, 0.28))
	a.track.move(1.02, 1.16, {&"hand_r": Vector3(-0.2, 1.54, 0.52), &"bend": Vector3(-6, 4, 0), &"palm_r": null}, &"out")
	a.track.move(1.23, 1.86, {&"hand_r": Vector3(-0.29, 1, 0.2), &"hand_l": Vector3(0.28, 0.96, 0.19),
		&"hips_r": Vector3.ZERO, &"bend": Vector3(5, 0, 0), &"fist_r": 0.31, &"look": null, &"elbow_r": null})
	v.track.key(0.0, CinePose.kneel({&"yaw": 180.0}))
	v.track.move(0.41, 0.59, {&"hips": Vector3(0.07, 0.46, -0.03), &"bend": Vector3(-12, -34, -13),
		&"head_r": Vector3(-12, 16, -8), &"hand_l": Vector3(0.33, 0.77, 0.32), &"hand_r": Vector3(-0.42, 1.17, -0.26),
		&"elbow_l": null, &"elbow_r": null}, &"out")
	v.track.move(0.61, 0.97, {&"bend": Vector3(7, -18, 4), &"head_r": Vector3(-16, 19, 0),
		&"hand_l": Vector3(-0.12, 0.96, 0.12), &"hand_r": Vector3(-0.24, 0.38, -0.04)})
	s.contact(0.41, func() -> void:
		s.fire(a, 1.4)
		s.wound(v, &"chest", shoulder.world(s.xf), a.muzzle_dir(), 0.044, 1.1)
		v.enemy.vocal(&"enemy_pain")
		s.punch(0.042, 0.47))
	s.at(0.53, func() -> void: s.sound(&"gx4_deploy", a.point(&"forearm.R")))
	s.at(0.83, func() -> void:
		if Fx.enabled:
			ArcBolt.spawn(s, [a.point(&"forearm.R"), a.point(&"hand.R")], arm.cfg.glow_color, 0.15, 0.026))
	s.contact(1.01, func() -> void:
		var at: Vector3 = a.point(&"hand.R")
		var dir: Vector3 = (eye.world(s.xf) - at).normalized()
		var muzzle: Vector3 = at + dir * 0.09
		var line: Basis = Basis(dir, Vector3.UP.slide(dir).normalized(), dir.cross(Vector3.UP).normalized())
		Fx.gauss_beam(muzzle, muzzle + dir * 9.0, arm.cfg.glow_color)
		Fx.muzzle_flash(Transform3D(line, muzzle), arm.cfg.round, true)
		Sfx.play_shot(arm.cfg.round)
		s.sound(&"gx4_crack", at)
		s.behead(v, dir * 9, true)
		s.drop(v, s.dir(Vector3(-0.4, 0.47, 1)) * 4.6, s.dir(Vector3(1, 0.76, 0.33)) * 4.4)
		s.punch(0.088, 0.94, Vector3(1, 1, 0.2)))
	s.slow(1.01, 0.35, 0.36)
	s.tight = true
	s.cam.lead = 1.0
	s.cam.shot(0, Vector3(-1.96, 1.33, 0.17), Vector3(0, 1.21, -0.63), 47)
	s.cam.shot(0.47, Vector3(-1.85, 1.19, -0.23), Vector3(-0.05, 1.24, -0.63), 47, -2)
	s.cam.shot(0.92, Vector3(-1.69, 1.2, -0.72), Vector3(-0.04, 1.31, -0.58), 47)
	s.cam.shot(1.29, Vector3(-1.94, 1.03, -0.97), Vector3(0, 1.18, -0.22), 50, 1)
	s.cam.shot(1.89, Vector3(-2.52, 0.88, -1.05), Vector3(0, 0.88, 0.26), 53)


## Throw past his guard. The shot puts him upright in the path of the
## returning fan. Catch it flat on the left wrist as the body falls away.
static func shield(c: ExecContext) -> void:
	var a: Puppet = c.a
	var v: Puppet = c.v
	var s: CineStage = c.stage
	var chest: CineRef = v.ref(&"chest", Vector3(0.02, 0.11, 0.08))
	var seam: CineRef = v.ref(&"neck", Vector3(0, 0.065, 0))
	var part: FanShield = c.parts[&"bw6_fan_shield"] as FanShield
	var disc: Node3D = s.prop(part.view.deployed_copy())
	s.length = 2.28
	a.track.key(0, CinePose.fight({&"root": Vector3(0, 0, -1.45), &"look": chest,
		&"tool": CineTool.point(Vector3(-0.08, -0.7, 0.82)), &"hand_l": Vector3(0.31, 1.27, 0.36)}))
	a.track.move(0, 0.28, {&"hips_r": Vector3(0, 20, 0), &"bend": Vector3(7, 21, -3),
		&"hand_l": Vector3(0.47, 1.25, -0.16), &"elbow_l": Vector3(1, 0.2, -0.6), &"hand_r": Vector3(-0.17, 1.2, 0.38)})
	a.track.move(0.28, 0.43, {&"hips_r": Vector3(3, -12, 0), &"bend": Vector3(14, -14, 0), &"hand_l": Vector3(0.27, 1.37, 0.77),
		&"hand_r": Vector3(-0.33, 1.04, 0.12), &"fist_l": 0.05}, &"in")
	a.track.move(0.45, 0.79, {&"hand_l": Vector3(0.35, 1.06, 0.06), &"elbow_l": null,
		&"hand_r": Vector3(-0.16, 1.21, 0.63), &"tool": CineTool.aim(chest), &"hips_r": Vector3(2, 8, 0), &"bend": Vector3(8, 11, 0)}, &"out")
	a.track.move(0.91, 1.22, {&"hand_r": Vector3(-0.38, 1.23, 0.19), &"tool": CineTool.point(Vector3(-0.35, 0.7, 1)),
		&"hand_l": Vector3(0.38, 1.07, 0.22), &"hips_r": Vector3(3, -8, 0), &"bend": Vector3(7, -7, 0)})
	a.track.move(1.21, 1.51, {&"hand_l": Vector3(0.32, 1.34, 0.63), &"hand_r": Vector3(-0.31, 1.14, 0.11), &"look": null})
	a.track.move(1.51, 1.7, {&"hand_l": Vector3(0.5, 1.29, 0.18), &"fist_l": 0.97, &"bend": Vector3(0, 13, 0)}, &"out")
	a.track.move(1.74, 2.24, {&"hand_l": Vector3(0.3, 1, 0.29), &"tool": CineTool.point(Vector3(-0.18, -0.61, 1)), &"bend": Vector3(8, -8, 0)})
	v.track.key(0, CinePose.kneel({&"yaw": 180.0}))
	v.track.move(0.39, 0.7, {&"bend": Vector3(16, -11, -4), &"head_r": Vector3(12, -34, 0),
		&"hand_l": Vector3(0.29, 0.87, 0.2), &"hand_r": Vector3(-0.28, 1.17, 0.27), &"elbow_l": null, &"elbow_r": null})
	v.track.move(0.84, 1.01, {&"hips": Vector3(0, 0.57, -0.04), &"bend": Vector3(-8, 3, 0), &"head_r": Vector3(-17, 4, 2),
		&"hand_l": Vector3(0.51, 0.82, 0), &"hand_r": Vector3(-0.54, 0.88, -0.08)}, &"out")
	v.track.move(1.17, 1.34, {&"bend": Vector3(14, -13, 0), &"hips": Vector3(0, 0.4, -0.11),
		&"hand_l": Vector3(0.29, 0.42, 0.18), &"hand_r": Vector3(-0.29, 0.53, 0.21)}, &"in")
	# The flying copy uses the actual deployed leaves. The rig stays docked.
	var wrist: CineRef = a.ref(&"hand.L", Vector3(0, 0, 0.08))
	var bank: Vector3 = s.world(Vector3(0.83, 1.52, 0.88))
	s.during(0, 1.94, func(_k: float, _dt: float) -> void:
		var t: float = s.t
		var hand: Vector3 = wrist.world(s.xf)
		var edge: Vector3 = seam.world(s.xf) + s.xf.basis.z * 0.46
		var at: Vector3 = hand
		if t >= 0.43 and t < 0.86:
			var k: float = (t - 0.43) / 0.43
			at = hand.lerp(bank, k) + s.xf.basis.x * 0.48 * sin(PI * k)
		elif t >= 0.86 and t < 1.16:
			at = bank.lerp(edge, (t - 0.86) / 0.3)
		elif t >= 1.16 and t < 1.51:
			at = edge.lerp(hand, (t - 1.16) / 0.35)
		var tilt: float = 0.8 * smoothstep(0.14, 0.43, t) + 0.2 * smoothstep(0.9, 1.15, t) - smoothstep(1.42, 1.62, t)
		var rot: Basis = s.xf.basis * Basis(Vector3.RIGHT, -PI * 0.5 * tilt) * Basis(Vector3.BACK, t * 29)
		var scale: float = 0.9 * (smoothstep(0, 0.18, t) - smoothstep(1.67, 1.94, t))
		disc.visible = scale > 0.01
		if disc.visible:
			disc.global_transform = Transform3D(rot.scaled(Vector3.ONE * scale), at))
	disc.hide()
	s.at(0.03, func() -> void: s.sound(&"bw6_deploy", a.point(&"hand.L")))
	s.at(0.4, func() -> void: s.sound(&"mw7_swish", a.point(&"hand.L")))
	s.contact(0.84, func() -> void:
		s.fire(a, 1.45)
		s.wound(v, &"chest", chest.world(s.xf), a.muzzle_dir(), 0.052, 1.1)
		v.enemy.vocal(&"enemy_pain")
		s.punch(0.041, 0.44))
	s.contact(1.16, func() -> void:
		s.sound(&"bw6_hit", seam.world(s.xf))
		s.sound(&"mw7_cut", seam.world(s.xf))
		s.behead(v, s.dir(Vector3(0.56, 0.65, -0.23)) * 3.9, false, DamageInfo.Type.BLADE)
		ExecKit.neck_fountain(c, 0.92, 1)
		s.punch(0.068, 0.68))
	s.slow(1.16, 0.34, 0.37)
	s.at(1.35, func() -> void: s.drop(v, s.dir(Vector3(-0.61, 0, 1)) * 1.21))
	s.contact(1.51, func() -> void:
		s.sound(&"exec_grab", a.point(&"hand.L"))
		s.cam.shake(0.31))
	s.at(1.79, func() -> void: s.sound(&"bw6_stow", a.point(&"hand.L")))
	s.cam.lead = 1.0
	s.tight = true
	s.cam.shot(0, Vector3(2.26, 1.33, 0.32), Vector3(0.1, 1.21, -0.68), 47)
	s.cam.shot(0.47, Vector3(2.49, 1.82, -0.07), Vector3(0.15, 1.17, -0.47), 47, -2)
	s.cam.shot(0.88, Vector3(2.74, 2.17, -0.59), Vector3(0.21, 1.22, -0.19), 48)
	s.cam.shot(1.26, Vector3(2.48, 2.05, -1.27), Vector3(0.12, 1.24, -0.32), 46, 2)
	s.cam.shot(1.69, Vector3(2.14, 1.68, -1.95), Vector3(0, 1.17, -0.68), 47, 1)
	s.cam.shot(2.27, Vector3(2.1, 1.18, -2.15), Vector3(0, 1.02, -0.58), 51)


## Fold him over the round. Chase him down with the piston on the way to
## one knee. The left hand keeps the smoking muzzle out of the downswing.
static func driver(c: ExecContext) -> void:
	var s: CineStage = c.stage
	var a: Puppet = c.a
	var v: Puppet = c.v
	var belly: CineRef = v.ref(&"spine", Vector3(0, 0.04, 0.12))
	var crown: CineRef = v.ref(&"head", Vector3(0, 0.18, -0.04))
	s.length = 1.92
	a.hold_left()
	ExecKit.close_in(c, CinePose.fight({&"look": belly, &"hand_l": Vector3(0.22, 1.07, 0.27),
		&"tool": CineTool.point(Vector3(-0.04, -0.25, 0.98))}), -1.29, 0.26, 0.12, -1.5)
	a.track.move(0.02, 0.26, {&"hand_l": Vector3(0.09, 0.99, 0.54), &"tool": CineTool.aim(belly),
		&"hips_r": Vector3(3, -19, 0), &"hand_r": Vector3(-0.35, 1.08, 0.04)}, &"out")
	a.track.move(0.33, 0.61, {&"hand_l": Vector3(0.5, 1.04, 0.08), &"tool": CineTool.point(Vector3(0.65, -0.29, 0.7)),
		&"hand_r": Vector3(-0.4, 1.76, -0.05), &"elbow_r": Vector3(-1, 0.42, -0.75), &"fist_r": 1.0,
		&"hips": Vector3(0, 0.98, 0.07), &"hips_r": Vector3(-5, -21, 0), &"bend": Vector3(-7, -19, 6), &"look": crown})
	a.track.step(0.43, 0.79, &"foot_l", Vector3(0.36, 0, 0.48), 0.19)
	a.track.move(0.54, 0.87, {&"root": Vector3(0.13, 0, -1.08), &"foot_r": Vector3(-0.16, 0, -0.49),
		&"toe_r": Vector3(68, -3, 0), &"knee_r": -23.0})
	a.track.move(0.61, 0.75, {&"hand_r": Vector3(-0.29, 1.94, 0.26), &"bend": Vector3(0, -2, -1)})
	a.track.move(0.75, 0.94, {&"hand_r": crown, &"elbow_r": Vector3(-0.5, 1, -1),
		&"palm_r": [Vector3.FORWARD, Vector3.DOWN], &"hips_r": Vector3(24, 19, 0), &"hips": Vector3(0.02, 0.56, 0.1),
		&"bend": Vector3(32, 15, 7), &"hand_l": Vector3(0.62, 0.82, -0.17), &"tool": CineTool.point(Vector3(0.58, -0.69, 0.22))}, &"in")
	a.track.move(0.94, 1.04, {&"hand_r": Vector3(-0.11, 0.1, 0.5), &"hips": Vector3(0.02, 0.43, 0.06),
		&"hips_r": Vector3(30, 10, 1), &"bend": Vector3(44, 17, 8), &"look": null}, &"out")
	a.track.move(1.23, 1.82, {&"hips": Vector3(0, 0.88, 0), &"hips_r": Vector3(4, 0, 0), &"bend": Vector3(9, 0, 0),
		&"elbow_r": null, &"hand_r": Vector3(-0.26, 1.12, 0.16), &"hand_l": Vector3(0.35, 0.91, 0.22),
		&"fist_r": 0.24, &"palm_r": null, &"toe_r": Vector3(0, -21, 0), &"head_r": Vector3(16, -8, 0)})
	a.track.step(1.4, 1.78, &"foot_r", Vector3(-0.2, 0, -0.15))
	v.track.key(0, CinePose.kneel({&"yaw": 180.0}))
	v.track.move(0.3, 0.45, {&"hips": Vector3(0, 0.46, -0.08), &"bend": Vector3(24, 8, -5),
		&"head_r": Vector3(13, 0, 0), &"hand_l": Vector3(0.25, 0.79, 0.4), &"hand_r": Vector3(-0.15, 0.63, 0.23),
		&"elbow_l": null, &"elbow_r": null}, &"out")
	v.track.move(0.46, 0.79, {&"hips": Vector3(0, 0.4, 0.04), &"hips_r": Vector3(53, 0, 0),
		&"bend": Vector3(35, 3, 0), &"head_r": Vector3(-14, -16, 0), &"hand_l": Vector3(0.34, 0.05, 0.46),
		&"hand_r": Vector3(-0.27, 0.05, 0.57), &"palm_l": [Vector3.DOWN, Vector3.BACK], &"palm_r": [Vector3.DOWN, Vector3.BACK]}, &"in")
	v.track.move(0.94, 1.05, {&"hips": Vector3(0, 0.21, 0.03), &"hips_r": Vector3(74, 0, 0),
		&"bend": Vector3(27, 5, 0), &"hand_l": Vector3(0.5, 0.06, 0.32), &"hand_r": Vector3(-0.42, 0.06, 0.52)}, &"out")
	s.contact(0.3, func() -> void:
		s.fire(a, 1.65)
		s.wound(v, &"chest", belly.world(s.xf), a.muzzle_dir(), 0.055, 1.12)
		v.enemy.vocal(&"enemy_pain")
		s.punch(0.04, 0.5))
	s.at(0.56, func() -> void: s.sound(&"gx4_deploy", a.point(&"hand.R")))
	s.at(0.76, func() -> void: s.sound(&"mw7_swish", a.point(&"hand.R")))
	s.contact(0.94, func() -> void:
		var at: Vector3 = crown.world(s.xf)
		s.sound(&"exec_punch", at, 3.0)
		s.behead(v, s.dir(Vector3(-0.67, -1.0, 0.23)) * 6.0, true, DamageInfo.Type.BLUNT)
		s.punch(0.057, 0.7))
	s.contact(1.04, func() -> void:
		var at: Vector3 = a.point(&"hand.R")
		s.sound(&"clinch_spike", at, 2.0)
		s.sound(&"kr5_hit", at)
		if Fx.enabled:
			Fx.explosion_fx().shockwave(at, Vector3.UP, 2.45)
			Fx.debris(at, Vector3.UP * 3.1, Color(0.39, 0.34, 0.3), 0.038, 12, 1.85)
		s.drop(v, s.dir(Vector3(-0.3, 0.18, 1)) * 1.6, s.dir(Vector3(0.23, 0.88, -1)) * 3.2)
		s.punch(0.074, 0.94, Vector3(1, 1, 0.24)))
	s.slow(1.04, 0.43, 0.27)
	s.tight = true
	s.cam.lead = 1.0
	s.cam.shot(0, Vector3(-2.08, 1.05, 0.39), Vector3(0, 1.09, -0.57), 51)
	s.cam.shot(0.4, Vector3(-1.91, 0.83, 0.24), Vector3(0, 1.03, -0.6), 51, -2)
	s.cam.shot(0.72, Vector3(-1.96, 0.51, 0.12), Vector3(0, 1.11, -0.76), 56, -3)
	s.cam.shot(1.03, Vector3(-1.65, 0.31, -0.23), Vector3(0, 0.65, -0.7), 51, 1)
	s.cam.shot(1.28, Vector3(-1.56, 0.21, -0.37), Vector3(0, 0.5, -0.61), 48)
	s.cam.shot(1.9, Vector3(-1.83, 0.5, 0.17), Vector3(0, 0.89, -0.69), 54)
