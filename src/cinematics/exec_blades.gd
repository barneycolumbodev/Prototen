class_name ExecBlades
extends RefCounted
## Executions with the fire axe or the cleaver in the operative's hand
## (docs/design.md §5.10).

static func moves() -> Array[ExecMove]:
	var b: ExecMove.Pillar = ExecMove.Pillar.BLADE
	return [
		ExecMove.make(&"axe_split", b, _axe, _axe_split),
		ExecMove.make(&"axe_behead", b, _axe, _axe_behead),
		ExecMove.make(&"axe_timber", b, _axe, _axe_timber),
		ExecMove.make(&"axe_log", b, _axe_prone, _axe_log),
		ExecMove.make(&"cleaver_butcher", b, _cleaver_front, _cleaver_butcher),
		ExecMove.make(&"cleaver_crown", b, _cleaver_front, _cleaver_crown),
		ExecMove.make(&"cleaver_throat", b, _cleaver_behind, _cleaver_throat),
		ExecMove.make(&"cleaver_spine", b, _cleaver_prone, _cleaver_spine),
	]


static func _axe(c: ExecContext) -> bool:
	return c.blade == &"hatchet" and not c.prone


static func _axe_prone(c: ExecContext) -> bool:
	return c.blade == &"hatchet" and c.prone


static func _cleaver_front(c: ExecContext) -> bool:
	return c.blade == &"cleaver" and not c.prone and not c.behind


static func _cleaver_behind(c: ExecContext) -> bool:
	return c.blade == &"cleaver" and not c.prone and c.behind


static func _cleaver_prone(c: ExecContext) -> bool:
	return c.blade == &"cleaver" and c.prone


static func _yaw(c: ExecContext) -> float:
	return 0.0 if c.behind else 180.0


## Both fists on the haft, the head of it low on the right.
static func _carry(c: ExecContext, more: Dictionary) -> Dictionary:
	var pose: Dictionary = CinePose.stand({&"look": c.v.ref(&"head"), &"support": 1.0, &"hand_r": Vector3(-0.16, 0.94, 0.24),
		&"tool": CineTool.point(Vector3(0.0, -0.5, 1.0), Vector3(0.7, 0.75, 0.1))})
	pose.merge(more, true)
	return pose


# ------------------------------------------------------------------ the fire axe

## Straight down through the crown. It stays in; the boot gets it out.
static func _axe_split(c: ExecContext) -> void:
	var s: CineStage = c.stage
	var a: Puppet = c.a
	var v: Puppet = c.v
	s.length = 2.9
	ExecKit.close_in(c, _carry(c, {}), -0.86, 0.42)
	a.track.move(0.1, 0.56, {&"hand_r": Vector3(-0.05, 1.86, -0.06), &"tool": CineTool.point(Vector3(0.0, 0.75, 0.6), Vector3(0.0, 0.5, -0.85)), &"bend": Vector3(-18.0, 0.0, 0.0), &"hips": Vector3(0.0, 1.0, -0.05)}, &"io")
	var crown: CineRef = v.ref(&"head", Vector3(0.0, 0.14, 0.02))
	a.track.move(0.62, 0.77, {&"tool": CineTool.press(crown, Vector3(0.0, -1.0, 0.12), -0.02, Vector3(0.0, 0.18, 1.0)), &"hand_r": Vector3(-0.03, 1.3, 0.4), &"bend": Vector3(30.0, 0.0, 0.0), &"hips": Vector3(0.0, 0.86, 0.02)}, &"in")
	# A boot in his chest, and it comes free.
	a.track.move(1.3, 1.55, {&"foot_r": v.ref(&"chest", Vector3(0.0, 0.02, 0.13)), &"toe_r": Vector3(-60.0, 0.0, 0.0), &"bend": Vector3(8.0, 0.0, 0.0), &"hips": Vector3(0.0, 0.95, -0.06)}, &"io")
	a.track.move(1.62, 1.8, {&"hand_r": Vector3(-0.12, 1.3, 0.2), &"tool": CineTool.point(Vector3(0.1, -0.3, 1.0), Vector3(0.3, 0.9, 0.25)), &"bend": Vector3(-8.0, -10.0, 0.0)}, &"out")
	a.track.move(1.8, 2.15, {&"foot_r": Vector3(-0.17, 0.0, -0.1), &"toe_r": Vector3(0.0, -12.0, 0.0)})
	a.track.move(2.0, 2.5, {&"hand_r": Vector3(-0.2, 0.96, 0.2), &"tool": CineTool.point(Vector3(0.0, -0.5, 1.0), Vector3(0.7, 0.75, 0.1)), &"bend": Vector3(3.0, 0.0, 0.0)})
	v.track.key(0.0, CinePose.kneel({&"yaw": _yaw(c)}))
	if not c.behind:
		v.track.move(0.25, 0.6, {&"head_r": Vector3(-16.0, 0.0, 0.0), &"hand_l": Vector3(0.2, 1.2, 0.3), &"hand_r": Vector3(-0.2, 1.2, 0.3), &"fist_l": 0.0, &"fist_r": 0.0})
	v.track.move(0.77, 0.9, {&"hips": Vector3(0.0, 0.42, -0.1), &"bend": Vector3(12.0, 0.0, 0.0), &"head_r": Vector3(6.0, 0.0, 0.0), &"hand_l": Vector3(0.3, 0.55, 0.1), &"hand_r": Vector3(-0.3, 0.55, 0.1), &"elbow_l": null, &"elbow_r": null}, &"out")
	v.track.key(0.95, {&"tremble": 0.0})
	v.track.key(1.05, {&"tremble": 9.0})
	v.track.key(1.5, {&"tremble": 1.0})
	s.at(0.6, func() -> void: s.sound(&"axe_swing", a.point(&"head"), 1.0))
	s.at(0.77, func() -> void:
		s.sound(&"axe_embed", v.point(&"head"), 3.0)
		s.sound(&"exec_skull", v.point(&"head"), 0.0)
		s.kill(v, &"head", s.dir(Vector3.DOWN), DamageInfo.Type.BLADE)
		s.wound(v, &"head", v.point(&"head", Vector3(0.0, 0.18, 0.04)), Vector3.UP, 0.06, 1.2)
		Gore.spray(v.point(&"head", Vector3(0.0, 0.16, 0.0)), s.dir(Vector3(0.5, 1.0, 0.2)), 1.3, 26)
		Gore.spray(v.point(&"head", Vector3(0.0, 0.16, 0.0)), s.dir(Vector3(-0.5, 1.0, 0.2)), 1.3, 26)
		s.punch(0.13, 1.1, Vector3(1.0, 1.0, 0.22))
		s.open_wound(v, &"head", Vector3(0.0, 0.16, 0.05), Vector3(0.0, 0.8, 0.6), 0.8, 2.0))
	s.slow(0.78, 0.35, 0.4)
	s.at(1.66, func() -> void:
		s.sound(&"axe_wrench", v.point(&"head"), 2.0)
		if Gore.is_maximum():
			v.enemy.sever(&"head", s.dir(Vector3(0.0, 0.4, -0.3)) * 3.0, true, null, &"head")
			s.forget_head(v)
			ExecKit.neck_fountain(c, 0.9, 1.2)
		Gore.spray(v.point(&"head", Vector3(0.0, 0.1, 0.0)), s.dir(Vector3(0.0, 0.7, -1.0)), 1.5, 34)
		s.punch(0.06, 0.6)
		s.drop(v, s.dir(Vector3.BACK) * 1.6, s.dir(Vector3.RIGHT) * -1.8))
	s.cam.lead = -1.0
	s.cam.shot(0, Vector3(1.79, 0.85, -0.81), Vector3(0, 1.21, -0.41), 57)
	s.cam.shot(0.58, Vector3(2.02, 0.98, -0.46), Vector3(0, 1.45, -0.39), 57)
	s.cam.shot(1.01, Vector3(1.58, 1.11, -0.2), Vector3(0, 1.31, -0.35), 51)
	s.cam.shot(1.56, Vector3(1.32, 1.18, -0.01), Vector3(0, 1.29, -0.35), 48)
	s.cam.shot(2.67, Vector3(1.81, 0.92, 0.42), Vector3(0, 0.95, -0.26), 55)


