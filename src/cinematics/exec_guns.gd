class_name ExecGuns
extends RefCounted
## Executions with the gun in the operative's hands (docs/design.md §5.10).

static func moves() -> Array[ExecMove]:
	return [
		ExecMove.make(&"pistol_chin", ExecMove.Pillar.GUN, _sidearm_kneeling, _pistol_chin),
		ExecMove.make(&"shotgun_boot", ExecMove.Pillar.GUN, _shotgun, _shotgun_boot),
	]


static func _sidearm_kneeling(c: ExecContext) -> bool:
	return c.gun != null and c.gun.sidearm


static func _shotgun(c: ExecContext) -> bool:
	return c.gun_is(WeaponData.WeaponClass.SHOTGUN)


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
	s.at(0.4, func() -> void:
		s.sound(&"clinch_grab", v.point(&"head"))
		v.hit(s.dir(Vector3.FORWARD), 0.6)
		v.enemy.vocal(&"enemy_pain"))
	s.at(1.16, func() -> void:
		s.fire(a, 1.6)
		s.behead(v, s.dir(Vector3(0.1, 1.0, 0.35)) * 6.0, true)
		s.punch(0.09, 0.8)
		s.open_wound(v, &"neck", Vector3(0.0, 0.08, 0.0), Vector3(0.0, 1.0, 0.15), 1.1, 1.6))
	s.slow(1.17, 0.35, 0.45)
	s.at(1.36, func() -> void: s.drop(v, s.dir(Vector3(0.1, 0.0, 1.0)) * 1.1, s.dir(Vector3.RIGHT) * 1.4))
	s.cam.shot(0.3, Vector3(-1.5, 1.35, -1.25), Vector3(0.0, 1.15, -0.2), 52.0, &"out")
	s.cam.shot(1.1, Vector3(-1.15, 1.05, -0.85), Vector3(0.0, 1.25, -0.15), 44.0)
	s.cam.shot(1.9, Vector3(-1.5, 1.0, -1.0), Vector3(0.0, 0.8, 0.1), 50.0, &"out")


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
	s.cam.shot(0.28, Vector3(1.7, 0.95, -1.0), Vector3(0.0, 0.9, -0.2), 54.0, &"out")
	s.cam.shot(0.85, Vector3(1.25, 0.5, 0.9), Vector3(0.0, 0.75, 0.0), 58.0)
	s.cam.shot(1.25, Vector3(0.95, 0.42, 1.05), Vector3(-0.05, 0.85, 0.05), 54.0)
	s.cam.shot(2.1, Vector3(1.5, 0.8, 1.2), Vector3(0.0, 0.7, 0.1), 54.0, &"out")
