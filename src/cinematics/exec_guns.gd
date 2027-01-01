class_name ExecGuns
extends RefCounted
## Executions with the gun in the operative's hands (docs/design.md §5.10).

static func moves() -> Array[ExecMove]:
	var g: ExecMove.Pillar = ExecMove.Pillar.GUN
	return [
		ExecMove.make(&"pistol_chin", g, _sidearm, _pistol_chin),
		ExecMove.make(&"pistol_three", g, _semi_sidearm, _pistol_three),
		ExecMove.make(&"pistol_nape", g, _sidearm_behind, _pistol_nape),
		ExecMove.make(&"magnum_brow", g, _magnum, _magnum_brow, 2.0),
		ExecMove.make(&"slagger_core", g, _slagger, _slagger_core),
		ExecMove.make(&"smg_zipper", g, _smg, _smg_zipper),
		ExecMove.make(&"shotgun_boot", g, _shotgun, _shotgun_boot),
		ExecMove.make(&"shotgun_lift", g, _can_lift, _shotgun_lift),
		ExecMove.make(&"rifle_butt", g, _rifle, _rifle_butt),
		ExecMove.make(&"rifle_brow", g, _rifle, _rifle_brow),
		ExecMove.make(&"long_back", g, _long_behind, _long_back),
		ExecMove.make(&"heavy_club", g, _heavy, _heavy_club),
		ExecMove.make(&"mg_shred", g, _mg, _mg_shred, 2.0),
		ExecMove.make(&"bolter_verdict", g, _bolter, _bolter_verdict, 2.0),
		ExecMove.make(&"amr_halve", g, _amr, _amr_halve),
		ExecMove.make(&"m32_gift", g, _m32, _m32_gift, 2.0),
		ExecMove.make(&"flame_pyre", g, _flame, _flame_pyre, 3.0),
		ExecMove.make(&"ironstave_stake", g, _bow, _ironstave_stake, 3.0),
	]


# ------------------------------------------------------------------ who carries what

static func _on_knees(c: ExecContext) -> bool:
	return not c.prone and not c.behind


static func _sidearm(c: ExecContext) -> bool:
	return ExecKit.one_handed(c) and _on_knees(c) and ExecKit.gun_id(c) != &"slagger"


static func _sidearm_behind(c: ExecContext) -> bool:
	return ExecKit.one_handed(c) and c.behind and not c.prone and ExecKit.gun_id(c) != &"slagger"


static func _semi_sidearm(c: ExecContext) -> bool:
	return _sidearm(c) and ExecKit.gun_id(c) != &"magnum44"


static func _magnum(c: ExecContext) -> bool:
	return ExecKit.gun_id(c) == &"magnum44" and _on_knees(c)


static func _slagger(c: ExecContext) -> bool:
	return ExecKit.gun_id(c) == &"slagger" and not c.prone


static func _smg(c: ExecContext) -> bool:
	return c.gun_is(WeaponData.WeaponClass.HANDGUN) and not c.gun.sidearm and _on_knees(c)


static func _shotgun(c: ExecContext) -> bool:
	return c.gun_is(WeaponData.WeaponClass.SHOTGUN) and _on_knees(c)


static func _can_lift(c: ExecContext) -> bool:
	return _shotgun(c) and c.room(-2.15, 0.55, 2.23)


static func _rifle(c: ExecContext) -> bool:
	return c.gun_is(WeaponData.WeaponClass.RIFLE) and _on_knees(c)


static func _long_behind(c: ExecContext) -> bool:
	return ExecKit.long_gun(c) and (c.behind or c.prone)


static func _heavy(c: ExecContext) -> bool:
	return c.gun_is(WeaponData.WeaponClass.HEAVY) and not c.prone


static func _mg(c: ExecContext) -> bool:
	return ExecKit.gun_id(c) == &"mg42" and not c.prone


static func _bolter(c: ExecContext) -> bool:
	return ExecKit.gun_id(c) == &"bolter" and not c.prone


static func _amr(c: ExecContext) -> bool:
	return ExecKit.gun_id(c) in [&"kestrel", &"rail_carbine", &"splinter", &"fenrir", &"hati"] and not c.prone


static func _m32(c: ExecContext) -> bool:
	return ExecKit.gun_id(c) == &"m32" and not c.prone


static func _flame(c: ExecContext) -> bool:
	return c.gun != null and c.gun.fuel != null and _on_knees(c)


static func _bow(c: ExecContext) -> bool:
	return c.gun != null and c.gun.bow != null and _on_knees(c)


# ------------------------------------------------------------------ sidearms

## Left hand takes him by the hair and pulls his head back; the muzzle goes in
## under his chin; the top of his head goes.
static func _pistol_chin(c: ExecContext) -> void:
	var s: CineStage = c.stage
	var a: Puppet = c.a
	var v: Puppet = c.v
	s.length = 2.35
	a.track.key(0.0, CinePose.stand({&"root": Vector3(0.0, 0.0, -1.15), &"look": v.ref(&"head", Vector3(0.0, 0.1, 0.0))}))
	a.track.move(0.05, 0.34, {&"root": Vector3(0.02, 0.0, -0.62)}, &"out")
	a.track.step(0.05, 0.3, &"foot_l", Vector3(0.16, 0.0, 0.2))
	a.track.move(0.0, 0.36, {&"hips": Vector3(0.0, 0.93, 0.02), &"bend": Vector3(16.0, 8.0, 0.0), &"hips_r": Vector3(4.0, -10.0, 0.0)})
	# The hair.
	a.track.move(0.05, 0.36, {&"hand_l": v.ref(&"head", Vector3(-0.02, 0.2, -0.04)), &"fist_l": 0.15}, &"hit")
	a.track.key(0.44, {&"fist_l": 0.95})
	a.track.move(0.44, 0.66, {&"bend": Vector3(6.0, 14.0, -3.0), &"hips": Vector3(0.0, 0.95, -0.02)}, &"out")
	# The gun.
	a.track.move(0.3, 0.72, {&"hand_r": Vector3(-0.16, 1.02, 0.3)})
	a.track.move(0.34, 0.74, {&"tool": CineTool.press(v.ref(&"head", Vector3(0.0, 0.0, 0.07)), Vector3(0.12, 0.8, 0.55), 0.005, Vector3(0.0, 0.5, -0.8))}, &"over")
	a.track.move(1.5, 1.9, {&"tool": CineTool.point(Vector3(0.1, -0.7, 0.7)), &"hand_r": Vector3(-0.26, 0.98, 0.24), &"bend": Vector3(4.0, 0.0, 0.0)})
	a.track.move(1.22, 1.5, {&"hand_l": Vector3(0.36, 1.0, 0.3), &"fist_l": 0.2}, &"out")
	v.track.key(0.0, CinePose.kneel({&"yaw": 180.0}))
	v.track.move(0.44, 0.62, {&"bend": Vector3(-14.0, 0.0, 0.0), &"neck_r": Vector3(-18.0, 0.0, 0.0), &"head_r": Vector3(-30.0, 0.0, 6.0), &"hips": Vector3(0.0, 0.54, 0.03)}, &"out")
	v.track.move(0.44, 0.7, {&"hand_l": a.ref(&"forearm.L", Vector3(0.0, 0.0, 0.0)), &"hand_r": Vector3(-0.32, 0.9, 0.3), &"elbow_l": null, &"elbow_r": null, &"fist_l": 0.8})
	v.track.key(0.8, {&"tremble": 0.0})
	v.track.key(1.0, {&"tremble": 3.0})
	# Open his fingers on impact and let the hand fall away before the
	# operative withdraws his arm. Otherwise it follows the elbow out of reach.
	v.track.move(1.16, 1.23, {&"fist_l": 0.08, &"tremble": 0.0}, &"out")
	v.track.move(1.17, 1.35, {&"hand_l": Vector3(0.36, 0.61, 0.18), &"hand_r": Vector3(-0.39, 0.63, 0.17)}, &"in")
	s.at(0.4, func() -> void:
		s.sound(&"clinch_grab", v.point(&"head"))
		v.hit(s.dir(Vector3.FORWARD), 0.6)
		v.enemy.vocal(&"enemy_pain"))
	s.contact(1.16, func() -> void:
		s.fire(a, 1.6)
		s.behead(v, s.dir(Vector3(0.1, 1.0, 0.35)) * 6.0, true)
		s.punch(0.09, 0.8)
		s.open_wound(v, &"neck", Vector3(0.0, 0.08, 0.0), Vector3(0.0, 1.0, 0.15), 1.1, 1.6))
	s.slow(1.17, 0.35, 0.45)
	s.at(1.36, func() -> void: s.drop(v, s.dir(Vector3(0.1, 0.0, 1.0)) * 1.1, s.dir(Vector3.RIGHT) * 1.4))
	s.cam.shot(0, Vector3(-1.5, 1.35, -1.25), Vector3(0.0, 1.15, -0.2), 52.0)
	s.cam.shot(1.1, Vector3(-1.15, 1.05, -0.85), Vector3(0.0, 1.25, -0.15), 44.0)
	s.cam.shot(1.9, Vector3(-1.5, 1.0, -1.0), Vector3(0.0, 0.8, 0.1), 50.0)