## One horizontal cut at the actual neck seam. Keep the blade out on the
## far side until the head clears, then flip it once into a low carry.
static func _axe_behead(c: ExecContext) -> void:
	var s: CineStage = c.stage
	var a: Puppet = c.a
	var v: Puppet = c.v
	s.length = 2.19
	var seam: CineRef = v.ref(&"neck", Vector3(0, 0.065, 0))
	var flat: Vector3 = Vector3(0, 0.015, 1)
	ExecKit.close_in(c, _carry(c, {&"support": 0.0, &"hand_l": Vector3(0.21, 1.23, 0.27), &"fist_r": 1.0}), -0.73, 0.4)
	a.track.move(0.07, 0.52, {&"hand_r": Vector3(-0.57, 1.29, 0.02), &"tool": CineTool.point(Vector3(0.15, 0.04, 1), Vector3(-1, 0.19, 0)),
		&"hand_l": Vector3(0.17, 1.32, 0.44), &"fist_l": 0.8, &"bend": Vector3(7, -34, -4),
		&"hips_r": Vector3(0, -23, 0), &"hips": Vector3(-0.06, 0.91, -0.03)})
	a.track.move(0.53, 0.68, {&"hand_r": Vector3(-0.47, 1.22, 0.41), &"tool": CineTool.point(Vector3(0.78, -0.02, 0.62), Vector3(-0.62, 0, 0.78)),
		&"hand_l": Vector3(0.33, 1.35, 0.14), &"bend": Vector3(9, -8, 0), &"hips_r": Vector3(4, 7, 0), &"hips": Vector3(0, 0.9, 0.05)}, &"in")
	a.track.move(0.68, 0.75, {&"tool": CineTool.press(seam, Vector3.RIGHT, 0.0, flat),
		&"hand_r": Vector3(-0.14, 1.17, 0.52), &"hand_l": Vector3(0.42, 1.28, -0.14),
		&"bend": Vector3(8, 12, 0), &"hips_r": Vector3(3, 18, 0)}, &"lin")
	a.track.move(0.75, 0.85, {&"hand_r": Vector3(0.23, 1.17, 0.52), &"tool": CineTool.point(Vector3(1, 0.04, -0.6), Vector3(0.6, 0.03, 1)),
		&"bend": Vector3(9, 32, 1), &"hips_r": Vector3(5, 26, 0), &"hips": Vector3(0.07, 0.91, 0.08)}, &"out")
	a.track.move(0.85, 1.02, {&"hand_r": Vector3(0.44, 1.25, 0.28), &"tool": CineTool.point(Vector3(0.24, 0.28, -1), Vector3(1, 0.2, 0.24)),
		&"bend": Vector3(6, 41, 1), &"hand_l": Vector3(0.37, 1.09, -0.27)}, &"out")
	a.track.move(1.0, 1.34, {&"hand_r": Vector3(-0.38, 0.97, 0.32), &"tool": CineTool.point(Vector3.BACK),
		&"hand_l": Vector3(0.31, 0.97, 0.17), &"hips_r": Vector3.ZERO, &"hips": Vector3(0, 0.93, 0), &"bend": Vector3(5, -9, 1), &"look": null})
	a.track.move(1.34, 1.46, {&"hand_r": Vector3(-0.43, 1.18, 0.37), &"fist_r": 0.13, &"hand_l": Vector3(0.29, 0.99, 0.2)}, &"in")
	a.track.move(1.87, 1.94, {&"fist_r": 1.0}, &"out")
	a.track.move(1.94, 2.15, {&"hand_r": Vector3(-0.36, 0.93, 0.23), &"tool": CineTool.point(Vector3(0, -0.8, 1), Vector3(0, 1, 0.8)),
		&"bend": Vector3(8, 2, 0), &"hand_l": Vector3(0.27, 0.95, 0.19)}, &"out")
	v.track.key(0.0, CinePose.kneel({&"yaw": _yaw(c)}))
	v.track.move(0.15, 0.47, {&"hand_l": Vector3(0.29, 0.57, 0.13), &"hand_r": Vector3(-0.27, 0.66, 0.17),
		&"elbow_l": null, &"elbow_r": null, &"bend": Vector3.ZERO, &"head_r": Vector3(-15, -8, 0)})
	v.track.move(0.75, 0.95, {&"bend": Vector3(-5, 0, 6 if c.behind else -6), &"hand_l": Vector3(0.34, 0.56, 0.04), &"hand_r": Vector3(-0.33, 0.51, 0.1)}, &"out")
	v.track.move(0.96, 1.22, {&"hips": Vector3(0, 0.38, -0.09), &"bend": Vector3(7, 5, 0)}, &"in")
	s.at(0.56, func() -> void: s.sound(&"axe_power", a.point(&"hand.R"), 1.0))
	s.contact(0.75, func() -> void:
		s.sound(&"axe_hit", seam.world(s.xf), 3.0)
		s.behead(v, s.dir(Vector3(1, 0.61, 0.46)) * 3.65, false, DamageInfo.Type.BLADE)
		Gore.spray(seam.world(s.xf), s.dir(Vector3(1, 0.16, 0.12)), 0.85, 18)
		s.punch(0.072, 0.55, Vector3(0.95, 1, 0.17))
		ExecKit.neck_fountain(c, 0.92, 1.3))
	s.slow(0.75, 0.31, 0.41)
	s.at(1.2, func() -> void:
		s.cam.keep = [a.ref(&"head", Vector3(0, 0.24, 0))]
		s.drop(v, s.dir(Vector3(0.25, -0.4, 1)) * 1.35, s.dir(Vector3.RIGHT) * 1.7))
	s.at(1.43, func() -> void: s.sound(&"exec_flick", a.point(&"hand.R")))
	# A free toss about the axe's balance point, without turning the wrist
	# through 360 degrees. The palm is waiting at the same height at catch.
	s.during(1.46, 1.94, func(k: float, _dt: float) -> void:
		if not a.held:
			return
		var pose: Transform3D = a.held.pose
		var centre: Vector3 = Vector3(0.035, 0.125, 0.0)
		var turn: Basis = pose.basis * Basis(Vector3.BACK, -TAU * k)
		var rise: float = 0.5 * 9.81 * 0.48 * 0.48 * k * (1.0 - k)
		a.held.pose = Transform3D(turn, pose * centre - turn * centre + Vector3.UP * rise)
		a.held.node.transform = a.held.pose)
	s.contact(1.94, func() -> void:
		s.sound(&"exec_grab", a.point(&"hand.R"), -4)
		a.jolt(&"chest", Vector3(2, -2, 0)))
	s.cam.lead = 1.0
	s.cam.shot(0, Vector3(-1.98, 1.56, -0.63), Vector3(0, 1.2, -0.58), 48)
	s.cam.shot(0.59, Vector3(-1.54, 1.6, 0.33), Vector3(-0.09, 1.28, -0.39), 47, -2)
	s.cam.shot(0.86, Vector3(-1.32, 1.49, 0.7), Vector3(0, 1.29, -0.31), 46, 1)
	s.cam.shot(1.24, Vector3(-1.67, 1.25, 0.34), Vector3(-0.05, 1.24, -0.36), 48, 2)
	# Leave the whole handle visible at the top of the toss.
	s.cam.shot(1.69, Vector3(-1.92, 1.34, -0.29), Vector3(-0.22, 1.52, -0.51), 47)
	s.cam.shot(1.94, Vector3(-1.82, 1.28, -0.39), Vector3(-0.2, 1.38, -0.49), 46)
	s.cam.shot(2.17, Vector3(-1.73, 1.22, -0.33), Vector3(-0.16, 1.27, -0.49), 44)