## A kick puts him on his back; a boot on his chest; one shell.
static func _shotgun_boot(c: ExecContext) -> void:
	var s: CineStage = c.stage
	var a: Puppet = c.a
	var v: Puppet = c.v
	s.length = 2.6
	var chest: CineRef = v.ref(&"chest", Vector3(0.0, 0.06, 0.13))
	a.track.key(0.0, CinePose.low_ready({&"root": Vector3(0.0, 0.0, -1.2), &"look": v.ref(&"head")}))
	a.track.move(0.02, 0.3, {&"root": Vector3(0.0, 0.0, -0.82)})
	a.track.move(0.05, 0.26, {&"hips": Vector3(0.0, 0.95, -0.06), &"bend": Vector3(-6.0, 0.0, 0.0), &"foot_r": Vector3(-0.1, 0.62, 0.22), &"toe_r": Vector3(-30.0, 0.0, 0.0)}, &"out")
	a.track.move(0.26, 0.38, {&"foot_r": chest, &"toe_r": Vector3(-75.0, 0.0, 0.0), &"hips": Vector3(0.0, 0.93, 0.08)}, &"in")
	# Down with him: the boot rides his chest to the floor.
	a.track.move(0.42, 0.8, {&"root": Vector3(0.0, 0.0, -0.42), &"hips": Vector3(0.0, 0.9, 0.1), &"bend": Vector3(22.0, 0.0, 0.0), &"toe_r": Vector3(0.0, -8.0, 0.0)})
	a.track.step(0.45, 0.78, &"foot_l", CineRef.at(Vector3(0.3, 0.0, -0.45)))
	a.track.move(0.55, 0.95, {&"hand_r": Vector3(-0.2, 1.06, 0.12), &"tool": CineTool.aim(v.ref(&"head", Vector3(0.0, 0.1, 0.05)))}, &"over")
	a.track.move(1.75, 2.2, {&"bend": Vector3(4.0, 0.0, 0.0), &"tool": CineTool.point(Vector3(0.3, -0.5, 0.8))})
	v.track.key(0.0, CinePose.kneel({&"yaw": 180.0}))
	v.track.move(0.36, 0.78, {
		&"root": Vector3(0.0, 0.0, 0.2),
		&"hips": Vector3(0.0, 0.13, 0.1), &"hips_r": Vector3(-86.0, 0.0, 0.0), &"bend": Vector3(4.0, 0.0, 0.0), &"neck_r": Vector3(14.0, 0.0, 0.0), &"head_r": Vector3(12.0, 0.0, 0.0),
		&"foot_l": Vector3(0.22, 0.0, 0.62), &"foot_r": Vector3(-0.24, 0.0, 0.5), &"toe_l": Vector3(-12.0, 20.0, 0.0), &"toe_r": Vector3(-8.0, -20.0, 0.0),
		&"hand_l": Vector3(0.36, 0.42, -0.5), &"hand_r": Vector3(-0.38, 0.4, -0.45), &"elbow_l": Vector3(1.0, -0.6, 0.0), &"elbow_r": Vector3(-1.0, -0.6, 0.0),
		&"fist_l": 0.1, &"fist_r": 0.1}, &"in")
	v.track.move(0.9, 1.15, {&"hand_l": v.ref(&"head", Vector3(0.1, 0.1, 0.24)), &"hand_r": v.ref(&"head", Vector3(-0.08, 0.06, 0.26)), &"tremble": 3.0})
	s.at(0.38, func() -> void:
		s.sound(&"dropkick_hit", v.point(&"chest"), -2.0)
		v.hit(s.dir(Vector3.BACK), 1.6)
		v.enemy.vocal(&"enemy_pain")
		s.punch(0.05, 0.5))
	s.at(0.78, func() -> void:
		s.sound(&"body_fall", v.point(&"chest"), 2.0)
		s.cam.shake(0.35))
	s.at(1.3, func() -> void:
		s.fire(a, 3.0)
		s.behead(v, s.dir(Vector3(0.0, 0.25, 1.0)) * 8.0, true)
		s.punch(0.11, 1.2)
		s.open_wound(v, &"neck", Vector3(0.0, 0.08, 0.0), Vector3(0.0, 1.0, 0.1), 1.0, 1.4))
	s.slow(1.31, 0.3, 0.4)
	s.at(1.5, func() -> void: s.drop(v))
	s.cam.shot(0, Vector3(1.91, 1.01, -0.8), Vector3(0, 1.01, -0.37), 55)
	s.cam.shot(0.85, Vector3(1.96, 0.76, 0.42), Vector3(0, 0.81, -0.08), 58)
	s.cam.shot(1.29, Vector3(1.77, 0.61, 0.9), Vector3(-0.05, 0.76, 0.05), 56)
	s.cam.shot(2.21, Vector3(1.82, 0.86, 1.29), Vector3(0, 0.73, 0.1), 55)


## Behind him: a hand on the crown pushes his head down, one round where the
## neck goes in.
static func _pistol_nape(c: ExecContext) -> void:
	var s: CineStage = c.stage
	var a: Puppet = c.a
	var v: Puppet = c.v
	s.length = 2.3
	ExecKit.close_in(c, CinePose.stand({&"look": v.ref(&"head")}), -0.6, 0.42, 0.05)
	a.track.move(0.1, 0.42, {&"hand_l": v.ref(&"head", Vector3(0.03, 0.2, -0.05)), &"fist_l": 0.4, &"bend": Vector3(14.0, 6.0, 0.0), &"hips": Vector3(0.0, 0.93, 0.0)}, &"hit")
	a.track.move(0.5, 0.74, {&"bend": Vector3(20.0, 10.0, 0.0)})
	a.track.move(0.35, 0.8, {&"hand_r": Vector3(-0.14, 1.16, 0.2), &"tool": CineTool.press(v.ref(&"head", Vector3(0.0, 0.04, -0.1)), Vector3(0.1, -0.5, 1.0), 0.01)}, &"over")
	a.track.move(1.35, 1.8, {&"tool": CineTool.point(Vector3(0.1, -0.8, 0.6)), &"hand_r": Vector3(-0.27, 0.96, 0.2), &"bend": Vector3(4.0, 0.0, 0.0), &"hand_l": Vector3(0.3, 0.9, 0.12)})
	v.track.key(0.0, CinePose.kneel())
	v.track.move(0.42, 0.7, {&"bend": Vector3(18.0, 0.0, 0.0), &"neck_r": Vector3(20.0, 0.0, 0.0), &"head_r": Vector3(24.0, 0.0, 0.0), &"tremble": 2.5}, &"out")
	s.at(0.44, func() -> void:
		s.sound(&"clinch_grab", v.point(&"head"))
		v.hit(s.dir(Vector3.BACK), 0.4))
	s.at(1.18, func() -> void:
		s.fire(a, 1.6)
		s.behead(v, s.dir(Vector3(0.05, 0.1, 1.0)) * 6.0, true)
		s.punch(0.09, 0.8)
		ExecKit.neck_fountain(c))
	s.slow(1.19, 0.32, 0.45)
	s.at(1.38, func() -> void: s.drop(v, s.dir(Vector3.BACK) * 1.3, s.dir(Vector3.RIGHT) * 2.0))
	s.cam.lead = -1.0
	s.cam.shot(0, Vector3(1.35, 0.95, 1.3), Vector3(0.0, 1.2, -0.15), 48.0)
	s.cam.shot(1.15, Vector3(1.15, 0.9, 0.95), Vector3(0.0, 1.2, -0.1), 44.0)
	s.cam.shot(2.0, Vector3(1.5, 0.7, 1.4), Vector3(0.0, 0.85, 0.0), 52.0)


## Two in the shoulders to open him up, then walks onto him for the third.
static func _pistol_three(c: ExecContext) -> void:
	var s: CineStage = c.stage
	var a: Puppet = c.a
	var v: Puppet = c.v
	s.length = 2.5
	a.track.key(0.0, CinePose.stand({&"root": Vector3(-0.1, 0.0, -1.35), &"look": v.ref(&"head")}))
	a.track.move(0.0, 0.26, {&"hand_r": Vector3(-0.12, 1.34, 0.52), &"tool": CineTool.aim(v.ref(&"chest", Vector3(0.14, 0.12, 0.1))), &"bend": Vector3(4.0, 14.0, 0.0)}, &"out")
	a.track.move(0.42, 0.56, {&"tool": CineTool.aim(v.ref(&"chest", Vector3(-0.14, 0.12, 0.1)))})
	a.track.walk(0.7, 1.3, Vector3(-0.1, 0.0, -0.72), 0.0, 0.4, 0.95)
	a.track.move(0.8, 1.32, {&"hand_r": Vector3(-0.12, 1.34, 0.36), &"tool": CineTool.press(v.ref(&"head", Vector3(0.0, 0.1, 0.11)), Vector3(0.1, -0.35, 1.0), 0.01)})
	a.track.move(1.85, 2.2, {&"tool": CineTool.point(Vector3(0.1, -0.8, 0.6)), &"hand_r": Vector3(-0.27, 0.96, 0.2), &"bend": Vector3(3.0, 0.0, 0.0)})
	v.track.key(0.0, CinePose.kneel({&"yaw": 180.0}))
	v.track.move(0.3, 0.42, {&"chest_r": Vector3(-6.0, -30.0, 6.0), &"hand_l": Vector3(0.38, 0.62, -0.1), &"elbow_l": null}, &"out")
	v.track.move(0.6, 0.74, {&"chest_r": Vector3(-8.0, 24.0, -6.0), &"hand_r": Vector3(-0.38, 0.6, -0.1), &"elbow_r": null}, &"out")
	v.track.move(0.8, 1.3, {&"chest_r": Vector3(4.0, 0.0, 0.0), &"hips": Vector3(0.0, 0.44, -0.08), &"head_r": Vector3(-14.0, 0.0, 0.0), &"tremble": 3.0})
	s.at(0.3, func() -> void:
		s.fire(a, 1.2)
		ExecKit.through(c, &"chest", Vector3(0.15, 0.12, 0.0), s.dir(Vector3.BACK), &"chest", 0.7)
		v.enemy.vocal(&"enemy_pain")
		s.punch(0.03, 0.35)
		s.open_wound(v, &"chest", Vector3(0.15, 0.12, 0.12), Vector3(0.3, 0.2, 1.0), 0.5, 1.4))
	s.at(0.6, func() -> void:
		s.fire(a, 1.2)
		ExecKit.through(c, &"chest", Vector3(-0.15, 0.12, 0.0), s.dir(Vector3.BACK), &"chest", 0.7)
		s.punch(0.03, 0.35)
		s.open_wound(v, &"chest", Vector3(-0.15, 0.12, 0.12), Vector3(-0.3, 0.2, 1.0), 0.5, 1.2))
	s.at(1.55, func() -> void:
		s.fire(a, 1.7)
		s.behead(v, s.dir(Vector3(0.05, 0.3, 1.0)) * 7.0, true)
		s.punch(0.1, 0.8)
		ExecKit.neck_fountain(c))
	s.slow(1.56, 0.32, 0.45)
	s.at(1.72, func() -> void: s.drop(v, s.dir(Vector3.BACK) * 1.8, s.dir(Vector3.LEFT) * -2.0))
	s.cam.lead = 1.0
	s.cam.shot(0, Vector3(-1.68, 1.44, -1.79), Vector3(0, 1.16, -0.45), 49)
	s.cam.shot(0.62, Vector3(-1.81, 1.3, -1.13), Vector3(-0.04, 1.17, -0.49), 48)
	s.cam.shot(1.17, Vector3(-1.56, 1.11, -0.34), Vector3(-0.04, 1.22, -0.35), 46, -2)
	s.cam.shot(1.55, Vector3(-1.27, 0.96, 0.08), Vector3(-0.05, 1.23, -0.3), 45)
	s.cam.shot(2.44, Vector3(-1.67, 0.82, 0.46), Vector3(0, 0.86, -0.07), 55)


## The .44: the muzzle in his brow bends him over backwards. No head after it.
static func _magnum_brow(c: ExecContext) -> void:
	var s: CineStage = c.stage
	var a: Puppet = c.a
	var v: Puppet = c.v
	s.length = 2.6
	ExecKit.close_in(c, CinePose.stand({&"look": v.ref(&"head")}), -0.78, 0.4)
	a.track.move(0.12, 0.44, {&"hand_r": Vector3(-0.12, 1.32, 0.36), &"tool": CineTool.press(v.ref(&"head", Vector3(0.0, 0.12, 0.11)), Vector3(0.12, -0.3, 1.0), 0.0), &"bend": Vector3(8.0, 16.0, 0.0)}, &"hit")
	a.track.move(0.5, 1.05, {&"root": Vector3(0.0, 0.0, -0.66), &"bend": Vector3(16.0, 18.0, 0.0), &"hips": Vector3(0.0, 0.92, 0.06)})
	a.track.move(1.42, 1.52, {&"hand_r": Vector3(-0.36, 1.62, 0.34), &"tool": CineTool.point(Vector3(-0.1, 0.9, 0.5), Vector3(0.0, 0.4, -0.9)), &"bend": Vector3(-4.0, 6.0, 0.0)}, &"out")
	a.track.move(1.85, 2.3, {&"hand_r": Vector3(-0.27, 0.96, 0.2), &"tool": CineTool.point(Vector3(0.1, -0.8, 0.6)), &"bend": Vector3(3.0, 0.0, 0.0)})
	v.track.key(0.0, CinePose.kneel({&"yaw": 180.0}))
	v.track.move(0.44, 1.05, {&"hips_r": Vector3(-8.0, 0.0, 0.0), &"bend": Vector3(-22.0, 0.0, 0.0), &"neck_r": Vector3(-16.0, 0.0, 0.0), &"head_r": Vector3(-18.0, 0.0, 0.0), &"hips": Vector3(0.0, 0.48, -0.02), &"tremble": 3.0})
	v.track.move(0.5, 0.9, {&"hand_l": Vector3(0.42, 0.95, 0.2), &"hand_r": Vector3(-0.42, 0.95, 0.2), &"elbow_l": null, &"elbow_r": null, &"fist_l": 0.0, &"fist_r": 0.0})
	s.at(0.44, func() -> void:
		s.sound(&"exec_flick", v.point(&"head"), 0.0)
		v.hit(s.dir(Vector3.BACK), 0.5))
	s.at(1.4, func() -> void:
		s.fire(a, 1.0)
		s.behead(v, s.dir(Vector3(0.0, 0.35, 1.0)) * 11.0, true)
		s.punch(0.13, 1.3)
		ExecKit.neck_fountain(c, 1.4, 1.8))
	s.slow(1.41, 0.25, 0.5)
	s.at(1.52, func() -> void: s.drop(v, s.dir(Vector3(0.0, 0.2, 1.0)) * 3.2, s.dir(Vector3.LEFT) * -3.0))
	s.cam.lead = -1.0
	s.cam.shot(0, Vector3(1.7, 1.09, -0.96), Vector3(0, 1.18, -0.38), 50)
	s.cam.shot(1.05, Vector3(1.38, 1.01, -0.45), Vector3(0, 1.23, -0.28), 46)
	s.cam.shot(1.53, Vector3(1.69, 0.95, -0.21), Vector3(0, 1.28, -0.14), 52)
	s.cam.shot(2.3, Vector3(1.91, 0.82, -0.41), Vector3(0, 0.96, 0.03), 55)


## The welder's gun: charged against his breastbone, let go, and he can look
## through himself.
static func _slagger_core(c: ExecContext) -> void:
	var s: CineStage = c.stage
	var a: Puppet = c.a
	var v: Puppet = c.v
	s.length = 2.7
	ExecKit.close_in(c, CinePose.stand({&"look": v.ref(&"head")}), -0.68, 0.42)
	a.track.move(0.12, 0.44, {&"hand_l": v.ref(&"chest", Vector3(0.12, 0.22, -0.02)), &"fist_l": 0.8, &"bend": Vector3(14.0, -4.0, 0.0), &"hips": Vector3(0.0, 0.91, 0.02)}, &"hit")
	a.track.move(0.3, 0.7, {&"hand_r": Vector3(-0.2, 0.98, 0.25), &"tool": CineTool.press(v.ref(&"chest", Vector3(-0.02, 0.06, 0.13)), Vector3(0.15, 0.05, 1.0), 0.0)}, &"over")
	a.track.move(1.62, 1.95, {&"hand_l": Vector3(0.34, 1.05, 0.3), &"fist_l": 0.1, &"bend": Vector3(2.0, 0.0, 0.0), &"root": Vector3(0.0, 0.0, -0.8), &"hand_r": Vector3(-0.27, 0.98, 0.18), &"tool": CineTool.point(Vector3(0.1, -0.7, 0.7))}, &"out")
	v.track.key(0.0, CinePose.kneel({&"yaw": 0.0 if c.behind else 180.0}))
	v.track.move(0.5, 0.9, {&"hand_l": Vector3(0.24, 0.75, 0.32), &"hand_r": Vector3(-0.24, 0.75, 0.32), &"elbow_l": null, &"elbow_r": null, &"tremble": 3.0})
	v.track.move(1.45, 1.7, {&"head_r": Vector3(34.0, 0.0, 0.0), &"neck_r": Vector3(14.0, 0.0, 0.0), &"hand_l": Vector3(0.12, 0.86, 0.24), &"hand_r": Vector3(-0.12, 0.86, 0.24)})
	s.at(0.44, func() -> void:
		s.sound(&"clinch_grab", v.point(&"chest"))
		v.hit(s.dir(Vector3.FORWARD), 0.5))
	s.at(0.72, func() -> void: s.sound(&"slagger_charge", v.point(&"chest"), 0.0))
	s.during(0.75, 1.3, func(k: float, _d: float) -> void:
		s.cam.shake(0.05 * k)
		Fx._emit(&"sparks", v.point(&"chest", Vector3(0.0, 0.06, 0.13)), s.dir(Vector3.FORWARD), Color(0.6, 0.85, 1.0), 2, 1.5 + k * 2.0))
	s.at(1.3, func() -> void:
		s.fire(a, 2.4)
		s.kill(v, &"chest", s.dir(Vector3.BACK) * 4.0, DamageInfo.Type.FIRE, &"death_scream")
		v.hit(s.dir(Vector3.BACK), 1.4)
		s.wound(v, &"chest", v.point(&"chest", Vector3(0.0, 0.06, 0.12)), s.dir(Vector3.BACK), 0.1, 0.8)
		Gore.charred_chunks(v.point(&"chest", Vector3(0.0, 0.06, -0.14)), s.dir(Vector3.BACK), 9, 5.0, 2.0)
		Fx.burn_at(v.enemy.body, v.point(&"chest", Vector3(0.0, 0.06, 0.12)), s.dir(Vector3.FORWARD), 4.0, true)
		v.enemy.body.set_char(0.7)
		s.punch(0.12, 1.0))
	s.slow(1.31, 0.3, 0.5)
	s.at(2.05, func() -> void: s.drop(v, s.dir(Vector3.FORWARD) * 0.5, s.dir(Vector3.RIGHT) * -1.2))
	s.cam.lead = 1.0
	s.cam.shot(0, Vector3(-1.6, 0.85, -0.75), Vector3(0.0, 0.95, -0.25), 54.0)
	s.cam.shot(1.28, Vector3(-1.4, 0.75, -0.35), Vector3(0.0, 0.98, -0.2), 50.0)
	s.cam.shot(2.1, Vector3(-1.5, 0.95, 0.7), Vector3(0.0, 0.95, -0.1), 50.0)


# ------------------------------------------------------------------ submachine guns

## By the collar, the muzzle in his belly, and the whole burst walked up him.
static func _smg_zipper(c: ExecContext) -> void:
	var s: CineStage = c.stage
	var a: Puppet = c.a
	var v: Puppet = c.v
	s.length = 2.6
	ExecKit.close_in(c, CinePose.low_ready({&"look": v.ref(&"head"), &"support": 0.0, &"hand_l": Vector3(0.3, 0.9, 0.12)}), -0.8, 0.4)
	a.track.move(0.1, 0.4, {&"hand_l": v.ref(&"chest", Vector3(0.1, 0.22, 0.06)), &"fist_l": 0.95, &"bend": Vector3(12.0, 6.0, 0.0), &"hips": Vector3(0.0, 0.92, 0.0)}, &"hit")
	a.track.move(0.25, 0.6, {&"hand_r": Vector3(-0.22, 0.86, 0.02), &"tool": CineTool.press(v.ref(&"hips", Vector3(0.0, 0.1, 0.14)), Vector3(0.12, -0.05, 1.0), 0.0)}, &"over")
	a.track.move(0.75, 1.05, {&"tool": CineTool.press(v.ref(&"chest", Vector3(0.0, 0.0, 0.16)), Vector3(0.12, 0.1, 1.0), 0.02)}, &"lin")
	a.track.move(1.05, 1.35, {&"tool": CineTool.press(v.ref(&"head", Vector3(0.0, 0.04, 0.12)), Vector3(0.1, 0.35, 1.0), 0.04)}, &"lin")
	a.track.move(1.62, 1.95, {&"hand_l": Vector3(0.36, 1.0, 0.36), &"fist_l": 0.1, &"bend": Vector3(4.0, 0.0, 0.0)}, &"out")
	a.track.move(1.7, 2.2, {&"tool": CineTool.point(Vector3(0.3, -0.6, 0.8)), &"hand_r": Vector3(-0.2, 1.05, 0.12)})
	v.track.key(0.0, CinePose.kneel({&"yaw": 180.0}))
	# Hauled up off his heels.
	v.track.move(0.4, 0.6, {&"hips": Vector3(0.0, 0.6, 0.06), &"bend": Vector3(8.0, 0.0, 0.0), &"hand_l": a.ref(&"forearm.L"), &"hand_r": Vector3(-0.3, 0.9, 0.3), &"elbow_l": null, &"elbow_r": null, &"fist_l": 0.8}, &"out")
	v.track.move(0.75, 1.3, {&"bend": Vector3(-10.0, 0.0, 0.0), &"hand_l": Vector3(0.46, 0.85, 0.0), &"hand_r": Vector3(-0.46, 0.85, 0.0), &"fist_l": 0.1, &"fist_r": 0.1, &"tremble": 6.0}, &"lin")
	s.at(0.4, func() -> void:
		s.sound(&"clinch_grab", v.point(&"chest"))
		v.hit(s.dir(Vector3.FORWARD), 0.7)
		v.enemy.vocal(&"enemy_pain"))
	ExecKit.rounds(c, 0.75, 9, 0.072, 0.55, func(i: int) -> void:
		var bone: StringName = [&"hips", &"spine", &"spine", &"chest", &"chest", &"chest", &"chest", &"neck", &"neck"][i]
		var off: Vector3 = Vector3(randf_range(-0.07, 0.07), 0.08, 0.0)
		ExecKit.through(c, bone, off, s.dir(Vector3(0.0, 0.12, 1.0)), &"stomach" if i < 3 else &"chest", 0.55)
		Rumble.pulse(Vector3(0.4, 0.6, 0.05), Rumble.Rank.HIT)
		s.cam.shake(0.14))
	s.at(1.42, func() -> void:
		s.fire(a, 1.0)
		s.behead(v, s.dir(Vector3(0.0, 0.5, 1.0)) * 7.0, true)
		s.punch(0.09, 0.8)
		ExecKit.neck_fountain(c))
	s.slow(1.43, 0.32, 0.4)
	s.at(1.64, func() -> void: s.drop(v, s.dir(Vector3.BACK) * 1.2, s.dir(Vector3.RIGHT) * 1.4))
	s.cam.lead = -1.0
	s.cam.shot(0, Vector3(1.45, 0.8, -0.95), Vector3(0.0, 1.0, -0.2), 52.0)
	s.cam.shot(1.4, Vector3(1.15, 1.05, -0.35), Vector3(0.0, 1.15, -0.1), 48.0)
	s.cam.shot(2.2, Vector3(1.6, 0.9, -0.7), Vector3(0.0, 0.85, 0.0), 54.0)


# ------------------------------------------------------------------ shotguns