## An arm first. Then where the arm was.
static func _axe_timber(c: ExecContext) -> void:
	var s: CineStage = c.stage
	var a: Puppet = c.a
	var v: Puppet = c.v
	s.length = 3.0
	var side: float = -1.0 if c.behind else 1.0
	var arm: StringName = &"upper_arm_R" if side < 0.0 else &"upper_arm_L"
	ExecKit.close_in(c, _carry(c, {}), -0.86, 0.36)
	# Down onto his shoulder from over the right one.
	a.track.move(0.08, 0.42, {&"hand_r": Vector3(-0.26, 1.72, -0.02), &"tool": CineTool.point(Vector3(0.2, 0.7, 0.6), Vector3(-0.3, 0.6, -0.8)), &"bend": Vector3(-10.0, -22.0, 0.0), &"hips": Vector3(0.0, 0.98, -0.03)}, &"io")
	a.track.move(0.46, 0.6, {&"hand_r": Vector3(-0.26, 1.0, 0.44), &"tool": CineTool.point(Vector3(0.05, -1.0, 0.3), Vector3(0.0, 0.3, 1.0)), &"bend": Vector3(30.0, 4.0, 0.0), &"hips": Vector3(0.0, 0.84, 0.04)}, &"in")
	# Back up, round, and through the ribs.
	a.track.move(0.78, 1.18, {&"hand_r": Vector3(-0.4, 1.3, -0.02), &"tool": CineTool.point(Vector3(0.2, -0.1, 1.0), Vector3(-0.9, 0.35, -0.2)), &"bend": Vector3(4.0, -46.0, 0.0), &"hips_r": Vector3(0.0, -24.0, 0.0), &"hips": Vector3(0.0, 0.93, 0.0)}, &"io")
	a.track.move(1.22, 1.35, {&"hand_r": Vector3(-0.06, 1.04, 0.46), &"tool": CineTool.press(v.ref(&"neck", Vector3(-0.05 * side, 0.02, 0.0)), Vector3(1.0, -0.2, 0.15), -0.04, Vector3(0.0, 0.1, 1.0)), &"bend": Vector3(16.0, 6.0, 0.0), &"hips_r": Vector3(4.0, 0.0, 0.0), &"hips": Vector3(0.0, 0.89, 0.04)}, &"in")
	a.track.move(1.9, 2.1, {&"hand_r": Vector3(0.1, 1.1, 0.26), &"tool": CineTool.point(Vector3(0.6, 0.1, 0.8), Vector3(0.4, 0.7, 0.6)), &"bend": Vector3(2.0, 14.0, 0.0)}, &"out")
	a.track.move(2.2, 2.7, {&"hand_r": Vector3(-0.18, 0.96, 0.22), &"tool": CineTool.point(Vector3(0.0, -0.5, 1.0), Vector3(0.7, 0.75, 0.1)), &"bend": Vector3(3.0, 0.0, 0.0)})
	v.track.key(0.0, CinePose.kneel({&"yaw": _yaw(c)}))
	v.track.move(0.6, 0.72, {&"bend": Vector3(12.0, 0.0, -24.0 * side), &"chest_r": Vector3(0.0, 24.0 * side, 0.0), &"head_r": Vector3(-8.0, 20.0 * side, 0.0), &"hips": Vector3(0.0, 0.46, -0.04)}, &"out")
	var other: StringName = &"hand_l" if side < 0.0 else &"hand_r"
	v.track.move(0.72, 1.0, {other: v.ref(&"chest", Vector3(0.12 * side, 0.12, 0.16)), StringName("elbow" + String(other).substr(4)): null, &"head_r": Vector3(-22.0, 6.0, 0.0), &"tremble": 6.0})
	v.track.move(1.35, 1.46, {&"head_r": Vector3(0.0, 0.0, 34.0), &"neck_r": Vector3(0.0, 0.0, 20.0), &"bend": Vector3(4.0, 0.0, 12.0)}, &"out")
	s.at(0.46, func() -> void: s.sound(&"axe_swing", a.point(&"head"), 1.0))
	s.at(0.6, func() -> void:
		s.sound(&"axe_hit", v.point(&"chest"), 3.0)
		s.cut_off(v, arm, s.dir(Vector3(-0.8, 0.5, 0.2)) * 3.0)
		s.open_wound(v, &"chest", Vector3(0.17 * side, 0.12, 0.0), Vector3(1.0 * side, 0.25, 0.2), 1.1, 2.2)
		v.enemy.vocal(&"death_scream")
		s.punch(0.1, 0.8, Vector3(0.9, 1.0, 0.2)))
	s.at(1.22, func() -> void: s.sound(&"axe_power", a.point(&"head"), 1.0))
	s.at(1.35, func() -> void:
		s.sound(&"axe_embed", v.point(&"neck"), 3.0)
		s.kill(v, &"head", s.dir(Vector3.LEFT) * 2.0, DamageInfo.Type.BLADE, &"death_choke")
		s.wound(v, &"chest", v.point(&"neck", Vector3(-0.06 * side, 0.02, 0.02)), s.dir(Vector3(-1.0, 0.6, 0.0)), 0.06, 1.5)
		s.punch(0.13, 1.0, Vector3(1.0, 1.0, 0.22))
		s.open_wound(v, &"neck", Vector3(-0.06 * side, 0.03, 0.03), Vector3(-0.8 * side, 0.7, 0.3), 1.2, 1.6))
	s.slow(1.36, 0.3, 0.5)
	s.at(1.92, func() -> void:
		s.sound(&"axe_wrench", v.point(&"neck"), 2.0)
		Gore.spray(v.point(&"neck"), s.dir(Vector3(0.6, 0.8, -0.6)), 1.4, 30)
		s.drop(v, s.dir(Vector3(0.6, 0.0, 0.5)) * 1.0, s.dir(Vector3.BACK) * -1.0))
	s.cam.lead = 1.0
	s.cam.shot(0, Vector3(-1.85, 1, -0.72), Vector3(0, 1.16, -0.41), 55)
	s.cam.shot(0.44, Vector3(-2.01, 0.94, -0.39), Vector3(0, 1.43, -0.42), 57)
	s.cam.shot(1.04, Vector3(-1.65, 0.97, -0.11), Vector3(0, 1.19, -0.35), 54)
	s.cam.shot(1.78, Vector3(-1.38, 1, 0.24), Vector3(0, 1.2, -0.3), 49)
	s.cam.shot(2.7, Vector3(-1.8, 0.92, 0.48), Vector3(0, 0.89, -0.2), 54)