## He tries to stand. Take the leading knee, cycle the gun in the air
## with one hand, then meet his eyes as he looks back up.
static func _shotgun_lift(c: ExecContext) -> void:
	var s: CineStage = c.stage
	var a: Puppet = c.a
	var v: Puppet = c.v
	s.length = 2.16
	var knee: CineRef = v.ref(&"shin.L", Vector3(0, 0.017, 0.015))
	var brow: CineRef = v.ref(&"head", Vector3(0, 0.102, 0.044))
	a.track.key(0.0, CinePose.stand({&"root": Vector3(0, 0, -1.54), &"hand_r": Vector3(-0.34, 0.97, 0.21),
		&"tool": CineTool.point(Vector3(-0.02, -0.92, 0.48)), &"fist_r": 1.0, &"hand_l": Vector3(0.31, 1.1, 0.24),
		&"look": knee, &"hips_r": Vector3(4, 8, 0), &"bend": Vector3(8, 6, 0)}))
	a.track.move(0.02, 0.36, {&"root": Vector3(0, 0, -1.77), &"hips_r": Vector3(2, 16, 0),
		&"bend": Vector3(7, 8, 0), &"hand_r": Vector3(-0.23, 1.21, 0.48), &"hand_l": Vector3(0.32, 1.05, -0.13),
		&"tool": CineTool.aim(knee)}, &"out")
	a.track.step(0.02, 0.3, &"foot_l", Vector3(0.21, 0, -0.23))
	a.track.step(0.24, 0.44, &"foot_r", Vector3(-0.16, 0, 0.22), 0.07)
	a.track.move(0.52, 0.75, {&"look": brow, &"bend": Vector3(1, 1, -4), &"hand_r": Vector3(-0.41, 1.34, 0.33),
		&"tool": CineTool.point(Vector3(-0.24, 0.86, 0.47), Vector3(0, 0.5, -1))}, &"out")
	if c.gun.pump_action and a.held:
		_air_pump(c)
	else:
		# The Saiga has cycled itself. Roll the magazine out, then snap
		# the sights back into line without miming a non-existent pump.
		a.track.move(0.76, 0.97, {&"hand_r": Vector3(-0.42, 1.38, 0.32),
			&"tool": CineTool.point(Vector3(-0.1, 0.8, 0.66), Vector3(0.6, 0.45, -0.58))})
		a.track.move(0.97, 1.12, {&"hand_r": Vector3(-0.34, 1.27, 0.44), &"tool": CineTool.point(Vector3(0, 0.36, 1))}, &"in")
	a.track.move(1.12, 1.32, {&"hand_r": Vector3(-0.18, 1.35, 0.62), &"tool": CineTool.aim(brow),
		&"hips_r": Vector3(1, 12, 0), &"bend": Vector3(3, 13, 0), &"hand_l": Vector3(0.32, 1.0, -0.08)}, &"out")
	a.track.move(1.45, 1.6, {&"tool": CineTool.point(Vector3(0.12, 0.21, 1)), &"hand_r": Vector3(-0.23, 1.36, 0.44)}, &"out")
	a.track.move(1.65, 2.13, {&"tool": CineTool.point(Vector3(-0.1, -0.85, 0.64)), &"hand_r": Vector3(-0.35, 0.92, 0.19),
		&"hand_l": Vector3(0.3, 0.92, 0.13), &"hips_r": Vector3.ZERO, &"bend": Vector3(6, 0, 0), &"look": null})
	v.track.key(0.0, CinePose.kneel({&"yaw": 180.0}))
	v.track.move(0.03, 0.42, {&"hips": Vector3(0.03, 0.7, 0), &"foot_l": Vector3(0.22, 0, 0.38), &"toe_l": Vector3(0, 8, 0),
		&"foot_r": Vector3(-0.19, 0, -0.51), &"bend": Vector3(17, 5, 0), &"head_r": Vector3(-24, 0, 0),
		&"hand_l": Vector3(0.31, 1.01, 0.42), &"hand_r": Vector3(-0.32, 1.15, 0.34), &"elbow_l": null, &"elbow_r": null})
	v.track.move(0.46, 0.64, {&"hips": Vector3(-0.09, 0.52, -0.13), &"foot_l": Vector3(0.37, 0.08, 0.18), &"toe_l": Vector3(18, 52, 0),
		&"bend": Vector3(-13, 12, -13), &"head_r": Vector3(-21, 6, 3), &"hand_l": Vector3(0.56, 1.16, 0.07), &"hand_r": Vector3(-0.39, 0.92, 0.15)}, &"out")
	v.track.move(0.64, 0.93, {&"hips": Vector3(-0.03, 0.36, -0.18), &"foot_l": Vector3(0.38, 0, -0.36), &"toe_l": Vector3(65, 26, 0),
		&"bend": Vector3(21, 9, -7), &"head_r": Vector3(13, -8, -4), &"hand_l": Vector3(0.32, 0.31, 0.21), &"hand_r": Vector3(0.04, 0.34, 0.25), &"tremble": 1.5}, &"in")
	v.track.move(1.03, 1.31, {&"bend": Vector3(4, 5, -8), &"head_r": Vector3(-23, -7, -3), &"hand_r": Vector3(-0.16, 0.93, 0.42), &"fist_r": 0.06}, &"out")
	s.contact(0.46, func() -> void:
		s.fire(a, 2.8)
		s.wound(v, &"l_shin", knee.world(s.xf), a.muzzle_dir(), 0.072, 1.55)
		s.sound(&"impact_flesh", knee.world(s.xf))
		v.enemy.vocal(&"enemy_pain")
		v.jolt(&"chest", Vector3(-8, 6, 3))
		s.punch(0.052, 0.61))
	ExecKit.thud(c, 0.93)
	s.contact(1.43, func() -> void:
		s.fire(a, 3.1)
		s.behead(v, a.muzzle_dir() * 7.5 + Vector3.UP * 2.0, true)
		ExecKit.neck_fountain(c, 0.9, 0.7)
		s.drop(v, s.dir(Vector3(0.19, 0.17, 1)) * 3.7, s.dir(Vector3.RIGHT) * 4.1)
		s.punch(0.105, 0.96, Vector3(1, 1, 0.19)))
	s.slow(1.43, 0.32, 0.41)
	s.cam.lead = 1.0
	s.tight = true
	# Stay on the trigger side. Follow the muzzle up and settle back on the
	# line of fire without losing the man who just took the first round.
	s.cam.shot(0, Vector3(-2.35, 0.88, -0.06), Vector3(0, 1.01, -0.93), 53)
	s.cam.shot(0.39, Vector3(-2.2, 0.84, -0.51), Vector3(-0.03, 1.03, -0.92), 55, -2)
	s.cam.shot(0.79, Vector3(-2.33, 1.24, -1.04), Vector3(-0.1, 1.44, -1.04), 57, 1)
	s.cam.shot(1.43, Vector3(-1.85, 1.25, -0.46), Vector3(-0.04, 1.26, -0.83), 47, -1)
	s.cam.shot(1.84, Vector3(-2.14, 1, -0.08), Vector3(0, 1.06, -0.52), 51)
	s.cam.shot(2.16, Vector3(-2.42, 0.84, 0.07), Vector3(0, 0.97, -0.52), 53)


## Catch the fore-end and let the receiver travel up past it, then drive
## it shut and catch the grip. Only the external copy moves during a scene.
static func _air_pump(c: ExecContext) -> void:
	var a: Puppet = c.a
	var s: CineStage = c.stage
	var d: WeaponData = c.gun
	var rack: Vector3 = Vector3.LEFT * d.pump_travel
	var fore: Vector3 = a.held.support * Puppet.PALM - a.held.grip * Puppet.PALM
	var pump: Node3D = a.held.node.get_node_or_null(^"pump") as Node3D
	var bolt: Node3D = a.held.node.get_node_or_null(^"bolt") as Node3D
	a.track.move(0.63, 0.71, {&"fist_r": 0.18})
	a.track.move(0.64, 0.78, {&"grip_slide": fore})
	a.track.move(0.71, 0.78, {&"fist_r": 1.0})
	a.track.move(0.75, 0.87, {&"hand_r": Vector3(-0.47, 1.63, 0.4), &"tool": CineTool.point(Vector3(-0.1, 1, 0.36), Vector3(0, 0.32, -1))}, &"out")
	a.track.move(0.8, 0.9, {&"grip_slide": fore + rack}, &"in")
	a.track.move(0.9, 1.065, {&"hand_r": Vector3(-0.43, 1.27, 0.39), &"grip_slide": fore}, &"in")
	a.track.move(1.055, 1.11, {&"fist_r": 0.15})
	a.track.move(1.065, 1.21, {&"grip_slide": Vector3.ZERO})
	a.track.move(1.11, 1.22, {&"fist_r": 1.0})
	s.during(0.8, 1.065, func(_k: float, _dt: float) -> void:
		var stroke: Vector3 = a._v(&"grip_slide", minf(s.t, 1.065)) - fore
		if pump:
			pump.position = stroke
		if bolt:
			bolt.position = stroke)
	s.contact(0.9, func() -> void:
		Sfx.play_weapon(d, &"pump_back", 2.0)
		var gun: Transform3D = a.held_transform()
		Fx.eject_shell(gun * d.ejection_point, gun.basis * d.ejection_velocity, gun.basis, d.hull_color)
		s.player._rumble_pad(d.rumble_pump_back))
	s.contact(1.065, func() -> void:
		Sfx.play_weapon(d, &"pump_forward", 2.0)
		s.player._rumble_pad(d.rumble_pump_forward))


# ------------------------------------------------------------------ rifles