## Splitting wood: he's the block.
static func _axe_log(c: ExecContext) -> void:
	var s: CineStage = c.stage
	var a: Puppet = c.a
	var v: Puppet = c.v
	s.length = 2.7
	a.track.key(0.0, _carry(c, {&"root": Vector3(-0.2, 0.0, -1.2)}))
	a.track.walk(0.0, 0.5, Vector3(-0.42, 0.0, -0.36), 0.0, 0.5, 0.95)
	a.track.move(0.2, 0.62, {&"yaw": 32.0, &"hand_r": Vector3(-0.05, 1.86, -0.06), &"tool": CineTool.point(Vector3(0.0, 0.75, 0.6), Vector3(0.0, 0.5, -0.85)), &"bend": Vector3(-18.0, 0.0, 0.0)}, &"io")
	a.track.move(0.68, 0.84, {&"tool": CineTool.press(v.ref(&"chest", Vector3(0.02, 0.16, -0.08)), Vector3(0.1, -1.0, 0.1), -0.03, Vector3(0.0, 0.35, 1.0)), &"hand_r": Vector3(-0.02, 0.8, 0.4), &"bend": Vector3(54.0, 0.0, 0.0), &"hips_r": Vector3(18.0, 0.0, 0.0), &"hips": Vector3(0.0, 0.74, -0.08)}, &"in")
	a.track.move(1.35, 1.6, {&"hand_r": Vector3(-0.08, 1.05, 0.3), &"tool": CineTool.point(Vector3(0.1, -0.4, 1.0), Vector3(0.1, 0.9, 0.5)), &"bend": Vector3(10.0, 0.0, 0.0), &"hips_r": Vector3(2.0, 0.0, 0.0), &"hips": Vector3(0.0, 0.92, 0.0)}, &"out")
	a.track.move(1.8, 2.3, {&"hand_r": Vector3(-0.18, 0.96, 0.22), &"tool": CineTool.point(Vector3(0.0, -0.5, 1.0), Vector3(0.7, 0.75, 0.1)), &"bend": Vector3(3.0, 0.0, 0.0)})
	v.track.key(0.0, ExecKit.on_face({&"root": Vector3(0.0, 0.0, -0.35)}))
	v.track.move(0.05, 0.6, {&"root": Vector3(0.0, 0.0, -0.2), &"hand_l": Vector3(0.24, 0.05, 0.82), &"foot_r": Vector3(-0.26, 0.02, -0.66), &"bend": Vector3(-14.0, 6.0, 0.0)})
	v.track.move(0.84, 0.94, {&"bend": Vector3(-26.0, 0.0, 0.0), &"neck_r": Vector3(-24.0, 0.0, 0.0), &"head_r": Vector3(-24.0, 0.0, 0.0), &"foot_l": Vector3(0.16, 0.3, -0.8), &"foot_r": Vector3(-0.2, 0.26, -0.8), &"hand_l": Vector3(0.44, 0.16, 0.5), &"hand_r": Vector3(-0.44, 0.16, 0.5)}, &"out")
	v.track.move(0.98, 1.25, {&"bend": Vector3(-4.0, 0.0, 0.0), &"neck_r": Vector3(-6.0, 20.0, 0.0), &"head_r": Vector3(-6.0, 34.0, 0.0), &"foot_l": Vector3(0.16, 0.02, -0.98), &"foot_r": Vector3(-0.2, 0.02, -0.94), &"tremble": 6.0}, &"in")
	s.at(0.68, func() -> void: s.sound(&"axe_swing", a.point(&"head"), 1.0))
	s.contact(0.84, func() -> void:
		s.sound(&"axe_embed", v.point(&"chest"), 3.0)
		s.sound(&"clinch_crunch", v.point(&"chest"), 1.0)
		s.kill(v, &"chest", Vector3.DOWN, DamageInfo.Type.BLADE, &"death_choke")
		s.wound(v, &"chest", v.point(&"chest", Vector3(0.02, 0.16, -0.12)), Vector3.UP, 0.07, 1.6)
		s.punch(0.13, 1.1, Vector3(1.0, 1.0, 0.22))
		s.open_wound(v, &"chest", Vector3(0.02, 0.16, -0.13), Vector3(0.2, 0.2, -1.0), 1.0, 1.8))
	s.slow(0.85, 0.32, 0.45)
	s.at(1.4, func() -> void:
		s.sound(&"axe_wrench", v.point(&"chest"), 2.0)
		Gore.spray(v.point(&"chest", Vector3(0.0, 0.16, -0.12)), s.dir(Vector3(-0.3, 1.0, -0.4)), 1.5, 34)
		s.drop(v))
	s.cam.lead = 1.0
	s.tight = true
	s.cam.shot(0, Vector3(1.71, 0.84, 1.29), Vector3(-0.12, 0.83, -0.33), 55)
	s.cam.shot(0.68, Vector3(1.94, 0.89, 0.49), Vector3(-0.12, 1.05, -0.11), 64, -3)
	s.cam.shot(0.94, Vector3(1.54, 0.93, 0.06), Vector3(-0.09, 0.67, 0.09), 56, -1)
	s.cam.shot(1.27, Vector3(1.14, 0.86, -0.05), Vector3(-0.06, 0.48, 0.16), 47)
	s.cam.shot(1.91, Vector3(1.65, 0.55, 0.61), Vector3(-0.16, 0.86, -0.04), 55)
	s.cam.shot(2.65, Vector3(2.02, 0.48, 1.04), Vector3(-0.16, 0.82, -0.06), 56)


# ------------------------------------------------------------------ the cleaver

## Collarbone, arm, throat: quick, like he does it all day.
static func _cleaver_butcher(c: ExecContext) -> void:
	var s: CineStage = c.stage
	var a: Puppet = c.a
	var v: Puppet = c.v
	s.length = 2.8
	ExecKit.close_in(c, CinePose.stand({&"look": v.ref(&"head")}), -0.64, 0.34)
	a.track.move(0.06, 0.34, {&"hand_l": v.ref(&"head", Vector3(0.02, 0.2, 0.0)), &"fist_l": 0.7, &"bend": Vector3(10.0, 0.0, 0.0), &"hips": Vector3(0.0, 0.92, 0.0)}, &"hit")
	var up: Dictionary = {&"hand_r": Vector3(-0.3, 1.58, 0.02), &"tool": CineTool.point(Vector3(0.1, 0.5, 0.8), Vector3(-0.1, 0.9, -0.4)), &"bend": Vector3(2.0, -16.0, 0.0)}
	a.track.move(0.12, 0.42, up, &"io")
	a.track.move(0.44, 0.54, {&"tool": CineTool.press(v.ref(&"neck", Vector3(0.09, -0.03, 0.02)), Vector3(0.15, -1.0, 0.2), -0.02, Vector3(0.35, 0.25, 1.0)), &"hand_r": Vector3(-0.2, 1.2, 0.3), &"bend": Vector3(20.0, 8.0, 0.0)}, &"in")
	a.track.move(0.66, 0.84, up, &"out")
	a.track.move(0.88, 0.98, {&"hand_r": Vector3(-0.3, 0.98, 0.42), &"tool": CineTool.point(Vector3(0.1, -1.0, 0.3), Vector3(0.1, 0.25, 1.0)), &"bend": Vector3(26.0, 4.0, 0.0)}, &"in")
	# Across the throat, back-handed.
	a.track.move(1.08, 1.32, {&"hand_r": Vector3(0.26, 1.24, 0.24), &"tool": CineTool.point(Vector3(-0.9, 0.0, 0.5), Vector3(0.5, 0.2, 0.9)), &"bend": Vector3(12.0, 26.0, 0.0)}, &"io")
	a.track.move(1.36, 1.5, {&"hand_r": Vector3(-0.42, 1.28, 0.36), &"tool": CineTool.point(Vector3(-0.8, 0.1, -0.5), Vector3(-0.5, 0.3, 0.8)), &"bend": Vector3(4.0, -24.0, 0.0)}, &"in")
	a.track.move(1.9, 2.15, {&"hand_l": Vector3(0.32, 1.1, 0.42), &"fist_l": 0.1}, &"out")
	a.track.move(2.1, 2.5, {&"hand_r": Vector3(-0.28, 0.92, 0.16), &"tool": CineTool.point(Vector3(0.0, -0.8, 0.6), Vector3(0.0, 0.5, 0.8)), &"bend": Vector3(3.0, 0.0, 0.0), &"hand_l": Vector3(0.3, 0.88, 0.1)})
	v.track.key(0.0, CinePose.kneel({&"yaw": 180.0}))
	v.track.move(0.34, 0.5, {&"head_r": Vector3(-14.0, 0.0, 0.0), &"hand_l": Vector3(0.36, 0.95, 0.3), &"hand_r": Vector3(-0.36, 0.95, 0.3), &"elbow_l": null, &"elbow_r": null, &"fist_l": 0.0, &"fist_r": 0.0}, &"out")
	v.track.move(0.54, 0.64, {&"bend": Vector3(12.0, 0.0, -14.0), &"hips": Vector3(0.0, 0.47, -0.03)}, &"out")
	v.track.move(0.98, 1.08, {&"bend": Vector3(18.0, 0.0, -20.0), &"tremble": 7.0}, &"out")
	v.track.move(1.12, 1.34, {&"bend": Vector3(-8.0, 0.0, 0.0), &"neck_r": Vector3(-20.0, 0.0, 0.0), &"head_r": Vector3(-28.0, 0.0, 0.0)}, &"io")
	v.track.move(1.52, 1.85, {&"hand_r": v.ref(&"neck", Vector3(-0.02, 0.04, 0.08)), &"fist_r": 0.6, &"tremble": 8.0}, &"out")
	s.at(0.34, func() -> void: s.sound(&"clinch_grab", v.point(&"head")))
	s.at(0.45, func() -> void: s.sound(&"cleaver_swing", a.point(&"head")))
	s.at(0.54, func() -> void:
		s.sound(&"cleaver_chop", v.point(&"neck"), 3.0)
		s.wound(v, &"chest", v.point(&"neck", Vector3(0.1, -0.03, 0.03)), s.dir(Vector3(0.3, 1.0, -0.4)), 0.05, 1.2)
		v.enemy.vocal(&"death_scream")
		v.hit(Vector3.DOWN, 0.8)
		s.punch(0.06, 0.5)
		s.open_wound(v, &"neck", Vector3(0.1, -0.03, 0.03), Vector3(0.3, 1.0, 0.4), 0.7, 2.0))
	s.at(0.89, func() -> void: s.sound(&"cleaver_swing", a.point(&"head")))
	s.at(0.98, func() -> void:
		s.sound(&"cleaver_chop", v.point(&"chest"), 3.0)
		s.cut_off(v, &"forearm_L", s.dir(Vector3(-0.5, 0.25, 0.9)) * 2.6)
		s.open_wound(v, &"upper_arm.L", Vector3(0.0, -0.24, 0.0), Vector3(0.3, -0.6, 0.6), 0.8, 1.8)
		s.punch(0.06, 0.5))
	s.at(1.38, func() -> void: s.sound(&"cleaver_swing", a.point(&"head"), 1.0))
	s.at(1.45, func() -> void:
		s.sound(&"cleaver_rip", v.point(&"neck"), 3.0)
		s.kill(v, &"head", s.dir(Vector3.RIGHT), DamageInfo.Type.BLADE, &"death_choke")
		Gore.spray(v.point(&"neck", Vector3(0.0, 0.04, 0.08)), s.dir(Vector3(-1.0, 0.3, -0.7)), 1.6, 40)
		s.punch(0.1, 0.8, Vector3(0.9, 1.0, 0.2))
		s.open_wound(v, &"neck", Vector3(0.0, 0.04, 0.09), Vector3(0.0, 0.3, 1.0), 1.5, 1.4))
	s.slow(1.46, 0.3, 0.5)
	s.at(2.08, func() -> void: s.drop(v, s.dir(Vector3(0.2, 0.0, -0.3)), s.dir(Vector3.RIGHT) * -1.4))
	s.cam.lead = 1.0
	s.cam.shot(0, Vector3(1.35, 1.25, -0.9), Vector3(0.0, 1.15, -0.2), 52.0)
	s.cam.shot(1.0, Vector3(1.3, 1.1, -0.4), Vector3(0.0, 1.1, -0.2), 52.0)
	s.cam.shot(1.75, Vector3(1.0, 1.05, 0.15), Vector3(0.0, 1.2, -0.2), 48.0)
	s.cam.shot(2.6, Vector3(1.4, 0.95, 0.3), Vector3(0.0, 0.9, -0.1), 54.0)