## The butt across his jaw lays him out; two rounds, then one more.
static func _rifle_butt(c: ExecContext) -> void:
	var s: CineStage = c.stage
	var a: Puppet = c.a
	var v: Puppet = c.v
	s.length = 2.7
	ExecKit.close_in(c, CinePose.low_ready({&"look": v.ref(&"head")}), -0.72, 0.36)
	a.track.move(0.08, 0.32, {&"hand_r": Vector3(-0.3, 1.3, -0.02), &"tool": CineTool.point(Vector3(0.5, 0.8, 0.35), Vector3(0.3, 0.2, 1.0)), &"bend": Vector3(4.0, -34.0, 0.0), &"hips_r": Vector3(0.0, -16.0, 0.0), &"support": 1.0}, &"out")
	a.track.move(0.34, 0.48, {&"hand_r": Vector3(0.0, 1.36, 0.5), &"tool": CineTool.point(Vector3(-0.35, 0.85, -0.4), Vector3(0.0, 0.4, 1.0)), &"bend": Vector3(16.0, 30.0, 0.0), &"hips_r": Vector3(4.0, 14.0, 0.0), &"hips": Vector3(0.0, 0.92, 0.1)}, &"in")
	a.track.move(0.48, 0.66, {&"hand_r": Vector3(0.12, 1.3, 0.42), &"bend": Vector3(18.0, 40.0, 0.0)}, &"out")
	a.track.move(0.75, 1.15, {&"hand_r": Vector3(-0.17, 1.22, 0.1), &"tool": CineTool.aim(v.ref(&"chest", Vector3(0.0, 0.05, 0.1))), &"bend": Vector3(20.0, -4.0, 0.0), &"hips_r": Vector3(3.0, -10.0, 0.0)}, &"io")
	a.track.move(1.42, 1.58, {&"tool": CineTool.aim(v.ref(&"head", Vector3(0.0, 0.1, 0.08)))})
	a.track.move(2.0, 2.4, {&"tool": CineTool.point(Vector3(0.3, -0.6, 0.8)), &"hand_r": Vector3(-0.17, 1.1, 0.14), &"bend": Vector3(5.0, 0.0, 0.0)})
	v.track.key(0.0, CinePose.kneel({&"yaw": 180.0}))
	v.track.move(0.46, 0.58, {&"hips_r": Vector3(-10.0, 16.0, 12.0), &"bend": Vector3(-14.0, 26.0, 14.0), &"head_r": Vector3(-14.0, 44.0, 10.0), &"hand_l": Vector3(0.44, 0.9, -0.05), &"hand_r": Vector3(-0.4, 0.8, 0.1), &"elbow_l": null, &"elbow_r": null}, &"out")
	v.track.move(0.58, 0.95, ExecKit.on_back({&"root": Vector3(0.05, 0.0, 0.2), &"hips_r": Vector3(-86.0, 0.0, 10.0), &"head_r": Vector3(8.0, 24.0, 0.0)}), &"in")
	v.track.move(1.0, 1.2, {&"hand_l": Vector3(0.16, 0.6, -0.42), &"hand_r": Vector3(-0.2, 0.62, -0.4), &"tremble": 3.0})
	s.at(0.48, func() -> void:
		s.sound(&"exec_punch", v.point(&"head"), 2.0)
		s.sound(&"exec_skull", v.point(&"head"), -5.0)
		v.hit(s.dir(Vector3(0.6, 0.0, 0.6)), 1.6)
		Gore.spray(v.point(&"head", Vector3(0.0, 0.03, 0.1)), s.dir(Vector3(0.9, 0.3, 0.4)), 0.9, 22)
		v.enemy.vocal(&"enemy_pain")
		s.punch(0.08, 0.7))
	ExecKit.thud(c, 0.95)
	var auto: bool = c.gun.automatic
	ExecKit.rounds(c, 1.2, 3 if auto else 2, 0.08 if auto else 0.16, 1.3, func(i: int) -> void:
		ExecKit.through(c, &"chest", Vector3(0.05 - 0.06 * i, 0.02 + 0.05 * i, 0.05), s.dir(Vector3(0.0, -1.0, 0.5)), &"chest", 0.6)
		Gore.pulse(v.point(&"chest", Vector3(0.0, 0.05, 0.13)), Vector3.UP, 2.6, 0.2, Vector3.ZERO, s.xf.origin.y)
		s.cam.shake(0.3))
	s.at(1.72, func() -> void:
		s.fire(a, 1.8)
		s.behead(v, s.dir(Vector3(0.0, 0.2, 1.0)) * 6.0, true)
		s.punch(0.1, 0.9)
		ExecKit.neck_fountain(c, 0.9, 1.4))
	s.slow(1.73, 0.32, 0.4)
	s.at(1.92, func() -> void: s.drop(v))
	s.cam.shot(0, Vector3(-1.68, 1.22, -0.82), Vector3(0, 1.18, -0.43), 53)
	s.cam.shot(0.51, Vector3(-1.56, 1.12, -0.31), Vector3(0, 1.18, -0.29), 52)
	s.cam.shot(1.11, Vector3(-2.26, 1.19, 0.48), Vector3(0, 0.75, -0.01), 59)
	s.cam.shot(1.72, Vector3(-2.14, 0.91, 0.91), Vector3(0, 0.71, 0.1), 57)
	s.cam.shot(2.56, Vector3(-2, 0.99, 1.37), Vector3(0, 0.78, 0.12), 57)


## The muzzle against his forehead, held there until he shuts his eyes.
static func _rifle_brow(c: ExecContext) -> void:
	var s: CineStage = c.stage
	var a: Puppet = c.a
	var v: Puppet = c.v
	s.length = 2.4
	ExecKit.close_in(c, CinePose.low_ready({&"look": v.ref(&"head")}), -1.12, 0.4, 0.06, -1.4)
	a.track.move(0.1, 0.5, {&"hand_r": Vector3(-0.17, 1.26, 0.06), &"tool": CineTool.press(v.ref(&"head", Vector3(0.0, 0.12, 0.11)), Vector3(0.06, -0.16, 1.0), 0.0), &"bend": Vector3(10.0, -6.0, 0.0), &"hips_r": Vector3(3.0, -14.0, 0.0)}, &"over")
	a.track.move(0.7, 1.05, {&"root": Vector3(0.06, 0.0, -1.0), &"bend": Vector3(16.0, -6.0, 0.0)})
	a.track.move(1.7, 2.1, {&"tool": CineTool.point(Vector3(0.3, -0.6, 0.8)), &"hand_r": Vector3(-0.17, 1.1, 0.14), &"bend": Vector3(5.0, 0.0, 0.0)})
	v.track.key(0.0, CinePose.kneel({&"yaw": 180.0}))
	v.track.move(0.5, 0.75, {&"head_r": Vector3(-12.0, 0.0, 0.0), &"tremble": 3.0}, &"out")
	v.track.move(0.75, 1.05, {&"bend": Vector3(-14.0, 0.0, 0.0), &"neck_r": Vector3(-10.0, 0.0, 0.0), &"head_r": Vector3(-20.0, 0.0, 0.0)})
	s.at(0.5, func() -> void:
		s.sound(&"exec_flick", v.point(&"head"), -2.0)
		v.hit(s.dir(Vector3.BACK), 0.35))
	s.at(1.22, func() -> void:
		s.fire(a, 2.0)
		s.behead(v, s.dir(Vector3(0.0, 0.25, 1.0)) * 10.0, true)
		s.punch(0.11, 1.0)
		ExecKit.neck_fountain(c, 1.2, 1.7))
	s.slow(1.23, 0.28, 0.5)
	s.at(1.36, func() -> void: s.drop(v, s.dir(Vector3(0.0, 0.1, 1.0)) * 2.4, s.dir(Vector3.RIGHT) * -2.6))
	s.cam.lead = 1.0
	s.cam.shot(0, Vector3(-1.77, 1.49, -1.62), Vector3(0, 1.16, -0.52), 51)
	s.cam.shot(0.5, Vector3(-1.64, 1.42, -1.01), Vector3(-0.05, 1.21, -0.46), 49)
	s.cam.shot(1.22, Vector3(-1.31, 1.06, -0.08), Vector3(0, 1.23, -0.41), 45, -2)
	s.cam.shot(2.29, Vector3(-1.8, 0.78, 0.39), Vector3(0, 0.9, -0.09), 54)


## A boot between the shoulder blades keeps him on his face. Also for a man
## who was crawling.
static func _long_back(c: ExecContext) -> void:
	var s: CineStage = c.stage
	var a: Puppet = c.a
	var v: Puppet = c.v
	s.length = 2.5
	var back: CineRef = v.ref(&"chest", Vector3(0.0, 0.05, -0.13))
	a.track.key(0.0, CinePose.low_ready({&"root": Vector3(0.0, 0.0, -1.2), &"look": v.ref(&"head")}))
	a.track.move(0.02, 0.36, {&"root": Vector3(0.0, 0.0, -0.55)})
	a.track.step(0.04, 0.34, &"foot_l", CineRef.at(Vector3(0.3, 0.0, -0.45)))
	a.track.move(0.1, 0.34, {&"foot_r": Vector3(-0.1, 0.72, 0.25), &"toe_r": Vector3(-10.0, 0.0, 0.0), &"hips": Vector3(0.0, 0.94, 0.0)}, &"out")
	a.track.move(0.36, 0.5, {&"foot_r": back, &"hips": Vector3(0.0, 0.9, 0.12), &"bend": Vector3(16.0, 0.0, 0.0), &"toe_r": Vector3(8.0, -6.0, 0.0)}, &"in")
	a.track.move(0.5, 0.82, {&"bend": Vector3(24.0, 0.0, 0.0), &"root": Vector3(0.0, 0.0, -0.38)})
	a.track.move(0.6, 1.0, {&"hand_r": Vector3(-0.19, 1.12, 0.18), &"tool": CineTool.aim(v.ref(&"head", Vector3(0.0, 0.1, -0.06)))}, &"over")
	a.track.move(1.75, 2.2, {&"tool": CineTool.point(Vector3(0.3, -0.5, 0.8)), &"bend": Vector3(5.0, 0.0, 0.0)})
	if c.prone:
		v.track.key(0.0, ExecKit.on_face({&"yaw": 0.0, &"root": Vector3(0.0, 0.0, -0.35)}))
		v.track.move(0.48, 0.6, {&"hips": Vector3(0.0, 0.12, 0.0)}, &"out")
	else:
		v.track.key(0.0, CinePose.kneel())
		v.track.move(0.48, 0.8, ExecKit.on_face({&"root": Vector3(0.0, 0.0, -0.2)}), &"in")
	v.track.move(0.85, 1.1, {&"hand_l": Vector3(0.3, 0.05, 0.72), &"hand_r": Vector3(-0.3, 0.05, 0.7), &"tremble": 3.0})
	s.at(0.5, func() -> void:
		s.sound(&"dropkick_hit", v.point(&"chest"), -4.0)
		v.hit(s.dir(Vector3.BACK), 1.0)
		v.enemy.vocal(&"enemy_pain")
		s.punch(0.05, 0.5))
	ExecKit.thud(c, 0.62 if c.prone else 0.8)
	var shell: bool = c.gun_is(WeaponData.WeaponClass.SHOTGUN)
	s.at(1.25, func() -> void:
		s.fire(a, 3.0 if shell else 1.8)
		s.behead(v, s.dir(Vector3(0.0, 0.2, 1.0)) * 7.0, true)
		Gore.splat(s.world(Vector3(0.0, 0.01, 0.75)), Vector3.UP, 0.9, s.dir(Vector3.BACK))
		s.punch(0.11, 1.0)
		ExecKit.neck_fountain(c, 0.9, 1.4))
	s.slow(1.26, 0.3, 0.45)
	s.at(1.5, func() -> void: s.drop(v))
	s.cam.shot(0, Vector3(1.86, 1.13, 0.77), Vector3(0, 0.99, -0.38), 56)
	s.cam.shot(1.22, Vector3(1.63, 0.59, 1.48), Vector3(0, 0.78, -0.05), 54)
	s.cam.shot(2.26, Vector3(1.76, 0.83, 1.61), Vector3(0, 0.76, 0.1), 56)


# ------------------------------------------------------------------ the heavy ones