## Edge on into the top of his skull, and left there a moment.
static func _cleaver_crown(c: ExecContext) -> void:
	var s: CineStage = c.stage
	var a: Puppet = c.a
	var v: Puppet = c.v
	s.length = 2.6
	ExecKit.close_in(c, CinePose.stand({&"look": v.ref(&"head")}), -0.62, 0.36)
	a.track.move(0.06, 0.36, {&"hand_l": v.ref(&"neck", Vector3(0.0, 0.03, 0.05)), &"fist_l": 0.75, &"bend": Vector3(10.0, 4.0, 0.0), &"hips": Vector3(0.0, 0.93, 0.0)}, &"hit")
	a.track.move(0.2, 0.68, {&"hand_r": Vector3(-0.26, 1.74, -0.02), &"tool": CineTool.point(Vector3(0.05, 0.6, 0.7), Vector3(0.0, 0.8, -0.6)), &"bend": Vector3(-4.0, -18.0, 0.0)}, &"io")
	a.track.move(0.76, 0.87, {&"tool": CineTool.press(v.ref(&"head", Vector3(-0.01, 0.17, 0.05)), Vector3(0.05, -1.0, 0.2), -0.03, Vector3(0.1, 0.3, 1.0)), &"hand_r": Vector3(-0.12, 1.4, 0.3), &"bend": Vector3(18.0, 6.0, 0.0)}, &"in")
	a.track.move(1.5, 1.72, {&"hand_r": Vector3(-0.3, 1.3, 0.12), &"tool": CineTool.point(Vector3(0.1, -0.2, 1.0), Vector3(0.0, 0.9, 0.2)), &"bend": Vector3(2.0, -20.0, 0.0), &"hand_l": Vector3(0.24, 1.18, 0.56), &"fist_l": 0.0}, &"out")
	a.track.move(1.9, 2.3, {&"hand_r": Vector3(-0.28, 0.92, 0.16), &"tool": CineTool.point(Vector3(0.0, -0.8, 0.6), Vector3(0.0, 0.5, 0.8)), &"bend": Vector3(3.0, 0.0, 0.0), &"hand_l": Vector3(0.3, 0.88, 0.1)})
	v.track.key(0.0, CinePose.kneel({&"yaw": 180.0}))
	v.track.move(0.36, 0.6, {&"hips": Vector3(0.0, 0.6, 0.04), &"bend": Vector3(-6.0, 0.0, 0.0), &"head_r": Vector3(-10.0, 0.0, 0.0), &"hand_l": a.ref(&"forearm.L", Vector3(0.0, 0.0, 0.0)), &"hand_r": a.ref(&"forearm.L", Vector3(0.0, 0.0, 0.05)), &"elbow_l": null, &"elbow_r": null, &"fist_l": 0.8, &"fist_r": 0.8}, &"out")
	v.track.move(0.87, 1.0, {&"hips": Vector3(0.0, 0.5, 0.0), &"hand_l": Vector3(0.36, 0.6, 0.1), &"hand_r": Vector3(-0.36, 0.6, 0.1), &"fist_l": 0.0, &"fist_r": 0.0, &"tremble": 12.0}, &"out")
	v.track.move(1.0, 1.45, {&"tremble": 1.0, &"head_r": Vector3(-4.0, 0.0, 6.0)})
	s.at(0.36, func() -> void:
		s.sound(&"clinch_grab", v.point(&"neck"))
		v.enemy.vocal(&"death_choke")
		v.hit(s.dir(Vector3.BACK), 0.6))
	s.at(0.76, func() -> void: s.sound(&"cleaver_swing", a.point(&"head"), 1.0))
	s.at(0.87, func() -> void:
		s.sound(&"cleaver_embed", v.point(&"head"), 4.0)
		s.sound(&"exec_skull", v.point(&"head"), -1.0)
		s.kill(v, &"head", Vector3.DOWN, DamageInfo.Type.BLADE)
		s.wound(v, &"head", v.point(&"head", Vector3(0.0, 0.17, 0.08)), s.dir(Vector3(0.0, 1.0, -0.6)), 0.05, 1.2)
		s.punch(0.14, 1.0, Vector3(1.0, 1.0, 0.2))
		s.open_wound(v, &"head", Vector3(0.0, 0.15, 0.09), Vector3(0.0, 0.5, 1.0), 0.9, 1.8))
	s.slow(0.88, 0.3, 0.55)
	s.at(1.54, func() -> void:
		s.sound(&"cleaver_rip", v.point(&"head"), 2.0)
		Gore.spray(v.point(&"head", Vector3(0.0, 0.17, 0.05)), s.dir(Vector3(-0.4, 0.8, -0.8)), 1.4, 32)
		s.drop(v, s.dir(Vector3.BACK) * 1.6, s.dir(Vector3.RIGHT) * -1.8))
	s.cam.lead = 1.0
	s.cam.shot(0, Vector3(-1.72, 1.23, -0.62), Vector3(0, 1.21, -0.34), 53)
	s.cam.shot(0.72, Vector3(-1.88, 1.19, -0.26), Vector3(0, 1.46, -0.32), 55)
	s.cam.shot(1.12, Vector3(-1.52, 1.16, -0.12), Vector3(0, 1.32, -0.22), 50)
	s.cam.shot(1.52, Vector3(-1.24, 1.12, 0.02), Vector3(0, 1.3, -0.2), 46)
	s.cam.shot(2.42, Vector3(-1.76, 1, 0.28), Vector3(0, 0.95, -0.1), 55)