## A two-handed overhead club. Land the underside across the crown, even
## when the muzzle extends well past it (the Kestrel is over a metre long).
static func _heavy_club(c: ExecContext) -> void:
	var s: CineStage = c.stage
	var a: Puppet = c.a
	var v: Puppet = c.v
	s.length = 2.02
	var contact_x: float = minf(c.gun.muzzle_point.x - 0.035, 0.53)
	var crown: CineRef = v.ref(&"head", Vector3(0, 0.236, 0))
	var strike: CineTool = CineTool.press(crown, Vector3(0.03, -0.065, 1), contact_x - c.gun.muzzle_point.x)
	var low: CineTool = CineTool.point(Vector3(0.04, -0.18, 1))
	if c.gun.bow and a.held:
		# Strike with the solid upper limb, not the point of an absent arrow.
		a.held.muzzle = Vector3(0.035, 0.24, 0)
		strike = CineTool.press(crown, Vector3.DOWN, 0, Vector3.BACK)
		low = CineTool.point(Vector3(0, -1, -0.17), Vector3.BACK)
	ExecKit.close_in(c, CinePose.low_ready({&"look": v.ref(&"head")}), -(contact_x + 0.47), 0.42, 0.0, -1.25)
	a.track.move(0.12, 0.56, {&"hand_r": Vector3(-0.31, 1.72, 0.11), &"tool": CineTool.point(Vector3(0.31, 0.86, -0.26), Vector3(0.3, 0.4, 0.9)),
		&"bend": Vector3(-11, -12, 0), &"hips": Vector3(0, 0.96, -0.04), &"elbow_r": Vector3(-1, -0.5, 0)}, &"io")
	a.track.move(0.58, 0.7, {&"hand_r": Vector3(-0.19, 1.73, 0.34), &"tool": CineTool.point(Vector3(0.27, 0.76, 0.73)),
		&"bend": Vector3(5, 4, 0), &"hips": Vector3(0, 0.95, 0.03)}, &"in")
	a.track.move(0.7, 0.79, {&"hand_r": Vector3(-0.04, 1.38, 0.46), &"tool": strike,
		&"bend": Vector3(20, 7, 0), &"hips": Vector3(0, 0.91, 0.04), &"elbow_r": null}, &"lin")
	a.track.move(0.79, 0.96, {&"hand_r": Vector3(-0.05, 0.93, 0.46), &"tool": low,
		&"bend": Vector3(37, 7, 0), &"hips": Vector3(0, 0.79, 0)}, &"out")
	a.track.move(1.16, 1.82, {&"hand_r": Vector3(-0.18, 1.02, 0.12), &"tool": CineTool.point(Vector3(0.3, -0.4, 0.9)), &"bend": Vector3(5.0, 0.0, 0.0), &"hips": Vector3(0.0, 0.95, 0.0)})
	v.track.key(0.0, CinePose.kneel({&"yaw": 0.0 if c.behind else 180.0}))
	v.track.move(0.3, 0.6, {&"head_r": Vector3(-10, 8, 0), &"hand_l": Vector3(0.37, 0.87, 0.15), &"hand_r": Vector3(-0.33, 0.98, 0.13), &"elbow_l": null, &"elbow_r": null, &"fist_l": 0.0, &"fist_r": 0.0})
	v.track.move(0.79, 0.98, {&"hips": Vector3(0.0, 0.3, -0.14), &"bend": Vector3(40.0, 0.0, 0.0), &"neck_r": Vector3(30.0, 0.0, 0.0), &"hand_l": Vector3(0.36, 0.4, 0.2), &"hand_r": Vector3(-0.36, 0.4, 0.2)}, &"out")
	s.at(0.64, func() -> void: s.sound(&"exec_flick", a.point(&"hand.R"), -3))
	s.contact(0.79, func() -> void:
		s.sound(&"exec_skull", v.point(&"head"), 3.0)
		s.sound(&"dropkick_hit", v.point(&"head"), 0.0)
		s.behead(v, s.dir(Vector3(0.0, 0.4, 1.0)) * 3.5, true, DamageInfo.Type.BLUNT)
		v.hit(Vector3.DOWN, 1.4)
		s.punch(0.105, 0.91, Vector3(1.0, 1.0, 0.24))
		ExecKit.neck_fountain(c, 1.2, 1.8))
	s.slow(0.79, 0.4, 0.39)
	s.at(1.15, func() -> void: s.drop(v, s.dir(Vector3.BACK) * 0.6, s.dir(Vector3.RIGHT) * 0.6))
	s.cam.lead = 1.0
	s.cam.shot(0, Vector3(-2.22, 0.85, -1.17), Vector3(0, 1.14, -0.55), 51)
	s.cam.shot(0.61, Vector3(-2.5, 0.8, -0.48), Vector3(0, 1.46, -0.47), 59, 3)
	s.cam.shot(0.82, Vector3(-2.23, 1.02, -0.17), Vector3(0, 1.32, -0.41), 56, 1)
	s.cam.shot(1.15, Vector3(-1.67, 1.09, 0.15), Vector3(0, 1.03, -0.31), 51, -2)
	s.cam.shot(1.98, Vector3(-2.19, 0.93, 0.38), Vector3(0, 0.92, -0.31), 54)


## The belt runs until there's nothing left to hold up.
static func _mg_shred(c: ExecContext) -> void:
	var s: CineStage = c.stage
	var a: Puppet = c.a
	var v: Puppet = c.v
	s.length = 2.9
	ExecKit.close_in(c, CinePose.low_ready({&"look": v.ref(&"chest")}), -1.18, 0.4, 0.0, -1.4)
	a.track.move(0.12, 0.5, {&"hand_r": Vector3(-0.22, 0.96, -0.02), &"tool": CineTool.press(v.ref(&"chest", Vector3(0.0, 0.04, 0.14)), Vector3(0.06, -0.02, 1.0), 0.0), &"bend": Vector3(14.0, -4.0, 0.0), &"hips": Vector3(0.0, 0.88, 0.0), &"hips_r": Vector3(4.0, -14.0, 0.0)}, &"hit")
	# He's carried back on the end of it.
	a.track.move(0.72, 1.6, {&"tremble": 2.0, &"bend": Vector3(18.0, 2.0, 0.0)}, &"lin")
	a.track.move(1.75, 1.8, {&"tremble": 0.0})
	a.track.move(1.95, 2.5, {&"tool": CineTool.point(Vector3(0.3, -0.45, 0.9)), &"hand_r": Vector3(-0.2, 1.0, 0.1), &"bend": Vector3(4.0, 0.0, 0.0), &"hips": Vector3(0.0, 0.95, 0.0)})
	v.track.key(0.0, CinePose.kneel({&"yaw": 180.0}))
	v.track.move(0.48, 0.6, {&"bend": Vector3(12.0, 0.0, 0.0), &"hand_l": Vector3(0.3, 0.95, 0.35), &"hand_r": Vector3(-0.3, 0.95, 0.35), &"elbow_l": null, &"elbow_r": null}, &"out")
	v.track.move(0.72, 1.0, {&"ground": 1.0, &"hips": Vector3(0.0, 0.66, -0.12), &"bend": Vector3(-18.0, 0.0, 0.0), &"head_r": Vector3(-18.0, 0.0, 0.0), &"hand_l": Vector3(0.62, 1.05, -0.1), &"hand_r": Vector3(-0.6, 1.0, -0.1), &"fist_l": 0.0, &"fist_r": 0.0, &"tremble": 14.0}, &"out")
	s.at(0.5, func() -> void:
		s.sound(&"clinch_check", v.point(&"chest"))
		v.hit(s.dir(Vector3.BACK), 0.6)
		s.punch(0.04, 0.3))
	ExecKit.rounds(c, 0.72, 17, 0.055, 0.45, func(i: int) -> void:
		var x: float = randf_range(-0.14, 0.14)
		ExecKit.through(c, &"chest" if i % 3 > 0 else &"spine", Vector3(x, randf_range(-0.05, 0.16), 0.0), s.dir(Vector3(x * 2.0, randf_range(0.0, 0.3), 1.0)), &"chest", 0.45)
		s.cam.shake(0.13)
		Rumble.pulse(Vector3(0.7, 0.8, 0.05), Rumble.Rank.HIT)
		if i == 7:
			s.kill(v, &"chest", s.dir(Vector3.BACK) * 4.0, DamageInfo.Type.BALLISTIC, &"death_scream")
			s.cut_off(v, &"upper_arm_L", s.dir(Vector3(0.9, 0.5, 0.6)) * 5.0)
		if i == 12:
			s.cut_off(v, &"upper_arm_R", s.dir(Vector3(-0.9, 0.6, 0.6)) * 5.0))
	s.at(1.68, func() -> void:
		s.fire(a, 1.0)
		if Gore.is_maximum():
			s.burst(v, s.dir(Vector3(0.0, 0.35, 1.0)) * 7.0)
		else:
			s.drop(v, s.dir(Vector3(0.0, 0.2, 1.0)) * 4.0)
		s.punch(0.1, 1.2))
	s.slow(1.69, 0.3, 0.45)
	s.cam.shot(0, Vector3(-1.55, 0.95, -1.35), Vector3(0.0, 1.0, -0.2), 52.0)
	s.cam.shot(1.1, Vector3(-1.45, 0.75, -0.5), Vector3(0.0, 1.05, -0.2), 54.0)
	s.cam.shot(1.7, Vector3(-1.4, 0.8, -0.1), Vector3(0.0, 1.05, -0.1), 52.0)
	s.cam.shot(2.6, Vector3(-1.9, 1.0, -0.8), Vector3(0.0, 0.8, 0.2), 58.0)


## One bolt. He has time to look at the hole.
static func _bolter_verdict(c: ExecContext) -> void:
	var s: CineStage = c.stage
	var a: Puppet = c.a
	var v: Puppet = c.v
	s.length = 2.9
	ExecKit.close_in(c, CinePose.low_ready({&"look": v.ref(&"head")}), -1.05, 0.4, 0.0, -1.35)
	a.track.move(0.12, 0.5, {&"hand_r": Vector3(-0.2, 1.06, 0.06), &"tool": CineTool.press(v.ref(&"chest", Vector3(0.0, 0.05, 0.14)), Vector3(0.05, -0.1, 1.0), 0.0), &"bend": Vector3(12.0, -4.0, 0.0), &"hips": Vector3(0.0, 0.92, 0.0)}, &"hit")
	a.track.move(0.95, 1.35, {&"tool": CineTool.point(Vector3(0.3, -0.3, 0.9)), &"hand_r": Vector3(-0.18, 1.05, 0.1), &"bend": Vector3(4.0, 0.0, 0.0), &"root": Vector3(0.0, 0.0, -1.25)}, &"io")
	v.track.key(0.0, CinePose.kneel({&"yaw": 0.0 if c.behind else 180.0}))
	v.track.move(0.86, 1.1, {&"bend": Vector3(16.0, 0.0, 0.0), &"hand_l": Vector3(0.1, 0.86, 0.22), &"hand_r": Vector3(-0.1, 0.86, 0.22), &"elbow_l": null, &"elbow_r": null}, &"out")
	v.track.move(1.0, 1.35, {&"head_r": Vector3(34.0, 0.0, 0.0), &"neck_r": Vector3(16.0, 0.0, 0.0), &"tremble": 3.0})
	v.track.move(1.45, 1.6, {&"head_r": Vector3(-6.0, 0.0, 0.0), &"neck_r": Vector3(0.0, 0.0, 0.0)})
	s.at(0.5, func() -> void:
		s.sound(&"clinch_check", v.point(&"chest"))
		v.hit(s.dir(Vector3.BACK), 0.5))
	s.at(0.82, func() -> void:
		s.fire(a, 2.6)
		s.wound(v, &"chest", v.point(&"chest", Vector3(0.0, 0.05, 0.13)), s.dir(Vector3.FORWARD), 0.07, 0.6)
		v.hit(s.dir(Vector3.BACK), 1.3)
		s.punch(0.07, 0.9)
		s.open_wound(v, &"chest", Vector3(0.0, 0.05, 0.14), Vector3(0.0, 0.1, 1.0), 0.5, 0.8))
	s.at(1.66, func() -> void:
		var mid: Vector3 = v.point(&"chest")
		s.sound(&"bolt_burst", mid, 2.0)
		s.sound(&"bolt_burst_flesh", mid, 3.0)
		Fx._emit(&"sparks", mid, Vector3.UP, Color(1.0, 0.7, 0.3), 24, 5.0)
		EventBus.blast_heard.emit(c.player, mid, 0.5)
		if Gore.is_maximum():
			s.burst(v, Vector3.UP * 3.0)
		else:
			s.drop(v, s.dir(Vector3(0.0, 0.3, 1.0)) * 3.0)
		s.punch(0.13, 1.4, Vector3(1.0, 1.0, 0.24)))
	s.slow(1.67, 0.25, 0.55)
	s.cam.shot(0, Vector3(1.88, 1.14, -1.25), Vector3(0, 1.04, -0.45), 52)
	s.cam.shot(0.88, Vector3(1.78, 1.08, -0.82), Vector3(0, 1.1, -0.39), 51)
	s.cam.shot(1.64, Vector3(1.71, 0.9, 0.44), Vector3(0, 1.09, -0.34), 52)
	s.cam.shot(2.63, Vector3(2.08, 0.91, 0.94), Vector3(0, 0.91, -0.27), 55)


## The big slow rounds: from the hip, a step away, straight through the middle
## of him. What's above it comes off what's below.
static func _amr_halve(c: ExecContext) -> void:
	var s: CineStage = c.stage
	var a: Puppet = c.a
	var v: Puppet = c.v
	s.length = 2.5
	var reach: float = c.gun.muzzle_point.x
	var z: float = -(reach + 0.62)
	ExecKit.close_in(c, CinePose.low_ready({&"look": v.ref(&"head")}), z, 0.4, 0.0, z - 0.35)
	# The muzzle tips his chin up first.
	a.track.move(0.1, 0.5, {&"hand_r": Vector3(-0.2, 1.0, 0.02), &"tool": CineTool.press(v.ref(&"head", Vector3(0.0, -0.02, 0.1)), Vector3(0.04, 0.28, 1.0), 0.01), &"bend": Vector3(8.0, -6.0, 0.0), &"hips": Vector3(0.0, 0.92, 0.0), &"hips_r": Vector3(3.0, -16.0, 0.0)}, &"over")
	a.track.move(0.85, 1.05, {&"tool": CineTool.press(v.ref(&"spine", Vector3(0.0, 0.1, 0.14)), Vector3(0.04, -0.08, 1.0), 0.02)}, &"io")
	a.track.move(1.3, 1.42, {&"root": Vector3(0.0, 0.0, z - 0.16), &"bend": Vector3(-6.0, 0.0, 0.0)}, &"out")
	a.track.move(1.75, 2.2, {&"tool": CineTool.point(Vector3(0.3, -0.45, 0.9)), &"bend": Vector3(4.0, 0.0, 0.0)})
	v.track.key(0.0, CinePose.kneel({&"yaw": 180.0}))
	v.track.move(0.45, 0.65, {&"head_r": Vector3(-26.0, 0.0, 0.0), &"neck_r": Vector3(-10.0, 0.0, 0.0), &"tremble": 3.0}, &"out")
	v.track.move(0.85, 1.05, {&"head_r": Vector3(14.0, 0.0, 0.0), &"neck_r": Vector3(6.0, 0.0, 0.0)})
	s.at(0.5, func() -> void: s.sound(&"exec_flick", v.point(&"head"), -2.0))
	s.at(1.3, func() -> void:
		s.fire(a, 3.4)
		if Gore.is_maximum():
			s.burst(v, s.dir(Vector3(0.0, 0.3, 1.0)) * 11.0)
		else:
			s.drop(v, s.dir(Vector3(0.0, 0.4, 1.0)) * 7.0, s.dir(Vector3.RIGHT) * -4.0)
		Gore.spray(s.world(Vector3(0.0, 0.8, 0.1)), s.dir(Vector3(0.0, 0.2, 1.0)), 2.4, 60)
		s.punch(0.14, 1.5, Vector3(1.0, 1.0, 0.26)))
	s.slow(1.31, 0.25, 0.5)
	s.cam.shot(0, Vector3(2.11, 1.11, z * 0.7), Vector3(0, 1.1, z * 0.44), 54)
	s.cam.shot(1.23, Vector3(2.06, 0.83, z * 0.4), Vector3(0, 1.08, z * 0.4), 54)
	s.cam.shot(2.29, Vector3(2.33, 0.97, z * 0.6), Vector3(0, 0.94, 0.02), 59)


## Kicked away, and a 40 mm after him. It goes off when it gets there.
static func _m32_gift(c: ExecContext) -> void:
	var s: CineStage = c.stage
	var a: Puppet = c.a
	var v: Puppet = c.v
	s.length = 2.8
	a.track.key(0.0, CinePose.low_ready({&"root": Vector3(0.0, 0.0, -1.2), &"look": v.ref(&"chest")}))
	a.track.move(0.02, 0.3, {&"root": Vector3(0.0, 0.0, -0.82)})
	a.track.step(0.02, 0.24, &"foot_l", CineRef.at(Vector3(0.16, 0.0, -0.72)))
	# He gets up on one foot, begging; the boot meets him on the way.
	v.track.key(0.0, CinePose.kneel({&"yaw": 180.0}))
	v.track.move(0.05, 0.36, {&"hand_l": Vector3(0.24, 1.0, 0.36), &"hand_r": Vector3(-0.24, 1.0, 0.36), &"elbow_l": null, &"elbow_r": null, &"fist_l": 0.0, &"fist_r": 0.0})
	a.track.move(0.12, 0.32, {&"hips": Vector3(0.0, 0.95, -0.06), &"bend": Vector3(-10.0, 0.0, 0.0), &"foot_r": Vector3(-0.1, 0.7, 0.2), &"toe_r": Vector3(-30.0, 0.0, 0.0)}, &"out")
	a.track.move(0.32, 0.42, {&"foot_r": v.ref(&"chest", Vector3(0.0, 0.0, 0.13)), &"toe_r": Vector3(-78.0, 0.0, 0.0), &"hips": Vector3(0.0, 0.93, 0.12)}, &"in")
	a.track.move(0.5, 0.85, {&"foot_r": Vector3(-0.16, 0.0, -0.18), &"toe_r": Vector3(0.0, -20.0, 0.0), &"hips": Vector3(0.0, 0.93, 0.0), &"bend": Vector3(8.0, 0.0, 0.0)})
	a.track.move(0.6, 0.95, {&"hand_r": Vector3(-0.18, 1.2, 0.16), &"tool": CineTool.aim(v.ref(&"chest"))}, &"over")
	a.track.move(1.35, 1.6, {&"tool": CineTool.point(Vector3(0.3, -0.3, 0.9)), &"hand_r": Vector3(-0.18, 1.05, 0.12)})
	v.track.move(0.41, 0.95, ExecKit.on_back({&"root": Vector3(0.0, 0.0, 3.4)}), &"out")
	v.track.move(0.95, 1.2, {&"hand_l": Vector3(0.2, 0.5, -0.3), &"hand_r": Vector3(-0.2, 0.5, -0.3), &"bend": Vector3(26.0, 0.0, 0.0), &"head_r": Vector3(24.0, 0.0, 0.0)})
	s.at(0.42, func() -> void:
		s.sound(&"dropkick_hit", v.point(&"chest"))
		v.hit(s.dir(Vector3.BACK), 1.6)
		v.enemy.vocal(&"enemy_pain")
		s.punch(0.06, 0.6))
	ExecKit.thud(c, 0.8)
	s.at(1.15, func() -> void:
		s.fire(a, 2.6)
		s.cam.shake(0.5))
	s.at(1.24, func() -> void:
		var mid: Vector3 = v.point(&"chest")
		Fx.explosion(mid, Vector3.UP, 1.5, false)
		s.sound(&"grenade_blast", mid, 0.0)
		EventBus.blast_heard.emit(c.player, mid, 1.0)
		if Gore.is_maximum():
			s.burst(v, Vector3.UP * 6.0 + s.dir(Vector3.BACK) * 3.0, DamageInfo.Type.EXPLOSIVE)
		else:
			s.drop(v, Vector3.UP * 4.5 + s.dir(Vector3.BACK) * 3.0, s.dir(Vector3.RIGHT) * 6.0)
		s.punch(0.12, 1.6, Vector3(1.0, 1.0, 0.3)))
	s.slow(1.25, 0.3, 0.55)
	# Open the frame into the kick, leaving room for the whole flight.
	s.cam.lead = 1.0
	s.tight = true
	s.cam.shot(0, Vector3(-2.06, 0.81, -0.8), Vector3(0, 0.99, -0.5), 57)
	s.cam.shot(0.38, Vector3(-2.32, 0.85, -0.65), Vector3(0, 0.94, -0.25), 58, -2)
	s.cam.shot(0.86, Vector3(-3.29, 1.04, -0.31), Vector3(0, 0.92, 0.92), 60)
	s.cam.shot(1.24, Vector3(-3.39, 1.27, -0.48), Vector3(0, 0.98, 1.02), 57, 1)
	s.cam.shot(2.68, Vector3(-2.34, 1.46, -1.85), Vector3(-0.1, 1.05, 1.33), 53)


# ------------------------------------------------------------------ the flamethrower

## A boot puts him on his back; the operative stands over him and opens the
## valve. He burns where he lies.
static func _flame_pyre(c: ExecContext) -> void:
	var s: CineStage = c.stage
	var a: Puppet = c.a
	var v: Puppet = c.v
	var fire: FuelFire = FuelFire.get_for(c.player)
	var fd: FuelData = c.gun.fuel
	s.length = 3.4
	ExecKit.close_in(c, CinePose.low_ready({&"look": v.ref(&"head")}), -0.82, 0.3)
	v.track.key(0.0, CinePose.kneel({&"yaw": 180.0}))
	ExecKit.kick_over(c, 0.44, 0.84)
	# A step back from it: this is no weapon for arm's length.
	a.track.move(0.52, 0.95, {&"root": Vector3(0.0, 0.0, -1.2), &"hips": Vector3(0.0, 0.93, 0.0), &"bend": Vector3(8.0, 0.0, 0.0), &"toe_r": Vector3.ZERO})
	a.track.step(0.54, 0.9, &"foot_r", Vector3(-0.17, 0.0, -0.2))
	a.track.move(0.7, 1.05, {&"hand_r": Vector3(-0.22, 0.98, 0.0), &"tool": CineTool.aim(v.ref(&"hips", Vector3(0.0, 0.0, 0.1)))}, &"over")
	a.track.move(1.2, 1.75, {&"tool": CineTool.aim(v.ref(&"head", Vector3(0.0, 0.0, 0.1))), &"bend": Vector3(11.0, 0.0, 0.0)}, &"lin")
	a.track.move(1.95, 2.5, {&"tool": CineTool.point(Vector3(0.25, -0.5, 0.85)), &"hand_r": Vector3(-0.2, 1.0, 0.08), &"bend": Vector3(2.0, 0.0, 0.0), &"hips": Vector3(0.0, 0.95, 0.0)})
	v.track.move(0.9, 1.15, {&"hand_l": v.ref(&"head", Vector3(0.12, 0.1, 0.3)), &"hand_r": v.ref(&"head", Vector3(-0.1, 0.06, 0.32)), &"tremble": 3.0})
	v.track.move(1.3, 1.45, {&"bend": Vector3(26.0, 0.0, 0.0), &"hand_l": Vector3(0.52, 0.6, -0.3), &"hand_r": Vector3(-0.5, 0.66, -0.2), &"foot_l": Vector3(0.3, 0.2, 0.5), &"tremble": 12.0}, &"out")
	v.track.move(1.5, 1.75, {&"bend": Vector3(-14.0, 10.0, 0.0), &"hand_l": Vector3(0.3, 0.75, -0.6), &"hand_r": Vector3(-0.62, 0.35, -0.5), &"foot_l": Vector3(0.24, 0.0, 0.7), &"foot_r": Vector3(-0.3, 0.24, 0.45)})
	v.track.move(1.8, 2.1, {&"bend": Vector3(18.0, -8.0, 0.0), &"hand_l": Vector3(0.5, 0.4, -0.2), &"hand_r": Vector3(-0.3, 0.7, -0.3), &"foot_r": Vector3(-0.24, 0.0, 0.6)})
	v.track.move(2.2, 2.7, {&"bend": Vector3(2.0, 0.0, 0.0), &"hand_l": Vector3(0.4, 0.12, -0.4), &"hand_r": Vector3(-0.42, 0.12, -0.35), &"tremble": 0.0})
	s.at(1.2, func() -> void:
		s.sound(&"flamethrower_ignite", a.muzzle(), 2.0)
		a.recoil(0.6)
		s.cam.shake(0.3))
	var last: Array[float] = [0.0, 0.0]
	s.during(1.2, 1.9, func(_k: float, d: float) -> void:
		last[0] -= d
		if last[0] > 0.0:
			return
		last[0] = 0.05
		var to: Vector3 = a.muzzle() + a.muzzle_dir() * 0.95
		fire.fx.gush(a.muzzle(), to, fd)
		fire.fx.splash(to, Vector3.UP, a.muzzle_dir() * 6.0, true, fd)
		s.cam.shake(0.06))
	s.at(1.3, func() -> void:
		s.sound(&"flamethrower_whoosh", v.point(&"chest"), 3.0)
		s.kill(v, &"chest", Vector3.ZERO, DamageInfo.Type.FIRE, &"death_scream")
		s.punch(0.05, 0.8))
	s.during(1.35, 3.4, func(_k: float, d: float) -> void:
		last[1] -= d
		if last[1] <= 0.0:
			last[1] = 0.1
			fire.fx.body_flames(v.point(&"chest"), Vector3.ZERO, 1.0, 0.8)
			fire.fx.body_flames(v.point(&"hips"), Vector3.ZERO, 0.8, 0.8)
		v.enemy.body.set_char(clampf((s.t - 1.4) / 1.3, 0.0, 1.0) * 0.8))
	s.at(1.9, func() -> void: s.sound(&"flamethrower_stop", a.muzzle(), 0.0))
	s.at(2.75, func() -> void: s.drop(v))
	s.cam.shot(0, Vector3(1.89, 1, -0.87), Vector3(0, 1.02, -0.47), 54)
	s.cam.shot(1.03, Vector3(2.29, 1.21, -0.04), Vector3(0, 0.79, -0.05), 57)
	s.cam.shot(1.81, Vector3(2.41, 1.05, 0.58), Vector3(0, 0.82, 0), 56)
	s.cam.shot(3.3, Vector3(2.55, 0.84, 1.41), Vector3(0, 0.84, 0.08), 56)