## From behind: his head back by the hair, the edge drawn across.
static func _cleaver_throat(c: ExecContext) -> void:
	var s: CineStage = c.stage
	var a: Puppet = c.a
	var v: Puppet = c.v
	s.length = 2.7
	ExecKit.close_in(c, CinePose.stand({&"look": v.ref(&"head")}), -0.34, 0.4, 0.0, -1.0)
	a.track.move(0.08, 0.42, {&"hand_l": v.ref(&"head", Vector3(0.0, 0.18, 0.08)), &"fist_l": 0.7, &"bend": Vector3(16.0, 0.0, 0.0), &"hips": Vector3(0.0, 0.93, -0.06), &"hips_r": Vector3(6.0, 0.0, 0.0)}, &"hit")
	a.track.move(0.2, 0.66, {&"hand_r": Vector3(0.02, 1.24, 0.44), &"tool": CineTool.press(v.ref(&"neck", Vector3(0.06, 0.03, 0.07)), Vector3(0.2, 0.1, -1.0), 0.0, Vector3(1.0, 0.1, 0.2)), &"elbow_r": Vector3(-1.0, 0.0, 0.6)}, &"io")
	a.track.move(0.95, 1.12, {&"tool": CineTool.press(v.ref(&"neck", Vector3(-0.12, 0.03, 0.05)), Vector3(0.5, 0.1, -1.0), -0.01, Vector3(1.0, 0.2, 0.5)), &"bend": Vector3(12.0, -16.0, 0.0)}, &"in")
	a.track.move(1.12, 1.3, {&"hand_r": Vector3(-0.44, 1.2, 0.3), &"tool": CineTool.point(Vector3(-0.6, 0.0, 0.7), Vector3(-0.5, 0.5, 0.7)), &"elbow_r": null}, &"out")
	a.track.move(1.95, 2.2, {&"hand_l": Vector3(0.24, 1.2, 0.5), &"fist_l": 0.0}, &"out")
	a.track.move(2.1, 2.5, {&"hand_r": Vector3(-0.28, 0.92, 0.16), &"tool": CineTool.point(Vector3(0.0, -0.8, 0.6), Vector3(0.0, 0.5, 0.8)), &"bend": Vector3(3.0, 0.0, 0.0), &"hips_r": Vector3.ZERO, &"hand_l": Vector3(0.3, 0.88, 0.1)})
	v.track.key(0.0, CinePose.kneel())
	v.track.move(0.42, 0.62, {&"bend": Vector3(-14.0, 0.0, 0.0), &"neck_r": Vector3(-18.0, 0.0, 0.0), &"head_r": Vector3(-26.0, 0.0, 0.0), &"hand_l": Vector3(0.34, 0.95, 0.24), &"hand_r": Vector3(-0.34, 0.95, 0.24), &"elbow_l": null, &"elbow_r": null, &"fist_l": 0.0, &"fist_r": 0.0, &"tremble": 3.0}, &"out")
	v.track.move(1.12, 1.4, {&"hand_l": v.ref(&"neck", Vector3(0.03, 0.02, 0.09)), &"hand_r": v.ref(&"neck", Vector3(-0.03, 0.0, 0.1)), &"fist_l": 0.6, &"fist_r": 0.6, &"head_r": Vector3(-34.0, 0.0, 0.0), &"tremble": 8.0}, &"out")
	s.at(0.42, func() -> void:
		s.sound(&"clinch_grab", v.point(&"head"))
		v.hit(s.dir(Vector3.FORWARD), 0.6)
		v.enemy.vocal(&"enemy_pain"))
	s.at(1.05, func() -> void:
		s.sound(&"cleaver_rip", v.point(&"neck"), 3.0)
		s.kill(v, &"head", s.dir(Vector3.RIGHT), DamageInfo.Type.BLADE, &"death_choke")
		Gore.spray(v.point(&"neck", Vector3(0.0, 0.04, 0.08)), s.dir(Vector3(0.0, 0.3, 1.0)), 1.7, 44)
		s.punch(0.09, 0.6)
		s.open_wound(v, &"neck", Vector3(0.05, 0.04, 0.08), Vector3(0.5, 0.35, 1.0), 1.5, 2.0)
		s.open_wound(v, &"neck", Vector3(-0.04, 0.04, 0.08), Vector3(-0.3, 0.2, 1.0), 1.1, 1.7))
	s.slow(1.06, 0.3, 0.6)
	s.at(2.0, func() -> void: s.drop(v, s.dir(Vector3.BACK) * 0.9, s.dir(Vector3.RIGHT) * 1.6))
	s.cam.shot(0, Vector3(0.75, 1.05, 1.45), Vector3(0.0, 1.25, -0.1), 48.0)
	s.cam.shot(1.0, Vector3(0.5, 0.98, 1.25), Vector3(0.0, 1.28, -0.05), 44.0)
	s.cam.shot(1.9, Vector3(0.75, 0.85, 1.5), Vector3(0.0, 1.15, -0.05), 48.0)
	s.cam.shot(2.6, Vector3(1.0, 0.8, 1.6), Vector3(0.0, 0.9, 0.0), 54.0)


## A knee in his back and the edge into his neck, twice.
static func _cleaver_spine(c: ExecContext) -> void:
	var s: CineStage = c.stage
	var a: Puppet = c.a
	var v: Puppet = c.v
	s.length = 2.7
	a.track.key(0.0, CinePose.stand({&"root": Vector3(-0.15, 0.0, -1.2), &"look": v.ref(&"head")}))
	a.track.walk(0.0, 0.42, Vector3(-0.2, 0.0, -0.3), 0.0, 0.5, 0.92)
	# Down on him: the left knee between his shoulders.
	a.track.move(0.3, 0.56, {&"yaw": 14.0, &"hips": Vector3(0.0, 0.56, -0.12), &"hips_r": Vector3(14.0, 0.0, 0.0), &"bend": Vector3(24.0, 0.0, 0.0), &"foot_r": Vector3(-0.3, 0.0, 0.16), &"foot_l": Vector3(0.14, 0.02, -0.55), &"toe_l": Vector3(66.0, 0.0, 0.0)}, &"in")
	a.track.move(0.3, 0.58, {&"hand_l": v.ref(&"head", Vector3(0.0, 0.14, -0.08)), &"fist_l": 0.5}, &"io")
	var up: Dictionary = {&"hand_r": Vector3(-0.28, 1.2, 0.1), &"tool": CineTool.point(Vector3(0.05, 0.4, 0.9), Vector3(0.0, 0.9, -0.5)), &"chest_r": Vector3(-12.0, -14.0, 0.0)}
	var down: Dictionary = {&"tool": CineTool.press(v.ref(&"neck", Vector3(0.0, 0.03, -0.05)), Vector3(0.05, -1.0, 0.05), -0.02, Vector3(0.5, 0.2, 1.0)), &"hand_r": Vector3(-0.1, 0.5, 0.5), &"chest_r": Vector3(16.0, 6.0, 0.0)}
	a.track.move(0.4, 0.74, up, &"io")
	a.track.move(0.78, 0.88, down, &"in")
	a.track.move(1.0, 1.24, up, &"out")
	a.track.move(1.28, 1.38, down, &"in")
	a.track.move(1.95, 2.45, {&"hips": Vector3(0.0, 0.94, 0.0), &"hips_r": Vector3.ZERO, &"bend": Vector3(4.0, 0.0, 0.0), &"chest_r": Vector3.ZERO, &"hand_r": Vector3(-0.28, 0.92, 0.16), &"tool": CineTool.point(Vector3(0.0, -0.8, 0.6), Vector3(0.0, 0.5, 0.8)), &"hand_l": Vector3(0.3, 0.88, 0.1), &"foot_l": Vector3(0.18, 0.0, -0.2), &"toe_l": Vector3(0.0, 10.0, 0.0), &"foot_r": Vector3(-0.2, 0.0, 0.1)})
	v.track.key(0.0, ExecKit.on_face({&"root": Vector3(0.0, 0.0, -0.35)}))
	v.track.move(0.56, 0.66, {&"hips": Vector3(0.0, 0.12, 0.0), &"head_r": Vector3(6.0, 40.0, 0.0), &"tremble": 3.0}, &"out")
	v.track.move(0.88, 0.96, {&"foot_l": Vector3(0.16, 0.26, -0.82), &"hand_l": Vector3(0.46, 0.14, 0.5), &"hand_r": Vector3(-0.46, 0.14, 0.5)}, &"out")
	v.track.move(1.0, 1.2, {&"foot_l": Vector3(0.16, 0.02, -0.98), &"hand_l": Vector3(0.4, 0.05, 0.5), &"hand_r": Vector3(-0.42, 0.05, 0.5), &"tremble": 8.0}, &"in")
	s.at(0.56, func() -> void:
		s.sound(&"clinch_knee", v.point(&"chest"))
		v.enemy.vocal(&"enemy_pain")
		s.punch(0.04, 0.35))
	s.at(0.88, func() -> void:
		s.sound(&"cleaver_chop", v.point(&"neck"), 3.0)
		s.wound(v, &"chest", v.point(&"neck", Vector3(0.0, 0.03, -0.07)), Vector3.UP, 0.05, 1.3)
		v.enemy.vocal(&"death_scream")
		s.punch(0.07, 0.6)
		s.open_wound(v, &"neck", Vector3(0.0, 0.03, -0.08), Vector3(0.3, 0.2, -1.0), 0.8, 1.6))
	s.at(1.38, func() -> void:
		s.sound(&"cleaver_chop", v.point(&"neck"), 4.0)
		s.sound(&"clinch_crunch", v.point(&"neck"))
		s.behead(v, s.dir(Vector3(0.25, 0.3, 1.0)) * 2.6, false, DamageInfo.Type.BLADE)
		s.punch(0.13, 0.9, Vector3(1.0, 1.0, 0.2))
		s.open_wound(v, &"neck", Vector3(0.0, 0.08, 0.0), Vector3(0.0, 1.0, -0.2), 1.3, 1.6))
	s.slow(1.39, 0.3, 0.45)
	s.at(1.75, func() -> void: s.drop(v))
	s.cam.shot(0, Vector3(1.46, 0.74, 1.63), Vector3(0, 0.75, -0.05), 55)
	s.cam.shot(1.31, Vector3(1.16, 0.65, 1.42), Vector3(0, 0.56, 0.12), 54)
	s.cam.shot(2.58, Vector3(1.52, 0.85, 1.66), Vector3(0, 0.75, 0), 55)