# ------------------------------------------------------------------ the Ironstave

## A boot puts him on his back. The operative stands over him, draws, and
## stakes him to the floor; then holds out a hand, and the arrow comes back to
## it the way it went in.
static func _ironstave_stake(c: ExecContext) -> void:
	var s: CineStage = c.stage
	var a: Puppet = c.a
	var v: Puppet = c.v
	var w: PlayerWeapon = c.player.weapon()
	var b: BowData = c.gun.bow
	var view: BowView = w.bow.view
	var slot: PlayerWeapon.Slot = w.slots[w.index_of(c.gun.display_name)]
	s.length = 3.5
	a.track.key(0.0, {&"fist_r": 1.0})
	ExecKit.close_in(c, CinePose.low_ready({&"look": v.ref(&"head"), &"hand_r": Vector3(-0.14, 1.14, 0.12)}), -0.82, 0.3)
	v.track.key(0.0, CinePose.kneel({&"yaw": 180.0}))
	ExecKit.kick_over(c, 0.44, 0.84)
	var heart: CineRef = v.ref(&"chest", Vector3(0.0, 0.05, 0.12))
	# Astride him, the bow down over his chest.
	a.track.step(0.52, 0.86, &"foot_r", Vector3(-0.24, 0.0, 0.16))
	a.track.step(0.72, 1.02, &"foot_l", Vector3(0.26, 0.0, 0.24))
	a.track.move(0.54, 1.02, {&"root": Vector3(0.0, 0.0, -0.36), &"hips": Vector3(0.0, 0.91, -0.04), &"bend": Vector3(20.0, -10.0, 0.0), &"toe_r": Vector3.ZERO}, &"io")
	a.track.move(0.66, 1.02, {&"hand_r": Vector3(-0.1, 1.24, 0.24), &"tool": CineTool.aim(heart, Vector3(0.5, 0.0, 0.86))}, &"over")
	a.track.move(1.04, 1.62, {&"hand_r": Vector3(-0.2, 1.52, 0.06), &"bend": Vector3(14.0, -20.0, 0.0), &"hips": Vector3(0.0, 0.93, -0.06)}, &"io")
	# Loosed: the string hand goes on back, the bow drops forward.
	a.track.move(1.86, 1.98, {&"hand_r": Vector3(-0.32, 1.5, -0.12), &"bend": Vector3(16.0, -28.0, 0.0)}, &"out")
	# The hand goes out over him, open; what comes back, it closes on.
	a.track.move(2.24, 2.5, {&"hand_r": Vector3(-0.24, 1.3, 0.34), &"tool": CineTool.point(Vector3(0.7, -0.4, 0.6)), &"fist_r": 0.05, &"bend": Vector3(8.0, 0.0, 0.0), &"hips": Vector3(0.0, 0.95, -0.04)}, &"over")
	a.track.key(2.72, {&"fist_r": 0.05})
	a.track.move(2.72, 2.78, {&"fist_r": 1.0}, &"hit")
	a.track.move(2.78, 2.92, {&"hand_r": Vector3(-0.27, 1.36, 0.18), &"bend": Vector3(3.0, 4.0, 0.0)}, &"out")
	# He sees it. Both hands come up.
	v.track.move(0.95, 1.2, {&"hand_l": v.ref(&"chest", Vector3(0.12, 0.2, 0.34)), &"hand_r": v.ref(&"chest", Vector3(-0.12, 0.16, 0.36)), &"tremble": 4.0, &"head_r": Vector3(30.0, 0.0, 0.0)})
	v.track.move(1.87, 1.93, {&"bend": Vector3(24.0, 0.0, 0.0), &"tremble": 0.0, &"head_r": Vector3(-14.0, 0.0, 0.0), &"foot_l": Vector3(0.24, 0.22, 0.5), &"foot_r": Vector3(-0.26, 0.16, 0.44)}, &"hit")
	v.track.move(1.95, 2.3, {&"bend": Vector3(2.0, 0.0, 0.0), &"head_r": Vector3(8.0, 30.0, 0.0), &"hand_l": Vector3(0.44, 0.08, -0.36), &"hand_r": Vector3(-0.46, 0.08, -0.3), &"foot_l": Vector3(0.22, 0.0, 0.66), &"foot_r": Vector3(-0.24, 0.0, 0.6)})
	# The bow in his hands follows the draw.
	var arrow: Mesh = w.bow.flight().mesh_of(b.heads[0])
	var grip: Transform3D = a.held.grip if a.held else Transform3D.IDENTITY
	view.posed_arrow = true
	s.during(0.0, 3.5, func(_k: float, d: float) -> void:
		var pull: float = smoothstep(1.06, 1.62, s.t) if s.t < 1.86 else 0.0
		view.posed = pull
		view.posed_arrow = s.t < 1.86
		view.update(d, w.bow, slot)
		if a.held and s.t < 2.24:
			a.held.grip = Transform3D(grip.basis, grip.origin - Vector3(b.draw_length * pull, 0.0, 0.0)))
	s.at(1.06, func() -> void: s.sound(&"ironstave_draw", a.muzzle(), 2.0))
	s.at(1.62, func() -> void: s.sound(&"ironstave_set", a.muzzle(), 2.0))
	var stake: MeshInstance3D = MeshInstance3D.new()
	stake.mesh = arrow
	stake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stake.visible = false
	s.prop(stake)
	var ends: Array[Transform3D] = [Transform3D.IDENTITY]
	s.at(1.86, func() -> void:
		var along: Vector3 = (heart.world(s.xf) - a.muzzle()).normalized()
		var at: Vector3 = heart.world(s.xf)
		s.sound(&"ironstave_shot", a.muzzle(), 2.0)
		s.sound(&"arrow_pin", at, 3.0)
		a.recoil(0.7)
		ends[0] = Transform3D(_along(along), at - along * (b.arrow_length - 0.3))
		stake.global_transform = ends[0]
		stake.visible = true
		s.wound(v, &"chest", at, along, 0.05, 0.9)
		s.wound(v, &"chest", at, -along, 0.03, 0.7)
		v.hit(s.dir(Vector3.FORWARD) + Vector3.DOWN, 1.2)
		s.kill(v, &"chest", Vector3.ZERO, DamageInfo.Type.BALLISTIC, &"death_scream")
		s.punch(0.08, 0.8))
	s.slow(1.87, 0.4, 0.35)
	s.at(2.3, func() -> void: s.sound(&"ironstave_recall", a.muzzle(), 0.0))
	s.at(2.5, func() -> void:
		var out: Vector3 = -ends[0].basis.x
		s.sound(&"arrow_rip", heart.world(s.xf), 4.0)
		s.wound(v, &"chest", heart.world(s.xf), out, 0.07, 1.6)
		s.open_wound(v, &"chest", Vector3(0.0, 0.05, 0.12), Vector3(0.0, 0.3, 1.0), 0.8, 1.2)
		v.hit(Vector3.UP, 1.4)
		s.cam.shake(0.4))
	s.during(2.5, 2.74, func(_k: float, _d: float) -> void:
		var k: float = clampf((s.t - 2.5) / 0.24, 0.0, 1.0)
		var to: Transform3D = Transform3D(ends[0].basis, a.point(&"hand.R") - ends[0].basis.x * b.arrow_length * 0.55)
		stake.global_transform = ends[0].interpolate_with(to, k * k * (3.0 - 2.0 * k)))
	s.at(2.74, func() -> void:
		s.sound(&"ironstave_catch", a.point(&"hand.R"), 3.0)
		a.recoil(0.3)
		s.cam.shake(0.25))
	s.during(2.74, 3.5, func(_k: float, _d: float) -> void:
		stake.global_position = a.point(&"hand.R") - stake.global_basis.x * b.arrow_length * 0.55)
	s.at(3.0, func() -> void: s.drop(v))
	s.at(3.48, func() -> void: view.posed = -1.0)
	s.cam.lead = 1.0
	s.cam.shot(0, Vector3(-2.04, 1.04, -0.68), Vector3(0, 1.02, -0.36), 55)
	s.cam.shot(1.0, Vector3(-2.29, 1.22, 0.04), Vector3(0, 0.82, -0.1), 56)
	s.cam.shot(1.84, Vector3(-2.19, 1.38, 0.68), Vector3(0, 0.83, 0.05), 54)
	s.cam.shot(2.49, Vector3(-2.08, 1.08, 0.87), Vector3(0, 0.87, 0.05), 55)
	s.cam.shot(3.4, Vector3(-2.12, 0.83, 1.24), Vector3(0, 0.97, 0), 54)


## An arrow lying along `d` (+X to the tip).
static func _along(d: Vector3) -> Basis:
	var z: Vector3 = d.cross(Vector3.UP if absf(d.y) < 0.95 else Vector3.BACK).normalized()
	return Basis(d, z.cross(d), z)
